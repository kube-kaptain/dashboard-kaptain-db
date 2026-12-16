#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Copyright (c) 2025-2026 Kaptain contributors (Fred Cooke)
#
# test-docker-image.bash - postDockerTests hook: check each built image starts
# as the postgres user, and that it runs the way the StatefulSet runs it.
#
# For every platform built:
#
#   - the image's own user is 999:999, not root
#
# And for the platform this machine runs natively, the database is started
# as src/kubernetes/statefulset.yaml starts it: a read-only root, every
# capability dropped, and only its data, its socket folder and /tmp writable.
# Then:
#
#   - it comes up, and the probe command the StatefulSet uses passes
#   - its process runs as user 999
#   - it answers a query, and keeps its data where the volume is mounted
#
# The other platform's image is not started. It would run under emulation and
# show the same thing slowly.
#
# Inputs (environment variables):
#   DOCKER_IMAGE_FULL_URI - The image built, without its platform suffix
#   DOCKER_PLATFORM       - The platforms built, comma separated
#   IMAGE_BUILD_COMMAND   - podman or docker (default: docker)
#
set -euo pipefail

DOCKER_IMAGE_FULL_URI="${DOCKER_IMAGE_FULL_URI:?DOCKER_IMAGE_FULL_URI is required}"
DOCKER_PLATFORM="${DOCKER_PLATFORM:?DOCKER_PLATFORM is required}"
IMAGE_BUILD_COMMAND="${IMAGE_BUILD_COMMAND:-docker}"

WANTED_USER="999:999"
CONTAINER_NAME="dashboard-kaptain-db-test-$$"
TEST_PASSWORD="only-for-this-test"

case "$(uname -m)" in
  x86_64|amd64) native_platform="linux/amd64" ;;
  aarch64|arm64) native_platform="linux/arm64" ;;
  *) native_platform="" ;;
esac

fail() {
  echo "FAILED: $1" >&2
  exit 1
}

remove_container() {
  "${IMAGE_BUILD_COMMAND}" rm -f "${CONTAINER_NAME}" > /dev/null 2>&1 || true
}
trap remove_container EXIT

IFS=',' read -ra platforms <<< "${DOCKER_PLATFORM}"
for platform in "${platforms[@]}"; do
  platform_suffix="${platform//\//-}"
  if [[ ${#platforms[@]} -gt 1 ]]; then
    test_image="${DOCKER_IMAGE_FULL_URI}-${platform_suffix}"
  else
    test_image="${DOCKER_IMAGE_FULL_URI}"
  fi
  echo "${platform}: ${test_image}"

  image_user=$("${IMAGE_BUILD_COMMAND}" inspect --format '{{.Config.User}}' "${test_image}")
  if [[ "${image_user}" != "${WANTED_USER}" ]]; then
    fail "the image's user is '${image_user}', and should be ${WANTED_USER}"
  fi
  echo "  starts as ${image_user}"

  if [[ "${platform}" != "${native_platform}" ]]; then
    echo "  not this machine's own platform: user checked, database not started"
    continue
  fi

  remove_container
  "${IMAGE_BUILD_COMMAND}" run -d --name "${CONTAINER_NAME}" \
    --read-only --cap-drop ALL --security-opt no-new-privileges \
    --tmpfs /var/lib/postgresql:rw,size=512m,mode=1777 \
    --tmpfs /var/run/postgresql:rw,size=8m,mode=1777 \
    --tmpfs /tmp:rw,size=128m,mode=1777 \
    -e POSTGRES_DB=dashboard -e POSTGRES_USER=dashboard_schema -e POSTGRES_PASSWORD="${TEST_PASSWORD}" \
    "${test_image}" > /dev/null

  ready="no"
  attempt=0
  while [[ ${attempt} -lt 60 ]]; do
    attempt=$((attempt + 1))
    if "${IMAGE_BUILD_COMMAND}" exec "${CONTAINER_NAME}" \
      pg_isready --host=127.0.0.1 --port=5432 --username=dashboard_schema --dbname=dashboard > /dev/null 2>&1; then
      ready="yes"
      break
    fi
    if [[ "$("${IMAGE_BUILD_COMMAND}" inspect --format '{{.State.Running}}' "${CONTAINER_NAME}")" != "true" ]]; then
      break
    fi
    sleep 1
  done
  if [[ "${ready}" != "yes" ]]; then
    "${IMAGE_BUILD_COMMAND}" logs "${CONTAINER_NAME}" >&2 || true
    fail "the database did not come up with a read-only root as user ${WANTED_USER}"
  fi
  echo "  came up in ${attempt}s and passes the probe"

  running_as=$("${IMAGE_BUILD_COMMAND}" exec "${CONTAINER_NAME}" id -u)
  if [[ "${running_as}" != "999" ]]; then
    fail "the database runs as user ${running_as}, and should run as 999"
  fi
  echo "  runs as user ${running_as}"

  data_directory=$("${IMAGE_BUILD_COMMAND}" exec -e PGPASSWORD="${TEST_PASSWORD}" "${CONTAINER_NAME}" \
    psql --host=127.0.0.1 --username=dashboard_schema --dbname=dashboard -Atc 'show data_directory')
  case "${data_directory}" in
    /var/lib/postgresql/*) echo "  answers a query, and keeps its data in ${data_directory}" ;;
    *) fail "the data directory is '${data_directory}', which is not under the mounted volume" ;;
  esac

  remove_container
done

echo "The image starts as the postgres user and runs as the StatefulSet runs it"
