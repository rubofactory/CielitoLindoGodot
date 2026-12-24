"""Genera un PDF con todo el tutorial de docs/tutorial.

Une README.md, los capítulos (en el orden en que los enlaza README.md) y el glosario en un solo HTML, con portada,
saltos de página, enlaces internos entre capítulos, código coloreado y diagramas mermaid, y lo imprime a PDF con
Chrome o Edge en modo headless. Solo usa la biblioteca estándar de Python.

Uso (desde la raíz del proyecto):
    python -I .claude/skills/documentar-juego/scripts/generar_pdf.py [carpeta] [--salida ruta.pdf] [--html ruta.html]

Por defecto lee docs/tutorial y escribe docs/tutorial-cielito-lindo.pdf. Los diagramas mermaid se dibujan con
mermaid.js desde jsdelivr; sin red, el PDF los muestra como texto.
"""

import argparse
import datetime
import html
import os
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

# ---------------------------------------------------------------- Inline

ENLACE = re.compile(r"\[([^\]]+)\]\(([^)\s]+)\)")


def destino(url: str, capitulos: set) -> str | None:
    """Ancla interna para un enlace a otro .md del tutorial; None si no lo es."""
    if url.startswith(("http://", "https://", "mailto:")):
        return url
    ruta, _, ancla = url.partition("#")
    if ruta == "" and ancla:
        return "#" + ancla
    nombre = Path(ruta).name
    if nombre.endswith(".md") and Path(nombre).stem in capitulos and "/" not in ruta:
        return "#cap-" + Path(nombre).stem
    return None


def inline(texto: str, capitulos: set) -> str:
    codigos = []

    def guarda_codigo(m):
        codigos.append("<code>" + html.escape(m.group(1)) + "</code>")
        return "\x00%d\x00" % (len(codigos) - 1)

    texto = re.sub(r"`([^`]+)`", guarda_codigo, texto)
    enlaces = []

    def guarda_enlace(m):
        etiqueta, url = m.group(1), m.group(2)
        d = destino(url, capitulos)
        interior = formato(html.escape(etiqueta))
        if d is None:  # enlace a un fichero del proyecto: en el PDF solo se ve el nombre
            enlaces.append('<span class="ref">%s</span>' % interior)
        else:
            enlaces.append('<a href="%s">%s</a>' % (html.escape(d, quote=True), interior))
        return "\x01%d\x01" % (len(enlaces) - 1)

    texto = ENLACE.sub(guarda_enlace, texto)
    texto = formato(html.escape(texto, quote=False))
    texto = re.sub(r"\x01(\d+)\x01", lambda m: enlaces[int(m.group(1))], texto)
    texto = re.sub(r"\x00(\d+)\x00", lambda m: codigos[int(m.group(1))], texto)
    return texto


def formato(t: str) -> str:
    t = re.sub(r"\*\*(.+?)\*\*", r"<strong>\1</strong>", t)
    t = re.sub(r"(?<![\w*])\*(?!\s)(.+?)(?<!\s)\*(?![\w*])", r"<em>\1</em>", t)
    return t


# ---------------------------------------------------------------- Código

PALABRAS_GD = set("""and as assert await break breakpoint class class_name const continue elif else enum extends for func
if in is match not or pass preload return self signal static super var void while true false null PI TAU INF NAN
""".split())
TOKEN_GD = re.compile(r'(?P<com>#.*)|(?P<cad>"(?:\\.|[^"\\])*"|\'(?:\\.|[^\'\\])*\')|(?P<ano>@\w+)'
                      r'|(?P<num>\b\d+(?:\.\d+)?\b)|(?P<pal>\b[A-Za-z_]\w*\b)')


def colorea(codigo: str, lenguaje: str) -> str:
    if lenguaje not in ("gdscript", "gd", "python", "ini"):
        return html.escape(codigo)
    salida, pos = [], 0
    patron = TOKEN_GD if lenguaje != "ini" else re.compile(r"(?P<com>[;#].*)|(?P<cad>\"[^\"]*\")|(?P<num>\b\d+(?:\.\d+)?\b)")
    for m in patron.finditer(codigo):
        salida.append(html.escape(codigo[pos:m.start()]))
        tipo, valor = m.lastgroup, m.group(0)
        if tipo == "pal" and valor not in PALABRAS_GD:
            salida.append(html.escape(valor))
        else:
            salida.append('<span class="t-%s">%s</span>' % (tipo, html.escape(valor)))
        pos = m.end()
    salida.append(html.escape(codigo[pos:]))
    return "".join(salida)


# ---------------------------------------------------------------- Bloques

MARCA_LISTA = re.compile(r"^(\s*)([-*]|\d+\.)\s+(.*)$")
FUENTE = re.compile(r"^\s*<!--\s*fuente:\s*(.+?)\s*-->\s*$")


def sangria(linea: str) -> int:
    return len(linea) - len(linea.lstrip(" "))


def empieza_bloque(linea: str) -> bool:
    s = linea.strip()
    return (s.startswith(("#", "```", ">", "|", "<!--")) or MARCA_LISTA.match(linea) is not None
            or re.fullmatch(r"-{3,}", s) is not None)


def bloques(lineas: list, capitulos: set) -> str:
    out, i = [], 0
    while i < len(lineas):
        linea = lineas[i]
        s = linea.strip()
        if s == "":
            i += 1
            continue
        m = FUENTE.match(linea)
        if m:
            out.append('<div class="fuente">%s</div>' % html.escape(m.group(1)))
            i += 1
            continue
        if s.startswith("<!--"):
            while i < len(lineas) and "-->" not in lineas[i]:
                i += 1
            i += 1
            continue
        if s.startswith("```"):
            lenguaje = s[3:].strip().lower()
            base = sangria(linea)
            i += 1
            codigo = []
            while i < len(lineas) and not lineas[i].strip().startswith("```"):
                codigo.append(lineas[i][base:] if lineas[i][:base].strip() == "" else lineas[i].lstrip())
                i += 1
            i += 1
            texto = "\n".join(codigo).replace("\t", "    ")
            if lenguaje == "mermaid":
                out.append('<div class="diagrama"><pre class="mermaid">%s</pre></div>' % html.escape(texto))
            else:
                out.append('<pre class="codigo"><code>%s</code></pre>' % colorea(texto, lenguaje))
            continue
        m = re.match(r"^(#{1,6})\s+(.*)$", s)
        if m:
            nivel = len(m.group(1))
            out.append("<h%d>%s</h%d>" % (nivel, inline(m.group(2), capitulos), nivel))
            i += 1
            continue
        if re.fullmatch(r"-{3,}", s):
            out.append("<hr>")
            i += 1
            continue
        if s.startswith(">"):
            cita = []
            while i < len(lineas) and lineas[i].strip().startswith(">"):
                cita.append(re.sub(r"^\s*>\s?", "", lineas[i]))
                i += 1
            out.append("<blockquote>%s</blockquote>" % bloques(cita, capitulos))
            continue
        if s.startswith("|") and i + 1 < len(lineas) and re.fullmatch(r"\|?\s*:?-+:?\s*(\|\s*:?-+:?\s*)*\|?", lineas[i + 1].strip()):
            celdas = lambda l: [c.strip() for c in l.strip().strip("|").split("|")]
            cabecera = celdas(linea)
            i += 2
            filas = []
            while i < len(lineas) and lineas[i].strip().startswith("|"):
                filas.append(celdas(lineas[i]))
                i += 1
            t = ["<table><thead><tr>"] + ["<th>%s</th>" % inline(c, capitulos) for c in cabecera] + ["</tr></thead><tbody>"]
            for f in filas:
                t.append("<tr>" + "".join("<td>%s</td>" % inline(c, capitulos) for c in f) + "</tr>")
            t.append("</tbody></table>")
            out.append("".join(t))
            continue
        m = MARCA_LISTA.match(linea)
        if m:
            html_lista, i = lista(lineas, i, capitulos)
            out.append(html_lista)
            continue
        parrafo = [s]
        i += 1
        while i < len(lineas) and lineas[i].strip() != "" and not empieza_bloque(lineas[i]):
            parrafo.append(lineas[i].strip())
            i += 1
        out.append("<p>%s</p>" % inline(" ".join(parrafo), capitulos))
    return "\n".join(out)


def lista(lineas: list, i: int, capitulos: set):
    m = MARCA_LISTA.match(lineas[i])
    base = len(m.group(1))
    ordenada = m.group(2)[0].isdigit()
    inicio = int(m.group(2)[:-1]) if ordenada else 1
    items = []
    while i < len(lineas):
        m = MARCA_LISTA.match(lineas[i])
        if not m or len(m.group(1)) != base or m.group(2)[0].isdigit() != ordenada:
            break
        ancho = len(lineas[i]) - len(m.group(3))  # sangría del contenido del elemento
        contenido = [m.group(3)]
        i += 1
        en_codigo = False
        while i < len(lineas):
            l = lineas[i]
            if l.strip().startswith("```"):
                if not en_codigo and sangria(l) <= base:
                    break
                en_codigo = not en_codigo
                contenido.append(l[ancho:] if sangria(l) >= ancho else l.lstrip())
                i += 1
                continue
            if en_codigo:
                contenido.append(l[ancho:] if l[:ancho].strip() == "" else l.lstrip())
                i += 1
                continue
            if l.strip() == "":
                # el elemento sigue si lo siguiente no vacío está sangrado
                j = i
                while j < len(lineas) and lineas[j].strip() == "":
                    j += 1
                if j < len(lineas) and sangria(lineas[j]) > base:
                    contenido.extend([""] * (j - i))
                    i = j
                    continue
                break
            if sangria(l) > base:
                contenido.append(l[ancho:] if sangria(l) >= ancho else l.lstrip())
                i += 1
                continue
            if not empieza_bloque(l) and contenido[-1].strip() != "":
                contenido.append(l.strip())  # continuación perezosa del párrafo
                i += 1
                continue
            break
        interior = bloques(contenido, capitulos)
        if interior.count("<p>") == 1 and interior.startswith("<p>"):
            interior = interior.replace("<p>", "", 1).replace("</p>", "", 1)
        items.append("<li>%s</li>" % interior)
    etiqueta = "ol" if ordenada else "ul"
    attr = ' start="%d"' % inicio if ordenada and inicio != 1 else ""
    return "<%s%s>%s</%s>" % (etiqueta, attr, "".join(items), etiqueta), i


# ---------------------------------------------------------------- Documento

CSS = """
@page { size: A4; margin: 20mm 17mm 20mm 17mm;
  @bottom-center { content: counter(page); font: 9pt 'Segoe UI', sans-serif; color: #888; } }
@page :first { @bottom-center { content: none; } }
body { font: 10.5pt/1.5 'Segoe UI', 'Helvetica Neue', Arial, sans-serif; color: #222; }
.portada { height: 250mm; display: flex; flex-direction: column; justify-content: center; text-align: center; }
.portada h1 { font-size: 30pt; border: none; margin: 0 0 8mm; color: #7a1f1f; }
.portada .sub { font-size: 14pt; color: #555; }
.portada .fecha { margin-top: 20mm; color: #888; }
section.capitulo { break-before: page; }
h1 { font-size: 21pt; color: #7a1f1f; border-bottom: 2px solid #7a1f1f; padding-bottom: 2mm; margin-top: 0; }
h2 { font-size: 15pt; color: #333; margin-top: 7mm; border-bottom: 1px solid #ddd; }
h3 { font-size: 12.5pt; margin-top: 5mm; }
h2, h3, h4 { break-after: avoid; }
p, li { orphans: 3; widows: 3; }
a { color: #1a56a0; text-decoration: none; }
.ref { color: #555; font-style: italic; }
code { font: 9pt Consolas, 'Cascadia Mono', monospace; background: #f3f0ea; padding: 0 2px; border-radius: 2px; }
pre.codigo { background: #f7f5f0; border: 1px solid #e2ddd2; border-left: 3px solid #b8860b; padding: 2.5mm 3mm;
  white-space: pre-wrap; word-break: break-word; font: 8.6pt/1.4 Consolas, 'Cascadia Mono', monospace; }
pre.codigo code { background: none; padding: 0; font: inherit; }
.fuente { font: 8pt Consolas, monospace; color: #8a7a55; margin: 3mm 0 -2.5mm; break-after: avoid; }
.fuente::before { content: "fuente: "; }
.t-com { color: #6a8a5a; font-style: italic; } .t-cad { color: #a0522d; } .t-pal { color: #7a1f8a; font-weight: 600; }
.t-num { color: #1a56a0; } .t-ano { color: #b8860b; }
blockquote { margin: 4mm 0; padding: 2mm 4mm; background: #f4f7fb; border-left: 3px solid #1a56a0; break-inside: avoid; }
blockquote p { margin: 1.5mm 0; }
table { border-collapse: collapse; width: 100%; margin: 3mm 0; font-size: 9.5pt; }
th, td { border: 1px solid #d8d8d8; padding: 1.2mm 2mm; vertical-align: top; text-align: left; }
th { background: #f0ece4; } tr { break-inside: avoid; }
.diagrama { text-align: center; margin: 4mm 0; break-inside: avoid; }
.diagrama svg { width: 88% !important; max-width: 100% !important; height: auto; max-height: 215mm; }
.diagrama pre.mermaid { font: 8.5pt Consolas, monospace; display: block; white-space: pre-wrap; margin: 0; }
hr { border: none; border-top: 1px solid #ccc; margin: 6mm 0; }
"""


def orden_capitulos(carpeta: Path) -> list:
    readme = (carpeta / "README.md").read_text(encoding="utf-8")
    orden = ["README"]
    for m in ENLACE.finditer(readme):
        url = m.group(2)
        if url.endswith(".md") and "/" not in url and (carpeta / url).exists():
            stem = Path(url).stem
            if stem not in orden:
                orden.append(stem)
    for f in sorted(carpeta.glob("*.md")):  # los que README no enlace, al final
        if f.stem not in orden:
            orden.append(f.stem)
    return orden


def documento(carpeta: Path) -> str:
    orden = orden_capitulos(carpeta)
    capitulos = set(orden)
    titulo = "Tutorial"
    secciones = []
    for stem in orden:
        texto = (carpeta / (stem + ".md")).read_text(encoding="utf-8").replace("\r\n", "\n")
        if stem == "README":
            m = re.search(r"^#\s+(.+)$", texto, re.M)
            titulo = m.group(1) if m else titulo
        secciones.append('<section class="capitulo" id="cap-%s">%s</section>' % (stem, bloques(texto.split("\n"), capitulos)))
    partes = titulo.split(":", 1)
    portada = ('<div class="portada"><h1>%s</h1><div class="sub">%s</div><div class="fecha">%s</div></div>'
               % (html.escape(partes[0]), html.escape(partes[1].strip()) if len(partes) > 1 else "",
                  datetime.date.today().strftime("%d/%m/%Y")))
    return ("<!DOCTYPE html><html lang='es'><head><meta charset='utf-8'><title>%s</title><style>%s</style></head><body>"
            "%s%s<script type='module'>import mermaid from 'https://cdn.jsdelivr.net/npm/mermaid@11/dist/mermaid.esm.min.mjs';"
            "mermaid.initialize({startOnLoad:false, theme:'neutral', flowchart:{htmlLabels:false}});"
            "await mermaid.run({querySelector:'pre.mermaid'});</script></body></html>"
            % (html.escape(titulo), CSS, portada, "\n".join(secciones)))


def navegador() -> str | None:
    candidatos = [shutil.which(n) for n in ("chrome", "google-chrome", "chromium", "msedge", "microsoft-edge")]
    for base in (os.environ.get("PROGRAMFILES", ""), os.environ.get("PROGRAMFILES(X86)", ""), os.environ.get("LOCALAPPDATA", "")):
        if base:
            candidatos += [os.path.join(base, "Google", "Chrome", "Application", "chrome.exe"),
                           os.path.join(base, "Microsoft", "Edge", "Application", "msedge.exe")]
    return next((c for c in candidatos if c and os.path.exists(c)), None)


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("carpeta", nargs="?", default="docs/tutorial")
    ap.add_argument("--salida", default="docs/tutorial-cielito-lindo.pdf")
    ap.add_argument("--html", help="guarda también el HTML intermedio en esta ruta")
    a = ap.parse_args()
    carpeta = Path(a.carpeta).resolve()
    salida = Path(a.salida).resolve()
    contenido = documento(carpeta)
    if a.html:
        Path(a.html).write_text(contenido, encoding="utf-8")
    exe = navegador()
    if exe is None:
        print("No encuentro Chrome ni Edge para imprimir el PDF.", file=sys.stderr)
        return 1
    with tempfile.TemporaryDirectory() as tmp:
        pagina = Path(tmp) / "tutorial.html"
        pagina.write_text(contenido, encoding="utf-8")
        salida.parent.mkdir(parents=True, exist_ok=True)
        if salida.exists():
            salida.unlink()
        cmd = [exe, "--headless=new", "--disable-gpu", "--no-pdf-header-footer", "--generate-pdf-document-outline",
               "--virtual-time-budget=30000", "--user-data-dir=" + str(Path(tmp) / "perfil"),
               "--print-to-pdf=" + str(salida), pagina.as_uri()]
        subprocess.run(cmd, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=180)
    if not salida.exists():
        print("El navegador no ha generado el PDF.", file=sys.stderr)
        return 1
    print("PDF generado: %s (%.1f MB)" % (salida, salida.stat().st_size / 1048576))
    return 0


if __name__ == "__main__":
    sys.exit(main())
