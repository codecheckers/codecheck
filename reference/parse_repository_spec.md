# Parse the repository specification in the column "Repo" in the register CSV file

Based roughly on
\[\`remotes::parse_one_extra\`\](https://github.com/r-lib/remotes/blob/master/R/deps.R#L519)

## Usage

``` r
parse_repository_spec(x)
```

## Arguments

- x:

  the repository specification to parse

## Value

a named character vector with the items \`type\`, \`repo\` (as written),
and its parts \`project\` and \`path\` (\`""\` without a directory)

## Details

Supported variants:

\- \`osf::ABC12\` - \`github::codecheckers/Piccolo-2020\` -
\`gitlab::cdchck/Piccolo-2020\` -
\`github::reproducible-agile/reviews-2025\|reports/08\`, with the
directory of the \`codecheck.yml\`

## Author

Daniel Nuest
