---
name: code-review-spec
description: "Review every repo's worktree for a spec written by /to-spec with review-branch per repo, plus a global check across repos."
---

You have been given a spec written by `/to-spec`, or the ticket ID of one, which puts it at `.claude/specs/<ticket_id>.md`. Its **Implementation Decisions** section has one subsection per repo, and each repo's work sits on branch `<ticket_id>` in the worktree `<repo>/worktrees/<ticket_id>`. You review that work with one **repo subagent** per repo and one **global subagent** across them, then report. This skill reports findings and changes no code; the user picks what to fix. When the user resolves a finding by accepting the code over the spec, update the spec to match.

Each repo subagent runs the `review-branch` skill at `.claude/skills/review-branch/SKILL.md`, which owns the checks, the **Finding format**, and the report layout.

## Steps

1. **Map the repos.** List the repos named in **Implementation Decisions**, plus the e2e suite repo named in **E2E Tests** unless that section says "None", and find each one's worktree. For each worktree, the base is `origin/<default_branch>` unless the user names another; a worktree with no commits ahead of its base is "nothing to review". Done when every repo is mapped to a worktree with commits to review, marked missing, or marked "nothing to review".
2. **Start the subagents.** In one message, in the foreground, each with a fresh context, start:
   - One **repo subagent**, a `branch-reviewer` agent, per reviewable service repo. The e2e suite repo gets no repo subagent; the global subagent reviews it. It works inside that repo's worktree and runs `review-branch` there, given the spec's absolute path and the repo's name. Its requirements check covers only that repo's part of the spec, as `review-branch` defines it; it does not judge the repo against other repos' requirements.
   - One **global subagent**, a `code-reviewer` agent, given the spec's absolute path, each reviewable worktree with its diff command `git diff <base>...HEAD`, the **Global checks**, and the **Finding format** from `review-branch`. Each of its findings names the repos involved and quotes the spec line.

   Done when every subagent has reported.
3. **Report.** For each service repo, a `# <repo>` heading with its branch and worktree path, then that repo subagent's report as returned. Then a `# Global` section with the global subagent's findings, grouped and ordered as `review-branch`'s **Report** describes. End with the repos marked missing or "nothing to review".

## Global checks

- **Contract agreement**: for every API contract in the spec, the provider's implementation, every consumer, and the e2e tests agree on method, path, auth, request and response fields, status codes, and error codes. Report each e2e assertion the implementation would fail as a predicted failing test, naming the test and the code that breaks it.
- **Completeness**: every acceptance criterion in the spec is fully met by the combined work across repos.
- **E2E coverage**: every scenario in **E2E Tests** has a test in the e2e suite that proves it, and no behaviour is tested twice in the suite.
- **Test boundary**: service repos hold only unit tests, with no test that drives an endpoint or needs another running service; the e2e suite holds no unit tests of service internals; no behaviour is tested both in a service repo and in the suite.
- **Out of Scope**: no repo builds a feature the spec never asked for, or one its **Out of Scope** section excludes.
