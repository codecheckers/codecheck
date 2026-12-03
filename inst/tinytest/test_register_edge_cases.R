# Live services may be down while the tests run; whether that fails a render
# is tested in test_lookup_failures.R and Test 6b of test_register_edge_cases.R
options(codecheck.fail_on_outages = FALSE)

tinytest::using(ttdo)

# Load dependencies
suppressMessages({
  library(gh)
  library(R.cache)
})

source(system.file("extdata", "config.R", package = "codecheck"))
source("mocks.R")

# These tests are about the shape of the register - empty, NA, UTF-8, several
# platforms - not about what remote services answer. Two steps of every render
# go to the network regardless of the register: downloading Bootstrap and the
# other front-end libraries into each test's fresh docs/libs, and resolving each
# certificate's PDF link, which for the Zenodo sandbox record fails, is not
# cached (so a transient failure is retried) and is therefore requested again,
# with retries, for every page. Together they made this file take over four
# minutes. Both are tested on their own in test_external_libs.R and
# test_cert_link.R.
render_register <- function(...) {
  with_mocked_codecheck(
    list(setup_external_libraries = function(...) invisible(NULL),
         get_cert_link = function(...) NULL),
    codecheck::register_render(...))
}

# read fixtures now, before the tests below setwd() into temporary directories
codechecker_without_ids <- mock_codecheck_yml(
  codechecker = list(list(name = "Anonymous Checker")),
  repository = "https://github.com/codecheckers/testing")

# Test 1: register_render() - empty register (0 rows) ----
empty_register <- data.frame(
  Certificate = character(0),
  Repository = character(0),
  Type = character(0),
  Venue = character(0),
  Issue = character(0),
  stringsAsFactors = FALSE
)

# This should handle empty input gracefully
expect_error({
  test_dir <- file.path(tempdir(), "test_empty_register")
  if (dir.exists(test_dir)) unlink(test_dir, recursive = TRUE)
  dir.create(test_dir, recursive = TRUE)
  dir.create(file.path(test_dir, "docs"), recursive = TRUE)
  setwd(test_dir)

  # Create minimal venues.csv for this test
  writeLines("name,longname,label", "venues.csv")

  suppressMessages({
    result <- render_register(
      register = empty_register,
      outputs = c("json"),
      from = 1,
      to = 0,
      venues_file = "venues.csv"
    )
  })
  unlink(test_dir, recursive = TRUE)
}, pattern = "register is empty")
# An empty register is rejected up front, with a message saying so - the
# enrichment steps themselves tolerate an unreachable repository now, so they
# would otherwise carry the empty selection's rows of NA a long way before
# failing with an unrelated error.

# Test 2: register_render() - single entry register ----
single_register <- data.frame(
  Certificate = c("2024-111"),
  Repository = c("zenodo-sandbox::145250"),
  Type = c("community"),
  Venue = c("test"),
  Issue = c(NA),
  stringsAsFactors = FALSE
)

test_dir <- file.path(tempdir(), "test_single_register")
if (dir.exists(test_dir)) unlink(test_dir, recursive = TRUE)
dir.create(test_dir, recursive = TRUE)
dir.create(file.path(test_dir, "docs"), recursive = TRUE)
setwd(test_dir)

# Create venues.csv for this test
writeLines("name,longname,label\ntest,Test Venue,community", "venues.csv")

suppressMessages({
  result <- render_register(
    register = single_register,
    outputs = c("json"),
    from = 1,
    to = 1,
    venues_file = "venues.csv"
  )
})

expect_inherits(result, "data.frame")
expect_equal(nrow(result), 1)
unlink(test_dir, recursive = TRUE)

# Test 3: register_render() - verify JSON output structure ----
test_register <- data.frame(
  Certificate = c("2024-111"),
  Repository = c("zenodo-sandbox::145250"),
  Type = c("community"),
  Venue = c("test venue"),
  Issue = c(999),
  stringsAsFactors = FALSE
)

expect_silent({
  test_dir <- file.path(tempdir(), "test_json_output")
  if (dir.exists(test_dir)) unlink(test_dir, recursive = TRUE)
  dir.create(test_dir, recursive = TRUE)
  dir.create(file.path(test_dir, "docs"), recursive = TRUE)
  setwd(test_dir)

  # Create venues.csv for this test
  writeLines("name,longname,label\ntest venue,Test Venue,community", "venues.csv")

  suppressMessages({
    result <- render_register(
      register = test_register,
      outputs = c("json"),
      from = 1,
      to = 1,
      venues_file = "venues.csv"
    )
  })

})
# Check if JSON file was created
json_file <- file.path(test_dir, "docs", "register.json")
if (file.exists(json_file)) {
  json_data <- jsonlite::fromJSON(json_file)
  # jsonlite::fromJSON returns data.frame for tabular JSON
  expect_true(inherits(json_data, "list") || inherits(json_data, "data.frame"))
}
unlink(test_dir, recursive = TRUE)

# Test 4: UTF-8 characters in venue names ----
utf8_register <- data.frame(
  Certificate = c("2024-111"),
  Repository = c("zenodo-sandbox::145250"),
  Type = c("conference"),
  Venue = c("Café Scïence Tëst"),
  Issue = c(NA),
  stringsAsFactors = FALSE
)

expect_silent({
  test_dir <- file.path(tempdir(), "test_utf8")
  if (dir.exists(test_dir)) unlink(test_dir, recursive = TRUE)
  dir.create(test_dir, recursive = TRUE)
  dir.create(file.path(test_dir, "docs"), recursive = TRUE)
  setwd(test_dir)

  # Create venues.csv for this test
  writeLines("name,longname,label\nCafé Scïence Tëst,Café Science Test,conference", "venues.csv")

  suppressMessages({
    result <- render_register(
      register = utf8_register,
      outputs = c("json"),
      from = 1,
      to = 1,
      venues_file = "venues.csv"
    )
  })

})
expect_inherits(result, "data.frame")
unlink(test_dir, recursive = TRUE)

# Test 5: Special characters in repository names ----
special_char_register <- data.frame(
  Certificate = c("2024-111"),
  Repository = c("zenodo-sandbox::145250"),
  Type = c("community"),
  Venue = c("Test & Demo"),
  Issue = c(NA),
  stringsAsFactors = FALSE
)

expect_silent({
  test_dir <- file.path(tempdir(), "test_special_chars")
  if (dir.exists(test_dir)) unlink(test_dir, recursive = TRUE)
  dir.create(test_dir, recursive = TRUE)
  dir.create(file.path(test_dir, "docs"), recursive = TRUE)
  setwd(test_dir)

  # Create venues.csv for this test
  writeLines("name,longname,label\nTest & Demo,Test and Demo,community", "venues.csv")

  suppressMessages({
    result <- render_register(
      register = special_char_register,
      outputs = c("json"),
      from = 1,
      to = 1,
      venues_file = "venues.csv"
    )
  })

})
expect_inherits(result, "data.frame")
unlink(test_dir, recursive = TRUE)

# Test 6: Multiple entries from different platforms ----
multi_platform_register <- data.frame(
  Certificate = c("2021-010", "2022-018", "2024-017", "2024-111"),
  Repository = c("osf::bdu28",
                 "gitlab::cdchck/community-codechecks/2022-svaRetro-svaNUMT",
                 "github::codecheckers/Inter_Noise2024_Codes_Acoustics_Diffusion_Equation",
                 "zenodo-sandbox::145250"),
  Type = c("conference", "journal", "community", "community"),
  Venue = c("AGILEGIS", "GigaByte", "codecheck NL", "codecheck"),
  Issue = c(38, 44, 133, 999),
  stringsAsFactors = FALSE
)

# The codecheck.yml comes from a mock: rendering four entries from four
# different platforms is the point of this test, and reaching four archives to
# do it made the test depend on what those records happen to contain today.
{
  test_dir <- file.path(tempdir(), "test_multi_platform")
  if (dir.exists(test_dir)) unlink(test_dir, recursive = TRUE)
  dir.create(test_dir, recursive = TRUE)
  dir.create(file.path(test_dir, "docs"), recursive = TRUE)
  setwd(test_dir)

  # Create venues.csv for this test
  writeLines("name,longname,label\nAGILEGIS,AGILE Conference,conference\nGigaByte,GigaByte,journal\ncodecheck NL,CODECHECK NL,check-nl\ncodecheck,CODECHECK,community", "venues.csv")

  with_mocked_codecheck(
    list(get_codecheck_yml = mock_get_codecheck_yml(codechecker_without_ids),
         # no GitHub lookup either, so the fallback cannot rescue the name
         get_github_handle_by_name = function(name, ...) NULL),
    suppressMessages({
      result <- render_register(
        register = multi_platform_register,
        outputs = c("json"),
        from = 1,
        to = 4,
        venues_file = "venues.csv"
      )
    })
  )
}

# A codechecker with neither ORCID nor GitHub username must be reported. The
# warning is asserted on add_codechecker(), which raises it: register_render()
# muffles every warning and re-reports it as a cli alert, so no warning ever
# escapes the render itself.
expect_warning(
  with_mocked_codecheck(
    list(get_codecheck_yml = mock_get_codecheck_yml(codechecker_without_ids),
         get_github_handle_by_name = function(name, ...) NULL),
    codecheck:::add_codechecker(data.frame(x = seq_len(nrow(multi_platform_register))),
                                multi_platform_register)),
  "codechecker ORCID and GitHub username missing")
expect_inherits(result, "data.frame")
expect_equal(nrow(result), 4)
unlink(test_dir, recursive = TRUE)

# Test 6b: a codecheck.yml that could not be fetched once fails the render ----
# (as any failed lookup of a remote resource does, see test_lookup_failures.R)
# OSF failed during the enrichment at the start and answered again later: the
# certificate was rendered but missing from the codechecker and statistics
# pages, and CI committed that. Now every page is still written, but the render
# fails, so that CI commits nothing. The repository that failed is asked for
# once in the render, so that a later step does not wait for its retries again
# (the mock answers from the second request on, which no step reaches).
osf_calls <- 0
osf_once_down <- function(repo) {
  if (startsWith(repo, "osf::")) {
    osf_calls <<- osf_calls + 1
    if (osf_calls == 1) stop("OSF request failed after 4 attempts: lexical error: invalid char in json text. <html>")
  }
  mock_get_codecheck_yml(codechecker_without_ids)(repo)
}
test_dir <- file.path(tempdir(), "test_failed_fetch")
if (dir.exists(test_dir)) unlink(test_dir, recursive = TRUE)
dir.create(file.path(test_dir, "docs"), recursive = TRUE)
setwd(test_dir)
writeLines("name,longname,label\nAGILEGIS,AGILE Conference,conference\nGigaByte,GigaByte,journal\ncodecheck NL,CODECHECK NL,check-nl\ncodecheck,CODECHECK,community", "venues.csv")
options(codecheck.fail_on_outages = TRUE)
captured <- with_mocked_codecheck(
  list(get_codecheck_yml_cached = osf_once_down, get_github_handle_by_name = function(name, ...) NULL),
  capture_messages(render_register(register = multi_platform_register, outputs = c("json"),
                                   from = 1, to = 4, venues_file = "venues.csv")))
outcome <- captured$value
said <- captured$said
expect_true(is.character(outcome) &&
              grepl("lookups? of remote resources failed \\(listed above\\)", outcome),
            info = paste(outcome))
expect_true(any(grepl("codecheck.yml from osf::bdu28", said, fixed = TRUE)))
options(codecheck.fail_on_outages = FALSE)
expect_equal(osf_calls, 1, info = "a later step does not ask again for what failed")
expect_true(file.exists(file.path(test_dir, "docs", "register.json")),
            info = "the pages are written before the render fails")
unlink(test_dir, recursive = TRUE)

# A row whose repository has no codecheck.yml must not shorten the Codechecker
# column: the register keeps one (empty) entry per row. Only the last row lacks
# a yml, as 2026-026 did, which used to leave the column one entry short.
expect_warning(
  no_yml <- with_mocked_codecheck(
    list(get_codecheck_yml_or_null = function(repo, certificate = NULL, ...) {
      if (identical(certificate, multi_platform_register$Certificate[nrow(multi_platform_register)])) return(NULL)
      list(certificate = certificate,
           codechecker = list(list(name = "Test Checker", ORCID = "0000-0000-0000-0001")))
    }),
    codecheck:::add_codechecker(data.frame(x = seq_len(nrow(multi_platform_register))),
                                multi_platform_register)),
  "codechecker not found in record")
expect_equal(nrow(no_yml), nrow(multi_platform_register))
expect_equal(length(no_yml$Codechecker), nrow(multi_platform_register))
expect_equal(no_yml$Codechecker[[1]], "0000-0000-0000-0001")

# Test 7: Register with NA Issue numbers ----
na_issue_register <- data.frame(
  Certificate = c("2024-111", "2024-112"),
  Repository = c("zenodo-sandbox::145250", "zenodo-sandbox::145250"),
  Type = c("community", "community"),
  Venue = c("test", "test"),
  Issue = c(NA, NA),
  stringsAsFactors = FALSE
)

expect_silent({
  test_dir <- file.path(tempdir(), "test_na_issues")
  if (dir.exists(test_dir)) unlink(test_dir, recursive = TRUE)
  dir.create(test_dir, recursive = TRUE)
  dir.create(file.path(test_dir, "docs"), recursive = TRUE)
  setwd(test_dir)

  # Create venues.csv for this test
  writeLines("name,longname,label\ntest,Test Venue,community", "venues.csv")

  suppressMessages({
    result <- render_register(
      register = na_issue_register,
      outputs = c("json"),
      from = 1,
      to = 2,
      venues_file = "venues.csv"
    )
  })

})
expect_inherits(result, "data.frame")
unlink(test_dir, recursive = TRUE)

# Test 8: Register with mixed Issue types (numeric and NA) ----
mixed_issue_register <- data.frame(
  Certificate = c("2024-111", "2024-112", "2024-113"),
  Repository = c("zenodo-sandbox::145250", "zenodo-sandbox::145250", "zenodo-sandbox::145250"),
  Type = c("community", "community", "community"),
  Venue = c("test", "test", "test"),
  Issue = c(123, NA, 456),
  stringsAsFactors = FALSE
)

expect_silent({
  test_dir <- file.path(tempdir(), "test_mixed_issues")
  if (dir.exists(test_dir)) unlink(test_dir, recursive = TRUE)
  dir.create(test_dir, recursive = TRUE)
  dir.create(file.path(test_dir, "docs"), recursive = TRUE)
  setwd(test_dir)

  # Create venues.csv for this test
  writeLines("name,longname,label\ntest,Test Venue,community", "venues.csv")

  suppressMessages({
    result <- render_register(
      register = mixed_issue_register,
      outputs = c("json"),
      from = 1,
      to = 3,
      venues_file = "venues.csv"
    )
  })

})
expect_inherits(result, "data.frame")
expect_equal(nrow(result), 3)
unlink(test_dir, recursive = TRUE)

# Test 9: Register with from/to subsetting ----
large_register <- data.frame(
  Certificate = sprintf("2024-%03d", 1:10),
  Repository = rep("zenodo-sandbox::145250", 10),
  Type = rep("community", 10),
  Venue = rep("test", 10),
  Issue = rep(NA, 10),
  stringsAsFactors = FALSE
)

expect_silent({
  test_dir <- file.path(tempdir(), "test_subsetting")
  if (dir.exists(test_dir)) unlink(test_dir, recursive = TRUE)
  dir.create(test_dir, recursive = TRUE)
  dir.create(file.path(test_dir, "docs"), recursive = TRUE)
  setwd(test_dir)

  # Create venues.csv for this test
  writeLines("name,longname,label\ntest,Test Venue,community", "venues.csv")

  suppressMessages({
    # Only process entries 3-5
    result <- render_register(
      register = large_register,
      outputs = c("json"),
      from = 3,
      to = 5,
      venues_file = "venues.csv"
    )
  })

})
expect_inherits(result, "data.frame")
expect_equal(nrow(result), 3)  # Should only have 3 rows
# Check Certificate ID column (plain text) instead of Certificate (markdown link)
expect_equal(result$`Certificate ID`[1], "2024-003")
expect_equal(result$`Certificate ID`[3], "2024-005")
unlink(test_dir, recursive = TRUE)

# Test 10: Different venue types ----
venue_types_register <- data.frame(
  Certificate = sprintf("2024-%03d", 1:4),
  Repository = rep("zenodo-sandbox::145250", 4),
  Type = c("journal", "conference", "community", "institution"),
  Venue = c("TestJournal", "TestConf", "TestComm", "TestInst"),
  Issue = rep(NA, 4),
  stringsAsFactors = FALSE
)

expect_silent({
  test_dir <- file.path(tempdir(), "test_venue_types")
  if (dir.exists(test_dir)) unlink(test_dir, recursive = TRUE)
  dir.create(test_dir, recursive = TRUE)
  dir.create(file.path(test_dir, "docs"), recursive = TRUE)
  setwd(test_dir)

  # Create venues.csv for this test
  writeLines("name,longname,label\nTestJournal,Test Journal,journal\nTestConf,Test Conference,conference\nTestComm,Test Community,community\nTestInst,Test Institution,institution", "venues.csv")

  suppressMessages({
    result <- render_register(
      register = venue_types_register,
      outputs = c("json"),
      from = 1,
      to = 4,
      venues_file = "venues.csv"
    )
  })

})
expect_inherits(result, "data.frame")
expect_equal(nrow(result), 4)
# Verify all types are present
expect_true(all(c("journal", "conference", "community", "institution") %in% result$Type))
unlink(test_dir, recursive = TRUE)

# Clean up any remaining test directories
test_dirs <- list.files(tempdir(), pattern = "^test_(single|json|utf8|special|multi|na_|mixed|subsetting|venue)", full.names = TRUE)
for (d in test_dirs) {
  if (dir.exists(d)) unlink(d, recursive = TRUE)
}
