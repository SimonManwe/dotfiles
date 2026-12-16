---
description:
  Thorough review with one focused reviewer per lens (correctness, security, persistence & performance, design, impact,
  frontend) and a skeptic for Blockers and Majors
agent: build
---

Run a thorough review with one `reviewer` subagent per lens. Scope: $ARGUMENTS

Before choosing the lenses, run these two commands with your shell tool, one at a time, with the same `<scope>`.

`<scope>` is one of the forms the script accepts: nothing (all uncommitted changes), `branch [<base>]`, a path, a ref,
or a range (`A..B` or `A...B`). Translate free text to one of these forms and say `Scope used: <form>`. For example,
"this branch against develop" means `branch develop` (includes local changes); `develop...HEAD` is committed only. "The
merge commit abc1234" means `abc1234^1...abc1234^2`. If my words fit no form or more than one, ask me. Pass any
acceptance criteria or other context to the lens reviewers. Write `<scope>` as one single-quoted argument with every `'`
written as `'\''`; leave it out for all uncommitted changes.

1. `sh ~/.config/opencode/scripts/review-report.sh scope '<scope>'` resolves the scope: what it covers, the diff to
   read, whether untracked files belong to it, the changed files, and the frontend files among them. If it fails, stop
   and show me its message. If it lists no changed files, stop and tell me.
2. `sh ~/.config/opencode/scripts/review-report.sh new deep '<scope>'` creates the report folder and prints the report
   path.

## 1. Choose the lenses

- Always run `C` (correctness & tests), `S` (security & compliance), `P` (persistence & performance), `D` (design &
  conventions), and `I` (impact outside the diff).
- Run `F` (frontend & accessibility) only if the scope command lists frontend files. Otherwise state
  `F skipped: no frontend changes`.

## 2. Choose a model per lens

1. List the available chat models with the OpenCode models tool.
2. Take the families OpenAI GPT, Anthropic Claude, Google Gemini in that order, without your own family.
3. From each, pick the newest active general-purpose model (no mini/fast/lite variants).
4. Assign the lenses in the order C, S, P, D, I, F round-robin to those models. With one family left, use it for all
   lenses. With none, stop and ask me.

## 3. Launch the reviewers

- Launch all lens reviewers at once. Start each prompt with `Lens: <letter>`, then pass the output of the scope command
  unchanged and the task's acceptance criteria if known.
- Do not pass your own reasoning, justifications, claims that the code works, or output instructions: the reviewer agent
  defines its own output format.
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
- Then each lens's `Not reviewed` lines, "could not verify" list, and verdict, verbatim. Overall verdict:
  `changes needed` if any lens says so, otherwise `incomplete` if any lens says so or failed, otherwise
  `ready to commit`.

## 5. Skeptic

- If the merged findings contain no Blocker or Major, state `Skeptic: skipped (no Blocker or Major)` and go on.
- Otherwise launch one `reviewer` subagent without a model, so it runs on your own model. Start its prompt with
  `Mode: skeptic`, then pass the output of the scope command unchanged and every Blocker and Major finding verbatim, a
  joined entry (`C2 = S1`) once with all its IDs. Pass no verdicts, reasoning, or output instructions of your own. With
  more than 6 such findings, split them into parallel skeptic runs of up to 6.
- Print `Skeptic: <model> (session: <id>)` per batch.
- Only the coordinator assigns permanent IDs to new skeptic findings. Once all batches finish:
  1. Process findings in batch launch order, then output order.
  2. Use the checked ID's prefix and the next number above the highest assigned for that prefix, including Minors, Nits,
     joined IDs and earlier skeptic assignments.
  3. Record each ID's skeptic session, position among new findings and checked ID in the report.
- Preserve the raw skeptic output verbatim.
- Add new findings as their own rows and the skeptic's verdicts (`Confirmed`, `Refuted`, or `Uncertain`, plus any
  proposed severity change) to the summary table. Below the overall verdict, add
  `After skeptic: <n> confirmed, <k> uncertain, <r> refuted`.
- The rules of step 4 still apply: refuted findings stay in the table with their verdict, and I decide.

Don't fix anything until I decide.

## 6. Save the report

- Report path: the path printed by the `new` command.
- Checkout: !`git rev-parse --show-toplevel`

Copy the scope metadata from `Scope:` through `Context:` verbatim, one bullet per line.

```text
# Deep review: <checkout directory name>

- Date: <YYYY-MM-DD HH:MM>
- Checkout: <path>
<scope metadata>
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

<new ID mappings, if any: C4 → session <id>, new finding #1 for C1>
<each skeptic session ID and its verbatim output, or "skipped (no Blocker or Major)">
```

If you cannot write the file, say so; the findings stay in this conversation. End with:
`Next: /fix-review <IDs> [notes]`.
