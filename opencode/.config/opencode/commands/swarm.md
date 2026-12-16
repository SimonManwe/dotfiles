---
description: Research a question with parallel read-only explorers (up to 3 by default, override with --agents N)
agent: plan
---

Research only. Do not implement anything or write files.

Request: $ARGUMENTS

1. Parse `/swarm [--agents N] <question>`. Only a leading `--agents N` sets the count. If the flag is malformed or
   repeated, or N is not a positive integer, show the usage and stop. If the question is missing, ask for it before
   launching anyone.
2. Split the question into independent research tasks.
   - Default: answer trivial questions directly. Otherwise use as few `explore` subagents as needed, up to three.
   - Explicit `--agents N`: use exactly N explorers. `--agents 1` launches one even for a trivial question. If there
     aren't enough independent tasks, explain why and agree on a smaller count with me before launching.
3. Briefly name each assignment, then launch all explorers in parallel. Give each the original question, relevant
   constraints and entry points, and its own scope. Ask for evidence (`file:line` or source links), uncertainties and
   gaps. No edits or further delegation.
4. Collect all results. Report failed or incomplete investigations without automatically retrying. Check conflicting
   claims against the sources yourself and flag anything still unresolved.
5. Give me one answer with citations. Distinguish verified facts from hypotheses and say what would settle any important
   open question. Use a diagram if it makes a complex flow easier to follow.
