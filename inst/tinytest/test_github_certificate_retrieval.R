## Test get_certificate_from_github_issue function

# Test 1: Valid codecheck.yml with matching author name (mock)
# Create a temporary codecheck.yml file
test_yml <- tempfile(fileext = ".yml")
writeLines(c(
  "certificate: '2024-999'",
  "paper:",
  "  title: Test Paper",
  "  authors:",
  "    - name: John Doe",
  "  reference: https://example.com"
), test_yml)

# Test that function loads the YAML file correctly
# (We can't easily test GitHub API without mocking, so we test the structure)
result <- tryCatch({
  get_certificate_from_github_issue(test_yml)
  TRUE
}, error = function(e) {
  FALSE
})
expect_true(result, info = "Function should load valid YAML file without error")

# Clean up
unlink(test_yml)

# Test 2: Invalid input - non-existent file
expect_error(
  get_certificate_from_github_issue("/nonexistent/file.yml"),
  "must be a path"
)

# Test 3: Invalid input - not a list or file path
expect_error(
  get_certificate_from_github_issue(123),
  "must be a path"
)

# Test 4: YAML without paper.authors field should error
test_yml_no_authors <- tempfile(fileext = ".yml")
writeLines(c(
  "certificate: '2024-999'",
  "paper:",
  "  title: Test Paper"
), test_yml_no_authors)

expect_error(
  get_certificate_from_github_issue(test_yml_no_authors),
  "must have paper.authors field"
)

unlink(test_yml_no_authors)

# Test 5: Pass metadata list directly instead of file path
metadata <- list(
  certificate = "2024-001",
  paper = list(
    title = "Test Paper",
    authors = list(
      list(name = "Jane Smith")
    ),
    reference = "https://example.com"
  )
)

result_metadata <- tryCatch({
  get_certificate_from_github_issue(metadata)
  TRUE
}, error = function(e) {
  FALSE
})
expect_true(result_metadata, info = "Function should accept metadata list without error")

# Test 6: Invalid repo format
test_yml_valid <- tempfile(fileext = ".yml")
writeLines(c(
  "certificate: '2024-999'",
  "paper:",
  "  title: Test Paper",
  "  authors:",
  "    - name: Test Author",
  "  reference: https://example.com"
), test_yml_valid)

expect_error(
  get_certificate_from_github_issue(test_yml_valid, repo = "invalid"),
  "repo must be in format 'owner/repo'"
)

unlink(test_yml_valid)

# Test 7: Integration test with real closed issue
# This test uses actual GitHub API to search for a real author in closed issues
test_yml_integration <- tempfile(fileext = ".yml")
writeLines(c(
  "certificate: '0000-000'",
  "paper:",
  "  title: Test Paper",
  "  authors:",
  "    - name: Valiente",
  "  reference: https://example.com"
), test_yml_integration)

# Search closed issues (issue #174: "Valiente | 2025-025")
result_integration <- tryCatch({
  get_certificate_from_github_issue(test_yml_integration, state = "closed", max_issues = 20)
}, error = function(e) {
  list(certificate = NULL, error = e$message)
})

# Verify we got a result
expect_true(is.list(result_integration))

# If the integration test succeeded (GitHub API accessible)
if (!is.null(result_integration$certificate)) {
  expect_equal(result_integration$certificate, "2025-025",
               info = "Should find certificate 2025-025 for author Valiente in closed issues")
  expect_true(!is.null(result_integration$issue_number),
               info = "Should return issue number")
  expect_true(!is.null(result_integration$issue_title),
               info = "Should return issue title")
  expect_equal(result_integration$matched_author, "Valiente",
               info = "Should return matched author name")
} else {
  # GitHub API not accessible or rate limited
  expect_true(TRUE, info = "GitHub API integration test skipped (API not accessible or rate limited)")
}

unlink(test_yml_integration)

# Test 8: which issue an author's name matches, without network
found_for <- function(authors, titles, pull_requests = character(0)) {
  issues <- lapply(seq_along(titles), function(i) list(number = i, title = titles[i]))
  issues <- c(lapply(pull_requests, function(title) {
    list(number = 99L, title = title, pull_request = list(url = "https://api.github.com/"))
  }), issues)
  original <- getFromNamespace("gh", "gh")
  assignInNamespace("gh", function(...) issues, ns = "gh")
  on.exit(assignInNamespace("gh", original, ns = "gh"))
  get_certificate_from_github_issue(
    list(paper = list(authors = lapply(authors, function(a) list(name = a)))))
}

# the family name as a whole word, however the name is written
for (author in c("Jane Doe", "Doe, Jane", "J. Doe", "Doe", "jane doe", "Jane Doe ",
                 "Jane Doe Jr", "Jane Doe Jr.", "Jane Doe III", "Doe, Jr., Jane")) {
  expect_equal(found_for(author, c("Smith | 2026-040", "Jane Doe, A. Smith | 2026-041"))$certificate,
               "2026-041", info = author)
}
result_doe <- found_for(c("Ann Other", "Jane Doe"), c("Smith | 2026-040", "Doe et al. | 2026-041"))
expect_equal(result_doe$issue_number, 2L)
expect_equal(result_doe$issue_title, "Doe et al. | 2026-041")
expect_equal(result_doe$matched_author, "Jane Doe")
expect_equal(found_for("Garc\u00eda Hurtado, Ana", "Garc\u00eda Hurtado, A. | 2026-042")$certificate, "2026-042")
expect_equal(found_for("Susanne Fink-Lamotte", "Feneberg, Fink-Lamotte | 2026-027")$certificate, "2026-027")

# not an initial, a given name, a part of another name or a word of the title's end
for (no_match in list(c("A. Smith", "Jane Doe | 2026-041"), c("Jane Smith", "Jane Doe | 2026-041"),
                      c("Wei Li", "Olivia Lind | 2026-041"), c("Eva Fink", "Fink-Lamotte | 2026-041"),
                      c("A. B.", "A. B. Doe | 2026-041"), c("FIXME", "Jane Doe | 2026-041"),
                      # the last part may be the family name or an initial, so
                      # what is before it may be a given name
                      c("Jane D.", "Jane Smith | 2026-041"), c("Weinan E", "Weinan Zhu | 2026-041"),
                      c("E, Weinan", "Peter E. Clayson | 2026-041"))) {
  expect_null(found_for(no_match[1], no_match[2])$certificate, info = no_match[1])
}

# several identifiers are no answer: two issues, or the range of a group
two <- found_for("Jane Doe", c("Doe | 2026-040", "John Doe | 2026-041"))
expect_null(two$certificate)
expect_true(grepl("#1", two$message) && grepl("#2", two$message))
expect_null(found_for("Jane Doe", "Doe workshop | 2026-004/2026-017")$certificate)
# nor is the identifier of another check when the own issue has none yet, see
# codecheckers/register#231
not_yet <- found_for("Jane Doe", c("Jane Doe | 2026-NNN", "John Doe | 2026-041"))
expect_null(not_yet$certificate)
expect_true(grepl("#1", not_yet$message) && grepl("#2", not_yet$message))
expect_null(found_for("Jane Doe", "Jane Doe | 2026-NNN")$certificate)
# but an issue that several authors match is one, and a pull request is none
expect_equal(found_for(c("Jane Doe", "A. Smith"), "Doe, Smith | 2026-041",
                       pull_requests = "Add certificate 2026-041 (Doe)")$certificate, "2026-041")

# an author without a name is passed over
gh_original <- getFromNamespace("gh", "gh")
assignInNamespace("gh", function(...) list(list(number = 1L, title = "Doe | 2026-041")), ns = "gh")
expect_equal(get_certificate_from_github_issue(list(paper = list(authors = list(
  list(ORCID = "0000-0002-1825-0097"), list(name = "Jane Doe"), list(name = "")))))$certificate, "2026-041")
assignInNamespace("gh", gh_original, ns = "gh")
