# Design system de Bóveda PyME

Versión 1.0, 9 de diciembre de 2026. Fuente de verdad: `tokens.css`. `tokens.json` se genera desde ese archivo con `_src/scripts/tokens_json.py`.

Todas las variables usan el prefijo `--bp-` y todas las clases `.bp-`, para convivir con los estilos del equipo principal sin colisiones.

## 1. Color

### Marca

| Token | Valor | Uso |
|---|---|---|
| `--bp-tinta-900` | `#0F1A2E` | Texto principal, fondos oscuros (footer, sección Tangem) |
| `--bp-tinta-800` | `#15233B` | Color de marca, botón primario, navegación activa |
| `--bp-tinta-700` | `#22365A` | Hover del primario |
| `--bp-tinta-600` | `#34507F` | Indicador de métrica neutra |
| `--bp-laton-500` | `#9A7432` | Latón. Solo isotipo, chip de la tarjeta y acentos de marca |
| `--bp-laton-100` | `#F3ECDD` | Fondo del avatar |

El latón nunca indica un estado. Los estados usan solo los colores semánticos.

### Neutros (acero, fríos)

| Token | Valor | Uso |
|---|---|---|
| `--bp-acero-0` | `#FFFFFF` | Superficies (paneles, tablas) |
| `--bp-acero-25` | `#F5F7FA` | Fondo de la app ("papel") |
| `--bp-acero-50` | `#EEF1F5` | Hover de filas, fondos sutiles, deshabilitado |
| `--bp-acero-100` | `#E2E7EE` | Bordes de paneles y divisores |
| `--bp-acero-200` | `#CDD4DE` | Bordes de controles |
| `--bp-acero-400` | `#8B96A8` | Íconos inactivos. No usar para texto |
| `--bp-acero-500` | `#636E82` | Texto sutil, placeholder |
| `--bp-acero-600` | `#525C6E` | Texto secundario |
| `--bp-acero-700` | `#3A4354` | Texto de navegación |

### Semánticos

| Estado | Texto / ícono | Fondo | Borde | Contraste texto/fondo |
|---|---|---|---|---|
| Bloqueado, error | `--bp-error-700` `#B3261E` | `--bp-error-50` `#FCEDEC` | `--bp-error-200` | 5.75:1 |
| Validado, éxito | `--bp-exito-700` `#0E7A4F` | `--bp-exito-50` `#E8F5EE` | `--bp-exito-200` | 4.78:1 |
| Pendiente, advertencia | `--bp-alerta-700` `#9A5800` | `--bp-alerta-50` `#FDF3E3` | `--bp-alerta-200` | 5.07:1 |
| Información, demo | `--bp-info-700` `#1F5FA8` | `--bp-info-50` `#EAF1FA` | `--bp-info-200` | 5.66:1 |

En componentes usa los alias (`--bp-status-blocked`, `--bp-text-muted`, `--bp-border`...), no los valores de la escala. Así un cambio de tema toca un solo lugar.

### Contrastes verificados (WCAG 2.1)

| Par | Contraste | Nivel |
|---|---|---|
| Texto principal sobre blanco | 17.39:1 | AAA |
| Texto secundario (600) sobre blanco | 6.74:1 | AA |
| Texto sutil (500) sobre papel | 4.79:1 | AA |
| Blanco sobre primario | 15.73:1 | AAA |
| Blanco sobre rojo de diferencia | 6.54:1 | AA |
| Anillo de foco `#2F6FDB` sobre blanco | 4.75:1 | Supera 3:1 para UI |
| Texto `#C4CDDC` sobre tinta 900 | 10.86:1 | AAA |

## 2. Tipografía

| Familia | Rol | Por qué |
|---|---|---|
| IBM Plex Sans 400, 500, 600, 700 | Toda la interfaz | Diseñada para software empresarial, cifras tabulares, soporte completo de español |
| IBM Plex Mono 400, 500 | Solo direcciones, CLABE, horas del historial | En la comparación de destinos cada carácter debe ocupar el mismo ancho |

Licencia OFL-1.1. Archivos en `assets/fonts/` (subconjunto latín, incluye acentos y ñ).

| Token | Tamaño | Uso |
|---|---|---|
| `--bp-text-xs` | 12 px | Ayudas, metadatos, badges |
| `--bp-text-sm` | 14 px | Tablas, botones, controles |
| `--bp-text-md` | 16 px | Cuerpo |
| `--bp-text-lg` | 20 px | Título de panel |
| `--bp-text-xl` | 24 px | Título de página, encabezado de estado |
| `--bp-text-2xl` | 32 px | Importes y métricas |
| `--bp-text-3xl` | 44 px | Títulos de sección de la landing |
| `--bp-text-4xl` | 56 px | Hero de la landing (≥1024 px) |

Reglas: `font-variant-numeric: tabular-nums` en toda la app para alinear importes. Tracking `-0.015em` solo desde 24 px. Sin mayúsculas sostenidas en etiquetas. Líneas de texto de 80 caracteres como máximo.

## 3. Espaciado

Base de 4 px: `--bp-space-1` (4) · 2 (8) · 3 (12) · 4 (16) · 5 (20) · 6 (24) · 8 (32) · 10 (40) · 12 (48) · 16 (64) · 24 (96).

| Contexto | Token |
|---|---|
| Padding interno de panel | `space-5` (20 px), `space-4` en móvil |
| Separación entre bloques de página | `space-6` (24 px) |
| Padding de contenido | `space-8` escritorio, `space-5` tablet, `space-4` móvil |
| Secciones de la landing | `space-24` escritorio, `space-16` móvil |

## 4. Bordes, radios y sombras

Los radios siguen la jerarquía del elemento, no un valor único:

| Token | Valor | Elementos |
|---|---|---|
| `--bp-radius-sm` | 4 px | Grupos de caracteres, chips de código |
| `--bp-radius-md` | 6 px | Botones, inputs |
| `--bp-radius-lg` | 10 px | Paneles, modales, encabezado de estado |
| `--bp-radius-pill` | 999 px | Badges de estado |

Bordes de 1 px por defecto. El encabezado de un pago bloqueado o validado usa 2 px (`--bp-border-width-strong`) para que el estado sea inequívoco.

Sombras solo para capas que flotan: `--bp-shadow-overlay` en modales, tooltips, drawer móvil y la tarjeta demo del hero. Los paneles no llevan sombra; se separan con borde.

## 5. Iconografía

24 íconos originales en `assets/icons/` y en `components/Icon.tsx`. Rejilla de 24 px, trazo 1.75, extremos redondeados, `currentColor`.

`resumen, pagos, proveedores, alertas, auditoria, tangem, ajustes, check, validado, bloqueado, candado, info, pendiente, buscar, menu, cerrar, copiar, chevron, usuario, comparar, salir, telefono, bandera, boveda`

Tamaños: 20 px en navegación y botones, 14 px en badges, 24 px en encabezados de estado. Un ícono decorativo lleva `aria-hidden`; uno que sustituye texto lleva `label`.

## 6. Componentes

| Componente | Clase CSS | React | Variantes y estados |
|---|---|---|---|
| Botón | `.bp-btn` | `Button` | primary, secondary, ghost, danger · sm, md, lg · hover, foco, deshabilitado, cargando |
| Badge de estado | `.bp-badge` | `Badge`, `StatusBadge` | blocked (Bloqueado), validated (Validado), pending (En validación), info, neutral |
| Alerta | `.bp-alert` | `Alert` | error, success, warning, info |
| Banda de demo | `.bp-demo-banner` | `DemoBanner` | Única |
| Panel | `.bp-panel` | `Panel` | Con acción a la derecha, con pie, cuerpo sin padding vertical |
| Franja de métricas | `.bp-metrics` | `MetricStrip` | blocked, pending, validated, neutral · enlazable |
| Tabla | `.bp-table` | Solo CSS | Fila bloqueada con marca roja · `--stack` para móvil · `.bp-table__link` hace clicable toda la fila |
| Detalle clave-valor | `.bp-kv` | `KeyValueList` | Una columna en móvil |
| Importe | `.bp-amount` | `Amount` | Formato `es-MX` |
| Comparación de destinos | `.bp-compare` | `AddressCompare` | blocked, validated · apilada |
| Verificaciones | `.bp-checks` | `VerificationList` | ok, fail, waiting |
| Historial de eventos | `.bp-timeline` | `EventTimeline` | Punto neutro, error, éxito, advertencia, info · vacío |
| Pasos del pago | `.bp-steps` | `PaymentSteps` | done, current, blocked, todo |
| Encabezado de estado | `.bp-status-head` | `PaymentStatusHeader` | blocked, validated |
| Resumen para autorizar | `.bp-auth-summary` | `PaymentSummary` | Coincide, no coincide |
| Estado Tangem | `.bp-device` | `TangemStatus` | connected, demo, disconnected · compacto |
| Campo de texto | `.bp-field`, `.bp-input` | `TextField` | Ayuda, error, deshabilitado, monoespaciado |
| Modal | `.bp-modal` | `Modal` | `<dialog>` nativo |
| Tooltip | `.bp-tip` | `Tooltip` | Hover y foco |
| Estado vacío | `.bp-empty` | `EmptyState` | Ícono, texto, acción |
| Carga | `.bp-spinner`, `.bp-skeleton` | `Spinner`, `Skeleton` | Respeta movimiento reducido |
| Sidebar, topbar | `.bp-sidebar`, `.bp-topbar` | `AppShell`, `Breadcrumbs` | Drawer bajo 1024 px |
| Navegación móvil | `.bp-tabbar` | Incluida en `AppShell` | Máximo 4 destinos, contador |

### Comparación de destinos (pieza distintiva)

Es el elemento que identifica a la marca. Aparece en el pago bloqueado, el validado y el hero de la landing.

- Divide el destino en grupos de 4 caracteres (configurable: usa 3 o 6 para CLABE).
- Muestra el prefijo `0x` atenuado y lo excluye del conteo.
- En bloqueo, cada carácter distinto se invierte (blanco sobre rojo) y su grupo cambia de fondo. El cambio no depende solo del color: también cambia forma y peso.
- En validación, todos los grupos se tiñen de verde y el resumen dice cuántos caracteres coinciden.
- Para lectores de pantalla, ambas direcciones se leen completas y el resumen anuncia el número de diferencias.

### Estados de un botón

| Estado | Apariencia | Comportamiento |
|---|---|---|
| Predeterminado | Según variante | |
| Hover | Primario a `tinta-700`; otros a `acero-50` | 120 ms |
| Foco | Anillo de 3 px `--bp-focus`, separación 2 px | Solo con teclado (`:focus-visible`) |
| Deshabilitado | Fondo `acero-50`, texto `acero-500` | `aria-disabled`; sigue enfocable para leer su tooltip |
| Cargando | Spinner en lugar del ícono | `aria-busy`, ignora clics |

## 7. Reglas de estado (no negociables)

1. Bloqueado siempre es rojo, con ícono de prohibido, borde de 2 px y la palabra "bloqueado". Nunca solo color.
2. Validado significa "destino correcto", no "pago hecho". Debe acompañarse de "Falta autorización humana" o "Sin ejecutar".
3. "Enviado", "Firmado" o "Ejecutado" solo se muestran si el backend lo confirma. El paso 5 (Envío) no se marca como completado en la demo.
4. Toda pantalla con datos de demostración muestra la banda azul de datos ficticios.
5. Cuando un pago está bloqueado, la acción de autorizar se ve deshabilitada y explica por qué.
6. Nunca ofrecer "copiar" sobre un destino que no coincide.
7. Toda acción de autorizar lleva al lado el importe, el destinatario y el destino abreviado.
8. En una columna (<1024 px) los paneles con `data-priority` 1 y 2 suben al inicio: la comparación y las acciones van primero.

## 8. Movimiento

Sin animaciones de entrada ni efectos decorativos. Solo:

- Transiciones de hover de 120 ms.
- Apertura del drawer móvil, 200 ms.
- Spinner y skeleton de carga.

Con `prefers-reduced-motion: reduce` las duraciones pasan a 0, el skeleton se detiene y el spinner gira más lento.

## 9. Breakpoints

| Nombre | Ancho | Cambios |
|---|---|---|
| xl | 1440 px | Diseño de referencia: sidebar fija de 248 px, columna lateral de 360 px |
| lg | 1024 a 1279 px | Columna lateral de 320 px |
| md | 768 a 1023 px | Sidebar como drawer con botón de menú, una columna ordenada por prioridad, métricas 2 × 2 |
| sm | hasta 767 px (referencia 390 px) | Barra de navegación inferior, tablas apiladas, pasos como 5 marcas numeradas, botones de 44 px de alto |

Verificado sin desbordamiento horizontal en 390, 768, 1024 y 1440 px en las cuatro pantallas.
