# Selfhost · Shared proxy and build identity

**Conditional approval** for `build-id` code `100dfe822097893772e64f573d0fd41edd171f72` only. Part 1 may proceed independently. Hold integration pending its results. Revise the verification procedure before parts 2 and 3.

[Prior report](selfhost_85a6021e.md) · [Code comparison](https://github.com/blockchainmint1/selfhost/compare/85a6021ebb16afcf88764783b2d08330c7b17b66...100dfe822097893772e64f573d0fd41edd171f72) · [Main comparison](https://github.com/blockchainmint1/selfhost/compare/0505366ed9b8b81b0755e83bf48ebf4171c36c9d...100dfe822097893772e64f573d0fd41edd171f72) · [Handoff](https://github.com/blockchainmint1/selfhost/blob/fcc61a759cba65b6a46b6bf74a82f20b0bfaf29d/docs/handoffs/selfhost_100dfe82.md)

The handoff is one documentation commit beyond the code. Main has a separate backup change. The latest implementation edits README and bin/up. I reviewed the source and eleven developer-reported stand-in cases, including a different proxy directory and first startup. No real Docker results were supplied.

## BID-001 · Medium · Partial

[bin/up lines 12–41](https://github.com/blockchainmint1/selfhost/blob/100dfe822097893772e64f573d0fd41edd171f72/bin/up#L12-L41) checks a detected proxy’s configuration path and moves site writing after the prechecks. Use the explicit application pin. Part 1 should use fresh, unused scratch directories and an unused image tag. Stop on any clone, checkout or build failure. Check both clean HEADs, matching image IDs, label, runtime value and separate client and server paths for `6d643b776ae6d6026206e1d87653b20c2129d590`. Do not invoke bin/up from the scratch checkout. No forced deletion of an existing image is needed.

## BID-003 · Medium · Open · Integration check

Handoff part 2 chains a success message to git diff --stat. Git normally returns success even when files differ. The message can contradict the displayed changes.

**Acceptance** — Record clean integrated HEAD and require exit zero with no output from the following check. A deliberate difference in a disposable copy must return nonzero.

```sh
git -C ~/selfhost diff --exit-code 100dfe822097893772e64f573d0fd41edd171f72 HEAD -- bin/up web/Dockerfile stack/compose.yml
```

## OPS-001 · High · Open · Shared routing during tests

Handoff part 3 creates disposable applications on the bridge host. [bin/up lines 41–56](https://github.com/blockchainmint1/selfhost/blob/100dfe822097893772e64f573d0fd41edd171f72/bin/up#L41-L56) writes a site, reconciles the shared edge service and reloads Caddy. [bin/rm-app line 13](https://github.com/blockchainmint1/selfhost/blob/100dfe822097893772e64f573d0fd41edd171f72/bin/rm-app#L13) reloads it again. Temporary domains do not isolate those operations. A failed test or cleanup could affect unrelated routes. The guard handles a known path mismatch, while failed discovery or an empty inspection result can still allow continuation.

**Acceptance** — Use a disposable Docker host or daemon with its own proxy, network and storage for both Compose tests. Verify successful backend and web starts, migration results, identity and expected refusals, then cleanup. Confirm the production proxy was outside the test environment. Before real use, verify the existing proxy directory independently if discovery is inconclusive. Treat a post-start mismatch as a possible service change.

## Order

Collect part 1 results, obtain owner authorization for integration, satisfy BID-003 and OPS-001, then return for release review. BID-002 stays open for fresh consumer read-backs. No deployment or merge performed.
