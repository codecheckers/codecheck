# Retrieves the abstract of a research paper from CrossRef or OpenAlex.

This function attempts to retrieve a paper's abstract from Crossref
first. If Crossref has none it then asks OpenAlex.

## Usage

``` r
get_abstract(register_repo)
```

## Arguments

- register_repo:

  URL or path to the repository containing the paper's configuration.

## Value

A list with \`source\` ("Crossref" or "OpenAlex" if found), \`text\`
(the abstract text as a string, or NULL if unavailable), \`record_url\`
(the record the abstract was obtained from) and, where the requests made
for the abstract report an open licence for the paper, \`license\`, a
list with \`name\` and \`url\`. OpenAlex is only asked when Crossref has
no abstract.
