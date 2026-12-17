---
name: good-test-rubric
description: Defines a good automated test. Holds the six marks of a valuable test, the six low-value types with the sign that identifies each in a test's source, the rules for fixtures and mocks, and when a test is rewritten or deleted. Load it before writing, judging or reviewing tests.
---

This rubric says what a good test is. An agent that writes tests and an agent that reviews them both load it, so that they agree.

It judges **one test at a time**. Whether a set of tests is enough is a different question, and the rubric does not answer it: that is checked against the list of expected behaviors for the change.

To judge a test you need the behavior it is meant to prove, from the ticket, the grounding document or the reviewed list of expected behaviors. Without one you cannot check marks 1 and 4. Say so, and do not guess the requirement from the code.

## A valuable test

A valuable test has all six marks. For each mark there is a question to ask of the test's source.

1. **It checks a behavior that the ticket or the grounding document asks for.** Name the sentence that asks for it. If you cannot, nobody asked for the behavior, or the test locks in current behavior (see "Tests that lock in current behavior").
2. **It fails when that behavior breaks, and only then.** Name one wrong change to the code under test that would make this test fail. If you cannot name one, the test cannot fail. Then name a change that keeps the behavior, such as a renamed private method or two calls in a different order. If the test would fail on it, the test checks how the code works and not what it does.
3. **Its name states the behavior.** A person who reads only the name of a failed test knows what stopped working. `expiredCouponIsRefusedAtCheckout` does this. `testHandler2` and `shouldWork` do not.
4. **Its expected result comes from the requirement, not from the code.** Ask where each expected value came from. A value the ticket states, or one worked out by hand from a rule the ticket states, comes from the requirement. A value copied from the code's output, read from the code's own constant, or computed by calling the code's own helper comes from the code, and such a test passes on the bug as well.
5. **It runs fast and gives the same result every time.** It does not sleep, read the real clock, use randomness without a fixed seed, call a network, or depend on which test ran before it.
6. **It sits at the lowest level that can prove the behavior.** Unit before integration, integration before end to end. A behavior that only exists when two parts work together is proved at the level where they meet, and not below it with one of them mocked.

## A low-value test

Each type has a sign you can point to in the test's source. Name the type only when you can show its sign.

| Type | What it is | Sign in the source |
|---|---|---|
| **Superfluous** | It repeats what another test already proves. | Another test drives the same branch with an input of the same kind and asserts the same result. A row of a parameterized test differs from another row only in a value the code does not branch on. |
| **Overly mocked** | It mocks so much that it tests the mocks and not the code. | The value the assertion checks is one a mock or stub was told to return. A class the project owns and could construct is mocked. The only assertion is that a mock was called. |
| **Slow** | It adds noticeable run time for little added confidence. | It starts a container, a server or an application context to check logic that a plain object could check. It waits a fixed time. |
| **Flaky** | It passes and fails without a code change. | It reads the clock, the time zone, the locale, the order of a hash map or of files in a folder, a random value, or state that another test leaves behind. |
| **Change-detector** | It breaks whenever the code changes, even when the behavior does not. | It asserts the order or number of calls where the requirement names neither. It reads private state by reflection. It compares against an exact copy of a large output, such as a whole log line, a whole document or a `toString`, where the requirement names a few fields. |
| **Unreachable** | It covers a case the business context says cannot happen. | It builds an input that the grounding document or the project context file rules out. Without such a statement, do not call a case unreachable: an odd input is often the one that arrives in production. |

A test can be valuable in intent and low-value in form. The stubbed value in an overly mocked test is usually standing in for a real object that the test could have built.

## Coverage and mutation scores are not marks

Coverage shows which lines ran. A mutation score shows which wrong changes some test noticed. Both point to tests that may be missing. Neither is a reason for a test.

- A test written only to cover a line or to kill a mutant, with no behavior it proves, is low-value. It usually shows the sign of a change-detector or an overly mocked test.
- A surviving mutant is a question: which behavior does this line belong to, and is that behavior tested? When the answer is a behavior somebody asked for, the missing test is a valuable one. When no test with the six marks would kill the mutant, it stays alive, and its reason is written down for the pull request.

## Shared scaffolding and mocks

- Reuse the project's fixtures, builders and helpers before you write a new setup. Search the test tree for how existing tests build the same object.
- Put setup that several tests share in one place.
- Mock only what the test does not own: networks, clocks, third-party services. For everything else prefer a real object, then a simple fake, then a mock.
- Use the project's one way of building test data. If the project has two, use the one its agent instruction file names and report the second.

## Rewrite before delete

A low-value test often sits on a behavior that needs a test. Deleting it leaves the behavior with none.

1. **Rewrite first.** When the behavior behind a low-value test is one somebody asked for, propose the rewrite that gives the test the mark it lacks: a real object in place of the mock, an expected value from the requirement, an assertion on the result and not on the calls.
2. **A test whose removal lowers coverage or the mutation score is not superfluous.** It is the only test that reaches that code, so it is rewritten, not removed.
3. **Recommend deletion only when all of these hold.** The test shows the sign of a low-value type. Removing it drops no stated requirement, does not lower the mutation score on the code it covers, and does not take the project below its coverage floor.
4. **A person approves every deletion.** An agent recommends, with the type and the sign. It does not delete a test that existed before its own work.

## Tests that lock in current behavior

Code with no spec can still need tests, so that a later change is noticed. Such a test takes its expected result from the code on purpose, which mark 4 forbids for every other test. It is acceptable only when it carries the project's label for these tests, or the tag `characterization` where the project names none, so that nobody reads it as proof that the behavior is correct. An unlabeled test whose expected value came from the code fails mark 4.

## What comes from the project, not from this rubric

The rubric holds nothing about one project. Read the project's agent instruction file (`AGENTS.md`, `CLAUDE.md` or the equivalent) for:

- how tests are named and tagged, and where they live
- which fixtures, builders and test data exist
- how to run one test and the whole suite
- the coverage floor, and how to run mutation testing if the project has it
- the label for tests that lock in current behavior

When a project rule and this rubric disagree, follow the project rule and report the disagreement to the person you work for. For example, a rule to cover every branch does not make an unreachable case worth a test, and it is the person's call which gives way.

## Reporting a judgment

When you judge tests for someone else, give one line per test that is not plainly valuable, and say how many were.

```
<test file>:<line> <test name>
  Behavior: <the requirement it is meant to prove, or "none found">
  Type: <low-value type, or the mark it lacks>
  Sign: <what in the source shows it>
  Proposed: <rewrite, and how | recommend deletion, and why nothing is lost | keep, and why>
```
