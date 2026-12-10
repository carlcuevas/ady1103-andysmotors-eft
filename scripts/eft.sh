#!/usr/bin/env bash
# =============================================================================
# eft.sh - Atajos para desplegar, verificar, simular y recolectar evidencias
# =============================================================================
# Donde se ejecuta cada comando:
#   [CloudShell]  desplegar · estado · evidencias · destruir
#   [Instancia]   verificar · ensayo · simular · bitacora
# (la instancia tiene AWS CLI y el rol LabRole, asi que "evidencias" tambien
#  funciona alli si CloudShell no esta disponible)
#
# Uso:  ./scripts/eft.sh <comando>
# =============================================================================
set -euo pipefail

RAIZ="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TF_DIR="$RAIZ/terraform"
EVID="$RAIZ/evidencias/bitacora"
REGION="${AWS_REGION:-us-east-1}"
CASO_EFT="$HOME/ADY1103-Activities/Casos/AndysMotors/eft"
PREFIJO_ALARMAS="AndysMotors-"

titulo() { printf '\n== %s ==\n' "$1"; }

case "${1:-ayuda}" in

  # ---------------------------------------------------------------- CloudShell
  desplegar)
    # Crea toda la infraestructura. Requiere terraform.tfvars completo y el
    # repositorio YA publicado en GitHub (la instancia lo clona al arrancar).
    cd "$TF_DIR"
    [ -f terraform.tfvars ] || { echo "Falta terraform/terraform.tfvars (copia terraform.tfvars.example)"; exit 1; }
    terraform init -upgrade
    terraform apply
    titulo "Siguiente paso"
    echo "1) Revisa tu correo y CONFIRMA la suscripcion de SNS."
    echo "2) Espera ~6 minutos a que la instancia termine de arrancar."
    echo "3) Conectate a la instancia y ejecuta: ./eft/scripts/eft.sh verificar"
    ;;

  estado)
    # Salidas de Terraform y estado de la suscripcion de SNS.
    cd "$TF_DIR"
    terraform output
    titulo "Suscripcion SNS (debe decir un ARN, no PendingConfirmation)"
    aws sns list-subscriptions-by-topic --region "$REGION" \
      --topic-arn "$(terraform output -raw sns_topic_arn)" \
      --query 'Subscriptions[].[Endpoint,SubscriptionArn]' --output table
    titulo "Estado de las alarmas"
    aws cloudwatch describe-alarms --region "$REGION" --alarm-name-prefix "$PREFIJO_ALARMAS" \
      --query 'MetricAlarms[].[AlarmName,StateValue,Threshold]' --output table
    ;;

  evidencias)
    # Guarda en evidencias/bitacora/ todo lo que sirve de prueba documental.
    mkdir -p "$EVID"
    titulo "Historial de alarmas -> historial_alarmas.json"
    # describe-alarm-history no acepta prefijo: se pide todo y se filtra por nombre con JMESPath.
    aws cloudwatch describe-alarm-history --region "$REGION" \
      --history-item-type StateUpdate --max-items 300 \
      --query "{AlarmHistoryItems: AlarmHistoryItems[?starts_with(AlarmName, '$PREFIJO_ALARMAS')]}" \
      --output json > "$EVID/historial_alarmas.json"
    aws cloudwatch describe-alarm-history --region "$REGION" \
      --history-item-type StateUpdate --max-items 300 \
      --query "AlarmHistoryItems[?starts_with(AlarmName, '$PREFIJO_ALARMAS')].[Timestamp,AlarmName,HistorySummary]" \
      --output table | tee "$EVID/historial_alarmas.txt"

    titulo "Configuracion de las alarmas -> alarmas.json"
    aws cloudwatch describe-alarms --region "$REGION" --alarm-name-prefix "$PREFIJO_ALARMAS" \
      --output json > "$EVID/alarmas.json"

    titulo "Filtros metricos -> filtros_metricos.txt"
    aws logs describe-metric-filters --region "$REGION" --log-group-name /andysmotors/plataformas \
      --query 'metricFilters[].[filterName,metricTransformations[0].metricName,filterPattern]' \
      --output table | tee "$EVID/filtros_metricos.txt"

    titulo "Log Group y retencion -> log_group.txt"
    aws logs describe-log-groups --region "$REGION" --log-group-name-prefix /andysmotors/plataformas \
      --query 'logGroups[].[logGroupName,retentionInDays,storedBytes]' --output table | tee "$EVID/log_group.txt"

    titulo "Etiquetas FinOps (Resource Groups Tagging API) -> etiquetas.txt"
    aws resourcegroupstaggingapi get-resources --region "$REGION" \
      --tag-filters Key=Proyecto,Values=andysmotors-observabilidad \
      --query 'ResourceTagMappingList[].{Recurso:ResourceARN,Entorno:Tags[?Key==`Entorno`]|[0].Value,Responsable:Tags[?Key==`Responsable`]|[0].Value,CentroDeCostos:Tags[?Key==`CentroDeCostos`]|[0].Value,Plataforma:Tags[?Key==`Plataforma`]|[0].Value}' \
      --output table | tee "$EVID/etiquetas.txt"
    echo
    echo "Listo. Descarga la carpeta evidencias/bitacora (CloudShell: Acciones > Descargar archivo)."
    ;;

  destruir)
    # Elimina todo lo creado. Hazlo SOLO cuando tengas todas las evidencias.
    cd "$TF_DIR"
    terraform destroy
    ;;

  # ----------------------------------------------------------------- Instancia
  verificar)
    titulo "Contenedores del caso y del monitoreo (deben ser 11)"
    docker ps --format 'table {{.Names}}\t{{.Status}}'
    titulo "Targets de Prometheus (todos deben estar 'up')"
    curl -s localhost:9090/api/v1/targets | python3 -c \
      "import json,sys; [print(f\"{t['labels']['job']:<20} {t['labels'].get('componente',''):<16} {t['health']}\") for t in json.load(sys.stdin)['data']['activeTargets']]"
    titulo "Reglas cargadas en Prometheus"
    curl -s localhost:9090/api/v1/rules | python3 -c \
      "import json,sys; g=json.load(sys.stdin)['data']['groups']; print(sum(len(x['rules']) for x in g), 'reglas en', len(g), 'grupos')"
    titulo "CloudWatch Agent"
    sudo /opt/aws/amazon-cloudwatch-agent/bin/amazon-cloudwatch-agent-ctl -a status
    titulo "Logs locales que lee el agente"
    ls -l /var/log/andysmotors/
    titulo "Prueba de los filtros metricos contra los logs actuales"
    python3 "$RAIZ/scripts/probar_filtros.py" /var/log/andysmotors | head -16
    ;;

  ensayo)
    # Version corta (~31 min) para probar dashboards y alarmas. NO es la evidencia final.
    mkdir -p "$RAIZ/evidencias/ensayo"
    cd "$CASO_EFT"
    python3 scripts/simular_incidente.py --velocidad 12 --salida "$RAIZ/evidencias/ensayo"
    ;;

  simular)
    # Corrida FINAL (~62 min, velocidad x6). Antes: SNS confirmado, alarmas en OK,
    # Grafana con refresco de 5 s y grabador de GIF listo.
    mkdir -p "$EVID"
    cd "$CASO_EFT"
    python3 scripts/simular_incidente.py --salida "$EVID"
    ;;

  bitacora)
    # Muestra la bitacora para copiarla al repositorio desde la terminal.
    cat "$EVID"/bitacora_incidente_*.csv
    ;;

  *)
    sed -n '2,13p' "$0"
    echo "Comandos: desplegar | estado | evidencias | destruir | verificar | ensayo | simular | bitacora"
    ;;
esac
