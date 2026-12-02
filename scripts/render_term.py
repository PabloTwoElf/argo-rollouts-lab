"""Renderiza un archivo de texto (salida de terminal) como captura PNG estilo terminal.
Uso: python render_term.py entrada.txt salida.png "titulo de ventana" """
import sys, html
from pathlib import Path
from playwright.sync_api import sync_playwright

src, out, title = sys.argv[1], sys.argv[2], sys.argv[3]
text = Path(src).read_text(encoding="utf-8", errors="replace")
page = f"""<html><body style="margin:0;background:#0c0c0c">
<div style="width:1100px;font-family:Consolas,'Cascadia Mono',monospace">
<div style="background:#2b2b2b;color:#ddd;padding:6px 12px;font-size:14px">{html.escape(title)}</div>
<pre style="margin:0;padding:12px;color:#cccccc;font-size:15px;line-height:1.35">{html.escape(text)}</pre></div></body></html>"""
with sync_playwright() as p:
    b = p.chromium.launch()
    pg = b.new_page(viewport={"width": 1100, "height": 200})
    pg.set_content(page)
    pg.locator("div").first.screenshot(path=out)
    b.close()
