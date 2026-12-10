'use strict';

/**
 * Nodo «Procesar» de la variante webhook: lo mismo que hace /advise de src/app.js entre la
 * extracción y la redacción, sin depender de nodos de Telegram.
 *
 * procesarWebhook({ leido, cetesRespuesta, tablaSipres, config, hoy }) devuelve SIEMPRE un objeto:
 *   terminal de la entrada -> se reenvía (terminal:true, redactarConLLM:false)
 *   si no -> { terminal:false, redactarConLLM, tipoExtraido, resultado }   (resultado = salida de procesar())
 * Una excepción interna se contesta como app.js: respuesta terminal con la advertencia llm_error.
 */

const { procesar } = require('./procesar');
const { terminal } = require('./webhook');

/** app.js pide la serie SF282 y la renombra a SF43936, que es la que espera banxico.js. */
function normalizarCetes(cetes) {
  if (cetes && cetes.bmx && Array.isArray(cetes.bmx.series)) {
    return {
      ...cetes,
      bmx: { ...cetes.bmx, series: cetes.bmx.series.map((s) => (s && s.idSerie === 'SF282' ? { ...s, idSerie: 'SF43936' } : s)) },
    };
  }
  return cetes;
}

function procesarWebhook({ leido, cetesRespuesta, tablaSipres, config = {}, hoy = null } = {}) {
  try {
    if (!leido || typeof leido !== 'object') return { ...terminal('llm_error', hoy), redactarConLLM: false };
    if (leido.terminal) return { ...leido, terminal: true, redactarConLLM: false };
    const extraccion = leido.extraccion;
    const resultado = procesar({
      salidaLLM: extraccion,
      cetesRespuesta: normalizarCetes(cetesRespuesta),
      tablaSipres,
      config,
      hoy,
    });
    return {
      terminal: false,
      redactarConLLM: Boolean(leido.usoLLM) && resultado.accion === 'redactar',
      tipoExtraido: extraccion.tipo_entrada,
      resultado,
    };
  } catch {
    return { ...terminal('llm_error', hoy), redactarConLLM: false };
  }
}

if (typeof module !== 'undefined' && module.exports) {
  module.exports = { procesarWebhook, normalizarCetes };
}
