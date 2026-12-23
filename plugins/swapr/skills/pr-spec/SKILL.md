---
name: pr-spec
description: "Push every repo's worktree branch for a spec written by /to-spec and open a draft PR for each, linked to each other."
---

You have been given a spec written by `/to-spec`, or the ticket ID of one. Its **Implementation Decisions** section has one subsection per repo, and each repo's work sits on branch `<ticket_id>` in the worktree `<repo>/worktrees/<ticket_id>`. Your job is to push each branch and open one draft PR per repo, all linked to each other. You do this yourself, in this session.

## Steps

1. (optional) If you have not already done so, read the spec. If you were given only a ticket ID, the spec is at `.claude/specs/<ticket_id>.md` in the root folder.

2. List the repos named in **Implementation Decisions**, plus the e2e suite repo named in **E2E Tests** unless that section says "None", and find each one's worktree. A repo with no worktree, or with no commits ahead of `origin/<default_branch>`, goes in the report and is skipped. Done when every repo in the spec is either mapped to a worktree with commits or marked skipped.

3. Push every mapped repo with `git push -u origin <ticket_id>` from the worktree. The user has approved pushing these branches and opening their draft PRs, so don't ask first.

4. Call the Skill tool with `draft-pr` and follow it for each pushed repo. The ticket ID is the spec's filename, and the acceptance criteria are the spec's **Acceptance Criteria** section. In each PR, list only the criteria that repo's work meets or was meant to meet. Keep the spec itself out of the PR. For the e2e suite's PR, fill the **Testing** section with the suite results from the `/verify` report. If `/verify` did not run the suite, say so there.

   Done when every pushed repo has a draft PR and every PR links to all the others, as `draft-pr` step 4 describes.

5. Report to the user: each PR's link, the commits pushed per repo, and the repos skipped. Leave the Linear issue's status alone; the user sets it to `Done`.
