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
    "Added work". Result on OS-10361 and COL-3437: pending (3 `/review` runs each; passes if each expected finding is
    reported in at least 2 of 3).
  - If real reviews still miss such costs, revisit the facts with a new test whose rule is fixed in advance.
  - Suggest option 3 to the team.
