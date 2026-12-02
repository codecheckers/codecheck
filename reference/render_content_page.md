# Render a page of the register that has its own content

For pages that are neither a register table nor a list, such as the
statistics and the licensing page: they get the header, navigation,
breadcrumb, footer, page template and Pandoc setup of the overview
pages.

## Usage

``` r
render_content_page(
  output_dir,
  page_id,
  title,
  content_html,
  subtitle = "",
  json_href = NULL,
  description = NULL
)
```

## Arguments

- output_dir:

  The folder of the page, one level below the "docs" folder

- page_id:

  The page's name for the navigation and the breadcrumb

- title:

  The page title

- content_html:

  The content, passed to Pandoc as Markdown

- subtitle:

  Optional subtitle

- json_href:

  Optional link to a JSON export of the page

- description:

  The description for link previews, \`NULL\` for the generic one

## Value

The path of the rendered page
