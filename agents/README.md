# Agents

Agent definitions for Claude Code. A definition is one Markdown file that fixes an agent's instructions, the tools it may use and the skills it starts with, so that every engineer and every session that delegates to it starts the same agent and nobody improvises its brief.

| Agent | What it does |
|---|---|
| [testing-agent](testing-agent.md) | Writes the tests for the change made for one ticket, as an agent that did not write the code. It works from the [test-generation](../skills/test-generation/SKILL.md) and [good-test-rubric](../skills/good-test-rubric/SKILL.md) skills. |

## Install

1. Copy the definition into your agents directory. For Claude Code that is `~/.claude/agents/` for every project, or `.claude/agents/` inside one repo.
2. Install the skills it names, as [skills/README.md](../skills/README.md#install) says. A skill that is not installed is not loaded.

How the skills reach the agent depends on how it is started. Checked with Claude Code 2.1.348: a sub-agent starts with the full text of the skills its `skills` field names. A session started with `--agent` starts with only their names and descriptions, so the definition tells the agent to load both before anything else.

Pin to a commit, as for everything else in this repo.

## Start the testing agent

There are two ways. Which one a change needs depends on its risk level: how much is at stake if the change is wrong. The agent does not guess that level. ["The risk level"](../skills/test-generation/SKILL.md#the-risk-level) in the test-generation skill says where it comes from. Write it on the ticket, so that every session reads the same one.

| Way | How | Use it for |
|---|---|---|
| **A separate session** | The engineer runs `claude --agent testing-agent` in the repo and gives it the ticket. | A high-risk change. No other agent writes the task message or relays the result. |
| **A sub-agent** | Another session delegates to `testing-agent`. The sub-agent starts with a fresh context, not a copy of that session's conversation. | A change that the ticket or the engineer names as low or medium-risk, where a shorter loop matters more. |

In both, start the agent in the checkout that holds the change: the code is written there, committed or not. Tests that come before the code (red-first) are the one exception, and there the agent starts before the change exists. A change is everything done for one ticket, not one line or one commit.

Give the agent the ticket as a file or as text, and the base: the branch or commit the change started from. The agent uses the base to find the files and lines the change touches. It stays out of those files until its list of expected behaviors is reviewed, and it later checks coverage and surviving mutants on those lines. The definition's `tools` line names no issue tracker tool. To let the agent read a ticket from its key, add your tracker's tool to that line in your copy.

Do not describe how the change works: the agent takes its expected results from the ticket, its grounding document and the project context file, and a description of the code would lead it to test what the code does. It reads no plan either. A requirement decided after the grounding interview, for example while the change was planned, goes into the grounding document under ["Decided after the interview"](../skills/grounding-interview/GROUNDING-DOCUMENT.md), where the agent reads it.

The skill stops twice for a person: to confirm the procedure, and to review the list of expected behaviors before any test is written. A sub-agent cannot wait for a person, so as a sub-agent the agent does not stop. It goes on with its own list, takes no answer from the session that started it, and starts its report by saying that no person reviewed the list. The review then happens once, when the engineer reads the report. This is one reason the sub-agent is for lower-risk changes, and a sub-agent that is started on a high-risk change says so at the start of its report.

### Which session starts the sub-agent

The session that starts the sub-agent writes its task message and receives its report. So it matters whether that session wrote the code.

- **A session that did not write the code.** Prefer this. One session coordinates the work: it starts a coding agent and the testing agent as separate sub-agents, and writes no code itself. Its task message to the testing agent holds the ticket, the base commit and the procedure, and nothing the coding agent said about the change. It passes each report on as written, and it does not answer the testing agent's questions for the engineer. This repo holds no definition for such a session yet.
- **The session that wrote the code.** This works, and it is the weaker choice. The agent whose code is tested writes the task message and receives the report, so it can describe its implementation on the way in and shorten a finding on the way out.

The testing agent follows the same rules under either. It ignores a description of the implementation, takes no behavior or answer from the session that started it, and gives each finding in full so that the report can be passed on as written. Read the task message and the report yourself when the session that wrote the code started the agent.

## What the definition does not fix

- **The model.** The definition names none, so the agent runs on the session's model. Pin one in your own copy if your team needs every run to use the same model.
- **Who may edit tests.** The definition lets this agent write test files. Refusing every other agent is the job of the [protect-tests hook](../hooks/protect-tests/README.md).
- **Other tools.** These files are for Claude Code. Another agent tool needs its own form of the definition.
