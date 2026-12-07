#!/usr/bin/env bash
set -euo pipefail

usage() {
  cat <<'EOF'
Run audit validation inside a Linux container with SYS_PTRACE enabled.

Usage:
  tests/fixtures/container/run-audit-validation-container.sh [--runtime auto|docker|podman] [--image <image>]

Defaults:
  --runtime auto
  --image ubuntu:24.04

The fixture installs required tools in-container before running validation:
  bash, bats, git, locales, python3, pytest, shellcheck, shfmt, strace
EOF
}

RUNTIME="${AI_AUDIT_CONTAINER_RUNTIME:-auto}"
IMAGE="${AI_AUDIT_CONTAINER_IMAGE:-ubuntu:24.04}"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --runtime)
      [[ $# -ge 2 ]] || { echo "--runtime requires a value" >&2; exit 2; }
      RUNTIME="$2"
      shift 2
      ;;
    --image)
      [[ $# -ge 2 ]] || { echo "--image requires a value" >&2; exit 2; }
      IMAGE="$2"
      shift 2
      ;;
    --help|-h)
      usage
      exit 0
      ;;
    *)
      echo "Unknown argument: $1" >&2
      usage >&2
      exit 2
      ;;
  esac
done

pick_runtime() {
  case "${RUNTIME}" in
    docker|podman)
      command -v "${RUNTIME}" >/dev/null 2>&1 || {
        echo "Requested runtime '${RUNTIME}' is not installed." >&2
        exit 2
      }
      printf '%s\n' "${RUNTIME}"
      ;;
    auto)
      if command -v docker >/dev/null 2>&1; then
        printf 'docker\n'
      elif command -v podman >/dev/null 2>&1; then
        printf 'podman\n'
      else
        echo "Neither docker nor podman is installed." >&2
        exit 2
      fi
      ;;
    *)
      echo "Invalid runtime '${RUNTIME}' (expected: auto, docker, podman)." >&2
      exit 2
      ;;
  esac
}

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
CONTAINER_RUNTIME="$(pick_runtime)"

echo "container runtime: ${CONTAINER_RUNTIME}"
echo "container image:   ${IMAGE}"

"${CONTAINER_RUNTIME}" run --rm \
  -i \
  --cap-add=SYS_PTRACE \
  -e DEBIAN_FRONTEND=noninteractive \
  -e TZ=UTC \
  -v "${REPO_ROOT}:/workspace:ro" \
  -w /workspace \
  "${IMAGE}" \
  bash -se <<'EOF'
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

export LANG=C.UTF-8
export LC_ALL=C.UTF-8
export AI_REVIEW_TOOL=copilot

for cmd in bash bats git python3 pytest shellcheck shfmt strace; do
  command -v "${cmd}" >/dev/null
done

echo "in-container versions:"
bash --version | head -n 1
python3 --version
pytest --version
bats --version
shellcheck --version | head -n 1
shfmt --version
strace -V | head -n 1
locale | sed -n '1,6p'

bash -n engines/security-compliance-review/harness/ai-security-compliance-audit
LC_ALL=C bats tests/bats/audit.bats
LC_ALL=C.UTF-8 bats tests/bats/audit.bats

TRACE_FILE="$(mktemp)"
strace -f -e trace=clone,clone3,fork,vfork,execve,execveat -o "${TRACE_FILE}" -- \
  bash engines/security-compliance-review/harness/ai-security-compliance-audit --dry-run tests/fixtures >/tmp/audit-dry-run.txt

test -s "${TRACE_FILE}"
if ! grep -Eq '(clone|fork|vfork|execve)' "${TRACE_FILE}"; then
  echo "SYS_PTRACE_TRACE_CHECK_FAILED" >&2
  exit 3
fi

echo "CONTAINER_VALIDATION_OK"
EOF
