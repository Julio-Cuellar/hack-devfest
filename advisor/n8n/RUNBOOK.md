# RUNBOOK: asesor en n8n (local)

Cadena: app -> backend Spring (`/api/advisor/*`) -> **n8n** (`http://127.0.0.1:5678/webhook/...`) -> Anthropic. El teléfono nunca habla con n8n. Contrato: `docs/integracion/contrato-n8n-y-alta-dueno.md`, sección B.

## Qué hay en esta carpeta

| Archivo | Para qué |
|---|---|
| `docker-compose.yml` | n8n 2.44.5 (imagen oficial `docker.n8n.io/n8nio/n8n`), solo `127.0.0.1:5678`, volumen `boveda_n8n_data`, red propia, **sin guardar ejecuciones**, sin telemetría ni avisos de versión |
| `boveda-advisor.workflow.json` | Workflow importable (18 nodos): `POST /webhook/boveda-advisor` y `GET /webhook/boveda-advisor-health`, ambos con Header Auth `X-Boveda-Secret`. **Generado**, no se edita a mano |
| `construir-workflow.js` | Genera el JSON anterior a partir de los nodos Code de `nodos/webhook/*.js` (los de `advisor/scripts/empaquetar.js`) |
| `credenciales.plantilla.json` | Credenciales con valores **placeholder** (`__ADVISOR_N8N_SECRET__` y `REEMPLAZAR`); sin ningún secreto real |
| `arrancar.sh` | Levanta todo de forma idempotente |

## Arrancar

```bash
bash advisor/n8n/arrancar.sh
```

Hace, en orden: regenera el workflow si existen los nodos, `docker compose up -d`, importa la credencial del webhook, crea las credenciales placeholder solo si no existen, importa y publica el workflow (reinicia n8n solo si cambió), y llama al health. Se puede repetir sin riesgo: la segunda vez no cambia nada (unos 12 s).

El secreto del webhook se lee de `~/.cache/boveda-demo/tokens.env` (variable `ADVISOR_N8N_SECRET`, o la ruta en `BOVEDA_TOKENS_ENV`). Nunca se imprime ni se escribe en el repo. Si vuelves a generarlo, repite `arrancar.sh` y la credencial se actualiza.

Salida esperada al final:

```
[arrancar] health OK: {"ok":true,"llm":false}
[arrancar] PENDIENTE: pega tu clave de Anthropic en http://127.0.0.1:5678 (...)
```

`llm:false` es lo normal hasta pegar la clave: el **formulario guiado** ya funciona (no usa modelo); texto e imagen responden «usa el formulario guiado».

## Dónde pegar la clave de Anthropic (lo hace la persona, una sola vez)

1. Abre `http://127.0.0.1:5678`. La primera vez n8n pide crear la cuenta de propietario: créala tú (correo y contraseña locales; no hay cuenta previa).
2. Menú **Credentials** (o *Overview > Credentials*) > **Anthropic (Boveda)** (tipo *Anthropic*).
3. En **API Key** borra `REEMPLAZAR` y pega tu clave. Deja **Base URL** como está (`https://api.anthropic.com`). **Save**. (El botón de prueba de la credencial llama a `/v1/models`.)
4. Comprueba: `llm` debe pasar a `true` (ver más abajo). No hace falta reiniciar ni reimportar.

`arrancar.sh` **no pisa** esa credencial al repetirse (solo crea las placeholder si no existen). La clave nunca va a archivos, variables de entorno ni al repo.

## Probar con curl (sin imprimir secretos)

```bash
set -a; . ~/.cache/boveda-demo/tokens.env; set +a     # carga ADVISOR_N8N_SECRET sin mostrarlo
n8c() { curl -s -H @<(printf 'X-Boveda-Secret: %s\n' "$ADVISOR_N8N_SECRET") "$@"; }   # el secreto no aparece en argv

# health: {"ok":true,"llm":false}  (true solo con la clave pegada y válida)
n8c http://127.0.0.1:5678/webhook/boveda-advisor-health

# formulario guiado (no necesita clave)
n8c -H 'content-type: application/json' \
  -d '{"form":{"kind":"tienda","cashPrice":"7999","payment":"149","periodicity":"semanal","numberOfPayments":104}}' \
  http://127.0.0.1:5678/webhook/boveda-advisor

# texto (con clave: pasa por Anthropic; sin clave: respuesta controlada llm_not_configured)
n8c -H 'content-type: application/json' \
  -d '{"messages":[{"text":"Esta TV cuesta $7,999 de contado y la dan a $149 semanales por 104 semanas."}]}' \
  http://127.0.0.1:5678/webhook/boveda-advisor

# 400 con fields
n8c -w ' [%{http_code}]\n' -H 'content-type: application/json' -d '{}' http://127.0.0.1:5678/webhook/boveda-advisor

# sin secreto o con secreto malo: 403 "Authorization data is wrong!"
curl -s -w ' [%{http_code}]\n' http://127.0.0.1:5678/webhook/boveda-advisor-health
```

Códigos: 200 (respuesta del asesor), 400 (`validation_failed` con `fields`), 403 (secreto ausente o incorrecto, sin detalles). Con el backend: `ADVISOR_MODE=n8n`, `ADVISOR_N8N_URL=http://127.0.0.1:5678`, `ADVISOR_N8N_SECRET` (el mismo de `tokens.env`).

## Apagar

```bash
docker compose -f advisor/n8n/docker-compose.yml stop      # pausa (conserva credenciales y la cuenta)
docker compose -f advisor/n8n/docker-compose.yml down      # quita el contenedor, conserva el volumen
docker compose -f advisor/n8n/docker-compose.yml down -v   # borra TAMBIEN el volumen (credenciales, clave pegada y propietario)
```

Con `restart: unless-stopped`, n8n vuelve solo al reiniciar Docker salvo que lo detengas con `stop`/`down`.

## Cambiar nodos o el workflow

1. Los nodos Code se regeneran en `advisor/` con `node scripts/empaquetar.js` (ver `nodos/README.md`).
2. `NODOS_DIR=<ruta>/advisor/n8n/nodos node advisor/n8n/construir-workflow.js` regenera `boveda-advisor.workflow.json` (o simplemente `NODOS_DIR=... bash arrancar.sh`).
3. `bash advisor/n8n/arrancar.sh` lo importa, publica y reinicia n8n.
4. Opcional: `CON_BANXICO=1 node construir-workflow.js` añade la consulta de CETES (nodo `Leer CETES` y la credencial `Banxico (Boveda)`, placeholder `REEMPLAZAR` para pegar el token en la interfaz). Por defecto va apagada, igual que el servicio Node sin `BANXICO_TOKEN` (usa el respaldo de CETES).

## Notas y límites

- **Privacidad**: `EXECUTIONS_DATA_SAVE_ON_SUCCESS/ON_ERROR=none`, `..._MANUAL_EXECUTIONS=false`, y lo mismo en los ajustes del workflow. El editor no mostrará datos de ejecuciones (es lo previsto). Los nodos solo registran `{fecha, tipo_entrada, semaforo, estado_sipres}`. La foto y el texto sí viajan a Anthropic cuando hay clave.
- **Health y Anthropic**: cada llamada a `health` hace un `GET https://api.anthropic.com/v1/models` (con la credencial). Si el backend lo consulta con mucha frecuencia, conviene cachear el resultado en el backend.
- **JSON mal formado** en el cuerpo: lo rechaza n8n antes del workflow con 422 (el servicio Node daba 400). El backend Spring siempre manda JSON válido.
- **Clave inválida (401/403 de Anthropic)**: el workflow responde `llm_not_configured` («usa el formulario guiado»); el servicio Node respondería `llm_error`. Es la conducta documentada en `nodos/README.md`.
- El modelo es `claude-haiku-5-5` (igual que `advisor/src/app.js`). Si tu cuenta no lo tiene, cambia `ADVISOR_MODEL` (n8n bloquea `$env` por seguridad: habría que regenerar los nodos con otro valor por defecto).
