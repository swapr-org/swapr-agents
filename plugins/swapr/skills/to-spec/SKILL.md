---
name: to-spec
description: "Turn the current conversation into a spec and write it to .claude/specs/<ticket_id>.md: no interview, just synthesis of what you've already discussed."
---

This skill takes the current conversation context and codebase understanding and produces a spec. Do NOT interview the user; just synthesize what you already know.

## Process

1. Fetch the Linear issue `<ticket_id>` with `get_issue`: its description holds the ticket's goal and acceptance criteria. Fetch its Linear project, the epic, with `get_project`. The ticket's goal and acceptance criteria define the spec's scope. Then explore the repos to understand the current state of the codebase, if you haven't already.

2. Sketch out the seams at which you're going to test the feature. Existing seams should be preferred to new ones. Use the highest seam possible. If new seams are needed, propose them at the highest point you can. The fewer seams across the codebase, the better - the ideal number is one.

These are **unit seams**: a unit test runs inside one repo's own test suite and never drives an endpoint, so the highest unit seam sits just below the endpoint layer. Endpoint behaviour, and anything else that needs running services, is tested in the e2e suite instead.

If the ticket changes behaviour that a user or another service can observe through an endpoint, also sketch the **e2e scenarios**: each one names the acceptance criteria it proves and the services it touches. Within each layer, cover as many behaviours as possible, but test each behaviour at most once. If the ticket has no such behaviour, there are no e2e scenarios.

Sketch the **verification plan** too: how the verification run proves each acceptance criterion against running services once every repo is built. The **services under test** run from the ticket's code: each service the ticket changes, plus each unchanged service that calls a changed one in a checked flow, since its QA copy would call QA's old code. Every other service is reached in QA. If the ticket touches `swapr-web`, the run checks through the UI with Playwright; otherwise it calls the service endpoints directly. Keep it high-level: what to call or click and what should be seen, not exact requests or bodies, which depend on code that doesn't exist yet. `/verify` copies the plan whole into the cloud session's prompt, so it must stand on its own.

Don't check the seams, scenarios or verification plan with the user. The user reviews the written spec instead, and being asked before it exists is an interruption they don't want. Put the seams in the spec's **Seams** list, the scenarios in its **E2E Tests** section and the plan in its **Verification** section, and implementers treat all three as already confirmed.

3. Write the spec using the template below, then write it to `.claude/specs/<ticket_id>.md` in the root folder that contains the repos. The ticket ID includes its prefix, such as `SWAP-123`. If you do not have the ticket ID, ask for it.

<spec-template>

Ticket: [<ticket_id>](<the Linear issue's URL>)

## Problem Statement

The problem that the user is facing, from the user's perspective.

## Solution

The solution to the problem, from the user's perspective.

## Acceptance Criteria

The ticket's acceptance criteria, copied word for word from the Linear issue as a list.

## Implementation Decisions

For each repository involved in the implementation, include a subsection for that repo with the applicable following implementation details:

- The modules that will be built/modified
- The interfaces of those modules that will be modified
- Technical clarifications from the developer
- Architectural decisions
- Schema changes
- API contracts
- Specific interactions
- Behaviour settled in discussion beyond the acceptance criteria, such as error cases, empty states, and who can see what
- New types or libraries that may need a native-image hint

Do NOT include specific file paths or code snippets. They may end up being outdated very quickly.

Exception: if a prototype produced a snippet that encodes a decision more precisely than prose can (state machine, reducer, schema, type shape), inline it within the relevant decision and note briefly that it came from a prototype. Trim to the decision-rich parts, not a working demo, just the important bits.

## Testing Decisions

A list of testing decisions that were made. Include:

- A description of what makes a good test (only test external behavior, not implementation details)
- Which modules will be tested
- Prior art for the tests (i.e. similar types of tests in the codebase)

### Seams

The seams from step 2, one per line with its repo, what it catches, and what it misses. A seam that misses native-image problems says what catches them: the CI native boot check for hints missing at startup, and the e2e suite in QA for the rest.

## E2E Tests

The name of the e2e suite repo (`integration-test-suite`), then the scenarios from step 2, one per line with the acceptance criteria it proves and the services it touches. If the ticket has no e2e scenarios, write "None" and nothing else.

## Verification

How the verification run checks the finished work against running services:

- **Services under test**: the services the verification run starts from the ticket's code, plus `swapr-web` if the ticket touches it. `/verify` attaches these repos to the cloud session and reaches every other service in QA.
- **Method**: Playwright through `swapr-web` if the ticket touches it, otherwise direct calls to the service endpoints.
- **Checks**: one line per acceptance criterion, naming what to call or click and what should be seen, such as "AC2: update the profile with an unknown city ID → 400 with `cityId` flagged".
- **Suite modules**: the `integration-test-suite` modules to run, one per service with a behaviour change.

If no acceptance criterion can be observed through a running service, write "Unit tests and linters only" and nothing else.

## Out of Scope

A description of the things that are out of scope for this spec.

## Further Notes

Any further notes about the feature.

</spec-template>
