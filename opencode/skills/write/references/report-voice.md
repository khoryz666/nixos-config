# Report voice

Measured on the author's 2026 final-year project report, a legal-document
search system (21,326 words of prose, 1,185 sentences, 251 citations, no AI
text). The rules in `SKILL.md` apply. This file adds what the report measures.
Re-measure with `scripts/style_profile.py` on any `.odt` report and update the
numbers when they move.

## Numbers

- Sentence length mean 18, median 17, p10 8, p90 28. Split anything over 35.
  The templates run shorter (median 12). One clause per idea.
- Connectives per 23k words are `hence` 27, `however` 21, `therefore` 19,
  `for example` 4, `overall` 3. Never `Moreover`, `Thus`, `Additionally` or
  `In conclusion`.
- One semicolon, no em dashes, two contractions in 23k words.
- `first` is a sequence adverb (`was first converted`), not list numbering.
- Colons appear only as label lead-ins (`Strengths:`) and metadata.

## Register

- Present tense for the implementation, past tense for prior studies.
- Contrast with `however`, `while`, `whereas`, `instead of`, `rather than`,
  `compared with`, `unlike`. Cause with `because`, `hence`, `therefore`. Keep
  `which` and `where` clauses short.
- Preferred words are `predefined`, `threshold`, `candidate`, `trade-off`,
  `pipeline`, `such as`, `respectively`, `mainly`, `notably`, `meanwhile`.
- Also banned here are vital, tapestry, plays a vital role, game-changer, it is
  worth noting.
- Keep citations beside the claim (`[18]`, `(DOSM, 2026a)`) and every number,
  date, unit and term exact. Never round.

## Rewriting

- Keep meaning, facts, citations, figures, names, terms, paragraph order,
  headings and captions. Add no claims, examples or evidence.
- Cut filler, not facts. Stay within about 15% of the original length.
- Rewrite prose only. Leave headings, table cells, captions, references, code
  and metadata.
- Leave an unsupported or unclear claim in place and flag it.
- For group reports, ask which sections are the user's.
- Never mention AI or rewriting in the report.

## Checking

`python3 <skill>/scripts/tells.py DRAFT...` flags AI tells, banned connectives,
semicolons, centre dots, dashes, exclamation marks, first person and sentences
over 35 words. Fix each hit or say why it stays. Re-run until only justified
hits remain.
