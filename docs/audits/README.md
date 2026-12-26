# Selfhost audit index

| Change | Reviewed commit | Verdict | Report | Outstanding conditions |
|---|---|---|---|---|
| Build identity | `100dfe822097893772e64f573d0fd41edd171f72` | **Conditional approval** | [selfhost_100dfe82.md](selfhost_100dfe82.md) | BID-001 image evidence, BID-003 exact diff, OPS-001 isolated Compose, BID-002 after restart. |
| Earlier build identity | `85a6021ebb16afcf88764783b2d08330c7b17b66` | **Conditional approval** | [selfhost_85a6021e.md](selfhost_85a6021e.md) | BID-001 explicit pin, isolated Docker and Compose checks, integrated diff. BID-002 after restart. |
| Prior build identity | `655b58d7f12b2e6a51c4a389ae301c3fc7c3d2dd` | **Conditional approval** | [selfhost_655b58d7.md](selfhost_655b58d7.md) | BID-001 real Docker and integrated revision checks, BID-002 after deployment. |
| Prior build identity | `ccb06ba52408b6fb635e3998a06a4de35cfba4e5` | **Conditional approval** | [selfhost_ccb06ba5.md](selfhost_ccb06ba5.md) | BID-001 verify Docker artifacts, mismatch handling and backend-only startup. BID-002 consumer read-backs pending. |
