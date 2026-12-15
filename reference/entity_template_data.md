# The values the label and description templates of the model can use

Mustache addresses a key by name and cannot express a space, so every
column is also offered under an underscored alias: "Certificate ID" is
\`Certificate_ID\` in the model's templates. \`Publication\` is the
venue of a check for a journal or a conference; a community or an
institution does not publish the checked work, so it is absent for
those.

## Usage

``` r
entity_template_data(row)
```

## Arguments

- row:

  the register row

## Value

a named list
