# Crítica de diseño y simulación de usabilidad

Revisión de la versión 1.0 del handoff, hecha el 9 de diciembre de 2026. Las correcciones críticas ya están aplicadas en la versión 1.1 (mockups, CSS y componentes React).

## Impresión general

La identidad cumple el brief: se ve financiera, sobria y propia, y la comparación de destinos explica el fraude en un vistazo. El mayor problema de la 1.0 era de flujo, no de estética: desde el dashboard no se podía abrir un pago, y en el pago validado había que desplazarse para verificar antes de autorizar.

## Cómo se midió

Simulación con el modelo **KLM** (Keystroke-Level Model) y la **ley de Fitts**, ejecutada con Playwright sobre los mockups HTML reales. El script lee la posición y el tamaño de cada botón y cuenta las palabras que la persona debe leer.

| Parámetro | Valor | Fuente o criterio |
|---|---|---|
| Clic o toque | 0.20 s | KLM (Card, Moran y Newell, 1980) |
| Decisión mental | 1.35 s | KLM |
| Apuntar | 0.20 + 0.12 × log2(D/W + 1) s | Fitts, formulación Shannon; W es el lado menor del objetivo |
| Toque en móvil | +0.10 s | Levantar y bajar el dedo |
| Desplazamiento | 0.45 s escritorio, 0.60 s móvil, por 3/4 de pantalla, +0.40 s para reubicarse | Supuesto |
| Respuesta del sistema | 0.80 s al cambiar de pantalla o abrir un modal | Supuesto |
| Modal de confirmación | Lee 18 palabras, decide, confirma | Supuesto: el modal aún no tiene mockup |

| Persona | Lectura | Decisiones |
|---|---|---|
| Experta | 350 palabras/min | × 0.7 |
| Promedio | 230 palabras/min | × 1.0 |
| Novata | 160 palabras/min | × 1.5 |

Dispositivos: escritorio 1440 × 900 y móvil 390 × 844 con barra inferior de 64 px.

**Limitación:** es una estimación de una persona sin errores que ya sabe qué buscar. No mide confusión, dudas ni errores. Sirve para comparar versiones y encontrar fricción, y debe validarse con 3 a 5 personas reales antes de cualquier decisión de producto.

## Resultados (persona promedio)

| Tarea | Dispositivo | v1.0 | v1.1 | Experta v1.1 | Novata v1.1 | Clics | Desplazamientos v1.0 → v1.1 |
|---|---|---|---|---|---|---|---|
| T1 Saber cuántos pagos están bloqueados | Escritorio | 4.8 s | 4.8 s | 3.5 s | 6.7 s | 0 | 0 → 0 |
| T2 Abrir el pago bloqueado desde el dashboard | Escritorio | **Falla** | 8.6 s | 6.4 s | 11.8 s | 1 | 0 → 0 |
| T3 Entender por qué se bloqueó | Escritorio | 17.3 s | 12.6 s | 8.7 s | 18.0 s | 0 | 0 → 0 |
| T4 Rechazar el pago bloqueado | Escritorio | 20.1 s | 19.3 s | 14.0 s | 26.6 s | 2 | 0 → 0 |
| T5 Revisar el validado y solicitar autorización | Escritorio | 34.4 s | 20.9 s | 15.0 s | 28.9 s | 2 | 2 → 0 |
| T1 | Móvil | 4.8 s | 4.8 s | 3.5 s | 6.7 s | 0 | 0 → 0 |
| T2 | Móvil | **Falla** | 7.6 s | 5.7 s | 10.3 s | 1 | 0 → 0 |
| T3 | Móvil | 18.9 s | 13.6 s | 9.7 s | 19.0 s | 0 | 2 → 1 |
| T4 | Móvil | 21.8 s | 20.5 s | 15.2 s | 27.8 s | 2 | 3 → 2 |
| T5 | Móvil | 36.7 s | 20.7 s | 14.9 s | 28.7 s | 2 | 5 → 0 |

**Recorrido completo del Escenario A** (abrir, entender y rechazar), v1.1:

| Persona | Escritorio | Móvil |
|---|---|---|
| Experta | 29.1 s | 30.6 s |
| Promedio | 40.5 s | 41.7 s |
| Novata | 56.4 s | 57.1 s |

En la v1.0 ese recorrido no se podía completar desde el dashboard.

Lectura de los números:
- La lectura domina el tiempo: en T3 y T5 es más del 60 %. Recortar texto ahorró más que mover botones.
- T5 bajó 39 % en escritorio y 44 % en móvil al poner el resumen junto al botón.
- T4 casi no cambia en tiempo; su mejora es de seguridad: la acción principal ahora es la salida segura.

## Hallazgos de usabilidad

| # | Hallazgo | Severidad | Estado en v1.1 |
|---|---|---|---|
| 1 | Las filas del dashboard no eran enlaces. No había ruta visible al detalle de un pago | 🔴 Crítica | Corregido: toda la fila es clicable, con chevron; el botón principal lleva a los bloqueados |
| 2 | Botón "Copiar destino solicitado" en el pago bloqueado. Copiar la dirección del atacante facilita pegarla en otro sistema | 🔴 Crítica (seguridad) | Corregido: eliminado; en su lugar, badge "19 diferencias" |
| 3 | La acción principal del bloqueo era "Confirmar con el proveedor", un botón sin efecto posible en el sistema | 🔴 Crítica | Corregido: ahora es una indicación; "Rechazar pago" es la acción principal |
| 4 | En el validado, importe y destino estaban lejos del botón de autorizar; había que bajar y volver a subir | 🟡 Moderada | Corregido: resumen de importe, destinatario y destino abreviado junto al botón |
| 5 | "Pendiente" mezclaba dos esperas: la validación automática y la autorización humana. El saludo decía "3 esperando tu revisión" cuando lo que esperaba a Ana eran 14 autorizaciones | 🟡 Moderada | Corregido: "En validación" y "Por autorizar"; saludo con las cifras correctas |
| 6 | En móvil las acciones quedaban al final, a 3 o 5 pantallas | 🟡 Moderada | Corregido: orden por prioridad; acciones y comparación suben al inicio |
| 7 | En móvil los 5 pasos verticales ocupaban unos 190 px antes del contenido | 🟡 Moderada | Corregido: 5 marcas numeradas en una línea; los nombres siguen disponibles para lectores de pantalla |
| 8 | Texto del encabezado y del resumen repetían la misma idea (53 palabras en T3) | 🟢 Menor | Corregido: 35 palabras |
| 9 | Un administrador ve "Solicitar autorización" aunque quizá pueda autorizar directo | 🟡 Moderada | Pendiente: depende del modelo de permisos del backend |
| 10 | Rechazar no pide motivo; la auditoría pierde contexto | 🟡 Moderada | Pendiente: agregar un campo de motivo en el modal de rechazo (suma unos 5 s) |
| 11 | "Marcar como intento de fraude" no aclara si también rechaza el pago | 🟡 Moderada | Pendiente: que la acción rechace y marque en un paso, y decirlo en el botón |
| 12 | No hay mockup de la pantalla posterior a la autorización (firma en Tangem) | 🟡 Moderada | Pendiente: diseñar cuando el reporte técnico confirme el flujo real |
| 13 | En móvil cada dirección ocupa dos líneas | 🟢 Menor | Recomendado: colapsar los grupos iguales del centro ("…") y mostrar solo inicio, diferencias y final |
| 14 | La banda de datos ficticios ocupa dos líneas en móvil | 🟢 Menor | Recomendado: texto corto en móvil, "Datos ficticios de demostración" |
| 15 | El punto ámbar permanente de Tangem en la barra lateral puede leerse como alerta continua | 🟢 Menor | Recomendado: punto gris para "modo demostración" y ámbar solo para fallas |

## Jerarquía visual

- **Lo primero que se ve** en el pago bloqueado es el encabezado rojo con borde de 2 px. Es correcto: el estado es lo más importante.
- **Recorrido de lectura**: estado, avance, diferencia, detalle, acciones. En escritorio las acciones quedan a la derecha a la altura de la diferencia, así que el ojo las encuentra sin bajar.
- **Énfasis**: los caracteres distintos invertidos en rojo son el punto más contrastado de la pantalla, como se buscaba.
- **Dashboard**: la métrica de bloqueados en rojo y primera atrae la vista correctamente. Las otras tres compiten poco porque usan tinta.

## Consistencia

| Elemento | Observación | Estado |
|---|---|---|
| Vocabulario de estados | "Pendiente" tenía dos significados | Corregido |
| Botón primario | Uno por panel en todas las pantallas | Correcto |
| Radios | Jerarquía 4, 6, 10 px y píldora respetada | Correcto |
| Nombres de acciones | "Rechazar pago" igual en botón, modal e historial | Correcto |

## Accesibilidad

- **Contraste**: todos los pares de texto cumplen AA (tabla en DESIGN-SYSTEM.md).
- **Objetivos táctiles**: botones de 44 px de alto en móvil; las filas de tabla miden más de 60 px.
- **Teclado**: recorrido con Tab verificado en el pago bloqueado; foco visible de 3 px en los 14 elementos; el tooltip del botón deshabilitado aparece con el foco.
- **Lectores de pantalla**: estado anunciado con `role="alert"` o `role="status"`; las direcciones se leen completas; los pasos compactos en móvil conservan su nombre.

## Lo que funciona bien

- La comparación por grupos de 4 hace evidente el fraude por suplantación de dirección sin explicación técnica.
- "Validado" nunca aparece sin "Falta autorización" o "Sin ejecutar".
- El botón de autorizar deshabilitado con su motivo deja claro que el bloqueo es deliberado.
- La banda de datos ficticios evita confundir la demo con operaciones reales.

## Prioridades siguientes

1. **Modal de rechazo con motivo** (hallazgo 10). La auditoría es parte del valor del producto.
2. **Permisos por rol** (hallazgo 9). Define si el botón dice "Autorizar" o "Solicitar autorización".
3. **Prueba con 3 a 5 personas** usando el guion de FLUJOS-USUARIO.md y comparar contra estos tiempos.

## Reproducir la simulación

```bash
pip install playwright && playwright install chromium
cd _src/usabilidad
python3 simular.py ../ despues.json despues tasks_after.json
# Opcional: CHROME_PATH=/ruta/a/chrome para usar un Chrome instalado
```

Archivos: `simular.py` (modelo), `tasks_before.json` y `tasks_after.json` (tareas), `antes.json` y `despues.json` (resultados con el desglose paso a paso). La línea base v1.0 se midió sobre una copia de los mockups anteriores; `tasks_before.json` usa selectores de esa versión.
