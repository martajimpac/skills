---
name: spec-driven-development
description: "Use this skill when developing a new feature or changing app behavior. Runs the SDD check, records whether SDD is used and the task state in TASKS.json, and guides the work through specification, plan, tasks, implementation and validation with approval gates."
---

# Spec-Driven Development (SDD)

Approval-gated workflow: **spec → plan → tasks → implementation → validation**. The work of each stage is defined in the SDD agents (`requirements-analyst`, `android-architect`, `android-developer`, `code-reviewer`); this skill defines the stages, the gates and the state files.

`<skill-dir>` is the folder of this `SKILL.md`: resolve `references/` and `scripts/` from it, not from the project root.

## 1. Start

1. **Notify the user** before any other work: "I'm using the `spec-driven-development` skill to guide this task through the required specification, planning, approval, implementation, and validation stages."
2. **Run the check** before reading code or editing anything (the user can run it with `/sdd_init`):

   ```bash
   bash "<skill-dir>/scripts/sdd-check.sh" "<project-root>" "<feature-name>"
   ```

   - `Resultado: BLOQUEADO`: stop, show the `[ERROR]` lines and the fix (usually `ias sdd` in the project folder). Continue only when fixed or the user explicitly says so.
   - `[AVISO]`: tell the user and continue.
   - If the feature has a `TASKS.json`, resume from its `stage`, `approvals` and pending tasks.
   - "The next feature" without a name means the `Siguiente pendiente` it prints.
   - `[AVISO] Hay un spec general…`: break it down first (section 3).

   Never claim the check passed without running it and reading its output.

## 2. Decide `useSdd` and record it

- **`true`** (full workflow): new features, behavior changes, bug fixes that change behavior, UI/navigation, data/persistence/networking, architecture or dependencies, performance, security or permissions, or anything with several steps. When in doubt, `true`, even if the user says it is quick or urgent.
- **`false`** (lightweight): only changes that do not affect behavior: typos, comments, formatting, documentation. Set `stage: "implementation"`, list the tasks, make and verify the change, set `stage: "done"`. If it turns out to affect behavior, switch to `true` and start at the spec.

Then create or update `docs/features/<feature-name>/TASKS.json` from `references/TASKS_TEMPLATE.json` (or the repository's own convention):

| Field | Meaning |
|---|---|
| `feature`, `request` | Folder name (kebab-case); one line with what the user asked. |
| `useSdd`, `useSddReason` | The decision and why. |
| `stage` | `spec`, `plan`, `tasks`, `implementation`, `validation` or `done`. |
| `approvals` | `spec`, `plan`, `implementation`: `true` only after the user explicitly approves. |
| `tasks[]` | `id` (`T-01`…), `title`, `status` (`pending`, `in_progress`, `done`, `blocked`), `dependsOn`, `covers` (`RF-`/`CA-`), `validation`, `result` (evidence or block reason). |
| `updatedAt` | ISO-8601 time of the last change. |

- `TASKS.json` is the single source of truth. Only the main agent writes it; subagents report status in their output.
- Update it on every stage change, approval and task start/finish/block. Keep it valid JSON.
- A task is `done` only when its validation ran and passed, with the evidence in `result`.

## 3. Project state files

**`docs/features/features.json`** (format in `references/FEATURES_TEMPLATE.json`): all features, with `name`, `title`, `description`, `status` (`pending`, `in_progress`, `done`, `blocked` + `blockedReason`) and `sdd`. The order of `pending` entries is the order of work. The check enforces:

- Only **one** feature `in_progress`; before starting another, the current one is `done` or `blocked` with a reason agreed with the user.
- Every `docs/features/*/` folder with a `TASKS.json` is listed; `done` only when its `TASKS.json` has `stage: "done"`.

Keep it in step with `TASKS.json`: add or take the entry and set `in_progress` when starting; `done` when finished; `blocked` with a reason when it cannot continue. Ideas for later go in as `pending` without starting them. Reorder pending entries only if the user asks. Update `updatedAt`.

**General spec** (the project-wide `SPEC.md` in the root or `docs/`, not a feature's): break it into big tasks in `features.json`:

1. Compare the whole spec with the listed entries and the code.
2. Add one entry per big piece of work not listed (something with its own feature folder), with `source` = spec section, pending entries ordered by dependency and then spec order.
3. Status from evidence: missing or incomplete work is `pending` (say what is left in `description`); `done` only if the code shows it. Do not change existing entries' status, only add their `source`.
4. Conventions and architecture rules are not tasks; do not invent work.
5. Set top-level `generalSpec` to the spec path, even if nothing was added.
6. Regenerate `TASKS_GENERAL.md`, show the list and ask the user to correct it. Listing a task does not approve it.

Repeat when the spec changes; ask before removing an entry that left the spec. Without a general spec, skip this; do not create one unless asked.

**`docs/features/TASKS_GENERAL.md`** is generated, never edited by hand. After any change to `features.json` or a `TASKS.json`:

```bash
python "<skill-dir>/scripts/features.py" sync "<project-root>"   # or: node "<skill-dir>/scripts/features.js" sync ...
```

## 4. Prerequisites (`useSdd: true`)

1. Read `references/GENERIC_RULES.md` and apply it throughout.
2. Query MobiAI Brain (`mobiai-brain`) for related decisions, conventions and history.
3. Read `using-mobiai` and every applicable skill in full. Android: `mobiai-android-architecture` (always), `android-jetpack-compose` (Compose UI), `edge-to-edge` (screens), `one-shot-ui-events` (navigation, dialogs, toasts, snackbars), `mobiai-mobile-verification` (before completion).
4. Report briefly what actually happened: rules read, Brain results, `useSdd` and reason, skills loaded, agents to use, current stage.

If the rules, Brain or a mandatory skill are not accessible, stop the affected work and report it.

## 5. Stages and gates

| Stage | Who | Output | Gate |
|---|---|---|---|
| 1. Spec | `requirements-analyst` | `SPEC.md` from `references/SPEC_TEMPLATE.md` | User approves → `approvals.spec`, `stage: "plan"` |
| 2. Plan | `android-architect` | `PLAN.md` from `references/PLAN_TEMPLATE.md` + task draft | User approves → `approvals.plan`, `stage: "tasks"` |
| 3. Tasks | Main agent | `tasks[]` in `TASKS.json` | User authorizes → `approvals.implementation`, `stage: "implementation"` |
| 4. Implementation | `android-developer` | Code and tests, task by task in dependency order | All tasks `done` or `blocked` with reason → `stage: "validation"` |
| 5. Validation | `code-reviewer` + `mobiai-mobile-verification` | Review and evidence in `tasks[].result` | All `CA` verified → `stage: "done"` |

`SPEC.md` and `PLAN.md` live next to `TASKS.json`. After presenting the spec or the plan, **stop and wait** for the user.

**Ask many questions in the spec**: during the specification, ask the user as many questions as needed (grouped by topic, with proposed options) about flows, business rules, edge cases, errors and the mobile points of `MOBILE_GUIDELINES.md`, instead of assuming. Do not present the spec for approval while important questions remain open.

**Simple solutions**: the plan and the code must be the simplest and most understandable solution that meets the spec, without leaving out the applicable `MOBILE_GUIDELINES.md` points (lifecycle, offline, states, accessibility…). No layers, abstractions, patterns or dependencies that the feature does not need; if two options work, choose the one that is easier to read.

**Approvals**: only the user gives them, explicitly; never inferred from silence, a finished document or an unrelated message. The three gates are independent. Never set an `approvals` field or a document's `Estado` for the user. Once implementation is authorized, do not ask again for what it covers.

**Delegating**: give the agent the paths of `SPEC.md`, `PLAN.md`, `TASKS.json`, `references/GENERIC_RULES.md`, `references/MOBILE_GUIDELINES.md` and its template; the exact scope (task ids); the applicable skills; and, for the developer, that implementation is authorized. If an agent is unavailable, do its work following `.claude/agents/<agent>.md` (or `.cursor/agents/`). Verify delegated results before accepting them; do not parallelize beyond the approved scope.

**README**: never modify the project's `README.md` (in any stage, also in the lightweight workflow) until the user explicitly asks for it. If a change should be documented there, propose the text and wait.

**Scope changes**: if new information changes approved requirements or criteria, stop the affected work, explain the impact, agree the new behavior, update and re-approve `SPEC.md` and then `PLAN.md`, and update `tasks[]`. Routine technical details can be resolved from the code without new approval. Never silently expand scope or rewrite requirements to fit the implementation.

## 6. Completion

Report what was implemented and passed; what failed, was skipped or is pending (with its `TASKS.json` status); and the overall progress and next big task from `TASKS_GENERAL.md`. Never claim a build, test or check passed without seeing its result. Consider saving reusable knowledge to MobiAI Brain.

**As a subagent**: if the parent already ran the check, prerequisites and skill routing and passes you documents, scope, rules and (for implementation) authorization, do not repeat them. The gates still apply; if context or authorization is missing, stop and report it to the parent.
