---
name: implement-spec
description: "Implement a spec written by /to-spec, one background subagent per repo, each in its own git worktree."
---

You have been given a spec written by `/to-spec`, or the ticket ID of one. Its **Implementation Decisions** section has one subsection per repo. Your job is to orchestrate: start one **implementer subagent** per repo, relay their blockers to the user, and report when every repo is done. The implementation itself belongs to the subagents.

Communicate with subagents through **context pointers**: the spec's path and the repo's subsection heading. The spec is the single source of truth, so pass pointers to it rather than copies of its contents.

## Steps

1. Read the spec. If you were given only a ticket ID, the spec is at `.claude/specs/<ticket_id>.md`. List the repos named in **Implementation Decisions**, plus the e2e suite repo named in **E2E Tests** unless that section says "None", and confirm each one exists as a git repo in the current directory. Done when every repo in the spec maps to a local repo path; ask the user about any that don't.

2. Start one **implementer subagent**, a `feature-dev` agent, per repo in **Implementation Decisions**, plus one **e2e subagent**, an `e2e-test-dev` agent, if the spec has e2e scenarios, all in the background in a single message, each with a fresh context and the prompt below. Each subagent creates its own worktree inside its repo.

3. Wait for reports. Each subagent ends with either a **blocker** or a **completion summary**.
   - On a blocker, relay it to the user with the repo name, get their answer, and send it to that subagent with SendMessage so it resumes with its context intact. If the answer changes what the spec states, such as a contract, acceptance criterion, seam, scenario, or scope, update the spec first, then message every running subagent it affects with the changed section.
   - On a completion summary, record it.

   Done when every subagent has sent a completion summary.

4. Report to the user, per repo: branch, worktree path, what was built, test results, every item in its **decisions beyond the spec** as reported, and anything else the subagent flagged. Leave the worktrees in place for review and for `/verify`, which checks the work against running services later.

5. If any subagent reported discoveries, list them and ask the user whether to save each one. For each one they choose, call the Skill tool with `save-info`.

## Subagent prompt

The `feature-dev` and `e2e-test-dev` agents already hold their instructions. Send each one this:

```
Repo: <repo>
Repo path: <repo_path>
Default branch: <default_branch>
Spec: <spec_path>
Ticket: <ticket_id>
```
