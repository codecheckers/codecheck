# Make sure a certificate has a current PDF and page images

Downloads the certificate PDF when \[cert_pdf_download_reason()\] says
so, or always with \`force_download\`, and converts it to page images. A
download that fails leaves the PDF that was there untouched (see
\[download_cert_pdf()\]), and showing it is better than showing none
while an archive is down; its source record is unchanged too, so the
next render tries again.

## Usage

``` r
ensure_cert_pdf(cert_id, report_link, force_download = FALSE)
```

## Arguments

- cert_id:

  the certificate identifier

- report_link:

  the \`report\` of the certificate's \`codecheck.yml\`

- force_download:

  download even when the PDF is current

## Value

A list with \`status\` (1 if there is a PDF to show, else 0),
\`downloaded\` (whether a download was attempted) and \`conversion\`
(the result of \[convert_cert_pdf_to_png()\] for a new PDF, else
\`NULL\`).
