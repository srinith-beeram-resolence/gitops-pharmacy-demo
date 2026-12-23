#!/usr/bin/env bash
# Usage: scripts/configure.sh <github-user> <repo-name>
set -euo pipefail
cd "$(dirname "$0")/.."
owner=$(echo "${1:?github user}" | tr '[:upper:]' '[:lower:]'); repo=${2:?repo name}
for f in deploy/kustomization.yaml argocd/app.yaml Jenkinsfile; do
  sed "s/__OWNER__/$owner/g; s/__REPO__/$repo/g" "$f" > "$f.tmp" && mv "$f.tmp" "$f"
done
echo "Configured for $owner/$repo. Commit and push."
