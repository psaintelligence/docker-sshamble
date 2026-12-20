#!/usr/bin/env bash

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"

if [[ -n "${TEST_IMAGE:-}" ]]; then
  IMAGE="${TEST_IMAGE}"
  BUILD=false
else
  IMAGE="${IMAGE:-sshamble:test}"
  BUILD=true
fi

for arg in "$@"; do
  case "${arg}" in
    --no-build)
      BUILD=false
      ;;
    -h|--help)
      printf 'Usage: %s [--no-build]\n' "$0"
      printf '  TEST_IMAGE=<tag>  Pre-built Docker image tag to test (implies --no-build)\n'
      printf '  IMAGE=<tag>       Docker image tag to build/test (default: sshamble:test)\n'
      exit 0
      ;;
    *)
      printf 'Unknown argument: %s\n' "${arg}" >&2
      exit 2
      ;;
  esac
done

PASSED=0
FAILED=0

pass() {
  PASSED=$((PASSED + 1))
  printf '  PASS: %s\n' "$1"
}

fail() {
  FAILED=$((FAILED + 1))
  printf '  FAIL: %s\n' "$1" >&2
  if [[ -n "${2:-}" ]]; then
    printf '        %s\n' "$2" >&2
  fi
}

assert_eq() {
  local name="$1" actual="$2" expected="$3"
  if [[ "${actual}" == "${expected}" ]]; then
    pass "${name}"
  else
    fail "${name}" "expected=$(printf '%q' "${expected}") actual=$(printf '%q' "${actual}")"
  fi
}

assert_contains() {
  local name="$1" haystack="$2" needle="$3"
  if [[ "${haystack}" == *"${needle}"* ]]; then
    pass "${name}"
  else
    fail "${name}" "expected output to contain $(printf '%q' "${needle}")"
  fi
}

if [[ "${BUILD}" == "true" ]]; then
  printf 'Building test image %s...\n' "${IMAGE}"
  commit_hash="$(git -C "${REPO_ROOT}" rev-parse --short HEAD 2>/dev/null || echo 'unknown')"
  build_date="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
  docker build \
    --build-arg COMMIT_REF=test \
    --build-arg COMMIT_HASH="${commit_hash}" \
    --build-arg BUILD_DATE="${build_date}" \
    -t "${IMAGE}" \
    "${REPO_ROOT}"
fi

printf 'Running container tests against %s...\n' "${IMAGE}"

# 1. OCI labels
assert_eq "OCI label title" \
  "$(docker inspect --format '{{index .Config.Labels "org.opencontainers.image.title"}}' "${IMAGE}")" \
  "Docker SSHamble"
assert_eq "OCI label vendor" \
  "$(docker inspect --format '{{index .Config.Labels "org.opencontainers.image.vendor"}}' "${IMAGE}")" \
  "PSA Intelligence"
assert_eq "OCI label licenses" \
  "$(docker inspect --format '{{index .Config.Labels "org.opencontainers.image.licenses"}}' "${IMAGE}")" \
  "Apache-2.0"
assert_eq "OCI label source" \
  "$(docker inspect --format '{{index .Config.Labels "org.opencontainers.image.source"}}' "${IMAGE}")" \
  "https://github.com/psaintelligence/docker-sshamble"

# 2. Non-root runtime user
uid="$(docker run --rm --entrypoint id "${IMAGE}" -u)"
assert_eq "container runs as non-root uid 10001" "${uid}" "10001"

# 3. sshamble binary help output
out="$(docker run --rm "${IMAGE}" -h 2>&1)"
assert_contains "sshamble -h prints usage" "${out,,}" "sshamble"

# 4. Pre-fetched badkeys cache readable by non-root user
badkeys_count="$(docker run --rm --entrypoint sh "${IMAGE}" -c 'find /badkeys -type f | wc -l')"
if [[ "${badkeys_count}" -gt 0 ]]; then
  pass "badkeys cache is populated (${badkeys_count} files)"
else
  fail "badkeys cache is populated" "found 0 files in /badkeys"
fi

link_check="$(docker run --rm --entrypoint sh "${IMAGE}" -c 'test -d /.cache/badkeys && test -d /home/sshamble/.cache/badkeys && echo OK')"
assert_eq "badkeys cache symlinks are accessible" "${link_check}" "OK"

# 5. Arbitrary non-root UID execution (-u 1000:1000)
arb_out="$(docker run --rm -u 1000:1000 "${IMAGE}" -h 2>&1)"
assert_contains "arbitrary UID 1000:1000 runs sshamble -h" "${arb_out,,}" "sshamble"
arb_cache="$(docker run --rm -u 1000:1000 --entrypoint sh "${IMAGE}" -c 'test -d /.cache/badkeys && echo OK')"
assert_eq "arbitrary UID 1000:1000 can read /.cache/badkeys" "${arb_cache}" "OK"

# 6. HEALTHCHECK metadata is present
hc="$(docker inspect --format '{{if .Config.Healthcheck}}{{.Config.Healthcheck.Test}}{{else}}none{{end}}' "${IMAGE}")"
if [[ "${hc}" != "none" ]]; then
  pass "HEALTHCHECK is configured"
else
  fail "HEALTHCHECK is configured" "expected Healthcheck to be set"
fi

printf '\nContainer tests: %d passed, %d failed\n' "${PASSED}" "${FAILED}"
[[ "${FAILED}" -eq 0 ]]
