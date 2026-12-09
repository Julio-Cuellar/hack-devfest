import re, json, sys
css = open(sys.argv[1]).read()
root = css.split(':root {',1)[1].split('\n}',1)[0]
pairs = re.findall(r'--bp-([a-z0-9-]+):\s*([^;]+);', root)
raw = {k: v.strip() for k, v in pairs}
def resolve(v, depth=0):
    m = re.fullmatch(r'var\(--bp-([a-z0-9-]+)\)', v)
    return resolve(raw[m.group(1)], depth+1) if m and depth < 5 else v
groups = [("fontSize", r'^text-(xs|sm|md|lg|xl|2xl|3xl|4xl)$'), ("borderWidth", r'^border-width'), ("color", r'^(tinta|laton|acero|exito|alerta|error|info)-'),
          ("semantic", r'^(bg|text|border|primary|focus|status)-?'), ("font", r'^font-'), ("fontWeight", r'^weight-'), ("lineHeight", r'^leading-'),
          ("letterSpacing", r'^tracking-'), ("space", r'^space-'), ("radius", r'^radius-'),
          ("shadow", r'^shadow-'), ("motion", r'^(duration|ease)-'), ("layout", r'^(sidebar|topbar|content|control|touch)-'), ("zIndex", r'^z-')]
out = {"$meta": {"name": "Bóveda PyME tokens", "version": "1.0.0", "source": "tokens.css", "cssPrefix": "--bp-",
                 "breakpoints": {"sm": 390, "md": 768, "lg": 1024, "xl": 1440}}}
for k, v in raw.items():
    for g, rx in groups:
        if re.search(rx, k):
            entry = {"value": resolve(v), "css": f"var(--bp-{k})"}
            if v.startswith("var("): entry["alias"] = v[4:-1]
            out.setdefault(g, {})[k] = entry
            break
    else:
        out.setdefault("other", {})[k] = {"value": v, "css": f"var(--bp-{k})"}
json.dump(out, open(sys.argv[2], 'w'), ensure_ascii=False, indent=2)
print({g: len(v) for g, v in out.items() if g != "$meta"})
