# Where the bundled rules came from

The rule files are copied into this package from the register repository
by \[update_codecheck_rules()\], which records what it fetched. Without
that record a bundled copy is an undated snapshot, and a rule that
changed in the register cannot be told apart from one that never did.

## Usage

``` r
codecheck_rules_provenance()
```

## Value

A data frame with one row per bundled rule file and the columns
\`file\`, \`spec_version\`, \`rules\` (how many the file holds),
\`commit\` (the register commit the file was taken from),
\`commit_date\`, \`retrieved\` (when \[update_codecheck_rules()\] ran),
\`source\`, \`via\` and \`md5\`. \`commit\` and \`commit_date\` are
\`NA\` when the register's history was not reachable at the time.
\`via\` says whether the files were downloaded or taken from a local
register checkout.

## See also

\[codecheck_rules()\], \[update_codecheck_rules()\]

## Examples

``` r
codecheck_rules_provenance()
#>            file spec_version rules                                   commit
#> 1 rules-2.0.yml          2.0    68 ef2ca45471e8eed722473898721a4c91444688c4
#> 2 rules-1.0.yml          1.0    61 ef2ca45471e8eed722473898721a4c91444688c4
#>                commit_date                retrieved
#> 1 2026-12-16T09:36:44+0000 2026-12-16T15:33:10+0100
#> 2 2026-12-16T09:36:44+0000 2026-12-16T15:33:10+0100
#>                                                            source
#> 1 https://raw.githubusercontent.com/codecheckers/register/master/
#> 2 https://raw.githubusercontent.com/codecheckers/register/master/
#>                       via                              md5
#> 1 local register checkout 9f9184c48c3b3f20f7fec62b1b7034f0
#> 2 local register checkout 73488aa72a3e6b4cf83baa69e848c871
```
