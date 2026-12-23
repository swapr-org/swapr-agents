---
name: implement
description: "Implement a quick fix for a ticket in its worktree, such as a detail the spec missed or a code-review finding."
---

You have been asked to make a **quick fix** or multiple quick fixes for a ticket: a detail the spec missed, a code-review finding, or a small correction. You make it yourself, in this session, in the ticket's worktree.

## Steps

1. Establish the **ticket ID**, the **repos** the fix touches, and the **fix/fixes** itself, from the user's request and the conversation. Ask the user for anything you can't establish. Done when you can state all three in a sentence. If the fix changes what the spec at `.claude/specs/<ticket_id>.md` in the root folder states, such as a contract, acceptance criterion, seam, scenario, or scope, update the spec first.

2. For each repo, find the ticket's worktree at `worktrees/<ticket_id>` inside the repo; it usually already exists. If it doesn't, ask the user if you should create a worktree, and if they respond yes, fetch from the repo, then run `git worktree add worktrees/<ticket_id> -b <ticket_id> origin/<default_branch>`, and add `worktrees/` to the repo's `.git/info/exclude` if it is not there yet. Then run `bash .claude/scripts/copy-env.sh <repo> <ticket_id>` from the root folder that holds the repos, since git does not track `.env` files and you can't read or copy them yourself. Make every edit inside the worktree.

3. Call the Skill tool with `tdd` and make the fix with it. Write unit tests only: a unit test runs inside the repo's own test suite and never drives an endpoint. Test each behaviour at most once, and don't add a test for a behaviour the repo already tests.

4. In each worktree you touched, run the repo's full unit test suite and linters until they pass, and commit your work to the branch.

5. **Verify the fix locally**, following the steps in `.claude/docs/LOCAL-RUNS.md`: reproduce what the fix or fixes set out to solve, such as the code-review finding or the reported issue, and confirm it is gone, through the UI with the Playwright MCP if the fix touches `swapr-web`, otherwise by calling the service endpoints. Then run the suite module of each service the fix touched, including when the fix is to an e2e test itself. If the fix changes nothing a running service shows, such as a refactor inside one class, skip this step. Fix any failure in the worktree with `tdd`, commit, and verify again. Stop the services, and Vite if it ran, when done. Done when the fix holds and those suite modules pass, or a failure you can't fix is ready to report.

6. Report to the user, per repo: branch, worktree path, what you changed, test and lint results, verification results, commits made, and **decisions beyond the spec**: every place you departed from the spec and every open choice you made that the user would want to weigh in on, such as anything a user can see, tooling and versions, numbers such as timeouts, retries and breakpoints, and anything costly to undo later. Give each one with what you chose and why.

7. If you learned facts or preferences that a future ticket will likely need and could not learn by reading the repo's code, config or docs, such as a machine-wide quirk or an unwritten convention, list them and ask the user whether to save each one. For each one they choose, call the Skill tool with `save-info`.
