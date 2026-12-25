#!/usr/bin/env bash
# Adds the Planner web password to the vault WITHOUT showing it.
# Usage (from ~/lab-ansible):
#   EDITOR="$PWD/scripts/vault-add-planner-secrets.sh" ansible-vault edit inventory/group_vars/all/vault.yml
# Keys that already exist are left alone, so re-running is safe.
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
add vault_planner_password "$(openssl rand -base64 18 | tr -d '/+=')"
