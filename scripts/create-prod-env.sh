#!/usr/bin/env bash
# ─────────────────────────────────────────────────────────────────────────────
# Create the production .env and store it in Secret Manager (jajji-prod-env), WITHOUT the
# secrets ever touching your disk.
#
#   ./scripts/create-prod-env.sh [path/to/jajji-platform/deploy/.env.example]
#
# What it does:
#   1. Reads the template (deploy/.env.example in jajji-platform: the single source of
#      truth for which settings exist).
#   2. Generates APP_KEY and DB_PASSWORD with openssl (cryptographically random).
#   3. Asks for the Resend API key (typed hidden, never echoed).
#   4. Drops the APP_IMAGE / SSR_IMAGE / ADMIN_IMAGE lines: deploy.sh adds the real digests
#      on every deploy.
#   5. Pipes the result straight into "gcloud secrets versions add". It lives only in memory.
#
# RUN IT ONCE. MySQL sets the app user's password the FIRST time it starts, from DB_PASSWORD.
# A new random DB_PASSWORD later would no longer match the database, and the app couldn't
# connect. So the script refuses if the secret already has a version. To change one value
# later (e.g. a new Resend key), see "Changing one value" in the Phase 4 guide.
# ─────────────────────────────────────────────────────────────────────────────
set -euo pipefail

PROJECT=jajji-autos
SECRET=jajji-prod-env
TEMPLATE="${1:-$(dirname "$0")/../../jajji-platform/deploy/.env.example}"

[[ -f "$TEMPLATE" ]] || { echo "Template not found: $TEMPLATE (pass the path to deploy/.env.example)"; exit 1; }
echo "gcloud account: $(gcloud config get account 2>/dev/null)"
echo "template:       $TEMPLATE"

# Refuse to overwrite (see the header for why).
if [[ -n "$(gcloud secrets versions list "$SECRET" --project="$PROJECT" --filter=state=enabled --format='value(name)' 2>/dev/null)" ]]; then
  echo "Secret $SECRET already has an enabled version. Not creating another one."
  echo "A new DB_PASSWORD would lock the app out of the existing database."
  exit 1
fi

# ── Generated secrets ──────────────────────────────────────────────────────
# APP_KEY: Laravel's encryption key, "base64:" + 32 random bytes (what key:generate makes).
# It encrypts sessions, cookies and encrypted columns. Losing it logs everyone out and makes
# encrypted data unreadable, so Secret Manager keeps every version.
app_key="base64:$(openssl rand -base64 32)"
# Hex only: no characters that need quoting in .env files or shells.
db_password="$(openssl rand -hex 24)"

# ── The one value only you have ────────────────────────────────────────────
# Resend → API Keys → Create: permission "Sending access", domain jajjiautos.pk.
read -rsp "Resend API key (starts with re_, input hidden): " resend_key; echo
[[ "$resend_key" == re_* ]] || { echo "That doesn't look like a Resend key (should start with re_)."; exit 1; }

# ── Fill in the template, line by line ─────────────────────────────────────
# A plain loop, not sed: the generated values contain / and +, which sed would choke on.
render() {
  local line
  while IFS= read -r line || [[ -n "$line" ]]; do
    case "$line" in
      APP_IMAGE=*|SSR_IMAGE=*|ADMIN_IMAGE=*) ;;            # deploy.sh sets these per deploy
      APP_KEY=*)       echo "APP_KEY=$app_key" ;;
      DB_PASSWORD=*)   echo "DB_PASSWORD=$db_password" ;;
      MAIL_PASSWORD=*) echo "MAIL_PASSWORD=$resend_key" ;;
      *)               echo "$line" ;;
    esac
  done < "$TEMPLATE"
}

# Render ONCE into a variable (memory only) and check that, instead of "render | grep -q":
# grep -q stops reading at the first match, render then dies of a broken pipe, and with
# pipefail that flips the if. A classic bash race (shellcheck SC2337).
rendered="$(render)"

# Safety net: a CHANGE_ME left in a SETTING (not in a comment) means the template has a new
# secret this script doesn't know about yet. Stop instead of storing a broken .env.
if grep -qE '^[A-Z_]+=.*CHANGE_ME' <<<"$rendered"; then
  echo "The template has CHANGE_ME values this script doesn't fill in:"
  grep -E '^[A-Z_]+=.*CHANGE_ME' <<<"$rendered" | cut -d= -f1
  echo "Add them to the case list in this script, then run it again."
  exit 1
fi

printf '%s\n' "$rendered" | gcloud secrets versions add "$SECRET" --project="$PROJECT" --data-file=- --quiet
echo
echo "Stored as a new version of $SECRET. Variables:"
grep -E '^[A-Z_]+=' <<<"$rendered" | cut -d= -f1 | paste -sd' ' | fold -s -w 100
echo
echo "Nothing was written to disk. To read it back (careful, it shows secrets):"
echo "  gcloud secrets versions access latest --secret=$SECRET --project=$PROJECT"
