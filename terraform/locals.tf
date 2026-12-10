# =============================================================================
# locals.tf - Valores derivados y taxonomia de etiquetas
# =============================================================================

locals {
  # Nombre comun de la solucion. Todos los recursos empiezan asi para poder
  # identificarlos aunque no admitan etiquetas (dashboards, filtros metricos).
  nombre = "${var.prefijo}-eft"

  # Namespace de las metricas personalizadas derivadas de logs. Es el mismo
  # de la EP3, para mantener la continuidad de las series y los dashboards.
  namespace = "AndysMotors"

  # Log Group centralizado de las seis plataformas (accion AC-4).
  log_group = "/andysmotors/plataformas"

  # Plataformas del caso. Cada una escribe /var/log/andysmotors/<p>.log y
  # recibe un Log Stream con su propio nombre.
  plataformas = ["web", "stock", "agenda", "crm", "pagos", "gateway"]

  # ---------------------------------------------------------------------------
  # Taxonomia FinOps de la EP4 (5 claves obligatorias)
  # ---------------------------------------------------------------------------
  # Entorno         : etapa del ciclo de vida del recurso.
  # Responsable     : equipo (nunca una persona) que responde por el gasto.
  # CentroDeCostos  : presupuesto al que se imputa. CC-1001 = TI Observabilidad.
  # Proyecto        : iniciativa que justifica el recurso.
  # Plataforma      : sistema del negocio al que sirve ("transversal" si es
  #                   compartido). Se sobrescribe por recurso cuando aplica.
  tags_base = {
    Entorno        = "laboratorio"
    Responsable    = "equipo-sre"
    CentroDeCostos = "CC-1001"
    Proyecto       = "andysmotors-observabilidad"
    Plataforma     = "transversal"
  }

  # Etiquetas para recursos que NO heredan default_tags (volumen EBS e
  # interfaz de red): se repite la taxonomia completa mas el nombre.
  tags_recursos_secundarios = merge(local.tags_base, {
    Name = local.nombre
  })
}
