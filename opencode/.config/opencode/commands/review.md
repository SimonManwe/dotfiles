---
description: Review uncommitted changes (or a branch, ref, or path) with a reviewer from a different model family
agent: build
---

Launch the `reviewer` subagent to review the changes. Scope: $ARGUMENTS

Before launching the reviewer, run these two commands with your shell tool, one at a time, with the same `<scope>`.

`<scope>` is one of the forms the script accepts: nothing (all uncommitted changes), `branch [<base>]`, a path, a ref,
or a range (`A...B`). If I described the scope in other words, translate it into one of these forms and say so in one
line, `Scope used: <form>`. For example, "this branch against develop" is `branch develop`, and "the merge commit
abc1234" is `abc1234^1...abc1234^2`. If my words fit no form or more than one, ask me. Pass anything that is not a
scope, such as acceptance criteria, to the reviewer as context. Write `<scope>` as one single-quoted argument with every
`'` written as `'\''`; leave it out for all uncommitted changes.

1. `sh ~/.config/opencode/scripts/review-report.sh scope '<scope>'` resolves the scope: what it covers, the diff to
   read, whether untracked files belong to it, and the changed files. If it fails, stop and show me its message. If it
   lists no changed files, stop and tell me.
2. `sh ~/.config/opencode/scripts/review-report.sh new review '<scope>'` creates the report folder and prints the report
   path.

Model selection (do not skip):

1. List the available chat models with the OpenCode models tool.
2. Determine your own model family. Walk this preference list and take the first family that differs from yours: OpenAI
   GPT, Anthropic Claude, Google Gemini.
3. From that family, pick the newest active general-purpose model (no mini/fast/lite variants).
4. If the model list is unavailable or no other family exists, stop and ask me which model to use.
5. Pass the chosen model to the subagent and state it in one line: `Reviewer model: <id> (session: <id>)`.

Context for the reviewer:

- Pass the output of the scope command unchanged, and the task's acceptance criteria if known.
- Do not pass your own reasoning, justifications, claims that the code works, or output instructions: the reviewer agent
  defines its own output format.

Relay the findings unchanged. Don't fix anything until I decide.

Then save the review report so `/fix-review` can use it, even from a new session:

- Report path: the path printed by the `new` command.
- Checkout: !`git rev-parse --show-toplevel`
- Branch: !`git rev-parse --abbrev-ref HEAD`
- HEAD: !`git rev-parse --short HEAD`

Write it in this format, with the reviewer's output copied verbatim:

```text
# Review: <checkout directory name>

- Date: <YYYY-MM-DD HH:MM>
- Checkout: <path>
- Branch: <branch> @ <HEAD>
- Scope: <the `Scope:` line of the scope command>

## Reviewers

| Prefix | Model | Session |
| --- | --- | --- |
| R | <model id> | <session id> |

## Findings

<reviewer output, verbatim>
```

If you cannot write the file, say so; the findings stay in this conversation. End with:
`Next: /fix-review <IDs> [notes]`.
