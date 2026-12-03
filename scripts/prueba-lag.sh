#!/bin/bash
# Prueba de lag: publica un lote en solicitud-estado y mide hasta que el grupo se recupera.
# Uso: ./scripts/prueba-lag.sh <corrida> <cantidad> <etiqueta>
# Ej:  ./scripts/prueba-lag.sh 1 60 concurrencia-3
# El resultado queda en lag-<etiqueta>.txt
CORRIDA=${1:?falta numero de corrida}
N=${2:-60}
ETIQUETA=${3:-prueba}
SALIDA=lag-$ETIQUETA.txt
: > "$SALIDA"

echo "== ANTES de la acumulacion ==" | tee -a "$SALIDA"
./scripts/medir-lag.sh seguimiento-estado | tee -a "$SALIDA"

# Lote: N eventos, 9 solicitudes (keys) repartidas en orden
echo "== Publicando lote de $N eventos ==" | tee -a "$SALIDA"
for i in $(seq 1 "$N"); do
  K=$(( (i - 1) % 9 + 1 ))
  printf 'aaaaaaaa-0000-4000-8000-%012d|{"eventId":"b%07d-0000-4000-8000-%012d","solicitudId":"aaaaaaaa-0000-4000-8000-%012d","fechaEvento":"%s","estadoAnterior":"EN_PROCESO","estadoNuevo":"RESUELTA"}\n' \
    "$K" "$CORRIDA" "$i" "$K" "$(date -u +%FT%TZ)"
done | docker exec -i mesatech-kafka kafka-console-producer --bootstrap-server kafka:29092 \
  --topic solicitud-estado --property parse.key=true --property key.separator='|'
T0=$(date +%s)
echo "lote publicado hora=$(date -u +%FT%TZ)" | tee -a "$SALIDA"

echo "== CON PENDIENTES ==" | tee -a "$SALIDA"
./scripts/medir-lag.sh seguimiento-estado | tee -a "$SALIDA"

# Mientras tanto, otro topico sigue funcionando: un evento en solicitud-creada
printf 'cccccccc-0000-4000-8000-%012d|{"eventId":"c%07d-0000-4000-8000-%012d","solicitudId":"cccccccc-0000-4000-8000-%012d","fechaEvento":"%s","prioridad":"Alta","categoria":"Redes"}\n' \
  "$CORRIDA" "$CORRIDA" "$CORRIDA" "$CORRIDA" "$(date -u +%FT%TZ)" | docker exec -i mesatech-kafka kafka-console-producer \
  --bootstrap-server kafka:29092 --topic solicitud-creada --property parse.key=true --property key.separator='|'
sleep 3
echo "== Otro topico (solicitud-creada) en el mismo momento ==" | tee -a "$SALIDA"
./scripts/medir-lag.sh seguimiento-creada | tee -a "$SALIDA"

# Espera a que el lag total llegue a 0
while true; do
  MEDIDA=$(./scripts/medir-lag.sh seguimiento-estado)
  TOTAL=$(echo "$MEDIDA" | grep lag_total | cut -d= -f2)
  [ "$TOTAL" = "0" ] && break
  sleep 2
done
T1=$(date +%s)
SEG=$(( T1 - T0 ))
[ "$SEG" -lt 1 ] && SEG=1

echo "== DESPUES de la recuperacion ==" | tee -a "$SALIDA"
echo "$MEDIDA" | tee -a "$SALIDA"
TASA=$(awk -v n="$N" -v s="$SEG" 'BEGIN { printf "%.1f", n / s }')
echo "volumen=$N recuperacion_s=$SEG tasa_eventos_s=$TASA" | tee -a "$SALIDA"
