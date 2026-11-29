# Matt's dotfiles

This repo borrows heavily from Mathias Bynens's [dotfiles](https://github.com/mathiasbynens/dotfiles/) and Dries Vints's [dotfiles](https://github.com/driesvints/dotfiles).

This also includes `tmux` files from [this repo](https://github.com/gpakosz/.tmux).

## Layout

- `home/` mirrors `$HOME` — every file and directory in here gets rsync'd on top of your home directory by `01-bootstrap.sh`. Edit files here, not in `~`, then re-run `01-bootstrap.sh` to apply the change.
- `home/.local/bin/` holds small command-line tools; `~/.local/bin` is on `PATH` (`home/.exports`). `codex-usage status` shows Codex plan usage and reset credits (`--json` for raw, `--hint` for one line in hintline's format); `codex-usage reset --yes` spends a reset credit. It needs `codex` installed and logged in.
- The numbered scripts at the repo root set up a machine, in order (see below). They mutate the machine (installs, macOS `defaults write`, moving files into `$HOME`) — only run them deliberately.
- `Brewfile.common` / `Brewfile.personal` / `Brewfile.work` are Homebrew bundles: common is always installed, and either personal or work is layered on top depending on the machine.
- `init/` holds terminal color themes (`.terminal` files, an `.itermcolors` file) and saved app settings (`com.if.Amphetamine.plist`) that `03-macos.sh` applies; `init/` is not mirrored to `$HOME`.

## Installation

**Warning:** If you want to give these dotfiles a try, you should first fork this repository, review the code, and remove things you don't want or need. Don't blindly use my settings unless you know what that entails. Use at your own risk!

### Quick instructions overview

1. Update macOS to the latest version
1. Install the Xcode command line developer tools (required for `git`): `xcode-select --install`
1. Clone this repo over https (no SSH key needed yet; `02-brew.sh` switches it to ssh later)
   1. `mkdir -p ~/github/warmlogic`
   1. `cd ~/github/warmlogic/`
   1. `git clone https://github.com/warmlogic/dotfiles.git`
   1. `cd ~/github/warmlogic/dotfiles/`
1. Run `01-bootstrap.sh` to copy `home/` into `$HOME` (first run asks for your git name and email)
1. If installing Mac App Store apps with Brew, sign in to the Mac App Store
1. Ensure the Brewfiles include only the programs you want to install
   1. Run `02-brew.sh` to install apps (add `--work` on a work machine to layer `Brewfile.work` instead of `Brewfile.personal`). It also sets up your SSH key: it creates `~/.ssh/id_ed25519` if you have none and asks you to choose a passphrase (save it in your password manager), stores the passphrase in the Keychain, signs you in to GitHub with `gh`, and uploads the key for both git over ssh and commit signing. Then it installs the `gh` extensions listed in `gh-extensions`. See [SSH key](#ssh-key). It ends by opening, in the background, any app whose extensions macOS hasn't registered yet (Quick Look previewers like QLMarkdown, for example), since macOS registers them only when the app first opens. If macOS says your terminal was prevented from modifying apps, allow it under System Settings → Privacy & Security → App Management, quit and reopen the terminal, and re-run `02-brew.sh`: installing or updating apps in `/Applications` needs it, and warnings like a Mac App Store app failing to write its receipt come from it.
1. Run `03-macos.sh` to set up macOS preferences (add `--work` on a work machine)
1. Restart your computer
1. Run `04-python.sh` to set up Python via `uv`
1. Run `05-agents.sh` to install Claude Code, Codex, roborev and gstack, restore their private config, and install every Claude plugin it declares: see [Claude Code and Codex config](#claude-code-and-codex-config). Run it before first launching Claude Code or Codex
1. Run `./check.sh` (add `--work` on a work machine) to confirm every step finished; it's read-only and safe to run any time
1. Sign in to and set up apps: see [App sign-in checklist](#app-sign-in-checklist)
1. [Set up "Open in Safari or Chrome URL in Other Browser AppleScript + Automator Workflow](https://gist.github.com/warmlogic/e6b2f30640b4c5de2077373fb53f6df3)

More details below.

### App sign-in checklist

Apps from the Brewfiles that need an account, license, or one-time enabling. Apps not listed work without setup.

All machines:

- [ ] 1Password (do this first; most other sign-ins come from it)
- [ ] Safari → Settings → Extensions: enable Wipr 2
- [ ] Safari → Settings → Advanced: turn on "Show full website address", "Press Tab to highlight each item on a webpage", and "Show features for web developers"
- [ ] Safari → Settings → General: turn off "Open 'safe' files after downloading"
- [ ] Google Chrome
- [ ] Slack
- [ ] Claude
  - [ ] GitHub MCP for Claude Code: run `claude-setup-github-mcp` (see [GitHub MCP for Claude Code](#github-mcp-for-claude-code))
- [ ] ChatGPT
- [ ] Docker Desktop: accept the license, and sign in if your company pays for it
- [ ] Zoom
- [ ] Spotify
- [ ] VS Code: Accounts (bottom left) → Backup and Sync Settings…, and sign in with GitHub
- [ ] Cursor: sign in; to bring over VS Code's setup, Cursor Settings → General → import from VS Code
- [ ] Little Snitch Mini (approve its network extension)
- [ ] MonitorControl (grant Accessibility)

Work (`Brewfile.work`):

- [ ] AWS, ECR and EKS: fill in the AWS variables in `~/.exports.local`, then run `aws-setup-gsts` (see [AWS, ECR and EKS credentials](#aws-ecr-and-eks-credentials-work))
- [ ] Loom
- [ ] Postman

Personal (`Brewfile.personal`):

- [ ] Ableton Live Lite
- [ ] Loopback (license)
- [ ] Steam
- [ ] Amazon Kindle
- [ ] Infuse: restore your Infuse Pro purchase, and share your media from this Mac; see [Infuse](#infuse-personal)

### Using Git and the bootstrap script

Clone the repository wherever you want (I keep it in `~/github/warmlogic/dotfiles`). The bootstrapper script (`01-bootstrap.sh`) will pull in the latest version and rsync everything under `home/` into your home folder. Any file it replaces is first copied to `~/.dotfiles-backup/<time>/` (bootstrap says where), so re-running is always safe. An app's edit to a file `home/` provides (an installer appending a PATH line) gets replaced but stays in that backup; copy it into `home/` or `~/.exports.local` to keep it.

`cd` into your local `dotfiles` repository, and start the installation:

```sh
source 01-bootstrap.sh
```

### Personal settings (`~/.exports.local`)

This repo is public, so personal values (PATH additions, account emails, SSO URLs) don't go in `home/`. They go in `~/.exports.local`, which `01-bootstrap.sh` creates once from `exports.local.template` and then never touches. Uncomment and fill in what you need. It's sourced right after `~/.exports`, so it can also override anything there. The git equivalent is `~/.gitconfig.local` (next section).

Don't edit `~/.exports` (or any other file `home/` provides) directly: the next bootstrap overwrites the edit (keeping a backup), and `check.sh` reports the difference.

### Git identity

Git `user.name` and `user.email` aren't in this repo. `home/.gitconfig` includes `~/.gitconfig.local`, which `01-bootstrap.sh` creates on first run by asking for both (pressing Enter keeps any identity the machine already has). After that it's left alone; edit it with `git config --file ~/.gitconfig.local user.email you@example.com`.

### SSH key

One key, `~/.ssh/id_ed25519`, is used both for git over ssh and for signing commits (so they show as Verified on GitHub). `02-brew.sh` sets it all up, and each step is skipped when it's already done, so re-running it is safe and fixes whatever is missing:

1. If `~/.ssh/id_ed25519` doesn't exist, creates it with `ssh-keygen` and asks for a passphrase. **Save the passphrase in your password manager**: you need it again if the Keychain ever loses it, and it can't be recovered.
2. Signs you in to GitHub with `gh` (skipping `gh`'s own key prompt) and uploads the public key twice, as an authentication key and as a signing key, titled with the computer name. It warns about any older keys with the same title, left from a key you replaced.
3. Connects to GitHub over ssh without the agent, which works only if ssh can read the passphrase from the Keychain. If it can't, runs `ssh-add --apple-use-keychain`, which asks for the passphrase once more and stores it, then connects again. You don't type it again after this. Connecting also records GitHub's host key, so later clones don't ask. Keychain Access lists the passphrase as `SSH: /Users/<you>/.ssh/id_ed25519`; the `security` command can't find these items, so don't use it to check.
4. Points `~/.gitconfig.local` at the key for signing (`gpg.format ssh`). Only settings that aren't set yet are written, so turning signing off survives re-runs.

The Keychain side comes from `home/.ssh/config.d/dotfiles`, which turns on `UseKeychain` and `AddKeysToAgent` (bootstrap adds an `Include` for it to the top of `~/.ssh/config`, which otherwise stays yours, so hosts that tools like the AWS Toolkit add there survive re-runs), and `home/.zprofile` loads the key into the agent at login so commit signing works too.

To replace the key (say you lost the passphrase): delete `~/.ssh/id_ed25519*`, delete both of its entries at https://github.com/settings/keys, and re-run `02-brew.sh`. To change the passphrase while keeping the key: `ssh-keygen -p -f ~/.ssh/id_ed25519`, then `ssh-add --apple-use-keychain ~/.ssh/id_ed25519`.

### GitHub access

- **ssh** (`git@github.com:` remotes) uses your SSH key; see [SSH key](#ssh-key). On a network that blocks port 22, prefix the command with `git443` (e.g. `git443 pull`, defined in `home/.functions`) to reach GitHub's ssh on port 443 instead.
- **https** (`https://github.com/` URLs, e.g. private git gems in a Gemfile) uses your `gh` login: `home/.gitconfig` sets `gh` as the credential helper for GitHub.

### Install Homebrew formulae

When setting up a new Mac, you may want to install some common [Homebrew](http://brew.sh/) formulae. This installs the Xcode command line developer tools, Homebrew, `Brewfile.common`, and then either `Brewfile.personal` or `Brewfile.work`.

```sh
./02-brew.sh          # personal machine
./02-brew.sh --work    # work machine
```

**One owner per tool:** each tool is installed either by a Brewfile or by its own installer in a numbered script, never both. A self-updating tool installed through brew gets re-downloaded every `brew upgrade`, fighting its own updater. `uv` is the current example: it's installed by `04-python.sh` via its official installer, not by any Brewfile, so `uv self update` stays in charge of its own version. Casks for self-updating apps (Docker Desktop, Claude, ChatGPT) are fine in a Brewfile: Homebrew marks them `auto_updates`, and `brew upgrade` leaves them alone unless you pass `--greedy`.

### Set macOS Preferences

When setting up a new Mac, you may want to set some sensible macOS defaults:

```sh
./03-macos.sh
```

It also maps Caps Lock to Control for each keyboard connected at the time (macOS stores this per keyboard; re-run it after connecting a new external one).

### Python setup

Python is managed with [`uv`](https://docs.astral.sh/uv/) (installed by `04-python.sh` via its own installer, see the "One owner per tool" note above):

- `uv tool install <name>` for global CLIs (ruff, pre-commit, ipython, jupyterlab)
- `~/.venvs/<name>` for ad-hoc, throwaway environments — activate with the `workon` shell function (e.g. `workon scratch`), defined in `home/.functions`
- `uv run` inside a project directory for project-scoped dependencies

The oh-my-zsh `uv` plugin (enabled in `home/.zshrc`) provides completions and short aliases (e.g. `uvr` = `uv run`); `workon <name>` activates ad-hoc venvs.

```sh
./04-python.sh
```

### Claude Code and Codex config

`~/.claude` and `~/.codex` config (CLAUDE.md, rules, settings, hooks, Codex `config.base.toml`) lives in the private repo [warmlogic/dotfiles-private](https://github.com/warmlogic/dotfiles-private). It's a bare repo whose work tree is `$HOME`, so the live files are the tracked files: an edit to `~/.claude/CLAUDE.md` shows up in `git status` with no copying and no symlinks. The `dfp` alias in `home/.aliases` is plain git pointed at that repo; `~/.config/dotfiles-private/allowlist` lists what's tracked, and everything else in `$HOME` is ignored.

`05-agents.sh` restores it on a new machine, before Claude Code or Codex first runs: it clones the bare repo to `~/.dotfiles-private`, copies every tracked file already in `$HOME` (including `~/.exports.local` and `~/.gitconfig.local`) to `~/.dotfiles-private-backup-<time>`, and checks the tracked files out over them. If Claude Code or Codex already ran, quit it first. Adding a marketplace, here or later, drops its `autoUpdate` flag from `settings.json`; `dfp diff` shows it, to restore by hand (`dfp checkout ~/.claude/settings.json` restores the flags and also undoes any other uncommitted edits to that file).

Day to day it's plain git:

- `dfp status` shows what you changed; `dfp diff` shows how.
- `dfp add -u && dfp commit -m "..." && dfp push` saves your edits; `dfp pull` brings in another machine's.
- To track a new file, add a `!` line for it to the allowlist, then `dfp add` it.

Credentials, transcripts, plugin caches, and Claude's auto-memory are deliberately untracked; the private repo's README has the rest.

Plugins are declared in `~/.claude/settings.json`, and `claude-sync-plugins` makes the machine match it: it adds each marketplace under `extraKnownMarketplaces` and installs each plugin under `enabledPlugins`, including ones set to `false`, which stay disabled. Claude Code on its own fetches only some of them. `05-agents.sh` runs it once on a new machine; run it yourself after a `dfp pull` that brings new plugins. `claude-sync-plugins --check` (and `check.sh`) shows what's missing. `codex-sync-rules` mirrors Claude's `ask` and `deny` Bash rules into `~/.codex/rules/claude-mirror.rules` so Codex prompts for and refuses the same commands; re-run it after editing those rules or after a pull.

### GitHub MCP for Claude Code

Claude Code signs in to GitHub's hosted MCP server with OAuth, so no token sits in an environment variable and it works whether Claude Code starts from a shell, the desktop app, or an IDE. GitHub doesn't let apps register themselves, so it uses an OAuth app of your own:

1. Once: create an OAuth app (GitHub → Settings → Developer settings → OAuth Apps → New OAuth App) with homepage `https://github.com` and redirect URI `http://localhost:33418/callback`, and generate a client secret.
2. Per machine: put the secret in the Keychain with `security add-generic-password -a "$USER" -s claude-github-mcp -w` (it prompts), set `GITHUB_MCP_CLIENT_ID` in `~/.exports.local`, open a new shell, and run `claude-setup-github-mcp`. It turns off the `github` plugin, whose server needs a token in the environment, and adds a `github` MCP server for your user.
3. In Claude Code: `/mcp` → `github` → Authenticate, and approve in the browser. Then try it on a private repo of an organization you belong to: an organization that restricts OAuth apps hides its private repos until an owner approves the app (request it under GitHub → Settings → Applications).

Re-running `claude-setup-github-mcp` replaces the server, for a new client ID or callback port (`GITHUB_MCP_CALLBACK_PORT`, which must match the app's redirect URI).

### Infuse (personal)

Infuse on other devices (Apple TV, iPhone, iPad) plays media from this Mac over macOS File Sharing ([Firecore's guide](https://support.firecore.com/hc/en-us/articles/18674431299991-Enabling-File-Sharing)):

1. System Settings → General → Sharing: turn on File Sharing.
2. Click its ⓘ button and add your media folders or disks under Shared Folders. Choose Read & Write if you want to delete files from Infuse, Read Only if not.
3. Click Options and turn on Windows File Sharing for your user (Infuse needs it). macOS asks for your password.
4. In Infuse: Settings (gear) → Add Files → pick this Mac under Available Shares, and sign in with your Mac username and password. If the Mac isn't listed, choose Other… and enter its `.local` name or IP address.

An Apple Account password doesn't work for this. If you sign in to this Mac with one, make a Standard user for sharing and add it to each shared folder. If playback stutters, edit the share in Infuse and try another SMB Version.

### AWS, ECR and EKS credentials (work)

AWS credentials come from your Google Workspace account through its SAML app, so nothing needs to run before using AWS. The default AWS profile gets them from [gsts](https://github.com/ruimarinho/gsts) on demand. Docker's ECR credential helper and kubectl's EKS token both ride on that profile.

| Command                   | When                              | What it does                                                                                                                     |
| ------------------------- | --------------------------------- | -------------------------------------------------------------------------------------------------------------------------------- |
| `aws-setup-gsts`          | once, or to repair or switch back | Signs in, points the default profile at gsts, removes static keys that would override it, then runs `aws-setup-ecr-eks`          |
| `aws-setup-ecr-eks`       | once; again for a new EKS cluster | Points Docker at the ECR credential helper; adds every EKS cluster you can list to `~/.kube/config`, keeping the current context |
| `aws-login-chrome`        | each session, as a fallback       | Gets credentials through Chrome and the samltoawsstskeys extension and writes them to `~/.aws/credentials`                       |
| `aws-login-chrome-manual` | when that automation fails        | Moves a credentials file you downloaded with the extension by hand into place                                                    |

Setup: fill in `AWS_GOOGLE_IDP_ID` and `AWS_GOOGLE_SP_ID` in `~/.exports.local` (the `idpid=` and `spid=` values of the SAML app's SSO URL), plus the optional variables in `exports.local.template`, then run `aws-setup-gsts`. It needs `jq`, which ships with macOS 15+, and `docker-credential-ecr-login` from `Brewfile.work` (Docker Desktop does not ship it).

Over time: AWS credentials last about 12 hours, and gsts renews them silently while its Google session lasts. When that expires, the next AWS call opens gsts's own Chromium window for a Google sign-in; your browsers aren't involved.

The Chrome fallback needs Chrome itself (not just a Google web session) signed in to your work account, with the samltoawsstskeys extension installed in that profile, `AWS_GOOGLE_SAML_ACCOUNT_EMAIL` and `AWS_GOOGLE_SAML_DOWNLOAD_FILE` set in `~/.exports.local`, and `aws-setup-ecr-eks` run once. Whichever of `aws-setup-gsts` and `aws-login-chrome` ran last decides how AWS authenticates. Chrome's keys take precedence over gsts and keep failing once they expire, so run `aws-setup-gsts` to switch back.

### Additional setup

#### Lock Screen

- Set recovery info message: System Preferences -> Security and Privacy -> General -> Show a message when the screen is locked
  - Hi! I belong to `$NAME`. If I'm lost and you find me, please contact `$NAME` at `$CONTACT_INFO`

#### Calendar

- Add accounts with your calendars to Internet Accounts (System Preferences)
- Itsycal format: `h:mm a`, show day

#### Terminal themes

- `init/` holds `.terminal` and `.itermcolors` files. `03-macos.sh` installs the `.terminal` themes into Terminal.app; iTerm2/Ghostty themes need to be imported manually.

#### Safari Extensions

- Installed via the Brewfiles

## Feedback

Suggestions/improvements [welcome](https://github.com/warmlogic/dotfiles/issues)!
