#!/usr/bin/env bash
# Levanta n8n local con el workflow del asesor de Boveda PyME. Idempotente.
#
#   bash advisor/n8n/arrancar.sh
#
# Hace: (1) regenera el workflow si hay nodos, (2) docker compose up -d, (3) importa la credencial
# del webhook (el secreto sale de tokens.env y nunca se imprime ni se escribe en el repo),
# (4) importa las credenciales de Anthropic y Banxico con el valor REEMPLAZAR solo si todavia
# no existen (asi no pisa la clave que la persona pegue en n8n), (5) importa y publica el
# workflow, (6) reinicia n8n solo si algo cambio, (7) comprueba la salud.
# No crea la cuenta de propietario de n8n y no toca ninguna clave de Anthropic.
set -euo pipefail

AQUI="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$AQUI"

TOKENS="${BOVEDA_TOKENS_ENV:-$HOME/.cache/boveda-demo/tokens.env}"
CONTENEDOR=boveda-n8n
WORKFLOW=boveda-advisor.workflow.json
WORKFLOW_ID=BovedaAdvisor0001
BASE=http://127.0.0.1:5678
MARCA=/home/node/.n8n/.boveda-importado

msg() { printf '[arrancar] %s\n' "$*"; }
fallo() { printf '[arrancar] ERROR: %s\n' "$*" >&2; exit 1; }

command -v docker >/dev/null || fallo "docker no esta instalado"
command -v node >/dev/null || fallo "node no esta instalado"
[ -r "$TOKENS" ] || fallo "no se puede leer $TOKENS (debe definir ADVISOR_N8N_SECRET)"
set -a; . "$TOKENS"; set +a
[ -n "${ADVISOR_N8N_SECRET:-}" ] || fallo "ADVISOR_N8N_SECRET esta vacio en $TOKENS"
export ADVISOR_N8N_SECRET

# 1) Workflow: se regenera si estan los nodos generados (NODOS_DIR o advisor/n8n/nodos/webhook).
if [ -d "${NODOS_DIR:-$AQUI/nodos}/webhook" ]; then
  node construir-workflow.js >/dev/null
  msg "workflow generado"
fi
[ -f "$WORKFLOW" ] || fallo "falta $WORKFLOW"

# 2) n8n
docker compose up -d >/dev/null
esperar_salud() {
  local i
  for i in $(seq 1 60); do
    if [ "$(curl -s -o /dev/null -w '%{http_code}' "$BASE/healthz" || true)" = 200 ]; then return 0; fi
    sleep 2
  done
  fallo "n8n no respondio en /healthz"
}
esperar_salud
msg "n8n arriba en $BASE"

# 3) Credencial del webhook (siempre; asi se rota el secreto con solo volver a ejecutar)
node -e '
const t = JSON.parse(require("fs").readFileSync("credenciales.plantilla.json", "utf8"));
const c = t.filter(x => x.type === "httpHeaderAuth" && x.data.value === "__ADVISOR_N8N_SECRET__")
  .map(x => ({ ...x, data: { ...x.data, value: process.env.ADVISOR_N8N_SECRET } }));
process.stdout.write(JSON.stringify(c));
' | docker exec -i "$CONTENEDOR" sh -c 'umask 077; cat > /tmp/cred-webhook.json; n8n import:credentials --input=/tmp/cred-webhook.json >/dev/null 2>&1; r=$?; rm -f /tmp/cred-webhook.json; exit $r' \
  || fallo "no se pudo importar la credencial del webhook"
msg "credencial del webhook importada"

# 4) Credenciales placeholder (REEMPLAZAR) solo si no existen
# (La exportacion no es "decrypted": solo trae ids y datos cifrados, y se procesa por tuberia.)
NUEVAS="$(docker exec "$CONTENEDOR" sh -c 'n8n export:credentials --all --output=/tmp/cred-lista.json >/dev/null 2>&1; cat /tmp/cred-lista.json 2>/dev/null; rm -f /tmp/cred-lista.json' \
  | node -e '
const fs = require("fs");
const t = JSON.parse(fs.readFileSync("credenciales.plantilla.json", "utf8"));
let existentes = [];
try { existentes = JSON.parse(fs.readFileSync(0, "utf8")).map(c => c.id); } catch { process.stderr.write("no se pudo leer la lista de credenciales\n"); process.exit(2); }
const wf = fs.readFileSync(process.argv[1], "utf8");
const nuevas = t.filter(x => x.data.value !== "__ADVISOR_N8N_SECRET__" && wf.includes(x.id) && !existentes.includes(x.id));
process.stdout.write(JSON.stringify(nuevas));
' "$WORKFLOW")"
if [ "$NUEVAS" != "[]" ]; then
  printf '%s' "$NUEVAS" | docker exec -i "$CONTENEDOR" sh -c 'umask 077; cat > /tmp/cred-nuevas.json; n8n import:credentials --input=/tmp/cred-nuevas.json >/dev/null 2>&1; r=$?; rm -f /tmp/cred-nuevas.json; exit $r' \
    || fallo "no se pudieron importar las credenciales placeholder"
  msg "credenciales placeholder (REEMPLAZAR) creadas: Anthropic (Boveda) y/o Banxico (Boveda)"
else
  msg "credenciales Anthropic/Banxico ya existen: no se tocan"
fi

# 5) Workflow: importar y publicar si cambio (o si no esta activo)
HUELLA="$( { cat "$WORKFLOW"; printf '%s' "$ADVISOR_N8N_SECRET"; } | sha256sum | cut -d' ' -f1)"
ACTUAL="$(docker exec "$CONTENEDOR" sh -c "cat $MARCA 2>/dev/null" || true)"
ACTIVO="$(docker exec "$CONTENEDOR" n8n list:workflow --active=true --onlyId 2>/dev/null | grep -c "^$WORKFLOW_ID$" || true)"
if [ "$HUELLA" = "$ACTUAL" ] && [ "$ACTIVO" = 1 ]; then
  msg "workflow ya importado y activo: sin cambios"
else
  docker exec -i "$CONTENEDOR" sh -c 'cat > /tmp/wf.json; n8n import:workflow --input=/tmp/wf.json >/dev/null 2>&1; r=$?; rm -f /tmp/wf.json; exit $r' < "$WORKFLOW" \
    || fallo "no se pudo importar el workflow"
  docker exec "$CONTENEDOR" n8n publish:workflow --id="$WORKFLOW_ID" >/dev/null 2>&1 || fallo "no se pudo publicar el workflow"
  docker exec "$CONTENEDOR" sh -c "printf '%s' '$HUELLA' > $MARCA"
  msg "workflow importado y publicado; reiniciando n8n para activarlo"
  docker compose restart n8n >/dev/null
  esperar_salud
fi

# 6) Comprobacion: health con secreto (sin imprimirlo)
SALUD=""
for i in $(seq 1 20); do
  SALUD="$(curl -s -m 15 -H @<(printf 'X-Boveda-Secret: %s\n' "$ADVISOR_N8N_SECRET") "$BASE/webhook/boveda-advisor-health" || true)"
  case "$SALUD" in *'"ok":true'*) break ;; esac
  sleep 2
done
case "$SALUD" in
  *'"ok":true'*) msg "health OK: $SALUD" ;;
  *) fallo "el webhook de health no respondio como se esperaba" ;;
esac
case "$SALUD" in
  *'"llm":true'*) msg "el modelo de IA responde (credencial Anthropic valida)" ;;
  *) msg "PENDIENTE: pega tu clave de Anthropic en $BASE (Credentials > Anthropic (Boveda)); mientras tanto solo funciona el formulario guiado" ;;
esac
