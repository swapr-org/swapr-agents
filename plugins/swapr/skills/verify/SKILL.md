---
name: verify
description: "Verify a ticket's pushed branches against running services before its PRs open: the integration suite, manual calls and Playwright, in a cloud session. Use after the /code-review-spec fixes and before /pr-spec, or when asked to verify a ticket."
---

You verify one ticket's code against running services: the services under test run from the ticket's branches, and every other service is reached in QA. This skill plays one of three roles. Pick yours, then read only that role's file, which sits next to this one:

- **Cloud run**: the environment variable `CLAUDE_CODE_REMOTE` is `true`. You are the cloud session a caller started. Read [`RUN.md`](RUN.md).
- **Local run**: the user called `/verify <ticket_id> local` by hand. Read [`RUN.md`](RUN.md) and run it on the laptop. Only the user picks this; nothing falls back to it.
- **Caller**: every other case, whether the user or an agent such as ticket-workflow called it. Read [`CALLER.md`](CALLER.md). You start a cloud session that does the run, then act on its report.

In every role the run only reads the code. It never edits, commits or pushes; fixes happen afterwards through `/implement`.
