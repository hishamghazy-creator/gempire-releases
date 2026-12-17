# Desktop dark theme, review draft

The app continues to use `ErpTheme`. `DesktopTheme.dark(arabic: …)` and `DesktopSurface` are opt-in for isolated work until the review is approved. This patch does not change the shell, sidebar, rail, routing, pages, business rules, or public release. The sample is only a Flutter test fixture with fictional records.

## Shared contract

Import `package:gempire_desktop/src/design/desktop_theme.dart` for `DesktopTheme`, `DesktopTokens`, and `DesktopType`. Import `desktop_surface.dart` for `DesktopSurface` and `DesktopSurfaceTier`. Keep labels, order, dimensions, keyboard flow, permissions, and routes from the matching web page. This theme is for appearance and feedback, not a reason to change how a screen works or to mix themes in a production screen.

| Role | Token | Value or use |
| --- | --- | --- |
| Depth | `canvas` / `column` / `raised` / `overlay` | `#080809` page / `#16171A` columns / `#1F2024` cards / `#2A2B30` menus |
| Recess | `sunken` | `#050506`, fields and recesses |
| Edges | `hairline` / `cardEdge` / `topEdge` | `#363736` / `#3D4048` / white at about 5.5%, decorative only |
| Interactive edge | `controlEdge` | `#737784`, when a line identifies a field or control |
| Text | `ink` / `secondary` / `meta` | `#F4F4F6` / `#B6B8BD` / `#A2A6AE` |
| Accent | `accent` / `accentStrong` / `accentSoft` | `#C9A961` / `#D4AF37` / `#2F2713`, active/selected and primary actions |
| Brand and focus | `brandGold` / `focus` | `#EBC81A`, a 2 px immediate focus outline |
| Gold button text | `onAccent` | `#14110A` |
| States | `success` / `warning` / `danger` / `info` | `#E3D0A4` / `#EDAF61` / `#FF8E87` / `#9FB9D3`, always with a label or distinct icon |
| Spacing | `space2` through `space48` | 2 / 4 / 8 / 12 / 16 / 20 / 24 / 32 / 40 / 48 logical px |
| Radius | `radiusSmall` / `radiusField` / `radiusCard` / `radiusSheet` | 10 / 14 / 18 / 22 logical px; preserve a web element's own narrower corner where specified |
| Depth | `DesktopSurface` | Column/card/overlay fills do most of the work; short top light and restrained shadow add depth without blur or a moving glow |

### Type

Use `DesktopType.<role>.style(arabic: ..., color: ...)` or the theme's matching `TextTheme` role. The scale is by role rather than ad hoc size. Preserve normal text scaling, allow wrapping where the web does, and keep Arabic tracking at zero. Use the numeric roles for tabular-figure support; keep direction and units explicit in mixed-language figures.

| Role | Arabic size / line height | English size / line height |
| --- | ---: | ---: |
| Wordmark | 16 / 1.10 | 16 / 1.10 |
| Screen title | 23 / 1.50 | 22 / 1.25 |
| Section | 17 / 1.50 | 16 / 1.35 |
| Card title | 15 / 1.65 | 14 / 1.45 |
| Body | 15 / 1.70 | 14 / 1.55 |
| Small body | 14 / 1.60 | 13 / 1.45 |
| Value | 17 / 1.50 | 16 / 1.25 |
| Large value | 17 / 1.45 | 16 / 1.20 |
| Label | 13 / 1.50 | 12 / 1.35 |
| Meta | 12 / 1.55 | 11 / 1.45 |

The web serves Cairo for Arabic; the desktop bundles [Cairo from Google Fonts](https://github.com/google/fonts/tree/main/ofl/cairo) under OFL 1.1 so it also works offline. See `app/assets/fonts/Cairo-OFL.txt`. English uses Windows Segoe UI with Cairo fallback in this draft. The web's brand face is Proxima Nova; bundling it for Windows requires permission that this draft has not confirmed, so exact English type parity is not yet claimed.

### Interaction and motion

- Hover and press may change a wash or edge, never the control's position or target size. Keyboard focus takes precedence over hover and is visible without motion. A focused gold button switches to a dark gold-tinted fill so the gold ring reads against a dark field.
- Handle the click, key, drop, or route change immediately. Only animate the resulting visual state. Use `DesktopTokens.duration(context, DesktopTokens.fast)` (220 ms) for a specific emphasis, `medium` (380 ms) for a larger reveal, and reserve `slow` (650 ms) for nonblocking transitions. Use `easeOut`. These constants don't run animations on their own.
- When Flutter reports disable-animations or accessible navigation, `duration` returns zero. Fixed focus, selection and feedback remain available. No loops, unattended pulsing, large animated blurs, or disabling input while feedback plays.
- Do not use success colour alone to indicate a synced or confirmed state. Legacy `ErpTheme` has green; migrate call sites to the new semantic token only as their owners adopt the reviewed theme. Do not rename or recolor another owner's page as part of this patch.

### Verification and sources

Dark surface colours, spacing, radii, type and timing are from the deployed [web tokens](https://gempire-web.pages.dev/css/tokens.css?v=6); focus gold is from the deployed [logo](https://gempire-web.pages.dev/icons/g-icon.svg). This draft intentionally differs from the live theme in its stronger secondary and meta text, stronger interactive outline, and no green. The [live stylesheet](https://gempire-web.pages.dev/css/app.css?v=87) and an Arabic owner board reference inform the body fixture. The test does not use live data.

The contrast test checks at least 4.5:1 for enabled text and 3:1 for identifying control outlines and focus, against all four dark tiers. The lowest measured text pair is meta on overlay (5.79:1); the lowest control edge is 3.16:1. The decorative hairline is not a control outline. Tests verify mouse and Enter execute immediately and reduced motion returns zero. The 1440×900 image is a Flutter render under Linux, not a Windows installer, shell-parity proof, or Windows accessibility certification.

```sh
cd app
flutter pub get --enforce-lockfile
flutter test test/design/desktop_tokens_test.dart
flutter test --update-goldens test/design/desktop_design_sample_test.dart
```

Regenerate/inspect the golden deliberately on Flutter 3.50.3. The visual reference is for review; renderer and font rasterisation can differ across operating systems.
