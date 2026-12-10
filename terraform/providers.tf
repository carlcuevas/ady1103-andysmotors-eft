# =============================================================================
# providers.tf - Proveedor de AWS y etiquetado FinOps por defecto
# =============================================================================
# default_tags aplica la taxonomia FinOps de la EP4 a TODOS los recursos que
# Terraform crea con este proveedor. Asi ningun recurso nace sin dueno: es la
# version "como codigo" de la SCP propuesta en la EP4, que impedia crear
# recursos sin CentroDeCostos.
#
# Excepciones conocidas (hallazgos de la EP4), que se resuelven aparte:
#   - El volumen EBS raiz y la interfaz de red de la EC2 no heredan
#     default_tags: se etiquetan explicitamente en compute.tf.
#   - Los dashboards y los filtros metricos de CloudWatch no admiten
#     etiquetas: se identifican por la convencion de nombre "AndysMotors-"
#     y su costo se reparte con una Cost Category (ver README, seccion FinOps).
# =============================================================================

provider "aws" {
  # Region del Learner Lab. Todos los precios de la proyeccion financiera se
  # calcularon para esta misma region (dimension "region" del costo, IL 4.1).
  region = var.aws_region

  default_tags {
    # Taxonomia de 5 claves de la EP4. Claves en PascalCase sin tildes;
    # valores en minusculas con guiones, salvo el codigo CC-####.
    tags = local.tags_base
  }
}
