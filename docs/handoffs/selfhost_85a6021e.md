# Handoff: selfhost `build-id` at 85a6021e, build identity (third round)

Developer handoff for the auditor on toolkit branch `build-id`, answering the conditional approval of `655b58d7`. The reviewed logic is unchanged; two remarks from that review are addressed.

## Versions

| Item | Value |
|---|---|
| Branch tip (code) | `85a6021ebb16afcf88764783b2d08330c7b17b66` (`bin/up`, `README.md`) |
| Over | `655b58d7f12b2e6a51c4a389ae301c3fc7c3d2dd` (conditionally approved), `ccb06ba5`, `main` base `7251ae0b`; the toolkit's `main` is at `0505366e` (one unrelated `bin/backup` commit); the branch merges onto it without conflict |
| Consumer | `blockchainmint1/tsd-swap` implementation `6d643b776ae6d6026206e1d87653b20c2129d590` |

## What changed since 655b58d7

1. **"A clean checkout of the wrong revision can still agree with its own label."** `bin/up <app> --build <commit>` refuses, before any Docker call, when the checkout is not at exactly that commit. The release order calls it with the reviewed commit, so the pin is mechanical, not a reading of `rev-parse` by eye. A malformed value is refused with the usage line.
2. **"A failed check does not establish that the previous version remains active."** Correct: after `up -d --build` the new container serves the site through the unchanged edge route. `bin/up` now reads the revision label of the container serving the site before it builds and prints `build <new> (replacing <previous>)`; a failed identity check says that the site is now served by the new container, which build it reports, which build it replaced, and how to go back (check out the previous commit, run `bin/up` again).

## Stand-in Docker test (nine cases, verbatim; paths shortened)

```
test checkout commit: 8032dc09faf38acd03f2d5d52145cf21f7b79e4d
== A. web app, clean checkout, container reports the same commit -> exit 0
   | build 8032dc09faf38acd03f2d5d52145cf21f7b79e4d (replacing 8032dc09faf38acd03f2d5d52145cf21f7b79e4d)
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
   | build 8032dc09faf38acd03f2d5d52145cf21f7b79e4d (replacing 8032dc09faf38acd03f2d5d52145cf21f7b79e4d)
   | error: the site is now served by a container that reports build '0000000000000000000000000000000000000000' with image label '8032dc09faf38acd03f2d5d52145cf21f7b79e4d', not the expected 8032dc09faf38acd03f2d5d52145cf21f7b79e4d (the build before it was 8032dc09faf38acd03f2d5d52145cf21f7b79e4d). Find out what was built; to go back, check out the previous commit and run bin/up again
   docker calls: up=1 identity-reads=1 edge-reload=0
== F. web app, clean checkout, environment right but image label missing -> exit 1
   | build 8032dc09faf38acd03f2d5d52145cf21f7b79e4d
   | error: the site is now served by a container that reports build '8032dc09faf38acd03f2d5d52145cf21f7b79e4d' with image label 'none', not the expected 8032dc09faf38acd03f2d5d52145cf21f7b79e4d. Find out what was built; to go back, check out the previous commit and run bin/up again
   docker calls: up=1 identity-reads=1 edge-reload=0
== G. web app with --build naming the checkout's commit -> exit 0
   | build 8032dc09faf38acd03f2d5d52145cf21f7b79e4d (replacing 8032dc09faf38acd03f2d5d52145cf21f7b79e4d)
   docker calls: up=1 identity-reads=1 edge-reload=1
== H. web app with --build naming another commit -> exit 1
   | error: .../src-clean is at 8032dc09faf38acd03f2d5d52145cf21f7b79e4d, not the expected 1111111111111111111111111111111111111111; check out the reviewed commit first
   docker calls: up=0 identity-reads=0 edge-reload=0
== I. a malformed --build value -> exit 1
   | error: usage: bin/up <app> [--build <full 40-character commit>]
   docker calls: up=0 identity-reads=0 edge-reload=0
```

In the stand-in, the "replacing" value is the same stub label as the post-start read; on a real server it is the label of the container that was serving before the build.

## Owner's real-Docker verification, as the review orders it

On the bridge server, before any use of the branch for a release. Nothing here touches the live app.

```
cd ~/selfhost && git fetch origin && git checkout build-id && git pull --ff-only && git rev-parse HEAD      # expect 85a6021ebb16afcf88764783b2d08330c7b17b66, or the merged main that contains it
SHA=6d643b776ae6d6026206e1d87653b20c2129d590
git clone -q https://github.com/blockchainmint1/tsd-swap ~/src/tsd-verify && git -C ~/src/tsd-verify checkout -q --detach $SHA
git -C ~/src/tsd-verify rev-parse HEAD; git -C ~/src/tsd-verify status --porcelain                       # the SHA, then nothing
docker build -q -f ~/selfhost/web/Dockerfile --build-arg BUILD_ID=$SHA -t tsd-verify ~/src/tsd-verify
docker run --rm tsd-verify printenv BUILD_ID                                                               # the SHA (runtime)
docker inspect -f '{{index .Config.Labels "org.opencontainers.image.revision"}}' tsd-verify              # the SHA (image)
docker run --rm tsd-verify sh -c "grep -rl $SHA .output/server .output/public | sort"                     # one path under .output/server/_ssr/, one under .output/public/assets/
docker rmi tsd-verify && rm -rf ~/src/tsd-verify
```

The real Compose starts the review asks for come with the release itself: `bin/up tsd-stage` (backend-only, in the staging procedure, if the owner runs it) and `bin/up tsd-swap --build $SHA` (web) at the release's restart, each followed by the identity checks in the consumer handoff. After the verification the owner merges `build-id` into `main` (fast-forward is not possible because `main` moved; a merge commit is expected) and pulls on the server; the release uses the merged tree, whose `bin/up`, `web/Dockerfile` and `stack/compose.yml` must equal the branch's (`git diff build-id main -- bin/up web/Dockerfile stack/compose.yml` prints nothing).

## Limitations

Docker is still unavailable to the developer; the script logic is stand-in tested, the application's handling of the marker is tested with real builds, and the image is verified by the owner's run above.
