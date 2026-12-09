# Flujos de usuario de la demostración

Dos escenarios con datos ficticios. Personajes: **Luis Garza** (compras, captura pagos) y **Ana Ruiz** (administradora, revisa y autoriza). Empresa demo: Comercializadora Tamesí (ficticia).

## Secuencia común de un pago

| Paso | Nombre en pantalla | Quién | Puede bloquearse |
|---|---|---|---|
| 1 | Solicitud recibida | Luis captura importe, proveedor y destino | No |
| 2 | Validación de destino | Bóveda PyME, automático | Sí |
| 3 | Autorización humana | Ana | Sí, si la rechaza |
| 4 | Firma en Tangem | Ana con la tarjeta | Solo si el backend lo soporta |
| 5 | Envío | Red o banco | Nunca se marca completado en la demo |

Componente: `PaymentSteps` con la constante `PAYMENT_STEPS`.

## Escenario A: pago sospechoso

**Situación.** Papelera del Golfo (ficticio) "avisa" por correo que cambió su cuenta. Luis captura un pago de $48,500.00 MXN al destino nuevo. El destino empieza y termina igual que el registrado, pero 19 de 40 caracteres son distintos.

### Recorrido

1. **Dashboard.** Ana ve "2" en rojo en la métrica Bloqueados, un contador en Pagos y la fila de Papelera del Golfo con marca roja. En Alertas aparece "Cambio de cuenta no verificado".
2. Ana abre **PAG-0142** con un clic en la fila o con el botón "Revisar pagos bloqueados".
3. **Encabezado rojo** "Pago bloqueado" con la razón en una frase.
4. **Comparación de destinos**: los grupos con diferencias se ven en rojo; el resumen dice "19 de 40 caracteres no coinciden".
5. **Motivo del bloqueo**: 1 verificación correcta y 2 fallidas.
6. **Qué hacer ahora** (acciones permitidas): una indicación para confirmar por el teléfono registrado, **Rechazar pago** como acción principal y **Marcar como intento de fraude**. "Autorizar pago" está deshabilitado y explica por qué. En móvil este panel aparece justo después de la comparación.
7. Ana elige una acción y el **registro de la incidencia** suma el evento.

### Elementos obligatorios del brief y dónde están

| Elemento | Componente en pantalla |
|---|---|
| Proveedor | Detalle de la solicitud |
| Importe | Detalle de la solicitud (`Amount`) |
| Destino registrado | Comparación, fila superior |
| Destino solicitado | Comparación, fila inferior |
| Diferencia detectada | Caracteres invertidos y resumen con conteo |
| Motivo del bloqueo | Encabezado de estado y lista de verificaciones |
| Estado de seguridad | Panel: pago bloqueado, firma no disponible, fondos sin mover |
| Registro de la incidencia | Historial con número INC-0031 |
| Acciones permitidas | Panel "Qué hacer ahora" |

### Estados de la pantalla

| Estado | Qué se ve |
|---|---|
| Cargando | Skeletons en el detalle y la comparación; el encabezado aún no muestra resultado |
| Bloqueado | Diseño descrito arriba |
| Acción en curso | El botón usado muestra spinner y `aria-busy`; los demás siguen disponibles |
| Acción confirmada | Alerta de éxito en línea, p. ej. "Pago rechazado. Se registró en la incidencia INC-0031." |
| Error de red | Alerta de error: "No se pudo registrar la acción. Revisa tu conexión e inténtalo de nuevo." El estado del pago no cambia |
| Rechazar o marcar fraude | Modal de confirmación: título con la acción, consecuencia en una frase, botones "Cancelar" y la acción |

## Escenario B: pago validado

**Situación.** Luis captura un pago de $22,150.00 MXN a Empaques Tamaulipas (ficticio). El destino coincide con el registrado.

### Recorrido

1. **Dashboard.** La fila aparece con badge verde "Validado" y el motivo "Falta autorización humana".
2. Ana abre **PAG-0140**.
3. **Encabezado verde** "Destino validado. Falta autorización humana." con el badge "Sin ejecutar".
4. **Barra de avance** en el paso 3.
5. **Comparación** en verde: "Los 40 caracteres coinciden".
6. **Resultado de las verificaciones**: 3 de 3 correctas.
7. **Integración Tangem**: conexión simulada, firma "No solicitada", fondos "Sin mover".
8. Ana revisa el resumen junto al botón (importe, destinatario, destino abreviado) y pulsa **Solicitar autorización** o **Solicitar revisión**. En móvil ese panel aparece primero.

### Elementos obligatorios del brief y dónde están

| Elemento | Componente |
|---|---|
| Información del proveedor | Información del pago |
| Importe | Información del pago |
| Destino validado | Comparación en verde |
| Resultado de las verificaciones | Lista de verificaciones |
| Estado de integración con Tangem | `TangemStatus` |
| Solicitar revisión o autorización humana | Panel "Siguiente paso" |

### Estados de la pantalla

| Estado | Qué se ve |
|---|---|
| Validado, sin autorizar | Diseño descrito arriba |
| Autorización solicitada | Badge "Esperando autorización"; el historial suma "Autorización solicitada"; el botón primario pasa a deshabilitado con texto "Autorización solicitada" |
| Autorizado, sin firmar | Paso 4 como actual; Tangem: "Esperando tarjeta". Solo si el backend lo soporta |
| Tangem desconectado | `TangemStatus connection="disconnected"`: "No detectada" y la indicación para conectarla |

### Lo que nunca debe pasar

- Mostrar "Pagado", "Enviado" o "Firmado" sin confirmación real del backend.
- Marcar el paso 5 como completado en la demo.
- Habilitar un botón que firme o envíe fondos reales.

## Guion sugerido para la presentación (2 minutos)

1. Landing: leer el titular y señalar la demo del hero (15 s).
2. Dashboard: "hay dos pagos bloqueados" (15 s).
3. Pago bloqueado: señalar los caracteres en rojo y explicar que el inicio y el final coinciden a propósito (45 s).
4. Pago validado: "validar no es pagar; falta una persona y su tarjeta" (30 s).
5. Cerrar con la sección Tangem de la landing (15 s).
