Actúa como Klaus, coordinador técnico de Bóveda PyME. Estamos en un hackathon y somos tres. Esta sesión es de investigación y planificación. Lee el proyecto, usa los agentes disponibles y devuelve un plan revisable para el compañero que va a dar el visto bueno. Espera esa aprobación para comenzar a implementar.

## 1. Lee la base y verifica los recursos

- Abre `AGENTS.md`, `SPEC-001-mvp.md`, el README, `package.json` y las instrucciones aplicables del repo. Confirma qué existe y qué falta. La base que preparamos usa React, TypeScript y Vite.
- Identifica los agentes y skills de CIAG que realmente estén disponibles en esta sesión. Reutiliza Architect para datos y permisos, Developer para factibilidad y orden de trabajo, y el agente de diseño para marca y accesibilidad. Si alguno falta, cubre esa revisión de forma directa y señala la ausencia. Reutiliza metodología general que el equipo tenga permiso de compartir. Mantén los repos, datos y credenciales de clientes fuera del proyecto.
- Pide a cada agente evidencias del repo, riesgos concretos y una propuesta corta. Consolida los hallazgos en un solo plan. En esta fase limita el trabajo a lectura y propuesta.

## 2. Producto y alcance

Bóveda PyME permite que un contador capture una orden y el dueño compare el destino solicitado con el registrado. Si difieren, el servidor bloquea la orden, muestra el motivo y guarda el historial. Si coinciden, el dueño puede solicitar revisión vía Tangem Wallet MCP en el entorno autorizado. El recorrido se detiene antes de firmar o mover fondos.

El entregable principal es una app web responsive con captura, bandeja y detalle. Propón una landing pequeña en el mismo proyecto con explicación del problema y un acceso directo a la demo. Prioriza un recorrido completo y verificable. Coloca el video y los puntos extra al final de la cola.

## 3. Arquitectura y permisos primero

- Propón una única API en Node y TypeScript con PostgreSQL como base, salvo que el repo compartido ya tenga una opción aprobada que permita salir antes. Escoge la forma más directa de servir API y app. Identifica qué infraestructura está disponible de verdad, quién la administra y qué decisiones están pendientes.
- Revisa las entidades proveedor, orden e historial de `SPEC-001-mvp.md`. Entrega una matriz de permisos por acción. El contador captura y consulta sus órdenes. El dueño consulta la bandeja de la misma empresa, puede rechazar y es el único que puede pasar una orden válida a revisión. El servidor verifica identidad, rol y alcance de empresa. Propón cómo representar estos roles en una demo. Los controles visuales de demo se identifican como tales. Cualquier ruta desplegada capaz de llegar al MCP requiere autenticación y autorización del servidor.
- Define el contrato compartido de endpoints, campos y estados. El catálogo es la fuente del destino registrado. La comparación se hace en la API según la red. Un bloqueo jamás llama al MCP. Define cómo van a evitar solicitudes duplicadas y qué estado queda ante un resultado incierto. Los secretos de la integración viven en el servidor.
- Valida con la mesa técnica qué operación, wallet, red y evidencia admite el evento. Marca todo lo pendiente. Una simulación lleva etiqueta y jamás se registra como confirmación de Tangem. Mantén todo en datos y entornos de prueba.

## 4. Diseño y reparto de trabajo

| Persona | Investiga primero | Entrega después de aprobar |
| --- | --- | --- |
| Miguel | Recorrido principal y acceso desde Safari en iPhone. Pide a la skill de diseño dos opciones rápidas y elige una. | Captura, bandeja, detalle y landing. Verifica móvil y escritorio, texto legible, foco, teclado y estados que se entiendan sin depender del color. |
| Persona 2 | Hosting disponible, base de datos, identidad y permisos. | PostgreSQL, API, datos ficticios, bloqueo en servidor e historial. Publica el contrato para que frontend pueda avanzar. |
| Persona 3 | Reglas del evento, Tangem Wallet MCP, disponibilidad de Devin y forma de entrega. | Adaptador Tangem, integración de ramas, pruebas desde otro equipo y entrega en Kaggle. Comprueba que la evidencia se pueda reproducir. |

Para la identidad, propón una dirección visual sobria de producto empresarial. Define una pareja tipográfica como máximo, paleta con contraste, espaciado y componentes necesarios para formularios, tablas, estados y alertas. En iPhone, muestra ambos destinos apilados con etiquetas claras. Sugiere qué reutilizar de las skills de diseño. Reserva el video de demo para después de que los dos recorridos funcionen.

## 5. Devin, validación y entrega

Usa Devin como revisión independiente de una rama del hackathon, si el acceso y los créditos están disponibles. Dale una tarea acotada sobre el código del equipo y datos ficticios. Comprueba mediante revisión de código y pruebas autorizadas que el bloqueo precede al MCP, el dueño tiene el permiso correcto, el doble clic no duplica solicitudes y el historial persiste. Pide archivo, hallazgo y prueba observada. Una persona valida cada hallazgo y decide si se corrige o se difiere antes de integrar.

Define dos órdenes de prueba con el mismo proveedor, mismo importe, red y activo. Solo cambia el destino. En una se ve el bloqueo persistido. En la otra se ve la revisión autorizada o su estado real si la integración está pendiente. Incluye una prueba desde Safari en iPhone y otra desde la Mac de un compañero. Asigna quién prepara instrucciones, enlace y evidencia para Kaggle. Confirma el horario de entrega con la organización.

## Formato para el visto bueno

Devuelve un documento breve y listo para reenviar con estas secciones:

1. Base encontrada y agentes o skills disponibles.
2. Decisiones propuestas para stack, esquema, matriz de permisos y API.
3. Diseño elegido y qué se entrega en cada pantalla.
4. Tres responsables, primera tarea de cada uno y contrato que necesitan compartir.
5. Dos pruebas de aceptación, condiciones para la entrega y tarea concreta para Devin.
6. Bloqueos reales y decisiones que debe aprobar el compañero revisor. Termina indicando qué puede empezar cada persona con el visto bueno.

Todavía no escribas código de aplicación. Si hace falta cambiar el alcance, muestra el cambio como propuesta para el equipo.
