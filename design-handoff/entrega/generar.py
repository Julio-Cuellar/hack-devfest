"""Genera el material de entrega de Bóveda PyME desde una demo ya levantada.

Uso:
  python3 design-handoff/entrega/generar.py --base http://localhost:4173 --out DIR [--url https://...] [--sha abc1234]

Produce en DIR:
  portada-1120x560.png, orden-A-escritorio.png, orden-A-caracter.png,
  orden-B-simulacion.png, recorrido-30s.mp4 (si hay ffmpeg) o recorrido.webm,
  qr.png y qr.svg (solo con --url), manifiesto.txt
"""
import argparse
import datetime as dt
import shutil
import subprocess
import sys
from pathlib import Path

AQUI = Path(__file__).resolve().parent
sys.path.insert(0, str(AQUI / "captura"))
from recorrido import grabar, lanzar  # noqa: E402


def portada(out: Path) -> Path:
    from playwright.sync_api import sync_playwright
    destino = out / "portada-1120x560.png"
    with sync_playwright() as p:
        b = lanzar(p)
        pg = b.new_page(viewport={"width": 560, "height": 280}, device_scale_factor=2)
        pg.goto((AQUI / "portada.html").as_uri()); pg.wait_for_timeout(500)
        pg.locator(".cover").screenshot(path=str(destino))
        b.close()
    return destino


def video_mp4(webm: Path) -> Path:
    if not shutil.which("ffmpeg"):
        print("Aviso: no hay ffmpeg; se conserva recorrido.webm")
        return webm
    mp4 = webm.with_name("recorrido-30s.mp4")
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", str(webm), "-c:v", "libx264",
                    "-preset", "veryfast", "-crf", "23", "-pix_fmt", "yuv420p", "-movflags", "+faststart",
                    str(mp4)], check=True)
    webm.unlink()
    return mp4


def qr(url: str, out: Path) -> list[Path]:
    if not url.startswith("https://"):
        sys.exit(f"La URL del QR debe empezar con https:// (recibida: {url})")
    import segno
    code = segno.make(url, error="m")
    png, svg = out / "qr.png", out / "qr.svg"
    code.save(png, scale=16, border=4)
    code.save(svg, scale=16, border=4)
    try:  # comprobación local: el QR se lee y apunta a la URL exacta
        import cv2
        leido, _, _ = cv2.QRCodeDetector().detectAndDecode(cv2.imread(str(png)))
        estado = "ok" if leido == url else f"NO COINCIDE: {leido!r}"
        print(f"QR decodificado localmente: {estado}")
        if leido != url:
            sys.exit(1)
    except ImportError:
        print("Aviso: sin opencv-python no se decodificó el QR localmente")
    return [png, svg]


def main() -> None:
    a = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    a.add_argument("--base", required=True, help="URL de la demo levantada, p. ej. http://localhost:4173")
    a.add_argument("--out", required=True, type=Path)
    a.add_argument("--url", help="URL HTTPS final para el QR")
    a.add_argument("--sha", default="sin-sha", help="Versión de la app, solo para el manifiesto")
    args = a.parse_args()
    out = args.out.resolve()
    out.mkdir(parents=True, exist_ok=True)

    hechos = [portada(out)]
    webm = grabar(args.base, out)
    hechos += [out / "orden-A-escritorio.png", out / "orden-A-caracter.png", out / "orden-B-simulacion.png"]
    hechos.append(video_mp4(webm))
    if args.url:
        hechos += qr(args.url, out)

    lineas = [f"Bóveda PyME, material de entrega",
              f"Versión de la app: {args.sha}",
              f"Demo usada: {args.base}",
              f"URL del QR: {args.url or 'sin URL todavía'}",
              f"Generado: {dt.datetime.now().astimezone().isoformat(timespec='seconds')}", ""]
    lineas += [f"{p.name}\t{p.stat().st_size} bytes" for p in hechos]
    (out / "manifiesto.txt").write_text("\n".join(lineas) + "\n", encoding="utf-8")
    print("\n".join(lineas))
    print(f"\nSalida: {out}")


if __name__ == "__main__":
    main()
