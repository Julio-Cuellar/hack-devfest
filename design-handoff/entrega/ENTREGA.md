# Bóveda PyME: paquete de entrega

Actualizado el 9 de diciembre de 2026. **Versión de entrega recomendada: `0c2d4bf`** (rama `feat/rediseno-final`, pasada visual sobre `c97b64b`). Capturas y video regenerados desde ese SHA, servido con `vite preview` desde un clon limpio (`npm ci` + `npm run build`, sin errores).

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

Probado en `0c2d4bf` (resultados en `captura/verificacion.json`, generado por `captura/recorrido.mjs`):

| Comprobación | Resultado |
|---|---|
| `npm ci` y `npm run build` desde un clon limpio | Pasa |
| Orden A | Estado «Bloqueada», motivo visible primero, «1 de 40 caracteres no coinciden», sin botón de revisión |
| Orden B | Pendiente y «Coincide»; con un doble clic queda **un solo** «Solicitud de revisión iniciada» y «Revisión solicitada (simulación)» |
| Móvil 390 px | **Emulación de Chrome** (390 × 844, escala 2, modo móvil), sin desplazamiento horizontal. No es un teléfono físico |
| Teclado (prueba manual, no incluida en `verificacion.json`) | Un solo tope por enlace en la bandeja; foco visible de 3 px; el foco va al título al abrir una pantalla |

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

**Enlaces:** repo https://github.com/Julio-Cuellar/hack-devfest · demo pública **[CONFIRMAR URL]** · enlace de Kaggle **[CONFIRMAR]** · video `captura/recorrido.mp4`.

**Cómo probar** (para jueces):

```sh
git clone https://github.com/Julio-Cuellar/hack-devfest
cd hack-devfest
git switch feat/rediseno-final   # o main, cuando Julio fusione el PR
npm ci
npm run dev
```

Abrir la URL de Vite, pulsar **Abrir Bóveda**, elegir **Dueño**, código `demo`.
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

Generado desde `0c2d4bf`:

- `recorrido.mp4`: 25,9 s, 1280 × 720, sin voz.
- Escritorio: `portada-escritorio.png`, `bandeja-escritorio.png`, `orden-A-escritorio.png`, `orden-A-caracter.png`, `orden-B-pendiente.png`, `orden-B-simulacion.png`.
- Móvil 390 px (emulación): `movil-portada.png`, `movil-bandeja.png`, `movil-orden-B.png`.
- `verificacion.json`: resultados medidos del recorrido.
- `../kaggle-portada-1120x560.png` y `../portada.html`: portada con el símbolo simplificado, el mismo del encabezado, el favicon y el icono instalable.

`recorrido.mjs` reemplaza al anterior `recorrido.py` (que dependía de Playwright y de la interfaz previa): usa solo Node 22 o superior, Google Chrome y ffmpeg.

Para repetirlo:

```sh
git switch feat/rediseno-final   # 0c2d4bf
npm ci && npm run build && npx vite preview --port 4173
node design-handoff/entrega/captura/recorrido.mjs http://localhost:4173 design-handoff/entrega/captura/
```

## 6. QR y teléfonos

- No hay URL pública desplegada, así que **no se generó el QR**. Con la URL HTTPS final, el QR se agrega a la portada y al writeup.
- Instalar exige HTTPS. Android (Chrome): botón «Instalar» de la portada o menú ⋮ → «Instalar app». iPhone (Safari): Compartir → «Añadir a pantalla de inicio».
- No se anuncia la instalación hasta que el QR abra la URL final en un iPhone y un Android físicos.

## 7. Lista de cierre

- [ ] Enlace de Kaggle y archivos obligatorios confirmados con la mesa
- [ ] Miguel hace push de `feat/rediseno-final` (`0c2d4bf`) y Julio coordina la fusión
- [ ] Decidir si se integra el backend de Julio (requiere JDK 21 para probarlo y adaptar el cliente)
- [ ] URL pública HTTPS desplegada, QR agregado y probado en iPhone y Android
- [ ] Writeup de Kaggle con portada, descripción, video y enlaces
- [ ] Evidencia de Devin adjunta
- [ ] Nombres del equipo
