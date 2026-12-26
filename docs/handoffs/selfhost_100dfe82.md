# Handoff: selfhost `build-id` at 100dfe82, build identity (fourth round)

Developer handoff for the auditor on toolkit branch `build-id`, answering the conditional approval of `85a6021e`. The identity logic, `web/Dockerfile` and `stack/compose.yml` are unchanged. `bin/up` gains a guard found while writing the isolated verification that approval asks for, and its refusals now change nothing on the host.

## Versions

| Item | Value |
|---|---|
| Branch tip (code) | `100dfe822097893772e64f573d0fd41edd171f72` (`bin/up`, `README.md`) |
| Over | `85a6021ebb16afcf88764783b2d08330c7b17b66` (conditionally approved), `655b58d7`, `ccb06ba5`; `main` base `7251ae0b`. The toolkit's `main` is at `0505366e` (one unrelated `bin/backup` commit); the branch merges onto it without conflict |
| Consumer | `blockchainmint1/tsd-swap` implementation `6d643b776ae6d6026206e1d87653b20c2129d590` |

## What changed since 85a6021e

1. **Refusals change nothing.** The review noted that the script performs network setup before the comparison. The site-file write and the creation of the `edge` network now come after the identity gate. In the cases below, every refusal before the build (B, C, H, I, J) shows no Docker call other than the two proxy reads and no site file written.
2. **Proxy ownership guard.** The review asks for a separate clean toolkit checkout pinned to the implementation, on the bridge host. The last step of `bin/up` is `docker compose -f <this toolkit>/edge/compose.yml up -d`, and the proxy project is named `edge` inside that file. Run from a second checkout, Compose would find the running proxy, see that its bind mounts point at the other directory, and recreate it with the second checkout's empty `edge/sites/`: every app on the host would lose its route until `bin/up` ran again from the right directory. `bin/up` now reads which compose file the running proxy was started from (the `com.docker.compose.project.config_files` label) and stops, before any change, when it is not this directory's (J). A host without a proxy yet passes (K). The verification below is written so that the second checkout is used only for `docker build`, never for `bin/up`.
3. **The `--build` pin stays optional** in the tool, as the review records. The release procedure supplies the full SHA on every release restart (consumer handoff, step 5); without the pin, `bin/up` still refuses an unidentified or dirty checkout and still checks what the started container reports.

## Stand-in Docker test (eleven cases, verbatim; paths shortened)

```
test checkout commit: 8032dc09faf38acd03f2d5d52145cf21f7b79e4d; the proxy is running from this toolkit directory unless the case says otherwise
== A. web app, clean checkout, container reports the same commit -> exit 0
   | build 8032dc09faf38acd03f2d5d52145cf21f7b79e4d (replacing 8032dc09faf38acd03f2d5d52145cf21f7b79e4d)
   docker calls: proxy-reads=2 network=1 up=1 identity-reads=1 edge-up=1 edge-reload=1; site file written: yes
== B. web app, checkout with an untracked file -> exit 1
   | ?? untracked.txt
   | error: .../src-dirty has uncommitted or untracked changes (above); commit or remove them, then run bin/up again
   docker calls: proxy-reads=2 network=0 up=0 identity-reads=0 edge-up=0 edge-reload=0; site file written: no
== C. web app, checkout is not a git repository -> exit 1
   | error: .../src-nogit is not a git checkout; a web app is built only from a committed state
   docker calls: proxy-reads=2 network=0 up=0 identity-reads=0 edge-up=0 edge-reload=0; site file written: no
== D. backend-only app (no web service) -> exit 0
   docker calls: proxy-reads=2 network=1 up=1 identity-reads=0 edge-up=1 edge-reload=1; site file written: yes
== E. web app, clean checkout, but the started container reports another build -> exit 1
   | build 8032dc09faf38acd03f2d5d52145cf21f7b79e4d (replacing 8032dc09faf38acd03f2d5d52145cf21f7b79e4d)
   | error: the site is now served by a container that reports build '0000000000000000000000000000000000000000' with image label '8032dc09faf38acd03f2d5d52145cf21f7b79e4d', not the expected 8032dc09faf38acd03f2d5d52145cf21f7b79e4d (the build before it was 8032dc09faf38acd03f2d5d52145cf21f7b79e4d). Find out what was built; to go back, check out the previous commit and run bin/up again
   docker calls: proxy-reads=2 network=1 up=1 identity-reads=1 edge-up=0 edge-reload=0; site file written: yes
== F. web app, clean checkout, environment right but image label missing -> exit 1
   | build 8032dc09faf38acd03f2d5d52145cf21f7b79e4d
   | error: the site is now served by a container that reports build '8032dc09faf38acd03f2d5d52145cf21f7b79e4d' with image label 'none', not the expected 8032dc09faf38acd03f2d5d52145cf21f7b79e4d. Find out what was built; to go back, check out the previous commit and run bin/up again
   docker calls: proxy-reads=2 network=1 up=1 identity-reads=1 edge-up=0 edge-reload=0; site file written: yes
== G. web app with --build naming the checkout's commit -> exit 0
   | build 8032dc09faf38acd03f2d5d52145cf21f7b79e4d (replacing 8032dc09faf38acd03f2d5d52145cf21f7b79e4d)
   docker calls: proxy-reads=2 network=1 up=1 identity-reads=1 edge-up=1 edge-reload=1; site file written: yes
== H. web app with --build naming another commit -> exit 1
   | error: .../src-clean is at 8032dc09faf38acd03f2d5d52145cf21f7b79e4d, not the expected 1111111111111111111111111111111111111111; check out the reviewed commit first
   docker calls: proxy-reads=2 network=0 up=0 identity-reads=0 edge-up=0 edge-reload=0; site file written: no
== I. a malformed --build value -> exit 1
   | error: usage: bin/up <app> [--build <full 40-character commit>]
   docker calls: proxy-reads=0 network=0 up=0 identity-reads=0 edge-up=0 edge-reload=0; site file written: no
== J. the proxy is running from another toolkit directory -> exit 1
   | error: the proxy is running from /srv/other-toolkit/edge/compose.yml, not from this toolkit directory; run bin/up from there. A second copy of the toolkit must never take over the proxy
   docker calls: proxy-reads=2 network=0 up=0 identity-reads=0 edge-up=0 edge-reload=0; site file written: no
== K. no proxy running yet (first app on a host) -> exit 0
   | build 8032dc09faf38acd03f2d5d52145cf21f7b79e4d (replacing 8032dc09faf38acd03f2d5d52145cf21f7b79e4d)
   docker calls: proxy-reads=1 network=1 up=1 identity-reads=1 edge-up=1 edge-reload=1; site file written: yes
```

In the stand-in the "replacing" value is the same stub label as the post-start read; on a real host it is the label of the container that was serving before the build, and it is absent for a first start.

## Owner's verification, in the review's order

All on the bridge server, through Instance Connect. Paste outcomes only; nothing below prints a secret. `TK` is this toolkit implementation, `SHA` the bridge implementation.

### Part 1: isolated image from separate clean checkouts (before integration; nothing live is touched)

```
TK=100dfe822097893772e64f573d0fd41edd171f72; SHA=6d643b776ae6d6026206e1d87653b20c2129d590; mkdir -p ~/src
git clone -q https://github.com/blockchainmint1/selfhost ~/src/selfhost-verify && git -C ~/src/selfhost-verify checkout -q --detach $TK && git -C ~/src/selfhost-verify status --porcelain && git -C ~/src/selfhost-verify rev-parse HEAD
git clone -q https://github.com/blockchainmint1/tsd-swap ~/src/tsd-verify && git -C ~/src/tsd-verify checkout -q --detach $SHA && git -C ~/src/tsd-verify status --porcelain && git -C ~/src/tsd-verify rev-parse HEAD
docker rmi -f tsd-verify:$SHA >/dev/null 2>&1; docker build -q -f ~/src/selfhost-verify/web/Dockerfile --build-arg BUILD_ID=$SHA -t tsd-verify:$SHA ~/src/tsd-verify \
  && docker image inspect -f 'image {{.Id}}  label {{index .Config.Labels "org.opencontainers.image.revision"}}' tsd-verify:$SHA \
  && docker run --rm tsd-verify:$SHA printenv BUILD_ID \
  && docker run --rm tsd-verify:$SHA sh -c "grep -rl $SHA .output/server .output/public | sort"
```

| Line | Expected |
|---|---|
| Two `rev-parse` lines, nothing before each | `TK`, then `SHA` (both checkouts clean and at the pinned commit) |
| `docker build -q` | `sha256:<image id>`; the tag is removed first, so a failed build leaves nothing to test by mistake |
| `image … label …` | the same image id, label `SHA` |
| `printenv BUILD_ID` | `SHA` (runtime) |
| `grep -rl` | exactly two paths: `.output/public/assets/<name>.js` (client bundle) and `.output/server/_ssr/<name>.mjs` (server bundle) |

### Part 2: integration and the integrated-tree check (after the auditor's clearance of `100dfe82`; the owner says who merges)

`build-id` is merged into the toolkit's `main` (a merge commit, since `main` moved), then on the bridge server:

```
cd ~/selfhost && git fetch origin && git checkout main && git pull --ff-only && git rev-parse HEAD && git status --porcelain --untracked-files=no
git diff $TK HEAD --stat -- bin/up web/Dockerfile stack/compose.yml && echo "integrated tree: the three release files equal $TK"
```

Expected: the integrated `HEAD` (recorded in the release record), no status lines, and the `integrated tree` line with nothing before it (an empty diff).

### Part 3: real Compose starts in isolation (from the integrated `~/selfhost`, disposable apps, nothing live is touched)

The second checkout is not used for `bin/up`; the guard refuses it. The disposable apps get names of their own, their own databases and throwaway domains (`.invalid` is reserved and resolves nowhere), so the proxy carries two short-lived routes that `bin/rm-app` removes again. Run at a quiet time, after `bin/status` has shown the memory headroom.

Backend-only, with the full migration chain of the implementation on the real database image (a fresh database, no live data):

```
cd ~/selfhost && bin/status
bin/new-app tsd-stage stage.tsd.invalid && bin/up tsd-stage
bin/migrate tsd-stage ~/src/tsd-verify
docker compose --env-file apps/tsd-stage/.env -f stack/compose.yml exec -T db psql -U supabase_admin -d postgres -At \
  -c "select version from supabase_migrations.schema_migrations order by applied_at desc limit 1" \
  -c "select partner, enabled, secret is null as no_key from public.receiving_partners order by partner" \
  -c "select count(*) from cron.job"
docker compose --env-file apps/tsd-stage/.env -f stack/compose.yml exec -T db psql -U supabase_admin -d postgres -Atc "select cron.unschedule(jobid) from cron.job" >/dev/null 2>&1 || true
bin/rm-app tsd-stage
```

Web, pinned, with the identity read from inside the container and both refusals for real:

```
cd ~/selfhost && bin/new-app tsd-verify verify.tsd.invalid --web ~/src/tsd-verify && bin/up tsd-verify --build $SHA
V=(docker compose --env-file apps/tsd-verify/.env -f stack/compose.yml)
"${V[@]}" exec -T web printenv BUILD_ID
"${V[@]}" exec -T web sh -c "grep -rl $SHA .output/server .output/public | sort"
"${V[@]}" exec -T web node -e 'fetch("http://127.0.0.1:3000/").then(r => r.text()).then(t => console.log(t.match(/data-commit-sha="[^"]*"/)[0]))'
docker inspect -f '{{index .Config.Labels "org.opencontainers.image.revision"}}' "$("${V[@]}" ps -q web)"
bin/up tsd-verify --build 1111111111111111111111111111111111111111
touch ~/src/tsd-verify/untracked.txt && bin/up tsd-verify --build $SHA; rm ~/src/tsd-verify/untracked.txt
bin/rm-app tsd-verify
docker rmi tsd-verify-web tsd-verify:$SHA; rm -rf ~/src/tsd-verify ~/src/selfhost-verify; bin/status
```

| Step | Expected |
|---|---|
| `bin/up tsd-stage` | no `build` line (backend-only); ends with a table of `tsd-stage-db-1` (healthy), `tsd-stage-auth-1`, `tsd-stage-rest-1` running |
| `bin/migrate` | `applying …` lines, then `done: 127 applied, 0 already in place` |
| Read-back | `drizzle:0087_receiving_partners_console_only`; then exactly `cannabiscoins\|t\|t` and `np-give\|t\|t` (the seed: on, no key); then the number of scheduled jobs the migrations create, which the next line unschedules so the throwaway database calls no old hook address while it exists |
| `bin/up tsd-verify --build $SHA` | `build 6d643b77…` with no "replacing" (first start), the image build, then a table of four `tsd-verify-*` containers; no error, so the script's own identity check passed on a real container |
| `printenv`, label | `SHA` twice |
| `grep -rl` | the same two bundle paths as Part 1 |
| `node -e` | `data-commit-sha="6d643b776ae6d6026206e1d87653b20c2129d590"` (fresh HTML from the running server) |
| Wrong pin | `error: /root/src/tsd-verify is at 6d643b77…, not the expected 1111…; check out the reviewed commit first`; nothing restarted |
| Untracked file | `?? untracked.txt`, then `error: /root/src/tsd-verify has uncommitted or untracked changes (above); …`; nothing restarted |
| `bin/rm-app` | type the app name; `removed …`; the final `bin/status` equals the first |

The status endpoint and the heartbeat are not checked here: the disposable app's database API is behind its throwaway domain, so the endpoint answers 500 by design. They are the release checks (consumer handoff, verification rows 3 to 6; BID-002).

## Limitations

Docker is still unavailable to the developer; the script logic is stand-in tested, the application's handling of the marker is tested with real builds, and the image, the Compose starts and the refusals are verified by the owner's runs above. The guard compares resolved paths; a proxy started from a path that no longer exists is reported as a mismatch, which is the safe side.
