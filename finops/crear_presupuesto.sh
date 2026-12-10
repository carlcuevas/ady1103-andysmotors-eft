#!/usr/bin/env bash
# =============================================================================
# crear_presupuesto.sh - AWS Budget mensual de la observabilidad (IL 4.3)
# =============================================================================
# Presupuesto de USD 335/mes (costo proyectado USD 304,20 + 10 % de margen),
# filtrado por la etiqueta Proyecto = andysmotors-observabilidad, con dos avisos:
#   - 80 % del gasto REAL       -> correo a soporte/finanzas
#   - 100 % del gasto PROYECTADO -> correo (avisa antes de pasarse)
# Se ejecuta en CloudShell:  bash finops/crear_presupuesto.sh [correo]
# Si el Learner Lab no permite budgets:CreateBudget, el error queda como
# evidencia y el presupuesto se documenta como propuesta para produccion.
# =============================================================================
set -euo pipefail

CORREO="${1:-carl.cuevasn@duocuc.cl}"
NOMBRE="andysmotors-observabilidad-mensual"
CUENTA="$(aws sts get-caller-identity --query Account --output text)"

aws budgets create-budget --account-id "$CUENTA" \
  --budget '{
    "BudgetName": "'"$NOMBRE"'",
    "BudgetLimit": {"Amount": "335", "Unit": "USD"},
    "TimeUnit": "MONTHLY",
    "BudgetType": "COST",
    "CostFilters": {"TagKeyValue": ["user:Proyecto$andysmotors-observabilidad"]}
  }' \
  --notifications-with-subscribers '[
    {"Notification": {"NotificationType": "ACTUAL", "ComparisonOperator": "GREATER_THAN",
                      "Threshold": 80, "ThresholdType": "PERCENTAGE"},
     "Subscribers": [{"SubscriptionType": "EMAIL", "Address": "'"$CORREO"'"}]},
    {"Notification": {"NotificationType": "FORECASTED", "ComparisonOperator": "GREATER_THAN",
                      "Threshold": 100, "ThresholdType": "PERCENTAGE"},
     "Subscribers": [{"SubscriptionType": "EMAIL", "Address": "'"$CORREO"'"}]}
  ]'

echo "Presupuesto creado. Verificacion:"
aws budgets describe-budget --account-id "$CUENTA" --budget-name "$NOMBRE" \
  --query 'Budget.[BudgetName,BudgetLimit.Amount,BudgetLimit.Unit,TimeUnit,CostFilters]' --output json
