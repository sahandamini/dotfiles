# Dotfiles

Personal machine setup managed with chezmoi and mise.

## Bootstrap

Run the bootstrap script for your OS. The shell script detects the OS and runs
`scripts/linux.sh` or `scripts/darwin.sh`.

macOS and Linux (the Lima VM, WSL, servers; Ubuntu, Debian, or Arch):

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/sahandamini/dotfiles/main/scripts/bootstrap.sh)
```

Windows (PowerShell):

```powershell
irm https://raw.githubusercontent.com/sahandamini/dotfiles/main/scripts/bootstrap.ps1 | iex
```

The repo lives at `~/.local/share/chezmoi`, chezmoi's default source directory.
Chezmoi links `~/dotfiles` to it.

### Options

Run `bootstrap.sh --help` to list the options. In a terminal on Linux, setup
shows a checklist of steps:

- **Developer tools:** the mise tools in `mise-global/`.
- **Docker, Tailscale, Pitchfork, T3 Code.** On WSL, Docker is off by default,
  because Docker Desktop for Windows provides it.
- **Caddy**, only on the Lima VM. It serves the [app URLs](#app-urls).
- **WSL Windows PATH and automount off**, only on WSL and off by default.

`--with docker,tailscale,pitchfork,caddy,t3` picks the services without the
checklist. `--yes` never asks, and skips anything that needs a sign-in. Rerun
setup at any time; it installs only what is missing. On a machine that has the
dotfiles, setup does not pull them, so pull first:

```bash
git -C ~/.local/share/chezmoi pull --ff-only
~/.local/share/chezmoi/scripts/bootstrap.sh
```

Do this once on each Linux machine after a sync that changes the setup.
`dotfiles update` does not install system packages. The checklist leaves out
services that are ready. To apply a change to one of them, name it, for example
`--with caddy`.

### macOS

`scripts/darwin.sh` installs the Xcode command line tools and mise, runs
`mise install`, signs in to GitHub, and applies the dotfiles.

### Windows

Windows development runs in WSL. Run the Linux bootstrap inside WSL. WSL keeps
its default settings: NAT networking with DNS tunneling. The dotfiles manage no
`.wslconfig`, `/etc/wsl.conf`, or `/etc/hosts`.

Run `bootstrap.ps1` on Windows for the WezTerm config. It installs Git, mise,
and chezmoi on Windows, then applies only the files that Windows programs read:
`.ssh`, the WezTerm config, and `AGENTS.md`.

## Layout

| Path                                      | What it is                               |
| ----------------------------------------- | ---------------------------------------- |
| `scripts/bootstrap.sh`, `scripts/bootstrap.ps1` | entry points that fetch the source |
| `scripts/`                                | macOS and Linux machine setup            |
| `tests/`                                  | install test and script tests            |
| `home/`                                   | chezmoi source state for `$HOME`         |
| `home/.chezmoidata.toml`                  | shared data: app domain, Lima VM, themes |
| `mise-global/config.toml`                 | global mise settings and plugins         |
| `mise-global/conf.d/*.toml`               | global tools, grouped by purpose         |
| `mise-global/tasks/`                      | global mise tasks, such as `repo-prune`  |
| `nvim/nvim-pack-lock.json`                | nvim plugin versions for every machine   |

Change the terminal theme (Ghostty, WezTerm, nvim) in
`home/.chezmoidata.toml`.

## Commands

Run from the repo root:

```bash
mise run test                     # every test; needs Docker
mise run test:ubuntu              # install in a fresh Ubuntu container
mise run test:arch                # install in a fresh Arch container
mise run test:scripts             # pitchfork-register, dotfiles-update, host rules
```

Global (works from any directory):

```bash
mise run repo-prune               # remove merged worktrees and branches
mise run up-now claude            # upgrade a tool that came out today
```

## Staying current

Run `dotfiles update` on each machine. `dotfiles` alone opens the repo. The
update runs `~/.local/bin/dotfiles-update`, which does these steps in order:

1. Update mise (`mise self-update`).
2. Pull the repo and apply it (`chezmoi update`). This step also pulls the
   nvim plugin versions that other machines committed.
3. Install new tools and upgrade the rest (`mise install`, `mise up`).
4. Update T3 Code (`t3 update --yes`) on machines that run its service.
5. Update the nvim plugins (`vim.pack.update`).
   `~/.config/nvim/nvim-pack-lock.json` links to `nvim/nvim-pack-lock.json` in
   the repo, so nvim writes the new versions into the repo.
6. Check the plugins. Any `Error` or `E<number>:` line from a headless nvim
   start fails the check.
7. If the check passes and the plugin versions changed, commit only
   `nvim/nvim-pack-lock.json` as "Update nvim plugins" and push it.
8. If the check fails, restore the previous plugins and commit nothing. The
   script prints the error and exits with status 1.

The check catches plugins that fail at startup. It cannot catch a bug that
shows only when you use a feature. To roll back the plugins after such a bug:

```bash
git -C ~/.local/share/chezmoi log --oneline -- nvim/nvim-pack-lock.json
git -C ~/.local/share/chezmoi checkout <good-commit> -- nvim/nvim-pack-lock.json
nvim --headless '+lua vim.pack.update(nil, { force = true, target = "lockfile" })' +qa
```

Then commit the restored lockfile, so other machines get the rollback.

## Updating tools

`mise up` upgrades the tools on each machine. `minimum_release_age` keeps every
machine on releases that are at least a day old.

`~/.config/mise/config.toml` and `~/.config/mise/conf.d` link to
`mise-global/` in the repo. `mise use -g` and manual edits change the tracked
files, so commit them. `mise outdated --bump` lists pinned versions to bump.
The `mise-global/` directory sits outside the mise search paths, so mise does
not load it as a project config.

## Lima VM

Create the `devbox` instance from the managed template (Lima 2.2.0 or newer,
no host mounts, SSH on port 60022):

```bash
limactl create --name devbox ~/.config/lima/devbox.yaml -y
limactl start devbox
ssh devbox
```

Copy files between the Mac and the VM with `limactl copy`. Update the VM's
Tailscale address in `home/.chezmoidata.toml` if it changes.

## App URLs

Caddy on the VM serves `https://<name>.lab.sahandamini.dev` with a wildcard
Let's Encrypt certificate, and proxies to Pitchfork on port 9443. Caddy proves
domain control with a Porkbun DNS record, so it needs a Porkbun API key.

1. In Porkbun, add an A record `*.lab` that points to the VM's Tailscale IP.
2. In Porkbun, create an API key. Turn on API access for `sahandamini.dev` only.
3. Run the bootstrap on the VM and select Caddy. Setup asks for the two Porkbun
   keys and saves them in `~/.config/caddy-lab/env` (mode 600). They are in
   Bitwarden as "Porkbun API: sahandamini.dev (Caddy)".

To change the keys, edit that file on the VM, run
`sudo systemctl restart caddy-lab`, and update Bitwarden. Read the logs with
`journalctl -u caddy-lab -f`.

## Rebuild the VM

Use these steps when the VM breaks or you recreate it. They restore the state
that the dotfiles do not hold.

1. In the Tailscale admin console, delete the old `lima-devbox` machine.
   Otherwise the new VM gets the name `lima-devbox-1`.
2. Create and start `devbox` as in [Lima VM](#lima-vm). Then run the bootstrap
   on the VM and keep every step selected.
3. Open the Tailscale link when it appears, and sign in. Paste the two Porkbun
   keys from Bitwarden when setup asks.
4. A new VM has new SSH host keys. On the Mac, compare the fingerprint from
   `limactl shell devbox -- ssh-keygen -lf /etc/ssh/ssh_host_ed25519_key.pub`
   with the SSH warning. If they match, run `ssh-keygen -R lima-devbox`.
5. Run `tailscale ip -4` on the VM. If the address changed, update the `*.lab`
   A record in Porkbun and the address in `home/.chezmoidata.toml`.
6. Sign in on the VM: `gh auth login`, `claude`, `codex`, and
   `coderabbit auth login`.
7. Pair each device: `t3 pair --tailscale --tailscale-serve-port 8443`.
8. Clone the repos into `~/dev`.
9. Restore each project's `.env.local` values from Bitwarden. Old encrypted
   values do not decrypt, because each VM has its own varlock key.

## Updating from upstream

See [UPDATING.md](UPDATING.md) for the review, tool-selection, and sync process.
