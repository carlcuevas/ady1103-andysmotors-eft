# =============================================================================
# outputs.tf - Datos que se necesitan despues del apply
# =============================================================================

output "instancia_id" {
  description = "ID de la instancia EC2 (para la consola y la evidencia de etiquetas)."
  value       = aws_instance.eft.id
}

output "ip_publica" {
  description = "IP publica actual. Cambia si la instancia se detiene y se vuelve a encender."
  value       = aws_instance.eft.public_ip
}

output "sitio_publico" {
  description = "Sitio de AndysMotors a traves de HAProxy."
  value       = "http://${aws_instance.eft.public_ip}"
}

output "grafana" {
  description = "Grafana (usuario admin, clave definida en terraform.tfvars). Solo accesible desde admin_cidr."
  value       = "http://${aws_instance.eft.public_ip}:3000"
}

output "prometheus" {
  description = "Prometheus: revisar Status > Targets antes de simular. Solo accesible desde admin_cidr."
  value       = "http://${aws_instance.eft.public_ip}:9090/targets"
}

output "dashboard_cloudwatch" {
  description = "Dashboard unificado del incidente en la consola de CloudWatch."
  value       = "https://${var.aws_region}.console.aws.amazon.com/cloudwatch/home?region=${var.aws_region}#dashboards/dashboard/${aws_cloudwatch_dashboard.incidente.dashboard_name}"
}

output "log_group" {
  description = "Log Group centralizado."
  value       = aws_cloudwatch_log_group.plataformas.name
}

output "sns_topic_arn" {
  description = "Topico SNS de soporte. Confirmar la suscripcion del correo antes de simular."
  value       = aws_sns_topic.alertas.arn
}

output "alarmas" {
  description = "Nombres de las cinco alarmas operativas."
  value = [
    aws_cloudwatch_metric_alarm.agenda_silenciosa.alarm_name,
    aws_cloudwatch_metric_alarm.crm_huerfano.alarm_name,
    aws_cloudwatch_metric_alarm.pagos_rechazos.alarm_name,
    aws_cloudwatch_metric_alarm.pagos_lentos.alarm_name,
    aws_cloudwatch_metric_alarm.bd_lenta.alarm_name,
  ]
}

output "conexion_ssh" {
  description = "Conexion por SSH desde CloudShell o la terminal del Learner Lab."
  value       = "ssh -i ~/.ssh/labsuser.pem ec2-user@${aws_instance.eft.public_ip}"
}
