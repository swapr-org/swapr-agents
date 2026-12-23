# Run

You start the services under test from the ticket's code, run the checks against them, clean up, and end with the report. You only read the code: you never edit, commit or push, even when a fix looks obvious. A failure goes in the report.

**Cloud run:** the brief in your prompt gives the run ID, the ticket, the repos and the spec's text. The repos sit under `/home/user`. The local-run script is `scripts/local.sh` in the plugin, two folders up from this skill's base directory. Logs go to `/tmp/swapr-logs`.

**Local run:** read `.claude/specs/<ticket_id>.md` for the Acceptance Criteria and the Verification section; the run ID is `local`. The repos sit in the root folder, and the ticket's code is in each repo's `worktrees/<ticket_id>`. The script is `.claude/scripts/local.sh`, run with `bash`. Logs go to `.claude/logs`.

Below, `local.sh` means the script at that path. The secrets live in environment variables and `.env` files: refer to them by name, and keep their values, tokens and passwords out of everything you print.

## Steps

Each step ends with a result for the report: `PASS`, `FAIL` or `SKIPPED`. A `FAIL` at push, setup, build or service health skips every later step except cleanup. After any other `FAIL`, carry on.

1. **Push.** Cloud: in each changed repo, `git fetch origin <ticket_id> && git checkout <ticket_id>`. Local: each changed repo has `worktrees/<ticket_id>`. `FAIL` if a branch or worktree is missing.

2. **Setup.**
   - Cloud: every repo in the brief exists under `/home/user`.
   - Local: `local.sh status` shows no service running from another ticket's worktree. If one is, setup is `FAIL`, and that service keeps running.
   - The services under test are the Services under test line minus `swapr-web`. For a frontend-only ticket that leaves none: every service is reached in QA.
   - If the line names `swapr-web`, the QA web account's credentials are present. Cloud: the environment variables `QA_WEB_EMAIL` and `QA_WEB_PASSWORD` are set. Local: `.claude/docs/web-testing.md` exists. Otherwise setup is `FAIL`.

3. **Build and service health.** Run `local.sh start <services under test>`, adding `--worktree <ticket_id>` on a local run and `--web` if the line names `swapr-web`. With no services under test, run `local.sh start --web`: it starts nothing, wakes QA and prints the addresses. It compiles and starts each service, wakes QA, and prints the five suite addresses as `export` lines; keep them. If it fails, read the service's log and decide which step failed:
   - build: the log shows `COMPILATION ERROR` or `BUILD FAILURE`;
   - setup: Docker didn't start, a QA service didn't wake, or a setting is missing from the environment;
   - service health: anything else, such as a failed migration or a crash on startup.

4. **Suite modules.** In `integration-test-suite` (cloud: `/home/user/integration-test-suite`; local: its worktree if it has one, after running `bash .claude/scripts/copy-env.sh integration-test-suite <ticket_id>` from the root folder, otherwise the main checkout), run the `export` lines from step 3 and `export RUN_ID=<run_id>`. Then, for each module in the plan, `./mvnw -q verify -pl <module> -am`. One report line per module. On a failure, read `<module>/target/surefire-reports/` for each failing test's name and assertion message.

5. **Manual calls.** If the plan's Method is the UI, this step is `SKIPPED`. Otherwise:
   - Create each user the checks need with `local.sh token`, which prints its `id`, `email`, `password` and `token`. Keep them in shell variables.
   - Run each check in the plan with `curl` against the address step 3 printed for that service, sending `Authorization: Bearer $TOKEN`.
   - Compare each response with what the check says should be seen. Record the method, path, body, status and response of each failing call, writing the token as `<token>`.

6. **Playwright.** `SKIPPED` unless the line names `swapr-web`.
   - In `swapr-web` (cloud: `/home/user/swapr-web`; local: its worktree if it has one, otherwise the main checkout), run `npm ci`. Write `public/config.json` from `public/config.example.json`: `environment` `local`, `supabaseUrl` from `SUPABASE_URL`, `supabaseAnonKey` from `SUPABASE_PUBLISHABLE_KEY`, and the service addresses step 3 printed under `SPA config`.
   - Start `npm run dev` in the background, logging to `vite.log` in the log folder, and wait for http://localhost:5173.
   - Pick the account for each check:
     - **QA web account**, for checks that need a signed-in, onboarded user with a profile and only read or navigate: page states, layout, guards, routing. Cloud: read its credentials from `QA_WEB_EMAIL` and `QA_WEB_PASSWORD` inside the Playwright script (`process.env`), never as literals. Local: they are in `.claude/docs/web-testing.md`. Leave its data as you found it: it is shared by every run.
     - **Fresh user** from `local.sh token`, for every check that changes account data, such as onboarding, the questionnaire or a profile edit, or that needs a new user. Its user is not onboarded, so the check walks onboarding first if it needs to get past it.
   - Sign in through the UI and run each check in the plan.   - Cloud: write a throwaway Playwright script in `/tmp/pw` using the `playwright` npm package. Chromium is already in `/opt/pw-browsers` (`PLAYWRIGHT_BROWSERS_PATH` is set), so install the `playwright` version that matches that build rather than downloading browsers. Local: use the Playwright MCP.
   - Record each failing check with what was expected and what the page showed.

7. **Cleanup.** Always runs, whatever failed.
   - `local.sh token --delete <id>` for every user you created. Never delete the QA web account.
   - `local.sh stop <services under test>`, which also deletes their databases. With no services under test, skip this: a bare `local.sh stop` stops every service.
   - Stop Vite if it ran. Cloud: kill its process group. Local: as `.claude/docs/LOCAL-RUNS.md` describes.

8. **Report.** End with the report below as your final message, and nothing after it.

## Report

```
VERIFY RESULT: PASS
RUN ID: <run_id>
Ticket: <ticket_id>

- push: PASS
- setup: PASS
- build: PASS
- service health: PASS
- suite <module>: PASS
- manual calls: PASS
- Playwright: SKIPPED
```

- The header is `VERIFY RESULT: FAIL` if any line is `FAIL`.
- One `suite` line per module in the plan.
- After the lines, one section per failure, headed `### <step>: <test or check>`, with:
  - the request and response, or the assertion message;
  - the last 30 lines of the service's log, in a code block.
