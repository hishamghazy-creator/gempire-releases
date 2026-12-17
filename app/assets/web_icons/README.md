# Web icon assets

These 72 SVGs are unmodified copies from the web ERP's `wwwroot/icons/`
checkout. Each copy was checked byte for byte against the deployed `/icons/`
asset on 2026-12-17. See `source-manifest.json` for the source links, SHA-256
hashes and original viewBox values. The two web app PNG tiles are not desktop
icons. The approved Windows app resource lives separately at
`app/windows/runner/resources/app_icon.ico` and is not part of this library.

## Rail rendering contract

- The asset identity is the server-provided icon filename for the row, not
  the section label or route. If the server gives an extensionless icon key,
  append `.svg` after matching the name against this bundled library. Do not
  fetch SVG markup using a server-supplied URL. Keep assets available offline.
- Use the SVG's alpha, not its embedded RGB, as a centered, contained,
  non-repeating mask. Apply the desktop theme's semantic tint to the mask,
  equivalent to the web's `background-color: currentColor`. Preserve aspect
  ratio and transparent viewBox insets; don't crop to the drawn bounds or
  stretch to fill. Some originals use Illustrator CSS classes for fill. A
  renderer that drops those styles or differs in alpha is not a parity pass.
- Expanded rail: 16 logical pixels for group glyphs (text primary / inherited
  header tint) and 18 for item glyphs (text muted; selected: accent strong).
  Collapsed rail: 24 for group glyphs and 27 for item glyphs. Measure at 1×
  and at the Windows display scale used for verification. The web source for
  these rules is `https://gempire-web.pages.dev/css/app.css?v=87`.
- Don't treat similar asset names as aliases. `services.svg` and
  `service-lines.svg` are distinct, as are `tasks.svg` and `tasks-mobile.svg`.
  Flag missing or unknown names instead of silently substituting artwork.

This directory provides source assets only. It does not change Flutter's
asset manifest, add a renderer dependency, change the app's shell/menu, or
alter permissions. Register it when the shell renderer is wired, and verify
small-size parity in the running Windows app before release.
