# Consultas de CloudWatch Logs Insights sobre el incidente

Estas consultas corren sobre el Log Group `/andysmotors/plataformas`, que recibe los logs de las 6 plataformas. Las cuatro primeras también están como widgets del dashboard `AndysMotors-Incidente-INC-2026-1114`.

> **Rango de tiempo.** Ajústalo **a la ventana exacta de la bitácora**: inicio y fin de la simulación, tomados de `bitacora_incidente_<fecha>.csv` y escritos en UTC. En la EP3 un rango de 7 días mezcló una corrida preliminar con la principal (338 eventos en vez de los de una sola corrida). Con el rango acotado, las cifras son las de esta simulación y nada más.

En todas se excluye el evento administrativo del laboratorio (`escenario de falla modificado`), porque no existe en un incidente real.

## 1. Impacto por sucursal (la tabla 4.1 del post-mortem, reconstruida desde los logs)

```
fields @timestamp, sucursal, cliente_nombre
| filter mensaje = "agendamiento descartado sin persistir"
| stats count(*) as agendamientos_perdidos, count_distinct(cliente_nombre) as clientes_afectados by sucursal
| sort agendamientos_perdidos desc
```

Responde "¿qué sucursales deben recontactar a cuántos clientes?". El 14 de noviembre esta pregunta se respondió a mano después del incidente; aquí se responde en segundos.

## 2. Latencia p95 por plataforma, minuto a minuto

```
filter mensaje = "peticion atendida" and ruta not like /health|metrics/
| stats pct(duracion_ms, 95) as p95_ms, count(*) as peticiones by servicio, bin(1m)
```

Es el mismo SLI de latencia que mide Prometheus, calculado aquí desde los logs. Si ambos coinciden, la métrica es confiable porque dos fuentes independientes dan lo mismo.

## 3. Eventos warn y error agrupados por causa

```
filter nivel in ["warn", "error"] and mensaje != "escenario de falla modificado"
| stats count(*) as eventos, earliest(@timestamp) as primero, latest(@timestamp) as ultimo by servicio, nivel, mensaje
| sort eventos desc
```

`primero` y `ultimo` dan la ventana de cada falla medida desde los logs. Se comparan con la bitácora para confirmar que la ingesta no perdió eventos.

## 4. Trazar una transacción completa con `request_id`

```
fields @timestamp, servicio, mensaje, ruta, status, duracion_ms
| filter request_id = "<pegar un request_id de un agendamiento descartado>"
| sort @timestamp asc
```

Muestra el recorrido de un agendamiento: web → agenda (201 en pocos ms) → evento `agendamiento descartado sin persistir`. Prueba que el cliente recibió confirmación de algo que nunca se guardó.

## 5. Pagos: resultado y lentitud del proveedor por minuto

```
filter servicio = "pagos" and mensaje = "peticion atendida" and ruta = "/api/pagos"
| stats count(*) as pagos, max(duracion_ms) as max_ms, pct(duracion_ms, 95) as p95_ms by status, bin(1m) as minuto
| sort minuto asc
```

Para cada minuto muestra cuántos pagos terminaron en 201 (aprobado), 402 (rechazado por el proveedor) o 502 (error del proveedor), y cuánto tardaron. Reproduce desde los logs las dos alarmas de pagos: tasa de rechazo y pagos sobre 3 s.

## Evidencias a capturar

| Consulta | Archivo |
|---|---|
| 1 | `evidencias/capturas/logs-1-sucursales.png` |
| 2 | `evidencias/capturas/logs-2-p95.png` |
| 3 | `evidencias/capturas/logs-3-eventos.png` |
| 4 | `evidencias/capturas/logs-4-request-id.png` (paso 2 de la trazabilidad) |
| 5 | `evidencias/capturas/logs-5-pagos.png` |
