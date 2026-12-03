#!/bin/bash
# Muestra hora UTC, offsets y lag por particion de un grupo, y el total
# Uso: ./scripts/medir-lag.sh seguimiento-estado
GRUPO=${1:-seguimiento-estado}
echo "hora=$(date -u +%FT%TZ) grupo=$GRUPO"
docker exec mesatech-kafka kafka-consumer-groups --bootstrap-server kafka:29092 \
  --describe --group "$GRUPO" 2>/dev/null | awk '
  $3 ~ /^[0-9]+$/ {
    # Sin offset confirmado (-) se cuenta desde 0 (auto-offset-reset earliest)
    actual = ($4 ~ /^[0-9]+$/) ? $4 : 0
    lag = $5 - actual
    print "  " $2 " particion=" $3 " current=" actual " log-end=" $5 " lag=" lag " miembro=" $7
    total += lag
  }
  END { print "  lag_total=" total+0 }'
