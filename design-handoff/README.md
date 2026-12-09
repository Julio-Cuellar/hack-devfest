# Bóveda PyME: design handoff

Entrega del Equipo 2 (Diseño y experiencia de usuario) para el Hackathon DevFest CDMX 2026. Versión 1.1, 9 de diciembre de 2026. La 1.1 incorpora las correcciones de la crítica de usabilidad ([CRITICA-USABILIDAD.md](CRITICA-USABILIDAD.md)).

Contiene la identidad visual, el design system, los mockups de las pantallas prioritarias y componentes React aislados del backend. Nada de esta carpeta modifica la arquitectura, la lógica financiera ni las integraciones.

## Contenido

```
design-handoff/
├── README.md                  Este archivo, con orden de integración y reporte
├── DISENO-UI-UX.md            Propuesta visual, decisiones, jerarquía y pantallas
├── DESIGN-SYSTEM.md           Colores, tipografía, espaciado, componentes y reglas
├── FLUJOS-USUARIO.md          Escenarios A (bloqueado) y B (validado) con sus estados
├── INTEGRACION-FRONTEND.md    Cómo incorporar todo al proyecto React existente
├── CRITICA-USABILIDAD.md      Crítica de diseño y simulación de tiempos de tarea
├── entrega/                   Borrador de Kaggle, sección de README, encargo para Devin y portada
├── tokens.css                 Variables CSS (fuente de verdad)
├── tokens.json                Las mismas variables en JSON
├── assets/
│   ├── logos/                 Isotipo, horizontal, vertical, mono, oscuro, favicon (SVG)
│   ├── icons/                 24 íconos originales (SVG)
│   ├── illustrations/         Ilustración de firma en tarjeta (SVG)
│   └── fonts/                 IBM Plex Sans y Mono (woff2, OFL-1.1)
├── mockups/
│   ├── landing-desktop.png    1440 px
│   ├── dashboard-desktop.png  1440 px
│   ├── pago-bloqueado.png     1440 px, Escenario A
│   ├── pago-validado.png      1440 px, Escenario B
│   └── mobile.png             390 px: dashboard, bloqueado, validado, landing
├── components/
│   ├── boveda-ui.css          Estilos de todos los componentes (.bp-*)
│   ├── landing.css            Estilos de la landing
│   ├── Icon.tsx  Basics.tsx  Payment.tsx  Shell.tsx  types.ts  index.ts
│   └── examples/PaymentBlockedExample.tsx
└── _src/                      Mockups HTML navegables, scripts y simulador de usabilidad
```

## Orden recomendado de integración

1. `tokens.css` y `components/boveda-ui.css` en `main.tsx`. Cambio visual inmediato, riesgo nulo.
2. Favicon y logo en la barra lateral.
3. `StatusBadge` en todos los lugares donde se muestre el estado de un pago.
4. Pantalla de pago bloqueado (Escenario A).
5. Pantalla de pago validado (Escenario B).
6. Dashboard con `AppShell`, `MetricStrip` y la tabla.
7. Landing.
8. Revisión responsive y de teclado.

Detalle paso a paso en [INTEGRACION-FRONTEND.md](INTEGRACION-FRONTEND.md).

## Reporte de entrega

### Resumen de la propuesta

Interfaz sobria en tinta azul y grises fríos, con un único acento de latón. La pieza distintiva es la comparación de destinos carácter por carácter, que hace visible el fraude por cambio de cuenta: el inicio y el final coinciden, el medio no. Los estados son inequívocos (palabra, ícono, color y borde) y "validado" nunca se confunde con "ejecutado".

### Recursos disponibles

- 9 variantes de logotipo en SVG con texto convertido a trazos, más favicon.
- 24 íconos originales; 1 ilustración original.
- Tokens en CSS y JSON; fuentes locales con licencia OFL-1.1.
- 5 mockups PNG y 4 mockups HTML navegables.

### Componentes reutilizables

`Button`, `Badge`, `StatusBadge`, `Alert`, `DemoBanner`, `Panel`, `MetricStrip`, `Amount`, `PaymentSummary`, `Spinner`, `Skeleton`, `EmptyState`, `Tooltip`, `AddressCompare`, `PaymentStatusHeader`, `PaymentSteps`, `VerificationList`, `EventTimeline`, `KeyValueList`, `TangemStatus`, `AppShell` (sidebar, topbar y navegación móvil), `Breadcrumbs`, `Modal`, `TextField`, `Icon`. La tabla se entrega como clases CSS.

### Dependencias

Ninguna nueva. Requiere React 18 o superior y TypeScript 4.9 o superior.

### Verificaciones realizadas

- `tsc --strict` sin errores en todos los componentes.
- El ejemplo React renderizado coincide con el mockup del pago bloqueado.
- Sin desbordamiento horizontal en 390, 768, 1024 y 1440 px en las cuatro pantallas.
- Contrastes AA medidos para todos los pares de texto y fondo (tabla en DESIGN-SYSTEM.md).

### Procedencia de recursos

| Recurso | Origen | Licencia |
|---|---|---|
| Logos, íconos, ilustración | Originales de este equipo | Propiedad del proyecto |
| IBM Plex Sans y Mono | IBM, vía paquetes `@fontsource` 5.x | SIL OFL 1.1 (`assets/fonts/OFL-IBM-Plex.txt`) |
| Datos de los mockups | Inventados | Ficticios: empresas, personas, montos, direcciones y teléfono |

"Tangem" se menciona como integración; no se usa su logotipo.

### Limitaciones

- La propuesta se hizo sin el reporte técnico definitivo. Nombres de estados, verificaciones, formato del destino y acciones disponibles son supuestos razonables, señalados en INTEGRACION-FRONTEND.md, sección 7.
- Los destinos de la demo son direcciones tipo `0x`. Si el producto usa CLABE, `AddressCompare` ya lo soporta con otras props.
- No hay mockups dedicados de Lista de pagos, Proveedores, Alertas, Historial ni Configuración; se arman con los mismos componentes.
- Solo tema claro en la app. El tema inverso se usa en el footer y la sección Tangem de la landing.
- El repo aún no contiene el frontend: la integración en la app y la prueba de las órdenes A y B quedan pendientes hasta que se suba la base.

### Cambios recomendados al equipo principal

- Exponer desde el backend el número de caracteres distintos y el estado de cada verificación, para no calcular nada en el cliente.
- Mostrar en el detalle del pago solo las acciones que tengan endpoint.
- Mantener la banda de datos ficticios durante toda la presentación.

### Pendientes

- Contrastar con el reporte técnico consolidado y ajustar nombres y estados.
- Confirmar el formato de destino (0x o CLABE) y las acciones reales.
- Integrar en el frontend cuando la base esté en `main`, siguiendo INTEGRACION-FRONTEND.md.
