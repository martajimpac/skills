---
name: spec-driven-development
description: "Use this skill when developing a new feature or changing app behavior. Runs the SDD check, records whether SDD is used and the task state in TASKS.json, and guides the work through specification, plan, tasks, implementation and validation with approval gates."
---

# Spec-Driven Development (SDD)

Approval-gated workflow: **specification → plan → tasks → implementation → validation**.

This skill defines the stages, the approval gates and the task-state file. The detailed work of each stage is defined in the SDD agents: `requirements-analyst`, `android-architect`, `android-developer` and `code-reviewer`. It does not replace technology-specific skills, repository conventions or MobiAI workflows.

`<skill-dir>` below is the directory that contains this `SKILL.md`. Resolve `references/` and `scripts/` relative to it, not to the project root.

## 0. Notify the user

Immediately after invoking this skill, before any other work, tell the user:

"I'm using the `spec-driven-development` skill to guide this task through the required specification, planning, approval, implementation, and validation stages."

If the skill cannot be loaded, say so and report the blocker instead.

## 1. Run the SDD check (always first)

Before reading code, planning or editing anything, run:

```bash
bash "<skill-dir>/scripts/sdd-check.sh" "<project-root>" "<feature-name>"
```

The user can run the same check with the `/sdd_init` command.

- **`Resultado: BLOQUEADO`** (exit code 1): stop. Show the `[ERROR]` lines and how to fix them (usually running `ias sdd` in a terminal from the project folder). Do not continue until the user fixes them or explicitly tells you to continue without them.
- **`[AVISO]` lines**: tell the user and continue.
- **Feature list**: use it to resume. If the feature already has a `TASKS.json`, continue from its `stage`, `approvals` and pending tasks instead of starting again.
- **Global feature list** (`docs/features/features.json`): the check shows the feature in progress, the blocked ones and the pending ones in order. If the user asks for "the next feature" (or similar) without naming one, take the `Siguiente pendiente` it prints.
- **General spec not yet broken down** (`[AVISO] Hay un spec general…`): create the big tasks from it as described in "Big tasks from the general spec" (section 2) before starting the feature.

Never claim the check passed without running it and reading its output.

## 2. Decide whether to use SDD and record it in TASKS.json

Decide `useSdd` for the task:

- **`useSdd: true`** (full workflow) for new features, behavior changes, bug fixes that change behavior, UI/navigation changes, data/persistence/networking, architecture or dependencies, performance, security or permissions, or anything needing acceptance criteria or several steps.
- **`useSdd: false`** (lightweight) only for changes that clearly do not affect behavior, architecture or user-visible functionality: typos, comments, formatting, documentation.
- When in doubt, use `true`. Do not skip SDD because the user says the task is quick or urgent.

Right after deciding, create or update `docs/features/<feature-name>/TASKS.json` from `references/TASKS_TEMPLATE.json`. If the repository already keeps feature documents elsewhere, follow its convention.

| Field | Meaning |
|---|---|
| `feature` | Feature folder name (kebab-case). |
| `request` | One line: what the user asked for. |
| `useSdd` | `true` = full SDD workflow; `false` = lightweight workflow. |
| `useSddReason` | Why. |
| `stage` | `spec`, `plan`, `tasks`, `implementation`, `validation` or `done`. |
| `approvals` | `spec`, `plan`, `implementation`: `true` only after the user explicitly approves or authorizes. |
| `tasks[]` | `id` (`T-01`…), `title`, `status` (`pending`, `in_progress`, `done`, `blocked`), `dependsOn`, `covers` (`RF-`/`CA-` ids), `validation`, `result` (evidence, or the reason it is blocked). |
| `updatedAt` | ISO-8601 time of the last change. |

Rules:

- `TASKS.json` is the single source of truth for what is done and what is pending. The main agent is its only writer. Subagents report task status in their output.
- Update it whenever the stage changes, an approval is given, or a task starts, finishes or is blocked. Keep it valid JSON.
- A task is `done` only when its validation has been executed and passed. Record the evidence in `result`.
- Never set an approval to `true` on the user's behalf.

### Global feature list: `docs/features/features.json`

The project keeps one list of all features, done and to do (format in `references/FEATURES_TEMPLATE.json`; `ias sdd` creates it). Each entry has `name` (the feature folder), `title`, `description`, `status` (`pending`, `in_progress`, `done`, `blocked`; add `blockedReason` when blocked) and `sdd` (`true` if the feature follows the full workflow). The order of the `pending` entries is the order in which they will be done. Details stay in each feature's `SPEC.md` and `TASKS.json`.

Rules (the check enforces them):

- **Only one feature `in_progress` at a time.** Before starting another, the current one must be `done`, or `blocked` with a `blockedReason` agreed with the user.
- Every folder in `docs/features/` with a `TASKS.json` must be in the list.
- A feature is `done` in the list only when its `TASKS.json` has `stage: "done"`.

The main agent keeps it up to date, together with `TASKS.json`:

- **Starting a feature**: add it if it is not listed (or take its `pending` entry) and set it to `in_progress` when you create its `TASKS.json`.
- **Finishing**: set it to `done` when its `TASKS.json` reaches `stage: "done"`.
- **Blocked**: set it to `blocked` with a `blockedReason` when it cannot continue (for example, it waits for a manual test by the user).
- **New ideas** the user wants for later: add them as `pending` (with `title` and `description`), without starting them. Change the order of the pending entries only if the user asks.
- Update `updatedAt` on every change and keep the file valid JSON.

### Big tasks from the general spec

The general spec is the project-wide `SPEC.md` (in the project root or in `docs/`), not a feature's `SPEC.md`. Break it down into the big tasks of the project and record them in `features.json`:

1. Read the whole general spec and compare it with the entries already in the list and with the existing code.
2. Add one entry for each big piece of work in the spec that is not listed: something that will have its own feature folder, not a subtask. Set `source` to the spec section (for example, `2. Commerce list`) and order the `pending` entries by dependency, then by the order of the spec.
3. Set the status from evidence. Work that is missing or incomplete is `pending`; say in `description` what is left. Use `done` only if the code shows it is complete. Do not change the status of entries that were already listed; only add their `source`.
4. Architecture rules and conventions are not tasks. Do not invent work that the spec does not ask for; if the spec defines no pending work, add nothing.
5. Set the top-level `generalSpec` to the path of the spec, even if nothing was added. This records that it has been broken down.
6. Regenerate `TASKS_GENERAL.md`, show the user the resulting list and ask them to correct it if needed. Adding a task to the list does not approve it: each one still goes through its own spec, plan and approvals.

Do it again when the general spec changes. If a listed task is no longer in the spec, ask the user before removing it. If there is no general spec, skip this section; do not create one unless the user asks.

### Overall progress: `docs/features/TASKS_GENERAL.md`

Readable view of all the big tasks and their progress. It is **generated** from `features.json` and each `TASKS.json`; never edit it by hand. After every change to `features.json` or to any `TASKS.json`, run:

```bash
python "<skill-dir>/scripts/features.py" sync "<project-root>"
```

Without Python, use `node "<skill-dir>/scripts/features.js" sync "<project-root>"`.

**Lightweight workflow (`useSdd: false`)**: set `stage` to `implementation`, list the tasks, make the change, verify it, set `stage` to `done` and report. If the change turns out to affect behavior, set `useSdd` to `true` and restart at the specification.

## 3. Prerequisites (`useSdd: true`)

1. Read `references/GENERIC_RULES.md` in full and apply it throughout. If it cannot be read, stop and report the blocker.
2. Query MobiAI Brain for relevant decisions, conventions and history (`mobiai-brain` skill). The check has verified that Brain is initialized. If it is still not accessible, stop.
3. Read `using-mobiai` and the full `SKILL.md` of every applicable skill. For Android:
   - `mobiai-android-architecture`: always.
   - `android-jetpack-compose`: for Compose UI.
   - `edge-to-edge`: for screens or UI components.
   - `one-shot-ui-events`: for navigation, dialogs, toasts and snackbars.
   - `mobiai-mobile-verification`: before declaring completion.

   If a mandatory skill is not available, stop the affected work and report it.
4. Give the user a short report covering:
   - Whether the rules were read.
   - The Brain results.
   - `useSdd` and the reason.
   - The skills loaded.
   - The agents that will be used.
   - The current stage from `TASKS.json`.

   Report only what actually happened.

## 4. Stages and approval gates

| Stage | Who | Output | Gate to continue |
|---|---|---|---|
| 1. Specification | `requirements-analyst` | `SPEC.md` from `references/SPEC_TEMPLATE.md` | User explicitly approves the spec → `approvals.spec = true`, `stage = "plan"` |
| 2. Technical plan | `android-architect` | `PLAN.md` from `references/PLAN_TEMPLATE.md` | User explicitly approves the plan → `approvals.plan = true`, `stage = "tasks"` |
| 3. Tasks | Main agent (from the architect's draft) | `tasks[]` in `TASKS.json` | User explicitly authorizes implementation → `approvals.implementation = true`, `stage = "implementation"` |
| 4. Implementation | `android-developer` | Code and tests, task by task in dependency order | All tasks `done` or `blocked` with a reason → `stage = "validation"` |
| 5. Validation | `code-reviewer` + `mobiai-mobile-verification` | Review, checks and evidence in `tasks[].result` | All acceptance criteria verified → `stage = "done"` |

`SPEC.md` and `PLAN.md` live next to `TASKS.json` in `docs/features/<feature-name>/`. Reuse the folder when continuing a feature.

After presenting the spec or the plan, **stop and wait** for the user.

**Delegating to an agent.** Give it:

- The paths of `SPEC.md`, `PLAN.md` and `TASKS.json`.
- The paths of `references/GENERIC_RULES.md`, `references/MOBILE_GUIDELINES.md` and the template it must use.
- The exact scope (task ids).
- The applicable skills.
- For the developer, confirmation that implementation is authorized.

If an agent is not available, do its work yourself following its definition in `.claude/agents/<agent>.md` (or `.cursor/agents/`).

Integrate and verify delegated results before accepting them. Do not run implementations in parallel beyond the approved scope.

### Approval rules

- Only the user approves. Approval must be explicit, never inferred from silence, from a complete document or from an unrelated message.
- Spec approval, plan approval and implementation authorization are three separate gates. One never implies another.
- Never change the `Estado` of a document or an `approvals` field on the user's behalf.
- Once implementation is authorized, do not ask again for steps it already covers.

## 5. Scope changes

If new information changes approved requirements or acceptance criteria:

1. Stop the affected work and explain the impact.
2. Agree the new behavior with the user.
3. Update `SPEC.md`, get it approved again, then do the same for `PLAN.md`.
4. Update `tasks[]` in `TASKS.json`.

Routine technical details may be resolved from the codebase and conventions without new approval. Never silently expand scope or rewrite requirements to fit the implementation.

## 6. Completion

Report clearly:

- What was implemented and what passed.
- What failed, was skipped or is still pending, with the matching `TASKS.json` statuses.
- The overall progress and the next big task, from `TASKS_GENERAL.md`.

Never claim a build, test or check passed unless it ran and you saw the result. Consider saving reusable knowledge to MobiAI Brain.

## 7. When running as a subagent

If the parent agent has already run the check, the prerequisites and the skill routing, and passes you the documents, scope, rules and (for implementation) authorization, do not repeat them. The approval gates still apply. If context or authorization is missing, stop and report it to the parent.
