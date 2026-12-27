---
name: research
description: >-
  Research a topic, question or claim for a report or decision: find
  high-quality sources, weighed by fit, method, citations, venue and real use,
  read them, save the PDFs, keep them in Zotero and say what they show. Use for "research this", "find papers", "literature review",
  "references", "background reading" or a claim that needs a source.
---

# research

This skill decides what to look for, what to trust and what it means. Zotero is
its tool for keeping and citing sources, used through the `zotero` skill. The
words follow the `write` skill.

```
claim or question ──▶ search ──▶ read the source itself ──▶ save the PDF ──▶ Zotero ──▶ cite
                                                 └── blocked ──▶ list for the user
```

## Two ways to hand over

- **To read.** The user wants to read and think for themselves. This is the way
  when they ask for sources, papers, a literature review or background reading.
- **To answer.** They want the answer, such as for a decision or one claim.

## Ask

- Write the question in one sentence, and what the answer is for. Split a wide one
  into three to five smaller ones.
- Look in the user's Zotero collection first, and do not bring what is there
  already.
- Then go on alone to the end. Ask only when the topic itself is unclear.

## Choose

- Start from the claims the text must support or the questions to answer, not
  from a number of references.
- The original beats a text about it: the paper, the standard, the law, the
  statistics office, the company's own report. No blogs, Wikipedia, content farms
  or summaries written by AI.
- Prefer the last two or three years. Older only for the work that started an
  idea, or an event of that time.
- Prefer the published version over its preprint. Look for corrections and
  retractions.
- Look for work that disagrees too, and say so in the text.

## Weigh

Collect more candidates than needed, two or three for each place, then keep the
best. No single sign decides. Look for sources strong on several.

| Sign | Strong when | Look at | Beware |
|---|---|---|---|
| Fit | it answers this very question, on similar data, place or users | abstract, method, results | a famous paper on something else |
| Method | data, baselines and limits are given, and others got the same result | method, appendix, replications | a claim with no numbers |
| Citations | many for its age and field, and by work that builds on it | OpenAlex, Semantic Scholar, Google Scholar | old work always has more, and some are cited to be refuted |
| Venue | a journal or conference the field respects, with peer review | its site, CORE or Scimago rank | pay-to-publish journals |
| Use | it runs in real products, standards, laws or popular libraries | documentation, release notes, case studies | a vendor praising itself |
| Popularity | practitioners know it, and its code is alive | stars, downloads, last release, open issues | hype, and stars without users |
| Authors | they have done other work on this | their other papers, their employer | a paid interest that is not stated |

- Fit and method come first. A source weak on either is out, however popular.
- Compare citations per year among papers of the same age and field, never the bare
  count. For work under a year old, use venue, authors and method instead.
- Take the numbers from the page on the day, with the date. Never from memory. Write
  "not found" when there is none.
- Follow the best ones both ways: what they cite, and who cites them since. A work
  that several good ones share belongs on the list.
- Aim for a mix: the work that started the idea, a recent survey, the best current
  results, and proof that it works in practice.

## Check

- Never cite from memory or from a search result. Open the document and find the
  sentence, table or page that states the claim. Note where it is.
- Title, authors, year and DOI come from the document or the DOI record. A
  reference whose DOI leads elsewhere does not go in.
- A number keeps its unit, year, place and conditions.
- If the source says less than the sentence, weaken the sentence.

## Save

- Save the PDF and open it. A login or error page often arrives with the name
  `.pdf`.
- One quick try for each source. When it is blocked, broken or behind a payment,
  go on. No workarounds and no pirate sites.
- Give the user one list of those: title, link, where the PDF goes and which claim
  waits for it. Do not cite them until the PDF is there.

## Keep in Zotero

- `zotero` reads the library, checks a report against a collection, adds citations
  and writes the script that adds or moves items. The user runs that script.
- Each project has its own collection. Collections of other projects stay as they
  are. For a report, it ends up holding only what the text cites.
- Only without Zotero, keep a `references.bib` and a `sources/` folder.
- Do not commit papers to a public repository.

## Hand over to read

The user's only job is reading. Finding, judging, downloading and filing is done.

```
Topic
  ├─ 1 Start here          two or three that explain the field
  ├─ 2 <first question>    best first
  ├─ 3 <second question>
  └─ 4 In practice         proof that it works outside a paper
```

1. One collection for the topic, inside the project's collection if there is one.
   One subcollection for each question, numbered in reading order.
2. Few and good, three to six in each. Every item has all its fields, its PDF and
   one short note.
   - **Why it is here:** the question it helps with and why it was chosen
   - **Read:** the sections and pages that matter, and about how long that takes
   - **Skip:** what can be left out
3. The note never says what the source concludes. Finding that is the user's work,
   and a summary would do it for them.
4. Save the PDFs to one folder, then write one script with `folder`, `create`,
   `pdf` and `note`. The user pastes it once.
5. Run `show.py --collection "Topic"` afterwards. Every item must have its PDF.
   Then tell the user the PDFs in the download folder can go.

Say in the chat how many sources and hours of reading there are, which to open
first, and the list of blocked ones. No findings. Offer to talk it through, test
them or join their notes into a draft once they have read.

## Hand over an answer

Answer the question first, in a few sentences, with how sure it is and what the
sources disagree on or leave open.

Then a table with source, what it is used for, where in it that stands and why it
was chosen, such as "ICSE 2025, 40 citations a year, used in Elasticsearch". Name
the well-known ones that were left out, with the reason.
