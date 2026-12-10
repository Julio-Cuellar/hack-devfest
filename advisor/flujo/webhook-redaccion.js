'use strict';

/**
 * Nodo «Elegir respuesta» de la variante webhook.
 *
 * elegirRedaccion(respuestaLLM, resultado) recibe lo que devolvió el HTTP Request de redacción y el
 * `resultado` de «Procesar». Igual que /advise: si el proveedor falló o vino vacío se usa la plantilla
 * y se avisa con llmError; si respondió, elegirRespuesta() decide entre el texto del modelo y la
 * plantilla (sin advertencia cuando el verificador lo rechaza). Nunca lanza.
 */

const { elegirRespuesta } = require('../respuesta/respuesta');
const { textoDeAnthropic } = require('./webhook');

function elegirRedaccion(respuestaLLM, resultado) {
  const plantilla = resultado && typeof resultado.plantilla === 'string' ? resultado.plantilla : '';
  try {
    const t = textoDeAnthropic(respuestaLLM);
    if (!t.ok) throw new Error('provider');
    const e = elegirRespuesta(t.texto, resultado.ctx);
    return { texto: e.texto, origen: e.origen, motivo: e.motivo, fallas: e.fallas, llmError: false };
  } catch {
    return { texto: plantilla, origen: 'plantilla', motivo: 'llm_error', fallas: [], llmError: true };
  }
}

if (typeof module !== 'undefined' && module.exports) {
  module.exports = { elegirRedaccion };
}
