---
name: write
description: >-
  Writing voice for replies, docs, markdown, reports, slides,
  decks, or humanize and rewrite prose. Also updating a document the user wrote,
  and grading or marking a report.
---

# write

Covers everything the user reads, including chat, READMEs, docs, reports,
slides and notes. A loaded format skill (`odt`, `pptx`, `xlsx`, `pdf`, `drawio`)
owns file mechanics. This skill owns the words everywhere and the plain
black-and-white look for plain formats (`odt`, `pdf`, `drawio`, docs and
reports). Visual design deliverables (UI, posters, designed decks) take their
look from the `ui` skill and Open Artifacts.

## Output

- Straight to the point. Each fact once. No preamble, recap or sign-off.
- Plain and clean. Black text on white, one font, few sizes, generous
  whitespace. Add colour only where it makes something easier to read, such as
  telling chart series apart or marking one critical value.
- No decoration. No emoji, icons, badges, accent bars or ornamental rules.
- No `·` or `•` typed as separators. Use a line break, a comma or a real list.
- Structure beats prose. A flow, hierarchy, pipeline or relationship that boxes
  and arrows show clearly is drawn, not described. Sentences only add what the
  diagram cannot show. In a markdown file, draw it with the `drawio` skill as
  an editable `name.drawio.svg` beside the file and embed it with
  `![name](name.drawio.svg)`. In chat, draw it in a code block:

  ```
  request ──▶ parser ──▶ index
                 │
                 ▼
               cache
  ```

- Tables for comparisons, lists for parallel items, prose for reasoning.

## Voice

- Plain words, concrete verbs. Vary sentence length unpredictably, with short
  ones between longer ones and none over 35 words.
- Present tense for what the system does, past tense for what was done or
  measured.
- No filler or marketing words: delve, leverage, robust, seamless, pivotal,
  crucial, comprehensive, holistic, multifaceted, landscape (metaphor), realm,
  navigate, foster, facilitate, utilize, not only…but also, serves as,
  underscores, highlights, paving the way, cutting-edge, revolutionary,
  unprecedented, in today's world, it is important to note.
- No em dashes, exclamation marks or rhetorical questions.
- British spelling in prose (`-ise`, `-isation`, `-lled`). Never respell code,
  identifiers, paths, package names or quoted output.
- Hedge only uncertain evidence with may, can, likely or about.

## Punctuation

Prose has no colons and no semicolons. Split the sentence or write `such as A,
B and C`. Exempt are code, config, URLs, times, ratios, citations, short labels
(`Status:`), commit subjects, table cells and slide labels.

## Person

- Reports use third person. The author is `the author`, the work is `this
  project`, `the module` or `the system`. `I` only in acknowledgements.
- Chat, docs and slides use first person where natural.
- Letters and resumés follow their own convention.

## Shape

- Paragraphs go claim, then evidence, then consequence (`This means that`,
  `This allows`, `This is useful because`).
- Time order uses `first`, `After that`, `Next`, `Then`, `Finally`.
- Docs open with purpose, then usage, then how to build or change it. Follow
  the repo's format. No author names, hashes, history or AI attribution.
- Slides carry one idea each, in fragments. Full prose goes in speaker notes.
- Spreadsheets carry labels and captions only.

## Reports

Apply `references/report-voice.md`. Build sentences from
`references/report-templates.md`, loading one section, picking 3 to 6 patterns
per paragraph and filling the slots from the source.

`scripts/tells.py DRAFT` flags rule breaks and `scripts/style_profile.py
REPORT` prints sentence and punctuation statistics. Both read `.md`, `.txt` and
`.odt`. `<skill>` means this skill's directory.

## Updating the user's document

- Keep their wording, tone, order and headings. Change only what is wrong, out of
  date or asked for, and write new parts in the style of the old.
- Do not turn their prose into steps or lists. Offer a rewrite, do not make one.
- Run `tells.py` on the lines you added. Leave theirs unless asked.

## Grading

- Mark as a strict examiner against the given scheme. No softening, and no credit
  for effort or for what the author meant.
- For every criterion give the mark, the verdict, the weaknesses that cost marks
  with where they are, and what full marks needs.
- Check claims and numbers against their source before giving marks for them.
- End with the total and the few fixes that win the most marks.

## Decisions

```markdown
**Decide:** the question
- Pick one: A) ... B) ...
- Either way: shared steps
```

## Keep docs aligned and DRY

- One fact, one home. A plan owns *when*, a guide owns *how*, the README owns
  *commands*. Other docs link to it.
- Every number, feature and status claim needs backing in code, a recorded
  result, a commit or a rerunnable command. Remove what nothing backs.
- When one doc changes, re-check every doc that repeats the fact.
- Back up `.odt` and `.docx` before editing and keep fields and citations.
- `python3 <skill>/scripts/facts.py results/ README.md report.odt` lists
  numbers no backing file contains. `python3 <skill>/scripts/repeats.py DOC...`
  finds sentences stated twice.
