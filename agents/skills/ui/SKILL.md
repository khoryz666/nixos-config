---
name: ui
description: >-
  Design UI screens, prototypes, design systems, posters, flyers, infographics,
  visual slide decks and logos with Open Artifacts, or declutter existing
  screens. Use for UI, UX, wireframes, mockups, screens, design boards, posters,
  flyers, infographics, visual decks, logos, app icons or "make this cleaner".
---

# ui

Labels and copy follow the `write` skill. The current request wins over
anything below.

## Delivery

Deliver visual design work as interactive Open Artifacts so the user can view,
edit, comment and export (PNG, JPEG, PDF, PPTX, HTML) regardless of model.

| Deliverable | Open Artifacts type |
|---|---|
| App UIs, mockups, clickable prototypes, landing pages, design boards | `design` |
| Posters, flyers, social graphics, infographics | `design` |
| Reusable brand tokens, typography, component kits | `design-system` |
| Designed presentations, pitch decks, talk slides | `slides` |
| Interactive HTML widgets, calculators, explainers | `page` |
| Animated product demos, promos, short explainers | `motion` |

Apply this skill's colour, type, layout, copy and state rules inside the chosen
Open Artifacts type, and reuse an existing `design-system` artifact when one
fits. Keep `odt`, `drawio` technical diagrams and `pdf` documents plain and
outside Open Artifacts.

## Brief

Answer from the request, the repo or earlier boards. Ask only what would change
the design.

- Who uses it, where, in what state (tired, gloved, rushed)
- The main screen's one job
- New or redesign. For a redesign, look at the real screens first
- Phone, desktop, terminal or several

## Plan

Half a page, before any screen. Pick the register that fits the product (see
`references/patterns.md` in this skill's directory for concrete archetypes).

1. Colours by meaning. Name what each stands for, then pick the hex.
2. Type. One family, the list of sizes.
3. Layout. Two ASCII wireframes of the main screen, pick one and say why.
4. One memorable element.

If the plan would suit any other app in the category, change it.

## Colour

- One colour per core concept or action level, used for that everywhere.
- One ink, one muted ink, one ground, one surface, all tinted slightly toward
  the brand hue. Pair every coloured surface with an explicit `--on-*` ink token
  (or `light-dark()`).
- Bright brand or status fills (gold, teal, coral, amber) get a darker `-ink`
  shade for text so copy still passes 4.5 to 1.
- Flat fills, no gradients. Shadows only on floating things (dialogs, sheets).
- Red only for reject, delete and shortage.
- Never colour alone. Pair it with a word or shape.
- Dark mode keeps the same meanings.

Example palettes show the method. Never copy one into another product.

| Product | Meaning to colour |
|---|---|
| Phone time tracker | Work `#0F6B5C`, Self `#F2C14E`, Sleep `#28305E`, Scrolling `#E26D4F`, ink `#16211F`, ground `#F4F7F6` |
| Factory web app | main button `#2d5486`, the one step forward `#f97a1f`, done `#1d7542`, needs a look `#d98a00`, destructive `#c81e1e`, sidebar `#203c60` |
| Terminal player | ground `#231a17`, text `#efe6da`, muted `#ab9a8b`, accent `#8fb8de`, error `#f08a75` |

## Type and shape

| | Phone | Desktop |
|---|---|---|
| Body | 17 to 18 px | 13 to 14 px |
| Minimum text | 13 px | 12 px |
| Radius | tiles 22, bars and inputs 12, chips 6 px | cards 10, buttons 8, dialogs 14 px |
| Targets | 44 px, main actions 48 px+ | buttons 36 to 40 px |

- Hierarchy from weight and size, in few steps. Use fluid `clamp()` display
  headings (`text-wrap: balance`) and `rem` body sizes on the web, with
  self-hosted fonts (`font-display: swap`).
- The one number that matters is huge (a 92 px timer beside 18 px labels).
- Tabular figures wherever numbers align or tick.
- SVG icons in one style, all solid or all outline. No emoji.
- Visible keyboard focus everywhere (`3px solid` outline with offset), and
  `@media (prefers-reduced-motion: reduce)` turns transitions off.

## Layout

- Restraint ladder. Before adding a box, card, badge or colour, try whitespace
  or a heading, then a 1 px hairline divider, then a subtle tonal shift. Reserve
  colour for live state or the single primary action.
- The main action or live state fills most of the first screen.
- The user's own data is the picture, such as a day as a coloured bar or stock
  as real lengths.
- One filled primary button per view.
- What needs the user comes first, with a count ("3 waiting for you").
- One screen that changes state beats several screens.
- Fewest navigation items that work. Two is good.
- Lists of rows with one status and one action beat card grids.

## Copy

- One-word labels where one word works. Sentence case, no all-caps.
- Buttons say what happens ("Return to Purchaser", "Save as Draft and Leave"),
  never "Submit" or "OK".
- A blocked button says what is left ("2 costs left").
- Use the users' names for things, not the code's.
- No sentences that explain the screen, no hint rows and no format notes such as
  "YYYY-MM-DD". Use a control that cannot be filled in wrongly, a clearer label or
  a placeholder.
- No subtitle repeating its title. No decorative arrows or spaced dashes in
  labels, board titles included.

## States

A set includes every state that applies.

- Main screen working, idle and dark
- First open with one clear action
- Empty, saying what to do next
- Loading
- Nothing found, with a way to clear the search
- Failed, saying what happened and how to fix it
- Offline
- Confirm only what cannot be undone, naming the item ("Delete Kopi and Static
  from ~/Music?")
- Undo for everything else ("Changed to Work. Undo")
- Smallest supported size, long names, large numbers

Terminal apps add a keys screen, a hint line with only the keys that matter
now, and a small-window layout around 60 by 16.

Use realistic local data with sums and dates consistent across boards. No lorem
ipsum.

## Declutter

Look for these first.

- Stat tiles repeating tab counts, cards repeating the sidebar
- Several layers above the first data row
- More than one filled button, or a row of equal buttons
- The same badge twice
- Per-cell icons that matter only sometimes (show on hover or when non-empty)
- Rare actions in the open (move to a More menu)
- Several dialogs for one decision (merge them)
- Tables cut off at normal width, too many decimals

Show Before and After side by side at the same size. Keep the workflow unless
asked. List anything removed that someone might miss.

## Logo

- One idea from the name or what the product does, in one or two flat shapes. If
  it takes explaining, drop it.
- When the company has a logo already, look at it first and stay related.
- Offer two or three different ideas as small sketches before finishing one.
- Draw it in black first, then add at most two colours. No gradients, thin lines,
  faces or detail that disappears.
- Look at it at 16, 32 and 256 px, on light and on dark, beside other app icons.
- One SVG is the source. PNG, ICO and favicon are exported from it. When one is
  chosen, delete the others.

## Posters and print

Build posters, flyers and infographics as Open Artifacts `design` artboards and
export PNG or PDF at print resolution.

- Plan page size (A0 to A4, 1080×1080, 1080×1350, 1080×1920 or custom),
  orientation, viewing distance, one takeaway and print versus screen.
- Use one dominant focal element, 2 to 3 columns for posters, margins of 5 to
  8% of the short edge and consistent gutters.
- Read order is title, main message, 3 to 5 sections, conclusion and source.
  Cut text before shrinking type.
- Pass 4.5 to 1 contrast, keep body readable at the target distance and label
  every chart with title, units and source.

## Canvas

- Build UI boards and print pieces as Open Artifacts `design` artboards
  (`.dc.html`), or `slides` for decks.
- Phone boards 390 by 844, desktop 1280 by 800.
- One page per area (App, Setup, Notifications, Icon and look).
- Title each board by its state or point ("Day, tap anything to fix it").
- An early kit board holds colours with meanings, buttons, status, fields and
  dialogs.
- Make the main screen interactive when touch or motion is the idea.
- Animate only in response to an action, 0.2 to 0.3 s, respecting reduced
  motion.

## Check

- The main action is obvious within one second.
- Text contrast is at least 4.5 to 1.
- Nothing clipped or overlapping, long names included.
- The same data tells the same story on every board.
- Every rule above holds on every board.
- Run Open Artifacts `check` and inspect `snapshot` (or exported images) for
  every artboard or slide.
- For real web UIs, verify live with Playwright MCP at desktop (`1280x800`) and
  phone (`390x844`), in light and dark mode, checking overflow and keyboard focus.
- One more thing could be removed. Remove it.

Hand over with one or two sentences on the main idea, plus any decision the
user must make.
