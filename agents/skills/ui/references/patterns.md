# UI Archetypes and Token Blueprints

Concrete grammars distilled from working designs. Pick the register that fits
the product's job, then invent tokens for that domain. Never copy a palette
wholesale into an unrelated app.

## 1. Editorial and documentation

Best for docs, portfolios, landing pages and reading-heavy sites.

- **Structure:** single column (`max-width: 1048px` to `1160px`), fluid gutters
  `clamp(20px, 5vw, 96px)`, two-column key/value rows separated by `1px`
  hairlines instead of card boxes.
- **Colour:** quiet tinted ground (`--page` or `--reading`), one secondary slab
  (`--stone` / `--cap`), one hairline (`--line`), one strong accent reserved
  strictly for active selection, primary link or focus. Use CSS `light-dark()`
  for theme parity.
- **Type:** self-hosted display sans + serif for long prose (`Bricolage
  Grotesque` + `Literata`, or `IBM Plex Sans`), `rem` body (`17px` to `18px`),
  `clamp()` headings with tight negative tracking (`-0.02em` to `-0.045em`).
- **Accessibility:** `3px solid` `:focus-visible` with `3px` to `4px` offset,
  `prefers-reduced-motion: reduce`, one breakpoint only when layout genuinely
  changes (such as hiding keyboard diagrams on phones).

## 2. Calm utility and mobile-first

Best for learning tools, trackers, personal utilities and daily-use apps.

- **Structure:** warm paper ground (`#faf8f3` or `#f4f7f6`), flat white cards
  (`#ffffff`) holding lists of rows rather than one card per item, zero card
  shadows, rare options folded until tapped.
- **Colour:** one primary action fill per screen (for example gold `#f0a63a` or
  category colour), paired with darker `-ink` shades (`#14605c`, `#8d2c1a`) so
  coloured text still passes 4.5 to 1.
- **Interaction:** touch targets at least `44px`, main rows `48px` to `84px`.
  Where one active task dominates, let its row expand (`flex-grow: 5`) and
  carry the live data (`5.5rem` tabular timer) instead of navigating away.

## 3. Dense instrument and studio

Best for engineering tools, control planes, legal search and operator dashboards.

- **Structure:** neutral light chrome (`#fbfbfa` ground, `#ffffff` surface,
  `#f1f1ee` sunken, `#e3e3df` hairlines) framing one dark primary viewport or
  workspace (`#1e2125`) when monitoring live state. No decorative pills.
- **Colour:** stay neutral until something changes state. Reserve the signal
  colour (orange, wine or cobalt) for the approval path, active selection and
  safety events. Pair semantic tints (`--ok-bg` / `--ok-text`, `--error-bg` /
  `--error-text`) in both light and dark modes.
- **Type and shape:** six fixed sizes (`28`, `20`, `18` readout, `15` panel, `13`
  body, `12` small), crisp small radii (`4px` controls, `3px` tags), compact
  rows (`32px` desktop, `44px` touch).

## 4. Expressive single-purpose

Best for playful companion apps and consumer micro-sites.

- **Structure:** strong colour-blocked bands (page, card, cloth) with oversized
  display type (`clamp(2.75rem, 5.4vw, 4.25rem)`) and rounded geometry (`24px`
  to `32px`).
- **Colour:** every surface token ships with its guaranteed-contrast ink pair
  (`--page` / `--on-page`, `--card` / `--on-card`, `--cloth` / `--on-cloth`).
  Theme switches swap the token set in one place with a short `0.25s` colour
  transition.

## 5. Terminal and monospace

Best for TUIs and developer CLI showcases.

- **Structure:** exact cell/row grid metrics (`--cell`, `--row`), key hint bar
  showing only keys valid right now, dedicated keys screen and a small-window
  layout (`60x16`).
- **Colour:** warm dark ground (`#231a17`), soft off-white ink (`#efe6da`),
  one muted ink (`#ab9a8b`), one calm accent (`#8fb8de`) and one error tone
  (`#f08a75`). Turn off font ligatures (`font-variant-ligatures: none`).
