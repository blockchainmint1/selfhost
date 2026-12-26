# Handoff: selfhost `build-id` at 655b58d7, build identity (second round)

Developer handoff for the auditor on the toolkit branch `build-id`, answering the conditional approval of `ccb06ba5` (BID-001, "Verify the built image").

## Versions

| Item | Value |
|---|---|
| Branch tip | `655b58d7f12b2e6a51c4a389ae301c3fc7c3d2dd` (`bin/up`, `README.md`) |
| Over | `ccb06ba52408b6fb635e3998a06a4de35cfba4e5` (reviewed), over `main` `7251ae0bd22241b2c33ef613da239bced41e07ca` |
| Consumer | `blockchainmint1/tsd-swap` `dev` at `6d643b776ae6d6026206e1d87653b20c2129d590`; its handoff `docs/handoffs/tsd-swap_6d643b77.md` |

## What changed since ccb06ba5

The review found that `bin/up` still proceeded with an empty or dirty stamp, that the dirty check ignored untracked files that enter the Docker context, and that a label alone establishes nothing. `655b58d7` makes identity a condition of the release rather than a note on it:

- For an app whose profiles include `web`, the checkout must be a git repository (`rev-parse HEAD` yields a 40-hex commit) with an empty `git status --porcelain`, which covers modified, staged and untracked files. Otherwise `bin/up` stops before any Docker call, printing the offending paths.
- After `up -d --build --wait`, the web container must report the commit in `printenv BUILD_ID` and on the image label `org.opencontainers.image.revision`. Otherwise `bin/up` stops before the edge reload with both observed values and the expected commit.
- The `-dirty` stamp is gone: nothing unidentifiable is built.
- Apps without a web service (database and sign-in only, such as a staging copy) are not affected; no `BUILD_ID` is required of them.
- README: the paragraph under "Day to day" describes the refusal.

## Test of the script logic (stand-in Docker)

Docker is not available in the developer's container. The script's decisions were exercised against a stand-in `docker` on `PATH` that records every call and answers the two identity reads from variables. Test checkout commit `8032dc09faf38acd03f2d5d52145cf21f7b79e4d` (a throwaway repository). Output, verbatim:

```
== A. web app, clean checkout, container reports the same commit -> exit 0
   | build 8032dc09faf38acd03f2d5d52145cf21f7b79e4d
   docker calls: up=1 identity-reads=1 edge-reload=1
== B. web app, checkout with an untracked file -> exit 1
   | ?? untracked.txt
   | error: .../src-dirty has uncommitted or untracked changes (above); commit or remove them, then run bin/up again
   docker calls: up=0 identity-reads=0 edge-reload=0
== C. web app, checkout is not a git repository -> exit 1
   | error: .../src-nogit is not a git checkout; a web app is built only from a committed state
   docker calls: up=0 identity-reads=0 edge-reload=0
== D. backend-only app (no web service) -> exit 0
   docker calls: up=1 identity-reads=0 edge-reload=1
== E. web app, clean checkout, but the started container reports another build -> exit 1
   | build 8032dc09faf38acd03f2d5d52145cf21f7b79e4d
   | error: the web container reports build '0000000000000000000000000000000000000000' and image label '8032dc09faf38acd03f2d5d52145cf21f7b79e4d', expected 8032dc09faf38acd03f2d5d52145cf21f7b79e4d; do not go on until you know what was built
   docker calls: up=1 identity-reads=1 edge-reload=0
== F. web app, clean checkout, environment right but image label missing -> exit 1
   | build 8032dc09faf38acd03f2d5d52145cf21f7b79e4d
   | error: the web container reports build '8032dc09faf38acd03f2d5d52145cf21f7b79e4d' and image label 'none', expected 8032dc09faf38acd03f2d5d52145cf21f7b79e4d; do not go on until you know what was built
   docker calls: up=1 identity-reads=1 edge-reload=0
```

Paths shortened to `...`. `bash -n bin/up` passes; the compose file is unchanged since `ccb06ba5`.

## Application side, verified here

The consumer's build was made twice from a clean worktree at `6d643b77…` with the Dockerfile's exact recipe (`NITRO_PRESET=node-server BUILD_ID=<commit> bunx vite build`): the commit appears in the server output (`.output/server/_ssr/build-id-*.mjs`) and in one browser asset, `/api/public/status` answers `"build": "<commit>"` and the root element carries `data-commit-sha="<commit>"`. The published version `3df76d7c` predates the marker and answers neither; its image will still carry the label and environment value once built with this toolkit.

## Isolated Docker verification for the owner (before operational use)

On the bridge server, without touching the live app. `SHA` is the full application commit the auditor cleared.

```
cd ~/selfhost && git fetch origin && git checkout build-id && git pull --ff-only     # or main, once merged
SHA=6d643b776ae6d6026206e1d87653b20c2129d590
git clone -q https://github.com/blockchainmint1/tsd-swap ~/src/tsd-verify && git -C ~/src/tsd-verify checkout -q --detach $SHA && git -C ~/src/tsd-verify status --porcelain
docker build -q -f ~/selfhost/web/Dockerfile --build-arg BUILD_ID=$SHA -t tsd-verify ~/src/tsd-verify
docker run --rm tsd-verify printenv BUILD_ID
docker inspect -f '{{index .Config.Labels "org.opencontainers.image.revision"}}' tsd-verify
docker run --rm tsd-verify sh -c "grep -rl $SHA .output/server .output/public | sort"
docker rmi tsd-verify && rm -rf ~/src/tsd-verify
```

Expected: an empty status line, then the SHA from the environment, the SHA from the label, and at least two paths (one under `.output/server/_ssr/`, one under `.output/public/assets/`). The browser-facing checks (`/api/public/status`, the root element, the heartbeat row) follow at the release's restart, as the consumer handoff lists; BID-002 closes on those.

## Limitations

No Docker here, so the image build and the compose wiring were not executed by the developer; the script logic was tested against a stand-in and the application's handling of `BUILD_ID` against real builds. The owner's isolated build above is the first real run.
