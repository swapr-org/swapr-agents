---
name: start-ticket
description: Load the project context for a ticket and brief the user on what it needs before any work starts.
argument-hint: "SWAP-N"
---

Brief the user on a ticket at the start of a session. This session is read-and-report only: the brief is the deliverable, and the work begins after the user responds to it.

The argument is the ticket ID, such as `SWAP-22`. If none was passed, ask for it.

## Steps

1. **Pull.** Before reading anything else, fetch the Linear issue `<ticket_id>` with `RetrieveEntities`, selecting its `description`, `status`, `labels`, `relations` and `project`, since only summary fields come back by default. The labels in its **Repo** group name its repos. Run `git pull --ff-only` in each. If a repo is not on `main`, has uncommitted changes, or the pull fails, stop and tell the user. If the issue doesn't exist, stop and tell the user. Done when every repo on the issue is up to date with `origin/main`.

2. **Project.** The root `CLAUDE.md` is already in context. Read `.claude/docs/ARCHITECTURE.md` in full. Done when you can name which services and domain rules this ticket's area touches.

3. **Ticket and epic.** The issue's description holds the ticket's goal and acceptance criteria, and its Linear project is the epic. Fetch the project with `RetrieveEntities`, selecting `content`, for the epic's goal and acceptance criteria. Done when you hold the ticket's goal, every acceptance criterion, and where the ticket sits in the epic.

4. **Sequencing.** The issue's **blocked by** relations (`relationType` `blockedBy`) are its dependencies. List the team's issues with their statuses and labels with `ListIssues`, using the team view with facet `all` and limit 50, and page with `skip` while `hasMore` is true. `RetrieveEntities` on team `SWAP` gives the team ID it needs. Then read off each dependency's status and the tickets that share the issue's **Wave** label and are not `Done`, which can run in parallel with it. Done when every dependency is listed with its status.

5. **Spec.** Check for `.claude/specs/<ticket_id>.md`. If it exists, read it. If not, note that the ticket still needs `/grill-me` and then `/to-spec`.

6. **Brief.** Report to the user using the template below. Every acceptance criterion appears in it, each paired with what it demands of the code. Done when the user could start the next step from the brief alone.

## Brief template

```
## <ticket_id>: <title>
Epic: <epic name>, and how this ticket advances its goal in one or two sentences.

### Goal
<the ticket's goal in plain words>

### What we need to build
One entry per acceptance criterion: the criterion, then what it means for the code
(which service, endpoint type public or internal, data, status changes, errors).

### Repos
<repos from the issue's Repo labels>

### Dependencies
<tickets this depends on, each with its status; flag any that is not Done>
<tickets that can run in parallel>

### Rules that apply
The ARCHITECTURE.md and CLAUDE.md rules this ticket must respect, such as service
boundaries, internal-token auth, never-delete statuses, location privacy.

### Open questions
Ambiguities or gaps in the acceptance criteria, or conflicts with the architecture.
"None" if there are none.

### Next step
`/grill-me` if there is no spec yet, otherwise `/implement-spec`.
```
