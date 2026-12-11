# Образ sidecar: busybox, пересобранный локально.
# Нужен, потому что kind load не импортирует многоплатформенный busybox:1.36 из Docker Hub
# (ctr: content digest ... not found), а локальная сборка даёт образ одной платформы.
FROM busybox:1.36
USER 65534
