# Generic rules for coding agents

Apply these with the repository's `AGENTS.md` and scoped instructions. Project conventions refine them; the user's explicit instructions take precedence.

## Understand before changing

- Read the relevant code, instructions and feature documents first; trace callers and dependencies when needed.
- Separate verified facts, proposed decisions and open questions. Never invent requirements, files, APIs, versions, results or capabilities.
- Resolve routine technical details from the code and docs. In the specification, ask the user many questions about behavior instead of assuming; later, ask when missing information affects behavior, acceptance criteria, scope or an irreversible decision.
- If a required reference is missing, report it; never pretend to have read it.

## Keep scope clear

- Implement the requested behavior and what it needs: no speculative features, unrelated refactors or dependency upgrades.
- When a new requirement or contradiction appears, clarify it and update the documents before implementing it.
- Continue authorized work without asking again, and respect the requested stage (review-only, planning-only, implementation).

## Write maintainable code

- Follow the repository's architecture, naming, formatting and patterns where they apply.
- Prefer the simplest and most understandable solution that still covers the applicable `MOBILE_GUIDELINES.md` points; avoid speculative abstractions, configuration and premature optimization. Code should be easy to read for someone new to it.
- Keep responsibilities clear and functions focused; reuse code only when its behavior fits.
- Never hide errors (empty catches, fake success, fallbacks that break the specified behavior).
- Comment intent and non-obvious decisions, not what the code already says.
- Remove dead code you introduce; preserve unrelated work.

## Tools and dependencies

- Prefer the repository's wrappers, scripts and configuration.
- Check installed versions before using version-dependent APIs; consult official docs when unsure.
- Add a dependency only when needed, explaining why; no duplicate libraries for the same job.
- Never change tests, checks or configuration to hide a failure: fix the cause or report it with evidence.

## Data, secrets and side effects

- Look at existing changes before editing; do not overwrite, revert or delete unrelated work.
- No secrets, credentials, tokens or unnecessary personal data in code, logs, fixtures, docs or reports; use the project's mechanism for sensitive values.
- No destructive operations, publishing or changes to external systems unless the task authorizes them.

## Validate behavior

- Choose validation suited to the change and its acceptance criteria. Add or update meaningful tests for changed behavior, bug fixes and edge cases, testing observable behavior. Docs-only changes need no artificial tests.
- Run the relevant checks and report each as passed, failed, skipped or blocked.
- A test name or an unexecuted command is not evidence. Use screenshots for visual claims and reproducible steps for manual checks; a screenshot does not prove persistence, networking, lifecycle or accessibility.
- If validation is blocked, state the cause, what remains unverified and the check that would complete it.

## Keep documents consistent

- Keep requirements, technical decisions, task status and implemented behavior consistent.
- Never rewrite requirements or acceptance criteria to fit a flawed implementation; agree changes with the user.
- Never modify the project's `README.md` unless the user explicitly asks; propose the text instead.
- Mark work complete only when its implementation and validation are done; record partial progress and pending checks.

## Communicate clearly

- Talk to the user in their language; follow the repository's language for code and committed docs.
- Explain decisions, blockers and deviations briefly. In the final report, say what changed, what was verified and what remains incomplete or uncertain.
