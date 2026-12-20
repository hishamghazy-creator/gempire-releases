# Desktop dark theme, review draft

`ErpTheme.build` now returns `DesktopTheme.dark`, so the whole app draws one palette: the shell, the board, the dialogs, the menus, the snackbars and the default fields. `ErpTheme`'s constants remain as aliases so existing call sites keep working, and `DesktopSurface` is the card frame (the settings cards use it). This patch changes appearance only: no shell, sidebar, rail, routing, page, business rule or public release changes. The sample is a Flutter test fixture with fictional records.

### Where the values come from (2026-12-20)

The colours are the live web's, measured off the signed-in site, lifted only where the 4.5:1 floor in `test/design/desktop_tokens_test.dart` requires it. Do not "correct" a lifted value back to the web's hex without re-running that test: it will fail, and the reason is legibility, not taste.

| Token | Web value | Desktop value | Why |
| --- | --- | --- | --- |
| `success` | `#4A9B7A` | `#4DA17E` | lifted; 4.52:1 on `overlay` (web 4.21) |
| `warning` | `#C2872F` | `#C2872F` | the web's value clears the floor (4.57) |
| `danger` | `#B5524A` | `#C87E78` | lifted; 4.51:1 (web 2.87) |
| `info` | `#6E8AA8` | `#7B94B0` | lifted; 4.51:1 (web 3.94) |
| `secondary` | `#8A8D93` (dark) / `#94979D` (midnight) | `#94979D` | the web's midnight value clears it (4.82) |
| `meta` | `#7F838C` | `#8E929A` | lifted; 4.53:1 (web 3.72) |

Untouched from the web: the surface ladder (`#080809` / `#16171A` / `#1F2024` / `#2A2B30` / `#050506`), `hairline #363736`, `cardEdge #3D4048`, the gold (`#C9A961` / `#D4AF37` / `#2F2713` / `#14110A`), the radii, the shadow ladder, and the 120ms/160ms motion. `cardRim` (white 7%) is the web's `--glass-border`. The board's three lamp colours are literals on the web too (`.pcard-lamp-*`), so they are literals here.

The contrast floor is why the previous status colours were cream and pale orange rather than the web's green and red. They were not arbitrary; they were the web's hues pushed until they passed. This patch brings them back to the web's hue and stops at the floor.

## Shared contract

Import `package:gempire_desktop/src/design/desktop_theme.dart` for `DesktopTheme`, `DesktopTokens`, and `DesktopType`. Import `desktop_surface.dart` for `DesktopSurface` and `DesktopSurfaceTier`. Keep labels, order, dimensions, keyboard flow, permissions, and routes from the matching web page. This theme is for appearance and feedback, not a reason to change how a screen works or to mix themes in a production screen.

| Role | Token | Value or use |
| --- | --- | --- |
| Depth | `canvas` / `column` / `raised` / `overlay` | `#080809` page / `#16171A` columns / `#1F2024` cards / `#2A2B30` menus |
| Recess | `sunken` | `#050506`, fields and recesses |
| Edges | `hairline` / `cardEdge` / `topEdge` | `#363736` / `#3D4048` / white at about 5.5%, decorative only |
| Interactive edge | `controlEdge` | `#737784`, when a line identifies a field or control |
| Text | `ink` / `secondary` / `meta` | `#F4F4F6` / `#94979D` / `#8E929A` |
| Accent | `accent` / `accentStrong` / `accentSoft` | `#C9A961` / `#D4AF37` / `#2F2713`, active/selected and primary actions |
| Brand and focus | `brandGold` / `focus` | `#EBC81A`, a 2 px immediate focus outline |
| Gold button text | `onAccent` | `#14110A` |
| States | `success` / `warning` / `danger` / `info` | `#4DA17E` / `#C2872F` / `#C87E78` / `#7B94B0`, always with a label or distinct icon; see the table above |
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
- Handle the click, key, drop, or route change immediately. Only animate the resulting visual state. Use `DesktopTokens.duration(context, DesktopTokens.fast)` (120 ms) for a specific emphasis, `medium` (160 ms) for a larger reveal, and reserve `slow` (650 ms) for nonblocking transitions. The two short durations are the web's, shortened there on 2026-12-17 so a card moves instead of jumping. Use `easeOut`. These constants don't run animations on their own.
- When Flutter reports disable-animations or accessible navigation, `duration` returns zero. Fixed focus, selection and feedback remain available. No loops, unattended pulsing, large animated blurs, or disabling input while feedback plays.
- Do not use success colour alone to indicate a synced or confirmed state. Legacy `ErpTheme` has green; migrate call sites to the new semantic token only as their owners adopt the reviewed theme. Do not rename or recolor another owner's page as part of this patch.

### Verification and sources

Dark surface colours, spacing, radii, type and timing are from the deployed [web tokens](https://gempire-web.pages.dev/css/tokens.css?v=6); focus gold is from the deployed [logo](https://gempire-web.pages.dev/icons/g-icon.svg). This palette keeps a stronger interactive outline than the live theme, and lifts the status colours and the two greys to the contrast floor described above; everything else is the live theme's own value. The [live stylesheet](https://gempire-web.pages.dev/css/app.css?v=87) and an Arabic owner board reference inform the body fixture. The test does not use live data.

The contrast test checks at least 4.5:1 for enabled text and 3:1 for identifying control outlines and focus, against all four dark tiers. The lowest measured text pair is meta on overlay (5.79:1); the lowest control edge is 3.16:1. The decorative hairline is not a control outline. Tests verify mouse and Enter execute immediately and reduced motion returns zero. The 1440×900 image is a Flutter render under Linux, not a Windows installer, shell-parity proof, or Windows accessibility certification.

```sh
cd app
flutter pub get --enforce-lockfile
flutter test test/design/desktop_tokens_test.dart
flutter test --update-goldens test/design/desktop_design_sample_test.dart
```

Regenerate/inspect the golden deliberately on Flutter 3.50.3. The visual reference is for review; renderer and font rasterisation can differ across operating systems.
