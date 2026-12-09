# Informe TDD: ola proveedores + asesor de créditos

Rama `feat/proveedores-asesor`. Todas las cifras son de ejecuciones reales sobre la rama integrada.

## Resultado final

| Suite | Resultado |
|---|---|
| Backend (`./mvnw -q -B -o test`) | 126 pruebas, 0 fallos, 0 errores |
| Asesor Node (`node --test` en `advisor/`) | 181 pruebas, 0 fallos |
| Flutter (`flutter analyze` / `flutter test`) | sin incidencias / 219 pruebas en verde |
| E2E Dart contra backend + asesor reales (`tool/e2e_check.dart`) | 30 comprobaciones, TODO OK |

## Reparto

| Agente | Motor | Entrega | Verificación |
|---|---|---|---|
| LU1 | Luna 6 (esfuerzo alto) | Alta, lista, detalle y verificación de proveedores; regla «proveedor verificado» en órdenes; semilla | 94 pruebas verdes |
| LU2 | Luna 6 | Cambio de cuenta (solicitar, aprobar, rechazar) y bloqueo condicional de órdenes pendientes | 94 pruebas verdes tras corregir un helper de prueba |
| LU3 | Luna 6 | Servicio HTTP del asesor (Node) sobre Cuentas Claras | 178 pruebas (181 tras el arreglo posterior) |
| LU4 | Luna 6 | Puerta Spring del asesor (gateway `unavailable`/`local`, controlador, validación) | 108 pruebas verdes |
| CL1 | Claude | Modelos, cliente HTTP y ajustes (URL y tokens seguros) | 129 pruebas |
| CL2 | Claude | Pantallas de proveedores, comparación de destinos, confirmación de revisión | 49 pruebas |
| CL3 | Claude | Chat del asesor, formularios, resumen, filtros y actualización automática | 41 pruebas |

## Ciclo RED → GREEN

- Cada agente escribió primero las pruebas y confirmó que fallaban por la razón correcta (errores de compilación por símbolos inexistentes en Flutter; pruebas de integración en Java).
- Los agentes Luna trabajan en un sandbox sin sockets, así que no pudieron ejecutar PostgreSQL embebido ni servidores HTTP. Las pruebas que necesitan sockets las ejecuté yo fuera del sandbox sobre cada rama antes de integrar.

## Defectos hallados al verificar (y corregidos)

1. **LU2, helper de prueba.** `createPendingChange` tomaba el primer `"id"` de la respuesta, que es el del proveedor, no el de la solicitud. Aprobar y rechazar daban 404 y una prueba hacía una segunda solicitud con una pendiente. Se corrigió leyendo `$.pendingChange.id` y quitando la solicitud sobrante. La implementación era correcta.
2. **Asesor Node, hallado en el e2e.** La puerta Spring envía `messages: null` junto con un formulario, y `validate` lanzaba `TypeError`, lo que tumbaba todo el proceso. Se añadieron 3 pruebas en RED y se corrigió: los campos opcionales `null` equivalen a ausentes y una excepción inesperada devuelve un 500 JSON sin detalle interno.
3. **E2E, expectativa mía.** La segunda solicitud de cambio usaba la cuenta ya registrada, y el servidor valida eso (422) antes que la existencia de una pendiente (409). Se corrigió la prueba.

## Privacidad

- El servicio del asesor solo escribe una línea anónima por consulta (fecha, tipo, semáforo, estado SIPRES). No guarda imágenes, textos, importes ni nombres. Verificado en `advisor.log` y `backend.log`.
- Sin tokens ni claves en el repositorio (búsqueda de los valores reales y de patrones `sk-ant-`).
- La app guarda la URL en `shared_preferences` y los tokens en `flutter_secure_storage`; el chat vive solo en memoria y las fotos no se guardan.

## No cubierto automáticamente

- Cámara y selector de fotos reales (las pruebas usan un selector falso).
- Modo con modelo de IA (`ANTHROPIC_API_KEY`): sin clave en este entorno solo se probó el modo de formularios guiados. Las pruebas de Node cubren el modo con modelo con respuestas sintéticas.
- Cobertura numérica del backend: no se midió.
