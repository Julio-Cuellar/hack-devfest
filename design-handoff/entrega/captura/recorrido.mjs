// Recorrido de Bóveda PyME para capturas y video, sin dependencias: Node >= 22 + Google Chrome + ffmpeg.
// Uso: node recorrido.mjs URL_BASE carpeta_salida [SHA]
//   CHROME_PATH=/ruta/a/chrome (opcional; por defecto el de macOS o `google-chrome`)
// Maneja Chrome por el protocolo DevTools, repite el recorrido (portada → A bloqueada → B con simulación),
// comprueba lo que afirma la entrega y escribe verificacion.json junto a las capturas.
import { spawn, execFileSync } from 'node:child_process'
import { mkdirSync, mkdtempSync, writeFileSync, readFileSync, rmSync, existsSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join, dirname } from 'node:path'
import { fileURLToPath } from 'node:url'

const BASE = (process.argv[2] ?? '').replace(/\/$/, '')
const OUT = process.argv[3]
const SHA = process.argv[4] ?? 'sin-sha'
if (!BASE || !OUT) {
  console.error('Uso: node recorrido.mjs URL_BASE carpeta_salida')
  process.exit(2)
}
mkdirSync(OUT, { recursive: true })
const CHROME =
  process.env.CHROME_PATH ??
  ['/Applications/Google Chrome.app/Contents/MacOS/Google Chrome'].find(existsSync) ??
  'google-chrome'
const PORT = 9340 + Math.floor(Math.random() * 50)
const profile = mkdtempSync(join(tmpdir(), 'boveda-chrome-'))
const chrome = spawn(
  CHROME,
  [`--remote-debugging-port=${PORT}`, `--user-data-dir=${profile}`, '--headless=new', '--hide-scrollbars', '--no-first-run', '--disable-gpu', 'about:blank'],
  { stdio: 'ignore' },
)
const sleep = (ms) => new Promise((r) => setTimeout(r, ms))

async function connect() {
  for (let i = 0; i < 60; i++) {
    try {
      const list = await (await fetch(`http://127.0.0.1:${PORT}/json/list`)).json()
      const page = list.find((t) => t.type === 'page')
      if (page) return page.webSocketDebuggerUrl
    } catch {
      /* Chrome aún arranca */
    }
    await sleep(250)
  }
  throw new Error('No se pudo conectar con Chrome')
}

const ws = new WebSocket(await connect())
await new Promise((r) => ws.addEventListener('open', r, { once: true }))
let seq = 0
const pending = new Map()
ws.addEventListener('message', (m) => {
  const msg = JSON.parse(m.data)
  if (msg.id && pending.has(msg.id)) {
    const { resolve, reject } = pending.get(msg.id)
    pending.delete(msg.id)
    msg.error ? reject(new Error(msg.error.message)) : resolve(msg.result)
  }
})
const send = (method, params = {}) =>
  new Promise((resolve, reject) => {
    const id = ++seq
    pending.set(id, { resolve, reject })
    ws.send(JSON.stringify({ id, method, params }))
  })
const js = async (expression) => {
  const r = await send('Runtime.evaluate', { expression, awaitPromise: true, returnByValue: true })
  if (r.exceptionDetails) throw new Error(r.exceptionDetails.exception?.description ?? 'error en la página')
  return r.result.value
}
const shot = async (file) => writeFileSync(join(OUT, file), Buffer.from((await send('Page.captureScreenshot', { format: 'png' })).data, 'base64'))
const DIR = dirname(fileURLToPath(import.meta.url))
const viewport = (w, h, mobile = false) =>
  send('Emulation.setDeviceMetricsOverride', { width: w, height: h, deviceScaleFactor: mobile ? 2 : 1, mobile })

// Utilidades de página: buscar por texto y escribir como lo haría una persona
const helpers = `
  window.__q = (sel, text) => [...document.querySelectorAll(sel)].find((e) => !text || e.textContent.includes(text));
  window.__click = (sel, text) => { const e = window.__q(sel, text); if (!e) throw new Error('No encontrado: ' + sel + ' ' + text); e.click(); };
  window.__type = (sel, v) => { const e = document.querySelector(sel); Object.getOwnPropertyDescriptor(HTMLInputElement.prototype, 'value').set.call(e, v); e.dispatchEvent(new Event('input', { bubbles: true })); };
`
async function open(hash = '/') {
  await send('Page.navigate', { url: `${BASE}/?t=${Date.now()}#${hash}` })
  await sleep(1200)
  await js(helpers)
  await hideInstall()
}
// Solo en el navegador de captura: Chrome sin interfaz dispara el aviso de instalación y el botón «Instalar»
// saldría en las tomas de portada. La app no cambia.
const hideInstall = () =>
  js(`document.querySelectorAll('button').forEach((b) => { if (b.textContent.trim() === 'Instalar') b.style.display = 'none' })`)
async function login(role) {
  await js(`__click('a', 'Abrir Bóveda')`)
  await sleep(500)
  await js(`document.getElementById(${JSON.stringify(role === 'owner' ? 'role-own' : 'role-acc')}).click(); __type('#code', 'demo'); __click('button', 'Entrar')`)
  await sleep(1500)
}

// ---- Video: fotogramas a ~8 por segundo mientras transcurre cada pausa ----
const frames = []
const FR = mkdtempSync(join(tmpdir(), 'boveda-frames-'))
const t0 = Date.now()
async function hold(ms) {
  const end = Date.now() + ms
  while (Date.now() < end) {
    const f = join(FR, `f${String(frames.length).padStart(5, '0')}.jpg`)
    const shotData = await send('Page.captureScreenshot', { format: 'jpeg', quality: 80 })
    writeFileSync(f, Buffer.from(shotData.data, 'base64'))
    frames.push({ f, t: Date.now() - t0 })
    await sleep(60)
  }
}

// Teclado: Tab real por el protocolo de Chrome; registra el orden de paradas y si cada una muestra anillo de foco.
async function tab(shift = false) {
  const base = { key: 'Tab', code: 'Tab', windowsVirtualKeyCode: 9, modifiers: shift ? 8 : 0 }
  await send('Input.dispatchKeyEvent', { type: 'keyDown', ...base })
  await send('Input.dispatchKeyEvent', { type: 'keyUp', ...base })
  await sleep(60)
}
const focusInfo = () =>
  js(`(() => { const a = document.activeElement; const cs = getComputedStyle(a); return { tag: a.tagName, texto: a.textContent.trim().replace(/\\s+/g, ' ').slice(0, 48), visible: a.matches(':focus-visible'), anillo: cs.outlineStyle + ' ' + cs.outlineWidth } })()`)
async function paradas(n) {
  const out = []
  for (let i = 0; i < n; i++) {
    await tab()
    out.push(await focusInfo())
  }
  return out
}

const checks = { sha: SHA, modo: 'demo (mock en memoria, simulación rotulada)', base: BASE }
await send('Page.enable')

// ===== Escritorio 1280×720 =====
await viewport(1280, 720)
// Tarjeta inicial: cómo abrir la app (QR + pasos). Solo si hay QR junto a las capturas y se pasa QR_URL.
const qrFile = process.env.QR_PNG ?? join(DIR, '..', 'qr.png')
if (process.env.QR_URL && existsSync(qrFile)) {
  const qr = readFileSync(qrFile).toString('base64')
  const html = `<!doctype html><meta charset=utf-8><style>
    body{margin:0;height:720px;display:grid;grid-template-columns:1fr 360px;align-items:center;gap:64px;padding:0 96px;box-sizing:border-box;background:#0F1A2E;color:#fff;font:400 24px/1.4 'IBM Plex Sans',system-ui,sans-serif}
    h1{font-size:52px;line-height:1.1;margin:0 0 24px;font-weight:600} .u{font:500 26px 'IBM Plex Mono',monospace;color:#C9A15A;margin:0 0 32px;overflow-wrap:anywhere}
    ol{margin:0;padding-left:28px;display:grid;gap:10px;color:#C9D2E0} b{color:#fff}
    .q{background:#fff;padding:20px;border-radius:16px}.q img{display:block;width:320px;height:320px}
    small{display:block;margin-top:16px;color:#9FB2D1;text-align:center;font-size:18px}</style>
    <div><h1>Abre Bóveda PyME en tu teléfono</h1><p class=u>${process.env.QR_URL}</p>
    <ol><li>Escanea el QR o abre la dirección.</li><li>Pulsa <b>Abrir Bóveda</b>, elige <b>Dueño</b>, código <b>demo</b>.</li><li><b>Orden A:</b> «Ver motivo» y busca el carácter alterado.</li><li><b>Orden B:</b> «Revisar» y «Solicitar revisión».</li></ol></div>
    <div><div class=q><img alt="QR" src="data:image/png;base64,${qr}"></div><small>Datos ficticios · revisión simulada</small></div>`
  await send('Page.navigate', { url: 'data:text/html;charset=utf-8,' + encodeURIComponent(html) })
  await sleep(800)
  checks.tarjetaApertura = { url: process.env.QR_URL, qr: "qr.png" }
  await hold(4500)
  await shot('apertura-qr.png')
}
await open('/')
checks.portadaTitular = await js(`document.querySelector('h1').textContent`)
checks.portadaEjemplo = await js(`!!__q('.bp-badge', 'Ejemplo')`)
await hold(3500)
await shot('portada-escritorio.png')
await js(`__click('a', 'Abrir Bóveda')`)
await hold(800)
await js(`document.getElementById('role-own').click(); __type('#code', 'demo')`)
await hold(600)
await js(`__click('button', 'Entrar')`)
await hold(2200)
checks.bandeja = await js(`[...document.querySelectorAll('tbody tr')].map((r) => r.textContent.replace(/\\s+/g, ' ').slice(0, 90))`)
await shot('bandeja-escritorio.png')
checks.tecladoBandeja = {
  focoInicial: await js(`document.activeElement.textContent.trim()`),
  paradas: await paradas(5),
}


// Orden A
await js(`__click('a', 'Ver motivo')`)
await hold(1500)
checks.ordenA = await js(`({ estado: __q('.detail-head .bp-badge')?.textContent, motivo: __q('.bp-status-head__text')?.textContent, diferencias: __q('.bp-compare__summary')?.textContent, revisar: !!__q('button', 'Solicitar revisión') })`)
await shot('orden-A-escritorio.png')
await js(`__q('.bp-compare').scrollIntoView({ block: 'center' })`)
await hold(800)
await shot('orden-A-caracter.png')
await hold(4200)

// Orden B (la bandeja conserva el estado del mock al navegar por hash)
await js(`__click('a', 'Bandeja')`)
await hold(1200)
await js(`__click('a', 'Revisar')`)
await hold(2200)
checks.ordenBAntes = await js(`({ estado: __q('.detail-head .bp-badge')?.textContent, coincide: !!__q('.bp-badge', 'Coincide') })`)
await shot('orden-B-pendiente.png')
checks.tecladoDetalleB = {
  focoInicial: await js(`document.activeElement.textContent.trim()`),
  paradas: await paradas(4),
}
await js(`document.querySelector('h1').focus()`)
// Doble clic real: dos clics seguidos sobre el mismo botón
await js(`(() => { const b = __q('button', 'Solicitar revisión'); b.click(); b.click(); })()`)
await hold(2600)
checks.ordenBDespues = await js(`({ estado: __q('.detail-head .bp-badge')?.textContent, simulacion: !!__q('.bp-alert', 'simulación'), iniciadas: [...document.querySelectorAll('li')].filter((l) => l.textContent.includes('Solicitud de revisión iniciada')).length })`)
await js(`__q('.bp-alert', 'simulación').scrollIntoView({ block: 'start' }); window.scrollBy(0, -80)`)
await hold(500)
await shot('orden-B-simulacion.png')
await hold(4500)

// Video: los fotogramas se unen con su duración real (concat de ffmpeg)
const list = frames.map((fr, i) => `file '${fr.f}'\nduration ${(((frames[i + 1]?.t ?? fr.t + 100) - fr.t) / 1000).toFixed(3)}`).join('\n')
writeFileSync(join(FR, 'lista.txt'), `${list}\nfile '${frames.at(-1).f}'\n`)
execFileSync('ffmpeg', ['-y', '-loglevel', 'error', '-f', 'concat', '-safe', '0', '-i', join(FR, 'lista.txt'), '-vf', 'fps=15,format=yuv420p', '-c:v', 'libx264', '-crf', '24', '-movflags', '+faststart', join(OUT, 'recorrido.mp4')])
checks.videoSegundos = Number(execFileSync('ffprobe', ['-v', 'error', '-show_entries', 'format=duration', '-of', 'csv=p=0', join(OUT, 'recorrido.mp4')]).toString().trim())
rmSync(FR, { recursive: true, force: true })

// ===== Móvil 390 px (emulación de Chrome, no un teléfono físico) =====
await viewport(390, 844, true)
await open('/')
checks.movilPortada = await js(`({ ancho: document.documentElement.scrollWidth, comparacionArriba: Math.round(document.querySelector('.hero-band .bp-compare').getBoundingClientRect().top), accionesEntrar: [...document.querySelectorAll('a')].filter((a) => /^Entrar$/.test(a.textContent.trim()) && a.offsetParent).length })`)
await shot('movil-portada.png')
await login('owner')
checks.movilBandeja = await js(`({ ancho: document.documentElement.scrollWidth, filas: document.querySelectorAll('tbody tr').length })`)
await shot('movil-bandeja.png')
await js(`__click('a', 'Ver motivo')`)
await sleep(1200)
checks.movilOrdenA = await js(`(() => { const top = (sel) => document.querySelector(sel)?.getBoundingClientRect().top ?? Infinity; const hist = top('[class*=timeline]'); return { ancho: document.documentElement.scrollWidth, estado: __q('.detail-head .bp-badge')?.textContent, motivoAntesQueHistorial: top('.bp-status-head') < hist, comparacionAntesQueHistorial: top('.bp-compare') < hist, revisar: !!__q('button', 'Solicitar revisión') } })()`)
await shot('movil-orden-A.png')
await js(`__click('a', 'Bandeja')`)
await sleep(900)
await js(`__click('a', 'Revisar')`)
await sleep(1200)
checks.movilOrdenBAntes = await js(`(() => { const top = (sel) => document.querySelector(sel)?.getBoundingClientRect().top ?? Infinity; const btn = __q('button', 'Solicitar revisión').getBoundingClientRect(); const sum = document.querySelector('.bp-auth-summary').getBoundingClientRect(); return { ancho: document.documentElement.scrollWidth, resumenAntesQueComparacion: top('.bp-auth-summary') < top('.bp-compare'), resumenYBotonEnPrimeraPantalla: sum.top >= 0 && btn.bottom <= innerHeight } })()`)
await shot('movil-orden-B-pendiente.png')
await js(`__click('button', 'Solicitar revisión')`)
// Espera a que aparezca la etiqueta de simulación (hasta 8 s) antes de capturar
let simulacionVisible = false
for (let i = 0; i < 40 && !simulacionVisible; i++) {
  await sleep(200)
  simulacionVisible = await js(`!!__q('.bp-alert', 'Revisión solicitada (simulación)')`)
}
checks.movilOrdenB = { ancho: await js(`document.documentElement.scrollWidth`), simulacionVisible, estado: await js(`__q('.detail-head .bp-badge')?.textContent`) }
await js(`window.scrollTo(0, 0)`)
await sleep(300)
await shot('movil-orden-B.png')

ws.close()
chrome.kill()
rmSync(profile, { recursive: true, force: true, maxRetries: 3 })

writeFileSync(join(OUT, 'verificacion.json'), JSON.stringify({ base: BASE, fecha: new Date().toISOString(), checks }, null, 2))
console.log(JSON.stringify(checks, null, 2))
