#!/bin/bash
# Muestra hora UTC, offsets y lag por particion de un grupo, y el total
# Uso: ./scripts/medir-lag.sh seguimiento-estado
GRUPO=${1:-seguimiento-estado}
echo "hora=$(date -u +%FT%TZ) grupo=$GRUPO"
docker exec mesatech-kafka kafka-consumer-groups --bootstrap-server kafka:29092 \
  --describe --group "$GRUPO" 2>/dev/null | awk '
  $3 ~ /^[0-9]+$/ {
    print "  " $2 " particion=" $3 " current=" $4 " log-end=" $5 " lag=" $6 " miembro=" $7
    if ($6 ~ /^[0-9]+$/) total += $6
  }
  END { print "  lag_total=" total+0 }'
