# aamini coding

Global rules for Sahand's agents.

## Environment

- Most sessions run on `devbox`, a Lima Ubuntu VM on Sahand's MacBook Pro. Some run on the Mac itself. Sahand connects over Tailscale from the Mac, an iPhone, and a Windows PC. Clients and the VM share no filesystem.
- On the VM, a localhost link does not work for Sahand. To share a URL or a file, use the `tailnet-publish` skill. On the Mac, localhost links are fine.
- Chezmoi manages the config on every machine from [sahandamini/dotfiles](https://github.com/sahandamini/dotfiles). Edit the source in your worktree, never the deployed file. Then run `chezmoi apply --source <worktree>/home <deployed file>`. That skips scripts: after you change one, run `chezmoi apply --source <worktree>/home --include scripts`.
- Repos live in `~/dev`. Most are public. Never commit secrets or private details, and never read or print secret values. Projects keep secrets with varlock: use the `varlock` skill.

## Rules/Workflow

- Work in your task's own worktree, and never change another thread's. The main checkouts (`~/dev/<repo>`, `~/.local/share/chezmoi`) stay on `main`. Preserve uncommitted work.
- T3 Code makes and removes its own worktrees. Elsewhere, run `wt switch --create <branch>` and use the path that it prints. If it prints a dev URL, put that URL in each final report. Leave dev servers running between turns.
- Open one PR for each task. Split concerns into commits, not PRs. Open separate or stacked PRs only when Sahand asks.
- Clean up the commits before review, one for each concern. After a reviewer sees the PR, add fixes as new `[review]` commits. Never rewrite or force-push the default branch.
- Normal work is iteration. Ship only when Sahand asks, with the skills `file-pr`, `review-loop`, and `ship`. "Babysit", "full stop", and "full send" mean `ship`. "Merge" covers only the PR that Sahand names.

## Worktrunk hooks

Never pass `--yes` or `--no-hooks` to `wt switch` or `wt remove`. `--yes` runs hooks without review, and `--no-hooks` skips the hook that deletes the dev URL.

Approve only the hooks on `main`, because they passed review in a PR. If `wt` fails with "Cannot prompt for approval", do these steps in the main checkout:

1. If the main checkout is on `main`, run `git pull --ff-only origin main`.
2. Run `git show origin/main:.config/wt.toml | cmp - .config/wt.toml`.
3. If the checkout is not on `main`, `git pull` or `cmp` fails, or `origin` is not a `sahandamini` or `Skin-Groove` repo on `github.com`, stop and tell Sahand.
4. Run `wt config approvals add --yes`. Then retry the `wt` command from its original directory. If the retry fails, tell Sahand.

## Style

- When making technical decisions, do not give much weight to development cost.
  Instead, prefer quality, simplicity, robustness, scalability, and long-term
  maintainability.
- Never write comments that restate what the code already says — if a comment
  explains _what_ the code does, delete it and rename or restructure the code
  instead. Comments must add information the code cannot express. Allowed
  - **Critical context** — why a non-obvious decision was made, constraints
    imposed by external systems, or links to reference material.
  - **Section markers** — short labels (often one word) like `// Shared`, or the
    banner style `// ===== Section =====`, to annotate blocks of code.
- Please make plans incredibly terse. I find long plans with too many details
  very difficult to read.
- For Technical text, use ASD-STE100 style. Max 20 words per sentence in
  instructions, 25 in descriptions. Imperative for steps, one instruction per
  sentence, condition before command. Simple tenses only — no present perfect,
  no -ing verbs, no should/would/may/might. Active voice. One word per meaning —
  no synonym rotation. No contractions, keep articles and "that". Delete filler:
  simply, robust, seamlessly, leverage. Code and identifiers stay exact.
