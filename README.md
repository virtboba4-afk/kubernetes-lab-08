# Лабораторная работа 08 — Kubernetes: локальный cluster, декларативные manifests и Pod

Окружение: Windows 11, Docker Desktop (Engine 29.8.1), kind v0.33.0, kubectl v1.36.1, Kubernetes v1.37.0 в kind (`evidence/tools.txt`).
Образ `auto-service:1.0.0` — Go-сервис из лабораторной №7 (`docker-lab-07/go-service`, вариант v3: multi-stage, Alpine, non-root).

```
kubernetes-lab-08/
├── manifests/
│   ├── namespace.yaml      # Namespace student-lab
│   ├── pod.yaml            # standalone Pod auto-service-pod
│   └── pod-sidecar.yaml    # задание 4.1, вариант А: auto-service + sidecar-check
├── sidecar/Dockerfile      # образ sidecar-check:1.0.0 (busybox)
├── scripts/up.sh, down.sh  # поднять всё с нуля / очистить
└── evidence/               # фактический вывод команд
```

## Быстрый запуск

```bash
git clone https://github.com/virtboba4-afk/kubernetes-lab-08.git
cd kubernetes-lab-08
bash scripts/up.sh       # соберёт образы, создаст кластер, загрузит образы, применит manifests
```

Скрипт сам склонирует лабу 07 рядом (`../docker-lab-07`), если образа `auto-service:1.0.0` ещё нет.

## Практический разбор

| Шаг | Результат | Evidence |
|---|---|---|
| 1. Cluster | `kind create cluster --name devops-lab` — 42 s; context `kind-devops-lab`; node `devops-lab-control-plane` `Ready`, v1.37.0, containerd 2.3.4 | `cluster.txt` |
| 2. Namespace | `--dry-run=server` → `created (server dry run)`; создан с меткой `course=virtualization` | `namespace.txt` |
| 3. Image в kind | `kind load docker-image auto-service:1.0.0`; `crictl images` в узле → `docker.io/library/auto-service 1.0.0 8.84MB` | `image-load.txt` |
| 4. Pod | `kubectl wait` → `condition met`; `1/1 Running`, IP 10.244.0.5 | `pod-create.txt` |
| 5. Проверка | `id` → `uid=100(appuser) gid=101(appgroup)` — non-root из образа лабы 07; через port-forward `/health` → `"version":"1.0.0-kubernetes"`, `/ready` и `/metrics` отвечают; в логах — три запроса `200` | `pod-describe.txt`, `port-forward.txt` |
| 6. Lifecycle | после `kubectl delete pod` → `No resources found`, Pod сам не вернулся; заново создан только из YAML | `lifecycle.txt` |
| Доп. | Pod с образом, которого нет в узле, при `imagePullPolicy: Never` → `ErrImageNeverPull`, событие `Container image "auto-service:9.9.9" is not present with pull policy of Never` | `err-image-never-pull.txt` |
| 7. Очистка | `bash scripts/down.sh` — **только после проверки преподавателем** | — |

Версия `1.0.0-kubernetes` берётся из переменной `APP_VERSION` в `pod.yaml`. Для этого в Go-сервис лабы 07 внесена одна правка: константа `version` заменена на `getEnv("APP_VERSION", "1.0.0")`.

## Задание 4.1, вариант А: Pod с sidecar

`manifests/pod-sidecar.yaml` — Pod `auto-service-sidecar` из двух контейнеров:

- `auto-service` — сервис, как в `pod.yaml`;
- `sidecar-check` — busybox-цикл: каждые 10 секунд `wget http://localhost:8080/health`, результат с отметкой времени — в stdout (`OK` + тело ответа или `FAIL` + ошибка). Работает от `nobody` (uid 65534), без повышения привилегий.

Контейнеры одного Pod делят network namespace, поэтому для sidecar `localhost:8080` — это порт `auto-service`. Никакой Service не нужен.

```
$ kubectl get pod auto-service-sidecar -n student-lab
auto-service-sidecar   2/2     Running   0

$ kubectl logs auto-service-sidecar -n student-lab -c sidecar-check
2026-12-11T01:02:31Z OK   {"status":"healthy","version":"1.0.0-kubernetes","uptime_seconds":0}
2026-12-11T01:02:41Z OK   {"status":"healthy","version":"1.0.0-kubernetes","uptime_seconds":10}
2026-12-11T01:02:51Z OK   {"status":"healthy","version":"1.0.0-kubernetes","uptime_seconds":20}
2026-12-11T01:03:01Z OK   {"status":"healthy","version":"1.0.0-kubernetes","uptime_seconds":30}

$ kubectl logs auto-service-sidecar -n student-lab -c auto-service
[GIN] 01:02:31 | 200 | 127.0.0.1 | GET "/health"
[GIN] 01:02:41 | 200 | 127.0.0.1 | GET "/health"
...
```

Запросы в логе сервиса приходят с `127.0.0.1` строго раз в 10 секунд — это и есть sidecar.

**Проблема по ходу:** `kind load docker-image busybox:1.36` упал с `ctr: content digest ...: not found` — образ из Docker Hub многоплатформенный, а у узла kind импорт такого образа из containerd-хранилища Docker Desktop не прошёл. Решение — пересобрать его локально (`sidecar/Dockerfile`, `FROM busybox:1.36`): локальная сборка даёт образ одной платформы, он загрузился без ошибок (`evidence/sidecar.txt`).

## Безопасность

- kubeconfig хранится в `~/.kube/config` и в репозиторий не попадает (`.gitignore`).
- Перед изменяющими командами проверяется контекст: `kubectl config current-context` → `kind-devops-lab`.
