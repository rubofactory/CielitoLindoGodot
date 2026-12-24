"""Verifica la documentación tutorial de docs/tutorial (skill documentar-juego).

Uso: python -I verificar_docs.py <carpeta de docs> [--raiz <carpeta del proyecto>]

Comprueba en cada .md:
  - los enlaces relativos a ficheros del proyecto: que existen y que #Lnn (o #Lnn-Lmm) no pasa del final;
  - los bloques de código precedidos por <!-- fuente: ruta -->: que cada línea (sin sangría, ignorando las vacías
    y las de recorte "# ...") está en ese fichero;
  - que README.md enlaza todos los capítulos de la carpeta.
Solo biblioteca estándar. Sale con 1 si hay errores.
"""
import argparse
import re
import sys
from pathlib import Path

ENLACE = re.compile(r"\[[^\]]*\]\(([^)\s]+)\)")
FUENTE = re.compile(r"<!--\s*fuente:\s*(\S+)\s*-->")
VALLA = re.compile(r"^\s*```")
RECORTE = re.compile(r"^#\s*\.\.\.")


def lineas_normalizadas(ruta: Path) -> set[str]:
    texto = ruta.read_text(encoding="utf-8-sig", errors="replace")
    return {l.strip() for l in texto.splitlines() if l.strip()}


def comprueba_enlaces(md: Path, texto: str, raiz: Path, errores: list[str]) -> None:
    for n, linea in enumerate(texto.splitlines(), 1):
        for destino in ENLACE.findall(linea):
            if re.match(r"^[a-z]+:", destino) or destino.startswith("#"):
                continue  # http:, mailto:, anclas internas
            ruta, _, ancla = destino.partition("#")
            objetivo = (md.parent / ruta).resolve()
            try:
                objetivo.relative_to(raiz)
            except ValueError:
                errores.append(f"{md.name}:{n}: el enlace sale del proyecto: {destino}")
                continue
            if not objetivo.exists():
                errores.append(f"{md.name}:{n}: no existe {ruta}")
                continue
            m = re.match(r"^L(\d+)(?:-L(\d+))?$", ancla)
            if m and objetivo.is_file():
                total = len(objetivo.read_text(encoding="utf-8-sig", errors="replace").splitlines())
                for num in filter(None, m.groups()):
                    if int(num) > total:
                        errores.append(f"{md.name}:{n}: {ruta} tiene {total} líneas, el enlace pide la {num}")


def comprueba_fragmentos(md: Path, texto: str, raiz: Path, errores: list[str]) -> int:
    lineas = texto.splitlines()
    revisados = 0
    i = 0
    while i < len(lineas):
        m = FUENTE.search(lineas[i])
        if not m:
            i += 1
            continue
        fuente = raiz / m.group(1)
        j = i + 1
        while j < len(lineas) and not lineas[j].strip():
            j += 1
        if j >= len(lineas) or not VALLA.match(lineas[j]):
            errores.append(f"{md.name}:{i + 1}: comentario fuente sin bloque de código debajo")
            i += 1
            continue
        k = j + 1
        while k < len(lineas) and not VALLA.match(lineas[k]):
            k += 1
        if not fuente.is_file():
            errores.append(f"{md.name}:{i + 1}: la fuente {m.group(1)} no existe")
            i = k + 1
            continue
        conocidas = lineas_normalizadas(fuente)
        for num in range(j + 1, k):
            l = lineas[num].strip()
            if not l or RECORTE.match(l):
                continue
            if l not in conocidas:
                errores.append(f"{md.name}:{num + 1}: no está en {m.group(1)}: {l[:90]}")
        revisados += 1
        i = k + 1
    return revisados


def comprueba_indice(carpeta: Path, errores: list[str]) -> None:
    readme = carpeta / "README.md"
    if not readme.is_file():
        errores.append("falta README.md")
        return
    texto = readme.read_text(encoding="utf-8")
    enlazados = {Path(d.partition("#")[0]).name for d in ENLACE.findall(texto)}
    for md in sorted(carpeta.glob("*.md")):
        if md.name != "README.md" and md.name not in enlazados:
            errores.append(f"README.md no enlaza {md.name}")


def main() -> int:
    p = argparse.ArgumentParser()
    p.add_argument("carpeta")
    p.add_argument("--raiz", default=".")
    a = p.parse_args()
    carpeta = Path(a.carpeta).resolve()
    raiz = Path(a.raiz).resolve()
    errores: list[str] = []
    fragmentos = 0
    ficheros = sorted(carpeta.glob("*.md"))
    for md in ficheros:
        texto = md.read_text(encoding="utf-8")
        comprueba_enlaces(md, texto, raiz, errores)
        fragmentos += comprueba_fragmentos(md, texto, raiz, errores)
    comprueba_indice(carpeta, errores)
    for e in errores:
        print("ERROR", e)
    print(f"{len(ficheros)} ficheros, {fragmentos} fragmentos con fuente, {len(errores)} errores")
    return 1 if errores else 0


if __name__ == "__main__":
    sys.exit(main())
