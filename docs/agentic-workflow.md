# Agentic Development Workflow

How I work with coding agents (OpenCode) without lowering the quality bar. This document is for me, not for the agent:
it is not loaded into agent context. Agent behavior lives in [`AGENTS.md`](../opencode/.config/opencode/AGENTS.md).

## 1. Mental model

- I am the tech lead. The agent is a fast mid-level developer with **no memory, no accountability, and a bias toward
  "looks done"**.
- Solve the actual problem with the simplest design that meets the requirements. Make trade-offs explicit and verify the
  outcome with tests or measurements.
- **My review bandwidth** limits how much work I take on at once. If a good solution is hard to review, split the change
  into smaller steps rather than sacrifice correctness or maintainability.
- I own every line I commit. I should be able to explain the code and defend the design. I use the agent to test my
  judgment, especially in the areas I want to learn.

## 2. The toolkit

| Layer               | Location                              | Loaded                   | Purpose                                                      |
| ------------------- | ------------------------------------- | ------------------------ | ------------------------------------------------------------ |
| Global `AGENTS.md`  | `~/.config/opencode/AGENTS.md`        | Every session            | Who I am, universal working agreement                        |
| Project `AGENTS.md` | Repo root / subdirectories            | Sessions in that project | Commands, architecture, project conventions                  |
| Skills              | `~/.config/opencode/skills/`          | On demand                | Workflows for specific situations (`adr`)                    |
| Agents              | `~/.config/opencode/agents/`          | When selected/launched   | Roles with their own prompt + permissions                    |
| Commands            | `~/.config/opencode/commands/`        | When I type `/name`      | Repeatable entry points into the workflow                    |
| Scripts             | `~/.config/opencode/scripts/`         | Called by commands       | Shared shell helpers (review scope, report paths)            |
| Permissions         | `opencode.jsonc`                      | Always enforced          | Hard guardrails (no commit/push, ask before destructive git) |
| Validation          | `validation/` (repo only, not stowed) | When I run it            | Mock project with known issues to check reviewer changes     |
| This document       | `docs/agentic-workflow.md`            | Never (for me)           | The process                                                  |

Rule of thumb: always-on context costs tokens and attention in every session, so keep it small. Anything situational
belongs in a skill, a command, or a project `AGENTS.md`.

## 3. The loop (per ticket)

```text
Frame → /plan-task → slice → tests first → implement + checks → /review → triage → /fix-review → my review → I commit → /retro
```

1. **Frame** (me, 2–5 min): goal, acceptance criteria, constraints, non-goals, entry points (`@file`). See
   [section 4](#4-framing-a-task).
2. **Plan** — `/plan-task <task>` switches to the Plan agent. It explores, checks ADRs, asks if something is unclear,
   and returns a sliced plan. **Challenge the plan.** It is the cheapest point to catch a wrong approach.
3. **Slice**: each slice is one diff I can review in ~10–15 minutes, ends green, and maps to ideally one commit. If a
   diff is too big to review properly, the slice was too big.
4. **Tests first**: reproduce a behavioral bug or specify new behavior with a failing test. For a purely mechanical
   change, existing checks or the diff may be enough. **Review tests harder than the implementation** — they are the
   spec. A wrong test makes wrong code look correct.
5. **Implement** (Build agent, `Shift+Tab` to cycle agents or `<leader>a` to pick one): one slice at a time.
6. **Checks** — part of the Definition of Done in `AGENTS.md`: the agent runs lint, static analysis, and tests and shows
   the commands and results. No evidence, no "done"; if it is missing, ask for it.
   - This is still the agent checking itself. The real gate is what runs regardless of who wrote the code: pre-commit
     hooks and CI.
7. **Review** — `/review` launches the read-only reviewer on a **different model family** with fresh context and saves a
   report. For risky changes and before an MR, use `/review-deep` instead (see [Review commands](#review-commands)).
8. **Triage & fix** — I decide which findings matter. `/fix-review <IDs> [notes]` investigates only those, then the
   reviewer checks fixes and disputes once. Anything unresolved comes back to me. I review the diff myself in lazygit /
   Neovim.
   - **Rule: never commit code I could not explain to a colleague.**
9. **Commit** — I write the Conventional Commit message myself and commit via lazygit. Agents are not allowed to commit.
   Putting the _why_ into my own words is practice in explaining decisions.
10. **Retro** — `/retro` (1 min): if the agent made a mistake twice, turn it into a rule in the relevant `AGENTS.md`.

### Optional commands

These run in the current session and leave files alone. I use them when I have a specific question or a draft to
improve.

- **Research** — `/swarm --agents 2 Where does checkout recalculate prices, and what does each pass read?` switches to
  Plan. Without `--agents N`, Plan picks up to three read-only explorers. Each extra explorer costs a separate run, so I
  split the question only when the parts can be investigated independently. I get one answer with sources and gaps.
- **Design** — `/challenge Cache availability per SKU for five minutes` switches to `mentor`. I bring my own proposal
  and defend it one question at a time. We finish with the decision, its trade-offs and how to test it. I can ask to
  wrap up at any point.
- **Clarity** — `/unslop` switches to Plan and rewrites the last answer in chat. `/unslop diff` looks only at
  uncommitted changes, including untracked files. `/unslop README.md` or `/unslop docs/design.md section 3` reads the
  named file or section, even if committed. Suggestions have IDs that live only in the conversation. I **switch to Build
  myself** in the same session and say `Apply only U1 and U3`. I check the result before `/review`.

### Why the reviewer uses a different model

A model reviewing its own output shares its own blind spots. `/review` therefore picks the newest general-purpose model
from a different family at runtime (preference: OpenAI GPT → Anthropic Claude → Google Gemini, first one that differs
from the coding model). That is a _policy_, not a pinned model ID — like a version range instead of a pinned version, it
stays current without edits. The `Reviewer model: …` line it prints is the "lockfile" for traceability.

The coding agent must not pass its own reasoning to the reviewer. Telling the reviewer "this works because…" anchors it
and defeats the fresh-eyes review.

### Review commands

```text
/review or /review-deep ──► report with IDs ──► I triage ──► /fix-review <IDs> ──► 1 verification round ──► me
```

| Command        | Reviewers                                                                                                                                                                                                | Use for                                                               | Cost                                          |
| -------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | --------------------------------------------------------------------- | --------------------------------------------- |
| `/review`      | 1 generalist, IDs `R1…`                                                                                                                                                                                  | Every slice                                                           | 1 reviewer run                                |
| `/review-deep` | 1 per lens: `C` correctness, `S` security, `P` persistence & performance, `D` design, `I` impact outside the diff, `F` frontend (only if frontend files changed); then a skeptic for Blockers and Majors | Risky changes (auth, money, PII, data model, hot paths), before an MR | ~6× `/review`, +1 run with a Blocker or Major |
| `/fix-review`  | Resumes or relaunches the reviewer per ID prefix                                                                                                                                                         | Findings I picked                                                     | 1 fix round + 1 verification                  |

Both review commands accept free text. `/review this branch against develop` means `branch develop`: compare the merge
base with my working tree, including untracked files. For committed changes only, I use `/review develop...HEAD`.
`A...B` starts at the merge base; `A..B` starts at A. Both pin the diff and the surrounding code to the resolved
commits, even when B is HEAD and I have local edits. A single ref compares against the working tree without untracked
files.

`/review-deep` assigns the lenses round-robin to the newest models of the families I am not coding with, so their blind
spots are less correlated. On a test project with one planted issue per lens, it found all 5 but reported 15 findings;
`/review` on almost the same code reported 4. More coverage means more triage, so `/review-deep` is not the default.
That test project lived in `/tmp` and is gone; its successor, with one planted issue per lens and a clean case, is in
[`validation/`](../validation/README.md). Run it after changing `reviewer.md` or the review commands.

Triage:

- **Fix outcomes:** `Fixed` needs evidence that the cause is gone. `Disputed` needs counter-evidence; the reviewer
  answers `Withdrawn` or `Upheld`. Failure to reproduce alone is `Unverified`. A missing prerequisite, such as an
  unavailable test database, is `Blocked`. These last two stay open with the missing evidence or next step recorded.
- **Skeptic (`/review-deep` only):** my own coding model, in a fresh session, tries to refute every Blocker and Major
  before I read them. It differs from the lens models, so it does not repeat their misreadings; but it shares the blind
  spots of the code's author. `Refuted` needs quoted counter-evidence, "I don't see it" is only `Uncertain`, and refuted
  findings stay in the table and can still be fixed by ID. Check the counter-evidence before dropping a finding. Its
  questions can rest on wrong premises too (it once claimed CI had no PHPStan job, missing the `include:` list).
- **Severity follows a rubric** in `reviewer.md`: effects that cannot be undone (wrong person's data, wrong data sent
  out, a stopped production process) stay Blocker even when rare. Before the rubric, the same duplicated helper was
  Major in one run and Minor in another. Still judge by the scenario, not the label.
- **Evidence:** Blocker and Major findings quote the code; every finding names its source (rule, ADR, doc, criterion, or
  `judgement`). Suspicions without quotable code show up as questions under "could not verify".
- **Tags:** findings marked `speculative` or `out-of-lens` get lower priority unless the scenario convinces me.
  `pre-existing` marks a problem the change did not introduce; it does not affect the verdict.
- **Track outcomes** (fixed / disputed / rejected, per reviewer model) in `/retro` to see whether cross-family review
  pays off.
- **A review is a second opinion, never a gate.** Two deep reviews of the same commit with the same models once found
  two confirmed Majors and once said "ready to commit". The skeptic only guards against wrong findings, not against
  missed ones. Judge a review's tooling by several runs, never by one.

### Review reports

- `/review` and `/review-deep` write
  `<Documents>/reviews/<repository>/<ticket or branch>/<YYYY-MM-DD_HHMMSS>-<review|deep>/report.md`, where `<Documents>`
  is `xdg-user-dir DOCUMENTS` (`~/Dokumente` on the work machine, fallback `~/Documents`). Reports survive reboots, so
  earlier rounds stay available. They quote company code: keep `<Documents>` out of any cloud sync.
- `<repository>` is the main checkout's directory name, so worktrees (workmux, OpenCode) share it and are separated by
  branch. `<ticket or branch>` is the first ticket key in the reviewed branch name (`OS-10505`), otherwise the branch
  name. For a range (`A...B`) the reviewed branch is `B`, so a colleague's branch is filed under its ticket even when I
  am on another branch. A commit range is filed under the commit (`450c9d1d94^2` → `450c9d1d94-2`).
- Reports record the checkout separately from the reviewed branch and commit, the diff base and the source of context.
  `/fix-review` reads the newest report for the checked-out branch and compares my branch and HEAD with the reviewed
  target. This works after switching to a colleague's reviewed branch. It doesn't detect uncommitted edits since review.
- Finding IDs are unique within a report: `R` for `/review`, the lens letter for `/review-deep`. Duplicates across
  lenses are joined (`C1 = S2`) and resolved together. After all skeptic batches finish, the coordinator numbers new
  findings after the highest ID in their lens and links each to the original skeptic output. If the skeptic only saw
  `C1` but the lens also reported `C2` and `C3`, the next ID is `C4`.
- Every fix round and verification is appended to the report, with the reviewer session ID.
- A session can only resume reviewers it started itself. In a new session, `/fix-review` starts a new reviewer with the
  same model and lens and adds it to the Reviewers table.
- Both possible `<Documents>` paths are allowed as `external_directory` in `opencode.jsonc`. On a machine with another
  documents directory, add it there, or every report write asks for permission.
- **No static-analysis facts:** a trial with my colleague's `review-facts` tool was dropped; see
  [`agentic-workflow-01`](agentic-workflow-decisions.md). Instead, reviewers follow code added to an existing flow down
  to its I/O and list it under **Added work**.

## 4. Framing a task

Template:

```text
Goal: <what and why, one or two sentences>
Acceptance criteria:
- <observable behavior 1>
- <observable behavior 2>
Constraints: <performance, compliance, compatibility, deadlines>
Non-goals: <what must not change>
Entry points: @path/to/file, follow the pattern in @path/to/similar/Thing
```

Bad:

```text
Add caching to the product page.
```

Good:

```text
Goal: Reduce product detail page load by caching the availability lookup, which is called per request.
Acceptance criteria:
- Availability is cached per SKU + store for 5 minutes.
- Cache is invalidated when the availability changes (publish event).
- Unit tests cover hit, miss, and invalidation.
Constraints: no new dependency; use the existing Redis storage client.
Non-goals: no changes to the Glue API response format.
Entry points: @src/Pyz/Client/Availability, follow the caching pattern in @src/Pyz/Client/PriceProduct
```

"Follow the pattern in X" beats describing the pattern: the agent reads real code instead of guessing.

## 5. Context hygiene

- **One task = one session.** Start a new session when switching topics or when quality drops after compaction.
- **State lives in files**, not chat: plans, ADRs (`docs/*-decisions.md`), TODOs. A new session can pick them up.
- **Use the `explore` subagent** for broad searches so the main context stays focused.
- **Correction loop rule:** if I corrected the same thing 2–3 times, stop. Revert, improve the prompt, start fresh.
  Arguing with a polluted context rarely converges.

## 6. Review checklist (typical agent failure modes)

- [ ] **Invented or outdated APIs** — verify against `vendor/` / `node_modules/` (Spryker facades, plugins, versions).
- [ ] **Test tampering** — weakened assertions, mocking the unit under test, skipped tests, special-cased inputs.
- [ ] **Silent failures** — catch-and-log, `?? []`, `@phpstan-ignore`, baseline additions, `eslint-disable`,
      `as unknown as`.
- [ ] **Scope creep** — unrelated changes, drive-by refactors, reformatting.
- [ ] **Over-engineering** — what would removing an abstraction improve, and would it preserve the module boundary?
- [ ] **Bloat** — code or tests out of proportion to what they do: forwarding wrappers, redundant checks, unused
      parameters, comments that restate the code.
- [ ] **Duplication** — new helper instead of reusing an existing one.
- [ ] **Outdated patterns** — old framework idioms (Next.js Pages Router, old Spryker APIs).
- [ ] **Unproven "done"** — no commands and results shown.
- [ ] **Security & compliance** — injection, authorization, secrets, PII in logs or fixtures.
- [ ] **Performance** — N+1 queries, missing indexes/caching, unbounded collections.

## 7. Delegation matrix

| Task                                                         | Mode                                                              |
| ------------------------------------------------------------ | ----------------------------------------------------------------- |
| Boilerplate (transfer XML, schema, config, test scaffolding) | Agent drives, I review                                            |
| Bugfix in a known area                                       | Agent drives, starting from a failing test                        |
| Unfamiliar code                                              | Agent explains, I verify by reading the code                      |
| Architecture, DDD, caching, performance (my growth areas)    | **I draft first**, agent argues against my design                 |
| Rust learning projects                                       | **I write the code**; `mentor` agent reviews and gives hints only |

Why: delegating the thinking I want to learn atrophies exactly that skill. Senior judgment is built by making decisions
and living with their consequences. The `mentor` agent (`<leader>a` to select it) cannot edit files and gives escalating
hints instead of solutions. It asks me to predict behavior when that's the learning goal and answers factual questions
directly.

## 8. Safety & permissions

Enforced in `opencode.jsonc` (defense in depth on top of the `AGENTS.md` rules):

| Rule                                                                                        | Effect                                           | Why                                                                 |
| ------------------------------------------------------------------------------------------- | ------------------------------------------------ | ------------------------------------------------------------------- |
| `git commit`, `git push`                                                                    | deny                                             | I commit manually; no exceptions                                    |
| `git reset/restore/checkout/switch/clean/stash/rebase`, `git branch -D`                     | ask                                              | Can destroy uncommitted work or history                             |
| `glab`/`gh`: create, merge, or approve MRs/PRs; delete MRs, pipelines/runs, or repositories | deny                                             | Shared state on GitLab/GitHub is mine to change                     |
| Other `glab`/`gh` commands                                                                  | ask (views, diffs, lists, and CI status allowed) | Read-only lookups are safe; everything else may change shared state |
| `rm`                                                                                        | ask                                              | Irreversible                                                        |
| `sudo`                                                                                      | deny                                             | Agents never need root                                              |
| Paths outside the project                                                                   | ask                                              | Keep agents scoped to the current project                           |

Limits to keep in mind:

- Prose rules in `AGENTS.md` are probabilistic; permissions are enforced but pattern-based (e.g. an unusual command form
  can slip past a pattern). Use both.
- Keep the `ask` list short. Too many prompts lead to approval fatigue and rubber-stamping, which is worse than no
  prompt.
- Never put real customer data, PII, secrets, or production data into prompts or fixtures.
- Review "Allow always" approvals now and then; they are saved per project.

## 9. Parallel work

- Use git worktrees (one agent per worktree) for independent tasks.
- Cap parallelism at what I can actually review (2–3). Unreviewed output is not progress.
- Parallel reviewers (`/review-deep`) are safe without worktrees because they are read-only.

## 10. Maintaining `AGENTS.md`

- **Grow it from failures**, not from wishlists: a rule earns its place when it would have prevented a real mistake
  (`/retro`).
- **Global vs. project:** universal behavior goes global; build commands, architecture, and conventions go into the
  project `AGENTS.md` (committed, so the team benefits too).
- **Prune regularly:** remove rules the models now follow by default, and merge duplicates. Every line costs attention
  in every session.
- Write rules as specific, checkable instructions ("run X before reporting done"), not descriptions ("we use X").
- The "Begin every response with Simon" rule is a canary: if it disappears, instructions were not loaded or got lost.

## 11. Open experiments

Things I am watching before turning them into rules (detect before prevent):

- **Show only the fix's diff:** stage everything in lazygit before `/fix-review`, so `git diff` shows only the fix. Not
  adopted yet. The permission side is settled: per the V2 permission docs, a pattern ending in ` *` also matches the
  command without arguments, so the reviewer's `git diff *` allows a plain `git diff`.
- **Lean reviewer:** `reviewer.md` denies every tool except reading, docs lookups (`webfetch`, the `opencode` skill),
  and read-only git, and stops after 120 steps. Docs lookups stay allowed because a review used them for its best
  finding. Other skills stay denied: with all skills allowed, reviewers loaded Spryker's `code-review` workflow skill,
  and the agent rule overrode the project's own skill denies. Watch whether a review hits the step limit.
- **Heavy tests from `/fix-review`:** once wrote a 40-line test that re-runs the test binary to prove a removed
  `eprintln!` stays removed. Watch whether the proportional testing rule avoids this overhead without losing useful
  regression tests.
- **Bloat check:** the reviewer checklist item caught all 4 planted cases (and stayed quiet on the debatable test
  above). Lens `D` and the proportionality note in verification mode are still unproven.
- **Out-of-lens severity:** Gemini once raised out-of-lens findings to Blocker, then the only severity allowed across
  lenses. The merged severity now comes from the lens that owns the finding, and Majors may cross lenses too: a lens
  once handed a Major to another lens instead of reporting it, and since lenses run in parallel, it got lost. Check on
  the next real `/review-deep` that this doesn't flood the merge with duplicates.
- **Coordinator drift:** the main agent checked cited lines before merging `/review-deep` results. Harmless so far, but
  it must not filter or reword findings.
- **Added work list:** for code added to an existing flow (plugin, listener, middleware, hook), the reviewer writes one
  line each: interface fit, I/O per run, how often it runs. Writing it down is what made the analysis reliable: per-item
  costs were found in 8 of 8 test runs, including a loop inside Spryker core. Watch report length and step counts on
  large branches (a 60-file branch used 70–84 of 120 steps).
- **Skipping only style:** reviewers report everything except formatting and style, because they can't run the tools and
  twice dismissed a real problem as "caught by static analysis". Watch whether findings that CI already reports creep
  back in as noise.
- **Stack-neutral reviewer:** `reviewer.md` names no Spryker layers any more (except the Client plugin example in lens
  I); the project's rule files (`.claude/rules/*.md`) carry that knowledge. On OS-10361 (`450c9d1d94^1...450c9d1d94^2`,
  GPT-6.1 Sol, 2026-12-15), 2 of 2 `/review` runs still reported the per-item storage reads (Major) and the missing
  plugin interface (Minor), both citing `.claude/rules/performance.md`. Watch whether Spryker-specific findings drop on
  other branches.
- **Security lens and model safeguards:** since GPT-6.3 Astra (released 2026-12-11) became the newest GPT, `/review`
  picks it, and it missed the planted IDOR in 2 of 2 [validation](../validation/README.md) runs: once noting "Security
  vulnerability discovery was not performed", once silently. OpenAI's Daybreak docs limit reduced cyber refusals for
  GPT-6.3 Astra to Daybreak Red. Reviewers now list every new or changed entry point under **Access checks**, start with
  `Not reviewed: …` lines for anything they leave out, and answer `incomplete` instead of `ready to commit`. With that,
  GPT-6.3 Astra declared the gap in 2 of 2 planted runs ("outside the permitted review scope") and checked access
  without objection on the clean case, which adds no endpoint. When a review says `Not reviewed` for security, rerun it
  with `/review-deep`: the S lens lands on Gemini when I code with Claude. No automatic fallback for now (2026-12-16);
  add one that reruns the skipped lens on the next family if rerunning by hand becomes routine.

## Setup

The OpenCode config is a stow package. After adding new directories (agents, commands, skills, scripts), re-stow from
the dotfiles root:

```sh
stow -n -v --adopt --restow -t ~ opencode   # dry run
stow    -v --adopt --restow -t ~ opencode
git status                                   # adopted files must not differ
```

`cli.json` is the exception. OpenCode writes it by replacing the file, which turns the stow symlink into a regular file:
after saving settings (2026-12-07), and immediately when the file vanished during `stow --adopt` (2026-12-16), that time
with only the theme left in it. `--restow` aborts on a regular file anyway. If `ls -la ~/.config/opencode/cli.json`
shows a regular file, copy it back into the repo, check `git diff`, and replace it with the symlink in one rename, so
the file never disappears:

```sh
cp ~/.config/opencode/cli.json opencode/.config/opencode/cli.json   # from the dotfiles root
cd ~/.config/opencode && ln -s ../../projects/personal/dotfiles/opencode/.config/opencode/cli.json .cli.json.tmp &&
  mv -T .cli.json.tmp cli.json
```

Edits to the repo files do not reach the running OpenCode service through the stow symlinks. Run `/reload` in the TUI
after every change to agents or commands, then check that the new text is loaded (the command endpoint only returns
names and descriptions, so only agent prompts can be checked this way):

```sh
opencode api get '/api/agent?location[directory]=<project>' \
  | jq -r '.data[] | select((.id // .name) == "reviewer") | .. | strings' | rg '<new text>'
```

Neovim formats Markdown on save with `prettier --prose-wrap=always --print-width=120`, which joins lines within a
paragraph. In command files, put `$ARGUMENTS` and shell lines (`` !`…` ``) in their own paragraph or bullet so they stay
separate.

Never put `$ARGUMENTS` inside a `` !`…` `` block. OpenCode inserts the arguments as raw text and runs the block before
any permission check or policy, and arguments can carry shell syntax: git allows `;`, `$`, `&`, and `()` in branch
names. Let the agent run such commands with its shell tool instead.

After changing `scripts/review-report.sh`, run its tests: `sh ~/.config/opencode/scripts/review-report.test.sh`. They
build throwaway repositories in a temporary directory, with the global git config switched off.
