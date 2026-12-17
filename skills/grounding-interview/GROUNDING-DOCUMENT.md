# Grounding document

One per ticket. It lasts as long as the ticket does and is kept on the ticket, not in the repo.

## Sources

End every statement with where it came from, so the person who signs off can see what to check:

- `(told: <name or role>)` a person said it in the interview or on the ticket. What a ticket says about the code is not told: check it against the code and cite the repo.
- `(repo: <path>)` the repo states it, and it is about how this system behaves. For another repo of the system, put its name before the path.
- `(assumed in repo: <path>)` the repo states it, but it is about something outside the repo, such as what a partner sends. Each one is also an open question until a person confirms it.
- `(inferred)` nobody said it and the repo does not state it. Keep these few. Each one is repeated under "Inferred, not confirmed".

## Template

```md
# Grounding document: <ticket key> <ticket title>

Interview date: <date>. Answered by: <names and roles>. Sign-off: <name, date, or "pending">.

## Business requirements

What the change must do, for whom, and why. One statement per line.

## Out of scope

What it must not do, or does not need to handle.

## Traffic

Expected volume and the kinds of traffic.

## Data

Each input and output the change touches: who produces or consumes it, its shape, a real example
where one was given, and how hardened it is. Data from a validated internal source needs less
defensive testing than data from outside. Where producers or consumers differ, one entry for each.

## Edge cases

For each known edge case: how likely it is with production data, and the impact if it is unhandled.
Include the cases ruled out, with the reason they cannot happen.

## High-risk areas

Where a mistake would cost the most. This decides where integration or end-to-end tests are needed.

## Open questions

What nobody in the interview could answer, each with the person or role who would know.

## Inferred, not confirmed

Every statement above marked `(inferred)`, repeated here.

## Decided after the interview

Each requirement decided after the interview date, for example while the change was planned.
One per line: `<date>: <what the change must do> (told: <name or role>)`.
```

## Rules

- Write "Nothing to record (told: <name>)" under a section the user said is empty. An empty section means it was not asked.
- Cut any statement that would not change a test or a design choice.
- Use the reporter's own words for their terms, followed by what the term means in the data.
- A requirement decided after the interview goes under "Decided after the interview", and not only
  into a plan or a conversation: testing agents read this document and no plan. The entry says what
  the change must do, never how the code does it, and carries its date and the person who decided.
  What a planning agent chose or assumed is not an entry until that person confirms it. An entry
  that answers an open question or changes a statement above names it, and the statement above
  stays as it was written.
