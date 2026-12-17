# Tests for the register-wide rules, see validate_register_rules()

library(codecheck)

register_of <- function(ids, types = "community", venues = "codecheck") {
  data.frame(Certificate = ids,
             Repository = "github::codecheckers/example",
             Type = rep_len(types, length(ids)),
             Venue = rep_len(venues, length(ids)),
             Issue = NA, stringsAsFactors = FALSE)
}

venues_csv <- tempfile(fileext = ".csv")
write.csv(data.frame(name = c("codecheck", "GigaScience"),
                     longname = c("CODECHECK", "GigaScience"),
                     label = c("a", "b")),
          venues_csv, row.names = FALSE)

# The register repository's issues, instead of asking GitHub
fake_issues <- function() {
  issues <- data.frame(number = c(1L, 2L, 3L),
                       title = c("2026-001 A check", "2026-002 B check", "a pull request"),
                       stringsAsFactors = FALSE)
  # labels that match a row of Type community at the venue codecheck, CC-REG-008
  issues$labels <- list(c("community", "codecheck"), c("community", "codecheck"), character(0))
  issues
}

run <- function(register, ...) {
  validate_register_rules(register, venues_file = venues_csv, get_issues = fake_issues,
                          stop_on_error = FALSE, quiet = TRUE, ...)
}
outcome_of <- function(results, id) results$outcome[results$id == id]
detail_of <- function(results, id) results$detail[results$id == id]

# --- a good register passes every rule ---

good <- register_of(c("2025-001", "2025-002", "2026-001"))
results <- run(good)
expect_equal(sort(results$id), c("CC-REG-002", "CC-REG-004", "CC-REG-005",
                                  "CC-REG-006", "CC-REG-007", "CC-REG-008",
                                  "CC-REG-009"))
expect_true(all(results$outcome[results$id %in% c("CC-REG-002", "CC-REG-004", "CC-REG-005", "CC-REG-009")] == "ok"))
# without Issue numbers there is nothing to look up
expect_true(all(results$outcome[results$id %in% c("CC-REG-006", "CC-REG-007", "CC-REG-008")] == "skipped"))

# --- CC-REG-002 certificate-id-sequence ---

# Gaps from reserved, unused identifiers are normal: today's register jumps
# from 2025-022 to 2025-025 and from 2026-019 to 2026-023.
with_gaps <- register_of(c(sprintf("2025-%03d", c(1:22, 25, 27, 28)),
                           sprintf("2026-%03d", c(1, 4:19, 23))))
expect_equal(outcome_of(run(with_gaps), "CC-REG-002"), "ok")

# A jump of nine is still allowed, ten is not.
expect_equal(outcome_of(run(register_of(c("2026-001", "2026-010"))), "CC-REG-002"), "ok")
jump <- run(register_of(c("2026-001", "2026-011")))
expect_equal(outcome_of(jump, "CC-REG-002"), "error")
expect_true(grepl("2026-011 (after 2026-001)", detail_of(jump, "CC-REG-002"), fixed = TRUE))

# A typo in the number, the first of a year starting high, a future year and a
# malformed identifier all fail; the order of the rows does not matter.
expect_equal(outcome_of(run(register_of(c("2026-002", "2026-230", "2026-001"))), "CC-REG-002"), "error")
expect_equal(outcome_of(run(register_of("2024-111")), "CC-REG-002"), "error")
future <- run(register_of(paste0(as.integer(format(Sys.Date(), "%Y")) + 1, "-001")))
expect_true(grepl("future year", detail_of(future, "CC-REG-002")))
malformed <- run(register_of(c("2026-001", "2026-2")))
expect_true(grepl("not YYYY-NNN: 2026-2", detail_of(malformed, "CC-REG-002"), fixed = TRUE))

# --- CC-REG-004 type-known ---

bad_type <- run(register_of(c("2026-001", "2026-002"), types = c("journal", "Journal")))
expect_equal(outcome_of(bad_type, "CC-REG-004"), "error")
expect_true(grepl("2026-002 'Journal'", detail_of(bad_type, "CC-REG-004"), fixed = TRUE))

# --- CC-REG-005 venue-known, a warning ---

bad_venue <- run(register_of(c("2026-001", "2026-002"), venues = c("codecheck", "Nature")))
expect_equal(outcome_of(bad_venue, "CC-REG-005"), "warning")
expect_true(grepl("2026-002 'Nature'", detail_of(bad_venue, "CC-REG-005"), fixed = TRUE))
# No venues.csv, nothing to compare with.
no_venues <- validate_register_rules(good, venues_file = "does-not-exist.csv",
                                     stop_on_error = FALSE, quiet = TRUE)
expect_equal(outcome_of(no_venues, "CC-REG-005"), "skipped")

# --- CC-REG-006 issue-exists and CC-REG-007 issue-references-certificate ---

with_issues <- function(ids, issues) {
  register <- register_of(ids)
  register$Issue <- issues
  run(register)
}
ok_issues <- with_issues(c("2026-001", "2026-002"), c(1, 2))
expect_equal(outcome_of(ok_issues, "CC-REG-006"), "ok")
expect_equal(outcome_of(ok_issues, "CC-REG-007"), "ok")

# a row without an issue is fine, one with an issue that does not exist is not
missing_issue <- with_issues(c("2026-001", "2026-002"), c(NA, 99))
expect_equal(outcome_of(missing_issue, "CC-REG-006"), "warning")
expect_true(grepl("2026-002 (#99)", detail_of(missing_issue, "CC-REG-006"), fixed = TRUE))
expect_equal(outcome_of(missing_issue, "CC-REG-007"), "skipped")

# an issue whose title does not name the certificate
wrong_title <- with_issues(c("2026-001", "2026-002"), c(1, 3))
expect_equal(outcome_of(wrong_title, "CC-REG-006"), "ok")
expect_equal(outcome_of(wrong_title, "CC-REG-007"), "warning")
expect_true(grepl("2026-002 (#3 'a pull request')", detail_of(wrong_title, "CC-REG-007"),
                  fixed = TRUE))

# a group's issue names a range of identifiers
title_ids <- codecheck:::title_certificate_ids
expect_true("2025-012" %in% title_ids("AGILE Reproducibility Reviews 2025 (2025-008 - 2025-017)"))
expect_true("2026-010" %in% title_ids("AGILEGIS 2026 | 2026-004/2026-017"))
expect_false("2026-018" %in% title_ids("AGILEGIS 2026 | 2026-004/2026-017"))
expect_equal(title_ids("Baetzel | 2026-020"), "2026-020")
expect_equal(title_ids("Update licensing information"), character(0))
expect_equal(title_ids("2026-0012"), character(0))

# GitHub unreachable: both skip, and the issues are asked for only once
calls <- 0
unreachable <- validate_register_rules(
  transform(register_of("2026-001"), Issue = 1), venues_file = venues_csv,
  get_issues = function() { calls <<- calls + 1; stop("offline") },
  stop_on_error = FALSE, quiet = TRUE)
expect_equal(outcome_of(unreachable, "CC-REG-006"), "skipped")
expect_equal(outcome_of(unreachable, "CC-REG-007"), "skipped")
expect_equal(calls, 1)

# --- stopping, strict and reading from a file ---

expect_error(validate_register_rules(register_of("2026-042"), venues_file = venues_csv,
                                     quiet = TRUE),
             pattern = "CC-REG-002")
# A warning does not stop, unless strict makes it an error.
expect_silent(validate_register_rules(bad_venue_register <- register_of("2026-001", venues = "Nature"),
                                      venues_file = venues_csv, quiet = TRUE))
expect_error(validate_register_rules(bad_venue_register, venues_file = venues_csv,
                                     strict = TRUE, quiet = TRUE),
             pattern = "CC-REG-005")

register_csv <- tempfile(fileext = ".csv")
writeLines(c("Certificate,Repository,Type,Venue,Issue",
             "2026-001,github::codecheckers/a,community,codecheck,1",
             "#2026-002,github::codecheckers/b,community,codecheck,2",
             "2026-003,github::codecheckers/c,community,codecheck,NA"),
           register_csv)
from_file <- validate_register_rules(register_csv, venues_file = venues_csv, get_issues = fake_issues,
                                     stop_on_error = FALSE, quiet = TRUE)
expect_true(all(from_file$outcome == "ok"),
            info = "a commented-out row is not part of the register")

# The report names the file and every rule.
report <- capture.output(validate_register_rules(register_csv, venues_file = venues_csv,
                                                 get_issues = fake_issues),
                         type = "message")
expect_true(any(grepl(register_csv, report, fixed = TRUE)))
expect_true(any(grepl("CC-REG-004 type-known", report, fixed = TRUE)))

# --- CC-REG-008 issue-labels-match-row ---

# The venue conventions of the register: a type carried by one venue only
# (community, conference) names it; the journals share a type and need a
# label of their own, their name; codecheck NL has its own label, check-nl.
labels_venues <- tempfile(fileext = ".csv")
write.csv(data.frame(name = c("codecheck", "codecheck NL", "AGILEGIS", "GigaScience", "JOSIS"),
                     label = c("community", "check-nl", "conference", "journal", "journal")),
          labels_venues, row.names = FALSE)
labelled <- function(...) {
  labels <- list(...)
  function() {
    issues <- data.frame(number = seq_along(labels),
                         title = sprintf("2026-%03d a check", seq_along(labels)),
                         stringsAsFactors = FALSE)
    issues$labels <- labels
    issues
  }
}
labels_rule <- function(types, venues, ...) {
  register <- register_of(sprintf("2026-%03d", seq_along(types)), types, venues)
  register$Issue <- seq_along(types)
  validate_register_rules(register, venues_file = labels_venues, get_issues = labelled(...),
                          stop_on_error = FALSE, quiet = TRUE)
}
reg008 <- function(...) {
  results <- labels_rule(...)
  results[results$id == "CC-REG-008", ]
}

# matching rows: a type that names its one venue, a journal with its venue
# label, codecheck NL with its own label, label case ignored
expect_equal(reg008(c("community", "conference", "journal", "community", "journal"),
                    c("codecheck", "AGILEGIS", "GigaScience", "codecheck NL", "JOSIS"),
                    "community", "conference", c("journal", "GigaScience"),
                    c("community", "check-nl"), c("Journal", "josis"))$outcome, "ok")
expect_equal(reg008("community", "codecheck", c("community", "good first issue"))$outcome, "ok")

# a wrong type label, with the labels the row wants
wrong_type <- reg008("community", "codecheck", "journal")
expect_equal(wrong_type$outcome, "warning")
expect_true(grepl("type label 'journal', Type 'community'", wrong_type$detail, fixed = TRUE))
expect_true(grepl("wants [community]", wrong_type$detail, fixed = TRUE))

# two type labels, and none
expect_true(grepl("2 type labels", reg008("community", "codecheck", c("community", "journal"))$detail, fixed = TRUE))
expect_true(grepl("0 type labels", reg008("community", "codecheck", "codecheck")$detail, fixed = TRUE))

# a journal without its venue label: the type is shared, so it names no venue
journal <- reg008("journal", "GigaScience", "journal")
expect_equal(journal$outcome, "warning")
expect_true(grepl("no venue named", journal$detail, fixed = TRUE))
expect_true(grepl("wants [journal, GigaScience]", journal$detail, fixed = TRUE))

# community alone names codecheck, not codecheck NL, which wants check-nl
nl <- reg008("community", "codecheck NL", "community")
expect_equal(nl$outcome, "warning")
expect_true(grepl("names 'codecheck'", nl$detail, fixed = TRUE))
expect_true(grepl("wants [community, check-nl]", nl$detail, fixed = TRUE))

# labels naming two venues
expect_true(grepl("names 'GigaScience' and 'JOSIS'",
                  reg008("journal", "GigaScience", c("journal", "GigaScience", "JOSIS"))$detail, fixed = TRUE))

# a venue venues.csv does not list: only the type is compared, CC-REG-005 reports the venue
unlisted <- labels_rule("journal", "IEEE Access", "journal")
expect_equal(unlisted$outcome[unlisted$id == "CC-REG-008"], "ok")
expect_equal(unlisted$outcome[unlisted$id == "CC-REG-005"], "warning")

# an issue that does not exist is CC-REG-006's finding, and a listing
# without labels skips the rule
missing_issue <- register_of("2026-001", "community", "codecheck")
missing_issue$Issue <- 99
expect_equal(outcome_of(validate_register_rules(missing_issue, venues_file = labels_venues,
                                                get_issues = labelled("community"),
                                                stop_on_error = FALSE, quiet = TRUE), "CC-REG-008"),
             "skipped")
with_issue <- register_of("2026-001", "community", "codecheck")
with_issue$Issue <- 1
no_labels <- function() data.frame(number = 1L, title = "2026-001 a check", stringsAsFactors = FALSE)
expect_equal(outcome_of(validate_register_rules(with_issue, venues_file = labels_venues,
                                                get_issues = no_labels,
                                                stop_on_error = FALSE, quiet = TRUE), "CC-REG-008"),
             "skipped")

# venues.csv without labels, or without rows: no venue carries a type, and
# nothing breaks
unlabelled <- data.frame(name = "codecheck", label = NA_character_, stringsAsFactors = FALSE)
expect_equal(codecheck:::issue_label_venues("community", "community", unlabelled), character(0))
empty_venues <- tempfile(fileext = ".csv")
writeLines("name", empty_venues)
expect_equal(nrow(codecheck:::register_rules_context(register_of("2026-001"), empty_venues)$venue_table), 0)
unlink(empty_venues)

# for every venue, the labels the rule asks for are labels it accepts
# (chekhov's TestTheLabelsWantedNameTheVenue)
venue_types <- c(codecheck = "community", `codecheck NL` = "community", AGILEGIS = "conference",
                 GigaScience = "journal", JOSIS = "journal")
venue_table <- read.csv(labels_venues, as.is = TRUE)
for (venue in names(venue_types)) {
  wanted <- codecheck:::issue_labels_wanted(venue_types[[venue]], venue, venue_table)
  expect_equal(reg008(venue_types[[venue]], venue, wanted)$outcome, "ok",
               info = paste("the labels wanted for", venue, "name it"))
}
unlink(labels_venues)

# --- CC-REG-009 repository-in-organisation, a warning ---

# The cases of chekhov's organisations_test.go and stub_test.go, so that the
# register and the bot decide alike (codecheckers/chekhov#76).

# one cell of the organisations column
read_organisations <- codecheck:::venue_organisations
expect_organisations <- function(cell, allowed = character(0), invalid = character(0)) {
  expect_equal(read_organisations(cell), list(allowed = allowed, invalid = invalid),
               info = paste0("the cell '", cell, "'"))
}
expect_organisations("")
expect_organisations(NA)
expect_organisations(character(0))
expect_organisations("github::org-a", "github::org-a")
expect_organisations("github::org-a;gitlab::ga", c("github::org-a", "gitlab::ga"))
expect_organisations(" github::org-a ; github::org-b; ", c("github::org-a", "github::org-b"))
expect_organisations("gitlab::group/sub/deeper", "gitlab::group/sub/deeper")
expect_organisations("github::org-a;org-b", "github::org-a", "org-b")
expect_organisations("osf::abcde", invalid = "osf::abcde")
expect_organisations("github::org-a/repo", invalid = "github::org-a/repo")
expect_organisations("gitlab::group//sub", invalid = "gitlab::group//sub")
expect_organisations("gitlab::group/", invalid = "gitlab::group/")
expect_organisations("github::", invalid = "github::")

organisations_venues <- tempfile(fileext = ".csv")
reg009 <- function(repositories, venues = "V", organisations = "", venues_file = organisations_venues) {
  write.csv(data.frame(name = c("V", "Other"), label = "journal",
                       organisations = c(organisations, "github::other-org")),
            organisations_venues, row.names = FALSE)
  register <- register_of(sprintf("2026-%03d", seq_along(repositories)), "journal", venues)
  register$Repository <- repositories
  results <- validate_register_rules(register, venues_file = venues_file, get_issues = fake_issues,
                                     stop_on_error = FALSE, quiet = TRUE)
  results[results$id == "CC-REG-009", ]
}
expect_held <- function(organisation, repository, held) {
  expect_equal(reg009(repository, organisations = organisation)$outcome, if (held) "ok" else "warning",
               info = paste(organisation, if (held) "holds" else "does not hold", repository))
}

# the two organisations every venue may use
expect_held("", "github::codecheckers/demo", TRUE)
expect_held("", "github::CodeCheckers/demo", TRUE)
expect_held("", "gitlab::cdchck/group/demo", TRUE)
expect_held("", "github::codecheckers-too/demo", FALSE)
# the organisation alone passes, as in the bot
expect_held("", "github::codecheckers", TRUE)
expect_held("", "gitlab::CDCHCK", TRUE)
expect_held("github::org-a", "github::org-a", FALSE)
expect_held("github::org-a", "github::org-a/", FALSE)
expect_held("", "github::cdchck/demo", FALSE)
expect_held("", "gitlab::codecheckers/demo", FALSE)

# the venue's own: platform and whole segments compared, case ignored
expect_held("github::org-a", "github::org-a/paper", TRUE)
expect_held("github::org-a", "github::Org-A/paper", TRUE)
expect_held("github::Org-A", "github::org-a/paper", TRUE)
expect_held("github::org-a", "github::org-a/reviews|reports/08", TRUE)
expect_held("github::org-a", "github::author/paper|org-a/08", FALSE)
expect_held("github::org-a", "github::org-ab/paper", FALSE)
expect_held("github::org-a", "gitlab::org-a/paper", FALSE)
expect_held("github::org.a", "github::org-a/paper", FALSE)
expect_held("github::org-a;gitlab::ga", "gitlab::ga/paper", TRUE)
# a GitLab subgroup holds what is below it, not beside, above or named like it
expect_held("gitlab::group/sub", "gitlab::group/sub/paper", TRUE)
expect_held("gitlab::group/sub", "gitlab::group/sub/deeper/paper", TRUE)
expect_held("gitlab::group/sub", "gitlab::group/subway/paper", FALSE)
expect_held("gitlab::group/sub", "gitlab::group/paper", FALSE)
expect_held("gitlab::group/sub", "gitlab::group/sub", FALSE)

# deposits have no organisation to be in
deposits <- c("osf::abcde", "zenodo::123", "zenodo-sandbox::123")
expect_equal(reg009(deposits)$outcome, "ok")

# the finding names the row, where the repository should be, and only the
# rows that are elsewhere
outside <- reg009(c("github::codecheckers/demo", "github::author/paper"), organisations = "github::org-a;gitlab::ga")
expect_equal(outside$outcome, "warning")
expect_true(grepl("2026-002 github::author/paper", outside$detail, fixed = TRUE))
expect_true(grepl("V: github::org-a, gitlab::ga", outside$detail, fixed = TRUE))
expect_true(grepl("github::codecheckers or gitlab::cdchck", outside$detail, fixed = TRUE))
expect_false(grepl("2026-001", outside$detail, fixed = TRUE))

# one venue's organisation is not another's; a venue is found whatever its case
expect_equal(reg009("github::other-org/paper", "V")$outcome, "warning")
expect_equal(reg009("github::other-org/paper", "other")$outcome, "ok")
expect_equal(reg009("github::other-org/paper", "Unlisted")$outcome, "warning")
expect_equal(reg009("github::other-org/paper", NA)$outcome, "warning")

# an entry without a known platform allows nothing and is named; the others count
unreadable <- reg009("github::nowhere/paper", organisations = "github::org-a;nowhere")
expect_equal(unreadable$outcome, "warning")
expect_true(grepl("cannot read 'nowhere' in venues.csv", unreadable$detail, fixed = TRUE))
expect_held("nowhere;github::org-a", "github::org-a/paper", TRUE)

# venues.csv is needed only for a repository outside the built-in organisations
expect_equal(reg009(c("github::codecheckers/a", deposits), venues_file = "does-not-exist.csv")$outcome, "ok")
missing_venues <- reg009("github::author/paper", venues_file = "does-not-exist.csv")
expect_equal(missing_venues$outcome, "skipped")
expect_true(grepl("venues.csv", missing_venues$detail, fixed = TRUE))

# venues.csv without the column, as venues_csv above: the built-in ones only
expect_equal(reg009("github::codecheckers/a", "codecheck", venues_file = venues_csv)$outcome, "ok")
expect_equal(reg009("github::author/paper", "codecheck", venues_file = venues_csv)$outcome, "warning")

# a malformed repository is CC-REG-003's finding, and does not hide another row's
malformed_repositories <- c("author/paper", "svn::author/paper", "github::", NA)
malformed <- reg009(malformed_repositories)
expect_equal(malformed$outcome, "skipped")
expect_true(grepl("CC-REG-003", malformed$detail, fixed = TRUE))
beside_malformed <- reg009(c("author/paper", "github::author/paper"))
expect_equal(beside_malformed$outcome, "warning")
expect_false(grepl("2026-001", beside_malformed$detail, fixed = TRUE))
no_repository <- register_of("2026-001")
no_repository$Repository <- NULL
expect_equal(outcome_of(run(no_repository), "CC-REG-009"), "skipped")

# a warning does not stop, unless strict
outside_register <- register_of("2026-001")
outside_register$Repository <- "github::author/paper"
expect_silent(validate_register_rules(outside_register, venues_file = venues_csv, quiet = TRUE))
expect_error(validate_register_rules(outside_register, venues_file = venues_csv, strict = TRUE, quiet = TRUE),
             pattern = "CC-REG-009")
unlink(organisations_venues)

# --- the real register, when it is checked out next to this package ---

real_register <- file.path("..", "..", "..", "register", "register.csv")
if (file.exists(real_register)) {
  real <- validate_register_rules(real_register,
                                  venues_file = file.path(dirname(real_register), "venues.csv"),
                                  get_issues = function() stop("not asking GitHub in tests"),
                                  stop_on_error = FALSE, quiet = TRUE)
  # the rules on the issues need GitHub
  real <- real[!real$id %in% c("CC-REG-006", "CC-REG-007", "CC-REG-008"), ]
  expect_true(all(real$outcome == "ok"),
              info = paste("the published register passes:", paste(real$detail, collapse = "; ")))
}

unlink(c(venues_csv, register_csv))
