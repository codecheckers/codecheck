# The page-level metadata of a register page

The values the shared header template is filled with. Without arguments
they describe the register as a whole. Certificate pages override them
with
[`generate_cert_opengraph`](http://codecheck.org.uk/codecheck/reference/generate_cert_opengraph.md)
and add their citation metadata, see
[`generate_cert_citation_meta`](http://codecheck.org.uk/codecheck/reference/generate_cert_citation_meta.md).

## Usage

``` r
register_page_header_data(title = NULL, url = NULL, description = NULL)
```

## Arguments

- title:

  The page title, \`NULL\` for the register's

- url:

  The page address, \`NULL\` for the register's

- description:

  The page description, \`NULL\` for the generic one

## Value

Named list of template values
