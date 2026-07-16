#!/bin/sh
# Generates a steady traffic mix against the demo NGINX.
#
# Each cycle is 40 requests: ~10% 5xx and ~5% 4xx. The [Nginx OTel] High 5xx
# error rate template needs more than 50 requests per host in its 15 minute
# window before it evaluates, which a few cycles clear easily.
#
# Tune the mix with env vars in docker-compose.yml.

BASE="${TARGET:-http://nginx:80}"
OK_COUNT="${OK_COUNT:-34}"
NOT_FOUND_COUNT="${NOT_FOUND_COUNT:-2}"
ERROR_COUNT="${ERROR_COUNT:-4}"
UPSTREAM_FAIL_COUNT="${UPSTREAM_FAIL_COUNT:-4}"
CYCLE_SLEEP="${CYCLE_SLEEP:-30}"

# busybox wget exits non-zero on 4xx/5xx, but the request still reaches NGINX
# and lands in the access log, which is all this needs.
hit() {
    i=0
    while [ "$i" -lt "$2" ]; do
        wget -q -O /dev/null -T 5 "${BASE}$1" 2>/dev/null || true
        i=$((i + 1))
        sleep 0.2
    done
}

echo "traffic: targeting ${BASE}"
echo "traffic: per cycle -> ${OK_COUNT} x 200, ${NOT_FOUND_COUNT} x 404, ${ERROR_COUNT} x 500, ${UPSTREAM_FAIL_COUNT} x upstream error"

while true; do
    hit "/" "$OK_COUNT"
    hit "/missing" "$NOT_FOUND_COUNT"
    hit "/boom" "$ERROR_COUNT"
    hit "/upstream-down" "$UPSTREAM_FAIL_COUNT"
    echo "traffic: cycle done, sleeping ${CYCLE_SLEEP}s"
    sleep "$CYCLE_SLEEP"
done
