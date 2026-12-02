# Dynamically generates a html_document.yml with the full paths to the index header, prefix and postfix.html files.

Dynamically generates a html_document.yml with the full paths to the
index header, prefix and postfix.html files.

## Usage

``` r
generate_html_document_yml(output_dir, md_extensions = NULL, page_title = NULL)
```

## Arguments

- output_dir:

  The output directory where the html_document needs to be saved.

- md_extensions:

  Optional Pandoc Markdown extensions for the page, e.g. "-raw_tex".

- page_title:

  The page's title, for the browser tab. With \`NULL\` the tab shows the
  title of the Markdown file, as on certificate pages.

## Value

The absolute path of the file, invisibly: \`rmarkdown::render()\` reads
a relative one from within the input's folder.
