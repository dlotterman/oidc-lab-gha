#!/usr/bin/env bash
# Calls the ALB with ONE token at fixed offsets around its exp claim; prints one line per call. Never prints the token.
set -uo pipefail
RESP=$(curl -sS -H "Authorization: bearer $ACTIONS_ID_TOKEN_REQUEST_TOKEN" "$ACTIONS_ID_TOKEN_REQUEST_URL&audience=oidc-lab-api")
TOKEN=$(echo "$RESP" | jq -r .value); echo "::add-mask::$TOKEN"
EXP=$(python3 - "$TOKEN" <<'P'
import sys,json,base64
p=sys.argv[1].split('.')[1]; p+='='*(-len(p)%4); print(json.loads(base64.urlsafe_b64decode(p))['exp'])
P
)
echo "[t7-boundary] exp=$EXP now=$(date +%s) (exp-now=$((EXP-$(date +%s)))s)"
for OFF in -60 -5 5 20 40 55 65 80 120; do
  T=$((EXP+OFF)); NOW=$(date +%s); [ $T -gt $NOW ] && sleep $((T-NOW))
  A=$(date +%s)
  CODE=$(curl -s --max-time 30 -o /tmp/b.$$ -w '%{http_code}' -H "Authorization: Bearer $TOKEN" "https://$GW_HOST/")
  echo "[t7-boundary] target=exp${OFF}s actual=exp$(( $A-EXP >= 0 ? $A-EXP : $A-EXP ))s status=$CODE body=$(head -c 60 /tmp/b.$$ | tr -d '\n"' | tr -s ' ')"
done
