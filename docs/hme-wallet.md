# Moving hme-wallet (mobile.honest.money)

The first move, and the rehearsal for the rest. Checked in a test deployment:
the database rebuilds from the repo (6 tables, 4 functions, 1 nightly job), the
app builds for Node unchanged, and pages, the release lookup, the APK download
and Lovable-hosted files all serve through the proxy.

The Android app and the Chrome extension call `mobile.honest.money` directly,
so the domain must stay the same. Wallet keys live on members' devices, not on
the server, so nothing here can move or lose coins.

## Before the day

1. **Copy hosted files off Lovable** (2 files, 7 MB, including the APK):

   ```bash
   bin/fetch-assets hme-wallet ~/src/hme-wallet https://mobile.honest.money
   ```

2. **Collect the server secrets** into `apps/hme-wallet/app.env`. Names the code reads:

   | Group | Names |
   |---|---|
   | Coin nodes | `TXC_RPC_URL` `TXC_RPC_USER` `TXC_RPC_PASS` · `ISK_RPC_URL` `ISK_RPC_USER` `ISK_RPC_PASS` · `ZCU_RPC_URL` `ZCU_RPC_USER` `ZCU_RPC_PASS` · `ZCU_MEMPOOL` |
   | Chain data | `ALCHEMY_KEY` `NOWNODES_API_KEY` `TRONGRID_API_KEY` `CMC_API_KEY` |
   | Swaps | `LIFI_API_KEY` `FIXEDFLOAT_API_KEY` `FIXEDFLOAT_API_SECRET` `SIDESHIFT_SECRET` `SIDESHIFT_AFFILIATE_ID` `THOR_AFFILIATE` `THOR_AFFILIATE_BPS` `TSD_SWAP_URL` `TSD_NOTIFY_SIGNING_KEY` |
   | Cards | `CARD_KEY_ENC` `CARD_TELEGRAM_BOT` |
   | Ecosystem | `HME_ECOSYSTEM` `ECOSYSTEM_SITES_URL` |
   | Telegram | `TELEGRAM_BOT_TOKEN` (new, see below) |

   Some names have older spellings the code also accepts (`TXC_RPC_PASSWORD`,
   `CMC_API`, `TRON_PRO_API_KEY`, ...). Use whichever you have recorded.
   `CARD_KEY_ENC` must be the exact value Lovable has: it unlocks the stored
   card keys, and a different value makes existing cards unusable.

3. **Telegram.** Card approvals go through Lovable's Telegram gateway today.
   The `claude/selfhost-migration` branch adds direct mode: set
   `TELEGRAM_BOT_TOKEN` to the bot's token from BotFather and the gateway is no
   longer used. The webhook is re-pointed during cutover (step 6 below).

4. **Export the data from Lovable.** Only three tables hold member data:
   `nfc_cards`, `nfc_card_keys`, `nfc_card_payments` (plus
   `exchange_compliance_log`). A data-only export of the `public` schema is enough.

## Rehearsal (no downtime, test domain)

```bash
bin/new-app hme-wallet wallet-test.example.com --web ~/src/hme-wallet
```

```bash
bin/up hme-wallet
```

```bash
bin/migrate hme-wallet ~/src/hme-wallet
```

Load a copy of the data, open the test domain, and check: wallet opens, balances
load for each coin, a swap quote returns, `/api/public/apk` downloads.

## Cutover

Do the first three steps while `mobile.honest.money` still points at Lovable.

1. Lower the DNS TTL for `mobile.honest.money` to 60 seconds, ideally a day ahead.
   If the record is proxied through Cloudflare (orange cloud), set it to DNS only
   (grey cloud) so the new server can get its own certificate.

2. Copy the live site's newest Android release record. The migrations only
   create older ones, and without this step phones are told an old version is
   the latest.

   ```bash
   curl -fsS https://mobile.honest.money/api/public/latest-release -o /tmp/rel.json && docker cp /tmp/rel.json hme-wallet-db-1:/tmp/rel.json
   ```

   ```bash
   cd ~/selfhost && docker compose --env-file apps/hme-wallet/.env -f stack/compose.yml exec -T db psql -U supabase_admin -d postgres -v ON_ERROR_STOP=1 < docs/sql/hme-wallet-copy-live-release.sql
   ```

   The newest version listed should match what the live site reports.

3. If cards are in use, load the card data exported from Lovable with `bin/restore`.

4. Switch the app to the real domain and rebuild (about a minute; the test
   domain stops answering):

   ```bash
   sed -i 's/^DOMAIN=.*/DOMAIN=mobile.honest.money/' apps/hme-wallet/.env && bin/up hme-wallet
   ```

5. Point the DNS A record for `mobile.honest.money` at the instance.

6. Once DNS has moved, make the proxy ask for its certificate straight away
   instead of waiting for its next retry:

   ```bash
   docker compose -f edge/compose.yml restart caddy
   ```

7. Check from a browser with an existing wallet: it opens with the wallet
   already there, balances load, and `/api/public/latest-release` shows the
   newest version. Then check the Android app and the extension.

8. When cards are set up: re-point the Telegram webhook (run once, with the bot
   token in your shell as `TOKEN`):

   ```bash
   SECRET=$(printf 'telegram-webhook:%s' "$TOKEN" | openssl dgst -sha256 -binary | openssl base64 -A | tr '+/' '-_' | tr -d '=')
   curl -s "https://api.telegram.org/bot$TOKEN/setWebhook" -d "url=https://mobile.honest.money/api/public/telegram/webhook" -d "secret_token=$SECRET"
   ```

Leave the Lovable project untouched as the fallback. Rolling back is pointing
DNS back at Lovable; members' wallets live in their own browsers under this
domain, so nothing is lost either way.
