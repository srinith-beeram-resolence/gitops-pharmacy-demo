#!/usr/bin/env bash
# Engineer is refused; emergency change is reported, undone and recorded.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p evidence; exec > >(tee evidence/1-drift.log) 2>&1
eng() { kubectl --kubeconfig .keys/engineer.kubeconfig "$@"; }
bg()  { kubectl --kubeconfig .keys/break-glass.kubeconfig "$@"; }
replicas() { eng -n pharmacy get deploy pharmacy -o jsonpath='{.spec.replicas}'; }

date -u
echo "== 1. Engineer tries to change live"
if out=$(eng -n pharmacy scale deploy/pharmacy --replicas=0 2>&1); then echo "FAIL: write allowed"; exit 1; fi
echo "$out"; grep -qi forbidden <<<"$out" || { echo "FAIL: refused for another reason"; exit 1; }

echo "== 2. Emergency account changes live by hand"
start=$(date +%s)
bg -n pharmacy scale deploy/pharmacy --replicas=3
echo "== 3. Waiting for Argo CD to undo it"
until [ "$(replicas)" = 2 ]; do
  [ $(( $(date +%s) - start )) -lt 180 ] || { echo "FAIL: not undone in 180s"; exit 1; }
  sleep 1
done
echo "PASS: undone in $(( $(date +%s) - start ))s"
sleep 5
echo "== 4. Argo CD's report"
eng -n argocd get events --field-selector involvedObject.name=pharmacy --sort-by=.lastTimestamp | tail -8
echo "== 5. Audit record (who, what, when)"
docker exec gitops-control-plane grep '"username":"break-glass"' /var/log/kubernetes/audit.log | grep '"verb":"patch"' | tail -1 |
  python3 -c 'import json,sys; e=json.loads(sys.stdin.readline()); print(e["requestReceivedTimestamp"], e["user"]["username"], e["verb"], e["requestURI"])'
