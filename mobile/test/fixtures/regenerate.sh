#!/bin/bash
# Regenera las fixtures JSON contra un backend demo recien arrancado (TANGEM_MODE=simulated).
# Uso: mobile/test/fixtures/regenerate.sh   (lee los tokens de ~/.cache/boveda-demo/tokens.env)
# Las acciones review/reject se hacen sobre ordenes extra creadas aqui, no sobre la A y la B de la semilla.
# Despues de correrlo hay que reiniciar el backend para volver a tener solo A y B.
set -euo pipefail
OUT="$(cd "$(dirname "$0")" && pwd)"
. "${BOVEDA_TOKENS:-$HOME/.cache/boveda-demo/tokens.env}"
B="${BOVEDA_URL:-http://localhost:8080}"

req() { # req <token|-> <archivo> <metodo> <ruta> [cuerpo json]
  local tok="$1" file="$2" method="$3" path="$4" body="${5:-}" code
  local args=(-s -o "$OUT/$file" -w '%{http_code}' -X "$method")
  [ "$tok" != "-" ] && args+=(-H "Authorization: Bearer $tok")
  [ -n "$body" ] && args+=(-H 'Content-Type: application/json' -d "$body")
  code=$(curl "${args[@]}" "$B$path")
  echo "$file <- $method $path -> $code"
}

req "$OWNER_TOKEN" me_owner.json GET /api/me
req "$ACCOUNTANT_TOKEN" me_accountant.json GET /api/me
req "$OWNER_TOKEN" integration.json GET /api/integration/tangem
req "$OWNER_TOKEN" suppliers.json GET /api/suppliers
req "$OWNER_TOKEN" orders_list.json GET /api/orders

SUP=$(jq -r '.items[0].id' "$OUT/suppliers.json")
DEST=$(jq -r '.items[0].registeredDestination' "$OUT/suppliers.json")
A=$(jq -r '[.items[]|select(.status=="blocked")][0].id' "$OUT/orders_list.json")
Bo=$(jq -r '[.items[]|select(.status=="pending")][0].id' "$OUT/orders_list.json")
req "$OWNER_TOKEN" order_detail_a.json GET "/api/orders/$A"
req "$OWNER_TOKEN" order_detail_b.json GET "/api/orders/$Bo"

NEW="{\"supplierId\":\"$SUP\",\"amount\":\"100.00\",\"requestedDestination\":\"$DEST\"}"
req "$ACCOUNTANT_TOKEN" created_order.json POST /api/orders "$NEW"
# Dos ordenes extra para consumir: una se revisa, otra se rechaza.
EXTRA_REVIEW=$(curl -s -H "Authorization: Bearer $ACCOUNTANT_TOKEN" -H 'Content-Type: application/json' -d "$NEW" "$B/api/orders" | jq -r .id)
EXTRA_REJECT=$(curl -s -H "Authorization: Bearer $ACCOUNTANT_TOKEN" -H 'Content-Type: application/json' -d "$NEW" "$B/api/orders" | jq -r .id)
req "$OWNER_TOKEN" review_confirmed.json POST "/api/orders/$EXTRA_REVIEW/review"
req "$OWNER_TOKEN" rejected_order.json POST "/api/orders/$EXTRA_REJECT/reject" '{"reason":"Importe no autorizado"}'

req "$OWNER_TOKEN" error_409_blocked.json POST "/api/orders/$A/review"
req "$ACCOUNTANT_TOKEN" error_422.json POST /api/orders "{\"supplierId\":\"$SUP\",\"amount\":\"\",\"requestedDestination\":\"$DEST\"}"
req "$ACCOUNTANT_TOKEN" error_403.json POST "/api/orders/$Bo/review"
req - error_401.json GET /api/orders
