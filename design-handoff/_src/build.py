"""Ensambla los mockups de pago a partir del shell del dashboard. Uso: python3 build.py"""
head = open('_shell_head.html').read()
tail = open('_shell_tail.html').read()
def page(body, title, pid, out):
    h = head.replace('<title>Resumen | Bóveda PyME</title>', f'<title>{title} | Bóveda PyME</title>')
    h = h.replace('<li><a href="#" aria-current="page"><i data-i="resumen"></i>', '<li><a href="#"><i data-i="resumen"></i>')
    h = h.replace('<li><a href="#"><i data-i="pagos"></i>', '<li><a href="#" aria-current="page"><i data-i="pagos"></i>')
    h = h.replace('<h1 class="bp-topbar__title">Resumen</h1>',
        f'<nav class="bp-topbar__crumbs" aria-label="Ruta"><a href="#">Pagos</a><span aria-hidden="true">/</span><h1 class="bp-topbar__title" aria-current="page">{pid}</h1></nav>')
    t = tail.replace('<a href="#" aria-current="page"><i data-i="resumen"></i>', '<a href="#"><i data-i="resumen"></i>')
    t = t.replace('<a href="#"><i data-i="pagos"></i>', '<a href="#" aria-current="page"><i data-i="pagos"></i>')
    t = t.replace('<script src="icons.js"></script>', '<script src="compare.js"></script>\n<script src="icons.js"></script>')
    open(out, 'w').write(h + body + t)
page(open('_bloqueado.body.html').read(), 'Pago bloqueado PAG-0142', 'PAG-0142', 'pago-bloqueado.html')
page(open('_validado.body.html').read(), 'Pago validado PAG-0140', 'PAG-0140', 'pago-validado.html')
print('ok')
