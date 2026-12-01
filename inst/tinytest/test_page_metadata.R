# The language, browser tab title and link preview of the register pages
# (codecheckers/register#225).

library(codecheck)
source(system.file("extdata", "config.R", package = "codecheck"))

root <- "https://codecheck.org.uk/register/"

# --- the address of a page --------------------------------------------------

expect_equal(codecheck:::register_page_url("docs/"), root)
expect_equal(codecheck:::register_page_url("docs/venues/journals/gigascience/"),
             paste0(root, "venues/journals/gigascience/"))
# a DOI has folders of its own, and may contain characters to encode
expect_equal(codecheck:::register_page_url("/srv/docs/register/docs/works/10.1002/(sici)1:2/"),
             paste0(root, "works/10.1002/%28sici%291%3A2/"))
expect_equal(codecheck:::register_page_url("./docs//venues/communities/in press"),
             paste0(root, "venues/communities/in%20press/"))
# a "%" in a folder name is literal text
expect_equal(codecheck:::register_page_url("docs/works/a%3cb#c"),
             paste0(root, "works/a%253cb%23c/"))
# a folder outside of "docs" must not end up in a public address
expect_equal(codecheck:::register_page_url(tempfile()), root)

# --- the link preview -------------------------------------------------------

header <- codecheck:::register_page_header_data()
expect_equal(header$og_title, "CODECHECK Register")
expect_equal(header$og_url, root)
header <- codecheck:::register_page_header_data(title = "CODECHECKs of <i>R</i> & \"S\"")
expect_equal(header$og_title, "CODECHECKs of R &amp; &quot;S&quot;")

# only formatting tags are markup; a reference is left for the browser
expect_equal(codecheck:::plain_page_title("<I>R</I> of <mml:mi>x</mml:mi> <span class=\"a\">y</span>"),
             "R of x y")
expect_equal(codecheck:::plain_page_title("p<n and q>0 <both>"), "p<n and q>0 <both>")
expect_equal(codecheck:::escape_page_title("A&nbsp;B &#x2019; & C&D; < 'e'"),
             "A&nbsp;B &#x2019; &amp; C&D; &lt; &#39;e&#39;")

# --- the rendered page ------------------------------------------------------

docs <- file.path(tempfile("codecheck_metadata"), "docs")
render <- function(title, description = NULL) {
  path <- codecheck:::render_content_page(file.path(docs, "some page"), "statistics",
                                          title, "<p>Content</p>", description = description)
  paste(readLines(path, encoding = "UTF-8"), collapse = "\n")
}
tab_title <- function(page) regmatches(page, regexpr("<title>[^<]*</title>", page))
preview <- function(page, property) {
  sub('.*content="([^"]*)".*', "\\1",
      regmatches(page, regexpr(paste0('<meta property="og:', property, '" content="[^"]*"'), page)))
}

if (rmarkdown::pandoc_available()) {
  page <- render("Statistics: a \"test\"", description = "About the test.")
  expect_true(grepl('<html lang="en"', page, fixed = TRUE))
  expect_equal(tab_title(page),
               "<title>Statistics: a &quot;test&quot; - CODECHECK Register</title>")
  expect_equal(preview(page, "title"), "Statistics: a &quot;test&quot;")
  expect_equal(preview(page, "url"), paste0(root, "some%20page/"))
  expect_equal(preview(page, "description"), "About the test.")

  # what Pandoc would read as maths, a link or emphasis stays text
  page <- render("[1] $x$ \\[y] *z* https://x.org/a_b &amp; <i>R</i> N\u00fcst `$(no)`")
  expect_equal(tab_title(page),
               "<title>[1] $x$ \\[y] *z* https://x.org/a_b &amp; R N&#252;st `$(no)` - CODECHECK Register</title>")
  # a reference in the title is not escaped a second time
  expect_true(grepl("b &amp; R", preview(page, "title"), fixed = TRUE))
  expect_true(grepl("CODECHECK is a process", preview(page, "description"), fixed = TRUE))

  # the home page is named after the site already
  expect_equal(tab_title(render("CODECHECK Register")), "<title>CODECHECK Register</title>")
}
unlink(dirname(docs), recursive = TRUE)

# --- the Pandoc settings ----------------------------------------------------

# pages without a title get the language only; a certificate page also names
# the register after its title
dir <- tempfile("codecheck_yml")
dir.create(dir)
settings <- yaml::read_yaml(codecheck:::generate_html_document_yml(dir))
expect_equal(settings$html_document$pandoc_args, c("--variable", "lang=en"))
settings <- yaml::read_yaml(codecheck:::generate_html_document_yml(
  dir, page_title = paste(CONFIG$MD_TITLES[["certs"]], "2020-018")))
expect_equal(settings$html_document$pandoc_args[3:4],
             c("--variable", "pagetitle=CODECHECK Certificate 2020-018 - CODECHECK Register"))
unlink(dir, recursive = TRUE)
