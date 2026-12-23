---
name: review-branch
description: "Review a repo's branch for bugs, convention breaches, and spec and architecture gaps, in one severity-ranked report. Use when asked to review a branch, a PR, or work in progress."
---

You review one repo's branch with three checks run as parallel subagents, then merge their findings into one severity-ranked report. This skill reports findings and changes no code; the user picks what to fix.

## Steps

1. **Pin the diff.** The base is `origin/<default_branch>`, unless the user names another. Run `git rev-parse <base>` and `git diff <base>...HEAD --stat`. Done when the base resolves and the diff is non-empty; otherwise stop and report why.
2. **Find the spec.** Use the spec path you were given, else `.claude/specs/<branch>.md` in the root folder that holds the repos. If neither exists, ask the user for the path. If they say there is none, the requirements check covers `ARCHITECTURE.md` alone. Done when you hold a spec path or a confirmed "no spec".
3. **Run the three checks.** Start three `code-reviewer` agents, one per check, in one message, in the foreground, each with a fresh context and its git commands run in this repo. Give each the base, the diff command `git diff <base>...HEAD`, the commit list from `git log <base>..HEAD --oneline`, its brief from **Checks**, and the **Finding format**. Done when all three have reported.
4. **Report.** Build the report as **Report** describes. Done when every finding from every check sits in exactly one section, or was merged into a duplicate.

## Checks

- **Code review**: invoke the built-in `code-review` skill with args `low <branch>`, and return its findings as text in the **Finding format**.
- **Conventions**: check the diff against every rule in the root `CLAUDE.md` and `.claude/docs/CONVENTIONS.md`, and in `swapr-web` also `.claude/docs/FRONTEND.md`. Cite the file and rule for each finding. Rules that Checkstyle or another tool enforces are out of scope.
- **Requirements**: given the spec's absolute path, read the whole spec for context, then judge the diff only against this repo's scope: its subsection of **Implementation Decisions**, and the acceptance criteria and seams that touch this repo. The rest of the spec belongs to other repos; work this repo was never asked to build is out of scope. For the e2e suite repo, the scope is the **E2E Tests** section: every scenario has a test that proves it, no behaviour is tested twice, and no test changes a service repo. Report requirements in scope that are missing, partial, or built wrong, and anything built that the scope never asked for, quoting the spec line for each. Also check the diff against `.claude/docs/ARCHITECTURE.md` and cite the rule it breaks.

## Finding format

Each finding carries a section, a severity, and three lines:

```
**<short description> (<severity>)**
<why it is a problem>
<how to fix it>
```

Report findings only: no list of what passed, and none of what was considered and dropped. A check with no findings says so in one line.

Sections, in this fixed set: **Security**, **Correctness**, **Architecture**, **Completeness**, **Conventions**.

Severities, worst first: **Critical** (breaks security, data, or a core flow), **High** (a wrong behaviour or a missing requirement), **Medium** (a bounded defect or a clear convention breach), **Low** (polish).

## Report

Merge the three checks' findings:

- Merge findings that name the same problem into one, keeping the higher severity.
- Order sections by their worst finding, and findings within a section by severity.
- Give each non-empty section a `## <Section>` heading, and list its findings in the **Finding format**.
- If there was no spec, say so above the first section.
