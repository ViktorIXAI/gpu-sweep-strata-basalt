#!/bin/bash
# waits for engine health, then: telemetry + bench, logged
# usage: run-arm.sh <strata|basalt>
ARM=$1
cd ~/bench
while true; do
  H=$(curl -s -m 5 localhost:8080/health)
  echo "$H" | grep -qE '"loaded"[[:space:]]*:[[:space:]]*true' && break
  sleep 20
done
echo "$(date +%T) HEALTH_OK starting arm $ARM"
python3 telem101.py ~/bench/telemetry-$ARM.jsonl &
TELM=$!
sleep 5
python3 bench101en.py http://localhost:8080 > ~/bench/bench-$ARM.txt 2>&1
sleep 3
kill $TELM 2>/dev/null
# engine's own log tail (done lines)
case $ARM in
  strata*) sudo docker logs strata > ~/bench/engine-$ARM.log 2>&1 ;;
  basalt*) F=~/basalt/basalt-serve-${ARM#basalt-}.log; [ -f $F ] || F=~/basalt/basalt-serve.log; cat $F > ~/bench/engine-$ARM.log 2>/dev/null ;;
esac
echo "$(date +%T) ${ARM^^}_BENCH_DONE" >> ~/bench/marker
