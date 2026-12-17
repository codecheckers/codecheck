# Validate the register against the CODECHECK rules

Runs the rules about the register as a whole, rather than about one
\`codecheck.yml\`: that certificate identifiers continue their year's
sequence (\`CC-REG-002\`), that every \`Type\` is one of the four venue
types (\`CC-REG-004\`), that every \`Venue\` is listed in \`venues.csv\`
(\`CC-REG-005\`), that every \`Issue\` number is an issue of
codecheckers/register (\`CC-REG-006\`) whose title carries the
certificate identifier (\`CC-REG-007\`) and whose labels name the row's
\`Type\` and \`Venue\` (\`CC-REG-008\`), and that every GitHub or GitLab
repository is in the \`codecheckers\` organisation, the \`cdchck\` group
(the setting \`CONFIG\$CODECHECK_ORGANISATIONS\`) or an organisation
that the \`organisations\` column of \`venues.csv\` lists for the row's
\`Venue\` (\`CC-REG-009\`). Severities come from the rule file, as for
\[validate_codecheck_yml_rules()\]. \[register_check()\] runs this
first.

## Usage

``` r
validate_register_rules(
  register = "register.csv",
  venues_file = "venues.csv",
  spec_version = codecheck_spec_versions()[1],
  strict = FALSE,
  stop_on_error = TRUE,
  quiet = FALSE,
  get_issues = register_github_issues
)
```

## Arguments

- register:

  The register as a data frame, or a path to \`register.csv\`.

- venues_file:

  Path to \`venues.csv\`. When it does not exist, \`CC-REG-005\` is
  skipped, and so is \`CC-REG-009\` if a repository is outside
  \`codecheckers\` and \`cdchck\`.

- spec_version:

  Specification version whose rule file gives the severities, defaulting
  to the newest.

- strict:

  Escalate warnings to errors. It never works the other way: an error
  stays an error.

- stop_on_error:

  Stop with an error when any rule failed at severity \`error\`. Set to
  \`FALSE\` to get the results back for reporting.

- quiet:

  Do not print the per-rule report.

- get_issues:

  Function of no arguments returning the register repository's issues as
  a data frame of \`number\` and \`title\`, and optionally a list column
  \`labels\` of label names, called once, and only when the register has
  an \`Issue\` number; when it fails, \`CC-REG-006\` to \`CC-REG-008\`
  are skipped, and without \`labels\` \`CC-REG-008\` is. Injectable for
  testing.

## Value

Invisibly, a data frame with one row per rule, see
\[validate_codecheck_yml_rules()\].

## See also

\[register_check()\], \[codecheck_rules()\]

## Examples

``` r
if (FALSE) { # \dontrun{
validate_register_rules("register.csv", venues_file = "venues.csv")
} # }
```
