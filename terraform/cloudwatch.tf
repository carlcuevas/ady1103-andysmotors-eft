# =============================================================================
# cloudwatch.tf - Logs centralizados, metricas de negocio, SNS y alarmas
# =============================================================================
# Implementa las acciones correctivas del post-mortem:
#   AC-4  Centralizar los logs de las seis plataformas en CloudWatch Logs.
#   AC-5  Alarma de negocio sobre una metrica personalizada con aviso por SNS.
#
# Flujo (es la trazabilidad que se defiende en la presentacion, indicador 14):
#   app escribe JSON -> /var/log/andysmotors/<p>.log -> CloudWatch Agent ->
#   Log Group /andysmotors/plataformas (stream <p>) -> filtro metrico ->
#   metrica AndysMotors/<Nombre> (Sum por 60 s) -> alarma -> SNS -> correo.
#
# Se usan filtros metricos (y no un script con PutMetricData) porque:
#   1. La cadena log -> metrica -> alarma queda completa dentro de AWS, sin
#      un proceso extra en la instancia que pueda caerse.
#   2. No hay llamadas a la API de PutMetricData: fue el 63,9 % del costo del
#      diseno A en la EP4 (hallazgo H1).
#   3. Los filtros solo cuentan eventos POSTERIORES a su creacion, por eso
#      Terraform los crea antes de que se ejecute la simulacion.
# =============================================================================

# --- Log Group centralizado (AC-4) -------------------------------------------------

resource "aws_cloudwatch_log_group" "plataformas" {
  name = local.log_group

  # Retencion explicita. "Nunca expira" fue el hallazgo H2 de la EP4: el
  # almacenamiento crece cada mes aunque el trafico no crezca.
  retention_in_days = var.retencion_logs_dias

  tags = {
    Name = "${local.nombre}-logs"
  }
}

# --- Filtros metricos: de evento de log a metrica de negocio ------------------------
# Cada evento que cumple el patron suma 1 a la metrica. default_value = 0 hace
# que la serie sea continua: un minuto sin eventos vale 0, no "sin datos".
# Los patrones usan los campos del JSON que emite la app del caso
# (lib/logger.js y lib/servidor.js del repositorio del docente).

locals {
  filtros_metricos = {
    # ---- Agenda: exito de negocio (SLI corporativo >= 99 %) ----
    AgendamientosSolicitados = {
      # Denominador del SLI: todo POST al endpoint de agendamiento.
      patron = "{ $.servicio = \"agenda\" && $.mensaje = \"peticion atendida\" && $.metodo = \"POST\" && $.ruta = \"/api/agendamientos\" }"
    }
    AgendamientosDescartados = {
      # Falla silenciosa: la API respondio 201 pero no guardo (agenda_silenciosa).
      patron = "{ $.mensaje = \"agendamiento descartado sin persistir\" }"
    }

    # ---- CRM: oportunidades sin cliente (crm_huerfano) ----
    OportunidadesCreadas = {
      patron = "{ $.servicio = \"crm\" && $.mensaje = \"peticion atendida\" && $.metodo = \"POST\" && $.ruta = \"/api/oportunidades\" }"
    }
    OportunidadesSinCliente = {
      patron = "{ $.mensaje = \"oportunidad creada sin cliente asociado\" }"
    }

    # ---- Pagos: rechazos, errores y lentitud del proveedor ----
    PagosProcesados = {
      # Denominador de la tasa de rechazo: todo POST de pago, cualquier resultado.
      patron = "{ $.servicio = \"pagos\" && $.mensaje = \"peticion atendida\" && $.metodo = \"POST\" && $.ruta = \"/api/pagos\" }"
    }
    PagosRechazados = {
      # 402 = el proveedor rechazo la autorizacion (gateway_rechazos).
      patron = "{ $.servicio = \"pagos\" && $.mensaje = \"peticion atendida\" && $.ruta = \"/api/pagos\" && $.status = 402 }"
    }
    PagosLentos = {
      # Pagos sobre 3 s = SLA de latencia del post-mortem (gateway_lento).
      patron = "{ $.servicio = \"pagos\" && $.mensaje = \"peticion atendida\" && $.ruta = \"/api/pagos\" && $.duracion_ms > 3000 }"
    }

    # ---- Transversal: base de datos lenta (db_lenta) ----
    PeticionesLentasBD = {
      # Solo plataformas que consultan la base de datos directamente. Se
      # excluye pagos para no confundir la lentitud del proveedor externo
      # con la de la base de datos (aislamiento de la causa).
      patron = "{ $.mensaje = \"peticion atendida\" && $.duracion_ms > ${var.latencia_lenta_bd_ms} && ($.servicio = \"stock\" || $.servicio = \"agenda\" || $.servicio = \"crm\") }"
    }

    # ---- Disponibilidad tecnica (SLI >= 99,5 %) ----
    # Se excluyen /health (health checks de HAProxy cada 5 s) y /metrics
    # (scrapes de Prometheus cada 15 s): no son clientes y diluirian el SLI.
    PeticionesTotales = {
      patron = "{ $.mensaje = \"peticion atendida\" && $.ruta != \"/health\" && $.ruta != \"/metrics\" }"
    }
    Respuestas5xx = {
      patron = "{ $.mensaje = \"peticion atendida\" && $.status >= 500 && $.ruta != \"/health\" && $.ruta != \"/metrics\" }"
    }
    ErroresAplicacion = {
      # Cualquier evento de nivel error (timeouts, fallas del proveedor, BD).
      patron = "{ $.nivel = \"error\" }"
    }
  }
}

resource "aws_cloudwatch_log_metric_filter" "negocio" {
  for_each = local.filtros_metricos

  name           = "AndysMotors-${each.key}"
  log_group_name = aws_cloudwatch_log_group.plataformas.name
  pattern        = each.value.patron

  metric_transformation {
    name          = each.key
    namespace     = local.namespace
    value         = "1"
    default_value = "0"
    unit          = "Count"
  }
}

# --- Amazon SNS: canal de notificacion a soporte -------------------------------------

resource "aws_sns_topic" "alertas" {
  name = "${var.prefijo}-alertas"

  tags = {
    Name = "${var.prefijo}-alertas"
  }
}

# Suscripcion por correo. AWS envia un mensaje de confirmacion: hasta que se
# confirme, SNS NO entrega notificaciones (paso obligatorio antes de simular).
resource "aws_sns_topic_subscription" "correo_soporte" {
  topic_arn = aws_sns_topic.alertas.arn
  protocol  = "email"
  endpoint  = var.correo_soporte
}

# --- Alarmas operativas ---------------------------------------------------------------
# Criterios comunes (justificados en el README, seccion 4.3):
#   - Periodo de 60 s: la simulacion comprime el tiempo x6 (1 min real = 6 min
#     del incidente). Con 300 s, como en la EP3, cada punto equivaldria a
#     30 minutos del incidente y la deteccion se veria artificialmente lenta.
#   - treat_missing_data = notBreaching: sin trafico no hay falla (madrugada,
#     02:00-06:00). La ausencia total de logs se vigila aparte en Grafana.
#   - ok_actions: soporte recibe tambien el aviso de recuperacion, lo que
#     permite medir el tiempo de mitigacion con la misma evidencia.

# 1) AC-5. Agenda silenciosa: la falla que costo CLP 76 millones.
#    Umbral >= 1: el valor nominal es 0 (en operacion sana nunca se descarta un
#    agendamiento) y cada evento vale CLP 279.720 (post-mortem 4.2).
resource "aws_cloudwatch_metric_alarm" "agenda_silenciosa" {
  alarm_name        = "AndysMotors-AgendaSilenciosa"
  alarm_description = "CRITICA | agenda_silenciosa | Agendamientos confirmados al cliente (201) pero NO guardados. SLO exito de negocio >= 99 %. Cada evento = CLP 279.720 de valor esperado perdido. Runbook: README 4.3."

  namespace           = local.namespace
  metric_name         = "AgendamientosDescartados"
  statistic           = "Sum"
  period              = 60
  evaluation_periods  = 1
  datapoints_to_alarm = 1
  comparison_operator = "GreaterThanOrEqualToThreshold"
  threshold           = 1
  treat_missing_data  = "notBreaching"

  alarm_actions = [aws_sns_topic.alertas.arn]
  ok_actions    = [aws_sns_topic.alertas.arn]

  tags = {
    Plataforma = "agenda"
  }

  depends_on = [aws_cloudwatch_log_metric_filter.negocio]
}

# 2) CRM huerfano: oportunidades sin cliente. Valor nominal 0; cada evento
#    vale CLP 186.480. Umbral >= 1 por la misma logica que la agenda.
resource "aws_cloudwatch_metric_alarm" "crm_huerfano" {
  alarm_name        = "AndysMotors-CRM-OportunidadesHuerfanas"
  alarm_description = "ALTA | crm_huerfano | Oportunidades creadas sin cliente asociado: el vendedor no ve al cliente. Cada evento = CLP 186.480 de valor esperado. Runbook: README 4.3."

  namespace           = local.namespace
  metric_name         = "OportunidadesSinCliente"
  statistic           = "Sum"
  period              = 60
  evaluation_periods  = 1
  datapoints_to_alarm = 1
  comparison_operator = "GreaterThanOrEqualToThreshold"
  threshold           = 1
  treat_missing_data  = "notBreaching"

  alarm_actions = [aws_sns_topic.alertas.arn]
  ok_actions    = [aws_sns_topic.alertas.arn]

  tags = {
    Plataforma = "crm"
  }

  depends_on = [aws_cloudwatch_log_metric_filter.negocio]
}

# 3) Rechazos del proveedor de pagos. Se alarma sobre la TASA (Metric Math) y
#    no sobre el conteo, porque el conteo depende del volumen de trafico y la
#    tasa normal del proveedor es 4 %.
resource "aws_cloudwatch_metric_alarm" "pagos_rechazos" {
  alarm_name        = "AndysMotors-Pagos-TasaRechazo"
  alarm_description = "ALTA | gateway_rechazos | Tasa de pagos rechazados sobre ${var.umbral_pagos_rechazo_pct} % por 2 minutos (normal: 4 %). Cada pago fallido en exceso = 22 % x CLP 1.132.200. Runbook: README 4.3."

  comparison_operator = "GreaterThanThreshold"
  threshold           = var.umbral_pagos_rechazo_pct
  evaluation_periods  = 2
  datapoints_to_alarm = 2
  treat_missing_data  = "notBreaching"

  # e1 es la expresion evaluada. IF evita dividir por cero en minutos sin pagos.
  metric_query {
    id          = "e1"
    expression  = "IF(m_proc > 0, 100 * m_rech / m_proc, 0)"
    label       = "Tasa de rechazo de pagos (%)"
    return_data = true
  }

  metric_query {
    id          = "m_rech"
    return_data = false # solo la expresion e1 se evalua como alarma
    metric {
      namespace   = local.namespace
      metric_name = "PagosRechazados"
      stat        = "Sum"
      period      = 60
    }
  }

  metric_query {
    id          = "m_proc"
    return_data = false # solo la expresion e1 se evalua como alarma
    metric {
      namespace   = local.namespace
      metric_name = "PagosProcesados"
      stat        = "Sum"
      period      = 60
    }
  }

  alarm_actions = [aws_sns_topic.alertas.arn]
  ok_actions    = [aws_sns_topic.alertas.arn]

  tags = {
    Plataforma = "pagos"
  }

  depends_on = [aws_cloudwatch_log_metric_filter.negocio]
}

# 4) Proveedor de pagos lento. Un pago sobre 3 s incumple el SLA de latencia.
#    Umbral de 3 por minuto: degradacion sostenida, no un caso aislado.
resource "aws_cloudwatch_metric_alarm" "pagos_lentos" {
  alarm_name        = "AndysMotors-Pagos-Lentos"
  alarm_description = "ALTA | gateway_lento | ${var.umbral_pagos_lentos} o mas pagos por minuto sobre 3 s (SLA de latencia). La CPU no detecta esta falla. Runbook: README 4.3."

  namespace           = local.namespace
  metric_name         = "PagosLentos"
  statistic           = "Sum"
  period              = 60
  evaluation_periods  = 1
  datapoints_to_alarm = 1
  comparison_operator = "GreaterThanOrEqualToThreshold"
  threshold           = var.umbral_pagos_lentos
  treat_missing_data  = "notBreaching"

  alarm_actions = [aws_sns_topic.alertas.arn]
  ok_actions    = [aws_sns_topic.alertas.arn]

  tags = {
    Plataforma = "pagos"
  }

  depends_on = [aws_cloudwatch_log_metric_filter.negocio]
}

# 5) Base de datos lenta (degradacion transversal). Alerta TEMPRANA: en el
#    incidente el p95 del sitio llego a 1,9 s, "al limite" del SLO de 2 s; un
#    umbral en el SLO nunca se habria disparado.
resource "aws_cloudwatch_metric_alarm" "bd_lenta" {
  alarm_name        = "AndysMotors-BD-Lenta"
  alarm_description = "MEDIA | db_lenta | ${var.umbral_peticiones_lentas_bd} o mas peticiones por minuto de stock/agenda/CRM sobre ${var.latencia_lenta_bd_ms} ms (alerta temprana; SLO p95 2 s). Runbook: README 4.3."

  namespace           = local.namespace
  metric_name         = "PeticionesLentasBD"
  statistic           = "Sum"
  period              = 60
  evaluation_periods  = 1
  datapoints_to_alarm = 1
  comparison_operator = "GreaterThanOrEqualToThreshold"
  threshold           = var.umbral_peticiones_lentas_bd
  treat_missing_data  = "notBreaching"

  alarm_actions = [aws_sns_topic.alertas.arn]
  ok_actions    = [aws_sns_topic.alertas.arn]

  tags = {
    Plataforma = "transversal"
  }

  depends_on = [aws_cloudwatch_log_metric_filter.negocio]
}
