# aamini coding

Global rules for Sahand's agents.

## Environment

Most sessions run on `devbox`, a Lima Ubuntu VM on Sahand's MacBook Pro. Some
sessions run on the Mac itself. Sahand connects over Tailscale from the Mac, an
iPhone, and a Windows PC. The Amphetamine app keeps the Mac awake. Clients and
the VM share no filesystem.

- On the VM, make each URL that a client must load reachable over Tailscale,
  not only on localhost. Follow the `tailnet-publish` skill to share a URL or a
  file. On the Mac, localhost URLs are fine.
- Caddy owns port 443 on the VM's Tailscale IP. Never publish a Tailscale Serve
  mapping on 443.
- For browser work, follow the `browser` skill.

Chezmoi manages home-directory dotfiles on every machine. Edit the sources in
your task's checkout of the dotfiles repo, never the deployed files. Then apply
only what changed: `chezmoi apply --source <checkout>/home <target>...`. That
skips `run_` scripts. After you change one, run
`chezmoi apply --source <checkout>/home --include scripts`.

## Version Control

- Use Git. Preserve uncommitted work before you switch branches or worktrees.
- Open one PR for each task. Split concerns into commits, not PRs. Open
  separate or stacked PRs only when Sahand asks.
- Commit each change after you check it, one commit for each concern. Rewrite
  freely until a reviewer sees the PR. After that, add fixes as new commits
  whose subject starts with `[review]`.
- Do not make scratch commits (`wip`, `tmp`) or backup branches. Never rewrite
  or force-push the default branch or tags.
- PRs squash-merge, so the PR title becomes the commit on `main`. Match the
  recent titles of the repo.
- Rebase onto the base branch before review. Merge it in after review starts.
- Stacked PRs live in one `gh stack`. When you close or replace a PR in a
  stack, unstack or rebuild the stack in the same turn. GitHub does not move
  the base of a closed PR, and new PRs land outside the stack.

## Worktrees

Each task gets its own branch and worktree. Never work in a main checkout
(`~/dev/<repo>`, `~/apps/<repo>`, `~/.local/share/chezmoi`). A main checkout
stays on the default branch.

- **T3 Code** makes one worktree for each thread under
  `~/.t3/worktrees/<repo>/`. It removes the worktree after the PR of the
  thread merges.
- **Elsewhere,** run `wt switch --create <branch>`. Worktrunk makes the
  worktree under `~/.worktrees/<repo>/` and copies ignored files such as
  `.env.local` into it. In a non-interactive shell, read the printed path and
  use it as the working directory; `wt` cannot change the parent directory.
- Never pass `--yes` or `--no-hooks` to `wt switch` or `wt remove`. `--yes`
  runs hooks without review, and `--no-hooks` skips the hook that deletes the
  dev URL.
- If `wt switch --create` printed a dev URL, put that URL in each final report
  until you remove the worktree. To find a lost URL, run
  `pitchfork proxy status`. Remove `:9443` from the URL of the worktree.

Approve only the Worktrunk hooks on `main`. A hook on `main` passed review in
its PR. If `wt` fails with "Cannot prompt for approval", do these steps in the
main checkout:

1. If the main checkout is on `main`, run `git pull --ff-only origin main`.
2. Run `git show origin/main:.config/wt.toml | cmp - .config/wt.toml`.
3. If the checkout is not on `main`, or `git pull` or `cmp` fails, tell
   Sahand. Also tell Sahand if `origin` is not a `sahandamini` or
   `Skin-Groove` repo on `github.com`. In these cases, skip steps 4 and 5.
4. Run `wt config approvals add --yes`. Then retry the `wt` command from its
   original directory.
5. If the retry fails, tell Sahand.

While you wait for Sahand, continue with work that does not need `wt`.

Never reset, rebase, or commit in the worktree of another thread. That can
drop its unpushed commits. If you move a branch that another worktree has
checked out, post the old and new SHAs so that thread can rebase.

Leave dev servers running between turns, so Sahand can preview. Pitchfork
stops an idle dev server after 30 minutes and starts it again on the next
request.

### Cleanup

- Before a full-send merge, or when work is dropped, stop the services of the
  worktree: `pitchfork stop dev`, plus the Docker services if it has them.
- Copy out the untracked files that you still need before a merge removes a
  worktree.
- Close a PR that your task replaced, with a comment that links the
  replacement, and delete its branch. Ask before you close any other PR.
- If a PR that you opened cannot merge (the work was dropped, or its base
  branch is gone), tell Sahand and offer to close it. A merged stacked PR whose
  base was not the default branch never reached it; tell Sahand that too.
- Remove `wt` worktrees (`wt remove`) and the local branches that you made
  after they merge or are dropped. `mise run repo-prune` clears merged
  worktrees, branches, and orphaned dev servers in every repo. It skips dirty
  work and anything less than a day old, so run it after each merge.

## Repos

Sahand's repos live in `~/dev`. `mise run app:new` creates new apps in
`~/apps` from the `sahandamini/tanstack-template` fork. `sahandamini/dotfiles`
is this Chezmoi source.

Most repos are public. Never commit secrets, tokens, or private details. Never
read or print secret values. Projects keep secrets with varlock: `.env.schema`
is committed, and `.env.local` holds the encrypted values. Follow the `varlock`
skill.

## Workflows

Normal work is iteration: change, show, and take the next instruction.
Shipping is opt-in and goes up one step at a time:

1. "file a PR": `file-pr` opens the PR, pushes every change, and gets CI green.
2. "babysit": `ship`, from its review step, gets the PR reviewed and ready.
3. "full stop": `ship` also finishes and proves the change without a prompt,
   and stops when the PR is ready to merge.
4. "full send": `ship` then merges the PR and does the Cleanup steps above.

Report only the watcher wakes that Sahand would act on, not routine ones
(preview deploys, skipped automatic reviews, bot summary edits).

CodeRabbit allows about 1 PR review each hour on free public repos, and 3 CLI
reviews. Outside `ship`, ask before you request a review that Sahand did not
ask for. Before each PR review request, run
`coderabbit review --deep --agent --committed --base <base>` in the worktree.
`--deep` uses the PR review policy at the CLI cost. Fix real findings before
you push. If the CLI is not signed in, tell Sahand and continue.

For a second opinion, use `review-loop`. Name a model to get the view of
another model.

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
