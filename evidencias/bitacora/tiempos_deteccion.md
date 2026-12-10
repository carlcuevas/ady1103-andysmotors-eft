| Falla (escenario) | Hora incidente | Falla ON (hora real) | Alarma | ALARM (hora real) | Deteccion (s reales) | Equivalente en el incidente (min) | Mejora vs. 188 min |
|---|---|---|---|---|---:|---:|---:|
| agenda_silenciosa | 10:12 | 20:59:04 | AndysMotors-AgendaSilenciosa | 21:00:21 | 78 | 7,8 | 24 veces mas rapido |
| db_lenta | 11:05 | 21:07:54 | AndysMotors-BD-Lenta | 21:08:55 | 61 | 6,1 | 31 veces mas rapido |
| gateway_lento | 11:40 | 21:13:44 | AndysMotors-Pagos-Lentos | 21:14:52 | 69 | 6,9 | 27 veces mas rapido |
| crm_huerfano | 12:10 | 21:18:44 | AndysMotors-CRM-OportunidadesHuerfanas | 21:19:50 | 67 | 6,7 | 28 veces mas rapido |
| gateway_rechazos | 12:30 | 21:22:04 | AndysMotors-Pagos-TasaRechazo | 21:24:22 | 138 | 13,8 | 14 veces mas rapido |

- Fallas detectadas: 5 de 5.
- Deteccion promedio: 83 s reales (MTTD equivalente en produccion: 1,4 min).
- Peor caso con el tiempo comprimido x6: 13,8 min del incidente (post-mortem: 188 min y 0 alertas).
