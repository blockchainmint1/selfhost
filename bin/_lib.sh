# Shared helpers. Sourced by the other scripts.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

die() { echo "error: $*" >&2; exit 1; }

app_dir() { echo "$ROOT/apps/$1"; }

require_app() {
  [[ "${1:-}" =~ ^[a-z][a-z0-9-]{1,30}$ ]] || die "app name must be lowercase letters, digits and dashes"
  [ -f "$(app_dir "$1")/.env" ] || die "no such app '$1' (run bin/new-app first)"
}

# docker compose for one app's stack
dc() {
  local app="$1"; shift
  docker compose --env-file "$(app_dir "$app")/.env" -f "$ROOT/stack/compose.yml" "$@"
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
