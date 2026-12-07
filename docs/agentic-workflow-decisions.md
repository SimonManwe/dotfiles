# Agentic workflow decisions

### agentic-workflow-01: Reviews without static-analysis facts

- **Date:** 2026-12-04
- **Status:** Proposed
- **Context:** The `review-facts` tool from my colleague's `segmueller/spryker-review-diagrams` lists contract,
  plugin-stack, and per-call I/O facts for Spryker changes. Evaluated on 5 merged branches: strong only on OS-10361,
  weak or noisy on normal feature branches, and blind to costs that depend on how often code runs. Then tried in 5
  reviews of OS-10361 (2 `/review-deep`, 3 `/review`), with the facts passed to the reviewer (per lens in deep
  reviews).
- **Decision drivers:** findings that would otherwise be missed; a lean workflow; cost.
- **Options:**
  1. Keep the facts in `/review` and `/review-deep`, routed per lens. Pro: a ready-made list of mechanical checks.
     Con: about 90 lines of script and prompt, and noise on normal branches.
  2. Drop them. Pro: a simpler workflow. Con: possibly fewer hits on the cost of plugins added to a stack.
  3. Catch the mechanical part in CI instead: PHPStan at level 7, limited to dependency providers. Pro: deterministic,
     on every merge request. Con: a team decision, outside these dotfiles.
- **Decision:** Option 2, by the rule fixed before the last test: keep only if the runs with facts report the interface
  mismatch and the run without facts doesn't. With the corrected reviewer rules, the run without facts reported it too
  (2 of 2 with facts, 1 of 1 without).
- **Consequences:**
  - Script, commands, and reviewer get simpler.
  - The per-item cost of added plugins, which the run without facts missed (0 of 1, against 2 of 2 with facts), is
    covered by a reviewer rule instead: follow code added to an existing flow down to its I/O and list it under
    "Added work". Checked with `/review` (without facts) from 2026-12-04 to 2026-12-07:
    - Per-item cost reported as a finding in 6 of 6 runs on OS-10361 (storage reads in the plugin's own loop) and 2 of
      2 on COL-3437 (a query per cart item, from a loop inside Spryker core that neither the plugin nor the prompt
      shows).
    - The interface mismatch, reported in only 1 of 3 runs at first, needed two more rule changes: each "Added work"
      line states whether the added code implements the interface its flow declares, and reviewers skip only
      formatting and style issues (one run had dismissed the mismatch as "caught by PHPStan level 6", which doesn't
      report it). With both, it was reported in 2 of 3 runs, noticed in 3 of 3.
  - If real reviews still miss such costs, revisit the facts with a new test whose rule is fixed in advance.
  - Suggest option 3 to the team.
