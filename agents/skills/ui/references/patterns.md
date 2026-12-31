# UI Archetypes and Token Blueprints

Concrete grammars distilled from working designs. Pick the register that fits
the product's job, then invent tokens for that domain. Never copy a palette
wholesale into an unrelated app.

## 1. Editorial and documentation

Best for personal sites, blogs, docs, portfolios and reading-heavy pages.

- **Structure:** single reading column (`max-width: 1048px` to `1160px`), fluid
  gutters `clamp(20px, 5vw, 96px)`, two-column key/value rows separated by `1px`
  hairlines instead of card boxes. When visual direction is open, place 2
  distinct aesthetic directions on separate canvas pages before committing.
- **Colour and surface:** quiet tinted ground (`--page` or `--reading`), one
  secondary slab (`--stone` / `--cap`), one hairline (`--line`), one strong
  accent reserved for active selection, primary link or focus. Use `light-dark()`
  for theme parity. Material detail fits when tied to the concept, such as
  subtle SVG `feTurbulence` grain, incised bevel hairlines or clipped silhouette
  bands. Live data can also sit directly in SVG geometry, such as wet-stone
  bands or leaf veins that react on hover.
- **Type:** self-hosted display sans plus serif for long prose (`Bricolage
  Grotesque` + `Literata`, or `IBM Plex Sans`), or Latin sans paired with a CJK
  face (`Figtree` + `Ma Shan Zheng` / `Noto Sans SC`). Keep `rem` body (`17px`
  to `18px`) and `clamp()` headings with tight negative tracking (`-0.02em` to
  `-0.045em`).
- **Accessibility:** `3px solid` `:focus-visible` with `3px` to `4px` offset,
  `prefers-reduced-motion: reduce` leaving animated heroes in their finished
  state, one breakpoint only when layout genuinely changes.

## 2. Calm utility and mobile-first

Best for learning tools, trackers, personal utilities and daily-use apps.

- **Structure:** phone frames `390x844` (`radius: 36`), warm paper ground
  (`#faf8f3` or `#f4f7f6`), flat white cards (`#ffffff`) holding lists of rows
  rather than one card per item, zero card shadows, rare options folded until
  tapped. Pair with a `Look` board showing swatches, big numerals and family.
- **Colour:** one primary action fill per screen (for example gold `#f0a63a` or
  category colour), paired with darker `-ink` shades (`#14605c`, `#8d2c1a`) so
  coloured text still passes 4.5 to 1.
- **Interaction:** touch targets at least `44px`, main rows `48px` to `84px`.
  Where one active task dominates, let its row expand (`flex-grow: 5`) and
  carry the live data (`5.5rem` tabular timer) instead of navigating away.

## 3. Dense instrument, shop and studio

Best for engineering tools, factory web apps, optician/shop counters, control
planes, legal search and operator dashboards.

- **Structure:** neutral light chrome (`#fbfbfa` / `#f4f5f7` ground, `#ffffff`
  surface, `#f1f1ee` sunken, `#e3e3df` hairlines) with either one dark primary
  workspace (`#1e2125`) or a dark brand-tinted sidebar/rail (`#203c60` navy or
  `#4a262d` burgundy). Busy counters open on a large search bar (`54px`) plus
  colour-coded quick-launch tiles. Include a full `Kit` board and side-by-side
  `Before` and `After` rows for redesigns.
- **Colour:** stay neutral until something changes state. Reserve the signal
  colour (orange, wine, gold or cobalt) for the one step forward, active
  selection and safety events. Pair semantic tints (`--ok-bg` / `--ok-text`,
  `--error-bg` / `--error-text`) in both light and dark modes.
- **Type and shape:** six fixed sizes (`28`, `20`, `18` readout, `15` panel, `13`
  body, `12` small), crisp small radii (`4px` to `8px` controls, `3px` to `5px`
  tags), compact rows (`32px` to `56px` desktop, `44px` touch). Scale up
  uniformly (`1.125x`, minimum `14px`) for older or low-density admin roles.

## 4. Expressive single-purpose

Best for playful companion apps and consumer micro-sites.

- **Structure:** strong colour-blocked bands (page, card, cloth) with oversized
  display type (`clamp(2.75rem, 5.4vw, 4.25rem)`) and rounded geometry (`24px`
  to `32px`), anchored by one tactile metaphor (such as a curved pocket lip with
  dashed thread stitching and record grooves).
- **Colour:** every surface token ships with its guaranteed-contrast ink pair
  (`--page` / `--on-page`, `--card` / `--on-card`, `--cloth` / `--on-cloth`).
  Support live switchable colourways (3 to 4 curated palettes) swapped in one
  place with `DCLogic` state and a short `0.25s` colour transition.

## 5. Terminal, TUI and keyboard-driven desktop

Best for TUIs, developer CLI showcases and keyboard-first Linux desktops.

- **Structure:** exact cell/row grid metrics (`--cell`, `--row`) for TUIs, or
  layered dark panels (`#161b20`) over a calm atmospheric wallpaper for desktop
  shells. Always show a bottom key-hint bar listing only keys valid right now, a
  dedicated keys screen and a small-window layout (`60x16`). On landing pages,
  embed a playable mini-desktop driven by clickable and pressable keycaps.
- **Colour:** warm dark ground (`#231a17`) or cool slate (`#161b20`), soft
  off-white ink (`#efe6da` / `#eef1ee`), one muted ink (`#ab9a8b` / `#a7b2b9`),
  one calm focus accent (`#8fb8de` / `#a9c8f0`) and one error tone (`#f08a75`).
  Turn off font ligatures (`font-variant-ligatures: none`).

## 6. Brand site and print brochure

Best for company websites, product showcases and printed A4 brochures.

- **Structure:** full-width colour-blocked bands alternating deep brand dark,
  white, tinted mist and one single high-contrast CTA band (`max-width: 1120px`,
  generous `80px` desktop gutters). Use `container-type: inline-size` or fluid
  grids so desktop and phone layouts stay clean, paired with a dedicated `390px`
  phone artboard. For print brochures, fix A4 sheets in `mm` and `pt` with
  `-3mm` `.bleed` layers for edge-touching fills so screen, web PDF and print
  PDF share one file.
- **Visual craft:** custom brand duotone SVG icons (one accent fill plus uniform
  rounded stroke) and one choreographed SVG hero reveal (paths drawing, leaves
  growing, windows lighting) whose resting state is the finished logo under
  reduced motion.
- **Honesty:** visibly mark missing business facts (`[Phone and WhatsApp]`,
  `[Registration number]`) and gate empty future sections (such as client
  reviews) behind a `data-props` boolean toggle showing a dashed slot.

## 7. Editorial slide deck

Best for presentations, project defences and pitch decks (`slides`).

- **Structure:** `1920x1080` slides with generous `128px` margins alternating
  warm paper, dark ink and full-bleed brand accent divider slides, carrying a
  consistent citation footer and CSS `counter(page)` number.
- **Type and rhythm:** three voices, display serif (`Fraunces`) for titles and
  oversized section/KPI numerals (`96px` to `280px`), crisp sans (`IBM Plex
  Sans`) for `28px` to `40px` body points, and monospace (`IBM Plex Mono`) for
  code and metrics. Keep slides to short fragments, numbered badges, clean
  comparison cards and a short staggered `.rise` entrance turned off under
  reduced motion.
