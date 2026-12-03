# Read the register and check that it lists some certificates

Read the register and check that it lists some certificates

## Usage

``` r
register_with_certificates(register, certificates)
```

## Arguments

- register:

  the register as a data frame, or the path of \`register.csv\`

- certificates:

  certificate identifiers that must be in it

## Value

The register as a data frame; an error naming the certificates it does
not list.
