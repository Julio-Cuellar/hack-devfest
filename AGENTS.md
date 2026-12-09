# AGENTS.md · Bóveda PyME

## Antes de implementar

- Lee [SPEC-001-mvp.md](SPEC-001-mvp.md) y las instrucciones aplicables en `.agents/skills/`, si existe esa carpeta.
- Mientras el plan figure como propuesta, trabaja en documentación y acuerdos. Empieza los cambios de aplicación cuando el equipo apruebe el plan.
- Eleva al equipo los cambios de alcance, arquitectura, esquema de datos, seguridad o comportamiento de Tangem antes de implementarlos.

## Reglas del MVP

- La demo usa proveedores, direcciones y fondos de prueba. La revisión se detiene antes de firmar o enviar fondos.
- El servidor obtiene el destino registrado del catálogo y lo conserva con la orden. Compara el destino solicitado según las reglas de la red elegida.
- Una discrepancia bloquea la orden en el servidor y guarda el motivo. Una orden bloqueada jamás invoca el MCP, incluso si se llama directamente a la API.
- La API usa el importe, activo, red y destino guardados al solicitar revisión. El cliente muestra ambos destinos y el motivo del bloqueo.
- «Revisión solicitada» requiere confirmación de Tangem. Muestra errores y resultados inciertos con su estado real. Identifica explícitamente cualquier simulación.
- Mantén credenciales y tokens del lado del servidor, fuera del código, los registros y la evidencia de la demo.

## Trabajo en paralelo

- Usa una rama por tarea y los mismos datos ficticios para captura, revisión, API e integración.
- Coordina con los responsables de cada módulo antes de editar archivos compartidos o modificar el contrato de la API.
- Cada PR describe el cambio, cómo se verificó y qué limitaciones siguen abiertas. Una persona del equipo revisa antes de integrar.
- Si un error revela una regla reutilizable, deja un ejemplo y una comprobación en la documentación del módulo o en una skill del repo cuando corresponda.

## Comprobaciones para la entrega

- Destino alterado. La orden queda bloqueada, explica la discrepancia y conserva el historial después de recargar.
- Destino coincidente. La revisión usa la red y wallet autorizadas, y la app registra el resultado obtenido.
- Doble clic. Una orden genera como máximo una solicitud activa.
- Ejecuta las verificaciones del repo que apliquen al cambio. Para la base frontend usa `npm run build`.
- Entrega instrucciones reproducibles para los dos recorridos y evidencia del MCP según el formato de Kaggle.
