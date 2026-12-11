# Guion de la defensa: reunión ejecutiva (12 minutos)

> **Archivo de la presentación:** [`Defensa_EFT_ADY1103_AndysMotors.pptx`](Defensa_EFT_ADY1103_AndysMotors.pptx), 14 diapositivas para unos 13 minutos, con el discurso completo en las notas del orador. Esta tabla es el guion base: la presentación lo sigue y separa en dos diapositivas la trazabilidad y la matriz de correlación.

**Formato.** Eres el consultor que presenta a la gerencia de AndysMotors. Usas solo el PowerPoint con los GIF y las capturas del repositorio; no abres AWS. Apunta a **12 minutos**, para dejar margen dentro de los 10 a 15 permitidos. Ensaya con cronómetro al menos dos veces.

**Regla de oro del lenguaje mixto (indicador 12).** Cada dato técnico va seguido de su traducción al negocio, por ejemplo: "el p95 de pagos llegó a 7 segundos; **eso es un cliente esperando en caja el triple de lo comprometido**".

---

| # | Lámina | Tiempo | Qué decir (idea central) | Indicador |
|---|---|---|---|---|
| 1 | **El costo de no ver** | 0:45 | "El 14 de noviembre perdimos CLP 154,8 millones en 4 h 38 min. Cero alertas. Nos avisó un cliente en el mesón de Maipú." | 12 |
| 2 | **Todo estaba en verde** | 1:00 | CPU 46 %, health checks 200, HAProxy en verde, y aun así Agenda guardaba 0 %. "Medíamos los servidores, no el negocio." Mostrar el GIF de Infraestructura con la CPU plana mientras Negocio cae. | 11, 13 |
| 3 | **Qué incumplimos** | 0:45 | Tabla de SLO afectados: disponibilidad 98,6 %, p95 de pagos 7,4 s y éxito de Agenda 0 %. El presupuesto de error del mes se consumió en un día. | 10 |
| 4 | **La arquitectura** | 1:30 | Diagrama: Prometheus y Grafana (resolución, PromQL, 3 audiencias, sin costo por métrica) + CloudWatch (logs centralizados, alarmas que no dependen del servidor, SNS). "Cada pieza resuelve un pedazo de la ceguera; juntas cubren las 5 fallas." Mostrar la matriz de la sección 4.5. | 11 |
| 5 | **Dashboard de Negocio** | 1:15 | GIF: visitas guardadas de 100 % a 0 % en un minuto. "Este es el panel que no existía. Con él, la falla de Agenda se ve en el primer minuto, no a las 3 horas." | 13 |
| 6 | **Dashboard de Infraestructura** | 1:00 | GIF: p95 de stock y CRM en ámbar con `db_lenta`; el proveedor en rojo con `gateway_lento`, con la CPU siempre verde. "La alerta temprana en 500 ms existe porque un umbral en 2 s nunca habría sonado: el sitio quedó en 1,9." | 10, 13 |
| 7 | **Del log al correo: trazabilidad** | 2:00 | Las 7 capturas en secuencia: log local → agente → Log Stream → filtro → métrica → alarma → correo, con la hora en cada paso. Explica el disparador: Suma por 60 s, 1 de 1 punto, umbral 1 porque lo normal es 0, `notBreaching` de madrugada y aviso de vuelta a OK. **Es el ítem que más pesa (18 %): no lo apures.** | **14** |
| 8 | **Tiempos de detección** | 1:00 | Tabla de la bitácora: 5 de 5 fallas detectadas en segundos o minutos, frente a 188 min. Aclara que la latencia de la alarma no depende de la velocidad x6; la columna x6 es la cota pesimista. | 10, 14 |
| 9 | **Dashboard de Costos y Pérdidas** | 1:15 | GIF del contador de CLP subiendo. "Cada minuto de agenda silenciosa cuesta CLP 489 mil. Al lado, lo que cuesta observar ese mismo minuto: unos pesos." | 15 |
| 10 | **La inversión** | 1:15 | USD 304,20/mes (CLP 3,47 M/año), con todos los recursos etiquetados por centro de costo. Siete minutos de falla pagan un año. Pérdida evitada en el escenario base: CLP 105 M por incidente, ROI de 30x con un solo incidente al año (MTTD medido de 1,4 min). | 9, 16 |
| 11 | **Recomendación** | 0:30 | Aprobar la implementación en producción, separar el servidor de monitoreo, configurar el Budget de USD 335/mes y avanzar con AC-8 a AC-10. | 12, 16 |

---

## Preguntas probables y respuesta corta

| Pregunta | Respuesta |
|---|---|
| ¿Por qué no alertar por CPU? | "La CPU llegó al 46 % y nunca explicó el problema. Ninguna de las 5 fallas era de capacidad. Las alarmas van sobre resultados del negocio." |
| ¿No genera falsas alarmas un umbral de 1 evento? | "El valor normal es 0: en operación sana nunca se descarta un agendamiento. Un falso positivo cuesta minutos de revisión; uno negativo, CLP 279.720 por cliente." |
| ¿Por qué 15 % en rechazos y no 5 %? | "Lo normal es 4 % y con poco volumen fluctúa. Con 15 % durante 2 minutos, la probabilidad de alarma por azar es ≈ 0,03 % y el incidente llegó a 45 %. Detecta sin hacer ruido." |
| ¿Por qué dos herramientas y no solo CloudWatch? | "Prometheus mide 15 s, sin costo por métrica y con percentiles exactos. CloudWatch guarda los logs y alarma aunque el servidor caiga. Cada métrica de negocio en CloudWatch cuesta USD 0,30/mes; en Prometheus, solo disco." |
| ¿Qué pasa si se cae la instancia? | "Las alarmas viven en CloudWatch, fuera de la instancia. En producción recomiendo separar el servidor de monitoreo; ya está costeado." |
| ¿Cómo se optimiza el costo? | "Filtros sobre logs en vez de PutMetricData (era el 64 % del costo en la auditoría), retención de 30 días, alarmas estándar y monitoreo detallado de EC2 desactivado en producción." |
| ¿Y si el incidente dura menos? | "El punto de equilibrio son 7 minutos de agenda silenciosa al año. Basta un incidente pequeño para pagar la inversión." |
| ¿Cómo sabe que la pérdida en Grafana es correcta? | "Usa los mismos parámetros del post-mortem como constantes visibles, y las fórmulas restan la tasa normal de rechazo de 4 % para no cobrar lo que siempre ocurre." |
