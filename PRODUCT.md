# Product

<!-- impeccable:product-schema 1 -->

## Platform

web

## Stack

Plain static HTML, CSS, and vanilla JavaScript in `web/` (zero-dependency static bundle deployed directly to Cloudflare Pages at `coolmac.pages.dev`, hosting `CoolMac.dmg` alongside `index.html`).

## Users

Mac power users, developers, creative pros, and Apple Silicon / Intel Mac owners running sustained compiles, local AI workloads, 3D rendering, or clamshell external-display setups who want immediate visibility into silicon thermals, AppleSMC power rails, battery health telemetry, and deterministic fan acoustic/cooling control without Dock clutter, subscriptions, or Electron bloat.

## Product Purpose

CoolMac (`v1.3.2`) is a native macOS 14.0+ Sonoma & Sequoia menu bar thermal, fan, and power telemetry controller built in Swift 6, SwiftUI, and AppKit. This landing page makes CoolMac immediately understandable, explains real-time AppleSMC power rail & battery health telemetry, lets visitors test a live interactive simulation of its Dashboard, 4-point curve editor, `status-trio` menu bar icon, and AppleSMC Sankey power flow in the browser, and delivers a 100% free direct DMG download in English and Traditional Chinese (`繁體中文`).

## Positioning

Unlike heavy cross-platform monitors or paywalled utilities, CoolMac reads raw 80-byte `AppleSMC` structs and `IOHIDEventSystemClient` channels directly (64+ silicon die, GPU, ANE, battery, and per-port USB-C power rails), pairs unprivileged telemetry with an on-demand zero-daemon privileged helper (`com.coolmac.smchelper` / `MacFanHelper`) guarded by a 95°C CPU watchdog, leaves battery charging 100% under native macOS power management, and renders a 2x-supersampled composite `status-trio` menu bar icon (`LSUIElement`, zero Dock icon).

## Operating Context

Evaluated on macOS browsers by users comparing Mac thermal and power telemetry utilities, inspecting fan curves and live wattage flows before granting helper privileges, and downloading a signed `.dmg` installer (`CoolMac.dmg`). Because the app is ad-hoc signed rather than notarized under a paid Apple Developer ID, first-launch Gatekeeper guidance (Right-click -> Open) and clear Touch ID / on-demand helper authorization explanation are essential parts of onboarding.

## Capabilities and Constraints

- **100% Free Release**: No paid tiers, Pro paywalls, subscriptions, or license keys. Direct download of `CoolMac.dmg` (`v1.3.2`, `1.8 MB`, macOS 14.0+).
- **Bilingual Support**: Full English (`en`) and Traditional Chinese (`zh-Hant`) live toggle across navigation, Power & Macs showcase, interactive simulator readouts, download card, and FAQ.
- **Confirmed App Features**:
  - **Composite `status-trio` Menu Bar Icon & 2-Route Popover**: Outer battery progress ring with smart top gap (`⚡` bolt or `%`), customizable center slot (Fan glyph, System Watts, Battery `%`, Fan `%`), bottom 4-dot or arc fan speed indicator, plus `.summary` and `.batteryDetails` popover routes (`LSUIElement = true`, zero Dock icon).
  - **5 Built-in Presets, Plug-In Auto Mode & 4-Point Curve Engine**: `Auto (System)`, `Silent`, `Balanced`, `Turbo`, and `Max (Full Blast)`, `2,000 RPM → 0 RPM (Off)` magnetic damping slider, automatic AC/Battery preset switching, Low Power Mode toggle, and draggable 4-point piecewise linear temperature-to-RPM curves bound to `CPU Average`, `GPU Peak`, or `Neural Engine (ANE)`.
  - **64+ Thermal Matrix, Quad Battery Graphs & Live Sankey Power Flow**: Read-only AppleSMC power & battery telemetry (`PSTR` system load, `PDTR` adapter input, `PHPC` SoC package, `PDBR` display, `D1J*`–`D4J*` USB-C rails, little-endian `B0AV`/`B0AC` battery pack telemetry reconciled with `IOPowerSources`) + `IOHIDEventSystemClient` silicon sensors + 2x2 Quad Telemetry Graphs (`15m`–`24h`).
  - **95°C Hardware Watchdog, Zero-Daemon Helper & Clean Quit Restore**: Automatically trips at 95°C CPU temperature or app termination to restore native Apple Auto SMC cooling; Touch ID / admin on-demand helper (`com.coolmac.smchelper`, zero `LaunchDaemon` or Background Items permission); Virtual Hardware Simulation mode on fanless MacBook Airs (`FNum == 0`).
- **Uninventable Claims**: Do not fabricate user counts, third-party press quotes, App Store ratings, or commercial pricing.

## Brand Commitments

- **Brand Identity**: **CoolMac** (`CoolMac.app`), sister Mac utility to Marco TSK's `FocusIn` (`focusin.pages.dev`).
- **Pinned Reference & Palette**: Editorial Apple-native light/dark section contrast (`focusin.pages.dev` structural rhythm), rendered in CoolMac's Silver & Ink app icon (`Resources/AppIcon.icns`), machined dark slate (`#0A101C`), cobalt-blue (`#0956D6`), override-only electric cyan (`#22D3EE`), emerald charge (`#15803D`), and precision thermal amber/crimson safety accents.
- **Author Attribution**: Marco TSK (`github.com/marco-crypto-debug`, `@marco.tsk_smile`), independent macOS software project.

## Evidence on Hand

- `CoolMac.dmg` (`1.8 MB` release installer at `/Users/marco/Documents/coolmac/CoolMac.dmg`, mirrored at `web/CoolMac.dmg`)
- `Resources/AppIcon.icns` (Silver & Ink 4-blade geometric rotor inside crisp squircle)
- `Sources/MacFanController/` & `Sources/MacFanHelper/` (`v1.3.2` Swift 6 implementation: `PowerBatteryModel.swift`, `SMCService.swift`, `PrivilegedSMCWriter.swift`, `PowerBatteryService.swift`, `TrioMenuBarIconRenderer.swift`, `PowerFlowComponents.swift`, `DashboardView.swift`, `MenuBarPopupView.swift`, `CurveEditorView.swift`, `FanPreset.swift`)
- Reference sites: `https://focusin.pages.dev`

## Product Principles

1. **Prove Through Live Telemetry**: Let visitors drag curve points, switch cooling presets, toggle workloads, and watch RPM, silicon temperatures, wattage rails, and the `status-trio` menu bar icon respond with realistic thermal physics before they download.
2. **Hardware Honesty Over Marketing Fluff**: Name real AppleSMC keys (`F0Ac`, `F0Tg`, `PSTR`, `PHPC`), real macOS frameworks (`IOKit`, `NSXPCConnection`, `LSUIElement`), and real safety boundaries (95°C watchdog, fanless simulation, Gatekeeper first-open).
3. **Zero-Friction Acquisition**: Keep the page dependency-free, instantaneous on desktop and mobile, bilingual (`EN` / `繁`), and one click away from downloading `CoolMac.dmg`.
