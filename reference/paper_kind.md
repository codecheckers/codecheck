# Whether a checked work is a preprint or an article

The type of the referenced DOI's own record, as the certificate page
shows it, decides. A reference without a typed DOI record is an article,
and so is one of another kind, such as a report or a book chapter.

## Usage

``` r
paper_kind(reference_type)
```

## Arguments

- reference_type:

  the reference's type, e.g. "Preprint" or "Journal article", or \`NA\`

## Value

\`"preprint"\` or \`"article"\`, per element
