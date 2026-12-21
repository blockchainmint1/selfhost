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

## 1. Prepare the instance (once)

- Ubuntu 24.04, **t3.large (8 GB) or bigger** for all twelve apps; t3.medium is
  enough for three or four. 60 GB+ gp3 disk.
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

Tested against a fresh backend, the repo migrations rebuild the full schema for
`seed-cex`, `hme-wallet`, `hme-mobile` and `beekeeper-wallet`. They **stop partway**
for `nectarpay-app`, `texitcoin-org`, `bevis`, `cryptopop-app` and `streamtxc`,
because those migrations rely on things that only existed in the live Lovable
database (an email queue function created outside the migrations, an existing
admin user, existing scheduled jobs). `cannabiscoins`, `nectar-give-wallet` and
`hme-vault` have no migration files at all. For those eight, a Lovable export is
needed, or the gaps have to be filled in by hand.

After loading, check for scheduled jobs that still call `*.lovable.app` URLs and
re-point them at the new domain:

```bash
docker compose --env-file apps/streamtxc/.env -f stack/compose.yml exec db \
  psql -U supabase_admin -d postgres -c "select jobname, command from cron.job"
```

## 4. Run the app itself

The apps are server-rendered (TanStack Start) and need a Node process, not just
static files. `--web` builds the app's repo for Node and runs it next to its backend:

```bash
bin/new-app beekeeper-wallet wallet.example.com --web ~/src/beekeeper-wallet
```

Put the app's own server secrets (RPC logins, API keys, wallet keys) in
`apps/<app>/app.env`, one `NAME=value` per line. The Supabase URL and keys are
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
