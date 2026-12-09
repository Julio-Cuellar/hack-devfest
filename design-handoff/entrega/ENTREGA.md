# Bóveda PyME: paquete de entrega

Actualizado el 9 de diciembre de 2026. **Versión de entrega: `3483b09`** (rama `feat/rediseno-final`, PR #4; este paquete es el PR #5). Modo de la entrega: **demostración con mock etiquetado**. El backend de Julio y Tangem real son integraciones pendientes de esta versión. Capturas, video y `verificacion.json` se regeneraron desde `3483b09` en una copia limpia (`npm ci`, `npm run build` y `npm run dev`).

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

Probado en `3483b09` (resultados en `captura/verificacion.json`, generado por `captura/recorrido.mjs`):

| Comprobación | Resultado |
|---|---|
| `npm ci` y `npm run build` desde un clon limpio de `3483b09` | Pasan |
| Orden A | Estado «Bloqueada», motivo visible primero, «1 de 40 caracteres no coinciden», sin botón de revisión |
| Orden B | Pendiente y «Coincide»; con un doble clic queda **un solo** «Solicitud de revisión iniciada» y «Revisión solicitada (simulación)» |
| Móvil 390 px | **Emulación de Chrome** (390 × 844, escala 2, modo móvil): sin desplazamiento horizontal; en la orden B se pulsa «Solicitar revisión» y se espera la etiqueta de simulación antes de capturar. No es un teléfono físico |
| Acceso | Con `npm run dev` el código `demo` abre la bandeja (rol Dueño) |
| Teclado | Pruebas con Tab real por el protocolo de Chrome (en `verificacion.json`): un solo tope por enlace de fila («Revisar», «Ver motivo»), anillo de foco de 3 px visible en cada parada, el foco inicial del detalle es el título y en la orden B se llega a «Solicitar revisión» y «Rechazar» |

Limitaciones que siguen abiertas:

- **Los datos son un mock en memoria.** Recargar la página reinicia las órdenes, así que «la orden A conserva su bloqueo al recargar» **no está demostrado** en esta versión; solo lo garantizaría un servidor con base de datos.
- **Backend de Julio sin ejecutar.** La rama `feat/backend-rest` (`cf425bd`, Spring Boot, Java 21, PostgreSQL) trae el API REST, pero esta máquina no tiene JDK, así que no se arrancó ni se probó. Su contrato difiere del que consume el frontend (autenticación Bearer y `GET /api/me` en lugar de `/api/session`; órdenes con `supplier.{id,name}` y `registeredDestinationSnapshot`; lista como `{items: [...]}`; revisión que devuelve `{order, outcome, integration:{mode,label}}`). El frontend no lo consume todavía; conectarlo exige adaptar `src/api/client.ts` y probarlo contra el servidor en marcha.
- **Tangem real: no probado.** Ninguna pantalla de esta entrega es una confirmación de Tangem.
- **iPhone y Android físicos: no probados.** La instalación (PWA) solo se verificó en local (manifiesto, iconos, service worker activo).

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
git switch feat/rediseno-final   # 3483b09; o main cuando Julio fusione el PR #4
npm ci
npm run dev
```

Abrir la dirección que imprime la terminal (por defecto `http://localhost:5173`), pulsar **Abrir Bóveda**, elegir **Dueño**, código `demo`.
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

Unas 60 palabras, a ritmo de 2 por segundo. El video regenerado dura 25,9 s, sin voz; alcanza para el guion hasta el cierre con el distintivo visible.

## 5. Material regenerado (`captura/`)

Generado desde `3483b09` contra `npm run dev`, con `captura/recorrido.mjs` (Node ≥ 22, Google Chrome y ffmpeg; sin dependencias que instalar):

- `recorrido.mp4`: 26,9 s, 1280 × 720, sin voz. Muestra la portada, la bandeja, la orden A bloqueada con el carácter alterado y la orden B con «Revisión solicitada (simulación)» legible hasta el final.
- Escritorio: `portada-escritorio.png`, `bandeja-escritorio.png`, `orden-A-escritorio.png`, `orden-A-caracter.png`, `orden-B-pendiente.png`, `orden-B-simulacion.png`.
- Móvil 390 px (emulación): `movil-portada.png`, `movil-bandeja.png`, `movil-orden-B-pendiente.png` y `movil-orden-B.png` (tras «Solicitar revisión», con la etiqueta de simulación).
- `verificacion.json`: SHA, modo y los resultados medidos (orden A y B, doble clic, teclado, 390 px).
- `../kaggle-portada-1120x560.png` y `../portada.html`: portada con el símbolo simplificado.
- `../qr.png` y `../qr.svg`: QR de la sección 6.

Durante las tomas de portada el script oculta el botón «Instalar» solo en el navegador de captura; la app no cambia.

Para repetirlo:

```sh
git switch feat/rediseno-final   # 3483b09
npm ci && npm run dev -- --port 5177
node design-handoff/entrega/captura/recorrido.mjs http://localhost:5177 design-handoff/entrega/captura/ 3483b09
```

**Otro camino (PR #3), sin actualizar:** `generar.sh`, `generar.py` y `captura/recorrido.py` generan material con Python y Playwright. Siguen en el repo, pero sus selectores son los de la interfaz anterior («Abrir demo», «Ver detalle», panel de controles) y no se probaron contra `3483b09`; `generar.py` también es lo que produce el QR con `segno`. Para esta entrega se usó `recorrido.mjs`.

## 6. URL pública, QR y teléfonos

- **URL:** https://julio-cuellar.github.io/hack-devfest/ (GitHub Pages, rama `gh-pages`, publicada por Julio). Comprobado el 9 de dic desde Chrome de escritorio: abre «Bóveda PyME» por HTTPS, el acceso `demo` funciona, la orden A queda bloqueada con motivo y sin botón de revisión, la orden B con doble clic deja un solo intento y muestra «Revisión solicitada (simulación)»; el manifiesto y el service worker están activos.
- **Desfase:** esa publicación es un build de `0c2d4bf` (según `DEPLOY.txt`), no de `3483b09`. Para publicar la versión de entrega:

  ```sh
  git clone --branch feat/rediseno-final git@github.com:Julio-Cuellar/hack-devfest.git app && cd app && git rev-parse --short HEAD   # 3483b09
  npm ci && npm run build
  git clone --branch gh-pages git@github.com:Julio-Cuellar/hack-devfest.git ../pages
  rsync -a --delete --exclude .git --exclude .nojekyll --exclude DEPLOY.txt dist/ ../pages/
  cd ../pages && echo "Build de 3483b09 (feat/rediseno-final), modo mock con simulacion visible. Sin backend." > DEPLOY.txt
  git add -A && git commit -m "deploy: build de 3483b09" && git push origin gh-pages
  ```

- **QR:** `qr.png` y `qr.svg` apuntan a la URL exacta de arriba (`https://julio-cuellar.github.io/hack-devfest/`). Se generó con `segno` y se comprobó decodificándolo con el detector de códigos de Chrome: lee exactamente esa URL. Si la URL cambia, hay que regenerarlo.
- **Prueba en teléfonos: pendiente, registrar por separado.**

  | Dispositivo | Abrir la URL con el QR | Instalar en pantalla de inicio |
  |---|---|---|
  | iPhone (Safari) | [PENDIENTE: modelo, iOS, resultado] | [PENDIENTE] |
  | Android (Chrome) | [PENDIENTE: modelo, Android, resultado] | [PENDIENTE] |

  Instalar: iPhone, Compartir → «Añadir a pantalla de inicio»; Android, botón «Instalar» de la portada o menú ⋮. No se anuncia la instalación hasta que ambas filas estén verificadas en teléfonos físicos.

## 7. Lista de cierre

- [ ] Enlace de Kaggle y archivos obligatorios confirmados con la mesa
- [ ] Julio revisa y fusiona el PR #4 (`3483b09`) y este PR #5
- [ ] Julio vuelve a publicar `gh-pages` con `3483b09` (comandos en la sección 6)
- [ ] Decidir si se integra el backend de Julio (requiere JDK 21 para probarlo y adaptar el cliente)
- [ ] QR y URL probados en iPhone y Android físicos (tabla de la sección 6)
- [ ] Writeup de Kaggle con portada, descripción, video y enlaces
- [ ] Evidencia de Devin adjunta
- [ ] Nombres del equipo
