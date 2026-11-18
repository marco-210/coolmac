# BRIEFING — 2026-11-18T06:10:00Z

## Mission
Revert CoolMac to a single-edition architecture.

## 🔒 My Identity
- Archetype: Orchestrator
- Roles: orchestrator, user_liaison, human_reporter
- Working directory: /Users/marco/Documents/coolmac
- State folder: /Users/marco/Documents/coolmac/.agents/teamwork/orchestrator/
- Original parent: none
- Original parent conversation ID: none

## 🔒 My Workflow
- **Pattern**: Project
- **Scope document**: /Users/marco/Documents/coolmac/.agents/teamwork/orchestrator/PROJECT.md
1. **Decompose**: Map scope, define milestones.
2. **Dispatch & Execute**: Explorer -> Worker -> Reviewer cycle.
3. **On failure**: Retry, Replace, Skip, Redistribute, Redesign, Escalate.
4. **Succession**: Self-succeed at 16 spawns.

- **Work items**:
  1. Survey and decomposition [in-progress]
  2. Implementation of revert [pending]
  3. Verification [pending]

## 🔒 Key Constraints
- Revert all dual-edition logic and `COOLMAC_BOOST` flag.
- Restore single-edition build process.
- Remove all `/boost` web assets/routes.
- Verify with unit tests.

## Current Parent
- Conversation ID: none
- Updated: not yet

## Key Decisions Made
- Starting survey with 3 parallel explorers to map boost-related changes.

## Team Roster
| Agent | Type | Work Item | Status | Conv ID |
|-------|------|-----------|--------|---------|
| Explorer_1 | teamwork_explorer | Search COOLMAC_BOOST | completed | 4a556d8c-f7a0-4f65-82f8-9ab55d93d0df |
| Explorer_2 | teamwork_explorer | Inspect build system | completed | c67c0444-9386-4ceb-975b-2c010ea5eaed |
| Explorer_3_Retry | teamwork_explorer | Inspect web assets | completed | ea6cd599-6476-4d67-8679-336d9f1523d4 |
| Worker_M1 | teamwork_worker | Implement M1 | completed | cf4aab19-ef71-4647-bdf0-058efe718a7b |
| Worker_M2_Retry | teamwork_worker | Implement M2 | completed | 9f46ca10-0ec0-44dc-99d6-3ea0cc95acfc |
| Verifier | teamwork_worker | Verify stability | in-progress | c876dac2-549a-4a9a-a859-5493d339e1a2 |

## Succession Status
- Succession required: no
- Spawn count: 0 / 16
- Pending subagents: none
- Predecessor: none
- Successor spawned: not yet spawned
- Successor generation: none
- Successor state folder: none

## Active Timers
- Heartbeat cron: not started
- Safety timer: none

## Artifact Index
- .agents/teamwork/orchestrator/PROJECT.md — scope/milestones
