---
name: context-promotion
description: Proposes edits to a repo's project context file, and a decision record where one is earned, from a finished ticket's grounding document and merged change. Use when a ticket is about to close.
disable-model-invocation: true
---

Before a ticket closes, find what it taught the team that will outlast it, and propose it for the **project context file**: the one short file of facts about this project's domain and data that every later interview and every testing agent reads.

Most tickets teach nothing lasting. "Nothing to promote" is the usual result and a correct one. Every entry is read on every later ticket, so an entry that restates the code or records a passing detail costs more than it gives.

The sections, the entry format and the rules of the file are in [PROJECT-CONTEXT.md](PROJECT-CONTEXT.md).

## Read first

1. The ticket and all its comments, including those written after work started. A correction from the reporter after a first fix is the richest source there is.
2. The grounding document, if the ticket has one. Look for `.grounding-documents/grounding-<ticket key>.md` at the repo root, then in the ticket's attachments and comments. Git ignores that folder, so open the file by its path: a search that honors `.gitignore` will not find it.
3. The merged change: the diff, the tests it added or changed, and the pull request description.
4. The project context file, and the decision records for the area the change touches.

## What earns a place

A fact is proposed only when all four hold.

- **It outlasts the ticket.** It will still be true, and still matter, when this change is forgotten.
- **Code and tests cannot show it.** What a partner or upstream system really sends and expects. How much traffic arrives. A case that is ruled out, and why. What a word means to the people who use it. Where a mistake costs the most. What the code does is already in the code.
- **A person confirmed it.** The grounding document marks it as told, or a person said it on the ticket or the pull request. Give that person's role and the date in the entry, not their name: the file is kept in the repo. A fact that only you inferred is not proposed. List it as a question for the reviewer.
- **It would change a future test or design choice.**

Look hardest in four places:

- What the ticket got wrong first and then corrected.
- Open questions from the grounding document that were answered during the work.
- Entries in the project context file that the ticket contradicted. Propose the correction or the deletion.
- Cases the change deliberately does not handle.

## Decision records

Propose a decision record only when the ticket made a decision that is hard to reverse, surprising to a later reader, and the result of a real trade-off. All three, or none is proposed. Use the repo's own format and folder for decision records.

## Propose, never apply

Show each proposal in this form, and change no file yet:

```
**P1 (add | correct | delete) - <section of the project context file>**
Entry: <the entry as it would read in the file, ending with its source and the date confirmed>
Evidence: <where each part of it was said, by whom, and when>
Why it lasts: <one line>
```

Below the proposals, list what you considered and left out, one line each, with the test it failed. The reviewer needs to see what was judged, not only what passed.

If nothing qualifies, say "Nothing to promote" and still show that list.

Then stop and wait. The owner of the project context file accepts or rejects each proposal. Apply only the accepted ones, on a branch, and open a pull request for the owner to review. Do not merge it.
