# Tests for validating a codecheck.yml against the rules of one specification
# version, see R/rules_validate.R.

library(codecheck)

# The rules that ask ORCID, OpenAlex or a URL are tested with mocked services
# in test_paper_metadata_validation.R and test_orcid_validation.R. Here every request
# fails, so those rules skip, as they do offline, and the outcomes below do not
# depend on the machine or on what a remote record says today. Restored at the
# end of the file.
requests <- character(0)
online_GET <- getFromNamespace("codecheck_GET", "codecheck")
assignInNamespace("codecheck_GET", function(url, ...) {
  requests <<- c(requests, url)
  stop("no network in test_rules_validate.R")
}, ns = "codecheck")

fixture <- "yaml/codecheck.yml"

# --- which specification version applies ---

expect_equal(codecheck_spec_version(
  list(version = "https://codecheck.org.uk/spec/config/1.0/")), "1.0")
expect_equal(codecheck_spec_version(
  list(version = "https://codecheck.org.uk/spec/config/2.0")), "2.0")
# The fixture declares 1.0 without a trailing slash.
expect_equal(codecheck_spec_version(fixture), "1.0")
# No version node: the specification says to assume the newest one.
expect_equal(codecheck_spec_version(list()), codecheck_spec_versions()[1])
# A version that names no published specification does not silently become one.
expect_equal(codecheck_spec_version(list(version = "https://example.com/spec")),
             codecheck_spec_versions()[1])
expect_true(is.na(codecheck:::spec_version_from_url("https://example.com/spec")))

# --- the same file, two specification versions ---

# CC-CFG-012 resolves the report, so with no network it skips under both
# versions; left out of the comparisons below as it says nothing about them.
without_report_check <- function(results) {
  results[results$id != "CC-CFG-012", ]
}

as_1_0 <- without_report_check(
  validate_codecheck_yml_rules(fixture, spec_version = "1.0",
                               stop_on_error = FALSE, quiet = TRUE))
as_2_0 <- without_report_check(
  validate_codecheck_yml_rules(fixture, spec_version = "2.0",
                               stop_on_error = FALSE, quiet = TRUE))

# 2.0 has rules 1.0 does not, and never the other way round.
expect_true(all(as_1_0$id %in% as_2_0$id))
expect_equal(sort(setdiff(as_2_0$id, as_1_0$id)),
             c("CC-CFG-029", "CC-CFG-030", "CC-CFG-032", "CC-CFG-033", "CC-CFG-034", "CC-MET-009", "CC-MET-010"))

# Two of the fixture's authors have no ORCID: advice under 1.0, a failure under
# 2.0. Same check function, different severity, which is the point.
expect_equal(as_1_0$outcome[as_1_0$id == "CC-CFG-020"], "warning")
expect_equal(as_2_0$outcome[as_2_0$id == "CC-CFG-020"], "error")

# The same for a missing summary, which 2.0 made a MUST.
no_summary <- yaml::read_yaml(fixture)
no_summary$summary <- NULL
expect_equal(validate_codecheck_yml_rules(no_summary, spec_version = "1.0",
                                          stop_on_error = FALSE,
                                          quiet = TRUE)$outcome[
  codecheck_rules("1.0")$id[codecheck_rules("1.0")$status == "active"] ==
    "CC-CFG-024"], "info")
expect_equal(validate_codecheck_yml_rules(no_summary, spec_version = "2.0",
                                          stop_on_error = FALSE,
                                          quiet = TRUE)$outcome[
  codecheck_rules("2.0")$id[codecheck_rules("2.0")$status == "active"] ==
    "CC-CFG-024"], "error")

# The certificate is present in the fixture, so the rule passes under both.
expect_equal(as_1_0$outcome[as_1_0$id == "CC-CFG-025"], "ok")
expect_equal(as_2_0$outcome[as_2_0$id == "CC-CFG-025"], "ok")

# --- individual outcomes on a known file ---

# A direct PDF link that is not archived: a warning, and the archived-snapshot
# rule reports the same reference as advice.
expect_equal(as_1_0$outcome[as_1_0$id == "CC-CFG-022"], "warning")
expect_equal(as_1_0$outcome[as_1_0$id == "CC-CFG-031"], "info")
# The report DOI is a FIXME placeholder.
expect_equal(as_1_0$outcome[as_1_0$id == "CC-CFG-013"], "error")
expect_equal(as_1_0$outcome[as_1_0$id == "CC-CFG-023"], "error")
# Manifest, codechecker and paper metadata are all there.
expect_equal(as_1_0$outcome[as_1_0$id == "CC-CFG-004"], "ok")
expect_equal(as_1_0$outcome[as_1_0$id == "CC-CFG-008"], "ok")
expect_equal(as_1_0$outcome[as_1_0$id == "CC-CFG-016"], "ok")

# --- strict escalates warnings, and only warnings ---

strict_1_0 <- without_report_check(
  validate_codecheck_yml_rules(fixture, spec_version = "1.0", strict = TRUE,
                               stop_on_error = FALSE, quiet = TRUE))
expect_equal(strict_1_0$outcome[strict_1_0$id == "CC-CFG-022"], "error")
# Advice stays advice.
expect_equal(strict_1_0$outcome[strict_1_0$id == "CC-CFG-031"], "info")
# Nothing that passed becomes a failure.
expect_equal(strict_1_0$id[strict_1_0$outcome == "ok"],
             as_1_0$id[as_1_0$outcome == "ok"])

# --- a configuration in memory ---

complete <- list(
  version = "https://codecheck.org.uk/spec/config/2.0/",
  manifest = list(list(file = "figure1.png", comment = "Figure 1")),
  codechecker = list(list(name = "J. Carberry", ORCID = "0000-0002-1825-0097")),
  report = "https://doi.org/10.5281/zenodo.123456",
  paper = list(
    title = "A good paper",
    authors = list(list(name = "J. Carberry", ORCID = "0000-0002-1825-0097")),
    reference = "https://doi.org/10.5555/preprint.1"
  ),
  summary = "All outputs reproduced.",
  certificate = "2026-001"
)
results <- validate_codecheck_yml_rules(complete, stop_on_error = FALSE,
                                        quiet = TRUE)
expect_equal(codecheck_spec_version(complete), "2.0")
expect_true(!any(results$outcome %in% c("error", "warning")),
            info = "a complete 2.0 configuration has nothing to report")
# Checks about the file on disk skip when there is no file.
expect_equal(results$outcome[results$id == "CC-CFG-002"], "skipped")
expect_equal(results$outcome[results$id == "CC-CFG-003"], "skipped")

# A missing certificate is an error under 2.0 and advice under 1.0.
incomplete <- complete
incomplete$certificate <- NULL
expect_equal(
  validate_codecheck_yml_rules(incomplete, spec_version = "2.0",
                               stop_on_error = FALSE,
                               quiet = TRUE)$outcome[
                                 codecheck_rules("2.0")$id[
                                   codecheck_rules("2.0")$status == "active"] ==
                                   "CC-CFG-025"],
  "error")

# --- stopping ---

expect_error(validate_codecheck_yml_rules(fixture, spec_version = "2.0",
                                          quiet = TRUE),
             pattern = "rules failed")
# Nothing to fail, nothing to stop for.
expect_silent(validate_codecheck_yml_rules(complete, quiet = TRUE))

# --- reporting ---

# The report goes to the message stream, so that capturing results does not
# capture the human-readable report with them.
report <- capture.output(
  validate_codecheck_yml_rules(fixture, spec_version = "1.0",
                               stop_on_error = FALSE),
  type = "message")
expect_true(any(grepl("CC-CFG-022 reference-not-bare-pdf", report)),
            info = "every rule is named in the report")
expect_true(any(grepl("passed", report)),
            info = "the report ends with a summary")

# --- a file that is not there, and one that is not YAML ---

expect_error(validate_codecheck_yml_rules("does-not-exist.yml"),
             pattern = "No such codecheck.yml")
expect_error(validate_codecheck_yml_rules("yaml/invalid_utf8/codecheck.yml"),
             pattern = "CC-CFG-001|not valid YAML|invalid")

# --- the bundle around the file ---

# These rules are about the directory the codecheck.yml sits in, so they need a
# bundle on disk rather than a fixture in memory.
bundle <- file.path(tempdir(), "bundle")
dir.create(file.path(bundle, "codecheck"), recursive = TRUE,
           showWarnings = FALSE)
writeLines("LICENSE", file.path(bundle, "LICENSE"))
file.create(file.path(bundle, "codecheck", "codecheck.pdf"))
yaml::write_yaml(complete, file.path(bundle, "codecheck.yml"))

in_bundle <- validate_codecheck_yml_rules(file.path(bundle, "codecheck.yml"),
                                          stop_on_error = FALSE, quiet = TRUE)
expect_equal(in_bundle$outcome[in_bundle$id == "CC-BUN-002"], "ok")
expect_equal(in_bundle$outcome[in_bundle$id == "CC-BUN-003"], "ok")
expect_equal(in_bundle$outcome[in_bundle$id == "CC-BUN-005"], "ok")
# The manifest names figure1.png, which is not in the bundle yet.
expect_equal(in_bundle$outcome[in_bundle$id == "CC-BUN-001"], "error")
expect_true(grepl("figure1.png", in_bundle$detail[in_bundle$id == "CC-BUN-001"]))
file.create(file.path(bundle, "figure1.png"))
in_bundle <- validate_codecheck_yml_rules(file.path(bundle, "codecheck.yml"),
                                          stop_on_error = FALSE, quiet = TRUE)
expect_equal(in_bundle$outcome[in_bundle$id == "CC-BUN-001"], "ok")

# The same file in a bare directory: the bundle rules report, the rest does not
# change.
bare <- file.path(tempdir(), "bare")
dir.create(bare, showWarnings = FALSE)
yaml::write_yaml(complete, file.path(bare, "codecheck.yml"))
in_bare <- validate_codecheck_yml_rules(file.path(bare, "codecheck.yml"),
                                        stop_on_error = FALSE, quiet = TRUE)
expect_equal(in_bare$outcome[in_bare$id == "CC-BUN-002"], "warning")
expect_equal(in_bare$outcome[in_bare$id == "CC-BUN-005"], "warning")
# No codecheck/ directory to look in, so the report file cannot be judged.
expect_equal(in_bare$outcome[in_bare$id == "CC-BUN-003"], "skipped")

# A configuration in memory has no bundle at all, and skips rather than fails.
no_bundle <- validate_codecheck_yml_rules(complete, stop_on_error = FALSE,
                                          quiet = TRUE)
expect_equal(no_bundle$outcome[no_bundle$id == "CC-BUN-002"], "skipped")
expect_equal(no_bundle$outcome[no_bundle$id == "CC-BUN-005"], "skipped")
expect_equal(no_bundle$outcome[no_bundle$id == "CC-BUN-001"], "skipped")

unlink(c(bundle, bare), recursive = TRUE)

# --- what a reported rule says ---

# One identifier on its own tells a reader nothing, so a single reported rule
# carries the rule's own description.
one_failure <- tryCatch(
  validate_codecheck_yml("yaml/certificate_id_invalid/codecheck1.yml"),
  error = conditionMessage)
expect_true(grepl("CC-CFG-026", one_failure, fixed = TRUE))
expect_true(grepl(codecheck_rule("CC-CFG-026")$description, one_failure,
                  fixed = TRUE),
            info = "a single rule is reported with what the rule says")

# Several at once are a list, and a description each would bury it: identifier
# and finding only, no short handle either.
many_failures <- tryCatch(
  validate_codecheck_yml_rules(fixture, spec_version = "2.0", quiet = TRUE),
  error = conditionMessage)
expect_true(grepl("CC-CFG-013", many_failures, fixed = TRUE))
expect_true(grepl("CC-CFG-020", many_failures, fixed = TRUE))
expect_false(grepl(codecheck_rule("CC-CFG-013")$description, many_failures,
                   fixed = TRUE),
             info = "a list of rules carries no descriptions")
expect_false(grepl("report-doi-not-placeholder", many_failures, fixed = TRUE),
             info = "a list of rules carries no rule names")

# The same in the per-rule report: the lines that need attention say why, the
# lines that passed stay short.
report_2_0 <- capture.output(
  validate_codecheck_yml_rules(fixture, spec_version = "2.0",
                               stop_on_error = FALSE),
  type = "message")
orcid_line <- grep("CC-CFG-020", report_2_0, value = TRUE)
expect_true(grepl(codecheck_rule("CC-CFG-020")$description, orcid_line,
                  fixed = TRUE),
            info = "a failing line says what the rule requires")
passing_line <- grep("CC-CFG-004", report_2_0, value = TRUE)
expect_false(grepl(codecheck_rule("CC-CFG-004")$description, passing_line,
                   fixed = TRUE),
             info = "a passing line does not repeat the rule")

# --- names are compared without regard to diacritics or form ---

expect_true(codecheck:::names_match("Ayda Grišiūtė", "Ayda Grisiute"))
expect_true(codecheck:::names_match("José Pérez", "Jose Perez"))
expect_true(codecheck:::names_match("Eglen, Stephen J.", "S. J. Eglen"))
expect_false(codecheck:::names_match("John Doe", "Stephen J. Eglen"))

# --- CC-MET-001 checks the ORCID check digit ---

expect_true(codecheck:::orcid_checksum_valid("0000-0002-1825-0097"))
# ORCID's own example of a check digit of 10, written X
expect_true(codecheck:::orcid_checksum_valid("0000-0002-1694-233X"))
expect_false(codecheck:::orcid_checksum_valid("0000-0002-1825-0098"))

with_orcid <- function(orcid) {
  config <- complete
  config$codechecker[[1]]$ORCID <- orcid
  results <- validate_codecheck_yml_rules(config, rules = "CC-MET-001",
                                          stop_on_error = FALSE, quiet = TRUE)
  results[1, ]
}
expect_equal(with_orcid("0000-0002-1694-233X")$outcome, "ok")
typo <- with_orcid("0000-0002-1825-0098")
expect_equal(typo$outcome, "error")
expect_true(grepl("wrong check digit.*0000-0002-1825-0098", typo$detail))
# The template's placeholder is CC-CFG-023's business, not a checksum failure.
expect_equal(with_orcid("0000-0000-0000-0000")$outcome, "ok")
# The rendering gate enforces it too, so register_check() stops on a typo.
typo_config <- complete
typo_config$codechecker[[1]]$ORCID <- "0000-0002-1825-0098"
expect_error(validate_codecheck_yml(typo_config), pattern = "CC-MET-001")

# --- the rendering gate asks no remote service ---

# validate_codecheck_yml() runs for every certificate in register_check(), so
# it runs only its own rules and none of those makes a request.
requests <- character(0)
expect_true(validate_codecheck_yml_rules(complete, rules = c("CC-CFG-004", "CC-MET-002"),
                                         stop_on_error = FALSE, quiet = TRUE)$id[2] == "CC-MET-002")
expect_true(length(requests) > 0, info = "the ORCID rule does ask")
requests <- character(0)
expect_equal(sort(validate_codecheck_yml_rules(complete, rules = c("CC-CFG-004", "CC-MET-002"),
                                               stop_on_error = FALSE, quiet = TRUE)$id),
             c("CC-CFG-004", "CC-MET-002"),
             info = "only the selected rules are reported")
requests <- character(0)
tryCatch(validate_codecheck_yml(complete), error = function(e) NULL)
expect_true(!any(grepl("orcid|openalex|handles", requests)),
            info = "validate_codecheck_yml() does not look up ORCID or OpenAlex")

# --- what the file looks like as text ---

# The rules on the text of a file, run on `complete` written below a header.
text_outcomes <- function(header, rules, other = NULL) {
  config <- complete
  config$paper[["reference-other"]] <- other
  file <- tempfile(fileext = ".yml")
  writeLines(c(header, yaml::as.yaml(config)), file)
  results <- validate_codecheck_yml_rules(file, rules = rules,
                                          stop_on_error = FALSE, quiet = TRUE)
  stats::setNames(results$outcome, results$id)
}
marker <- function(header) text_outcomes(header, "CC-CFG-002")[["CC-CFG-002"]]

# CC-CFG-002: the specification asks for a YAML directive before the marker,
# and comments and blank lines may come before it too
expect_equal(marker("---"), "ok")
expect_equal(marker(c("%YAML 1.2", "---")), "ok")
expect_equal(marker(c("%YAML 1.1", "%TAG ! tag:codecheck.org.uk,2026:", "---")), "ok")
expect_equal(marker(c("# a CODECHECK", "", "%YAML 1.2", "--- # start")), "ok")
expect_equal(marker(character(0)), "error")
expect_equal(marker(c("certificate: 2026-001", "---")), "error")
# the template that create_codecheck_files() copies
expect_equal(validate_codecheck_yml_rules(
  system.file("extdata", "templates", "codecheck.yml", package = "codecheck"),
  rules = "CC-CFG-002", stop_on_error = FALSE, quiet = TRUE)$outcome, "ok")
# which declares the newest specification, so that all its rules run, and has
# what that requires, such as an ORCID for every author
template_yml <- system.file("extdata", "templates", "codecheck.yml", package = "codecheck")
expect_equal(codecheck_spec_version(yaml::read_yaml(template_yml)), codecheck_spec_versions()[1])
expect_equal(validate_codecheck_yml_rules(template_yml, rules = c("CC-CFG-015", "CC-CFG-020"),
                                          stop_on_error = FALSE, quiet = TRUE)$outcome,
             c("ok", "ok"))

# CC-CFG-029: the YAML parser reads a sequence of URLs as a character vector,
# which is still a sequence, also with a single entry; a bare URL is not
other_rules <- c("CC-CFG-029", "CC-CFG-030")
expect_equal(text_outcomes("---", other_rules,
                           list("https://doi.org/10.1/a", "https://doi.org/10.1/b")),
             c("CC-CFG-029" = "ok", "CC-CFG-030" = "ok"))
expect_equal(text_outcomes("---", other_rules, list("https://doi.org/10.1/a")),
             c("CC-CFG-029" = "ok", "CC-CFG-030" = "ok"))
expect_equal(text_outcomes("---", other_rules, list("not a URL")),
             c("CC-CFG-029" = "ok", "CC-CFG-030" = "warning"))
expect_equal(text_outcomes("---", other_rules, "https://doi.org/10.1/a")[["CC-CFG-029"]],
             "error")

# A single manifest item with only a comment declares a check without output
# files, and passes CC-CFG-005; a comment-only item among files does not.
no_files <- complete
no_files$manifest <- list(list(comment = "The analysis prints its results."))
no_files_results <- validate_codecheck_yml_rules(no_files, rules = "CC-CFG-005",
                                                 stop_on_error = FALSE, quiet = TRUE)
expect_equal(no_files_results$outcome, "ok")
expect_true(grepl("without output files", no_files_results$detail))
no_files$manifest <- list(list(file = "", comment = "Figure 2"))
expect_equal(validate_codecheck_yml_rules(no_files, rules = "CC-CFG-005", stop_on_error = FALSE,
                                          quiet = TRUE)$outcome, "error",
             info = "a blank file is not filled in yet")
no_files$manifest <- list(list(file = "figure1.png"), list(comment = "Prints its results."))
expect_equal(validate_codecheck_yml_rules(no_files, rules = "CC-CFG-005", stop_on_error = FALSE,
                                          quiet = TRUE)$outcome, "error")

# --- CC-CFG-026 certificate-id-format ---

cfg026 <- function(certificate) {
  config <- complete
  config$certificate <- certificate
  validate_codecheck_yml_rules(config, rules = "CC-CFG-026", stop_on_error = FALSE, quiet = TRUE)
}
expect_equal(cfg026("2026-032")$outcome, "ok")
# a file has one certificate: several are an error, and no crash
several <- cfg026(c("2026-032", "2026-033"))
expect_equal(several$outcome, "error")
expect_true(grepl("2026-032, 2026-033", several$detail, fixed = TRUE))
# and one result per rule
two_certificates <- complete
two_certificates$certificate <- c("2026-032", "2026-033")
present <- validate_codecheck_yml_rules(two_certificates, rules = "CC-CFG-025",
                                        stop_on_error = FALSE, quiet = TRUE)
expect_equal(nrow(present), 1L)
expect_equal(present$detail, "2026-032, 2026-033")

# --- several values where a file has one ---

# One rule per field says so, the other rules have nothing to inspect; every
# rule gives one result, and none stops the validation.
config_with <- function(field, values) {
  config <- complete
  if (field == "reference") config$paper$reference <- values else config[[field]] <- values
  config
}
with_several <- function(field, values, rules) {
  validate_codecheck_yml_rules(config_with(field, values), spec_version = "2.0", rules = rules,
                               stop_on_error = FALSE, quiet = TRUE)
}
dois <- c("https://doi.org/10.5281/zenodo.1", "https://doi.org/10.5281/zenodo.2")

reports <- with_several("report", dois, c("CC-CFG-011", "CC-CFG-012", "CC-CFG-013", "CC-CFG-023"))
expect_equal(reports$outcome, c("error", "skipped", "skipped", "ok"))
expect_true(grepl(toString(dois), reports$detail[1], fixed = TRUE))
# a placeholder among them is still found, and named alone
placeholder <- with_several("report", c(dois[1], "https://doi.org/10.5281/zenodo.example"), "CC-CFG-023")
expect_equal(placeholder$outcome, "error")
expect_false(grepl(dois[1], placeholder$detail, fixed = TRUE))

versions <- paste0("https://codecheck.org.uk/spec/config/", c("1.0", "2.0"), "/")
expect_equal(with_several("version", versions, c("CC-CFG-014", "CC-CFG-015"))$outcome, c("ok", "warning"))
# they name no version: the file is judged as one without a version node
expect_equal(codecheck_spec_version(config_with("version", versions)),
             codecheck_spec_version(config_with("version", NULL)))

references <- with_several("reference", dois, c("CC-CFG-021", "CC-CFG-022", "CC-CFG-027", "CC-CFG-028",
                                                "CC-CFG-031"))
expect_equal(references$id, c("CC-CFG-021", "CC-CFG-022", "CC-CFG-027", "CC-CFG-028", "CC-CFG-031"))
expect_equal(references$outcome, c("ok", "skipped", "warning", "skipped", "skipped"))

# the rules comparing with OpenAlex do not pick one of the references
metadata_rules <- paste0("CC-MET-00", 4:8)
compared <- with_several("reference", dois, metadata_rules)
expect_equal(compared$id, metadata_rules)
expect_equal(unique(compared$outcome), "skipped")
expect_true(all(grepl("several", compared$detail)))

# and the validation of the metadata says why it compared nothing
several_references <- tempfile(fileext = ".yml")
yaml::write_yaml(config_with("reference", dois), several_references)
metadata <- suppressMessages(validate_codecheck_yml_metadata(several_references, strict = TRUE,
                                                             stop_on_error = FALSE))
expect_false(metadata$valid)
expect_true(any(grepl("several", unlist(metadata$issues))))
unlink(several_references)

# rules that the specification version does not have are no results, not an error
expect_equal(nrow(validate_codecheck_yml_rules(complete, spec_version = "1.0", rules = "CC-CFG-034",
                                               stop_on_error = FALSE, quiet = TRUE)), 0L)

# the gate of the register stops with a message of its own, not an R error
for (field in c("report", "reference")) {
  expect_error(validate_codecheck_yml(config_with(field, dois)), pattern = "several", info = field)
}

# --- CC-CFG-034 certificate-matches-reserved ---

# The cases of chekhov's reserved_test.go, with the identifier read from the
# title of the check's issue when that carries the label "id assigned".
source("mocks.R")
reserving <- function(title, labels = "id assigned") {
  function(number) list(number = number, title = title, labels = lapply(labels, function(l) list(name = l)))
}
cfg034 <- function(certificate, get_issue, issue = 231, comments = list()) {
  config <- complete
  config$certificate <- certificate
  with_mocked_codecheck(
    list(register_github_issue = get_issue,
         register_github_issue_comments = function(number) comments),
    validate_codecheck_yml_rules(config, rules = "CC-CFG-034", issue = issue,
                                 stop_on_error = FALSE, quiet = TRUE))
}

expect_equal(cfg034("2026-032", reserving("A, B | 2026-032"))$outcome, "ok")
expect_equal(cfg034("2026-032 ", reserving("A, B |  2026-032 "))$outcome, "ok")
expect_equal(cfg034("2026-032", reserving("A | B | 2026-032", c("journal", "ID assigned")))$outcome, "ok")

other_identifier <- cfg034("2026-032", reserving("A, B | 2026-105"))
expect_equal(other_identifier$outcome, "error")
expect_true(grepl("2026-032", other_identifier$detail, fixed = TRUE))
expect_true(grepl("2026-105", other_identifier$detail, fixed = TRUE))

# nothing known to be reserved: no label, a title without one identifier in
# its place, such as a group's range, an unreadable issue
for (get_issue in list(reserving("A, B | 2026-105", "journal"), reserving("A, B | 2026-105", character(0)),
                       reserving("A, B | 2026-NNN"), reserving("2026-105"),
                       reserving("AGILEGIS 2026 | 2026-004/2026-017"),
                       function(number) stop("offline"))) {
  expect_equal(cfg034("2026-032", get_issue)$outcome, "skipped")
}

# no certificate, or no issue: skipped without asking GitHub
asked <- FALSE
asking <- function(number) asked <<- TRUE
expect_equal(cfg034(NULL, asking)$outcome, "skipped")
expect_equal(cfg034("2026-032", asking, issue = NULL)$outcome, "skipped")
expect_false(asked)

# The bot's record on the issue comes before the title, as in chekhov's
# heldCertificate(): the oldest comment by the bot that opens with the marker.
record <- function(certificate = "2026-032", check = "codecheckers/register#231", by = "chekhovbot",
                   kind = "record", version = 1, before = "") {
  roles <- paste0('"handling_editor":"editor"',
                  if (!is.null(certificate)) paste0(',"certificate":"', certificate, '"'))
  list(user = list(login = by),
       body = paste0(before, "<!-- chekhov:", kind, ' {"v":', version, ',"check":"', check, '","roles":{',
                     roles, "}} -->\n<!-- chekhov:sig abc== -->\n\n**Roles on this check**"))
}
untitled <- reserving("A, B", character(0))
expect_equal(cfg034("2026-032", untitled, comments = list(record()))$outcome, "ok")
expect_equal(cfg034("2026-032", untitled, comments = list(record(kind = "roles")))$outcome, "ok")
expect_equal(cfg034("2026-032", untitled, comments = list(record(check = "Codecheckers/Register#231")))$outcome, "ok")
expect_equal(cfg034("2026-032", reserving("A, B | 2026-105"), comments = list(record()))$outcome, "ok",
             info = "the record comes before the title")
other_record <- cfg034("2026-032", reserving("A, B | 2026-032"), comments = list(record("2026-105")))
expect_equal(other_record$outcome, "error")
expect_true(grepl("2026-105", other_record$detail, fixed = TRUE))
expect_equal(cfg034("2026-032", untitled, comments = list(record(), record("2026-105")))$outcome, "ok",
             info = "the oldest record counts")
expect_equal(cfg034("2026-032", untitled, comments = list(record(" 2026-032 ")))$outcome, "ok")
two_recorded <- record()
two_recorded$body <- sub('"2026-032"', '["2026-032","2026-033"]', two_recorded$body, fixed = TRUE)
expect_equal(cfg034("2026-032", untitled, comments = list(two_recorded))$outcome, "skipped")
# a record without an identifier leaves it to the title
expect_equal(cfg034("2026-032", reserving("A, B | 2026-105"), comments = list(record(NULL)))$outcome, "error")
# what is no record of the bot is not read
for (comment in list(record("2026-105", by = "somebody"), record("2026-105", before = "> quoted "),
                     list(user = NULL, body = "hello"), list(user = list(login = "chekhovbot"), body = NULL))) {
  expect_equal(cfg034("2026-032", reserving("A, B | 2026-032"), comments = list(comment))$outcome, "ok")
}
# a record the bot would not act on decides nothing, and neither does the title
for (comment in list(record(check = "codecheckers/register#230"), record(version = 2),
                     list(user = list(login = "chekhovbot"), body = "<!-- chekhov:record {broken -->"),
                     list(user = list(login = "chekhovbot"), body = '<!-- chekhov:record {"v":1'))) {
  expect_equal(cfg034("2026-032", reserving("A, B | 2026-105"), comments = list(comment))$outcome, "skipped")
}

# several certificates are no identifier to compare, and no crash
expect_equal(cfg034(c("2026-032", "2026-033"), reserving("A, B | 2026-032"))$outcome, "skipped")

# specification 1.0 has no such rule: an issue given for nothing is said
expect_warning(validate_codecheck_yml_rules(complete, spec_version = "1.0", issue = 231,
                                            stop_on_error = FALSE, quiet = TRUE),
               pattern = "1.0 has no rule CC-CFG-034")

assignInNamespace("codecheck_GET", online_GET, ns = "codecheck")
