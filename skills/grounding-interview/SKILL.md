---
name: grounding-interview
description: Interviews the person who knows a ticket's requirements and writes the grounding document that planning and testing agents read. Use before tests are planned for a new feature, a ticket too thin to list expected behaviors, or a high-risk change.
disable-model-invocation: true
---

Interview the user about one ticket until you could write its **grounding document** without guessing, then write it. Planning and testing agents read the grounding document to learn what the business needs and which cases matter. A gap you fill with a guess becomes a test for a case that cannot happen, or no test for one that does.

The sections of the grounding document are the agenda. Read them in [GROUNDING-DOCUMENT.md](GROUNDING-DOCUMENT.md) before the first round.

## Before the first round

Read the ticket and its comments, the project context file if the repo has one (`PROJECT-CONTEXT.md` at the repo root, unless the agent instruction file names another), and any design doc the user names. Then read the code and tests the ticket touches. Do not ask for anything these already settle.

What the ticket says about the code is a repo fact, and the code may have changed since the ticket was written. Check each such statement against the code as it is now, and tell the user which no longer hold before the first round.

If `.grounding-documents/grounding-<ticket key>.md` already exists at the repo root, an interview for this ticket was finished or paused earlier. Read it, show the user what it holds, and continue from it.

For a high-risk change, read back each project context entry the change relies on and ask the user to confirm it is still true.

## Three kinds of question

Every gap in the grounding document is one of three kinds. Decide which before you ask.

- **Repo fact**: something the code, configuration or docs state about how this system behaves. This repo counts, and so does any other repo that the user or the agent instruction file names as part of the system, such as the repo that holds its infrastructure. Look it up and do not ask. When you cannot read a repo that would hold the answer, say so and ask the user for access to it, not for the answer.
- **Outside fact**: something true outside the repo that only a person knows. What a partner or upstream system really sends and expects. How much traffic arrives. What the reporter means by a word. What happened in production. Ask it, with no recommended answer: a suggested answer to a factual question gets accepted without being checked.
- **Decision**: a choice that belongs to the user or the product owner. Ask it, with your recommended answer and the reason for it.

The repo cannot settle an outside fact, even when it states one. A design doc that says where a partner uploads files, a test fixture, a sample file and a code comment all record what the team assumed, not what the partner does. When the repo states or suggests an answer, ask anyway and show what you found: "The design doc and every test use keys shaped `a/b/c`. Has anyone seen a real key from this partner, and does it have that shape?" Until a person confirms it, such a statement goes in the grounding document as an assumption, not as a fact.

## Where outside facts hide

Check each of these against the ticket and the code it touches. Each one that applies is a question.

- **Each input the change reads** (a file, a message, a key, a name, a field): who produces it, and what does a real one look like? Ask for a real example from each producer, in full: for a file, the whole path or key it arrives under, not only its name. Producers differ more often than tickets say.
- **Each output someone else consumes**: what exactly does the consumer expect, and what did they receive before?
- **Each word that can be read two ways**, above all the reporter's own words: ask what it looks like in the data, concretely enough that two people could not picture different things.
- **Each group the ticket names** (several partners, tenants, regions, document types): is the behavior shared across the group or separate for each member? Which members are in scope, and does any member differ?
- **Each rule in the ticket that names one case**: is that the only case, or one of several?
- **Anything the ticket leaves as TBD or points to outside the repo**: ask for the content.

## Rounds

Work in rounds. A round holds every question you can ask now, meaning every question that does not depend on an answer still open in this round. Number the questions and label each with its kind, so the user can answer by number and can see which ones need real knowledge:

```
**Q1 (outside fact) - <title>**: <question, with what you found in the repo if anything>

**Q2 (decision) - <title>**: <question>
Recommended: <your answer and the reason>
```

Then stop and wait. After the answers, work out the next round from scratch: an answer often raises questions that could not be asked before. A question the user left unanswered is asked again under its first number.

"I don't know" is a complete answer. Record the question under Open questions with the person or role who would know, and move on. Never fill it in.

When an answer contradicts the repo or the project context file, say so and ask which is right before going on.

If several rounds come back as bare agreement, say so once and offer to pause and save what is settled to the file named under Finishing. If the user is short on time, cover only data, edge cases and high-risk areas, and say which sections were skipped.

## Finishing

The interview is complete when every section of the grounding document has content the user gave, or the user has said there is nothing to record for it, and no question is left that you can ask. Show the open questions and wait for the user to confirm the interview is complete.

Then write the grounding document from [GROUNDING-DOCUMENT.md](GROUNDING-DOCUMENT.md) to `.grounding-documents/grounding-<ticket key>.md` at the repo root, unless the user names another place, and report the path. When you create the `.grounding-documents` folder, also create a `.gitignore` inside it that holds the single line `*`. Git then ignores the folder and everything in it, and no tracked file has to change.

The grounding document is kept on the ticket, not in the repo. Never commit it, and remind the user to attach it to the ticket.

If open questions belong to someone else, name who, so the user can send them on.

If the grounding document contradicts the ticket, list each point where it does, so the user can correct the ticket. Planning and testing agents read both.

## A requirement decided later

A requirement is sometimes decided after the interview, for example while the change is planned. When the user brings one, add it to the saved grounding document under "Decided after the interview", as [GROUNDING-DOCUMENT.md](GROUNDING-DOCUMENT.md) says, and remind the user to attach the new version to the ticket. Do not run the interview again for it.
