#!/bin/bash
# P1001 Strata Qwen4 sweep driver v2 (detached). One serve instance per arm x ctx cell.
set -u
SW=[account-home]/sweep28
mkdir -p $SW/profiles $SW/logs
echo $$ > $SW/driver.pid
rm -f $SW/done.marker
echo "SWEEP START $(date)" > $SW/progress.log

IMAGE=strata-local:0.2.28-q4
HOSTLOG=/srv/strata-data/state/strata/launch

docker stop q4s >/dev/null 2>&1

run_cell() {
  arm=$1; prof=$2; ctx=$3; offline=${4:-"--offline"}
  echo "CELL $arm/$ctx start $(date)" >> $SW/progress.log
  docker rm -f q4sben >/dev/null 2>&1
  docker run -d --name q4sben --gpus all -p 8086:8080 \
    -v /srv/strata-models/models:/models -v /srv/strata-data:/data \
    -v $SW/profiles:/prof --entrypoint sleep $IMAGE infinity >/dev/null
  docker exec -u ubuntu -d q4sben bash -c "strata serve --profile /prof/$prof --host <LAN-IPv4> --port 8080 $offline >> /data/state/strata/launch/cell-$arm-$ctx.log 2>&1"
  local ok=0 i h
  for i in $(seq 1 90); do
    sleep 10
    h=$(curl -s -m 3 http://localhost:8086/health 2>/dev/null || true)
    if [ -n "$h" ]; then ok=1; break; fi
    if ! docker exec q4sben pgrep -f "[s]trata serve" >/dev/null 2>&1; then
      echo "CELL-FAIL $arm/$ctx serve died:" >> $SW/progress.log
      tail -6 $HOSTLOG/cell-$arm-$ctx.log >> $SW/progress.log 2>/dev/null
      docker rm -f q4sben >/dev/null 2>&1
      return 1
    fi
  done
  if [ $ok != 1 ]; then
    echo "CELL-TIMEOUT $arm/$ctx after 15min:" >> $SW/progress.log
    tail -6 $HOSTLOG/cell-$arm-$ctx.log >> $SW/progress.log 2>/dev/null
    docker exec q4sben pkill -f "[s]trata serve" >/dev/null 2>&1
    docker rm -f q4sben >/dev/null 2>&1
    return 1
  fi
  echo "CELL $arm/$ctx healthy $(date)" >> $SW/progress.log
  python3 $SW/bench2.py http://localhost:8086 "$arm-$ctx" "$ctx" >> $SW/results-$arm.txt 2>&1
  echo "CELL-BENCH-EXIT $arm/$ctx rc=$? $(date)" >> $SW/progress.log
  docker rm -f q4sben >/dev/null 2>&1
}

CELLS="
base base-32k.json 32k
base base-64k.json 64k
base base-128k.json 128k
base base-256k.json 256k
spec2 spec2-32k.json 32k
spec2 spec2-64k.json 64k
spec2 spec2-256k.json 256k
mtp mtp-64k.json 64k
mtp mtp-256k.json 256k
kvint8 kvint8-64k.json 64k
kvint8 kvint8-256k.json 256k
prefill4096 prefill4096-64k.json 64k
prefill4096 prefill4096-256k.json 256k
noexpertcache noexpertcache-64k.json 64k
nopcs nopcs-64k.json 64k
conv0 conv0-64k.json 64k
sm60perf0 sm60perf0-64k.json 64k
mcp mcp-64k.json 64k
"

echo "$CELLS" | while read -r line; do
  [ -z "$line" ] && continue
  set -- $line
  if [ "$1" = "mcp" ]; then
    run_cell "$1" "$2" "$3" ""
  else
    run_cell "$1" "$2" "$3"
  fi
done

docker rm -f q4sben q4s >/dev/null 2>&1
docker run -d --name q4s --gpus all -p 8085:8080 \
  -v /srv/strata-models/models:/models -v /srv/strata-data:/data \
  -v /srv/strata-config:/root/.config/strata --entrypoint sleep $IMAGE infinity >/dev/null
docker exec -u ubuntu -d q4s bash -c "while :; do strata serve --profile /data/state/strata/launch/launch-q4lite-iq4-128k.json --host <LAN-IPv4> --port 8080 --offline > /tmp/q4lite.log 2>&1; sleep 5; done"
echo "SWEEP ALL_DONE $(date)" >> $SW/progress.log
touch $SW/done.marker
