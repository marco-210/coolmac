# Project: Revert CoolMac to Single-Edition
# Scope: All Milestones

## Architecture
- Reverting to single-edition by removing boost-related conditional logic, build targets, and web assets.

## Feature Inventory
| # | Feature | Description | Milestone | Source |
|---|---------|-------------|-----------|--------|
| 1 | Remove Boost logic in Source | Clean up FanViewModel.swift, MenuBarPopupView.swift, AutoUpdateService.swift | M1 | Survey |
| 2 | Remove Boost logic in Build | Update pack.sh | M1 | Survey |
| 3 | Remove Boost web assets | Delete web/boost, etc. | M2 | Survey |
| 4 | Remove remaining refs | AGENT_MEMORY.md, web/index.html, etc. | M2 | Survey |

## Milestones
| # | Name | Scope | Dependencies | Status |
|---|------|-------|-------------|--------|
| 1 | Logic Revert | Sources and build script | none | PLANNED |
| 2 | Cleanup Assets | Files and web routes | M1 | PLANNED |

## Interface Contracts
### N/A - Internal cleanup only
