---
description: Fix selected review findings by ID, then have the reviewer verify the fixes (one round)
agent: build
---

Fix these review findings: $ARGUMENTS

- The arguments are finding IDs (e.g. `R1 S2`), optionally followed by notes from me on how to fix them.

Review report for this branch:

!`sh ~/.config/opencode/scripts/review-report.sh show`

Current state:

- Branch: !`git rev-parse --abbrev-ref HEAD`
- HEAD: !`git rev-parse HEAD`

## 1. Load the findings

- The report above is the source of truth. If there is none, use the findings from this conversation. If neither exists,
  stop and tell me to run `/review` first.
- Resolve new skeptic IDs via the report's mapping to the original text. If an ID is missing or ambiguous, stop and list
  the available IDs.
- Compare the current branch and commit with `Reviewed branch` and `Reviewed HEAD`, not `Checkout branch`. For older
  reports use `Branch: <branch> @ <short HEAD>`. Treat `detached-<short HEAD>` as a detached checkout. If the target
  differs or is unclear, stop and ask me.
- Quote the selected findings verbatim before changing anything.

## 2. Fix each finding

For a behavioral bug, first reproduce it with a failing test. For a non-behavioral change (e.g. naming or removing a
redundant comment), explain why existing checks or the diff are sufficient.

If you cannot justify a fix, change no code for that ID and record why:

- `Disputed`: concrete counter-evidence contradicts the finding. Cite the code, docs or test.
- `Unverified`: the investigation was inconclusive. Record what you tried and what evidence is missing. Failure to
  reproduce alone is not a dispute.
- `Blocked`: a missing prerequisite prevented verification. Name it and the next step.

Otherwise make the smallest change that removes the cause. Mark it `Fixed` only with evidence: the regression test's
failing and passing output, or direct evidence for a non-behavioral change. Only fix selected findings.

## 3. Run the checks

Run the project's checks from the Definition of Done and show the exact commands and results.

## 4. Record the fix round

Append to the report file:

```text
## Fix round <n>

| ID | Status | Evidence | Files |
| --- | --- | --- | --- |
| R1 | Fixed / Disputed / Unverified / Blocked | evidence or reason | changed files |
```

## 5. Verify with the reviewer

- Verify only `Fixed` and `Disputed` IDs. If there are none, skip to step 6.
- Group those IDs by prefix. For each prefix, continue the most recent reviewer session in the report's Reviewers table
  for that prefix (subagent tool with that session ID; never the `skeptic` row) and ask it to verify in verification
  mode. Verify all prefixes at once.
- Resuming only works for reviewers started from this session. If it fails, launch a new `reviewer` with the model from
  that row, starting its prompt with `Lens: <prefix>` unless the prefix is `R`, add a row for it to the Reviewers table
  (same prefix, model, new session ID), and tell me you did.
- Pass only the IDs, the report file path, and the changed files. No reasoning or claims that the fixes work: the
  evidence is in the report.
- Append its answer verbatim to the report under `### Verification (<reviewer session ID>)`.

## 6. Stop

Show a table of ID, fix status and reviewer verdict (`not reviewed` if skipped), then any new findings.

- Treat IDs joined with `=` in the Summary as one finding. A verification of `Resolved` or `Withdrawn` closes it for all
  aliases, shown as `S2 (= C1)`.
- List remaining IDs, including new ones, as `Still open: …` (or `Still open: none`). Keep `Unverified` and `Blocked`
  open even if the skeptic refuted them. List other unfixed `Refuted` IDs separately as `Refuted (not fixed): …`.

Do not start another round; I decide what happens next.
