# An abstract as plain text

Crossref delivers abstracts as JATS XML (\`\<jats:title\>\`,
\`\<jats:sec\>\`, \`\<jats:p\>\`, \`\<jats:italic\>\`, ...), and any
abstract may carry markup that must never reach a page as HTML. This
keeps only the text: the content of \`script\` and \`style\` elements
and comments goes, the leading "Abstract" heading goes (the pages label
the abstract already), inline elements such as sub- and superscripts are
removed without a gap ("CO\<sub\>2\</sub\>" reads "CO2"), every other
tag becomes a space, entities are decoded and white space is collapsed.
Only namespaced tags (\`\<jats:p\>\`) and known HTML and JATS elements
count as tags, so "n\<N and N\>m" or "p \< 0.05" is text and stays, and
so do backslashes, e.g. of LaTeX maths. Whatever is left is made safe by
escaping it for HTML, with \[escape_html_attribute()\]; stripping only
makes the text readable.

## Usage

``` r
abstract_plain_text(text)
```

## Arguments

- text:

  The abstract, or \`NULL\`

## Value

The plain text, or \`text\` unchanged if it is \`NULL\` or \`NA\`

## Details

Use \[clean_abstract()\], which marks the result: this is not
idempotent.
