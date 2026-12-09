# Bóveda PyME: paquete de entrega

Actualizado el 9 de diciembre de 2026, 16:00. Basado en `main` `f8db84c` (PR #2), que compila con `npm run build`.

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

## 4. Capturas y recorrido

Archivos preliminares tomados de `main` `f8db84c` con `npx vite preview`:

- `captura/orden-A-escritorio.png`: pantalla completa de la orden A.
- `captura/orden-A-caracter.png`: comparación con el carácter alterado.
- `captura/orden-B-simulacion.png`: orden B con «Revisión solicitada (simulación)».
- `captura/recorrido-30s.mp4`: 27 s, 1280 × 720, sin voz.
- `captura/recorrido.py`: regenera todo contra cualquier URL.

Cuando Miguel confirme la versión de entrega:

```sh
npm ci && npm run build && npx vite preview --port 4173
pip install playwright && playwright install chromium
python3 design-handoff/entrega/captura/recorrido.py http://localhost:4173 design-handoff/entrega/captura/
```

## 5. QR y teléfonos

- No hay URL pública desplegada. Sin ella, el QR no puede abrirse desde un teléfono.
- La prueba en iPhone y Android requiere los teléfonos físicos del equipo.
- La instalación no se anuncia hasta que el QR abra la URL final en ambos teléfonos.

## 6. Lista de cierre (16:30 a 17:00)

- [ ] Enlace de Kaggle y archivos obligatorios confirmados con la mesa
- [ ] Miguel confirma el SHA de entrega
- [ ] Capturas y video regenerados con ese SHA
- [ ] URL pública desplegada y QR probado en iPhone y Android
- [ ] Writeup de Kaggle con portada, descripción, video y enlaces
- [ ] Evidencia de Devin adjunta
- [ ] Nombres del equipo
