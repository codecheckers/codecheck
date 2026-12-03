# Record where a certificate PDF came from

Record where a certificate PDF came from

## Usage

``` r
write_cert_source(cert_dir, report_link, download_url)
```

## Arguments

- cert_dir:

  the certificate's directory, holding \`cert.pdf\`

- report_link:

  the \`report\` of the certificate's \`codecheck.yml\`

- download_url:

  the URL the PDF was downloaded from

## Value

The path of the record, invisibly.
