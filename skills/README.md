# Skills

Agent skills a person runs in an interactive session. They are separate from the rubric files under
`engines/<workflow>/skills/`, which a CI workflow loads without a person present.

| Skill | What it does |
|---|---|
| [grounding-interview](grounding-interview/SKILL.md) | Interviews the person who knows a ticket's requirements and writes the grounding document that planning and testing agents read. |
| [context-promotion](context-promotion/SKILL.md) | On a pull request, before it is merged, proposes what the ticket taught the team for the repo's project context file. The entries go on the same pull request, where the file's owner accepts or rejects each one. |
| [good-test-rubric](good-test-rubric/SKILL.md) | Defines a good test: six marks of a valuable test, six low-value types with the sign that identifies each, and when a test is rewritten or deleted. Agents that write tests and agents that review them load the same one. |
| [test-generation](test-generation/SKILL.md) | Writes the tests for the change made for one ticket, as an agent that did not write the code. Lists the expected behaviors from the ticket, its grounding document and the project context file before it reads the changed code, and reports where the code disagrees with them. Holds three procedures: code first, tests first, and code with no spec. |

Each skill is one folder with a `SKILL.md` and the files it links to. `test-generation` loads `good-test-rubric` by name, so install both. No other skill depends on another.

`good-test-rubric` and `test-generation` have no `disable-model-invocation` line, because an agent loads them: the [testing agent](../agents/README.md) starts with both or loads them by name. The other two are started by a person.

## Install

Copy the skill's folder into your agent's skills directory. For Claude Code that is
`~/.claude/skills/` for every project, or `.claude/skills/` inside one repo. Then start it by name,
for example `/grounding-interview`.

Pin to a commit, as for everything else in this repo: copy from a checkout at a known SHA, and copy
again when you choose to update.
