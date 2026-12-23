#!/usr/bin/env bash
# Build, test, push, THEN record the new version in Git. Never talks to Kubernetes.
set -euo pipefail
cd "$(dirname "$0")/.."
image=$(awk '/newName:/{print $2}' deploy/kustomization.yaml)
fault=${INJECT_FAULT:-false}
tag="$(git rev-parse --short HEAD)-${BUILD_NUMBER:-$(date +%s)}"
[ "$fault" = true ] && tag="$tag-faulty"

docker build --load -t "$image:$tag" --build-arg VERSION="$tag" --build-arg INJECT_FAULT="$fault" app
docker run --rm -e INJECT_FAULT=false "$image:$tag" python -m unittest -v
cid=$(docker run -d "$image:$tag"); trap 'docker rm -f "$cid" >/dev/null' EXIT
sleep 2
docker exec "$cid" python -c 'import urllib.request as u; u.urlopen("http://localhost:8080/health")'
docker push "$image:$tag"

git pull -q --rebase origin main
sed "s/newTag: .*/newTag: $tag/" deploy/kustomization.yaml > k.tmp && mv k.tmp deploy/kustomization.yaml
git commit -qm "release: pharmacy $tag" deploy/kustomization.yaml
git push -q origin HEAD:main
echo "Released $tag"
