# Integración en el frontend React

Guía para incorporar la propuesta visual al proyecto existente (React + TypeScript + Vite) sin tocar backend, reglas de seguridad ni integraciones financieras. Pensada para que Claude Code la siga paso a paso.

## Dependencias

| Necesario | Versión | Motivo |
|---|---|---|
| react, react-dom | 18 o superior | `useId` en Panel, Modal y TextField |
| TypeScript | 4.9 o superior | Operador `satisfies` en `Icon.tsx` |

**No se agrega ninguna dependencia nueva.** Sin librería de íconos, sin framework CSS, sin router. Las fuentes van como archivos locales. Si el equipo prefiere npm para las fuentes: `@fontsource/ibm-plex-sans` y `@fontsource/ibm-plex-mono` (opcional, elimina los `@font-face` de `tokens.css`).

Verificado: `tsc --strict` sin errores con React 18 y TypeScript 5; el ejemplo `components/examples/PaymentBlockedExample.tsx` renderizado con `react-dom/server` coincide con el mockup.

## Pasos

### 1. Copiar los recursos

Copia esta carpeta dentro del `src` del frontend como `src/design/`, conservando la estructura relativa:

```
src/design/
├── tokens.css
├── assets/fonts/        (las rutas de @font-face dependen de esta posición)
├── assets/logos/
├── assets/icons/        (opcional: los íconos ya están en Icon.tsx)
└── components/          (sin la carpeta examples/ si no se usa)
```

No copies `_src/` ni `mockups/`: son material de referencia.

### 2. Cargar estilos una sola vez

En `src/main.tsx`, antes de cualquier CSS propio del equipo:

```tsx
import "./design/tokens.css";
import "./design/components/boveda-ui.css";
// Solo si la landing vive en este proyecto:
import "./design/components/landing.css";
```

Todo está bajo el prefijo `.bp-` y `--bp-`. No hay estilos globales sobre `body`, `button` o `h1`; la tipografía base se aplica con la clase `.bp-root`, que `AppShell` ya incluye.

### 3. Favicon y título

Copia `assets/logos/favicon.svg` a `public/` y en `index.html`:

```html
<link rel="icon" type="image/svg+xml" href="/favicon.svg" />
<title>Bóveda PyME</title>
```

### 4. Logos

```tsx
import logoUrl from "./design/assets/logos/logo-horizontal.svg";
<AppShell logoSrc={logoUrl} ... />
```

Para fondos oscuros usa `logo-horizontal-oscuro.svg`.

### 5. Envolver las pantallas con AppShell

```tsx
import { Link } from "react-router-dom"; // si el proyecto usa router; si no, omite linkAs
import { AppShell, TangemStatus } from "./design/components";

<AppShell
  demo                                   // muestra la banda de datos ficticios
  logoSrc={logoUrl}
  linkAs={Link}
  currentHref={location.pathname}
  nav={nav}
  settingsNav={settingsNav}
  title="Resumen"
  user={{ name: "Ana Ruiz", role: "administradora", initials: "AR" }}
  sidebarFooter={<TangemStatus connection={tangemState} compact />}
>
  {/* contenido de la página */}
</AppShell>
```

La definición de `nav` está en `components/examples/PaymentBlockedExample.tsx`.

### 6. Sustituir piezas existentes, de mayor a menor impacto

| Orden | Pantalla o pieza actual | Reemplazar con |
|---|---|---|
| 1 | Badges o etiquetas de estado | `StatusBadge status="blocked" \| "pending" \| "validated"` |
| 2 | Vista de detalle de un pago bloqueado | `PaymentStatusHeader`, `AddressCompare`, `VerificationList`, `EventTimeline` |
| 3 | Vista de detalle de un pago validado | Las mismas piezas con `state="validated"` y `TangemStatus` |
| 4 | Dashboard | `MetricStrip`, tabla `.bp-table`, `Panel`, `Alert` |
| 5 | Botones y formularios | `Button`, `TextField` |
| 6 | Landing | Copiar el marcado de `_src/landing.html` a JSX |

Cambia solo la capa de presentación. Las llamadas a la API, los handlers y las reglas de validación se quedan donde están.

### 7. Adaptar datos del backend a props

Los componentes reciben datos ya decididos por el backend. Ninguno valida, autoriza ni firma. Escribe un adaptador en el contenedor de cada pantalla:

```tsx
// Ejemplo. Ajusta nombres de campos al reporte técnico definitivo.
const status: PaymentStatus =
  api.status === "BLOCKED" ? "blocked" : api.status === "VALIDATED" ? "validated" : "pending";

const checks: Check[] = api.validations.map((v) => ({
  id: v.code,
  title: v.label,
  detail: v.detail,
  result: v.passed === true ? "ok" : v.passed === false ? "fail" : "waiting",
}));

<AddressCompare
  state={status === "blocked" ? "blocked" : "validated"}
  registered={api.supplier.registeredDestination}
  requested={api.requestedDestination}
/>
```

| Prop visual | Dato que se espera del backend | Pendiente de confirmar |
|---|---|---|
| `PaymentStatus` | Estado del pago | Nombres exactos de los estados |
| `registered`, `requested` | Destino registrado y solicitado | Formato: dirección 0x, CLABE o ambos |
| `Check[]` | Resultado de cada verificación | Qué verificaciones existen realmente |
| `TimelineEvent[]` | Eventos de auditoría | Campos de hora, actor y tipo |
| `TangemConnection` | Estado de la integración | Si el MCP expone "conectado" o solo "disponible" |
| Acciones permitidas | Endpoints disponibles | Si existen rechazar, marcar fraude, solicitar revisión y solicitar autorización |
| Permiso de quien mira | Rol del usuario | Si un administrador autoriza directo o solo solicita |

### 8. Ajustes según el tipo de destino

- Direcciones EVM (`0x` + 40 hex): valores por defecto (`prefix="0x"`, `groupSize={4}`, `caseInsensitive`).
- CLABE (18 dígitos): `prefix=""`, `groupSize={3}` o `{6}`, `caseInsensitive={false}`.
- Otra moneda: `<Amount value={n} currency="USD" />`.

## Qué no hacer

- No ocultar la banda de datos ficticios mientras se usen datos de demostración.
- No mostrar "Firmado", "Enviado" ni marcar el paso 5 como completado sin confirmación real del backend.
- No mostrar acciones sin endpoint: quita el botón en lugar de dejarlo sin función.
- No usar el latón ni el azul de marca para estados.
- No cambiar la lógica de `AddressCompare` para decidir bloqueos: el conteo de diferencias es solo visual.

## Verificación después de integrar

1. `npm run build` sin errores de tipos.
2. Abrir el pago bloqueado y el validado a 1440, 1024, 768 y 390 px: sin scroll horizontal.
3. Recorrer cada pantalla solo con Tab: el foco se ve en todo y el orden sigue la lectura.
4. Con el sistema en "reducir movimiento", el skeleton no se anima.
5. Comparar contra `mockups/*.png`.

## Archivos de referencia

| Archivo | Uso |
|---|---|
| `_src/*.html` | Mockups navegables. Abrir en el navegador para inspeccionar medidas y clases |
| `_src/scripts/` | Regeneran logos, íconos, `tokens.json` y capturas |
| `components/examples/PaymentBlockedExample.tsx` | Escenario A armado con componentes y datos ficticios |
