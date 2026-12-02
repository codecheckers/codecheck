# Generates postfix hrefs for the venues/ codecheckers list pages

Generates postfix hrefs for the venues/ codecheckers list pages

## Usage

``` r
generate_html_postfix_hrefs_non_reg(filter, table_details)
```

## Arguments

- filter:

  The filter being used such as "venues" or "codecheckers"

- table_details:

  A list of metadata about the table (e.g., title, subtext, extra text).
  Its \`json_href\` entry, if there is one, replaces the default;
  \`NULL\` leaves the JSON link out, for a page without a JSON export.

## Value

A list of the hrefs.
