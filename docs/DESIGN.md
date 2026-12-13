# LibeNet Nebula visual language

**Identity:** dark cosmic space, a cold-silver LV monogram with an orbital aqua trail and four-point starlight.

| Token | Hex | Purpose |
|---|---|---|
| Void | `#010A10` | primary dark background |
| Ink | `#031218` | contrast / text on highlights |
| Midnight | `#071D25` | panels |
| Raised | `#10333A` | cards |
| Cyan | `#00DCCE` | primary action and active state |
| Glow | `#4EFFF0` | sparse focus glow |
| Ice | `#E7F7FF` | titles and main text |
| Silver | `#A4C2CD` | muted text |

- Default is dark, with an optional brand-derived light mode.
- No purple, golden, or red accent as the default. Error red and accessibility settings remain available.
- Rounded surfaces (12–28 px), calm spacing and short transitions; glow is reserved for major identity moments.
- Brand lockup artwork is a temporary hero graphic, **not** the final launcher icon.
- Always preserve contrast and system text scaling; reduced-motion affordances should not be overridden.

The existing Flutter components receive these tokens centrally, preserving chat behaviour and screen-reader semantics.

- Android, iOS startup backgrounds are deep-space ink to avoid a white flash.
- Linux has an XDG desktop entry with a matching Wayland application ID.

- Default typography uses platform system fonts; no proprietary or third-party font binaries are redistributed.
