# Self-hosted backends for the former Lovable apps

Runs every app's backend on one EC2 instance, with no dependency on Lovable or
on Supabase's hosted service.

Each app gets its own isolated Supabase backend (Postgres database, login/auth,
REST API, and optionally file storage and realtime), built from the same
open-source images Supabase publishes. One Caddy container in front handles
HTTPS certificates and routing for all of them.

```
internet ──► Caddy (ports 80/443, automatic HTTPS)
               ├─ app-a.example.com ─► app-a: web · auth · rest · storage · db
               ├─ app-b.example.com ─► app-b: web · auth · rest · db
               └─ ...
```

Apps are kept separate on purpose: several of them define tables with the same
names (`profiles`, `user_roles`, `api_keys`, `app_releases`), so they cannot share
one database, and separate databases can be backed up and restored one at a time.

## One repo, several servers

Clone this repo on each instance and add only that instance's apps. A sensible split:

| Instance | Apps | Size |
|---|---|---|
| wallets | hme-wallet, hme-vault, beekeeper-wallet, cryptopop-app, cannabiscoins, nectar-give-wallet | t3.large |
| general | nectarpay-app, streamtxc, texitcoin-org, bevis, static sites | t3.large |
| seeds | seed-cex only | t3.large to start |

All x86 (Intel/AMD), Ubuntu 24.04. Idle, an app uses about 200 MB (450 MB with
realtime); building an app's image on the box peaks around 1.5 to 2 GB, which is
what the 8 GB allows for. Use an Elastic IP so the instance can be resized later
without touching DNS.

Per-app notes: [hme-wallet](docs/hme-wallet.md).

## 1. Prepare the instance (once)

- Ubuntu 24.04, t3.large (8 GB), 60 GB+ gp3 disk.
- Security group: inbound 80 and 443 from anywhere, 22 from your IP only.
  Nothing else: the databases are never exposed to the internet.
- Give the instance an Elastic IP and point each app's domain (A record) at it.

```bash
curl -fsSL https://get.docker.com | sudo sh
```

```bash
sudo usermod -aG docker $USER && newgrp docker
```

```bash
git clone <this repo> ~/selfhost && cd ~/selfhost
```

## 2. Add an app

```bash
bin/new-app seed-cex seeds.example.com --storage
```

```bash
bin/up seed-cex
```

`new-app` generates fresh passwords and API keys into `apps/seed-cex/.env` and
writes the proxy rules. Flags:

| Flag | Use when the app… |
|---|---|
| `--storage` | uploads or serves files through Supabase storage |
| `--realtime` | uses live subscriptions (`supabase.channel(...)`) |
| `--web <path>` | should also have its Node server built and run here (see section 4) |

Which apps need which:

| App | Flags |
|---|---|
| seed-cex, nectarpay-app, bevis | `--storage` |
| streamtxc, texitcoin-org | `--realtime` |
| cryptopop-app, cannabiscoins, nectar-give-wallet, hme-wallet (shared with hme-mobile), hme-vault, beekeeper-wallet | none |

## 3. Load the database

There are two sources, in order of preference.

**A database export from Lovable (schema and data).** This is the only way to
keep existing users and records.

```bash
bin/restore seed-cex ~/exports/seed-cex.sql
```

**The migration files in the app's repo (empty tables, no data).**

```bash
bin/migrate seed-cex ~/src/seed-cex
```

Lovable projects keep migrations in two folders: `supabase/migrations` (older)
and `drizzle/migrations` (newer). `bin/migrate` applies both, in order, and
remembers what it has applied, so it is safe to re-run after pulling new commits.

Some projects never recorded their structure as migrations (their repo has few
or no migration files). For those, have the structure exported from the live
database into `supabase/schema.sql` (schema only: `pg_dump --schema-only
--no-owner --schema=public`) and start from it:

```bash
bin/migrate cannabiscoins ~/src/cannabiscoins --baseline
```

Verified so far: `seed-cex` (298 files) rebuilds all 176 tables and 182 functions
the app expects, and the app runs against the result; `cannabiscoins` from an
exported `schema.sql` rebuilds all 63 tables, 28 functions and 79 access rules. Things that were created
outside the migration files do not come across and must be re-created: storage
buckets, scheduled jobs, and the app's secrets.

After loading, check for scheduled jobs that still call `*.lovable.app` URLs and
re-point them at the new domain:

```bash
docker compose --env-file apps/streamtxc/.env -f stack/compose.yml exec db \
  psql -U supabase_admin -d postgres -c "select jobname, command from cron.job"
```

## Copy Lovable-hosted files

Images, PDFs and other files uploaded in the Lovable editor are served by Lovable
at `/__l5e/assets-v1/...` and are not in the git repo. Copy them while the app is
still live there:

```bash
bin/fetch-assets seed-cex ~/src/seed-cex https://seeds.honest.money
```

They land in `assets/<app>/` (not in git, so include that folder in your own
backups) and the proxy serves them at the same paths.

## Copy stored files (buckets)

Files the app itself stored (logos, uploads, signatures) live in storage
buckets and are not in the database export. For an app created with
`--storage`, put them back with `bin/files`:

```bash
bin/files myapp put sale-signatures ~/files/sale-signatures
```

uploads a folder, keeping each file's path inside the bucket. When the old
site still hands files out at a public address, fetch them by path instead:

```bash
printf 'a/logo.png\nb/logo.png\n' | bin/files myapp pull store-logos https://old-site.example/api/public/store-logo
```

`bin/files myapp list` shows how many files each bucket holds. Buckets are
created private unless you add `--public`. The files land in
`apps/<app>/storage/`, so include that folder in your own backups.

## 4. Run the app itself

The apps are server-rendered (TanStack Start) and need a Node process, not just
static files. `--web` builds the app's repo for Node and runs it next to its backend:

```bash
bin/new-app beekeeper-wallet wallet.example.com --web ~/src/beekeeper-wallet
```

Enter the app's own server secrets (RPC logins, API keys, wallet keys) one at a
time with `bin/secret <app> NAME`. It prompts with hidden input, like a password
field, and stores the value in `apps/<app>/app.env`, readable only by you.
`bin/secret <app>` lists the names that are set.

The list of names comes from the app's own code, so there is no template to keep
up to date. See what an app needs and what is already set, then fill in the rest:

```bash
bin/secret hme-wallet --scan ~/src/hme-wallet
```

```bash
bin/secret hme-wallet --fill ~/src/hme-wallet
```

Apps spell some names differently (`TXC_RPC_PASS` / `TXC_RPC_PASSWORD`, `CMC_API` /
`CMC_API_KEY`). `stack/aliases.conf` lists the names that mean the same thing: set
any one and every app receives it under all of them. `--scan` shows these as
`set (via NAME)`.

Secrets that many apps use (provider API keys, coin node logins) can be entered
once per server with `--shared` in place of the app name:

```bash
bin/secret --shared ALCHEMY_KEY
```

Every app on that server receives them; an app's own value wins on a clash.
Keep anything that controls funds or unlocks stored data (`CARD_KEY_ENC`, wallet
seeds, signing keys) per app, never shared. The Supabase URL and keys are
filled in automatically. Lovable does not let you read secrets back out, so
these have to come from your own records.

Code that still depends on Lovable services needs replacing before it will work
here:

| Lovable piece | Used by | Replace with |
|---|---|---|
| `@lovable.dev/cloud-auth-js` (Google sign-in broker) | seed-cex, nectarpay-app, cryptopop-app, cannabiscoins, nectar-give-wallet, bevis | `supabase.auth.signInWithOAuth` + your own Google OAuth client (`GOOGLE_*` in `.env`) |
| `@lovable.dev/email-js`, `LOVABLE_SEND_URL` | nectarpay-app, cryptopop-app, cannabiscoins, nectar-give-wallet, bevis, texitcoin-org | Amazon SES (several apps already have SES keys) |
| `@lovable.dev/ai-gateway`, `LOVABLE_API_KEY` | seed-cex, cryptopop-app, cannabiscoins, nectar-give-wallet, streamtxc, texitcoin-org | a direct AI provider key |
| `@lovable.dev/mcp-js` | seed-cex, texitcoin-org | the standard MCP SDK, or drop the `/mcp` endpoint |

## 5. Backups

```bash
bin/backup
```

Dumps every database (and storage files) into `backups/`, keeping 14 days. To
also copy them off the box, attach an IAM role with write access to a bucket and
schedule it nightly:

```bash
( crontab -l 2>/dev/null; echo "15 3 * * * BACKUP_S3=s3://YOUR-BUCKET/selfhost $HOME/selfhost/bin/backup >> $HOME/selfhost/backups/backup.log 2>&1" ) | crontab -
```

Restore a backup into an app with `bin/restore <app> backups/<file>.dump`.

`apps/<app>/.env` holds that app's database password and signing keys and is
not in git. Keep a copy somewhere safe (a password manager or AWS Secrets
Manager): without it, existing logins and API keys stop working after a rebuild.

## Day to day

| Task | Command |
|---|---|
| Start / update an app | `bin/up <app>` |
| Logs | `docker compose --env-file apps/<app>/.env -f stack/compose.yml logs -f` |
| Stop an app (data kept) | `docker compose --env-file apps/<app>/.env -f stack/compose.yml down` |
| Open a SQL prompt | `docker compose --env-file apps/<app>/.env -f stack/compose.yml exec db psql -U supabase_admin -d postgres` |
| Which commit an app runs | `docker compose --env-file apps/<app>/.env -f stack/compose.yml exec -T web printenv BUILD_ID` |

`bin/up` stamps the image of a web app with the checkout's commit (`BUILD_ID`, also the image label `org.opencontainers.image.revision`). It refuses to build when the checkout is not a git repository or has uncommitted or untracked changes, and stops after the start if the running container does not report that commit in its environment and on its image, so what a site serves can always be tied to a reviewed commit. `bin/up <app> --build <commit>` also refuses when the checkout is not at exactly that commit, which is how a release is pinned to the one that was reviewed. `bin/up` also refuses to run from a second copy of the toolkit while the proxy is running from another directory, since bringing the proxy up from the wrong directory would drop every app's route. An app that reads `BUILD_ID` at build time shows it as its build marker; apps without a web service are not affected.

Email sign-ups are auto-confirmed until SMTP is configured in the app's `.env`
(`SMTP_*`, then set `ENABLE_EMAIL_AUTOCONFIRM=false` and run `bin/up <app>`).

## Layout

| Path | What it is |
|---|---|
| `stack/compose.yml` | the backend for one app |
| `stack/db-init/` | database bootstrap SQL, from Supabase's self-hosting kit (Apache-2.0) |
| `edge/` | Caddy proxy; `edge/sites/` is generated |
| `web/Dockerfile` | builds an app's repo into a Node server image |
| `apps/<app>/` | that app's secrets and data (not in git) |
| `assets/<app>/` | files copied off Lovable (not in git) |
| `docs/` | per-app move notes, and code patches not yet pushed to the app repos |

## Extra domains and removing an app

To send other domains to an app's main domain, point their DNS at this server,
list them in `apps/<app>/.env` as `REDIRECT_DOMAINS=one.com www.one.com two.com`
and run `bin/up <app>`. Certificates for them are issued automatically.

`bin/rm-app <app>` removes an app's containers, database and settings from the
server after asking you to type its name. There is no undo.

## Moving an app with its data, from a Lovable database export alone

Lovable's "Export database" file holds the structure as well as the rows, so no
schema file or working migrations are needed:

```bash
bin/new-app myapp myapp.com --web ~/src/myapp
bin/up myapp
bin/restore myapp ~/myapp.backup --data          # structure, rows and members' sign-in accounts
bin/restore myapp ~/fresh.backup --data --replace   # at cut-over: back up, empty, load the newer export
bin/migrate myapp ~/src/myapp --mark-applied     # so only future migrations are ever applied
```

Verified by rebuilding a 63-table database from an export into an empty app and
logging in as a restored member.

## Sign-in email

Apps that sign members in with an emailed code need a way to send it. If the app
already has its Amazon SES keys (`AWS_SES_REGION`, `AWS_SES_ACCESS_KEY_ID`,
`AWS_SES_SECRET_ACCESS_KEY`), one command sets it up:

```bash
bin/mail myapp --from noreply@example.com --name "My App"
```

The sender address must be verified in Amazon SES. The email shows a 6-digit code
and a sign-in link; edit `assets/<app>/__l5e/mail/code.html` to restyle it.

## Sites with no database

Some apps keep everything in the visitor's browser and have no database or
sign-in. Create those with `--site-only`: only the site runs, which saves about
200 MB of memory per app.

```bash
bin/new-app doge-wallet doge.example.com --web ~/src/doge-wallet --site-only
bin/up doge-wallet
```

## Keeping one app from sinking the others

Every app runs in its own containers with its own database and secrets, so a
bug in one app's code stays in that app. What they share is the machine, so
each container also has:

- **A memory ceiling.** A container that grows past it is restarted by itself
  instead of starving the rest. Defaults: site 512 MB (and one CPU), database
  1 GB, sign-in and API 256 MB each, storage 512 MB, realtime 768 MB. Raise one
  for a busy app by adding e.g. `WEB_MEM_LIMIT=1g` or `DB_MEM_LIMIT=2g` to
  `apps/<app>/.env`, then `bin/up <app>`.
- **A log cap** of 30 MB per container, so logs cannot fill the disk.

Both take effect for an app the next time `bin/up <app>` runs.

`bin/status` shows the whole server in one screen: whether each site answers,
which containers are up, restarts, anything that ran out of memory, memory in
use against each ceiling, and free disk. It exits non-zero when something needs
attention.

Still shared and not covered by the above: the proxy (one Caddy for every
domain), the disk, and the instance itself. Building an app (`bin/up`) is not
memory-limited either.

## Timed jobs

Lovable called some of an app's addresses on a timer (sync jobs, reminders,
billing ticks). `bin/job` does the same from this server's own timetable.

```bash
bin/job <app> add '*/10 * * * *' /api/public/jobs/pinata-sync   # every 10 minutes
bin/job <app> run /api/public/jobs/pinata-sync                  # once, now, and show the answer
bin/job <app> list                                              # jobs and their last runs
bin/job <app> rm /api/public/jobs/pinata-sync
```

The call is made from inside the app's container to itself, with the credential
the app expects. By default that is Lovable's own convention, `Authorization:
Bearer` with the app's `LOVABLE_CRON_SECRET`; a random one is created for the
app if it has none (run `bin/up <app>` afterwards so the app picks it up). For an
app that checks something else: `--auth header:x-admin-token:SOME_SECRET_NAME`
or `--auth none`. Results go to `apps/<app>/jobs.log`.

Jobs that Lovable kept inside the database (`pg_cron` calling a web address) are
not moved by this: they are listed in the app's migration files and need adding
here by hand.
