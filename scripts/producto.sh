#!/usr/bin/env bash
# Levanta Bóveda PyME completo: PostgreSQL, API (Spring Boot) y frontend conectado al API.
#
# Uso (desde la raíz del repo):
#   scripts/producto.sh
#
# Variables opcionales:
#   DB_URL, DB_USER, DB_PASSWORD   PostgreSQL existente. Sin DB_URL se usa docker compose.
#   TANGEM_MODE                    simulated (por defecto) | unavailable
#   DEMO_OWNER_TOKEN, DEMO_ACCOUNTANT_TOKEN   Códigos de acceso. Si faltan, se generan.
#   API_PORT (8080), WEB_PORT (4173)
set -euo pipefail

RAIZ="$(cd "$(dirname "$0")/.." && pwd)"
API_PORT="${API_PORT:-8080}"
WEB_PORT="${WEB_PORT:-4173}"
LOGS="$RAIZ/.producto"
mkdir -p "$LOGS"

for c in java node npm curl openssl; do command -v "$c" >/dev/null || { echo "Falta $c"; exit 1; }; done
java -version 2>&1 | grep -qE 'version "(2[1-9]|[3-9][0-9])' || { echo "Se requiere Java 21 o superior"; exit 1; }

export DEMO_OWNER_TOKEN="${DEMO_OWNER_TOKEN:-$(openssl rand -hex 16)}"
export DEMO_ACCOUNTANT_TOKEN="${DEMO_ACCOUNTANT_TOKEN:-$(openssl rand -hex 16)}"
export TANGEM_MODE="${TANGEM_MODE:-simulated}"
export CORS_ORIGIN="http://localhost:$WEB_PORT"
export PORT="$API_PORT"

if [ -z "${DB_URL:-}" ]; then
  command -v docker >/dev/null || { echo "Define DB_URL o instala Docker"; exit 1; }
  export DB_USER="${DB_USER:-boveda}"
  export DB_PASSWORD="${DB_PASSWORD:-$(openssl rand -hex 12)}"
  echo "== PostgreSQL con docker compose"
  ( cd "$RAIZ" && docker compose up -d --wait db )
  export DB_URL="jdbc:postgresql://localhost:5432/boveda"
fi
export DB_USER="${DB_USER:-boveda}" DB_PASSWORD="${DB_PASSWORD:-}"

PIDS=()
cleanup() { for p in "${PIDS[@]:-}"; do kill "$p" 2>/dev/null || true; done; }
trap cleanup EXIT INT TERM

echo "== API: compilando"
( cd "$RAIZ/backend" && ./mvnw -q -B -DskipTests package )
JAR="$(ls "$RAIZ"/backend/target/backend-*.jar | grep -v plain | head -1)"
echo "== API en http://localhost:$API_PORT (Tangem: $TANGEM_MODE)"
java -jar "$JAR" >"$LOGS/api.log" 2>&1 & PIDS+=($!)
for _ in $(seq 1 60); do curl -s "localhost:$API_PORT/api/me" >/dev/null && break; sleep 1; done
curl -s "localhost:$API_PORT/api/me" >/dev/null || { tail -30 "$LOGS/api.log"; echo "El API no arrancó"; exit 1; }

echo "== Web: compilando contra el API"
( cd "$RAIZ" && npm ci --no-audit --no-fund >/dev/null && VITE_DATA_MODE=api VITE_API_BASE="http://localhost:$API_PORT" npm run build >/dev/null )
( cd "$RAIZ" && exec npx vite preview --port "$WEB_PORT" --strictPort ) >"$LOGS/web.log" 2>&1 & PIDS+=($!)
for _ in $(seq 1 30); do curl -sf "localhost:$WEB_PORT/" >/dev/null && break; sleep 1; done

cat <<MSG

Bóveda PyME listo
  App:  http://localhost:$WEB_PORT
  API:  http://localhost:$API_PORT
  Código del dueño:    $DEMO_OWNER_TOKEN
  Código del contador: $DEMO_ACCOUNTANT_TOKEN
  Registros: $LOGS/
Ctrl+C para detener.
MSG
wait
