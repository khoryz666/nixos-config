# Report voice

Applies on top of `SKILL.md`.

## Targets

- Mix sentence lengths unevenly. Put short ones (5 to 10 words) between longer
  ones (18 to 30), never three of similar length in a row. Median about 17,
  never over 35.
- Connectives are `hence`, `however`, `therefore`, `for example`, `overall`.
  Never `Moreover`, `Thus`, `Additionally` or `In conclusion`.
- No semicolons, em dashes or contractions.
- `first` is a sequence adverb (`was first converted`), not list numbering.
- Colons only as label lead-ins (`Strengths:`) and metadata.

## Register

- Present tense for the implementation, past tense for prior studies.
- Contrast with `however`, `while`, `whereas`, `instead of`, `rather than`,
  `compared with`, `unlike`. Cause with `because`, `hence`, `therefore`. Keep
  `which` and `where` clauses short.
- Preferred words are `predefined`, `threshold`, `candidate`, `trade-off`,
  `pipeline`, `such as`, `respectively`, `mainly`, `notably`, `meanwhile`.
- Also banned here are vital, tapestry, plays a vital role, game-changer, it is
  worth noting.
- Keep citations beside the claim (`[18]`, `(Author, 2024a)`) and every number,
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
semicolons, centre dots, dashes, exclamation marks, first person, sentences
over 35 words and three similar-length sentences in a row. Fix each hit or say why it stays. Re-run until only justified
hits remain.
