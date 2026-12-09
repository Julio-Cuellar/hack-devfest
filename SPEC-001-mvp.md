# SPEC-001 · Bóveda PyME

**Estado:** propuesta para aprobación. Paso 1 de RePPIT.

La base disponible contiene React, TypeScript y Vite. La plantilla frontend original incluía una pantalla inicial. El paquete de arranque incorpora el contrato y esta especificación. El backend y PostgreSQL forman parte del trabajo propuesto. Antes de implementar, revisar las instrucciones del repositorio compartido y ajustar este plan si el equipo ya eligió una infraestructura. Este documento propone PostgreSQL y una API HTTP como pide el ejercicio.

## Alcance del MVP

El contador captura una orden de pago. El dueño ve el importe, el proveedor y los destinos registrado y solicitado. El servidor bloquea las discrepancias. Una orden con destino coincidente puede solicitar revisión a Tangem en el entorno autorizado. El equipo puede consultar lo ocurrido tras recargar la app.

La demo usa un proveedor ficticio, un activo y una red de prueba. El equipo debe aprobar cómo identificará al contador y al dueño. En cualquier demo desplegada que alcance el MCP, el servidor debe autenticar y autorizar cada acción de revisión. La revisión se detiene antes de la firma o el envío. El resultado que muestra la app debe corresponder a la operación efectivamente probada.

## Esquema PostgreSQL propuesto

| Tabla | Campos principales | Reglas |
| --- | --- | --- |
| `suppliers` | `id`, `name`, `network`, `asset`, `registered_destination` | El catálogo se carga con datos ficticios en servidor. |
| `payment_orders` | `id`, `supplier_id`, `amount` de tipo `numeric`, `network`, `asset`, `requested_destination`, `registered_destination_snapshot`, `status`, `reason`, `review_attempt_id` opcional, `created_at`, `updated_at` | Importe positivo con precisión del activo. La API toma la red, el activo y la copia del destino registrado del catálogo. Los datos capturados de pago son inmutables. |
| `order_events` | `id`, `order_id`, `type`, `reason`, `created_at`, `integration_reference` opcional | Guarda altas, bloqueos, rechazos y resultados de la integración. El estado y su evento se escriben en la misma transacción. |

Usar UUID, claves foráneas y fechas con zona horaria. El servidor valida el formato y compara destinos conforme a la red elegida. Si se corrige un destino, se captura una orden nueva para conservar el historial original.

## API propuesta

| Método y ruta | Entrada y resultado |
| --- | --- |
| `GET /api/suppliers` | Catálogo ficticio para el formulario. |
| `POST /api/orders` | Recibe `supplierId`, `amount` como decimal en texto y `requestedDestination`. Devuelve `201` con la orden y su estado `pending` o `blocked`. Los datos inválidos devuelven `422`. |
| `GET /api/orders` | Lista órdenes desde la más reciente. |
| `GET /api/orders/{id}` | Devuelve ambos destinos, importe, red, activo, estado, motivo e historial. |
| `POST /api/orders/{id}/reject` | Registra un rechazo con motivo desde `pending`. |
| `POST /api/orders/{id}/review` | Solicita revisión vía MCP desde `pending`. El backend usa exclusivamente los datos persistidos y vuelve a verificar el destino antes de llamar. |

Las acciones sobre órdenes inexistentes devuelven `404`. Un estado incompatible devuelve `409`. La revisión pasa a `review_requested` únicamente cuando Tangem confirma que creó la solicitud. La interfaz usa «Revisión solicitada» para ese estado. Una consulta de solo lectura, si el evento la acepta, muestra su resultado en el historial y conserva `pending`.

La revisión reclama la orden con una actualización atómica de `pending` a `review_in_progress` y guarda un identificador de intento antes de llamar al MCP. Mientras se resuelve, la interfaz muestra «Solicitud en curso». Ante un fallo confirmado, la orden vuelve a `pending`. Ante un resultado incierto, la orden pasa a `review_unconfirmed` y el equipo verifica el intento antes de habilitar otro.

## Tangem y ejecución

La persona de integración confirma con la mesa de ayuda técnica la red, la wallet de prueba, la operación admitida y la evidencia para Kaggle. El adaptador MCP corre del lado del servidor. Si la conexión no está disponible, la app informa «Tangem pendiente de conexión» y conserva el estado de la orden. Una simulación, si se usa para probar la interfaz, debe llevar esa etiqueta.

## Reparto entre tres

| Responsable | Primer acuerdo | Entrega |
| --- | --- | --- |
| Miguel | Recorrido de la demo y una dirección visual | App web con formulario, bandeja, detalle y landing breve. Verifica Safari en su iPhone. |
| Persona 2 | Infraestructura disponible, roles y contrato de la API | PostgreSQL, catálogo ficticio, captura, reglas de bloqueo, historial y control de permisos del servidor. |
| Persona 3 | Operación y entorno que aprueban en la mesa de ayuda | Adaptador Tangem, coordinación de integración, pruebas y entrega en Kaggle. |

Los tres usan las mismas órdenes de ejemplo. API y UI acuerdan campos y estados antes de tocar el código. Miguel y la persona 2 revisan los cambios que afecten permisos, órdenes o integración. La persona 3 usa a Devin como revisor independiente si tiene acceso al repo del hackathon.

## Landing y experiencia

Servir la aplicación y una landing breve desde el mismo proyecto. La landing explica el problema, la regla de bloqueo y ofrece acceso directo a la demo. Diseñar primero la captura, la bandeja y el detalle. En pantallas angostas, apilar los dos destinos con etiquetas persistentes. Los estados incluyen texto, foco visible, contexto y contraste suficiente. Probar Safari en iPhone y el recorrido por teclado.

## Pruebas de aceptación

- Mismo proveedor, red, activo e importe en ambos casos. Solo cambia el destino solicitado.
- Destino alterado. Se muestran los dos destinos, se guarda el motivo del bloqueo y se verifica que la orden nunca llama al MCP.
- Destino coincidente. Se guarda la orden, el dueño puede solicitar revisión y el historial registra el resultado real o el estado pendiente.
- Dos clics en «Solicitar revisión» generan como máximo una solicitud activa para esa orden.
- Tras recargar, el detalle conserva la decisión y los eventos. Otra persona puede reproducir los casos con las instrucciones de entrega.

## Acuerdos pendientes

Aprobar el esquema, las rutas y la matriz de permisos. Confirmar dónde correrán la API y PostgreSQL, y validar con la mesa de ayuda la operación de Tangem. La implementación inicia después de aprobar el plan.
