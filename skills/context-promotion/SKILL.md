---
name: context-promotion
description: Proposes edits to a repo's project context file, and a decision record where one is earned, from a ticket's grounding document and the change on its pull request. Use on a pull request before it is merged.
disable-model-invocation: true
---

Before a pull request is merged, find what its ticket taught the team that will outlast it, and propose it for the **project context file**: the one short file of facts about this project's domain and data that every later interview and every testing agent reads. The entries go on the same pull request, where they are reviewed with the change.

Most pull requests teach nothing lasting. "Nothing to promote" is the usual result and a correct one. Every entry is read on every later ticket, so an entry that restates the code or records a passing detail costs more than it gives.

The sections, the entry format and the rules of the file are in [PROJECT-CONTEXT.md](PROJECT-CONTEXT.md).

## Read first

1. The ticket and all its comments, including those written after work started. A correction from the reporter after a first fix is the richest source there is.
2. The grounding document, if the ticket has one. Look for `.grounding-documents/grounding-<ticket key>.md` at the repo root, then in the ticket's attachments and comments. Git ignores that folder, so open the file by its path: a search that honors `.gitignore` will not find it.
3. The change on the pull request's branch: the diff against the base branch, the tests it adds or changes, and the pull request's description and review comments if it is open.
4. The project context file, and the decision records for the area the change touches.

## What earns a place

A fact is proposed only when all four hold.

- **It outlasts the ticket.** It will still be true, and still matter, when this change is forgotten.
- **The repo does not already show it.** Before you propose a fact, search the repo for it as it stands on the pull request's branch: the code and its comments, the tests, the settings and the docs. A fact that is stated or encoded there is not proposed, even when it is about a partner or an upstream system. List it as left out, with the file that shows it. What usually remains is what a repo rarely holds: how much traffic arrives, a case that is ruled out and why, what a word means to the people who use it, where a mistake costs the most, and what a partner really sends where no file says so.
- **A person confirmed it.** The grounding document marks it as told, or a person said it on the ticket or the pull request. Give that person's role and the date in the entry, not their name: the file is kept in the repo. A fact that only you inferred is not proposed. List it as a question for the reviewer.
- **It would change a future test or design choice.**

Look hardest in four places:

- What the ticket got wrong first and then corrected.
- Open questions from the grounding document that were answered during the work.
- Entries in the project context file that the ticket contradicted. Propose the correction or the deletion.
- Cases the change deliberately does not handle.

## Decision records

Propose a decision record only when the ticket made a decision that is hard to reverse, surprising to a later reader, and the result of a real trade-off. All three, or none is proposed. Use the repo's own format and folder for decision records. The header of the project context file names the folder. If it names none, say so in the proposal and ask the user where the record goes. Do not choose or create a folder yourself.

## Propose first

Show each proposal in this form, and change no file yet:

```
**P1 (add | correct | delete) - <section of the project context file>**
Entry: <the entry as it would read in the file, ending with its source and the date confirmed>
Evidence: <where each part of it was said, by which role, and when>
Why it lasts: <one line>
```

Below the proposals, list what you considered and left out, one line each, with the test it failed. The reviewer needs to see what was judged, not only what passed.

If nothing qualifies, say "Nothing to promote" and still show that list.

Then stop and wait for the user to say which proposals go on the pull request.

## Put the result on the pull request

1. Apply the proposals the user kept to the project context file on the pull request's branch. They are reviewed and merged with the change. Do not open a separate pull request for them.
2. Write a "Context promotion" section for the pull request description. It gives the result, which is either "Nothing to promote" or each entry with its evidence. Then it lists any questions for the reviewers, and what was left out. Add the section to the description if the pull request is open and you can edit it. Otherwise give the text to the user.

That section is the record that this skill ran. A reviewer who finds a pull request without one asks for it.

Each entry is accepted or rejected in the pull request's review. Remove a rejected entry from the branch before the merge.

A correction that arrives after the merge is promoted on the pull request that fixes it.
