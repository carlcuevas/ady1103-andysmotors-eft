#!/usr/bin/env python3
"""Genera los 3 dashboards de Grafana de la EFT como JSON (dashboards como código).

    python3 scripts/generar_dashboards.py

Escribe en monitoring/grafana/dashboards/:
    01-infraestructura.json   audiencia: equipo tecnico   (jerga tecnica)
    02-negocio.json           audiencia: gerencia comercial (lenguaje ejecutivo)
    03-costos-perdidas.json   audiencia: gerencia general y finanzas

Por que un generador y no JSON escrito a mano: los umbrales de color (SLO/SLA)
se definen UNA sola vez aqui abajo y todos los paneles los usan. Asi los colores
de Grafana no pueden quedar distintos de los umbrales del README y de las
alarmas de CloudWatch (pauta, indicadores 2 y 7).

Requisitos de la pauta que cumple cada dashboard:
    - 3 o mas paneles, con tipos de visualizacion distintos.
    - Titulos claros, ejes con etiqueta y unidad de medida.
    - Semaforizacion: umbrales con colores segun los SLO/SLA.
Solo usa la libreria estandar de Python 3.
"""

import json
from pathlib import Path

SALIDA = Path(__file__).resolve().parent.parent / "monitoring" / "grafana" / "dashboards"
DS = {"type": "prometheus", "uid": "prometheus-eft"}

# Se excluyen health checks y scrapes de Prometheus de los SLI de clientes.
CLIENTES = 'route!~"/health|/metrics"'

# ---------------------------------------------------------------------------
# Umbrales unicos (deben coincidir con el README 4.3 y con terraform/)
# ---------------------------------------------------------------------------
VERDE, AMARILLO, NARANJO, ROJO, AZUL = "green", "#EAB839", "orange", "red", "blue"


def pasos(*pares):
    """Umbrales absolutos: pasos(("red", None), ("green", 99)) -> steps."""
    return {"mode": "absolute", "steps": [{"color": c, "value": v} for c, v in pares]}


# Disponibilidad (%): rojo bajo SLA 99, naranjo entre SLA y SLO, verde >= 99,5.
U_DISPONIBILIDAD = pasos((ROJO, None), (NARANJO, 99), (VERDE, 99.5))
# Latencia p95 (s): verde < 0,5; amarillo = degradacion temprana; naranjo >= SLO 2 s; rojo >= SLA 3 s.
U_LATENCIA = pasos((VERDE, None), (AMARILLO, 0.5), (NARANJO, 2), (ROJO, 3))
# Exito de negocio (%): rojo bajo SLA 98, naranjo entre 98 y SLO 99, verde >= 99.
U_EXITO = pasos((ROJO, None), (NARANJO, 98), (VERDE, 99))
# Rechazo de pagos (%): verde hasta 2x la tasa normal (8 %), naranjo, rojo >= alarma 15 %.
U_RECHAZO = pasos((VERDE, None), (NARANJO, 8), (ROJO, 15))
# CPU (%): la unica alarma previa al incidente era CPU > 80 %.
U_CPU = pasos((VERDE, None), (NARANJO, 70), (ROJO, 80))
U_MEMORIA = pasos((VERDE, None), (NARANJO, 80), (ROJO, 90))
# Errores 5xx (%): espejo de la disponibilidad (0,5 % = SLO, 1 % = SLA).
U_ERRORES = pasos((VERDE, None), (NARANJO, 0.5), (ROJO, 1))

# ---------------------------------------------------------------------------
# Parametros economicos (post-mortem 4.2) y costo de la observabilidad (finops/)
# ---------------------------------------------------------------------------
PARAMETROS = {
    "valor_agendamiento": ("279720", "Valor esperado de 1 agendamiento perdido (CLP) = 1.332.000 x 21 %"),
    "valor_oportunidad": ("186480", "Valor esperado de 1 oportunidad sin cliente (CLP) = 1.332.000 x 14 %"),
    "valor_reserva": ("1132200", "Valor esperado de 1 reserva no pagada (CLP) = 1.332.000 x 85 %"),
    "tasa_rechazo_normal": ("0.04", "Tasa normal de rechazo del proveedor de pagos"),
    "prob_abandono": ("0.22", "Probabilidad de que el cliente abandone tras un pago fallido (post-mortem 4.3)"),
    "usd_clp": ("950", "Tipo de cambio de referencia (CLP por USD)"),
    "costo_obs_mensual_usd": ("304.5", "Costo mensual proyectado de la observabilidad en producción (USD), finops/proyeccion.md"),
    "agendamientos_min_pm": ("1.748", "Agendamientos perdidos por minuto en el incidente real: 486 / 278 min"),
}

_ids = iter(range(1, 1000))


def tgt(expr, leyenda="", ref="A", instant=False):
    return {
        "refId": ref,
        "datasource": DS,
        "expr": expr,
        "legendFormat": leyenda or "__auto",
        "range": not instant,
        "instant": instant,
    }


def base(tipo, titulo, desc, pos, targets, unidad, umbrales, decimales=None, minimo=None, maximo=None):
    defaults = {
        "unit": unidad,
        "thresholds": umbrales,
        "color": {"mode": "thresholds"},
        "mappings": [],
    }
    if decimales is not None:
        defaults["decimals"] = decimales
    if minimo is not None:
        defaults["min"] = minimo
    if maximo is not None:
        defaults["max"] = maximo
    return {
        "id": next(_ids),
        "type": tipo,
        "title": titulo,
        "description": desc,
        "datasource": DS,
        "gridPos": {"x": pos[0], "y": pos[1], "w": pos[2], "h": pos[3]},
        "targets": targets,
        "fieldConfig": {"defaults": defaults, "overrides": []},
    }


def serie(titulo, desc, pos, targets, unidad, umbrales, eje, minimo=None, maximo=None,
          apilado=False, barras=False, estilo_umbral="line+area", decimales=None, colores_fijos=None):
    """Serie de tiempo con eje Y etiquetado y umbrales dibujados (semaforo)."""
    p = base("timeseries", titulo, desc, pos, targets, unidad, umbrales, decimales, minimo, maximo)
    p["fieldConfig"]["defaults"]["color"] = {"mode": "palette-classic"}
    p["fieldConfig"]["defaults"]["custom"] = {
        "axisLabel": eje,
        "axisPlacement": "left",
        "drawStyle": "bars" if barras else "line",
        "lineWidth": 2,
        "fillOpacity": 40 if barras else 12,
        "gradientMode": "none",
        "showPoints": "never",
        "spanNulls": True,
        "stacking": {"mode": "normal" if apilado else "none", "group": "A"},
        "thresholdsStyle": {"mode": estilo_umbral},
    }
    if colores_fijos:
        p["fieldConfig"]["overrides"] = [
            {"matcher": {"id": "byName", "options": nombre},
             "properties": [{"id": "color", "value": {"mode": "fixed", "fixedColor": color}}]}
            for nombre, color in colores_fijos.items()
        ]
    p["options"] = {
        "legend": {"displayMode": "table", "placement": "bottom", "calcs": ["lastNotNull", "max"]},
        "tooltip": {"mode": "multi", "sort": "desc"},
    }
    return p


def stat(titulo, desc, pos, targets, unidad, umbrales, decimales=None, grafico="none", modo_color="background"):
    p = base("stat", titulo, desc, pos, targets, unidad, umbrales, decimales)
    p["options"] = {
        "reduceOptions": {"calcs": ["lastNotNull"], "fields": "", "values": False},
        "colorMode": modo_color,
        "graphMode": grafico,
        "justifyMode": "center",
        "textMode": "value_and_name",
        "orientation": "auto",
    }
    return p


def gauge(titulo, desc, pos, targets, unidad, umbrales, minimo, maximo, decimales=1):
    p = base("gauge", titulo, desc, pos, targets, unidad, umbrales, decimales, minimo, maximo)
    p["options"] = {
        "reduceOptions": {"calcs": ["lastNotNull"], "fields": "", "values": False},
        "showThresholdMarkers": True,
        "showThresholdLabels": True,
    }
    return p


def bargauge(titulo, desc, pos, targets, unidad, umbrales, minimo=None, maximo=None, decimales=None):
    p = base("bargauge", titulo, desc, pos, targets, unidad, umbrales, decimales, minimo, maximo)
    p["options"] = {
        "reduceOptions": {"calcs": ["lastNotNull"], "fields": "", "values": False},
        "orientation": "horizontal",
        "displayMode": "gradient",
        "showUnfilled": True,
        "valueMode": "color",
    }
    return p


def texto(titulo, pos, contenido):
    return {
        "id": next(_ids),
        "type": "text",
        "title": titulo,
        "gridPos": {"x": pos[0], "y": pos[1], "w": pos[2], "h": pos[3]},
        "options": {"mode": "markdown", "content": contenido},
    }


def fila(titulo, y):
    return {"id": next(_ids), "type": "row", "title": titulo, "collapsed": False,
            "gridPos": {"x": 0, "y": y, "w": 24, "h": 1}, "panels": []}


def tablero(uid, titulo, etiquetas, paneles, variables=None, descripcion=""):
    return {
        "uid": uid,
        "title": titulo,
        "description": descripcion,
        "tags": etiquetas,
        "timezone": "browser",
        "editable": True,
        "graphTooltip": 1,  # cursor compartido: correlacionar paneles en el tiempo
        "schemaVersion": 39,
        "version": 1,
        "refresh": "10s",
        "time": {"from": "now-90m", "to": "now"},
        "timepicker": {"refresh_intervals": ["5s", "10s", "30s", "1m", "5m"]},
        "templating": {"list": variables or []},
        "annotations": {"list": [{
            "builtIn": 1, "datasource": {"type": "grafana", "uid": "-- Grafana --"},
            "enable": True, "hide": True, "iconColor": "rgba(0, 211, 255, 1)",
            "name": "Annotations & Alerts", "type": "dashboard"}]},
        "panels": paneles,
    }


# =============================================================================
# 1. INFRAESTRUCTURA - equipo tecnico (jerga tecnica: RED, p95, 5xx, targets)
# =============================================================================
def infraestructura():
    global _ids
    _ids = iter(range(1, 1000))
    P = []
    P.append(texto("Lectura del tablero", (0, 0, 24, 3),
        "**Pregunta:** ¿está sana la plataforma y qué componente o dependencia se degrado? · "
        "**SLO** disponibilidad >= 99,5 % (SLA 99 %) · p95 <= 2 s (SLA 3 s) · "
        "amarillo = degradación temprana (p95 > 0,5 s) · naranjo = SLO incumplido · rojo = SLA incumplido. "
        "Fuente: Prometheus (scrape 15 s) sobre /metrics de las 6 plataformas, HAProxy y node_exporter."))

    P.append(fila("Salud de la recolección y disponibilidad (SLI técnico)", 3))
    P.append(stat("Targets de Prometheus UP", "Targets que responden al scrape / targets configurados. "
                  "Si baja, los demas paneles dejan de ser confiables.", (0, 4, 4, 5),
                  [tgt("sum(up)", "UP", "A", True), tgt("count(up)", "Configurados", "B", True)],
                  "none", pasos((ROJO, None), (VERDE, 9)), 0, "none", "value"))
    P.append(bargauge("Disponibilidad técnica por plataforma (% respuestas no-5xx, 1 min)",
                      "SLI = 1 - (respuestas 5xx / respuestas totales), sin health checks. Regla de registro "
                      "servicio:disponibilidad:ratio1m. Nota: pagos arrastra ~1 % de errores del proveedor externo.",
                      (4, 4, 10, 5), [tgt("100 * servicio:disponibilidad:ratio1m", "{{servicio}}", "A", True)],
                      "percent", U_DISPONIBILIDAD, 95, 100, 2))
    P.append(serie("Disponibilidad de toda la plataforma (%)",
                   "Misma definición del post-mortem (2.3) para todas las plataformas juntas.",
                   (14, 4, 10, 5), [tgt("100 * plataforma:disponibilidad:ratio1m", "Disponibilidad")],
                   "percent", U_DISPONIBILIDAD, "% respuestas no-5xx", 95, 100, decimales=2))

    P.append(fila("Latencia (SLI de rendimiento) y aislamiento de la dependencia externa", 9))
    P.append(serie("Latencia p95 por plataforma (segundos)",
                   "histogram_quantile(0.95) sobre http_request_duration_seconds, agregado por (le, servicio) antes "
                   "del cuantil. db_lenta sube stock, agenda, CRM y pagos; gateway_lento sube solo pagos.",
                   (0, 10, 14, 8), [tgt("servicio:latencia_p95:seconds1m", "{{servicio}}")],
                   "s", U_LATENCIA, "segundos (p95)", 0))
    P.append(serie("p95 de las dependencias (segundos): proveedor externo vs. plataformas internas",
                   "dependencia_request_duration_seconds por destino. Si sube 'gateway-externo' y la CPU no, la causa "
                   "es el proveedor de pagos y no nuestra infraestructura.",
                   (14, 10, 10, 8), [tgt("destino:dependencia_latencia_p95:seconds1m", "{{destino}}")],
                   "s", U_LATENCIA, "segundos (p95)", 0))

    P.append(fila("Tráfico y errores (RED)", 18))
    P.append(serie("Throughput por plataforma (peticiones por segundo)",
                   "Tasa de peticiones de clientes. El salto de las 10:30 es el correo masivo de la campaña.",
                   (0, 19, 9, 7), [tgt("servicio:http_requests:rate1m", "{{servicio}}")],
                   "reqps", pasos((AZUL, None)), "peticiones / s", 0, apilado=True, estilo_umbral="off"))
    P.append(bargauge("Tasa de errores 5xx por plataforma (%)",
                      "Fracción de respuestas 5xx en el último minuto. 0,5 % = limite del SLO; 1 % = limite del SLA.",
                      (9, 19, 7, 7), [tgt("100 * servicio:http_errores_5xx:ratio_rate1m", "{{servicio}}", "A", True)],
                      "percent", U_ERRORES, 0, 5, 2))
    P.append(serie("Respuestas de pagos por código HTTP (por minuto)",
                   "402 = el proveedor rechazo la autorizacion (gateway_rechazos). 502 = error del proveedor.",
                   (16, 19, 8, 7),
                   [tgt('sum by (status_code) (rate(http_requests_total{servicio="pagos", route="/api/pagos"}[1m])) * 60',
                        "HTTP {{status_code}}")],
                   "short", pasos((AZUL, None)), "respuestas / min", 0, apilado=True, barras=True, estilo_umbral="off",
                   colores_fijos={"HTTP 201": "green", "HTTP 402": "orange", "HTTP 502": "red"}))

    P.append(fila("Recursos de la instancia EC2 (node_exporter) y alertas", 26))
    P.append(gauge("CPU de la instancia (%)", "1 - fraccion ociosa (node_cpu_seconds_total). La única alarma previa "
                   "al incidente era CPU > 80 %: durante el incidente real nunca superó 46 %.",
                   (0, 27, 5, 7), [tgt("100 * instancia:cpu_uso:ratio1m", "CPU", "A", True)],
                   "percent", U_CPU, 0, 100))
    P.append(gauge("Memoria usada (%)", "1 - MemAvailable / MemTotal. Con t3.small (2 GiB) la instancia se quedaba "
                   "sin memoria: por eso t3.medium.", (5, 27, 5, 7),
                   [tgt("100 * instancia:memoria_uso:ratio", "Memoria", "A", True)], "percent", U_MEMORIA, 0, 100))
    alertas = base("table", "Alertas de Prometheus activas (reglas del README 4.3)",
                   "Reglas de alerta evaluadas cada 15 s. Vacía = sin alertas.", (10, 27, 14, 7),
                   [tgt('ALERTS{alertstate="firing"}', "", "A", True)], "none", pasos((ROJO, None)))
    alertas["targets"][0]["format"] = "table"
    alertas["transformations"] = [{"id": "organize", "options": {
        "excludeByName": {"Time": True, "Value": True, "__name__": True, "alertstate": True,
                          "empresa": True, "entorno": True},
        "renameByName": {"alertname": "Alerta", "severidad": "Severidad", "servicio": "Plataforma",
                         "escenario": "Escenario"}}}]
    alertas["options"] = {"showHeader": True, "cellHeight": "sm"}
    P.append(alertas)
    return tablero("andys-infraestructura", "AndysMotors · 1 · Infraestructura (equipo técnico)",
                   ["andysmotors", "eft", "infraestructura"], P,
                   descripcion="AC-1 del post-mortem: estado técnico de la plataforma con umbrales SLO/SLA.")


# =============================================================================
# 2. NEGOCIO - gerencia comercial (lenguaje ejecutivo, sin jerga)
# =============================================================================
def negocio():
    global _ids
    _ids = iter(range(1, 1000))
    P = []
    P.append(texto("Cómo leer este tablero", (0, 0, 24, 3),
        "**¿Estamos concretando visitas, oportunidades y pagos?** Verde = cumple la meta · "
        "Naranjo = bajo la meta interna · Rojo = bajo el compromiso con el cliente. "
        "Meta de visitas guardadas: **99 %** (compromiso 98 %). "
        "Este es el tablero que el 14 de noviembre no existia: el problema lo detecto un cliente en el mesón."))

    P.append(fila("Visitas a sucursal (agendamientos)", 3))
    P.append(gauge("Visitas agendadas que realmente quedaron guardadas (%)",
                   "De cada 100 visitas que los clientes agendaron en el último minuto, cuántas existen en el sistema. "
                   "Si cae a 0 %, los clientes reciben confirmación de una visita que no existe.",
                   (0, 4, 6, 8), [tgt("100 * negocio:agenda_exito:ratio1m", "Visitas guardadas", "A", True)],
                   "percent", U_EXITO, 0, 100, 1))
    P.append(serie("Visitas pedidas por los clientes vs. visitas realmente guardadas (por minuto)",
                   "Las dos lineas deben ir juntas. Si se separan, hay clientes con una confirmación falsa.",
                   (6, 4, 12, 8),
                   [tgt("sum(rate(agendamientos_solicitados_total[1m])) * 60", "Pedidas por clientes", "A"),
                    tgt("sum(rate(agendamientos_confirmados_total[1m])) * 60", "Guardadas en el sistema", "B")],
                   "short", pasos((AZUL, None)), "visitas por minuto", 0, estilo_umbral="off",
                   colores_fijos={"Pedidas por clientes": "blue", "Guardadas en el sistema": "green"}))
    P.append(stat("Clientes con una visita confirmada que NO existe (en el período)",
                  "Visitas pedidas menos visitas guardadas en el rango de tiempo elegido. Cada una es un cliente que "
                  "llegará a la sucursal sin que lo esperen.", (18, 4, 6, 8),
                  [tgt("clamp_min(sum(increase(agendamientos_solicitados_total[$__range])) - "
                       "sum(increase(agendamientos_confirmados_total[$__range])), 0)", "Visitas fantasma", "A", True)],
                  "none", pasos((VERDE, None), (ROJO, 1)), 0))

    P.append(fila("Oportunidades comerciales (CRM)", 12))
    P.append(gauge("Oportunidades con su cliente asignado (%)",
                   "De cada 100 oportunidades nuevas, cuántas quedaron unidas a su cliente. Si cae, el vendedor "
                   "'no ve' al cliente y no lo contacta.", (0, 13, 6, 7),
                   [tgt("100 * negocio:crm_vinculacion:ratio1m", "Con cliente", "A", True)],
                   "percent", U_EXITO, 0, 100, 1))
    P.append(serie("Oportunidades creadas vs. oportunidades con cliente (por minuto)",
                   "Si la línea verde se aleja de la azul, hay oportunidades sin vendedor que las atienda.",
                   (6, 13, 18, 7),
                   [tgt("sum(rate(oportunidades_creadas_total[1m])) * 60", "Creadas", "A"),
                    tgt("sum(rate(oportunidades_vinculadas_total[1m])) * 60", "Con cliente asignado", "B")],
                   "short", pasos((AZUL, None)), "oportunidades por minuto", 0, estilo_umbral="off",
                   colores_fijos={"Creadas": "blue", "Con cliente asignado": "green"}))

    P.append(fila("Pagos de reservas", 20))
    torta = base("piechart", "Resultado de los pagos en el período",
                 "Aprobados, rechazados por el proveedor y con error. Lo normal es ~4 % de rechazos.",
                 (0, 21, 6, 8), [tgt("sum by (resultado) (increase(pagos_total[$__range]))", "{{resultado}}", "A", True)],
                 "none", pasos((AZUL, None)), 0)
    torta["fieldConfig"]["defaults"]["color"] = {"mode": "palette-classic"}
    torta["fieldConfig"]["overrides"] = [
        {"matcher": {"id": "byName", "options": n}, "properties": [{"id": "color", "value": {"mode": "fixed", "fixedColor": c}}]}
        for n, c in {"aprobado": "green", "rechazado": "orange", "error": "red"}.items()]
    torta["options"] = {"reduceOptions": {"calcs": ["lastNotNull"], "fields": "", "values": False},
                        "pieType": "donut", "displayLabels": ["percent"],
                        "legend": {"displayMode": "table", "placement": "right", "values": ["value", "percent"]}}
    P.append(torta)
    P.append(stat("Pagos rechazados por el proveedor (%, último minuto)",
                  "Normal: 4 %. Sobre 15 % se activa la alarma a soporte.", (6, 21, 5, 8),
                  [tgt("100 * negocio:pagos_rechazo:ratio1m", "Rechazo", "A", True)], "percent", U_RECHAZO, 1, "area"))
    P.append(serie("Pagos por minuto según resultado",
                   "Barras apiladas: si crece el naranjo (rechazados), se estan perdiendo reservas.",
                   (11, 21, 8, 8), [tgt("sum by (resultado) (rate(pagos_total[1m])) * 60", "{{resultado}}")],
                   "short", pasos((AZUL, None)), "pagos por minuto", 0, apilado=True, barras=True, estilo_umbral="off",
                   colores_fijos={"aprobado": "green", "rechazado": "orange", "error": "red"}))
    P.append(stat("Monto aprobado en el período", "Suma de los pagos aprobados (pie o reserva) en pesos.",
                  (19, 21, 5, 8), [tgt("sum(increase(monto_transado_clp_total[$__range]))", "Monto aprobado", "A", True)],
                  "prefix:CLP ", pasos((AZUL, None)), 0, "area", "value"))
    return tablero("andys-negocio", "AndysMotors · 2 · Negocio (gerencia comercial)",
                   ["andysmotors", "eft", "negocio"], P,
                   descripcion="AC-2 del post-mortem: agendamientos, oportunidades y pagos en lenguaje ejecutivo.")


# =============================================================================
# 3. COSTOS Y PERDIDAS - gerencia general y finanzas
# =============================================================================
PERDIDA_AGENDA = ("clamp_min(sum(increase(agendamientos_solicitados_total[{v}])) - "
                  "sum(increase(agendamientos_confirmados_total[{v}])), 0) * $valor_agendamiento")
PERDIDA_CRM = ("clamp_min(sum(increase(oportunidades_creadas_total[{v}])) - "
               "sum(increase(oportunidades_vinculadas_total[{v}])), 0) * $valor_oportunidad")
PERDIDA_PAGOS = ('clamp_min((sum(increase(pagos_total{{resultado=~"rechazado|error"}}[{v}])) or vector(0)) - '
                 "$tasa_rechazo_normal * sum(increase(pagos_total[{v}])), 0) * $prob_abandono * $valor_reserva")


def costos():
    global _ids
    _ids = iter(range(1, 1000))
    variables = [{"type": "constant", "name": n, "query": v, "label": d, "description": d, "hide": 2,
                  "skipUrlSync": False} for n, (v, d) in PARAMETROS.items()]
    anual_clp = "($costo_obs_mensual_usd * 12 * $usd_clp)"
    r = "$__range"
    m = "1m"
    total_rango = f"({PERDIDA_AGENDA.format(v=r)}) + ({PERDIDA_CRM.format(v=r)}) + ({PERDIDA_PAGOS.format(v=r)})"

    P = []
    P.append(texto("Cómo se calcula", (0, 0, 24, 4),
        "**¿Cuánto dinero estamos perdiendo ahora y cuanto cuesta evitarlo?** Valores del post-mortem (4.2): "
        "visita no guardada = **CLP 279.720** · oportunidad sin cliente = **CLP 186.480** · "
        "pago fallido sobre el 4 % normal = 22 % de abandono x **CLP 1.132.200**. "
        "Costo de la observabilidad en producción = **USD 304,50/mes** (CLP 3,47 millones al año, finops/proyeccion.md). "
        "Semáforo de la pérdida: verde = 0 · naranjo = hay pérdida · rojo = ya se perdió más de lo que cuesta un año de observabilidad. "
        "*Nota: en la simulación el generador produce ~60 agendamientos por minuto (el incidente real tuvo 1,75), así que los montos "
        "demuestran la valorización de cada evento, no una estimación del incidente; la proyección usa las cifras del post-mortem.*"))

    P.append(fila("Pérdida en pesos", 4))
    P.append(stat("Pérdida estimada en el período (CLP)",
                  "Suma de las tres pérdidas en el rango de tiempo elegido (arriba a la derecha).",
                  (0, 5, 8, 7), [tgt(total_rango, "Pérdida total", "A", True)],
                  "prefix:CLP ", pasos((VERDE, None), (NARANJO, 1), (ROJO, 3471277)), 0, "none"))
    P.append(serie("Dinero que se pierde por minuto, por causa (CLP por minuto)",
                   "Ritmo de pérdida en cada minuto. Barras apiladas: la altura total es la pérdida por minuto.",
                   (8, 5, 16, 7),
                   [tgt(PERDIDA_AGENDA.format(v=m), "Visitas no guardadas", "A"),
                    tgt(PERDIDA_CRM.format(v=m), "Oportunidades sin cliente", "B"),
                    tgt(PERDIDA_PAGOS.format(v=m), "Pagos fallidos (sobre el 4 % normal)", "C")],
                   "prefix:CLP ", pasos((VERDE, None), (ROJO, 489000)), "CLP por minuto", 0, apilado=True,
                   barras=True, estilo_umbral="dashed", decimales=0,
                   colores_fijos={"Visitas no guardadas": "red", "Oportunidades sin cliente": "purple",
                                  "Pagos fallidos (sobre el 4 % normal)": "orange"}))
    P.append(bargauge("Pérdida por causa en el período (CLP)",
                      "Qué falla explica la mayor parte de la pérdida: orienta dónde actuar primero.",
                      (0, 12, 12, 6),
                      [tgt(PERDIDA_AGENDA.format(v=r), "Visitas no guardadas", "A", True),
                       tgt(PERDIDA_CRM.format(v=r), "Oportunidades sin cliente", "B", True),
                       tgt(PERDIDA_PAGOS.format(v=r), "Pagos fallidos", "C", True)],
                      "prefix:CLP ", pasos((VERDE, None), (NARANJO, 1), (ROJO, 1000000)), 0, None, 0))

    P.append(fila("Inversión anual en observabilidad vs. un solo incidente", 18))
    P.append(stat("Costo de la observabilidad durante el mismo período (CLP)",
                  "Costo mensual proyectado (USD 304,50) prorrateado a los segundos del rango elegido.",
                  (12, 12, 6, 6), [tgt(f"vector($costo_obs_mensual_usd * $usd_clp * $__range_s / 2592000)", "Costo", "A", True)],
                  "prefix:CLP ", pasos((AZUL, None)), 0, "none", "value"))
    P.append(stat("Pérdida / costo de observar (veces)",
                  "Cuántas veces la pérdida del período supera lo que cuesta observar ese mismo período.",
                  (18, 12, 6, 6),
                  [tgt(f"({total_rango}) / vector($costo_obs_mensual_usd * $usd_clp * $__range_s / 2592000)", "Veces", "A", True)],
                  "x", pasos((VERDE, None), (NARANJO, 1), (ROJO, 10)), 0, "none"))
    P.append(stat("Costo anual de la observabilidad (CLP)", "USD 304,50 al mes x 12 x CLP 950.",
                  (0, 19, 8, 6), [tgt(f"vector({anual_clp})", "Costo anual", "A", True)],
                  "prefix:CLP ", pasos((AZUL, None)), 0, "none", "value"))
    P.append(stat("Minutos de 'agenda silenciosa' que pagan un año de observabilidad",
                  "Costo anual / pérdida por minuto del incidente real (1,748 visitas x CLP 279.720 = CLP 489.007/min).",
                  (8, 19, 8, 6),
                  [tgt(f"vector({anual_clp} / ($agendamientos_min_pm * $valor_agendamiento))", "Minutos", "A", True)],
                  "m", pasos((VERDE, None)), 1, "none"))
    P.append(stat("Impacto directo del incidente INC-2026-1114 (CLP)",
                  "Post-mortem 4.3: CLP 154.843.440 en 4 h 38 min sin ninguna alerta.",
                  (16, 19, 8, 6), [tgt("vector(154843440)", "Incidente real", "A", True)],
                  "prefix:CLP ", pasos((ROJO, None)), 0, "none"))
    return tablero("andys-costos", "AndysMotors · 3 · Costos y Pérdidas (gerencia y finanzas)",
                   ["andysmotors", "eft", "finops"], P, variables,
                   descripcion="AC-3 del post-mortem: pérdida en CLP en tiempo real junto al costo de observar.")


def main():
    SALIDA.mkdir(parents=True, exist_ok=True)
    for nombre, fn in [("01-infraestructura.json", infraestructura), ("02-negocio.json", negocio),
                       ("03-costos-perdidas.json", costos)]:
        tablero_json = fn()
        (SALIDA / nombre).write_text(json.dumps(tablero_json, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
        tipos = {p["type"] for p in tablero_json["panels"] if p["type"] not in ("row", "text")}
        n = sum(1 for p in tablero_json["panels"] if p["type"] not in ("row", "text"))
        print(f"{nombre}: {n} paneles, tipos {sorted(tipos)}")


if __name__ == "__main__":
    main()
