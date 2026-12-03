# Fetch a codecheck.yml, trying a repository that failed only once per render

Within a render, a repository whose fetch failed (after the attempts of
[`codecheck_max_attempts`](http://codecheck.org.uk/codecheck/reference/codecheck_max_attempts.md))
is not asked again: the error is raised again, as it was. Outside a
render nothing is remembered, so a console session can try again once a
service has recovered. The next render starts afresh. The workers of a
render on a cluster (Windows) start with nothing remembered, and ask
once each; forked workers inherit what the render learned before them,
which is every repository, see
[`preprocess_register`](http://codecheck.org.uk/codecheck/reference/preprocess_register.md).

## Usage

``` r
get_codecheck_yml_once(x)
```

## Arguments

- x:

  the repository specification

## Value

the parsed codecheck.yml; an error if the fetch failed
