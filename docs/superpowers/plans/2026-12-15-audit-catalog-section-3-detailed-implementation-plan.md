# Section 3 Copilot Instructions & Sync Detailed Audit Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Audit the fixed ten Priority-3 Copilot instruction and sync-workflow files across all eight required dimensions, make only evidence-backed remediations, and close every decision with reproducible evidence.

**Architecture:** Work serially through four gates: establish the evidence baseline, finish the five base surfaces, finish the four profile surfaces, then finish the sync workflow and cross-file closure. A single 80-row CSV is the source of truth. Every source-plan gate name, decision/status rule, validation phase, and fail-closed condition remains unchanged.

**Tech Stack:** Markdown instruction files, GitHub Actions YAML, Python 3 standard library, `pytest`, Bash, and `tests/lint_workflow_shell.sh`.

**Spec:** `docs/superpowers/plans/2026-12-09-audit-catalog-section-3-all-dimensions-plan.md` and frozen identical snapshot `.superpowers/sdd/2026-12-09-audit-catalog-section-3-all-dimensions/plan-snapshot-cycle13.md` (SHA-256 `3eec4afc7cd9ba90bd06db0531425b5b546595cdeb67ffb323fc4f060cc9e1a8`). These source documents implement the Priority-3 entries in `AUDIT-CATALOG.md` and supersede the less-detailed baseline in `docs/superpowers/plans/2026-12-08-audit-catalog-section-3-plan.md`.

## Global Constraints

- Product-file scope is locked to the ten paths in **Fixed File Scope**. Do not add another product file.
- Supporting source edits outside those ten files are limited to the five directly related Python test files listed below.
- Evidence artifacts are limited to `evidence-matrix.csv`, `validation-log.md`, and `final-summary.md` under the source audit directory.
- Audit all eight dimensions for every scoped file. Do not use `N/A` without an explicit line-cited rationale.
- `decision=no-change` is valid only after all eight dimensions are evidenced and applicable validations pass.
- For every contract-affecting remediation, add positive and negative tests before the product edit, run them fail-first, and run them again after the edit.
- Preserve sync trust boundaries: pull-request-gated updates, least privilege, and no direct default-branch writes.
- Preserve `ACW_REF`: default `main`, optional 40-character SHA override, and no tag guidance. (This plan file sets ACW_REF to main because the PR is the gate for this plan, not a pinned SHA.)
- Preserve source execution order: baseline before base; base before profiles; profiles before workflow; all slices before final closure.
- Do not approve a no-change decision from an isolated layer: review the adjacent scoped base/profile/workflow layer first.
- Give direct line citations and test output precedence over inference; weak or conflicting evidence is blocked.
- Do not use destructive Git commands, rewrite history, overwrite pre-existing evidence, or edit unrelated files.
- A failed command, missing citation, invalid row, stale decision, test collection error, or unresolved assumption fails closed as `decision=change,status=blocked`.

## Review Focus

- Ambiguous actor, timing, or constraint wording: Tasks 7-11 and 13-16 must either cite clear wording or pin the contract with positive and negative tests.
- Compliance citation drift or revision mismatch: Tasks 13-16 must map every profile claim to its exact base/profile context and citation.
- Permission, token, branch, or PR-gate regression: Task 18 must prove the workflow remains least-privilege and PR-gated.
- Missing-profile, PR-creation, stale-overlay, or other failure-path regression: Task 18 must test safe behavior and observable failure.
- Cross-file terminology, layering, or pin-hygiene drift: Tasks 19-21 must reconcile all ten files before approval.

---

## Fixed File Scope

1. `copilot-instructions/README.md`
2. `copilot-instructions/base/instructions/ai-review-auth.instructions.md`
3. `copilot-instructions/base/instructions/ai-review-iac.instructions.md`
4. `copilot-instructions/base/instructions/ai-review-scripts.instructions.md`
5. `copilot-instructions/base/instructions/ai-review-security.instructions.md`
6. `copilot-instructions/profiles/baseline/README.md`
7. `copilot-instructions/profiles/cms-ars-5.1/instructions/ai-review-auth-additions.instructions.md`
8. `copilot-instructions/profiles/cms-ars-5.1/instructions/ai-review-iac-additions.instructions.md`
9. `copilot-instructions/profiles/cms-ars-5.1/instructions/ai-review-security-additions.instructions.md`
10. `examples/workflows/copilot-instructions-sync.yml`

## Directly Related Test Scope

- `tests/python/test_floor_is_framework_neutral.py`
- `tests/python/test_profile_naming.py`
- `tests/python/test_pin_hygiene.py`
- `tests/python/test_doc_links.py`
- `tests/python/test_example_workflows.py`

## Artifact Map

- Create or resume: `.superpowers/sdd/2026-12-09-audit-catalog-section-3-all-dimensions/evidence-matrix.csv` — authoritative 80-row evidence and gate state.
- Create or resume: `.superpowers/sdd/2026-12-09-audit-catalog-section-3-all-dimensions/validation-log.md` — append-only command output with phase labels.
- Create at final closure: `.superpowers/sdd/2026-12-09-audit-catalog-section-3-all-dimensions/final-summary.md` — per-file final outcomes and residual risk.
- Modify only when a finding requires it: the ten scoped product files and five directly related tests.

## Required Audit Dimensions

1. `security and abuse resistance`
2. `policy/compliance correctness and citation integrity`
3. `instruction clarity/ambiguity and operator misuse risk`
4. `sync workflow trust boundaries and least privilege`
5. `failure handling and resilience paths`
6. `test adequacy (positive + negative cases)`
7. `maintainability/consistency/readability for long-term updates`
8. `supply-chain/pin hygiene implications within scoped files`

For dimensions that are not the file's primary concern, record why the existing text or workflow does not create that risk; do not leave the criterion or citations blank.

## Deterministic Evidence Contract

### Matrix schema

The matrix must use RFC 4180 CSV, UTF-8, a header row, comma delimiters, and double-quote escaping. It must contain exactly 80 unique (`file`,`dimension`) rows and exactly these columns, in this order:

`file`, `dimension`, `criterion`, `line_citations`, `risk_level`, `risk_if_wrong`, `decision`, `status`, `test_nodes`, `gate_history`, `evidence_for_no_change`, `evidence_for_change`, `invalid_assumption`, `replacement_assumption`

- `line_citations` and `test_nodes` are minified JSON string arrays.
- `risk_level` is exactly `high`, `medium`, or `low`; sort `high>medium>low`, then trust-boundary/compliance/blocker risk before readability risk. Never sort by `risk_if_wrong`.
- `decision` is exactly `no-change` or `change`.
- `status` is exactly `candidate`, `remediation-pending`, `approved`, `remediated`, or `blocked`.
- `evidence_for_no_change` and `evidence_for_change` are line-cited strings; use literal `none-found` only when that side has no evidence.
- `invalid_assumption` is the exact disproved assumption, or literal `none`.
- `replacement_assumption` is the evidence-backed replacement, or literal `none` if and only if `invalid_assumption=none`.

### Decision/status mapping

- `decision=no-change,status=candidate`: all eight dimensions are evidenced, no unmitigated risk is known, and final closure has not run.
- `decision=change,status=remediation-pending`: an evidence-backed edit is required and targeted validation has not passed.
- `decision=no-change,status=approved`: every final closure gate passed without a product edit.
- `decision=change,status=remediated`: the required remediation and every applicable gate passed.
- `decision=change,status=blocked`: evidence, assumptions, or validation remain unresolved.
- No other pair is valid. All eight rows for one file must carry the same current pair at each decision/completion handoff.

### Per-file aggregation

1. Any blocked row makes the file `decision=change,status=blocked`.
2. Eight `no-change/candidate` rows make the file `no-change/candidate` until final closure, then `no-change/approved`.
3. If any row requires change and every change row is remediated, the file is `change/remediated`.
4. Otherwise the file is `change/remediation-pending`.
5. At every completion/final gate, all eight rows must share the same latest gate/result pair. A mismatch blocks the file.

### Gate history

`gate_history` is a one-line minified JSON array. Every object uses key order `gate`, `result`, `evidence`; `result` is `pass`, `fail`, or `blocked`; `evidence` is a non-empty array.

The exact final order is:

1. `task1-decision`
2. `task1-completion`
3. the applicable `task2-decision`, `task3-decision`, or `task4-decision`
4. the matching `task2-completion`, `task3-completion`, or `task4-completion`
5. `task5-cross-file-consistency`
6. `task5-final-validation`
7. `task5-final-decision`
8. `task5-final-closure`

Before final closure, `gate_history` may only be a strict prefix of that sequence.

- Decision gates: `candidate` and `remediation-pending` map to `pass`; `blocked` maps to `blocked`.
- Slice completion gates: `candidate` and `remediated` map to `pass`; `blocked` maps to `blocked`; unresolved required validation maps to `fail` and leaves the file pending or blocked.
- Final decision: `approved` and `remediated` map to `pass`; `blocked` maps to `blocked`.
- Final closure: `pass` requires a prior final-decision pass and evidence `commit:<sha>` or `no-op`.

### Retry and reopen protocol for Tasks 19-20

If Task 19 or Task 20 detects a mismatch, recurrence, or failed validation:

1. Identify affected files and their owning task (`Task 7-11`, `Task 13-16`, or `Task 18`).
2. For each affected row, remove only the trailing Task 5 gate objects from `gate_history` (from the first failing Task 5 gate onward) so history returns to the last passing owning completion gate.
3. Set affected rows to `decision=change,status=blocked` with blocker evidence.
4. Return to the owning task and rerun that task's decision, fail-first, remediation, validation, and completion steps.
5. Re-run Task 19 and Task 20 and append Task 5 gates again in order.

Never append out-of-order or duplicate gate keys; retries replace the failed suffix and preserve the required gate sequence.

### Evidence gate for checked audit steps

A checkbox in Tasks 4-21 may be checked only when:

1. Every affected file has eight complete rows and every required column is populated.
2. The decision/status pair is valid and matches the evidence.
3. A change path has positive and negative fail-first evidence before the product edit and passing evidence after it.
4. The applicable gate is appended in exact order with reproducible evidence.
5. Command output is appended to `validation-log.md` under exactly one phase: `baseline-pre-edit`, `fail-first-pre-change`, or `post-change-pass`.
6. No affected file is blocked.

## Dependency and Handoff Order

`Task 1 → Task 2 → Task 3 → Task 4 → Task 5 → Task 6 → Tasks 7-11 (serial) → Task 12 → Tasks 13-16 (serial) → Task 17 → Task 18 → Task 19 → Task 20 → Task 21`

Do not begin a task until its predecessor's completion gate passes. Do not parallelize tasks that update the matrix.

## Validation Logging Pattern

For every command, append a heading and output to the project-local log. Preserve the command's exit status:

```bash
LOG=.superpowers/sdd/2026-12-09-audit-catalog-section-3-all-dimensions/validation-log.md
printf '\n## <phase>: <task-and-command-label>\n\n~~~text\n' | tee -a "$LOG"
<command> 2>&1 | tee -a "$LOG"
rc=${PIPESTATUS[0]}
printf '\n~~~\nexit_code=%s\n' "$rc" | tee -a "$LOG"
test "$rc" -eq <expected-code>
```

Use expected code `0` for passing validations and `1` for an intentional fail-first pytest run. Any other code, collection error, or failure unrelated to the intended assertion is a blocker.

### Task 1: Verify source identity and clean scoped inputs

**Files:**
- Verify: `docs/superpowers/plans/2026-12-09-audit-catalog-section-3-all-dimensions-plan.md`
- Verify: `.superpowers/sdd/2026-12-09-audit-catalog-section-3-all-dimensions/plan-snapshot-cycle13.md`
- Verify: all ten scoped product files and five directly related tests

**Interfaces:**
- Consumes: the two source-plan paths.
- Produces: a verified source identity and a clean, non-conflicting starting point for Task 2.

- [ ] **Step 1: Verify both source documents are byte-identical**

Run:

```bash
shasum -a 256 \
  docs/superpowers/plans/2026-12-09-audit-catalog-section-3-all-dimensions-plan.md \
  .superpowers/sdd/2026-12-09-audit-catalog-section-3-all-dimensions/plan-snapshot-cycle13.md
```

Expected: both lines begin with `3eec4afc7cd9ba90bd06db0531425b5b546595cdeb67ffb323fc4f060cc9e1a8`. Otherwise stop as blocked.

- [ ] **Step 2: Confirm no unowned changes exist in execution scope**

Run `git status --short --` followed by the ten product paths, five test paths, and three evidence artifact paths.

Expected: no unexplained entry. If an entry exists, identify its owner and intent before continuing; never overwrite it. Unresolved ownership blocks Task 1.

- [ ] **Step 3: Record the preflight handoff**

Record the matching SHA, current `git rev-parse HEAD`, and the clean-scope result at the top of `validation-log.md` when Task 2 creates or resumes it.

Expected: Task 2 receives a reproducible source SHA and base commit.

### Task 2: Create or safely resume evidence artifacts

**Files:**
- Create/resume: `.superpowers/sdd/2026-12-09-audit-catalog-section-3-all-dimensions/evidence-matrix.csv`
- Create/resume: `.superpowers/sdd/2026-12-09-audit-catalog-section-3-all-dimensions/validation-log.md`

**Interfaces:**
- Consumes: Task 1 source SHA and clean-scope handoff.
- Produces: an 80-row fail-closed matrix scaffold and append-only validation log.

- [ ] **Step 1: Create the artifact directory and log without truncating existing files**

Use `Path.mkdir(parents=True, exist_ok=True)`. Create `validation-log.md` with exclusive mode `x` only when absent. If present, append; never truncate.

Expected: the log contains the Task 1 preflight handoff.

- [ ] **Step 2: Create the matrix only when absent**

Generate the Cartesian product of the exact ten files and eight dimensions in this plan. Initialize every row with its dimension-specific criterion, a conservative `risk_level=high`, `decision=change`, `status=blocked`, JSON `[]` for citation/test/gate arrays, `none-found` for both evidence sides, and `none` for both assumption fields. Use exclusive mode `x`.

Expected: exactly 80 unique rows. An existing matrix is resumed only after its header, row count, file set, and dimension set validate exactly.

- [ ] **Step 3: Validate the scaffold**

Run the source matrix command:

```bash
python3 - <<'PY'
import csv, json
from pathlib import Path
p = Path('.superpowers/sdd/2026-12-09-audit-catalog-section-3-all-dimensions/evidence-matrix.csv')
rows = list(csv.DictReader(p.open(newline='')))
assert len(rows) == 80, f'expected 80 rows, got {len(rows)}'
pairs = {(r['file'], r['dimension']) for r in rows}
assert len(pairs) == 80, 'file+dimension pairs must be unique'
for r in rows:
    assert r['decision'] in {'no-change', 'change'}
    assert r['status'] in {'candidate', 'remediation-pending', 'approved', 'remediated', 'blocked'}
    json.loads(r['line_citations'])
    json.loads(r['test_nodes'])
    json.loads(r['gate_history'])
print('matrix-schema-ok')
PY
```

Expected: `matrix-schema-ok`. Any mismatch blocks Task 2; do not regenerate over existing evidence.

### Task 3: Capture the baseline validations

**Files:**
- Update: `validation-log.md`
- Update on failure only: affected rows in `evidence-matrix.csv`

**Interfaces:**
- Consumes: Task 2 valid scaffold.
- Produces: complete `baseline-pre-edit` output used by every Task 1 decision.

- [ ] **Step 1: Run the documentation/profile/pin baseline**

Run and log as `baseline-pre-edit: core-doc-contracts`:

```bash
pytest tests/python/test_floor_is_framework_neutral.py tests/python/test_profile_naming.py tests/python/test_pin_hygiene.py tests/python/test_doc_links.py -v
```

Expected: PASS.

- [ ] **Step 2: Run the example-workflow baseline**

Run and log as `baseline-pre-edit: example-workflow-tests`:

```bash
pytest tests/python/test_example_workflows.py -v
```

Expected: PASS.

- [ ] **Step 3: Run the workflow shell/static baseline**

Run and log as `baseline-pre-edit: workflow-shell-lint`:

```bash
bash tests/lint_workflow_shell.sh
```

Expected: PASS.

- [ ] **Step 4: Fail closed on any baseline failure**

For each failure, cite the failing node/output in affected rows, keep `decision=change,status=blocked`, and stop. Do not continue on an "unrelated" claim; all three baseline commands must return exit code 0 before Task 4 can begin.

Expected: all three baseline commands have exit code 0 before Task 4.

### Task 4: Complete Task 1 row evidence for the five base files

**Files:**
- Verify: files 1-5 in Fixed File Scope
- Update: 40 matching rows in `evidence-matrix.csv`

**Interfaces:**
- Consumes: passing Task 3 baseline.
- Produces: complete eight-dimension row evidence for base files, ready for cross-layer Task 1 decisions in Task 6.

- [ ] **Step 1: Populate all 40 base rows**

Add exact line citations, risk, risk-if-wrong, both evidence sides, and applicable baseline test nodes. Replace conservative scaffold values only when evidence supports the replacement.

- [ ] **Step 2: Set pre-adjacency provisional state per base file**

Before profile/workflow adjacency review is complete, do not set `no-change/candidate`. For each base file, set all eight rows to either `change/remediation-pending` or `change/blocked`.

- [ ] **Step 3: Defer Task 1 gates for base files**

Do not append `task1-decision` or `task1-completion` in Task 4.

- [ ] **Step 4: Verify the base precheck**

Run:

```bash
python3 - <<'PY'
import csv, json
from pathlib import Path
FILES = {
  'copilot-instructions/README.md',
  'copilot-instructions/base/instructions/ai-review-auth.instructions.md',
  'copilot-instructions/base/instructions/ai-review-iac.instructions.md',
  'copilot-instructions/base/instructions/ai-review-scripts.instructions.md',
  'copilot-instructions/base/instructions/ai-review-security.instructions.md',
}
DIMS = {
  'security and abuse resistance',
  'policy/compliance correctness and citation integrity',
  'instruction clarity/ambiguity and operator misuse risk',
  'sync workflow trust boundaries and least privilege',
  'failure handling and resilience paths',
  'test adequacy (positive + negative cases)',
  'maintainability/consistency/readability for long-term updates',
  'supply-chain/pin hygiene implications within scoped files',
}
p = Path('.superpowers/sdd/2026-12-09-audit-catalog-section-3-all-dimensions/evidence-matrix.csv')
rows = [r for r in csv.DictReader(p.open(newline='')) if r['file'] in FILES]
assert len(rows) == 40, f'expected 40 base rows, got {len(rows)}'
assert {(r['file'], r['dimension']) for r in rows} == {(f,d) for f in FILES for d in DIMS}
for r in rows:
    assert r['decision'] == 'change'
    assert r['status'] in {'remediation-pending', 'blocked'}
    assert r['criterion'].strip() and r['risk_if_wrong'].strip()
    json.loads(r['line_citations']); json.loads(r['test_nodes']); json.loads(r['gate_history'])
print('task1-base-evidence-precheck-ok')
PY
```

Expected: `task1-base-evidence-precheck-ok`. Any blocked file stays blocked.

### Task 5: Complete Task 1 row evidence for the four profile files

**Files:**
- Verify: files 6-9 in Fixed File Scope
- Update: 32 matching rows in `evidence-matrix.csv`

**Interfaces:**
- Consumes: Task 4 base evidence, so overlay claims can be checked against their base layer.
- Produces: complete eight-dimension row evidence for profile files, ready for cross-layer Task 1 decisions in Task 6.

- [ ] **Step 1: Populate all 32 profile rows**

Cite overlay precedence, framework/revision context, control citations, operator wording, and relevant baseline nodes. Record `none-found` only after checking that side.

- [ ] **Step 2: Set pre-adjacency provisional state per profile file**

Before workflow adjacency review is complete, do not set `no-change/candidate`. For each profile file, set all eight rows to either `change/remediation-pending` or `change/blocked`.

- [ ] **Step 3: Defer Task 1 gates for profile files**

Do not append `task1-decision` or `task1-completion` in Task 5.

- [ ] **Step 4: Verify the profile precheck**

Run:

```bash
python3 - <<'PY'
import csv, json
from pathlib import Path
FILES = {
  'copilot-instructions/profiles/baseline/README.md',
  'copilot-instructions/profiles/cms-ars-5.1/instructions/ai-review-auth-additions.instructions.md',
  'copilot-instructions/profiles/cms-ars-5.1/instructions/ai-review-iac-additions.instructions.md',
  'copilot-instructions/profiles/cms-ars-5.1/instructions/ai-review-security-additions.instructions.md',
}
DIMS = {
  'security and abuse resistance',
  'policy/compliance correctness and citation integrity',
  'instruction clarity/ambiguity and operator misuse risk',
  'sync workflow trust boundaries and least privilege',
  'failure handling and resilience paths',
  'test adequacy (positive + negative cases)',
  'maintainability/consistency/readability for long-term updates',
  'supply-chain/pin hygiene implications within scoped files',
}
p = Path('.superpowers/sdd/2026-12-09-audit-catalog-section-3-all-dimensions/evidence-matrix.csv')
rows = [r for r in csv.DictReader(p.open(newline='')) if r['file'] in FILES]
assert len(rows) == 32, f'expected 32 profile rows, got {len(rows)}'
assert {(r['file'], r['dimension']) for r in rows} == {(f,d) for f in FILES for d in DIMS}
for r in rows:
    assert r['decision'] == 'change'
    assert r['status'] in {'remediation-pending', 'blocked'}
    assert r['criterion'].strip() and r['risk_if_wrong'].strip()
    json.loads(r['line_citations']); json.loads(r['test_nodes']); json.loads(r['gate_history'])
print('task1-profile-evidence-precheck-ok')
PY
```

Expected: `task1-profile-evidence-precheck-ok`. Any blocked file stays blocked.

### Task 6: Complete Task 1 evidence for the sync workflow and close the baseline

**Files:**
- Verify: `examples/workflows/copilot-instructions-sync.yml`
- Update: all 80 rows in `evidence-matrix.csv`

**Interfaces:**
- Consumes: Tasks 4-5 complete row evidence plus workflow-row evidence.
- Produces: all 80 rows complete through ordered `task1-decision` and `task1-completion` gates.

- [ ] **Step 1: Populate all eight workflow rows**

Cite permissions, token use, branch creation, PR creation, default-branch protection, failure notices, stale cleanup, setup guidance, and pin language.

- [ ] **Step 2: Assign one Task 1 provisional pair per file after adjacency review**

Now that base/profile/workflow evidence is present, assign each file exactly one of `no-change/candidate`, `change/remediation-pending`, or `change/blocked` and synchronize all eight rows in that file. `no-change/candidate` is allowed only after adjacent scoped layers are reviewed for that file.

- [ ] **Step 3: Append Task 1 gates for every row**

Append `task1-decision`, then `task1-completion`, to all rows in all files. Use `result=pass` for candidate/remediation-pending files and `result=blocked` for blocked files.

- [ ] **Step 4: Validate Task 1 closure across all 80 rows**

Run:

```bash
python3 - <<'PY'
import csv, json
from pathlib import Path
FILES = [
  'copilot-instructions/README.md',
  'copilot-instructions/base/instructions/ai-review-auth.instructions.md',
  'copilot-instructions/base/instructions/ai-review-iac.instructions.md',
  'copilot-instructions/base/instructions/ai-review-scripts.instructions.md',
  'copilot-instructions/base/instructions/ai-review-security.instructions.md',
  'copilot-instructions/profiles/baseline/README.md',
  'copilot-instructions/profiles/cms-ars-5.1/instructions/ai-review-auth-additions.instructions.md',
  'copilot-instructions/profiles/cms-ars-5.1/instructions/ai-review-iac-additions.instructions.md',
  'copilot-instructions/profiles/cms-ars-5.1/instructions/ai-review-security-additions.instructions.md',
  'examples/workflows/copilot-instructions-sync.yml',
]
DIMS = [
  'security and abuse resistance',
  'policy/compliance correctness and citation integrity',
  'instruction clarity/ambiguity and operator misuse risk',
  'sync workflow trust boundaries and least privilege',
  'failure handling and resilience paths',
  'test adequacy (positive + negative cases)',
  'maintainability/consistency/readability for long-term updates',
  'supply-chain/pin hygiene implications within scoped files',
]
p = Path('.superpowers/sdd/2026-12-09-audit-catalog-section-3-all-dimensions/evidence-matrix.csv')
rows = list(csv.DictReader(p.open(newline='')))
assert len(rows) == 80, f'expected 80 rows, got {len(rows)}'
assert {(r['file'], r['dimension']) for r in rows} == {(f,d) for f in FILES for d in DIMS}
by_file = {}
for r in rows:
    json.loads(r['line_citations']); json.loads(r['test_nodes'])
    gh = json.loads(r['gate_history'])
    assert len(gh) == 2, f"{r['file']} {r['dimension']} missing Task1 gates"
    assert [g['gate'] for g in gh] == ['task1-decision', 'task1-completion']
    by_file.setdefault(r['file'], []).append((r['decision'], r['status'], gh))
for f, vals in by_file.items():
    ds = {(d,s) for d,s,_ in vals}
    assert len(ds) == 1, f'{f} has mixed Task1 pairs'
print('task1-all-files-ok')
PY
```

Expected: `task1-all-files-ok`; no file is blocked. This is the handoff to Task 7.

### Task 7: Decide and close `copilot-instructions/README.md`

**Files:**
- Modify if required: `copilot-instructions/README.md`
- Test if required: `tests/python/test_profile_naming.py`, `tests/python/test_pin_hygiene.py`, `tests/python/test_doc_links.py`
- Update: its eight matrix rows and `validation-log.md`

**Interfaces:**
- Consumes: Task 6 pair and evidence for this file.
- Produces: `task2-decision` and `task2-completion` with candidate, remediated, or blocked status.

- [ ] **Step 1: Reconcile the eight rows and choose the Task 2 pair**

Record both evidence sides. Append `task2-decision=pass` for candidate/pending or `blocked` for blocked.

- [ ] **Step 2: Define tests before any contract edit**

For a change, add positive and negative tests with names containing `section3_copilot_readme`, and record exact node IDs in all eight `test_nodes` arrays. For no-change, record the passing baseline nodes and `no-op:no-contract-change`.

- [ ] **Step 3: Prove a change fail-first**

If changing, run and log as `fail-first-pre-change`:

```bash
pytest tests/python/test_profile_naming.py tests/python/test_pin_hygiene.py tests/python/test_doc_links.py -v -k section3_copilot_readme
```

Expected: exit code 1 with the intended negative/regression assertion failing and the positive case passing.

- [ ] **Step 4: Apply only the cited README remediation**

Do not edit other files except the tests defined in Step 2.

- [ ] **Step 5: Validate and close**

For a change, rerun Step 3 as `post-change-pass`; expected PASS. Then run:

```bash
pytest tests/python/test_floor_is_framework_neutral.py tests/python/test_profile_naming.py tests/python/test_pin_hygiene.py tests/python/test_doc_links.py -v
```

Expected: PASS. Set candidate or remediated status, append `task2-completion=pass`, and verify all eight rows share the latest gate. Otherwise block the file.

### Task 8: Decide and close the base auth instructions

**Files:**
- Modify if required: `copilot-instructions/base/instructions/ai-review-auth.instructions.md`
- Test if required: `tests/python/test_floor_is_framework_neutral.py`, `tests/python/test_doc_links.py`
- Update: its eight matrix rows and `validation-log.md`

**Interfaces:**
- Consumes: Task 7 completed base-file handoff.
- Produces: a closed Task 2 pair for the auth base file.

- [ ] **Step 1: Reconcile evidence and append `task2-decision`**

Use candidate, pending, or blocked exactly as defined.

- [ ] **Step 2: Define positive and negative tests before an edit**

Use test names containing `section3_base_auth`; record exact nodes. For no-change, record the baseline nodes and no-op marker.

- [ ] **Step 3: Run fail-first when changing**

```bash
pytest tests/python/test_floor_is_framework_neutral.py tests/python/test_doc_links.py -v -k section3_base_auth
```

Expected: intentional exit code 1 only for the gap assertion.

- [ ] **Step 4: Apply the minimal cited remediation**

Preserve framework-neutral base-layer wording.

- [ ] **Step 5: Rerun targeted tests and the full base suite**

```bash
pytest tests/python/test_floor_is_framework_neutral.py tests/python/test_profile_naming.py tests/python/test_pin_hygiene.py tests/python/test_doc_links.py -v
```

Expected: PASS. Set candidate/remediated and append `task2-completion=pass`; otherwise block.

### Task 9: Decide and close the base IaC instructions

**Files:**
- Modify if required: `copilot-instructions/base/instructions/ai-review-iac.instructions.md`
- Test if required: `tests/python/test_floor_is_framework_neutral.py`, `tests/python/test_doc_links.py`
- Update: its eight matrix rows and `validation-log.md`

**Interfaces:**
- Consumes: Task 8 completion.
- Produces: a closed Task 2 pair for the IaC base file.

- [ ] **Step 1: Reconcile evidence and append `task2-decision`**
- [ ] **Step 2: If changing, add positive/negative tests named with `section3_base_iac` and record their exact nodes**
- [ ] **Step 3: Run fail-first when changing**

```bash
pytest tests/python/test_floor_is_framework_neutral.py tests/python/test_doc_links.py -v -k section3_base_iac
```

Expected: intentional exit code 1 only for the gap assertion.

- [ ] **Step 4: Apply only the cited IaC remediation**
- [ ] **Step 5: Rerun the targeted command, then the full base suite from Task 8**

Expected: both PASS; set candidate/remediated and append `task2-completion=pass`. Otherwise block.

### Task 10: Decide and close the base scripts instructions

**Files:**
- Modify if required: `copilot-instructions/base/instructions/ai-review-scripts.instructions.md`
- Test if required: `tests/python/test_floor_is_framework_neutral.py`, `tests/python/test_doc_links.py`
- Update: its eight matrix rows and `validation-log.md`

**Interfaces:**
- Consumes: Task 9 completion.
- Produces: a closed Task 2 pair for the scripts base file.

- [ ] **Step 1: Reconcile evidence and append `task2-decision`**
- [ ] **Step 2: If changing, add positive/negative tests named with `section3_base_scripts` and record their exact nodes**
- [ ] **Step 3: Run fail-first when changing**

```bash
pytest tests/python/test_floor_is_framework_neutral.py tests/python/test_doc_links.py -v -k section3_base_scripts
```

Expected: intentional exit code 1 only for the gap assertion.

- [ ] **Step 4: Apply only the cited scripts remediation**
- [ ] **Step 5: Rerun the targeted command, then the full base suite from Task 8**

Expected: both PASS; set candidate/remediated and append `task2-completion=pass`. Otherwise block.

### Task 11: Decide and close the base security instructions

**Files:**
- Modify if required: `copilot-instructions/base/instructions/ai-review-security.instructions.md`
- Test if required: `tests/python/test_floor_is_framework_neutral.py`, `tests/python/test_doc_links.py`
- Update: its eight matrix rows and `validation-log.md`

**Interfaces:**
- Consumes: Task 10 completion.
- Produces: a closed Task 2 pair for the security base file.

- [ ] **Step 1: Reconcile evidence and append `task2-decision`**
- [ ] **Step 2: If changing, add positive/negative tests named with `section3_base_security` and record their exact nodes**
- [ ] **Step 3: Run fail-first when changing**

```bash
pytest tests/python/test_floor_is_framework_neutral.py tests/python/test_doc_links.py -v -k section3_base_security
```

Expected: intentional exit code 1 only for the gap assertion.

- [ ] **Step 4: Apply only the cited security remediation**
- [ ] **Step 5: Rerun the targeted command, then the full base suite from Task 8**

Expected: both PASS; set candidate/remediated and append `task2-completion=pass`. Otherwise block.

### Task 12: Close the complete base slice

**Files:**
- Verify: files 1-5 and their 40 matrix rows
- Update: `validation-log.md`

**Interfaces:**
- Consumes: Tasks 7-11 completed serially.
- Produces: the passed source Task 2 handoff required by Task 13.

- [ ] **Step 1: Run the full base validation as `post-change-pass: task2-base-slice`**

```bash
pytest tests/python/test_floor_is_framework_neutral.py tests/python/test_profile_naming.py tests/python/test_pin_hygiene.py tests/python/test_doc_links.py -v
```

Expected: PASS.

- [ ] **Step 2: Validate base gate consistency**

Assert each base file has eight complete rows, one candidate/remediated pair, and ordered Task 1 plus Task 2 decision/completion gates ending in pass. If no base file changed, each Task 2 completion evidence includes `no-remediation-required`.

Run:

```bash
python3 - <<'PY'
import csv, json
from pathlib import Path
BASE_FILES = [
  'copilot-instructions/README.md',
  'copilot-instructions/base/instructions/ai-review-auth.instructions.md',
  'copilot-instructions/base/instructions/ai-review-iac.instructions.md',
  'copilot-instructions/base/instructions/ai-review-scripts.instructions.md',
  'copilot-instructions/base/instructions/ai-review-security.instructions.md',
]
EXPECTED_GATES = ['task1-decision', 'task1-completion', 'task2-decision', 'task2-completion']
p = Path('.superpowers/sdd/2026-12-09-audit-catalog-section-3-all-dimensions/evidence-matrix.csv')
rows = [r for r in csv.DictReader(p.open(newline='')) if r['file'] in BASE_FILES]
assert len(rows) == 40, f'expected 40 base rows, got {len(rows)}'
by_file = {}
for r in rows:
    json.loads(r['line_citations']); json.loads(r['test_nodes'])
    gh = json.loads(r['gate_history'])
    assert len(gh) == 4, f"{r['file']} {r['dimension']} must have 4 gates"
    assert [g['gate'] for g in gh] == EXPECTED_GATES
    assert all(g['result'] == 'pass' for g in gh), f"{r['file']} has non-pass Task2 gate result"
    by_file.setdefault(r['file'], []).append((r['decision'], r['status'], gh[-1]['evidence']))
for f, vals in by_file.items():
    assert len(vals) == 8, f'{f} must have 8 dimensions'
    pairs = {(d, s) for d, s, _ in vals}
    assert len(pairs) == 1, f'{f} has mixed Task2 decision/status pairs'
    d, s = next(iter(pairs))
    assert (d, s) in {('no-change', 'candidate'), ('change', 'remediated')}, f'{f} unresolved pair {(d, s)}'
    if d == 'no-change':
        assert all('no-remediation-required' in ev for _, _, ev in vals), f'{f} missing no-remediation-required evidence'
print('task2-base-slice-ok')
PY
```

Expected: `task2-base-slice-ok`; no blocked or pending base file.

- [ ] **Step 3: Inspect the scoped diff**

Run `git diff --` for files 1-5 and the four base-related tests. Expected: only evidence-backed product/test changes; otherwise block and remove only the unrelated hunk without rewriting history.

### Task 13: Decide and close the baseline profile README

**Files:**
- Modify if required: `copilot-instructions/profiles/baseline/README.md`
- Test if required: `tests/python/test_floor_is_framework_neutral.py`, `tests/python/test_profile_naming.py`, `tests/python/test_pin_hygiene.py`, `tests/python/test_doc_links.py`
- Update: its eight matrix rows and `validation-log.md`

**Interfaces:**
- Consumes: passed Task 12 base handoff.
- Produces: a closed Task 3 pair for the baseline profile README.

- [ ] **Step 1: Reconcile evidence against the completed base contract and append `task3-decision`**
- [ ] **Step 2: If changing, add positive/negative tests named with `section3_baseline_profile_readme` and record exact nodes**
- [ ] **Step 3: Run fail-first when changing**

```bash
pytest tests/python/test_floor_is_framework_neutral.py tests/python/test_profile_naming.py tests/python/test_pin_hygiene.py tests/python/test_doc_links.py -v -k section3_baseline_profile_readme
```

Expected: intentional exit code 1 only for the gap assertion.

- [ ] **Step 4: Apply only the cited profile README remediation**
- [ ] **Step 5: Rerun the targeted command and the full four-file profile suite**

Expected: PASS; set candidate/remediated and append `task3-completion=pass`. Otherwise block.

### Task 14: Decide and close the CMS ARS auth overlay

**Files:**
- Modify if required: `copilot-instructions/profiles/cms-ars-5.1/instructions/ai-review-auth-additions.instructions.md`
- Test if required: `tests/python/test_floor_is_framework_neutral.py`, `tests/python/test_profile_naming.py`, `tests/python/test_doc_links.py`
- Update: its eight matrix rows and `validation-log.md`

**Interfaces:**
- Consumes: Task 13 completion and the base auth contract from Task 8.
- Produces: a closed Task 3 pair for the auth overlay.

- [ ] **Step 1: Reconcile citation, revision, precedence, and misuse evidence; append `task3-decision`**
- [ ] **Step 2: If changing, add positive/negative tests named with `section3_profile_auth` and record exact nodes**
- [ ] **Step 3: Run fail-first when changing**

```bash
pytest tests/python/test_floor_is_framework_neutral.py tests/python/test_profile_naming.py tests/python/test_doc_links.py -v -k section3_profile_auth
```

Expected: intentional exit code 1 only for the gap assertion.

- [ ] **Step 4: Apply only the cited auth-overlay remediation**
- [ ] **Step 5: Rerun targeted tests and the full profile suite from Task 13**

Expected: PASS; set candidate/remediated and append `task3-completion=pass`. Otherwise block.

### Task 15: Decide and close the CMS ARS IaC overlay

**Files:**
- Modify if required: `copilot-instructions/profiles/cms-ars-5.1/instructions/ai-review-iac-additions.instructions.md`
- Test if required: `tests/python/test_floor_is_framework_neutral.py`, `tests/python/test_profile_naming.py`, `tests/python/test_doc_links.py`
- Update: its eight matrix rows and `validation-log.md`

**Interfaces:**
- Consumes: Task 14 completion and the base IaC contract from Task 9.
- Produces: a closed Task 3 pair for the IaC overlay.

- [ ] **Step 1: Reconcile evidence and append `task3-decision`**
- [ ] **Step 2: If changing, add positive/negative tests named with `section3_profile_iac` and record exact nodes**
- [ ] **Step 3: Run fail-first when changing**

```bash
pytest tests/python/test_floor_is_framework_neutral.py tests/python/test_profile_naming.py tests/python/test_doc_links.py -v -k section3_profile_iac
```

Expected: intentional exit code 1 only for the gap assertion.

- [ ] **Step 4: Apply only the cited IaC-overlay remediation**
- [ ] **Step 5: Rerun targeted tests and the full profile suite from Task 13**

Expected: PASS; set candidate/remediated and append `task3-completion=pass`. Otherwise block.

### Task 16: Decide and close the CMS ARS security overlay

**Files:**
- Modify if required: `copilot-instructions/profiles/cms-ars-5.1/instructions/ai-review-security-additions.instructions.md`
- Test if required: `tests/python/test_floor_is_framework_neutral.py`, `tests/python/test_profile_naming.py`, `tests/python/test_doc_links.py`
- Update: its eight matrix rows and `validation-log.md`

**Interfaces:**
- Consumes: Task 15 completion and the base security contract from Task 11.
- Produces: a closed Task 3 pair for the security overlay.

- [ ] **Step 1: Reconcile evidence and append `task3-decision`**
- [ ] **Step 2: If changing, add positive/negative tests named with `section3_profile_security` and record exact nodes**
- [ ] **Step 3: Run fail-first when changing**

```bash
pytest tests/python/test_floor_is_framework_neutral.py tests/python/test_profile_naming.py tests/python/test_doc_links.py -v -k section3_profile_security
```

Expected: intentional exit code 1 only for the gap assertion.

- [ ] **Step 4: Apply only the cited security-overlay remediation**
- [ ] **Step 5: Rerun targeted tests and the full profile suite from Task 13**

Expected: PASS; set candidate/remediated and append `task3-completion=pass`. Otherwise block.

### Task 17: Close the complete profile slice

**Files:**
- Verify: files 6-9 and their 32 matrix rows
- Update: `validation-log.md`

**Interfaces:**
- Consumes: Tasks 13-16 completed serially.
- Produces: the passed source Task 3 handoff required by Task 18.

- [ ] **Step 1: Run the full profile validation as `post-change-pass: task3-profile-slice`**

```bash
pytest tests/python/test_floor_is_framework_neutral.py tests/python/test_profile_naming.py tests/python/test_pin_hygiene.py tests/python/test_doc_links.py -v
```

Expected: PASS.

- [ ] **Step 2: Validate profile gate consistency**

Assert each profile file has eight complete rows, one candidate/remediated pair, and ordered Task 1 plus Task 3 decision/completion gates ending in pass. If no profile changed, completion evidence includes `no-remediation-required`.

Run:

```bash
python3 - <<'PY'
import csv, json
from pathlib import Path
PROFILE_FILES = [
  'copilot-instructions/profiles/baseline/README.md',
  'copilot-instructions/profiles/cms-ars-5.1/instructions/ai-review-auth-additions.instructions.md',
  'copilot-instructions/profiles/cms-ars-5.1/instructions/ai-review-iac-additions.instructions.md',
  'copilot-instructions/profiles/cms-ars-5.1/instructions/ai-review-security-additions.instructions.md',
]
EXPECTED_GATES = ['task1-decision', 'task1-completion', 'task3-decision', 'task3-completion']
p = Path('.superpowers/sdd/2026-12-09-audit-catalog-section-3-all-dimensions/evidence-matrix.csv')
rows = [r for r in csv.DictReader(p.open(newline='')) if r['file'] in PROFILE_FILES]
assert len(rows) == 32, f'expected 32 profile rows, got {len(rows)}'
by_file = {}
for r in rows:
    json.loads(r['line_citations']); json.loads(r['test_nodes'])
    gh = json.loads(r['gate_history'])
    assert len(gh) == 4, f"{r['file']} {r['dimension']} must have 4 gates"
    assert [g['gate'] for g in gh] == EXPECTED_GATES
    assert all(g['result'] == 'pass' for g in gh), f"{r['file']} has non-pass Task3 gate result"
    by_file.setdefault(r['file'], []).append((r['decision'], r['status'], gh[-1]['evidence']))
for f, vals in by_file.items():
    assert len(vals) == 8, f'{f} must have 8 dimensions'
    pairs = {(d, s) for d, s, _ in vals}
    assert len(pairs) == 1, f'{f} has mixed Task3 decision/status pairs'
    d, s = next(iter(pairs))
    assert (d, s) in {('no-change', 'candidate'), ('change', 'remediated')}, f'{f} unresolved pair {(d, s)}'
    if d == 'no-change':
        assert all('no-remediation-required' in ev for _, _, ev in vals), f'{f} missing no-remediation-required evidence'
print('task3-profile-slice-ok')
PY
```

Expected: `task3-profile-slice-ok`; no blocked or pending profile.

- [ ] **Step 3: Inspect the scoped diff**

Run `git diff --` for files 6-9 and the four profile-related tests. Expected: only evidence-backed changes.

### Task 18: Decide and close the sync workflow

**Files:**
- Modify if required: `examples/workflows/copilot-instructions-sync.yml`
- Test if required: `tests/python/test_pin_hygiene.py`, `tests/python/test_doc_links.py`, `tests/python/test_example_workflows.py`
- Update: its eight matrix rows and `validation-log.md`

**Interfaces:**
- Consumes: passed Task 17 profile handoff and completed base/profile guidance.
- Produces: a passed source Task 4 completion gate.

- [ ] **Step 1: Reconcile all eight workflow dimensions**

Explicitly decide permissions, token scope, PR gating, default-branch writes, profile-missing behavior, PR-creation failure, stale cleanup, setup clarity, and pin guidance. Append `task4-decision`.

- [ ] **Step 2: Define tests before any workflow edit**

For a change, add positive and negative nodes named with `section3_sync_workflow` and record exact nodes. Include the three pin nodes from the source plan whenever pin/`ACW_REF` behavior is implicated.

- [ ] **Step 3: Run fail-first when changing**

```bash
pytest tests/python/test_pin_hygiene.py tests/python/test_doc_links.py tests/python/test_example_workflows.py -v -k 'section3_sync_workflow or test_every_acw_ref_surface_explains_that_the_pr_is_the_gate or test_acw_ref_values_are_main_or_a_sha_never_a_tag or test_no_acw_ref_line_suggests_a_tag_in_a_trailing_comment'
```

Expected: exit code 1 only for the intended new gap assertion; existing pin nodes pass.

- [ ] **Step 4: Apply only the cited workflow remediation**

Do not broaden permissions, expose secrets, add tag guidance, or introduce a direct default-branch write path.

- [ ] **Step 5: Run targeted and full workflow validations as `post-change-pass`**

```bash
pytest tests/python/test_pin_hygiene.py::test_every_acw_ref_surface_explains_that_the_pr_is_the_gate tests/python/test_pin_hygiene.py::test_acw_ref_values_are_main_or_a_sha_never_a_tag tests/python/test_pin_hygiene.py::test_no_acw_ref_line_suggests_a_tag_in_a_trailing_comment -v
pytest tests/python/test_pin_hygiene.py tests/python/test_doc_links.py tests/python/test_example_workflows.py -v
bash tests/lint_workflow_shell.sh
```

Expected: all PASS.

- [ ] **Step 6: Close Task 4**

Set candidate/remediated, append `task4-completion=pass`, and verify the eight rows share the ordered Task 1 and Task 4 gates. If no edit was required, include `no-remediation-required`. Any unresolved result blocks Task 18.

### Task 19: Run the cross-file consistency gate

**Files:**
- Verify: all ten scoped product files
- Update: all 80 matrix rows and `validation-log.md`

**Interfaces:**
- Consumes: passed Tasks 12, 17, and 18; no blocked or pending file.
- Produces: `task5-cross-file-consistency` on every row.

- [ ] **Step 1: Compare base/profile layering**

Confirm profile overlays add framework-specific requirements without contradicting or leaking revision-specific claims into base files.

- [ ] **Step 2: Compare terminology and operator instructions**

Confirm actor, action, timing, severity, failure, and escalation wording is consistent across related files.

- [ ] **Step 3: Trace sync behavior through documentation and tests**

Confirm README/profile guidance matches workflow permissions, token use, branch flow, PR gate, cleanup, and `ACW_REF` behavior.

- [ ] **Step 4: Record the gate**

Append `task5-cross-file-consistency=pass` with line citations and test references to every row only when all checks pass. If any inconsistency appears, apply the **Retry and reopen protocol for Tasks 19-20**: trim the failing Task 5 suffix from affected rows, set them blocked, return to the owning file task, rerun that task's full cycle, then rerun Task 19.

Expected: all 80 rows have the same latest gate name and result `pass`.

### Task 20: Run final validation and assign final decisions

**Files:**
- Verify: all ten product files and five tests
- Update: all 80 matrix rows and `validation-log.md`

**Interfaces:**
- Consumes: Task 19 consistency pass.
- Produces: `task5-final-validation` and `task5-final-decision` on every row.

- [ ] **Step 1: Run the final pytest set as `post-change-pass: task5-final-validation`**

```bash
pytest tests/python/test_floor_is_framework_neutral.py tests/python/test_profile_naming.py tests/python/test_pin_hygiene.py tests/python/test_doc_links.py tests/python/test_example_workflows.py -v
```

Expected: PASS.

- [ ] **Step 2: Run final workflow shell/static validation**

```bash
bash tests/lint_workflow_shell.sh
```

Expected: PASS.

- [ ] **Step 3: Append final validation and decision gates**

Append `task5-final-validation=pass`. Convert candidate files to `no-change/approved`; retain changed files as `change/remediated`. Append `task5-final-decision=pass`.

- [ ] **Step 4: Resolve assumption failures**

If a finding recurred or validation failed at any point, populate both assumption fields before proceeding. A recurrence with either field `none` is blocked. For any Task 20 mismatch/failure, apply the **Retry and reopen protocol for Tasks 19-20**, then rerun Task 19 and Task 20 in order.

Expected: every file is approved or remediated; no candidate, pending, or blocked status remains.

### Task 21: Publish summary and close with commit or no-op evidence

**Files:**
- Create: `.superpowers/sdd/2026-12-09-audit-catalog-section-3-all-dimensions/final-summary.md`
- Update: `evidence-matrix.csv`, `validation-log.md`
- Commit if changed: only scoped product files, directly related tests, and the three evidence artifacts

**Interfaces:**
- Consumes: Task 20 final-decision pass.
- Produces: deterministic final artifacts and `task5-final-closure` on all 80 rows.

- [ ] **Step 1: Write the final summary**

Create a ten-row table with `file`, `decision`, `status`, dimensions covered, tests run, residual risk, `gate_history`, `invalid_assumption`, and `replacement_assumption`. Add source SHA, baseline commit, final validation commands, and any blocker resolution notes.

Expected: one row per scoped file and no unresolved risk described as closed.

- [ ] **Step 2: Validate the matrix before closure**

Run:

```bash
python3 - <<'PY'
import csv, json
from pathlib import Path
FILES = [
  'copilot-instructions/README.md',
  'copilot-instructions/base/instructions/ai-review-auth.instructions.md',
  'copilot-instructions/base/instructions/ai-review-iac.instructions.md',
  'copilot-instructions/base/instructions/ai-review-scripts.instructions.md',
  'copilot-instructions/base/instructions/ai-review-security.instructions.md',
  'copilot-instructions/profiles/baseline/README.md',
  'copilot-instructions/profiles/cms-ars-5.1/instructions/ai-review-auth-additions.instructions.md',
  'copilot-instructions/profiles/cms-ars-5.1/instructions/ai-review-iac-additions.instructions.md',
  'copilot-instructions/profiles/cms-ars-5.1/instructions/ai-review-security-additions.instructions.md',
  'examples/workflows/copilot-instructions-sync.yml',
]
DIMS = [
  'security and abuse resistance',
  'policy/compliance correctness and citation integrity',
  'instruction clarity/ambiguity and operator misuse risk',
  'sync workflow trust boundaries and least privilege',
  'failure handling and resilience paths',
  'test adequacy (positive + negative cases)',
  'maintainability/consistency/readability for long-term updates',
  'supply-chain/pin hygiene implications within scoped files',
]
COLS = [
  'file','dimension','criterion','line_citations','risk_level','risk_if_wrong','decision','status','test_nodes','gate_history','evidence_for_no_change','evidence_for_change','invalid_assumption','replacement_assumption'
]
PREFIX = [
  'task1-decision','task1-completion','taskN-decision','taskN-completion','task5-cross-file-consistency','task5-final-validation','task5-final-decision'
]
p = Path('.superpowers/sdd/2026-12-09-audit-catalog-section-3-all-dimensions/evidence-matrix.csv')
rows = list(csv.DictReader(p.open(newline='')))
assert rows, 'matrix is empty'
assert list(rows[0].keys()) == COLS, f'bad columns: {list(rows[0].keys())}'
assert len(rows) == 80, f'expected 80 rows, got {len(rows)}'
assert {(r['file'], r['dimension']) for r in rows} == {(f,d) for f in FILES for d in DIMS}
by_file = {}
for r in rows:
    assert r['risk_level'] in {'high','medium','low'}
    assert r['decision'] in {'no-change','change'}
    assert r['status'] in {'approved','remediated'}
    json.loads(r['line_citations'])
    json.loads(r['test_nodes'])
    gh = json.loads(r['gate_history'])
    assert len(gh) == 7, f"{r['file']} {r['dimension']} must have 7 gates before closure"
    gates = [g['gate'] for g in gh]
    assert gates[0:2] == PREFIX[0:2]
    assert gates[2] in {'task2-decision','task3-decision','task4-decision'}
    assert gates[3] in {'task2-completion','task3-completion','task4-completion'}
    assert gates[4:7] == PREFIX[4:7]
    for g in gh:
        assert list(g.keys()) == ['gate','result','evidence']
        assert g['result'] in {'pass','fail','blocked'}
        assert isinstance(g['evidence'], list) and g['evidence']
    by_file.setdefault(r['file'], []).append((r['decision'], r['status'], gh[-1]['gate'], gh[-1]['result']))
for f, vals in by_file.items():
    pairs = {(d,s) for d,s,_,_ in vals}
    assert len(pairs) == 1, f'{f} has mixed final pairs'
    assert len({(g,res) for _,_,g,res in vals}) == 1, f'{f} has unsynchronized latest gate/result'
print('matrix-final-decision-ok')
PY
```

Expected: `matrix-final-decision-ok`.

- [ ] **Step 3: Determine changed versus no-op closure**

Run `git diff --quiet --` against only the ten product files and five test files.

- If no product/test file changed, append `task5-final-closure=pass` with evidence `["no-op"]` to all rows. Do not create a product-change commit.
- If any product/test file changed, continue to Step 4.

- [ ] **Step 4: Commit scoped changes when required**

Stage only changed paths from the following allowlist plus the three evidence artifacts:

```bash
git add copilot-instructions/README.md \
  copilot-instructions/base/instructions/ai-review-auth.instructions.md \
  copilot-instructions/base/instructions/ai-review-iac.instructions.md \
  copilot-instructions/base/instructions/ai-review-scripts.instructions.md \
  copilot-instructions/base/instructions/ai-review-security.instructions.md \
  copilot-instructions/profiles/baseline/README.md \
  copilot-instructions/profiles/cms-ars-5.1/instructions/ai-review-auth-additions.instructions.md \
  copilot-instructions/profiles/cms-ars-5.1/instructions/ai-review-iac-additions.instructions.md \
  copilot-instructions/profiles/cms-ars-5.1/instructions/ai-review-security-additions.instructions.md \
  examples/workflows/copilot-instructions-sync.yml \
  tests/python/test_floor_is_framework_neutral.py \
  tests/python/test_profile_naming.py \
  tests/python/test_pin_hygiene.py \
  tests/python/test_doc_links.py \
  tests/python/test_example_workflows.py \
  .superpowers/sdd/2026-12-09-audit-catalog-section-3-all-dimensions/evidence-matrix.csv \
  .superpowers/sdd/2026-12-09-audit-catalog-section-3-all-dimensions/validation-log.md \
  .superpowers/sdd/2026-12-09-audit-catalog-section-3-all-dimensions/final-summary.md
git diff --cached --check
git commit -m "chore(audit): complete section-3 all-dimensions audit" \
  -m "Co-authored-by: Copilot <223556219+Copilot@users.noreply.github.com>"
```

Expected: commit succeeds without unrelated paths. Capture `git rev-parse HEAD` as `<sha>`.

- [ ] **Step 5: Append closure evidence and run the final closure check**

Append `task5-final-closure=pass` to all rows with evidence `["no-op"]` for no-op closure, or `["commit:<sha>"]` for changed closure.

Run:

```bash
python3 - <<'PY'
import csv, json
from pathlib import Path
m = Path('.superpowers/sdd/2026-12-09-audit-catalog-section-3-all-dimensions/evidence-matrix.csv')
s = Path('.superpowers/sdd/2026-12-09-audit-catalog-section-3-all-dimensions/final-summary.md')
rows = list(csv.DictReader(m.open(newline='')))
assert len(rows) == 80, f'expected 80 rows, got {len(rows)}'
by_file = {}
for r in rows:
    gh = json.loads(r['gate_history'])
    assert len(gh) == 8, f"{r['file']} {r['dimension']} missing closure gate"
    gates = [g['gate'] for g in gh]
    assert gates[-1] == 'task5-final-closure'
    assert list(gh[-1].keys()) == ['gate','result','evidence']
    assert gh[-1]['result'] == 'pass'
    assert gh[-1]['evidence'] in [['no-op']] or (
        len(gh[-1]['evidence']) == 1 and gh[-1]['evidence'][0].startswith('commit:')
    )
    assert r['status'] in {'approved','remediated'}
    by_file.setdefault(r['file'], []).append((r['decision'], r['status'], gh[-1]['evidence'][0]))
for f, vals in by_file.items():
    assert len({(d,s) for d,s,_ in vals}) == 1, f'{f} has mixed final pair'
assert s.exists(), 'final-summary.md missing'
summary_lines = [ln for ln in s.read_text().splitlines() if ln.startswith('| ') and not ln.startswith('|---')]
assert len(summary_lines) >= 11, 'final summary must contain header + 10 file rows'
print('section3-audit-closure-ok')
PY
```

Expected: `section3-audit-closure-ok`. Any mismatch remains blocked; do not persist closure evidence yet.

- [ ] **Step 6: Persist closure evidence**

If closure evidence is `commit:<sha>`, commit only evidence artifacts in a second non-rewriting commit:

```bash
git add \
  .superpowers/sdd/2026-12-09-audit-catalog-section-3-all-dimensions/evidence-matrix.csv \
  .superpowers/sdd/2026-12-09-audit-catalog-section-3-all-dimensions/validation-log.md \
  .superpowers/sdd/2026-12-09-audit-catalog-section-3-all-dimensions/final-summary.md
git diff --cached --check
git commit -m "docs(audit): record section-3 closure evidence" \
  -m "Co-authored-by: Copilot <223556219+Copilot@users.noreply.github.com>"
```

If closure evidence is `no-op`, do not create a commit in this step.

Expected: closure evidence is persisted without amending or rewriting history, and no new matrix edits are required after persistence.

## Final Completion Criteria

The plan is complete only when all of the following are true:

- The fixed ten-file scope and five-test support scope were not exceeded.
- All 80 matrix rows cover all eight dimensions with citations and valid evidence.
- Every applicable change has positive and negative fail-first proof and post-change proof.
- Every required command is logged with its phase and exit code.
- Every file has the exact eight-gate history ending in a passing closure.
- Final status is only `approved` or `remediated`.
- The final summary has exactly ten file outcomes.
- Closure is persisted as `no-op` or committed evidence without history rewriting.
