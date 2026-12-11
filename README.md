# AndysMotors · Plan de mejora de observabilidad tras el incidente INC-2026-1114

**Informe técnico ejecutivo · Evaluación Final Transversal · ADY1103 Monitoreo y Observabilidad**

[![Validación](https://github.com/carlcuevas/ady1103-andysmotors-eft/actions/workflows/validacion.yml/badge.svg)](https://github.com/carlcuevas/ady1103-andysmotors-eft/actions/workflows/validacion.yml)
![Fallas detectadas](https://img.shields.io/badge/fallas_detectadas-5_de_5-2ea44f)
![MTTD](https://img.shields.io/badge/MTTD-1%2C4_min_%28antes_188_min%29-2ea44f)
![Costo](https://img.shields.io/badge/costo-USD_304%2C20%2Fmes-blue)
![Etiquetado](https://img.shields.io/badge/recursos_etiquetados-100%25-blue)

![Terraform](https://img.shields.io/badge/Terraform-1.10-7B42BC?logo=terraform&logoColor=white)
![Prometheus](https://img.shields.io/badge/Prometheus-2.53-E6522C?logo=prometheus&logoColor=white)
![Grafana](https://img.shields.io/badge/Grafana-11.1-F46800?logo=grafana&logoColor=white)
![CloudWatch](https://img.shields.io/badge/Amazon_CloudWatch-Logs_%C2%B7_Alarmas_%C2%B7_SNS-FF4F8B?logo=amazoncloudwatch&logoColor=white)
![Docker](https://img.shields.io/badge/Docker_Compose-11_contenedores-2496ED?logo=docker&logoColor=white)

| | |
|---|---|
| **Estudiante** | Carlos Rodrigo Cuevas Núñez · carl.cuevasn@duocuc.cl |
| **Rol** | Ingeniero de Observabilidad e Infraestructura |
| **Docente** | Andrés Sánchez |
| **Caso** | AndysMotors, continuidad de la EP1 (niveles de servicio), EP2 (Prometheus/Grafana), EP3 (logs en CloudWatch) y EP4 (auditoría FinOps) |
| **Insumos del docente** | [POST-MORTEM.md](https://github.com/asanchezo-duoc/ADY1103-Activities/tree/main/Casos/AndysMotors/eft) y `simular_incidente.py` |
| **Entorno** | AWS Learner Lab · us-east-1 · Terraform · Docker Compose |
| **Fecha** | Diciembre de 2026 |

---

## Declaración de uso de Inteligencia Artificial

Sí se utilizaron herramientas de Inteligencia Artificial en este trabajo. El estudiante desplegó la infraestructura en su propia cuenta de AWS, ejecutó la simulación, obtuvo todas las capturas y grabaciones, validó los resultados y es responsable del contenido final.

| Aspecto | Detalle |
|---|---|
| **Herramienta** | Claude (Anthropic), modelo de lenguaje de gran tamaño, en la aplicación claude.ai con acceso a un entorno de trabajo. |
| **Propósito 1** | Analizar las instrucciones y la pauta de la EFT, el post-mortem y el script del docente, y planificar el trabajo para cumplir cada indicador. |
| **Propósito 2** | Desarrollar el repositorio: Terraform, configuración de Prometheus, reglas, dashboards de Grafana como código, configuración del CloudWatch Agent, filtros métricos, alarmas y scripts de apoyo. |
| **Propósito 3** | Validar la configuración antes de desplegarla en AWS: `promtool`, una réplica local del entorno del caso con la simulación del incidente y la prueba de los patrones de los filtros métricos contra logs reales. |
| **Propósito 4** | Modelo financiero, redacción de este informe, guion y archivo de la presentación (PowerPoint) y revisión final del informe contra cada indicador de la pauta. |
| **Propósito 5** | Acompañamiento durante el laboratorio: guía paso a paso del despliegue y de la simulación, diagnóstico de errores a partir de las salidas de terminal y capturas que envió el estudiante, conversión de sus grabaciones de pantalla a GIF, organización de las evidencias y actualización de este informe con los resultados medidos. |
| **Prompts utilizados** | «analzia este evaluacion para hacer» (adjuntando el PDF de instrucciones y pauta) · «analizala y busca la mejor manera de realizarla» · «que necesitamos para hacer la evaluacion» · «necesito que analices la evaluacion a fondo para hacer el 100 de la rubrica» · reenvío del mensaje del docente con el enlace a los insumos · envío de los informes EP1, EP2, EP3 y EP4, la presentación de la EP4 y el `prometheus.yml` de la EP2 para dar continuidad · «creado el repo analiza» · durante el laboratorio, envío de las salidas de terminal, capturas y grabaciones con preguntas como «ahora que hago», «que hago en grafana», «cuanto tengo que grabar» y «que sigue» · «hazme el presupuesto tu y dime que mas necesito con links» · «ahora decora un poco el git para que se vea profesional bajo rubrica» · «analiza segun rubrica» (adjuntando nuevamente la pauta) · «generame la ppt nomas» · «no pide informe?» · «entonces hace el readme perfecto y que cumpla con todo en la rubrica» |
| **Alcance** | La IA no accedió a la cuenta de AWS del estudiante: todos los comandos en AWS (Terraform, simulación, presupuesto) los ejecutó el estudiante, y todas las evidencias corresponden a su ejecución real. Con su autorización, la IA copió los archivos generados a su copia local del repositorio; los commits y la publicación los hizo el estudiante. |

---

## Índice

1. [Introducción](#1-introducción)
2. [Planteamiento del problema](#2-planteamiento-del-problema)
3. [Objetivos de la observabilidad](#3-objetivos-de-la-observabilidad)
4. [Desarrollo de la solución](#4-desarrollo-de-la-solución)
   - 4.1 [Arquitectura integral](#41-arquitectura-integral)
   - 4.2 [Métricas de infraestructura: exporters y PromQL](#42-métricas-de-infraestructura-exporters-y-promql)
   - 4.3 [Instrumentación y logs](#43-instrumentación-y-logs)
   - 4.4 [Umbrales, alarmas y notificaciones](#44-umbrales-alarmas-y-notificaciones)
   - 4.5 [Integración de los tres tipos de monitoreo](#45-integración-de-los-tres-tipos-de-monitoreo)
   - 4.6 [Dashboards de Grafana](#46-dashboards-de-grafana)
   - 4.7 [Estrategia FinOps](#47-estrategia-finops)
   - 4.8 [Evidencias dinámicas](#48-evidencias-dinámicas)
5. [Conclusiones](#5-conclusiones)
6. [Cómo reproducir esta solución](#6-cómo-reproducir-esta-solución)
7. [Bibliografía](#7-bibliografía)
8. [Anexo: matriz de cumplimiento de la pauta](#8-anexo-matriz-de-cumplimiento-de-la-pauta)

---

## Resumen ejecutivo

El sábado 14 de noviembre de 2026, durante la Feria de Usados Certificados, cuatro fallas encadenadas (que el script del docente reproduce como **cinco escenarios**, porque el proveedor de pagos primero se volvió lento y después empezó a rechazar) degradaron AndysMotors durante **4 h 38 min** sin que se disparara **ninguna alerta**. Lo detectó una sucursal, no un sistema. El impacto directo fue de **CLP 154.843.440**.

Este plan de mejora implementa las acciones correctivas AC-1 a AC-7 del post-mortem y demuestra, reproduciendo el incidente con el script del docente, que ahora **cada una de las cinco fallas dispara una alarma automática a soporte**.

| Indicador | 14 de noviembre | Con esta solución |
|---|---|---|
| Alertas automáticas | **0** | **5 alarmas** en CloudWatch con SNS + **9 alertas** en Prometheus |
| Fallas detectadas por un sistema | **0 de 5** | **5 de 5**, cada una con correo a soporte y aviso de recuperación |
| Tiempo hasta detectar (MTTD) | **188 min** (3 h 08 min) | **1,4 min** (83 s de promedio; ver [4.4.5](#445-tiempos-de-detección-medidos)) |
| Visibilidad del negocio | Ninguna | Agendamientos, oportunidades y pagos en tiempo real |
| Pérdida en pesos durante la falla | Nadie la podía responder | Dashboard de Costos y Pérdidas en CLP por minuto |
| Costo de la observabilidad | Sin control | **USD 304,20/mes** en producción, 100 % de los recursos etiquetados |
| Retorno | — | Un año de observabilidad (CLP 3,47 millones) se paga con **7,1 minutos** de agenda silenciosa |

![Dashboard unificado de CloudWatch: el éxito de Agenda cae a 0 % y las 5 alarmas están en ALARM](evidencias/capturas/cw-1-dashboard.png)

*Corrida final de la simulación (10-12-2026): el éxito de Agenda cae del 100 % al 0 % y las cinco alarmas avisan a soporte. El 14 de noviembre, con la misma falla, no sonó ninguna.*

---

## 1. Introducción

**El negocio.** AndysMotors comercializa vehículos nuevos y usados en cinco sucursales: Santiago Centro, Providencia, Maipú, Concepción y Viña del Mar. Es un rubro de **ticket alto** (CLP 14,8 millones promedio) y **venta presencial**: el sitio web no vende, sino que capta interés, muestra el stock y **agenda visitas**. La venta la cierra un ejecutivo en el **CRM**, y la reserva o el pie se cobra en la plataforma de **Pagos**, que autoriza cada transacción con un **proveedor externo**.

**Por qué el agendamiento es crítico.** Desde la EP1 se identificó que la visita agendada es el puente entre el interés del cliente y la oportunidad de venta. En este rubro una visita perdida no se reemplaza: el cliente que llega a una sucursal donde no lo esperan probablemente compra en otra automotora. Cada agendamiento tiene un valor esperado de **CLP 279.720** (margen de CLP 1.332.000 × 21 % de conversión).

**La plataforma.** Seis sistemas sobre AWS (sitio web, stock, agenda, CRM, pagos y el proveedor externo), una base de datos central y un balanceador HAProxy. El tráfico se concentra entre las 09:00 y las 19:00 y crece en los días de campaña.

**La continuidad de la consultoría.** Este informe cierra un ciclo de cinco hitos. La EP1 definió SLI, SLO, SLA y el presupuesto de error. La EP2 midió los SLI con Prometheus y Grafana. La EP3 centralizó los logs en CloudWatch con alarmas y SNS. La EP4 auditó el costo de la telemetría. El post-mortem constata que esos trabajos "se aprobaron, pero su implementación en producción seguía pendiente". **Esta EFT es esa implementación**, integrada en una sola solución y probada contra el incidente real.

---

## 2. Planteamiento del problema

### 2.1 Qué ocurrió (post-mortem INC-2026-1114)

| Hora | Falla (escenario del script) | Qué pasó | Señal técnica | Señal de negocio |
|---|---|---|---|---|
| 10:12–14:50 | `agenda_silenciosa` | Agenda 2.3.0 responde `201` en ~30 ms **sin guardar** | **Ninguna** | Confirmados plano mientras solicitados sube |
| 11:05–13:50 | `db_lenta` | Reporte de Marketing sin índice en la base de datos primaria: +300 a 900 ms por consulta | Sube el p95 de stock, agenda, CRM y pagos | Menos transacciones por minuto |
| 11:40–14:05 | `gateway_lento` | Proveedor de pagos saturado: de ~250 ms a 3–8 s | Sube la latencia del proveedor; **la CPU no cambia** | Menos pagos por minuto |
| 12:10–14:35 | `crm_huerfano` | Se desactiva la vinculación cliente-oportunidad | **Ninguna** | Oportunidades creadas sin dueño |
| 12:30–14:20 | `gateway_rechazos` | Antifraude del proveedor rechaza ~45 % (normal 4 %) | Más respuestas `402` en pagos | Pagos rechazados se disparan |

**Detección:** 13:20, cuando la sucursal Maipú reportó 9 clientes con una confirmación que no existía. **MTTD de 3 h 08 min, MTTR de 4 h 38 min y 0 alertas.**

### 2.2 Por qué no se vio: el punto ciego

Todo lo que se monitoreaba estaba "sano". La CPU de EC2 llegó como máximo al 46 %, la de RDS al 71 %, los health checks respondían `200` y HAProxy mostraba todos los backends en verde. La única alarma existente era `CPUUtilization > 80 %`.

Las señales sí existían, pero nadie las leía:
- Las aplicaciones exponían `agendamientos_confirmados_total` en `/metrics` y **nadie las recolectaba**.
- Los logs registraban cada `agendamiento descartado sin persistir`, pero **en archivos locales** de cada servidor.
- La latencia del proveedor (`dependencia_request_duration_seconds`) estaba disponible y **nadie la graficaba**.

La causa raíz (5 porqués del post-mortem) es de diseño: **la observabilidad se construyó desde la infraestructura y no desde los resultados del negocio.** Este es exactamente el punto ciego que la EP1 había diagnosticado ("CloudWatch no confirma si un agendamiento llegó al CRM").

### 2.3 Acuerdos e indicadores de nivel de servicio afectados

**Conceptos que usa este informe**, con su ejemplo en AndysMotors:

| Concepto | Qué es | Ejemplo en el caso |
|---|---|---|
| **Métrica** | Medición cruda que emite un sistema | `agendamientos_confirmados_total`, `http_request_duration_seconds` |
| **SLI** (indicador de nivel de servicio) | Proporción calculada a partir de métricas, que mide lo que percibe el cliente | Agendamientos guardados / solicitados |
| **SLO** (objetivo) | Meta interna para el SLI | ≥ 99 % de agendamientos guardados en horario comercial |
| **SLA** (acuerdo) | Compromiso con el cliente, más holgado que el SLO, con consecuencias si se incumple | ≥ 98 % |
| **Presupuesto de error** | Cuánto se puede fallar sin incumplir el SLO | 1 % de los agendamientos del mes |
| **Umbral de alerta** | Valor de una señal que dispara un aviso **antes** de incumplir el SLA | ≥ 1 agendamiento descartado en 1 minuto |

El umbral no es el SLO: se fija más cerca de la operación normal para que la alarma llegue mientras todavía queda presupuesto de error (sección 4.4.1).

Niveles de servicio corporativos (post-mortem 2.3) y su cumplimiento en la ventana de 10:00 a 15:00 (post-mortem 4.4):

| SLI | Definición | SLO (09:00–19:00) | SLA | Observado en el incidente | Resultado |
|---|---|---|---|---|---|
| Disponibilidad técnica | Respuestas no-5xx / totales | ≥ 99,5 % | ≥ 99,0 % | 98,6 % (Pagos: **85,9 %**) | **Incumple SLO y SLA** |
| Latencia p95, sitio web | p95 del tiempo de respuesta | ≤ 2 s | ≤ 3 s | 1,9 s | Al límite: **no habría alertado** |
| Latencia p95, pagos | p95 del tiempo de respuesta | ≤ 2 s | ≤ 3 s | **7,4 s** | **Incumple SLO y SLA** |
| Éxito de negocio, Agenda | Confirmados en BD / solicitados | ≥ 99 % | ≥ 98 % | **0 %** entre 10:12 y 14:50 | **Incumple SLO y SLA** |

El presupuesto de error mensual de los tres SLO **se consumió completo en un solo día**, y se congelaron los despliegues hasta fin de mes.

**Contraste con los niveles de servicio de la EP1** (exigido por el post-mortem):

| SLI | EP1 (horario comercial) | Corporativo (post-mortem) | Decisión en este plan y por qué |
|---|---|---|---|
| Disponibilidad | SLO 99,9 % · SLA 99,5 % | SLO 99,5 % · SLA 99,0 % | **Se adopta el corporativo.** El proveedor externo tiene una tasa base de errores de ~1 % que la empresa no controla (medido en la validación previa, sección 4.2.4). Un SLO de 99,9 % quedaría incumplido por causas externas y generaría alertas que nadie puede corregir, lo que desgasta la confianza en las alarmas. |
| Latencia | ≥ 95 % de peticiones ≤ 800 ms | p95 ≤ 2 s · SLA ≤ 3 s | **Se adopta el p95 corporativo, con una alerta temprana en 0,5 s.** El histograma de la app tiene buckets de 0,5 y 1 s y ninguno en 0,8 s, así que el SLI de la EP1 no se puede medir sin interpolar. Además, el incidente demostró que un umbral en el SLO (2 s) **no habría sonado** para el sitio web (1,9 s): por eso se agrega la alerta temprana. |
| Éxito de negocio | ≥ 98 % confirmados en CRM · SLA 95 % | ≥ 99 % · SLA 98 % | **Se adopta el corporativo, más exigente.** El incidente mostró el costo real de cada punto: 486 agendamientos de CLP 279.720 cada uno. La EP1 subestimaba la gravedad de la falla silenciosa. |

### 2.4 Comportamiento anómalo simulado

El script `simular_incidente.py` reproduce la línea de tiempo con el reloj acelerado **x6** (1 minuto real = 6 minutos del incidente; unos 62 minutos en total). Genera tráfico de horario comercial, que sube 2,5 veces con el correo de las 10:30, enciende y apaga las cinco fallas en el mismo orden y deja una **bitácora CSV** con la hora real de cada evento.

**Diferencias con el incidente real que se tienen en cuenta en el análisis:**
- **Volumen.** El generador produce entre 6 y 15 peticiones por segundo, unos **60 agendamientos por minuto real**. En el incidente real fueron 1,75 por minuto (486 en 278 min). Por eso los **montos en CLP del dashboard de Costos durante la simulación son mayores** que los del post-mortem: demuestran que el tablero reacciona y valoriza correctamente cada evento, pero no son una estimación del incidente. Los umbrales se fijan sobre **tasas y proporciones** o sobre **eventos que valen 0 en operación sana**, así que funcionan igual con poco o mucho tráfico.
- **Tiempo comprimido.** Una falla de 278 minutos dura 46 minutos reales. Por eso las alarmas evalúan cada **60 s** y no cada 300 s como en la EP3: con 300 s, cada punto equivaldría a 30 minutos del incidente.
- **Las cifras de pérdida** de la simulación sirven para demostrar que el dashboard de Costos reacciona. La **proyección financiera** usa las cifras del post-mortem (sección 4.7).

---

## 3. Objetivos de la observabilidad

**Objetivo general.** Que si el incidente INC-2026-1114 se repite, **cada falla se detecte en minutos y de forma automática**, y que la gerencia pueda saber **cuánto dinero se está perdiendo mientras ocurre**, con un costo de observabilidad controlado y atribuible.

| # | Objetivo específico | Acción del post-mortem | Meta medible | Dónde se demuestra |
|---|---|---|---|---|
| O1 | Recolectar las métricas de infraestructura y RED de las 6 plataformas | AC-1 | 100 % de los targets `UP` durante toda la simulación, sin huecos | 4.2 |
| O2 | Medir los resultados del negocio que el post-mortem no pudo ver | AC-2 | Las 2 fallas "invisibles" (`agenda_silenciosa`, `crm_huerfano`) visibles en el dashboard de Negocio | 4.6 |
| O3 | Traducir cada falla a pesos perdidos en tiempo real | AC-3 | Pérdida en CLP por minuto junto al costo de observar, en la misma pantalla | 4.6 |
| O4 | Centralizar los logs de las 6 plataformas | AC-4 | 6 Log Streams y un dashboard unificado construido sobre los logs | 4.3 |
| O5 | Notificar automáticamente a soporte | AC-5 | 5 de 5 fallas con alarma y correo de SNS; MTTD ≪ 188 min | 4.4 |
| O6 | Atribuir el costo de la observabilidad | AC-6 | 100 % de los recursos etiquetables con las 5 claves de la EP4 | 4.7 |
| O7 | Justificar la inversión | AC-7 | ROI calculado con el MTTD medido y las cifras del post-mortem | 4.7 |

Las acciones AC-8 a AC-10 (prohibir despliegues en campaña, réplica de lectura para los reportes y pruebas de persistencia) son de proceso y de desarrollo. El post-mortem las deja fuera del encargo, pero los dashboards de este plan **detectarían su incumplimiento**: una consulta pesada en la base primaria aparece como `db_lenta`.

---

## 4. Desarrollo de la solución

### 4.1 Arquitectura integral

```mermaid
flowchart LR
    subgraph EC2["EC2 t3.medium · LabInstanceProfile · etiquetada FinOps"]
        direction TB
        HA["HAProxy :80 :8404"] --> APPS["web · stock · agenda · crm · pagos · gateway<br/>/metrics (RED + negocio)"]
        APPS --> PG[("PostgreSQL")]
        APPS -- "JSON por evento" --> LOGS["/var/log/andysmotors/*.log"]
        NE["node_exporter :9100"]
        PROM["Prometheus :9090<br/>scrape 15 s · reglas SLI · 9 alertas<br/>retención 15 d / 2 GB"]
        GRAF["Grafana :3000<br/>Infraestructura · Negocio · Costos y Pérdidas"]
        CWA["CloudWatch Agent"]
        APPS -. pull .-> PROM
        HA -. pull .-> PROM
        NE -. pull .-> PROM
        PROM --> GRAF
        LOGS --> CWA
    end
    CWA -- "flush 5 s" --> LG["CloudWatch Logs<br/>/andysmotors/plataformas<br/>6 Log Streams · retención 7 d"]
    LG --> MF["11 filtros métricos<br/>namespace AndysMotors"]
    LG --> LI["Logs Insights"]
    MF --> AL["5 alarmas (60 s)"]
    MF --> DB["Dashboard unificado<br/>AndysMotors-Incidente-INC-2026-1114"]
    LI --> DB
    AL --> SNS["SNS andysmotors-alertas"] --> MAIL["Correo de soporte"]
```

**Por qué esta arquitectura (y no otra):**

| Decisión | Alternativa descartada | Justificación |
|---|---|---|
| **Prometheus + Grafana** para métricas y dashboards | Solo CloudWatch | Las métricas de negocio ya estaban en `/metrics` en formato Prometheus. Recolectarlas no cuesta nada por serie (en CloudWatch, USD 0,30 cada una), con resolución de 15 s y PromQL para percentiles exactos sobre histogramas. Grafana permite tres tableros con lenguaje adaptado a cada audiencia. |
| **CloudWatch Logs + filtros + alarmas + SNS** para logs y alertas | Alertmanager de Prometheus | Las alarmas viven **fuera de la instancia**: si la EC2 se cae, CloudWatch sigue evaluando y avisa. Los logs quedan centralizados y consultables aunque se pierda el servidor. La integración con SNS es nativa y no requiere credenciales. |
| **Filtros métricos sobre logs** | Script propio con `PutMetricData` (EP4) | La cadena log → métrica → alarma queda completa dentro de AWS, sin un proceso extra que pueda caerse. Tampoco hay costo de API, que fue el 63,9 % del costo del diseño A en la EP4. |
| **Una sola EC2 t3.medium** en el laboratorio | 7 servidores (Manual 2) | Un solo agente lee los 6 logs y Prometheus alcanza los targets por `localhost`. Gasta menos cuota del Learner Lab y tiene menos puntos de falla durante la grabación. t3.medium (4 GiB) porque son 11 contenedores y con t3.small se agota la memoria. **En producción** se recomienda un servidor de monitoreo separado; su costo está incluido en la proyección. |
| **Infraestructura como código** (Terraform) | Consola | Despliegue reproducible en cada sesión del Learner Lab y etiquetado garantizado por `default_tags`. Es la continuidad de la EP3 y la EP4. |

**Tipos de monitoreo y selección de herramientas frente al mercado.** El post-mortem pide cubrir cuatro tipos de monitoreo. Para cada uno se evaluaron las opciones habituales del mercado y se eligió según las necesidades del caso: datos que ya existen en formato Prometheus, presupuesto acotado, entorno AWS y alarmas que no dependan del servidor monitoreado.

| Tipo de monitoreo | Qué responde | Productos del mercado | Elegido | Por qué |
|---|---|---|---|---|
| **Infraestructura** | ¿Están sanos los servidores y la red? | Amazon CloudWatch (métricas de EC2), Zabbix, Nagios, Datadog Infrastructure | **node_exporter + Prometheus**, y CloudWatch para la métrica prefabricada de EC2 | CPU, memoria y disco cada 15 s sin costo por métrica; CloudWatch muestra lo que ya veía el equipo el 14 de noviembre |
| **Aplicación y rendimiento** (APM) | ¿Responden rápido y sin errores las plataformas y sus dependencias? | New Relic, Dynatrace, Datadog APM, AWS X-Ray | **Prometheus + Grafana** sobre las métricas RED que exponen las apps | Las apps ya publicaban histogramas en `/metrics`; un APM comercial cobra por host o por volumen y exige instrumentar con su agente |
| **Logs** | ¿Qué pasó exactamente y con qué transacción? | Elastic Stack (ELK) u OpenSearch, Splunk, Grafana Loki, CloudWatch Logs | **CloudWatch Logs + Logs Insights + filtros métricos** | Nativo de AWS, sin servidores propios que mantener, con alarmas y SNS integrados; ELK o Splunk exigen un clúster o una licencia aparte |
| **Costos** | ¿Cuánto cuesta observar y cuánto se pierde por no hacerlo? | AWS Cost Explorer y Budgets, Kubecost, Apptio Cloudability, CloudHealth | **Etiquetas + AWS Budgets + dashboard de Costos y Pérdidas en Grafana** | Atribución por etiqueta con las herramientas de la propia cuenta; el dashboard une el costo técnico con la pérdida del negocio, que ninguna herramienta de costos calcula por sí sola |

**Red de los contenedores de monitoreo:** `network_mode: host`. Si Prometheus corriera en la red bridge de Docker, `localhost` sería el propio contenedor y no vería los puertos 8081-8086 ni el 8404. Con red host, los targets tienen la misma dirección que documenta el docente. Se descartaron la IP privada (cambia al recrear la instancia) y unirse a la red del caso (acopla el monitoreo a un compose ajeno).

| Instancia `i-0b052d103f46ceba2` (t3.medium, LabRole, IMDSv2 obligatorio, monitoreo detallado) | Etiquetas de la instancia |
|---|---|
| ![Instancia EC2 desplegada](evidencias/capturas/arq-1-ec2.png) | ![Etiquetas de la instancia](evidencias/capturas/arq-1b-ec2-etiquetas.png) |

Verificación posterior al arranque (`./eft/scripts/eft.sh verificar`, 10-12-2026):

```text
== Contenedores del caso y del monitoreo (deben ser 11) ==
eft-grafana / eft-prometheus / eft-node-exporter                Up
andys-stock-api / pagos-api / crm-api / agenda-api / web-api    Up (healthy)
andys-postgres / andys-gateway-externo                          Up (healthy)
andys-haproxy                                                   Up
== Targets de Prometheus ==            9 de 9 'up'
== Reglas cargadas en Prometheus ==    21 reglas en 4 grupos
== CloudWatch Agent ==                 "status": "running", "configstatus": "configured"
== Logs locales que lee el agente ==   agenda, crm, gateway, pagos, stock, web (.log)
```

### 4.2 Métricas de infraestructura: exporters y PromQL

#### 4.2.1 Targets y orígenes de datos

Configuración comentada línea por línea en [`monitoring/prometheus/prometheus.yml`](monitoring/prometheus/prometheus.yml):

| Job | Target | Capa | Qué aporta |
|---|---|---|---|
| `prometheus` | `localhost:9090` | observabilidad | Salud del propio recolector |
| `andys-plataformas` | `localhost:8081` … `8086` | aplicación / proveedor | RED + métricas de negocio de las 6 plataformas (la etiqueta `servicio` la pone la app) |
| `haproxy` | `localhost:8404` | borde | La vista del balanceador, que el 14 de noviembre estaba "en verde" |
| `node` | `localhost:9100` | infraestructura | CPU, memoria, disco y red de la EC2 (node_exporter) |

- **Scrape de 15 s** (timeout 10 s): 1,5 minutos del incidente por muestra y 20 veces más resolución que CloudWatch básico (EP1).
- **Rotación de datos (IL 2.1):** `--storage.tsdb.retention.time=15d` y `--storage.tsdb.retention.size=2GB`, en [`monitoring/docker-compose.yml`](monitoring/docker-compose.yml).
- **Validación:** `promtool check config` y `promtool check rules` sin advertencias (21 reglas).

| Plataformas (6/6 UP) | haproxy, node y prometheus (3/3 UP) |
|---|---|
| ![Targets de Prometheus UP](evidencias/capturas/prom-1-targets.png) | ![Resto de los targets UP](evidencias/capturas/prom-1b-targets.png) |

![Ingesta sin caídas: up = 1 durante toda la simulación](evidencias/capturas/prom-2-up-sin-caidas.png)

*Los 9 targets se mantienen en `up = 1` durante toda la corrida final (20:45 a 21:52 UTC): la recolección no tuvo huecos.*

#### 4.2.2 Consultas PromQL para aislar fallas

Detalle completo, con la técnica de optimización de cada una, en [`promql/consultas.md`](promql/consultas.md). Las consultas pesadas se precalculan como **reglas de registro** en [`andysmotors.rules.yml`](monitoring/prometheus/rules/andysmotors.rules.yml).

| # | Consulta (resumen) | Técnica | Aísla |
|---|---|---|---|
| 1 | `5xx / total by (servicio)` con `or … * 0` | Ratio de `rate()` protegido contra series vacías | Qué plataforma devuelve errores |
| 2 | `histogram_quantile(0.95, sum by (le, servicio)(rate(..._bucket[1m])))` | Cuantil sobre buckets agregados **antes** del cuantil | `db_lenta`: qué plataformas se volvieron lentas |
| 3 | `histogram_quantile(0.95, sum by (le, destino)(rate(dependencia_..._bucket[1m])))` | Latencia de **salida** por dependencia | `gateway_lento`: la lentitud es del proveedor, no nuestra |
| 4 | `1 - avg(rate(node_cpu_seconds_total{mode="idle"}[1m]))` | Saturación desde node_exporter | Demuestra que la CPU **no** explica ninguna falla |
| 5 | `confirmados / solicitados` | Ratio de contadores de negocio | `agenda_silenciosa`, sin ninguna señal técnica |

Capturas de la corrida final, en Prometheus > Graph con rango de 1 h 10 min terminado a las 21:52 UTC (eje horizontal en UTC; Chile = UTC-3):

| Consulta 1: errores 5xx | Consulta 2: p95 por plataforma | Consulta 3: p95 de las dependencias |
|---|---|---|
| ![](evidencias/capturas/promql-1-errores-5xx.png) | ![](evidencias/capturas/promql-2-latencia-p95.png) | ![](evidencias/capturas/promql-3-dependencias.png) |
| **Consulta 4: CPU de la instancia** | **Consulta 5: éxito de Agenda** | |
| ![](evidencias/capturas/promql-4-cpu.png) | ![](evidencias/capturas/promql-5-exito-agenda.png) | |

Lo que muestran:
1. **Errores 5xx casi en cero** todo el tiempo (picos esporádicos bajo 7 % solo en pagos y gateway): las fallas fueron silenciosas para la métrica clásica de errores.
2. **Pagos sube a ~9,6 s** entre 21:14 y 21:38 (`gateway_lento`); **web ~2 s** y **stock/CRM ~1 s** entre 21:08 y 21:36 (`db_lenta`).
3. Aísla la causa: **gateway-externo ~9,6 s** (el proveedor) frente a **stock-api/crm-api ~1 s** (la base de datos).
4. La **CPU nunca pasa del 15 %**. Subió de ~9 % a ~14 % a las 21:03 con el tráfico de la campaña, no con las fallas, y nunca se acercó al umbral de 80 % de la única alarma que existía el 14 de noviembre.
5. **El éxito de Agenda cae de 1,0 a 0 a las 20:59 y vuelve a 1,0 a las 21:45**: la falla exacta que nadie vio el 14 de noviembre.

#### 4.2.3 Reglas de registro y de alerta

- **12 reglas de registro**, con la convención `nivel:métrica:operaciones`: SLI técnicos por plataforma, SLI de negocio e infraestructura.
- **9 reglas de alerta:** agenda bajo el SLO, CRM sin cliente, rechazo de pagos alto, latencia degradada, sobre el SLO y sobre el SLA, proveedor lento, disponibilidad bajo el SLO y target caído.
- **Pruebas unitarias** en [`tests/alertas.test.yml`](monitoring/prometheus/tests/alertas.test.yml): simulan las series de `agenda_silenciosa`, `crm_huerfano` y `gateway_rechazos` y verifican que cada alerta se dispare con la falla y **no** en operación normal (`promtool test rules`: SUCCESS).

#### 4.2.4 Validación previa (réplica local)

Antes de usar el Learner Lab, la configuración se validó en una réplica local del entorno del caso (las 6 plataformas, PostgreSQL y HAProxy del repositorio del docente) con este mismo `prometheus.yml`, las mismas reglas y el script de simulación a velocidad x20. Resultados que confirmaron o ajustaron decisiones de diseño:

| Observación en la réplica | Decisión que respaldó o corrigió |
|---|---|
| Los 9 targets quedaron `UP`. Las 21 reglas cargaron y las 26 consultas de los 3 dashboards de Grafana se evaluaron sin errores | Configuración lista para el laboratorio |
| `agenda_silenciosa` llevó el SLI de Agenda de 100 % a **0 %** en el primer minuto, sin ninguna señal técnica; la alerta de Prometheus quedó activa **12 s** después de encender la falla | Confirma la alerta de negocio como detector principal |
| Con `db_lenta`, el p95 del sitio web llegó a **~1,8 s**, bajo el SLO de 2 s (como el 1,9 s del post-mortem), mientras stock y CRM llegaron a ~1 s | Respaldó la **alerta temprana en 0,5 s**: un umbral en el SLO no habría sonado |
| En operación normal el p95 de pagos ronda **0,48 s** por la latencia base del proveedor | La alerta temprana de latencia se limitó a stock, agenda y CRM para evitar falsas alarmas en pagos |
| En operación normal el rechazo de pagos por minuto varió entre **0 % y 8 %** (pocos pagos por minuto); con `gateway_rechazos` subió a **41-48 %** | Respaldó el umbral de **15 % durante 2 minutos**: por sobre el ruido normal y muy por debajo de la falla |
| Los patrones de los 11 filtros métricos, probados contra los logs reales con `scripts/probar_filtros.py`, contaron cada evento esperado. Emulando la evaluación de las 5 alarmas por minuto, **las 5 fallas habrían alarmado** | Se excluyeron `/health` y `/metrics` de los filtros de disponibilidad, porque inflaban el total |

### 4.3 Instrumentación y logs

#### 4.3.1 Captura de logs con el CloudWatch Agent

Configuración en [`cloudwatch/amazon-cloudwatch-agent.json`](cloudwatch/amazon-cloudwatch-agent.json), documentada clave por clave en [`cloudwatch/README.md`](cloudwatch/README.md):
- Seis archivos `/var/log/andysmotors/<plataforma>.log` van al Log Group `/andysmotors/plataformas`, con **un Log Stream por plataforma**.
- `force_flush_interval: 5`: los eventos llegan a CloudWatch en segundos.
- **Retención de 7 días**, definida por Terraform. "Nunca expira" fue el hallazgo H2 de la EP4.
- Memoria y disco en el namespace `CWAgent`, que EC2 no mide por sí solo.
- Sin llaves: el agente usa el rol de `LabInstanceProfile` por IMDSv2.

![Log Group /andysmotors/plataformas: retención de 1 semana y 11 filtros métricos](evidencias/capturas/traza-4-filtro.png)

#### 4.3.2 Métricas personalizadas del negocio (filtros métricos)

Los 11 filtros están en [`terraform/cloudwatch.tf`](terraform/cloudwatch.tf) y crean métricas en el namespace `AndysMotors` (valor 1 por evento, 0 por defecto para que la serie sea continua):

| Métrica | Patrón (resumen) | Falla |
|---|---|---|
| `AgendamientosSolicitados` / `AgendamientosDescartados` | POST `/api/agendamientos` · `"agendamiento descartado sin persistir"` | `agenda_silenciosa` |
| `OportunidadesCreadas` / `OportunidadesSinCliente` | POST `/api/oportunidades` · `"oportunidad creada sin cliente asociado"` | `crm_huerfano` |
| `PagosProcesados` / `PagosRechazados` | POST `/api/pagos` · `status = 402` | `gateway_rechazos` |
| `PagosLentos` | pagos con `duracion_ms > 3000` (SLA) | `gateway_lento` |
| `PeticionesLentasBD` | stock, agenda o CRM con `duracion_ms > 500` | `db_lenta` |
| `PeticionesTotales` / `Respuestas5xx` / `ErroresAplicacion` | Sin `/health` ni `/metrics` | Disponibilidad técnica |

Según la advertencia del docente, ningún filtro usa el evento administrativo `"escenario de falla modificado"`. Los filtros se crean con Terraform **antes** de simular, porque solo cuentan los eventos posteriores a su creación.

#### 4.3.3 Dashboard unificado en CloudWatch

`AndysMotors-Incidente-INC-2026-1114`, definido como código en [`terraform/dashboard.tf`](terraform/dashboard.tf). Va ordenado de lo ejecutivo a lo técnico:

1. **Contexto:** cómo leer el tablero.
2. **Negocio:** éxito de Agenda (%) con las líneas del SLO 99 % y del SLA 98 %, y el estado de las 5 alarmas.
3. **Eventos perdidos por minuto:** tasa de rechazo de pagos y lentitud del proveedor frente a la de la base de datos.
4. **Logs Insights:** agendamientos perdidos **por sucursal** (reconstruye la tabla 4.1 del post-mortem) y p95 por plataforma minuto a minuto.
5. **Logs Insights:** eventos warn/error agrupados y últimos eventos críticos con `request_id`.
6. **Infraestructura:** CPU, memoria y disponibilidad técnica. Queda **en verde durante el incidente**, como el 14 de noviembre.

Consultas de Logs Insights documentadas en [`logs-insights/consultas.md`](logs-insights/consultas.md), todas acotadas a la ventana de la bitácora.

![Dashboard unificado de CloudWatch durante el incidente](evidencias/capturas/cw-1-dashboard.png)

*El éxito de Agenda cae del 100 % al 0 % a las 18:00 (hora de Chile) mientras las 5 alarmas están en ALARM.*

**Consultas de Logs Insights sobre la corrida final** (log group `/andysmotors/plataformas`):

| 1. Impacto por sucursal | 2. p95 por plataforma, minuto a minuto |
|---|---|
| ![](evidencias/capturas/logs-1-impacto-sucursal.png) | ![](evidencias/capturas/logs-2-p95-minuto.png) |
| **3. Eventos warn y error agrupados** | **5. Pagos por resultado y minuto** |
| ![](evidencias/capturas/logs-3-warn-error.png) | ![](evidencias/capturas/logs-5-pagos-minuto.png) |

- **Consulta 1:** 2.882 agendamientos perdidos, entre 566 y 582 por sucursal, con unos 140 clientes a recontactar en cada una. El contador de Grafana (Prometheus) marcó 2.890: **dos fuentes independientes coinciden** (la diferencia viene de la extrapolación de `increase()`).
- **Consulta 2:** el p95 de pagos y gateway sube a ~8.650 ms; es la misma forma que dibuja Prometheus.
- **Consulta 3:** la ventana medida en los logs coincide al segundo con la bitácora (agenda: 17:59:06 a 18:45:23 frente a ON 17:59:04 y OFF 18:45:24; CRM: 18:18:44 a 18:42:52 frente a 18:18:44 y 18:42:54). La ingesta no perdió eventos.

#### 4.3.4 Trazabilidad: del log a la alarma

Para `agenda_silenciosa`, la secuencia completa con hora en cada paso:

| Paso | Qué ocurre | Latencia del salto | Evidencia |
|---|---|---|---|
| 1 | Agenda escribe `{"nivel":"warn","mensaje":"agendamiento descartado sin persistir","sucursal":…}` en `/var/log/andysmotors/agenda.log` | inmediata | salida de `tail` (abajo) |
| 2 | El CloudWatch Agent lee el archivo y lo envía | ≤ 5 s (`force_flush_interval`) | agente `running` en la verificación (4.1) |
| 3 | El evento llega al Log Stream `agenda` y se puede buscar por `request_id` | segundos | `logs-4-request-id.png` |
| 4 | El filtro `AndysMotors-AgendamientosDescartados` lo convierte en +1 | inmediata al ingerir | `traza-4-filtro.png` |
| 5 | La métrica `AndysMotors/AgendamientosDescartados` suma por minuto | período de 60 s | correo: "32.0 (10/12/26 20:59:00)" |
| 6 | La alarma evalúa Suma ≥ 1 en 1 de 1 período y pasa de **OK → ALARM** | ≤ 60 s + evaluación | `alarma-3-historial.png` |
| 7 | SNS envía el correo a soporte; al apagar la falla, llega el aviso de vuelta a OK | segundos | `alarma-2-correo-sns.png`, `alarma-5e-ok-agenda.png` |

**La traza medida en la corrida final** (hora UTC):

| Hora | Evento |
|---|---|
| 20:59:04 | La bitácora enciende `agenda_silenciosa` |
| 20:59:06 | Primer `agendamiento descartado sin persistir` en los logs (consulta 3 de Logs Insights) |
| 20:59:00-21:00:00 | La métrica `AgendamientosDescartados` suma **32** en ese minuto |
| 21:00:21 | La alarma pasa a **ALARM** y SNS envía el correo (**77 s** después de la falla) |
| 21:45:24 | La bitácora apaga la falla (rollback de Agenda a 2.2.4) |
| 21:47:21 | La alarma vuelve a **OK** y llega el correo de recuperación (**117 s** después) |

Paso 1, el archivo local (una transacción real de la corrida):

```text
$ tail -n 3 /var/log/andysmotors/agenda.log
{"ts":"2026-12-10T21:05:07.181Z","nivel":"warn","servicio":"agenda","mensaje":"agendamiento descartado sin persistir","request_id":"6ad0fbc3-b589-4c87-9cb5-8289b7d35446","cliente_nombre":"Cristobal Tapia","sucursal":"Santiago Centro"}
{"ts":"2026-12-10T21:05:07.182Z","nivel":"info","servicio":"agenda","mensaje":"peticion atendida","metodo":"POST","ruta":"/api/agendamientos","status":201,"duracion_ms":1,"request_id":"6ad0fbc3-b589-4c87-9cb5-8289b7d35446"}
```

Paso 3, la misma transacción seguida en CloudWatch por su `request_id` (consulta 4 de Logs Insights): **web** responde `201` en 2 ms ("¡visita confirmada!"), **agenda** responde `201` en 1 ms y registra que **la descartó sin guardarla**. El cliente recibió la confirmación de algo que no existe.

**Comportamiento del disparador:**
- Estadística `Sum` en **períodos de 60 s**.
- **1 de 1** punto de datos sobre el umbral es suficiente, porque el valor nominal es 0 y no hay ruido que filtrar.
- `treat_missing_data = notBreaching`: un minuto sin datos no es una falla (madrugada, 02:00-06:00).
- `ok_actions`: el correo de recuperación permite medir también el tiempo de mitigación.

| Transacción trazada por `request_id` | Filtro métrico con su alarma vinculada |
|---|---|
| ![](evidencias/capturas/logs-4-request-id.png) | ![](evidencias/capturas/traza-4-filtro.png) |
| **Historial OK → ALARM → OK con la acción de SNS** | **Correo recibido** |
| ![](evidencias/capturas/alarma-3-historial.png) | ![](evidencias/capturas/alarma-2-correo-sns.png) |

### 4.4 Umbrales, alarmas y notificaciones

#### 4.4.1 Tabla de umbrales

Los mismos valores están en Terraform (alarmas), en las reglas de Prometheus (alertas) y en los colores de Grafana (semáforos), generados desde una sola definición en [`scripts/generar_dashboards.py`](scripts/generar_dashboards.py).

| SLI / señal | SLO | SLA | Umbral de alerta | Ventana | Fundamento en el rubro y en el SLA |
|---|---|---|---|---|---|
| Éxito de Agenda | ≥ 99 % | ≥ 98 % | **≥ 1 agendamiento descartado** en 1 min (CloudWatch) · < 99 % durante 1 min (Prometheus) | 60 s | El valor nominal es **0**. Cada evento es un cliente que llegará a una sucursal donde no lo esperan, con un valor esperado de **CLP 279.720**. En venta presencial de alto valor la tolerancia es mínima. La asimetría lo justifica: un falso positivo cuesta minutos de revisión, un falso negativo cuesta ventas. |
| Vinculación del CRM | ≥ 99 % | ≥ 98 % | **≥ 1 oportunidad sin cliente** en 1 min | 60 s | Valor nominal 0. Cada oportunidad huérfana vale **CLP 186.480**. El vendedor "no ve" al cliente y no lo llama. |
| Rechazo de pagos | 4 % normal | — | **> 15 %** durante **2 min** seguidos | 2 × 60 s | Lo normal es 4 % (post-mortem 4.2) y en el incidente llegó a 45 %. Con unos 25 pagos por minuto, la probabilidad binomial de superar 15 % por azar en un minuto es ≈ 1,8 %; exigir 2 minutos seguidos la baja a ≈ 0,03 %. 15 % es casi 4 veces la tasa normal y menos de un tercio de la del incidente. Cada pago fallido en exceso vale 22 % × CLP 1.132.200 ≈ **CLP 249.084**. |
| Pagos lentos | p95 ≤ 2 s | ≤ 3 s | **≥ 3 pagos sobre 3 s** en 1 min | 60 s | 3 s es el **SLA**: cada pago sobre 3 s ya incumple el compromiso con el cliente en caja. Se exigen 3 por minuto para que sea una degradación sostenida y no un caso aislado. |
| Base de datos lenta | p95 ≤ 2 s | ≤ 3 s | **≥ 10 peticiones sobre 500 ms** en 1 min (stock, agenda o CRM) | 60 s | **Alerta temprana.** La latencia normal de estas plataformas es < 10 ms, así que 500 ms es unas 50 veces lo normal y el 25 % del SLO. El incidente demostró que un umbral en 2 s **no se habría disparado**: el sitio llegó a 1,9 s. |
| Disponibilidad técnica | ≥ 99,5 % | ≥ 99,0 % | < 99,5 % durante 2 min (Prometheus) | 2 × 60 s | Alerta sobre toda la plataforma, no por servicio: pagos arrastra ~1 % de errores del proveedor externo, que no es una falla propia. |

**Por qué 60 s y no 300 s (EP3).** La simulación comprime el tiempo x6. Con 300 s, un solo punto equivaldría a 30 minutos del incidente. Con 60 s la granularidad equivale a 6 minutos del incidente y, en producción, a **1 minuto real**.

**Severidad y horario.** Las alertas llevan severidad (crítica, alta, media) según el valor en pesos de cada falla. Todas aplican en horario comercial, que es donde se concentra el tráfico. `notBreaching` evita falsas alarmas cuando no hay tráfico (02:00-06:00).

#### 4.4.2 Alarmas configuradas (CloudWatch → SNS)

| Alarma | Métrica | Condición | Falla que detecta | Severidad |
|---|---|---|---|---|
| `AndysMotors-AgendaSilenciosa` | `AgendamientosDescartados` | Suma ≥ 1, 1 de 1 × 60 s | `agenda_silenciosa` | Crítica |
| `AndysMotors-CRM-OportunidadesHuerfanas` | `OportunidadesSinCliente` | Suma ≥ 1, 1 de 1 × 60 s | `crm_huerfano` | Alta |
| `AndysMotors-Pagos-TasaRechazo` | Metric Math `100 × Rechazados / Procesados` | > 15, 2 de 2 × 60 s | `gateway_rechazos` | Alta |
| `AndysMotors-Pagos-Lentos` | `PagosLentos` | Suma ≥ 3, 1 de 1 × 60 s | `gateway_lento` | Alta |
| `AndysMotors-BD-Lenta` | `PeticionesLentasBD` | Suma ≥ 10, 1 de 1 × 60 s | `db_lenta` | Media |

Todas notifican al tópico `andysmotors-alertas`, con suscripción por correo confirmada antes de simular, tanto al pasar a ALARM como al volver a OK.

#### 4.4.3 Runbook de respuesta

| Alarma | Primera acción de soporte | Escalar a |
|---|---|---|
| AgendaSilenciosa | Revisar la versión desplegada de Agenda; si cambió hoy, **rollback**. Usar el widget "por sucursal" para la lista de recontacto | Equipo de Desarrollo (AC-10) |
| CRM-OportunidadesHuerfanas | Verificar el proceso de vinculación cliente-oportunidad; no desactivarlo como "alivio" sin evaluar el negocio | Equipo de Desarrollo |
| Pagos-TasaRechazo | Revisar el p95 del proveedor en el dashboard de Infraestructura y contactar al proveedor con la evidencia | Proveedor externo + Gerencia de Tecnología |
| Pagos-Lentos | Confirmar con la consulta 3 de PromQL que la lentitud es del proveedor y no nuestra | Proveedor externo |
| BD-Lenta | Buscar consultas pesadas en la base primaria (reportes); moverlas a la réplica (AC-9) | Equipo de Datos |

#### 4.4.4 Evidencia de las notificaciones

| Alarmas en estado ALARM | Correo de SNS recibido |
|---|---|
| ![](evidencias/capturas/cw-2-cinco-alarmas.png) | ![](evidencias/capturas/alarma-2-correo-sns.png) |
| **Historial OK → ALARM → OK** | **Suscripción SNS confirmada** |
| ![](evidencias/capturas/alarma-3-historial.png) | ![](evidencias/capturas/alarma-4-suscripcion.png) |
| **Correo de BD-Lenta** | **Correo de Pagos-TasaRechazo** |
| ![](evidencias/capturas/alarma-2b-correo-bd.png) | ![](evidencias/capturas/alarma-2c-correo-rechazo.png) |
| **Vuelta a OK (BD-Lenta)** | **Alarmas en OK antes de simular** |
| ![](evidencias/capturas/alarma-5-correo-ok.png) | ![](evidencias/capturas/alarma-0-ok.png) |

Los 10 correos de la corrida final (5 ALARM y 5 OK) llegaron a `carl.cuevasn@duocuc.cl`. Vuelta a OK: BD-Lenta 21:37:16, Pagos-Lentos 21:39:52, Pagos-TasaRechazo 21:42:22, CRM 21:44:50 y Agenda 21:47:21 UTC, cada una **unos 2 minutos** después de apagada su falla (capturas `alarma-5*.png`).

#### 4.4.5 Tiempos de detección medidos

Calculados con [`scripts/tiempos_deteccion.py`](scripts/tiempos_deteccion.py), que cruza la bitácora CSV de la simulación (`evidencias/bitacora/`) con el historial de las alarmas.

Corrida final del 10-12-2026, velocidad x6 (bitácora `bitacora_incidente_20261210-204703.csv`, hora UTC):

| Falla | Hora del incidente | Falla ON | Alarma | ALARM | Detección (s reales) | Equivalente x6 (min) | Post-mortem |
|---|---|---|---|---|---:|---:|---|
| `agenda_silenciosa` | 10:12 | 20:59:04 | AgendaSilenciosa | 21:00:21 | **78** | 7,8 | 188 min, la reporta un cliente |
| `db_lenta` | 11:05 | 21:07:54 | BD-Lenta | 21:08:55 | **61** | 6,1 | sin detección propia |
| `gateway_lento` | 11:40 | 21:13:44 | Pagos-Lentos | 21:14:52 | **69** | 6,9 | ticket P3 sin escalar |
| `crm_huerfano` | 12:10 | 21:18:44 | CRM-OportunidadesHuerfanas | 21:19:50 | **67** | 6,7 | sin detección propia |
| `gateway_rechazos` | 12:30 | 21:22:04 | Pagos-TasaRechazo | 21:24:22 | **138** | 13,8 | sin detección propia |

- **Fallas detectadas: 5 de 5.** Detección promedio: **83 s reales (MTTD de 1,4 min)**. Peor caso con la cota x6: 13,8 min, frente a 188 min y 0 alertas.
- `gateway_rechazos` es la más lenta **por diseño**: exige 2 minutos seguidos sobre el 15 %, porque en operación normal el rechazo por minuto oscila entre 0 % y 8 % y un solo minuto daría falsas alarmas.
- **En la bitácora, la sucursal Maipú "detecta" la agenda silenciosa a las 21:30:24 (13:20 del incidente); la alarma había avisado a las 21:00:21, 30 minutos reales antes** (3 horas del incidente).
- El ensayo previo a x12 dio el mismo resultado (5 de 5, promedio 92 s), lo que muestra que la latencia de detección no depende de la velocidad de la simulación.
- Tabla completa en [`evidencias/bitacora/tiempos_deteccion.md`](evidencias/bitacora/tiempos_deteccion.md).

**Cómo leer las dos columnas.** "Segundos reales" es lo que tardó la cadena log → filtro → métrica → alarma → SNS. Esa latencia **no depende de la velocidad de la simulación**, así que es el MTTD equivalente en producción. "Equivalente en el incidente" multiplica por 6 y es la **cota pesimista**. Incluso con esa cota, la detección es órdenes de magnitud menor que los 188 minutos del post-mortem.

### 4.5 Integración de los tres tipos de monitoreo

Ninguna capa sola detecta las cinco fallas; **juntas, sí**. Esta matriz es la correlación que justifica la arquitectura:

| Falla | Infraestructura (node_exporter, CPU) | Aplicación (RED, Prometheus) | Negocio (métricas y logs) | Costos (CLP) | ¿Quién la detecta? |
|---|---|---|---|---|---|
| `agenda_silenciosa` | Sin cambio | Sin cambio (201, rápido) | **Éxito de Agenda → 0 %** · descartados por sucursal | CLP 279.720 por evento | **Solo el negocio** |
| `db_lenta` | Sin cambio | **p95 ↑** en stock, agenda, CRM y pagos | Menos transacciones por minuto | Indirecta: abandono | **La aplicación** |
| `gateway_lento` | **CPU plana**: descarta la causa propia | **p95 del proveedor ↑** (3-8 s) | Menos pagos por minuto | 22 % × CLP 1.132.200 por pago en exceso | **La aplicación**, con el aislamiento de la dependencia |
| `crm_huerfano` | Sin cambio | Sin cambio | **Vinculación → 0 %** | CLP 186.480 por oportunidad | **Solo el negocio** |
| `gateway_rechazos` | Sin cambio | **402 ↑** en pagos | **Rechazo 4 % → 45 %** | 22 % × CLP 1.132.200 por pago en exceso | Aplicación + negocio |

**Cómo se usan juntas en un incidente.** La infraestructura **descarta** hipótesis: si la CPU está plana, no es un problema de capacidad. La aplicación **localiza**: qué plataforma o dependencia. El negocio **confirma el impacto** y es el único que ve las fallas silenciosas. Costos **prioriza**: qué falla atender primero según los pesos que pierde por minuto. El 14 de noviembre solo existía la primera capa; por eso el ticket de pagos se trató como P3 durante una hora.

### 4.6 Dashboards de Grafana

![Carpeta AndysMotors - EFT con los 3 dashboards provisionados](evidencias/capturas/grafana-0-carpeta.png)

Provisionados como código ([`monitoring/grafana/dashboards/`](monitoring/grafana/dashboards/)) y generados con [`scripts/generar_dashboards.py`](scripts/generar_dashboards.py), de modo que los umbrales de color son los mismos de la tabla 4.4.1. Todos los paneles tienen título, descripción, eje con etiqueta y unidad.

**Semáforo común.** Verde = cumple el SLO · Ámbar = degradación temprana · Naranjo = incumple el SLO · Rojo = incumple el SLA.

#### 1 · Infraestructura (equipo técnico; jerga técnica)
*¿Está sana la plataforma y qué componente o dependencia se degradó?*

| Panel | Tipo | Unidad | Umbral |
|---|---|---|---|
| Targets de Prometheus UP | Stat | conteo | rojo si < 9 |
| Disponibilidad técnica por plataforma | Bar gauge | % | 99 / 99,5 |
| Disponibilidad de toda la plataforma | Serie de tiempo | % | 99 / 99,5 |
| Latencia p95 por plataforma | Serie de tiempo | s | 0,5 / 2 / 3 |
| p95 de las dependencias (proveedor vs. internas) | Serie de tiempo | s | 0,5 / 2 / 3 |
| Throughput por plataforma | Serie de tiempo apilada | req/s | — |
| Tasa de errores 5xx por plataforma | Bar gauge | % | 0,5 / 1 |
| Respuestas de pagos por código HTTP | Barras apiladas | respuestas/min | — |
| CPU de la instancia | Gauge | % | 70 / 80 |
| Memoria usada | Gauge | % | 80 / 90 |
| Alertas de Prometheus activas | Tabla | — | — |

#### 2 · Negocio (gerencia comercial; lenguaje ejecutivo)
*¿Se están concretando las visitas, las oportunidades y los pagos?*

| Panel | Tipo | Unidad | Umbral |
|---|---|---|---|
| Visitas agendadas que realmente quedaron guardadas | Gauge | % | 98 / 99 |
| Visitas pedidas vs. realmente guardadas | Serie de tiempo | visitas/min | — |
| Clientes con una visita confirmada que no existe | Stat | clientes | rojo si ≥ 1 |
| Oportunidades con su cliente asignado | Gauge | % | 98 / 99 |
| Oportunidades creadas vs. con cliente | Serie de tiempo | oportunidades/min | — |
| Resultado de los pagos | Torta (donut) | % | — |
| Pagos rechazados por el proveedor | Stat | % | 8 / 15 |
| Pagos por minuto según resultado | Barras apiladas | pagos/min | — |
| Monto aprobado en el período | Stat | CLP | — |

#### 3 · Costos y Pérdidas (gerencia general y finanzas)
*¿Cuánto dinero estamos perdiendo ahora y cuánto cuesta evitarlo?*

| Panel | Tipo | Unidad | Umbral |
|---|---|---|---|
| Pérdida estimada en el período | Stat | CLP | rojo si supera el costo de **un año** de observabilidad |
| Dinero que se pierde por minuto, por causa | Barras apiladas | CLP/min | línea en CLP 489.007/min (ritmo del incidente real) |
| Pérdida por causa en el período | Bar gauge | CLP | — |
| Costo de la observabilidad en el mismo período | Stat | CLP | — |
| Pérdida / costo de observar | Stat | veces | 1 / 10 |
| Costo anual de la observabilidad | Stat | CLP | — |
| Minutos de agenda silenciosa que pagan un año | Stat | minutos | — |
| Impacto directo del incidente real | Stat | CLP | — |

Los parámetros económicos del post-mortem (4.2) son **constantes del dashboard** (`$valor_agendamiento`, `$valor_oportunidad`, `$valor_reserva`, `$tasa_rechazo_normal`, `$prob_abandono`, `$usd_clp`, `$costo_obs_mensual_usd`). Así se ven y se cambian en un solo lugar.

### 4.7 Estrategia FinOps

Detalle y tablas completas en [`finops/proyeccion.md`](finops/proyeccion.md). Modelo reproducible en [`finops/modelo_financiero.py`](finops/modelo_financiero.py).

**Etiquetado (AC-6).**
- Se usa la taxonomía de 5 claves de la EP4, aplicada **como código** con `default_tags`. Nomenclatura: claves en PascalCase sin tildes; valores en minúsculas con guiones, salvo el código `CC-####`.

| Clave | Pregunta que responde | Valor |
|---|---|---|
| `Entorno` | ¿En qué etapa está el recurso? | `laboratorio` (en producción, `produccion`) |
| `Responsable` | ¿Qué equipo responde por el recurso y su gasto? | `equipo-sre` |
| `CentroDeCostos` | ¿A qué presupuesto se imputa? | `CC-1001` (TI Observabilidad) |
| `Proyecto` | ¿Qué iniciativa justifica el recurso? | `andysmotors-observabilidad` |
| `Plataforma` | ¿A qué sistema del negocio sirve? | `agenda`, `crm`, `pagos` o `transversal` |

- Cobertura: instancia, volumen EBS, ENI, Security Group, Log Group, tópico SNS y las 5 alarmas. Las alarmas llevan la `Plataforma` de la falla que vigilan, así el costo de cada alarma se imputa al sistema de negocio que protege. Detalle recurso por recurso en [`finops/proyeccion.md`](finops/proyeccion.md#recursos-y-su-etiquetado).
- Los recursos secundarios que no heredan `default_tags` (**volumen EBS** y **ENI**) se etiquetan de forma explícita. La meta es 100 % de los recursos etiquetables, frente al 88 % de la EP4.
- Lo que no admite etiquetas (dashboard, filtros métricos, suscripción) se atribuye por convención de nombre y Cost Category.

| Instancia EC2 | Volumen EBS (cifrado con KMS) | Interfaz de red (ENI) |
|---|---|---|
| ![](evidencias/capturas/arq-1b-ec2-etiquetas.png) | ![](evidencias/capturas/finops-1b-ebs.png) | ![](evidencias/capturas/finops-1c-eni.png) |

Los dos recursos que no heredan `default_tags` (EBS y ENI) quedaron con las mismas 6 etiquetas que la instancia: **100 % de los recursos etiquetables**.

**Dimensiones del costo (IL 4.1).** El mismo gasto se lee en tres dimensiones, y cada decisión de rendimiento mueve alguna de ellas:

| Dimensión | Cómo se mide aquí | Relación con el rendimiento y la escalabilidad |
|---|---|---|
| **Producto o servicio** | CloudWatch USD 271,43/mes (89 %: Escenario B de la EP4 + 11 métricas, 5 alarmas, dashboard y Logs Insights) · servidor de monitoreo USD 32,77/mes (11 %: t3.medium + 30 GB gp3) | Cada métrica en CloudWatch cuesta USD 0,30/mes: si los filtros se dividieran por sucursal, las 11 series pasarían a 55. Por eso la alta resolución vive en Prometheus, donde solo cuesta disco |
| **Tiempo** | USD 0,0416/hora del servidor · USD 304,20/mes · USD 3.650,38/año | El costo de logs crece con el tráfico: la campaña de las 10:30 multiplicó el volumen por 2,5. La retención (7 días en el laboratorio, 30 en producción) acota el almacenamiento acumulado |
| **Región** | Precios de lista de us-east-1, la región del Learner Lab | Logs, métricas, alarmas y servidor quedan en la misma región, sin transferencia de datos entre regiones. Llevarlo a otra región cambia los precios unitarios, no la estructura del modelo |

**Proyección financiera (AC-7).**

Fórmulas del modelo ([`finops/modelo_financiero.py`](finops/modelo_financiero.py)), con las cifras del post-mortem:

```text
Pérdida por minuto de agenda silenciosa = (486 agendamientos / 278 min) × CLP 279.720 = CLP 489.007/min
Costo anual de observar                 = USD 3.650,38 × CLP 950               ≈ CLP 3.467.857
Punto de equilibrio                     = CLP 3.467.857 / CLP 489.007           = 7,1 min de falla al año
Duración de cada falla con alarmas      = MTTD medido (1,4 min) + tiempo de respuesta del equipo (30, 60 o 90 min)
Pérdida evitada                         = Σ por falla [ pérdida por minuto × (duración real − duración con alarmas) ]
ROI con 1 incidente al año              = (pérdida evitada − costo anual) / costo anual
```

| Concepto | Valor |
|---|---|
| Costo de la observabilidad en producción (Escenario B de la EP4 + servidor de monitoreo + piezas de la EFT) | **USD 304,20/mes** · USD 3.650,38/año · **CLP 3.467.857/año** |
| Pérdida por minuto de agenda silenciosa (486 / 278 min × CLP 279.720) | **CLP 489.007/min** |
| Punto de equilibrio | **7,1 minutos** de esa sola falla pagan un año de observabilidad |
| Incidente INC-2026-1114 | Equivale a **44,7 años** de observabilidad |
| Pérdida evitada por incidente (MTTD supuesto de 6 min, respuesta de 60 min, escenario base) | **CLP 105.496.240** (68 % del impacto) |
| Pérdida evitada por incidente **con el MTTD medido de 1,4 min** (respuesta de 30 / 60 / 90 min) | **CLP 130,9 / 108,9 / 86,8 millones** |
| ROI con 1 incidente al año y MTTD medido (respuesta de 30 / 60 / 90 min) | **37x / 30x / 24x** (con el MTTD supuesto de 6 min y 60 min de respuesta era 29x) |

Con el MTTD medido se regeneró la proyección completa en [`finops/proyeccion_medida.md`](finops/proyeccion_medida.md) (escenario base 1,4 min y pesimista 13,8 min).

**Optimización.**
- Filtros métricos en vez de `PutMetricData`.
- Métricas de alta resolución en Prometheus (gratis) y solo 11 métricas en CloudWatch.
- Retención de 7 días en el laboratorio y 30 en producción.
- Alarmas estándar de 60 s.
- Monitoreo detallado de EC2 solo para la demostración.
- **AWS Budget implementado** ([`finops/crear_presupuesto.sh`](finops/crear_presupuesto.sh)): USD 335/mes (costo proyectado + 10 %), filtrado por `Proyecto = andysmotors-observabilidad`, con aviso al 80 % del gasto real y al 100 % del gasto proyectado. Se mantiene además la alarma de costo de la EP4.

| AWS Budget creado | Costo acumulado de la cuenta en el mes |
|---|---|
| ![](evidencias/capturas/finops-2-budget.png) | ![](evidencias/capturas/finops-2-facturacion.png) |

### 4.8 Evidencias dinámicas

Grabadas **durante la corrida final** del 10-12-2026 (velocidad x6, inicio 20:47:04 UTC). Cada video de 2 a 9 minutos reales se aceleró a unos 30 s para el GIF, de modo que cada uno muestra **antes, durante y después** del cambio. Las horas son de Chile (UTC-3).

| Dashboard | Momento grabado | GIF |
|---|---|---|
| Negocio | 17:59-18:02 · `agenda_silenciosa`: visitas guardadas de 100 % a 0 % y "visitas fantasma" subiendo | ![](evidencias/gif/grafana-2-negocio.gif) |
| Infraestructura | 18:07-18:11 · `db_lenta`: p95 de CRM y stock a ~1 s, web a ~2 s, mientras **9/9 targets UP, 0 % de errores 5xx y CPU baja** | ![](evidencias/gif/grafana-1-infraestructura.gif) |
| Infraestructura (dependencias) | 18:13-18:16 · `gateway_lento`: el p95 del proveedor externo salta a varios segundos; las plataformas internas siguen en ~1 s | ![](evidencias/gif/grafana-1c-proveedor.gif) |
| Negocio | 18:18-18:25 · `crm_huerfano` y `gateway_rechazos`: el rechazo de pagos sube de 4,9 % a 37,5 % | ![](evidencias/gif/grafana-2b-crm-pagos.gif) |
| Costos y Pérdidas | 18:27-18:29 · todas las fallas activas: el contador de pérdida en CLP sube en vivo | ![](evidencias/gif/grafana-3-costos.gif) |
| CloudWatch | 18:30-18:32 · dashboard unificado con **las 5 alarmas en ALARM** | ![](evidencias/gif/cloudwatch-dashboard.gif) |
| Negocio (recuperación) | 18:38-18:47 · las fallas se apagan: Agenda y CRM vuelven al 100 % y el rechazo a 7,1 % | ![](evidencias/gif/grafana-4-recuperacion.gif) |

Capturas fijas del mismo recorrido:

| Antes de la falla (línea base) | Agenda en falla: 31,8 % y 23 "visitas fantasma" |
|---|---|
| ![](evidencias/capturas/grafana-2-negocio-base.png) | ![](evidencias/capturas/grafana-2-negocio-falla.png) |
| **El punto ciego: Infraestructura en verde con la agenda fallando** | **p95 de las dependencias: BD frente a proveedor** |
| ![](evidencias/capturas/grafana-1b-infra-sin-cambio.png) | ![](evidencias/capturas/grafana-1c-dependencias.png) |

*Nota sobre los montos del dashboard de Costos y Pérdidas:* el generador de la simulación produce ~60 agendamientos por minuto, cuando la operación real tuvo 1,75, así que el contador llega a cientos de millones de CLP. Demuestra que cada evento se valoriza en vivo; la cifra oficial del incidente sigue siendo la del post-mortem (CLP 154.843.440).

La bitácora de la simulación está en [`evidencias/bitacora/`](evidencias/bitacora/).

---

## 5. Conclusiones

**El problema no era de herramientas, sino de qué se observaba.** El 14 de noviembre AndysMotors tenía CloudWatch funcionando, y todo lo que miraba estaba en verde. Las aplicaciones ya emitían la métrica que habría delatado la falla (`agendamientos_confirmados_total` plana desde las 10:12) y los logs ya registraban cada agendamiento descartado con su sucursal. La observabilidad implementada no inventa señales nuevas: **recolecta, centraliza y alerta sobre las que ya existían**, poniendo el resultado del negocio por delante del estado de los servidores.

**Detección temprana de cada falla.**
- `agenda_silenciosa` y `crm_huerfano` no tienen ninguna señal técnica. Solo las detecta una alarma de negocio, cuyo umbral es 1 evento porque su valor nominal es 0.
- `db_lenta` habría pasado inadvertida con un umbral en el SLO, porque el sitio quedó en 1,9 s. La alerta temprana en 500 ms la detecta en el primer minuto.
- `gateway_lento` se aísla en el proveedor midiendo la latencia de salida, mientras la CPU plana descarta un problema propio. Eso habría evitado tratar el ticket como P3 durante una hora.
- `gateway_rechazos` se detecta por tasa (15 % frente al 4 % normal) y no por conteo, así que funciona con cualquier volumen.

Cada falla queda con una alarma automática a soporte, con un **MTTD medido de 1,4 minutos** (83 s de promedio, 5 de 5 fallas) frente a los 188 minutos del post-mortem.

**Arquitectura integrada.** Prometheus y Grafana aportan resolución, PromQL y tableros para cada audiencia sin costo por métrica. CloudWatch aporta logs centralizados y alarmas que siguen funcionando aunque la instancia caiga. La matriz de la sección 4.5 muestra que ninguna capa sola cubre las cinco fallas y que la integración sí.

**Justificación financiera.** Observar cuesta CLP 3,47 millones al año; un solo incidente costó CLP 154,8 millones. Siete minutos de agenda silenciosa pagan un año de observabilidad. La pregunta para la gerencia no es si conviene invertir, sino **cuánto cuesta cada minuto de no ver**: CLP 489.007 solo en agendamientos.

**Limitaciones y próximos pasos.**
- **Tráfico simulado.** Los umbrales de tasa se deben recalibrar con datos de producción, revisando la tasa de falsos positivos de la alarma de rechazos.
- **Una sola instancia.** En producción el monitoreo debe separarse de lo monitoreado; su costo ya está incluido.
- **Alarma de ausencia de logs.** `notBreaching` no cubre una caída total sin eventos, así que se recomienda una alarma de "cero agendamientos en horario comercial" (recomendación pendiente de la EP3).
- **Trazas distribuidas.** El siguiente pilar es agregar trazas (AWS X-Ray, Grafana Tempo) para seguir cada transacción sin depender de buscar el `request_id` en los logs.
- **Acciones AC-8 a AC-10.** Siguen siendo necesarias: la observabilidad detecta en minutos, pero las pruebas de persistencia evitan que la falla llegue a producción.

---

## 6. Cómo reproducir esta solución

```
ady1103-andysmotors-eft/
├── terraform/            EC2, Security Group, Log Group, 11 filtros, SNS, 5 alarmas, dashboard (IaC)
├── monitoring/           docker-compose (Prometheus, Grafana, node_exporter), prometheus.yml, reglas, dashboards
├── cloudwatch/           configuración del CloudWatch Agent + explicación clave por clave
├── promql/               consultas PromQL documentadas
├── logs-insights/        consultas de Logs Insights
├── finops/               proyección financiera y modelo reproducible
├── scripts/              eft.sh (atajos), generar_dashboards.py, probar_filtros.py, tiempos_deteccion.py
├── docs/                 guion de evidencias, guion de la presentación y la presentación (PowerPoint)
├── evidencias/           41 capturas, 7 GIF y la bitácora de la corrida final
└── .github/workflows/    validación automática en cada push (promtool, terraform validate, shellcheck, dashboards)
```

**Validación continua.** Cada push ejecuta [`validacion.yml`](.github/workflows/validacion.yml) en GitHub Actions sin credenciales de AWS: `promtool check config`, `check rules` y las pruebas unitarias de las alertas con la misma versión de Prometheus que corre en la instancia; `terraform init -backend=false` y `validate`; `shellcheck` de los scripts y del `user_data`; y que el generador de dashboards reproduzca exactamente los JSON versionados, para que nadie los edite a mano. La insignia **Validación** al inicio de este informe muestra el resultado del último push.

1. **Publicar este repositorio** en GitHub como público. La instancia lo clona al arrancar.
2. **CloudShell del Learner Lab:** `git clone <este repo> && cd ady1103-andysmotors-eft/terraform && cp terraform.tfvars.example terraform.tfvars` y completar el archivo (IP propia, correo y claves).
3. `./scripts/eft.sh desplegar`. Después, **confirmar la suscripción de SNS** en el correo.
4. Esperar unos 6 minutos y conectarse a la instancia (EC2 Instance Connect): `./eft/scripts/eft.sh verificar`. Deben aparecer 11 contenedores, 9 targets `UP` y el agente en `running`.
5. **Ensayo:** `./eft/scripts/eft.sh ensayo` (~31 min) para confirmar que cada falla mueve un panel.
6. **Corrida final:** `./eft/scripts/eft.sh simular` (~62 min), grabando según [`docs/guion-evidencias.md`](docs/guion-evidencias.md).
7. `./scripts/eft.sh evidencias` y `python3 scripts/tiempos_deteccion.py …`.
8. `./scripts/eft.sh destruir` **solo después** de tener todas las evidencias.

---

## 7. Bibliografía

Amazon Web Services. (s. f.-a). *Creating metrics from log events using filters*. Amazon CloudWatch Logs User Guide. https://docs.aws.amazon.com/AmazonCloudWatch/latest/logs/MonitoringLogData.html

Amazon Web Services. (s. f.-b). *Using Amazon CloudWatch alarms*. Amazon CloudWatch User Guide. https://docs.aws.amazon.com/AmazonCloudWatch/latest/monitoring/AlarmThatSendsEmail.html

Amazon Web Services. (s. f.-c). *Using metric math*. Amazon CloudWatch User Guide. https://docs.aws.amazon.com/AmazonCloudWatch/latest/monitoring/using-metric-math.html

Amazon Web Services. (s. f.-d). *Collect metrics, logs, and traces with the CloudWatch agent*. https://docs.aws.amazon.com/AmazonCloudWatch/latest/monitoring/Install-CloudWatch-Agent.html

Amazon Web Services. (s. f.-e). *Analyzing log data with CloudWatch Logs Insights*. https://docs.aws.amazon.com/AmazonCloudWatch/latest/logs/AnalyzingLogData.html

Amazon Web Services. (s. f.-f). *Amazon CloudWatch pricing*. https://aws.amazon.com/cloudwatch/pricing/

Amazon Web Services. (s. f.-g). *Amazon EC2 On-Demand pricing*. https://aws.amazon.com/ec2/pricing/on-demand/

Amazon Web Services. (s. f.-h). *Tagging best practices*. https://docs.aws.amazon.com/whitepapers/latest/tagging-best-practices/

asanchezo-duoc. (2026). *ADY1103-Activities: Casos/AndysMotors/eft* [Repositorio de GitHub]. https://github.com/asanchezo-duoc/ADY1103-Activities

Beyer, B., Jones, C., Petoff, J., & Murphy, N. R. (Eds.). (2016). *Site reliability engineering: How Google runs production systems*. O'Reilly Media.

FinOps Foundation. (s. f.). *FinOps framework*. https://www.finops.org/framework/

Grafana Labs. (s. f.). *Provision Grafana*. https://grafana.com/docs/grafana/latest/administration/provisioning/

HashiCorp. (s. f.). *AWS provider: default_tags*. https://registry.terraform.io/providers/hashicorp/aws/latest/docs

Majors, C., Fong-Jones, L., & Miranda, G. (2022). *Observability engineering: Achieving production excellence*. O'Reilly Media.

Prometheus Authors. (s. f.-a). *Recording rules*. https://prometheus.io/docs/prometheus/latest/configuration/recording_rules/

Prometheus Authors. (s. f.-b). *Histograms and summaries*. https://prometheus.io/docs/practices/histograms/

---

## 8. Anexo: matriz de cumplimiento de la pauta

### 8.1 Indicadores de evaluación

| # | Indicador de la pauta | IL | Peso | Dónde está la evidencia |
|---|---|---|---:|---|
| 1 | Integra los tipos de monitoreo en el README | 1.1, 1.3 | 3 % | 4.1 (tipos de monitoreo y herramientas del mercado), 4.5 (matriz de correlación), 4.2, 4.3, 4.6 y 4.7 |
| 2 | Umbrales fundamentados en el SLA y el rubro | 1.2 | 3 % | 2.3 (conceptos, SLO afectados y contraste con la EP1) y 4.4.1 (cada umbral con su fundamento) |
| 3 | Orígenes de datos y targets en Prometheus, sin caídas | 2.1, 2.3 | 5 % | 4.2.1: `prometheus.yml`, retención, 9/9 targets UP y `up = 1` durante toda la corrida |
| 4 | 3 o más consultas PromQL optimizadas con evidencia | 2.2 | 3 % | 4.2.2: 5 consultas con su técnica, capturas de la corrida final y reglas de registro |
| 5 | Archivos comentados explicando la lógica | 2.1–3.2 | 2 % | Todos los archivos de `terraform/`, `monitoring/`, `scripts/`, `finops/` y `.github/`; el JSON del agente se explica en `cloudwatch/README.md` |
| 6 | Dashboard unificado en CloudWatch desde logs | 3.1, 3.3 | 5 % | 4.3.3: `terraform/dashboard.tf`, captura, GIF y 5 consultas de Logs Insights |
| 7 | Alarma sobre métrica personalizada + SNS | 3.2 | 5 % | 4.4.2, 4.4.4 (10 correos ALARM y OK, historial con la acción SNS) y 4.4.5 (tiempos medidos) |
| 8 | Tags estructurados en todos los recursos | 4.2 | 2 % | 4.7: taxonomía, nomenclatura, cobertura y capturas de EC2, EBS y ENI |
| 9 | Proyección costo-beneficio con el post-mortem | 4.1, 4.3 | 2 % | 4.7: dimensiones del costo, fórmulas, punto de equilibrio, ROI con el MTTD medido y AWS Budget |
| 10–16 | Presentación (alertas, arquitectura, discurso mixto, dashboards, trazabilidad, costos, FinOps) | todos | 70 % | [Presentación](docs/Defensa_EFT_ADY1103_AndysMotors.pptx) con notas del orador, [guion](docs/guion-presentacion.md) y las evidencias de 4.3.4, 4.4.5, 4.6 y 4.8 |

### 8.2 Estructura exigida del README y checklist de antecedentes mínimos

| Exigencia de las instrucciones | Dónde se cumple |
|---|---|
| Declaración de uso de IA **al inicio**, con herramienta, propósito y prompts | Primera sección del informe |
| 1. Introducción: modelo de negocio y rubro | Sección 1 |
| 2. Planteamiento del problema con los SLA/SLO afectados y el comportamiento simulado | Secciones 2.1 a 2.4 |
| 3. Objetivos de la observabilidad | Sección 3 |
| 4. Desarrollo: métricas de infraestructura y PromQL · instrumentación y logs · alarmas con evidencia de notificaciones · FinOps · evidencias dinámicas · requisitos de los dashboards | 4.2 · 4.3 · 4.4 · 4.7 · 4.8 · 4.6 (≥ 3 paneles con tipos distintos, lenguaje por audiencia, títulos, ejes y unidades, semáforo por SLO/SLA) |
| 5. Conclusiones reflexivas sobre la detección temprana | Sección 5 |
| Repositorio público con `prometheus.yml` y exporters comentados | [`monitoring/`](monitoring/) |
| Dashboard unificado de CloudWatch desde los logs del incidente | 4.3.3 |
| Alarma ligada a la métrica personalizada, con capturas de la notificación | 4.4.4 |
| Taxonomía FinOps aplicada a los recursos desplegados | 4.7 |
| Proyección financiera con los datos del post-mortem | 4.7 y [`finops/`](finops/) |
| GIF de los 3 dashboards reaccionando en tiempo real | 4.8 (7 GIF) |
| Presentación en PowerPoint para una audiencia mixta, sin consola en vivo, de 10 a 15 minutos | [`docs/Defensa_EFT_ADY1103_AndysMotors.pptx`](docs/Defensa_EFT_ADY1103_AndysMotors.pptx): 14 diapositivas, unos 13 minutos |
