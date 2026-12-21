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

1. Lower the DNS TTL for `mobile.honest.money` to 60 seconds a day ahead.
2. Change `DOMAIN=` in `apps/hme-wallet/.env` to `mobile.honest.money`, run `bin/up hme-wallet`.
3. Take the final data export from Lovable and load it with `bin/restore`.
4. Point the DNS A record at the instance. Caddy gets the certificate on the first request.
5. Check the site, the Android app and the extension.
6. Re-point the Telegram webhook (run once, on the instance, with the token in your shell as `TOKEN`):

   ```bash
   SECRET=$(printf 'telegram-webhook:%s' "$TOKEN" | openssl dgst -sha256 -binary | openssl base64 -A | tr '+/' '-_' | tr -d '=')
   curl -s "https://api.telegram.org/bot$TOKEN/setWebhook" -d "url=https://mobile.honest.money/api/public/telegram/webhook" -d "secret_token=$SECRET"
   ```

7. Leave the Lovable project untouched as the fallback. Rolling back is pointing DNS back.

The wallet is usable throughout apart from the DNS switch itself; card payments
made on Lovable between the final export and the switch would be missing, so
keep that gap short.
