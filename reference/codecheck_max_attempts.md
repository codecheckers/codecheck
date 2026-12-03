# How often a request is tried before it counts as failed

The default of 4 attempts, with a wait that doubles between them, is
kept for the requests of
[`codecheck_GET_retry`](http://codecheck.org.uk/codecheck/reference/codecheck_GET_retry.md)
and of the OSF requests that fetch a codecheck.yml. Set
`options(codecheck.max_attempts = 2)` to give a service that is down
less time, or a larger number to wait longer for one. A render checks
the option when it starts.

## Usage

``` r
codecheck_max_attempts()
```

## Value

the number of attempts, at least 1
