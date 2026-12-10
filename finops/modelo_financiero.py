#!/usr/bin/env python3
"""Modelo financiero de la EFT: costo de la observabilidad vs. pérdida evitable.

    python3 finops/modelo_financiero.py                 # tablas con MTTD supuesto (6 min)
    python3 finops/modelo_financiero.py --mttd 4.5      # con el MTTD medido en la simulacion

Responde con numeros a la accion AC-7 del post-mortem: "costo anual de la
observabilidad propuesta vs. pérdidas evitables". Todas las cifras de pérdida
salen del POST-MORTEM.md (secciones 3, 4.2 y 4.3) y todos los precios de AWS son
precios de lista de us-east-1 (dimension region del costo, IL 4.1), los mismos
del Escenario B de la EP4 mas el servidor de monitoreo que agrega la EFT.

Supuesto central (explicito para poder discutirlo en la defensa): la perdida de
cada falla es proporcional al tiempo que la falla estuvo activa. Detectar antes
acorta la falla, y la perdida baja en la misma proporcion.
Solo usa la libreria estandar de Python 3.
"""

import argparse

USD_CLP = 950  # tipo de cambio de referencia del post-mortem (4.2)

# ---------------------------------------------------------------------------
# 1. Costo mensual de la observabilidad en produccion (USD, precios de lista)
# ---------------------------------------------------------------------------
# Base: Escenario B (optimizado) de la EP4 en AWS Pricing Calculator, 30
# instancias. Se le suman las piezas nuevas de la EFT.
COSTOS_MENSUALES_USD = [
    # (componente, USD/mes, origen del calculo)
    ("CloudWatch: Escenario B de la EP4 (métricas, API, logs, alarmas)", 264.28,
     "AWS Pricing Calculator, EP4 tabla 15"),
    ("Métricas personalizadas de los 11 filtros metricos de la EFT", 11 * 0.30,
     "11 series x USD 0,30"),
    ("Alarmas de la EFT (5 alarmas; la de Metric Math cuenta 2 métricas)", 6 * 0.10,
     "6 métricas de alarma x USD 0,10"),
    ("Dashboard unificado del incidente (el 4.o; los 3 primeros son gratis)", 3.00,
     "1 dashboard x USD 3,00"),
    ("Servidor de monitoreo t3.medium 24x7 (Prometheus + Grafana)", 0.0416 * 730,
     "USD 0,0416/h x 730 h"),
    ("Disco gp3 de 30 GB del servidor de monitoreo", 30 * 0.08,
     "30 GB x USD 0,08/GB-mes"),
    ("Consultas de Logs Insights del dashboard (~50 GB escaneados/mes)", 50 * 0.005,
     "50 GB x USD 0,005/GB"),
    ("Notificaciones SNS por correo (bajo 1.000/mes: capa gratuita)", 0.00,
     "1.000 correos/mes gratis"),
]

# ---------------------------------------------------------------------------
# 2. Perdidas del incidente real (CLP) y duracion de cada falla (minutos)
# ---------------------------------------------------------------------------
# Cada componente de perdida se asocia a la falla que lo produjo. Los costos
# de recontacto y compensacion existen porque se perdieron agendamientos, asi
# que escalan con la falla de agenda.
FALLAS = {
    # falla: (duracion real en min, componentes de perdida en CLP)
    "agenda_silenciosa": (278, {  # 10:12 a 14:50
        "Agendamientos perdidos definitivamente (272 x 279.720)": 76_083_840,
        "Compensación a clientes recontactados (214 x 50.000)": 10_700_000,
        "Campaña de recontacto (call center)": 1_900_000,
    }),
    "crm_huerfano": (145, {  # 12:10 a 14:35
        "Oportunidades nunca recontactadas (65 x 186.480)": 12_121_200,
    }),
    "pagos (gateway_lento + gateway_rechazos)": (160, {  # 11:40 a 14:20
        "Reservas pérdidas por pagos fallidos (47 x 1.132.200)": 53_213_400,
    }),
}
COSTO_FIJO_CRISIS = 825_000  # sala de crisis: se mantiene igual (supuesto conservador)
IMPACTO_TOTAL = 154_843_440   # post-mortem 4.3
MTTD_ORIGINAL = 188           # 3 h 08 min, post-mortem 3

# Ritmo de perdida del agendamiento en el incidente real (para el punto de equilibrio).
AGENDAMIENTOS_POR_MIN = 486 / 278
VALOR_AGENDAMIENTO = 279_720


def costo_mensual_usd():
    return sum(c for _, c, _ in COSTOS_MENSUALES_USD)


def perdida_evitada(mttd_min, respuesta_min):
    """Pérdida evitada en CLP si cada falla se detecta en mttd_min y se mitiga
    respuesta_min después de la alerta (reconocer + corregir)."""
    filas, total = [], 0.0
    for falla, (duracion, componentes) in FALLAS.items():
        nueva = min(duracion, mttd_min + respuesta_min)
        fraccion_evitada = 1 - nueva / duracion
        perdida_original = sum(componentes.values())
        evitada = perdida_original * fraccion_evitada
        total += evitada
        filas.append((falla, duracion, nueva, perdida_original, fraccion_evitada, evitada))
    return filas, total


def clp(x):
    return "CLP " + f"{x:,.0f}".replace(",", ".")


def usd(x):
    return "USD " + f"{x:,.2f}".replace(",", "X").replace(".", ",").replace("X", ".")


def reporte(mttd, respuestas=(30, 60, 90), incidentes_por_ano=(1, 2, 4)):
    mensual = costo_mensual_usd()
    anual_usd = mensual * 12
    anual_clp = anual_usd * USD_CLP
    perdida_por_min = AGENDAMIENTOS_POR_MIN * VALOR_AGENDAMIENTO
    out = []
    out.append("### A. Costo de la observabilidad en producción (us-east-1, precios de lista)\n")
    out.append("| Componente | USD/mes | Calculo |")
    out.append("|---|---:|---|")
    for nombre, costo, calculo in COSTOS_MENSUALES_USD:
        out.append(f"| {nombre} | {usd(costo)} | {calculo} |")
    out.append(f"| **Total mensual** | **{usd(mensual)}** | |")
    out.append(f"| **Total anual** | **{usd(anual_usd)}** | = **{clp(anual_clp)}** a CLP {USD_CLP} |")
    out.append("")
    out.append("### B. Punto de equilibrio\n")
    out.append(f"- Pérdida por minuto de agenda silenciosa en el incidente real: 486 / 278 min = "
               f"{AGENDAMIENTOS_POR_MIN:.3f}".replace(".", ",") + f" agendamientos x CLP 279.720 = **{clp(perdida_por_min)} por minuto**.")
    out.append(f"- Un año de observabilidad ({clp(anual_clp)}) equivale a **" + f"{anual_clp / perdida_por_min:.1f}".replace(".", ",") + " minutos** "
               f"de esa sola falla.")
    out.append(f"- El incidente completo ({clp(IMPACTO_TOTAL)}) equivale a **" + f"{IMPACTO_TOTAL / anual_clp:.1f}".replace(".", ",") + " años** "
               f"de observabilidad.\n")
    out.append(f"### C. Pérdida evitada por incidente con MTTD = {mttd:g} min (antes: {MTTD_ORIGINAL} min)\n")
    out.append("Respuesta = minutos desde la alerta hasta mitigar (reconocer + corregir). 30 = optimista "
               "(MTTA 15 + rollback 15); 60 = base; 90 = pesimista, similar a lo que tomó el 14 de noviembre "
               "después de declarar el Nivel 1.\n")
    out.append("| Escenario de respuesta | Falla | Duración real | Duración con la solución | Pérdida original | Evitada |")
    out.append("|---|---|---:|---:|---:|---:|")
    totales = {}
    for r in respuestas:
        filas, total = perdida_evitada(mttd, r)
        totales[r] = total
        for falla, dur, nueva, orig, frac, evit in filas:
            out.append(f"| {r} min | {falla} | {dur} min | {nueva:g} min | {clp(orig)} | {clp(evit)} ({frac:.0%}) |")
        out.append(f"| **{r} min** | **Total evitado por incidente** | | | | **{clp(total)}** |")
    out.append("")
    out.append("### D. Retorno anual de la inversión (ROI)\n")
    out.append("ROI = (pérdida evitada en el año - costo anual) / costo anual.\n")
    out.append("| Respuesta | Incidentes/año | Pérdida evitada/año | Costo anual | Beneficio neto | ROI |")
    out.append("|---|---:|---:|---:|---:|---:|")
    for r in respuestas:
        for n in incidentes_por_ano:
            evitada = totales[r] * n
            neto = evitada - anual_clp
            out.append(f"| {r} min | {n} | {clp(evitada)} | {clp(anual_clp)} | {clp(neto)} | {neto / anual_clp:,.0f}x |")
    return "\n".join(out)


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--mttd", type=float, default=6.0,
                    help="MTTD de la solución en minutos (medido con tiempos_deteccion.py). Default: 6")
    args = ap.parse_args()
    print(reporte(args.mttd))


if __name__ == "__main__":
    main()
