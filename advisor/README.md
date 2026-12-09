# Cuentas Claras: servicio asesor

Servicio HTTP local que reutiliza los cálculos deterministas de Cuentas Claras y no persiste consultas.

## Variables

- PORT: puerto de escucha, por defecto 8091; escucha solo en 127.0.0.1.
- ANTHROPIC_API_KEY: opcional; habilita extracción y redacción con Anthropic Messages API.
- ADVISOR_MODEL: modelo Anthropic, por defecto claude-haiku-5-5.
- BANXICO_TOKEN: opcional; consulta CETES y usa el respaldo local si falla.

## Arranque y pruebas

Desde advisor/: npm start o node src/server.js; npm test ejecuta node --test.

## Endpoints

- GET /health: { "ok": true, "llm": boolean }.
- POST /advise: recibe mensajes, imagen o formulario guiado y devuelve respuesta, semáforo, tipo y advertencias.

## Privacidad

No guarda consultas. Su única línea por consulta contiene fecha, tipo de entrada, semáforo y estado SIPRES; nunca registra texto, imagen, encabezados ni respuesta. Con Anthropic configurado, texto e imagen se envían al proveedor para su análisis.

## Pendiente de verificar

La tabla SIPRES incluida es ficticia; falta sustituirla por información real verificada. enlaceSipres y los teléfonos o canales de cobranza siguen pendientes de verificar.
