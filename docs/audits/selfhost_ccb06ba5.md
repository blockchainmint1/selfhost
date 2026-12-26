# Selfhost · Build identity

**Conditional approval** for `build-id` at `ccb06ba52408b6fb635e3998a06a4de35cfba4e5` only. This review does not clear the TSD migration.

[Comparison from main 7251ae0bd22241b2c33ef613da239bced41e07ca](https://github.com/blockchainmint1/selfhost/compare/7251ae0bd22241b2c33ef613da239bced41e07ca...ccb06ba52408b6fb635e3998a06a4de35cfba4e5) · [Consumer handoff](https://github.com/blockchainmint1/tsd-swap/blob/5372d9d4c51b9f154466a22a21088c72daabefe9/docs/handoffs/tsd-swap_6d643b77.md) · [Original finding](https://github.com/blockchainmint1/tsd-swap/blob/auditor/reports/docs/audits/tsd-swap_a2a229f3.md)

One commit changes README, startup script, Compose and Dockerfile. No package change or automated test added. Reviewed against TSD `6d643b776ae6d6026206e1d87653b20c2129d590`.

## BID-001 · Medium · Partial · Verify the built image

`bin/up:10–15` reads the application checkout, marks tracked differences and exports its revision. `stack/compose.yml:203–209` supplies the context and argument. `web/Dockerfile:5,21–22,95–98` copies the context, sets the builder environment and repeats the argument for the runtime environment and revision label. The source path is consistent with the proposed design.

The script still proceeds with an empty or dirty stamp. The tracked diff also omits untracked inputs that may enter the Docker context. A label alone cannot establish artifact provenance. The developer reports syntax checks only. I did not run Docker or observe a rollout.

**Acceptance and order** — Before operational use, build from a clean isolated checkout of the intended application SHA with the reviewed toolkit. Verify the build output, both application bundles, runtime variable and image label against that full application SHA. Show that the release procedure stops on missing, dirty or mismatched identity. Smoke-test startup for a backend-only app as the script is shared. Retain sanitized results for review.

After owner authorization, deploy the verified revision. BID-002 remains **open** on the consumer until fresh HTML, status and a post-restart heartbeat agree. The application owner retains the release decision.
