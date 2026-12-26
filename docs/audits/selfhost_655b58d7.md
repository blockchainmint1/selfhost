# Selfhost · Build identity re-review

**Conditional approval** for `build-id` at `655b58d7f12b2e6a51c4a389ae301c3fc7c3d2dd` only.

[Prior report](selfhost_ccb06ba5.md) · [Implementation delta](https://github.com/blockchainmint1/selfhost/compare/ccb06ba52408b6fb635e3998a06a4de35cfba4e5...655b58d7f12b2e6a51c4a389ae301c3fc7c3d2dd) · [Comparison from common base 7251ae0bd22241b2c33ef613da239bced41e07ca](https://github.com/blockchainmint1/selfhost/compare/7251ae0bd22241b2c33ef613da239bced41e07ca...655b58d7f12b2e6a51c4a389ae301c3fc7c3d2dd) · [Handoff at ac516d65260bb26de7f80dc5572fc3638498759e](https://github.com/blockchainmint1/selfhost/blob/ac516d65260bb26de7f80dc5572fc3638498759e/docs/handoffs/selfhost_655b58d7.md)

The handoff follows the code by one documentation commit. Main `0505366ed9b8b81b0755e83bf48ebf4171c36c9d` diverged by one backup-script commit. The branch has two commits beyond the common base. Check the integrated tree before use. No merge was performed.

## BID-001 · Medium · Partial

[bin/up lines 10–30](https://github.com/blockchainmint1/selfhost/blob/655b58d7f12b2e6a51c4a389ae301c3fc7c3d2dd/bin/up#L10-L30) check the web profile, full checkout SHA and porcelain status before Compose. The runtime variable and container revision label must agree with HEAD after startup. Backend-only starts skip the identity checks. The earlier Dockerfile and Compose wiring is unchanged.

The developer’s six simulated Docker cases cover a clean build, untracked files, missing Git repository, backend-only start, wrong runtime identity and missing label. I inspected the script and handoff statically. No real Docker run was supplied or independently executed.

A clean checkout of the wrong revision can still agree with its own label. The mismatch check runs after Compose starts the service, so a failed check does not establish that the previous version remains active.

**Acceptance and release order** — Before deployment, compare the clean checkout to the approved application SHA independently. Run the isolated Docker check for TSD `6d643b776ae6d6026206e1d87653b20c2129d590`. Verify the image label, runtime variable and separate server and client bundle matches. Confirm real Compose web and backend-only startup in isolation. Stop on mismatch and check which version is actually serving before recovery. After owner approval and deployment, BID-002 remains open until fresh HTML, status and heartbeat match. This verdict grants no migration authorization.
