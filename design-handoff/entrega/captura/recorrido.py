"""Recorrido de Bóveda PyME: landing, orden A bloqueada y orden B con revisión simulada.

Uso directo:  python3 recorrido.py URL_BASE CARPETA_SALIDA
Uso normal:   lo llama ../generar.py (ver ENTREGA.md).

Genera en CARPETA_SALIDA:
  orden-A-escritorio.png  orden-A-caracter.png  orden-B-simulacion.png  recorrido.webm
"""
import os
import sys
from pathlib import Path

W, H = 1280, 720


def lanzar(p):
    chrome = os.environ.get("CHROME_PATH")  # opcional: Chrome ya instalado
    if chrome:
        return p.chromium.launch(executable_path=chrome, args=["--no-sandbox"])
    return p.chromium.launch()


def grabar(base: str, out: Path) -> Path:
    from playwright.sync_api import sync_playwright

    base = base.rstrip("/")
    out.mkdir(parents=True, exist_ok=True)
    tmp_video = out / "_video"
    with sync_playwright() as p:
        b = lanzar(p)
        ctx = b.new_context(viewport={"width": W, "height": H}, locale="es-MX",
                            timezone_id="America/Mexico_City",
                            record_video_dir=str(tmp_video), record_video_size={"width": W, "height": H})
        pg = ctx.new_page()
        pause = pg.wait_for_timeout

        # 0 a 4 s: landing
        pg.goto(base + "/#/"); pause(3500)
        pg.get_by_role("link", name="Abrir demo").first.click(); pause(700)

        # Entrar como Dueño con el código del mock
        pg.get_by_label("Dueño").check(); pg.fill("#code", "demo"); pause(500)
        pg.get_by_role("button", name="Entrar").click(); pause(2000)

        # Orden A: bloqueada
        pg.locator("tr, li, article").filter(has_text="Bloqueada").first \
          .get_by_role("link", name="Ver detalle").first.click(); pause(1200)
        pg.screenshot(path=str(out / "orden-A-escritorio.png"), full_page=True)
        pg.get_by_text("caracteres no coinciden").first.scroll_into_view_if_needed(); pause(500)
        pg.screenshot(path=str(out / "orden-A-caracter.png"))
        pause(5500)

        # Orden B: elegir resultado simulado y solicitar revisión
        pg.goto(base + "/#/app"); pause(1500)
        pg.locator("details.mock-panel summary").click(); pause(400)
        pg.select_option("#mock-outcome", "ok"); pause(400)
        pg.locator("details.mock-panel summary").click()
        pg.evaluate("window.scrollTo(0,0)"); pause(800)
        pg.locator("tr, li, article").filter(has_text="Pendiente").first \
          .get_by_role("link", name="Ver detalle").first.click(); pause(2500)
        pg.get_by_role("button", name="Solicitar revisión").first.click(); pause(1200)
        pg.get_by_text("Revisión solicitada (simulación)").first.scroll_into_view_if_needed(); pause(300)
        pg.screenshot(path=str(out / "orden-B-simulacion.png"))
        pause(5000)

        video = Path(pg.video.path())
        ctx.close(); b.close()

    final = out / "recorrido.webm"
    video.replace(final)
    tmp_video.rmdir()
    return final


if __name__ == "__main__":
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    print(grabar(sys.argv[1], Path(sys.argv[2])))
