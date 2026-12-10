# =============================================================================
# compute.tf - Instancia EC2 unica: entorno del caso + stack de monitoreo
# =============================================================================
# Arquitectura elegida: UNA instancia t3.medium con
#   - el entorno de AndysMotors del docente (6 plataformas, PostgreSQL, HAProxy)
#   - el stack Open Source (Prometheus, Grafana, node_exporter)
#   - el CloudWatch Agent, que envia los logs a CloudWatch Logs
# y los servicios administrados de AWS (CloudWatch Logs, filtros metricos,
# alarmas, SNS y dashboard), definidos en cloudwatch.tf.
#
# Por que una sola instancia (justificacion completa en el README, 4.1):
#   - Un solo CloudWatch Agent lee los seis logs de /var/log/andysmotors.
#   - Prometheus alcanza los /metrics por localhost (sin IP privadas fijas).
#   - Menos cuota del Learner Lab y menos puntos de falla durante la grabacion
#     de evidencias.
# Limitacion asumida: si la instancia cae, cae tambien Prometheus/Grafana. Las
# alarmas de CloudWatch NO dependen de la instancia: siguen evaluando en AWS.
# En produccion se recomienda separar el monitoreo (costeado en finops/).
# =============================================================================

# --- Datos de la cuenta del Learner Lab --------------------------------------------

# VPC por defecto: el lab no requiere red propia y asi se evita crear un
# NAT Gateway, que consumiria el presupuesto en horas.
data "aws_vpc" "default" {
  default = true
}

# AMI mas reciente de Amazon Linux 2023 x86_64 publicada por Amazon (misma
# busqueda que el Terraform del docente en Casos/AndysMotors/infra).
data "aws_ami" "al2023" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["al2023-ami-2023.*-kernel-6.1-x86_64"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

# --- Grupo de seguridad ---------------------------------------------------------

resource "aws_security_group" "eft" {
  name        = "${local.nombre}-sg"
  description = "AndysMotors EFT: sitio publico, SSH y consolas de monitoreo solo para el administrador"
  vpc_id      = data.aws_vpc.default.id

  # SSH abierto porque EC2 Instance Connect se conecta desde rangos de AWS.
  # El acceso real lo controla la llave vockey.
  ingress {
    description = "SSH (EC2 Instance Connect)"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  # Sitio publico de AndysMotors a traves de HAProxy.
  ingress {
    description = "HTTP publico (HAProxy)"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  # Grafana: solo desde la IP del administrador (contiene datos de negocio).
  ingress {
    description = "Grafana"
    from_port   = 3000
    to_port     = 3000
    protocol    = "tcp"
    cidr_blocks = [var.admin_cidr]
  }

  # Prometheus: solo administrador (no tiene autenticacion propia).
  ingress {
    description = "Prometheus"
    from_port   = 9090
    to_port     = 9090
    protocol    = "tcp"
    cidr_blocks = [var.admin_cidr]
  }

  # Pagina de estado de HAProxy: solo administrador.
  ingress {
    description = "HAProxy stats"
    from_port   = 8404
    to_port     = 8404
    protocol    = "tcp"
    cidr_blocks = [var.admin_cidr]
  }

  # Salida libre: descargas (dnf, Docker Hub, GitHub) y envio a CloudWatch.
  egress {
    description = "Salida a Internet"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "${local.nombre}-sg"
  }
}

# --- Instancia EC2 ----------------------------------------------------------------

resource "aws_instance" "eft" {
  ami                    = data.aws_ami.al2023.id
  instance_type          = var.instance_type
  key_name               = var.key_name
  vpc_security_group_ids = [aws_security_group.eft.id]

  # Perfil preexistente del Learner Lab (el lab prohibe crear roles IAM).
  # Da al CloudWatch Agent permiso para escribir logs y metricas sin llaves.
  iam_instance_profile = "LabInstanceProfile"

  associate_public_ip_address = true

  # Monitoreo detallado: metricas de EC2 cada 1 minuto en vez de 5. La EP1
  # mostro que la ventana de 5 minutos diluyo el pico de CPU (30,26 %); en el
  # dashboard unificado la CPU se muestra cada minuto para demostrar que NO
  # se movio durante el incidente. Costo: se incluye en finops/.
  monitoring = true

  # Script de arranque: instala Docker y el agente, clona los dos repositorios
  # y levanta el entorno del caso y el stack de monitoreo.
  user_data = templatefile("${path.module}/templates/user_data.sh.tftpl", {
    repo_docente_url       = var.repo_docente_url
    repo_eft_url           = var.repo_eft_url
    repo_eft_ref           = var.repo_eft_ref
    admin_token            = var.admin_token
    db_password            = var.db_password
    grafana_admin_password = var.grafana_admin_password
  })

  # El user_data solo corre en el primer arranque: si cambia, se recrea la
  # instancia para que el cambio tenga efecto.
  user_data_replace_on_change = true

  # IMDSv2 obligatorio (buena practica de seguridad, igual que la EP4).
  metadata_options {
    http_endpoint = "enabled"
    http_tokens   = "required"
  }

  root_block_device {
    volume_size = var.root_volume_size
    volume_type = "gp3"
    encrypted   = true

    # El volumen raiz NO hereda default_tags del proveedor. Sin esta linea
    # quedaria como "recurso secundario sin etiquetar" (pauta, indicador 8).
    tags = merge(local.tags_recursos_secundarios, {
      Name = "${local.nombre}-root"
    })
  }

  tags = {
    Name = local.nombre
  }
}

# --- Etiquetas de la interfaz de red ------------------------------------------------
# La ENI primaria la crea EC2 automaticamente y tampoco hereda default_tags.
# aws_ec2_tag etiqueta un recurso que Terraform no administra: una clave por
# recurso, por eso el for_each recorre la taxonomia completa.
resource "aws_ec2_tag" "eni" {
  for_each = local.tags_recursos_secundarios

  resource_id = aws_instance.eft.primary_network_interface_id
  key         = each.key
  value       = each.key == "Name" ? "${local.nombre}-eni" : each.value
}
