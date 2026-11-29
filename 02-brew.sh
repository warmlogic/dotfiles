#!/usr/bin/env zsh

# Install command-line tools using Homebrew.
# Usage: ./02-brew.sh [--work]

case "${1:-}" in
  "") PROFILE=personal ;;
  --work) PROFILE=work ;;
  *) echo "Usage: $0 [--work]" >&2; exit 2 ;;
esac

cd "${0:A:h}"

# Ask for the administrator password upfront.
sudo -v

# Keep-alive: update existing `sudo` time stamp until `02-brew.sh` has finished
while true; do sudo -n true; sleep 60; kill -0 "$$" || exit; done 2>/dev/null &

# Get homebrew
# Modified from: https://github.com/pathikrit/mac-setup-script/blob/master/install.sh
if test ! "$(command -v brew)"; then
  echo "Installing Homebrew..."
  /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
  # ~/.zprofile (from 01-bootstrap.sh) sets this up for future shells
  eval "$(/opt/homebrew/bin/brew shellenv)"
else
  if [[ -z "${CI}" ]]; then
    echo "Updating Homebrew..."
    brew update
    brew upgrade
    brew doctor
  fi
fi

# Install everything shared, then the personal or work overlay. Failures are
# reported at the end of the script, so they don't scroll out of sight.
bundle_failed=false
brew bundle --file=Brewfile.common || bundle_failed=true
brew bundle --file="Brewfile.$PROFILE" || bundle_failed=true

# One SSH key, ~/.ssh/id_ed25519, for git over ssh and for signing commits.
# This script owns the whole key setup, and every step checks before it acts,
# so it's safe to re-run. To replace the key: delete ~/.ssh/id_ed25519*, delete
# the old key at https://github.com/settings/keys, and re-run this script.
key=~/.ssh/id_ed25519
if [[ -z "${CI}" ]]; then
  if [[ ! -f $key ]]; then
    print -P "%BCreating $key. Choose a passphrase and save it in your password manager.%b"
    print -P "%BYou type it twice now and once more below; after that the Keychain remembers it.%b"
    ssh-keygen -t ed25519 -C "$(git config user.email)" -f $key || exit 1
  fi
fi

# Sign in to GitHub. gh's own SSH key prompt is skipped: the key is made above
# and uploaded below, so a re-run fixes a missing upload too.
scopes=(admin:public_key admin:ssh_signing_key)
if ! gh auth status &>/dev/null; then
  gh auth login --hostname github.com --git-protocol ssh --web --skip-ssh-key --scopes "${(j:,:)scopes}"
fi
missing=()
for s in $scopes; do gh auth status 2>&1 | grep -q "'$s'" || missing+=$s; done
(( ${#missing} )) && gh auth refresh --hostname github.com --scopes "${(j:,:)missing}"

# Upload the key to GitHub, for authentication and for signing (so commits
# show as Verified), unless it's already there
if [[ -z "${CI}" && -f $key.pub ]]; then
  blob="$(cut -d' ' -f2 $key.pub)"
  title="$(scutil --get ComputerName)"
  registered="$(gh ssh-key list)"
  for type in authentication signing; do
    grep -F "$blob" <<<"$registered" | grep -q "$type"$ ||
      gh ssh-key add $key.pub --type $type --title "$title"
  done
  # Same-named keys that aren't this one are left over from an old key
  stale="$(grep -F "$title"$'\t' <<<"$registered" | grep -vF "$blob")"
  [[ -n "$stale" ]] && print -P "%F{yellow}Old keys named \"$title\" are still on GitHub; delete them at https://github.com/settings/keys:%f\n$stale"
  # Connect to GitHub with only this key, bypassing the agent and never
  # prompting: that works only if ssh can read the passphrase from the
  # Keychain. Refused for that reason → store the passphrase and try again.
  # Connecting also records GitHub's host key, so later clones don't ask.
  github_ssh() {
    ssh -T -o IdentityAgent=none -o IdentitiesOnly=yes -i $key -o BatchMode=yes \
      -o StrictHostKeyChecking=accept-new git@github.com 2>&1
  }
  out="$(github_ssh)"
  if [[ "$out" == *"Permission denied"* ]]; then
    print -P "%BEnter the passphrase for $key to store it in the Keychain:%b"
    ssh-add --apple-use-keychain $key && out="$(github_ssh)"
  fi
  if [[ "$out" == *"successfully authenticated"* ]]; then
    echo "SSH to GitHub works, with the passphrase from the Keychain."
  else
    print -P "%F{red}SSH to GitHub failed:%f\n$out"
  fi
fi

# Install gh extensions from ./gh-extensions (already-installed ones are a
# no-op), then update them alongside brew upgrade
for ext in ${(f)"$(sed -e 's/[[:space:]]*#.*//' -e '/^$/d' gh-extensions)"}; do
  gh extension install "$ext"
done
[[ -z "${CI}" ]] && gh extension upgrade --all

# Sign commits with the same SSH key. Identity-specific, so it goes in
# ~/.gitconfig.local. Only unset values are written, so a setting you changed
# on purpose (signing off, another key) survives re-runs.
if [[ -f $key.pub ]]; then
  for setting value in gpg.format ssh user.signingkey $key.pub commit.gpgsign true tag.gpgsign true; do
    git config --file ~/.gitconfig.local --get $setting >/dev/null || git config --file ~/.gitconfig.local $setting $value
  done
fi

# The first clone can be over https (public repo, no key needed yet); switch
# it to ssh now that GitHub knows your key
origin="$(git -C "${0:A:h}" remote get-url origin)"
if [[ "$origin" == https://github.com/* ]]; then
  git -C "${0:A:h}" remote set-url origin "git@github.com:${${origin#https://github.com/}%.git}.git"
fi

# Remove outdated versions from the cellar
brew cleanup

# Set Homebrew's installed location
HOMEBREW_PREFIX=$(brew --prefix)

# # Switch to using brew-installed bash as default shell
# if ! fgrep -q "${HOMEBREW_PREFIX}/bin/bash" /etc/shells; then
#   echo "${HOMEBREW_PREFIX}/bin/bash" | sudo tee -a /etc/shells;
#   chsh -s "${HOMEBREW_PREFIX}/bin/bash";
# fi;

# Switch to using brew-installed zsh as default shell
if ! fgrep -q "${HOMEBREW_PREFIX}/bin/zsh" /etc/shells; then
  echo "${HOMEBREW_PREFIX}/bin/zsh" | sudo tee -a /etc/shells;
  chsh -s "${HOMEBREW_PREFIX}/bin/zsh";
fi;

# Install Oh-My-Zsh (skipped on re-runs); --keep-zshrc preserves the ~/.zshrc from 01-bootstrap.sh
if [[ ! -d ~/.oh-my-zsh ]]; then
  sh -c "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)" "" --unattended --keep-zshrc
fi
ZSH_CUSTOM="${ZSH_CUSTOM:-$HOME/.oh-my-zsh/custom}"

# Install Spaceship theme for Oh-My-Zsh
[[ -d "$ZSH_CUSTOM/themes/spaceship-prompt" ]] || git clone https://github.com/spaceship-prompt/spaceship-prompt.git "$ZSH_CUSTOM/themes/spaceship-prompt" --depth=1
ln -sf "$ZSH_CUSTOM/themes/spaceship-prompt/spaceship.zsh-theme" "$ZSH_CUSTOM/themes/spaceship.zsh-theme"

# Install zsh syntax highlighting for Oh-My-Zsh
[[ -d "$ZSH_CUSTOM/plugins/zsh-syntax-highlighting" ]] || git clone https://github.com/zsh-users/zsh-syntax-highlighting.git "$ZSH_CUSTOM/plugins/zsh-syntax-highlighting"

# Install zsh autosuggestions for Oh-My-Zsh
[[ -d "$ZSH_CUSTOM/plugins/zsh-autosuggestions" ]] || git clone https://github.com/zsh-users/zsh-autosuggestions "$ZSH_CUSTOM/plugins/zsh-autosuggestions"

source ~/.zshrc

# Some apps finish installing only when first opened: macOS registers an
# app's extensions (Quick Look previews, Safari extensions) on first launch.
# Open, in the background, each app whose extensions aren't registered yet.
registered="$(pluginkit -m -A -v 2>/dev/null)"
[[ -z "${CI}" ]] && for app in /Applications/*.app(N); do
  [[ -n "$(print -l "$app"/Contents/PlugIns/*.appex(N))" ]] || continue
  grep -qF "$app/" <<<"$registered" && continue
  echo "Opening ${app:t:r} once so macOS registers its extensions"
  open -g "$app"
done

# Most often an app failed because macOS blocked the terminal from changing
# /Applications. The permission applies only after the terminal restarts.
if $bundle_failed; then
  print -P "%F{yellow}Some Brewfile entries didn't install. If macOS said your terminal was prevented from modifying apps, allow it in System Settings → Privacy & Security → App Management, quit and reopen the terminal, and re-run ./02-brew.sh.%f"
fi
