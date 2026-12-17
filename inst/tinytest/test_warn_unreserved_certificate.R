# Tests for warn_unreserved_certificate(): an identifier written into
# codecheck.yml before it is reserved may be given to another check, see
# codecheckers/register#231
source("mocks.R")

register_csv <- paste(
  "Certificate,Repository,Type,Venue,Issue,Wikidata",
  "2020-001,github::codecheckers/Piccolo-2020,journal,GigaScience,2,Q1",
  "2026-032,github::codecheckers/jaeger-2026-codecheck,journal,Lifecycle Journal,231,Q2",
  "2020-009,github::codecheckers/no-issue,journal,GigaScience,NA,Q3",
  # a row without an identifier holds none
  "NA,github::codecheckers/no-certificate,journal,GigaScience,NA,NA",
  sep = "\n")

answering_csv <- function(status = 200L, body = register_csv) {
  function(url, ...) mock_json_response(url, body, status)
}

# GitHub filters by label, ignoring case, and is not to be waited for
answering_issues <- function(labels = NULL, .max_wait = 600, ...) {
  expect_true(.max_wait <= 10)
  issues <- data.frame(number = 1:6,
                       title = c("A, B | 2026-040", "C, D | 2026-041",
                                 "A conference | 2026-050/2026-059", "E, F",
                                 "G {H} | 2026-060", "I, J | 2026-060"))
  issues$labels <- list(c("journal", "ID assigned"), "journal", "id assigned", character(0),
                        "id assigned", "id assigned")
  issues[vapply(issues$labels, function(l) all(labels %in% tolower(l)), logical(1)), ]
}

offline <- function(...) stop("offline")

# The result, the warnings and messages and which sources were asked
look_up <- function(certificate, get = answering_csv(), issues = answering_issues) {
  asked <- character(0)
  warned <- character(0)
  told <- character(0)
  # cli wraps the text to the width of the console
  text <- function(condition) gsub("\\s+", " ", conditionMessage(condition))
  result <- with_mocked_codecheck(
    list(codecheck_GET = function(...) { asked <<- c(asked, "register"); get(...) },
         register_github_issues = function(...) { asked <<- c(asked, "issues"); issues(...) }),
    withCallingHandlers(
      warn_unreserved_certificate(metadata = list(certificate = certificate)),
      warning = function(w) {
        warned <<- c(warned, text(w))
        invokeRestart("muffleWarning")
      },
      message = function(m) {
        told <<- c(told, text(m))
        invokeRestart("muffleMessage")
      }))
  list(result = result, warned = warned, told = told, asked = asked)
}

# --- reserved: no warning ---

in_register <- look_up("2026-032")
expect_true(in_register$result)
expect_equal(length(in_register$warned), 0L)
expect_equal(in_register$asked, "register", info = "a register row needs no look at the issues")

# in the title of an issue labelled "id assigned", also within a group's range
for (certificate in c("2026-040", " 2026-040 ", "2026-050", "2026-055", "2026-059")) {
  reserved <- look_up(certificate)
  expect_true(reserved$result, info = certificate)
  expect_equal(length(reserved$warned), 0L, info = certificate)
}

# whose reservation it is: an identifier given to another check in the
# meantime is reserved too, and only the codechecker can tell
says <- function(certificate, ...) {
  told <- look_up(certificate)$told
  expect_equal(length(told), 1L, info = certificate)
  for (part in c(certificate, ...)) {
    expect_true(grepl(part, told, fixed = TRUE), info = paste(certificate, part))
  }
}
says("2026-032", "codecheckers/jaeger-2026-codecheck", "#231")
says("2026-040", "#1", "A, B | 2026-040")
says("2026-055", "#3", "A conference | 2026-050/2026-059")
# two issues with one identifier are both named, braces in a title are no code
says("2026-060", "#5", "G {H} | 2026-060", "#6", "I, J | 2026-060")
# a check from before the register's issues has no number
says("2020-009", "codecheckers/no-issue")
expect_false(grepl("#", look_up("2020-009")$told, fixed = TRUE))

# --- not reserved: a warning, no error ---

# nowhere, and in the title of an issue without the label
for (certificate in c("2026-077", "2026-041")) {
  unreserved <- look_up(certificate)
  expect_false(unreserved$result, info = certificate)
  expect_equal(length(unreserved$warned), 1L, info = certificate)
  expect_equal(length(unreserved$told), 0L, info = certificate)
  expect_true(grepl("another check", unreserved$warned, fixed = TRUE))
  expect_true(grepl(paste("@chekhovbot certificate set", certificate), unreserved$warned, fixed = TRUE))
}

# --- could not tell: no warning ---

for (unreadable in list(look_up("2026-077", get = offline),
                        look_up("2026-077", get = answering_csv(404L)),
                        look_up("2026-077", get = answering_csv(503L)),
                        # not the register, such as a login page of a network
                        look_up("2026-077", get = answering_csv(body = "<html>Please log in</html>")),
                        look_up("2026-077", issues = offline))) {
  expect_true(is.na(unreadable$result))
  expect_equal(length(c(unreadable$warned, unreadable$told)), 0L)
}

# --- no identifier to look up: nothing is asked ---

for (certificate in list(NULL, NA, "", "YYYY-NNN", "0000-000", "9999-001", "2026-32",
                         c("2026-077", "2026-078"))) {
  nothing <- look_up(certificate)
  expect_true(is.na(nothing$result), info = toString(certificate))
  expect_equal(length(c(nothing$warned, nothing$told)), 0L, info = toString(certificate))
  expect_equal(length(nothing$asked), 0L, info = toString(certificate))
}

# --- reading the file ---

yml <- tempfile(fileext = ".yml")
writeLines(c("---", "certificate: 2026-032"), yml)
expect_true(with_mocked_codecheck(list(codecheck_GET = answering_csv()),
                                  warn_unreserved_certificate(yml)))
unlink(yml)
expect_error(warn_unreserved_certificate(yml), pattern = "not found")

# --- the certificate templates warn at every render ---

for (template in c("codecheck.Rmd", "codecheck.qmd")) {
  lines <- readLines(system.file("extdata", "templates", "codecheck", template, package = "codecheck"))
  call <- grep("codecheck::warn_unreserved_certificate(", lines, fixed = TRUE)
  expect_equal(length(call), 1L, info = template)
  # without these, knitr drops what a chunk with include=FALSE says
  header <- utils::tail(grep("^```\\{r", lines[seq_len(max(call, 0))], value = TRUE), 1)
  expect_true(isTRUE(grepl("warning=NA", header, fixed = TRUE)), info = template)
  expect_true(isTRUE(grepl("message=NA", header, fixed = TRUE)), info = template)
  # a placeholder report DOI alone is no reason to say the identifier is not set
  expect_true(any(grepl("is_placeholder_certificate(yml_path, check_doi = FALSE)", lines, fixed = TRUE)),
              info = template)
}
