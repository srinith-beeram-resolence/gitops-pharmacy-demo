#!/usr/bin/env bash
# Usage: emergency.sh pause "reason"  |  emergency.sh resume
set -euo pipefail
cd "$(dirname "$0")/.."
bg() { kubectl --kubeconfig .keys/break-glass.kubeconfig -n argocd patch application pharmacy --type merge -p "$1"; }
case "${1:-}" in
  pause)
    reason=${2:?a reason is required}
    bg "$(python3 -c 'import json,sys; print(json.dumps({"metadata":{"annotations":{"emergency-reason":sys.argv[1]}},"spec":{"syncPolicy":{"automated":None}}}))' "$reason")"
    echo "Auto-sync PAUSED. Fix, commit the fix to Git, then run: $0 resume" ;;
  resume)
    bg '{"spec":{"syncPolicy":{"automated":{"prune":true,"selfHeal":true}}}}'
    echo "Auto-sync resumed. Git wins again." ;;
  *) echo "usage: $0 pause \"reason\" | resume"; exit 1 ;;
esac
