# Warn about a certificate identifier that is not reserved

An identifier written into \`codecheck.yml\` before it is reserved may
be given to another check. It is reserved when \`register.csv\` has a
row for it, or when it is in the title of an issue of
codecheckers/register that is labelled \`id assigned\`, also within the
range of a group of checks. The certificate templates call this function
at every render.

## Usage

``` r
warn_unreserved_certificate(yml_file = "codecheck.yml", metadata = NULL)
```

## Arguments

- yml_file:

  Path to the codecheck.yml file (defaults to "./codecheck.yml")

- metadata:

  Optional metadata list. If NULL (default), loads from yml_file.

## Value

Invisibly, \`TRUE\` if the identifier is reserved, \`FALSE\` if it is
not, and \`NA\` if there is none to look up or the register could not be
read.

## Details

An identifier that was given to another check counts as reserved, so a
message names the register row or the issue that holds it, for the
codechecker to compare with their own.
\[validate_codecheck_yml_rules()\] with the argument \`issue\` compares
it with the one the check's own issue reserves.

It never stops. When the register or its issues cannot be read, e.g.
offline, it says nothing. Nothing is looked up for a missing or a
placeholder identifier, see \[is_placeholder_certificate()\].

## See also

\[validate_codecheck_yml_rules()\],
\[validate_certificate_github_issue()\]

## Author

Daniel Nuest

## Examples

``` r
if (FALSE) { # \dontrun{
warn_unreserved_certificate()
} # }
```
