# Section 3 Copilot Instructions & Sync All-Dimensions Audit Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Audit the ten Priority 3 Copilot-instruction and sync-workflow files across all required quality/security/compliance/operability dimensions, remediating only evidence-backed gaps.

**Architecture:** Execute the work in fixed-scope slices (base instructions, profile overlays, sync workflow), then run a cross-file consistency and evidence gate. Every scoped file must be evaluated against all required dimensions, with an explicit `decision` and mapped `status` supported by citations. Contract-affecting findings require failing tests (with positive + negative assertions) before edits and passing validations after edits.

**Tech Stack:** Markdown instruction files, GitHub Actions workflow YAML, Python `pytest`, repository shell/static checks (`bash tests/lint_workflow_shell.sh`).

**Spec:** `AUDIT-CATALOG.md` (Priority 3 entries) and `docs/superpowers/plans/2026-12-08-audit-catalog-section-3-plan.md` (scope baseline to revise).

## Applicable Skills and Thinking Lenses

- **writing-plans:** At **Evidence Gate for Any Checked Box** (Tasks 2-5) and **Task 1 Step 4** (provisional gate), require every checked step to have one checkable result and the task’s listed validation output for that gate type.
- **prompt-master:** At each **Decision gate** in Tasks 2-4, require exact file scope, expected behavior, positive and negative test nodes, `decision=no-change|change`, and the mapped `status`; reject vague actions.
- **frame-auditing:** At **Task 1, Step 3: Decision gate for no-change eligibility**, reject `decision=no-change,status=candidate` if its conclusion depends on reviewing a base, profile, or workflow file without its adjacent scoped layer.
- **first-principles:** At **Task 1, Step 1: Create a 10-file evidence matrix**, separate fixed repository contracts from conventions; route only independently evidenced contract gaps to remediation.
- **systems-thinking:** At **Task 5, Step 1: Run cross-file consistency review**, trace each proposed change through base instructions, profile overlays, sync behavior, and tests before approval.
- **bayesian-reasoning:** At **Task 1, Step 3: Decision gate for no-change eligibility**, give direct line citations and test results precedence over inference; use `decision=change,status=blocked` for unresolved or weak evidence under the Evidence Gate.
- **dialectical-thinking:** At each **Decision gate** in Tasks 2-4, record `evidence_for_no_change` and `evidence_for_change`; use literal `none-found` for a side only when no evidence exists, then select the contract-supported decision/status pair rather than compromise wording.
- **attention-allocation:** At **Task 1, Step 1: Create a 10-file evidence matrix**, sort by `risk_level` (`high>medium>low`), then apply the existing Risk ordering rule: resolve trust-boundary, compliance, and blocker findings before lower-risk readability edits. Keep `risk_if_wrong` as explanatory text only, never as a ranking key.
- **second-order-thinking:** At each **Decision gate** in Tasks 2-4, compare edit and no-edit outcomes and reject remediations whose downstream effects weaken another scoped layer, test, or trust boundary.
- **double-loop-learning:** At **Task 5, Step 3: Final decision gate**, when a finding recurs or validation fails, re-examine the governing contract assumption and record it in `invalid_assumption` and `replacement_assumption` instead of only revising wording.

## Global Constraints

- Product-file audit scope is locked to the same ten Priority 3 files listed in `AUDIT-CATALOG.md`; do not add product-file scope outside this set.
- All eight dimensions below are mandatory for every scoped file; no dimension can be marked "N/A" without explicit rationale.
- `decision=no-change` is valid only when evidence is captured for all dimensions and validations pass.
- For contract-affecting remediations, add or update targeted tests with both positive and negative cases before editing source text.
- Supporting edits outside the ten files are limited to directly related tests needed to prove/remediate findings.
- Preserve sync workflow trust boundaries: PR-gated updates only, least privilege, and no default-branch direct writes.
- Preserve documented `ACW_REF` behavior: default `main`, optional 40-char SHA override, no tag guidance. (This plan file sets ACW_REF to main because the PR is the gate for this plan, not a pinned SHA.)
- Task execution order is strict: complete Task 2 before Task 3, Task 3 before Task 4, and Tasks 2-4 before Task 5; do not run these tasks in parallel.

## Definitions

- `decision` is required on every evidence-matrix row and must be exactly `no-change` or `change`.
- `status` is required on every evidence-matrix row and must be exactly one of `candidate`, `remediation-pending`, `approved`, `remediated`, or `blocked`.
- The decision/status mapping is deterministic; no other combinations are valid:
  - `decision=no-change,status=candidate`: all eight dimensions are evidenced and no unmitigated risk is known, but Task 5 closure gates have not passed.
  - `decision=change,status=remediation-pending`: an evidence-backed edit is required and its remediation has not passed targeted validation.
  - `decision=no-change,status=approved`: all Task 5 closure gates passed without an edit.
  - `decision=change,status=remediated`: the required remediation and all applicable closure gates passed.
  - `decision=change,status=blocked`: evidence, assumptions, or validation are unresolved; fail closed until the blocker is resolved.
- `gate_history` must be a one-line minified JSON array. Each object must use the exact key order `gate`, `result`, `evidence`; `result` must be `pass`, `fail`, or `blocked`; `evidence` must be a non-empty array of line citations, test nodes, validation references, blocker references, or explicit no-op markers. Objects must appear in this exact order: `task1-decision`, `task1-completion`, the applicable `task2-decision|task3-decision|task4-decision`, the matching `task2-completion|task3-completion|task4-completion`, `task5-cross-file-consistency`, `task5-final-validation`, `task5-final-decision`, `task5-final-closure`. Exact serialization pattern: `[{"gate":"task1-decision","result":"pass","evidence":["<ref>"]},{"gate":"task1-completion","result":"pass","evidence":["<ref>"]},{"gate":"taskN-decision","result":"pass","evidence":["<ref>"]},{"gate":"taskN-completion","result":"pass","evidence":["<ref>"]},{"gate":"task5-cross-file-consistency","result":"pass","evidence":["<ref>"]},{"gate":"task5-final-validation","result":"pass","evidence":["<ref>"]},{"gate":"task5-final-decision","result":"pass","evidence":["<ref>"]},{"gate":"task5-final-closure","result":"pass","evidence":["<ref>"]}]`, where `N` is `2`, `3`, or `4` for the file's slice. Before Step 6 final closure, `gate_history` may be a strict prefix of this order; after Step 6 it must contain the full ordered sequence.
- `gate_history.result` mapping is deterministic by gate type:
  - Decision gates (`task1-decision|task2-decision|task3-decision|task4-decision`): `status=candidate` and `status=remediation-pending` map to `result=pass`; `status=blocked` maps to `result=blocked`.
  - Slice completion gates (`task2-completion|task3-completion|task4-completion`): `status=candidate` and `status=remediated` map to `result=pass`; `status=blocked` maps to `result=blocked`; unresolved required validation maps to `result=fail` and keeps the file in `status=remediation-pending` or `status=blocked`.
  - Final decision gate (`task5-final-decision`): `status=approved` and `status=remediated` map to `result=pass`; `status=blocked` maps to `result=blocked`.
  - Final closure gate (`task5-final-closure`): `result=pass` requires prior `task5-final-decision=result=pass` plus evidence `commit:<sha>` or `no-op`; otherwise use `result=fail` or `result=blocked`.
- `invalid_assumption` must contain the exact governing assumption disproved by recurrence or validation failure; use the literal `none` only when no assumption was invalidated.
- `replacement_assumption` must contain the evidence-backed replacement; use the literal `none` if and only if `invalid_assumption=none`. A recurrence or validation failure cannot close until both assumption fields are populated.

## Evidence Artifact Contract

- Evidence matrix path: `.superpowers/sdd/2026-12-09-audit-catalog-section-3-all-dimensions/evidence-matrix.csv`
- Final summary path: `.superpowers/sdd/2026-12-09-audit-catalog-section-3-all-dimensions/final-summary.md`

The evidence matrix must contain exactly 80 rows (10 scoped files × 8 dimensions), with one row per (`file`,`dimension`) pair and these required columns: `file`, `dimension`, `criterion`, `line_citations`, `risk_level`, `risk_if_wrong`, `decision`, `status`, `test_nodes`, `gate_history`, `evidence_for_no_change`, `evidence_for_change`, `invalid_assumption`, `replacement_assumption`. `risk_level` must be `high`, `medium`, or `low`; `risk_if_wrong` is explanatory text only and is never a ranking key.

Serialization rules:
- Use RFC 4180 CSV (UTF-8, header row, comma-delimited, double-quote escaping for embedded commas/quotes/newlines).
- `line_citations`, `test_nodes`, and each `gate_history[*].evidence` value must be minified JSON string arrays.
- `evidence_for_no_change` and `evidence_for_change` must be line-cited strings; use literal `none-found` only when no evidence exists for that side.
- `decision`, `status`, and `risk_level` must use only the enum values defined in this plan.

Per-file aggregation rule (used at Tasks 2-5 gates):
1. Aggregate each file from its eight dimension rows.
2. If any row is `status=blocked`, file aggregate is `decision=change,status=blocked`.
3. Else if every row for a file is `decision=no-change,status=candidate`, file aggregate is `decision=no-change,status=candidate` until Task 5 closure gates pass, then `status=approved`.
4. Else if at least one row has `decision=change` and every `decision=change` row is `status=remediated`, file aggregate is `decision=change,status=remediated`.
5. Else file aggregate is `decision=change,status=remediation-pending`.
6. At each completion/final gate, all eight rows for a file must share the same latest `gate_history` gate/result pair; any mismatch sets file aggregate to `decision=change,status=blocked` until reconciled.

## Review Focus

- Ambiguous instruction wording that could cause operator misuse or unsafe review actions.
- Compliance citation drift (wrong/missing control references, revision mismatch, or citation context loss).
- Sync workflow permission/token boundary regressions that broaden write or approval power.
- Failure-path regressions (missing profile, PR-creation failure, stale overlay cleanup) that reduce resilience or observability.
- Cross-file consistency/pin-hygiene drift that makes long-term maintenance error-prone.

---

## Priority 3 Fixed File Scope (exact)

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

## All-Dimensions Audit Criteria and Tests/Evidence Strategy

| Dimension (required) | Audit criteria (what to check) | Tests/evidence strategy (what must be collected) |
|---|---|---|
| security and abuse resistance | Instructions and workflow guidance must not normalize unsafe bypasses, privilege escalation patterns, or unreviewed changes. | Line-cited findings per file; for contract-affecting fixes add/extend pytest assertions that fail before and pass after. |
| policy/compliance correctness and citation integrity | Compliance claims must map to the right framework/revision context and keep citation language precise and non-conflicting. | Line-cited citation map for profile additions and related base guidance; targeted pytest updates where citation invariants are machine-checkable. |
| instruction clarity/ambiguity and operator misuse risk | Imperatives must be unambiguous (who acts, when, and with what constraints), reducing likely misuse. | Line-cited clarity review notes plus decision rationale per file; add tests when clarity can be encoded as invariant text patterns. |
| sync workflow trust boundaries and least privilege | Token, permissions, and PR-gate model must remain least-privilege with no direct default-branch mutation path. | Inspect `permissions`, token use, branch flow, and PR logic in sync workflow; validate via pytest invariants and shell/static checks. |
| failure handling and resilience paths | Workflow/documented behavior must cover expected failures safely (profile missing, PR creation blocked, stale overlays). | Line-cited resilience-path checklist; for behavior changes add negative tests for failure paths and positive tests for safe fallback messaging. |
| test adequacy (positive + negative cases) | Any contract-affecting change must be proven by at least one allow-case and one reject/regression-case. | Require failing targeted tests first, then passing post-fix; record exact node IDs in task evidence. |
| maintainability/consistency/readability for long-term updates | Wording, layering semantics, and naming conventions must remain consistent across base/profile/sync surfaces. | Cross-file consistency pass with explicit deltas; `decision=no-change,status=approved` is accepted only with documented consistency checks. |
| supply-chain/pin hygiene implications within scoped files | Pin guidance must stay coherent (SHA pinning rule + documented `ACW_REF` exception boundaries). | Run pin-hygiene tests and capture line-cited evidence that tags/branches are not introduced where disallowed. |

## Evidence Gate for Any Checked Box

Task 1 uses its own provisional completion gate (Task 1 Step 4). The full Evidence Gate below applies only to checked boxes in Tasks 2-5.

A checkbox in this plan may be checked only when all conditions below are met:

1. The affected file(s) have explicit evidence entries for all eight dimensions and all Evidence Artifact Contract columns.
2. Every row uses a valid decision/status pair from Definitions.
3. Evidence matches the pair:
   - `decision=no-change,status=candidate|approved`: line citations + rationale + passing validation output.
   - `decision=change,status=remediation-pending`: run both positive and negative pre-change test cases; at least one gap-revealing assertion must fail pre-change, with line citations.
   - `decision=change,status=remediated`: every pre-change gap-revealing assertion that failed now passes post-change, with line citations.
   - `decision=change,status=blocked`: a blocker reference; the checkbox remains unchecked until resolved.
4. `gate_history` contains the applicable gate result with reproducible evidence entries.
5. Validation output is captured per command invocation, with an explicit phase label (`baseline-pre-edit`, `fail-first-pre-change`, or `post-change-pass`) for the task’s listed command set.

## Validation Command Set (use as listed in tasks)

- `pytest tests/python/test_floor_is_framework_neutral.py tests/python/test_profile_naming.py tests/python/test_pin_hygiene.py tests/python/test_doc_links.py -v`
- `pytest tests/python/test_pin_hygiene.py::test_every_acw_ref_surface_explains_that_the_pr_is_the_gate tests/python/test_pin_hygiene.py::test_acw_ref_values_are_main_or_a_sha_never_a_tag tests/python/test_pin_hygiene.py::test_no_acw_ref_line_suggests_a_tag_in_a_trailing_comment -v`
- `pytest tests/python/test_example_workflows.py -v`
- `bash tests/lint_workflow_shell.sh`
- `python3 - <<'PY'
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
PY`

### Task 1: Build all-dimensions baseline evidence for the fixed 10-file scope

**Files:**
- Verify: `copilot-instructions/README.md`
- Verify: `copilot-instructions/base/instructions/ai-review-auth.instructions.md`
- Verify: `copilot-instructions/base/instructions/ai-review-iac.instructions.md`
- Verify: `copilot-instructions/base/instructions/ai-review-scripts.instructions.md`
- Verify: `copilot-instructions/base/instructions/ai-review-security.instructions.md`
- Verify: `copilot-instructions/profiles/baseline/README.md`
- Verify: `copilot-instructions/profiles/cms-ars-5.1/instructions/ai-review-auth-additions.instructions.md`
- Verify: `copilot-instructions/profiles/cms-ars-5.1/instructions/ai-review-iac-additions.instructions.md`
- Verify: `copilot-instructions/profiles/cms-ars-5.1/instructions/ai-review-security-additions.instructions.md`
- Verify: `examples/workflows/copilot-instructions-sync.yml`
- Test: `tests/python/test_floor_is_framework_neutral.py`
- Test: `tests/python/test_profile_naming.py`
- Test: `tests/python/test_pin_hygiene.py`
- Test: `tests/python/test_doc_links.py`
- Test: `tests/python/test_example_workflows.py`

**Interfaces:**
- Consumes: Priority 3 file list from `AUDIT-CATALOG.md`.
- Produces: A per-file, per-dimension evidence matrix and baseline validation outputs used by all later decision gates.

- [ ] **Step 1: Create a 10-file evidence matrix with all eight dimensions per file**

For each file and dimension, populate every column required by the Evidence Artifact Contract. Sort rows by `risk_level` (`high>medium>low`), then apply the Risk ordering rule in Applicable Skills and Thinking Lenses; do not sort by `risk_if_wrong`.

- [ ] **Step 2: Run baseline validations before any edits**

Run:
- `pytest tests/python/test_floor_is_framework_neutral.py tests/python/test_profile_naming.py tests/python/test_pin_hygiene.py tests/python/test_doc_links.py -v`
- `pytest tests/python/test_example_workflows.py -v`
- `bash tests/lint_workflow_shell.sh`

Expected: PASS (or documented existing failures with root-cause notes in the matrix).

- [ ] **Step 3: Decision gate for no-change eligibility**

Assign exactly one pair per file: use `decision=no-change,status=candidate` only when all eight dimensions have evidence and no unmitigated risk; use `decision=change,status=remediation-pending` for an evidence-backed gap; use `decision=change,status=blocked` when evidence, assumptions, or validation are unresolved. Route every `decision=change` file to Tasks 2-4.

- [ ] **Step 4: Confirm task completion gate**

Do not check Task 1 complete until every scoped file has a populated evidence row set, a valid decision/status pair, and `task1-decision` plus `task1-completion` entries in `gate_history`; any `status=blocked` keeps the gate open.

### Task 2: Audit/remediate base instruction surfaces across all dimensions

**Files:**
- Modify: `copilot-instructions/README.md`
- Modify: `copilot-instructions/base/instructions/ai-review-auth.instructions.md`
- Modify: `copilot-instructions/base/instructions/ai-review-iac.instructions.md`
- Modify: `copilot-instructions/base/instructions/ai-review-scripts.instructions.md`
- Modify: `copilot-instructions/base/instructions/ai-review-security.instructions.md`
- Test: `tests/python/test_floor_is_framework_neutral.py`
- Test: `tests/python/test_profile_naming.py`
- Test: `tests/python/test_pin_hygiene.py`
- Test: `tests/python/test_doc_links.py`

**Interfaces:**
- Consumes: Task 1 matrix decision/status pairs for base files.
- Produces: Base instruction evidence rows updated to `status=candidate`, `status=remediated`, or `status=blocked`, with minimal remediations validated by tests when `decision=change`.

- [ ] **Step 1: Evaluate each base file against all eight dimensions**

Capture dimension-specific evidence and assign the decision/status pair defined in Definitions for each file.

- [ ] **Step 2: Decision gate (base files)**

For each base file:
- For `decision=no-change,status=candidate`, record line-cited evidence for all dimensions and skip edit steps for that file.
- For `decision=change,status=remediation-pending`, define exact failing test nodes (positive + negative) before editing.
- For `decision=change,status=blocked`, record the blocker and keep the gate open.

- [ ] **Step 3: Add/update failing tests for contract-affecting base findings**

Run targeted nodes first and confirm failure before edits.

Examples (use only applicable node IDs):
- `pytest tests/python/test_floor_is_framework_neutral.py::test_floor_names_no_framework_revision -v`
- `pytest tests/python/test_profile_naming.py::test_documented_profile_names_are_versioned -v`
- `pytest tests/python/test_pin_hygiene.py::test_every_acw_ref_surface_explains_that_the_pr_is_the_gate -v`

- [ ] **Step 4: Apply minimal base-file remediations only for evidence-backed findings**

Keep edits surgical; do not broaden scope beyond listed base files.

- [ ] **Step 5: Validate base-file outcomes**

Run:
- `pytest tests/python/test_floor_is_framework_neutral.py tests/python/test_profile_naming.py tests/python/test_pin_hygiene.py tests/python/test_doc_links.py -v`

Expected: PASS for targeted and full task command set. After PASS, set each remediated base file to `decision=change,status=remediated`; on an unresolved scoped failure, set `decision=change,status=blocked`.

- [ ] **Step 6: Completion gate for Task 2**

Check complete only when each base file’s per-file aggregate (computed from its eight rows using the Evidence Artifact Contract aggregation rule) is `decision=no-change,status=candidate` or `decision=change,status=remediated`, Task 2 gate entries are appended to `gate_history`, and no base file aggregate is `status=blocked`. When no base file is routed to `decision=change`, append `no-remediation-required` evidence for Task 2 completion.

### Task 3: Audit/remediate profile overlays across all dimensions

**Files:**
- Modify: `copilot-instructions/profiles/baseline/README.md`
- Modify: `copilot-instructions/profiles/cms-ars-5.1/instructions/ai-review-auth-additions.instructions.md`
- Modify: `copilot-instructions/profiles/cms-ars-5.1/instructions/ai-review-iac-additions.instructions.md`
- Modify: `copilot-instructions/profiles/cms-ars-5.1/instructions/ai-review-security-additions.instructions.md`
- Test: `tests/python/test_floor_is_framework_neutral.py`
- Test: `tests/python/test_profile_naming.py`
- Test: `tests/python/test_pin_hygiene.py`
- Test: `tests/python/test_doc_links.py`

**Interfaces:**
- Consumes: Task 1 matrix decision/status pairs for profile files, base-contract expectations from Task 2, and a passed Task 2 completion gate (no base file in `status=blocked`).
- Produces: Profile overlays with consistent layering, citation integrity, misuse-resistant wording, and updated decision/status evidence.

- [ ] **Step 1: Evaluate profile files against all eight dimensions**

Explicitly verify citation integrity, overlay precedence clarity, and wording that prevents operator misuse.

- [ ] **Step 2: Decision gate (profile files)**

Per file:
- `decision=no-change,status=candidate` requires all-dimension evidence with citations;
- `decision=change,status=remediation-pending` requires both positive and negative pre-change test cases, with at least one gap-revealing assertion failing before edits;
- `decision=change,status=blocked` requires a blocker reference and keeps the gate open.

- [ ] **Step 3: Add/update failing tests for contract-affecting profile findings**

Run targeted failing tests first (existing and newly added nodes as needed).

- [ ] **Step 4: Apply minimal profile-file remediations**

Adjust only evidence-backed lines in the four scoped profile files.

- [ ] **Step 5: Validate profile outcomes**

Run:
- `pytest tests/python/test_floor_is_framework_neutral.py tests/python/test_profile_naming.py tests/python/test_pin_hygiene.py tests/python/test_doc_links.py -v`

Expected: PASS. After PASS, set each remediated profile file to `decision=change,status=remediated`; on an unresolved scoped failure, set `decision=change,status=blocked`.

- [ ] **Step 6: Completion gate for Task 3**

Check complete only when each profile file’s per-file aggregate (computed from its eight rows using the Evidence Artifact Contract aggregation rule) is `decision=no-change,status=candidate` or `decision=change,status=remediated`, Task 3 gate entries are appended to `gate_history`, and no profile file aggregate is `status=blocked`. When no profile file is routed to `decision=change`, append `no-remediation-required` evidence for Task 3 completion.

### Task 4: Audit/remediate sync workflow trust boundaries, resilience, and pin hygiene

**Files:**
- Modify: `examples/workflows/copilot-instructions-sync.yml`
- Test: `tests/python/test_pin_hygiene.py`
- Test: `tests/python/test_doc_links.py`
- Test: `tests/python/test_example_workflows.py`

**Interfaces:**
- Consumes: Task 1 matrix decision/status pair for the sync workflow, cross-file guidance from Tasks 2-3, and a passed Task 3 completion gate (no profile file in `status=blocked`).
- Produces: Sync workflow with explicit least-privilege boundaries, resilient failure handling, coherent pin guidance, and updated decision/status evidence.

- [ ] **Step 1: Evaluate the sync workflow against all eight dimensions**

Required checks: permissions scope, token usage, branch/PR gating, failure notices, stale-file cleanup logic, clarity of operator setup guidance, and pin-hygiene language.

- [ ] **Step 2: Decision gate (sync workflow)**

- For `decision=no-change,status=candidate`, record full-dimension evidence with line citations.
- For `decision=change,status=remediation-pending`, define positive and negative tests and expected safe behavior before edits; run both pre-change and ensure at least one gap-revealing assertion fails before edits.
- For `decision=change,status=blocked`, record the blocker and keep the gate open.

- [ ] **Step 3: Add/update failing tests for contract-affecting sync findings**

Run at least these targeted pin-hygiene nodes when applicable:
- `pytest tests/python/test_pin_hygiene.py::test_every_acw_ref_surface_explains_that_the_pr_is_the_gate tests/python/test_pin_hygiene.py::test_acw_ref_values_are_main_or_a_sha_never_a_tag tests/python/test_pin_hygiene.py::test_no_acw_ref_line_suggests_a_tag_in_a_trailing_comment -v`

- [ ] **Step 4: Apply minimal workflow remediations**

Edit only evidence-backed lines in `examples/workflows/copilot-instructions-sync.yml`.

- [ ] **Step 5: Validate sync workflow outcomes**

Run:
- `pytest tests/python/test_pin_hygiene.py tests/python/test_doc_links.py tests/python/test_example_workflows.py -v`
- `bash tests/lint_workflow_shell.sh`

Expected: PASS. After PASS, set a remediated workflow to `decision=change,status=remediated`; on any unresolved failure, set `decision=change,status=blocked` and keep Task 4 open.

- [ ] **Step 6: Completion gate for Task 4**

Check complete only when the workflow file’s per-file aggregate (computed from its eight rows using the Evidence Artifact Contract aggregation rule) is `decision=no-change,status=candidate` or `decision=change,status=remediated`, required validations pass, Task 4 gate entries are appended to `gate_history`, and the aggregate is not `status=blocked`. When the workflow is not routed to `decision=change`, append `no-remediation-required` evidence for Task 4 completion.

### Task 5: Cross-file consistency + final decision/status evidence gate

**Files:**
- Verify: `copilot-instructions/README.md`
- Verify: `copilot-instructions/base/instructions/ai-review-auth.instructions.md`
- Verify: `copilot-instructions/base/instructions/ai-review-iac.instructions.md`
- Verify: `copilot-instructions/base/instructions/ai-review-scripts.instructions.md`
- Verify: `copilot-instructions/base/instructions/ai-review-security.instructions.md`
- Verify: `copilot-instructions/profiles/baseline/README.md`
- Verify: `copilot-instructions/profiles/cms-ars-5.1/instructions/ai-review-auth-additions.instructions.md`
- Verify: `copilot-instructions/profiles/cms-ars-5.1/instructions/ai-review-iac-additions.instructions.md`
- Verify: `copilot-instructions/profiles/cms-ars-5.1/instructions/ai-review-security-additions.instructions.md`
- Verify: `examples/workflows/copilot-instructions-sync.yml`
- Test: `tests/python/test_floor_is_framework_neutral.py`
- Test: `tests/python/test_profile_naming.py`
- Test: `tests/python/test_pin_hygiene.py`
- Test: `tests/python/test_doc_links.py`
- Test: `tests/python/test_example_workflows.py`

**Interfaces:**
- Consumes: Passed completion gates and completed evidence/validation outputs from Tasks 2-4 (no scoped file in `status=blocked`).
- Produces: Final all-dimensions decision/status pairs for the ten scoped files, with rationale and reproducible validation evidence.

- [ ] **Step 1: Run cross-file consistency review**

Confirm base/profile/workflow language is internally consistent for severity semantics, compliance framing, and operator instructions.

- [ ] **Step 2: Run final validation command set**

Run:
- `pytest tests/python/test_floor_is_framework_neutral.py tests/python/test_profile_naming.py tests/python/test_pin_hygiene.py tests/python/test_doc_links.py tests/python/test_example_workflows.py -v`
- `bash tests/lint_workflow_shell.sh`

Expected: PASS.

- [ ] **Step 3: Final decision gate (required before commit/no-op closure)**

For each of the ten scoped files, confirm exactly one final pair:
- `decision=no-change,status=approved`: all eight dimensions have complete evidence, cross-file consistency passed, and validation references pass.
- `decision=change,status=remediated`: change rationale, failing pre-change evidence, passing post-change evidence, cross-file consistency passed, and validation references pass.
- `decision=change,status=blocked`: any closure gate is unresolved; record the blocker and do not close the task.

Append `task5-cross-file-consistency`, `task5-final-validation`, and `task5-final-decision` to `gate_history` in the exact serialized order during this step. Append `task5-final-closure` only in Step 6. If a finding recurred or validation failed, populate `invalid_assumption` and `replacement_assumption` before closure.

- [ ] **Step 4: Record final evidence summary**

Publish a concise per-file outcome table with: `file`, `decision`, `status`, dimensions covered, tests run, residual risk, `gate_history`, `invalid_assumption`, and `replacement_assumption`.

- [ ] **Step 5: Commit only if scoped files or directly related tests changed**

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
  .superpowers/sdd/2026-12-09-audit-catalog-section-3-all-dimensions/final-summary.md
git commit -m "chore(audit): complete section-3 all-dimensions audit plan execution" \
  -m "Co-authored-by: Copilot <223556219+Copilot@users.noreply.github.com>"
```

- [ ] **Step 6: Final closure gate (after commit or explicit no-op)**

Close Task 5 only after Steps 3-5 are complete and one of the following is recorded as evidence: `commit:<sha>` for a scoped commit, or `no-op` when no scoped files/tests changed. Append `task5-final-closure` to `gate_history` with evidence `["commit:<sha>"]` or `["no-op"]`.
