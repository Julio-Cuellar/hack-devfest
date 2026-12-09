"""Recorrido de 30 s de Bóveda PyME: landing, orden A bloqueada, orden B con revisión simulada.
Uso: python3 recorrido.py URL_BASE carpeta_salida"""
import os, sys
from playwright.sync_api import sync_playwright
BASE, OUT = sys.argv[1].rstrip('/'), sys.argv[2]
W, H = 1280, 720
with sync_playwright() as p:
    chrome = os.environ.get("CHROME_PATH")  # opcional
    b = p.chromium.launch(executable_path=chrome, args=["--no-sandbox"]) if chrome else p.chromium.launch()
    ctx = b.new_context(viewport={"width": W, "height": H}, record_video_dir=OUT, record_video_size={"width": W, "height": H})
    pg = ctx.new_page()
    pause = lambda ms: pg.wait_for_timeout(ms)
    # 0-4 s: landing
    pg.goto(BASE + "/#/"); pause(3500)
    pg.get_by_role("link", name="Abrir demo").first.click(); pause(700)
    # Entrar como Dueño
    pg.get_by_label("Dueño").check(); pg.fill("#code", "demo"); pause(500)
    pg.get_by_role("button", name="Entrar").click(); pause(2000)
    # Orden A: fila bloqueada
    row = pg.locator("tr, li, article").filter(has_text="Bloqueada").first
    row.get_by_role("link", name="Ver detalle").first.click(); pause(1200)
    pg.screenshot(path=f"{OUT}/orden-A-escritorio.png", full_page=True)
    # Desplazar a la comparación con el carácter alterado
    cmp = pg.get_by_text("caracteres no coinciden").first
    cmp.scroll_into_view_if_needed(); pause(500)
    box = cmp.bounding_box()
    pg.screenshot(path=f"{OUT}/orden-A-caracter.png")
    pause(5500)
    # Orden B
    pg.goto(BASE + "/#/app"); pause(1500)
    pg.locator("details.mock-panel summary").click(); pause(400)
    pg.select_option("#mock-outcome", "ok"); pause(400)
    pg.locator("details.mock-panel summary").click()
    pg.evaluate("window.scrollTo(0,0)"); pause(800)
    rowb = pg.locator("tr, li, article").filter(has_text="Pendiente").first
    rowb.get_by_role("link", name="Ver detalle").first.click(); pause(2500)
    pg.get_by_role("button", name="Solicitar revisión").first.click(); pause(1200)
    sim = pg.get_by_text("Revisión solicitada (simulación)").first
    sim.scroll_into_view_if_needed(); pause(300)
    pg.screenshot(path=f"{OUT}/orden-B-simulacion.png")
    pause(5000)
    video = pg.video.path()
    ctx.close(); b.close()
    print("video", video)
