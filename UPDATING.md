# Syncing upstream

Use this guide when the user asks to update this fork from
[aria-amini/dotfiles](https://github.com/aria-amini/dotfiles).

## Before editing

1. Read this guide. Inspect `origin`, `upstream`, Git status, and recent
   history.
2. If the upstream remote is missing, add it without tags. Upstream tags are old
   template releases.

   ```bash
   git remote add upstream https://github.com/aria-amini/dotfiles.git
   git config remote.upstream.tagOpt --no-tags
   ```

3. Fetch both remotes. List the commits in `<sync point>..upstream/main`. The
   sync point is the last synced upstream commit, named at the end of this
   guide.
4. Group upstream changes by tool and purpose. Compare them with `home/`,
   `scripts/`, `tests/`, and the root `mise.toml`.
5. Sort each change. Take upstream's choice by default, including deletions of
   skills, tools, and config. Skip a change only when an Exclude entry below
   covers it. Ask when a change conflicts with a Keep entry or a fork fix.
6. For each change that you ask about, give a short explanation and a
   recommendation. Wait for the answers.

A tool is not unused because its binary is absent. Inspect its config and use
first.

## Fork decisions

Upstream is the source of truth. Take its choices unless an entry below names a
difference. Add each new decision here; remove a decision when upstream adopts
the same choice.

Keep:

- The Lima VM `devbox` on the Mac, with no host mounts and
  `minimumLimaVersion: 2.2.0`: its template, the Mac SSH entries, the
  Lima check in `scripts/linux.sh`, and its `caddy` step. Upstream moved its home
  server to a dedicated Arch machine and removed Lima.
- WSL support: the `wsl` host kind, its ignore rules, the `wsl_interop` setup
  step, and the Docker Desktop default. Upstream removed WSL.
- The WezTerm config, templated from the theme data. WSL itself runs with
  defaults: no managed `.wslconfig`, `wsl.conf`, or `/etc/hosts`.
  `bootstrap.ps1` (native Windows chezmoi) owns the WezTerm config.
- Catppuccin Macchiato with no light/dark pair.
- Emacs key bindings in zsh (`bindkey -e`), not vi mode.
- Global Node 24, not 22. CodeRabbit CLI 1.0 needs Node 24.6 or later.
- The Worktrunk hook approval steps and dev URL reports in `home/AGENTS.md`,
  `repo-prune` without `--yes`, and the `pre-start` copy hook in
  `home/dot_config/worktrunk/config.toml`.
- `pitchfork-register` and its test. The Worktrunk hooks in the app repos call
  it. Upstream moved this into its app template.
- The CodeRabbit CLI check before each PR review request, in the `ship` skill.
- The `varlock` skill. Upstream removed it; every fork project uses varlock.
- No lazygit `Ctrl+-` key that opens yazi. When Sahand asks how the fork
  differs from upstream, mention this key so Sahand can reconsider it.
- `catppuccin/nvim` through `lua/theme.lua.tmpl`. Neovim's built-in catppuccin
  has no Macchiato.
- nvim plugin versions in `nvim/nvim-pack-lock.json` at the repo root, linked
  into `~/.config/nvim`. `dotfiles update` updates the plugins, checks that nvim
  starts, and commits only the lockfile. Upstream manages the lockfile as a
  plain file, which prompts a chezmoi conflict after each update.
- Caddy for `*.lab.sahandamini.dev` with the Porkbun DNS plugin, as its own
  Lima-only `caddy` step in `scripts/linux.sh`. It runs as the login user.
  Upstream's separate account adds little here, because agents on the VM have
  passwordless sudo.
- Two small changes to the messages in `scripts/linux.sh`: `sign_in_notes` also
  covers Claude, Codex, and CodeRabbit, and a step that warned gets no `✓`.
- The fork's `[proxy]` and `[vm]` values in `home/.chezmoidata.toml`.
- Repos in `~/dev`, not only `~/apps`: `trusted_config_paths` and `repo-prune`.
- The Python tests in `tests/`, run by `mise run test:scripts`.
- The Style section in `home/AGENTS.md`. Upstream removed its code and writing
  rules.
- The fork's Claude auto mode environment text in `home/dot_claude/settings.json`.

Exclude:

- Jujutsu and everything built on it.
- The T3 Code fork runtime: `T3_FORK_*`, `switch_t3_to_fork`, `t3-update`, the
  Python `t3` launcher, and the `T3_VERSION` pin. Install the official release,
  unpinned: an old pin once left a launcher that newer releases reject.
- tmux, sesh, Workmux, herdr, opencode, pi, and gh-dash.
- playwriter, lavish-axi, and open-code-review.
- The Microsoft work setup and Azure tools.
- The Sentry CLI. Skin Groove sends no analytics or error data, and no other
  project uses Sentry.
- `get-url`. The fork template writes no `.env.workspace.local`.
- The `career-ops-scan` job scanner.
- Upstream's personal infrastructure: the home server and Omarchy setup
  (`omarchy` template, Omarchy nvim and skills-folder scripts, agent browser
  services), Cloudflare DNS and its tools (`cf`, `wrangler`, `caddy-cf` and
  its Go build), the Cloudflare Caddy (`caddy-start`, `caddy-health`, the
  Pitchfork `tls` daemon, `tests/test_tls.py`), the about-me skill, OpenBao,
  the toolkit and infra repos, the Hermes research, upstream's encrypted
  credentials and age key, and identity.

## Fork fixes

These fix upstream bugs. Do not let a sync undo them.

- Login shell: use `/usr/bin/zsh`, never `command -v zsh`. A zsh under `$HOME`
  disappears with its tool, and sshd then rejects every login.
- Claude skills: keep `run_after_link-claude-skills.sh`, which links each skill
  into `~/.claude/skills` by name. Do not take upstream's single
  `~/.claude/skills` → `~/.agents/skills` link or its
  `run_before_claude_skills_folder` script. Claude Code keeps its
  account-synced skills in `~/.claude/skills/synced`; a folder link would move
  them into `~/.agents/skills`, where other agents load them.
- mise GitHub token: keep `credential_command = "gh auth token"` under
  `[settings.github]`. gh keeps its token in the keychain, where mise cannot
  read it.
- Caddy DNS challenge: keep `resolvers 1.1.1.1 8.8.8.8`. Lima's resolver and
  MagicDNS return no SOA records.

## Sync

1. Preserve uncommitted work and personal settings.
2. Take every applicable upstream change, not only tool changes.
3. Adapt upstream changes to the chezmoi layout under `home/`.
4. Keep excluded tools out of tool lists, lockfiles, templates, shell setup,
   and installers.
5. Update README and setup steps when commands or layout change.
6. Review the full diff for dropped settings, stale references, broken paths,
   and secrets.
7. Run `mise run test`, `mise x shellcheck -- shellcheck` on the
   changed scripts, and
   `git diff --check`. For a setup change, run the bootstrap in a scratch Lima
   VM. Run `chezmoi apply --dry-run` on the Mac and on the VM.
8. Show a short change summary and the test results.
9. Commit and push to `origin` only when the user asks. Never push to
   `upstream`.
10. Change the sync point below to the upstream commit that you synced.
    `main` requires linear history, so do not record the sync with a merge
    commit.

Do not replace the chezmoi layout with a blind merge or tree copy.

Last synced upstream commit: `7c9e458` (2026-12-22).
