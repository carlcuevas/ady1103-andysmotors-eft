# Consultas PromQL para aislar las fallas del incidente

Este documento responde al indicador 4 de la pauta: al menos 3 consultas optimizadas en PromQL que identifiquen fallas de infraestructura, con evidencia visual.

**Criterio de diseño.** Cada consulta usa una **técnica distinta** para no repetir lógica, y cada una responde una pregunta de diagnóstico distinta:

| # | Pregunta de diagnóstico | Técnica PromQL | Falla que aísla |
|---|---|---|---|
| 1 | ¿Qué plataforma devuelve errores? | Ratio de `rate()` con `sum by` y protección contra series vacías | Errores 5xx por plataforma (`gateway_rechazos` devuelve 402 y el proveedor devuelve 502) |
| 2 | ¿Qué plataforma se volvió lenta? | `histogram_quantile` sobre buckets agregados por `(le, servicio)` | `db_lenta` (stock, agenda, CRM y pagos) |
| 3 | ¿La lentitud es nuestra o del proveedor? | `histogram_quantile` sobre la latencia de **salida** (dependencias), filtrado por `destino` | `gateway_lento` (proveedor externo) |
| 4 | ¿La infraestructura explica algo? | Saturación desde `node_exporter` con `avg` y `rate` sobre el contador de CPU ociosa | Ninguna: demuestra el punto ciego del post-mortem |
| 5 | ¿El negocio está funcionando? | Ratio entre dos contadores de negocio | `agenda_silenciosa` (sin ninguna señal técnica) |

**Optimización aplicada (para el nivel "Muy buen desempeño").**
- **Agregar antes del cuantil.** `histogram_quantile(0.95, sum by (le, servicio)(rate(..._bucket[1m])))` agrega los buckets de todas las instancias y rutas antes de calcular el percentil. Calcular el p95 por serie y después promediar es matemáticamente incorrecto (los percentiles no se promedian) y además es más costoso.
- **`sum by` con solo las etiquetas necesarias.** Se descartan `method`, `route`, `instance` y `status_code` cuando no aportan al diagnóstico, para reducir la cardinalidad del resultado.
- **Filtrar en el selector, no después.** `route!~"/health|/metrics"` deja fuera los health checks y los scrapes de Prometheus antes de calcular `rate()`, porque no son clientes.
- **Reglas de registro.** Las consultas pesadas se precalculan cada 15 s en `monitoring/prometheus/rules/andysmotors.rules.yml`. Los dashboards leen la serie ya calculada (`servicio:latencia_p95:seconds1m`) en vez de recalcular el histograma en cada refresco de cada panel.
- **Ventana `[1m]`.** Con scrape de 15 s tiene 4 muestras. La simulación comprime el tiempo x6, así que una ventana de 5 min equivaldría a 30 min del incidente y ocultaría el inicio de cada falla.

---

## Consulta 1: tasa de errores 5xx por plataforma

```promql
(
  sum by (servicio) (rate(http_requests_total{status_code=~"5..", route!~"/health|/metrics"}[1m]))
  or
  sum by (servicio) (rate(http_requests_total{route!~"/health|/metrics"}[1m])) * 0
)
/
sum by (servicio) (rate(http_requests_total{route!~"/health|/metrics"}[1m]))
```

- **Qué hace:** fracción de respuestas 5xx sobre el total, por plataforma, en el último minuto.
- **Por qué `or ... * 0`:** si una plataforma no tuvo ningún 5xx, el numerador no existe y la plataforma desaparecería del resultado. Con esto vale 0, que es el dato correcto.
- **Regla de registro equivalente:** `servicio:http_errores_5xx:ratio_rate1m`.
- **Umbral:** 0,5 % (límite del SLO de disponibilidad de 99,5 %) y 1 % (SLA de 99 %).
- **Hallazgo:** pagos arrastra cerca de 1 % de errores 502 en operación normal, por la falla base del proveedor externo. La disponibilidad de pagos queda estructuralmente cerca del SLA aunque el resto de la plataforma esté sana. Es un riesgo contractual con el proveedor, no de la infraestructura propia.
- **Evidencia:** `evidencias/capturas/promql-1-errores.png` (Prometheus > Graph, rango de la simulación).

## Consulta 2: latencia p95 por plataforma

```promql
histogram_quantile(0.95,
  sum by (le, servicio) (
    rate(http_request_duration_seconds_bucket{route!~"/health|/metrics"}[1m])
  )
)
```

- **Qué hace:** el tiempo bajo el cual responde el 95 % de las peticiones de cada plataforma.
- **Qué muestra en el incidente:** con `db_lenta`, stock, agenda y CRM pasan de unos 5 ms a cientos de ms. Pagos además sube a varios segundos con `gateway_lento`.
- **Regla de registro equivalente:** `servicio:latencia_p95:seconds1m`.
- **Umbrales:** 0,5 s = degradación temprana (ámbar), 2 s = SLO (naranjo), 3 s = SLA (rojo).
- **Limitación honesta:** los buckets del histograma de la app son 0,5 · 1 · 2,5 · 5 s. Un p95 cercano a 2 s se interpola entre 1 y 2,5 s, con un error de hasta ±0,75 s. Por esto el SLI de la EP1 ("% de peticiones ≤ 800 ms") no se puede medir exacto con esta app y se adopta el p95 del post-mortem.
- **Evidencia:** `evidencias/capturas/promql-2-p95.png`.

## Consulta 3: p95 de las dependencias (¿nuestra o del proveedor?)

```promql
histogram_quantile(0.95,
  sum by (le, destino) (
    rate(dependencia_request_duration_seconds_bucket[1m])
  )
)
```

- **Qué hace:** mide lo que tarda **cada dependencia** en responder, desde el punto de vista de quien la llama. `destino="gateway-externo"` es el proveedor de pagos; `stock-api`, `agenda-api` y `crm-api` son plataformas internas.
- **Por qué aísla la causa:** con `gateway_lento` sube solo `gateway-externo` (de ~0,4 s a 3-8 s), mientras la CPU de la instancia no cambia. La lentitud está **fuera** de AndysMotors. Durante el incidente real este dato existía en `/metrics` y nadie lo recolectaba: el ticket se trató como P3 durante una hora.
- **Regla de registro equivalente:** `destino:dependencia_latencia_p95:seconds1m`.
- **Evidencia:** `evidencias/capturas/promql-3-dependencias.png`.

## Consulta 4: saturación de CPU de la instancia (la que NO se movió)

```promql
100 * (1 - avg(rate(node_cpu_seconds_total{mode="idle"}[1m])))
```

- **Qué hace:** porcentaje de CPU usado, como 1 menos el tiempo ocioso promediado entre núcleos.
- **Por qué se incluye:** es la métrica que el 14 de noviembre estaba "en verde" (máximo 46 %). Graficada junto a las consultas 2 y 3 demuestra que **ninguna falla del incidente era de saturación**: la observabilidad tenía que medir resultados, no recursos.
- **Regla de registro equivalente:** `instancia:cpu_uso:ratio1m`.
- **Evidencia:** `evidencias/capturas/promql-4-cpu.png`.

## Consulta 5: éxito de negocio de Agenda

```promql
sum(rate(agendamientos_confirmados_total[1m]))
/
sum(rate(agendamientos_solicitados_total[1m]))
```

- **Qué hace:** fracción de agendamientos que realmente quedaron en la base de datos (SLO ≥ 99 %).
- **Qué muestra:** con `agenda_silenciosa` cae a **0** mientras las consultas 1, 2 y 4 siguen normales. Es la falla que costó CLP 76 millones y que ninguna métrica técnica puede ver.
- **Regla de registro equivalente:** `negocio:agenda_exito:ratio1m`.
- **Evidencia:** `evidencias/capturas/promql-5-agenda.png`.

---

## Consultas de valorización (dashboard de Costos y Pérdidas)

Las variables `$valor_*` son constantes del dashboard con los parámetros del post-mortem (4.2). `$__range` es el rango de tiempo elegido en Grafana.

```promql
# Pérdida por agendamientos no guardados (CLP)
clamp_min(sum(increase(agendamientos_solicitados_total[$__range]))
        - sum(increase(agendamientos_confirmados_total[$__range])), 0) * $valor_agendamiento

# Pérdida por oportunidades sin cliente (CLP)
clamp_min(sum(increase(oportunidades_creadas_total[$__range]))
        - sum(increase(oportunidades_vinculadas_total[$__range])), 0) * $valor_oportunidad

# Pérdida por pagos fallidos SOBRE la tasa normal de 4 % (CLP)
clamp_min((sum(increase(pagos_total{resultado=~"rechazado|error"}[$__range])) or vector(0))
        - $tasa_rechazo_normal * sum(increase(pagos_total[$__range])), 0)
  * $prob_abandono * $valor_reserva
```

**Por qué `clamp_min(..., 0)`.** `increase()` extrapola en los bordes de la ventana, así que una resta puede dar un número levemente negativo cuando no hay pérdida. Una pérdida negativa no tiene sentido de negocio.

**Ventana.** `$__range` valoriza todo el período visible, que es la pregunta "¿cuánto llevamos perdido?". `[1m]` da el ritmo, que responde "¿cuánto estamos perdiendo por minuto?".

## Cómo capturar la evidencia

1. Abre `http://<IP>:9090/graph`, pega la consulta y elige **Graph**.
2. Ajusta el rango para que cubra toda la simulación (por ejemplo, `1h` terminando al final de la corrida).
3. Toma la captura con la URL y el rango visibles.
4. Guárdala con el nombre indicado en cada consulta, dentro de `evidencias/capturas/`.
