# Skills

Agent skills a person runs in an interactive session. They are separate from the rubric files under
`engines/<workflow>/skills/`, which a CI workflow loads without a person present.

| Skill | What it does |
|---|---|
| [grounding-interview](grounding-interview/SKILL.md) | Interviews the person who knows a ticket's requirements and writes the grounding document that planning and testing agents read. |
| [context-promotion](context-promotion/SKILL.md) | When a ticket is about to close, proposes what it taught the team for the repo's project context file. Proposes only; a person accepts or rejects each edit. |

Each skill is one folder with a `SKILL.md` and the files it links to. Neither depends on another skill.

## Install

Copy the skill's folder into your agent's skills directory. For Claude Code that is
`~/.claude/skills/` for every project, or `.claude/skills/` inside one repo. Then start it by name,
for example `/grounding-interview`.

Pin to a commit, as for everything else in this repo: copy from a checkout at a known SHA, and copy
again when you choose to update.
