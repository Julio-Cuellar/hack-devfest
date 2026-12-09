# Propuesta visual y de experiencia de Bóveda PyME

## 1. Idea central

Bóveda PyME evita que una empresa pague a un destino falso. La interfaz entera gira alrededor de una pregunta: ¿el destino de este pago es el mismo que verificamos para este proveedor?

Por eso la pieza visual más fuerte del producto no es un gráfico ni un número grande. Es la **comparación de destinos carácter por carácter**: dos filas, la dirección registrada arriba y la solicitada abajo, con cada carácter distinto invertido en rojo. Esa pieza aparece en el hero de la landing, en el pago bloqueado y en el validado. Todo lo demás se mantiene sobrio para que ella destaque.

## 2. Personalidad

| Queremos transmitir | Cómo se traduce |
|---|---|
| Protección | Isotipo de puerta de bóveda: marco, disco y tres pernos de cierre |
| Control empresarial | Paleta de tinta azul profunda y grises fríos, sin degradados |
| Confianza | Estados explícitos con palabra, ícono y color; nunca solo color |
| Claridad | Una decisión por pantalla, lenguaje llano, cifras tabulares |
| Seriedad financiera | Latón como único acento cálido, usado con moderación |

Lo que evitamos a propósito: neones y negros de criptomonedas especulativas, tarjetas idénticas con sombra en todo, degradados decorativos, animaciones de entrada, etiquetas en mayúsculas.

## 3. Referencias

Tomamos de Stripe, Mercury, Linear y Vercel criterios, no formas:

- **Stripe**: tablas densas pero legibles, importes alineados a la derecha.
- **Mercury**: tono bancario sereno, paleta fría, mucho aire.
- **Linear**: navegación lateral compacta y foco de teclado visible.
- **Vercel**: estados de despliegue como pasos inequívocos, que inspiraron la barra de avance del pago.

La identidad (isotipo, latón, comparación de destinos, tipografía Plex) es propia.

## 4. Identidad

- **Isotipo**: cuadrado redondeado en tinta con el disco de una bóveda, tres pernos y un núcleo de latón. Funciona desde 16 px; el favicon simplifica a un solo perno.
- **Logotipo horizontal**: isotipo y "Bóveda" en Plex Sans Bold con "PyME" en Medium gris. El texto está convertido a trazos, así que no depende de fuentes instaladas.
- **Variantes**: clara, oscura, monocromática negra y blanca, vertical y favicon. Todas en `assets/logos/`.
- **Área de respeto**: la mitad del alto del isotipo alrededor del logo. Tamaño mínimo del horizontal: 120 px de ancho.

## 5. Arquitectura de pantallas

```
Landing (pública)
└── Entrar a la plataforma
    └── App
        ├── Resumen (dashboard)
        ├── Pagos
        │   ├── Lista de pagos
        │   └── Detalle de pago ── Bloqueado (Escenario A)
        │                       └─ Validado  (Escenario B)
        ├── Proveedores
        ├── Alertas de seguridad
        ├── Historial de auditoría
        └── Configuración: Integración Tangem, Ajustes
```

Las pantallas de Lista de pagos, Proveedores, Alertas, Historial e Integración Tangem no tienen mockup propio. Se construyen con los mismos componentes (tabla, panel, historial, estado Tangem) y siguen la estructura del dashboard.

## 6. Jerarquía por pantalla

### Dashboard (`mockups/dashboard-desktop.png`)

1. Saludo con la situación en una frase: "Hay 2 pagos bloqueados y 14 por autorizar".
2. Acción principal: Revisar pagos bloqueados.
3. Franja de cuatro métricas en una sola pieza, separadas por divisores. Bloqueados va primero y en rojo.
4. Tabla de pagos que requieren atención, con los bloqueados arriba y una marca roja a la izquierda.
5. Columna lateral: estado de Tangem y alertas de seguridad abiertas.
6. Historial de auditoría reciente.

Decisión: se muestran solo los pagos que necesitan acción. El listado completo vive en Pagos. Cada fila abre el detalle con un clic (enlace extendido a toda la fila y chevron).

Vocabulario de estados: **Bloqueado**, **En validación** (la comparación automática aún corre), **Validado** con "Falta autorización". Se eliminó "Pendiente" porque mezclaba dos esperas distintas.

### Pago bloqueado (`mockups/pago-bloqueado.png`)

1. Encabezado rojo con borde de 2 px, ícono de prohibido y título "Pago bloqueado". Se anuncia con `role="alert"`.
2. Barra de avance: el paso 2 (Validación de destino) en rojo; los siguientes, apagados.
3. Comparación de destinos con los 19 caracteres distintos marcados.
4. Detalle de la solicitud, motivo del bloqueo como lista de verificaciones.
5. Columna lateral: "Qué hacer ahora", estado de seguridad y registro de la incidencia.

Decisiones:
- **Rechazar pago** es la acción principal; es la salida segura.
- La llamada al proveedor es una indicación, no un botón: el sistema no puede hacerla y un botón sin efecto confunde.
- No hay botón para copiar el destino solicitado: copiar la dirección del atacante facilita pegarla en otro lugar.
- "Autorizar pago" se muestra deshabilitado en lugar de ocultarse, con un tooltip que explica por qué.

### Pago validado (`mockups/pago-validado.png`)

1. Encabezado verde: "Destino validado. Falta autorización humana." y el badge "Sin ejecutar".
2. Barra de avance con el paso 3 (Autorización humana) como actual.
3. Comparación de destinos en verde, resultado de las verificaciones, información del pago.
4. Columna lateral: resumen de importe, destinatario y destino abreviado junto a Solicitar autorización (primario), Solicitar revisión, Rechazar; estado de Tangem con la firma "No solicitada". Quien autoriza verifica sin desplazarse.

Decisión: la palabra "validado" nunca aparece sola. Siempre la acompaña lo que falta para que el dinero salga.

### Landing (`mockups/landing-desktop.png`)

Sigue las nueve secciones del brief: header, hero con demo en vivo, problema, demostración de los dos estados, características, Tangem, flujo de cuatro pasos, llamada a la acción y footer.

Mensaje propuesto para el hero: **"Verifica el destino de cada pago antes de que salga."** Sustituye a "Protege cada pago de tu empresa" porque dice qué hace el producto, no solo qué promete. Si el equipo prefiere el original, cabe en el mismo espacio sin cambios de diseño.

La landing no menciona clientes, certificaciones, alianzas ni cifras de mercado. La sección Tangem aclara que la integración funciona en modo de prueba.

### Móvil (`mockups/mobile.png`)

Dashboard, pago bloqueado, pago validado y landing a 390 px. La navegación pasa a una barra inferior de cuatro destinos con contador de bloqueados. Las tablas se apilan y la comparación de destinos se mantiene legible en dos líneas.

## 7. Contenido y tono

- Verbos de acción en botones: "Solicitar autorización", "Rechazar pago", "Marcar como intento de fraude".
- Una acción conserva su nombre en todo el flujo: si el botón dice "Solicitar autorización", el evento del historial dice "Autorización solicitada".
- Errores con causa y salida: "No disponible: el destino no coincide con el registrado."
- Datos de demostración marcados: banda azul en cada pantalla, "(ficticio)" junto a los proveedores, empresa demo en la barra superior.

## 8. Accesibilidad

- Contrastes AA verificados (ver DESIGN-SYSTEM.md).
- Foco visible de 3 px en todo elemento interactivo; enlace "Saltar al contenido".
- Estados con texto, ícono y color.
- Objetivos táctiles de 44 px en móvil.
- Encabezado de bloqueo con `role="alert"`, validado con `role="status"`.
- Modal con `<dialog>` nativo: foco atrapado y cierre con Esc.
- `prefers-reduced-motion` respetado.
