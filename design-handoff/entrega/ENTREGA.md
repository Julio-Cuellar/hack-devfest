# Bóveda PyME: paquete de entrega

Actualizado el 9 de diciembre de 2026. **Versión de entrega: `703e22c`** (rama `feat/rediseno-final`, PR #4; este paquete es el PR #5). Modo de la entrega: **demostración con mock etiquetado**. El backend de Julio y Tangem real son integraciones pendientes de esta versión.

**Abrir la demo:** https://julio-cuellar.github.io/hack-devfest/ (HTTPS). El sitio sirve exactamente `703e22c`: https://julio-cuellar.github.io/hack-devfest/DEPLOY.txt lo declara y el paquete JS publicado (`index-vu9r2tzT.js`) es el mismo que produce `npm run build` en una copia limpia de ese commit. QR: `qr.png`.

**Recorrido en 1 minuto:** abrir la URL (o escanear el QR) → **Abrir Bóveda** → **Dueño**, código `demo` → **Orden A** (Bloqueada): «Ver motivo» y buscar el carácter alterado `9` frente a `d` → volver a la bandeja → **Orden B** (Pendiente): «Revisar» y «Solicitar revisión» → «Revisión solicitada (simulación)».

**Instalar en el teléfono** (no verificado en teléfono físico, ver sección 6): iPhone, Safari → Compartir → «Añadir a pantalla de inicio». Android, Chrome → botón «Instalar» de la portada o menú ⋮ → «Instalar aplicación». Abrir desde el icono.

## 1. Estado de los requisitos

| Requisito | Estado | Fuente |
|---|---|---|
| Code-freeze y subida a Kaggle de 16:30 a 17:00 | Publicado, sin confirmar ampliación | Agenda pública del evento en Luma |
| Enlace exacto de entrega en Kaggle | **[CONFIRMAR]** | No aparece en la agenda ni en búsquedas públicas |
| Archivos obligatorios | **[CONFIRMAR con la mesa]** | El README del equipo pide instrucciones, los dos recorridos y evidencia del MCP; la organización no lo ha confirmado |
| Repo público o privado para jueces | **[CONFIRMAR]** | `Julio-Cuellar/hack-devfest` hoy es público |
| Tangem real o simulado | **Simulado y rotulado** | La interfaz usa un mock; la revisión se rotula «(simulación)» |
| API del backend | **No integrada** | Ver sección 2 |

Preguntas pendientes para la mesa: enlace de Kaggle, campos y archivos obligatorios, si aceptan simulación de Tangem, qué evidencia de Devin piden y si hubo ampliación.

## 2. Qué se probó y qué no

Resultados en `captura/verificacion.json`, generado por `captura/recorrido.mjs` **contra la URL pública HTTPS** (sirviendo `703e22c`). Cada fila indica el nivel de la prueba:

| Comprobación | Nivel | Resultado |
|---|---|---|
| `npm ci` y `npm run build` desde un clon limpio de `703e22c` | Escritorio | Pasan; mismo bundle que el publicado |
| `DEPLOY.txt` y bundle en la URL HTTPS | Escritorio | Declaran `703e22c`; manifiesto, iconos y `sw.js` responden 200 |
| Orden A | Escritorio y emulación | «Bloqueada», motivo antes que el historial, «1 de 40 caracteres no coinciden» (posición 40, `d` → `9`), sin botón de revisión |
| Orden B | Escritorio y emulación | Pendiente y «Coincide»; con doble clic queda **un solo** «Solicitud de revisión iniciada» y «Revisión solicitada (simulación)» |
| Móvil 390 px | **Emulación de Chrome** (390 × 844, escala 2, modo móvil) | Sin desplazamiento horizontal en portada, bandeja, A y B; en A el motivo y la comparación van antes del historial; en B el resumen (importe, proveedor y destino) y «Solicitar revisión» caben en la primera pantalla. **No es un teléfono físico** |
| Teclado | Escritorio | Tab real por el protocolo de Chrome: un solo tope por fila de la bandeja, anillo de foco de 3 px en cada parada, foco inicial del detalle en el título y en B se llega a «Solicitar revisión» y «Rechazar» |
| Instalación (PWA) | Solo archivos servidos | Manifiesto con `display: standalone`, iconos 192/512/maskable y `apple-touch-icon` accesibles por HTTPS. **La instalación no se probó en ningún teléfono ni en el navegador de captura** |
| iPhone físico | **No probado** | [PENDIENTE] |
| Android físico | **No probado** | [PENDIENTE] |

**Datos de prueba** (los mismos en A y B; ver `src/mocks/data.ts`): proveedor *Suministros Orión del Norte S.A. de C.V.* (ficticio), concepto «Factura OR-2291 · 40 tramos de perfil PTR 4×4», importe 18,450.00 USDC de prueba en Sepolia (red de prueba). El destino registrado es el vector público de prueba de **ERC-55**, sección «Test Cases», https://github.com/ethereum/ERCs/blob/master/ERCS/erc-55.md: `0x5aAeb6053F3E94C9b9A09f33669435E7Ef1BeAed`. El destino de A es el mismo con el último carácter cambiado (`d` → `9`); **esa variante no es un vector publicado**, la construimos para la demostración. Todo lo que dice «Revisión solicitada» es simulado y está rotulado; nada de esta versión proviene de una integración real.

Limitaciones que siguen abiertas:

- **Los datos son un mock en memoria.** Recargar la página reinicia las órdenes, así que «la orden A conserva su bloqueo al recargar» **no está demostrado** en esta versión; solo lo garantizaría un servidor con base de datos.
- **Backend de Julio sin ejecutar.** La rama `feat/backend-rest` (`cf425bd`, Spring Boot, Java 21, PostgreSQL) trae el API REST, pero esta máquina no tiene JDK, así que no se arrancó ni se probó. Su contrato difiere del que consume el frontend (autenticación Bearer y `GET /api/me` en lugar de `/api/session`; órdenes con `supplier.{id,name}` y `registeredDestinationSnapshot`; lista como `{items: [...]}`; revisión que devuelve `{order, outcome, integration:{mode,label}}`). El frontend no lo consume todavía; conectarlo exige adaptar `src/api/client.ts` y probarlo contra el servidor en marcha.
- **Tangem real: no probado.** Ninguna pantalla de esta entrega es una confirmación de Tangem.
- **iPhone y Android físicos: no probados.** No puedo operar teléfonos desde esta máquina; el 390 px es emulación de Chrome y la instalación solo se verificó a nivel de archivos servidos. La lista para probarlos está en la sección 6.

## 3. Texto para Kaggle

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
> **Stack:** React 19, TypeScript, Vite, app instalable (PWA). Datos en un mock en memoria. Backend REST en Java/Spring Boot en desarrollo, aún sin integrar.
>
> **Pendiente:** integrar el API, y la operación real de Tangem MCP.
>
> **Uso de Devin:** [CONFIRMAR qué hizo Devin y enlace de evidencia]
>
> **Equipo:** [CONFIRMAR nombres]

**Enlaces:** repo https://github.com/Julio-Cuellar/hack-devfest · demo pública https://julio-cuellar.github.io/hack-devfest/ (ver sección 6) · enlace de Kaggle **[CONFIRMAR]** · video `captura/recorrido.mp4`.

**Cómo probar** (para jueces):

```sh
git clone https://github.com/Julio-Cuellar/hack-devfest
cd hack-devfest
git switch feat/rediseno-final   # 703e22c; o main cuando Julio fusione el PR #4
npm ci
npm run dev
```

O, sin instalar nada, abrir https://julio-cuellar.github.io/hack-devfest/. En local, abrir la dirección que imprime la terminal (por defecto `http://localhost:5173`), pulsar **Abrir Bóveda**, elegir **Dueño**, código `demo`.
Orden A: «Ver motivo» en la orden Bloqueada.
Orden B: «Revisar» en la orden Pendiente y «Solicitar revisión». La demostración responde con la simulación rotulada; otros resultados se eligen en «Controles de la demostración» (pie de página).

## 4. Guion de 30 segundos

| Tiempo | Pantalla | Voz |
|---|---|---|
| 0 a 4 s | Portada | «Verifica el destino antes de pagar.» |
| 4 a 8 s | Entrar como Dueño; bandeja con dos órdenes | «Dos órdenes al mismo proveedor, mismo importe. Solo cambia el destino.» |
| 8 a 12 s | Orden A, encabezado «Orden bloqueada» | «Bóveda PyME bloquea la orden A antes de contactar a Tangem.» |
| 12 a 18 s | Acercamiento al grupo `eAe9` frente a `eAed` | «Un solo carácter de cuarenta. Aquí está.» |
| 18 a 26 s | Orden B, «Solicitar revisión» y distintivo | «La orden B coincide y pasa a revisión humana.» |
| 26 a 30 s | Distintivo «Revisión solicitada (simulación)» en pantalla | «En esta demo, la revisión es una simulación. Nada se firma ni se envía.» |

Unas 60 palabras, a ritmo de 2 por segundo. El video regenerado dura 32,3 s, sin voz; alcanza para el guion hasta el cierre con el distintivo visible.

## 5. Material regenerado (`captura/`)

Generado desde `703e22c` contra la URL pública HTTPS, con `captura/recorrido.mjs` (Node ≥ 22, Google Chrome y ffmpeg; sin dependencias que instalar):

- `recorrido.mp4`: 32,3 s, 1280 × 720, sin voz. Abre con la tarjeta «Abre Bóveda PyME en tu teléfono» (QR, URL y pasos), muestra la portada, el acceso como Dueño, la bandeja, la orden A bloqueada con el carácter alterado señalado y la orden B con «Solicitar revisión» y «Revisión solicitada (simulación)» legible hasta el final. **No incluye la instalación**, porque no se probó en teléfono.
- Escritorio: `apertura-qr.png`, `portada-escritorio.png`, `bandeja-escritorio.png`, `orden-A-escritorio.png`, `orden-A-caracter.png`, `orden-B-pendiente.png`, `orden-B-simulacion.png`.
- Móvil 390 px (emulación): `movil-portada.png`, `movil-bandeja.png`, `movil-orden-A.png`, `movil-orden-B-pendiente.png` y `movil-orden-B.png` (tras «Solicitar revisión», con la etiqueta de simulación).
- `verificacion.json`: SHA, URL, modo y los resultados medidos (orden A y B, doble clic, teclado, 390 px).
- `../kaggle-portada-1120x560.png` y `../portada.html`: portada con el símbolo simplificado y el mismo destino de prueba.
- `../qr.png` y `../qr.svg`: QR de la sección 6.

Durante las tomas de portada el script oculta el botón «Instalar» solo en el navegador de captura; la app no cambia.

Para repetirlo:

```sh
# Contra la URL publicada (opcional: QR_URL y QR_PNG añaden la tarjeta de apertura con el QR):
QR_URL=https://julio-cuellar.github.io/hack-devfest/ QR_PNG=design-handoff/entrega/qr.png \
  node design-handoff/entrega/captura/recorrido.mjs https://julio-cuellar.github.io/hack-devfest design-handoff/entrega/captura/ 703e22c

# O contra una copia local:
git switch feat/rediseno-final   # 703e22c
npm ci && npm run dev -- --port 5177
node design-handoff/entrega/captura/recorrido.mjs http://localhost:5177 design-handoff/entrega/captura/ 703e22c
```

**Otro camino (PR #3), sin actualizar:** `generar.sh`, `generar.py` y `captura/recorrido.py` generan material con Python y Playwright. Siguen en el repo, pero sus selectores son los de la interfaz anterior («Abrir demo», «Ver detalle», panel de controles) y no se probaron contra `703e22c`; `generar.py` también es lo que produce el QR con `segno`. Para esta entrega se usó `recorrido.mjs`.

## 6. URL pública, QR y teléfonos

- **URL:** https://julio-cuellar.github.io/hack-devfest/ (GitHub Pages, rama `gh-pages`). Publicada el 9 de dic desde `703e22c` (commit `911980d` de `gh-pages`).
- **Verificación de que sirve esa versión:** `DEPLOY.txt` en la URL dice «Build de 703e22ce1cb57a6682a3975acc42ed044916cabd»; el HTML publicado carga `assets/index-vu9r2tzT.js` y `assets/index-Ndkv-bQY.css`, idénticos a los de `npm run build` en una copia limpia de `703e22c`. El recorrido completo (A, B, doble clic, teclado, 390 px) se ejecutó contra esa URL.
- **Para volver a publicar** (si cambia el commit):

  ```sh
  git clone --branch feat/rediseno-final git@github.com:Julio-Cuellar/hack-devfest.git app && cd app && git rev-parse HEAD
  npm ci && npm run build
  git clone --branch gh-pages git@github.com:Julio-Cuellar/hack-devfest.git ../pages
  rsync -a --delete --exclude .git --exclude .nojekyll dist/ ../pages/
  cd ../pages && echo "Build de <SHA completo> (feat/rediseno-final), modo mock con simulacion visible. Sin backend." > DEPLOY.txt
  git add -A && git commit -m "deploy: build de <SHA corto>" && git push origin gh-pages
  ```

- **QR:** `qr.png` y `qr.svg` apuntan a la URL exacta de arriba. Se generó con `segno` y se comprobó decodificándolo con el detector de códigos de Chrome: lee esa URL, y esa URL abre `703e22c`. Si la URL cambia, hay que regenerarlo.
- **Service worker:** guarda solo la interfaz; las navegaciones van primero a la red, así que un teléfono que tenía la versión anterior carga la nueva al abrir con conexión.
- **Los datos son un mock en memoria:** al cerrar o recargar la app, las órdenes vuelven a su estado inicial. Es esperado en esta versión.

### Prueba en teléfonos físicos: pendiente, registrar por separado

No puedo operar teléfonos desde esta máquina. Lo verificado y lo pendiente, por nivel:

| Nivel | Qué | Estado |
|---|---|---|
| Escritorio (Chrome) | URL HTTPS, `DEPLOY.txt`, A, B, doble clic, teclado, manifiesto/SW servidos | Verificado el 9 dic |
| Emulación (Chrome, 390 × 844) | A y B sin desplazamiento horizontal, orden de bloques, botón en primera pantalla | Verificado el 9 dic |
| iPhone físico (Safari) | Abrir con el QR, instalar, abrir desde el icono, A y B | **[PENDIENTE: modelo, iOS, resultado]** |
| Android físico (Chrome) | Abrir con el QR, instalar, abrir desde el icono, A y B | **[PENDIENTE: modelo, Android, resultado]** |

**Lista para iPhone (Safari):**
1. Escanear `qr.png` con la cámara, o abrir la URL en Safari. Debe verse «Bóveda PyME» con la franja «Datos ficticios».
2. Compartir → «Añadir a pantalla de inicio» → Añadir. Abrir **desde el icono**: debe verse sin barra de Safari.
3. Abrir Bóveda → Dueño, código `demo`. **A:** «Ver motivo»; comprobar «Orden bloqueada», el carácter marcado y que no hay botón de revisión. **B:** «Revisar» → «Solicitar revisión», tocar dos veces rápido: debe quedar un solo «Solicitud de revisión iniciada» y «Revisión solicitada (simulación)».
4. Comprobar: sin desplazamiento lateral, botones fáciles de tocar, texto legible sin hacer zoom (los campos no deben ampliar la pantalla al enfocarse).

**Lista para Android (Chrome):** igual, pero instalando con el botón «Instalar» de la portada o con ⋮ → «Instalar aplicación», y abriendo desde el icono del cajón de apps o de la pantalla de inicio.

Anotar en la tabla de arriba modelo, versión del sistema y resultado de cada paso, y capturas si fallara alguno. Mientras esas filas sigan en [PENDIENTE], no se anuncia la instalación como probada.

## 7. Lista de cierre

- [ ] Enlace de Kaggle y archivos obligatorios confirmados con la mesa
- [ ] Julio revisa y fusiona el PR #4 (`703e22c`) y este PR #5
- [x] `gh-pages` publicada con `703e22c` y verificada con `DEPLOY.txt` (sección 6)
- [ ] Decidir si se integra el backend de Julio (requiere JDK 21 para probarlo y adaptar el cliente)
- [ ] QR y URL probados en iPhone y Android físicos (tabla de la sección 6)
- [ ] Writeup de Kaggle con portada, descripción, video y enlaces
- [ ] Evidencia de Devin adjunta
- [ ] Nombres del equipo
