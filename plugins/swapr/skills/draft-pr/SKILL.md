---
name: draft-pr
description: Open a draft pull request for a pushed branch with the GitHub CLI. Use after a ticket's branch is pushed, or when asked to open or draft a PR.
---

# Draft PR

A draft PR is the handoff to human reviewers, so its description has to match the branch, not the plan. The user marks it ready and merges it.

You need the repository folder and the pushed branch. Take the ticket ID, acceptance criteria, test results, review outcome, and related repositories from the conversation. If the ticket ID or acceptance criteria are missing, ask for them. Run every command from the repository folder, not a worktree.

## 1. Read the change

Read the commits and the diff between the default branch and the pushed branch. This step is done when you can trace every claim in the description to the diff or to a reported test result.

## 2. Write the description

Use these sections, leaving out any that have nothing to say:

```markdown
## Summary
What changed and why, in a few lines.

## Acceptance criteria
- [x] Each criterion, word for word, with where it is met
- [ ] Any criterion that is not met, with the reason

## Testing
The commands run and their results.

## Review notes
Findings the user declined, and open concerns.

## Related PRs
The PRs for this ticket in other repositories.
```

## 3. Open the PR

Use the Bash tool with a quoted heredoc, because Windows PowerShell can corrupt non-ASCII text piped to native commands:

```bash
gh pr create --draft --head <branch> --title "<ticket-id>: <summary>" --body-file - <<'EOF'
<description>
EOF
```

If a PR already exists for the branch, `gh` prints its link, so use that one and leave it unchanged. If `gh` fails for any other reason, such as a missing login or remote, stop and report the exact error. The branch is already pushed, so nothing is lost.

## 4. Link related PRs

For a ticket with PRs in several repositories, once all of them exist, add the links to each PR's Related PRs section with `gh pr edit <url> --body-file -`. This step is done when every PR links to all the others.

## 5. Remove the worktree and return to the default branch

The repository folder stays on an up-to-date default branch, so the next ticket starts from there. For each PR's branch that is checked out in a worktree (`git worktree list` shows it):

1. If the worktree has uncommitted changes other than stray `*.stackdump` files, stop and report them instead of removing it.
2. Run `git worktree remove --force <worktree path>`. The branch stays, locally and on the remote; if review needs changes, recreate the worktree from it with `git worktree add worktrees/<branch> <branch>`.
3. If the repository folder has uncommitted changes, stop and report them. Otherwise run `git checkout <default_branch>` and `git pull --ff-only` in it.

Keep the `worktrees/` folder itself. This step is done when no PR branch is checked out in a worktree and the repository folder is on an up-to-date default branch.

## 6. Report

Give the user each PR's link, and confirm each repository folder is on its default branch.
