#!/usr/bin/env python3
"""Prueba los patrones de los filtros metricos de CloudWatch contra logs locales.

    python3 scripts/probar_filtros.py /var/log/andysmotors
    python3 scripts/probar_filtros.py /var/log/andysmotors --por-minuto AgendamientosDescartados

Lee los patrones directamente de terraform/cloudwatch.tf (la misma fuente que
despliega Terraform) y los evalua sobre cada linea JSON de los logs, con la
misma semantica de los filtros JSON de CloudWatch Logs: $.campo, = != > >= < <=,
&&, || y parentesis. Sirve para comprobar ANTES de simular que cada filtro
cuenta lo que debe (un filtro mal escrito no da error: simplemente cuenta 0).
Solo usa la libreria estandar de Python 3.
"""

import argparse
import json
import re
from collections import Counter, defaultdict
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
TF = RAIZ / "terraform" / "cloudwatch.tf"
VARIABLES = RAIZ / "terraform" / "variables.tf"


def defaults_terraform():
    texto = VARIABLES.read_text(encoding="utf-8")
    valores = {}
    for nombre, cuerpo in re.findall(r'variable "(\w+)" \{(.*?)\n\}', texto, re.S):
        m = re.search(r"default\s*=\s*([\d.]+)", cuerpo)
        if m:
            valores[nombre] = m.group(1)
    return valores


def patrones():
    texto = TF.read_text(encoding="utf-8")
    bloque = texto.split("filtros_metricos = {", 1)[1].split("\nresource ", 1)[0]
    variables = defaults_terraform()
    salida = {}
    for nombre, patron in re.findall(r'(\w+) = \{[^{}]*?patron = "((?:[^"\\]|\\.)*)"', bloque, re.S):
        patron = patron.replace('\\"', '"')
        patron = re.sub(r"\$\{var\.(\w+)\}", lambda m: variables[m.group(1)], patron)
        salida[nombre] = patron
    return salida


TOKEN = re.compile(r'\s*(\$\.\w+|"[^"]*"|-?\d+(?:\.\d+)?|&&|\|\||>=|<=|!=|=|>|<|\(|\)|\{|\})')


def tokens(patron):
    pos, out = 0, []
    while pos < len(patron):
        m = TOKEN.match(patron, pos)
        if not m:
            if patron[pos:].strip() == "":
                break
            raise ValueError(f"No se entiende el patron cerca de: {patron[pos:]!r}")
        out.append(m.group(1))
        pos = m.end()
    return [t for t in out if t not in ("{", "}")]


def evaluar(toks, evento):
    """Descenso recursivo: expr := term (|| term)* ; term := factor (&& factor)*."""
    pos = 0

    def valor(tok):
        if tok.startswith('"'):
            return tok[1:-1]
        return float(tok)

    def factor():
        nonlocal pos
        if toks[pos] == "(":
            pos += 1
            r = expr()
            pos += 1  # ")"
            return r
        campo, op, lit = toks[pos], toks[pos + 1], valor(toks[pos + 2])
        pos += 3
        v = evento.get(campo[2:])
        if v is None:
            return False
        if isinstance(lit, float):
            if not isinstance(v, (int, float)):
                return False
            return {"=": v == lit, "!=": v != lit, ">": v > lit, ">=": v >= lit, "<": v < lit, "<=": v <= lit}[op]
        return {"=": str(v) == lit, "!=": str(v) != lit}[op]

    def term():
        nonlocal pos
        r = factor()
        while pos < len(toks) and toks[pos] == "&&":
            pos += 1
            r = factor() and r
        return r

    def expr():
        nonlocal pos
        r = term()
        while pos < len(toks) and toks[pos] == "||":
            pos += 1
            r = term() or r
        return r

    return expr()


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("carpeta", nargs="?", default="/var/log/andysmotors", help="Carpeta con los <plataforma>.log")
    ap.add_argument("--por-minuto", metavar="FILTRO", help="Muestra la serie por minuto (UTC) de un filtro")
    args = ap.parse_args()

    filtros = {n: tokens(p) for n, p in patrones().items()}
    totales, por_minuto = Counter(), defaultdict(Counter)
    lineas = 0
    for archivo in sorted(Path(args.carpeta).glob("*.log")):
        for linea in archivo.open(encoding="utf-8", errors="replace"):
            try:
                evento = json.loads(linea)
            except json.JSONDecodeError:
                continue
            if evento.get("mensaje") == "escenario de falla modificado":
                continue  # evento administrativo del laboratorio: no cuenta
            lineas += 1
            for nombre, toks in filtros.items():
                if evaluar(toks, evento):
                    totales[nombre] += 1
                    por_minuto[nombre][evento.get("ts", "")[:16]] += 1

    print(f"Lineas JSON evaluadas: {lineas}\n")
    print(f"{'Filtro (metrica AndysMotors/...)':<28} {'Eventos':>8}  Patron")
    for nombre in filtros:
        print(f"{nombre:<28} {totales[nombre]:>8}  {patrones()[nombre]}")
    if args.por_minuto:
        print(f"\nSerie por minuto de {args.por_minuto} (UTC):")
        for minuto, n in sorted(por_minuto[args.por_minuto].items()):
            print(f"  {minuto}  {n:>5}  {'#' * min(n, 60)}")


if __name__ == "__main__":
    main()
