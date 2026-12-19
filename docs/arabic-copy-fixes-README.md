# The reviewer's Arabic audit, staged for application

`arabic-copy-fixes.tsv` is the reviewer's 19 December 2026 audit
(`desktop-arabic-copy-audit-b6bd6aec.md`) reduced to its substitutions: every
row marked COPY ERROR, as `desktop_string -> web_value -> source_file`.

Of the 47 COPY ERROR rows, 34 appear verbatim in `app/lib` and are a mechanical
substitution. The other 13 are rendered compositions or screen text that is not
a literal in the source (e.g. "3 سياسات. السياسات تُنشأ..." is two web lines
merged into one desktop sentence, and "(same row)" pairs the second half), so
they need the mapping done by hand.

Not applied yet, on purpose: the rule is that the table's value wins word for
word, and applying 34 substitutions in the last minutes of a run would land
changes no test proves and no frame shows. The next pass applies the TSV, runs
`flutter analyze` and the board/communication suites, and re-cuts the goldens -
several of them assert Arabic strings and will move with the words.
