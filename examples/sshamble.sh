#!/usr/bin/env sh

set -eu

DOCKER_IMAGE="${DOCKER_IMAGE:-ghcr.io/psaintelligence/sshamble:latest}"

if [ "${AUTO_PULL:-0}" = "1" ] || ! docker image inspect "${DOCKER_IMAGE}" >/dev/null 2>&1; then
  docker pull "${DOCKER_IMAGE}"
fi

if [ -t 1 ]; then
  exec docker run --rm -it \
    -v "${PWD}:${PWD}" -w "${PWD}" \
    -u "$(id -u):$(id -g)" \
    "${DOCKER_IMAGE}" "$@"
else
  exec docker run --rm \
    -v "${PWD}:${PWD}" -w "${PWD}" \
    -u "$(id -u):$(id -g)" \
    "${DOCKER_IMAGE}" "$@"
fi
