# AI test classifier

`uses: navapbc/ai-common-workflows/workflows/test-classifier@<commit-sha>` — a
composite action that triages the failing tests on a pull request and posts
one advisory PR comment when there is something to triage. Pin to a commit SHA
([why](security.md)).

## The problem it solves

When CI goes red, the expensive failure mode is not the red build — it is
fixing the wrong side of the failure: relaxing a test that correctly caught a
regression (shipping the bug with a green checkmark), "fixing" application
code to satisfy a stale assertion, or burning an afternoon chasing a timeout
that was never a code problem. The classifier answers one question for every
failing test — *is the test wrong, or is the code wrong?* — before anyone
writes a patch:

| Verdict | Meaning | What a human should do |
|---|---|---|
| `APPLICATION_BUG` | The app regressed; the test caught a real defect. | Fix the CODE — don't relax the test. |
| `TEST_BUG` | The app is correct; the test is stale. | Fix the TEST. |
| `FLAKY_FAILURE` | Non-deterministic; would pass on re-run. | Re-run to confirm, then deflake. |
| `ENVIRONMENT_ISSUE` | Infrastructure: timeout, missing service, runner OOM. | Fix the env / re-run. |

Each verdict carries a category (visual drift / behavioral drift / E2E
form-flow drift), a confidence, and a one-line rationale. The classifier is
**diagnostic only** — it never edits code or tests — and **advisory** by
default: the comment posts and the job stays green.

## Quickstart

```yaml
# .github/workflows/ai-test-classifier.yml
name: AI test classifier
on:
  pull_request:
    types: [opened, synchronize, reopened]
permissions:
  contents: read
  pull-requests: write
jobs:
  classify:
    runs-on: ubuntu-latest
    timeout-minutes: 30
    steps:
      - uses: actions/checkout@3d3c42e5aac5ba805825da76410c181273ba90b1 # v7.0.1
        with: { ref: "${{ github.event.pull_request.head.sha }}" }
      - uses: navapbc/ai-common-workflows/workflows/test-classifier@<commit-sha> # v1.x.x
        with:
          anthropic-api-key: ${{ secrets.ANTHROPIC_API_KEY }}
```

Bedrock, Vertex, Azure OpenAI, and custom gateways use the same endpoint
inputs as the security review — see [private-endpoints.md](private-endpoints.md).

## OBSERVED vs INFERRED — and why it matters for security

By default (`run-suite: true`) the AI agent locates, installs, and **runs the
repository's test suite** on the runner, then classifies the failures it
actually observed (`OBSERVED`). That is executing the PR's code. Two
consequences:

- **The AI phase holds no SCM token** (same phase split as the review engine),
  so the executed code and the prompt-exposed diff can't reach a repo-write
  credential. See [architecture.md](architecture.md).
- **Untrusted fork PRs never run.** On the `pull_request` event the action
  skips a fork PR with a notice, the same guard the review action uses:
  GitHub withholds secrets and issues a read-only token there, and OBSERVED
  mode would otherwise execute the fork's code. Trigger on `pull_request`
  (never `pull_request_target`). To classify a fork PR anyway, a maintainer
  can dispatch the workflow manually with `pr-number` and `base-ref`, ideally
  with `run-suite: false` for a read-only `INFERRED` pass that predicts
  failures from the diff without executing anything.

The posted comment is labeled **Observed** or **Inferred** so a prediction is
never mistaken for a real run. The agent falls back to INFERRED on its own
when the suite can't run (no test command, missing toolchain) — and never
applies IaC test suites without a guaranteed teardown (see the skill's IaC
ladder in `engines/test-classifier/skills/base/test-classifier.md`).

## Clean PRs stay quiet

When nothing needed triage, the classifier posts nothing. The job's own check
already shows that it ran, and a "no action required" comment on every green
push is one more bot comment in a PR timeline that is already full of them —
which is how teams stop reading the one verdict that matters. The run log says
what happened:

```
[test-classifier] Nothing needed triage; not posting a comment. The job's own
check is the signal that it ran. Set post-when-clean /
AI_REVIEW_POST_WHEN_CLEAN=true to post the 'no action required' comment anyway.
```

One clean run still posts: the one that supersedes a verdict. If an earlier
push on the same PR got a verdict comment and a later push comes back clean,
the classifier posts "no action required" so the stale verdict is not the last
thing a reviewer sees. It never edits or hides earlier comments, so this is
how a fix becomes visible. It checks the PR's newest classifier comment before
staying quiet, and a clean push after a no-action comment posts nothing, so
clean pushes never chain. If that lookup fails, the run stays quiet.

Set `post-when-clean: true` to post the true negative on every clean run
instead. The reason to want it is the feedback loop below: a true negative's
👍/👎 reaction is the only signal it can produce, so a team actively measuring
the classifier's precision may prefer the comment to the silence. Verdicts
always post, whatever the setting. The `result` output reports `NO_ACTION`
either way.

## The feedback loop

The comment ends with a **React 👍 if right / 👎 if wrong** ask (on a 👎,
reply with a one-line reason). Reactions and replies are harvestable off the
GitHub API, which is how a team measures classifier precision over time and
decides whether to trust it with more (e.g. gating). Nothing in this repo
depends on any particular metrics backend. True negatives only enter that loop
with `post-when-clean: true` (see above).

## Inputs

Endpoint inputs are shared with the security review and apply per tool:
`bedrock` → `claude` or `codex`; `vertex` → `claude`; `azure` → `codex`;
`copilot-provider-*` → `copilot`.

| Input | Default | Description |
|---|---|---|
| `ai-tool` | `claude` | `claude` \| `codex` \| `copilot` |
| `anthropic-api-key` | — | Anthropic key (claude, provider=api) |
| `openai-api-key` | — | OpenAI key (codex) |
| `github-token` | `${{ github.token }}` | Token to post the comment (`pull-requests: write`) |
| `post-comment` | `true` | Post the one classification comment |
| `post-when-clean` | `false` | Post the "no action required" comment on every clean run. Off by default: the job's own check already shows the classifier ran, so a green PR gets no comment, except a clean push that supersedes an earlier verdict. Turn it on to keep every true negative in the 👍/👎 feedback loop. Verdicts always post |
| `gate` | `false` | Fail the job when failing tests were classified |
| `dry-run` | `false` | Print the plan; no AI call |
| `pr-number` | event PR | Override the PR number. Off a `pull_request` event, set `base-ref` too |
| `base-ref` | event base | Branch to diff against. Required with `pr-number` on a non-`pull_request` event |
| `run-suite` | `true` | OBSERVED (run the suite) vs `false` = INFERRED (diff-only, never executes) |
| `max-turns` | `80` | Agentic turn budget for the suite run |
| `suite-timeout-seconds` | `1500` | Hard wall-clock ceiling on the AI call |
| `provider` | `api` | `api` \| `bedrock` \| `vertex` \| `azure` |
| `model` | — | Model override; Bedrock model ID (bedrock; required for codex) or Azure deployment name (azure) |
| `aws-region` | — | Region for provider=bedrock |
| `vertex-project-id` / `vertex-region` | — | provider=vertex |
| `azure-openai-endpoint` / `azure-openai-api-key` / `azure-openai-api-version` | — / — / `2024-10-21` | provider=azure |
| `anthropic-base-url` / `openai-base-url` | — | Custom gateway endpoint |
| `copilot-provider-base-url` / `-type` / `-api-key`, `copilot-model` | — | ai-tool=copilot BYOK |
| `install-cli` / `cli-version` | `true` / pinned | npm-install the AI CLI on the runner. `cli-version` defaults to a version **pinned in the action** — an agentic CLI that reads untrusted PR content should not float. Override with an exact version, or `latest` to opt back into floating (logged as a warning) |

## Outputs

| Output | Description |
|---|---|
| `result` | `CLASSIFIED` \| `NO_ACTION` |
| `classification-json` | Path to the classifications JSON on the runner |

## Requirements

- Check out the PR head before the action (see quickstart). Add
  `persist-credentials: false` for the strongest token isolation
  ([security.md](security.md)).
- `permissions: { contents: read, pull-requests: write }`; drop
  `pull-requests: write` when `post-comment: false`.
- Runner tooling: Node.js (AI CLI), `python3`, and `gh` when posting — all
  present on GitHub-hosted runners. OBSERVED mode additionally bootstraps
  whatever the classified repo's own suite needs, best-effort from its
  lockfiles/CI config.
- Set a job `timeout-minutes` (the quickstart uses 30): installing deps and
  running a suite is slower than a diff-only review.

## Keep it decoupled

Run the classifier as its own workflow, in parallel with your build. Don't
`needs:` it from the build pipeline and don't make it a required check until
its 👍-rate has earned that — advisory first is the design.

## Local use

The engine runs standalone from a checkout of the repo being classified:

```bash
export AI_REVIEW_TOOL=claude
bash <path-to>/engines/test-classifier/harness/ai-test-classifier            # unpushed work, report-only
bash <path-to>/engines/test-classifier/harness/ai-test-classifier --pr 41 --post-comment
```

Flags and environment are documented in the
[engine README](../engines/test-classifier/README.md).
