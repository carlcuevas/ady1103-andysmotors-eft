# Guion de evidencias: qué capturar, cuándo y con qué nombre

La defensa es **sin consola en vivo**, así que lo que no quede grabado aquí no existe en la presentación. Sigue este guion en orden. Todos los archivos van en `evidencias/` con el nombre exacto que referencia el README.

**Herramientas:** ScreenToGif (Windows) para los GIF; la herramienta Recortes (Win + Shift + S) para las capturas.

---

## Fase A: antes de simular (con la instancia ya desplegada)

| # | Qué | Dónde | Archivo |
|---|---|---|---|
| A1 | Instancia Running, t3.medium, pestaña **Etiquetas** visible | Consola EC2 | `capturas/arq-1-ec2.png` |
| A2 | Etiquetas del **volumen EBS** y de la **interfaz de red** | EC2 > Volúmenes / Interfaces de red | `capturas/finops-1b-ebs-eni.png` |
| A3 | Salida de `./eft/scripts/eft.sh verificar` (11 contenedores, 9 targets up, agente running) | Terminal de la instancia | `capturas/arq-2-verificar.png` |
| A4 | Status > Targets con los 9 targets **UP** | `http://IP:9090/targets` | `capturas/prom-1-targets.png` |
| A5 | Suscripción SNS **confirmada** (no "PendingConfirmation") | SNS > Temas > andysmotors-alertas | `capturas/alarma-4-suscripcion.png` |
| A6 | Las 5 alarmas en **OK** (o datos insuficientes) | CloudWatch > Alarmas | `capturas/alarma-0-ok.png` |
| A7 | Los 11 filtros métricos del Log Group | CloudWatch > Grupos de registros > /andysmotors/plataformas > Filtros de métricas | `capturas/traza-4-filtro.png` |
| A8 | Log Group con los 6 Log Streams y la retención de 7 días | CloudWatch > Grupos de registros | `capturas/logs-0-log-group.png` |
| A9 | Estado del agente (`amazon-cloudwatch-agent-ctl -a status`) | Terminal de la instancia | `capturas/traza-2-agente.png` |

**Preparación de Grafana para grabar.** Rango "Last 90 minutes" (o "Last 1 hour" al final) y refresco de **5 s**. Ten las 3 pestañas abiertas: Infraestructura, Negocio y Costos y Pérdidas. Pon el navegador a pantalla completa con F11 y un zoom que deje ver los títulos y las unidades.

## Fase B: corrida final (`./eft/scripts/eft.sh simular`, unos 62 minutos)

Anota la hora real de inicio. Con la velocidad x6, la línea de tiempo es:

| Minuto real | Evento | Qué grabar (GIF de 20 a 40 s, **antes → durante**) | Archivo |
|---|---|---|---|
| 10 → 14 | `agenda_silenciosa` ON (min 12) | **Negocio:** el gauge "Visitas guardadas" pasa de verde a rojo y las líneas pedidas/guardadas se separan | `gif/grafana-2-negocio.gif` |
| 12 → 14 | (misma falla) | **Infraestructura:** la CPU sigue verde y no hay errores. Es la prueba del punto ciego | `gif/grafana-1b-infra-sin-cambio.gif` |
| 13 → 15 | (misma falla) | **CloudWatch:** la alarma AgendaSilenciosa pasa a ALARM | captura `capturas/alarma-1-en-alarma.png` |
| 13 → 16 | (misma falla) | **Correo de SNS** con la hora visible | captura `capturas/alarma-2-correo-sns.png` |
| 14 | (misma falla) | Línea `agendamiento descartado sin persistir` en el archivo local: `tail -n 3 /var/log/andysmotors/agenda.log` | `capturas/traza-1-log-local.png` |
| 14 | (misma falla) | El mismo evento en el Log Stream `agenda` (CloudWatch Logs) | `capturas/traza-3-log-stream.png` |
| 15 | (misma falla) | Métrica `AndysMotors/AgendamientosDescartados` subiendo (CloudWatch > Métricas) | `capturas/traza-5-metrica.png` |
| 15 | (misma falla) | Detalle de la alarma con la línea del umbral cruzada | `capturas/traza-6-alarma.png` |
| 19 → 24 | `db_lenta` ON (min 21) | **Infraestructura:** el p95 de stock, CRM y web sube a ámbar; la CPU sigue verde | `gif/grafana-1-infraestructura.gif` |
| 26 → 30 | `gateway_lento` ON (min 27) | **Infraestructura:** el p95 de "gateway-externo" pasa a rojo (3-8 s) | (continúa el GIF anterior o `gif/grafana-1c-proveedor.gif`) |
| 30 → 36 | `crm_huerfano` (32) y `gateway_rechazos` (35) | **Negocio:** el gauge de oportunidades cae y la torta de pagos se llena de naranjo | `gif/grafana-2b-crm-pagos.gif` |
| 36 → 40 | Todas las fallas activas | **Costos y Pérdidas:** el contador de CLP sube y las barras de CLP por minuto crecen | `gif/grafana-3-costos.gif` |
| 40 → 43 | Pico del incidente | **CloudWatch:** dashboard unificado completo, con varias alarmas en ALARM | `gif/cloudwatch-dashboard.gif` y `capturas/cw-1-dashboard.png` |
| 48 → 60 | Las fallas se apagan | Negocio y Costos **vuelven a verde**: la recuperación también se ve | `gif/grafana-4-recuperacion.gif` |
| 50 → 62 | Correos de vuelta a OK | Correo "OK" de SNS | `capturas/alarma-5-correo-ok.png` |

> **Si algo falla a mitad de la corrida:** no la cortes. Graba lo que puedas y repite solo las capturas que falten en otra corrida. La bitácora de la corrida que uses en el README debe ser la misma de los GIF.

## Fase C: después de simular

| # | Qué | Cómo | Archivo |
|---|---|---|---|
| C1 | Bitácora CSV | `./eft/scripts/eft.sh bitacora` → copiar al repositorio | `bitacora/bitacora_incidente_<fecha>.csv` |
| C2 | Historial de alarmas, filtros, log group y etiquetas | CloudShell: `./scripts/eft.sh evidencias` | `bitacora/*.json`, `bitacora/*.txt` |
| C3 | Historial OK → ALARM → OK de cada alarma | CloudWatch > Alarmas > alarma > Historial | `capturas/alarma-3-historial.png` |
| C4 | Tabla de tiempos de detección | `python3 scripts/tiempos_deteccion.py --bitacora … --historial … --velocidad 6` | pegar en el README, 4.4.5 |
| C5 | Proyección con el MTTD medido | `python3 finops/modelo_financiero.py --mttd <medido>` | `finops/proyeccion_medida.md` |
| C6 | 5 consultas PromQL en Graph (rango de la simulación) | `http://IP:9090/graph` | `capturas/promql-1..5-*.png` |
| C7 | `up` en Graph durante los 62 min, sin huecos | consulta `up` | `capturas/prom-2-up-sin-caidas.png` |
| C8 | 5 consultas de Logs Insights (rango = ventana de la bitácora) | CloudWatch > Logs Insights | `capturas/logs-1..5-*.png` |
| C9 | Transacción trazada con `request_id` | Consulta 4 de Logs Insights | `capturas/logs-4-request-id.png` |
| C10 | Etiquetas por la Tagging API | Salida de `eft.sh evidencias` | `capturas/finops-1-etiquetas.png` |
| C11 | AWS Budget o el error del Learner Lab | Billing > Budgets | `capturas/finops-2-budget.png` |

**Al final:** `./scripts/eft.sh destruir` y confirma en la consola que no quedó nada.
