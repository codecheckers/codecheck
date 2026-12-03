# Have the next render download a certificate PDF again

Marks the record of the PDF's source instead of deleting the PDF, so the
PDF stays on its page if that download fails.

## Usage

``` r
request_cert_pdf_refresh(cert_dir)
```

## Arguments

- cert_dir:

  the certificate's directory

## Value

The path of the record, invisibly, or \`NULL\` if there is no PDF.
