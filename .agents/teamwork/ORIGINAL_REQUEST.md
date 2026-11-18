# Original User Request
## Initial Request — 2026-11-18T06:01:49Z
Revert CoolMac to a single-edition, high-performance, stable architecture for production use.

Working directory: /Users/marco/Documents/coolmac
Integrity mode: development

## Requirements

### R1. Revert dual-edition logic
Remove all logic and configuration, including the `COOLMAC_BOOST` compiler flag, introduced to support the dual-edition architecture in Swift files (e.g., AutoUpdateService.swift, MenuBarPopupView.swift).

### R2. Restore single-edition build process
Revert all changes to `pack.sh` and the build system to support only the original, single-edition build process.

### R3. Remove boost assets and routes
Delete the `/boost` web route and all related files (e.g., web/boost/index.html, associated assets).

### R4. Verify stability
Ensure the stability of the restored single-edition version by passing the existing unit test suite.

## Verification

- [ ] Search the repository (e.g., `grep -r "COOLMAC_BOOST" .`) to ensure no occurrences of the boost compiler flag remain.
- [ ] Confirm that `web/boost` and all its contents have been removed.
- [ ] Verify that running the build process (e.g., `./pack.sh`) generates the expected single-edition artifact (`CoolMac.dmg`) without boost-specific build steps.
- [ ] Run the complete unit test suite and confirm all tests pass.

## Acceptance Criteria

- [ ] Repository contains no references to `COOLMAC_BOOST`.
- [ ] File system confirms no boost-specific files or directories exist.
- [ ] Build process produces a single-edition `CoolMac.dmg`.
- [ ] All unit tests pass.
