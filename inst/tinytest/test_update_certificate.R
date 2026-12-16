# Tests for update_certificate_from_github() writing the identifier it found
source("mocks.R")

found <- function(...) {
  list(certificate = "2026-041", issue_number = 9L, issue_title = "Jane Doe | 2026-041",
       matched_author = "Jane Doe")
}
update <- function(lines, ...) {
  yml <- tempfile(fileext = ".yml")
  on.exit(unlink(yml))
  writeLines(lines, yml, useBytes = TRUE)
  said <- capture_messages(with_mocked_codecheck(
    list(get_certificate_from_github_issue = found),
    update_certificate_from_github(yml, ...)))
  list(result = said$value, said = said$said,
       lines = readLines(yml, encoding = "UTF-8"))
}

# only the line of the certificate changes: the YAML directive, the document
# marker, comments and the form of the other values stay
template <- readLines(system.file("extdata", "templates", "codecheck.yml", package = "codecheck"),
                      encoding = "UTF-8")
updated <- update(template, apply_update = TRUE)
expect_true(updated$result$updated)
expect_equal(updated$lines, sub("^certificate: .*$", "certificate: 2026-041", template))
expect_true(any(grepl("Jane Doe | 2026-041", updated$said, fixed = TRUE)),
            info = "the title of the issue is shown")

# a preview changes nothing
preview <- update(template)
expect_false(preview$result$updated)
expect_equal(preview$lines, template)

# a comment behind the value stays, and only the top-level node is meant
nested <- c("---", "paper:", "  certificate: no", "  title: \u00dcber",
            "certificate: \"YYYY-NNN\" # ask the editor", "report: https://doi.org/10.5281/zenodo.1")
expect_equal(update(nested, apply_update = TRUE)$lines,
             sub("^certificate: .*$", "certificate: 2026-041 # ask the editor", nested))

# without the node it is added
missing_node <- c("---", "paper:", "  title: T")
expect_equal(update(missing_node, apply_update = TRUE)$lines, c(missing_node, "certificate: 2026-041"))

# a file without lines of its own for the fields stays as it is, and the result
# says so
elsewhere <- c("---", "{certificate: YYYY-NNN, paper: {title: T}}")
not_written <- update(elsewhere, apply_update = TRUE)
expect_false(not_written$result$updated)
expect_equal(not_written$lines, elsewhere)
expect_true(any(grepl("by hand.*2026-041", not_written$said)))

# it is added after a text block at the end, and before an end marker
block <- c("---", "paper:", "  title: T", "summary: >", "  A summary")
expect_equal(update(block, apply_update = TRUE)$lines, c(block, "certificate: 2026-041"))
expect_equal(update(c("---", "source: S", "..."), apply_update = TRUE)$lines,
             c("---", "source: S", "certificate: 2026-041", "..."))

# Windows line endings and a byte order mark stay
windows <- tempfile(fileext = ".yml")
bom <- as.raw(c(0xef, 0xbb, 0xbf))
writeBin(c(bom, charToRaw("---\r\ncertificate: YYYY-NNN\r\nsource: S\r\n")), windows)
codecheck:::set_codecheck_yml_field(windows, "certificate", "2026-041")
expect_equal(readBin(windows, "raw", 1000),
             c(bom, charToRaw("---\r\ncertificate: 2026-041\r\nsource: S\r\n")))
unlink(windows)
