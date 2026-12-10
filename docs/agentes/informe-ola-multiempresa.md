# Informe de la ola «multiempresa, equipo y JWT»

Rama `feat/multiempresa` (sobre `feat/login-registro`, PR #8). Contrato: `docs/integracion/contrato-multiempresa.md`.

## Resultado verificado por el orquestador

| Frente | Agente | Resultado |
|---|---|---|
| Datos y aislamiento | Luna 1 | 176 pruebas, 0 fallos en su rama tras mis correcciones |
| Auth, JWT y equipo | Luna 2 | 175 pruebas, 0 fallos tras mis correcciones |
| App Flutter | Claude 1 | `dart analyze` limpio y 444 pruebas en verde (eran 337) |
| Backend integrado | (unión de ambas ramas) | **184 pruebas, 0 fallos** |
| e2e completo (servidor real + cliente real) | orquestador | **TODO OK** |
| Viabilidad Tangem MCP | Claude 2 | rama aparte `spike/tangem-mcp`, 196 pruebas, no se integra |

## Lo que corregí al revisar (los agentes no pudieron ejecutar integraciones)

- **Luna 2:** el filtro del JWT usaba `getResultStream()` sin cerrarlo (error «ResultSet cerrado» y posible fuga de conexiones). Dos pruebas contradecían el contrato y una aserción comparaba un arreglo JSON con `List.of`.
- **Luna 1:** quitó `hasRole('ACCOUNTANT')` de crear orden, crear proveedor y pedir cambio de destino, y cambió tres pruebas para aceptar al dueño. Contradice SPEC-001 y venía de una frase ambigua de mi contrato («el dueño siempre pasa»). Se restauraron las reglas y se aclaró el contrato. Las pruebas que autenticaban con `user().roles()` de Spring no llevaban contexto de organización (daban 401): ahora usan el mismo contexto que el filtro real.
- e2e: se reemplazó la sección de login, que registraba contadores libres, por el flujo con invitación.

## Decisiones que el equipo debe confirmar (AGENTS.md)

1. **Esquema:** tablas `organizations` y `team_invitations`, y columnas `organization_id`, `permissions` y `disabled_at`.
2. **Seguridad:** el registro libre de contador desaparece (solo por invitación); el registro libre crea dueños y organización, como se decidió antes.
3. **El dueño no puede crear órdenes ni proveedores** (se conserva SPEC-001). Un dueño que trabaje solo debe invitar a un contador. Si se quiere lo contrario, es un cambio de comportamiento.
4. Alcance del permiso: por función (implementado) o también por proveedor.

## Limitaciones abiertas

- Probado con servidor real y cliente Dart; **no** en un teléfono ni emulador (pantalla Equipo, registro por código).
- Los permisos se refrescan al iniciar o restaurar sesión; si el dueño los cambia, el contador los ve al reabrir la app (el servidor ya responde 403 al instante).
- Un solo dueño por organización; sin transferencia de propiedad.
- Compatibilidad: el filtro sigue aceptando tokens opacos `bvs_` hasta que venzan.
- `AUTH_JWT_SECRET` es obligatorio (mínimo 32 bytes); sin él el servidor no arranca.
