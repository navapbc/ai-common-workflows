#!/usr/bin/env bats
# Tests for engines/security-compliance-review/harness/ai-security-compliance-audit
#
# The audit's risk is not the AI call — it is scope selection. A scope that
# silently drops files produces a clean-looking audit of code nobody examined,
# so most of these assert on what lands in scope and what is skipped, with the
# AI stubbed out entirely.

bats_require_minimum_version 1.5.0

load 'helpers'

AUDIT="${REPO_ROOT}/engines/security-compliance-review/harness/ai-security-compliance-audit"

setup_file() (
  local template="${BATS_FILE_TMPDIR}/repo-template"
  mkdir -p "${template}/src" "${template}/terraform" "${template}/vendor" || return
  cd "${template}" || return
  git init -q . || return
  git config user.email t@example.com || return
  git config user.name t || return
  echo 'api_key = "AKIAIOSFODNN7EXAMPLE"' >src/app.py || return
  echo 'resource "aws_db_instance" "x" {}' >terraform/rds.tf || return
  echo 'helper' >src/util.py || return
  echo 'third party' >vendor/lib.py || return
  git add -A || return
  git commit -qm init || return
)

setup() {
  common_setup || return
  unset CI # the audit warns under CI; most tests want the quiet path
  AUDIT_REPO="${BATS_TEST_TMPDIR}/audit-repo"
  mkdir "${AUDIT_REPO}" || return
  cp -R "${BATS_FILE_TMPDIR}/repo-template/." "${AUDIT_REPO}" || return
  cd "${AUDIT_REPO}" || return
  # Every real run now needs somewhere to write its bundle.
  OUT_PARENT="${BATS_TEST_TMPDIR}/audits"
  mkdir -p "${OUT_PARENT}" || return
  # bats is not a TTY, and the audit refuses to spend without confirmation
  # there. Set once here rather than on every invocation; the refusal itself is
  # tested explicitly below.
  export AI_AUDIT_ASSUME_YES=1
  export STUB_RESPONSE_FILE="${BATS_TEST_TMPDIR}/resp.txt"
  cat >"${STUB_RESPONSE_FILE}" <<'EOF'
## Codebase Audit Report

<!-- AI_REVIEW_JSON_BEGIN -->
{"review_action":"COMMENT","summary":"s","comments":[{"path":"src/app.py","line":1,"side":"RIGHT","perspective":"security","severity":"CRITICAL","title":"Hardcoded key","description":"d","suggestion_kind":"reference","suggestion_language":"python","suggestion_body":"x"}]}
<!-- AI_REVIEW_JSON_END -->

<<<AI_REVIEW_RESULT:AUDIT_FINDINGS>>>
EOF
}

write_audit_response() {
  local target="$1" marker="$2" action="$3" comments="$4"
  cat >"${target}" <<EOF
<!-- AI_REVIEW_JSON_BEGIN -->
{"review_action":"${action}","summary":"test response","comments":${comments}}
<!-- AI_REVIEW_JSON_END -->
<<<AI_REVIEW_RESULT:${marker}>>>
EOF
}

# ── scope selection ─────────────────────────────────────────────────────────

@test "audit: no paths audits every tracked file" {
  run bash "${AUDIT}" --list-files
  [ "$status" -eq 0 ]
  [[ "$output" == *"src/app.py"* ]]
  [[ "$output" == *"terraform/rds.tf"* ]]
  [[ "$output" == *"vendor/lib.py"* ]]
}

@test "audit: a directory path narrows the scope" {
  run bash "${AUDIT}" --list-files terraform/
  [ "$status" -eq 0 ]
  [[ "$output" == *"terraform/rds.tf"* ]]
  [[ "$output" != *"src/app.py"* ]]
}

@test "audit: multiple paths are unioned" {
  run bash "${AUDIT}" --list-files terraform/ src/
  [ "$status" -eq 0 ]
  [[ "$output" == *"terraform/rds.tf"* ]]
  [[ "$output" == *"src/app.py"* ]]
  [[ "$output" != *"vendor/lib.py"* ]]
}

@test "audit: a single file path works" {
  run bash "${AUDIT}" --list-files src/app.py
  [ "$status" -eq 0 ]
  [[ "$output" == *"src/app.py"* ]]
  [[ "$output" != *"src/util.py"* ]]
}

@test "audit: --exclude drops matching paths" {
  run bash "${AUDIT}" --list-files --exclude 'vendor/*'
  [ "$status" -eq 0 ]
  [[ "$output" != *"vendor/lib.py"* ]]
  [[ "$output" == *"src/app.py"* ]]
}

@test "audit: --include keeps only matching paths" {
  run bash "${AUDIT}" --list-files --include '*.tf'
  [ "$status" -eq 0 ]
  [[ "$output" == *"terraform/rds.tf"* ]]
  [[ "$output" != *"src/app.py"* ]]
}

@test "audit: untracked files are not audited" {
  echo 'secret = "x"' >src/untracked.py
  run bash "${AUDIT}" --list-files
  [ "$status" -eq 0 ]
  [[ "$output" != *"untracked.py"* ]]
}

@test "audit: gitignored files are not audited" {
  echo 'ignored/' >.gitignore
  mkdir -p ignored
  echo 'x' >ignored/thing.py
  git add .gitignore && git commit -qm ignore
  run bash "${AUDIT}" --list-files
  [ "$status" -eq 0 ]
  [[ "$output" != *"ignored/thing.py"* ]]
}

@test "audit: tracked symlinks are skipped from scope" {
  echo "outside" >"${BATS_TEST_TMPDIR}/outside.txt"
  ln -s "${BATS_TEST_TMPDIR}/outside.txt" src/outside-link.py
  git add src/outside-link.py && git commit -qm symlink
  run bash "${AUDIT}" --list-files
  [ "$status" -eq 0 ]
  [[ "$output" != *"src/outside-link.py"$'\n'* ]] || false
  [[ "$output" == *"SKIP"*"src/outside-link.py"*"symlink"* ]]
}

@test "audit: a tracked file beneath a replaced symlinked directory is skipped" {
  mkdir -p src/module
  echo 'secret outside the repo' >src/module/file.py
  git add src/module/file.py && git commit -qm module
  mv src/module "${BATS_TEST_TMPDIR}/outside-module"
  ln -s "${BATS_TEST_TMPDIR}/outside-module" src/module

  run bash "${AUDIT}" --list-files
  [ "$status" -eq 0 ]
  [[ "$output" != *"src/module/file.py"$'\n'* ]] || false
  [[ "$output" == *"SKIP"*"src/module/file.py"*"symlink"* ]]
}

@test "audit: tracked paths with reserved delimiters are skipped" {
  echo "x" >"src/pipe|name.py"
  git add "src/pipe|name.py" && git commit -qm pipe
  run bash "${AUDIT}" --list-files
  [ "$status" -eq 0 ]
  [[ "$output" != *"src/pipe|name.py"$'\n'* ]] || false
  [[ "$output" == *"SKIP"*"src/pipe|name.py"*"unsupported path characters"* ]]
}

@test "audit: skipped delimiter-bearing filenames round-trip in coverage" {
  local tab_path=$'src/tab\tname.py' newline_path=$'src/new\nline.py'
  echo x >"${tab_path}"
  echo x >"${newline_path}"
  echo x >"src/pipe|name.py"
  git add -A && git commit -qm delimiters

  bash "${AUDIT}" --output-parent-dir "${OUT_PARENT}" >/dev/null 2>&1
  local dir; dir="$(_bundle)"
  python3 - "${dir}/coverage.json" "${tab_path}" "${newline_path}" <<'PY'
import json, sys
data = json.load(open(sys.argv[1], encoding="utf-8"))
skipped = {row["path"]: row["reason"] for row in data["skipped_files"]}
assert set(sys.argv[2:]) | {"src/pipe|name.py"} <= set(skipped)
assert all("unsupported path characters" in skipped[p] for p in set(sys.argv[2:]) | {"src/pipe|name.py"})
PY
  grep -Fq 'src/new\nline.py' "${dir}/_INDEX.md"
  grep -Fq 'src/tab\tname.py' "${dir}/_INDEX.md"
  grep -Fq 'src/pipe\|name.py' "${dir}/_INDEX.md"
}

@test "audit: a binary file is skipped, and says so" {
  printf 'head\x00\x01tail' >src/blob.bin
  git add -A && git commit -qm blob
  run bash "${AUDIT}" --list-files
  [ "$status" -eq 0 ]
  [[ "$output" != *"src/blob.bin"$'\n'* ]] || false
  [[ "$output" == *"SKIP"*"src/blob.bin"*"binary"* ]]
}

@test "audit: a text file is NOT mistaken for binary" {
  run bash "${AUDIT}" --list-files
  [ "$status" -eq 0 ]
  [[ "$output" != *"src/app.py	binary"* ]]
  [[ "$output" == *"src/app.py"* ]]
}

@test "audit: --max-file-bytes skips oversized files, and says so" {
  head -c 2000 /dev/zero | tr '\0' 'a' >src/big.py
  git add -A && git commit -qm big
  run bash "${AUDIT}" --list-files --max-file-bytes 500
  [ "$status" -eq 0 ]
  [[ "$output" == *"SKIP"*"src/big.py"*"larger than 500"* ]]
}

@test "audit: an empty scope is a config error, not a clean audit" {
  run bash "${AUDIT}" nonexistent/
  [ "$status" -eq 2 ]
  [[ "$output" == *"No files in scope"* ]]
}

@test "audit: outside a git repo is a config error" {
  cd "${BATS_TEST_TMPDIR}"
  mkdir -p notarepo && cd notarepo
  GIT_CEILING_DIRECTORIES="${BATS_TEST_TMPDIR}" run bash "${AUDIT}" --list-files
  [ "$status" -eq 2 ]
  [[ "$output" == *"Not a git repository"* ]]
}

# ── profile ─────────────────────────────────────────────────────────────────

@test "audit: --profile selects a bundled profile after base" {
  run bash "${AUDIT}" --profile base,cms-ars-5.1 --dry-run
  [ "$status" -eq 0 ]
  [[ "$output" == *"Profile:"*"cms-ars-5.1"* ]]
}

@test "audit: default profile is base" {
  run bash "${AUDIT}" --dry-run
  [ "$status" -eq 0 ]
  [[ "$output" == *"Profile:"*"base"* ]]
}

@test "audit: --help uses valid profile examples and literal base/none text" {
  run bash "${AUDIT}" --help
  [ "$status" -eq 0 ]
  [[ "$output" == *"--profile base,cms-ars-5.1"* ]]
  [[ "$output" == *'default `base`'* ]]
  [[ "$output" == *'entry must be `base` (the shared floor) or `none`'* ]]
  [[ "$output" == *"if none exists, starts a new one"* ]]
  [[ "$output" != *"For picking a long audit back up after an"* ]]
  [[ "$output" != *"command not found"* ]]
  [[ "$output" != *"--profile cms-ars-5.1"* ]]
}

@test "audit: a bare profile name without base is refused" {
  run bash "${AUDIT}" --profile cms-ars-5.1 --dry-run
  [ "$status" -eq 2 ]
  [[ "$output" == *"must start with 'base' or 'none'"* ]]
}

@test "audit: --profile with no value does not swallow the next flag" {
  run bash "${AUDIT}" --profile --dry-run
  [ "$status" -eq 2 ]
  [[ "$output" == *"--profile requires a value"* ]]
}

@test "audit: --json-out with no value does not swallow the next flag" {
  run bash "${AUDIT}" --json-out --dry-run
  [ "$status" -eq 2 ]
  [[ "$output" == *"--json-out requires a path"* ]]
}

@test "audit: an unknown profile is a config error listing the bundled ones" {
  run bash "${AUDIT}" --profile base,nope --dry-run
  [ "$status" -eq 2 ]
  [[ "$output" == *"not a known profile"* ]]
  [[ "$output" == *"cms-ars-5.1"* ]]
}

@test "audit: --profile accepts a custom directory path after base" {
  mkdir -p "${BATS_TEST_TMPDIR}/myprofile"
  run bash "${AUDIT}" --profile "base,${BATS_TEST_TMPDIR}/myprofile" --dry-run
  [ "$status" -eq 0 ]
}

@test "audit: none without a profile supplying codebase-audit.md is refused" {
  mkdir -p "${BATS_TEST_TMPDIR}/empty"
  run bash "${AUDIT}" --profile "none,${BATS_TEST_TMPDIR}/empty" --dry-run
  [ "$status" -eq 2 ]
  [[ "$output" == *"No rubric source supplies codebase-audit.md"* ]]
}

# ── no AI call on the planning paths ────────────────────────────────────────

@test "audit: --list-files makes no AI call" {
  run bash "${AUDIT}" --list-files
  [ "$status" -eq 0 ]
  [ ! -s "${STUB_CALLS}" ]
}

@test "audit: --dry-run makes no AI call and reports the expected call count" {
  run bash "${AUDIT}" --dry-run
  [ "$status" -eq 0 ]
  [[ "$output" == *"Expected calls:"* ]]
  [ ! -s "${STUB_CALLS}" ]
}

@test "audit: --list-batches makes no AI call" {
  run bash "${AUDIT}" --list-batches
  [ "$status" -eq 0 ]
  [[ "$output" == *"Batch plan"* ]]
  [ ! -s "${STUB_CALLS}" ]
}

# ── the flags the audit deliberately refuses ────────────────────────────────

@test "audit: --gate is refused with a pointer to the review" {
  run bash "${AUDIT}" --gate
  [ "$status" -eq 2 ]
  [[ "$output" == *"ai-security-compliance-review"* ]]
}

@test "audit: --post-comments is refused" {
  run bash "${AUDIT}" --post-comments
  [ "$status" -eq 2 ]
}

@test "audit: --against is refused (the audit reads the working tree)" {
  run bash "${AUDIT}" --against main
  [ "$status" -eq 2 ]
}

@test "audit: an unknown flag is a config error" {
  run bash "${AUDIT}" --nope
  [ "$status" -eq 2 ]
  [[ "$output" == *"Unknown flag"* ]]
}

# ── resume ──────────────────────────────────────────────────────────────────
# Picking a long audit back up. The failure that matters is a resumed run
# DELETING the segment it was meant to preserve or skipping changed files, so
# most of these assert that prior results survive and changed files are re-run.

_seg() { # $1 = path, $2 = severity, $3 = title
  cat >"${STUB_RESPONSE_FILE}" <<EOF
<!-- AI_REVIEW_JSON_BEGIN -->
{"review_action":"COMMENT","summary":"s","comments":[{"path":"$1","line":1,"side":"RIGHT","perspective":"security","severity":"$2","title":"$3","description":"d","suggestion_kind":"reference","suggestion_language":"python","suggestion_body":"x"}]}
<!-- AI_REVIEW_JSON_END -->
<<<AI_REVIEW_RESULT:AUDIT_FINDINGS>>>
EOF
}

_bundle() { find "${OUT_PARENT}" -maxdepth 1 -mindepth 1 -type d | head -1; }

@test "audit: --resume reuses the existing bundle instead of creating one" {
  _seg "src/app.py" CRITICAL "first"
  bash "${AUDIT}" --output-parent-dir "${OUT_PARENT}" src/ >/dev/null 2>&1
  _seg "terraform/rds.tf" HIGH "second"
  run bash "${AUDIT}" --output-parent-dir "${OUT_PARENT}" --resume
  [ "$status" -eq 0 ]
  [[ "$output" == *"Resuming"* ]]
  [ "$(find "${OUT_PARENT}" -maxdepth 1 -mindepth 1 -type d | wc -l | tr -d ' ')" -eq 1 ]
}

@test "audit: --resume skips unchanged files from the prior segment" {
  _seg "src/app.py" CRITICAL "first"
  bash "${AUDIT}" --output-parent-dir "${OUT_PARENT}" src/ >/dev/null 2>&1
  _seg "terraform/rds.tf" HIGH "second"
  run bash "${AUDIT}" --output-parent-dir "${OUT_PARENT}" --resume
  [[ "$output" == *"unchanged since the previous segment"* ]]
}

@test "audit: --resume re-audits a file that changed since the prior segment" {
  _seg "src/app.py" CRITICAL "first"
  bash "${AUDIT}" --output-parent-dir "${OUT_PARENT}" src/app.py >/dev/null 2>&1
  printf 'print("changed")\n' >>src/app.py
  git add src/app.py && git commit -qm "change app"
  _seg "src/app.py" HIGH "second"
  run bash "${AUDIT}" --output-parent-dir "${OUT_PARENT}" --resume src/app.py
  [ "$status" -eq 0 ]
  [[ "$output" == *"0 file(s) unchanged since the previous segment; 1 remaining."* ]]
}

@test "audit: --resume drops stale findings for files re-audited as clean" {
  _seg "src/app.py" CRITICAL "first"
  bash "${AUDIT}" --output-parent-dir "${OUT_PARENT}" src/app.py >/dev/null 2>&1
  printf 'print("changed again")\n' >>src/app.py
  git add src/app.py && git commit -qm "change app to clear finding"
  cat >"${STUB_RESPONSE_FILE}" <<'EOF'
<!-- AI_REVIEW_JSON_BEGIN -->
{"review_action":"APPROVE","summary":"clean","comments":[]}
<!-- AI_REVIEW_JSON_END -->
<<<AI_REVIEW_RESULT:AUDIT_CLEAN>>>
EOF
  bash "${AUDIT}" --output-parent-dir "${OUT_PARENT}" --resume src/app.py >/dev/null 2>&1
  local dir; dir="$(_bundle)"
  ! grep -q "first" "${dir}/findings.json"
  echo "$(<"${dir}/findings.json")" | python3 -c 'import json,sys; d=json.loads(sys.stdin.read()); s=d.get("summary",""); assert d.get("review_action")=="APPROVE"; assert "No findings" in s and "Cleared 1 prior finding" in s'
  grep -q 'Cleared 1 prior finding' "${dir}/report.md"
}

@test "audit: --resume drops findings for deleted tracked files while auditing new work" {
  _seg "src/app.py" CRITICAL "deleted finding"
  bash "${AUDIT}" --output-parent-dir "${OUT_PARENT}" src/app.py >/dev/null 2>&1
  git rm -q src/app.py && git commit -qm "delete app"
  echo 'print("new")' >src/new.py
  git add src/new.py && git commit -qm "add new"
  write_audit_response "${STUB_RESPONSE_FILE}" AUDIT_CLEAN APPROVE '[]'

  bash "${AUDIT}" --output-parent-dir "${OUT_PARENT}" --resume src/ >/dev/null 2>&1
  local dir; dir="$(_bundle)"
  ! grep -q 'deleted finding' "${dir}/findings.json"
  grep -q '"review_action": "APPROVE"' "${dir}/findings.json"
  ! grep -q '"path": "src/app.py"' "${dir}/coverage.json"
}

@test "audit: --resume reconciles deleted findings without calling a model" {
  _seg "src/app.py" CRITICAL "deleted finding"
  bash "${AUDIT}" --output-parent-dir "${OUT_PARENT}" >/dev/null 2>&1
  git rm -q src/app.py && git commit -qm "delete app"
  local dir; dir="$(_bundle)"
  local calls_before; calls_before="$(wc -l <"${STUB_CALLS}" | tr -d ' ')"

  run bash "${AUDIT}" --output-parent-dir "${OUT_PARENT}" --resume
  [ "$status" -eq 0 ]
  [ "$(wc -l <"${STUB_CALLS}" | tr -d ' ')" -eq "${calls_before}" ]
  ! grep -q 'deleted finding' "${dir}/findings.json"
  ! grep -q '"path": "src/app.py"' "${dir}/coverage.json"
  grep -q 'No findings' "${dir}/_INDEX.md"
}

@test "audit: --resume --json-only drops findings for deleted files with unchanged scope" {
  _seg "src/app.py" CRITICAL "deleted finding"
  bash "${AUDIT}" --output-parent-dir "${OUT_PARENT}" >/dev/null 2>&1
  git rm -q src/app.py && git commit -qm "delete app"
  local calls_before; calls_before="$(wc -l <"${STUB_CALLS}" | tr -d ' ')"

  run --separate-stderr bash "${AUDIT}" --output-parent-dir "${OUT_PARENT}" --resume --json-only
  [ "$status" -eq 0 ]
  [ "$(wc -l <"${STUB_CALLS}" | tr -d ' ')" -eq "${calls_before}" ]
  printf '%s\n' "${output}" | python3 -c 'import json,sys; d=json.load(sys.stdin); assert d["review_action"]=="APPROVE" and not d["comments"]'
}

@test "audit: --resume drops findings when a file becomes untracked but still exists" {
  _seg "src/app.py" CRITICAL "untracked finding"
  bash "${AUDIT}" --output-parent-dir "${OUT_PARENT}" >/dev/null 2>&1
  git rm -q --cached src/app.py && git commit -qm "stop tracking app"

  run bash "${AUDIT}" --output-parent-dir "${OUT_PARENT}" --resume
  [ "$status" -eq 0 ]
  local dir; dir="$(_bundle)"
  ! grep -q 'untracked finding' "${dir}/findings.json"
  ! grep -q '"path": "src/app.py"' "${dir}/coverage.json"
}

@test "audit: --resume prefers current finding details for the same identity" {
  _seg "src/app.py" LOW "first"
  bash "${AUDIT}" --output-parent-dir "${OUT_PARENT}" src/app.py >/dev/null 2>&1
  printf 'print("changed severity")\n' >>src/app.py
  git add src/app.py && git commit -qm "change app severity"
  _seg "src/app.py" HIGH "first"
  bash "${AUDIT}" --output-parent-dir "${OUT_PARENT}" --resume src/app.py >/dev/null 2>&1
  local dir; dir="$(_bundle)"
  echo "$(<"${dir}/findings.json")" | python3 -c 'import json,sys; d=json.loads(sys.stdin.read()); c=d["comments"]; assert len(c)==1 and c[0]["severity"]=="HIGH"'
}

@test "audit: bundle-write failure does not advance resume coverage" {
  _seg "src/app.py" CRITICAL "first"
  bash "${AUDIT}" --output-parent-dir "${OUT_PARENT}" src/app.py >/dev/null 2>&1
  local dir; dir="$(_bundle)"
  cp "${dir}/coverage.json" "${BATS_TEST_TMPDIR}/before-coverage.json"
  cp "${dir}/findings.json" "${BATS_TEST_TMPDIR}/before-findings.json"

  printf 'print("changed")\n' >>src/app.py
  git add src/app.py && git commit -qm "change app for failed write"
  _seg "src/app.py" HIGH "second"

  rm -f "${dir}/report.md"
  mkdir "${dir}/report.md"
  run bash "${AUDIT}" --output-parent-dir "${OUT_PARENT}" --resume src/app.py
  [ "$status" -eq 1 ]
  [[ "$output" == *"Could not write the report bundle"* ]]

  run cmp "${BATS_TEST_TMPDIR}/before-coverage.json" "${dir}/coverage.json"
  [ "$status" -eq 0 ]
  run cmp "${BATS_TEST_TMPDIR}/before-findings.json" "${dir}/findings.json"
  [ "$status" -eq 0 ]
}

@test "audit: --resume does not delete the earlier segment's findings" {
  _seg "src/app.py" CRITICAL "first"
  bash "${AUDIT}" --output-parent-dir "${OUT_PARENT}" src/ >/dev/null 2>&1
  _seg "terraform/rds.tf" HIGH "second"
  bash "${AUDIT}" --output-parent-dir "${OUT_PARENT}" --resume >/dev/null 2>&1
  local dir; dir="$(_bundle)"
  grep -q "first" "${dir}/findings.json"
  grep -q "second" "${dir}/findings.json"
  # the earlier directory doc must still carry its finding
  grep -q '^#### ' "${dir}/src.md"
}

@test "audit: --resume regenerates the index covering both segments" {
  _seg "src/app.py" CRITICAL "first"
  bash "${AUDIT}" --output-parent-dir "${OUT_PARENT}" src/ >/dev/null 2>&1
  _seg "terraform/rds.tf" HIGH "second"
  bash "${AUDIT}" --output-parent-dir "${OUT_PARENT}" --resume >/dev/null 2>&1
  local dir; dir="$(_bundle)"
  grep -q 'src.md#findings' "${dir}/_INDEX.md"
  grep -q 'terraform.md#findings' "${dir}/_INDEX.md"
}

@test "audit: --resume with narrower scope keeps previously indexed directories" {
  _seg "src/app.py" CRITICAL "first"
  bash "${AUDIT}" --output-parent-dir "${OUT_PARENT}" src/ terraform/ >/dev/null 2>&1
  printf 'print("changed path")\n' >>src/app.py
  git add src/app.py && git commit -qm "change scoped file only"
  _seg "src/app.py" HIGH "second"
  bash "${AUDIT}" --output-parent-dir "${OUT_PARENT}" --resume src/ >/dev/null 2>&1
  local dir; dir="$(_bundle)"
  grep -q 'src.md' "${dir}/_INDEX.md"
  grep -q 'terraform.md' "${dir}/_INDEX.md"
}

@test "audit: --resume path matching preserves trailing spaces in filenames" {
  printf 'print(\"spacey\")\n' >"src/spacey.py "
  git add "src/spacey.py " && git commit -qm "spacey file"
  _seg "src/spacey.py " CRITICAL "spacey finding"
  bash "${AUDIT}" --output-parent-dir "${OUT_PARENT}" "src/spacey.py " >/dev/null 2>&1
  printf 'print(\"changed\")\n' >>"src/spacey.py "
  git add "src/spacey.py " && git commit -qm "spacey change"
  cat >"${STUB_RESPONSE_FILE}" <<'EOF'
<!-- AI_REVIEW_JSON_BEGIN -->
{"review_action":"APPROVE","summary":"clean","comments":[]}
<!-- AI_REVIEW_JSON_END -->
<<<AI_REVIEW_RESULT:AUDIT_CLEAN>>>
EOF
  bash "${AUDIT}" --output-parent-dir "${OUT_PARENT}" --resume "src/spacey.py " >/dev/null 2>&1
  local dir; dir="$(_bundle)"
  ! grep -q "spacey finding" "${dir}/findings.json"
}

@test "audit: --resume path matching preserves leading spaces in filenames" {
  printf 'print(\"spacey\")\n' >"src/ leadingspace.py"
  git add "src/ leadingspace.py" && git commit -qm "leading space file"
  _seg "src/ leadingspace.py" CRITICAL "leading-space finding"
  bash "${AUDIT}" --output-parent-dir "${OUT_PARENT}" "src/ leadingspace.py" >/dev/null 2>&1
  printf 'print(\"changed\")\n' >>"src/ leadingspace.py"
  git add "src/ leadingspace.py" && git commit -qm "leading space change"
  cat >"${STUB_RESPONSE_FILE}" <<'EOF'
<!-- AI_REVIEW_JSON_BEGIN -->
{"review_action":"APPROVE","summary":"clean","comments":[]}
<!-- AI_REVIEW_JSON_END -->
<<<AI_REVIEW_RESULT:AUDIT_CLEAN>>>
EOF
  bash "${AUDIT}" --output-parent-dir "${OUT_PARENT}" --resume "src/ leadingspace.py" >/dev/null 2>&1
  local dir; dir="$(_bundle)"
  ! grep -q "leading-space finding" "${dir}/findings.json"
}

@test "audit: a clean resumed segment does not downgrade the bundle to APPROVE" {
  _seg "src/app.py" CRITICAL "first"
  bash "${AUDIT}" --output-parent-dir "${OUT_PARENT}" src/ >/dev/null 2>&1
  cat >"${STUB_RESPONSE_FILE}" <<'EOF'
<!-- AI_REVIEW_JSON_BEGIN -->
{"review_action":"APPROVE","summary":"clean","comments":[]}
<!-- AI_REVIEW_JSON_END -->
<<<AI_REVIEW_RESULT:AUDIT_CLEAN>>>
EOF
  run bash "${AUDIT}" --output-parent-dir "${OUT_PARENT}" --resume
  [ "$status" -eq 0 ]
  [[ "$output" == *"(COMMENT)"* ]]
  local dir; dir="$(_bundle)"
  echo "$(<"${dir}/findings.json")" | python3 -c 'import json,sys; d=json.loads(sys.stdin.read()); s=d.get("summary","").lower(); assert d.get("review_action")=="COMMENT"; assert "clean" not in s; assert "1 finding" in s'
  grep -q '1 finding(s)' "${dir}/report.md"
}

@test "audit: --resume appends the new narrative rather than replacing it" {
  _seg "src/app.py" CRITICAL "first"
  bash "${AUDIT}" --output-parent-dir "${OUT_PARENT}" src/ >/dev/null 2>&1
  _seg "terraform/rds.tf" HIGH "second"
  bash "${AUDIT}" --output-parent-dir "${OUT_PARENT}" --resume >/dev/null 2>&1
  grep -q 'Resumed segment' "$(_bundle)/report.md"
  grep -q 'supersedes findings for files re-audited' "$(_bundle)/report.md"
}

@test "audit: --resume preserves adjudicated narrative when merge leaves findings unchanged" {
  _seg "src/app.py" CRITICAL "same finding"
  bash "${AUDIT}" --output-parent-dir "${OUT_PARENT}" src/app.py >/dev/null 2>&1

  printf 'print("changed content")\n' >>src/app.py
  git add src/app.py && git commit -qm "change app for resume adjudication"
  _seg "src/app.py" HIGH "same finding"

  local adj="${BATS_TEST_TMPDIR}/resume-adj.txt"
  cat >"${adj}" <<'EOF'
## Adjudicated Resume Narrative

<!-- AI_REVIEW_JSON_BEGIN -->
{"review_action":"COMMENT","summary":"adjudicated summary","comments":[{"path":"src/app.py","line":1,"side":"RIGHT","perspective":"security","severity":"HIGH","title":"same finding","description":"d","suggestion_kind":"reference","suggestion_language":"python","suggestion_body":"x"}]}
<!-- AI_REVIEW_JSON_END -->
<<<AI_REVIEW_RESULT:AUDIT_FINDINGS>>>
EOF
  AI_ADJUDICATION=independent STUB_ADJ_RESPONSE_FILE="${adj}" \
    bash "${AUDIT}" --output-parent-dir "${OUT_PARENT}" --resume src/app.py >/dev/null 2>&1

  local report; report="$(_bundle)/report.md"
  grep -q 'adjudicated summary' "${report}"
  ! grep -q 'Current merged findings status' "${report}"
}

@test "audit: --resume with nothing left says so and exits 0" {
  _seg "src/app.py" CRITICAL "first"
  bash "${AUDIT}" --output-parent-dir "${OUT_PARENT}" >/dev/null 2>&1
  run bash "${AUDIT}" --output-parent-dir "${OUT_PARENT}" --resume
  [ "$status" -eq 0 ]
  [[ "$output" == *"already complete"* ]]
}

@test "audit: large resume scope does not pass file lists as an environment variable" {
  local segment long_dir i
  segment="$(printf '%0180d' 0)"
  long_dir="src/${segment}/${segment}/${segment}"
  mkdir -p "${long_dir}"
  for i in {0001..2000}; do
    printf 'x\n' >"${long_dir}/long-${i}.py"
  done
  git add src && git commit -qm "large scope"
  local dir="${OUT_PARENT}/audit-repo-20260101-01"
  mkdir -p "${dir}"
  printf 'report\n' >"${dir}/report.md"
  printf 'index\n' >"${dir}/_INDEX.md"
  printf '{"review_action":"APPROVE","comments":[]}\n' >"${dir}/findings.json"
  printf '{"audited_files":[]}\n' >"${dir}/coverage.json"

  run bash "${AUDIT}" --output-parent-dir "${OUT_PARENT}" --resume --list-batches
  [ "$status" -eq 0 ]
  [[ "$output" == *"Batch plan"*"2004 file(s)"* ]]
  [ ! -e "${STUB_CALLS}" ]
}

@test "audit: --resume with nothing left still writes --md-out from persisted findings" {
  local md="${BATS_TEST_TMPDIR}/resume-nothing-left.md"
  _seg "src/app.py" CRITICAL "first"
  bash "${AUDIT}" --output-parent-dir "${OUT_PARENT}" src/app.py >/dev/null 2>&1
  run bash "${AUDIT}" --output-parent-dir "${OUT_PARENT}" --resume src/app.py --md-out "${md}"
  [ "$status" -eq 0 ]
  [ -s "${md}" ]
  grep -q "Codebase Audit Report" "${md}"
  grep -q "first" "${md}"
}

@test "audit: --resume with nothing left --md-out preserves persisted adjudicated narrative when present" {
  local md="${BATS_TEST_TMPDIR}/resume-nothing-left-adjudicated.md"
  local adj="${BATS_TEST_TMPDIR}/resume-adj-preserved.md"
  _seg "src/app.py" HIGH "first"
  cat >"${adj}" <<'EOF'
## Adjudicated Report
Nuanced adjudication context that should survive md-out.

<!-- AI_REVIEW_JSON_BEGIN -->
{"review_action":"COMMENT","summary":"adjudicated summary","comments":[{"path":"src/app.py","line":1,"side":"RIGHT","perspective":"security","severity":"HIGH","title":"first","description":"d","suggestion_kind":"reference","suggestion_language":"python","suggestion_body":"x"}]}
<!-- AI_REVIEW_JSON_END -->
<<<AI_REVIEW_RESULT:AUDIT_FINDINGS>>>
EOF
  AI_ADJUDICATION=independent STUB_ADJ_RESPONSE_FILE="${adj}" \
    bash "${AUDIT}" --output-parent-dir "${OUT_PARENT}" src/app.py >/dev/null 2>&1

  run bash "${AUDIT}" --output-parent-dir "${OUT_PARENT}" --resume src/app.py --md-out "${md}"
  [ "$status" -eq 0 ]
  [ -s "${md}" ]
  grep -q "Nuanced adjudication context that should survive md-out." "${md}"
  grep -q "Adjudicated Report" "${md}"
}

@test "audit: --resume --json-only emits existing findings when nothing is left" {
  _seg "src/app.py" CRITICAL "first"
  bash "${AUDIT}" --output-parent-dir "${OUT_PARENT}" src/app.py >/dev/null 2>&1

  run --separate-stderr bash "${AUDIT}" --output-parent-dir "${OUT_PARENT}" --resume src/app.py --json-only
  [ "$status" -eq 0 ]
  echo "$output" | python3 -c 'import json,sys; d=json.loads(sys.stdin.read()); assert d["review_action"]=="COMMENT"; assert any(c.get("title")=="first" for c in d["comments"])'
}

@test "audit: --resume with nothing left honors --json-only, --json-out, and --md-out together" {
  local json_out="${BATS_TEST_TMPDIR}/resume-nothing-left.json"
  local md_out="${BATS_TEST_TMPDIR}/resume-nothing-left.md"
  _seg "src/app.py" CRITICAL "first"
  bash "${AUDIT}" --output-parent-dir "${OUT_PARENT}" src/app.py >/dev/null 2>&1

  run --separate-stderr bash "${AUDIT}" --output-parent-dir "${OUT_PARENT}" --resume src/app.py --json-only --json-out "${json_out}" --md-out "${md_out}"
  [ "$status" -eq 0 ]
  [ -s "${json_out}" ]
  [ -s "${md_out}" ]
  JSON_STDOUT="$output" python3 - "${json_out}" "${md_out}" <<'PY'
import json, os, sys
stdout_json = json.loads(os.environ["JSON_STDOUT"])
file_json = json.load(open(sys.argv[1], encoding="utf-8"))
assert stdout_json == file_json
md = open(sys.argv[2], encoding="utf-8").read()
summary = str(stdout_json.get("summary") or "")
assert "Codebase Audit Report" in md
assert any(c.get("title") == "first" for c in stdout_json.get("comments", []))
assert "first" in md
assert summary and summary in md
PY
}

@test "audit: --resume --json-only merges prior findings with the current segment" {
  _seg "src/app.py" CRITICAL "first"
  bash "${AUDIT}" --output-parent-dir "${OUT_PARENT}" src/ >/dev/null 2>&1
  cat >"${STUB_RESPONSE_FILE}" <<'EOF'
<!-- AI_REVIEW_JSON_BEGIN -->
{"review_action":"APPROVE","summary":"clean","comments":[]}
<!-- AI_REVIEW_JSON_END -->
<<<AI_REVIEW_RESULT:AUDIT_CLEAN>>>
EOF

  run --separate-stderr bash "${AUDIT}" --output-parent-dir "${OUT_PARENT}" --resume --json-only
  [ "$status" -eq 0 ]
  echo "$output" | python3 -c 'import json,sys; d=json.loads(sys.stdin.read()); assert d["review_action"]=="COMMENT"; assert any(c.get("title")=="first" for c in d["comments"])'
}

@test "audit: --resume --json-only with --md-out writes merged narrative" {
  local md="${BATS_TEST_TMPDIR}/resume-json-only.md"
  _seg "src/app.py" CRITICAL "first"
  bash "${AUDIT}" --output-parent-dir "${OUT_PARENT}" src/ >/dev/null 2>&1
  cat >"${STUB_RESPONSE_FILE}" <<'EOF'
<!-- AI_REVIEW_JSON_BEGIN -->
{"review_action":"APPROVE","summary":"clean","comments":[]}
<!-- AI_REVIEW_JSON_END -->
<<<AI_REVIEW_RESULT:AUDIT_CLEAN>>>
EOF
  run --separate-stderr bash "${AUDIT}" --output-parent-dir "${OUT_PARENT}" --resume --json-only --md-out "${md}"
  [ "$status" -eq 0 ]
  [ -s "${md}" ]
  JSON_STDOUT="$output" python3 - "${md}" <<'PY'
import json, os, sys
stdout_json = json.loads(os.environ["JSON_STDOUT"])
md = open(sys.argv[1], encoding="utf-8").read()
assert "Codebase Audit Report" in md
assert "first" in md
summary = str(stdout_json.get("summary") or "")
assert summary and summary in md
PY
}

@test "audit: --resume with no existing bundle starts a new one and says so" {
  run bash "${AUDIT}" --output-parent-dir "${OUT_PARENT}" --resume
  [ "$status" -eq 0 ]
  [[ "$output" == *"no existing bundle"* ]]
  [ "$(find "${OUT_PARENT}" -maxdepth 1 -mindepth 1 -type d | wc -l | tr -d ' ')" -eq 1 ]
}

@test "audit: resumed coverage drops stale skipped entries once a file is audited" {
  _seg "terraform/rds.tf" HIGH "first"
  bash "${AUDIT}" --output-parent-dir "${OUT_PARENT}" --exclude src/app.py >/dev/null 2>&1

  _seg "src/app.py" HIGH "second"
  bash "${AUDIT}" --output-parent-dir "${OUT_PARENT}" --resume src/app.py >/dev/null 2>&1

  local dir; dir="$(_bundle)"
  echo "$(<"${dir}/coverage.json")" | python3 -c 'import json,sys; d=json.loads(sys.stdin.read()); assert not any(r.get("path")=="src/app.py" for r in d.get("skipped_files", []))'
}

@test "audit: resumed _meta files count reflects cumulative audited files" {
  _seg "src/app.py" CRITICAL "first"
  bash "${AUDIT}" --output-parent-dir "${OUT_PARENT}" src/ >/dev/null 2>&1
  _seg "terraform/rds.tf" HIGH "second"
  bash "${AUDIT}" --output-parent-dir "${OUT_PARENT}" --resume terraform/ >/dev/null 2>&1

  local dir; dir="$(_bundle)"
  python3 - "${dir}/_meta.json" "${dir}/coverage.json" <<'PY'
import json, sys
meta = json.load(open(sys.argv[1], encoding="utf-8"))
cov = json.load(open(sys.argv[2], encoding="utf-8"))
assert meta["files"] == len(cov.get("audited_files", []))
assert meta["files"] >= 2
PY
}

@test "audit: --resume without an output parent is a config error" {
  run bash "${AUDIT}" --resume --json-only
  [ "$status" -eq 2 ]
  [[ "$output" == *"needs --output-parent-dir"* ]]
}

# ── --doctor ────────────────────────────────────────────────────────────────
# One answer instead of four "it did not work" moments. Reports every problem
# in one pass, because a fresh laptop usually has two or three at once.

@test "audit: --doctor reports ready when everything is configured" {
  run bash "${AUDIT}" --doctor --output-parent-dir "${OUT_PARENT}"
  [ "$status" -eq 0 ]
  [[ "$output" == *"Ready to audit"* ]]
  [[ "$output" == *"bash"* ]]
  [[ "$output" == *"python3"* ]]
}

@test "audit: --doctor needs no output directory" {
  run bash "${AUDIT}" --doctor
  [ "$status" -eq 0 ]
  [[ "$output" == *"--output-parent-dir is required for a real run"* ]]
}

@test "audit: --doctor makes no AI call" {
  run bash "${AUDIT}" --doctor --output-parent-dir "${OUT_PARENT}"
  [ "$status" -eq 0 ]
  [ ! -s "${STUB_CALLS}" ]
}

@test "audit: --doctor works outside a git repository" {
  # You should be able to check your setup before cd-ing into a repo.
  cd "${BATS_TEST_TMPDIR}"
  mkdir -p elsewhere && cd elsewhere
  GIT_CEILING_DIRECTORIES="${BATS_TEST_TMPDIR}" run bash "${AUDIT}" --doctor
  [ "$status" -eq 0 ]
  [[ "$output" == *"not inside a git repository"* ]]
}

@test "audit: --doctor fails and names a missing AI_REVIEW_TOOL" {
  unset AI_REVIEW_TOOL
  run bash "${AUDIT}" --doctor
  [ "$status" -eq 1 ]
  [[ "$output" == *"AI_REVIEW_TOOL"*"MISSING"* ]]
  [[ "$output" == *"export AI_REVIEW_TOOL=claude"* ]]
}

@test "audit: --doctor reports a CLI that is not on PATH" {
  PATH="/usr/bin:/bin" run bash "${AUDIT}" --doctor
  [ "$status" -eq 1 ]
  [[ "$output" == *"claude CLI"*"MISSING"* ]]
}

@test "audit: --doctor surfaces the endpoint error verbatim" {
  unset ANTHROPIC_API_KEY
  run bash "${AUDIT}" --doctor
  [ "$status" -eq 1 ]
  [[ "$output" == *"endpoint"*"FAILED"* ]]
  [[ "$output" == *"requires ANTHROPIC_API_KEY"* ]]
}

@test "audit: --doctor surfaces a bad provider" {
  AI_REVIEW_PROVIDER=nonsense run bash "${AUDIT}" --doctor
  [ "$status" -eq 1 ]
  [[ "$output" == *"not a recognized value"* ]]
}

@test "audit: --doctor surfaces a bad profile" {
  AI_REVIEW_PROFILE=cms-ars-5.1 run bash "${AUDIT}" --doctor
  [ "$status" -eq 1 ]
  [[ "$output" == *"profile"*"FAILED"* ]]
  [[ "$output" == *"must start with 'base' or 'none'"* ]]
}

@test "audit: --doctor flags a public endpoint without failing" {
  # A public endpoint is a choice, not a defect.
  run bash "${AUDIT}" --doctor --output-parent-dir "${OUT_PARENT}"
  [ "$status" -eq 0 ]
  [[ "$output" == *"PUBLIC"* ]]
}

@test "audit: --doctor does not flag an in-boundary endpoint as public" {
  AI_REVIEW_PROVIDER=bedrock AWS_REGION=us-east-1 AI_REVIEW_MODEL=m \
    run bash "${AUDIT}" --doctor --output-parent-dir "${OUT_PARENT}"
  [ "$status" -eq 0 ]
  [[ "$output" == *"bedrock — in your boundary"* ]]
}

@test "audit: --doctor fails on an output directory that does not exist" {
  run bash "${AUDIT}" --doctor --output-parent-dir "${BATS_TEST_TMPDIR}/nope"
  [ "$status" -eq 1 ]
  [[ "$output" == *"does not exist"* ]]
}

@test "audit: --doctor fails on a non-readable output directory" {
  local parent="${BATS_TEST_TMPDIR}/no-read-doctor"
  mkdir -p "${parent}"
  chmod 300 "${parent}"
  run bash "${AUDIT}" --doctor --output-parent-dir "${parent}"
  chmod 700 "${parent}"
  [ "$status" -eq 1 ]
  [[ "$output" == *"readable, writable and searchable"* ]]
}

@test "audit: --doctor reports every problem in one pass, not just the first" {
  unset AI_REVIEW_TOOL
  run bash "${AUDIT}" --doctor --output-parent-dir "${BATS_TEST_TMPDIR}/nope"
  [ "$status" -eq 1 ]
  [[ "$output" == *"AI_REVIEW_TOOL"* ]]
  [[ "$output" == *"does not exist"* ]]
}

# ── confirmation before spending ────────────────────────────────────────────

@test "audit: refuses to start non-interactively without --yes" {
  unset AI_AUDIT_ASSUME_YES
  run bash -c "bash '${AUDIT}' --output-parent-dir '${OUT_PARENT}' </dev/null 2>&1"
  [ "$status" -eq 2 ]
  [[ "$output" == *"stdin is not a TTY"* ]]
  [[ "$output" == *"--yes"* ]]
}

@test "audit: the refusal names the cost it would have incurred" {
  unset AI_AUDIT_ASSUME_YES
  run bash -c "bash '${AUDIT}' --output-parent-dir '${OUT_PARENT}' </dev/null 2>&1"
  [[ "$output" == *"file(s) across"* ]]
  [[ "$output" == *"batch(es)"* ]]
}

@test "audit: --yes skips the prompt" {
  unset AI_AUDIT_ASSUME_YES
  run bash "${AUDIT}" --output-parent-dir "${OUT_PARENT}" --yes
  [ "$status" -eq 0 ]
  [[ "$output" != *"Proceed?"* ]]
}

@test "audit: -y is accepted too" {
  unset AI_AUDIT_ASSUME_YES
  run bash "${AUDIT}" --output-parent-dir "${OUT_PARENT}" -y
  [ "$status" -eq 0 ]
}

@test "audit: AI_AUDIT_ASSUME_YES=1 skips the prompt" {
  AI_AUDIT_ASSUME_YES=1 run bash "${AUDIT}" --output-parent-dir "${OUT_PARENT}"
  [ "$status" -eq 0 ]
  [[ "$output" != *"Proceed?"* ]]
}

@test "audit: the no-AI-call paths never prompt" {
  # Inspecting scope or cost must not require confirming a spend.
  unset AI_AUDIT_ASSUME_YES
  run bash "${AUDIT}" --dry-run
  [ "$status" -eq 0 ]
  [[ "$output" != *"Proceed?"* ]]
  run bash "${AUDIT}" --list-files
  [ "$status" -eq 0 ]
  run bash "${AUDIT}" --list-batches
  [ "$status" -eq 0 ]
}

@test "audit: --jobs controls fan-out concurrency" {
  run bash "${AUDIT}" --jobs 8 --dry-run
  [ "$status" -eq 0 ]
  [[ "$output" == *"concurrency 8"* ]]
  run bash "${AUDIT}" --jobs 1 --dry-run
  [ "$status" -eq 0 ]
  [[ "$output" == *"concurrency 1"* ]]
}

# ── report bundle ───────────────────────────────────────────────────────────

@test "audit: --output-parent-dir is required for a real run" {
  run bash "${AUDIT}" terraform/
  [ "$status" -eq 2 ]
  [[ "$output" == *"--output-parent-dir is required"* ]]
}

@test "audit: a missing parent directory is an error and is NOT created" {
  local parent="${BATS_TEST_TMPDIR}/nope/deeper"
  run bash "${AUDIT}" --output-parent-dir "${parent}" terraform/
  [ "$status" -eq 2 ]
  [[ "$output" == *"does not exist"* ]]
  [ ! -d "${parent}" ]
  [ ! -s "${STUB_CALLS}" ]
}

@test "audit: a non-writable parent directory is rejected before any AI call" {
  local parent="${BATS_TEST_TMPDIR}/readonly"
  mkdir -p "${parent}"
  chmod 555 "${parent}"
  run bash "${AUDIT}" --output-parent-dir "${parent}" terraform/
  chmod 755 "${parent}"
  [ "$status" -eq 2 ]
  [[ "$output" == *"writable and searchable"* ]]
  [ ! -s "${STUB_CALLS}" ]
}

@test "audit: --json-only still rejects a missing provided output parent before any AI call" {
  local parent="${BATS_TEST_TMPDIR}/nope/deeper"
  run bash "${AUDIT}" --json-only --output-parent-dir "${parent}" terraform/
  [ "$status" -eq 2 ]
  [[ "$output" == *"does not exist"* ]]
  [ ! -s "${STUB_CALLS}" ]
}

@test "audit: --json-only still rejects a non-writable provided output parent before any AI call" {
  local parent="${BATS_TEST_TMPDIR}/readonly-json"
  mkdir -p "${parent}"
  chmod 555 "${parent}"
  run bash "${AUDIT}" --json-only --output-parent-dir "${parent}" terraform/
  chmod 755 "${parent}"
  [ "$status" -eq 2 ]
  [[ "$output" == *"writable and searchable"* ]]
  [ ! -s "${STUB_CALLS}" ]
}

@test "audit: a non-searchable parent directory is rejected before any AI call" {
  local parent="${BATS_TEST_TMPDIR}/write-only"
  mkdir -p "${parent}"
  chmod 200 "${parent}"
  run bash "${AUDIT}" --output-parent-dir "${parent}" terraform/
  chmod 700 "${parent}"
  [ "$status" -eq 2 ]
  [[ "$output" == *"writable and searchable"* ]]
  [ ! -s "${STUB_CALLS}" ]
}

@test "audit: a non-readable parent directory is rejected before any AI call" {
  local parent="${BATS_TEST_TMPDIR}/no-read"
  mkdir -p "${parent}"
  chmod 300 "${parent}"
  run bash "${AUDIT}" --output-parent-dir "${parent}" terraform/
  chmod 700 "${parent}"
  [ "$status" -eq 2 ]
  [[ "$output" == *"readable, writable and searchable"* ]]
  [ ! -s "${STUB_CALLS}" ]
}

@test "audit: allocation re-checks output parent access after preflight" {
  local parent="${BATS_TEST_TMPDIR}/perm-flip"
  mkdir -p "${parent}"
  local shim="${BATS_TEST_TMPDIR}/shim-bin"
  mkdir -p "${shim}"
  cat >"${shim}/claude" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
[[ -n "${STUB_CALLS:-}" ]] && printf 'claude\n' >> "${STUB_CALLS}"
chmod 555 "${PARENT_TO_LOCK}"
cat "${STUB_RESPONSE_FILE:?STUB_RESPONSE_FILE must be set}"
EOF
  chmod +x "${shim}/claude"

  PARENT_TO_LOCK="${parent}" PATH="${shim}:${PATH}" run bash "${AUDIT}" --output-parent-dir "${parent}" terraform/
  chmod 755 "${parent}"
  [ "$status" -eq 2 ]
  [[ "$output" == *"readable, writable and searchable"* ]]
  [ "$(find "${parent}" -maxdepth 1 -mindepth 1 -type d | wc -l | tr -d ' ')" -eq 0 ]
}

@test "audit: --output-parent-dir with no value does not swallow the next flag" {
  run bash "${AUDIT}" --output-parent-dir --dry-run
  [ "$status" -eq 2 ]
  [[ "$output" == *"requires an existing directory"* ]]
}

@test "audit: --json-only needs no output directory" {
  run bash "${AUDIT}" --json-only
  [ "$status" -eq 0 ]
  [[ "$output" == *'"review_action"'* ]]
}

@test "audit: --dry-run and --list-files need no output directory" {
  run bash "${AUDIT}" --dry-run
  [ "$status" -eq 0 ]
  run bash "${AUDIT}" --list-files
  [ "$status" -eq 0 ]
}

@test "audit: the bundle is written to <repo>-<date>-NN with an _INDEX.md" {
  local parent="${BATS_TEST_TMPDIR}/audits"
  mkdir -p "${parent}"
  run bash "${AUDIT}" --output-parent-dir "${parent}"
  [ "$status" -eq 0 ]
  [[ "$output" == *"_INDEX.md"* ]]
  local dir
  dir="$(find "${parent}" -maxdepth 1 -mindepth 1 -type d)"
  [[ "$(basename "${dir}")" =~ ^audit-repo-[0-9]{8}-01$ ]]
  [ -f "${dir}/_INDEX.md" ]
  [ -f "${dir}/findings.json" ]
  [ -f "${dir}/report.md" ]
  [ -f "${dir}/coverage.json" ]
}

@test "audit: the run number increments rather than overwriting" {
  local parent="${BATS_TEST_TMPDIR}/audits"
  mkdir -p "${parent}"
  bash "${AUDIT}" --output-parent-dir "${parent}" >/dev/null 2>&1
  bash "${AUDIT}" --output-parent-dir "${parent}" >/dev/null 2>&1
  [ "$(find "${parent}" -maxdepth 1 -mindepth 1 -type d | wc -l | tr -d ' ')" -eq 2 ]
  [ -d "${parent}/$(basename "$(git rev-parse --show-toplevel)")-$(date +%Y%m%d)-02" ]
}

@test "audit: new bundle finalization stays at run dir even if rmdir path races" {
  local parent="${BATS_TEST_TMPDIR}/audits"
  mkdir -p "${parent}"
  local shim="${BATS_TEST_TMPDIR}/shim-rmdir"
  mkdir -p "${shim}"
  cat >"${shim}/rmdir" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
target="${@: -1}"
/bin/rmdir "${target}"
mkdir -p "${target}"
touch "${target}/.intruder"
EOF
  chmod +x "${shim}/rmdir"

  PATH="${shim}:${PATH}" run bash "${AUDIT}" --output-parent-dir "${parent}" terraform/
  [ "$status" -eq 0 ]
  local dir; dir="$(find "${parent}" -maxdepth 1 -mindepth 1 -type d)"
  [ -f "${dir}/_INDEX.md" ]
  [ -f "${dir}/findings.json" ]
  [ -f "${dir}/report.md" ]
  [ -f "${dir}/coverage.json" ]
  run find "${dir}" -mindepth 2 -maxdepth 2 -name "_INDEX.md"
  [ "$status" -eq 0 ]
  [ -z "$output" ]
}

@test "audit: interruption before exchange keeps previous complete bundle" {
  local parent="${BATS_TEST_TMPDIR}/audits"
  mkdir -p "${parent}"
  _seg "src/app.py" CRITICAL "first"
  bash "${AUDIT}" --output-parent-dir "${parent}" src/app.py >/dev/null 2>&1
  local run_dir; run_dir="$(find "${parent}" -maxdepth 1 -mindepth 1 -type d)"

  printf 'print("changed")\n' >>src/app.py
  git add src/app.py && git commit -qm "change app for resume finalize race"
  _seg "src/app.py" HIGH "second"

  AI_AUDIT_TEST_INTERRUPT_BEFORE_SWAP=1 \
    run bash "${AUDIT}" --output-parent-dir "${parent}" --resume src/app.py
  [ "$status" -ne 0 ]
  [ -s "${run_dir}/_INDEX.md" ]
  [ -s "${run_dir}/findings.json" ]
  [ -s "${run_dir}/report.md" ]
  [ -s "${run_dir}/coverage.json" ]
  grep -q "first" "${run_dir}/findings.json"
  ! grep -q "second" "${run_dir}/findings.json"
  run bash "${AUDIT}" --output-parent-dir "${parent}" --resume src/app.py
  [ "$status" -eq 0 ]
  [[ "$output" == *"Staging bundle at"* ]]
  grep -q "second" "${run_dir}/findings.json"
}

@test "audit: interruption after exchange leaves new complete bundle and resume skips it" {
  local parent="${BATS_TEST_TMPDIR}/audits"
  mkdir -p "${parent}"
  _seg "src/app.py" CRITICAL "first"
  bash "${AUDIT}" --output-parent-dir "${parent}" src/app.py >/dev/null 2>&1
  local run_dir; run_dir="$(find "${parent}" -maxdepth 1 -mindepth 1 -type d)"

  printf 'print("changed")\n' >>src/app.py
  git add src/app.py && git commit -qm "change app for interrupted exchange"
  _seg "src/app.py" HIGH "second"

  AI_AUDIT_TEST_INTERRUPT_AFTER_SWAP=1 \
    run bash "${AUDIT}" --output-parent-dir "${parent}" --resume src/app.py
  [ "$status" -ne 0 ]
  [ -s "${run_dir}/_INDEX.md" ]
  [ -s "${run_dir}/findings.json" ]
  [ -s "${run_dir}/report.md" ]
  [ -s "${run_dir}/coverage.json" ]
  grep -q "second" "${run_dir}/findings.json"
  ! grep -q '"title": "first"' "${run_dir}/findings.json"
  local calls_before; calls_before="$(wc -l <"${STUB_CALLS}")"
  run bash "${AUDIT}" --output-parent-dir "${parent}" --resume src/app.py
  [ "$status" -eq 0 ]
  [[ "$output" == *"Staging bundle at"* ]]
  [[ "$output" == *"Nothing left to audit"* ]]
  [ "$(wc -l <"${STUB_CALLS}")" -eq "${calls_before}" ]
}

@test "audit: fan-out runs still persist a non-empty report narrative" {
  local parent="${BATS_TEST_TMPDIR}/audits"
  mkdir -p "${parent}"
  AI_REVIEW_BATCH_MIN_FILES=1 run bash "${AUDIT}" --output-parent-dir "${parent}" --jobs 2
  [ "$status" -eq 0 ]
  local dir; dir="$(find "${parent}" -maxdepth 1 -mindepth 1 -type d)"
  [ -s "${dir}/report.md" ]
  grep -q "Codebase Audit Report" "${dir}/report.md"
}

@test "audit: fan-out normalizes folded summary to audit wording" {
  local parent="${BATS_TEST_TMPDIR}/audits"
  mkdir -p "${parent}"
  AI_REVIEW_BATCH_MIN_FILES=1 run bash "${AUDIT}" --output-parent-dir "${parent}" --jobs 2
  [ "$status" -eq 0 ]
  local dir; dir="$(find "${parent}" -maxdepth 1 -mindepth 1 -type d)"
  echo "$(<"${dir}/findings.json")" | python3 -c 'import json,sys; d=json.loads(sys.stdin.read()); s=d.get("summary",""); assert s.startswith("Audited scope summary:"); assert "AI-assisted PR review" not in s'
}

@test "audit: accepted independent adjudication updates the persisted narrative" {
  local parent="${BATS_TEST_TMPDIR}/audits"
  mkdir -p "${parent}"
  local adj="${BATS_TEST_TMPDIR}/adjudicated.txt"
  cat >"${adj}" <<'EOF'
## Adjudicated Report

<!-- AI_REVIEW_JSON_BEGIN -->
{"review_action":"COMMENT","summary":"adjudicated summary","comments":[{"path":"src/app.py","line":1,"side":"RIGHT","perspective":"security","severity":"CRITICAL","title":"Hardcoded key","description":"d","suggestion_kind":"reference","suggestion_language":"python","suggestion_body":"x"}]}
<!-- AI_REVIEW_JSON_END -->
<<<AI_REVIEW_RESULT:AUDIT_FINDINGS>>>
EOF
  AI_ADJUDICATION=independent STUB_ADJ_RESPONSE_FILE="${adj}" \
    run bash "${AUDIT}" --output-parent-dir "${parent}"
  [ "$status" -eq 0 ]
  local dir; dir="$(find "${parent}" -maxdepth 1 -mindepth 1 -type d)"
  grep -q "Codebase Audit Report" "${dir}/report.md"
  grep -q "adjudicated summary" "${dir}/report.md"
}

@test "audit: json-and-marker-only adjudication still persists a synthesized narrative" {
  local parent="${BATS_TEST_TMPDIR}/audits"
  mkdir -p "${parent}"
  local adj="${BATS_TEST_TMPDIR}/adjudicated-json-only.txt"
  cat >"${adj}" <<'EOF'
<!-- AI_REVIEW_JSON_BEGIN -->
{"review_action":"COMMENT","summary":"adjudicated summary","comments":[{"path":"src/app.py","line":1,"side":"RIGHT","perspective":"security","severity":"CRITICAL","title":"Hardcoded key","description":"d","suggestion_kind":"reference","suggestion_language":"python","suggestion_body":"x"}]}
<!-- AI_REVIEW_JSON_END -->
<<<AI_REVIEW_RESULT:AUDIT_FINDINGS>>>
EOF
  AI_ADJUDICATION=independent STUB_ADJ_RESPONSE_FILE="${adj}" \
    run bash "${AUDIT}" --output-parent-dir "${parent}"
  [ "$status" -eq 0 ]
  local dir; dir="$(find "${parent}" -maxdepth 1 -mindepth 1 -type d)"
  grep -q "Codebase Audit Report" "${dir}/report.md"
  grep -q "adjudicated summary" "${dir}/report.md"
}

@test "audit: adjudication narrative drops stale preface text before the report section" {
  local parent="${BATS_TEST_TMPDIR}/audits"
  mkdir -p "${parent}"
  local adj="${BATS_TEST_TMPDIR}/adjudicated-preface.txt"
  cat >"${adj}" <<'EOF'
stale preface text that should not persist

## Adjudicated Report
Final adjudication narrative.

<!-- AI_REVIEW_JSON_BEGIN -->
{"review_action":"COMMENT","summary":"adjudicated summary","comments":[{"path":"src/app.py","line":1,"side":"RIGHT","perspective":"security","severity":"CRITICAL","title":"Hardcoded key","description":"d","suggestion_kind":"reference","suggestion_language":"python","suggestion_body":"x"}]}
<!-- AI_REVIEW_JSON_END -->
<<<AI_REVIEW_RESULT:AUDIT_FINDINGS>>>
EOF
  AI_ADJUDICATION=independent STUB_ADJ_RESPONSE_FILE="${adj}" \
    run bash "${AUDIT}" --output-parent-dir "${parent}"
  [ "$status" -eq 0 ]
  local dir; dir="$(find "${parent}" -maxdepth 1 -mindepth 1 -type d)"
  grep -q "Adjudicated Report" "${dir}/report.md"
  grep -q "Final adjudication narrative" "${dir}/report.md"
  ! grep -q "stale preface text" "${dir}/report.md"
}

@test "audit: adjudication heading variants still drop stale preface text" {
  local parent="${BATS_TEST_TMPDIR}/audits"
  mkdir -p "${parent}"
  local adj="${BATS_TEST_TMPDIR}/adjudicated-heading-variant.txt"
  cat >"${adj}" <<'EOF'
stale preface text that should not persist

## Adjudicated Findings
Final adjudication narrative.

<!-- AI_REVIEW_JSON_BEGIN -->
{"review_action":"COMMENT","summary":"adjudicated summary","comments":[{"path":"src/app.py","line":1,"side":"RIGHT","perspective":"security","severity":"CRITICAL","title":"Hardcoded key","description":"d","suggestion_kind":"reference","suggestion_language":"python","suggestion_body":"x"}]}
<!-- AI_REVIEW_JSON_END -->
<<<AI_REVIEW_RESULT:AUDIT_FINDINGS>>>
EOF
  AI_ADJUDICATION=independent STUB_ADJ_RESPONSE_FILE="${adj}" \
    run bash "${AUDIT}" --output-parent-dir "${parent}"
  [ "$status" -eq 0 ]
  local dir; dir="$(find "${parent}" -maxdepth 1 -mindepth 1 -type d)"
  grep -q "Adjudicated Findings" "${dir}/report.md"
  grep -q "Final adjudication narrative" "${dir}/report.md"
  ! grep -q "stale preface text" "${dir}/report.md"
}

@test "audit: adjudication narrative keeps content before trailing adjudication headings" {
  local parent="${BATS_TEST_TMPDIR}/audits"
  mkdir -p "${parent}"
  local adj="${BATS_TEST_TMPDIR}/adjudicated-trailing-heading.txt"
  cat >"${adj}" <<'EOF'
preface text that should be dropped

## Adjudicated Report
Keep this posture text.

### Findings
- [HIGH] src/app.py:1 — Hardcoded key

### Dismissed / Downgraded by adjudication
- [LOW] src/other.py:2 — informational

<!-- AI_REVIEW_JSON_BEGIN -->
{"review_action":"COMMENT","summary":"adjudicated summary","comments":[{"path":"src/app.py","line":1,"side":"RIGHT","perspective":"security","severity":"HIGH","title":"Hardcoded key","description":"d","suggestion_kind":"reference","suggestion_language":"python","suggestion_body":"x"}]}
<!-- AI_REVIEW_JSON_END -->
<<<AI_REVIEW_RESULT:AUDIT_FINDINGS>>>
EOF
  AI_ADJUDICATION=independent STUB_ADJ_RESPONSE_FILE="${adj}" \
    run bash "${AUDIT}" --output-parent-dir "${parent}"
  [ "$status" -eq 0 ]
  local dir; dir="$(find "${parent}" -maxdepth 1 -mindepth 1 -type d)"
  grep -q "Adjudicated Report" "${dir}/report.md"
  grep -q "Keep this posture text." "${dir}/report.md"
  grep -q "Dismissed / Downgraded by adjudication" "${dir}/report.md"
  ! grep -q "preface text that should be dropped" "${dir}/report.md"
}

@test "audit: narrative extraction keeps report context before top-level adjudication sections" {
  local parent="${BATS_TEST_TMPDIR}/audits"
  mkdir -p "${parent}"
  local adj="${BATS_TEST_TMPDIR}/adjudicated-top-level-trailing.txt"
  cat >"${adj}" <<'EOF'
## Adjudicated Report
Keep this posture text.

## Dismissed by adjudication
- [LOW] src/other.py:2 — informational

<!-- AI_REVIEW_JSON_BEGIN -->
{"review_action":"COMMENT","summary":"adjudicated summary","comments":[{"path":"src/app.py","line":1,"side":"RIGHT","perspective":"security","severity":"HIGH","title":"Hardcoded key","description":"d","suggestion_kind":"reference","suggestion_language":"python","suggestion_body":"x"}]}
<!-- AI_REVIEW_JSON_END -->
<<<AI_REVIEW_RESULT:AUDIT_FINDINGS>>>
EOF
  AI_ADJUDICATION=independent STUB_ADJ_RESPONSE_FILE="${adj}" \
    run bash "${AUDIT}" --output-parent-dir "${parent}"
  [ "$status" -eq 0 ]
  local dir; dir="$(find "${parent}" -maxdepth 1 -mindepth 1 -type d)"
  grep -q "Keep this posture text." "${dir}/report.md"
  grep -q "Dismissed by adjudication" "${dir}/report.md"
}

@test "audit: narrative extraction does not re-anchor on trailing report notes headings" {
  local parent="${BATS_TEST_TMPDIR}/audits"
  mkdir -p "${parent}"
  local adj="${BATS_TEST_TMPDIR}/adjudicated-report-notes-tail.txt"
  cat >"${adj}" <<'EOF'
preface text that should be dropped

## Adjudicated Report
Keep this posture text.

## Findings
- [HIGH] src/app.py:1 — Hardcoded key

## Report notes
trailing notes should not become the extraction anchor

<!-- AI_REVIEW_JSON_BEGIN -->
{"review_action":"COMMENT","summary":"adjudicated summary","comments":[{"path":"src/app.py","line":1,"side":"RIGHT","perspective":"security","severity":"HIGH","title":"Hardcoded key","description":"d","suggestion_kind":"reference","suggestion_language":"python","suggestion_body":"x"}]}
<!-- AI_REVIEW_JSON_END -->
<<<AI_REVIEW_RESULT:AUDIT_FINDINGS>>>
EOF
  AI_ADJUDICATION=independent STUB_ADJ_RESPONSE_FILE="${adj}" \
    run bash "${AUDIT}" --output-parent-dir "${parent}"
  [ "$status" -eq 0 ]
  local dir; dir="$(find "${parent}" -maxdepth 1 -mindepth 1 -type d)"
  grep -q "Keep this posture text." "${dir}/report.md"
  grep -q "## Findings" "${dir}/report.md"
  ! grep -q "preface text that should be dropped" "${dir}/report.md"
}

@test "audit: narrative extraction does not re-anchor on trailing report summary" {
  local adj="${BATS_TEST_TMPDIR}/adjudicated-report-summary-tail.txt"
  cat >"${adj}" <<'EOF'
stale preface

## Adjudicated Report
Keep the final posture.

## Findings
- [HIGH] src/app.py:1 — Hardcoded key

## Report summary
One finding remains.

<!-- AI_REVIEW_JSON_BEGIN -->
{"review_action":"COMMENT","summary":"adjudicated summary","comments":[{"path":"src/app.py","line":1,"side":"RIGHT","perspective":"security","severity":"HIGH","title":"Hardcoded key","description":"d","suggestion_kind":"reference","suggestion_language":"python","suggestion_body":"x"}]}
<!-- AI_REVIEW_JSON_END -->
<<<AI_REVIEW_RESULT:AUDIT_FINDINGS>>>
EOF
  AI_ADJUDICATION=independent STUB_ADJ_RESPONSE_FILE="${adj}" \
    run bash "${AUDIT}" --output-parent-dir "${OUT_PARENT}"
  [ "$status" -eq 0 ]
  local dir; dir="$(find "${OUT_PARENT}" -maxdepth 1 -mindepth 1 -type d)"
  grep -q "Keep the final posture." "${dir}/report.md"
  grep -q "## Findings" "${dir}/report.md"
  grep -q "## Report summary" "${dir}/report.md"
  ! grep -q "stale preface" "${dir}/report.md"
}

@test "audit: narrative extraction falls back to first top-level heading when no report heading exists" {
  local parent="${BATS_TEST_TMPDIR}/audits"
  mkdir -p "${parent}"
  local adj="${BATS_TEST_TMPDIR}/adjudicated-no-report-heading.txt"
  cat >"${adj}" <<'EOF'
preface text that should be dropped

## Findings
- [HIGH] src/app.py:1 — Hardcoded key

## Dismissed by adjudication
- [LOW] src/other.py:2 — informational

<!-- AI_REVIEW_JSON_BEGIN -->
{"review_action":"COMMENT","summary":"adjudicated summary","comments":[{"path":"src/app.py","line":1,"side":"RIGHT","perspective":"security","severity":"HIGH","title":"Hardcoded key","description":"d","suggestion_kind":"reference","suggestion_language":"python","suggestion_body":"x"}]}
<!-- AI_REVIEW_JSON_END -->
<<<AI_REVIEW_RESULT:AUDIT_FINDINGS>>>
EOF
  AI_ADJUDICATION=independent STUB_ADJ_RESPONSE_FILE="${adj}" \
    run bash "${AUDIT}" --output-parent-dir "${parent}"
  [ "$status" -eq 0 ]
  local dir; dir="$(find "${parent}" -maxdepth 1 -mindepth 1 -type d)"
  grep -q "## Findings" "${dir}/report.md"
  grep -q "Dismissed by adjudication" "${dir}/report.md"
  ! grep -q "preface text that should be dropped" "${dir}/report.md"
}

@test "audit: narrative extraction skips stale preface headings before findings" {
  local parent="${BATS_TEST_TMPDIR}/audits"
  mkdir -p "${parent}"
  local adj="${BATS_TEST_TMPDIR}/adjudicated-preface-heading.txt"
  cat >"${adj}" <<'EOF'
## Context from previous run
stale context that should be dropped

## Findings
- [HIGH] src/app.py:1 — Hardcoded key

## Dismissed by adjudication
- [LOW] src/other.py:2 — informational

<!-- AI_REVIEW_JSON_BEGIN -->
{"review_action":"COMMENT","summary":"adjudicated summary","comments":[{"path":"src/app.py","line":1,"side":"RIGHT","perspective":"security","severity":"HIGH","title":"Hardcoded key","description":"d","suggestion_kind":"reference","suggestion_language":"python","suggestion_body":"x"}]}
<!-- AI_REVIEW_JSON_END -->
<<<AI_REVIEW_RESULT:AUDIT_FINDINGS>>>
EOF
  AI_ADJUDICATION=independent STUB_ADJ_RESPONSE_FILE="${adj}" \
    run bash "${AUDIT}" --output-parent-dir "${parent}"
  [ "$status" -eq 0 ]
  local dir; dir="$(find "${parent}" -maxdepth 1 -mindepth 1 -type d)"
  grep -q "## Findings" "${dir}/report.md"
  grep -q "Dismissed by adjudication" "${dir}/report.md"
  ! grep -q "Context from previous run" "${dir}/report.md"
  ! grep -q "stale context that should be dropped" "${dir}/report.md"
}

@test "audit: narrative extraction prefers the final top-level report section" {
  local parent="${BATS_TEST_TMPDIR}/audits"
  mkdir -p "${parent}"
  local adj="${BATS_TEST_TMPDIR}/adjudicated-multi-report.txt"
  cat >"${adj}" <<'EOF'
## Adjudicated Report
stale earlier report

## Adjudicated Report
final report narrative

<!-- AI_REVIEW_JSON_BEGIN -->
{"review_action":"COMMENT","summary":"adjudicated summary","comments":[{"path":"src/app.py","line":1,"side":"RIGHT","perspective":"security","severity":"HIGH","title":"Hardcoded key","description":"d","suggestion_kind":"reference","suggestion_language":"python","suggestion_body":"x"}]}
<!-- AI_REVIEW_JSON_END -->
<<<AI_REVIEW_RESULT:AUDIT_FINDINGS>>>
EOF
  AI_ADJUDICATION=independent STUB_ADJ_RESPONSE_FILE="${adj}" \
    run bash "${AUDIT}" --output-parent-dir "${parent}"
  [ "$status" -eq 0 ]
  local dir; dir="$(find "${parent}" -maxdepth 1 -mindepth 1 -type d)"
  grep -q "final report narrative" "${dir}/report.md"
  ! grep -q "stale earlier report" "${dir}/report.md"
}

@test "audit: narrative fallback keeps non-PR summaries containing 'different'" {
  local parent="${BATS_TEST_TMPDIR}/audits"
  mkdir -p "${parent}"
  cat >"${STUB_RESPONSE_FILE}" <<'EOF'
<!-- AI_REVIEW_JSON_BEGIN -->
{"review_action":"COMMENT","summary":"Different controls apply in this audit scope.","comments":[{"path":"src/app.py","line":1,"side":"RIGHT","perspective":"security","severity":"HIGH","title":"Hardcoded key","description":"d","suggestion_kind":"reference","suggestion_language":"python","suggestion_body":"x"}]}
<!-- AI_REVIEW_JSON_END -->
<<<AI_REVIEW_RESULT:AUDIT_FINDINGS>>>
EOF
  run bash "${AUDIT}" --output-parent-dir "${parent}"
  [ "$status" -eq 0 ]
  local dir; dir="$(find "${parent}" -maxdepth 1 -mindepth 1 -type d)"
  grep -q "Different controls apply in this audit scope." "${dir}/report.md"
}

@test "audit: a two-digit run number is parsed as base 10, not octal" {
  # 08 and 09 are invalid octal; without 10# the ninth run of a day crashes.
  local parent="${BATS_TEST_TMPDIR}/audits"
  local repo; repo="$(basename "$(git rev-parse --show-toplevel)")"
  mkdir -p "${parent}/${repo}-$(date +%Y%m%d)-08"
  run bash "${AUDIT}" --output-parent-dir "${parent}"
  [ "$status" -eq 0 ]
  [ -d "${parent}/${repo}-$(date +%Y%m%d)-09" ]
}

@test "audit: per-directory docs use __ for slashes and carry the findings" {
  local parent="${BATS_TEST_TMPDIR}/audits"
  mkdir -p "${parent}"
  bash "${AUDIT}" --output-parent-dir "${parent}" >/dev/null 2>&1
  local dir; dir="$(find "${parent}" -maxdepth 1 -mindepth 1 -type d)"
  [ -f "${dir}/src.md" ]
  grep -q '^#### ' "${dir}/src.md"
}

@test "audit: the grep convention lists only docs with findings" {
  local parent="${BATS_TEST_TMPDIR}/audits"
  mkdir -p "${parent}"
  bash "${AUDIT}" --output-parent-dir "${parent}" >/dev/null 2>&1
  local dir; dir="$(find "${parent}" -maxdepth 1 -mindepth 1 -type d)"
  # terraform/ has no finding in the stub response, so it must not match.
  run bash -c "cd '${dir}' && grep -rl '^#### ' . | sort"
  [[ "$output" != *"terraform"* ]]
}

@test "audit: the index carries the advisory disclaimer" {
  local parent="${BATS_TEST_TMPDIR}/audits"
  mkdir -p "${parent}"
  bash "${AUDIT}" --output-parent-dir "${parent}" >/dev/null 2>&1
  local dir; dir="$(find "${parent}" -maxdepth 1 -mindepth 1 -type d)"
  grep -q "Advisory, not exhaustive" "${dir}/_INDEX.md"
  grep -q "control IDs" "${dir}/_INDEX.md"
}

@test "audit: skipped-file reasons persist in coverage and index outputs" {
  printf 'head\x00\x01tail' >src/blob.bin
  git add src/blob.bin && git commit -qm blob
  local parent="${BATS_TEST_TMPDIR}/audits"
  mkdir -p "${parent}"
  bash "${AUDIT}" --output-parent-dir "${parent}" >/dev/null 2>&1
  local dir; dir="$(find "${parent}" -maxdepth 1 -mindepth 1 -type d)"
  grep -q '"path": "src/blob.bin"' "${dir}/coverage.json"
  grep -q '"reason": "binary"' "${dir}/coverage.json"
  grep -q '| `src/blob.bin` | binary |' "${dir}/_INDEX.md"
}

@test "audit: nothing is written into the audited repo when a bundle is produced" {
  local parent="${BATS_TEST_TMPDIR}/audits"
  mkdir -p "${parent}"
  local before; before="$(git status --porcelain; git ls-files)"
  bash "${AUDIT}" --output-parent-dir "${parent}" >/dev/null 2>&1
  [ "$(git status --porcelain; git ls-files)" = "${before}" ]
}

# ── endpoint / data path ────────────────────────────────────────────────────
# An audit sends the whole scope to the endpoint, not a diff, so an ignored
# provider setting is the worst failure this tool can have: the entire codebase
# to the wrong place, with nothing reported. configure_endpoint was missing
# entirely, so AI_REVIEW_PROVIDER was silently discarded.

@test "audit: the dry-run plan names the provider" {
  run bash "${AUDIT}" --dry-run
  [ "$status" -eq 0 ]
  [[ "$output" == *"Provider:"* ]]
}

@test "audit: the default provider is flagged as a PUBLIC endpoint" {
  run bash "${AUDIT}" --dry-run
  [ "$status" -eq 0 ]
  [[ "$output" == *"PUBLIC endpoint"* ]]
}

@test "audit: an in-boundary provider is not flagged as public" {
  AI_REVIEW_PROVIDER=bedrock AWS_REGION=us-east-1 run bash "${AUDIT}" --dry-run
  [ "$status" -eq 0 ]
  [[ "$output" == *"Provider:"*"bedrock"* ]]
  [[ "$output" != *"PUBLIC endpoint"* ]]
}

@test "audit: provider=bedrock without a region fails rather than using the public API" {
  # The engine must not quietly fall back to the public endpoint.
  run bash -c "AI_REVIEW_PROVIDER=bedrock bash '${AUDIT}' --output-parent-dir '${OUT_PARENT}' terraform/ 2>&1"
  [[ "$output" == *"requires AWS_REGION"* ]]
}

@test "audit: provider=azure without an endpoint is a config error" {
  run bash -c "AI_REVIEW_TOOL=codex AI_REVIEW_PROVIDER=azure bash '${AUDIT}' --output-parent-dir '${OUT_PARENT}' terraform/ 2>&1"
  [[ "$output" == *"provider=azure requires"* ]]
}

@test "audit: an unrecognized provider is rejected" {
  run bash -c "AI_REVIEW_PROVIDER=nonsense bash '${AUDIT}' --output-parent-dir '${OUT_PARENT}' terraform/ 2>&1"
  [[ "$output" == *"not a recognized value"* ]]
}

@test "audit: --dry-run needs no endpoint credentials" {
  # Endpoint validation runs after the dry-run gate, so someone can inspect the
  # plan — including where the code would go — before holding any credential.
  AI_REVIEW_PROVIDER=bedrock run bash "${AUDIT}" --dry-run
  [ "$status" -eq 0 ]
}

# ── a full stubbed run ──────────────────────────────────────────────────────

@test "audit: completes and reports the finding count" {
  run bash "${AUDIT}" --output-parent-dir "${OUT_PARENT}"
  [ "$status" -eq 0 ]
  [[ "$output" == *"Audit complete: 1 finding(s)"* ]]
}

@test "audit: --json-out writes the findings JSON outside the audited repo" {
  local out="${BATS_TEST_TMPDIR}/findings.json"
  run bash "${AUDIT}" --output-parent-dir "${OUT_PARENT}" --json-out "${out}"
  [ "$status" -eq 0 ]
  [ -s "${out}" ]
  grep -q '"review_action"' "${out}"
}

@test "audit: --json-only prints only the JSON" {
  run bash "${AUDIT}" --json-only
  [ "$status" -eq 0 ]
  [[ "$output" == *'"review_action"'* ]]
  [[ "$output" != *"Codebase Audit Report"* ]]
}

@test "audit: --json-only with output parent writes no report bundle" {
  local parent="${BATS_TEST_TMPDIR}/audits-json-only"
  mkdir -p "${parent}"
  run bash "${AUDIT}" --json-only --output-parent-dir "${parent}"
  [ "$status" -eq 0 ]
  [[ "$output" == *'"review_action"'* ]]
  [ "$(find "${parent}" -maxdepth 1 -mindepth 1 -type d | wc -l | tr -d ' ')" -eq 0 ]
}

@test "audit: writes nothing into the audited repo" {
  local before after
  before="$(git status --porcelain; git ls-files)"
  run bash "${AUDIT}" --output-parent-dir "${OUT_PARENT}"
  [ "$status" -eq 0 ]
  after="$(git status --porcelain; git ls-files)"
  [ "${before}" = "${after}" ]
}

@test "audit: a missing result marker fails rather than reporting clean" {
  cat >"${STUB_RESPONSE_FILE}" <<'EOF'
## Codebase Audit Report
no marker here
EOF
  run bash "${AUDIT}" --output-parent-dir "${OUT_PARENT}"
  [ "$status" -eq 1 ]
}

@test "audit: findings but no JSON block fails rather than reporting clean" {
  cat >"${STUB_RESPONSE_FILE}" <<'EOF'
## Codebase Audit Report
<<<AI_REVIEW_RESULT:AUDIT_FINDINGS>>>
EOF
  run bash "${AUDIT}" --output-parent-dir "${OUT_PARENT}"
  [ "$status" -eq 1 ]
}

@test "audit: malformed first-pass JSON fails rather than reporting clean" {
  cat >"${STUB_RESPONSE_FILE}" <<'EOF'
<!-- AI_REVIEW_JSON_BEGIN -->
{"review_action":"COMMENT","summary":"s","comments":[{"path":"src/app.py","line":1,]}
<!-- AI_REVIEW_JSON_END -->
<<<AI_REVIEW_RESULT:AUDIT_FINDINGS>>>
EOF
  run bash "${AUDIT}" --json-only
  [ "$status" -eq 1 ]
  [[ "$output" == *"parseable findings JSON block in the AI response, or it violated the output contract"* ]]
}

@test "audit: rejects a marker that contradicts the JSON action" {
  write_audit_response "${STUB_RESPONSE_FILE}" AUDIT_CLEAN COMMENT '[{"path":"src/app.py","line":1,"severity":"HIGH","title":"Secret"}]'
  run bash "${AUDIT}" --json-only
  [ "$status" -eq 1 ]
  [[ "$output" == *"contract"* ]]
}

@test "audit: rejects clean with findings and findings with no comments" {
  local marker action comments
  for marker in AUDIT_CLEAN AUDIT_FINDINGS; do
    if [[ "${marker}" == AUDIT_CLEAN ]]; then
      action=APPROVE
      comments='[{"path":"src/app.py","line":1,"severity":"HIGH","title":"Secret"}]'
    else
      action=COMMENT
      comments='[]'
    fi
    write_audit_response "${STUB_RESPONSE_FILE}" "${marker}" "${action}" "${comments}"
    run bash "${AUDIT}" --json-only
    [ "$status" -eq 1 ]
    [[ "$output" == *"contract"* ]]
  done
}

@test "audit: single-call rejects an invalid marker after a valid marker" {
  write_audit_response "${STUB_RESPONSE_FILE}" AUDIT_CLEAN APPROVE '[]'
  printf '%s\n' '<<<AI_REVIEW_RESULT:INVALID>>>' >>"${STUB_RESPONSE_FILE}"
  run bash "${AUDIT}" --json-only
  [ "$status" -eq 1 ]
  [[ "$output" == *"No AUDIT_CLEAN|AUDIT_FINDINGS result marker"* ]]
}

@test "audit: single-call trailing-marker trick fails closed after valid first-pass pair" {
  write_audit_response "${STUB_RESPONSE_FILE}" AUDIT_FINDINGS COMMENT '[{"path":"src/app.py","line":1,"side":"RIGHT","perspective":"security","severity":"HIGH","title":"Secret","description":"d","suggestion_kind":"reference","suggestion_language":"python","suggestion_body":"x"}]'
  printf '%s\n' '<<<AI_REVIEW_RESULT:AUDIT_CLEAN>>>' >>"${STUB_RESPONSE_FILE}"
  run bash "${AUDIT}" --json-only
  [ "$status" -eq 1 ]
  [[ "$output" == *"parseable findings JSON block in the AI response, or it violated the output contract"* ]]
  [[ "$output" != *'"review_action":"APPROVE"'* ]]
}

@test "audit: single-call rejects an unterminated trailing marker" {
  write_audit_response "${STUB_RESPONSE_FILE}" AUDIT_CLEAN APPROVE '[]'
  printf '%s\n' '<<<AI_REVIEW_RESULT:AUDIT_FINDINGS' >>"${STUB_RESPONSE_FILE}"
  run bash "${AUDIT}" --json-only
  [ "$status" -eq 1 ]
  [[ "$output" == *"No AUDIT_CLEAN|AUDIT_FINDINGS result marker"* ]]
}

@test "audit: single-call rejects missing final marker after JSON" {
  cat >"${STUB_RESPONSE_FILE}" <<'EOF'
<<<AI_REVIEW_RESULT:AUDIT_FINDINGS>>>
<!-- AI_REVIEW_JSON_BEGIN -->
{"review_action":"COMMENT","summary":"s","comments":[{"path":"src/app.py","line":1,"side":"RIGHT","perspective":"security","severity":"HIGH","title":"Secret","description":"d","suggestion_kind":"reference","suggestion_language":"python","suggestion_body":"x"}]}
<!-- AI_REVIEW_JSON_END -->
EOF
  run bash "${AUDIT}" --json-only
  [ "$status" -eq 1 ]
  [[ "$output" == *"parseable findings JSON block in the AI response, or it violated the output contract"* ]]
}

@test "audit: single-call rejects marker after first JSON block only" {
  cat >"${STUB_RESPONSE_FILE}" <<'EOF'
<!-- AI_REVIEW_JSON_BEGIN -->
{"review_action":"COMMENT","summary":"first","comments":[{"path":"src/app.py","line":1,"side":"RIGHT","perspective":"security","severity":"HIGH","title":"First","description":"d","suggestion_kind":"reference","suggestion_language":"python","suggestion_body":"x"}]}
<!-- AI_REVIEW_JSON_END -->
<<<AI_REVIEW_RESULT:AUDIT_FINDINGS>>>
<!-- AI_REVIEW_JSON_BEGIN -->
{"review_action":"COMMENT","summary":"second","comments":[{"path":"src/app.py","line":2,"side":"RIGHT","perspective":"security","severity":"HIGH","title":"Second","description":"d","suggestion_kind":"reference","suggestion_language":"python","suggestion_body":"x"}]}
<!-- AI_REVIEW_JSON_END -->
EOF
  run bash "${AUDIT}" --json-only
  [ "$status" -eq 1 ]
  [[ "$output" == *"parseable findings JSON block in the AI response, or it violated the output contract"* ]]
}

@test "audit: fan-out rejects a batch with contradictory marker and JSON" {
  write_audit_response "${STUB_RESPONSE_FILE}" AUDIT_CLEAN COMMENT '[{"path":"src/app.py","line":1,"severity":"HIGH","title":"Secret"}]'
  AI_REVIEW_BATCH_MIN_FILES=1 run bash "${AUDIT}" --json-only --jobs 2
  [ "$status" -eq 1 ]
  [[ "$output" == *"Fan-out did not audit every batch"* ]]
}

@test "audit: fan-out rejects a batch with an invalid trailing marker" {
  write_audit_response "${STUB_RESPONSE_FILE}" AUDIT_CLEAN APPROVE '[]'
  printf '%s\n' '<<<AI_REVIEW_RESULT:INVALID>VALUE>>>' >>"${STUB_RESPONSE_FILE}"
  AI_REVIEW_BATCH_MIN_FILES=1 run bash "${AUDIT}" --json-only --jobs 2
  [ "$status" -eq 1 ]
  [[ "$output" == *"Fan-out did not audit every batch"* ]]
}

@test "audit: fan-out rejects a batch with an unterminated trailing marker" {
  write_audit_response "${STUB_RESPONSE_FILE}" AUDIT_CLEAN APPROVE '[]'
  printf '%s\n' '<<<AI_REVIEW_RESULT:AUDIT_FINDINGS' >>"${STUB_RESPONSE_FILE}"
  AI_REVIEW_BATCH_MIN_FILES=1 run bash "${AUDIT}" --json-only --jobs 2
  [ "$status" -eq 1 ]
  [[ "$output" == *"Fan-out did not audit every batch"* ]]
}

@test "audit: fan-out rejects a batch with no final marker after JSON" {
  cat >"${STUB_RESPONSE_FILE}" <<'EOF'
<<<AI_REVIEW_RESULT:AUDIT_FINDINGS>>>
<!-- AI_REVIEW_JSON_BEGIN -->
{"review_action":"COMMENT","summary":"s","comments":[{"path":"src/app.py","line":1,"side":"RIGHT","perspective":"security","severity":"HIGH","title":"Secret","description":"d","suggestion_kind":"reference","suggestion_language":"python","suggestion_body":"x"}]}
<!-- AI_REVIEW_JSON_END -->
EOF
  AI_REVIEW_BATCH_MIN_FILES=1 run bash "${AUDIT}" --json-only --jobs 2
  [ "$status" -eq 1 ]
  [[ "$output" == *"Fan-out did not audit every batch"* ]]
}

@test "audit: fan-out rejects marker after first JSON block only" {
  cat >"${STUB_RESPONSE_FILE}" <<'EOF'
<!-- AI_REVIEW_JSON_BEGIN -->
{"review_action":"COMMENT","summary":"first","comments":[{"path":"src/app.py","line":1,"side":"RIGHT","perspective":"security","severity":"HIGH","title":"First","description":"d","suggestion_kind":"reference","suggestion_language":"python","suggestion_body":"x"}]}
<!-- AI_REVIEW_JSON_END -->
<<<AI_REVIEW_RESULT:AUDIT_FINDINGS>>>
<!-- AI_REVIEW_JSON_BEGIN -->
{"review_action":"COMMENT","summary":"second","comments":[{"path":"src/app.py","line":2,"side":"RIGHT","perspective":"security","severity":"HIGH","title":"Second","description":"d","suggestion_kind":"reference","suggestion_language":"python","suggestion_body":"x"}]}
<!-- AI_REVIEW_JSON_END -->
EOF
  AI_REVIEW_BATCH_MIN_FILES=1 run bash "${AUDIT}" --json-only --jobs 2
  [ "$status" -eq 1 ]
  [[ "$output" == *"Fan-out did not audit every batch"* ]]
}

@test "audit: an AI CLI failure is a runtime error" {
  STUB_EXIT=9 run bash "${AUDIT}" --output-parent-dir "${OUT_PARENT}"
  [ "$status" -eq 1 ]
}

# ── adjudication on the audit ───────────────────────────────────────────────
# Off by default, turned on with AI_ADJUDICATION, forced off with
# --no-adjudicate. The audit had no coverage of any of it, and the docs now
# tell people the cost shape — so the cost shape is asserted.

@test "audit: adjudication is off by default and costs no extra call" {
  run bash "${AUDIT}" --dry-run
  [[ "$output" == *"Adjudication:   off"* ]]
  [[ "$output" != *"+ 1 adjudication"* ]]
}

@test "audit: AI_ADJUDICATION=independent adds exactly one call" {
  # The doc promises "+1 no matter how many batches" — that is the whole
  # reason it is a reasonable trade for a report someone else reads.
  AI_ADJUDICATION=independent run bash "${AUDIT}" --dry-run
  [[ "$output" == *"Adjudication:   independent"* ]]
  [[ "$output" == *"+ 1 adjudication"* ]]
}

@test "audit: AI_ADJUDICATION=self adds no extra call" {
  AI_ADJUDICATION=self run bash "${AUDIT}" --dry-run
  [[ "$output" == *"Adjudication:   self"* ]]
  [[ "$output" != *"+ 1 adjudication"* ]]
}

@test "audit: --no-adjudicate overrides AI_ADJUDICATION from the environment" {
  # The only thing the flag is still for, now that off is the default.
  AI_ADJUDICATION=independent run bash "${AUDIT}" --dry-run --no-adjudicate
  [[ "$output" == *"Adjudication:   off"* ]]
  [[ "$output" != *"+ 1 adjudication"* ]]
}

@test "audit: independent adjudication accepts a safe clean revision and updates action" {
  local adj="${BATS_TEST_TMPDIR}/adjudicated-clean.txt"
  write_audit_response "${adj}" AUDIT_CLEAN APPROVE '[]'
  STUB_ADJ_RESPONSE_FILE="${adj}" AI_ADJUDICATION=independent \
    run --separate-stderr bash "${AUDIT}" --json-only
  [ "$status" -eq 0 ]
  [[ "$stderr" != *"keeping the first-pass findings"* ]]
  echo "$output" | python3 -c 'import json,sys; d=json.loads(sys.stdin.read()); assert d["review_action"]=="APPROVE" and d["comments"]==[]'
}

@test "audit: independent adjudication keeps first-pass findings on invalid revision" {
  local adj="${BATS_TEST_TMPDIR}/adjudicated-invalid.txt"
  cat >"${adj}" <<'EOF'
<<<AI_REVIEW_RESULT:AUDIT_FINDINGS>>>
EOF
  STUB_ADJ_RESPONSE_FILE="${adj}" AI_ADJUDICATION=independent \
    run --separate-stderr bash "${AUDIT}" --json-only
  [ "$status" -eq 0 ]
  [[ "$stderr" == *"keeping the first-pass findings"* ]]
  echo "$output" | python3 -c 'import json,sys; d=json.loads(sys.stdin.read()); assert d["review_action"]=="COMMENT"; assert len(d["comments"])==1 and d["comments"][0]["title"]=="Hardcoded key"'
}

@test "audit: independent adjudication cannot introduce a new finding" {
  local adj="${BATS_TEST_TMPDIR}/adjudicated.txt"
  write_audit_response "${adj}" AUDIT_FINDINGS COMMENT '[{"path":"src/app.py","line":1,"side":"RIGHT","perspective":"security","severity":"LOW","title":"New finding"}]'
  STUB_ADJ_RESPONSE_FILE="${adj}" AI_ADJUDICATION=independent \
    run --separate-stderr bash "${AUDIT}" --json-only
  [ "$status" -eq 0 ]
  [[ "$stderr" == *"keeping the first-pass findings"* ]]
  echo "$output" | python3 -c 'import json,sys; d=json.loads(sys.stdin.read()); assert len(d["comments"])==1 and d["comments"][0]["title"]=="Hardcoded key"'
}

@test "audit: independent adjudication cannot raise a finding's severity" {
  local adj="${BATS_TEST_TMPDIR}/adjudicated.txt"
  write_audit_response "${STUB_RESPONSE_FILE}" AUDIT_FINDINGS COMMENT '[{"path":"src/app.py","line":1,"side":"RIGHT","perspective":"security","severity":"LOW","title":"Hardcoded key"}]'
  write_audit_response "${adj}" AUDIT_FINDINGS COMMENT '[{"path":"src/app.py","line":1,"side":"RIGHT","perspective":"security","severity":"HIGH","title":"Hardcoded key"}]'
  STUB_ADJ_RESPONSE_FILE="${adj}" AI_ADJUDICATION=independent \
    run --separate-stderr bash "${AUDIT}" --json-only
  [ "$status" -eq 0 ]
  [[ "$stderr" == *"keeping the first-pass findings"* ]]
  echo "$output" | python3 -c 'import json,sys; d=json.loads(sys.stdin.read()); assert len(d["comments"])==1 and d["comments"][0]["severity"]=="LOW"'
}

@test "audit: fan-out independent adjudication includes the parent scope file list" {
  export STUB_PROMPT_LOG="${BATS_TEST_TMPDIR}/prompt.log"
  AI_REVIEW_BATCH_MIN_FILES=1 AI_ADJUDICATION=independent \
    run bash "${AUDIT}" --json-only --jobs 2
  [ "$status" -eq 0 ]
  grep -q "codebase-audit scope (not a PR diff)" "${STUB_PROMPT_LOG}"
  grep -q "Scope files for this audit run:" "${STUB_PROMPT_LOG}"
  grep -q "src/app.py" "${STUB_PROMPT_LOG}"
  grep -q "terraform/rds.tf" "${STUB_PROMPT_LOG}"
}

# ── doctor: the AI CLI row and endpoint warnings ────────────────────────────
# doctor exists to name every missing piece in one pass. Two ways it failed
# that for copilot: it printed the Claude package as the install hint for any
# tool, and it threw away warnings configure_endpoint emitted on the success
# path — so copilot with no GitHub token at all showed a clean "endpoint ok".

@test "doctor: names the CLI package for the tool actually selected" {
  # The hint only prints when the CLI is absent, and setup() puts the stubs on
  # PATH — so strip it, the way the existing not-on-PATH test does.
  PATH="/usr/bin:/bin" AI_REVIEW_TOOL=copilot run bash "${AUDIT}" --doctor
  [[ "$output" == *"@github/copilot"* ]]
  [[ "$output" != *"@anthropic-ai/claude-code"* ]]

  PATH="/usr/bin:/bin" AI_REVIEW_TOOL=codex run bash "${AUDIT}" --doctor
  [[ "$output" == *"@openai/codex"* ]]
  [[ "$output" != *"@anthropic-ai/claude-code"* ]]

  PATH="/usr/bin:/bin" AI_REVIEW_TOOL=claude run bash "${AUDIT}" --doctor
  [[ "$output" == *"@anthropic-ai/claude-code"* ]]
}

@test "doctor: surfaces the copilot host-auth warning under the ok row" {
  # copilot never hard-fails on a missing credential, so the warning is the
  # only signal there is. Swallowing it made "ok" a claim doctor could not back.
  run env -u GITHUB_TOKEN -u GH_TOKEN -u COPILOT_GITHUB_TOKEN \
    AI_REVIEW_TOOL=copilot bash "${AUDIT}" --doctor
  [[ "$output" == *"already be authenticated on this host"* ]]
}

@test "doctor: no spurious warning once a token is present" {
  GITHUB_TOKEN=ghs_fake AI_REVIEW_TOOL=copilot run bash "${AUDIT}" --doctor
  [[ "$output" != *"already be authenticated on this host"* ]]
}

@test "doctor: the endpoint audit line is not echoed as a warning" {
  # configure_endpoint always prints "Endpoint: tool=... provider=..." on
  # success; that is the row's own content, not a problem to report.
  AI_REVIEW_TOOL=claude ANTHROPIC_API_KEY=sk-test run bash "${AUDIT}" --doctor
  [[ "$output" != *"Endpoint: tool=claude"* ]]
}

@test "audit: warns when CI is set" {
  CI=true run bash "${AUDIT}" --list-files
  [ "$status" -eq 0 ]
  [[ "$output" == *"ad-hoc local tool"* ]]
}

@test "audit: the prompt carries the audit rubric and the scope, not a diff" {
  export STUB_PROMPT_LOG="${BATS_TEST_TMPDIR}/prompt.log"
  run bash "${AUDIT}" --output-parent-dir "${OUT_PARENT}" terraform/
  [ "$status" -eq 0 ]
  grep -q "CODEBASE-AUDIT INSTRUCTIONS" "${STUB_PROMPT_LOG}"
  grep -q "AUDIT SCOPE" "${STUB_PROMPT_LOG}"
  grep -q "terraform/rds.tf" "${STUB_PROMPT_LOG}"
}

@test "audit: the compliance perspective is included when IaC is in scope" {
  export STUB_PROMPT_LOG="${BATS_TEST_TMPDIR}/prompt.log"
  run bash "${AUDIT}" --output-parent-dir "${OUT_PARENT}" terraform/
  [ "$status" -eq 0 ]
  grep -q "COMPLIANCE PERSPECTIVE" "${STUB_PROMPT_LOG}"
}

@test "audit: the compliance perspective is included for tf.json scope" {
  printf '{ "resource": { "aws_s3_bucket": { "x": {} } } }\n' >terraform/stack.tf.json
  git add terraform/stack.tf.json && git commit -qm tfjson
  export STUB_PROMPT_LOG="${BATS_TEST_TMPDIR}/prompt.log"
  run bash "${AUDIT}" --output-parent-dir "${OUT_PARENT}" terraform/stack.tf.json
  [ "$status" -eq 0 ]
  grep -q "COMPLIANCE PERSPECTIVE" "${STUB_PROMPT_LOG}"
}

@test "audit: the compliance perspective is included for Pulumi stack files" {
  printf 'name: stack\nruntime: python\n' >terraform/Pulumi.dev.yaml
  git add terraform/Pulumi.dev.yaml && git commit -qm pulumi
  export STUB_PROMPT_LOG="${BATS_TEST_TMPDIR}/prompt.log"
  run bash "${AUDIT}" --output-parent-dir "${OUT_PARENT}" terraform/Pulumi.dev.yaml
  [ "$status" -eq 0 ]
  grep -q "COMPLIANCE PERSPECTIVE" "${STUB_PROMPT_LOG}"
}

@test "audit: the compliance perspective is included for Ansible role yaml" {
  mkdir -p ops/roles/web/tasks
  printf -- '- name: test\n  debug:\n    msg: ok\n' >ops/roles/web/tasks/main.yml
  git add ops/roles/web/tasks/main.yml && git commit -qm ansible
  export STUB_PROMPT_LOG="${BATS_TEST_TMPDIR}/prompt.log"
  run bash "${AUDIT}" --output-parent-dir "${OUT_PARENT}" ops/roles/web/tasks/main.yml
  [ "$status" -eq 0 ]
  grep -q "COMPLIANCE PERSPECTIVE" "${STUB_PROMPT_LOG}"
}

@test "audit: the compliance perspective is included for Helm templates path" {
  mkdir -p helm/templates
  printf '# template\n' >helm/templates/service.yaml
  git add helm/templates/service.yaml && git commit -qm helm
  export STUB_PROMPT_LOG="${BATS_TEST_TMPDIR}/prompt.log"
  run bash "${AUDIT}" --output-parent-dir "${OUT_PARENT}" helm/templates/service.yaml
  [ "$status" -eq 0 ]
  grep -q "COMPLIANCE PERSPECTIVE" "${STUB_PROMPT_LOG}"
}

@test "audit: the compliance perspective is included for cdk app paired with cdk.json" {
  mkdir -p infra
  printf '{\"app\":\"npx cdk synth\"}\n' >infra/cdk.json
  printf 'console.log(\"cdk\");\n' >infra/app.ts
  git add infra/cdk.json infra/app.ts && git commit -qm cdk
  export STUB_PROMPT_LOG="${BATS_TEST_TMPDIR}/prompt.log"
  run bash "${AUDIT}" --output-parent-dir "${OUT_PARENT}" infra/cdk.json infra/app.ts
  [ "$status" -eq 0 ]
  grep -q "COMPLIANCE PERSPECTIVE" "${STUB_PROMPT_LOG}"
}

@test "audit: the compliance perspective is included for cdk.json alone" {
  mkdir -p infra
  printf '{\"app\":\"npx cdk synth\"}\n' >infra/cdk.json
  git add infra/cdk.json && git commit -qm cdk-json
  export STUB_PROMPT_LOG="${BATS_TEST_TMPDIR}/prompt.log"
  run bash "${AUDIT}" --output-parent-dir "${OUT_PARENT}" infra/cdk.json
  [ "$status" -eq 0 ]
  grep -q "COMPLIANCE PERSPECTIVE" "${STUB_PROMPT_LOG}"
}

@test "audit: the compliance perspective is omitted when no IaC is in scope" {
  export STUB_PROMPT_LOG="${BATS_TEST_TMPDIR}/prompt.log"
  run bash "${AUDIT}" --output-parent-dir "${OUT_PARENT}" src/
  [ "$status" -eq 0 ]
  ! grep -q "COMPLIANCE PERSPECTIVE" "${STUB_PROMPT_LOG}"
}
