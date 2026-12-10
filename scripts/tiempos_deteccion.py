#!/usr/bin/env python3
"""Calcula en cuanto tiempo la solucion detecto cada falla de la simulacion.

Cruza la bitacora CSV de simular_incidente.py con el historial de las alarmas
de CloudWatch y produce la tabla que el docente recomienda mostrar en la
defensa: falla -> hora del evento -> hora de la alarma -> tiempo de deteccion,
comparado con las 3 h 08 min (188 min) del post-mortem.

Uso (en CloudShell o en la instancia, despues de la simulacion):

    aws cloudwatch describe-alarm-history --region us-east-1 \\
        --history-item-type StateUpdate --max-items 300 --output json > evidencias/bitacora/historial_alarmas.json
    (describe-alarm-history no tiene filtro por prefijo; este script ya se
     queda solo con las alarmas AndysMotors-)

    python3 scripts/tiempos_deteccion.py \\
        --bitacora evidencias/bitacora/bitacora_incidente_<fecha>.csv \\
        --historial evidencias/bitacora/historial_alarmas.json \\
        --velocidad 6

Como leer el resultado (punto clave de la defensa):
  - "Segundos reales" es lo que tardo la cadena log -> filtro -> metrica ->
    alarma -> SNS. Esa latencia NO depende de la velocidad de la simulacion:
    en un incidente real tardaria lo mismo (o menos, porque con mas trafico
    el primer evento llega antes). Es el MTTD equivalente en produccion.
  - "Minutos del incidente" multiplica por la velocidad (x6): es la cota
    pesimista, como si la alarma hubiera tardado 6 veces mas.
Solo usa la libreria estandar de Python 3.
"""

import argparse
import csv
import json
import sys
from datetime import datetime, timezone
from pathlib import Path

# Que alarma de CloudWatch detecta cada escenario de la simulacion.
ALARMA_POR_ESCENARIO = {
    "agenda_silenciosa": "AndysMotors-AgendaSilenciosa",
    "db_lenta": "AndysMotors-BD-Lenta",
    "gateway_lento": "AndysMotors-Pagos-Lentos",
    "crm_huerfano": "AndysMotors-CRM-OportunidadesHuerfanas",
    "gateway_rechazos": "AndysMotors-Pagos-TasaRechazo",
}
MTTD_POST_MORTEM_MIN = 188


def leer_bitacora(ruta):
    """Devuelve {escenario: (hora_on_utc, hora_off_utc, hora_incidente_on)}."""
    eventos = {}
    with open(ruta, newline="", encoding="utf-8") as f:
        for fila in csv.DictReader(f):
            if fila.get("tipo") != "escenario":
                continue
            hora = datetime.fromisoformat(fila["hora_real_utc"].replace("Z", "+00:00"))
            on, off, h_inc = eventos.get(fila["escenario"], (None, None, None))
            if fila["accion"] == "ON":
                on, h_inc = hora, fila["hora_incidente"]
            elif fila["accion"] == "OFF":
                off = hora
            eventos[fila["escenario"]] = (on, off, h_inc)
    return eventos


def leer_historial(ruta):
    """Devuelve {alarma: [(hora_utc, estado_nuevo), ...]} ordenado por hora."""
    datos = json.loads(Path(ruta).read_text(encoding="utf-8"))
    transiciones = {}
    for item in datos.get("AlarmHistoryItems", []):
        if item.get("HistoryItemType") != "StateUpdate":
            continue
        detalle = json.loads(item["HistoryData"])
        hora = datetime.fromisoformat(item["Timestamp"].replace("Z", "+00:00"))
        estado = detalle["newState"]["stateValue"]
        transiciones.setdefault(item["AlarmName"], []).append((hora, estado))
    for lista in transiciones.values():
        lista.sort()
    return transiciones


def num(x, decimales=1):
    """Numero con formato chileno: punto de miles y coma decimal."""
    texto = f"{x:,.{decimales}f}"
    return texto.replace(",", "X").replace(".", ",").replace("X", ".")


def local(h):
    return h.astimezone().strftime("%H:%M:%S") if h else "-"


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--bitacora", required=True, help="bitacora_incidente_<fecha>.csv")
    ap.add_argument("--historial", required=True, help="JSON de describe-alarm-history")
    ap.add_argument("--velocidad", type=float, default=6.0, help="Velocidad usada en la simulacion (default 6)")
    args = ap.parse_args()

    eventos = leer_bitacora(args.bitacora)
    historial = leer_historial(args.historial)

    print("| Falla (escenario) | Hora incidente | Falla ON (hora real) | Alarma | ALARM (hora real) | "
          "Deteccion (s reales) | Equivalente en el incidente (min) | Mejora vs. 188 min |")
    print("|---|---|---|---|---|---:|---:|---:|")
    detecciones = []
    for escenario, alarma in ALARMA_POR_ESCENARIO.items():
        if escenario not in eventos:
            continue
        on, off, h_inc = eventos[escenario]
        alarma_en = next((h for h, e in historial.get(alarma, []) if e == "ALARM" and on <= h <= (off or h)), None)
        if alarma_en is None:
            print(f"| {escenario} | {h_inc} | {local(on)} | {alarma} | NO SE DISPARO | - | - | - |")
            continue
        seg = (alarma_en - on).total_seconds()
        eq_min = seg * args.velocidad / 60
        detecciones.append((seg, eq_min))
        print(f"| {escenario} | {h_inc} | {local(on)} | {alarma} | {local(alarma_en)} | {num(seg, 0)} | "
              f"{num(eq_min)} | {num(MTTD_POST_MORTEM_MIN / max(eq_min, 0.1), 0)} veces mas rapido |")

    if detecciones:
        prom_seg = sum(s for s, _ in detecciones) / len(detecciones)
        peor_eq = max(e for _, e in detecciones)
        print()
        print(f"- Fallas detectadas: {len(detecciones)} de {len(ALARMA_POR_ESCENARIO)}.")
        print(f"- Deteccion promedio: {num(prom_seg, 0)} s reales "
              f"(MTTD equivalente en produccion: {num(prom_seg / 60)} min).")
        print(f"- Peor caso con el tiempo comprimido x{args.velocidad:g}: {num(peor_eq)} min del incidente "
              f"(post-mortem: {MTTD_POST_MORTEM_MIN} min y 0 alertas).")
        print("\nProyeccion financiera con estos tiempos:")
        print(f"  Escenario base (MTTD de produccion): python3 finops/modelo_financiero.py --mttd {max(prom_seg / 60, 1):.1f}")
        print(f"  Escenario pesimista (cota x{args.velocidad:g}):     python3 finops/modelo_financiero.py --mttd {peor_eq:.1f}")
    else:
        sys.exit("No se encontraron transiciones a ALARM dentro de las ventanas de la bitacora.")


if __name__ == "__main__":
    main()
