"""Simulación de tiempos de tarea para Bóveda PyME (modelo KLM + ley de Fitts).

Mide posiciones y textos reales de los mockups HTML con Playwright y estima cuánto
tarda una persona en completar cada tarea. No sustituye pruebas con usuarios reales.

Uso: python3 simular.py <carpeta_src> <salida.json> <etiqueta>
"""
import json, math, os, sys
from playwright.sync_api import sync_playwright

SRC, OUT, TAG = os.path.abspath(sys.argv[1]), sys.argv[2], sys.argv[3]

# ---------------- Parámetros del modelo ----------------
K = 0.20              # clic o toque (KLM, Card, Moran y Newell 1980)
M = 1.35              # preparación mental antes de una decisión (KLM)
FITTS_A, FITTS_B = 0.20, 0.12   # s y s/bit, formulación Shannon, rango típico con ratón
TOUCH_EXTRA = 0.10    # levantar y bajar el dedo
SCROLL_STEP = 0.75    # fracción de pantalla por gesto o giro de rueda
SCROLL_T = {"desktop": 0.45, "mobile": 0.60}   # s por gesto
REORIENT = 0.40       # reubicarse después de desplazar
RESPONSE = 0.80       # respuesta del sistema al navegar o abrir un modal
PERSONAS = {
    "experto":  {"wpm": 350, "m": 0.7},
    "promedio": {"wpm": 230, "m": 1.0},
    "novato":   {"wpm": 160, "m": 1.5},
}
VIEWPORTS = {"desktop": (1440, 900, 0), "mobile": (390, 844, 64)}  # ancho, alto, barra inferior

def fitts(d, w):
    return FITTS_A + FITTS_B * math.log2(d / max(w, 1) + 1)

def run_task(pg, task, device, persona):
    vw, vh, bottom = VIEWPORTS[device]
    p = PERSONAS[persona]
    t = 0.0
    log, clicks, words, swipes, travel = [], 0, 0, 0, 0.0
    cursor = (vw / 2, vh / 2)
    scroll = 0.0
    status = "completada"
    current = None

    def goto(page):
        nonlocal scroll, current
        pg.goto(f"file://{SRC}/{page}"); pg.wait_for_timeout(250)
        pg.evaluate("window.scrollTo(0,0)"); scroll = 0.0; current = page

    def rect(sel):
        r = pg.evaluate("""(s)=>{const e=document.querySelector(s); if(!e) return null;
            const b=e.getBoundingClientRect(); return {x:b.left, y:b.top+window.scrollY, w:b.width, h:b.height, text:(e.innerText||'').trim()}}""", sel)
        if r is None:
            raise RuntimeError(f"selector no encontrado: {sel} en {current}")
        return r

    def ensure_visible(r):
        nonlocal t, scroll, swipes
        top, bot = r["y"], r["y"] + min(r["h"], vh * 0.6)
        view_top, view_bot = scroll + (64 if device == "desktop" else 60), scroll + vh - bottom
        if top >= view_top and bot <= view_bot:
            return 0
        target = max(0, top - vh * 0.25)
        n = math.ceil(abs(target - scroll) / (vh * SCROLL_STEP))
        scroll = target
        pg.evaluate(f"window.scrollTo(0,{target})")
        cost = n * SCROLL_T[device] + REORIENT
        t += cost; swipes += n
        log.append(f"desplaza {n} pantalla(s) +{cost:.2f}s")
        return n

    for op in task["ops"]:
        kind = op[0]
        if kind == "page":
            goto(op[1]); t += RESPONSE
            t += M * p["m"]; log.append(f"llega a {op[1]} y se orienta +{RESPONSE + M*p['m']:.2f}s")
        elif kind == "read":
            for sel in op[1]:
                r = rect(sel); ensure_visible(r)
                n = len(r["text"].split()); words += n
                dt = n / p["wpm"] * 60; t += dt
                log.append(f"lee {n} palabras ({op[2]}) +{dt:.2f}s")
        elif kind == "think":
            dt = M * p["m"]; t += dt; log.append(f"decide: {op[1]} +{dt:.2f}s")
        elif kind in ("click", "clickfail"):
            r = rect(op[1]); ensure_visible(r)
            cx, cy = r["x"] + r["w"] / 2, r["y"] - scroll + r["h"] / 2
            d = math.dist(cursor, (cx, cy)); travel += d
            dt = fitts(d, min(r["w"], r["h"])) + K + (TOUCH_EXTRA if device == "mobile" else 0)
            t += dt; clicks += 1; cursor = (cx, cy)
            log.append(f"{'toca' if device=='mobile' else 'clic'} en {op[2]} ({r['w']:.0f}x{r['h']:.0f}px, {d:.0f}px) +{dt:.2f}s")
            if kind == "clickfail":
                t += M * p["m"]; status = "fallida"
                log.append(f"FALLA: {op[3]} +{M*p['m']:.2f}s")
                break
        elif kind == "modal":
            # Modal de confirmación centrado: lee título y consecuencia (~18 palabras), decide, confirma.
            t += RESPONSE + 18 / p["wpm"] * 60 + M * p["m"]
            mx, my = vw / 2 + (60 if device == "desktop" else 0), vh / 2 + 80
            d = math.dist(cursor, (mx, my)); travel += d
            t += fitts(d, 40) + K; clicks += 1; words += 18; cursor = (mx, my)
            log.append(f"confirma en modal ({op[1]})")
    return {"tiempo_s": round(t, 1), "clics": clicks, "palabras": words, "desplazamientos": swipes,
            "recorrido_px": round(travel), "estado": status, "pasos": log}

TASKS = json.load(open(sys.argv[4]))
results = {"version": TAG, "parametros": {"K": K, "M": M, "fitts": [FITTS_A, FITTS_B], "personas": PERSONAS}, "tareas": []}
with sync_playwright() as pw:
    chrome = os.environ.get("CHROME_PATH")  # opcional: ruta a un Chrome instalado
    b = pw.chromium.launch(executable_path=chrome, args=["--no-sandbox"]) if chrome else pw.chromium.launch()
    for device, (w, h, _) in VIEWPORTS.items():
        pg = b.new_page(viewport={"width": w, "height": h})
        for task in TASKS:
            row = {"id": task["id"], "nombre": task["nombre"], "dispositivo": device, "personas": {}}
            for persona in PERSONAS:
                row["personas"][persona] = run_task(pg, task, device, persona)
            results["tareas"].append(row)
            r = row["personas"]["promedio"]
            print(f"{TAG:7s} {device:7s} {task['id']} {r['estado']:10s} {r['tiempo_s']:5.1f}s  clics {r['clics']}  palabras {r['palabras']:3d}  desplaz {r['desplazamientos']}")
        pg.close()
    b.close()
json.dump(results, open(OUT, "w"), ensure_ascii=False, indent=2)
