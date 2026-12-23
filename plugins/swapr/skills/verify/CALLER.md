# Caller

You prepare the run, have a cloud session do it, and act on its report. You run in the root folder that holds the repos.

## Steps

1. **Read the plan.** Establish the ticket ID from the request; ask the user if it's missing. Read `.claude/specs/<ticket_id>.md`: its **Acceptance Criteria** and its **Verification** section. If Verification says "Unit tests and linters only", report that there is nothing to verify and stop. Done when you have the **Services under test** line, the checks and the suite modules.

2. **Push the branches.** The changed repos are those with a worktree at `<repo>/worktrees/<ticket_id>`, `integration-test-suite` included. In each one:
   - `git status --porcelain` must be empty. If it isn't, stop and tell the user: the cloud only sees committed, pushed code.
   - `git push -u origin <ticket_id>`.

   Done when `git ls-remote --heads origin <ticket_id>` in each changed repo shows its worktree's `HEAD` commit.

3. **Sync the plugin.** Run `bash .claude/scripts/sync-agents.sh`, so the cloud session runs this skill as it is here.

4. **Choose the repos.** Attach every service in the Services under test line, every changed repo, `integration-test-suite`, and `swapr-web` if the line names it. Each is `https://github.com/swapr-org/<repo>`. Mark which of them are changed.

5. **Write the brief.** Make a fresh run ID: `date -u +%Y%m%d%H%M%S`-plus-4-random-hex, for example `20261215183012-a3f9`. Fill in this prompt:

   ```
   Run the /swapr:verify skill with this brief. You are the cloud run.

   RUN ID: <run_id>
   Ticket: <ticket_id>
   Changed repos (check out <ticket_id>): <repos>
   Other attached repos (stay on main): <repos, or none>
   Services under test: <the line from the spec>

   ## Acceptance Criteria
   <copied from the spec>

   ## Verification
   <the spec's Verification section, copied whole>
   ```

6. **Get the report.** Starting the cloud session needs the `RemoteTrigger` tool, which only a main session has.
   - In a main session, follow **Starting the run** below yourself.
   - As the ticket-workflow agent, end your turn with `VERIFY`, the brief and the repo URLs. The orchestrator starts the run and resumes you with the report.

   Done when you hold a report that starts with `VERIFY RESULT`.

7. **Act on the result.**
   - `PASS`: report it to the user, with the report.
   - `FAIL` at `push` or `setup`: something in the cloud environment broke, not the code (checkout, Docker, memory, QA, the run ID). Stop and report it to the user. This never goes to `/implement` and doesn't count as a fix round.
   - `FAIL` at any other step: run `/implement` with the report's failures, in the ticket's worktrees, then start again from step 2. After 2 rounds that still fail, stop and report the remaining failures to the user.

## Starting the run

Given the brief and the repo URLs:

1. **Find the ticket's task.** Load `RemoteTrigger` with ToolSearch if needed, and `list` the cloud scheduled tasks. Use the one named `swapr verify <ticket_id>`, such as `swapr verify SWAP-20`. If there is none, `create` it with the body below, a placeholder prompt and `user-service` as its only source. It stays disabled forever: it only ever runs on demand. Each ticket has its own task, so its `list_runs` holds only that ticket's sessions and concurrent tickets never overwrite each other's brief.
2. **Start it.**
   1. `update` the task with the body below: its sources and the brief. Use a fresh lowercase v4 UUID for the event.
   2. Wait 30 seconds (`sleep 30`): a `run` straight after an `update` can start with the old prompt.
   3. `run` the task. Note the time.
3. **Wait for the report.** Wait 3 minutes, then check every minute. `list_runs` on the task gives the new run's session (the most recent one, started after your `run`); read it with `get_run_log`, or with `mcp__claude-code-remote__list_events` and its `cse_` ID. Done when its final message starts with `VERIFY RESULT`. If 30 minutes pass without one, the result is `FAIL` at `setup`, with what the run log shows.
4. **Check the run ID.** The report's `RUN ID` line must match the brief's. If it doesn't, the session ran an old prompt: repeat step 2 once with the same brief. If it still doesn't match, the result is `FAIL` at `setup`.

The result is the session's final message, word for word, or the `FAIL` at `setup` with its reason.

### Task body

The same body serves `create` and `update`. `create` also takes `"name": "swapr verify <ticket_id>"`, `"cron_expression": "0 0 1 1 *"` and `"clear_mcp_connections": true` at the top level, beside `enabled`.

```json
{
  "enabled": false,
  "job_config": {
    "ccr": {
      "environment_id": "env_01T9sNWEBB528XRYaScnBFD7",
      "session_context": {
        "model": "claude-sonnet-5-6",
        "sources": [
          {"git_repository": {"url": "https://github.com/swapr-org/<repo>"}}
        ],
        "allowed_tools": ["Bash", "Read", "Write", "Edit", "Glob", "Grep", "Skill"]
      },
      "events": [
        {"data": {
          "uuid": "<fresh uuid>",
          "session_id": "",
          "type": "user",
          "parent_tool_use_id": null,
          "message": {"role": "user", "content": "<the brief>"}
        }}
      ]
    }
  }
}
```

- `env_01T9sNWEBB528XRYaScnBFD7` is the `swapr-sandbox` environment. It holds QA values only, and its setup script installs Java 25 and pre-pulls the Postgres images.
- Sources take no branch: the server drops it. The run checks out the ticket branches itself.
- A run ID mismatch is the only sign of a stale prompt, which is why the brief carries one.
