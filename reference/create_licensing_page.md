# Generate the licensing page of the register

Lists the register's own licences and every source in
\`CONFIG\$DATA_SOURCES\`, each under an anchor named after it. Must run
while \`CONFIG\` is loaded, i.e. within \[register_render()\].

## Usage

``` r
create_licensing_page(output_dir = "docs")
```

## Arguments

- output_dir:

  The register's "docs" folder (default: "docs"). The page links to the
  libraries in its \`libs/\`, which a full HTML render creates, and
  finds them by the folder's name.

## Value

Invisibly returns the path of the page
