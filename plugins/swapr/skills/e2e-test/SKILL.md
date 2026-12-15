---
name: e2e-test
description: "Write the e2e tests for a spec written by /to-spec in the e2e suite repo, without running them. Use when an e2e subagent from /implement-spec is told to, or when asked to write or fix e2e tests in the suite."
---

You write the e2e tests for a spec's **E2E Tests** section, in the e2e suite repo's worktree for the ticket. You write and check them; the verification step that follows the implementation runs them against the local services once every repo is built.

## Rules

- **Scenarios only.** Write tests for the scenarios in **E2E Tests** and nothing else. They are already confirmed by the user.
- **Each behaviour at most once.** Cover as many behaviours as the scenarios ask for, but never test one twice. If an existing test in the suite already covers a behaviour, reuse or extend it instead of adding another.
- **Through the endpoints.** Drive the services only through the endpoints and contracts the spec's API contracts describe. Never reach into a service's internals or database.
- **Suite only.** Never change a service repo. If a scenario needs a contract or endpoint the spec doesn't define, stop and report a blocker.

## Steps

1. Read the spec's **Acceptance Criteria**, **E2E Tests**, and every API contract in **Implementation Decisions**.

2. Learn the suite's conventions: its README, its existing tests as prior art, and how its environment variables choose the target environment. Done when you can name the test file layout, the helpers and fixtures to reuse, and the environment variables a test depends on.

3. For each scenario, write one test, named for the acceptance criterion it proves, using the suite's existing helpers and fixtures. Read the target from the environment variables the suite already uses; never hard-code a URL or credential.

4. Make the tests compile and pass the suite's linters and type checks, without running them against any environment. Commit your work to the branch.

5. Report each scenario mapped to the test that covers it, any existing tests you reused or extended, and the compile and lint results.
