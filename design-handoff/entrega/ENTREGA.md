# Bóveda PyME: paquete de entrega

Actualizado el 9 de diciembre de 2026, 16:20. Basado en `main` `f8db84c` (PR #2), que compila con `npm run build`.

## 1. Estado de los requisitos

| Requisito | Estado | Fuente |
|---|---|---|
| Code-freeze y subida a Kaggle de 16:30 a 17:00 | Publicado, sin confirmar ampliación | Agenda pública del evento en Luma |
| Enlace exacto de entrega en Kaggle | **Sin confirmar** | No aparece en la agenda ni en búsquedas públicas |
| Archivos obligatorios | **Sin confirmar** | El README del equipo pide instrucciones, los dos recorridos y evidencia del MCP; la organización no lo ha confirmado |
| Repo público o privado para jueces | **Sin confirmar** | El repo `Julio-Cuellar/hack-devfest` hoy es público |
| Tangem real o simulado | **Sin confirmar** | La app usa mock; la revisión se rotula como simulación |

Preguntas pendientes para la mesa: enlace de Kaggle, campos y archivos obligatorios, si aceptan simulación de Tangem, qué evidencia de Devin piden y si hubo ampliación.

## 2. Texto para Kaggle

**Título:** Bóveda PyME

**Subtítulo:** Verifica el destino antes de pagar

**Portada:** `kaggle-portada-1120x560.png` (2:1).

**Descripción:**

> Basta un carácter distinto en la dirección de destino para que un pago a proveedor termine en manos equivocadas. Bóveda PyME compara cada orden con el destino registrado del proveedor antes de cualquier firma.
>
> **Orden A, destino alterado.** Mismo proveedor, importe, activo y red; solo cambia 1 de 40 caracteres. La orden queda bloqueada antes de contactar a Tangem, el carácter alterado se resalta y no hay acción de revisión disponible.
>
> **Orden B, destino coincidente.** Los 40 caracteres coinciden. El dueño solicita revisión. En esta versión la revisión es una simulación rotulada: no es una confirmación de Tangem y el recorrido se detiene antes de firmar o enviar fondos.
>
> **Roles:** el contador captura órdenes y ve las suyas; el dueño ve la bandeja de la empresa, rechaza o solicita revisión.
>
> **Stack:** React 19, TypeScript, Vite. Datos en un mock en memoria.
>
> **Pendiente:** API, PostgreSQL y operación real de Tangem MCP.
>
> **Uso de Devin:** [CONFIRMAR qué hizo Devin y enlace de evidencia]
>
> **Equipo:** [CONFIRMAR nombres]

**Enlaces:** repo https://github.com/Julio-Cuellar/hack-devfest · demo pública [CONFIRMAR URL] · video `recorrido-30s.mp4`.

**Cómo probar** (para jueces):

```sh
git clone https://github.com/Julio-Cuellar/hack-devfest
cd hack-devfest
npm ci
npm run dev
```

Abrir la URL de Vite, pulsar **Abrir demo**, elegir **Dueño**, código `demo`.
Orden A: «Ver detalle» en la orden Bloqueada.
Orden B: en «Controles de ejemplo (solo mock)» elegir «Revisión solicitada (simulación)», abrir la orden Pendiente y pulsar «Solicitar revisión».

## 3. Guion de 30 segundos

| Tiempo | Pantalla | Voz |
|---|---|---|
| 0 a 4 s | Portada o landing | «Verifica el destino antes de pagar.» |
| 4 a 8 s | Entrar como Dueño; bandeja con dos órdenes | «Dos órdenes al mismo proveedor, mismo importe. Solo cambia el destino.» |
| 8 a 12 s | Orden A, encabezado «Orden bloqueada» | «Bóveda PyME bloquea la orden A antes de contactar a Tangem.» |
| 12 a 18 s | Acercamiento al grupo `eAe9` frente a `eAed` | «Un solo carácter de cuarenta. Aquí está.» |
| 18 a 26 s | Orden B, «Solicitar revisión» y distintivo | «La orden B coincide y pasa a revisión humana.» |
| 26 a 30 s | Distintivo «Revisión solicitada (simulación)» en pantalla | «En esta demo, la revisión es una simulación. Nada se firma ni se envía.» |

Unas 60 palabras, a ritmo de 2 por segundo. El distintivo «(simulación)» debe verse completo en el cierre.

## 4. Regenerar portada, capturas, video y QR

Un solo comando compila la versión pedida en una copia aislada, levanta la demo y genera todo. No toca la carpeta de trabajo.

### Dependencias

| Herramienta | Versión | Para qué |
|---|---|---|
| git, curl | cualquiera | Copia aislada de la versión y espera de la demo |
| Node.js y npm | Node ≥20.19 o ≥22.12 | `npm ci`, `npm run build`, `vite preview` |
| Python | ≥3.9 | `generar.py` |
| `playwright`, `segno` | ver `requirements.txt` | Navegador automatizado y QR |
| `opencv-python-headless` | opcional | Comprueba que el QR se lee y apunta a la URL exacta |
| ffmpeg | opcional | Convierte el video a MP4; sin él queda en WebM |

En Windows, correr desde Git Bash o WSL.

### Preparar una vez (desde la raíz del repo)

```sh
python3 -m venv ~/.venv-entrega   # fuera del repo, para no subirlo
~/.venv-entrega/bin/pip install -r design-handoff/entrega/requirements.txt
~/.venv-entrega/bin/python -m playwright install chromium
PYTHON=~/.venv-entrega/bin/python design-handoff/entrega/generar.sh --check
```

Si la descarga de Chromium falla, usar un Chrome instalado: `export CHROME_PATH="/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"`.

### Generar

```sh
# Ensayo con la versión actual
PYTHON=~/.venv-entrega/bin/python design-handoff/entrega/generar.sh

# Versión final confirmada por Miguel
PYTHON=~/.venv-entrega/bin/python design-handoff/entrega/generar.sh <SHA>

# Versión final más QR, cuando exista la URL HTTPS
PYTHON=~/.venv-entrega/bin/python design-handoff/entrega/generar.sh <SHA> https://<url-final>
```

### Archivos generados

Carpeta: `design-handoff/entrega/salida/<SHA>/` (fuera de git por `.gitignore`).

| Archivo | Contenido |
|---|---|
| `portada-1120x560.png` | Portada de Kaggle |
| `orden-A-escritorio.png` | Orden A, pantalla completa |
| `orden-A-caracter.png` | Comparación con el carácter alterado |
| `orden-B-simulacion.png` | Orden B con «Revisión solicitada (simulación)» |
| `recorrido-30s.mp4` | Recorrido de 27 s, 1280 × 720, sin voz |
| `qr.png`, `qr.svg` | Solo con URL; el script rechaza URLs sin `https://` y falla si el QR no decodifica a la URL exacta |
| `manifiesto.txt` | SHA, URL, fecha y tamaño de cada archivo |

### Ensayo realizado

- 9 dic 2026, 16:16, sobre `main` `f8db84c`, entorno Python limpio y Chromium de Playwright.
- Tiempo total: 39 s. Build sin errores; 7 archivos generados; video de 27.0 s.
- QR de prueba con `https://github.com/Julio-Cuellar/hack-devfest`: decodificado localmente a la URL exacta.
- La copia aislada se borró al terminar.

Las imágenes de `captura/` son del ensayo anterior y sirven de respaldo.

## 5. QR y teléfonos

- Falta la URL HTTPS final. Con ella: `generar.sh <SHA> https://<url-final>`.
- La lectura local del QR no reemplaza la prueba en teléfono. El equipo 2 debe escanear `qr.png` en pantalla con la cámara de un iPhone y de un Android, y confirmar que abren la URL exacta y la demo carga.
- Registrar en `manifiesto.txt` o en el chat: modelo, sistema y resultado de cada teléfono.
- La instalación no se anuncia hasta que pase en ambos teléfonos.

## 6. Lista de cierre (16:30 a 17:00)

- [ ] Enlace de Kaggle y archivos obligatorios confirmados con la mesa
- [ ] Miguel confirma el SHA de entrega
- [ ] `generar.sh <SHA>` corrido con ese SHA
- [ ] URL pública desplegada y QR probado en iPhone y Android
- [ ] Writeup de Kaggle con portada, descripción, video y enlaces
- [ ] Evidencia de Devin adjunta
- [ ] Nombres del equipo
