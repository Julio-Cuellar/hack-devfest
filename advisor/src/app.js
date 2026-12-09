'use strict';
const fs = require('node:fs');
const path = require('node:path');
const { procesar } = require('../flujo/procesar');
const { elegirRespuesta } = require('../respuesta/respuesta');
const { validarTabla } = require('../sipres/sipres');
function loadPrompt(file) {
  const source = fs.readFileSync(path.join(__dirname, '..', file), 'utf8');
  const match = source.match(/\x60{3}text\s*([\s\S]*?)\x60{3}/);
  if (!match) throw new Error('No se pudo cargar el prompt.');
  return match[1].trim();
}
const SYS_EXT = loadPrompt('extraccion/prompt-extraccion.md');
const SYS_RED = loadPrompt('respuesta/prompt-redaccion.md');
const TABLE = require('../config/sipres-tabla.json');
const CONFIG = require('../config/config.js');
function resp(status, body) { return { status, body }; }
function err(fields) { return resp(400, { error: { code: 'validation_failed', message: 'Revisa los datos enviados.', fields } }); }
function decimal(x) { return (typeof x === 'string' || typeof x === 'number') && /^\d+(?:\.\d{1,2})?$/.test(String(x)); }
function validB64(x) { return typeof x === 'string' && x.length > 0 && x.length % 4 === 0 && /^(?:[A-Za-z0-9+/]{4})*(?:[A-Za-z0-9+/]{2}==|[A-Za-z0-9+/]{3}=)?$/.test(x) && Buffer.from(x, 'base64').toString('base64') === x; }
// Los campos opcionales con null (p. ej. los manda la puerta Spring) equivalen a ausentes.
function withoutNulls(b) {
  if (!b || typeof b !== 'object' || Array.isArray(b)) return b;
  const c = { ...b };
  for (const k of ['messages', 'image', 'form']) if (c[k] === null) delete c[k];
  return c;
}
function validate(b) {
  const e = [];
  if (!b || typeof b !== 'object' || Array.isArray(b)) return [{ field: 'body', message: 'El cuerpo debe ser un objeto JSON.' }];
  const ms = b.messages === undefined ? [] : b.messages;
  if (!Array.isArray(ms) || ms.length > 10) e.push({ field: 'messages', message: 'Envía hasta 10 mensajes.' });
  else ms.forEach((m,i) => { if (!m || typeof m.text !== 'string' || !m.text.trim()) e.push({ field: 'messages.'+i+'.text', message: 'El texto es obligatorio.' }); else if (m.text.length > 2000) e.push({ field: 'messages.'+i+'.text', message: 'El texto no puede superar 2000 caracteres.' }); });
  if (b.image !== undefined) {
    if (!b.image || !['image/jpeg','image/png','image/webp'].includes(b.image.mediaType)) e.push({ field:'image.mediaType', message:'El formato de imagen no es válido.' });
    if (!b.image || !validB64(b.image.dataBase64)) e.push({ field:'image.dataBase64', message:'La imagen no está codificada correctamente.' });
    else if (Buffer.from(b.image.dataBase64,'base64').length > 4*1024*1024) e.push({field:'image.dataBase64',message:'La imagen supera 4 MiB.'});
  }
  if (!ms.length && b.image === undefined && b.form === undefined) e.push({field:'messages',message:'Envía texto, una imagen o un formulario.'});
  if (b.form !== undefined) {
    const f=b.form;
    if (!f || typeof f!=='object' || !['tienda','prestamo','cobranza'].includes(f.kind)) e.push({field:'form.kind',message:'El tipo de formulario no es válido.'});
    else if (f.kind==='tienda') {
      for (const k of ['cashPrice','payment','periodicity','numberOfPayments']) if (f[k]===undefined||f[k]===null||f[k]==='') e.push({field:'form.'+k,message:'Este dato es obligatorio.'});
      if (!['semanal','quincenal','mensual','diario'].includes(f.periodicity)) e.push({field:'form.periodicity',message:'La periodicidad no es válida.'});
      if (!Number.isInteger(f.numberOfPayments)||f.numberOfPayments<1) e.push({field:'form.numberOfPayments',message:'El número de pagos no es válido.'});
      for (const k of ['cashPrice','payment','downPayment','initialFee','periodicFee']) if(f[k]!==undefined&&f[k]!==null&&!decimal(f[k])) e.push({field:'form.'+k,message:'Escribe un importe decimal válido.'});
    } else if(f.kind==='prestamo') {
      for(const k of ['lenderName','offeredAmount','depositedAmount','totalToPay','termDays']) if(f[k]===undefined||f[k]===null||f[k]==='') e.push({field:'form.'+k,message:'Este dato es obligatorio.'});
      for(const k of ['offeredAmount','depositedAmount','totalToPay']) if(f[k]!==undefined&&!decimal(f[k])) e.push({field:'form.'+k,message:'Escribe un importe decimal válido.'});
      if(!Number.isInteger(f.termDays)||f.termDays<1) e.push({field:'form.termDays',message:'El plazo no es válido.'});
      for(const k of ['asksAdvance','asksContacts','asksPhotos','pressure']) if(f[k]!==undefined&&typeof f[k]!=='boolean') e.push({field:'form.'+k,message:'Este valor debe ser verdadero o falso.'});
    }
  }
  return e;
}
function extraction(f) {
  const blank={producto:{descripcion:null,precio_contado:null,tienda:null},credito:{otorgante_nombre_comercial:null,otorgante_razon_social:null,monto_ofrecido:null,monto_depositado:null,enganche:null,abono:null,periodicidad:null,numero_pagos:null,plazo_dias:null,monto_total_a_pagar:null,comisiones:[],seguros:[],cat_publicado:null},senales_riesgo:{pide_anticipo:false,pide_permiso_contactos:false,pide_permiso_fotos_archivos:false,deposito_menor_a_ofrecido:false,plazo_menor_a_15_dias:false,presion_urgencia:false,texto_evidencia:[]},datos_faltantes:[],confianza_extraccion:1};
  if(f.kind==='tienda') return {...blank,tipo_entrada:'etiqueta_tienda',producto:{...blank.producto,descripcion:f.product||null,precio_contado:Number(f.cashPrice)},credito:{...blank.credito,enganche:Number(f.downPayment||0),abono:Number(f.payment),periodicidad:f.periodicity,numero_pagos:f.numberOfPayments,comisiones:[f.initialFee,f.periodicFee].filter(x=>Number(x)>0).map((x,i)=>({concepto:i?'Cargo periódico':'Cargo inicial',monto:Number(x),momento:i?'periodico':'inicial'}))}};
  if(f.kind==='prestamo') return {...blank,tipo_entrada:'oferta_credito',credito:{...blank.credito,otorgante_nombre_comercial:f.lenderName,otorgante_razon_social:f.legalName||null,monto_ofrecido:Number(f.offeredAmount),monto_depositado:Number(f.depositedAmount),monto_total_a_pagar:Number(f.totalToPay),plazo_dias:f.termDays,periodicidad:'unico',numero_pagos:1},senales_riesgo:{...blank.senales_riesgo,pide_anticipo:!!f.asksAdvance,pide_permiso_contactos:!!f.asksContacts,pide_permiso_fotos_archivos:!!f.asksPhotos,presion_urgencia:!!f.pressure,texto_evidencia:[f.asksAdvance,f.asksContacts,f.asksPhotos,f.pressure].some(Boolean)?['Indicado por la persona en el formulario']:[]}};
  return {...blank,tipo_entrada:'cobranza'};
}
function mapResult(r) {
  const types={etiqueta_tienda:'tienda',oferta_credito:'prestamo',cobranza:'cobranza',desconocido:'unknown'}, colors={rojo:'red',amarillo:'yellow',verde:'green',gris:'gray'};
  return {action:r.accion==='redactar'?'answer':(r.motivo==='plantilla_modulo_c'?'answer':'clarify'),text:r.texto||r.plantilla||'',semaphore:r.ctx?colors[r.ctx.color]||null:null,kind:r.ctx?types[r.ctx.tipo]||'unknown':types[r.log&&r.log.tipo_entrada]||'unknown',warnings:r.advertencias||[]};
}
async function call(fetchImpl,env,system,content,maxTokens,timeout) {
  const c=new AbortController(), timer=setTimeout(()=>c.abort(),timeout);
  try {
    const res=await fetchImpl('https://api.anthropic.com/v1/messages',{method:'POST',headers:{'x-api-key':env.ANTHROPIC_API_KEY,'anthropic-version':'2023-06-01','content-type':'application/json'},body:JSON.stringify({model:env.ADVISOR_MODEL||'claude-haiku-5-5',max_tokens:maxTokens,system,messages:[{role:'user',content}]}),signal:c.signal});
    if(!res.ok) throw Error('provider_error');
    const data=await res.json(), text=data&&data.content&&data.content[0]&&data.content[0].text;
    if(typeof text!=='string'||!text.trim()) throw Error('provider_empty');
    return text;
  } finally { clearTimeout(timer); }
}
function createApp({env=process.env,fetchImpl=globalThis.fetch,hoy=()=>new Date().toISOString().slice(0,10)}={}) {
  return {async handle(req) {
    const method=req.method||'GET', url=new URL(req.url||'/', 'http://127.0.0.1').pathname;
    if(method==='GET'&&url==='/health') return resp(200,{ok:true,llm:Boolean(env.ANTHROPIC_API_KEY)});
    if(method!=='POST'||url!=='/advise') return resp(404,{error:{code:'not_found',message:'No encontrado.'}});
    const b=withoutNulls(req.body), errors=validate(b); if(errors.length) return err(errors);
    const ms=Array.isArray(b.messages)?b.messages:[];
    if(b.form===undefined&&!env.ANTHROPIC_API_KEY) {
      const out={action:'clarify',text:'Para revisar una oferta, usa el formulario guiado. Así puedo ayudarte sin conexión al modelo de IA.',semaphore:null,kind:'unknown',warnings:['llm_not_configured']};
      console.log(JSON.stringify({fecha:hoy(),tipo_entrada:'desconocido',semaforo:'n.a.',estado_sipres:'n.a.'})); return resp(200,out);
    }
    try {
      let extracted,cetes;
      if(b.form!==undefined) extracted=extraction(b.form);
      else {
        const content=[];
        if(b.image) content.push({type:'image',source:{type:'base64',media_type:b.image.mediaType,data:b.image.dataBase64}});
        const text=ms.map(x=>x.text).join('\n'); if(text) content.push({type:'text',text});
        const raw=await call(fetchImpl,env,SYS_EXT,content,1800,20000);
        try { extracted=JSON.parse(raw); } catch { throw Error('invalid_model_output'); }
      }
      if(env.BANXICO_TOKEN&&extracted.tipo_entrada==='etiqueta_tienda') {
        const c=new AbortController(), timer=setTimeout(()=>c.abort(),5000);
        try { const r=await fetchImpl('https://www.banxico.org.mx/SieAPIRest/service/v1/series/SF282/datos/oportuno',{headers:{'Bmx-Token':env.BANXICO_TOKEN},signal:c.signal}); if(!r.ok) throw Error('banxico'); cetes=await r.json(); if (cetes && cetes.bmx && Array.isArray(cetes.bmx.series)) cetes.bmx.series = cetes.bmx.series.map(s => s.idSerie === 'SF282' ? {...s,idSerie:'SF43936'} : s); } catch { cetes={error:true}; } finally {clearTimeout(timer);}
      }
      const result=procesar({salidaLLM:extracted,cetesRespuesta:cetes,tablaSipres:TABLE,config:CONFIG,hoy:hoy()});
      const out=mapResult(result);
      if (out.kind === 'unknown' && result.log && result.log.tipo_entrada) out.kind = { etiqueta_tienda: 'tienda', oferta_credito: 'prestamo', cobranza: 'cobranza' }[result.log.tipo_entrada] || 'unknown';
      if (out.kind === 'unknown' && extracted.tipo_entrada) out.kind = { etiqueta_tienda: 'tienda', oferta_credito: 'prestamo', cobranza: 'cobranza' }[extracted.tipo_entrada] || 'unknown';
      if(b.form===undefined&&result.accion==='redactar') {
        try { const text=await call(fetchImpl,env,SYS_RED,[{type:'text',text:JSON.stringify(result.ctx)}],1200,20000); out.text=elegirRespuesta(text,result.ctx).texto; }
        catch { out.text=result.plantilla; out.warnings.push('llm_error'); }
      }
      console.log(JSON.stringify(result.log)); return resp(200,out);
    } catch {
      console.log(JSON.stringify({fecha:hoy(),tipo_entrada:'desconocido',semaforo:'n.a.',estado_sipres:'n.a.'}));
      return resp(200,{action:'clarify',text:'No pude revisar la información en este momento. Inténtalo de nuevo o usa el formulario guiado.',semaphore:null,kind:'unknown',warnings:['llm_error']});
    }
  }};
}
const issues=validarTabla(TABLE); if(issues.length) process.stderr.write(JSON.stringify({sipres_table_problems:issues.length})+'\n');
module.exports={createApp,formExtraction:extraction,validate};
