---
name: implement-spec
description: "Implement a spec written by /to-spec, one background subagent per repo, each in its own git worktree."
---

You have been given a spec written by `/to-spec`, or the ticket ID of one. Its **Implementation Decisions** section has one subsection per repo. Your job is to orchestrate: start one **implementer subagent** per repo, relay their blockers to the user, and report when every repo is done. The implementation itself belongs to the subagents.

Communicate with subagents through **context pointers**: the spec's path and the repo's subsection heading. The spec is the single source of truth, so pass pointers to it rather than copies of its contents.

## Steps

1. Read the spec. If you were given only a ticket ID, the spec is at `.claude/specs/<ticket_id>.md`. List the repos named in **Implementation Decisions**, plus the e2e suite repo named in **E2E Tests** unless that section says "None", and confirm each one exists as a git repo in the current directory. Done when every repo in the spec maps to a local repo path; ask the user about any that don't.

2. Start one **implementer subagent**, a `feature-dev` agent, per repo in **Implementation Decisions**, plus one **e2e subagent**, an `e2e-test-dev` agent, if the spec has e2e scenarios, all in the background in a single message, each with a fresh context and its brief below. Each subagent creates its own worktree inside its repo.

3. Wait for reports. Each subagent ends with either a **blocker** or a **completion summary**.
   - On a blocker, relay it to the user with the repo name, get their answer, and send it to that subagent with SendMessage so it resumes with its context intact. If the answer changes what the spec states, such as a contract, acceptance criterion, seam, scenario, or scope, update the spec first, then message every running subagent it affects with the changed section.
   - On a completion summary, record it.

   Done when every subagent has sent a completion summary.

4. **Verify locally**, yourself, in this session: run the spec's **Verification** plan, following the steps in `.claude/docs/LOCAL-RUNS.md`. If the plan says "Unit tests and linters only", skip this step.
   - On a failure, trace its cause through the code, the tests, and the service logs, and send it with SendMessage to the subagent that owns the fault: the repo's implementer for a service bug, the e2e subagent for a wrong test. Include the failing test or request, what was expected, and what came back. When that subagent reports the fix, verify again.
   - When a failure comes from the spec itself, such as two repos that each follow the spec yet disagree, relay it to the user as a blocker.
   - After two fix rounds that still leave failures, stop and hand the remaining failures to the user.

   Stop the services, and Vite if it ran, when done. Done when every check and suite module in the plan passes, or the remaining failures are ready to report.

5. Report to the user, per repo: branch, worktree path, what was built, test results, every item in its **decisions beyond the spec** as reported, and anything else the subagent flagged. Then the verification: each check in the plan with what you saw, each suite module run with its result, and any failures left. Leave the worktrees in place for review.

6. If any subagent reported discoveries, list them and ask the user whether to save each one. For each one they choose, call the Skill tool with `save-info`.

## Implementer subagent brief

Fill in the placeholders and send this as the subagent's prompt:

<brief>
You are implementing the `<repo>` part of the spec at `<spec_path>`. Read the whole spec first, every section and every repo's subsection, so you understand the full feature and how your repo fits into it.

Your scope is `<repo>` alone: its subsection of **Implementation Decisions**, plus the acceptance criteria and testing decisions that touch it. Every other repo in the spec is being implemented in parallel by another agent; treat their side of any interface as exactly what the spec's API contracts describe, and make all your changes inside your own worktree.

1. Create a worktree: from `<repo_path>`, fetch, then run `git worktree add worktrees/<ticket_id> -b <ticket_id> origin/<default_branch>`, and add `worktrees/` to the repo's `.git/info/exclude` if it is not there yet. Copy every `.env` file from `<repo_path>` to the same path in the worktree, since git does not track them. If that worktree already exists, work in it instead of creating a new one. Work only inside that worktree.
2. Call the Skill tool with `tdd` and build your subsection with it. Test only at the seams for your repo in the spec's **Seams** list. If you need a seam that isn't listed, stop and report a blocker.
3. Run the repo's full unit test suite and linters until they pass, and commit your work to the branch. That is your whole verification: never start the services or the frontend, since the orchestrator verifies against them once every repo is built.

Write unit tests only. A unit test runs inside this repo's own test suite and never drives an endpoint; endpoint, integration, and e2e tests belong to the e2e suite, which another agent writes. Cover as many behaviours as possible at your seams, but test each behaviour at most once.

Make a choice the spec leaves open yourself when it stays inside this repo and keeps the spec's agreed behaviour, and record it for your report. Stop and report a **blocker** when a decision reaches past that: a contradictory API contract, a contract between repos, a change of scope or to an acceptance criterion, a failing setup you can't fix, or a change needed in another repo. A blocker report names the problem, what you tried, and the options you see. You'll receive the answer by message and continue from where you stopped.

When done, report a **completion summary**: branch, worktree path, what you built mapped to the spec's decisions, test and lint results, commits made, **decisions beyond the spec**, follow-ups, and **discoveries**: facts or preferences that a future ticket will likely need and could not learn by reading the repo's code, config or docs, such as a machine-wide quirk or an unwritten convention. A fix already recorded in this branch's code or config stays in the code, not the discoveries.

**Decisions beyond the spec** lists every place you departed from the spec and every open choice you made that the user would want to weigh in on: anything a user can see, tooling and versions, numbers such as timeouts, retries and breakpoints, and anything costly to undo later. Give each one with what you chose and why.
</brief>

## E2E subagent brief

Fill in the placeholders and send this as the e2e subagent's prompt:

<brief>
You are writing the e2e tests for the spec at `<spec_path>`, in the e2e suite repo `<suite>`. Read the whole spec first, every section and every repo's subsection, so you understand the full feature and the API contracts between the repos.

Your scope is the spec's **E2E Tests** section. The service repos are being implemented in parallel by other agents; treat their endpoints as exactly what the spec's API contracts describe, and never change a service repo.

1. Create a worktree: from `<suite_path>`, fetch, then run `git worktree add worktrees/<ticket_id> -b <ticket_id> origin/<default_branch>`, and add `worktrees/` to the suite's `.git/info/exclude` if it is not there yet. Copy every `.env` file from `<suite_path>` to the same path in the worktree, since git does not track them. If that worktree already exists, work in it instead of creating a new one. Work only inside that worktree.
2. Call the Skill tool with `e2e-test` and write the scenarios with it.

Make a choice the spec leaves open yourself when it stays inside the suite and keeps the spec's agreed scenarios, and record it for your report. Stop and report a **blocker** when a decision reaches past that, such as a scenario that needs a contract the spec doesn't define, or a change of scope or to an acceptance criterion. A blocker report names the problem, what you tried, and the options you see. You'll receive the answer by message and continue from where you stopped.

When done, report a **completion summary**: branch, worktree path, each scenario mapped to the test that covers it, any existing tests reused, compile and lint results, commits made, **decisions beyond the spec**, follow-ups, and **discoveries**: facts or preferences that a future ticket will likely need and could not learn by reading the suite's code, config or docs, such as a QA environment quirk or an unwritten convention. A fix already recorded in this branch's code or config stays in the code, not the discoveries.

**Decisions beyond the spec** lists every place you departed from the spec and every open choice you made that the user would want to weigh in on: test data, how a result is checked, tooling and versions, numbers such as timeouts and retries, and anything costly to undo later. Give each one with what you chose and why.
</brief>
