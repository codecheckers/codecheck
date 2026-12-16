# Tests for CONFIG$CODECHECK_ORGANISATIONS, the organisations that hold the
# repositories of checks at every venue. No network needed.

library(codecheck)

# put back at the end: other test files share the global CONFIG
had_config <- exists("CONFIG", envir = globalenv(), inherits = FALSE)
old_config <- if (had_config) get("CONFIG", envir = globalenv())
if (had_config) rm("CONFIG", envir = globalenv())

default <- c("github::codecheckers", "gitlab::cdchck")
in_urls <- codecheck:::in_codecheck_organisation_url
row <- data.frame(Certificate = "2026-001", Repository = "github::our-org/paper",
                  Type = "community", Venue = "codecheck", stringsAsFactors = FALSE)
venues_csv <- tempfile(fileext = ".csv")
writeLines(c("name,longname,label", "codecheck,CODECHECK,community"), venues_csv)
reg009 <- function() {
  results <- validate_register_rules(row, venues_file = venues_csv, stop_on_error = FALSE, quiet = TRUE)
  results[results$id == "CC-REG-009", ]
}

# Test 1: without a loaded configuration, the packaged one counts ----
expect_equal(codecheck:::codecheck_organisations(), default)
expect_equal(reg009()$outcome, "warning")
expect_equal(in_urls(c("https://github.com/codecheckers/a", "https://gitlab.com/cdchck/b",
                       "https://github.com/our-org/c")), c(TRUE, TRUE, FALSE))
expect_false(exists("CONFIG", envir = globalenv(), inherits = FALSE))

# whole names on the platform itself, whatever the case or the form of the URL
expect_true(all(in_urls(c("http://www.github.com/CodeCheckers/a", "github.com/codecheckers/a",
                          "https://github.com/codecheckers/a/tree/main/b"))))
expect_false(any(in_urls(c("https://github.com/codecheckers-fake/x", "https://gitlab.com/codecheckers/x",
                           "https://example.org/?u=github.com/codecheckers/x",
                           "https://github.com.example.org/codecheckers/x",
                           "https://doi.org/10.5281/zenodo.1", NA))))
expect_equal(in_urls(character(0)), logical(0))

# Test 2: the configuration is what decides ----
assign("CONFIG", new.env(), envir = globalenv())
expect_equal(codecheck:::codecheck_organisations(), default,
             info = "a configuration without the setting")
CONFIG$CODECHECK_ORGANISATIONS <- c("github::our-org", "gitlab::our-group/checks")
expect_equal(reg009()$outcome, "ok")
row$Repository <- "github::codecheckers/paper"
expect_equal(reg009()$outcome, "warning")
expect_true(grepl("github::our-org or gitlab::our-group/checks", reg009()$detail, fixed = TRUE))
expect_equal(in_urls(c("https://github.com/codecheckers/a", "https://gitlab.com/our-group/checks/b",
                       "https://github.com/our-org/c")), c(FALSE, TRUE, TRUE))

# no organisation configured allows none, in both places
CONFIG$CODECHECK_ORGANISATIONS <- character(0)
expect_equal(reg009()$outcome, "warning")
expect_false(in_urls("https://github.com/codecheckers/a"))

unlink(venues_csv)
if (had_config) assign("CONFIG", old_config, envir = globalenv()) else rm("CONFIG", envir = globalenv())
