# Selfhost · Pinned restart review

**Conditional approval** for `build-id` implementation `85a6021ebb16afcf88764783b2d08330c7b17b66` only.

[Previous report](selfhost_655b58d7.md) · [Delta from prior code](https://github.com/blockchainmint1/selfhost/compare/655b58d7f12b2e6a51c4a389ae301c3fc7c3d2dd...85a6021ebb16afcf88764783b2d08330c7b17b66) · [Current main comparison](https://github.com/blockchainmint1/selfhost/compare/0505366ed9b8b81b0755e83bf48ebf4171c36c9d...85a6021ebb16afcf88764783b2d08330c7b17b66) · [Handoff](https://github.com/blockchainmint1/selfhost/blob/0972728f08fcf3307b1267f9f26e56e272b69f69/docs/handoffs/selfhost_85a6021e.md)

Branch tip `0972728f08fcf3307b1267f9f26e56e272b69f69` adds only the handoff. Main diverged at `7251ae0bd22241b2c33ef613da239bced41e07ca` and includes a backup change. The implementation updates README and bin/up. Existing Compose and Dockerfile wiring remains.

## BID-001 · Medium · Partial

[bin/up lines 5–38](https://github.com/blockchainmint1/selfhost/blob/85a6021ebb16afcf88764783b2d08330c7b17b66/bin/up#L5-L38) accepts an optional expected commit. For web builds an explicit mismatch stops before Compose starts the application. Without the flag a clean wrong checkout can still pass. The script performs network setup before the comparison. After Compose, it compares the runtime environment and container label. The previous label may be absent. Neither label establishes which revision is serving external traffic.

The handoff reports nine stand-in cases including correct, incorrect and malformed pins. I reviewed the code and supplied results statically. No real image or Compose evidence was supplied.

**Acceptance and order**

1. Use a separate clean checkout pinned to the implementation above. The handoff’s branch checkout yields the later documentation SHA. Build the isolated TSD image from `6d643b776ae6d6026206e1d87653b20c2129d590` and check that SHA in the runtime variable, image label and each of the server and client bundles. Use a fresh image ID so a failed build cannot reuse an older tag.
2. Retain the prior isolated web and backend-only Compose checks. The proposed production-first Compose check leaves startup untested before cutover. Disposable fixtures suffice without copying live data.
3. After authorized integration, verify a clean toolkit checkout, record integrated HEAD and compare bin/up, web/Dockerfile and stack/compose.yml directly against the implementation SHA. Require a successful empty diff. Use the explicit application pin on release. Stop on mismatch and verify actual service state before recovery.

BID-002 remains open until the consumer’s fresh HTML, status and heartbeat agree. No merge or release performed.
