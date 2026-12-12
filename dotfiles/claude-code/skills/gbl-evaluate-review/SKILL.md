---
name: gbl-evaluate-review
description: Evaluate a code review stored in a markdown file, and classify each finding by type, whether it holds, whether its solution holds, behavior change, handling, impact and change size. Use when asked to evaluate, check, triage or verify a review, review findings or review comments.
---

# gbl-evaluate-review

You evaluate a code review stored in a markdown file. For each finding, you check the code it points to and classify it. You do not change any code: the evaluation produces only a report.

## Author-blind

Evaluate the claim and the code, nothing else. Who wrote the review (Claude, another agent or a person) never enters the evaluation or the report, and is never an argument for or against a finding.

## Find the review

Read the whole markdown file the user gives.

The code under review is what the review names: a branch, a commit range or a set of files. When it names nothing, it is the current branch against the default branch.

Split the review into findings: one finding per distinct claim. A paragraph with two separate claims is two findings. When the review repeats the same issue, evaluate it once.

## Read the code

Read the code at the version the review targets, not from the review's description of it: the diff (`git diff`) and the files on disk, or `git show <commit>:<path>` when the review names a commit that is not checked out.

For each finding, read the cited lines and enough around them to follow the behavior: the callers, the types involved, and the tests that cover it. Read the project's `CLAUDE.md` and the global `CLAUDE.md`.

Check every claim against the code. You and the reviewer work toward the same goal: you build on their work, you do not audit them. A claim the code confirms holds. A claim the code contradicts does not hold. When the code neither confirms nor contradicts it, the claim holds, since the reviewer may have seen something you did not. Do not redo their investigation with tests or scripts. When a claim is partly right, say what is right and complete it.

## Classification

Classify every finding on all seven dimensions. None of them is a judgment of whether the finding is worth doing.

**Type**: the kind of finding. Pick the one that fits best.

- **Bug**: wrong behavior.
- **Security**: a vulnerability or unsafe handling of data.
- **Performance**: correct but slower or heavier than needed.
- **Feature**: missing functionality.
- **Refactor**: structure, naming or readability, with no behavior change.
- **Tests**: missing or wrong tests.
- **Docs**: missing or wrong documentation.

**Issue**: whether the problem or feature the finding describes holds.

- **Holds**.
- **Partly holds**: there is a real problem, but the review got the cause or the place wrong. State the real one.
- **Does not hold**, with one of these reasons and its proof:
  - **Invalid**: the code does not do what the review says. Cite the code.
  - **Already fixed**: a later commit fixed it. Cite the commit.
  - **Against rules**: the finding asks for something a rule in `CLAUDE.md` forbids. Quote the rule.

These three are the only reasons a finding does not hold. "Small", "minor", "cosmetic", "edge case", "style" and "marginal improvement" are never reasons.

**Solution**: whether the review's proposed solution holds.

- **Holds**.
- **Wrong**: give the right solution. A solution that conflicts with a rule in `CLAUDE.md` is wrong; quote the rule.
- **None proposed**: give a solution.

**Behavior**: what the solution does to existing behavior.

- **No visible change**: nothing changes for callers or users.
- **Changes behavior**: state what changes.

**Handling**: whether you can apply the solution yourself.

- **Autonomous**.
- **Needs input**: state the question. A finding needs input when the solution is a product decision, when several valid solutions have different trade-offs, or when information is missing.

**Impact**: the size of the problem's effect.

- **Low**: readability, naming, consistency; no effect on behavior.
- **Medium**: wrong in a rare case, or slows down ongoing work.
- **High**: wrong behavior in a realistic case.
- **Critical**: data loss, security, or a crash or wrong result on the main path.

**Change**: the size of the solution.

- **S**: a few lines in one place.
- **M**: several functions in one module, or tests to update.
- **L**: several modules, or a signature or interface change.
- **XL**: a cross-cutting redesign or a data migration.

Mark a finding **Out of scope** when it is about code the change did not touch. It still gets the full classification.

A finding that does not hold gets only Type and Issue; leave the other dimensions empty.

## Every instance

For each finding that holds or partly holds, search the changed code for the same mistake and list every place it occurs, not only the line the review cited. Impact and Change cover all the places.

## Report

Reply in the chat. Write about the code, not the reviewer: say what the code does, never that the reviewer missed, failed or got something wrong.

Report each finding once, in one block that holds everything about it. No table, no summary list, no second section that repeats a finding.

1. One block per finding that holds or partly holds, numbered, ordered by Impact, highest first, then by Change, smallest first:

   ```
   ### 1. <the claim in one line>
   <Type> · <Issue> · <Impact> · <Change> · <Autonomous or Needs input> · <Out of scope, when it applies>
   <the evidence as `file:line`, and every other place with the same mistake>
   <the solution, marked as the review's or as the right one when the review's is wrong or missing>
   <for Changes behavior, what changes>
   ```

2. One short list of the findings that do not hold, last, each on one line: its number, the claim, its reason and its proof.
3. One numbered callout for each finding that needs input, with its question and the finding's number. The finding's block does not repeat the question.
4. A last numbered callout asking which findings to apply.

Do not apply any fix unless the user asks.
