#!/usr/bin/env bats

bats_require_minimum_version 1.5.0

REPO_ROOT="$(cd "${BATS_TEST_DIRNAME}/../.." && pwd)"
AUDIT="${REPO_ROOT}/engines/security-compliance-review/harness/ai-security-compliance-audit"
AUDIT_CONTAINER="/workspace/engines/security-compliance-review/harness/ai-security-compliance-audit"
MODE_FILE="${BATS_FILE_TMPDIR}/strace-mode"
RUNTIME_FILE="${BATS_FILE_TMPDIR}/strace-runtime"
CONTAINER_FILE="${BATS_FILE_TMPDIR}/strace-container"
SKIP_FILE="${BATS_FILE_TMPDIR}/strace-skip-reason"
IMAGE="${AI_AUDIT_CONTAINER_IMAGE:-ubuntu:24.04}"

host_has_prereqs() {
  local cmd
  for cmd in bash bats git python3 pytest shellcheck shfmt strace; do
    command -v "${cmd}" >/dev/null 2>&1 || return 1
  done
}

setup_file() {
  rm -f "${MODE_FILE}" "${RUNTIME_FILE}" "${CONTAINER_FILE}" "${SKIP_FILE}"

  if host_has_prereqs; then
    printf 'host\n' >"${MODE_FILE}"
    return 0
  fi

  local runtime=""
  if command -v docker >/dev/null 2>&1; then
    runtime="docker"
  elif command -v podman >/dev/null 2>&1; then
    runtime="podman"
  else
    printf 'strace is unavailable and no docker/podman runtime was found\n' >"${SKIP_FILE}"
    return 0
  fi

  local container_name="ai-common-workflows-strace-${$}-${RANDOM}"
  if ! "${runtime}" run -d --rm \
    --cap-add=SYS_PTRACE \
    -e DEBIAN_FRONTEND=noninteractive \
    -e TZ=UTC \
    -v "${REPO_ROOT}:/workspace:ro" \
    -w /workspace \
    --name "${container_name}" \
    "${IMAGE}" \
    sleep infinity >/dev/null; then
    printf '%s cannot start a container with --cap-add=SYS_PTRACE on this host\n' "${runtime}" >"${SKIP_FILE}"
    return 0
  fi

  local bootstrap_log="${BATS_FILE_TMPDIR}/strace-bootstrap.log"
  if ! "${runtime}" exec -i -w /workspace "${container_name}" bash -se >"${bootstrap_log}" 2>&1 <<'EOF'; then
set -euo pipefail

apt-get update
apt-get install -y --no-install-recommends \
  bash \
  bats \
  ca-certificates \
  curl \
  git \
  locales \
  python3 \
  python3-pytest \
  shellcheck \
  strace

curl -fsSL "https://github.com/mvdan/sh/releases/download/v3.10.0/shfmt_v3.10.0_linux_amd64" -o /usr/local/bin/shfmt
chmod +x /usr/local/bin/shfmt
git config --global --add safe.directory /workspace
EOF
    "${runtime}" rm -f "${container_name}" >/dev/null 2>&1 || true
    local detail
    detail="$(tail -n 1 "${bootstrap_log}" | tr -d '\r')"
    [[ -n "${detail}" ]] || detail="unknown bootstrap error"
    printf 'container bootstrap failed while installing validation prerequisites (%s)\n' "${detail}" >"${SKIP_FILE}"
    return 0
  fi

  printf 'container\n' >"${MODE_FILE}"
  printf '%s\n' "${runtime}" >"${RUNTIME_FILE}"
  printf '%s\n' "${container_name}" >"${CONTAINER_FILE}"
}

setup() {
  STRACE_MODE="$(cat "${MODE_FILE}" 2>/dev/null || printf 'unset')"
  STRACE_RUNTIME="$(cat "${RUNTIME_FILE}" 2>/dev/null || printf '')"
  STRACE_CONTAINER="$(cat "${CONTAINER_FILE}" 2>/dev/null || printf '')"
}

teardown_file() {
  local runtime container_name
  runtime="$(cat "${RUNTIME_FILE}" 2>/dev/null || printf '')"
  container_name="$(cat "${CONTAINER_FILE}" 2>/dev/null || printf '')"
  if [[ -n "${runtime}" && -n "${container_name}" ]]; then
    "${runtime}" rm -f "${container_name}" >/dev/null 2>&1 || true
  fi
}

skip_if_unavailable() {
  if [[ -f "${SKIP_FILE}" ]]; then
    skip "$(cat "${SKIP_FILE}")"
  fi
}

@test "strace validation: required tools are available in active environment" {
  skip_if_unavailable
  if [[ "${STRACE_MODE}" == "host" ]]; then
    # shellcheck disable=SC2016
    bash -lc 'set -euo pipefail && for cmd in bash bats git python3 pytest shellcheck shfmt strace; do command -v "$cmd" >/dev/null; done'
  else
    # shellcheck disable=SC2016
    "${STRACE_RUNTIME}" exec -w /workspace "${STRACE_CONTAINER}" bash -lc 'set -euo pipefail && for cmd in bash bats git python3 pytest shellcheck shfmt strace; do command -v "$cmd" >/dev/null; done'
  fi
}

@test "strace validation: audit dry-run succeeds under syscall trace" {
  skip_if_unavailable
  if [[ "${STRACE_MODE}" == "host" ]]; then
    bash -lc "set -euo pipefail && export LANG=C.UTF-8 LC_ALL=C.UTF-8 AI_REVIEW_TOOL=copilot && bash -n '${AUDIT}' && TRACE_FILE=\$(mktemp) && strace -f -e trace=clone,clone3,fork,vfork,execve,execveat -o \"\${TRACE_FILE}\" -- bash '${AUDIT}' --dry-run tests/fixtures >/tmp/audit-dry-run.txt && test -s \"\${TRACE_FILE}\" && grep -Eq '(clone|fork|vfork|execve)' \"\${TRACE_FILE}\""
  else
    "${STRACE_RUNTIME}" exec -w /workspace "${STRACE_CONTAINER}" bash -lc "set -euo pipefail && export LANG=C.UTF-8 LC_ALL=C.UTF-8 AI_REVIEW_TOOL=copilot && bash -n '${AUDIT_CONTAINER}' && TRACE_FILE=\$(mktemp) && strace -f -e trace=clone,clone3,fork,vfork,execve,execveat -o \"\${TRACE_FILE}\" -- bash '${AUDIT_CONTAINER}' --dry-run tests/fixtures >/tmp/audit-dry-run.txt && test -s \"\${TRACE_FILE}\" && grep -Eq '(clone|fork|vfork|execve)' \"\${TRACE_FILE}\""
  fi
}
