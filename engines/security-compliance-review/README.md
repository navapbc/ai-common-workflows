# Review engine — embedding contract

This directory is the single source of truth for the AI security & compliance
review. The
composite GitHub Action references it in place, and the Jenkins plugin bundles
a zip of it at build time and extracts it onto the agent. Both consume it
through the contract on this page and nothing else.

## Relocatability guarantee

This engine may be copied anywhere as long as the copy keeps `_common/` a
sibling of `security-compliance-review/` (copy the `engines/` tree as a
unit). Every script
resolves internal paths from its own location (`ENGINE_HOME`), never from
the working directory or `git rev-parse`. At runtime the working directory
is the repository being reviewed. The engine writes nothing outside stdout,
stderr, explicitly requested output files (`--json-out`), and its own
temporary directories.

## Entrypoint

```
bash <engines>/security-compliance-review/harness/ai-security-compliance-review [flags]   # run from the reviewed repo's root
```

| Flag | Meaning |
|---|---|
| `--pr <n>` | Explicit PR number (otherwise discovered via the SCM CLI) |
| `--against <ref>` | Base ref for the diff (skips PR discovery) |
| `--unpushed` | Diff committed + staged work against the last push (local use; skips PR discovery) |
| `--post-comments` | Post the review with inline comments to the SCM |
| `--profile <list>` | Rubric sources, default `base`. First entry must be `base` or `none`; later entries add and win conflicts. Same as `AI_REVIEW_PROFILE` |
| `--gate` | Exit 1 when the review blocks: a HIGH or CRITICAL finding (MEDIUM and LOW are reported but do not fail the build) |
| `--json-only` | Print only the machine-readable findings JSON |
| `--json-out <file>` | Also write the findings JSON to a file |
| `--post-only --pr <n> --json-in <file>` | Post a previously produced JSON; no AI call |
| `--dry-run` / `-n` | Print the plan; no AI call |
| `--no-block` | Always exit 0 (neutralizes `--gate` and runtime failures) |
| `--no-adjudicate` | Force adjudication off |
| `--jobs <n>` | Fan-out concurrency (default 4) |
| `--list-batches` | Print the batch plan; no AI call |

The `--json-out` / `--post-only` pair splits a run into an AI phase (no SCM
access, no SCM token) and a post phase that holds the token (no AI). This is
how both shipped front ends keep the token out of the phase that reads
untrusted PR content. It is a process boundary, not a sandbox — nothing here
constrains the network.

## Environment

| Variable | Required | Meaning |
|---|---|---|
| `AI_REVIEW_TOOL` | yes | `claude` \| `codex` \| `copilot` |
| `AI_REVIEW_PROVIDER` | no | `api` (default) \| `bedrock` (claude or codex) \| `vertex` (claude) \| `azure` (codex) |
| `AI_REVIEW_PROFILE` | no | Ordered list of rubric sources, first entry `base` (default) or `none`, then profile names / directory paths: `base`, `base,cms-ars-5.1`, `none,my-everything`. Sources layer in order, each only adding to what is above it, and the last listed wins a conflict. `finding-adjudication.md` is always read from `skills/base/` and is outside this list — see [docs/profiles.md](../../docs/profiles.md) |
| `AI_REVIEW_MODEL` | no | Model override (`--model`); Bedrock model ID (bedrock; required for codex) or Azure deployment name (azure) |
| `ANTHROPIC_API_KEY` | claude+api | Public Anthropic API key |
| `OPENAI_API_KEY` | codex | Public OpenAI API key |
| `ANTHROPIC_BASE_URL` / `OPENAI_BASE_URL` | no | Custom/gateway endpoints, passed through |
| `AWS_REGION` | bedrock | Plus an ambient AWS credential source |
| `ANTHROPIC_VERTEX_PROJECT_ID`, `CLOUD_ML_REGION` | vertex | Plus ambient GCP ADC |
| `AZURE_OPENAI_ENDPOINT` | azure | Azure resource endpoint; `OPENAI_BASE_URL` is derived from it + the deployment |
| `AZURE_OPENAI_API_KEY`, `AZURE_OPENAI_API_VERSION` | azure | Key (→`OPENAI_API_KEY`) and REST API version (default `2024-10-21`) |
| `COPILOT_PROVIDER_BASE_URL`, `COPILOT_PROVIDER_TYPE`, `COPILOT_PROVIDER_API_KEY`, `COPILOT_MODEL` | copilot BYOK | Passed through to the copilot CLI (talks directly to your endpoint) |
| `AI_ADJUDICATION` | no | `off` (default) \| `self` \| `independent`. Off because a current model verifies its own work unprompted; instructing it to costs tokens without reducing findings, measured on `tests/corpus`. Turn it on for an older pinned model, for `codex`/`copilot`, or if you measure a benefit on your own code |
| `AI_ADJUDICATION_MODEL` | no | Model for the independent pass only |
| `AI_REVIEW_JOBS` | no | Fan-out concurrency (default 4) |
| `AI_REVIEW_BATCH_BY` | no | `dir` (default) \| `file` |
| `AI_REVIEW_BATCH_MIN_FILES` | no | Fan-out threshold (default 10) |
| `AI_REVIEW_CONTEXT_BUDGET` | no | Ceiling on context files the model may load beyond the diff (default 15). Stated to the model in a CONTEXT BUDGET prompt block; fan-out workers narrow it per batch |
| `AI_REVIEW_SCM` | no | SCM backend under `../_common/scm/` (default `github`) |
| `AI_REVIEW_CLI_NATIVE_AUTH` | no | Set to `1` when the AI CLI holds its own interactive login and no API key is in the environment. The run then uses that login against the **public** endpoint and warns each time. Never inferred; `provider=api` only; **refused in CI** (`CI`, `GITHUB_ACTIONS`, `JENKINS_URL` or `BUILD_ID`) |
| `AI_REVIEW_POST_WHEN_CLEAN` | no | Post a review when there are no findings (default `false`). A clean PR already has the job's own check; the default keeps the reviewer quiet rather than acknowledging every green PR. Findings always post, and a `REQUEST_CHANGES` review always posts |
| `AI_REVIEW_MAX_COMMENTS` | no | Limit on inline comments per review (default 50; `0` = no limit). Over the limit, the highest-severity findings stay inline and the rest are listed in the review body under a heading saying the limit was reached; the gate still accounts for every finding |
| `GITHUB_TOKEN` / `GH_TOKEN` | posting | Auth for `gh`; `GH_HOST` for GitHub Enterprise |
| `CI`, `NO_COLOR` | no | Output plumbing |

## Runtime dependencies

- Always: `bash` ≥ 3.2, `git`, standard POSIX tools (`awk`, `sed`, `xargs`)
- The selected AI CLI on `PATH`: `claude`, `codex`, or `copilot`
- When posting to GitHub (`--post-comments` / `--post-only`): `gh`, `python3`
- Fan-out JSON merging: `python3`

## Second entrypoint: codebase audit

`harness/ai-security-compliance-audit` audits an **existing codebase** rather
than a change to one — same rubric, same severities, same findings JSON,
different question. It is local and ad-hoc by design: no composite action, no
Jenkins step, no posting, no SCM token, and it never gates. Run it from the
root of the repo being audited:

```
bash <engines>/security-compliance-review/harness/ai-security-compliance-audit [flags] [<path>...]
```

| Flag | Meaning |
|---|---|
| `<path>...` | Limit the audit to these files/directories (default: whole repo) |
| `--profile <list>` | Rubric sources, default `base`. Must start with `base` or `none`; later entries add and win conflicts |
| `--include <glob>` / `--exclude <glob>` | Narrow within the scope (repeatable) |
| `--max-file-bytes <n>` | Skip files larger than n bytes (default 262144) |
| `--list-files` | Print the files in scope; no AI call |
| `--list-batches` / `--dry-run` | Print the plan and expected call count; no AI call |
| `--doctor` | Check bash, git, python3, the AI CLI, credentials, endpoint, profile and output directory; report what is missing. No AI call, no git repo needed. Exit 1 when not ready |
| `--resume` | Continue the newest complete bundle for this repo: unchanged files are skipped by content fingerprint, changed files are re-audited, and stale findings for deleted or untracked files are removed. Requires `--output-parent-dir`; if no complete bundle exists, a new one starts. |
| `--yes` / `-y` | Skip the token-cost confirmation (also `AI_AUDIT_ASSUME_YES=1`). Required when stdin is not a TTY |
| `--output-parent-dir <dir>` | **Required** for a real run. An existing directory; a `<repo>-<YYYYMMDD>-<NN>` bundle is created inside it per run. Not required by `--dry-run` / `--list-files` / `--list-batches` / `--json-only` |
| `--json-out <file>` / `--md-out <file>` | Also write artifacts to paths you name |
| `--json-only` | Print only the findings JSON |
| `--jobs <n>` / `--no-adjudicate` | Concurrency; skip adjudication |

Scope comes from `git ls-files`, so untracked and gitignored files are never
audited; binaries and oversized files are skipped with a printed reason.
Tracked symlinks, files under symlinked directories, and paths with newline,
tab, or `|` characters are skipped and recorded with explicit reasons.
`--gate`, `--post-comments`, `--against` and the other PR-scoped flags are
rejected with a pointer to the review entrypoint.

The audit's result marker vocabulary is `AUDIT_CLEAN|AUDIT_FINDINGS`, but its
JSON keeps the review's `review_action` values (`APPROVE`/`COMMENT`) so
`fold_review_json.py`, adjudication and `gate_verdict.py` need no special case.

Consumer-facing quickstart: [docs/codebase-audit.md](../../docs/codebase-audit.md).

## Exit codes

| Code | Meaning |
|---|---|
| 0 | APPROVE, or findings in advisory (non-gate) mode; also `--dry-run`, `--no-block` |
| 1 | `--gate` with a blocking review, or unrecoverable runtime error (fail-safe) |
| 2 | Configuration error (bad flags; `AI_REVIEW_TOOL`/provider invalid) |

## Layout

```
harness/ai-security-compliance-review        thin entrypoint (prompt, profiles, posting; also the
                            fan-out worker entry) — sources ../_common
skills/base/*.md            framework-neutral review rubric base, inlined at dispatch time
skills/profiles/<name>/     per-compliance-framework rubric additions/overrides (AI_REVIEW_PROFILE)

../_common/                 the shared runtime (see ../_common/CONTRACT.md):
  harness/core.sh           flags, tool invocation, markers, adjudication, fan-out
  harness/gate_verdict.py   the one decision on whether a review blocks —
                            shared with the composite action
  harness/write_audit_report.py  the audit's report bundle: findings-first
                            _INDEX.md plus one doc per directory
  harness/fold_review_json.py  merges per-batch findings JSON (fan-out)
  endpoints.sh              provider → CLI env mapping + validation + audit line
  scm/github.sh + github_payload.py  PR discovery + review posting (SCM seam)
```
