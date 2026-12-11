#!/usr/bin/env bash
# Шаг 7: очистка после проверки преподавателем.
cd "$(dirname "$0")/.."
kubectl delete -f manifests/pod-sidecar.yaml --ignore-not-found
kubectl delete -f manifests/pod.yaml --ignore-not-found
kubectl delete -f manifests/namespace.yaml --ignore-not-found
kind delete cluster --name devops-lab
