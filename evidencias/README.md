# Evidencias de la corrida final (10-12-2026)

Todas las evidencias provienen de la ejecución real en el AWS Learner Lab (us-east-1): un ensayo a velocidad x12 y la **corrida final a velocidad x6**, que comenzó a las 20:47:04 UTC y terminó a las 21:48:44 UTC (17:47 a 18:49, hora de Chile). Los ejes de Prometheus y de los correos de AWS están en UTC; Grafana y la consola de CloudWatch, en hora de Chile (UTC-3).

| Carpeta | Contenido |
|---|---|
| [`bitacora/`](bitacora/) | Bitácora CSV de `simular_incidente.py` (cada falla con su hora de encendido y apagado) y la tabla de tiempos de detección que produce `scripts/tiempos_deteccion.py`. |
| [`capturas/`](capturas/) | 41 capturas de pantalla, con los nombres que usa el informe principal. |
| [`gif/`](gif/) | 7 grabaciones de los dashboards durante la simulación, aceleradas a unos 30 s cada una. |

## Resultado medido

| Falla | Alarma | Detección (s reales) | Vuelta a OK tras apagarla |
|---|---|---:|---:|
| `agenda_silenciosa` | AndysMotors-AgendaSilenciosa | 78 | 117 s |
| `db_lenta` | AndysMotors-BD-Lenta | 61 | 112 s |
| `gateway_lento` | AndysMotors-Pagos-Lentos | 69 | 118 s |
| `crm_huerfano` | AndysMotors-CRM-OportunidadesHuerfanas | 67 | 116 s |
| `gateway_rechazos` | AndysMotors-Pagos-TasaRechazo | 138 | 118 s |

**5 de 5 fallas detectadas, con una detección promedio de 83 s (MTTD de 1,4 min), frente a 188 min y 0 alertas en el post-mortem.**

## Índice de capturas

| Tema | Archivos |
|---|---|
| Arquitectura | `arq-1-ec2` (instancia t3.medium, LabRole, IMDSv2) · `arq-1b-ec2-etiquetas` |
| Prometheus | `prom-1-targets` y `prom-1b-targets` (9/9 UP) · `prom-2-up-sin-caidas` |
| PromQL | `promql-1-errores-5xx` · `promql-2-latencia-p95` · `promql-3-dependencias` · `promql-4-cpu` · `promql-5-exito-agenda` |
| Grafana | `grafana-0-carpeta` · `grafana-1-infra-db-lenta` · `grafana-1b-infra-sin-cambio` (el punto ciego) · `grafana-1c-dependencias` · `grafana-2-negocio-base` · `grafana-2-negocio-falla` |
| CloudWatch Logs | `traza-4-filtro`, `traza-4b-filtros`, `traza-4c-filtros` (Log Group y 11 filtros métricos) |
| Logs Insights | `logs-1-impacto-sucursal` · `logs-2-p95-minuto` · `logs-3-warn-error` · `logs-4-request-id` · `logs-5-pagos-minuto` |
| Dashboard unificado | `cw-1-dashboard` · `cw-2-cinco-alarmas` |
| Alarmas y SNS | `alarma-0-ok` (antes de simular) · `alarma-2-correo-sns`, `alarma-2b-correo-bd`, `alarma-2c-correo-rechazo` (ALARM) · `alarma-3-historial` · `alarma-4-suscripcion` · `alarma-5-correo-ok` y `alarma-5b` a `alarma-5e` (vuelta a OK de las 5) |
| FinOps | `finops-1b-ebs` · `finops-1c-eni` · `finops-2-budget` · `finops-2-facturacion` |

## Índice de GIF

| Archivo | Momento (hora de Chile) |
|---|---|
| `grafana-2-negocio.gif` | 17:59-18:02 · agenda silenciosa |
| `grafana-1-infraestructura.gif` | 18:07-18:11 · base de datos lenta, con la infraestructura en verde |
| `grafana-1c-proveedor.gif` | 18:13-18:16 · proveedor de pagos lento |
| `grafana-2b-crm-pagos.gif` | 18:18-18:25 · CRM sin cliente y rechazos de pagos |
| `grafana-3-costos.gif` | 18:27-18:29 · pérdida en CLP en vivo |
| `cloudwatch-dashboard.gif` | 18:30-18:32 · las 5 alarmas en ALARM |
| `grafana-4-recuperacion.gif` | 18:38-18:47 · recuperación |

El guion que se siguió para capturar y grabar está en [`../docs/guion-evidencias.md`](../docs/guion-evidencias.md).
