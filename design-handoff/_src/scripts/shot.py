import sys, asyncio
from playwright.sync_api import sync_playwright
# uso: shot.py url out.png width [height] [fullpage]
url, out, w = sys.argv[1], sys.argv[2], int(sys.argv[3])
h = int(sys.argv[4]) if len(sys.argv) > 4 else 900
full = len(sys.argv) > 5 and sys.argv[5] == "full"
with sync_playwright() as p:
    b = p.chromium.launch(executable_path="/usr/bin/google-chrome", args=["--no-sandbox"])
    pg = b.new_page(viewport={"width": w, "height": h}, device_scale_factor=2 if w < 800 else 1)
    pg.goto(url); pg.wait_for_timeout(400)
    sw = pg.evaluate("document.documentElement.scrollWidth")
    print("scrollWidth", sw, "viewport", w, "OVERFLOW" if sw > w else "ok")
    pg.screenshot(path=out, full_page=full)
    b.close()
