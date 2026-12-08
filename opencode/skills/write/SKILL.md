---
name: write
description: >-
  Writing in the author's voice: replies, docs, markdown, reports, slides,
  decks, or humanize and rewrite prose.
---

# write

Applies to everything the user can read: chat replies, READMEs, docs, markdown,
reports, slides and speaker notes. Where a format skill (`docx`, `pptx`, `xlsx`,
`pdf`, `docs`) is also loaded, it owns layout, styling and file mechanics. This
skill owns the words.

## Voice

- Short sentences, plain words, concrete verbs. Cut what the reader won't use.
- Present tense for what the system does, past tense for what was done or
  measured.
- No filler, no marketing adjectives: delve, leverage, robust, seamless,
  pivotal, crucial, comprehensive, holistic, multifaceted, landscape (metaphor),
  realm, navigate, foster, facilitate, utilize, not only…but also, serves as,
  underscores, highlights, paving the way, cutting-edge, revolutionary,
  unprecedented, in today's world, it is important to note.
- No em dashes, no exclamation marks, no rhetorical questions.
- British spelling in prose (`-ise`, `-isation`, `-lled`). Never respell code,
  identifiers, flags, paths, package names or quoted output.
- Hedges only for uncertain evidence: may, can, likely, about.

## Punctuation

- Body prose carries no colons and no semicolons. Split the sentence or write
  `such as A, B and C`.
- Exempt: code and commands, config, YAML and JSON, URLs, times, ratios,
  citations, short labels (`Status:`, `Owner:`), commit subjects, table cells
  and slide labels.

## Person

- Reports: third person. The author is `the author`; the work is `this
  project`, `the module`, `the system`. `I` only in acknowledgements.
- Chat, docs and slides: first person where it is natural ("I changed the
  parser").
- Letters, resumés and similar documents follow their own convention.

## Paragraphs

- Claim, then mechanism or evidence, then consequence. Carry the consequence
  with `This means that`, `This allows`, `This is useful because`.
- Sequence in time order: `first`, `After that`, `Next`, `Then`, `Finally`.
- Docs: purpose first. What it is for, how to use it, how to build or change it.
  Follow the repo's format; no author names, hashes, history or AI attribution.
- Slides: one idea per slide, fragments rather than sentences. Full prose goes
  in the speaker notes.
- Spreadsheets: labels and captions only.

## Reports and academic prose

`references/report-voice.md` holds the measured voice. Build sentences from
`references/report-templates.md`, which groups the author's own slot patterns by
function. Load one section, not the whole file. Pick 3-6 patterns per paragraph
and fill the slots from the source text.

For a draft, `scripts/tells.py` flags rule breaks and `scripts/style_profile.py`
prints the measured numbers. Both read `.md`, `.txt` and `.odt`, skip tables,
code and references, and use only the Python standard library. `<skill>` in a
command means this skill's directory.

## Decisions

For a choice for the owner:

```markdown
**Decide:** the question
- Pick one: A) ... B) ...
- Either way: shared steps
```

## Keep docs aligned

One fact, one home: a plan owns *when*, a guide owns *how*, the README owns
*commands*. For every number, feature, status and process claim, find its
backing: code, a recorded result, a commit, or a rerunnable command. Remove
claims nothing backs. `python3 <skill>/scripts/facts.py results/ README.md
report.odt` lists numbers no backing file contains (roundings count). When one
doc changes, re-check every doc that repeats the fact. Back up `.odt`/`.docx`
before editing and preserve fields and citations.

## Keep docs DRY

Each fact lives once; other docs link to it. Merge duplicates and delete extras.
`python3 <skill>/scripts/repeats.py DOC...` finds sentences stated twice
(`.md`, `.txt`, `.odt`).
