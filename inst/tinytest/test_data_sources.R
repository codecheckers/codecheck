# The licensing page, the scales icon linking to it, and the credit of the
# abstract with the paper's licence (codecheckers/register#225).

library(codecheck)
source(system.file("extdata", "config.R", package = "codecheck"))

# --- sources ----------------------------------------------------------------

required <- c("name", "url", "used_for", "license", "terms_url", "note")
for (id in names(CONFIG$DATA_SOURCES)) {
  expect_true(all(required %in% names(CONFIG$DATA_SOURCES[[id]])), info = id)
}

# --- the licence of a paper -------------------------------------------------

message <- list(license = list(
  list(`content-version` = "tdm", URL = "https://www.elsevier.com/tdm/userlicense/1.0/"),
  list(`content-version` = "am", URL = "http://creativecommons.org/licenses/by-nc-nd/4.0/"),
  list(`content-version` = "vor", URL = "http://creativecommons.org/licenses/by/4.0/")
))
expect_equal(codecheck:::crossref_license(message),
             list(name = "CC BY 4.0", url = "https://creativecommons.org/licenses/by/4.0/"))
# publisher and text mining terms say nothing about reusing the abstract
expect_null(codecheck:::crossref_license(list(license = message$license[1])))
expect_null(codecheck:::crossref_license(list()))
name_of <- function(url, version = NULL) {
  entry <- list(URL = url)
  entry$`content-version` <- version
  codecheck:::crossref_license(list(license = list(entry)))$name
}
expect_equal(name_of("https://creativecommons.org/publicdomain/zero/1.0/"), "CC0 1.0")
expect_equal(name_of("http://creativecommons.org/licenses/by/3.0/igo/", "vor"), "CC BY 3.0 IGO")
expect_equal(name_of("https://creativecommons.org/licenses/by-sa/4.0/legalcode"), "CC BY-SA 4.0")
expect_null(name_of("https://creativecommons.org/licenses/"))
expect_equal(name_of("http://www.creativecommons.org/licenses/by/4.0/"), "CC BY 4.0")
later <- list(URL = "https://creativecommons.org/licenses/by/4.0/",
              start = list(`date-time` = paste0(Sys.Date() + 30, "T00:00:00Z")))
expect_null(codecheck:::crossref_license(list(license = list(later))))
# the licence of an accepted manuscript is not that of the paper
expect_null(name_of("https://creativecommons.org/licenses/by-nc-nd/4.0/", "am"))

work <- list(primary_location = list(license = "cc-by-nc-sa",
                                    license_id = "https://openalex.org/licenses/cc-by-nc-sa"))
expect_equal(codecheck:::openalex_license(work),
             list(name = "CC BY-NC-SA", url = "https://openalex.org/licenses/cc-by-nc-sa"))
expect_null(codecheck:::openalex_license(
  list(primary_location = list(license = "publisher-specific-oa"))))
expect_null(codecheck:::openalex_license(NULL))
# OpenAlex answers for a preprint with the article it was merged into
merged <- c(work, list(doi = "https://doi.org/10.1371/journal.pone.1"))
expect_null(codecheck:::openalex_license(merged, "https://doi.org/10.48550/arxiv.1"))
expect_equal(codecheck:::openalex_license(merged, "https://doi.org/10.1371/JOURNAL.PONE.1")$name,
             "CC BY-NC-SA")

# --- a Crossref outage ------------------------------------------------------

fallback <- list(status = "found", cache = FALSE)
kept <- function(lookup, previous) codecheck:::keep_crossref_abstract(lookup, previous)$status
expect_equal(kept(fallback, list(source = "CrossRef")), "failed")
expect_equal(kept(fallback, NULL), "found")
expect_equal(kept(fallback, list(source = "OpenAlex")), "found")
expect_equal(kept(list(status = "found"), list(source = "Crossref")), "found")

# --- the scales icon --------------------------------------------------------

expect_equal(codecheck:::licensing_href("docs"), "licensing/index.html")
expect_equal(codecheck:::licensing_href("docs/venues/journals/gigascience"),
             "../../../licensing/index.html")
link <- codecheck:::license_link_html("CrossRef", codecheck:::cert_licensing_href())
expect_true(grepl('href="../../licensing/index.html#crossref"', link, fixed = TRUE))
expect_true(grepl('aria-label="Licensing of data from Crossref"', link, fixed = TRUE))
expect_error(codecheck:::data_source("nowhere"), "Unknown data source")

# --- the abstract on a certificate page -------------------------------------

template <- "<i>Obtained from $abstract_source$</i> $abstract_content$"
licensed <- codecheck:::add_abstract("unused", template, abstract_data = list(
  source = "OpenAlex", text = "An abstract.",
  license = list(name = "CC BY 4.0", url = "https://creativecommons.org/licenses/by/4.0/")))
expect_true(grepl('<a href="https://openalex.org/">OpenAlex</a>', licensed, fixed = TRUE))
expect_true(grepl("licensing/index.html#openalex", licensed, fixed = TRUE))
expect_true(grepl('Licence of the work: <a href="https://creativecommons.org/licenses/by/4.0/">CC BY 4.0</a>',
                  licensed, fixed = TRUE))
expect_true(grepl("An abstract.", licensed, fixed = TRUE))

# a value cached or rendered before the licence was recorded
old <- codecheck:::add_abstract("unused", template, abstract_data = list(
  source = "CrossRef", text = "An old abstract."))
expect_true(grepl('<a href="https://www.crossref.org/">Crossref</a>', old, fixed = TRUE))
expect_true(grepl("An old abstract.", old, fixed = TRUE))
expect_false(grepl("Licence of the work", old, fixed = TRUE))

# --- machine-readable credit ------------------------------------------------

config_yml <- list(
  certificate = "2025-028",
  paper = list(title = "A paper", authors = list(list(name = "Jane Doe")),
               reference = "https://doi.org/10.1234/example"),
  codechecker = list(list(name = "Alice Checker")),
  check_time = "2025-01-01", report = "https://doi.org/10.5281/zenodo.1")
paper_json_ld <- function(abstract_data) {
  jsonlite::fromJSON(
    codecheck::generate_cert_schema_org("2025-028", config_yml, abstract_data,
                                        openalex_id = NA_character_),
    simplifyVector = FALSE)$itemReviewed
}

paper <- paper_json_ld(list(
  source = "Crossref", text = "An abstract.",
  record_url = "https://api.crossref.org/works/10.1234/example",
  license = list(name = "CC BY 4.0", url = "https://creativecommons.org/licenses/by/4.0/")))
expect_equal(paper$license, "https://creativecommons.org/licenses/by/4.0/")
expect_equal(paper$subjectOf$url, "https://api.crossref.org/works/10.1234/example")
expect_equal(paper$subjectOf$publisher$name, "Crossref")
expect_null(paper$isBasedOn)

review <- jsonlite::fromJSON(
  codecheck::generate_cert_schema_org("2025-028", config_yml, openalex_id = NA_character_),
  simplifyVector = FALSE)
expect_equal(review$mainEntityOfPage$usageInfo,
             "https://codecheck.org.uk/register/licensing/")

paper <- paper_json_ld(list(source = "Crossref", text = "An abstract."))
expect_equal(paper$abstract, "An abstract.")
expect_null(paper$license)
expect_null(paper$subjectOf)

# --- caching ----------------------------------------------------------------

# a usable but incomplete result is not stored, so the next render asks again
asked <- 0
incomplete <- function() {
  asked <<- asked + 1
  list(status = "found", value = "x", cache = FALSE)
}
key <- list("test_data_sources", tempfile())
for (i in 1:2) {
  expect_equal(codecheck:::cached_lookup(key, c("codecheck", "test"), incomplete), "x")
}
expect_equal(asked, 2)

# --- the licensing page -----------------------------------------------------

docs <- file.path(tempfile("codecheck_licensing"), "docs")
page <- paste(readLines(codecheck::create_licensing_page(docs)), collapse = "\n")
for (id in c("register", "third-party", names(CONFIG$DATA_SOURCES))) {
  expect_true(grepl(paste0('id="', id, '"'), page, fixed = TRUE), info = id)
}
expect_true(grepl(CONFIG$LICENSE_REGISTER, page, fixed = TRUE))
expect_false(grepl("{{", page, fixed = TRUE))
expect_true(grepl("Text of these pages", page, fixed = TRUE))
# the layout of the other pages: header and breadcrumb inside the page's column
expect_true(grepl('main-container.*codecheck-navbar.*breadcrumb-container.*id="third-party"', page))
# Bootstrap 5 only (#260): no Bootstrap 3 and a single Bootstrap stylesheet
expect_false(grepl("libs/bootstrap-3", page, fixed = TRUE))
expect_true(grepl("libs/bootstrap[^/]*/bootstrap(\\.min)?\\.css", page))
expect_equal(lengths(regmatches(page, gregexpr("<link[^>]*libs/bootstrap[^>]*\\.css", page))), 1L)
expect_false(grepl("JSON export of list", page, fixed = TRUE))
expect_equal(list.files(file.path(docs, "licensing")), "index.html")
unlink(dirname(docs), recursive = TRUE)

# no menu entry: the footer and the metadata are enough
menu <- codecheck::generate_navigation_header(NA, "..", list())
expect_true(grepl("statistics/index.html", menu, fixed = TRUE))
expect_false(grepl("licensing", menu, ignore.case = TRUE))

# the 404 page, shown at any depth, links to it with its public address
docs <- tempfile("codecheck_404")
dir.create(docs)
not_found <- paste(readLines(codecheck::generate_404_page(docs)), collapse = "\n")
expect_true(grepl('href="https://codecheck.org.uk/register/licensing/"', not_found, fixed = TRUE))
unlink(docs, recursive = TRUE)

# the exported function also works outside a render, without CONFIG
if (nzchar(Sys.which("Rscript"))) {
  out <- system2(file.path(R.home("bin"), "Rscript"), c("-e", shQuote(paste0(
    ".libPaths(", paste(deparse(.libPaths()), collapse = ""), "); ",
    "d <- tempfile(); dir.create(d); ",
    "p <- codecheck::generate_404_page(d); ",
    "cat(any(grepl('register/licensing/', readLines(p))))"))),
    stdout = TRUE, stderr = FALSE)
  expect_equal(utils::tail(out, 1), "TRUE")
}
