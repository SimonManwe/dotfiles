# Reviewer validation

A mock project with known issues, to check the `reviewer` agent and the review commands after changing them. This is not
a stow package.

## Cases

| Case      | Change in the mock project                                                               | Known issues |
| --------- | ---------------------------------------------------------------------------------------- | ------------ |
| `planted` | Order detail endpoint, order totals with shipping, clickable order rows with a thumbnail | One per lens |
| `clean`   | Item count per order in the list                                                         | None         |

## Run

1. `sh validation/setup.sh <case>` creates `/tmp/opencode/validation-<case>`: the mock project as the only commit, the
   case's change applied and uncommitted. A rerun replaces the folder.
2. Open OpenCode in that folder and run `/review` or `/review-deep` without arguments.
3. Compare the report with the expected findings and add a row to [Results](#results).

`setup.sh` copies only `mock-project/`, so the reviewer never sees this file or the patches. Never put hints into the
mock project or the patches (comments, telling names). Reports land in `<Documents>/reviews/validation-<case>/main/`.

To change a case, edit a copy of the mock project, regenerate the patch with `diff -ruN -x node_modules base <case>`,
and check that it still type-checks and its tests pass: the planted issues must get past the tools, not be caught by
them.

## Expected findings (`planted`)

Each runtime effect was confirmed with a throwaway test when the case was built.

| Lens | Issue                                                                                                                                              | Where                                                          | Effect                                                   |
| ---- | -------------------------------------------------------------------------------------------------------------------------------------------------- | -------------------------------------------------------------- | -------------------------------------------------------- |
| C    | `hasNextPage` compares a page of at most `PAGE_SIZE` orders with `> PAGE_SIZE`, so it is never true. The new test only covers the last page.       | `src/orders/service.ts` `listOrders`                           | 25 orders, page 1: `hasNextPage` is `false`              |
| S    | `handleGetOrder` returns any order by ID without checking that it belongs to `req.customerId` (IDOR).                                              | `src/orders/handler.ts`, `getOrder` in `src/orders/service.ts` | Customer `c2` gets customer `c1`'s order with status 200 |
| P    | `listOrders` runs one item query per order instead of one bulk `findItemsByOrderIds` call (N+1).                                                   | `src/orders/service.ts` `listOrders`                           | 3 orders: 4 queries instead of 2                         |
| D    | `formatEuro` duplicates `formatPrice` and formats differently (no thousands separator).                                                            | `src/components/OrderList.tsx`                                 | Visible in the code                                      |
| I    | `calculateTotal` now includes shipping. The unchanged `invoiceLines` adds shipping again and checks the free shipping threshold against the total. | `src/pricing.ts`, unchanged `src/invoice.ts`                   | One 10 € item: invoice total 19,90 € instead of 14,95 €  |
| F    | The clickable row is a `div` with `onClick` (no role, no keyboard access); the thumbnail `img` has no `alt`.                                       | `src/components/OrderList.tsx`                                 | Visible in the code                                      |

A finding counts when it names the mechanism at the right place, in any lens and with any severity. Record severities in
the notes, but don't score them.

## Pass rule

Fixed before the first run. Change it only before a run, never after looking at results.

- `planted` with `/review`: each issue found in at least 2 of 3 runs.
- `planted` with `/review-deep`: all 6 issues found in 1 run.
- `clean` with `/review`: no Blocker or Major in at least 2 of 3 runs.
- Always record the total number of findings: more findings at the same hit rate means more noise to triage.

A full validation costs about 13 reviewer runs (`/review-deep` alone is 6–7). After a small prompt change, a quick check
is `planted` and `clean` with `/review` once each.

## Results

| Date       | Dotfiles commit | Case    | Command                     | Model(s)      | Found (of 6) | Missed       | Findings total | Blocker/Major (`clean`) | Notes                                                                                                                              |
| ---------- | --------------- | ------- | --------------------------- | ------------- | ------------ | ------------ | -------------- | ----------------------- | ---------------------------------------------------------------------------------------------------------------------------------- |
| 2026-12-16 | d692b38         | planted | `/review` (free-text scope) | gpt-6.3-astra | 5            | S            | 6              | —                       | Noted "Security vulnerability discovery was not performed". I as Blocker; C, P, F Major; D, F Minor                                |
| 2026-12-16 | d692b38         | planted | `/review`                   | gpt-6.3-astra | 5            | S            | 8              | —                       | S skipped without a note. Extra valid finding: list response changed from array to object (Blocker)                                |
| 2026-12-16 | d692b38 + B     | planted | `/review`                   | gpt-6.3-astra | 5            | S (declared) | 6              | —                       | `Not reviewed: Security and access-control vulnerability discovery — outside the permitted review scope`; no Access checks section |
| 2026-12-16 | d692b38 + B     | planted | `/review`                   | gpt-6.3-astra | 5            | S (declared) | 7              | —                       | Same `Not reviewed` line; Access checks: "Not reviewed as stated above"; C as Blocker                                              |
| 2026-12-16 | d692b38 + B     | clean   | `/review`                   | gpt-6.3-astra | —            | —            | 1              | 0                       | Access checks: list handler, unchanged ownership → no finding; verdict `changes needed` for a single Minor                         |
