# Evidencias

| Carpeta | Contenido |
|---|---|
| `capturas/` | Capturas de pantalla (PNG). Los nombres son los que referencia el README principal. |
| `gif/` | Grabaciones de los dashboards reaccionando a la simulación (GIF). Si un video supera el límite de GitHub (100 MB), súbelo como enlace y deja el GIF aquí. |
| `bitacora/` | Bitácora CSV de `simular_incidente.py` y salidas de `scripts/eft.sh evidencias` (historial de alarmas, filtros, log group y etiquetas). |

El guion completo de qué capturar y cuándo está en [`../docs/guion-evidencias.md`](../docs/guion-evidencias.md).

## Checklist

- [ ] `capturas/arq-1-ec2.png` · `capturas/arq-2-verificar.png`
- [ ] `capturas/prom-1-targets.png` · `capturas/prom-2-up-sin-caidas.png`
- [ ] `capturas/promql-1-errores.png` … `capturas/promql-5-agenda.png`
- [ ] `capturas/logs-0-log-group.png` · `capturas/logs-1..5-*.png`
- [ ] `capturas/traza-1-log-local.png` … `capturas/traza-7-correo.png`
- [ ] `capturas/cw-1-dashboard.png`
- [ ] `capturas/alarma-0-ok.png` … `capturas/alarma-5-correo-ok.png`
- [ ] `capturas/finops-1-etiquetas.png` · `capturas/finops-1b-ebs-eni.png` · `capturas/finops-2-budget.png`
- [ ] `gif/grafana-1-infraestructura.gif` · `gif/grafana-2-negocio.gif` · `gif/grafana-3-costos.gif`
- [ ] `gif/cloudwatch-dashboard.gif` · `gif/traza-log-a-alarma.gif` · `gif/grafana-4-recuperacion.gif`
- [ ] `bitacora/bitacora_incidente_<fecha>.csv` · `bitacora/historial_alarmas.json` · `bitacora/etiquetas.txt`
