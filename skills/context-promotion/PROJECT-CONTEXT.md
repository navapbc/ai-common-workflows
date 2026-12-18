# Project context file

One short file per project, version controlled, named `PROJECT-CONTEXT.md` at the repo root unless the team chooses another place. It holds facts about the project's domain and data that outlast a ticket and that the repo does not already show. The next interview does not ask for them again, and the next testing agent does not write tests for cases they rule out.

## Template

```md
# Project context: <project>

Owner: <role>.

Facts about this project's domain and data that outlast a ticket. How to work in this repo is in
<agent instruction file>. Why a decision was made is in <decision record folder>.

## Data

Each data shape that crosses the system boundary: who produces or consumes it, what a real one
looks like, and how hardened it is.

- <entry>. Source: <role, organization or ticket>. Confirmed: <date>.

## Traffic

Expected volume and the kinds of traffic.

## Cannot happen

Edge cases that are ruled out, each with the reason. A testing agent writes no test for these.

- <case>, because <reason>. Source: <role, organization or ticket>. Confirmed: <date>.

## High-risk areas

Where a mistake would cost the most. If the team has a rule for when a whole change is high-risk,
state it first.

## Terms

Words with a specific meaning in this project. If the repo keeps a glossary, link to it here and
do not repeat its entries.
```

## Rules

- An entry is one or two lines and ends with its source and the date it was last confirmed.
- A source is a role, an organization or a ticket, never a person's name.
- Entries are facts, not instructions. Instructions belong in the agent instruction file.
- An entry states what is true now. The history of how the team found out stays on the ticket.
- When a ticket contradicts an entry, correct the entry before the work continues.
- Delete an entry nobody can confirm.
- A decision that needs its reasoning kept goes in a decision record, not here.
- A section with no entries says "Nothing recorded".
