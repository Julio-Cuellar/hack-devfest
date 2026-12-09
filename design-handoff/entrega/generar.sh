#!/usr/bin/env bash
# Regenera portada, capturas A/B, video y QR de Bóveda PyME desde una versión exacta del repo.
#
# Uso (desde cualquier carpeta del repo):
#   design-handoff/entrega/generar.sh [SHA_O_RAMA] [URL_HTTPS]
#   design-handoff/entrega/generar.sh --check
#
# Ejemplos:
#   design-handoff/entrega/generar.sh                     # versión actual (HEAD), sin QR
#   design-handoff/entrega/generar.sh 1a2b3c4             # SHA confirmado por Miguel
#   design-handoff/entrega/generar.sh 1a2b3c4 https://boveda.example.app
#
# Salida: design-handoff/entrega/salida/<SHA>/
set -euo pipefail

RAIZ="$(git rev-parse --show-toplevel)"
ENT="$RAIZ/design-handoff/entrega"
PUERTO="${PUERTO:-4173}"
PY="${PYTHON:-python3}"

revisar() {
  local falta=0
  command -v git  >/dev/null || { echo "Falta git"; falta=1; }
  command -v node >/dev/null || { echo "Falta Node.js (>=20.19 o >=22.12)"; falta=1; }
  command -v npm  >/dev/null || { echo "Falta npm"; falta=1; }
  command -v curl >/dev/null || { echo "Falta curl"; falta=1; }
  command -v "$PY" >/dev/null || { echo "Falta Python 3.9 o superior"; falta=1; }
  "$PY" -c "import playwright" 2>/dev/null || { echo "Falta playwright: $PY -m pip install -r $ENT/requirements.txt"; falta=1; }
  "$PY" -c "import segno" 2>/dev/null || { echo "Falta segno (QR): $PY -m pip install -r $ENT/requirements.txt"; falta=1; }
  command -v ffmpeg >/dev/null || echo "Aviso: sin ffmpeg el video queda en .webm"
  "$PY" -c "import cv2" 2>/dev/null || echo "Aviso: sin opencv-python no se decodifica el QR localmente"
  [ -z "${CHROME_PATH:-}" ] && echo "Navegador: Chromium de Playwright (si falla: $PY -m playwright install chromium, o define CHROME_PATH)"
  [ -n "${CHROME_PATH:-}" ] && echo "Navegador: $CHROME_PATH"
  echo "node $(node -v 2>/dev/null)  npm $(npm -v 2>/dev/null)  $($PY --version 2>&1)"
  return $falta
}

if [ "${1:-}" = "--check" ]; then revisar; exit $?; fi
revisar || exit 1

REF="${1:-HEAD}"
URL="${2:-}"
SHA="$(git -C "$RAIZ" rev-parse --short "$REF^{commit}")"
SALIDA="$ENT/salida/$SHA"
TMP="$(mktemp -d)"
WT="$TMP/app"
PID=""

limpiar() {
  [ -n "$PID" ] && kill "$PID" 2>/dev/null || true
  git -C "$RAIZ" worktree remove --force "$WT" 2>/dev/null || true
  rm -rf "$TMP"
}
trap limpiar EXIT

echo "== Versión $SHA en una copia aislada (no toca tu carpeta de trabajo)"
git -C "$RAIZ" worktree add --detach "$WT" "$SHA" >/dev/null

echo "== npm ci y build"
( cd "$WT" && npm ci --no-audit --no-fund && npm run build )

echo "== Demo en http://localhost:$PUERTO"
( cd "$WT" && exec npx vite preview --port "$PUERTO" --strictPort ) >"$TMP/preview.log" 2>&1 &
PID=$!
for _ in $(seq 1 30); do curl -sf "http://localhost:$PUERTO/" >/dev/null && break; sleep 1; done
curl -sf "http://localhost:$PUERTO/" >/dev/null || { cat "$TMP/preview.log"; echo "La demo no arrancó"; exit 1; }

echo "== Portada, capturas y video"
ARGS=(--base "http://localhost:$PUERTO" --out "$SALIDA" --sha "$SHA")
[ -n "$URL" ] && ARGS+=(--url "$URL")
"$PY" "$ENT/generar.py" "${ARGS[@]}"
