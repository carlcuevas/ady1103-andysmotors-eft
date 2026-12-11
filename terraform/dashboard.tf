# =============================================================================
# dashboard.tf - Dashboard unificado del incidente en CloudWatch (AC-4)
# =============================================================================
# Un solo tablero que CENTRALIZA las metricas criticas obtenidas al procesar los
# logs del incidente (pauta, indicador 6). Se ordena en filas, de lo ejecutivo a
# lo tecnico, como se lee durante un incidente:
#   Fila 1  Contexto y como leer el tablero (texto).
#   Fila 2  Negocio: exito de agenda vs. SLO y estado de las 5 alarmas.
#   Fila 3  Eventos de negocio perdidos, tasa de rechazo y lentitud.
#   Fila 4  Logs Insights: impacto por sucursal y p95 por plataforma.
#   Fila 5  Logs Insights: errores agrupados y ultimos eventos criticos.
#   Fila 6  Infraestructura (metricas prefabricadas de EC2 y del agente):
#           demuestran que la infraestructura NO vio el incidente.
#
# Los dashboards de CloudWatch no admiten etiquetas (hallazgo H4 de la EP4):
# se identifican por el prefijo "AndysMotors-" y su costo se reparte con una
# Cost Category (README, seccion 4.4).
# =============================================================================

locals {
  # Origen de todas las consultas de Logs Insights del tablero. Se excluye el
  # evento administrativo del laboratorio ("escenario de falla modificado"):
  # no existe en un incidente real (advertencia del README del docente).
  fuente_logs = "SOURCE '${local.log_group}'"

  # Estilo comun de las anotaciones horizontales (umbrales SLO/SLA).
  color_slo = "#ff7f0e" # ambar: incumple el SLO (objetivo interno)
  color_sla = "#d62728" # rojo: incumple el SLA (compromiso con el cliente)

  dashboard_widgets = [
    # ---------------------------------------------------------------- Fila 1
    {
      type   = "text"
      x      = 0
      y      = 0
      width  = 24
      height = 3
      properties = {
        markdown = join("\n", [
          "# AndysMotors · Incidente INC-2026-1114 · Tablero unificado de logs",
          "**Como leerlo:** de arriba hacia abajo. Fila 2 = ¿el negocio funciona? (SLO de exito de agenda >= 99 %). Filas 3 a 5 = ¿que falla y donde? (metricas derivadas de los logs y Logs Insights). Fila 6 = infraestructura: **verde durante todo el incidente**, igual que el 14 de noviembre.",
          "Fuente: Log Group `${local.log_group}` (6 Log Streams) · Namespace `${local.namespace}` · Lineas ambar = SLO · Lineas rojas = SLA · Hora en UTC (Chile continental = UTC-3).",
        ])
      }
    },

    # ---------------------------------------------------------------- Fila 2
    # Metric Math: 100 x (solicitados - descartados) / solicitados, con lineas
    # horizontales del SLO (99 %) y del SLA (98 %). Es el SLI que faltaba el 14-nov.
    {
      type   = "metric"
      x      = 0
      y      = 3
      width  = 14
      height = 7
      properties = {
        title   = "Exito de negocio de Agenda (%): agendamientos realmente guardados / solicitados"
        view    = "timeSeries"
        region  = var.aws_region
        period  = 60
        stat    = "Sum"
        stacked = false
        metrics = [
          [{ expression = "IF(sol > 0, 100 * (sol - desc) / sol, 100)", label = "Exito de agenda (%)", id = "e1", color = "#2ca02c" }],
          [local.namespace, "AgendamientosSolicitados", { id = "sol", visible = false }],
          [local.namespace, "AgendamientosDescartados", { id = "desc", visible = false }],
        ]
        yAxis = {
          left = { min = 0, max = 100, label = "% de agendamientos guardados", showUnits = false }
        }
        annotations = {
          horizontal = [
            { label = "SLO 99 %", value = 99, color = local.color_slo },
            { label = "SLA 98 %", value = 98, color = local.color_sla },
          ]
        }
      }
    },
    # Widget de alarmas: muestra en un solo lugar si alguna de las 5 esta en ALARM.
    {
      type   = "alarm"
      x      = 14
      y      = 3
      width  = 10
      height = 7
      properties = {
        title = "Estado de las 5 alarmas (cada una notifica a soporte por SNS)"
        alarms = [
          aws_cloudwatch_metric_alarm.agenda_silenciosa.arn,
          aws_cloudwatch_metric_alarm.crm_huerfano.arn,
          aws_cloudwatch_metric_alarm.pagos_rechazos.arn,
          aws_cloudwatch_metric_alarm.pagos_lentos.arn,
          aws_cloudwatch_metric_alarm.bd_lenta.arn,
        ]
        sortBy = "stateUpdatedTimestamp"
      }
    },

    # ---------------------------------------------------------------- Fila 3
    # Conteos por minuto de los filtros de negocio (descartados, huerfanas,
    # rechazados): cada punto es dinero perdido, por eso se suma (Sum, 60 s).
    {
      type   = "metric"
      x      = 0
      y      = 10
      width  = 10
      height = 6
      properties = {
        title   = "Eventos de negocio perdidos por minuto (derivados de logs)"
        view    = "timeSeries"
        region  = var.aws_region
        period  = 60
        stat    = "Sum"
        stacked = false
        metrics = [
          [local.namespace, "AgendamientosDescartados", { label = "Agendamientos descartados", color = "#d62728" }],
          [local.namespace, "OportunidadesSinCliente", { label = "Oportunidades sin cliente", color = "#9467bd" }],
          [local.namespace, "PagosRechazados", { label = "Pagos rechazados", color = "#ff7f0e" }],
        ]
        yAxis = {
          left = { min = 0, label = "eventos por minuto", showUnits = false }
        }
      }
    },
    # Misma expresion que la alarma Pagos-TasaRechazo; la anotacion marca el
    # umbral de 15 % para que se vea cuando la alarma esta por dispararse.
    {
      type   = "metric"
      x      = 10
      y      = 10
      width  = 7
      height = 6
      properties = {
        title  = "Tasa de rechazo de pagos (%)"
        view   = "timeSeries"
        region = var.aws_region
        period = 60
        stat   = "Sum"
        metrics = [
          [{ expression = "IF(proc > 0, 100 * rech / proc, 0)", label = "Rechazo (%)", id = "e2", color = "#ff7f0e" }],
          [local.namespace, "PagosRechazados", { id = "rech", visible = false }],
          [local.namespace, "PagosProcesados", { id = "proc", visible = false }],
        ]
        yAxis = {
          left = { min = 0, max = 100, label = "% de pagos", showUnits = false }
        }
        annotations = {
          horizontal = [
            { label = "Normal 4 %", value = 4, color = "#2ca02c" },
            { label = "Alarma ${var.umbral_pagos_rechazo_pct} %", value = var.umbral_pagos_rechazo_pct, color = local.color_sla },
          ]
        }
      }
    },
    # Compara pagos sobre 3 s (proveedor) con peticiones sobre 500 ms (base de
    # datos) para separar las dos causas de lentitud del incidente.
    {
      type   = "metric"
      x      = 17
      y      = 10
      width  = 7
      height = 6
      properties = {
        title  = "Lentitud por minuto: proveedor de pagos y base de datos"
        view   = "timeSeries"
        region = var.aws_region
        period = 60
        stat   = "Sum"
        metrics = [
          [local.namespace, "PagosLentos", { label = "Pagos > 3 s (proveedor)", color = "#8c564b" }],
          [local.namespace, "PeticionesLentasBD", { label = "Peticiones BD > ${var.latencia_lenta_bd_ms} ms", color = "#1f77b4" }],
        ]
        yAxis = {
          left = { min = 0, label = "peticiones por minuto", showUnits = false }
        }
        annotations = {
          horizontal = [
            { label = "Alarma pagos (${var.umbral_pagos_lentos})", value = var.umbral_pagos_lentos, color = local.color_sla },
            { label = "Alarma BD (${var.umbral_peticiones_lentas_bd})", value = var.umbral_peticiones_lentas_bd, color = local.color_slo },
          ]
        }
      }
    },

    # ---------------------------------------------------------------- Fila 4
    # Logs Insights: reconstruye la tabla 4.1 del post-mortem (perdidos por
    # sucursal) en vivo, a partir del campo "sucursal" del log JSON.
    {
      type   = "log"
      x      = 0
      y      = 16
      width  = 9
      height = 7
      properties = {
        title  = "Agendamientos perdidos por sucursal (Logs Insights)"
        region = var.aws_region
        view   = "bar"
        query  = "${local.fuente_logs} | filter mensaje = 'agendamiento descartado sin persistir' | stats count(*) as descartados by sucursal | sort descartados desc"
      }
    },
    # Logs Insights: p95 calculado desde duracion_ms de los logs, una segunda
    # fuente independiente de la latencia que mide Prometheus.
    {
      type   = "log"
      x      = 9
      y      = 16
      width  = 15
      height = 7
      properties = {
        title  = "Latencia p95 por plataforma en ms (Logs Insights) · SLO 2.000 ms · SLA 3.000 ms"
        region = var.aws_region
        view   = "timeSeries"
        query  = "${local.fuente_logs} | filter mensaje = 'peticion atendida' and ruta not like /health|metrics/ | stats pct(duracion_ms, 95) as p95_ms by servicio, bin(1m)"
      }
    },

    # ---------------------------------------------------------------- Fila 5
    # Logs Insights: agrupa warn/error por plataforma y mensaje, con el primer y
    # el ultimo evento, para fechar el inicio y el fin de cada falla.
    {
      type   = "log"
      x      = 0
      y      = 23
      width  = 10
      height = 7
      properties = {
        title  = "Eventos warn/error agrupados por plataforma y mensaje (Logs Insights)"
        region = var.aws_region
        view   = "table"
        query  = "${local.fuente_logs} | filter nivel in ['warn','error'] and mensaje != 'escenario de falla modificado' | stats count(*) as eventos by servicio, nivel, mensaje | sort eventos desc"
      }
    },
    # Logs Insights: lista los ultimos eventos criticos con su request_id, que
    # permite seguir una transaccion entre plataformas (trazabilidad).
    {
      type   = "log"
      x      = 10
      y      = 23
      width  = 14
      height = 7
      properties = {
        title  = "Ultimos eventos criticos con request_id para trazar la transaccion (Logs Insights)"
        region = var.aws_region
        view   = "table"
        query  = "${local.fuente_logs} | fields @timestamp, servicio, nivel, mensaje, sucursal, request_id | filter nivel in ['warn','error'] and mensaje != 'escenario de falla modificado' | sort @timestamp desc | limit 50"
      }
    },

    # ---------------------------------------------------------------- Fila 6
    # Metrica prefabricada de EC2 (IL 3.1): queda baja durante todo el incidente,
    # que es justamente el punto ciego que se quiere mostrar.
    {
      type   = "metric"
      x      = 0
      y      = 30
      width  = 8
      height = 6
      properties = {
        title  = "CPU de la instancia (%) · metrica prefabricada AWS/EC2"
        view   = "timeSeries"
        region = var.aws_region
        period = 60
        stat   = "Average"
        metrics = [
          ["AWS/EC2", "CPUUtilization", "InstanceId", aws_instance.eft.id, { label = "CPU (%)" }],
        ]
        yAxis = {
          left = { min = 0, max = 100, label = "% CPU", showUnits = false }
        }
        annotations = {
          horizontal = [
            { label = "Unica alarma previa al incidente: CPU > 80 %", value = 80, color = local.color_sla },
          ]
        }
      }
    },
    # Memoria del CloudWatch Agent (namespace CWAgent): EC2 no la mide por si solo.
    {
      type   = "metric"
      x      = 8
      y      = 30
      width  = 8
      height = 6
      properties = {
        title  = "Memoria usada (%) · CloudWatch Agent (EC2 no la ve)"
        view   = "timeSeries"
        region = var.aws_region
        period = 60
        stat   = "Average"
        metrics = [
          ["CWAgent", "mem_used_percent", "InstanceId", aws_instance.eft.id, { label = "Memoria (%)" }],
        ]
        yAxis = {
          left = { min = 0, max = 100, label = "% memoria", showUnits = false }
        }
      }
    },
    # Metric Math sobre PeticionesTotales y Respuestas5xx (sin /health ni
    # /metrics), con las lineas del SLO 99,5 % y del SLA 99 %.
    {
      type   = "metric"
      x      = 16
      y      = 30
      width  = 8
      height = 6
      properties = {
        title  = "Disponibilidad tecnica (%): respuestas no-5xx / total"
        view   = "timeSeries"
        region = var.aws_region
        period = 60
        stat   = "Sum"
        metrics = [
          [{ expression = "IF(tot > 0, 100 * (tot - e5) / tot, 100)", label = "Disponibilidad (%)", id = "e3", color = "#2ca02c" }],
          [local.namespace, "PeticionesTotales", { id = "tot", visible = false }],
          [local.namespace, "Respuestas5xx", { id = "e5", visible = false }],
        ]
        yAxis = {
          left = { min = 95, max = 100, label = "% disponibilidad", showUnits = false }
        }
        annotations = {
          horizontal = [
            { label = "SLO 99,5 %", value = 99.5, color = local.color_slo },
            { label = "SLA 99 %", value = 99, color = local.color_sla },
          ]
        }
      }
    },
  ]
}

resource "aws_cloudwatch_dashboard" "incidente" {
  dashboard_name = "AndysMotors-Incidente-INC-2026-1114"

  dashboard_body = jsonencode({
    # Rango por defecto: 2 horas cubren la simulacion completa (~62 min) mas
    # el antes y el despues.
    start          = "-PT2H"
    periodOverride = "inherit"
    widgets        = local.dashboard_widgets
  })
}
