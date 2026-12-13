# Nebula visual language — v0.2.3

## Intent

The logo is expressive; the UI should not compete with it. The app is a communication tool, not a neon dashboard. Favor typography, spacing and clear state over decorative effects.

## Decisions

- Canvas: near-neutral charcoal (`#0C1216`). Surface: `#171F24`. Raised surfaces: `#202A30`.
- Accent: quiet mint-teal (`#54C6B9`), reserved for primary actions, selection, active cursors and genuinely meaningful statuses.
- Text: white-gray (`#E7EDEF`) with a muted secondary gray (`#9BA8AF`).
- Default radii: cards 14, bubbles 15, navigation 18. Avoid nesting rounded cards within rounded cards.
- Avoid ornament-only icons, gradients, ambient glows, and large empty hero panels.
- One primary action per screen. Content-first lists with thin separators, not walls of equally weighted tiles.
- Dense but breathable: 16–20 px screen margins, 8-point rhythm, 15 px list titles, 12–13 px supporting descriptions.
- Animation: 160–190 ms subtle fades where needed. Respect reduced motion.
- Liquid Glass and colorful user themes remain available via Theme Studio, but are opt-in.
- Existing saved themes and visual style settings must never be overwritten during an update.

## Real-world quality bar

Review small and large Android screens, iOS, 200% text scaling, AMOLED and bright light modes. Inspect list density, keyboard handling, edge insets, tap target sizes, transcript readability, long names, multiple languages, and UI consistency. Run screenshot golden tests before release. Static source assertions are not visual proof.
