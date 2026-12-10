# Informe TDD: ola login y registro

Rama `feat/login-registro` (sobre `feat/proveedores-asesor`). Cifras de ejecuciones reales sobre la rama integrada.

## Resultado final

| Suite | Resultado |
|---|---|
| Backend (`./mvnw -q -B -o test`) | 150 pruebas, 0 fallos, 0 errores |
| Flutter (`flutter analyze` / `flutter test`) | sin incidencias / 339 pruebas en verde |
| E2E Dart contra backend real (`mobile/tool/e2e_check.dart`, demo + login) | TODO OK |

## Reparto

| Agente | Motor | Entrega | Verificación |
|---|---|---|---|
| LA | Luna 6 (esfuerzo alto) | `POST /api/auth/register` y `/login`: validación, código de invitación del dueño, límite de intentos | 143 pruebas verdes en su rama (7 unitarias en su sandbox; el resto, ejecutadas por el orquestador) |
| LB | Luna 6 | Filtro con sesiones, `POST /api/auth/logout`, `GET /api/me` con `user` | 132 pruebas verdes tras un arreglo de prueba |
| CA | Claude | Modelos y cliente, `AuthController` y almacén seguro de sesión, cableado de `main.dart` | 177 pruebas de su alcance |
| CB | Claude | Pantallas de login y registro, menú de cuenta, validadores | 48 pruebas |

## Decisiones de diseño

Sesiones con token opaco revocable (no JWT: no hay librería ni red), con solo el SHA-256 en la base. Los tokens demo siguen funcionando. El contador se registra libremente y el dueño exige un código de invitación configurado en el servidor. Bloqueo por 5 intentos fallidos por correo durante 15 minutos. Detalle en `docs/integracion/contrato-login-registro.md`.

## Defectos hallados al verificar (y corregidos)

1. **LB, prueba.** Pasaba un `Instant` directo a `JdbcTemplate` y el driver de PostgreSQL lo rechazaba. Se convirtió a `Timestamp`. El código era correcto.
2. **Usuario por defecto de Spring Boot.** Al revisar el log apareció «Using generated security password»: Spring crea un usuario en memoria con contraseña aleatoria cuando no hay `UserDetailsService`. No autenticaba a nadie, pero se escribía en el log. Se añadió `NoDefaultUserTest` (RED: existía `inMemoryUserDetailsManager`) y se excluyó la autoconfiguración.

## Seguridad y privacidad

- El log del backend no contiene correos, contraseñas ni tokens (revisado tras una sesión real de registro y login).
- Mismo 401 y mismo mensaje para contraseña mala y correo inexistente; el código de invitación se compara en tiempo constante y da el mismo 403 si no está configurado.
- La app guarda el token y el usuario solo en `flutter_secure_storage`, nunca la contraseña.

## No cubierto automáticamente

- El bloqueo por intentos no se ejercitó en vivo (el clasificador de permisos bloqueó una ráfaga de intentos fallidos contra el servidor). Lo cubren las pruebas de LA con reloj controlado.
- Autocompletado del gestor de contraseñas, TalkBack y teclado reales en el teléfono.
- Sin verificación de correo, recuperación ni cambio de contraseña (limitaciones declaradas en el contrato).
- El límite de intentos es en memoria por proceso: se reinicia al reiniciar el servidor y no se comparte entre instancias.
