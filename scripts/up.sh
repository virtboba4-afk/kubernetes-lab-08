#!/usr/bin/env bash
# Поднять всю лабу 08 с нуля: кластер, образы, Namespace, Pod и Pod с sidecar.
# Запуск из корня репозитория: bash scripts/up.sh
# Нужны: Docker, kind, kubectl, git. Go-сервис берётся из репозитория лабы 07.
set -euo pipefail
cd "$(dirname "$0")/.."
CLUSTER=devops-lab
LAB07=${LAB07:-../docker-lab-07}

if ! docker image inspect auto-service:1.0.0 >/dev/null 2>&1; then
  [ -d "$LAB07" ] || git clone https://github.com/virtboba4-afk/docker-lab-07.git "$LAB07"
  docker image build -t auto-service:1.0.0 "$LAB07/go-service"
fi
docker image build -t sidecar-check:1.0.0 sidecar

kind get clusters | grep -qx "$CLUSTER" || kind create cluster --name "$CLUSTER"
kubectl config use-context "kind-$CLUSTER"
kubectl wait --for=condition=Ready node --all --timeout=120s

kind load docker-image auto-service:1.0.0 --name "$CLUSTER"
kind load docker-image sidecar-check:1.0.0 --name "$CLUSTER"

kubectl apply -f manifests/namespace.yaml
kubectl apply -f manifests/pod.yaml
kubectl apply -f manifests/pod-sidecar.yaml
kubectl wait --for=condition=Ready pod --all -n student-lab --timeout=120s
kubectl get pods -n student-lab -o wide
