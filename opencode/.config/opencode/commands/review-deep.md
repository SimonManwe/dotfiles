---
description: Thorough review with one focused reviewer per lens (correctness, security, persistence & performance, design, impact, frontend) and a skeptic for Blockers and Majors
agent: build
---

Run a thorough review with one `reviewer` subagent per lens. Scope: $ARGUMENTS

Resolve the scope first:

- None: all uncommitted changes against HEAD, including untracked files. Changed files: the uncommitted changes below.
- `branch [<base>]`: everything the branch would contain if committed now. Base: `<base>` if given, otherwise the
  default base below; if it is `none`, stop and ask me. Diff against `git merge-base <base> HEAD`, plus untracked
  files. Changed files: `git diff --stat <merge base>` plus untracked files.
- A ref or range (e.g. `main...HEAD`): as given. Changed files: `git diff --stat <scope>`.
- A path: its uncommitted changes against HEAD, including its untracked files. Changed files:
  `git diff HEAD --stat -- <path>` plus its untracked files.

Default base: !`sh ~/.config/opencode/scripts/review-report.sh base`

Before choosing the lenses, create the report folder: run
`sh ~/.config/opencode/scripts/review-report.sh new deep '<scope>'` with your shell tool. `<scope>` is the scope
exactly as I gave it, as one single-quoted argument with every `'` written as `'\''`; leave the argument out if I gave
none. It prints the report path, then one `Facts:` line.

## 1. Choose the lenses

- Always run `C` (correctness & tests), `S` (security & compliance), `P` (persistence & performance), `D` (design &
  conventions), and `I` (impact outside the diff).
- Run `F` (frontend & accessibility) only if frontend files changed. Otherwise state `F skipped: no frontend changes`.
- Frontend files among the uncommitted changes:
  !`{ git diff HEAD --name-only; git ls-files --others --exclude-standard; } | grep -E '\.(tsx?|jsx?|css|scss|twig)$|(^|/)(app|components)/' || echo none`
- With a scope, apply the same pattern to its changed files instead.

## 2. Choose a model per lens

1. List the available chat models with the OpenCode models tool.
2. Take the families OpenAI GPT, Anthropic Claude, Google Gemini in that order, without your own family.
3. From each, pick the newest active general-purpose model (no mini/fast/lite variants).
4. Assign the lenses in the order C, S, P, D, I, F round-robin to those models. With one family left, use it for all
   lenses. With none, stop and ask me.

## 3. Launch the reviewers

- Launch all lens reviewers at once. Start each prompt with `Lens: <letter>`, then pass the resolved scope, its changed
  files, and the task's acceptance criteria if known.
- If the `Facts:` line names a file, read it and add each lens's facts to its prompt under
  `Facts from static analysis:`, verbatim with their sub-bullets. A lens without facts gets no such section.

  | Lens | Facts from these sections of `facts.md` |
  | --- | --- |
  | I | Breaking changes; Data and deploy; `work.plugin-added` from Performance; `boundary.plugin-from-other-application` from Architecture and conventions |
  | P | Performance, without `work.plugin-added` |
  | C | Error handling; Tests |
  | S | Security |
  | D | Architecture and conventions, without `boundary.plugin-from-other-application` |

  No lens gets Context, Work per call, Already before the change, or the Change map.

- Do not pass your own reasoning, justifications, claims that the code works, or output instructions: the reviewer
  agent defines its own output format.
- Print one line per lens: `Lens <letter>: <model> (session: <id>)`.
- Wait until every reviewer has finished before you merge. If one fails, say which and why, and merge the others.

## 4. Merge the findings

- Duplicates are findings at the same location with the same cause. Show them as one entry and name every ID
  (`C2 = S1`). Use the severity of a copy not tagged `out-of-lens`; only if every copy is `out-of-lens`, use the
  highest. Show the other severities next to it.
- Never drop, downgrade, or reword a finding. Every ID stays usable with `/fix-review`.
- Show a table sorted by severity (Blocker, Major, Minor, Nit; findings from several lenses first): IDs, severity,
  `file:line`, the issue line verbatim, lenses.
- Below it, the full text of every Blocker and Major finding, verbatim. Minor and Nit details are in the report.
- Then each lens's "could not verify" list and verdict, verbatim. Overall verdict: `changes needed` if any lens says so.

## 5. Skeptic

- If the merged findings contain no Blocker or Major, state `Skeptic: skipped (no Blocker or Major)` and go on.
- Otherwise launch one `reviewer` subagent without a model, so it runs on your own model. Start its prompt with
  `Mode: skeptic`, then pass the resolved scope, its changed files, and every Blocker and Major finding verbatim, a
  joined entry (`C2 = S1`) once with all its IDs. Pass no verdicts, reasoning, or output instructions of your own.
  With more than 6 such findings, split them into parallel skeptic runs of up to 6.
- Print `Skeptic: <model> (session: <id>)`.
- Add the skeptic's verdict to the summary table (`Confirmed`, `Refuted`, or `Uncertain`, plus a severity change if it
  proposes one) and new findings from it as their own rows. They carry the prefix of the finding it was checking, so
  `/fix-review` verifies them with that lens. Below the overall verdict, add
  `After skeptic: <n> confirmed, <k> uncertain, <r> refuted`.
- The rules of step 4 still apply: refuted findings stay in the table with their verdict, and I decide.

Don't fix anything until I decide.

## 6. Save the report

- Report path: the path printed before the review.
- Checkout: !`git rev-parse --show-toplevel`
- Branch: !`git rev-parse --abbrev-ref HEAD`
- HEAD: !`git rev-parse --short HEAD`

```text
# Deep review: <checkout directory name>

- Date: <YYYY-MM-DD HH:MM>
- Checkout: <path>
- Branch: <branch> @ <HEAD>
- Scope: <resolved scope, or "all uncommitted changes"; for a branch, include the base and merge base>
- Facts: <the `Facts:` line without its label>
- Lenses: <letters that ran, plus "F skipped" if applicable>

## Reviewers

| Prefix | Model | Session |
| --- | --- | --- |
| C | <model id> | <session id> |
| skeptic | <model id> | <session id> |

## Summary

<the merged table>

## Findings

### Lens C

<reviewer output, verbatim>

## Skeptic

<skeptic output, verbatim, or "skipped (no Blocker or Major)">
```

If you cannot write the file, say so; the findings stay in this conversation. End with:
`Next: /fix-review <IDs> [notes]`.

Uncommitted changes:

!`git status --short`

!`git diff HEAD --stat`
