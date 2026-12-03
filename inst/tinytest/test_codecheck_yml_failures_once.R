# A render reads a certificate's codecheck.yml in a dozen steps. A fetch that
# fails is not memoised, so during an OSF outage every step asked again, each
# time with all its retries (61 certificates at ~8 s, 85 minutes). Within a
# render a repository that failed is asked once; outside a render, and in the
# next render, it is asked again.

library(codecheck)
source("mocks.R")

recorded <- function(path) unique(readLines(path, warn = FALSE))

# a fetch that counts how often it is asked, and fails for some repositories
asked <- character(0)
fetch <- function(failing) {
  function(x) {
    asked <<- c(asked, x)
    if (x %in% failing) stop("OSF request failed after 4 attempts: Internal Server Error (HTTP 500)")
    list(certificate = x)
  }
}

# Outside a render nothing is remembered: a console session tries again
Sys.unsetenv("CODECHECK_LOOKUP_FAILURES")
asked <- character(0)
with_mocked_codecheck(list(get_codecheck_yml_cached = fetch("osf::DOWN1")), {
  expect_error(get_codecheck_yml("osf::DOWN1"), "OSF request failed")
  expect_error(get_codecheck_yml("osf::DOWN1"), "OSF request failed")
})
expect_equal(asked, c("osf::DOWN1", "osf::DOWN1"))

# Within a render a repository that failed is asked once, whichever way it is
# read, and the error is the same each time
path <- codecheck:::start_lookup_failures()
asked <- character(0)
with_mocked_codecheck(list(get_codecheck_yml_cached = fetch("osf::DOWN1")), {
  first <- tryCatch(get_codecheck_yml("osf::DOWN1"), error = function(e) conditionMessage(e))
  expect_warning(expect_null(codecheck:::get_codecheck_yml_or_null("osf::DOWN1", "2020-001")),
                 "Could not retrieve codecheck.yml from osf::DOWN1 for certificate 2020-001")
  second <- tryCatch(get_codecheck_yml("osf::DOWN1"), error = function(e) conditionMessage(e))
  expect_equal(second, first)
  expect_match(first, "OSF request failed after 4 attempts")
  # others are not affected: one that works is asked each time (the real fetch
  # is memoised on disk), another that fails is asked once
  expect_equal(get_codecheck_yml("osf::UP1"), list(certificate = "osf::UP1"))
  expect_equal(get_codecheck_yml("osf::UP1"), list(certificate = "osf::UP1"))
})
expect_equal(asked, c("osf::DOWN1", "osf::UP1", "osf::UP1"))

# the outage is still on the record, once, and fails the render at its end
expect_equal(sum(grepl("^codecheck.yml from osf::DOWN1 - ", recorded(path))), 1L)

# An outage the HTTP layer noted at the first fetch is noted again where the
# fetch is not made again, so a step that ends without a value still counts it
asked <- character(0)
noted_down <- function(x) {
  asked <<- c(asked, x)
  codecheck:::note_outage("https://gitlab.com/cdchck/x - HTTP 503 after 4 attempts")
  codecheck:::stop_noted_outage("GitLab answered 503 for https://gitlab.com/cdchck/x")
}
with_mocked_codecheck(list(get_codecheck_yml_cached = noted_down), {
  expect_error(get_codecheck_yml("gitlab::cdchck/x"), "GitLab answered 503")
  expect_error(get_codecheck_yml("gitlab::cdchck/x"), "GitLab answered 503")
})
expect_equal(asked, "gitlab::cdchck/x")
expect_true("https://gitlab.com/cdchck/x - HTTP 503 after 4 attempts" %in% recorded(path))
expect_true(any(startsWith(recorded(path), "codecheck.yml from gitlab::cdchck/x - GitLab answered 503")))

# An answer that is no outage - a repository that is gone - is remembered too,
# and is not recorded as one
asked <- character(0)
with_mocked_codecheck(list(get_codecheck_yml_cached = function(x) {
  asked <<- c(asked, x); stop("GitHub API error (404): Not Found")
}), {
  expect_error(get_codecheck_yml("github::codecheckers/renamed"), "404")
  expect_error(get_codecheck_yml("github::codecheckers/renamed"), "404")
})
expect_equal(asked, "github::codecheckers/renamed")
expect_false(any(grepl("renamed", recorded(path), fixed = TRUE)))

# A specification that is no repository - an empty cell - gets the error of the
# fetch, not one of the registry, and is not remembered
fetches <- 0L
with_mocked_codecheck(list(get_codecheck_yml_cached = function(x) {
  fetches <<- fetches + 1L; stop("Malformed repository specification")
}), {
  expect_error(get_codecheck_yml(""), "Malformed repository specification")
  expect_error(get_codecheck_yml(c("osf::A", "osf::B")), "Malformed repository specification")
  expect_error(get_codecheck_yml(NA_character_), "Malformed repository specification")
})
expect_equal(fetches, 3L)

# The next render asks again, and so does the end of this one
codecheck:::stop_lookup_failures(path)
expect_equal(length(ls(codecheck:::codecheck_yml_failures, all.names = TRUE)), 0L)
path <- codecheck:::start_lookup_failures()
asked <- character(0)
with_mocked_codecheck(list(get_codecheck_yml_cached = fetch("osf::DOWN1")), {
  expect_error(get_codecheck_yml("osf::DOWN1"), "OSF request failed")
})
expect_equal(asked, "osf::DOWN1")
codecheck:::start_lookup_failures()
expect_equal(length(ls(codecheck:::codecheck_yml_failures, all.names = TRUE)), 0L)
codecheck:::stop_lookup_failures(path)

# How often a request is tried is an option, 4 as before
old <- options(codecheck.max_attempts = NULL)
expect_equal(codecheck:::codecheck_max_attempts(), 4L)
options(codecheck.max_attempts = 2)
expect_equal(codecheck:::codecheck_max_attempts(), 2L)
for (invalid in list(0, -1, NA, "many", c(2, 3), 2.5)) {
  options(codecheck.max_attempts = invalid)
  expect_error(codecheck:::codecheck_max_attempts(), "codecheck.max_attempts")
}

# ... and it sets the attempts of a request that nothing else sets
requests_made <- function(...) {
  requests <- 0L
  with_mocked_codecheck(list(codecheck_GET = function(url, ..., record_outage = TRUE) {
    requests <<- requests + 1L; mock_response(url, 503L)
  }), {
    codecheck:::codecheck_GET_retry("https://example.org/down", ..., max_wait = 2)
  })
  requests
}
options(codecheck.max_attempts = 2)
expect_equal(requests_made(), 2L)
options(codecheck.max_attempts = 3)
expect_equal(requests_made(), 3L)
# an attempts argument still wins
expect_equal(requests_made(max_attempts = 1), 1L)
options(old)

# A render checks the option when it starts, before any lookup fails because of it
options(codecheck.max_attempts = "two")
expect_error(register_render(register = data.frame(Certificate = "2020-001", stringsAsFactors = FALSE)),
             "codecheck.max_attempts")
options(old)
