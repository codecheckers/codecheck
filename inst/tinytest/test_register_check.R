tinytest::using(ttdo)

# Load dependencies to suppress package loading messages during tests
suppressMessages({
  library(gh)
  library(R.cache)
})

# register_clear_cache() empties whatever cache root is set, so this file must
# not run against the user's real one: wiping it turns the next full register
# render from about a minute into six, re-fetching every API lookup. Restored
# at the end of the file (on.exit() would run immediately, this is not inside
# a function), same pattern as test_organisations.R.
cache_root <- file.path(tempfile("codecheck_cache"))
dir.create(cache_root, recursive = TRUE)
old_root <- R.cache::getCacheRootPath()
R.cache::setCacheRootPath(cache_root)

# Test 1: register_clear_cache() - basic functionality ----
expect_silent({
  # Clear cache before test
  codecheck::register_clear_cache()
})
# Cache directory should be removed or empty
cache_path <- file.path(R.cache::getCacheRootPath(), "codecheck")
# Cache may or may not exist, but function should not error

# Test 2: register_clear_cache() - cache path exists after recreation ----
expect_silent({
  # Clear cache
  codecheck::register_clear_cache()
  # Do something that creates cache
  # Try to get a config (this will create cache)
  suppressWarnings({
    result <- try(codecheck::get_codecheck_yml("github::codecheckers/Piccolo-2020"), silent = TRUE)
  })
})
# Function should work without errors

# Test 3: register_clear_cache() - repeated calls ----
expect_silent({
  codecheck::register_clear_cache()
  codecheck::register_clear_cache()
  codecheck::register_clear_cache()
})
# Multiple calls should not cause errors

source("mocks.R")

# The registers below are made up around the Zenodo sandbox record, whose
# certificate 2024-111 would be the first of its year, which CC-REG-002
# rejects. These tests are about the per-entry checks, so the register-wide
# rules are stubbed out; they are tested on their own at the end of the file.
no_register_rules <- function(...) {
  invisible(data.frame(id = character(0), name = character(0),
                       severity = character(0), outcome = character(0),
                       detail = character(0), description = character(0)))
}
check_entries <- function(...) {
  with_mocked_codecheck(list(validate_register_rules = no_register_rules),
                        codecheck::register_check(...))
}

# Test 4: register_check() - basic structure with small register ----
# This test uses a small register without actually checking (to avoid API calls)
# We'll test the function loads and processes data correctly
test_register <- data.frame(
  Certificate = c("2024-111"),
  Repository = c("zenodo-sandbox::145250"),
  Type = c("community"),
  Venue = c("test"),
  Issue = c(NA),
  stringsAsFactors = FALSE
)

# Write test register
test_csv <- tempfile(fileext = ".csv")
write.csv(test_register, test_csv, row.names = FALSE)

# Read it back
test_reg <- read.csv(test_csv, as.is = TRUE)
expect_equal(nrow(test_reg), 1)
expect_equal(test_reg$Certificate[1], "2024-111")

# Test 5: register_check() - verify it can process zenodo-sandbox entry ----
test_register <- data.frame(
  Certificate = c("2024-111"),
  Repository = c("zenodo-sandbox::145250"),
  Type = c("community"),
  Venue = c("test"),
  Issue = c(NA),
  stringsAsFactors = FALSE
)

test_csv <- tempfile(fileext = ".csv")
write.csv(test_register, test_csv, row.names = FALSE)

# Run register_check on single entry - this will produce output via cat()
# This will fetch remote config and validate
output <- capture.output({
  suppressMessages({
    check_entries(test_register, from = 1, to = 1)
  })
})
# Just check it completed without error
expect_true(length(output) > 0)

# Test 6: register_check() - certificate ID match ----
# Test with entry that should match
test_register <- data.frame(
  Certificate = c("2024-111"),
  Repository = c("zenodo-sandbox::145250"),
  Type = c("community"),
  Venue = c("test"),
  Issue = c(NA),
  stringsAsFactors = FALSE
)

# Should complete without error since IDs match
output <- capture.output({
  suppressMessages({
    check_entries(test_register, from = 1, to = 1)
  })
})
expect_true(length(output) > 0)

# Test 7: register_check() - certificate ID mismatch ----
# Test with entry where IDs don't match
test_register_bad <- data.frame(
  Certificate = c("2024-999"),  # Wrong ID
  Repository = c("zenodo-sandbox::145250"),  # Has 2024-111
  Type = c("community"),
  Venue = c("test"),
  Issue = c(NA),
  stringsAsFactors = FALSE
)

expect_error({
  suppressMessages({
    check_entries(test_register_bad, from = 1, to = 1)
  })
}, pattern = "Certificate mismatch")

# Test 8: register_check() - warning for missing codecheck.yml ----
# Test with repo that has no codecheck.yml
test_register_no_yml <- data.frame(
  Certificate = c("2024-001"),
  Repository = c("github::codecheckers/register"),  # No codecheck.yml in this repo
  Type = c("community"),
  Venue = c("test"),
  Issue = c(NA),
  stringsAsFactors = FALSE
)

expect_warning({
  suppressMessages({
    check_entries(test_register_no_yml, from = 1, to = 1)
  })
}, pattern = "does not have a codecheck.yml file")

# Test 9: register_check() - process multiple entries ----
test_register_multi <- data.frame(
  Certificate = c("2024-111", "2024-999"),
  Repository = c("zenodo-sandbox::145250", "github::codecheckers/register"),
  Type = c("community", "community"),
  Venue = c("test", "test"),
  Issue = c(NA, NA),
  stringsAsFactors = FALSE
)

# Should warn about missing yml but continue
output <- capture.output({
  expect_warning({
    suppressMessages({
      check_entries(test_register_multi, from = 1, to = 2)
    })
  }, pattern = "does not have a codecheck.yml file")
})
expect_true(length(output) > 0)

# Test 10: register_check() - from/to parameters ----
test_register_multi <- data.frame(
  Certificate = c("2024-111", "2024-999", "2024-998"),
  Repository = c("zenodo-sandbox::145250", "github::codecheckers/register", "github::codecheckers/register"),
  Type = c("community", "community", "community"),
  Venue = c("test", "test", "test"),
  Issue = c(NA, NA, NA),
  stringsAsFactors = FALSE
)

# Should complete without warning since we only check the valid one
output <- capture.output({
  suppressMessages({
    # Only check first entry (which is valid)
    check_entries(test_register_multi, from = 1, to = 1)
  })
})
expect_true(length(output) > 0)

# Test 10a: a register-wide rule failed at severity error stops the check,
# but only after the entries have been checked ----
test_register_bad_type <- data.frame(
  Certificate = c("2024-001"),
  Repository = c("github::codecheckers/register"),
  Type = c("magazine"),
  Venue = c("test"),
  Issue = c(NA),
  stringsAsFactors = FALSE
)
entries_checked <- FALSE
expect_error(
  suppressWarnings(suppressMessages(capture.output(
    with_mocked_codecheck(list(check_certificate_id = function(...) entries_checked <<- TRUE),
                          codecheck::register_check(test_register_bad_type, from = 1, to = 1,
                                                    check_zenodo_policy = FALSE,
                                                    check_researchequals_policy = FALSE))))),
  pattern = "CC-REG-004")
expect_true(entries_checked, info = "the entries are checked before the rule stops")

# Test 10b: a repository outside the organisations is a warning of CC-REG-009,
# which does not stop the check ----
organisations_venues <- tempfile(fileext = ".csv")
writeLines(c("name,longname,label,organisations", "test,Test,community,github::venue-org"),
           organisations_venues)
check_repository_row <- function(repository) {
  row <- data.frame(Certificate = "2024-001", Repository = repository, Type = "community",
                    Venue = "test", Issue = NA, stringsAsFactors = FALSE)
  nothing <- function(...) invisible(NULL)
  paste(capture.output(
    capture.output(with_mocked_codecheck(
      list(check_repository_archived = nothing, check_repository_badge = nothing,
           check_repository_license = nothing, check_repository_topic = nothing,
           get_codecheck_yml = nothing, check_certificate_id = nothing),
      codecheck::register_check(row, venues_file = organisations_venues,
                                check_zenodo_policy = FALSE, check_researchequals_policy = FALSE))),
    type = "message"), collapse = "\n")
}
expect_true(grepl("repositories not in github::codecheckers", check_repository_row("github::author/paper"),
                  fixed = TRUE))
expect_false(grepl("repositories not in", check_repository_row("github::venue-org/paper"), fixed = TRUE))
unlink(organisations_venues)

# Test 11: Caching behavior - same request should be cached ----
expect_silent({
  # Clear cache first
  codecheck::register_clear_cache()

  # First call - hits network
  t1 <- system.time({
    suppressMessages(r1 <- codecheck::get_codecheck_yml("zenodo-sandbox::145250"))
  })

  # Second call - should be cached (faster)
  t2 <- system.time({
    suppressMessages(r2 <- codecheck::get_codecheck_yml("zenodo-sandbox::145250"))
  })
})
# Results should be identical
expect_equal(r1$certificate, r2$certificate)
expect_equal(r1$certificate, "2024-111")

# Test 12: register_check() - from default to 1 ----
test_register_single <- data.frame(
  Certificate = c("2024-111"),
  Repository = c("zenodo-sandbox::145250"),
  Type = c("community"),
  Venue = c("test"),
  Issue = c(NA),
  stringsAsFactors = FALSE
)

# Should default to checking all rows (just 1 in this case)
output <- capture.output({
  suppressMessages({
    check_entries(test_register_single)
  })
})
expect_true(length(output) > 0)

# Test 13: register_check() - duplicate certificate IDs are rejected up front ----
# Purely local: must fail before any network call is made, so no repository
# needs to be reachable
test_register_dup <- data.frame(
  Certificate = c("2024-111", "2024-111"),
  Repository = c("zenodo-sandbox::145250", "github::codecheckers/register"),
  Type = c("community", "community"),
  Venue = c("test", "test"),
  Issue = c(NA, NA),
  stringsAsFactors = FALSE
)

expect_error({
  suppressMessages({
    codecheck::register_check(test_register_dup, from = 1, to = 1)
  })
}, pattern = "Duplicate certificate ID")

# Test 14: register_check() - defaults check newest-first (closes #79) ----
test_register_order <- data.frame(
  Certificate = c("2024-111", "2024-999"),
  Repository = c("zenodo-sandbox::145250", "github::codecheckers/register"),
  Type = c("community", "community"),
  Venue = c("test", "test"),
  Issue = c(NA, NA),
  stringsAsFactors = FALSE
)

# no explicit from/to: defaults should walk row 2 then row 1 (newest first)
output <- capture.output({
  expect_warning({
    suppressMessages({
      check_entries(test_register_order)
    })
  }, pattern = "does not have a codecheck.yml file")
})
checking_lines <- grep("^Checking", output, value = TRUE)
expect_true(length(checking_lines) >= 2)
expect_true(grepl("2024-999", checking_lines[1]))
expect_true(grepl("2024-111", checking_lines[2]))

# Test 15: register_check() - explicit ascending from/to still works ----
output <- capture.output({
  expect_warning({
    suppressMessages({
      check_entries(test_register_order, from = 1, to = nrow(test_register_order))
    })
  }, pattern = "does not have a codecheck.yml file")
})
checking_lines <- grep("^Checking", output, value = TRUE)
expect_true(length(checking_lines) >= 2)
expect_true(grepl("2024-111", checking_lines[1]))
expect_true(grepl("2024-999", checking_lines[2]))

# Clean up
file.remove(list.files(tempdir(), pattern = "^file.*\\.csv$", full.names = TRUE))

# restore the user's cache root, see the note at the top of this file
R.cache::setCacheRootPath(old_root)
