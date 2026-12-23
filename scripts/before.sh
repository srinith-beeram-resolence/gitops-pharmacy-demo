#!/usr/bin/env bash
# Recreates the incident: hand change on Friday, normal release on Monday, orders fail.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p evidence; exec > >(tee evidence/0-incident.log) 2>&1
docker build -q -t localhost/pharmacy:local app
kind load docker-image localhost/pharmacy:local --name gitops
kubectl create namespace incident
k() { kubectl -n incident "$@"; }
release() {
  sed \
    -e 's|image: pharmacy$|image: localhost/pharmacy:local|' \
    -e 's|value: "30"|value: "5"|' \
    deploy/deployment.yaml | k apply -f -

  k rollout status deploy/pharmacy --timeout=120s
}
order() {
  k exec deploy/pharmacy -- python -c '
import urllib.request as u, urllib.error as e
try: print("order HTTP", u.urlopen(u.Request("http://localhost:8080/order", method="POST")).status)
except e.HTTPError as x: print("order HTTP", x.code)'
}
echo "== Initial release";                release; order
echo "== Friday: hand fix on live";       k set env deploy/pharmacy ORDER_TIMEOUT_SECONDS=30
k rollout status deploy/pharmacy;         order
echo "== Monday: normal release from Git"; release; order
kubectl delete namespace incident
