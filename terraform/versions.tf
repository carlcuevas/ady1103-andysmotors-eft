# =============================================================================
# versions.tf - Versiones minimas de Terraform y del proveedor de AWS
# EFT ADY1103 - AndysMotors - Incidente INC-2026-1114
# =============================================================================
# Se fijan las versiones para que el despliegue sea reproducible: la misma
# configuracion produce la misma infraestructura en cualquier sesion del
# Learner Lab, sin depender de cambios futuros del proveedor.
# =============================================================================

terraform {
  # Version minima de Terraform. CloudShell se uso con 1.10.5 en la EP3.
  required_version = ">= 1.5.0"

  required_providers {
    # Proveedor oficial de AWS. La rama 5.x soporta default_tags y todos los
    # recursos de CloudWatch, SNS y EC2 que usa este proyecto.
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.60"
    }
  }
}
