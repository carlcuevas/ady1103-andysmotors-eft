# Proyección con el MTTD medido (corrida final 2026-12-10, x6)

## Escenario base: MTTD 1,4 min (latencia real de la cadena de alarmas)

### A. Costo de la observabilidad en producción (us-east-1, precios de lista)

| Componente | USD/mes | Calculo |
|---|---:|---|
| CloudWatch: Escenario B de la EP4 (métricas, API, logs, alarmas) | USD 264,28 | AWS Pricing Calculator, EP4 tabla 15 |
| Métricas personalizadas de los 11 filtros metricos de la EFT | USD 3,30 | 11 series x USD 0,30 |
| Alarmas de la EFT (5 alarmas; la de Metric Math cuenta 2 métricas) | USD 0,60 | 6 métricas de alarma x USD 0,10 |
| Dashboard unificado del incidente (el 4.o; los 3 primeros son gratis) | USD 3,00 | 1 dashboard x USD 3,00 |
| Servidor de monitoreo t3.medium 24x7 (Prometheus + Grafana) | USD 30,37 | USD 0,0416/h x 730 h |
| Disco gp3 de 30 GB del servidor de monitoreo | USD 2,40 | 30 GB x USD 0,08/GB-mes |
| Consultas de Logs Insights del dashboard (~50 GB escaneados/mes) | USD 0,25 | 50 GB x USD 0,005/GB |
| Notificaciones SNS por correo (bajo 1.000/mes: capa gratuita) | USD 0,00 | 1.000 correos/mes gratis |
| **Total mensual** | **USD 304,20** | |
| **Total anual** | **USD 3.650,38** | = **CLP 3.467.857** a CLP 950 |

### B. Punto de equilibrio

- Pérdida por minuto de agenda silenciosa en el incidente real: 486 / 278 min = 1,748 agendamientos x CLP 279.720 = **CLP 489.007 por minuto**.
- Un año de observabilidad (CLP 3.467.857) equivale a **7,1 minutos** de esa sola falla.
- El incidente completo (CLP 154.843.440) equivale a **44,7 años** de observabilidad.

### C. Pérdida evitada por incidente con MTTD = 1.4 min (antes: 188 min)

Respuesta = minutos desde la alerta hasta mitigar (reconocer + corregir). 30 = optimista (MTTA 15 + rollback 15); 60 = base; 90 = pesimista, similar a lo que tomó el 14 de noviembre después de declarar el Nivel 1.

| Escenario de respuesta | Falla | Duración real | Duración con la solución | Pérdida original | Evitada |
|---|---|---:|---:|---:|---:|
| 30 min | agenda_silenciosa | 278 min | 31.4 min | CLP 88.683.840 | CLP 78.667.032 (89%) |
| 30 min | crm_huerfano | 145 min | 31.4 min | CLP 12.121.200 | CLP 9.496.333 (78%) |
| 30 min | pagos (gateway_lento + gateway_rechazos) | 160 min | 31.4 min | CLP 53.213.400 | CLP 42.770.270 (80%) |
| **30 min** | **Total evitado por incidente** | | | | **CLP 130.933.636** |
| 60 min | agenda_silenciosa | 278 min | 61.4 min | CLP 88.683.840 | CLP 69.096.834 (78%) |
| 60 min | crm_huerfano | 145 min | 61.4 min | CLP 12.121.200 | CLP 6.988.499 (58%) |
| 60 min | pagos (gateway_lento + gateway_rechazos) | 160 min | 61.4 min | CLP 53.213.400 | CLP 32.792.758 (62%) |
| **60 min** | **Total evitado por incidente** | | | | **CLP 108.878.090** |
| 90 min | agenda_silenciosa | 278 min | 91.4 min | CLP 88.683.840 | CLP 59.526.635 (67%) |
| 90 min | crm_huerfano | 145 min | 91.4 min | CLP 12.121.200 | CLP 4.480.664 (37%) |
| 90 min | pagos (gateway_lento + gateway_rechazos) | 160 min | 91.4 min | CLP 53.213.400 | CLP 22.815.245 (43%) |
| **90 min** | **Total evitado por incidente** | | | | **CLP 86.822.545** |

### D. Retorno anual de la inversión (ROI)

ROI = (pérdida evitada en el año - costo anual) / costo anual.

| Respuesta | Incidentes/año | Pérdida evitada/año | Costo anual | Beneficio neto | ROI |
|---|---:|---:|---:|---:|---:|
| 30 min | 1 | CLP 130.933.636 | CLP 3.467.857 | CLP 127.465.778 | 37x |
| 30 min | 2 | CLP 261.867.271 | CLP 3.467.857 | CLP 258.399.414 | 75x |
| 30 min | 4 | CLP 523.734.543 | CLP 3.467.857 | CLP 520.266.685 | 150x |
| 60 min | 1 | CLP 108.878.090 | CLP 3.467.857 | CLP 105.410.233 | 30x |
| 60 min | 2 | CLP 217.756.180 | CLP 3.467.857 | CLP 214.288.323 | 62x |
| 60 min | 4 | CLP 435.512.360 | CLP 3.467.857 | CLP 432.044.503 | 125x |
| 90 min | 1 | CLP 86.822.545 | CLP 3.467.857 | CLP 83.354.687 | 24x |
| 90 min | 2 | CLP 173.645.089 | CLP 3.467.857 | CLP 170.177.232 | 49x |
| 90 min | 4 | CLP 347.290.178 | CLP 3.467.857 | CLP 343.822.321 | 99x |

## Escenario pesimista: MTTD 13,8 min (peor caso comprimido x6)

### A. Costo de la observabilidad en producción (us-east-1, precios de lista)

| Componente | USD/mes | Calculo |
|---|---:|---|
| CloudWatch: Escenario B de la EP4 (métricas, API, logs, alarmas) | USD 264,28 | AWS Pricing Calculator, EP4 tabla 15 |
| Métricas personalizadas de los 11 filtros metricos de la EFT | USD 3,30 | 11 series x USD 0,30 |
| Alarmas de la EFT (5 alarmas; la de Metric Math cuenta 2 métricas) | USD 0,60 | 6 métricas de alarma x USD 0,10 |
| Dashboard unificado del incidente (el 4.o; los 3 primeros son gratis) | USD 3,00 | 1 dashboard x USD 3,00 |
| Servidor de monitoreo t3.medium 24x7 (Prometheus + Grafana) | USD 30,37 | USD 0,0416/h x 730 h |
| Disco gp3 de 30 GB del servidor de monitoreo | USD 2,40 | 30 GB x USD 0,08/GB-mes |
| Consultas de Logs Insights del dashboard (~50 GB escaneados/mes) | USD 0,25 | 50 GB x USD 0,005/GB |
| Notificaciones SNS por correo (bajo 1.000/mes: capa gratuita) | USD 0,00 | 1.000 correos/mes gratis |
| **Total mensual** | **USD 304,20** | |
| **Total anual** | **USD 3.650,38** | = **CLP 3.467.857** a CLP 950 |

### B. Punto de equilibrio

- Pérdida por minuto de agenda silenciosa en el incidente real: 486 / 278 min = 1,748 agendamientos x CLP 279.720 = **CLP 489.007 por minuto**.
- Un año de observabilidad (CLP 3.467.857) equivale a **7,1 minutos** de esa sola falla.
- El incidente completo (CLP 154.843.440) equivale a **44,7 años** de observabilidad.

### C. Pérdida evitada por incidente con MTTD = 13.8 min (antes: 188 min)

Respuesta = minutos desde la alerta hasta mitigar (reconocer + corregir). 30 = optimista (MTTA 15 + rollback 15); 60 = base; 90 = pesimista, similar a lo que tomó el 14 de noviembre después de declarar el Nivel 1.

| Escenario de respuesta | Falla | Duración real | Duración con la solución | Pérdida original | Evitada |
|---|---|---:|---:|---:|---:|
| 30 min | agenda_silenciosa | 278 min | 43.8 min | CLP 88.683.840 | CLP 74.711.350 (84%) |
| 30 min | crm_huerfano | 145 min | 43.8 min | CLP 12.121.200 | CLP 8.459.762 (70%) |
| 30 min | pagos (gateway_lento + gateway_rechazos) | 160 min | 43.8 min | CLP 53.213.400 | CLP 38.646.232 (73%) |
| **30 min** | **Total evitado por incidente** | | | | **CLP 121.817.344** |
| 60 min | agenda_silenciosa | 278 min | 73.8 min | CLP 88.683.840 | CLP 65.141.152 (73%) |
| 60 min | crm_huerfano | 145 min | 73.8 min | CLP 12.121.200 | CLP 5.951.927 (49%) |
| 60 min | pagos (gateway_lento + gateway_rechazos) | 160 min | 73.8 min | CLP 53.213.400 | CLP 28.668.719 (54%) |
| **60 min** | **Total evitado por incidente** | | | | **CLP 99.761.798** |
| 90 min | agenda_silenciosa | 278 min | 103.8 min | CLP 88.683.840 | CLP 55.570.953 (63%) |
| 90 min | crm_huerfano | 145 min | 103.8 min | CLP 12.121.200 | CLP 3.444.093 (28%) |
| 90 min | pagos (gateway_lento + gateway_rechazos) | 160 min | 103.8 min | CLP 53.213.400 | CLP 18.691.207 (35%) |
| **90 min** | **Total evitado por incidente** | | | | **CLP 77.706.252** |

### D. Retorno anual de la inversión (ROI)

ROI = (pérdida evitada en el año - costo anual) / costo anual.

| Respuesta | Incidentes/año | Pérdida evitada/año | Costo anual | Beneficio neto | ROI |
|---|---:|---:|---:|---:|---:|
| 30 min | 1 | CLP 121.817.344 | CLP 3.467.857 | CLP 118.349.486 | 34x |
| 30 min | 2 | CLP 243.634.687 | CLP 3.467.857 | CLP 240.166.830 | 69x |
| 30 min | 4 | CLP 487.269.374 | CLP 3.467.857 | CLP 483.801.517 | 140x |
| 60 min | 1 | CLP 99.761.798 | CLP 3.467.857 | CLP 96.293.941 | 28x |
| 60 min | 2 | CLP 199.523.596 | CLP 3.467.857 | CLP 196.055.739 | 57x |
| 60 min | 4 | CLP 399.047.192 | CLP 3.467.857 | CLP 395.579.335 | 114x |
| 90 min | 1 | CLP 77.706.252 | CLP 3.467.857 | CLP 74.238.395 | 21x |
| 90 min | 2 | CLP 155.412.505 | CLP 3.467.857 | CLP 151.944.648 | 44x |
| 90 min | 4 | CLP 310.825.010 | CLP 3.467.857 | CLP 307.357.152 | 89x |
