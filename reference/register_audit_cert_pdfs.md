# Check the certificate PDFs in the register against their source

A one-off check for a local working copy of the register, not part of a
render: it downloads the certificate of every selected certificate again
from the \`report\` its \`codecheck.yml\` names and compares it with the
PDF in \`docs/certs/\<ID\>/\`. Where they are the same file, it writes
the record of the PDF's source (\`cert-source.json\`) that later renders
compare the \`report\` with. Where they differ, it changes nothing and
lists the certificate, so the PDF can be looked at and replaced with
\[register_render_cert()\].

## Usage

``` r
register_audit_cert_pdfs(
  certificates = NULL,
  register = "register.csv",
  certs_dir = "docs/certs",
  config = system.file("extdata", "config.R", package = "codecheck")
)
```

## Arguments

- certificates:

  certificate identifiers to check; \`NULL\` for all in the register

- register:

  a \`data.frame\` of the register, or the path of the register CSV file

- certs_dir:

  the directory of the rendered certificates

- config:

  configuration files to source, see \[register_render()\]

## Value

A \`data.frame\` with one row per checked certificate and the columns
\`certificate\`, \`report\` and \`status\`: \`"recorded"\` (same file,
record written), \`"differs"\` (the PDF is not what the report holds
now), \`"failed"\` (no download) or \`"skipped"\`.

## Details

Certificates without a PDF, and those that already have a record, are
skipped.

## Author

Daniel Nuest
