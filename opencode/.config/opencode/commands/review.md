---
description: Review uncommitted changes (or a branch, ref, or path) with a reviewer from a different model family
agent: build
---

Launch the `reviewer` subagent to review the changes. Scope: $ARGUMENTS

Resolve the scope first:

- None: all uncommitted changes against HEAD, including untracked files. Changed files: the uncommitted changes below.
- `branch [<base>]`: everything the branch would contain if committed now. Base: `<base>` if given, otherwise the
  default base below; if it is `none`, stop and ask me. Diff against `git merge-base <base> HEAD`, plus untracked
  files. Changed files: `git diff --stat <merge base>` plus untracked files.
- A ref or range (e.g. `main...HEAD`): as given. Changed files: `git diff --stat <scope>`.
- A path: its uncommitted changes against HEAD, including its untracked files. Changed files:
  `git diff HEAD --stat -- <path>` plus its untracked files.

Default base: !`sh ~/.config/opencode/scripts/review-report.sh base`

Before launching the reviewer, create the report folder: run
`sh ~/.config/opencode/scripts/review-report.sh new review '<scope>'` with your shell tool. `<scope>` is the scope
exactly as I gave it, as one single-quoted argument with every `'` written as `'\''`; leave the argument out if I gave
none. It prints the report path, then one `Facts:` line.

Model selection (do not skip):

1. List the available chat models with the OpenCode models tool.
2. Determine your own model family. Walk this preference list and take the first family that differs from yours: OpenAI
   GPT, Anthropic Claude, Google Gemini.
3. From that family, pick the newest active general-purpose model (no mini/fast/lite variants).
4. If the model list is unavailable or no other family exists, stop and ask me which model to use.
5. Pass the chosen model to the subagent and state it in one line: `Reviewer model: <id> (session: <id>)`.

Context for the reviewer:

- Pass the resolved scope, its changed files, and the task's acceptance criteria if known.
- If the `Facts:` line names a file, pass its path as facts from static analysis.
- Do not pass your own reasoning, justifications, claims that the code works, or output instructions: the reviewer
  agent defines its own output format.

Relay the findings unchanged. Don't fix anything until I decide.

Then save the review report so `/fix-review` can use it, even from a new session:

- Report path: the path printed before the review.
- Checkout: !`git rev-parse --show-toplevel`
- Branch: !`git rev-parse --abbrev-ref HEAD`
- HEAD: !`git rev-parse --short HEAD`

Write it in this format, with the reviewer's output copied verbatim:

```text
# Review: <checkout directory name>

- Date: <YYYY-MM-DD HH:MM>
- Checkout: <path>
- Branch: <branch> @ <HEAD>
- Scope: <resolved scope, or "all uncommitted changes"; for a branch, include the base and merge base>
- Facts: <the `Facts:` line without its label>

## Reviewers

| Prefix | Model | Session |
| --- | --- | --- |
| R | <model id> | <session id> |

## Findings

<reviewer output, verbatim>
```

If you cannot write the file, say so; the findings stay in this conversation. End with:
`Next: /fix-review <IDs> [notes]`.

Uncommitted changes:

!`git status --short`

!`git diff HEAD --stat`
