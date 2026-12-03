# Live services may be down while the tests run; whether that fails a render
# is tested in test_lookup_failures.R and Test 6b of test_register_edge_cases.R
options(codecheck.fail_on_outages = FALSE)

tinytest::using(ttdo)

test_path <- "register/short.csv"
test_register <- read.csv(test_path)
venues_path <- "register/venues.csv"

register_render(register = test_register, filter_by = c(), outputs = c("html"),
                config = c(system.file("extdata", "config.R", package = "codecheck"),
                           "config/render_html.R"),
                venues_file = venues_path
                )

# file generation ----
expect_true(file.exists(file.path("docs/index.html")))
expect_true(file.exists(file.path("docs/certs/2024-017/index.html")))
expect_false(file.exists(file.path("docs/certs/2024-017/cert.pdf")))
expect_false(file.exists(file.path("docs/certs/2024-017/cert_20.png")))

expect_true(file.exists(file.path("docs/certs/2021-010/index.html")))
expect_true(file.exists(file.path("docs/certs/2022-018/index.html")))

# citation metadata of certificate pages (register#52) ----
# The Highwire tags Google Scholar indexes and Zotero reads. Asserted
# structurally rather than by value: the record title comes from Zenodo and is
# not this test's to pin down.

cert_head <- xml2::read_html("docs/certs/2024-017/index.html")
meta_content <- function(doc, name) {
  xml2::xml_attr(xml2::xml_find_all(doc, paste0("//meta[@name='", name, "']")), "content")
}
property_content <- function(doc, property) {
  xml2::xml_attr(xml2::xml_find_all(doc, paste0("//meta[@property='", property, "']")), "content")
}

# the three tags without which Google Scholar ignores the page entirely
expect_true(length(meta_content(cert_head, "citation_title")) == 1)
expect_true(length(meta_content(cert_head, "citation_author")) >= 1)
expect_true(length(meta_content(cert_head, "citation_publication_date")) == 1)

# what makes Zotero read the page as a report rather than a web page
expect_equal(meta_content(cert_head, "citation_technical_report_institution"),
             "CODECHECK Initiative")
expect_equal(meta_content(cert_head, "citation_technical_report_number"), "2024-017")

# this certificate has no PDF next to it, so none may be advertised
expect_equal(length(meta_content(cert_head, "citation_pdf_url")), 0L)

# the page describes the certificate, not the register
expect_equal(property_content(cert_head, "og:url"),
             "https://codecheck.org.uk/register/certs/2024-017/")
expect_true(grepl("2024-017", property_content(cert_head, "og:title"), fixed = TRUE))

# register pages are unchanged by the shared header template gaining those slots
index_head <- xml2::read_html("docs/index.html")
expect_equal(property_content(index_head, "og:title"), "CODECHECK Register")
expect_equal(property_content(index_head, "og:url"), "https://codecheck.org.uk/register/")
expect_equal(length(meta_content(index_head, "citation_title")), 0L,
             info = "citation metadata belongs on certificate pages only")

# whisker treats "" as true, so the optional blocks are switched on explicit
# flags: a page with no og:image must emit no og:image tag at all, and a page
# with no Schema.org metadata of its own must fall back to the generic website
# JSON-LD rather than an empty <script>
expect_equal(length(property_content(index_head, "og:image")), 0L,
             info = "no empty og:image on pages without a preview image")

index_jsonld <- xml2::xml_text(xml2::xml_find_all(index_head, "//script[@type='application/ld+json']"))
expect_true(all(nzchar(trimws(index_jsonld))),
            info = "no empty ld+json script; the generic website metadata is used")
expect_true(any(grepl("WebSite", index_jsonld, fixed = TRUE)))

cert_jsonld <- xml2::xml_text(xml2::xml_find_all(cert_head, "//script[@type='application/ld+json']"))
expect_true(any(grepl("\"@type\": \"Review\"", cert_jsonld)),
            info = "the certificate page carries its own Review metadata")

# sortable table headers (click-to-sort via stupidtable.js) ----

th_data_sort <- function(doc, header_text) {
  xml2::xml_attr(
    xml2::xml_find_all(doc, paste0("//table/thead//th[normalize-space(text())='", header_text, "']")),
    "data-sort"
  )
}

expect_equal(th_data_sort(index_head, "Certificate"), "string")
expect_equal(th_data_sort(index_head, "Venue"), "string")
expect_equal(th_data_sort(index_head, "Type"), "string")
expect_equal(th_data_sort(index_head, "Check date"), "string")
expect_true(is.na(th_data_sort(index_head, "Report")),
            info = "Report holds a link, not a sortable value")
expect_true(is.na(th_data_sort(index_head, "Work title")),
            info = "Work title holds a link, not a sortable value")

postfix_scripts <- xml2::xml_attr(xml2::xml_find_all(index_head, "//script"), "src")
expect_true(any(grepl("stupidtable.min.js", postfix_scripts, fixed = TRUE)))
expect_true(any(grepl("table-sort-init.js", postfix_scripts, fixed = TRUE)))

# the shipped initialiser keeps the sort state of each table in the URL
# ("?sort=-check-date"), so a sorted view can be linked and bookmarked
table_sort_init <- paste(
  readLines(system.file("extdata", "js", "table-sort-init.js", package = "codecheck")),
  collapse = "\n"
)
expect_true(grepl("URLSearchParams", table_sort_init, fixed = TRUE),
            info = "the sort state is read from the query string")
expect_true(grepl("replaceState", table_sort_init, fixed = TRUE),
            info = "sorting updates the URL without adding a history entry")

# lower-priority columns are marked for hiding on small screens ----
# The class is what codecheck-register.css hides below 768px; the columns stay
# in the markup (and in the JSON/CSV/Markdown exports) either way.
th_class <- function(doc, header_text) {
  xml2::xml_attr(
    xml2::xml_find_all(doc, paste0("//table/thead//th[normalize-space(text())='", header_text, "']")),
    "class"
  )
}

expect_true(grepl("low-priority", th_class(index_head, "Report"), fixed = TRUE))
expect_true(grepl("low-priority", th_class(index_head, "Type"), fixed = TRUE))
expect_true(is.na(th_class(index_head, "Certificate")),
            info = "the identifying column is never hidden")
expect_true(is.na(th_class(index_head, "Check date")))

# the marked column's body cells carry it too, or the column would lose its
# header but keep its data
report_cells <- xml2::xml_find_all(
  index_head, "//table/tbody/tr[1]/td[contains(@class, 'low-priority')]"
)
expect_equal(length(report_cells), 2L,
             info = "Report and Type are hidden in the body rows as well")

expect_equal(
  length(xml2::xml_find_all(index_head, "//p[@class='hidden-columns-note']")),
  1L,
  info = "one note per table with hidden columns"
)

# a second pass over the same file changes nothing, so a re-render of a single
# page cannot accumulate classes or notes
index_before <- readLines("docs/index.html", warn = FALSE)
codecheck:::add_column_priority_classes("docs/index.html")
expect_equal(readLines("docs/index.html", warn = FALSE), index_before,
             info = "add_column_priority_classes() is idempotent")

# TODO ----

# clean up
expect_equal(unlink("docs", recursive = TRUE), 0)

# "Work title" is unsortable in the register tables but stays sortable in the
# works overview, which has a header of the same name ----
th_file <- tempfile(fileext = ".html")
writeLines("<table><tr><th>Report</th><th>Work title</th></tr></table>", th_file)
codecheck:::add_sortable_th_attributes(th_file)
expect_false(grepl('data-sort[^>]*>Work title', paste(readLines(th_file), collapse = "")),
             info = "Work title is unsortable in the register tables")
writeLines("<table><tr><th>Report</th><th>Work title</th></tr></table>", th_file)
codecheck:::add_sortable_th_attributes(th_file, filter = "works")
expect_true(grepl('data-sort="string">Work title', paste(readLines(th_file), collapse = ""), fixed = TRUE),
            info = "Work title stays sortable in the works overview")
