# dave_nix

Personal macOS development environment for Apple Silicon, managed
declaratively with Nix Flakes, nix-darwin, and home-manager.

## Bootstrap a New Machine

### 1. Install Nix

Using the Determinate Systems installer (enables flakes by default):

```bash
curl --proto '=https' --tlsv1.2 -sSf -L \
  https://install.determinate.systems/nix | sh -s -- install
```

### 2. Install Homebrew

nix-darwin manages Homebrew packages declaratively but does not install
Homebrew itself:

```bash
/bin/bash -c "$(curl -fsSL \
  https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
```

### 3. Create your `private.nix`

This flake reads per-machine PII (your macOS short username, git
identity) from a file outside the repo:

```
~/.config/dave_nix/private.nix
```

See [`private.nix.example`](./private.nix.example) for the schema.
Create the file however you like — paste contents from a 1Password
Secure Note (web UI works fine on a fresh machine), AirDrop from
another box, or just type it in. It's only a few fields.

```bash
mkdir -p ~/.config/dave_nix
$EDITOR ~/.config/dave_nix/private.nix
```

After the first build, the `danix-switch` helper will auto-copy the
template into place if the file is ever missing.

### 4. Build and Apply

No need to clone the repo. Nix fetches it directly. `--impure` is
required because the flake reads `~/.config/dave_nix/private.nix`:

```bash
nix run nix-darwin/nix-darwin-24.11#darwin-rebuild -- switch \
  --flake github:dh7892/dave_nix#default --impure
```

This single command installs all packages, configures the shell, deploys
dotfiles, sets macOS system preferences, and installs Homebrew casks.

### 5. Post-Setup

**Clone the repo** (for future config edits) to whatever path you set
as `repoPath` in `private.nix`. The default in `private.nix.example` is
`~/code/dave_nix`:

```bash
git clone git@github.com:dh7892/dave_nix.git ~/code/dave_nix
```

If you clone somewhere else, update `repoPath` in
`~/.config/dave_nix/private.nix` to match — the `danix-*` helpers
all read it from there.

**GitHub SSH key**: Auth to GitHub is intentionally *not* managed by
Nix — secrets don't belong in the world-readable Nix store, and each
machine should have its own key registered as a distinct device on
GitHub. Home-manager only configures the SSH *client* (keychain
integration + identity file path for `github.com`); the key itself is
generated manually, once per machine:

```bash
# Generate an ed25519 key for this machine
ssh-keygen -t ed25519 -C "dave@$(scutil --get LocalHostName)" \
  -f ~/.ssh/id_ed25519_github

# Add it to ssh-agent and store the passphrase in the macOS keychain
ssh-add --apple-use-keychain ~/.ssh/id_ed25519_github

# Copy the *public* key to the clipboard
pbcopy < ~/.ssh/id_ed25519_github.pub
```

Paste into github.com → Settings → SSH and GPG keys → New SSH key,
naming the entry after the machine. Verify with:

```bash
ssh -T git@github.com   # should greet you by username
```

The path `~/.ssh/id_ed25519_github` matches the `IdentityFile` declared
for `github.com` in `programs.ssh.matchBlocks` in
`modules/home-manager/default.nix` — if you change one, change the other.

**`gh` CLI login** (for PRs, issues, `gh repo create`, ...): separate
from the SSH setup above. Run once:

```bash
gh auth login   # pick GitHub.com → SSH → follow prompts
```

The OAuth token is stored in the macOS keychain.

**AWS CLI** (only if you use AWS on this machine): `awscli2` is
installed by home-manager, but credentials are per-machine and not
managed by Nix. For an IAM Identity Center (SSO) setup — typical for
work accounts — run once:

```bash
aws configure sso              # writes ~/.aws/config
aws sso login                  # re-run whenever the session expires
aws sts get-caller-identity    # sanity check
```

For a personal account with static IAM keys, use `aws configure`
instead and paste the access key / secret. Either way, nothing about
this lives in the repo.

**1Password secrets**: Install the 1Password desktop app, enable CLI
integration (Settings > Developer > "Integrate with CLI"), and sign in.
That's it — tools that need API keys (`pi`, `opencode`, ...) are wrapped
with `op run` and pull their keys from 1Password on every invocation. No
plaintext `~/.secrets.sh` step.

The `op run` wrapper uses `private.opAccount` from your
`~/.config/dave_nix/private.nix` to pick which 1Password account to
query. Make sure that field is set.

## Personal info / per-machine config

This repo is public, so it deliberately contains **no** personal
information — no real name, email, macOS username, or any other PII.
All such values live in a single per-machine file:

```
~/.config/dave_nix/private.nix
```

The flake imports it at evaluation time (which is why `--impure` is
required — see step 4 above) and threads the values into the relevant
modules. The schema is documented in
[`private.nix.example`](./private.nix.example).

**To add a new piece of personal/per-machine config:**

1. Add the field (with a placeholder) to `private.nix.example`.
2. Reference it from the relevant Nix module via the `private` arg
   (e.g. `private.fullName`, `private.email`).
3. Add the real value to your own `~/.config/dave_nix/private.nix`
   on every machine before the next `danix-switch`.

Never commit names, emails, usernames, hostnames, tokens, or similar
to any tracked file in this repo. Runtime credentials (API keys, etc.)
are a separate concern: tools that need them are wrapped with `op run`
so keys are fetched from 1Password on each invocation. The 1Password
references live in `~/.secrets.template` (managed by home-manager) and
the account shorthand comes from `private.opAccount`.

## Ongoing Use

| Command             | Description                                                              |
|---------------------|--------------------------------------------------------------------------|
| `danix`             | Launcher: `fzf` menu of the helpers below. `danix <sub>` runs `danix-<sub>` directly. |
| `danix-switch`      | Apply config changes from `private.repoPath`                             |
| `danix-up`          | Update all flake inputs and rebuild                                      |
| `danix-update`      | Agentic update of manually-pinned packages in the WRAPPED PACKAGES region |
| `danix-add`         | Agentic helper to make a free-form change to the flake (validates + commits; you run `danix-switch`). Optional CLI arg: `danix-add "install ripgrep-all"` |
| `danix-vim`         | Like `danix-add`, but scoped to the neovim (`./davim/`) subtree. Optional CLI arg: `danix-vim "add the oil.nvim plugin"` |
| `danix-ask`         | Read-only Q&A about your nix setup (what's installed, what keybindings exist, where something is configured). Optional CLI arg: `danix-ask "what's my telescope keybinding?"` |

The old names `nixswitch`, `nixup`, and `nixupdate-wrapped` survive as
deprecation shims that print a warning and call the new helpers. They
will be removed shortly.

## Notes

- **Platform**: Apple Silicon macOS only (`aarch64-darwin`)
- **Neovim**: Managed via nixvim, in the `./davim/` subtree of this repo (consumed as a `path:./davim` flake input). Edit it via `danix-vim`. Still usable standalone as `github:dh7892/dave_nix?dir=davim`.
- **Shells**: Zsh (primary, vi mode, auto-tmux) and Nushell
- **Repo location**: Set `private.repoPath` in `~/.config/dave_nix/private.nix` to wherever you cloned this repo; the shell aliases read it from there
