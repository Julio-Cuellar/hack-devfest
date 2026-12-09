"""Íconos originales de Bóveda PyME. Rejilla 24px, trazo 1.75, extremos redondeados.
Genera: assets/icons/*.svg, components/Icon.tsx, _src/icons.js (para los mockups)."""
import json, sys
OUT = sys.argv[1]

C = lambda cx, cy, r: f'<circle cx="{cx}" cy="{cy}" r="{r}"/>'
R = lambda x, y, w, h, rx=2: f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{rx}"/>'
P = lambda d: f'<path d="{d}"/>'

ICONS = {
    "resumen": R(4, 4, 7, 7, 1.5) + R(13, 4, 7, 4, 1.5) + R(13, 10, 7, 10, 1.5) + R(4, 13, 7, 7, 1.5),
    "pagos": R(3, 6, 18, 12, 2) + P("M3 10h18M7 14.5h4"),
    "proveedores": P("M4 20V7.5L12 4l8 3.5V20M3 20h18M9.5 20v-4.5h5V20M8 10h2M14 10h2"),
    "alertas": P("M12 4.5 20.5 19h-17L12 4.5ZM12 10v4M12 16.6v.1"),
    "auditoria": P("M5 6h10M5 10.5h8M5 15h4") + C(17, 16, 4) + P("M17 14.2V16l1.3 1"),
    "tangem": R(3, 6, 18, 12, 2) + R(6, 9.5, 4.5, 4, 1),
    "ajustes": P("M4 7h9M17 7h3M4 17h3M11 17h9") + C(15, 7, 2) + C(9, 17, 2),
    "check": P("M5 12.5 10 17.5 19 7"),
    "validado": C(12, 12, 9) + P("M8.2 12.3l2.6 2.6 5-5.2"),
    "bloqueado": C(12, 12, 9) + P("M5.7 5.7l12.6 12.6"),
    "candado": R(5, 11, 14, 9, 2) + P("M8 11V8a4 4 0 0 1 8 0v3M12 14.5v2"),
    "info": C(12, 12, 9) + P("M12 11v5M12 8v.1"),
    "pendiente": C(12, 12, 9) + P("M12 7.5V12l3 2"),
    "buscar": C(11, 11, 6.5) + P("M20 20l-4.4-4.4"),
    "menu": P("M4 7h16M4 12h16M4 17h16"),
    "cerrar": P("M6 6l12 12M18 6 6 18"),
    "copiar": R(9, 9, 11, 11, 2) + P("M5 15V6a1 1 0 0 1 1-1h9"),
    "chevron": P("M9.5 6l6 6-6 6"),
    "usuario": C(12, 8, 4) + P("M4.5 20c1.4-3.3 4.3-5 7.5-5s6.1 1.7 7.5 5"),
    "comparar": P("M8 4 4 8l4 4M4 8h12M16 12l4 4-4 4M20 16H8"),
    "salir": P("M14 4h5v16h-5M10 8l-4 4 4 4M6 12h10"),
    "telefono": P("M6.5 4h3l1.5 4-2 1.2a10 10 0 0 0 5.8 5.8L16 13l4 1.5v3A2.5 2.5 0 0 1 17.5 20 14 14 0 0 1 4 6.5 2.5 2.5 0 0 1 6.5 4Z"),
    "bandera": P("M5 21V4M5 4h11l-2 4 2 4H5"),
    "boveda": R(3.5, 3.5, 17, 17, 3.5) + C(12, 12, 4.5) + P("M16.5 12h2"),
}

def svg(inner):
    return ('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" width="24" height="24" fill="none" '
            'stroke="currentColor" stroke-width="1.75" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">'
            + inner + '</svg>\n')

for k, v in ICONS.items():
    open(f"{OUT}/assets/icons/{k}.svg", "w").write(svg(v))

open(f"{OUT}/_src/icons.js", "w").write(
    "window.BP_ICONS=" + json.dumps(ICONS) + ";\n"
    "document.querySelectorAll('[data-i]').forEach(function(el){var n=el.getAttribute('data-i');"
    "el.outerHTML='<svg viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"1.75\" stroke-linecap=\"round\" stroke-linejoin=\"round\" aria-hidden=\"true\" focusable=\"false\">'+window.BP_ICONS[n]+'</svg>';});\n")

# Componente React: convierte atributos a JSX (stroke-width ya no aparece en los internos).
def jsx(inner):
    return inner.replace('"/>', '" />')

entries = ",\n".join(f'  {k}: <>{jsx(v)}</>' for k, v in ICONS.items())
tsx = f'''import type {{ SVGProps, ReactElement }} from "react";

/* Íconos originales de Bóveda PyME (rejilla 24px, trazo 1.75). Sin dependencias externas. */
const paths = {{
{entries},
}} satisfies Record<string, ReactElement>;

export type IconName = keyof typeof paths;

export interface IconProps extends Omit<SVGProps<SVGSVGElement>, "name"> {{
  name: IconName;
  /** Tamaño en px. Por defecto 20. */
  size?: number;
  /** Texto para lectores de pantalla. Si se omite, el ícono es decorativo. */
  label?: string;
}}

export function Icon({{ name, size = 20, label, ...rest }}: IconProps) {{
  return (
    <svg
      viewBox="0 0 24 24"
      width={{size}}
      height={{size}}
      fill="none"
      stroke="currentColor"
      strokeWidth={{1.75}}
      strokeLinecap="round"
      strokeLinejoin="round"
      role={{label ? "img" : undefined}}
      aria-label={{label}}
      aria-hidden={{label ? undefined : true}}
      focusable="false"
      {{...rest}}
    >
      {{paths[name]}}
    </svg>
  );
}}
'''
open(f"{OUT}/components/Icon.tsx", "w").write(tsx)
print(len(ICONS), "íconos")
