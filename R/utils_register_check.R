#' Function for checking ceritificate id if there is a codecheck_yaml.
#' If there is a mismatch a stop is sent. Else a warning is thrown.
#' 
#' @param codecheck_yaml The codecheck yaml file
#' @param entry The registry entry
#' @return None
check_certificate_id <- function(entry, codecheck_yaml) {
  # Codecheck.yml found, proceeding to check certificate id
  if (!is.null(codecheck_yaml)) {
    # validate config file
    validate_codecheck_yml(codecheck_yaml)

    # check certificate ID
    if (entry$Certificate != codecheck_yaml$certificate) {
      stop(
        "Certificate mismatch, register: ", entry$Certificate,
        " vs. repo ", codecheck_yaml$certificate
      )
    }
  }

  # Codecheck.yml not found, throwing warning
  else {
    warning(entry$Certificate, " does not have a codecheck.yml file")
  }
}

#' Check that the certificate identifier is the one reserved in the entry's issue
#'
#' Rule `CC-CFG-034`, which specification 1.0 does not have. An issue that
#' several entries share, e.g. one for all checks of a conference, is not
#' compared. A mismatch is reported at once, and so is a rule that could not
#' decide.
#'
#' @param entry The registry entry
#' @param codecheck_yaml The codecheck yaml file, or `NULL`
#' @param register The whole register, to see which entries share the issue
#' @return The results that are errors, see [validate_codecheck_yml_rules()]: one
#'   row, none, or `NULL`
#' @keywords internal
#' @noRd
check_certificate_reserved <- function(entry, codecheck_yaml, register) {
  if (is.null(codecheck_yaml) || is.na(entry$Issue)) {
    return(NULL)
  }
  spec_version <- codecheck_spec_version(codecheck_yaml)
  if (sum(register$Issue == entry$Issue, na.rm = TRUE) > 1) {
    if ("CC-CFG-034" %in% codecheck_rules(spec_version)$id) {
      cli::cli_alert_info("{entry$Certificate}: CC-CFG-034 skipped, issue #{entry$Issue} is for several certificates")
    }
    return(NULL)
  }

  context <- rules_context(codecheck_yaml)
  context$issue <- entry$Issue
  results <- run_rules(context, spec_version, "CC-CFG-034")
  for (reason in results$detail[results$outcome == "skipped"]) {
    cli::cli_alert_info("{entry$Certificate}: CC-CFG-034 skipped, {reason}")
  }
  errors <- results[results$outcome == "error", ]
  for (mismatch in errors$detail) {
    cli::cli_alert_danger("{entry$Certificate}: CC-CFG-034 {mismatch}")
  }
  errors
}

#' Check that a repository is archived
#'
#' The checked repository should be archived (read-only) once the check is
#' complete, see codecheckers/codecheck#25. Only applies to GitHub/GitLab
#' repositories; a lookup failure degrades to a no-op rather than aborting the
#' whole register check.
#'
#' @param entry The registry entry
#' @param spec The parsed repository spec, see `parse_repository_spec()`
#' @return None
check_repository_archived <- function(entry, spec) {
  metadata <- switch(spec[["type"]],
    "github" = get_github_repo_metadata(spec[["repo"]]),
    "gitlab" = get_gitlab_project_metadata(spec[["repo"]]),
    NULL
  )

  if (is.null(metadata)) {
    return(invisible(NULL))
  }

  if (identical(metadata$archived, FALSE)) {
    warning(entry$Certificate, " repository is not archived: ", spec[["repo"]])
  }
}

#' Check that a repository advertises the CODECHECK badge
#'
#' The community workflow asks codecheckers to add a CODECHECK badge to the
#' original repository, see codecheckers/codecheck#75. A missing badge is
#' informational only, not a defect, so this reports via `cli::cli_alert_info()`
#' rather than `warning()`.
#'
#' @param entry The registry entry
#' @param spec The parsed repository spec, see `parse_repository_spec()`
#' @return None
check_repository_badge <- function(entry, spec) {
  readme <- switch(spec[["type"]],
    "github" = get_github_readme_raw(spec[["repo"]]),
    "gitlab" = get_gitlab_readme_raw(spec[["repo"]]),
    NULL
  )

  if (is.null(readme)) {
    return(invisible(NULL))
  }

  badge_markers <- c("codeworks-badge", "codecheck-badge", "codecheck.org.uk/img")
  if (!any(sapply(badge_markers, grepl, x = readme, fixed = TRUE))) {
    cli::cli_alert_info("{entry$Certificate} repository does not yet have a CODECHECK badge: {spec[['repo']]}")
  }
}

#' Check that a repository has a license
#'
#' Not required by the CODECHECK spec, but good practice, see the TODO in
#' `register_check()`. Informational only.
#'
#' @param entry The registry entry
#' @param spec The parsed repository spec, see `parse_repository_spec()`
#' @return None
check_repository_license <- function(entry, spec) {
  metadata <- switch(spec[["type"]],
    "github" = get_github_repo_metadata(spec[["repo"]]),
    "gitlab" = get_gitlab_project_metadata(spec[["repo"]]),
    NULL
  )

  if (is.null(metadata)) {
    return(invisible(NULL))
  }

  if (is.null(metadata$license)) {
    cli::cli_alert_info("{entry$Certificate} repository has no license: {spec[['repo']]}")
  }
}

#' Check that a repository advertises the "codecheck" topic tag
#'
#' The community workflow asks codecheckers to tag the checked repository with
#' the `codecheck` topic, see codecheckers/codecheck#14 and
#' <https://github.com/search?q=topic%3Acodecheck+fork%3Atrue+org%3Acodecheckers&type=Repositories>.
#' A missing topic is informational only, not a defect, so this reports via
#' `cli::cli_alert_info()` rather than `warning()`, matching
#' `check_repository_badge()`.
#'
#' @param entry The registry entry
#' @param spec The parsed repository spec, see `parse_repository_spec()`
#' @return None
check_repository_topic <- function(entry, spec) {
  metadata <- switch(spec[["type"]],
    "github" = get_github_repo_metadata(spec[["repo"]]),
    "gitlab" = get_gitlab_project_metadata(spec[["repo"]]),
    NULL
  )

  if (is.null(metadata)) {
    return(invisible(NULL))
  }

  if (!("codecheck" %in% unlist(metadata$topics))) {
    cli::cli_alert_info("{entry$Certificate} repository does not have the 'codecheck' topic tag: {spec[['repo']]}")
  }
}

#' Normalize a paper title for near-duplicate comparison
#'
#' Case, markup, punctuation and whitespace only - deliberately loose, since the
#' point is to catch the same paper recorded twice with slightly different
#' formatting (e.g. a certificate's own "Title" typed by hand rather than
#' pasted), not to be a general string-similarity metric.
#'
#' @param title A paper title, or `NA`.
#' @return The normalized title, or `NA_character_`.
#' @keywords internal
normalize_title_for_comparison <- function(title) {
  if (is.null(title) || is.na(title) || !nzchar(trimws(title))) {
    return(NA_character_)
  }
  # Markup such as <i> goes, and a non-breaking space becomes a space before
  # punctuation is removed, which would otherwise delete it. Punctuation goes
  # before whitespace is collapsed, so a separator such as " - " between title
  # and subtitle reduces to one space.
  title <- gsub("<[^>]+>", "", tolower(title))
  title <- gsub("\u00a0", " ", title)
  title <- gsub("[[:punct:]]", "", title)
  trimws(gsub("\\s+", " ", title))
}

#' Check for certificates that likely check the same paper without a shared work key
#'
#' codecheckers/register#150's flagship case (#133/#149, certificates
#' 2024-017/2024-025): two certificates for the same paper, but one's
#' `Work reference` is a DOI and the other's is a preprint PDF URL, so
#' [normalize_work_key()] gives them different (or missing) keys and they
#' never land on the same `/works/` page. This is intentionally *not*
#' resolved automatically - see the "Grouping" decision in the #150/#123
#' implementation plan (group by DOI only, report near-duplicates) - a title
#' match is exactly the kind of ambiguous signal that should be reviewed by
#' hand, not merged silently.
#'
#' @param certs Character vector of certificate IDs.
#' @param work_keys Character vector of normalized work keys (see
#'   [normalize_work_key()]), same length/order as `certs`.
#' @param titles Character vector of paper titles, same length/order.
#' @param other_refs Optional list of data frames, each certificate's further
#'   references (see [get_reference_other()]), same length/order. Certificates
#'   whose DOIs are linked through them are one work (see
#'   [build_work_relations()]) - recording the other version is exactly what
#'   this warning asks for - and are not reported.
#' @return None; a `warning()` per group of near-duplicates found.
#' @keywords internal
check_near_duplicate_works <- function(certs, work_keys, titles, other_refs = NULL) {
  related <- if (is.null(other_refs)) list() else build_work_relations(certs, work_keys, other_refs)
  # Whether the certificates at these positions all reference one work: each
  # names at least one DOI, and every DOI is the first one's or related to it.
  # A certificate whose reference is not a DOI counts through its further
  # references.
  linked <- function(group) {
    dois <- lapply(group, function(i) {
      d <- c(work_keys[i], if (!is.null(other_refs)) other_refs[[i]]$doi)
      d[!is.na(d)]
    })
    if (any(lengths(dois) == 0)) return(FALSE)
    first <- dois[[1]][1]
    work <- c(first, related[[first]]$doi)
    all(vapply(dois, function(d) any(d %in% work), logical(1)))
  }

  norm_titles <- vapply(titles, normalize_title_for_comparison, character(1))
  usable <- !is.na(norm_titles)
  if (!any(usable)) {
    return(invisible(NULL))
  }

  groups <- split(which(usable), norm_titles[usable])
  for (group in groups) {
    if (length(group) < 2) next
    keys <- work_keys[group]
    if (length(unique(keys)) > 1 && !linked(group)) {
      detail <- paste(
        sprintf("%s (%s)", certs[group], ifelse(is.na(keys), "no DOI", keys)),
        collapse = ", "
      )
      warning(
        "Certificates share a paper title but not a DOI-normalized work key - ",
        "possible same-paper duplicate that will render as separate /works/ ",
        "pages: ", detail
      )
    }
  }
  invisible(NULL)
}

#' Check for certificates that share a report DOI
#'
#' Two certificates for two different papers, both naming the same archived
#' record (certificates 2025-009/2025-010 and OSF record `gv2z4`). The register
#' renders both perfectly well, so this is invisible there, but the report DOI
#' is what identifies a certificate everywhere else: it is the dedup key for the
#' Wikidata and Wikibase export, so two certificates sharing one collapse into a
#' single item and whichever is written second silently wins. Almost always the
#' cause is a second certificate deposited into the first one's record by
#' mistake.
#'
#' @param certs Character vector of certificate IDs.
#' @param reports Character vector of report DOIs/URLs, same length/order.
#' @return None; a `warning()` per group of certificates sharing a report.
#' @keywords internal
check_duplicate_reports <- function(certs, reports) {
  normalized <- toupper(sub("^https?://(dx\\.)?doi\\.org/", "", trimws(as.character(reports))))
  usable <- !is.na(normalized) & nzchar(normalized)
  if (!any(usable)) {
    return(invisible(NULL))
  }

  groups <- split(which(usable), normalized[usable])
  for (group in groups) {
    if (length(group) < 2) next
    warning(
      "Certificates share a report DOI, which identifies a certificate in the ",
      "Wikidata/Wikibase export and would make them one item: ",
      paste(certs[group], collapse = ", "), " all report ", normalized[group][1]
    )
  }
  invisible(NULL)
}

#' Normalize a person's name for conflict comparison
#'
#' Reduced to "first initial + surname" (the last whitespace-separated
#' token, periods stripped) so that a spelled-out middle name, a missing
#' middle initial, or a full given name vs. its initial (all routine
#' transcription differences between a certificate's codecheck.yml and its
#' co-authors' own spelling) do not read as a conflict - only a materially
#' different name does. Not a general name-matching algorithm: a
#' double-barrelled surname written with a space in one certificate and a
#' hyphen in another can still produce a false positive here, and that is an
#' accepted trade-off for a check that only needs to flag "look at this by
#' hand", not adjudicate it.
#'
#' @param name A person's name.
#' @return The normalized comparison key.
#' @keywords internal
normalize_name_for_comparison <- function(name) {
  name <- tolower(trimws(name))
  name <- gsub("\\.", "", name, fixed = FALSE)
  tokens <- strsplit(name, "\\s+")[[1]]
  tokens <- tokens[nzchar(tokens)]
  if (length(tokens) == 0) return("")
  if (length(tokens) == 1) return(tokens)
  paste(substr(tokens[1], 1, 1), tokens[length(tokens)])
}

#' Check for ORCIDs and names used inconsistently across the register
#'
#' Surfaces the two shapes of data-entry error a person page would otherwise
#' make visible only by an odd-looking page (codecheckers/register#123): the
#' same ORCID attached to two different people's names (typically one
#' certificate's data copied from another and only the name changed), or the
#' same name attached to two different ORCIDs (typically a typo in the
#' ORCID). Deliberately a warning, not a stop - the source `codecheck.yml`
#' files are fixed by hand, separately, this only needs to point at them.
#'
#' @param certs,orcids,names Character vectors, same length/order: one row
#'   per (certificate, ORCID-bearing person) pair, from either a paper
#'   author or a codechecker (see [add_person_records()], whose per-row
#'   logic this mirrors for the whole register at once).
#' @return None; a `warning()` per conflict found.
#' @keywords internal
check_orcid_conflicts <- function(certs, orcids, names) {
  if (length(orcids) == 0) {
    return(invisible(NULL))
  }

  # `names` (the parameter) shadows base::names() for the rest of this
  # function - every lookup of the *function* below must go through
  # `base::names()` explicitly.
  person_names <- names
  norm_names <- vapply(person_names, normalize_name_for_comparison, character(1))

  # Same ORCID, materially different names
  by_orcid <- split(seq_along(orcids), orcids)
  for (idx in by_orcid) {
    if (length(unique(norm_names[idx])) > 1) {
      detail <- paste(sprintf('"%s" (%s)', person_names[idx], certs[idx]), collapse = ", ")
      warning("ORCID ", orcids[idx[1]], " is recorded under different names: ", detail)
    }
  }

  # Same name, different ORCIDs
  by_name <- split(seq_along(orcids), norm_names)
  for (key in base::names(by_name)) {
    idx <- by_name[[key]]
    if (nzchar(key) && length(unique(orcids[idx])) > 1) {
      detail <- paste(sprintf("%s (%s)", orcids[idx], certs[idx]), collapse = ", ")
      warning("Name \"", person_names[idx[1]], "\" is recorded under different ORCIDs: ", detail)
    }
  }
  invisible(NULL)
}

#' Function issue status. If the issue is not closed a warning is thrown
#' stating that the issue is still open.
#'
#' @param entry The codecheck entry
#' @return None
check_issue_status <- function(entry) {
  if (!is.na(entry$Issue)) {
    # get the status and labels from an issue
    issue <- register_github_issue(entry$Issue)
    if (issue$state != "closed") {
      warning(
        entry$Certificate, " issue is still open: <",
        CONFIG$HYPERLINKS[["codecheck_issue"]],
        entry$Issue, ">"
      )
    }
  }
}
