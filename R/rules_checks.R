# One function per validation rule, see R/rules.R for the rule catalogue and
# R/rules_validate.R for the driver that runs them.
#
# A check function takes the validation context and returns rule_pass(),
# rule_fail() or rule_skip(). It never decides how loud the result is: the
# severity comes from the rule file, so the same function serves every
# specification version that has the rule, and a version that hardens a rule
# changes nothing here.
#
# A check that cannot reach a verdict - an API that is down, a file that is not
# on disk - returns rule_skip(). "Could not check" is not a failed check.

#' Outcome of a single rule check
#'
#' @param detail One line saying what was found, shown next to the rule.
#' @return A list with `status` and `detail`.
#' @keywords internal
#' @noRd
rule_pass <- function(detail = NULL) {
  list(status = "pass", detail = detail)
}

#' @rdname rule_pass
#' @keywords internal
#' @noRd
rule_fail <- function(detail) {
  list(status = "fail", detail = detail)
}

#' @rdname rule_pass
#' @keywords internal
#' @noRd
rule_skip <- function(detail) {
  list(status = "skip", detail = detail)
}

#' Is a value present and non-empty?
#' @keywords internal
#' @noRd
has_value <- function(value) {
  !is.null(value) && length(value) > 0 &&
    (!is.character(value) || any(nzchar(trimws(value))))
}

#' Several values where a `codecheck.yml` has one, in words
#' @keywords internal
#' @noRd
several_values <- function(value, what) {
  paste0("several values for the ", what, ", which is one: ", toString(value))
}

#' The skip for a node without one value to inspect
#'
#' Several values are the finding of one rule per node (see the callers of
#' `several_values()`), so the other rules about it skip.
#'
#' @param value The node's value
#' @param what What the node holds, e.g. `"reference"`
#' @return A skip result, or `NULL` when there is exactly one value
#' @keywords internal
#' @noRd
skip_unless_single <- function(value, what) {
  if (!has_value(value)) {
    rule_skip(paste("no", what, "to inspect"))
  } else if (length(value) > 1) {
    rule_skip(several_values(value, what))
  }
}

#' Is a reference a single http(s) URL, without surrounding text?
#' @keywords internal
#' @noRd
is_bare_url <- function(x) {
  grepl("^https?://[^[:space:]]+$", trimws(x))
}

#' Items of a `codecheck.yml` node that is a sequence of named items
#'
#' A single item can be written without the sequence dash, in which case the
#' YAML parser hands back a plain named list rather than a list of lists.
#'
#' @keywords internal
#' @noRd
as_items <- function(node) {
  if (!has_value(node)) {
    return(list())
  }
  if (!is.null(names(node))) list(node) else node
}

# --- the file itself -------------------------------------------------------

#' @keywords internal
#' @noRd
check_yaml_parses <- function(context) {
  # The encoding is checked on the raw bytes and before the parse: an invalid
  # byte inside a quoted scalar makes the YAML parser fail with a scanner error
  # rather than saying the file is not UTF-8.
  if (!is.null(context$raw_lines) && !all(validUTF8(context$raw_lines))) {
    return(rule_fail("the file is not valid UTF-8 encoded"))
  }
  if (!is.null(context$parse_error)) {
    return(rule_fail(paste("the file is not valid YAML:", context$parse_error)))
  }
  if (is.null(context$raw_lines)) rule_pass() else rule_pass("valid UTF-8 YAML")
}

#' @keywords internal
#' @noRd
check_orcid_format <- function(context) {
  # Both the paper's authors and the codecheckers, because the rule is about
  # the form of an ORCID wherever it appears in the file.
  people <- context_people(context)
  orcids <- unlist(lapply(people, function(person) person$ORCID))
  if (length(orcids) == 0) {
    return(rule_skip("no ORCID to inspect"))
  }
  malformed <- orcids[!grepl("^[0-9]{4}-[0-9]{4}-[0-9]{4}-[0-9]{3}[0-9X]$",
                             orcids, perl = TRUE)]
  if (length(malformed) > 0) {
    return(rule_fail(paste("ORCIDs must be plain and without URL prefix, but found:",
                           paste(malformed, collapse = ", "))))
  }
  # The template's placeholder has no valid check digit, and is reported by
  # CC-CFG-023 no-placeholder-values instead.
  checked <- orcids[!vapply(orcids, is_orcid_placeholder, logical(1))]
  wrong_checksum <- checked[!vapply(checked, orcid_checksum_valid, logical(1))]
  if (length(wrong_checksum) > 0) {
    return(rule_fail(paste("ORCID(s) with a wrong check digit, likely a typo:",
                           paste(wrong_checksum, collapse = ", "))))
  }
  rule_pass(paste(length(orcids), "ORCID(s)"))
}

#' Does an ORCID's last character match its check digit?
#'
#' ISO 7064 11,2 over the first fifteen digits, as described in
#' <https://support.orcid.org/hc/en-us/articles/360006897674>. Expects a
#' well-formed ORCID, see `is_orcid()`.
#'
#' @keywords internal
#' @noRd
orcid_checksum_valid <- function(orcid) {
  digits <- strsplit(gsub("-", "", orcid), "")[[1]]
  total <- 0
  for (digit in digits[1:15]) {
    total <- (total + as.integer(digit)) * 2
  }
  result <- (12 - total %% 11) %% 11
  expected <- if (result == 10) "X" else as.character(result)
  identical(digits[16], expected)
}

#' @keywords internal
#' @noRd
check_explicit_document <- function(context) {
  if (is.null(context$lines)) {
    return(rule_skip("no file on disk to inspect"))
  }
  # Directives such as %YAML 1.2, which the specification recommends, comments
  # and blank lines may come before the marker
  lines <- trimws(context$lines)
  content <- lines[nzchar(lines) & !grepl("^[#%]", lines)]
  if (length(content) > 0 && grepl("^---(\\s|$)", content[1])) {
    rule_pass()
  } else {
    rule_fail(paste("the document does not start with the marker '---'",
                    "(only directives, comments and blank lines may precede it)"))
  }
}

#' @keywords internal
#' @noRd
check_file_name_and_location <- function(context) {
  if (is.null(context$path)) {
    return(rule_skip("no file on disk to inspect"))
  }
  if (identical(basename(context$path), "codecheck.yml")) {
    rule_pass()
  } else {
    rule_fail(paste0("the file is named ", basename(context$path),
                     ", not codecheck.yml"))
  }
}

# --- manifest --------------------------------------------------------------

#' @keywords internal
#' @noRd
check_manifest_present <- function(context) {
  # The rule is about the node being there. An empty manifest is odd but not a
  # violation, and the specification does not make it one.
  if (is.null(context$yml$manifest)) {
    return(rule_fail("no root-level manifest"))
  }
  rule_pass(paste(length(as_items(context$yml$manifest)), "manifest item(s)"))
}

#' @keywords internal
#' @noRd
check_manifest_item_file <- function(context) {
  manifest <- as_items(context$yml$manifest)
  if (length(manifest) == 0) {
    return(rule_skip("no manifest to inspect"))
  }
  if (!is.null(.manifest_no_files_comment(manifest))) {
    return(rule_pass("the manifest declares a check without output files"))
  }
  without_file <- which(!vapply(manifest, function(item) has_value(item$file),
                                logical(1)))
  if (length(without_file) == 0) {
    rule_pass()
  } else {
    rule_fail(paste("manifest item(s) without a file:",
                    paste(without_file, collapse = ", ")))
  }
}

#' @keywords internal
#' @noRd
check_manifest_files_exist <- function(context) {
  if (is.null(context$bundle_dir)) {
    return(rule_skip("no bundle on disk to look in"))
  }
  files <- unlist(lapply(as_items(context$yml$manifest), function(item) item$file))
  if (length(files) == 0) {
    return(rule_skip("no manifest files to look for"))
  }
  missing <- files[!file.exists(file.path(context$bundle_dir, files))]
  if (length(missing) == 0) {
    rule_pass(paste(length(files), "manifest file(s)"))
  } else {
    rule_fail(paste("manifest file(s) not in the bundle:",
                    paste(missing, collapse = ", ")))
  }
}

#' @keywords internal
#' @noRd
check_manifest_path_relative <- function(context) {
  manifest <- as_items(context$yml$manifest)
  files <- unlist(lapply(manifest, function(item) item$file))
  if (length(files) == 0) {
    return(rule_skip("no manifest files to inspect"))
  }
  # An absolute path, a Windows drive letter or a parent-directory step all
  # leave the bundle, which is what the rule is about.
  absolute <- grepl("^(/|~|[A-Za-z]:)", files) | grepl("(^|/)\\.\\.(/|$)", files)
  if (!any(absolute)) {
    rule_pass()
  } else {
    rule_fail(paste("path(s) not relative to the bundle:",
                    paste(files[absolute], collapse = ", ")))
  }
}

#' @keywords internal
#' @noRd
check_manifest_item_comment <- function(context) {
  manifest <- as_items(context$yml$manifest)
  if (length(manifest) == 0) {
    return(rule_skip("no manifest to inspect"))
  }
  without_comment <- sum(!vapply(manifest,
                                 function(item) has_value(item$comment),
                                 logical(1)))
  if (without_comment == 0) {
    rule_pass("every manifest item has a comment")
  } else {
    rule_fail(paste(without_comment,
                    "manifest item(s) have no comment to explain them"))
  }
}

# --- codechecker and report ------------------------------------------------

#' @keywords internal
#' @noRd
check_codechecker_present <- function(context) {
  codecheckers <- as_items(context$yml$codechecker)
  if (length(codecheckers) > 0) {
    rule_pass(paste(length(codecheckers), "codechecker(s)"))
  } else {
    rule_fail("no codechecker recorded")
  }
}

#' @keywords internal
#' @noRd
check_codechecker_name <- function(context) {
  codecheckers <- as_items(context$yml$codechecker)
  if (length(codecheckers) == 0) {
    return(rule_skip("no codechecker to inspect"))
  }
  without_name <- which(!vapply(codecheckers,
                                function(person) has_value(person$name),
                                logical(1)))
  if (length(without_name) == 0) {
    rule_pass()
  } else {
    rule_fail(paste("codechecker(s) without a name:",
                    paste(without_name, collapse = ", ")))
  }
}

#' @keywords internal
#' @noRd
check_codechecker_orcid <- function(context) {
  codecheckers <- as_items(context$yml$codechecker)
  if (length(codecheckers) == 0) {
    return(rule_skip("no codechecker to inspect"))
  }
  without_orcid <- which(!vapply(codecheckers,
                                 function(person) has_value(person$ORCID),
                                 logical(1)))
  if (length(without_orcid) == 0) {
    rule_pass()
  } else {
    rule_fail(paste("codechecker(s) without an ORCID:",
                    paste(without_orcid, collapse = ", ")))
  }
}

#' @keywords internal
#' @noRd
check_report_present <- function(context) {
  report <- context$yml$report
  if (!has_value(report)) {
    rule_fail("no report identifier")
  } else if (length(report) > 1) {
    rule_fail(several_values(report, "report identifier"))
  } else {
    rule_pass(as.character(report))
  }
}

#' @keywords internal
#' @noRd
check_report_resolvable <- function(context) {
  report <- context$yml$report
  skip <- skip_unless_single(report, "report identifier")
  if (!is.null(skip)) {
    return(skip)
  }
  if (!grepl("^https?://", report)) {
    return(rule_fail(paste0("'", report, "' is not a resolvable URL")))
  }
  url_resolves(report)
}

#' @keywords internal
#' @noRd
check_report_doi_not_placeholder <- function(context) {
  report <- context$yml$report
  skip <- skip_unless_single(report, "report identifier")
  if (!is.null(skip)) {
    return(skip)
  }
  if (is_doi_placeholder(report)) {
    rule_fail(paste0("'", report, "' is a placeholder"))
  } else {
    rule_pass()
  }
}

# --- specification version -------------------------------------------------

#' @keywords internal
#' @noRd
check_version_present <- function(context) {
  if (has_value(context$yml$version)) {
    rule_pass(as.character(context$yml$version))
  } else {
    rule_fail(paste0("no version node; the newest specification (",
                     codecheck_spec_versions()[1], ") is assumed"))
  }
}

#' @keywords internal
#' @noRd
check_version_known <- function(context) {
  version <- context$yml$version
  if (!has_value(version)) {
    return(rule_skip("no version node to inspect"))
  }
  if (length(version) > 1) {
    return(rule_fail(several_values(version, "version")))
  }
  if (is.na(spec_version_from_url(version))) {
    rule_fail(paste0("'", version, "' is not a published specification version"))
  } else {
    rule_pass()
  }
}

# --- paper metadata --------------------------------------------------------

#' @keywords internal
#' @noRd
check_paper_present <- function(context) {
  if (has_value(context$yml$paper)) {
    rule_pass()
  } else {
    rule_fail("no paper metadata")
  }
}

#' @keywords internal
#' @noRd
check_paper_title <- function(context) {
  if (!has_value(context$yml$paper)) {
    return(rule_skip("no paper metadata to inspect"))
  }
  if (has_value(context$yml$paper$title)) {
    rule_pass()
  } else {
    rule_fail("the paper has no title")
  }
}

#' @keywords internal
#' @noRd
check_paper_authors <- function(context) {
  if (!has_value(context$yml$paper)) {
    return(rule_skip("no paper metadata to inspect"))
  }
  authors <- as_items(context$yml$paper$authors)
  if (length(authors) > 0) {
    rule_pass(paste(length(authors), "author(s)"))
  } else {
    rule_fail("the paper has no authors")
  }
}

#' @keywords internal
#' @noRd
check_paper_author_name <- function(context) {
  authors <- as_items(context$yml$paper$authors)
  if (length(authors) == 0) {
    return(rule_skip("no authors to inspect"))
  }
  without_name <- which(!vapply(authors,
                                function(person) has_value(person$name),
                                logical(1)))
  if (length(without_name) == 0) {
    rule_pass()
  } else {
    rule_fail(paste("author(s) without a name:",
                    paste(without_name, collapse = ", ")))
  }
}

#' @keywords internal
#' @noRd
check_paper_author_orcid <- function(context) {
  authors <- as_items(context$yml$paper$authors)
  if (length(authors) == 0) {
    return(rule_skip("no authors to inspect"))
  }
  without_orcid <- which(!vapply(authors,
                                 function(person) has_value(person$ORCID),
                                 logical(1)))
  if (length(without_orcid) == 0) {
    rule_pass()
  } else {
    rule_fail(paste("author(s) without an ORCID:",
                    paste(without_orcid, collapse = ", ")))
  }
}

#' @keywords internal
#' @noRd
check_paper_reference <- function(context) {
  if (has_value(context$yml$paper$reference)) {
    rule_pass(as.character(context$yml$paper$reference))
  } else {
    rule_fail("the paper has no reference")
  }
}

#' @keywords internal
#' @noRd
check_reference_is_url <- function(context) {
  reference <- context$yml$paper$reference
  if (!has_value(reference)) {
    return(rule_skip("no reference to inspect"))
  }
  if (length(reference) > 1) {
    return(rule_fail(several_values(reference, "reference")))
  }
  if (is_bare_url(reference)) {
    rule_pass()
  } else {
    rule_fail(paste0("'", reference,
                     "' is not a bare URL; tools do not extract a URL from",
                     " surrounding text"))
  }
}

#' @keywords internal
#' @noRd
check_reference_prefers_doi <- function(context) {
  reference <- context$yml$paper$reference
  skip <- skip_unless_single(reference, "reference")
  if (!is.null(skip)) {
    return(skip)
  }
  if (grepl("doi\\.org/|^doi:|^10\\.[0-9]{4,}/", reference)) {
    rule_pass()
  } else {
    rule_fail("the reference is not a DOI, which is preferred for long-term availability")
  }
}

#' @keywords internal
#' @noRd
check_reference_not_bare_pdf <- function(context) {
  reference <- context$yml$paper$reference
  skip <- skip_unless_single(reference, "reference")
  if (!is.null(skip)) {
    return(skip)
  }
  if (!is_pdf_link(reference)) {
    return(rule_pass())
  }
  if (is_web_archive_link(reference)) {
    # Reported by CC-CFG-031 instead, which is advisory: an archived snapshot
    # is what the specification asks for where nothing better exists.
    rule_pass("a PDF link, but an archived one")
  } else {
    rule_fail(paste0("'", reference,
                     "' is a direct PDF link; prefer a DOI or a landing page"))
  }
}

#' @keywords internal
#' @noRd
check_reference_pdf_is_archived <- function(context) {
  reference <- context$yml$paper$reference
  skip <- skip_unless_single(reference, "reference")
  if (!is.null(skip)) {
    return(skip)
  }
  if (!is_pdf_link(reference)) {
    return(rule_skip("the reference is not a PDF link"))
  }
  if (is_web_archive_link(reference)) {
    rule_pass("archived snapshot of a PDF")
  } else {
    rule_fail("a direct PDF link that is not archived; a Wayback Machine snapshot lasts longer")
  }
}

#' The paper's reference-other entries, and whether they form a sequence
#'
#' The YAML parser turns a sequence of plain URLs into a character vector, the
#' same as a single scalar, so a one-entry sequence and a bare URL would look
#' alike. A file on disk is told apart by `context$yml_seq`, see
#' `rules_context()`; a configuration in memory has no such distinction left,
#' so an unnamed vector counts as a sequence there.
#'
#' @return `NULL` without reference-other, otherwise a list of `is_sequence`
#'   and the `entries` as a character vector.
#' @keywords internal
#' @noRd
reference_other <- function(context) {
  other <- context$yml$paper[["reference-other"]]
  if (is.null(other)) {
    return(NULL)
  }
  from_file <- !is.null(context$yml_seq)
  if (from_file) other <- context$yml_seq$paper[["reference-other"]]
  is_sequence <- is.null(names(other)) &&
    (is.list(other) || (!from_file && is.atomic(other)))
  # An item that is itself a map or a list is not a reference, and must not be
  # flattened into the URL it may contain: written out as YAML flow, it fails
  # the URL form check like any other text.
  entries <- if (is.list(other)) {
    vapply(other, function(item) {
      if (is.character(item) && length(item) == 1 && is.null(names(item))) item
      else trimws(gsub("\n", " ", yaml::as.yaml(item), fixed = TRUE))
    }, character(1), USE.NAMES = FALSE)
  } else {
    as.character(other)
  }
  list(is_sequence = is_sequence, entries = entries)
}

#' @keywords internal
#' @noRd
check_reference_other_is_list <- function(context) {
  other <- reference_other(context)
  if (is.null(other)) {
    return(rule_skip("no reference-other"))
  }
  if (other$is_sequence) {
    rule_pass(paste(length(other$entries), "further reference(s)"))
  } else {
    rule_fail("reference-other is not a sequence")
  }
}

#' @keywords internal
#' @noRd
check_reference_other_item_form <- function(context) {
  other <- reference_other(context)
  if (is.null(other) || !other$is_sequence) {
    return(rule_skip("no reference-other sequence"))
  }
  entries <- other$entries
  not_url <- entries[!is_bare_url(entries)]
  if (length(not_url) == 0) {
    rule_pass()
  } else {
    rule_fail(paste("reference-other entries that are not resolvable URLs:",
                    paste(not_url, collapse = ", ")))
  }
}

#' @keywords internal
#' @noRd
check_reference_other_prefers_doi <- function(context) {
  other <- reference_other(context)
  if (is.null(other) || !other$is_sequence) {
    return(rule_skip("no reference-other sequence"))
  }
  entries <- trimws(other$entries)
  # entries that are not URLs at all are CC-CFG-030's to report
  urls <- entries[is_bare_url(entries)]
  not_doi <- urls[is.na(vapply(urls, normalize_work_key, character(1)))]
  if (length(not_doi) == 0) {
    rule_pass()
  } else {
    rule_fail(paste("reference-other entries that are not DOIs:",
                    paste(not_doi, collapse = ", ")))
  }
}

#' @keywords internal
#' @noRd
check_reference_other_not_reference <- function(context) {
  other <- reference_other(context)
  if (is.null(other) || !other$is_sequence) {
    return(rule_skip("no reference-other sequence"))
  }
  # the same identity rendering drops repeats by, see reference_key()
  entries <- reference_key(other$entries)
  reference <- context$yml$paper$reference
  reference <- if (is.character(reference) && length(reference) == 1) reference_key(reference) else NA
  repeats <- other$entries[duplicated(entries) | (!is.na(reference) & entries == reference)]
  if (length(repeats) == 0) {
    rule_pass()
  } else {
    rule_fail(paste("reference-other entries that repeat paper.reference or another entry:",
                    paste(unique(repeats), collapse = ", ")))
  }
}

# --- certificate and summary -----------------------------------------------

#' @keywords internal
#' @noRd
check_summary_present <- function(context) {
  if (has_value(context$yml$summary)) {
    rule_pass()
  } else {
    rule_fail("no summary of the check")
  }
}

#' @keywords internal
#' @noRd
check_certificate_present <- function(context) {
  if (has_value(context$yml$certificate)) {
    rule_pass(as.character(context$yml$certificate))
  } else {
    rule_fail("no certificate identifier")
  }
}

#' @keywords internal
#' @noRd
check_certificate_id_format <- function(context) {
  certificate <- context$yml$certificate
  if (!has_value(certificate)) {
    return(rule_skip("no certificate identifier to inspect"))
  }
  if (length(certificate) > 1) {
    return(rule_fail(several_values(certificate, "certificate identifier")))
  }
  if (grepl("^[0-9]{4}-[0-9]{3}$", certificate)) {
    rule_pass()
  } else {
    rule_fail(paste0("'", certificate, "' is not of the form YYYY-NNN"))
  }
}

#' @keywords internal
#' @noRd
check_certificate_matches_reserved <- function(context) {
  # rule: CC-CFG-034 certificate-matches-reserved
  certificate <- context$yml$certificate
  skip <- skip_unless_single(certificate, "certificate identifier")
  if (!is.null(skip)) {
    return(skip)
  }
  if (is.null(context$issue)) {
    return(rule_skip("no register issue given to read the reserved identifier from"))
  }
  issue <- tryCatch(register_github_issue(context$issue), error = function(e) NULL)
  if (is.null(issue)) {
    return(rule_skip(paste0("could not read register issue #", context$issue)))
  }
  reserved <- tryCatch(issue_reserved_certificate(issue), error = function(e) e)
  if (inherits(reserved, "error")) {
    return(rule_skip(paste0("could not read what register issue #", context$issue, " reserves: ",
                            conditionMessage(reserved))))
  }
  if (is.na(reserved)) {
    return(rule_skip(paste0("register issue #", context$issue, " reserves no identifier")))
  }
  certificate <- trimws(certificate)
  if (certificate == reserved) {
    rule_pass()
  } else {
    rule_fail(paste0("the file says certificate ", certificate, ", and register issue #",
                     context$issue, " reserved ", reserved))
  }
}

#' One issue of the register repository
#' @keywords internal
#' @noRd
register_github_issue <- function(number) {
  gh::gh("GET /repos/codecheckers/register/issues/{number}", number = number)
}

#' The comments of one issue of the register repository, oldest first
#' @keywords internal
#' @noRd
register_github_issue_comments <- function(number) {
  gh::gh("GET /repos/codecheckers/register/issues/{number}/comments", number = number,
         per_page = 100, .limit = Inf)
}

#' The label names of an issue as the GitHub API returns it
#' @keywords internal
#' @noRd
issue_label_names <- function(issue) {
  vapply(issue$labels, function(l) as.character(l$name), character(1))
}

#' The label of a register issue whose title reserves a certificate identifier
#' @keywords internal
#' @noRd
ID_ASSIGNED_LABEL <- "id assigned"

#' The certificate identifier a register issue reserves, see `CC-CFG-034`
#'
#' As chekhov's `heldCertificate()`: the one in the bot's record on the issue, or
#' else the one after the last `|` of the title, `Author names | YYYY-NNN`, when
#' the issue is labelled `id assigned`.
#'
#' @param issue The issue as the GitHub API returns it
#' @return The identifier, or `NA` when none is known to be reserved. An error
#'   when the comments or the record cannot be read.
#' @keywords internal
#' @noRd
issue_reserved_certificate <- function(issue) {
  comments <- register_github_issue_comments(issue$number)
  recorded <- chekhov_record(comments, issue$number)$roles$certificate
  if (has_value(recorded)) {
    if (!is.character(recorded) || length(recorded) > 1) {
      stop("the bot's record does not hold one identifier")
    }
    return(trimws(recorded))
  }
  in_place <- "^.*\\|\\s*([0-9]{4}-[0-9]{3})\\s*$"
  if (!ID_ASSIGNED_LABEL %in% tolower(issue_label_names(issue)) || !grepl(in_place, issue$title)) {
    return(NA_character_)
  }
  sub(in_place, "\\1", issue$title)
}

#' The record the chekhov bot keeps of a check, see its `internal/people/record.go`
#'
#' A JSON payload in an HTML comment that opens the oldest such comment by the
#' bot. The record is signed, but the signature is not verified here: somebody
#' with write access to the register could have edited it, as they could the
#' title and the labels.
#'
#' @param comments The comments of the issue as the GitHub API returns them
#' @param number The issue's number
#' @return The parsed record, `NULL` without one. An error for a record that is
#'   unreadable, of a newer format or of another check.
#' @keywords internal
#' @noRd
chekhov_record <- function(comments, number) {
  # "roles" is how the record was marked before it held the identifier
  marker <- "^\\s*<!-- chekhov:(record|roles) "
  for (comment in comments) {
    if (!identical(tolower(comment$user$login), CHEKHOV_LOGIN) || !isTRUE(grepl(marker, comment$body))) next
    payload <- sub(marker, "", sub(" -->.*$", "", comment$body))
    record <- tryCatch(jsonlite::parse_json(payload, simplifyVector = TRUE), error = function(e) NULL)
    if (!is.list(record)) {
      stop("the bot's record is not readable")
    }
    if (!isTRUE(record$v <= 1)) {
      stop("the bot's record has a format this version does not know")
    }
    if (!identical(tolower(record$check), paste0("codecheckers/register#", number))) {
      stop("the bot's record is of another check, ", record$check)
    }
    return(record)
  }
  NULL
}

#' The GitHub account of the chekhov bot
#' @keywords internal
#' @noRd
CHEKHOV_LOGIN <- "chekhovbot"

#' @keywords internal
#' @noRd
check_no_placeholder_values <- function(context) {
  # The template this package writes uses FIXME, and a certificate that keeps
  # one has not been filled in. is_doi_placeholder() covers the report DOI,
  # which has placeholder forms of its own.
  flat <- unlist(context$yml)
  flat <- flat[is.character(flat)]
  placeholders <- flat[grepl("FIXME|TODO|XXXX|0000-0000-0000-0000", flat)]
  if (has_value(context$yml$report)) {
    reports <- as.character(context$yml$report)
    placeholders <- c(placeholders, reports[vapply(reports, is_doi_placeholder, logical(1))])
  }
  placeholders <- unique(placeholders)
  if (length(placeholders) == 0) {
    rule_pass()
  } else {
    rule_fail(paste("placeholder value(s) left in the file:",
                    paste(placeholders, collapse = ", ")))
  }
}


# --- the bundle on disk ----------------------------------------------------

#' @keywords internal
#' @noRd
check_codecheck_directory_present <- function(context) {
  if (is.null(context$bundle_dir)) {
    return(rule_skip("no bundle on disk to inspect"))
  }
  directories <- file.path(context$bundle_dir, c("codecheck", ".codecheck"))
  if (any(dir.exists(directories))) {
    rule_pass(basename(directories[dir.exists(directories)][1]))
  } else {
    rule_fail("the bundle has no codecheck/ or .codecheck/ directory")
  }
}

#' @keywords internal
#' @noRd
check_report_file_present <- function(context) {
  if (is.null(context$bundle_dir)) {
    return(rule_skip("no bundle on disk to inspect"))
  }
  directories <- file.path(context$bundle_dir, c("codecheck", ".codecheck"))
  directories <- directories[dir.exists(directories)]
  if (length(directories) == 0) {
    return(rule_skip("no codecheck/ directory to look in"))
  }
  reports <- list.files(directories, pattern = "\\.pdf$", ignore.case = TRUE)
  if (length(reports) > 0) {
    rule_pass(paste(reports, collapse = ", "))
  } else {
    rule_fail("no certificate report in the codecheck/ directory")
  }
}

#' @keywords internal
#' @noRd
check_licence_present <- function(context) {
  if (is.null(context$bundle_dir)) {
    return(rule_skip("no bundle on disk to inspect"))
  }
  licences <- list.files(context$bundle_dir,
                         pattern = "^(LICEN[CS]E|COPYING)(\\..*)?$",
                         ignore.case = TRUE)
  if (length(licences) > 0) {
    rule_pass(paste(licences, collapse = ", "))
  } else {
    rule_fail("the repository under check states no licence")
  }
}

#' @keywords internal
#' @noRd
check_reference_other_resolves <- function(context) {
  other <- reference_other(context)
  if (is.null(other) || !other$is_sequence) {
    return(rule_skip("no reference-other sequence"))
  }
  entries <- other$entries
  entries <- entries[grepl("^https?://", entries)]
  if (length(entries) == 0) {
    return(rule_skip("no reference-other entry to resolve"))
  }
  results <- lapply(entries, url_resolves)
  failed <- entries[vapply(results, function(r) r$status == "fail", logical(1))]
  if (length(failed) > 0) {
    return(rule_fail(paste("reference-other entries that do not resolve:",
                           paste(failed, collapse = ", "))))
  }
  if (all(vapply(results, function(r) r$status == "skip", logical(1)))) {
    return(rule_skip("could not reach any reference-other entry"))
  }
  rule_pass()
}

# --- external records: ORCID and OpenAlex ---------------------------------

#' @keywords internal
#' @noRd
check_orcid_resolves <- function(context) {
  people <- context_people(context)
  people <- people[vapply(people, function(p) is_orcid(p$ORCID), logical(1))]
  # The template's placeholder is well-formed but no one's ORCID; it is reported
  # by CC-CFG-023 no-placeholder-values, not looked up.
  people <- people[!vapply(people, function(p) is_orcid_placeholder(p$ORCID), logical(1))]
  if (length(people) == 0) {
    return(rule_skip("no well-formed ORCID to look up"))
  }
  orcids <- unique(vapply(people, function(p) p$ORCID, character(1)))
  records <- lapply(orcids, context_orcid, context = context)
  status <- vapply(records, function(r) r$status, character(1))

  if (any(status == "not_found")) {
    return(rule_fail(paste("ORCID(s) with no record:",
                           paste(orcids[status == "not_found"], collapse = ", "))))
  }
  if (all(status == "unreachable")) {
    return(rule_skip(paste("could not reach the ORCID API:",
                           records[[1]]$detail)))
  }
  unreachable <- sum(status == "unreachable")
  rule_pass(paste0(sum(status == "ok"), " ORCID record(s)",
                   if (unreachable > 0) paste0(", ", unreachable, " not reachable") else ""))
}

#' @keywords internal
#' @noRd
check_orcid_name_match <- function(context) {
  people <- context_people(context)
  people <- people[vapply(people, function(p) {
    is_orcid(p$ORCID) && !is_orcid_placeholder(p$ORCID) && has_value(p$name)
  }, logical(1))]
  if (length(people) == 0) {
    return(rule_skip("no named person with a well-formed ORCID"))
  }

  compared <- 0
  mismatches <- character(0)
  for (person in people) {
    record <- context_orcid(context, person$ORCID)
    # A record that cannot be read, or one whose name is not public, gives
    # nothing to compare against.
    if (record$status != "ok" || is.null(record$name)) next
    compared <- compared + 1
    if (!names_match(person$name, record$name)) {
      mismatches <- c(mismatches, paste0(person$name, " (", person$ORCID,
                                         ") is '", record$name, "' on ORCID"))
    }
  }

  if (length(mismatches) > 0) {
    return(rule_fail(paste(mismatches, collapse = "; ")))
  }
  if (compared == 0) {
    return(rule_skip("no public ORCID name to compare against"))
  }
  rule_pass(paste(compared, "name(s) match"))
}

#' @keywords internal
#' @noRd
check_paper_reference_resolves <- function(context) {
  paper <- context_paper_metadata(context)
  switch(paper$status,
    ok = rule_pass(paste(c(paste("OpenAlex record for", paper$doi), paper$detail),
                         collapse = "; ")),
    unindexed = rule_pass(paste(paper$doi, "resolves, but is not in OpenAlex")),
    not_found = rule_fail(paste(paper$doi, "is not a registered DOI")),
    not_doi = url_resolves(paper$reference),
    rule_skip(paper$detail)
  )
}

#' @keywords internal
#' @noRd
check_reference_other_openalex_copies <- function(context) {
  paper <- context_paper_metadata(context)
  if (paper$status != "ok") {
    return(rule_skip(paper_metadata_skip_detail(paper)))
  }
  other <- reference_other(context)
  if (!is.null(other) && !other$is_sequence) {
    return(rule_skip("reference-other is not a sequence, see CC-CFG-029"))
  }
  entries <- if (is.null(other)) character(0) else other$entries
  missing <- missing_reference_other_dois(paper$record$dois, context$yml$paper$reference, entries)
  if (length(missing) == 0) {
    return(rule_pass())
  }
  rule_fail(paste("OpenAlex lists further DOIs of the work; if they are copies of it, add to",
                  "reference-other:", paste(missing, collapse = ", ")))
}

#' @keywords internal
#' @noRd
check_paper_title_match <- function(context) {
  paper <- context_paper_metadata(context)
  if (paper$status != "ok") {
    return(rule_skip(paper_metadata_skip_detail(paper)))
  }
  local <- context$yml$paper$title
  remote <- unlist(paper$record$title)
  if (!has_value(local) || !has_value(remote)) {
    return(rule_skip("no title to compare"))
  }
  here <- normalize_title_for_comparison(local)
  there <- normalize_title_for_comparison(remote[1])
  if (identical(here, there)) {
    return(rule_pass())
  }
  mismatch <- paste0("'", local, "' is '", remote[1], "' on OpenAlex")
  # OpenAlex holds only the main title, Crossref and DataCite the subtitle
  # separately (codecheckers/codecheck#96). They are asked only when something
  # follows the main title here.
  if (!startsWith(here, paste0(there, " "))) {
    return(rule_fail(mismatch))
  }
  registered <- lookup_registered_subtitle(paper$doi)
  if (!is.null(registered$skip)) {
    return(rule_skip(paste0("the title extends OpenAlex's '", remote[1], "', and ",
                            registered$skip)))
  }
  registry <- registered$registry
  subtitles <- registered$subtitles
  full_titles <- vapply(paste(remote[1], subtitles), normalize_title_for_comparison,
                        character(1), USE.NAMES = FALSE)
  if (here %in% full_titles) {
    return(rule_pass(paste0("title matches OpenAlex's with ", registry, "'s subtitle")))
  }
  if (length(subtitles) > 0) {
    mismatch <- paste0(mismatch, ", with subtitle '",
                       paste(subtitles, collapse = "' or '"), "' on ", registry)
  }
  rule_fail(mismatch)
}

#' The subtitle(s) registered for a DOI
#'
#' Asks the DOI's registration agency, Crossref or DataCite (e.g. for Zenodo
#' and OSF DOIs).
#'
#' @return A list of the `registry` and its `subtitles`, a character vector that
#'   is empty when there is no subtitle, or of `skip`, why the subtitle could
#'   not be checked.
#' @keywords internal
#' @noRd
lookup_registered_subtitle <- function(doi) {
  agency <- lookup_registration_agency(doi)
  if (is.null(agency) || is.na(agency)) {
    return(list(skip = "the DOI's registration agency could not be determined"))
  }
  encoded <- utils::URLencode(doi, reserved = TRUE)
  subtitles <- switch(agency,
    Crossref = registry_subtitles(
      paste0("https://api.crossref.org/works/", encoded),
      function(body) if (is.list(body$message)) as.character(unlist(body$message$subtitle))),
    DataCite = registry_subtitles(
      paste0("https://api.datacite.org/dois/", encoded),
      function(body) {
        if (!is.list(body$data$attributes)) return(NULL)
        as.character(unlist(lapply(body$data$attributes$titles, function(t) {
          if (identical(t$titleType, "Subtitle")) t$title
        })))
      }),
    return(list(skip = paste0("subtitles of ", agency, " DOIs are not checked"))))
  if (is.null(subtitles)) {
    return(list(skip = paste0("the subtitle could not be read from ", agency)))
  }
  list(registry = agency, subtitles = subtitles)
}

#' The registration agency of a DOI, e.g. "Crossref"
#'
#' @return The agency; `NA` when doi.org answers that the DOI has none, as it
#'   does with "DOI does not exist" or "Invalid DOI"; `NULL` when it could not
#'   be asked or answered something unexpected
#' @keywords internal
#' @noRd
lookup_registration_agency <- function(doi) {
  response <- tryCatch(codecheck_GET_retry(paste0("https://doi.org/doiRA/", doi)),
                       error = function(e) NULL)
  if (is.null(response) || httr::status_code(response) != 200) {
    return(NULL)
  }
  tryCatch({
    answer <- jsonlite::fromJSON(httr::content(response, as = "text", encoding = "UTF-8"),
                                 simplifyVector = FALSE)[[1]]
    agency <- answer$RA
    if (is.character(agency) && length(agency) == 1) {
      agency
    } else if (is.character(answer$status) && length(answer$status) == 1) {
      NA_character_
    } else {
      NULL
    }
  }, error = function(e) NULL)
}

#' The subtitles a registry's JSON record holds, picked by `extract`
#'
#' @return A character vector, or `NULL` when the registry could not be reached,
#'   has no record or answered something unexpected.
#' @keywords internal
#' @noRd
registry_subtitles <- function(url, extract) {
  response <- tryCatch(codecheck_GET(url), error = function(e) NULL)
  if (is.null(response) || httr::status_code(response) != 200) {
    return(NULL)
  }
  tryCatch(extract(jsonlite::fromJSON(
    httr::content(response, as = "text", encoding = "UTF-8"), simplifyVector = FALSE)),
    error = function(e) NULL)
}

#' @keywords internal
#' @noRd
check_paper_author_count_match <- function(context) {
  paper <- context_paper_metadata(context)
  if (paper$status != "ok") {
    return(rule_skip(paper_metadata_skip_detail(paper)))
  }
  local <- as_items(context$yml$paper$authors)
  remote <- paper$record$author
  if (length(local) == 0 || length(remote) == 0) {
    return(rule_skip("no authors to compare"))
  }
  if (length(local) == length(remote)) {
    rule_pass(paste(length(local), "author(s)"))
  } else {
    rule_fail(paste(length(local), "author(s) here,", length(remote), "on OpenAlex"))
  }
}

#' @keywords internal
#' @noRd
check_paper_author_name_match <- function(context) {
  paper <- context_paper_metadata(context)
  if (paper$status != "ok") {
    return(rule_skip(paper_metadata_skip_detail(paper)))
  }
  local <- as_items(context$yml$paper$authors)
  remote <- paper$record$author
  # Compared by position, as far as both lists go: the count is CC-MET-006.
  pairs <- seq_len(min(length(local), length(remote)))
  pairs <- pairs[vapply(pairs, function(i) has_value(local[[i]]$name), logical(1))]
  if (length(pairs) == 0) {
    return(rule_skip("no author names to compare"))
  }
  mismatches <- character(0)
  for (i in pairs) {
    remote_name <- remote[[i]]$name
    if (!names_match(local[[i]]$name, remote_name)) {
      mismatches <- c(mismatches, paste0("author ", i, " '", local[[i]]$name,
                                         "' is '", remote_name, "' on OpenAlex"))
    }
  }
  if (length(mismatches) == 0) {
    rule_pass(paste(length(pairs), "name(s) match"))
  } else {
    rule_fail(paste(mismatches, collapse = "; "))
  }
}

#' @keywords internal
#' @noRd
check_paper_author_orcid_match <- function(context) {
  paper <- context_paper_metadata(context)
  if (paper$status != "ok") {
    return(rule_skip(paper_metadata_skip_detail(paper)))
  }
  local <- as_items(context$yml$paper$authors)
  remote <- paper$record$author
  # Only where both sides give an ORCID: an ORCID the publisher did not
  # deposit is not a mismatch.
  pairs <- seq_len(min(length(local), length(remote)))
  pairs <- pairs[vapply(pairs, function(i) {
    has_value(local[[i]]$ORCID) && has_value(remote[[i]]$ORCID)
  }, logical(1))]
  if (length(pairs) == 0) {
    return(rule_skip("no author with an ORCID both here and on OpenAlex"))
  }
  mismatches <- character(0)
  for (i in pairs) {
    here <- strip_orcid_prefix(local[[i]]$ORCID)
    there <- strip_orcid_prefix(remote[[i]]$ORCID)
    if (!identical(here, there)) {
      mismatches <- c(mismatches, paste0("author ", i, " ", here, " is ",
                                         there, " on OpenAlex"))
    }
  }
  if (length(mismatches) == 0) {
    rule_pass(paste(length(pairs), "ORCID(s) match"))
  } else {
    rule_fail(paste(mismatches, collapse = "; "))
  }
}

#' The people whose ORCIDs the ORCID rules look at
#'
#' The paper's authors and the codecheckers, unless `context$people` narrows it
#' to one group, as `validate_codecheck_yml_orcid()` does on request.
#'
#' @keywords internal
#' @noRd
context_people <- function(context) {
  groups <- if (is.null(context$people)) c("authors", "codecheckers") else context$people
  c(if ("authors" %in% groups) as_items(context$yml$paper$authors),
    if ("codecheckers" %in% groups) as_items(context$yml$codechecker))
}

#' One ORCID record, requested once per validation run
#'
#' Uses the public ORCID API, which reads any record without a token.
#' Authenticated access would only add the authenticated user's own record.
#'
#' @return A list with `status` (`"ok"`, `"not_found"` or `"unreachable"`),
#'   `name` (`NULL` when the record has no public name) and `detail`.
#' @keywords internal
#' @noRd
context_orcid <- function(context, orcid) {
  key <- paste0("orcid:", orcid)
  if (!is.null(context$lookups[[key]])) {
    return(context$lookups[[key]])
  }

  url <- paste0("https://pub.orcid.org/v3.0/", orcid, "/person")
  response <- tryCatch(
    codecheck_GET(url, httr::add_headers(Accept = "application/json")),
    error = function(e) e)

  record <- if (inherits(response, "error")) {
    list(status = "unreachable", name = NULL, detail = conditionMessage(response))
  } else if (httr::status_code(response) == 404) {
    list(status = "not_found", name = NULL, detail = paste(orcid, "has no record"))
  } else if (httr::status_code(response) != 200) {
    # Rate limits and server errors say nothing about the ORCID.
    list(status = "unreachable", name = NULL,
         detail = paste("the ORCID API answered", httr::status_code(response)))
  } else {
    person <- tryCatch(
      jsonlite::fromJSON(httr::content(response, as = "text", encoding = "UTF-8"),
                         simplifyVector = FALSE),
      error = function(e) NULL)
    given <- person$name$`given-names`$value
    family <- person$name$`family-name`$value
    name <- if (is.null(given) && is.null(family)) NULL else trimws(paste(given, family))
    list(status = "ok", name = name, detail = NULL)
  }

  assign(key, record, envir = context$lookups)
  record
}

#' What OpenAlex knows about the paper, requested once per validation run
#'
#' OpenAlex rather than Crossref because Crossref stopped answering the
#' question: of ten register DOIs sampled, Crossref had seven records (the
#' arXiv DOIs are DataCite, not Crossref) and an ORCID for seven authors of
#' twenty-seven, against OpenAlex's nine records and twenty ORCIDs of
#' thirty-two, see codecheckers/codecheck#92. A DOI OpenAlex does not index is
#' looked up in the DOI handle system before it is called unregistered.
#'
#' @return A list with `status`, one of `"ok"` (with `record`), `"unindexed"`
#'   (registered, but not in OpenAlex), `"not_found"`, `"not_doi"` (with
#'   `reference`), `"none"`, `"placeholder"` or `"unreachable"`, plus `doi`
#'   and `detail`.
#' @keywords internal
#' @noRd
context_paper_metadata <- function(context) {
  if (!is.null(context$lookups$paper_metadata)) {
    return(context$lookups$paper_metadata)
  }
  result <- lookup_openalex_paper(context$yml$paper$reference)
  assign("paper_metadata", result, envir = context$lookups)
  result
}

#' @keywords internal
#' @noRd
lookup_openalex_paper <- function(reference) {
  if (!has_value(reference)) {
    return(list(status = "none", detail = "no paper reference"))
  }
  if (length(reference) > 1) {
    return(list(status = "several", detail = several_values(reference, "reference")))
  }
  reference <- trimws(as.character(reference))
  if (grepl("FIXME|TODO|template|example", reference, ignore.case = TRUE)) {
    return(list(status = "placeholder",
                detail = "the paper reference is a placeholder"))
  }
  doi <- doi_from_reference(reference)
  if (is.na(doi)) {
    return(list(status = "not_doi", reference = reference,
                detail = "the paper reference is not a DOI"))
  }

  # The filter first, because a DOI that OpenAlex holds twice - it happens - is
  # then a list of two rather than an error. It only matches a record's own
  # DOI, though; /works/doi: also answers for the DOIs of a record's further
  # copies, such as the version DOI of a Zenodo record whose own DOI is the
  # concept DOI (2024-016).
  search <- get_openalex_json(paste0("https://api.openalex.org/works?filter=doi:",
                                     utils::URLencode(doi, reserved = TRUE)), doi)
  if (search$status == "failed") {
    return(list(status = "unreachable", doi = doi, detail = search$detail))
  }
  results <- search$body$results
  if (length(results) > 0) {
    return(list(status = "ok", doi = doi,
                record = openalex_paper_record(results[[1]]),
                # Several records for one DOI means the comparisons ran
                # against whichever OpenAlex listed first, which is worth
                # saying rather than deciding silently.
                detail = if (length(results) > 1) {
                  paste("OpenAlex has", length(results), "records for", doi,
                        "- compared with the first")
                }))
  }
  copy <- get_openalex_json(paste0("https://api.openalex.org/works/doi:",
                                   utils::URLencode(doi, reserved = TRUE)), doi)
  if (copy$status == "failed") {
    return(list(status = "unreachable", doi = doi, detail = copy$detail))
  }
  if (copy$status == "found" && !is.null(copy$body$id)) {
    record_doi <- doi_from_reference(copy$body$doi %||% "")
    return(list(status = "ok", doi = doi, record = openalex_paper_record(copy$body),
                detail = if (!identical(tolower(record_doi), tolower(doi))) {
                  paste0("a copy in ", sub("^https?://openalex\\.org/", "", copy$body$id),
                         if (!is.na(record_doi)) paste(" with DOI", record_doi))
                }))
  }

  handle <- tryCatch(
    codecheck_GET(paste0("https://doi.org/api/handles/", doi)),
    error = function(e) e)
  if (inherits(handle, "error") ||
      !httr::status_code(handle) %in% c(200, 404)) {
    return(list(status = "unreachable", doi = doi,
                detail = paste(doi, "is not in OpenAlex and doi.org could not be reached")))
  }
  if (httr::status_code(handle) == 200) {
    list(status = "unindexed", doi = doi, detail = paste(doi, "is not in OpenAlex"))
  } else {
    list(status = "not_found", doi = doi, detail = paste(doi, "is not a registered DOI"))
  }
}

#' An OpenAlex API answer, parsed
#'
#' @return A list with `status`: "found" with the parsed `body`, "absent" for a
#'   404, or "failed" with a `detail` saying why
#' @keywords internal
#' @noRd
get_openalex_json <- function(url, doi) {
  response <- tryCatch(codecheck_GET_openalex(url), error = function(e) e)
  if (inherits(response, "error")) {
    return(list(status = "failed",
                detail = paste("could not reach OpenAlex:", conditionMessage(response))))
  }
  if (is.null(response)) {
    return(list(status = "failed", detail = paste("could not reach OpenAlex for", doi)))
  }
  status <- httr::status_code(response)
  if (status == 404) return(list(status = "absent"))
  if (status != 200) {
    return(list(status = "failed", detail = paste("OpenAlex answered", status, "for", doi)))
  }
  body <- tryCatch(jsonlite::fromJSON(httr::content(response, as = "text", encoding = "UTF-8"),
                                      simplifyVector = FALSE),
                   error = function(e) NULL)
  if (is.null(body)) {
    return(list(status = "failed", detail = paste("OpenAlex answered unreadably for", doi)))
  }
  list(status = "found", body = body)
}

#' An OpenAlex work as the metadata rules read it
#'
#' OpenAlex gives one `display_name` per author where Crossref gave `given` and
#' `family` separately. `names_match()` compares the significant words of two
#' names either way round, so the whole name is what it needs.
#'
#' @return A list with `title` and `author`, a list of `name` and `ORCID`
#' @keywords internal
#' @noRd
openalex_paper_record <- function(work) {
  authors <- lapply(work$authorships, function(authorship) {
    list(name = trimws(as.character(authorship$author$display_name %||% "")),
         ORCID = authorship$author$orcid)
  })
  list(title = work$title %||% work$display_name, author = authors,
       # every copy of the work OpenAlex knows, for CC-MET-010
       dois = openalex_record_dois(list(doi = work$doi,
                                        locations = openalex_locations(work$locations))))
}

#' Why a comparison with OpenAlex could not run
#' @keywords internal
#' @noRd
paper_metadata_skip_detail <- function(paper) {
  if (paper$status %in% c("unindexed", "not_found", "not_doi")) {
    "no OpenAlex record to compare against"
  } else {
    paper$detail
  }
}

#' The DOI in a paper reference, or `NA`
#' @keywords internal
#' @noRd
doi_from_reference <- function(reference) {
  doi <- sub("^https?://(dx\\.)?doi\\.org/", "", reference, ignore.case = TRUE)
  doi <- sub("^doi:\\s*", "", doi, ignore.case = TRUE)
  if (grepl("^10\\.[0-9]{4,}/\\S+$", doi)) doi else NA_character_
}

#' Is a value a well-formed ORCID?
#' @keywords internal
#' @noRd
is_orcid <- function(value) {
  has_value(value) &&
    grepl("^[0-9]{4}-[0-9]{4}-[0-9]{4}-[0-9]{3}[0-9X]$", value, perl = TRUE)
}

#' Is an ORCID the template's placeholder, see CC-CFG-023?
#' @keywords internal
#' @noRd
is_orcid_placeholder <- function(orcid) {
  identical(trimws(as.character(orcid)), "0000-0000-0000-0000")
}

#' @keywords internal
#' @noRd
strip_orcid_prefix <- function(orcid) {
  sub("^https?://orcid\\.org/", "", trimws(orcid))
}

#' Do two spellings of a name refer to the same person?
#'
#' Tolerant on purpose: case, diacritics, full stops, word order and missing
#' middle names do not matter, so "S. J. Eglen", "Stephen Eglen" and "Eglen,
#' Stephen J." all match, and so do "Grišiūtė" and "Grisiute", which is how
#' many ORCID records spell names. The significant parts (two characters or more) of one name must all
#' appear in the other.
#'
#' @keywords internal
#' @noRd
names_match <- function(a, b) {
  parts <- function(name) {
    # Transliterate, then drop what some platforms' iconv leaves behind, such
    # as the apostrophe in 'e for an e with an acute accent.
    ascii <- iconv(name, from = "UTF-8", to = "ASCII//TRANSLIT")
    if (!is.na(ascii)) name <- gsub("[^A-Za-z.,[:space:]-]", "", ascii)
    words <- strsplit(tolower(gsub("[.,]", " ", name)), "\\s+")[[1]]
    words[nchar(words) >= 2]
  }
  pa <- parts(a)
  pb <- parts(b)
  all(pa %in% pb) || all(pb %in% pa)
}

# --- the register as a whole -----------------------------------------------
#
# These take a register context, see register_rules_context(), and are run by
# validate_register_rules() rather than by the per-file driver.

#' The venue types the register knows, as in the `Type` column
#' @keywords internal
#' @noRd
REGISTER_TYPES <- c("journal", "conference", "community", "institution")

#' How far a certificate number may jump past the year's previous one
#'
#' Identifiers are reserved when a check starts, and a check that is abandoned
#' leaves its number unused, so a year's sequence has gaps. A jump beyond this
#' is far more likely a typo than a run of abandoned checks.
#'
#' @keywords internal
#' @noRd
CERTIFICATE_ID_MAX_JUMP <- 9

#' @keywords internal
#' @noRd
check_certificate_id_sequence <- function(context) {
  ids <- trimws(as.character(context$register$Certificate))
  ids <- ids[!is.na(ids) & nzchar(ids)]
  if (length(ids) == 0) {
    return(rule_skip("no certificate identifiers in the register"))
  }

  malformed <- ids[!grepl("^[0-9]{4}-[0-9]{3}$", ids)]
  well_formed <- setdiff(ids, malformed)
  years <- as.integer(substr(well_formed, 1, 4))
  numbers <- as.integer(substr(well_formed, 6, 8))

  current_year <- as.integer(format(context$today, "%Y"))
  future <- well_formed[years > current_year]

  jumps <- character(0)
  for (i in seq_along(well_formed)) {
    earlier <- numbers[years == years[i] & numbers < numbers[i]]
    previous <- if (length(earlier) == 0) 0L else max(earlier)
    if (numbers[i] - previous > CERTIFICATE_ID_MAX_JUMP) {
      jumps <- c(jumps, paste0(well_formed[i], " (after ",
                               if (previous == 0) "the start of the year" else
                                 sprintf("%d-%03d", years[i], previous), ")"))
    }
  }

  problems <- c(
    if (length(malformed) > 0) paste("not YYYY-NNN:", paste(malformed, collapse = ", ")),
    if (length(future) > 0) paste("in a future year:", paste(future, collapse = ", ")),
    if (length(jumps) > 0) paste("more than", CERTIFICATE_ID_MAX_JUMP,
                                 "past the year's previous identifier:",
                                 paste(jumps, collapse = ", ")))
  if (length(problems) == 0) {
    rule_pass(paste(length(ids), "identifier(s)"))
  } else {
    rule_fail(paste(problems, collapse = "; "))
  }
}

#' @keywords internal
#' @noRd
check_type_known <- function(context) {
  register <- context$register
  if (!"Type" %in% names(register) || nrow(register) == 0) {
    return(rule_skip("no Type column"))
  }
  unknown <- !register$Type %in% REGISTER_TYPES
  if (!any(unknown)) {
    rule_pass()
  } else {
    rule_fail(paste("unknown type(s):",
                    paste0(register$Certificate[unknown], " '",
                           register$Type[unknown], "'", collapse = ", ")))
  }
}

#' @keywords internal
#' @noRd
check_venue_known <- function(context) {
  register <- context$register
  if (is.null(context$venue_table)) {
    return(rule_skip("no venues.csv to compare with"))
  }
  if (!"Venue" %in% names(register) || nrow(register) == 0) {
    return(rule_skip("no Venue column"))
  }
  unknown <- !register$Venue %in% context$venue_table$name
  if (!any(unknown)) {
    rule_pass()
  } else {
    rule_fail(paste("venue(s) not in venues.csv:",
                    paste0(register$Certificate[unknown], " '",
                           register$Venue[unknown], "'", collapse = ", ")))
  }
}

#' The organisations one venue lists in `venues.csv`, see `CC-REG-009`
#'
#' The same reading as chekhov's `readOrganisations()`: entries separated by
#' `;`, each a GitHub organisation or a GitLab group with its subgroups.
#'
#' @param cell The venue's `organisations` cell, possibly empty or `NA`
#' @return A list of the `allowed` organisations and the `invalid` entries,
#'   both as written
#' @keywords internal
#' @noRd
venue_organisations <- function(cell) {
  entries <- split_venue_cell(cell)
  valid <- grepl("^(github::[^/]+|gitlab::[^/]+(/[^/]+)*)$", entries)
  list(allowed = entries[valid], invalid = entries[!valid])
}

#' Whether a repository is in one of the organisations, see `CC-REG-009`
#'
#' On the same platform and below the whole path, ignoring case.
#'
#' @param repository One repository with its platform, without a directory
#' @param organisations Organisations as `venue_organisations()` reads them
#' @keywords internal
#' @noRd
in_organisation <- function(repository, organisations) {
  inside <- paste0(tolower(organisations), "/")
  any(startsWith(tolower(repository), inside) & nchar(repository) > nchar(inside))
}

#' @keywords internal
#' @noRd
check_repository_in_organisation <- function(context) {
  # rule: CC-REG-009 repository-in-organisation
  register <- context$register
  specs <- lapply(trimws(as.character(register$Repository)), function(repository) {
    tryCatch(parse_repository_spec(repository), error = function(e) NULL)
  })
  readable <- !vapply(specs, is.null, logical(1))
  if (!any(readable)) {
    return(rule_skip("no repository to place, see CC-REG-003"))
  }

  every_venue <- codecheck_organisations()
  findings <- character(0)
  for (i in which(readable)) {
    type <- specs[[i]][["type"]]
    # a deposit has no organisation to be in
    if (!type %in% c("github", "gitlab")) next
    repository <- paste0(type, "::", specs[[i]][["project"]])
    # the bot lets the organisation itself pass, too
    if (in_organisation(repository, every_venue) ||
        tolower(repository) %in% tolower(every_venue)) next
    if (is.null(context$venue_table)) {
      return(rule_skip("no venues.csv with the organisations of the venues"))
    }

    venue <- as.character(register$Venue[i] %||% NA_character_)
    listed <- which(tolower(context$venue_table$name) == tolower(venue))[1]
    own <- venue_organisations(context$venue_table$organisations[listed])
    if (in_organisation(repository, own$allowed)) next

    notes <- c(
      if (length(own$allowed) > 0) paste0(venue, ": ", paste(own$allowed, collapse = ", ")),
      if (length(own$invalid) > 0) paste("cannot read", paste0("'", own$invalid, "'", collapse = ", "),
                                         "in venues.csv"))
    findings <- c(findings, paste0(
      register$Certificate[i], " ", repository,
      if (length(notes) > 0) paste0(" (", paste(notes, collapse = "; "), ")")))
  }

  if (length(findings) == 0) {
    rule_pass()
  } else {
    rule_fail(paste("repositories not in", paste(every_venue, collapse = " or "),
                    "or an organisation of their venue:", paste(findings, collapse = ", ")))
  }
}

#' The register rows with an issue number, as a data frame of `certificate` and
#' `issue`
#' @keywords internal
#' @noRd
register_issue_rows <- function(register) {
  if (!"Issue" %in% names(register)) {
    return(data.frame(certificate = character(0), issue = integer(0)))
  }
  issue <- suppressWarnings(as.integer(register$Issue))
  data.frame(certificate = register$Certificate[!is.na(issue)],
             issue = issue[!is.na(issue)], stringsAsFactors = FALSE)
}

#' The register rows with an issue number and the register's issues
#'
#' @return A list of the `rows`, see `register_issue_rows()`, and the `issues`,
#'   see `context_register_issues()`; or of `skip`, the result for a rule
#'   that has nothing to look up or cannot.
#' @keywords internal
#' @noRd
register_issue_lookup <- function(context) {
  rows <- register_issue_rows(context$register)
  if (nrow(rows) == 0) {
    return(list(skip = rule_skip("no Issue numbers in the register")))
  }
  issues <- context_register_issues(context)
  if (is.null(issues)) {
    return(list(skip = rule_skip("could not list the register's issues on GitHub")))
  }
  list(rows = rows, issues = issues)
}

#' The issues of the register repository, fetched once per context
#'
#' @return A data frame of issue `number` and `title`, or `NULL` when GitHub
#'   cannot be reached.
#' @keywords internal
#' @noRd
context_register_issues <- function(context) {
  # exists() rather than is.null(): an unreachable GitHub is cached as NULL,
  # so the second rule does not ask again
  if (!exists("register_issues", envir = context$lookups, inherits = FALSE)) {
    assign("register_issues",
           tryCatch(context$get_issues(), error = function(e) NULL),
           envir = context$lookups)
  }
  get("register_issues", envir = context$lookups, inherits = FALSE)
}

#' All issues of the register repository, without its pull requests
#'
#' @param repo GitHub repository as "owner/name"
#' @param ... Further arguments of `gh::gh()`, e.g. `labels` to filter by
#' @return A data frame of issue `number` and `title`, and a list column
#'   `labels` of each issue's label names, read by `CC-REG-008`.
#' @keywords internal
#' @noRd
register_github_issues <- function(repo = "codecheckers/register", ...) {
  issues <- gh::gh("GET /repos/{repo}/issues", repo = repo, state = "all",
                   per_page = 100, .limit = Inf, ...)
  # the endpoint lists pull requests too, but an Issue number must be an issue
  issues <- Filter(function(i) is.null(i$pull_request), issues)
  result <- data.frame(number = vapply(issues, function(i) as.integer(i$number), integer(1)),
                       title = vapply(issues, function(i) as.character(i$title), character(1)),
                       stringsAsFactors = FALSE)
  result$labels <- lapply(issues, issue_label_names)
  result
}

#' The certificate identifiers an issue title names
#'
#' The issue of a group of checks, such as a conference's, names the range,
#' as in "2025-008 - 2025-017" or "2026-004/2026-017"; every identifier in it
#' counts as named.
#'
#' @keywords internal
#' @noRd
title_certificate_ids <- function(title) {
  ids <- regmatches(title, gregexpr("(?<![0-9])[0-9]{4}-[0-9]{3}(?![0-9])", title,
                                    perl = TRUE))[[1]]
  ranges <- regmatches(title, gregexpr(
    "([0-9]{4})-([0-9]{3})\\s*(-|\u2013|/|to)\\s*\\1-([0-9]{3})", title, perl = TRUE))[[1]]
  for (range in ranges) {
    bounds <- regmatches(range, gregexpr("[0-9]{4}-[0-9]{3}", range))[[1]]
    numbers <- as.integer(substr(bounds, 6, 8))
    ids <- c(ids, sprintf("%s-%03d", substr(bounds[1], 1, 4), numbers[1]:numbers[2]))
  }
  unique(ids)
}

#' @keywords internal
#' @noRd
check_issue_exists <- function(context) {
  lookup <- register_issue_lookup(context)
  if (!is.null(lookup$skip)) return(lookup$skip)
  rows <- lookup$rows
  missing <- rows[!rows$issue %in% lookup$issues$number, ]
  if (nrow(missing) == 0) {
    rule_pass(paste(nrow(rows), "issue(s)"))
  } else {
    rule_fail(paste("no such issue:",
                    paste0(missing$certificate, " (#", missing$issue, ")", collapse = ", ")))
  }
}

#' @keywords internal
#' @noRd
check_issue_references_certificate <- function(context) {
  lookup <- register_issue_lookup(context)
  if (!is.null(lookup$skip)) return(lookup$skip)
  issues <- lookup$issues
  rows <- lookup$rows[lookup$rows$issue %in% issues$number, ]
  if (nrow(rows) == 0) {
    return(rule_skip("none of the issues exists, see CC-REG-006"))
  }
  titles <- issues$title[match(rows$issue, issues$number)]
  unreferenced <- !mapply(function(certificate, title) {
    certificate %in% title_certificate_ids(title)
  }, rows$certificate, titles)
  if (!any(unreferenced)) {
    rule_pass(paste(nrow(rows), "issue title(s)"))
  } else {
    rule_fail(paste("issue title without the certificate identifier:",
                    paste0(rows$certificate[unreferenced], " (#", rows$issue[unreferenced],
                           " '", titles[unreferenced], "')", collapse = ", ")))
  }
}

#' The venue that an issue's labels name, see `CC-REG-008`
#'
#' Ignoring case, a label equal to a venue's `name` in `venues.csv`, or to its
#' `label` there when that is not a type (`check-nl`, `lifecycle journal`),
#' names that venue; failing that, the type label names the venue when exactly
#' one venue carries the type as its `label`.
#'
#' @param labels The issue's label names
#' @param type_label The issue's one type label, or `NA`
#' @param venues The `name` and `label` columns of `venues.csv`
#' @return The names of the venues the labels name, possibly none or several
#' @keywords internal
#' @noRd
issue_label_venues <- function(labels, type_label, venues) {
  labels <- tolower(labels)
  own_label <- ifelse(tolower(venues$label) %in% REGISTER_TYPES, NA_character_, tolower(venues$label))
  named <- venues$name[tolower(venues$name) %in% labels |
                         (!is.na(own_label) & own_label %in% labels)]
  if (length(named) > 0 || is.na(type_label)) {
    return(unique(named))
  }
  # which(): a venue without a label is not one that carries the type
  carrying <- venues$name[which(tolower(venues$label) == type_label)]
  if (length(carrying) == 1) carrying else character(0)
}

#' The labels a register row wants on its issue, see `CC-REG-008`
#'
#' Its type, and the venue's own `label` or else its `name`, unless the type
#' label alone names the venue.
#'
#' @keywords internal
#' @noRd
issue_labels_wanted <- function(type, venue, venues) {
  row <- venues[venues$name == venue, , drop = FALSE]
  if (nrow(row) == 0) {
    return(type)
  }
  if (identical(issue_label_venues(type, type, venues), venue)) {
    return(type)
  }
  own <- row$label[1]
  c(type, if (!is.na(own) && nzchar(own) && !tolower(own) %in% REGISTER_TYPES) own else venue)
}

#' @keywords internal
#' @noRd
check_issue_labels_match_row <- function(context) {
  # rule: CC-REG-008 issue-labels-match-row
  lookup <- register_issue_lookup(context)
  if (!is.null(lookup$skip)) return(lookup$skip)
  issues <- lookup$issues
  if (!"labels" %in% names(issues)) {
    return(rule_skip("the issue listing carries no labels"))
  }
  rows <- lookup$rows[lookup$rows$issue %in% issues$number, ]
  if (nrow(rows) == 0) {
    return(rule_skip("none of the issues exists, see CC-REG-006"))
  }
  register <- context$register
  venues <- context$venue_table

  findings <- character(0)
  for (i in seq_len(nrow(rows))) {
    row <- register[match(rows$certificate[i], register$Certificate), , drop = FALSE]
    type <- tolower(row$Type %||% NA_character_)
    venue <- row$Venue %||% NA_character_
    labels <- issues$labels[[match(rows$issue[i], issues$number)]]
    type_labels <- intersect(tolower(labels), REGISTER_TYPES)
    type_label <- if (length(type_labels) == 1) type_labels else NA_character_

    problems <- character(0)
    if (length(type_labels) != 1) {
      problems <- c(problems, sprintf("%d type labels", length(type_labels)))
    } else if (!identical(type_label, type)) {
      problems <- c(problems, sprintf("type label '%s', Type '%s'", type_label, type))
    }
    # a venue venues.csv does not list has no label to want, see CC-REG-005
    if (!is.null(venues) && venue %in% venues$name) {
      named <- issue_label_venues(labels, type_label, venues)
      if (!identical(named, venue)) {
        problems <- c(problems, if (length(named) == 0) "no venue named"
                      else paste0("names ", paste0("'", named, "'", collapse = " and ")))
      }
    }
    if (length(problems) > 0) {
      wanted <- if (is.null(venues)) type else issue_labels_wanted(type, venue, venues)
      findings <- c(findings, sprintf(
        "%s (#%d: %s; labels [%s], wants [%s])", rows$certificate[i], rows$issue[i],
        paste(problems, collapse = ", "), paste(labels, collapse = ", "),
        paste(wanted, collapse = ", ")))
    }
  }

  if (length(findings) == 0) {
    rule_pass(paste(nrow(rows), "issue(s)"))
  } else {
    rule_fail(paste("issue labels that do not match the row:", paste(findings, collapse = "; ")))
  }
}

#' The check function for each register-wide rule
#'
#' Kept apart from `rule_checks()`, so that validating a single `codecheck.yml`
#' never runs a check that needs the whole register.
#'
#' @return Named character vector, rule identifier to check function name.
#' @keywords internal
#' @noRd
register_rule_checks <- function() {
  c(
    "CC-REG-002" = "check_certificate_id_sequence",
    "CC-REG-004" = "check_type_known",
    "CC-REG-005" = "check_venue_known",
    "CC-REG-006" = "check_issue_exists",
    "CC-REG-007" = "check_issue_references_certificate",
    "CC-REG-008" = "check_issue_labels_match_row",
    "CC-REG-009" = "check_repository_in_organisation"
  )
}

# --- helpers shared by several checks --------------------------------------

#' Does a reference point directly at a PDF?
#' @keywords internal
#' @noRd
is_pdf_link <- function(reference) {
  grepl("\\.pdf($|[?#])", reference, ignore.case = TRUE)
}

#' Is a reference a web archive snapshot?
#' @keywords internal
#' @noRd
is_web_archive_link <- function(reference) {
  grepl("web\\.archive\\.org/|archive\\.ph/|webcitation\\.org/", reference,
        ignore.case = TRUE)
}

#' Does a URL resolve?
#'
#' A network failure is a skip, not a failure: an unreachable server says
#' nothing about the `codecheck.yml`.
#'
#' @keywords internal
#' @noRd
url_resolves <- function(url) {
  response <- tryCatch(codecheck_GET(url), error = function(e) e)
  if (inherits(response, "error")) {
    return(rule_skip(paste0("could not reach '", url, "': ",
                            conditionMessage(response))))
  }
  if (httr::http_error(response)) {
    rule_fail(paste0("'", url, "' answers ", httr::status_code(response)))
  } else {
    rule_pass()
  }
}

#' The check function for each rule
#'
#' The driver looks a rule up here by identifier, so a specification version
#' runs exactly the rules its own file lists, see [validate_codecheck_yml_rules()].
#' A rule missing from this table is not checked, and the tests fail unless it
#' is recorded in `rules_not_implemented()`.
#'
#' @return Named character vector, rule identifier to check function name.
#' @keywords internal
#' @noRd
rule_checks <- function() {
  c(
    "CC-CFG-001" = "check_yaml_parses",
    "CC-CFG-002" = "check_explicit_document",
    "CC-CFG-003" = "check_file_name_and_location",
    "CC-CFG-004" = "check_manifest_present",
    "CC-CFG-005" = "check_manifest_item_file",
    "CC-CFG-006" = "check_manifest_path_relative",
    "CC-CFG-007" = "check_manifest_item_comment",
    "CC-CFG-008" = "check_codechecker_present",
    "CC-CFG-009" = "check_codechecker_name",
    "CC-CFG-010" = "check_codechecker_orcid",
    "CC-CFG-011" = "check_report_present",
    "CC-CFG-012" = "check_report_resolvable",
    "CC-CFG-013" = "check_report_doi_not_placeholder",
    "CC-CFG-014" = "check_version_present",
    "CC-CFG-015" = "check_version_known",
    "CC-CFG-016" = "check_paper_present",
    "CC-CFG-017" = "check_paper_title",
    "CC-CFG-018" = "check_paper_authors",
    "CC-CFG-019" = "check_paper_author_name",
    "CC-CFG-020" = "check_paper_author_orcid",
    "CC-CFG-021" = "check_paper_reference",
    "CC-CFG-022" = "check_reference_not_bare_pdf",
    "CC-CFG-023" = "check_no_placeholder_values",
    "CC-CFG-024" = "check_summary_present",
    "CC-CFG-025" = "check_certificate_present",
    "CC-CFG-026" = "check_certificate_id_format",
    "CC-CFG-027" = "check_reference_is_url",
    "CC-CFG-028" = "check_reference_prefers_doi",
    "CC-CFG-029" = "check_reference_other_is_list",
    "CC-CFG-030" = "check_reference_other_item_form",
    "CC-CFG-031" = "check_reference_pdf_is_archived",
    "CC-CFG-032" = "check_reference_other_prefers_doi",
    "CC-CFG-033" = "check_reference_other_not_reference",
    "CC-CFG-034" = "check_certificate_matches_reserved",
    "CC-MET-001" = "check_orcid_format",
    "CC-MET-002" = "check_orcid_resolves",
    "CC-MET-003" = "check_orcid_name_match",
    "CC-MET-004" = "check_paper_reference_resolves",
    "CC-MET-005" = "check_paper_title_match",
    "CC-MET-006" = "check_paper_author_count_match",
    "CC-MET-007" = "check_paper_author_name_match",
    "CC-MET-008" = "check_paper_author_orcid_match",
    "CC-MET-009" = "check_reference_other_resolves",
    "CC-MET-010" = "check_reference_other_openalex_copies",
    "CC-BUN-001" = "check_manifest_files_exist",
    "CC-BUN-002" = "check_codecheck_directory_present",
    "CC-BUN-003" = "check_report_file_present",
    "CC-BUN-005" = "check_licence_present"
  )
}
