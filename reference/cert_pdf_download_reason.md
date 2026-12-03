# Why a certificate PDF has to be downloaded, if it does

A PDF is downloaded when there is none yet, or when the \`report\` it
was downloaded from differs from the one the certificate's
\`codecheck.yml\` names now. A PDF without a record of its source is
kept: it predates the records, and \[register_audit_cert_pdfs()\] is the
way to check it and write one.

## Usage

``` r
cert_pdf_download_reason(cert_dir, report_link)
```

## Arguments

- cert_dir:

  the certificate's directory

- report_link:

  the \`report\` of the certificate's \`codecheck.yml\`

## Value

\`NULL\` if the PDF in \`cert_dir\` is current, otherwise a sentence
saying why it has to be downloaded.
