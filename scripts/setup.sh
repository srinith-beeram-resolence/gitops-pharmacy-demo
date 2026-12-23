#!/usr/bin/env bash
# Creates the cluster, Argo CD, and the two human identities.
set -euo pipefail
cd "$(dirname "$0")/.."
ARGO=v3.5.10
kind create cluster --config cluster/kind.yaml
kubectl create namespace argocd
kubectl apply -n argocd --server-side --force-conflicts \
  -f "https://raw.githubusercontent.com/argoproj/argo-cd/$ARGO/manifests/install.yaml"
kubectl -n argocd patch configmap argocd-cm --type merge \
  -p '{"data":{"timeout.reconciliation":"30s","timeout.reconciliation.jitter":"0s"}}'
kubectl -n argocd rollout restart statefulset/argocd-application-controller deployment/argocd-repo-server
kubectl -n argocd rollout status statefulset/argocd-application-controller --timeout=300s
kubectl -n argocd rollout status deployment/argocd-repo-server --timeout=300s
kubectl apply -f cluster/rbac.yaml

mkdir -p .keys && chmod 700 .keys
server=$(kubectl config view --minify -o jsonpath='{.clusters[0].cluster.server}')
kubectl config view --minify --raw -o jsonpath='{.clusters[0].cluster.certificate-authority-data}' | base64 -d > .keys/ca.crt
make_user() {   # name group
  openssl req -new -newkey rsa:2048 -nodes -keyout ".keys/$1.key" -out ".keys/$1.csr" -subj "/CN=$1/O=$2" 2>/dev/null
  cat <<YAML | kubectl apply -f -
apiVersion: certificates.k8s.io/v1
kind: CertificateSigningRequest
metadata: {name: $1}
spec:
  request: $(base64 < ".keys/$1.csr" | tr -d '\n')
  signerName: kubernetes.io/kube-apiserver-client
  expirationSeconds: 86400
  usages: [client auth]
YAML
  kubectl certificate approve "$1"
  until [ -n "$(kubectl get csr "$1" -o jsonpath='{.status.certificate}')" ]; do sleep 1; done
  kubectl get csr "$1" -o jsonpath='{.status.certificate}' | base64 -d > ".keys/$1.crt"
  local kc=".keys/$1.kubeconfig"
  kubectl --kubeconfig "$kc" config set-cluster gitops --server="$server" --certificate-authority=.keys/ca.crt --embed-certs
  kubectl --kubeconfig "$kc" config set-credentials "$1" --client-certificate=".keys/$1.crt" --client-key=".keys/$1.key" --embed-certs
  kubectl --kubeconfig "$kc" config set-context "$1" --cluster=gitops --user="$1"
  kubectl --kubeconfig "$kc" config use-context "$1"
}
make_user engineer engineers
make_user break-glass emergency
echo "Ready. Next: scripts/before.sh"
