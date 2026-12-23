# Shared helpers. Sourced by the other scripts.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

die() { echo "error: $*" >&2; exit 1; }

app_dir() { echo "$ROOT/apps/$1"; }

# "shared" is not an app: it names the secrets every app on this server receives.
require_app() {
  [[ "${1:-}" =~ ^[a-z][a-z0-9-]{1,30}$ ]] || die "app name must be lowercase letters, digits and dashes"
  [ -f "$(app_dir "$1")/.env" ] || die "no such app '$1' (run bin/new-app first)"
}

# docker compose for one app's stack
dc() {
  local app="$1"; shift
  [ -e "$ROOT/shared.env" ] || { ( umask 077; : > "$ROOT/shared.env" ); }
  export SHARED_ENV="$ROOT/shared.env"
  # other spellings of the secrets that are set (see stack/aliases.conf)
  export ALIASES_ENV="$(app_dir "$app")/.aliases.env"
  ( umask 077; python3 -I "$ROOT/bin/_aliases.py" "$ROOT/stack/aliases.conf" \
      "$SHARED_ENV" "$(app_dir "$app")/app.env" > "$ALIASES_ENV" )
  # every app has the database services unless it was created with --site-only
  local profiles
  profiles=$(grep -E '^COMPOSE_PROFILES=' "$(app_dir "$app")/.env" | cut -d= -f2- || true)
  grep -qE '^SITE_ONLY=true$' "$(app_dir "$app")/.env" || profiles="backend${profiles:+,$profiles}"
  COMPOSE_PROFILES="$profiles" docker compose --env-file "$(app_dir "$app")/.env" -f "$ROOT/stack/compose.yml" "$@"
}

# psql as the database superuser inside the app's db container
db_psql() {
  local app="$1"; shift
  dc "$app" exec -T db psql -U supabase_admin -d postgres -v ON_ERROR_STOP=1 "$@"
}

b64url() { openssl base64 -A | tr '+/' '-_' | tr -d '='; }

# HS256 JWT for a Supabase role (anon / service_role), valid 10 years
make_jwt() {
  local role="$1" secret="$2" now header payload sig
  now=$(date +%s)
  header=$(printf '{"alg":"HS256","typ":"JWT"}' | b64url)
  payload=$(printf '{"role":"%s","iss":"supabase","iat":%s,"exp":%s}' "$role" "$now" $((now + 315360000)) | b64url)
  sig=$(printf '%s.%s' "$header" "$payload" | openssl dgst -sha256 -hmac "$secret" -binary | b64url)
  printf '%s.%s.%s' "$header" "$payload" "$sig"
}

# (Re)write the proxy rules for one app from its .env. Called by new-app and up.
write_site() {
  local APP="$1" DOMAIN PROFILES SITE REDIRECTS ALSO d
  DOMAIN=$(grep -E '^DOMAIN=' "$(app_dir "$APP")/.env" | cut -d= -f2-)
  PROFILES=$(grep -E '^COMPOSE_PROFILES=' "$(app_dir "$APP")/.env" | cut -d= -f2- | tr ',' ' ')
  SITE="$ROOT/edge/sites/$APP.caddy"
  {
    # ALSO_SERVE_DOMAINS: other names that show the same app (not a redirect), so
    # anything a member's browser stored under that name stays reachable
    ALSO=$(grep -E '^ALSO_SERVE_DOMAINS=' "$(app_dir "$APP")/.env" | cut -d= -f2- | tr ',' ' ' || true)
    for d in $ALSO; do [[ "$d" =~ ^[A-Za-z0-9.-]+$ ]] || die "bad name '$d' in ALSO_SERVE_DOMAINS"; done
    echo "$DOMAIN$(for d in $ALSO; do printf ', %s' "$d"; done) {"
    echo "	encode zstd gzip"
    # Visitors must not be able to name their own address. Apps written for Lovable
    # trust these headers (there, Cloudflare set them). Drop whatever arrives, then
    # put the real peer address in the one Cloudflare header, so limits per visitor
    # keep working. X-Forwarded-For is likewise this proxy's own.
    for h in CF-Connecting-IPv6 True-Client-IP X-Real-IP X-Client-IP Fly-Client-IP Fastly-Client-IP X-Cluster-Client-IP; do
      echo "	request_header -$h"
    done
    echo "	request_header CF-Connecting-IP {remote_host}"
    if ! grep -qE '^SITE_ONLY=true$' "$(app_dir "$APP")/.env"; then
      echo "	handle_path /auth/v1/* {"
      echo "		reverse_proxy $APP-auth:9999"
      echo "	}"
      echo "	handle_path /rest/v1/* {"
      echo "		reverse_proxy $APP-rest:3000"
      echo "	}"
    fi
    if [[ " $PROFILES " == *" storage "* ]]; then
      echo "	handle_path /storage/v1/* {"
      echo "		reverse_proxy $APP-storage:5000"
      echo "	}"
    fi
    if [[ " $PROFILES " == *" realtime "* ]]; then
      echo "	handle_path /realtime/v1/api/* {"
      echo "		rewrite * /api{uri}"
      echo "		reverse_proxy $APP-realtime:4000 {"
      echo "			header_up Host realtime-dev.supabase-realtime"
      echo "		}"
      echo "	}"
      echo "	handle_path /realtime/v1/* {"
      echo "		rewrite * /socket{uri}"
      echo "		reverse_proxy $APP-realtime:4000 {"
      echo "			header_up Host realtime-dev.supabase-realtime"
      echo "		}"
      echo "	}"
    fi
    # files copied off Lovable by bin/fetch-assets
    echo "	handle /__l5e/* {"
    echo "		root * /srv/assets/$APP"
    echo "		header Cache-Control \"public, max-age=31536000, immutable\""
    echo "		file_server"
    echo "	}"
    if [[ " $PROFILES " == *" web "* ]]; then
      echo "	handle {"
      echo "		reverse_proxy $APP-web:3000"
      echo "	}"
    else
      echo "	handle {"
      echo "		respond \"$APP backend is running\" 200"
      echo "	}"
    fi
    echo "	header -Server"
    echo "}"
    # other domains that should send visitors to the main one (REDIRECT_DOMAINS in the app's .env)
    REDIRECTS=$(grep -E '^REDIRECT_DOMAINS=' "$(app_dir "$APP")/.env" | cut -d= -f2- | tr ',' ' ' || true)
    for d in $REDIRECTS; do
      [[ "$d" =~ ^[A-Za-z0-9.-]+$ ]] || die "bad name '$d' in REDIRECT_DOMAINS"
      echo "$d {"
      echo "	redir https://$DOMAIN{uri} permanent"
      echo "}"
    done
  } > "$SITE.new"
  mv "$SITE.new" "$SITE"
}
