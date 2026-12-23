#!/usr/bin/env bash
# Rolls back through Git only, and times it. Usage: rollback.sh [release-commit]
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p evidence; exec > >(tee evidence/2-rollback.log) 2>&1
URL=${URL:-http://localhost:30080}
start=$(date +%s); date -u
git pull -q --rebase origin main
bad=${1:-$(git log -1 --format=%H --grep='^release: ')}
[ -n "$bad" ] || { echo "no release commit found"; exit 1; }
want=$(git show "$bad~1:deploy/kustomization.yaml" | awk '/newTag:/{print $2}')
[ "$want" != bootstrap ] || { echo "no earlier release to return to"; exit 1; }
echo "Reverting $(git log -1 --format='%h %s' "$bad") -> $want"
git revert --no-edit "$bad" >/dev/null
git push -q origin HEAD:main
until curl -fsS -m 3 "$URL/version" 2>/dev/null | grep -q "\"$want\"" &&
      [ "$(curl -s -m 3 -o /dev/null -w '%{http_code}' -X POST "$URL/order")" = 201 ]; do
  [ $(( $(date +%s) - start )) -lt 300 ] || { echo "FAIL: over 5 minutes"; exit 1; }
  sleep 3
done
echo "PASS: $want serving orders after $(( $(date +%s) - start ))s (target < 300s)"
git log --oneline -3
