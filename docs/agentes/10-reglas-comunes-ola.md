# Reglas comunes de la ola «proveedores + cambio de cuenta + asesor»

Orquestador: Claude (sesión principal). Rama base: `feat/proveedores-asesor`. Contrato: `docs/integracion/contrato-proveedores-asesor.md` (léelo primero; es la fuente de verdad).
Equipo: 3 agentes Claude (Flutter: CL1, CL2, CL3) y 4 agentes Luna (ChatGPT GPT-6 Luna, esfuerzo alto: LU1 a LU4).

## Reglas

1. **TDD obligatorio** (skill `ecc:tdd-workflow`): primero la prueba; ejecútala y comprueba que **falla por la razón correcta** (RED); mínimo código hasta verde (GREEN); refactor si hace falta. Un compilado fallido porque falta la clase que la prueba ejercita cuenta como RED. Cobertura de líneas ≥ 80 % en tu paquete.
2. **Commits** (solo agentes Luna, en su worktree): `test: …` (RED validado), `feat: …` (GREEN validado), `refactor: …`. Cada commit sobre tu rama. Los agentes Claude **no hacen commit**: el orquestador commitea después.
3. **Tu rama y tu carpeta.** No hagas push, merge, rebase ni checkout de otras ramas. No toques archivos que no sean tuyos.
4. **Archivos congelados** (no los modifiques; si necesitas un cambio, pídelo en tu informe): `pom.xml`, `application.yml`, `Supplier`, `SupplierStatus`, `SupplierEventType`, `SupplierEvent`, `SupplierEventRepository`, `ChangeStatus`, `SupplierDestinationChange` (entidad), `PaymentOrder`, `OrderEvent`, `OrderStatus`, `EventType`, `ApiException`, `FieldError`, `Role`, `support/*` de pruebas, `docs/integracion/contrato-proveedores-asesor.md`.
5. **Sin secretos.** Ningún token, clave de API ni contraseña en código, pruebas, logs o mensajes de error. Los tokens de prueba son valores sintéticos escritos en la propia prueba. No leas `~/.cache/boveda-demo/` ni `~/.codex/auth.json`.
6. **Privacidad del asesor:** nada del cuerpo de las peticiones al asesor se guarda ni se escribe en logs o excepciones.
7. **Pruebas del backend** (desde `backend/`): `./mvnw -q -B -o test` (sin red, PostgreSQL embebido). La base de pruebas se comparte entre clases: **cada clase limpia sus tablas en `@BeforeEach` y también en `@AfterEach`**, en este orden por claves foráneas: `order_events`, `payment_orders`, `supplier_events`, `supplier_destination_changes`, `suppliers`. Así las pruebas ajenas, que hacen `delete from suppliers`, no fallan por filas tuyas.
8. **Idioma:** mensajes visibles al usuario en español, tal como en el contrato; código, nombres técnicos y mensajes de commit en inglés o español sobrio, como el historial (`feat: …` en español).
9. **Sin red.** No instales paquetes ni llames a servicios externos. Si algo exige red, dilo en el informe.
10. **Informe final** (máx. 40 líneas): qué hiciste, comandos exactos y resultado real de las pruebas (RED y GREEN), cobertura, commits, cambios que pides a archivos congelados, riesgos y dudas. No inventes resultados; si algo falló, dilo con la salida.

## Contrato de errores
`{ "error": { "code", "message", "fields?" } }` con `unauthorized` 401, `forbidden` 403, `not_found` 404, `invalid_state` 409, `validation_failed` 422, `advisor_not_connected` 503. `ApiException` y `GlobalExceptionHandler` ya lo implementan.

## Quién es dueño de qué
| Agente | Alcance (archivos nuevos o editables) |
|---|---|
| LU1 | `suppliers/SuppliersController`, `SupplierService` (nuevo), DTOs de proveedor, `orders/OrderService` (solo la regla de proveedor verificado), `demo/DemoDataLoader` y su prueba, pruebas `SuppliersIntegrationTest` y nuevas |
| LU2 | paquete `suppliers/changes` (nuevo): controlador, servicio, DTOs; `SupplierDestinationChangeRepository`; `orders/SupplierChangeOrderBlocker` (nuevo); pruebas nuevas |
| LU3 | `advisor/**` (servicio Node) y su `README.md` |
| LU4 | paquete `advisor` del backend (nuevo), pruebas nuevas, sección del asesor en `backend/README.md` |
| CL1 | `mobile/lib/models.dart`, `api_client.dart`, `settings_store.dart`, `screens/settings_screen.dart`, `main.dart`, `screens/role_screen.dart`, `pubspec.yaml`, `android/`, y sus pruebas |
| CL2 | `mobile/lib/screens/suppliers_*.dart`, `supplier_detail_screen.dart`, `new_supplier_screen.dart`, `new_order_screen.dart`, `order_detail_screen.dart`, `widgets/destination_diff.dart`, y sus pruebas |
| CL3 | `mobile/lib/screens/advisor_*.dart`, `orders_screen.dart`, `widgets/advisor_*.dart`, y sus pruebas |
