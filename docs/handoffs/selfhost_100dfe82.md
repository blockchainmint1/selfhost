# Handoff: selfhost `build-id` at 100dfe82, build identity (fourth round)

Developer handoff for the auditor on toolkit branch `build-id`, answering the conditional approval of `85a6021e`. **Revision 2** answers BID-003 (the integration check) and OPS-001 (shared routing during tests) with procedure changes only; the code at `100dfe82` is unchanged, so part 1 results stay valid. The identity logic, `web/Dockerfile` and `stack/compose.yml` are unchanged. `bin/up` gains a guard found while writing the isolated verification that approval asks for, and its refusals now change nothing on the host.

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

## Answers to BID-003 and OPS-001

- **BID-003 (integration check).** Correct: `git diff` returns success whether or not files differ, so the chained message could contradict the listed changes. Part 2 now uses `git diff --exit-code` in two forms, implementation commit against the integrated commit and implementation commit against the working tree that actually runs, and shows on a disposable copy that a deliberate difference returns non-zero.
- **OPS-001 (shared routing during tests).** Correct: `bin/up` writes a site, reconciles the shared proxy and reloads it, and `bin/rm-app` reloads it again; a throwaway domain does not isolate those operations, and the guard protects only against a second toolkit directory. Part 3 therefore moves off the bridge host entirely, to a disposable Docker host with its own proxy, network and storage, where the toolkit runs at the implementation commit and creates its proxy from nothing (the first-start case K). The bridge host sees no Compose test at all. For the guard's inconclusive cases (discovery failing or an empty label), the release procedure reads the proxy's directory independently on the bridge server before the pinned restart (consumer handoff, step 5), and a mismatch after the start is treated as a possible service change.

## Owner's verification, in the review's order

Paste outcomes only; nothing below prints a secret. `TK` is this toolkit implementation, `SHA` the bridge implementation.

### Part 1: isolated image from fresh scratch checkouts (bridge server; nothing live is touched)

Fresh directories from `mktemp`, an image tag that has never been used, and one chain that stops at the first failure. `bin/up` is not invoked from the scratch checkout.

```
TK=100dfe822097893772e64f573d0fd41edd171f72; SHA=6d643b776ae6d6026206e1d87653b20c2129d590; D=$(mktemp -d ~/verify.XXXXXX); TAG=tsd-verify:$(date +%Y%m%d%H%M%S); echo "$D $TAG"
git clone -q https://github.com/blockchainmint1/selfhost $D/selfhost && git -C $D/selfhost checkout -q --detach $TK && git -C $D/selfhost status --porcelain && git -C $D/selfhost rev-parse HEAD \
  && git clone -q https://github.com/blockchainmint1/tsd-swap $D/tsd && git -C $D/tsd checkout -q --detach $SHA && git -C $D/tsd status --porcelain && git -C $D/tsd rev-parse HEAD \
  && docker build -q -f $D/selfhost/web/Dockerfile --build-arg BUILD_ID=$SHA -t $TAG $D/tsd \
  && docker image inspect -f 'image {{.Id}}  label {{index .Config.Labels "org.opencontainers.image.revision"}}' $TAG \
  && docker run --rm $TAG printenv BUILD_ID \
  && docker run --rm $TAG sh -c "grep -rl $SHA .output/server .output/public | sort" \
  && echo "part 1 complete"
```

| Line | Expected |
|---|---|
| `echo` | the scratch directory and the tag, both new |
| Two `rev-parse` lines, nothing before each | `TK`, then `SHA` (both checkouts clean and at the pinned commit) |
| `docker build -q` | `sha256:<image id>` |
| `image … label …` | the same image id, label `SHA` |
| `printenv BUILD_ID` | `SHA` (runtime) |
| `grep -rl` | exactly two paths: `.output/public/assets/<name>.js` (client bundle) and `.output/server/_ssr/<name>.mjs` (server bundle) |
| last line | `part 1 complete`; absent if any step failed |

Keep `$D` until part 2's demonstration has used it, then `docker rmi $TAG; rm -rf $D`.

### Part 2: integration and the integrated-tree check (after the auditor's clearance; the owner says who merges)

First, on the scratch copy from part 1, the proof that the check can fail (a deliberate difference, in the working tree and then committed):

```
echo '# deliberate difference' >> $D/selfhost/bin/up
git -C $D/selfhost diff --exit-code $TK -- bin/up web/Dockerfile stack/compose.yml >/dev/null; echo "working-tree form, deliberate difference: exit $?"
git -C $D/selfhost -c user.name=verify -c user.email=verify@example.invalid commit -qam 'deliberate difference' && git -C $D/selfhost diff --exit-code $TK HEAD -- bin/up web/Dockerfile stack/compose.yml >/dev/null; echo "commit form, deliberate difference: exit $?"
docker rmi $TAG; rm -rf $D
```

Expected: `exit 1` twice.

Then `build-id` is merged into the toolkit's `main` (a merge commit, since `main` moved), and on the bridge server:

```
cd ~/selfhost && git fetch origin && git checkout main && git pull --ff-only && git rev-parse HEAD && git status --porcelain --untracked-files=no
git diff --exit-code $TK HEAD -- bin/up web/Dockerfile stack/compose.yml; echo "commit form: exit $?"
git diff --exit-code $TK -- bin/up web/Dockerfile stack/compose.yml; echo "working-tree form: exit $?"
```

Expected: the integrated `HEAD` (recorded in the release record), no status lines, no diff output, and `exit 0` twice. Any output or a non-zero exit stops the integration.

### Part 3: real Compose starts on a disposable Docker host (the bridge host runs no test)

A machine that runs nothing else and is thrown away afterwards: a fresh instance as the README's section 1 describes (Ubuntu 24.04, t3.large, 30 GB disk is enough here), or any machine of the owner's with Docker and nothing else on it. Launching and terminating an instance are AWS writes: not within ten minutes of a publish or a migration (none is near). No DNS, no inbound rule and no real domain are needed; the proxy the toolkit creates there obtains no certificate for the throwaway names, which changes nothing.

```
sudo -i
curl -fsSL https://get.docker.com | sh
TK=100dfe822097893772e64f573d0fd41edd171f72; SHA=6d643b776ae6d6026206e1d87653b20c2129d590
git clone -q https://github.com/blockchainmint1/selfhost ~/selfhost && git -C ~/selfhost checkout -q --detach $TK && git -C ~/selfhost status --porcelain && git -C ~/selfhost rev-parse HEAD
mkdir -p ~/src && git clone -q https://github.com/blockchainmint1/tsd-swap ~/src/tsd-verify && git -C ~/src/tsd-verify checkout -q --detach $SHA && git -C ~/src/tsd-verify status --porcelain && git -C ~/src/tsd-verify rev-parse HEAD
docker ps -a --format '{{.Names}}'; docker network ls --format '{{.Name}}' | grep -c '^edge$'
```

Expected: `TK`, then `SHA`, each clean; `docker ps -a` prints nothing and the network count is `0`: there is no proxy and no app on this host, so the production proxy is outside the test environment by construction.

Backend-only, with the full migration chain of the implementation on the real database image (a fresh database, no live data); this first `bin/up` also creates the host's own proxy and network:

```
cd ~/selfhost && bin/new-app tsd-stage stage.tsd.invalid && bin/up tsd-stage
bin/migrate tsd-stage ~/src/tsd-verify
docker compose --env-file apps/tsd-stage/.env -f stack/compose.yml exec -T db psql -U supabase_admin -d postgres -At \
  -c "select version from supabase_migrations.schema_migrations order by applied_at desc limit 1" \
  -c "select partner, enabled, secret is null as no_key from public.receiving_partners order by partner" \
  -c "select count(*) from cron.job"
docker compose --env-file apps/tsd-stage/.env -f stack/compose.yml exec -T db psql -U supabase_admin -d postgres -Atc "select cron.unschedule(jobid) from cron.job" >/dev/null 2>&1 || true
```

Web, pinned, with the identity read from inside the container and both refusals for real:

```
cd ~/selfhost && bin/new-app tsd-verify verify.tsd.invalid --web ~/src/tsd-verify && bin/up tsd-verify --build $SHA
V=(docker compose --env-file apps/tsd-verify/.env -f stack/compose.yml)
"${V[@]}" exec -T web printenv BUILD_ID
"${V[@]}" exec -T web sh -c "grep -rl $SHA .output/server .output/public | sort"
"${V[@]}" exec -T web node -e 'fetch("http://127.0.0.1:3000/").then(r => r.text()).then(t => console.log(t.match(/data-commit-sha="[^"]*"/)[0]))'
docker inspect -f '{{index .Config.Labels "org.opencontainers.image.revision"}}' "$("${V[@]}" ps -q web)"
docker inspect -f '{{index .Config.Labels "com.docker.compose.project.config_files"}}' "$(docker compose -f ~/selfhost/edge/compose.yml ps -q caddy)"
bin/up tsd-verify --build 1111111111111111111111111111111111111111
touch ~/src/tsd-verify/untracked.txt && bin/up tsd-verify --build $SHA; rm ~/src/tsd-verify/untracked.txt
bin/status
```

Then the instance is terminated (or `bin/rm-app` for both apps on a machine that stays).

| Step | Expected |
|---|---|
| `bin/up tsd-stage` | no `build` line (backend-only); the proxy image is pulled and started; ends with a table of `tsd-stage-db-1` (healthy), `tsd-stage-auth-1`, `tsd-stage-rest-1` running |
| `bin/migrate` | `applying …` lines, then `done: 127 applied, 0 already in place` |
| Read-back | `drizzle:0087_receiving_partners_console_only`; then exactly `cannabiscoins\|t\|t` and `np-give\|t\|t` (the seed: on, no key); then the number of scheduled jobs the migrations create, which the next line unschedules so the throwaway database calls no old hook address while it exists |
| `bin/up tsd-verify --build $SHA` | `build 6d643b77…` with no "replacing" (first start), the image build, then a table of four `tsd-verify-*` containers; no error, so the script's own identity check passed on a real container |
| `printenv`, revision label | `SHA` twice |
| `grep -rl` | the same two bundle paths as part 1 |
| `node -e` | `data-commit-sha="6d643b776ae6d6026206e1d87653b20c2129d590"` (fresh HTML from the running server) |
| Proxy directory | `/root/selfhost/edge/compose.yml`: the proxy this host runs was started from this toolkit directory, which is what the guard reads |
| Wrong pin | `error: /root/src/tsd-verify is at 6d643b77…, not the expected 1111…; check out the reviewed commit first`; nothing restarted |
| Untracked file | `?? untracked.txt`, then `error: /root/src/tsd-verify has uncommitted or untracked changes (above); …`; nothing restarted |
| `bin/status` | the two disposable apps, `tsd-stage` with `auth rest db` and `tsd-verify` with `web auth rest db`, and the machine's memory and disk |

The status endpoint and the heartbeat are not checked here: the disposable app's database API is behind its throwaway domain, so the endpoint answers 500 by design. They are the release checks (consumer handoff, verification rows 3 to 6; BID-002).

### Before real use on the bridge server

Right before the pinned restart of the release (consumer handoff, step 5), the proxy's directory is read independently of the guard:

```
docker inspect -f '{{index .Config.Labels "com.docker.compose.project.config_files"}}' "$(docker compose -f ~/selfhost/edge/compose.yml ps -q caddy)"
```

Expected: `/root/selfhost/edge/compose.yml`. Anything else, or nothing, stops the release until it is explained.

## Limitations

Docker is still unavailable to the developer; the script logic is stand-in tested, the application's handling of the marker is tested with real builds, and the image, the Compose starts and the refusals are verified by the owner's runs above. The guard compares resolved paths; a proxy started from a path that no longer exists is reported as a mismatch, which is the safe side. Discovery that fails outright, or a container without the label, lets the script continue; the independent read above covers that before real use.
