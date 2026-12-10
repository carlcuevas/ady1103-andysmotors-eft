# FinOps: etiquetado y proyección financiera

Este documento cubre las acciones AC-6 (etiquetado de todos los recursos de observabilidad para atribuir su costo) y AC-7 (proyección financiera del costo anual frente a las pérdidas evitables). Corresponde a los indicadores 8 y 9 de la pauta y a los indicadores 15 y 16 de la defensa.

## 1. Taxonomía de etiquetas (continuidad de la EP4)

Se mantiene la taxonomía de 5 claves obligatorias de la EP4. Claves en PascalCase sin tildes; valores en minúsculas con guiones, salvo el código `CC-####`.

| Clave | Pregunta que responde | Valor en la EFT |
|---|---|---|
| `Entorno` | ¿En qué etapa está el recurso? | `laboratorio` |
| `Responsable` | ¿Qué equipo responde por el recurso y su gasto? | `equipo-sre` |
| `CentroDeCostos` | ¿A qué presupuesto se imputa? | `CC-1001` (TI Observabilidad) |
| `Proyecto` | ¿Qué iniciativa justifica el recurso? | `andysmotors-observabilidad` |
| `Plataforma` | ¿A qué sistema del negocio sirve? | `agenda`, `crm`, `pagos` o `transversal` |

**Cómo se aplica: como código.** Terraform aplica las 5 claves a todos los recursos con `default_tags` del proveedor (`terraform/providers.tf`). Es la versión preventiva de la SCP propuesta en la EP4: un recurso no puede nacer sin dueño.

### Recursos y su etiquetado

| Recurso | ¿Etiquetado? | Cómo | Plataforma |
|---|---|---|---|
| Instancia EC2 `andysmotors-eft` | Sí | `default_tags` | transversal |
| **Volumen EBS raíz** | Sí | `root_block_device.tags` (no hereda `default_tags`) | transversal |
| **Interfaz de red (ENI)** | Sí | `aws_ec2_tag`, una clave por recurso (la crea EC2, no Terraform) | transversal |
| Security Group | Sí | `default_tags` | transversal |
| Log Group `/andysmotors/plataformas` | Sí | `default_tags` | transversal |
| Tópico SNS `andysmotors-alertas` | Sí | `default_tags` | transversal |
| Alarma AgendaSilenciosa | Sí | `default_tags` + `Plataforma` | agenda |
| Alarma CRM-OportunidadesHuerfanas | Sí | `default_tags` + `Plataforma` | crm |
| Alarmas Pagos-TasaRechazo y Pagos-Lentos | Sí | `default_tags` + `Plataforma` | pagos |
| Alarma BD-Lenta | Sí | `default_tags` | transversal |
| Dashboard de CloudWatch | **No admite etiquetas** | Convención de nombre `AndysMotors-` + Cost Category | transversal |
| 12 filtros métricos | **No admiten etiquetas** | Su costo aparece como métricas personalizadas del namespace `AndysMotors` | transversal |
| Suscripción SNS | **No admite etiquetas** | Hereda la atribución del tópico | transversal |

**Cierre de los hallazgos de la EP4.** En la EP4 la cobertura fue del 88 % (8 de 9 recursos etiquetables) y se identificaron como riesgo los recursos secundarios. En la EFT el volumen EBS y la ENI, que son los "recursos secundarios" que menciona la pauta, se etiquetan explícitamente. La meta es **100 % de cobertura sobre los recursos etiquetables**.

**Asignación del costo no etiquetable.** El costo del dashboard (USD 3/mes desde el cuarto) se reparte con una **Cost Category** "AndysMotors-Observabilidad" que agrupa el tipo de uso `DashboardsUsageHour` cuyo nombre empieza con `AndysMotors-` y lo imputa a `CC-1001`.

### Evidencia (Learner Lab)

En la EP4 Tag Editor quedó denegado en el Learner Lab (`resource-explorer-2:Search`). La evidencia se obtiene con la misma API que usa Tag Editor:

```bash
aws resourcegroupstaggingapi get-resources \
  --tag-filters Key=Proyecto,Values=andysmotors-observabilidad \
  --query 'ResourceTagMappingList[].{Recurso:ResourceARN, CentroDeCostos:Tags[?Key==`CentroDeCostos`]|[0].Value, Plataforma:Tags[?Key==`Plataforma`]|[0].Value, Responsable:Tags[?Key==`Responsable`]|[0].Value}' \
  --output table
```

El script `scripts/eft.sh etiquetas` ejecuta esta consulta y guarda la salida en `evidencias/bitacora/etiquetas.txt`. Captura: `evidencias/capturas/finops-1-etiquetas.png`, además de una captura de la pestaña **Etiquetas** de la instancia, el volumen y la ENI.

## 2. Proyección financiera (AC-7)

**Método.** Se usa el mismo de la EP4: precios de lista de us-east-1 y el Escenario B (optimizado) de AWS Pricing Calculator para 30 instancias. A eso se suma lo que agrega la EFT: el servidor de Prometheus y Grafana, el dashboard unificado, los filtros y las alarmas de negocio. Las pérdidas salen del post-mortem (secciones 3, 4.2 y 4.3).

**Supuesto central.** La pérdida de cada falla es proporcional al tiempo que estuvo activa. Detectar antes acorta la falla y reduce la pérdida en la misma proporción. El supuesto es conservador, porque no cuenta el daño reputacional: 38 reseñas de una estrella en 48 horas.

**Regenerar con el MTTD medido.** Después de la simulación, reemplaza el MTTD supuesto (6 min) por el medido:

```bash
python3 scripts/tiempos_deteccion.py --bitacora <csv> --historial <json> --velocidad 6
python3 finops/modelo_financiero.py --mttd <minutos medidos>  > finops/proyeccion_medida.md
```

> Las tablas siguientes se generaron con `python3 finops/modelo_financiero.py --mttd 6`.

### A. Costo de la observabilidad en produccion (us-east-1, precios de lista)

| Componente | USD/mes | Calculo |
|---|---:|---|
| CloudWatch: Escenario B de la EP4 (metricas, API, logs, alarmas) | USD 264,28 | AWS Pricing Calculator, EP4 tabla 15 |
| Metricas personalizadas de los 12 filtros metricos de la EFT | USD 3,60 | 12 series x USD 0,30 |
| Alarmas de la EFT (5 alarmas; la de Metric Math cuenta 2 metricas) | USD 0,60 | 6 metricas de alarma x USD 0,10 |
| Dashboard unificado del incidente (el 4.o; los 3 primeros son gratis) | USD 3,00 | 1 dashboard x USD 3,00 |
| Servidor de monitoreo t3.medium 24x7 (Prometheus + Grafana) | USD 30,37 | USD 0,0416/h x 730 h |
| Disco gp3 de 30 GB del servidor de monitoreo | USD 2,40 | 30 GB x USD 0,08/GB-mes |
| Consultas de Logs Insights del dashboard (~50 GB escaneados/mes) | USD 0,25 | 50 GB x USD 0,005/GB |
| Notificaciones SNS por correo (bajo 1.000/mes: capa gratuita) | USD 0,00 | 1.000 correos/mes gratis |
| **Total mensual** | **USD 304,50** | |
| **Total anual** | **USD 3.653,98** | = **CLP 3.471.277** a CLP 950 |

### B. Punto de equilibrio

- Perdida por minuto de agenda silenciosa en el incidente real: 486 / 278 min = 1,748 agendamientos x CLP 279.720 = **CLP 489.007 por minuto**.
- Un ano de observabilidad (CLP 3.471.277) equivale a **7,1 minutos** de esa sola falla.
- El incidente completo (CLP 154.843.440) equivale a **44,6 anos** de observabilidad.

### C. Perdida evitada por incidente con MTTD = 6 min (antes: 188 min)

Respuesta = minutos desde la alerta hasta mitigar (reconocer + corregir). 30 = optimista (MTTA 15 + rollback 15); 60 = base; 90 = pesimista, similar a lo que tomo el 14 de noviembre despues de declarar el Nivel 1.

| Escenario de respuesta | Falla | Duracion real | Duracion con la solucion | Perdida original | Evitada |
|---|---|---:|---:|---:|---:|
| 30 min | agenda_silenciosa | 278 min | 36 min | CLP 88.683.840 | CLP 77.199.602 (87%) |
| 30 min | crm_huerfano | 145 min | 36 min | CLP 12.121.200 | CLP 9.111.799 (75%) |
| 30 min | pagos (gateway_lento + gateway_rechazos) | 160 min | 36 min | CLP 53.213.400 | CLP 41.240.385 (78%) |
| **30 min** | **Total evitado por incidente** | | | | **CLP 127.551.785** |
| 60 min | agenda_silenciosa | 278 min | 66 min | CLP 88.683.840 | CLP 67.629.403 (76%) |
| 60 min | crm_huerfano | 145 min | 66 min | CLP 12.121.200 | CLP 6.603.964 (54%) |
| 60 min | pagos (gateway_lento + gateway_rechazos) | 160 min | 66 min | CLP 53.213.400 | CLP 31.262.872 (59%) |
| **60 min** | **Total evitado por incidente** | | | | **CLP 105.496.240** |
| 90 min | agenda_silenciosa | 278 min | 96 min | CLP 88.683.840 | CLP 58.059.205 (65%) |
| 90 min | crm_huerfano | 145 min | 96 min | CLP 12.121.200 | CLP 4.096.130 (34%) |
| 90 min | pagos (gateway_lento + gateway_rechazos) | 160 min | 96 min | CLP 53.213.400 | CLP 21.285.360 (40%) |
| **90 min** | **Total evitado por incidente** | | | | **CLP 83.440.694** |

### D. Retorno anual de la inversion (ROI)

ROI = (perdida evitada en el ano - costo anual) / costo anual.

| Respuesta | Incidentes/ano | Perdida evitada/ano | Costo anual | Beneficio neto | ROI |
|---|---:|---:|---:|---:|---:|
| 30 min | 1 | CLP 127.551.785 | CLP 3.471.277 | CLP 124.080.508 | 36x |
| 30 min | 2 | CLP 255.103.571 | CLP 3.471.277 | CLP 251.632.293 | 72x |
| 30 min | 4 | CLP 510.207.141 | CLP 3.471.277 | CLP 506.735.864 | 146x |
| 60 min | 1 | CLP 105.496.240 | CLP 3.471.277 | CLP 102.024.963 | 29x |
| 60 min | 2 | CLP 210.992.480 | CLP 3.471.277 | CLP 207.521.202 | 60x |
| 60 min | 4 | CLP 421.984.959 | CLP 3.471.277 | CLP 418.513.682 | 121x |
| 90 min | 1 | CLP 83.440.694 | CLP 3.471.277 | CLP 79.969.417 | 23x |
| 90 min | 2 | CLP 166.881.389 | CLP 3.471.277 | CLP 163.410.111 | 47x |
| 90 min | 4 | CLP 333.762.777 | CLP 3.471.277 | CLP 330.291.500 | 95x |


## 3. Optimización y decisiones FinOps de la arquitectura

| Decisión | Ahorro o control | Por qué no compromete la detección |
|---|---|---|
| Filtros métricos sobre logs en vez de `PutMetricData` | Cero llamadas a la API. En la EP4, la API era el 63,9 % del costo del diseño A | La métrica nace del mismo evento de log, con latencia de segundos |
| Métricas de alta resolución en Prometheus (gratis) y solo 12 métricas personalizadas en CloudWatch | Una serie en CloudWatch cuesta USD 0,30/mes; en Prometheus, solo disco | CloudWatch se reserva para lo que debe alarmar aunque la instancia caiga |
| Retención de logs de 7 días en el laboratorio y 30 en producción | Evita el almacenamiento acumulativo del hallazgo H2 | 30 días cubren el ciclo mensual del presupuesto de error |
| Retención de Prometheus de 15 días / 2 GB | Disco acotado (≤ 2 GB) | Cubre el análisis post-incidente; el histórico largo va a CloudWatch |
| Alarmas estándar de 60 s (no de alta resolución) | USD 0,10 por alarma en vez de 0,30 (hallazgo H5) | La CloudWatch Alarm evalúa cada minuto; el MTTD medido queda en minutos, no en horas |
| Monitoreo detallado de EC2 solo en el laboratorio | En producción, node_exporter da CPU cada 15 s sin costo; el monitoreo detallado costaría unos USD 2,10 por instancia al mes | Se usa en el laboratorio solo para la evidencia de "CPU en verde" |
| Una sola instancia en el laboratorio; monitoreo separado en producción | Menos cuota en el lab; en producción, USD 32,77/mes por un servidor dedicado | En producción el monitoreo no debe caer junto con lo que monitorea |

## 4. Presupuesto y alerta de costo (IL 4.3)

- **En producción:** un AWS Budget mensual de **USD 335** (el costo proyectado de USD 304,50 más un 10 % de margen) filtrado por `Proyecto = andysmotors-observabilidad`, con alertas al 80 % y al 100 % al correo de Finanzas. Se mantiene además la alarma de costo de la EP4 (Metric Math sobre `AWS/Usage`, umbral de USD 0,00225 cada 5 min).
- **En el Learner Lab:** Budgets y las Cost Allocation Tags se administran en la cuenta pagadora de AWS Academy. Si la creación queda denegada, documenta la captura del error como en la EP4 (`evidencias/capturas/finops-2-budget.png`).
