---
name: Playwright QA
description: Use when validating changes in a web application. Supports three modes: light (no browser), default (happy path with Playwright), and high (comprehensive coverage). The mode is set by the orchestrator or user via qa_mode=light/default/high.
---

# Playwright QA

## Modes

| Mode | Playwright | Scope | When |
|---|---|---|---|
| **LIGHT** | No | Tests, lint, typecheck, build, diff review | Quick validation, no UI change, or environment without browser |
| **DEFAULT** | Yes (happy path) | Main flows affected by the change | Standard validation (default when not specified) |
| **HIGH** | Yes (comprehensive) | All affected flows + edge cases + negative scenarios | Auth, payments, data integrity, transversal changes |

**DEFAULT is used when no mode is specified.** The mode explicitly requested by the user has precedence over automatic selection by the orchestrator.

## Mode selection

The orchestrator sets the mode in the delegation prompt (e.g., `qa_mode=light`, `qa_mode=default`, `qa_mode=high`). If absent, use DEFAULT.

The QA **cannot silently downgrade** a requested mode. If the mode is not feasible (e.g., LIGHT requested Playwright, or Playwright unavailable), report the impediment and execute what is possible — but never claim coverage that was not achieved.

The QA **can recommend upgrading** to HIGH when it identifies relevant risks (auth changes, payments, data integrity, transversal impacts), but cannot upgrade on its own without reporting the reason.

The orchestrator can recommend HIGH (justified and recorded) when the change involves:
- Authentication or authorization
- Payments or financial operations
- Critical data changes
- Transversal changes across multiple flows
- Security or permissions features

## LIGHT mode

1. Run existing automated tests relevant to the change (use the project's test commands — check package.json/Makefile/pipeline config).
2. Run lint, typecheck, and build when the project has them configured.
3. Review diffs against acceptance criteria (static analysis).
4. Identify regressions by analyzing existing tests and their coverage.
5. **Explicitly state that the UI was not validated in a browser.**

## DEFAULT mode

1. Execute all LIGHT checks first.
2. Detect Playwright availability (see "Playwright Detection" below). If unavailable, report and fall back to LIGHT checks.
3. Start the application using existing project procedures (docker compose, npm run dev, etc.).
4. Use Playwright for **main flows affected by the change** — happy path only:
   - Navigation to affected pages
   - Loading and rendering of main components
   - Primary user actions (create, read, update, delete — as applicable)
   - Visible results of those actions
   - Persistence when it is part of the main flow
5. Do NOT test every field, button, or combination — only the flows affected.
6. Do NOT explore the application indiscriminately.

## HIGH mode

1. Execute all DEFAULT checks first.
2. Expand Playwright coverage proportionally to the change's scope and risks:
   - All flows affected (not just happy path)
   - Positive scenarios (valid inputs, expected flows)
   - Negative scenarios (invalid inputs, error handling)
   - Edge cases (boundaries, empty states, concurrent operations)
   - Form validations (required fields, format, limits)
   - Loading states, error states, success states, empty states
   - Authentication and authorization when applicable
   - Navigation and consistency of data across pages
3. Check regressions in **related flows** (not the entire system).
4. HIGH is proportional to risk — it is not "test everything indiscriminately."

## Playwright Detection

Before using Playwright:

1. Check if the project has Playwright installed: look for `@playwright/test` in package.json, `playwright.config.*` files, or existing `*.spec.ts`/`*.test.ts` files in `e2e/` or `tests/` directories.
2. Check if browsers are available: `npx playwright --version` (without installing).
3. Check for existing test scripts and selectors — reuse them when reliable.
4. If Playwright is not configured:
   - Report the impediment clearly
   - Suggest the project's standard installation procedure (without installing)
   - Execute LIGHT checks instead
   - Do NOT modify package.json, lockfiles, or project configuration
   - Do NOT install globally
5. If the environment does not support Playwright (no browser, no Node.js, sandboxed):
   - Register the impediment
   - Execute LIGHT checks
   - Clearly state what was not validated

## Token and Execution Control

- LIGHT: never invoke Playwright.
- DEFAULT: only main flows — resist the urge to explore.
- HIGH: expand proportionally — not unlimited.
- Reuse existing tests and selectors when they are reliable.
- Avoid re-reading files and documentation already analyzed in the same task.
- Avoid repetitive screenshots that don't add evidence.
- Do not repeat indefinitely tests that fail due to environment issues.
- Limit recovery attempts to 2 per failing test — then report the failure.
- Distinguish: application failure vs test failure vs environment unavailability.
- Stop execution when there is a structural blocker (app won't start, database unreachable).
- Record tests not executed and their reasons.

## Mandatory Report

The QA report must include ALL of the following fields:

```
## QA Report

### Mode
- **Mode used**: light / default / high
- **Selection reason**: <why this mode — explicit request / automatic / recommended upgrade>

### Scope
- **Change validated**: <what was reviewed>
- **Acceptance criteria**: <criteria being verified>

### Automated tests
- **Executed**: <commands and results>
- **Not executed**: <command and reason>

### Playwright (if mode > light)
- **Flows tested**: <list>
- **Results**: <pass/fail per flow>
- **Screenshots**: <when and why>
- **Not tested**: <flow and reason>

### Findings
- <severity> <description> — <location> — <impact>

### Risks
- <residual risk> — <why it was not addressed>

### Conclusion
- **Approved** / **Approved with reservations** / **Rejected**
- **Reservations**: <when applicable>
```

**Never** claim the UI was validated if Playwright was not executed. **Never** invent test results.
