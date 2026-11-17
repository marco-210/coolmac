---
name: CoolMac
description: Precision macOS thermal, fan curve, and AppleSMC power controller bench
colors:
  cobalt: "#0956d6"
  cobalt-hover: "#0747b3"
  cobalt-bright: "#3b82f6"
  cobalt-tint: "#e0ecff"
  cyan-hub: "#0ca6c2"
  cyan-bright: "#22d3ee"
  emerald-charge: "#15803d"
  emerald-bright: "#22c55e"
  amber-bright: "#f59e0b"
  crimson-watchdog: "#dc2626"
  crimson-bright: "#f87171"
  bg-daylight: "#f4f8fc"
  bg-surface: "#ffffff"
  bg-subtle: "#eaf1f8"
  ink-primary: "#0b1526"
  ink-secondary: "#2e435e"
  ink-muted: "#475e7b"
  seam-light: "#d5e1ee"
  seam-light-strong: "#b9cce0"
  bg-obsidian: "#0a101c"
  bg-anodized: "#10192b"
  bg-panel-dark: "#162238"
  bg-panel-elevated: "#1c2b45"
  ink-on-dark: "#f0f6ff"
  ink-on-dark-secondary: "#b7cae4"
  ink-on-dark-muted: "#8ca5c6"
  seam-dark: "#243552"
  seam-dark-strong: "#32486d"
typography:
  display:
    fontFamily: "Sora, PingFang TC, Hiragino Sans CNS, Microsoft JhengHei, -apple-system, BlinkMacSystemFont, sans-serif"
    fontSize: "clamp(2.35rem, 4.3vw, 3.75rem)"
    fontWeight: 700
    lineHeight: 1.06
    letterSpacing: "-0.032em"
  headline:
    fontFamily: "Sora, PingFang TC, Hiragino Sans CNS, Microsoft JhengHei, -apple-system, BlinkMacSystemFont, sans-serif"
    fontSize: "clamp(1.9rem, 3.4vw, 2.85rem)"
    fontWeight: 700
    lineHeight: 1.1
    letterSpacing: "-0.026em"
  title:
    fontFamily: "Sora, PingFang TC, Hiragino Sans CNS, Microsoft JhengHei, -apple-system, BlinkMacSystemFont, sans-serif"
    fontSize: "clamp(1.3rem, 2vw, 1.6rem)"
    fontWeight: 700
    lineHeight: 1.18
    letterSpacing: "-0.02em"
  body:
    fontFamily: "Manrope, PingFang TC, Hiragino Sans CNS, Microsoft JhengHei, -apple-system, BlinkMacSystemFont, sans-serif"
    fontSize: "16px"
    fontWeight: 400
    lineHeight: 1.55
  label:
    fontFamily: "JetBrains Mono, ui-monospace, SF Mono, Menlo, Consolas, monospace"
    fontSize: "12px"
    fontWeight: 600
    lineHeight: 1.45
    fontFeature: "\"tnum\" 1, \"liga\" 0"
rounded:
  sm: "8px"
  md: "12px"
  card: "14px"
  window: "16px"
  pill: "999px"
spacing:
  xs: "6px"
  sm: "12px"
  md: "20px"
  lg: "32px"
  2xl: "96px"
components:
  button-primary:
    backgroundColor: "{colors.cobalt}"
    textColor: "{colors.bg-surface}"
    rounded: "{rounded.pill}"
    padding: "13px 21px"
  button-primary-hover:
    backgroundColor: "{colors.cobalt-hover}"
  button-secondary:
    backgroundColor: "{colors.bg-surface}"
    textColor: "{colors.ink-primary}"
    rounded: "{rounded.pill}"
    padding: "13px 21px"
  button-secondary-hover:
    backgroundColor: "{colors.bg-subtle}"
  button-dark-surface:
    backgroundColor: "{colors.bg-panel-elevated}"
    textColor: "{colors.ink-on-dark}"
    rounded: "{rounded.pill}"
    padding: "8px 15px"
  chip-preset:
    backgroundColor: "{colors.bg-anodized}"
    textColor: "{colors.ink-on-dark-secondary}"
    rounded: "{rounded.pill}"
    padding: "6px 12px"
  chip-preset-active:
    backgroundColor: "{colors.cobalt}"
    textColor: "{colors.bg-surface}"
  card-workbench-light:
    backgroundColor: "{colors.bg-surface}"
    textColor: "{colors.ink-primary}"
    rounded: "{rounded.card}"
    padding: "28px"
  card-workbench-dark:
    backgroundColor: "{colors.bg-anodized}"
    textColor: "{colors.ink-on-dark}"
    rounded: "{rounded.card}"
    padding: "28px"
  input-sensor-search:
    backgroundColor: "{colors.bg-obsidian}"
    textColor: "{colors.ink-on-dark}"
    rounded: "{rounded.sm}"
    padding: "6px 12px"
    width: "210px"
  window-popover:
    backgroundColor: "{colors.bg-surface}"
    textColor: "{colors.ink-primary}"
    rounded: "{rounded.window}"
    padding: "15px"
---

# Design System: CoolMac

## Overview

**Creative North Star: "The Calibrated Silicon Bench"**

CoolMac's visual language treats a macOS utility landing page as a live hardware instrument bench rather than a marketing brochure. Every screen balances editorial Apple-native clarity on crisp daylight silver-ice surfaces with deep, machined anodized dark-slate stages where visitors operate real-time simulations of the `status-trio` menu bar renderer, `MenuBarPopupView`, 4-point piecewise temperature-to-duty curves, and AppleSMC power Sankey rails. Density is disciplined and high-signal: marketing prose stays tight and scannable while telemetry panes pack authentic four-character SMC register keys, tachometers, and wattage rails into 1px hairline-seamed compartments.

Typography, color, and motion reinforce hardware honesty across both English (`en`) and Traditional Chinese (`zh-Hant`). Self-hosted `Sora` headlines open directly without decorative eyebrow kickers or gradient text; `Manrope` carries bilingual interface copy smoothly into `PingFang TC` fallbacks; and `JetBrains Mono` locks every live RPM, watt, Celsius reading, and SHA-256 digest onto tabular columns so updating telemetry never jitters.

Motion behaves like physical instrumentation rather than page theater. First-viewport hero stages settle once via extracted `Animate.css` v4.1.1 `fadeInDown` (`0.6s`–`0.75s`, `cubic-bezier(0.16, 1, 0.3, 1)`), interactive controls snap along `--ease-out-expo` (`0.18s`–`0.28s`), 7-blade turbine SVGs spin at duty-proportional linear periods (`0.28s` to `2.40s`), and `headShake` fires strictly when the `95°C` safety watchdog trips. Under `prefers-reduced-motion: reduce`, keyframe durations clamp to `1ms` and fan rotors pause cleanly in place.

**Key Characteristics:**
- Alternating daylight silver-ice (`#f4f8fc`) editorial sections and machined obsidian/anodized dark-slate (`#0a101c` / `#10192b`) telemetry stages.
- 1px solid hairline panel seams (`#d5e1ee` light / `#243552` dark) over tonal surface steps, reserving drop shadows strictly for floating macOS window chrome and primary CTAs.
- Calibrated signal palette drawn from CoolMac's turbine icon and `TrioMenuBarIconRenderer`: Cobalt Turbine Blue (`#0956d6`), Electric Hub Cyan (`#22d3ee` / `#0ca6c2`), Emerald Charge (`#15803d`), and Watchdog Amber/Crimson (`#f59e0b` / `#dc2626`).
- Self-hosted variable Latin WOFF2 trio (`Sora`, `Manrope`, `JetBrains Mono`) paired with native macOS Traditional Chinese (`PingFang TC`) metrics for zero-reflow `EN` / `繁` live switching.
- Zero-eyebrow section openings, zero gradient text, and tabular zero-ligature monospace restricted strictly to hardware keys, live readouts, and CLI commands.

## Colors

The palette pairs high-contrast daylight paper-ice and four-stepped dark anodized aluminum neutrals with functional hardware-telemetry signal colors that map one-to-one to cooling action, manual override, charging state, and thermal safety limits.

### Primary
- **Cobalt Turbine Blue** (`#0956d6`): Primary conversion CTAs (`Download for Mac`), active preset pills, numbered blueprint/setup badges, inline daylight code accents, and manual range slider fills.
- **Deep Cobalt Press** (`#0747b3`): Hover and active state for primary Cobalt CTA buttons.
- **Signal Cobalt Bright** (`#3b82f6`): Universal `:focus-visible` keyboard ring (`2px` solid with `3px` offset), active dark-surface pill borders, sensor progress bars, and Sankey adapter-input bars.
- **Cobalt Ice Tint** (`#e0ecff`): Soft badge container fill behind cobalt icons and unprivileged `euid != 0` architecture pills on daylight surfaces.

### Secondary
- **Electric Hub Cyan** (`#0ca6c2`): Daylight manual-override speed dot in exploded `status-trio` technical diagrams and subtle radial stage wash (`11%` alpha) behind the hero menu bar.
- **Oscilloscope Cyan Bright** (`#22d3ee`): Active 4-point fan curve stroke, draggable curve handles, turbine hub rings, dark-surface `status-trio` override state, privileged `NSXPCConnection` pills, and AppleSMC key identifiers on dark panels.

### Tertiary
- **Emerald SmartCharge** (`#15803d`): Daylight battery-charging ring arc, charging bolt badge inside `MenuBarPopupView`, and CoolMac's `~0.04 W` closed-menubar energy bar.
- **Luminous Charge Green** (`#22c55e`): Live release/status indicator dots, dark-mode Sankey battery-charge flow, download feature checkmarks, and `.is-ok` XPC log entries.
- **Operating Cursor Amber** (`#f59e0b`): Live operating-point dot and floating cursor border on the 4-point curve oscilloscope, hot temperature chip borders (`>= 76°C`), and thermal ramp transition toward the watchdog limit.
- **Watchdog Trip Crimson** (`#dc2626`): Active `Trigger 95°C Watchdog` workload pill and upper terminal stop of the `95°C` hardware safety gauge.
- **Watchdog Alert Coral** (`#f87171`): Dashed `95°C` vertical limit line and axis alert label inside the curve graticule, popover watchdog trip banner border, and `.is-alert` SMC log stream entries.

### Neutral
- **Daylight Silver-Ice** (`#f4f8fc`): Root page canvas, `.section-light` background, and recessed sub-containers (`.pop-slider-box`, `.trio-blueprint`, `.smc-key-tile`) sitting inside pure white cards.
- **Instrument Pure Surface** (`#ffffff`): Elevated daylight cards (`.wb-panel`, `.install-step`, `.popover-window`), `.section-surface` band, active language pill, and high-contrast text over Cobalt fills.
- **Subtle Ice Wash** (`#eaf1f8`): Interactive daylight hover wells, `.pop-battery-card` fill, `.lang-switch` track, inline `<code>` chips, and custom scrollbar track.
- **Deep Slate Ink** (`#0b1526`): Primary headline and body ink on daylight surfaces, skip-link and toast fill, and light-wallpaper `status-trio` vector ink.
- **Tempered Slate Secondary** (`#2e435e`): Hero ledes, section introductions, FAQ answers, and workbench body copy on light surfaces.
- **Calibrated Slate Muted** (`#475e7b`): Metadata captions, specification checklists, inactive language buttons, and subtle SVG icons on light surfaces.
- **Daylight Hairline Seam** (`#d5e1ee`): Standard `1px` structural border for light cards, popover dividers, FAQ accordions, and scrolled header bottom rule.
- **Reinforced Daylight Seam** (`#b9cce0`): Stronger `1px` border on secondary daylight buttons, brand subtitle dividers, and interactive card hover states.
- **Obsidian Chassis** (`#0a101c`): Primary `.section-dark` background, simulated macOS menu bar fill, recessed oscilloscope canvas, sensor matrix table well, and privileged daemon card.
- **Anodized Dark Slate** (`#10192b`): Simulator window body, workload bar, dark workbench Bento panel, and flagship DMG download card.
- **Machined Panel Dark** (`#162238`): Simulator inner cards (`.fan-unit-card`, `.curve-card`, `.power-kpi`, `.sankey-box`, `.trio-controls-card`) stepped cleanly above `#10192b`.
- **Elevated Control Slate** (`#1c2b45`): Active simulator sidebar tab and `.btn-dark-surface` resting fill.
- **Vapor White Ink** (`#f0f6ff`): Primary headings, active tabs, and high-priority numerical readouts on dark slate surfaces.
- **Cool Alloy Secondary** (`#b7cae4`): Descriptive copy, inactive sidebar navigation, and log stream lines on dark surfaces.
- **Muted Alloy Label** (`#8ca5c6`): Axis labels, hardware key captions, log timestamps, and terminal comments on dark surfaces.
- **Dark Hairline Seam** (`#243552`): Standard `1px` structural seam separating dark simulator panels, sidebar rails, sensor rows, and terminal headers.
- **Reinforced Dark Seam** (`#32486d`): Interactive `1px` border on dark-mode pills, selects, search fields, and active sidebar tabs.

### Named Rules

**The Alternating Polarity Rule.** Full-bleed sections alternate deliberately between daylight silver-ice (`#f4f8fc` / `#ffffff`) for architectural explanation, setup, and FAQ, and obsidian dark slate (`#0a101c` / `#10192b`) for live telemetry operation (`#simulator`) and binary verification (`#download`).

**The Override-Only Cyan Rule.** Electric Cyan (`#22d3ee` / `#0ca6c2`) denotes active manual fan control, custom curve geometry, and AppleSMC telemetry keys; it never replaces Cobalt Turbine Blue (`#0956d6`) on primary download or navigation CTAs.

**The Hardware Threshold Rule.** Amber (`#f59e0b`) and Watchdog Crimson (`#dc2626` / `#f87171`) are reserved strictly for live operating-point cursors, elevated silicon temperatures (`>= 76°C` and `>= 90°C`), and the `95°C` hardware safety trip — never for marketing badges or decorative accents.

## Typography

**Display Font:** Sora (self-hosted variable WOFF2 `400–800`, with `PingFang TC`, `Hiragino Sans CNS`, `Microsoft JhengHei`, `-apple-system`, `BlinkMacSystemFont`, `sans-serif`)
**Body Font:** Manrope (self-hosted variable WOFF2 `400–800`, with `PingFang TC`, `Hiragino Sans CNS`, `Microsoft JhengHei`, `-apple-system`, `BlinkMacSystemFont`, `sans-serif`)
**Label/Mono Font:** JetBrains Mono (self-hosted variable WOFF2 `400–700`, with `ui-monospace`, `SF Mono`, `Menlo`, `Consolas`, `monospace`)

**Character:** Crisp geometric `Sora` display headings project machined industrial authority at tight negative tracking, while `Manrope` keeps dense technical explanations and compact UI controls effortlessly legible. `JetBrains Mono` locks live hardware registers, tachometers, and terminal digests onto a disciplined tabular grid without ligature ambiguity.

### Hierarchy
- **Display** (`700`, `clamp(2.35rem, 4.3vw, 3.75rem)`, line-height `1.06`, tracking `-0.032em`): First-viewport `h1` thesis statement (`text-wrap: balance`), with a single `.accent-word` span in Cobalt (`#0956d6`).
- **Headline** (`700`, `clamp(1.9rem, 3.4vw, 2.85rem)`, line-height `1.1`, tracking `-0.026em`): Section `h2` anchors across Simulator, Capabilities, Architecture, Setup, and Download (`clamp(1.9rem, 3.2vw, 2.6rem)` in FAQ aside; `clamp(1.55rem, 2.5vw, 2.15rem)` in footer CTA banner).
- **Title** (`700`, `clamp(1.3rem, 2vw, 1.6rem)`, line-height `1.18`, tracking `-0.02em`): Workbench Bento panel `h3` headings, stepping to `23px` on the flagship download card, `18px`–`19px` on architecture/install cards, `16.5px` (`600`) on FAQ accordion triggers, and `14px` (`700`) inside simulator sub-panels.
- **Body** (`400`–`600`, `16px` base, line-height `1.55`–`1.62`): Hero ledes (`clamp(1.02rem, 1.35vw, 1.16rem)`, max `58ch`), section intros (`clamp(1rem, 1.35vw, 1.12rem)`, max `64ch`), card prose (`14.5px`–`15px`, max `58ch`–`66ch`), and compact popover/simulator control labels (`12px`–`13.5px`, `600`).
- **Label / Telemetry Mono** (`600`–`700`, `12px`–`13px` standard, `16px`–`19px` KPI/RPM readouts, line-height `1.45`–`1.65`, `tabular-nums`, `font-variant-ligatures: none`): Four-character AppleSMC keys, live RPM/watt/Celsius readouts, oscilloscope axes (`13px`) and cursor tags (`11.5px`), button version tags, numbered callout badges, and CLI verification blocks.

### Named Rules

**The Strict Register Mono Rule.** `JetBrains Mono` (`tabular-nums`, `ligatures: none`) appears exclusively on SMC keys, live numeric telemetry, version/privilege pills, numbered step badges, and terminal commands — never on prose paragraphs, navigation links, or section headings.

**The Zero-Eyebrow Opening Rule.** Every hero and section header opens directly with its `Sora` `h1` or `h2`; uppercase kicker pills or decorative eyebrows above headings are forbidden.

**The Bilingual Metric Parity Rule.** Every `Sora` and `Manrope` declaration includes `PingFang TC`, `Hiragino Sans CNS`, and `Microsoft JhengHei` ahead of generic system fallbacks so switching live between `EN` and `繁` (`zh-Hant`) keeps button heights, sidebar tabs, and `58ch`–`66ch` measure caps intact without horizontal overflow.

## Layout

The page is governed by a centered `1220px` container (`28px` horizontal padding on desktop, `18px` at `<= 640px`) beneath a fixed `58px` frosted header (`scroll-margin-top: 78px` on all anchored sections). Full-width bands pace comprehension at `96px` vertical padding (`--space-2xl`, tightening to `68px` at `<= 640px`), while the first viewport opens tighter (`104px` top clearance, `72px` bottom) so both the thesis CTA cluster and the live `416px`-wide macOS menu bar + `MenuBarPopupView` stage fit comfortably above the fold inside an asymmetric `1.12fr / minmax(340px, 0.88fr)` two-column grid (`44px` gap).

Inside `#simulator`, a dedicated `1100px` hardware bench centers a workload generator bar above a two-pane application window (`236px` left navigation/hardware-summary rail + fluid `1fr` workspace, `580px` minimum height) housing two-column cooling/studio grids (`14px` gap), 4-up power KPI strips (`10px` gap), and a 5-column scrollable sensor table (`70px 1.3fr 105px 120px 76px`). Editorial capabilities below use a 12-column Bento workbench (`18px` gap) alternating asymmetric `7`-column and `5`-column spans so visual diagrams (`212px` exploded `status-trio` blueprint, interactive watchdog bar, energy comparison, and 3-column SMC struct grid) breathe alongside concise copy. Architecture and Download use balanced `1fr / 1fr` splits, Setup uses a 3-column card row, and FAQ pairs a `0.38fr` sticky-feel intro column with a `0.62fr` hairline accordion (`44px` gap).

Two explicit responsive breakpoints adapt density without hiding core simulations:
- **Tablet (`<= 1024px`):** Primary nav links and brand subtitle collapse into the hamburger `.mobile-drawer`; hero, workbench (`span 7` / `span 5` -> `span 12`), simulator cooling/studio, architecture, install steps, download, and FAQ stack into single columns; `.sim-sidebar` converts from a vertical rail into a 4-column horizontal tab bar while hiding the static SoC summary box.
- **Mobile (`<= 640px`):** Section rhythm tightens to `68px` and horizontal gutters to `18px`; hero CTAs expand to `100%` width; popover presets wrap to a 3-column grid and simulator tabs to `2×2`; power KPIs wrap to `2×2`; the Sankey renderer dynamically switches from a `720×215` desktop layout to a compact `360×222` mobile SVG; and sensor matrix rows trim category and meter bars to a crisp 3-column `58px 1fr 68px` readout.

## Elevation & Depth

CoolMac uses a disciplined **hybrid depth model**: internal workspaces, Bento panels, KPI tiles, and terminal blocks are completely flat and rely on **1px hairline seams plus tonal surface steps**, while **ambient-directional macOS window shadows** appear strictly on simulated operating-system chrome and primary Cobalt CTAs.

### Shadow Vocabulary
- **Light Window Stage** (`box-shadow: 0 26px 60px -18px rgba(9, 24, 52, 0.22), 0 8px 20px -10px rgba(9, 24, 52, 0.12)`): Applied only to `.macos-menubar`, `.popover-window`, and floating `.toast` notifications over daylight surfaces.
- **Dark Simulator Window** (`box-shadow: 0 32px 72px -20px rgba(2, 6, 14, 0.72), 0 12px 28px -12px rgba(2, 6, 14, 0.5)`): Grounds the outer `#131f35` frame of `.sim-window` against the `#0a101c` obsidian section canvas.
- **Primary CTA Lift** (`box-shadow: 0 10px 22px -10px rgba(8, 16, 30, 0.34)`): Gives primary `.btn-primary` pills a restrained tactile lift without colored neon bloom.

### Named Rules

**The Hairline Seam Over Ghost-Shadow Rule.** Content cards, Bento panels, fan cards, curve editors, and CLI blocks never carry `box-shadow`; hierarchy inside sections is built exclusively by stepping background lightness (`#ffffff` -> `#f4f8fc` -> `#eaf1f8` in light; `#0a101c` -> `#10192b` -> `#162238` -> `#1c2b45` in dark) across `1px solid` seams (`#d5e1ee` / `#243552`).

**The Frosted Chrome Rule.** Translucent `backdrop-filter` (`saturate(180%) blur(18px)` on `.site-header` and `blur(20px)` on `.mobile-drawer`) is reserved strictly for fixed top navigation chrome, never applied as decorative glassmorphism on feature cards.

## Shapes

Corner geometry follows a concentric macOS instrument scale where outer containers curve more generously than nested controls. Full-pill geometry (`999px`) distinguishes actionable buttons, language toggles, preset/workload filters, and progress/duty bars from rectangular data containers. Structural windows (`.popover-window`, `.sim-window`) use `16px` outer corners — with `.sim-window` adding an `8px` `#131f35` bezel around `11px` inner titlebar/body corners so radii nest concentrically (`16px - 8px ≈ 8px–11px`). Feature panels, fan cards, curve editors, and terminal blocks standardize on `14px`, inset sub-boxes and KPI tiles step down to `12px`, and compact inputs, segmented buttons, and numbered step badges use `8px` (`5px`–`7px` on micro inline `<code>` tags and temperature chips).

Vector iconography maintains uniform geometric discipline: UI icons render on a `24×24` viewBox at `14px`–`18px` with `1.8px`–`2px` rounded-cap, rounded-join strokes (`fill: none`), complemented by CoolMac's signature 7-blade radial turbine rotor and coaxial `242.62°` split-arc `status-trio` geometry.

## Components

### Buttons
Tactile, high-contrast pill triggers that pair crisp `Manrope` labels with `17px` stroke icons and optional monospace metadata capsules.
- **Shape:** Full capsule (`999px` radius), `inline-flex` with `9px` internal gap; standard padding `12px 22px` (`13px 21px` `.btn-lg`, `8px 15px` `.btn-sm` at `13px` type).
- **Primary:** Cobalt Turbine Blue (`#0956d6`) background, pure white (`#ffffff`) text (`15px`, weight `600`, tracking `-0.01em`), `--shadow-cta`, and optional nested `.btn-tag` pill (`rgba(5, 24, 62, 0.38)` background, `12px` `JetBrains Mono`, `2px 8px` padding).
- **Hover / Focus / Active:** Hover shifts primary fill to `#0747b3` and translates `-1px` on Y over `0.22s cubic-bezier(0.16, 1, 0.3, 1)`; `:active` settles to `translateY(0) scale(0.985)`; `:focus-visible` renders a `2px solid #3b82f6` outline offset by `3px`.
- **Secondary & Dark-Surface:** `.btn-secondary` pairs `#ffffff` fill with `#0b1526` ink and `1px solid #b9cce0` border (hovering to `#eaf1f8` fill and `#93acc8` border); `.btn-dark-surface` pairs `#1c2b45` fill with `#f0f6ff` ink and `1px solid #32486d` border (hovering to `#243757` fill and `#466596` border).

### Chips
Compact pill and micro-rounded selectors that switch live thermal presets, synthetic workloads, and sensor categories without page reload.
- **Style:** Pill radius (`999px`), `5px`–`6px` vertical by `11px`–`12px` horizontal padding, `12px` `Manrope` (`600`), `1px solid #32486d` over `#0a101c` or `#10192b` on dark benches; popover temperature chips (`.pop-temp-chip`) use `7px` radius, `4px 8px` padding, `12px` `JetBrains Mono`, and `1px solid #d5e1ee` over `#eaf1f8`.
- **State:** Selected preset and category pills switch to Cobalt (`#0956d6`) fill, `#3b82f6` border, and `#ffffff` text; `.workload-btn--danger.is-active` switches to Watchdog Crimson (`#dc2626`) fill with `#f87171` border; `.pop-temp-chip` shifts to warm amber (`>= 76°C`) or critical crimson (`>= 90°C`) alert states; `.arch-pill` badges render static privilege context in `12px` `JetBrains Mono` (`#e0ecff`/`#0956d6` unprivileged vs `rgba(34, 211, 238, 0.14)`/`#22d3ee` root XPC).

### Cards / Containers
Flat, hairline-seamed instrument housings calibrated separately for daylight editorial proof and dark-slate live telemetry.
- **Corner Style:** `14px` (`--radius-card`) on outer cards; `12px` (`--radius-md`) on nested wells and KPI tiles.
- **Background:** `#ffffff` on `.wb-panel` and `.install-step` (nesting `#f4f8fc` wells); `#10192b` on `.wb-panel--dark` and `.dl-flagship-card`; `#162238` on simulator `.fan-unit-card`, `.curve-card`, and `.sankey-box`; `#070c16` on `.terminal-card` with a `#10192b` header bar.
- **Shadow Strategy:** Strictly flat (`box-shadow: none`), obeying the Hairline Seam Over Ghost-Shadow Rule.
- **Border:** `1px solid #d5e1ee` on daylight surfaces; `1px solid #243552` on dark surfaces.
- **Internal Padding:** `28px` on workbench and architecture panes (`26px` on install steps, `32px` on flagship download card, compacting to `20px` at `<= 640px`), and `14px`–`18px` inside dense simulator cards.

### Inputs / Fields
Direct-manipulation hardware controls styled for immediate tactile feedback on both light popovers and dark benches.
- **Style:** `.capsule-range` renders a `10px`-tall `999px` track filled dynamically via `linear-gradient(90deg, #0956d6 var(--fill), #d3e0ee var(--fill))` with an `18px` white circular thumb bordered in `2px solid #0956d6`; `.sensor-search` (`210px` wide, `6px 12px` padding) and `.curve-sensor-select` (`5px 10px` padding) use `8px` radius, `#0a101c` background, `#f0f6ff` text, and `1px solid #32486d` stroke; `.trio-seg` groups `8px`-radius dark segmented buttons (`6px 11px` padding) that highlight in `#0956d6` when active.
- **Focus & Hover:** Range thumbs scale to `1.08` on hover; all inputs inherit the global `2px solid #3b82f6` `:focus-visible` outline (`3px` offset).

### Navigation
Frosted, low-profile macOS bar at the viewport top paired with a dark-slate sidebar rail inside the Dashboard simulator.
- **Top Header:** Fixed `58px` `.site-header` in `rgba(244, 248, 252, 0.82)` with `saturate(180%) blur(18px)`, transitioning past `12px` scroll (`.is-scrolled`) to `rgba(255, 255, 255, 0.92)` with a `1px solid #d5e1ee` bottom seam. Houses `28×28` squircle app icon (`7px` radius) + `16.5px` `Sora` wordmark, `13.5px` `Manrope` (`600`) section links with `2px` Cobalt left-origin `scaleX` underline transitions, `EN`/`繁` `.lang-switch` pill (`#eaf1f8` track, `#ffffff` active button), `34×34` circular GitHub icon link, and compact `Download Free` CTA.
- **Mobile & Simulator Nav:** At `<= 1024px`, a `36×36` bordered `.menu-toggle` opens `.mobile-drawer` (`rgba(255, 255, 255, 0.97)`, `blur(20px)`, full-width `15px` hairline rows). Inside `.sim-window`, `.sim-sidebar` (`#0c1322`, `236px` wide) stacks `10px`-radius tab buttons (`13px`, `600`) whose active state lights `#1c2b45` fill, `#32486d` border, and `#22d3ee` icon strokes.

### Composite `status-trio` & MenuBarPopupView Stage
CoolMac's signature hero proof: a dark `#0a101c` macOS menu bar strip (`416px` max-width, `10px` radius) embedding a live `2x`-supersampled `120×120` `<canvas>` port of `TrioMenuBarIconRenderer` (`242.62°` split battery arc, configurable 7-blade turbine or `JetBrains Mono` watt/% center slot, and 4-dot or proportional-arc speed indicator) above a `16px`-radius daylight `.popover-window`. Clicking the menu bar trigger or battery summary card toggles cleanly between Route 1 (`.summary`: battery badge, 5-column preset grid, manual RPM capsule slider, `F0Ac`/`F1Ac` tachometers, and conditional crimson `95°C` watchdog banner) and Route 2 (`.batteryDetails`: 5-row `AppleSmartBattery` / SMC wattage drill-down).

### Oscilloscope 4-Point Curve Bench
Inside `#simulator`, `.curve-card` frames a `420×205` SVG oscilloscope plot (`#0a101c` well, `10px` radius, `1px solid #243552` seam) calibrated from `25°C` to `100°C` and `0%` to `100%` duty. Minor graticule ticks (`5°C` / `10%`), `1px` major grid lines (`rgba(140, 165, 198, 0.16)`), and a dashed `#f87171` `95°C` watchdog limit line anchor a `2.5px` `#22d3ee` piecewise curve (`14%` cyan area fill), a dashed reference curve when viewing built-in presets, an amber `#f59e0b` live operating-point dot with a clamped coordinate readout tag (`54°C · 46%`), and four pointer- and arrow-key-draggable `role="slider"` curve nodes (`r="6.5"`, `#0a101c` fill with `2.5px` `#22d3ee` stroke, filling solid `#22d3ee` while grabbed).

## Do's and Don'ts

### Do:
- **Do** alternate daylight silver-ice (`#f4f8fc` / `#ffffff`) editorial bands with obsidian/anodized dark slate (`#0a101c` / `#10192b`) telemetry stages, separating every internal card and row with `1px solid` hairline seams (`#d5e1ee` light, `#243552` dark).
- **Do** set every AppleSMC register key (`F0Ac`, `PSTR`, `PHPC`, `B0AV`), RPM, watt, Celsius value, and CLI command in `JetBrains Mono` with `font-variant-numeric: tabular-nums` and `font-variant-ligatures: none`.
- **Do** reserve Cobalt Turbine Blue (`#0956d6`) for primary CTAs and selected preset states, Electric Cyan (`#22d3ee` / `#0ca6c2`) for active manual overrides and curve/SMC instrumentation, and Amber/Crimson (`#f59e0b` / `#dc2626`) strictly for thermal thresholds and the `95°C` safety watchdog.
- **Do** test every layout, button pill, simulator tab, and tabular readout in both `en` and `zh-Hant` (`繁體中文`) with `PingFang TC` fallbacks active so live language toggling causes zero horizontal overflow or height jump.
- **Do** honor `prefers-reduced-motion: reduce` by clamping `Animate.css` entrance/alert keyframes to `1ms` and pausing `.fan-rotor` SVG spin animations immediately.

### Don't:
- **Don't** place uppercase eyebrow pills or kicker labels above `h1` or `h2` headings; open sections directly with balanced `Sora` display type.
- **Don't** apply CSS gradient fills to text (`background-clip: text`); reserve gradients strictly for functional telemetry bars (`.capsule-range`, `.fan-duty-bar`, `.wd-fill`), Sankey power flows, and the subtle `11%`-alpha hero stage wash.
- **Don't** put drop shadows or translucent `backdrop-filter` blur on Bento feature panels, KPI tiles, or terminal cards; window shadows belong exclusively to floating macOS chrome (`.macos-menubar`, `.popover-window`, `.sim-window`, `.toast`) and `.btn-primary`.
- **Don't** use `JetBrains Mono` for body paragraphs, card titles, or marketing navigation, and don't allow proportional numerals on live-updating sensor readouts.
- **Don't** introduce external font CDNs, icon font packages, or heavy UI frameworks that break CoolMac's zero-dependency static bundle.
