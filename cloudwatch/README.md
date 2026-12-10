# CloudWatch Agent: explicación línea por línea

El agente lee los seis logs JSON de las plataformas y los envía al Log Group `/andysmotors/plataformas`. También publica la memoria y el disco de la instancia, que EC2 no mide por sí solo.

JSON no admite comentarios y el agente rechaza las claves que no conoce. Por eso el archivo `amazon-cloudwatch-agent.json` va limpio y se documenta aquí, clave por clave.

## Sección `agent`

| Clave | Valor | Por qué |
|---|---|---|
| `metrics_collection_interval` | `60` | Una muestra por minuto de memoria y disco. Coincide con el período de 60 s de las alarmas: una resolución menor no adelanta ninguna alerta y cuesta más (hallazgo H5 de la EP4). |
| `logfile` | ruta del log del agente | Donde se diagnostica el agente si los logs no llegan a CloudWatch. |
| `omit_hostname` | `true` | Evita la dimensión `host` en las métricas. La serie queda solo con `InstanceId`, con menos cardinalidad (hallazgo H3 de la EP4) y con la misma dimensión que usa el dashboard. |
| `run_as_user` | `root` | Los archivos de `/var/log/andysmotors` los crean los contenedores como root. |

## Sección `metrics`

| Clave | Valor | Por qué |
|---|---|---|
| `namespace` | `CWAgent` | Namespace estándar del agente, separado de las métricas de negocio (`AndysMotors`). |
| `append_dimensions.InstanceId` | `${aws:InstanceId}` | El agente lo reemplaza por el ID real de la instancia (variable del agente, no de Terraform). |
| `mem.measurement` | `mem_used_percent` | Memoria usada en %. Con t3.small la instancia se quedaba sin memoria durante la simulación. |
| `disk.measurement` | `used_percent` | Disco usado en %, para anticipar si los logs locales o la TSDB llenan el volumen. |
| `disk.resources` | `["/"]` | Solo el disco raíz: menos series y menos costo. |
| `disk.drop_device` | `true` | Quita la dimensión `device`, que cambia si se recrea la instancia. |

## Sección `logs`

| Clave | Valor | Por qué |
|---|---|---|
| `force_flush_interval` | `5` | Envía los logs cada 5 s, de modo que el filtro métrico vea el evento casi en tiempo real. Este valor es el primer salto de latencia de la cadena log → alarma (indicador 14). |
| `file_path` | `/var/log/andysmotors/<p>.log` | Archivo que escribe cada plataforma gracias a `LOG_DIR`, montado como volumen en el host. |
| `log_group_name` | `/andysmotors/plataformas` | Un solo Log Group, creado por Terraform con retención explícita. Los filtros métricos y Logs Insights consultan las 6 plataformas a la vez. |
| `log_stream_name` | nombre de la plataforma | Un Log Stream por plataforma, para aislar rápido de dónde viene un evento. |

La retención no se define en el agente sino en Terraform (`retencion_logs_dias`), para que un solo lugar sea dueño de esa decisión de costo.

## Comandos de verificación (en la instancia)

```bash
# Estado del agente: debe decir "status": "running" y "configstatus": "configured"
sudo /opt/aws/amazon-cloudwatch-agent/bin/amazon-cloudwatch-agent-ctl -a status

# Log del agente si algo no llega a CloudWatch
sudo tail -n 50 /opt/aws/amazon-cloudwatch-agent/logs/amazon-cloudwatch-agent.log
```
