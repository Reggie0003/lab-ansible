#!/usr/bin/env bash
# Adds the PicShift secrets to the vault WITHOUT showing them.
# Usage (from ~/lab-ansible):
#   EDITOR="$PWD/scripts/vault-add-picshift-secrets.sh" ansible-vault edit inventory/group_vars/all/vault.yml
# ansible-vault decrypts to a private temp file, runs this script on it, then
# re-encrypts. Keys that already exist are left alone, so re-running is safe.
set -euo pipefail
f="$1"
add() {
  if grep -q "^$1:" "$f"; then
    echo "kept     $1 (already in the vault)"
  else
    printf '%s: "%s"\n' "$1" "$2" >> "$f"
    echo "added    $1"
  fi
}
[ -n "$(tail -c1 "$f")" ] && echo >> "$f"
add vault_picshift_postgres_password "$(openssl rand -hex 24)"
add vault_picshift_jwt_access_secret "$(openssl rand -hex 32)"
add vault_picshift_jwt_refresh_secret "$(openssl rand -hex 32)"
add vault_picshift_encryption_key "$(openssl rand -base64 32)"
add vault_picshift_s3_access_key "picshift-$(openssl rand -hex 4)"
add vault_picshift_s3_secret_key "$(openssl rand -hex 24)"
