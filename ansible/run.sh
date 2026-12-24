#!/usr/bin/env bash
# ─────────────────────────────────────────────────────────────────────────────
# Run the playbook against the production VM, from your laptop.
#
#   cd ansible && ./run.sh                 apply everything
#   ./run.sh --check --diff                dry run
#   ./run.sh --tags backup                 one role only
#
# What this script does for you, so the ansible-playbook command stays short:
#   1. Checks gcloud is logged in as YOUR Jajji account (not the company one).
#   2. Makes sure your SSH key is registered with OS Login (valid 30 days, then it expires
#      by itself: a forgotten or stolen laptop key stops working on its own).
#   3. Looks up your OS Login username (e.g. shehwar_us_gmail_com).
#   4. Installs the pinned collections if they're missing.
# ─────────────────────────────────────────────────────────────────────────────
set -euo pipefail
cd "$(dirname "$0")"

ANSIBLE_BIN="../.venv/bin"
if [[ ! -x "$ANSIBLE_BIN/ansible-playbook" ]]; then
  echo "Ansible isn't installed in ../.venv yet. From the repo root run:"
  echo "  uv venv .venv && uv pip install --python .venv/bin/python -r ansible/requirements.txt"
  exit 1
fi

account="$(gcloud config get account 2>/dev/null)"
echo "gcloud account: ${account:-<none>}   (switch with: gcloud config configurations activate jajji)"
[[ -n "$account" ]] || { echo "Not logged in to gcloud."; exit 1; }

# The project from group_vars/all.yml (one place to change it).
project="$(awk '/^gcp_project:/ {print $2}' group_vars/all.yml)"

# OS Login API calls are billed ("quota") to a project. Without --billing-project gcloud uses
# the current config's project (jajji-bootstrap), where that API is off. jajji-autos has it on.
oslogin=(gcloud compute os-login --billing-project="$project")

# gcloud compute ssh uses this key too, so one key serves both.
key="$HOME/.ssh/google_compute_engine"
if [[ ! -f "$key" ]]; then
  ssh-keygen -t ed25519 -f "$key" -N "" -C "$account" -q
fi
"${oslogin[@]}" ssh-keys add --key-file "$key.pub" --ttl 30d >/dev/null

user="$("${oslogin[@]}" describe-profile --format='value(posixAccounts[0].username)')"
echo "OS Login user: $user"

if [[ ! -d .collections/ansible_collections/community/general ]]; then
  "$ANSIBLE_BIN/ansible-galaxy" collection install -r requirements.yml
fi

exec "$ANSIBLE_BIN/ansible-playbook" site.yml --user "$user" --private-key "$key" "$@"
