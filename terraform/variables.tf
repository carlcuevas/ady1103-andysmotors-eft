# =============================================================================
# variables.tf - Parametros del despliegue
# =============================================================================
# Todos los valores que cambian entre sesiones o entre estudiantes estan aqui.
# Los obligatorios (sin default) se completan en terraform.tfvars, que NO se
# sube al repositorio (ver .gitignore): ahi van la IP de administracion, el
# correo y la clave de Grafana.
# =============================================================================

# --- Ubicacion y nombres -------------------------------------------------------

variable "aws_region" {
  description = "Region de AWS. El Learner Lab solo permite us-east-1 y us-west-2."
  type        = string
  default     = "us-east-1"
}

variable "prefijo" {
  description = "Prefijo de nombre de todos los recursos. Coincide con la convencion de nombres de la EP3 y la EP4."
  type        = string
  default     = "andysmotors"
}

# --- Acceso ------------------------------------------------------------------

variable "admin_cidr" {
  description = "IP publica del estudiante en formato CIDR (por ejemplo 200.1.2.3/32). Es la UNICA origen que puede abrir Grafana (3000), Prometheus (9090) y la pagina de HAProxy (8404)."
  type        = string

  validation {
    condition     = can(cidrhost(var.admin_cidr, 0))
    error_message = "admin_cidr debe ser un CIDR valido, por ejemplo 200.1.2.3/32."
  }
}

variable "key_name" {
  description = "Par de claves SSH. En el Learner Lab existe siempre 'vockey'."
  type        = string
  default     = "vockey"
}

variable "instance_type" {
  description = "Tipo de instancia. t3.medium (4 GiB) porque el entorno del caso (8 contenedores) mas el stack de monitoreo (3) suman 11 contenedores: con t3.small la instancia se queda sin memoria durante la simulacion (recomendacion del docente)."
  type        = string
  default     = "t3.medium"
}

variable "root_volume_size" {
  description = "Tamano del disco raiz en GiB. 30 GiB cubren imagenes Docker, la TSDB de Prometheus (tope de 2 GB) y los logs locales."
  type        = number
  default     = 30
}

# --- Repositorios ------------------------------------------------------------

variable "repo_docente_url" {
  description = "Repositorio publico del docente con el entorno del caso (demo/) y el script de simulacion (eft/)."
  type        = string
  default     = "https://github.com/asanchezo-duoc/ADY1103-Activities.git"
}

variable "repo_eft_url" {
  description = "Repositorio publico de ESTA solucion (configuracion de Prometheus, Grafana y CloudWatch Agent). La instancia lo clona al arrancar, por eso debe estar publicado antes del apply."
  type        = string
}

variable "repo_eft_ref" {
  description = "Rama o etiqueta del repositorio de la solucion que se despliega."
  type        = string
  default     = "main"
}

# --- Secretos del laboratorio ----------------------------------------------------

variable "admin_token" {
  description = "Token del panel de inyeccion de fallas. Debe coincidir con ANDYS_ADMIN_TOKEN al ejecutar simular_incidente.py."
  type        = string
  default     = "andys-lab"
  sensitive   = true
}

variable "db_password" {
  description = "Clave de PostgreSQL del entorno del caso. Reemplaza la del .env.example del docente."
  type        = string
  sensitive   = true
}

variable "grafana_admin_password" {
  description = "Clave del usuario admin de Grafana."
  type        = string
  sensitive   = true
}

# --- Alertamiento ------------------------------------------------------------

variable "correo_soporte" {
  description = "Correo de soporte que recibe las notificaciones de Amazon SNS. La suscripcion se debe CONFIRMAR desde el correo antes de simular."
  type        = string
}

# --- Retencion (FinOps) -----------------------------------------------------------

variable "retencion_logs_dias" {
  description = "Retencion del Log Group. 7 dias en el laboratorio; la recomendacion de produccion de la EP4 es 30 dias (cubre el ciclo mensual del presupuesto de error). Un Log Group que nunca expira fue el hallazgo H2 de la EP4."
  type        = number
  default     = 7
}

# --- Umbrales de las alarmas (deben coincidir con la seccion 4.3 del README) -------

variable "umbral_pagos_rechazo_pct" {
  description = "Porcentaje de pagos rechazados por minuto que dispara la alarma (2 minutos consecutivos). La tasa normal del proveedor es 4 % (post-mortem 4.2). 15 % es casi 4 veces la normal, un tercio del 45 % del incidente y deja la probabilidad de falsa alarma por azar bajo 0,1 % con ~25 pagos por minuto (calculo binomial en el README, 4.3)."
  type        = number
  default     = 15
}

variable "umbral_pagos_lentos" {
  description = "Pagos por minuto con duracion sobre 3 s (SLA de latencia del post-mortem 2.3) que disparan la alarma."
  type        = number
  default     = 3
}

variable "umbral_peticiones_lentas_bd" {
  description = "Peticiones por minuto de stock, agenda o CRM con duracion sobre 500 ms que disparan la alarma de base de datos lenta. 500 ms es el 25 % del SLO de 2 s y unas 10 veces la latencia normal: alerta temprana, porque en el incidente el p95 del sitio quedo 'al limite' (1,9 s) y un umbral en el SLO nunca habria sonado."
  type        = number
  default     = 10
}

variable "latencia_lenta_bd_ms" {
  description = "Duracion en milisegundos a partir de la cual una peticion de stock, agenda o CRM cuenta como lenta en el filtro metrico PeticionesLentasBD."
  type        = number
  default     = 500
}
