# Orquestación del backend (feat/backend-rest)

Orquestador: Claude (sesión principal). Agentes: **Claude-Órdenes** y **Luna-Plataforma** (ChatGPT GPT-6 Luna, esfuerzo alto).
Fuente de verdad: `plan.md` (v0.2) y `docs/arquitectura-backend.html` (contrato JSON, secuencias, estados).
Entrega 17:30 CDMX; corte de decisión 16:30.

## Cómo encajan

```
                 ┌─────────────── congelado (orquestador) ────────────┐
                 │ pom.xml · entidades · enums · TangemGateway ·      │
                 │ ApiException · Role · application.yml · soporte    │
                 │ de pruebas (@IntegrationTest, PostgreSQL embebido) │
                 └───────────────┬─────────────────────┬──────────────┘
                                 │                     │
        Claude-Órdenes (rama feat/backend-rest-orders)   Luna-Plataforma (rama feat/backend-rest-platform)
        paquete orders                                   paquetes security, suppliers, tangem, common
        POST/GET órdenes, reject, review                 token Bearer, 401/403 JSON, CORS, /api/me,
        reclamo atómico, eventos, recuperación           /api/suppliers, /api/integration/tangem,
        usa TangemGateway (interfaz)                     gateways unavailable y simulated, errores
                                 │                     │
                                 └──────── integración (orquestador) ────────┐
                                   merge de ambas ramas · semilla A y B ·    │
                                   docker-compose · README · e2e · revisión  ▼
```

## Reglas comunes

1. TDD obligatorio (skill `ecc:tdd-workflow`): primero la prueba, ejecutarla y ver que **falla por la razón correcta**, commit `test: …`; luego el código mínimo hasta verde, commit `feat: …`; luego refactor si hace falta, commit `refactor: …`. Cobertura de líneas de **tus paquetes** ≥ 80 % (`./mvnw -q -B verify`, informe en `target/site/jacoco/`).
2. Trabajas **solo en tu worktree y tu rama**. No hagas push, no hagas merge, no toques la rama `feat/backend-rest` ni el otro worktree.
3. Archivos **congelados** (no los modifiques): `pom.xml`, `application.yml`, `PaymentOrder`, `OrderEvent`, `Supplier`, `OrderStatus`, `EventType`, `IntegrationMode`, `TangemGateway`, `ApiException`, `FieldError`, `Role`, `support/*` de pruebas. Si necesitas un cambio ahí, no lo hagas: descríbelo en tu informe final con el motivo exacto y la propuesta de diff.
4. Cada agente es dueño de sus archivos nuevos. Si una clase de otro agente aún no existe, trabaja contra la interfaz congelada y usa dobles de prueba.
5. Sin secretos: ningún token ni contraseña en código, pruebas ni logs. Los tokens de prueba son valores sintéticos escritos en la propia prueba.
6. Pruebas: `./mvnw -q -B test` desde `backend/`. Usan PostgreSQL embebido (no hay Docker). Cada prueba limpia sus tablas en `@BeforeEach`.
7. Idioma: mensajes de error visibles al usuario en español, tal como aparecen en el contrato. Código y nombres técnicos en inglés.
8. Informe final (máx. 40 líneas): qué hiciste, comandos exactos y resultado real de las pruebas (RED y GREEN), cobertura, lista de commits, cambios que pides a archivos congelados, riesgos o dudas. No inventes resultados.

## Contrato de errores (único)

`{ "error": { "code", "message", "fields?" }, "order?" }` con `unauthorized` 401, `forbidden` 403, `not_found` 404, `invalid_state` 409, `validation_failed` 422, `tangem_not_connected` 503. `ApiException` + `GlobalExceptionHandler` ya lo implementan para excepciones de negocio.

## Responsabilidades del orquestador

- Esqueleto y contratos compartidos (hecho, commit `c78a884`).
- Planes individuales, worktrees y lanzamiento.
- Integración: merge de las dos ramas, semilla de órdenes A y B creadas por el servicio, `docker-compose.yml`, README de arranque, ejecución de punta a punta con curl y verificación de aceptación, revisión cruzada.
- Reportar al equipo qué queda verificado y qué no.
