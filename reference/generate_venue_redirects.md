# Generate redirect pages for venues merged into another venue

A render writes the pages of the venues in the register, but leaves
those of a venue that is gone. For each venue in
\`CONFIG\$VENUE_REDIRECTS\` this replaces the old page, and the data
files next to it, with a redirect. A venue the register still has checks
for keeps its pages.

## Usage

``` r
generate_venue_redirects(register_table, output_dir = "docs")
```

## Arguments

- register_table:

  The preprocessed table of the whole register

- output_dir:

  Path to the docs output directory

## Value

Invisibly returns the number of redirect pages created
