# docs/REVISION-MVP.md · Bóveda PyME · plan consolidado para una sola revisión

**Para:** compañero que valida diseño y alcance · **De:** Klaus · **Fecha:** 2026-12-09, 13:50 CST · **Code freeze:** 17:30 (quedan ~3 h 40 min)
**Estado:** propuesta. Mantiene la arquitectura del plan anterior (un proceso Node+TS con Fastify/zod/pg, PostgreSQL, React+Vite). No se escribió código de aplicación. Con el visto bueno, este mismo texto se copia a `docs/REVISION-MVP.md` como primer acto de ejecución.

Leyenda: **[V]** verificado hoy en la máquina · **[P]** propuesta · **[D]** depende de otra persona o de un tercero.

---

## 0. Estado real y progreso recuperado

| Tema | Hallazgo |
| --- | --- |
| Carpeta **[V]** | la carpeta del proyecto: `AGENTS.md`, `SPEC-001-mvp.md`, `PROMPT-MAESTRO…`, `README.md`, `index.html`, `src/main.tsx` (un `<h1>`), `package.json`, `tsconfig.json`, `vite.config.ts`, `.gitignore` (ya excluye `node_modules`, `dist`, `.env*`). No existen `docs/`, `server/`, `shared/`, `.agents/`, `.claude/`. |
| Segunda carpeta **[V]** | Existe `Downloads/boveda-pyme-base` (sin « 2»): solo la base Vite, **sin** AGENTS/SPEC/PROMPT. La carpeta « 2» es el superconjunto. |
| Git **[V]** | **Ninguna de las dos es repositorio** ni hay `.git` en carpetas superiores. No hay remoto. `gh` no está instalado. `user.name` global = Miguel Montes. |
| Diagnóstico | El error «not a git repository» es real y esperado: el repo del equipo aún no existe o no está clonado aquí. **No inicialicé nada.** Ubicación a confirmar en §6 (decisión 1). |
| Scripts **[V]** | `dev`, `build`, `preview`. `npm run build` **pasa** (14 módulos). No hay `test`, `lint` ni scripts de servidor. |
| Herramientas **[V]** | Node 24.21, npm 11.19, Homebrew. **Sin** `psql`, Docker, `gh`, CLIs de hosting. |
| Agentes/skills **[V]** | CIAG (Architect/Developer/diseño) **no disponible**; sin `.agents/skills/`. Solo agentes genéricos. Revisión de datos/permisos, factibilidad y diseño cubiertas aquí. Devin: **[D]**. |
| Progreso anterior | Solo existía el plan técnico de la sesión previa (aprobado en la herramienta). **No existía** `docs/REVISION-MVP.md`. Otros archivos en `~/.claude/plans` pertenecen a otros proyectos y no se usaron. |
| Tangem **[D]** | Guía oficial (leída, sin confirmar con la mesa): MCP remoto HTTP, emparejamiento por QR desde la app Tangem ≥ 6.8, una wallet por conexión, lectura + **solicitar** transferencia/swap que se aprueba en el teléfono. No lista tools, redes ni testnet. |

**Terminado:** diagnóstico de carpeta/Git/scripts, plan técnico, contraste de la paleta (calculado, abajo), build base verde.
**Falta:** todo el código, repo y remoto, confirmación de Tangem, hosting, Devin y reglas de Kaggle.

---

## 1. MVP y criterios de aceptación

Dos órdenes ficticias, mismo proveedor, importe (`1250.00`), activo y red; **solo cambia el destino solicitado**.

| Recorrido | Debe ocurrir |
| --- | --- |
| **A · destino alterado** | El contador captura; el servidor compara contra el catálogo → `blocked` + motivo + evento, en una transacción. La UI muestra ambos destinos y el motivo. **0 llamadas a Tangem**, también con `POST /review` directo (→ `409`). Tras recargar, decisión e historial persisten. |
| **B · destino coincidente** | `pending`. El **dueño** pulsa «Solicitar revisión» (un doble clic = una sola solicitud). Si Tangem confirma → «Revisión solicitada» con referencia. Si falla → vuelve a `pending`. Si es incierto → `review_unconfirmed`. Si no hay conexión → «Tangem pendiente de conexión». **Se detiene antes de firmar o enviar.** Simulación solo con etiqueta, nunca como confirmación. |

**Prioridad (de mayor a menor):** A y B completos con Tangem real → persistencia/doble clic/permisos → captura, bandeja, detalle → landing → despliegue público → capturas → video. Lo de la derecha se recorta primero (§5).

---

## 2. Revisión de diseño: «Libro mayor sobrio»

**Marca y tipografía.** Producto empresarial: denso, tranquilo, sin decoración. **Inter** (interfaz) + **IBM Plex Mono** (solo direcciones e importes, para comparar carácter por carácter). Una sola pareja.

**Paleta** (contraste calculado, WCAG): tinta `#14213D` sobre fondo `#F7F8FA` = 15.0:1 · texto secundario `#475467` = 7.2:1 · acento `#1D4ED8` = 6.3:1 (botón blanco sobre acento 6.7:1) · borde de campo `#667085` sobre blanco = 5.0:1 (mínimo para controles: 3:1).
Estados (texto sobre su fondo suave): bloqueado `#B42318`/`#FEF3F2` 6.1 · pendiente `#92400E`/`#FFFAEB` 6.8 · solicitado `#166534`/`#ECFDF3` 6.8 · incierto `#6B21A8`/`#F4EBFF` 7.6. **Cada estado = icono + palabra + color**, nunca solo color.

**Jerarquía.** Título de página 24/32, sección 18/28, cuerpo 16/24 (16 px evita el zoom de Safari en iPhone), etiquetas 14/20. Espaciado base 4/8 px. Objetivos táctiles ≥ 44 px. Foco visible de 3 px. `lang="es-MX"`.

**Componentes mínimos:** campo con etiqueta persistente + ayuda + error asociado (`aria-describedby`) · botón (normal, cargando, deshabilitado con motivo) · badge de estado · alerta (info/error/bloqueo) · bloque «Destinos» · tabla (escritorio) y tarjeta (móvil) · línea de tiempo del historial · chip **«Demo»** · esqueleto de carga.

**Los dos destinos.**
- *Escritorio:* dos columnas, etiquetas fijas **«Registrado (catálogo)»** y **«Solicitado»**, en mono, con los caracteres distintos subrayados y marcados con texto «difiere en N caracteres» (no solo color).
- *Safari iPhone:* **apilados** (registrado arriba, solicitado abajo), misma etiqueta fija sobre cada uno, salto de línea por carácter (`overflow-wrap:anywhere`), botón «Copiar» de 44 px, sin scroll horizontal.

**Estados que se diseñan:**

| Estado | Qué se ve |
| --- | --- |
| Carga | Esqueleto en bandeja/detalle; botón de acción con «Solicitud en curso» y deshabilitado. |
| Error | Alerta con causa real (`422` por campo; `401/403`; red caída con «Reintentar»). Nunca «algo salió mal». |
| Bloqueo | Alerta roja ▲ «Orden bloqueada: el destino solicitado no coincide con el registrado», ambos destinos, motivo y fecha. Sin botón de revisión. |
| Pendiente | Badge «Pendiente»; el dueño ve «Solicitar revisión» y «Rechazar». |
| Revisión solicitada | Badge ✔ + referencia de Tangem + «Se detuvo antes de firmar». |
| Incierto | Badge ? «Sin confirmar»; sin reintento hasta verificación humana. |
| Sin Tangem | Alerta «Tangem pendiente de conexión»; orden sigue `pending`. |
| Simulación | Banda «SIMULACIÓN · no es confirmación de Tangem» (solo si `TANGEM_MODE=simulated`). |

### Lista para el compañero (responder aprobado / cambiar / pendiente)

| # | Decisión que afecta la demo | Propuesta |
| --- | --- | --- |
| D1 | Dirección visual «Libro mayor sobrio» (fondo claro, azul sobrio) | |
| D2 | Inter + Plex Mono, nada más | |
| D3 | Estados con icono + texto + color | |
| D4 | Destinos lado a lado en escritorio, apilados en iPhone con diferencias subrayadas | |
| D5 | Contador ve solo sus órdenes; dueño ve las de la empresa | |
| D6 | Esquema: `companies`, `users`, `company_id`, `created_by`, `actor_id`, `simulated` | |
| D7 | `/api/session` con códigos de demo por usuario; selector «Demo» no es seguridad | |
| D8 | Simulación permitida solo etiquetada y apagada por defecto en despliegue | |
| D9 | Si Tangem no está listo a las 16:30: se entrega «pendiente de conexión» con la parte funcional | |

---

## 3. Trabajo en paralelo (tres personas)

**Regla anti-conflicto:** cada archivo tiene un solo dueño. Quien no es dueño propone cambios por PR o mensaje. `package.json`, `package-lock.json`, `tsconfig*.json`, `.gitignore` y `.github/` son del Integrante 3 y **todas las dependencias se añaden en el commit base** (Paso 0), para que nadie los edite después.

### Miguel · frontend, producto, diseño, landing, iPhone
- **Rama:** `feat/web` · **Carpetas:** `src/**`, `index.html`, `public/`, `docs/diseno.md`. `vite.config.ts` solo la línea de proxy `/api → API_URL` (avisa al hacerlo).
- **Primera tarea (ya, sin depender de nadie):** tipos provisionales en `src/types.provisional.ts` + mocks en `src/mocks/` con las dos órdenes A y B; maquetar captura, bandeja, detalle con todos los estados de §2. Router mínimo.
- **Depende de:** `shared/contract.ts` (Integrante 2, ~14:45) para sustituir los tipos provisionales; luego del API real.
- **Después:** landing, `fetch` real, pruebas en Safari iPhone y por teclado.
- **Terminado cuando:** `npm run build` verde · A y B se ven con mocks y luego con el API · sin scroll horizontal a 375 px · recorrido completo con teclado, foco visible · estados entendibles sin color · iPhone probado y con capturas.
- Su Mac conserva `npm run dev`; el resto trabaja desde GitHub (ver §4).

### Integrante 2 · infraestructura, datos, API, permisos, seguridad
- **Rama:** `feat/api-ordenes` · **Carpetas:** `server/**` salvo `server/tangem/`, `server/migrations/`, `shared/contract.ts` (**único editor**), `docs/api-contract.md`, `.env.example`.
- **Primera entrega (≈14:45, desbloquea a los otros dos):** `shared/contract.ts` con estados, tipos de orden/evento/error, esquemas zod, `ReviewPort` y las dos órdenes semilla; `docs/api-contract.md` con ejemplos JSON. Se abre como PR a `main`, revisan Miguel e Integrante 3, y queda **congelado**; cambios posteriores, avisando a los tres.
- **Luego:** migraciones, `compareDestinations` (EVM primero), sesión y matriz de permisos, `POST/GET /orders`, `reject`, `review` con reclamación atómica, historial, pruebas vitest, semillas.
- **Depende de:** decisión de hosting (§6, D-H); el `ReviewPort` lo implementa el Integrante 3.
- **Terminado cuando:** pruebas verdes de: bloqueo→0 llamadas (adaptador espía), permisos por rol y empresa (401/403/404), 2 `/review` simultáneos→1 llamada, persistencia tras reiniciar · el API arranca con `DATABASE_URL` o con modo local sin instalación.

### Integrante 3 · Tangem MCP, Devin, GitHub, integración, pruebas, Kaggle
- **Rama:** `feat/tangem` · **Carpetas:** `server/tangem/**`, `.github/**`, raíz de configuración (arriba), `docs/ENTREGA.md`, `docs/devin-task.md`.
- **Primera tarea (primeros 30 min, en paralelo):** (a) crear repo y **commit base** (§4); (b) contactar a la mesa técnica con las preguntas de §6 (Tangem); (c) emparejar una wallet de prueba y listar las tools reales del MCP (`tools/list`); (d) confirmar acceso a Devin y reglas/horario de Kaggle.
- **Luego:** `TangemMcpAdapter`, `SimulatedAdapter`, modo `off`, contra `ReviewPort`; integración de ramas; pruebas desde otra Mac; paquete de entrega.
- **Depende de:** mesa técnica (operación, red, wallet); `ReviewPort` de Integrante 2.
- **Terminado cuando:** una **solicitud real** aparece en la app Tangem (sin aprobarla), con su referencia guardada en el historial; fallo e incierto probados; sin secretos en repo/logs/capturas; instrucciones de entrega repetidas por otra persona.

### Qué corre simultáneamente (desde los tres equipos)

| Franja (CST) | Miguel | Integrante 2 | Integrante 3 |
| --- | --- | --- | --- |
| 13:50–14:10 | Mocks y tipos provisionales | Esquema + contrato borrador | **Paso 0: repo + commit base**; llamada a mesa técnica |
| 14:10–14:45 | Pantallas con mocks | **Contrato v0 → PR → merge** | Emparejar wallet; `tools/list`; Devin/Kaggle |
| 14:45–16:15 | Detalle, bandeja, captura contra API; landing | Migraciones, rutas, permisos, pruebas | Adaptador y modos; CI mínimo (`build`+`test`) |
| 16:15–16:30 | Cierra su rama | Cierra su rama | **Integra** las tres en `integracion` |
| 16:30 | **Corte de funciones** | Correcciones | Humo A/B; **lanza Devin** |
| 16:30–17:00 | iPhone + teclado | Corrige hallazgos validados | Otra Mac; evidencia; Kaggle |
| 17:00–17:30 | Capturas | Solo P0 | Etiqueta `entrega-1730` |
| **17:30** | **Code freeze** | | |

---

## 4. GitHub y despliegue

### Paso 0 · un solo commit base (lo hace **una** persona: Integrante 3)
Estado real: sin Git, sin remoto, sin `gh`. Pasos exactos (**no ejecutados**; requieren confirmar la carpeta, §6 D1, y la URL del remoto):

```sh
# 1) En GitHub (web): crear el repo del equipo VACÍO (sin README, sin .gitignore) y añadir a los tres.
# 2) En la carpeta confirmada (recomendada: "boveda-pyme-base 2", ideal renombrarla sin espacio ni « 2»):
git init -b main
git status                 # comprobar que node_modules/, dist/ y .env NO aparecen
git add -A
git commit -m "chore: base Bóveda PyME (React+Vite), SPEC y plan"
git remote add origin git@github.com:<ORG>/<REPO>.git
git push -u origin main
# 3) Cada persona, en su equipo:
git clone git@github.com:<ORG>/<REPO>.git && cd <REPO> && npm ci
git switch -c feat/web          # o feat/api-ordenes / feat/tangem
```
El commit base incluye también (para evitar tocar archivos compartidos después): carpetas vacías `server/`, `shared/`, `docs/`, dependencias (fastify, zod, pg, @electric-sql/pglite, vitest, tsx, SDK de MCP), scripts (`dev:web`, `dev:api`, `test`, `build`), `tsconfig` para `server/` y `shared/`, `.env.example` con placeholders, `docs/REVISION-MVP.md`. **Un solo commit base, y desde ahí tres ramas.** Flujo: PR por tarea a `main`, revisado por otra persona (AGENTS.md). La protección de `main` depende del plan de GitHub: no se asume; se usa la convención de PR + revisión.

### Mi Mac con Vite, el resto desde GitHub
Mi Mac: `npm run dev` (Vite) con `API_URL` apuntando al API que corra Integrante 2 o el desplegado. Los demás **no necesitan mi máquina**: clonan, `npm ci`, y levantan el API con `npm run dev:api` (modo local sin instalar Postgres, ver abajo) o contra la base compartida.

### Despliegue (proveedor pendiente de créditos) — qué hay que verificar
1. **API + estáticos:** ¿hay un hosting para un proceso Node 24 de larga duración (persistente, no solo funciones sin estado)? ¿créditos, quién administra?
2. **PostgreSQL:** gestionado (capa gratuita) o en el mismo proveedor; ¿admite conexión TLS e IP del hosting?
3. **Tangem:** el MCP es remoto por HTTP, pero la sesión QR la emparejó una persona. ¿Dónde vive esa credencial de sesión? Si solo puede vivir en una máquina, el API que alcanza el MCP corre ahí y el resto es de solo lectura (decisión D-T).
4. **Dominio/HTTPS** (cookie `Secure`) y variables de entorno del proveedor.

**Secretos:** nunca en el repo ni en logs: `DATABASE_URL`, `SESSION_SECRET`, códigos de demo, sesión del MCP; solo en variables del proveedor o `.env` local ignorado. Se comparten fuera de GitHub (gestor de contraseñas del equipo). `.env.example` solo con placeholders. Revisar capturas antes de publicarlas.

**Modo local sin instalación (supuesto reversible):** sin `DATABASE_URL`, el API usa PGlite (Postgres embebido) con las mismas migraciones y semillas. Sirve a otros equipos y a quienes evalúan sin Docker. Con `DATABASE_URL` usa `pg`. Un `Db` con `query()` y `tx()` aísla la diferencia.

**Comandos propuestos para despliegue (sin ejecutar; se concretan al elegir proveedor):**
```sh
npm ci && npm run build            # estáticos en dist/
npm run db:migrate && npm run db:seed   # contra DATABASE_URL
NODE_ENV=production node --import tsx server/main.ts   # sirve /api y dist/
```

---

## 5. Integración, revisión final y entrega

**Cuándo unir:** primer merge de contrato 14:45; integración de las tres ramas a `integracion` a las **16:15–16:30**; **16:30 corte de funciones** (después, solo correcciones de los cuatro P0: bloqueo antes del MCP, permisos/empresa, doble clic, persistencia). Si algo no está para 16:30 se corta, no se alarga.

**Orden de recorte si hay retraso:** video → capturas extra → despliegue público (queda instrucción local) → landing pulida → resaltado de caracteres → script de resolución de `review_unconfirmed`. **No se recorta:** bloqueo en servidor, historial, un solo intento activo, intento real de Tangem (o su estado real documentado).

**Cómo comprobar A y B desde otra Mac y Safari iPhone:** (1) otra persona clona, `npm ci`, `npm run dev:api` y `npm run dev:web` siguiendo solo `docs/ENTREGA.md`; (2) entra como contador y captura A y B (mismo proveedor/importe; el destino de A difiere en un carácter); (3) entra como dueño: A sin botón de revisión, B con «Solicitar revisión»; doble clic; recarga; (4) repite en Safari iPhone contra la URL/túnel disponible. Cada paso deja captura sin secretos.

**Tarea copiable para Devin** (rama `integracion`, solo datos ficticios, sin tocar `main`, sin secretos; hallazgos, no cambios directos):
> Revisa la rama `integracion` de este repositorio. Lee `AGENTS.md`, `SPEC-001-mvp.md`, `docs/REVISION-MVP.md` y `docs/api-contract.md`. Verifica con lectura de código y con pruebas que puedas ejecutar localmente (`npm ci && npm test && npm run build`, API en modo local, sin credenciales reales): (1) que una orden `blocked` nunca invoca el adaptador de Tangem, incluso con `POST /api/orders/{id}/review` directo; (2) que solo el dueño de la misma empresa puede revisar o rechazar, y que contador, otra empresa o sin sesión reciben 401/403/404; que el contador solo ve sus órdenes; (3) que dos `/review` simultáneos generan una sola llamada y que no se puede reintentar desde `review_unconfirmed`; (4) que estado y eventos persisten tras reiniciar el API; (5) que ningún secreto aparece en código, logs o `dist/`; (6) que los pasos de `docs/ENTREGA.md` ejecutan los recorridos A y B. Por cada hallazgo entrega: **archivo y línea, impacto, prueba que lo demuestra (comando y salida) y corrección propuesta**. No integres ni hagas push a `main`; abre un PR o un informe por rama `devin/revision`.

El equipo valida cada hallazgo y decide integrar, corregir o diferir. **Otras tareas delegables a Devin** (ramas propias, sin tocar contrato ni dependencias): escribir pruebas vitest de la matriz de permisos según `docs/api-contract.md`; auditoría de accesibilidad de `src/` (teclado, foco, etiquetas, contraste, 375 px); borrador de `docs/ENTREGA.md` a partir de los scripts reales; revisión de que `.env.example` y `.gitignore` no filtran secretos.

**La entrega incluye:** enlace funcional (o instrucciones locales verificadas si no hay hosting), pasos para repetir A y B, **evidencia de la operación Tangem realmente comprobada** (captura de la solicitud en la app, sin aprobarla, y referencia en el historial; simulación nunca como evidencia), material visual disponible. El formato y el horario de Kaggle los confirma Integrante 3 **[D]**. Supuesto: el freeze de 17:30 aplica a código; el cierre de Kaggle puede ser distinto.

---

## 6. Qué debe decidir el equipo (única sección de decisiones)

Resueltas por mí con criterio (reversibles, ya incluidas): Fastify+zod+pg+vitest; PGlite como modo local; comparación por red con EVM primero; script (no endpoint) para `review_unconfirmed`; PR + revisión en vez de protección de rama; reloj en CST.

| ID | Decisión | Mi recomendación | Quién |
| --- | --- | --- | --- |
| **D1** | **Ubicación del repo:** ¿se inicializa en `boveda-pyme-base 2` (contiene AGENTS/SPEC/PROMPT) o ya hay un repo remoto del equipo para clonar? ¿URL/organización? | Usar «2» renombrada sin espacio, o clonar el remoto si ya existe y copiar encima | Equipo |
| **D-H** | Proveedor y créditos de despliegue; quién administra | Decidir tras 14:45; hasta entonces modo local | Integrante 2 + tú |
| **D-T** | Tangem: operación que cuenta, red/testnet, wallet de prueba, `mcp.tangem.org` o `.com`, dónde vive la sesión QR, evidencia aceptada | Integrante 3 lo cierra antes de 14:45; si no, plan D9 | Mesa técnica |
| **D6/D7** | Esquema con empresa/usuarios y `/api/session` (cambios de esquema y alcance según AGENTS.md) | Aprobar | Revisor |
| **D8/D9** | Simulación etiquetada y plan de contingencia a las 16:30 | Aprobar | Revisor |
| **D-K** | Formato y horario de entrega en Kaggle; ¿17:30 es el cierre de entrega o solo de código? | Confirmar con la organización | Integrante 3 |
| **D-D** | Acceso y créditos de Devin al repo | Confirmar tras el commit base | Integrante 3 |

**Autorizaciones:** con el visto bueno, cada persona ejecuta por rama sin pedir confirmación en cambios rutinarios dentro de su carpeta (editar, `npm run build/test`, `git add/commit`, `push` de su rama). Se sigue elevando: cambios de esquema, contrato, alcance, seguridad o comportamiento de Tangem; `push` a `main`; despliegues y altas de servicios; manejo de secretos.

---

## 7. Cierre

**Qué puede empezar cada persona ahora (con el visto bueno):**
- **Miguel:** mocks, tipos provisionales y las tres pantallas en `src/`, sin esperar a nadie.
- **Integrante 2:** esquema y `shared/contract.ts` v0 para el PR de las 14:45.
- **Integrante 3:** Paso 0 (repo y commit base), llamada a la mesa técnica, emparejar wallet y `tools/list`, confirmar Devin y Kaggle.

**Qué debe decidir el equipo:** D1, D-H, D-T, D6/D7, D8/D9, D-K, D-D (tabla de §6).

**Qué tiene que funcionar antes de entregar (a las 17:30):**
- [ ] Recorrido A: bloqueado, dos destinos, motivo, 0 llamadas a Tangem, persiste al recargar.
- [ ] Recorrido B: solicitud real creada en Tangem sin firmar ni enviar, o su estado real («pendiente de conexión»/incierto) mostrado y documentado.
- [ ] Doble clic = una solicitud; permisos y empresa verificados en servidor.
- [ ] `npm run build` y `npm test` verdes en `integracion`; probado en otra Mac y Safari iPhone.
- [ ] Revisión de Devin hecha, hallazgos validados por una persona.
- [ ] Sin secretos en repo, logs ni capturas; instrucciones reproducibles; evidencia lista para Kaggle.
- [ ] Etiqueta `entrega-1730` creada.
