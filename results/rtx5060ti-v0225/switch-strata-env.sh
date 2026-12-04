#!/bin/bash
# usage: switch-strata-env.sh <profile> <envspec: A=none, R=prior+headroom, T=+tail-skip>
set -e
P=$(basename "$1" .json)
ENVX=${2:-T}
docker rm -f strata >/dev/null 2>&1 || true
E=""
case $ENVX in
  A) E="" ;;
  R) E="-e STRATA_ROUTE_PRIOR=1.5 -e STRATA_RESIDENT_HEADROOM_GIB=8" ;;
  T) E="-e STRATA_ROUTE_PRIOR=1.5 -e STRATA_RESIDENT_HEADROOM_GIB=8 -e STRATA_ROUTE_TAIL_SKIP=7" ;;
esac
EX=""
UL=""
if [ "$ENVX" != "A" ]; then UL="--ulimit memlock=-1:-1 --cap-add IPC_LOCK"; fi
docker run -d --name strata --gpus all -p 8080:8080 --shm-size 8g \
  $UL $E \
  -v /srv/strata-data:/data -v /srv/strata-config:/root/.config/strata \
  -v /srv/strata-models/models:/models -v /tmp/opt/strata/terminal/tools/strata_tokenizer.py.q4:/opt/strata/terminal/tools/strata_tokenizer.py:ro \
  --restart unless-stopped \
  ${STRATA_IMG:-ghcr.io/niko1221/strata:latest-cuda13} \
  strata serve --profile "launch-$P" --host 0.0.0.0 --port 8080 --offline
