#!/usr/bin/env bash
# Build the site and deploy it to Cloudflare Workers.
#
#   ./scripts/deploy.sh             live site, https://preethi.co.uk
#   ./scripts/deploy.sh staging     test copy on workers.dev, Stripe TEST keys only
#
# Needs a signed-in Wrangler (`npx wrangler login`). Values in .env.local (or the file named by ENV_FILE)
# are uploaded as Worker secrets; anything left out keeps its current value on Cloudflare.
set -euo pipefail
cd "$(dirname "$0")/.."

TARGET="${1:-production}"
ENV_FILE="${ENV_FILE:-.env.local}"
export WRANGLER_HIDE_BANNER=true
case "$TARGET" in
  production) SITE_URL="https://preethi.co.uk"; WRANGLER_ENV="" ;;
  staging) SITE_URL="${STAGING_URL:-https://preethi-tutoring-staging.leenus.workers.dev}"; WRANGLER_ENV="staging" ;;
  *) echo "Usage: $0 [production|staging]" >&2; exit 1 ;;
esac

umask 077
SECRETS=$(mktemp)
trap 'rm -f "$SECRETS"' EXIT

# --- choose the secrets to upload ------------------------------------------------------------
# Only a live Stripe key may reach production, and only a test key may reach staging. Otherwise both
# Stripe values are left out, so a local test setup can never downgrade the live site.
TARGET="$TARGET" ENV_FILE="$ENV_FILE" node - "$SECRETS" <<'JS'
const fs = require("fs");
const { TARGET, ENV_FILE } = process.env;
const values = {};
if (fs.existsSync(ENV_FILE)) {
  for (const line of fs.readFileSync(ENV_FILE, "utf8").split(/\r?\n/)) {
    const m = line.match(/^([A-Z_][A-Z0-9_]*)=(.*)$/);
    if (m) values[m[1]] = m[2].replace(/^(["'])(.*)\1$/, "$2");
  }
}
const keys = ["GOOGLE_CLIENT_ID", "GOOGLE_CLIENT_SECRET", "GOOGLE_REFRESH_TOKEN", "GOOGLE_CALENDAR_ID", "GOOGLE_BUSY_CALENDAR_IDS",
  "CUSTOM_DOMAIN", "SITE_NAME", "CONTACT_EMAIL", "RESEND_API_KEY", "EMAIL_FROM", "NOTIFY_EMAIL"];
const wanted = TARGET === "production" ? /^(sk|rk)_live_/ : /^(sk|rk)_test_/;
if (wanted.test(values.STRIPE_SECRET_KEY ?? "")) keys.push("STRIPE_SECRET_KEY", "STRIPE_WEBHOOK_SECRET");
else console.log(`==> No ${TARGET === "production" ? "live" : "test"} Stripe key in ${ENV_FILE}; Stripe values on Cloudflare stay as they are`);
const out = Object.fromEntries(keys.filter((k) => values[k]).map((k) => [k, values[k]]));
fs.writeFileSync(process.argv[2], JSON.stringify(out));
console.log(`==> Secrets to upload: ${Object.keys(out).join(", ") || "none"}`);
JS

# These two also appear in pages that are rendered at build time.
for key in SITE_NAME CONTACT_EMAIL; do
  val=$(node -p 'JSON.parse(require("fs").readFileSync(process.argv[1], "utf8"))[process.argv[2]] ?? ""' "$SECRETS" "$key")
  if [ -n "$val" ]; then export "$key=$val"; fi
done

# --- build -----------------------------------------------------------------------------------
echo "==> Building for $SITE_URL"
rm -rf .open-next
NEXT_PUBLIC_SITE_URL="$SITE_URL" npx opennextjs-cloudflare build ${WRANGLER_ENV:+--env "$WRANGLER_ENV"}

# OpenNext copies every value in .env* into the bundle. Empty that file: secrets belong on Cloudflare,
# and a bundled test key would otherwise stand in silently for a missing live one.
printf 'export const production = {};\nexport const development = {};\nexport const test = {};\n' > .open-next/cloudflare/next-env.mjs

# --- deploy ----------------------------------------------------------------------------------
echo "==> Deploying ($TARGET)"
# OpenNext's own deploy command, because it also copies the prerendered pages into the static assets.
npx opennextjs-cloudflare deploy ${WRANGLER_ENV:+--env "$WRANGLER_ENV"} -- --secrets-file "$SECRETS"

echo "==> Health"
sleep 2
curl -sS --max-time 20 "$SITE_URL/api/health?deep=1"
echo
