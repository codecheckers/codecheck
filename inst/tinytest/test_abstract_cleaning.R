# Abstracts are kept as plain text and escaped wherever a page shows them:
# Crossref sends JATS XML, and no markup in an abstract may reach a page as HTML.

tinytest::using(ttdo)

config_path <- system.file("extdata", "config.R", package = "codecheck")
if (config_path == "" || !file.exists(config_path)) {
  exit_file("Package not installed properly")
}
source(config_path)
source("mocks.R")

plain <- codecheck:::abstract_plain_text

# the shape Crossref delivers, as stored for 2020-001
jats <- paste0(
  "<jats:title>Abstract</jats:title>\n                  <jats:sec>\n",
  "                    <jats:title>Background</jats:title>\n",
  "                    <jats:p>Classification algorithms assign observations.</jats:p>\n",
  "                  </jats:sec>\n                  <jats:sec>\n",
  "                    <jats:title>Results</jats:title>\n",
  "                    <jats:p>We measured CO<jats:sub>2</jats:sub> <jats:italic>in silico</jats:italic>.</jats:p>\n",
  "                  </jats:sec>")
expect_equal(plain(jats),
             "Background Classification algorithms assign observations. Results We measured CO2 in silico.",
             info = "JATS: the leading Abstract heading goes, sections and paragraphs become text")

# markup that must not reach a page
expect_equal(plain("Before<script>alert('x')</script> after"), "Before after",
             info = "the content of a script element goes")
expect_equal(plain('Text <img src=x onerror="alert(1)">more'), "Text more",
             info = "a tag and its attributes go")
expect_equal(plain("<style>p { color: red }</style>Text<!-- a comment -->"), "Text")
expect_equal(plain("<p>One</p><p>Two</p>"), "One Two", info = "block elements keep a gap")

# text that only looks like markup stays
expect_equal(plain("p < 0.05 and q > 1"), "p < 0.05 and q > 1", info = "a lone < is text")
expect_equal(plain("significant when n<N and N>m holds"), "significant when n<N and N>m holds",
             info = "a < before a word that is no known element is text")
expect_equal(plain("results.</jats:p><jats:sub-article>Reviewer"), "results. Reviewer",
             info = "an element that only starts with an inline name keeps its gap")
expect_equal(plain("Tom &amp; Jerry &lt;3 &#x2082; &#8212; &ndash; &eacute; &nbsp;x"),
             "Tom & Jerry <3 ₂ — – é x",
             info = "numeric and named entities are decoded")
expect_equal(plain("&amp;lt;b&amp;gt; &bogus;"), "&lt;b&gt; &bogus;",
             info = "one pass of decoding; an unknown entity stays")
expect_equal(plain("A formula $\\alpha + \\beta$ stays"), "A formula $\\alpha + \\beta$ stays",
             info = "backslashes, e.g. of LaTeX maths, are kept")
expect_equal(plain("An abstract that\n   spans  lines."), "An abstract that spans lines.")
expect_equal(plain(plain(jats)), plain(jats), info = "a cleaned JATS abstract is plain text")
expect_null(plain(NULL))
expect_true(is.na(plain(NA_character_)))

# cleaned once, where the abstract enters a render: get_abstract() cleans what
# the lookup cache holds, which may be from before abstracts were cleaned
delivered <- list(source = "Crossref",
                  text = "<jats:p>Hello <script>alert(1)</script>&lt;b&gt;bold&lt;/b&gt; $\\alpha$</jats:p>")
with_mocked_codecheck(list(cached_lookup = function(...) delivered), {
  harvested <- codecheck:::get_abstract("github::x/y")
})
expect_equal(harvested$text, "Hello <b>bold</b> $\\alpha$",
             info = "the escaped tags of the delivered abstract are its text, not markup")
expect_equal(harvested$format, "text", info = "a cleaned abstract is marked")
expect_identical(codecheck:::clean_abstract(harvested), harvested,
                 info = "a marked abstract is not cleaned again, which would strip <b>")
# the mark goes into the certificate's index.json with the text
certs_dir <- tempfile("certs")
dir.create(file.path(certs_dir, "2020-001"), recursive = TRUE)
original_certs_dir <- CONFIG$CERTS_DIR[["cert"]]
CONFIG$CERTS_DIR[["cert"]] <- certs_dir
with_mocked_codecheck(list(get_codecheck_yml = function(...) list(
  certificate = "2020-001", report = "https://doi.org/10.5281/zenodo.1",
  paper = list(title = "T", reference = "https://doi.org/10.1/x", authors = list()))), {
  codecheck:::generate_cert_json("2020-001", "github::x/y", "journal", "V",
                                 openalex_id = NA_character_, abstract_data = harvested,
                                 cert_title = "CODECHECK certificate 2020-001")
})
stored_json <- jsonlite::read_json(file.path(certs_dir, "2020-001", "index.json"))
expect_equal(stored_json$paper$abstract$format, "text", info = "index.json keeps the mark")
expect_equal(stored_json$paper$abstract$text, "Hello <b>bold</b> $\\alpha$")
CONFIG$CERTS_DIR[["cert"]] <- original_certs_dir

# ... and every page only escapes it: that text is shown, neither rendered as
# markup nor stripped by a second cleaning
template <- c("$abstract_source$", "$abstract_content$")
page <- paste(codecheck:::add_abstract("unused", template, abstract_data = harvested), collapse = "\n")
expect_false(grepl("<script", page, fixed = TRUE), info = "certificate page: no script element")
expect_false(grepl("<b>", page, fixed = TRUE), info = "certificate page: no markup from the text")
expect_true(grepl("Hello &lt;b&gt;bold&lt;/b&gt; $\\alpha$", page, fixed = TRUE),
            info = "certificate page: the text, escaped, with its backslash")

# the work page reads the abstract back from the certificate's index.json,
# written as plain text earlier in the same render
work_rows <- data.frame(Certificate = "2020-001", Work = "10.5555/w", `Referenced as` = "Reference",
                        Repository = NA_character_, check.names = FALSE, stringsAsFactors = FALSE)
with_mocked_codecheck(list(get_reference_type = function(...) list(type = NA, agency = NA),
                           get_codecheck_yml_or_null = function(...) NULL,
                           wikidata_id_for = function(...) NULL,
                           read_previous_cert_field = function(...) harvested), {
  panel <- codecheck:::generate_work_metadata_html(
    list(name = "10.5555/w", output_dir = "docs/works/10.5555/w/", for_html_file = TRUE), work_rows)
})
expect_true(grepl('id="work-abstract"', panel, fixed = TRUE))
expect_false(grepl("<b>", panel, fixed = TRUE), info = "work page: no markup from the text")
expect_true(grepl("Hello &lt;b&gt;bold&lt;/b&gt; $\\alpha$", panel, fixed = TRUE),
            info = "work page: the text, escaped, with its backslash")

# an index.json this render did not rewrite, from before abstracts were
# cleaned, holds the abstract as delivered and unmarked: it is cleaned here
with_mocked_codecheck(list(get_reference_type = function(...) list(type = NA, agency = NA),
                           get_codecheck_yml_or_null = function(...) NULL,
                           wikidata_id_for = function(...) NULL,
                           read_previous_cert_field = function(...) delivered), {
  panel_old <- codecheck:::generate_work_metadata_html(
    list(name = "10.5555/w", output_dir = "docs/works/10.5555/w/", for_html_file = TRUE), work_rows)
})
expect_false(grepl("jats", panel_old, fixed = TRUE), info = "work page: an old stored abstract loses its JATS")
expect_false(grepl("script", panel_old, fixed = TRUE), info = "work page: and its script")
expect_true(grepl("Hello &lt;b&gt;bold&lt;/b&gt;", panel_old, fixed = TRUE))
