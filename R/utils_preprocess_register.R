#' Function for clearing the register cache
#'
#' Removes everything cached below the R.cache root: the codecheck.yml files,
#' the codecheckers table, and the looked up OpenAlex IDs and abstracts. Use it
#' to pick up metadata that has changed at the source, the lookups themselves
#' never cache a failed request.
#'
#' With `certificates`, only what is cached about those certificates is
#' refreshed, and the rest of the cache - which takes minutes of API requests to
#' rebuild - is kept: the certificate's `codecheck.yml` is fetched again, and its
#' abstract, OpenAlex ID, certificate PDF link, report platform and Zenodo or
#' ResearchEquals policy record are removed, so the next render or check looks
#' them up anew. Entries shared with other certificates, such as a person's
#' ORCID affiliations, are kept. The certificate PDF in `certs_dir` is marked
#' for a refresh, so the next render downloads it again even when its `report`
#' is unchanged, e.g. after a file was replaced in the same OSF project; it
#' stays in place until a download replaces it.
#'
#' @param certificates Certificate identifiers, e.g. `"2025-009"`. `NULL`, the
#'   default, clears the whole cache.
#' @param register The register as a data frame, or a path to `register.csv`,
#'   used to find each certificate's repository.
#' @param certs_dir The directory of the rendered certificates, used with
#'   `certificates`.
#' @return 0 for success, 1 for failure, invisibly (see `unlink`); with
#'   `certificates`, invisibly the number of cache entries removed
#'
#' @author Daniel Nuest
#' @importFrom R.cache getCacheRootPath findCache
#' @export
register_clear_cache <- function(certificates = NULL, register = "register.csv",
                                 certs_dir = "docs/certs") {
  if (!is.null(certificates)) {
    return(invisible(clear_certificate_cache(certificates, register, certs_dir)))
  }
  path <- R.cache::getCacheRootPath()
  cli::cli_alert_info("Deleting cache path {.path {path}}")
  unlink(path, recursive = TRUE)
  clear_cert_link_cache()
}

#' Read the register and check that it lists some certificates
#'
#' @param register the register as a data frame, or the path of `register.csv`
#' @param certificates certificate identifiers that must be in it
#' @return The register as a data frame; an error naming the certificates it
#'   does not list.
#' @keywords internal
register_with_certificates <- function(register, certificates) {
  if (is.character(register) && length(register) == 1) {
    register <- utils::read.csv(register, as.is = TRUE, comment.char = "#")
  }
  unknown <- setdiff(certificates, register$Certificate)
  if (length(unknown) > 0) {
    stop("Not in the register: ", toString(unknown))
  }
  register
}

#' Refresh what is cached about some certificates, see [register_clear_cache()]
#'
#' @inheritParams register_clear_cache
#' @return The number of cache entries removed.
#' @keywords internal
clear_certificate_cache <- function(certificates, register = "register.csv",
                                    certs_dir = "docs/certs") {
  register <- register_with_certificates(register, certificates)

  removed <- 0
  remove_entry <- function(key, dirs) {
    path <- R.cache::findCache(key = key, dirs = dirs)
    if (!is.null(path) && file.exists(path)) {
      unlink(path)
      removed <<- removed + 1
    }
  }

  for (cert in certificates) {
    repository <- register$Repository[register$Certificate == cert][1]

    # The keys below are made of what the cached codecheck.yml says, so read it
    # before it is refreshed - and again after, since a corrected file changes
    # the keys the next render will use.
    before <- tryCatch(get_codecheck_yml(repository), error = function(e) NULL)
    after <- tryCatch(get_codecheck_yml_cached(repository, force = TRUE),
                      error = function(e) {
                        cli::cli_alert_warning(
                          "{cert} | could not fetch codecheck.yml again: {conditionMessage(e)}")
                        NULL
                      })

    remove_entry(list("abstract", repository), c("codecheck", "abstract"))

    for (config in unique(Filter(Negate(is.null), list(before, after)))) {
      paper <- config$paper
      if (!is.null(paper$reference) && !identical(paper$reference, "")) {
        remove_entry(list("openalex_id", paper$reference, paper$title,
                          if (length(paper$authors) > 0) paper$authors[[1]]$name else NULL),
                     c("codecheck", "openalex_id"))
      }
      report <- config$report
      if (!is.null(report) && !identical(report, "")) {
        remove_entry(list(report_link = report, cert_id = cert), c("codecheck", "cert_link"))
        remove_entry(list(report_url = report), c("codecheck", "report_platform"))
        record_id <- get_zenodo_id(report)
        if (!is.na(record_id)) {
          remove_entry(list(record_id = record_id), "zenodo-policy")
        }
        if (grepl("researchequals", report, ignore.case = TRUE)) {
          version_id <- tryCatch(get_researchequals_version_id(report),
                                 error = function(e) NULL)
          if (!is.null(version_id)) {
            remove_entry(list(version_id = version_id), "researchequals-policy")
          }
        }
      }
    }

    request_cert_pdf_refresh(file.path(certs_dir, cert))

    cli::cli_alert_success(
      "{cert} | refreshed codecheck.yml{if (is.null(after)) ' (failed)' else ''} from {repository}")
  }

  clear_cert_link_cache()
  cli::cli_alert_info("Removed {removed} cached lookup{?s} for {length(certificates)} certificate{?s}")
  removed
}

#' Fetch a `codecheck.yml` without aborting the whole render
#'
#' The register is rendered from 130+ `codecheck.yml` files spread over
#' GitHub, OSF, GitLab and Zenodo, and every one of them is a chance for a
#' rate limit, an outage or a moved repository. A single such failure must
#' degrade the one entry it concerns, not stop the render of all the others -
#' so every enrichment loop below goes through this wrapper, which turns the
#' error into a warning naming the certificate (`register_render()` collects
#' and reports those at the end) and returns `NULL`, the same value the
#' loops already handle for a repository without a `codecheck.yml`.
#'
#' @param repo The repository specification, i.e. the `Repository` column
#' @param cert_id The certificate identifier, for the warning message
#' @return The parsed `codecheck.yml`, or `NULL` if it could not be retrieved
get_codecheck_yml_or_null <- function(repo, cert_id = NULL) {
  tryCatch(
    get_codecheck_yml(repo),
    error = function(e) {
      warning("Could not retrieve codecheck.yml from ", repo,
              if (!is.null(cert_id)) paste0(" for certificate ", cert_id) else "",
              ": ", conditionMessage(e))
      NULL
    }
  )
}

#' Function for adding clickable links to the paper for each entry in the register table.
#' 
#' @param register_table The register table
#' @param register The register from the register.csv file
#' @return The adjusted register table
add_paper_links <- function(register_table, register){
  list_hyperlinks <- c()

  # Looping over the entries in the register
  for (i in seq_len(nrow(register))) {
    # Retrieving the link to the paper 
    config_yml <- get_codecheck_yml_or_null(register[i, ]$Repo, register[i, ]$Certificate)

    # Without the configuration there is neither a title nor a link, so the
    # entry keeps its place in the table with an empty cell
    if (is.null(config_yml)) {
      list_hyperlinks <- c(list_hyperlinks, NA_character_)
      next
    }

    paper_link <- config_yml[["paper"]][["reference"]]
    paper_title <- config_yml[["paper"]][["title"]]

    # Removing new lines from paper title and link
    paper_title <- gsub("\n", " ", paper_title)
    paper_link <- gsub("\n$", "", paper_link)
    
    #cat("Adding paper link for ", paper_title, " with link ", paper_link, " for ", register[i, ]$Repo, "\n")
    # Checking if there is a valid url for the paper. If not we just add the title as it is
    url_regex <- "^https?://"
    if (!grepl(url_regex, paper_link)){
      warning("The codecheck_yml's paper reference is not a valid url.")
      list_hyperlinks <- c(list_hyperlinks, paper_title)
    }

    # If we have a valid url we add hyperlink
    else{
      paper_hyperlink <- paste0(
        "[",
        paper_title,
        "](",
        paper_link,
        ")"
      )
      list_hyperlinks <- c(list_hyperlinks, paper_hyperlink)
    }
  }
  # Creating a new "Work title" column and moving it next to the "Repository" column
  register_table <- register_table %>% 
    mutate(`Work title` = list_hyperlinks) %>%
    relocate(`Work title`, .after = Repository)
  return(register_table)
}

#' Function for adding report URLs for each entry in the register table.
#'
#' @param register_table The register table
#' @param register The register from the register.csv file
#' @return The adjusted register table with Report column containing plain URLs
add_report_links <- function(register_table, register) {

  reports <- c()

  for (i in seq_len(nrow(register))) {
    config_yml <- get_codecheck_yml_or_null(register[i, ]$Repo, register[i, ]$Certificate)

    report <- NA
    if (!is.null(config_yml)) {
      report <- config_yml$report
    }

    reports <- c(reports, report)
  }
  register_table$Report <- reports
  return(register_table)
}

#' Function for adding clickable links to the issue number of each report in the register table.
#' 
#' @param register_table The register table
#' @param register The register from the register.csv file
#' @return The adjusted register table
add_issue_number_links <- function(register_table, register) {
  register_table$Issue <- sapply(
    X = register$Issue,
    FUN = function(issue_id) {
      if (!is.na(issue_id)) {
        paste0(
          "[",
          issue_id,
          "](",
          CONFIG$HYPERLINKS[["codecheck_issue"]],
          issue_id, ")"
        )
      } else {
        issue_id
      }
    }
  )
  return(register_table)
}

#' Was a time of day recorded with the check time?
#'
#' `check_time` in a `codecheck.yml` is written with whatever precision the
#' codechecker had at hand: some entries are a bare day, others a full
#' timestamp. Readers only ever see the day (register#219), so the precision
#' matters solely for the machine-readable exports, which keep it.
#'
#' @param x The raw `check_time` value from a codecheck.yml
#' @return TRUE if `x` carries a time of day
#' @keywords internal
check_time_has_time_of_day <- function(x) {
  is_nonempty_string(x) && grepl("[0-9]{1,2}:[0-9]{2}", x)
}

#' The check time as shown to readers: the day, never the time
#'
#' @param x The raw `check_time` value from a codecheck.yml
#' @return `YYYY-MM-DD`, or NA if `x` is missing or unparseable
#' @keywords internal
format_check_date <- function(x) {
  if (!is_nonempty_string(x)) return(NA_character_)
  parsed <- parsedate::parse_date(x)
  if (is.na(parsed)) return(NA_character_)
  format(parsed, "%Y-%m-%d")
}

#' The check time for machine-readable output, at the recorded precision
#'
#' ISO 8601 with the time of day where the codecheck.yml recorded one, the
#' bare day where it did not - a `00:00:00` invented by the parser would
#' claim a precision that was never there.
#'
#' @param x The raw `check_time` value from a codecheck.yml
#' @return An ISO 8601 date or date-time, or NA if `x` is missing or
#'   unparseable
#' @keywords internal
format_check_time_iso <- function(x) {
  if (!is_nonempty_string(x)) return(NA_character_)
  parsed <- parsedate::parse_date(x)
  if (is.na(parsed)) return(NA_character_)
  if (!check_time_has_time_of_day(x)) {
    return(format(parsed, "%Y-%m-%d"))
  }
  # A codecheck.yml usually writes "2020-04-13 10:00:00", a wall clock with no
  # zone; parsedate reads that as UTC, so formatting it back in UTC returns the
  # time as written instead of shifting it. Only a value that named a zone
  # itself gets an offset in the output.
  if (grepl("(Z|[+-][0-9]{2}:?[0-9]{2})$", trimws(x))) {
    parsedate::format_iso_8601(parsed)
  } else {
    format(parsed, "%Y-%m-%dT%H:%M:%S", tz = "UTC")
  }
}

#' Function for adding check time to each report in the register table.
#' 
#' @param register_table The register table
#' @param register The register from the register.csv file
#' @return The adjusted register table
add_check_time <- function(register_table, register) {
  check_times <- c()

  # Looping over the entries in the register
  for (i in seq_len(nrow(register))) {
    config_yml <- get_codecheck_yml_or_null(register[i, ]$Repo, register[i, ]$Certificate)

    check_time <- NA
    if (!is.null(config_yml)) {
      check_time <- config_yml$check_time
    }
    # A certificate without a check date drops out of every statistic and
    # leaves its works and person pages with nothing to count, so say why
    # it has none - this is the line to look for when a page's statistics
    # come out empty or a render fails on one (codecheckers/register#241).
    cert_id <- register[i, ]$Certificate
    if (is.null(config_yml)) {
      warning(cert_id, " | No check date: codecheck.yml from ", register[i, ]$Repo,
              " could not be read (see the warning about retrieving it)", call. = FALSE)
    } else if (is.null(check_time) || length(check_time) == 0 || all(is.na(check_time)) ||
               (is.character(check_time) && !nzchar(trimws(check_time[1])))) {
      warning(cert_id, " | No check date: codecheck.yml from ", register[i, ]$Repo,
              " has no check_time", call. = FALSE)
      # NA, not NULL: c() would drop a NULL and leave the dates one short
      check_time <- NA
    } else if (is.na(parsedate::parse_date(as.character(check_time[1])))) {
      warning(cert_id, " | No check date: check_time '", check_time, "' in codecheck.yml from ",
              register[i, ]$Repo, " could not be parsed", call. = FALSE)
    }

    check_times <- c(check_times, check_time)
  }
  check_times <- parsedate::parse_date(check_times)
  register_table$`Check date` <- format(check_times, "%Y-%m-%d")

  return(register_table)
}

#' Function for adding codechecker to each report in the register table.
#' 
#' @param register_table The register table
#' @param register The register from the register.csv file
#' @return The adjusted register table
add_codechecker <- function(register_table, register) {
  codecheckers <- vector("list", length = nrow(register))

  # Looping over the entries in the register
  for (i in seq_len(nrow(register))) {
    config_yml <- get_codecheck_yml_or_null(register[i, ]$Repo, register[i, ]$Certificate)

    codechecker_ids <- c()
    if (!is.null(config_yml)  && !is.null(config_yml$codechecker)) {

      for (codechecker in config_yml$codechecker) {
        if(is.null(codechecker$name)) {
          stop("Codechecker name is missing in ", config_yml$certificate)
        }

        # Use ORCID as identifier if available
        if (!is.null(codechecker$ORCID) && codechecker$ORCID != "") {
          if (!(codechecker$ORCID %in% names(CONFIG$DICT_ORCID_ID_NAME))) {
            CONFIG$DICT_ORCID_ID_NAME[codechecker$ORCID] <- codechecker$name
          }
          codechecker_ids <- c(codechecker_ids, codechecker$ORCID)
        } else {
          # Fall back to GitHub username for codecheckers without ORCID
          github_username <- get_github_handle_by_name(codechecker$name)

          if (!is.null(github_username)) {
            # Use GitHub username directly as identifier
            if (!(github_username %in% names(CONFIG$DICT_GITHUB_USERNAME_NAME))) {
              CONFIG$DICT_GITHUB_USERNAME_NAME[github_username] <- codechecker$name
            }
            codechecker_ids <- c(codechecker_ids, github_username)
          } else {
            # Use "NA" as identifier for codecheckers without ORCID or GitHub username
            codechecker_ids <- c(codechecker_ids, "NA")
            warning("codechecker ORCID and GitHub username missing for ", codechecker$name, " in ", config_yml$certificate)
          }
        }
      }
    } else {
      warning("codechecker not found in record ", toString(register[i, ]))
    }

    # `[i] <- list(NULL)`, not `[[i]] <- NULL`, which would delete the element
    # and leave the list shorter than the register
    codecheckers[i] <- list(codechecker_ids)
  }
  register_table$`Codechecker` <- codecheckers
  return(register_table)
}

#' Function for adding certificate identifier and link as extra columns
#'
#' The `Certificate` column itself is left as the plain identifier - callers
#' that need it as a markdown link (only the md/HTML table rendering does,
#' via [adjust_cert_links_relative()]) build that themselves at render time.
#' Every other consumer (JSON/CSV output, Schema.org generation, Zenodo/
#' ResearchEquals policy checks, ...) can then read `Certificate` directly
#' without having to strip markdown syntax back out of it first.
#'
#' @param register_table The register table to be adjusted.
#' @return The adjusted register table with new columns for certificate identifier and certificate URL
add_cert_links <- function(register_table){
  register_table$`Certificate ID` <- register_table$Certificate
  register_table$`Certificate Link` <- paste0(CONFIG$HYPERLINKS[["certs"]], register_table$Certificate, "/")

  return(register_table)
}

#' Creates a temporary CSV register with a "Codechecker" column.
#' 
#' The function flattens the "Codechecker" column and saves the resulting table 
#' as a temporary CSV file. This tempeorary CSV is needed to filter the registers b
#' by codecheckers.
#' 
#' @param register_table The register table with a "Codechecker" column.
#' 
#' @importFrom utils write.csv
#' 
create_temp_register_with_codechecker <- function(register_table){
  # Flatten the Codechecker column (convert list elements to comma-separated strings)
  # This is done since jsons cannot handle list columns directly
  register_table$Codechecker <- sapply(register_table$Codechecker, function(x) paste(x, collapse = ","))
  # CSV has no list columns: the other filters' records (Person, Work other,
  # ...) are not needed by the codechecker pages read from this file
  register_table <- register_table[, !vapply(register_table, is.list, logical(1)), drop = FALSE]
  write.csv(register_table, CONFIG$DIR_TEMP_REGISTER_CODECHECKER)
}

#' Add OpenAlex work IDs to the register table (addresses register#185)
#'
#' Unlike the per-certificate index.json (rendered via
#' \code{\link{resolve_external_field}}), this table feeds the aggregate
#' outputs (docs/register.json and the venue-filtered json/csv) directly, so
#' it needs the same protection: a lookup that merely failed this run (rate
#' limit, network blip) must fall back to the certificate's existing
#' index.json rather than overwrite a previously-known-good ID with NA - the
#' same regression \code{\link{resolve_external_field}} exists to prevent,
#' just reached through a different render path.
#'
#' @param register_table The register table
#' @param register The register from the register.csv file
#' @return The register table with added "OpenAlex" column
add_openalex_ids <- function(register_table, register) {
  cli::cli_alert_info("Looking up OpenAlex IDs")
  openalex_ids <- c()
  paper_references <- c()
  reference_others <- vector("list", nrow(register))

  for (i in seq_len(nrow(register))) {
    cert_id <- register[i, ]$Certificate
    # A single flaky fetch (of 132+ external repos, across several hosts)
    # must not abort the whole render - same reasoning as the OpenAlex
    # lookup below, just one step earlier.
    config_yml <- get_codecheck_yml_or_null(register[i, ]$Repo, cert_id)
    paper_reference <- config_yml$paper$reference %||% NA_character_
    paper_references <- c(paper_references, paper_reference)
    warn_if_pdf_reference(cert_id, paper_reference)

    lookup <- if (!is.null(config_yml) && !is.null(config_yml$paper$reference)) {
      first_author <- NULL
      if (!is.null(config_yml$paper$authors) && length(config_yml$paper$authors) > 0) {
        first_author <- config_yml$paper$authors[[1]]$name
      }
      tryCatch(
        get_openalex_id_cached_result(
          config_yml$paper$reference,
          paper_title = config_yml$paper$title,
          first_author_name = first_author
        ),
        error = function(e) list(status = "failed", value = NA_character_)
      )
    } else {
      list(status = "failed", value = NA_character_)
    }

    openalex_id <- resolve_external_field(
      cert_id, c("paper", "openalex"), lookup$status, lookup$value,
      empty_value = NA_character_, prune_unavailable = isTRUE(CONFIG$PRUNE_UNAVAILABLE_METADATA)
    )
    report_openalex_merge(cert_id, read_previous_cert_field(cert_id, c("paper", "openalex")),
                          openalex_id)
    openalex_ids <- c(openalex_ids, openalex_id)
    reference_others[[i]] <- if (is.null(config_yml)) character(0) else
      get_reference_other(config_yml)$url
  }

  register_table$OpenAlex <- openalex_ids
  n_found <- sum(!is.na(openalex_ids))
  cli::cli_alert_success("Found {n_found}/{nrow(register)} OpenAlex IDs")

  register_table <- add_openalex_work_fields(register_table, paper_references,
                                             reference_others, register$Certificate)
  return(register_table)
}

#' Say when OpenAlex has merged a certificate's work into another record
#'
#' OpenAlex merges records it considers the same work, and the ID of the
#' record merged away then redirects to the one it was merged into. The render
#' keeps the ID this run found, which is the current one; this only makes the
#' change visible, because the record behind it can describe another copy of
#' the work (2025-019: the arXiv preprint merged into the SSRN copy, whose DOI
#' is the record's) and so change the work's publication, and the certificate's
#' `reference-other` may want the other copy's DOI (see
#' [suggest_reference_other()]).
#'
#' Costs one cached request, and only for a certificate whose ID changed.
#'
#' @param cert_id The certificate identifier
#' @param previous The OpenAlex ID of the previous rendering, or `NULL`/`NA`
#' @param current The OpenAlex ID this render resolved, or `NA`
#' @return `"merged"`, `"changed"` or `NA` (no change to report), invisibly
#' @keywords internal
report_openalex_merge <- function(cert_id, previous, current) {
  previous <- wikidata_transform(previous %||% NA_character_, "openalex")
  current <- wikidata_transform(current %||% NA_character_, "openalex")
  if (is.na(previous) || is.na(current) || identical(previous, current)) {
    return(invisible(NA_character_))
  }
  old <- tryCatch(get_openalex_work_fields_cached_result(paste0("https://openalex.org/", previous)),
                  error = function(e) NULL)
  redirected_to <- wikidata_transform(old$value$id %||% NA_character_, "openalex")
  if (identical(redirected_to, current)) {
    doi <- old$value$doi %||% NA_character_
    # passed as a value, never as cli's glue template: a DOI may hold "{...}"
    message <- paste0(
      cert_id, " | OpenAlex ", previous, " was merged into ", current,
      if (!is.na(doi)) paste0(" (primary DOI ", sub("^https?://doi\\.org/", "", doi), ")") else "",
      ", using the current ID")
    cli::cli_alert_info("{message}")
    return(invisible("merged"))
  }
  message <- paste0(cert_id, " | OpenAlex ID changed from ", previous, " to ", current)
  cli::cli_alert_info("{message}")
  invisible("changed")
}

#' Add the publication facts behind each OpenAlex ID (register#50)
#'
#' Part of the same enrichment: an OpenAlex ID is a pointer, and the record it
#' points at is the only place that says which publication a checked work
#' appeared in and when. Both are needed to describe the work as linked data -
#' the register's own `Venue` column names the venue that commissioned the
#' check, which is a different fact and, for a conference running over several
#' years, a different publication.
#'
#' Costs one cached request per work that has an ID, and nothing at all for one
#' that does not.
#'
#' @param register_table The register table, with an `OpenAlex` column
#' @param paper_references Optional character vector, same length and order
#'   as `register_table`'s rows, of each work's `paper.reference` URL from its
#'   `codecheck.yml`. Used to reject a record that describes another work
#'   (see [openalex_record_is_work()]) and as the fallback for the date (see
#'   below); pass NULL/omit to skip both (e.g. for a per-certificate re-render
#'   with a one-row table).
#' @param reference_others Optional list, same length and order as
#'   `register_table`'s rows, of each work's `paper.reference-other` URLs (see
#'   [get_reference_other()]). With it and `cert_ids`, every DOI the work's
#'   OpenAlex record lists that neither reference names is reported as a
#'   possible `reference-other` entry, see [suggest_reference_other()].
#' @param cert_ids Optional character vector of the certificate identifiers,
#'   same length and order as `register_table`'s rows
#' @return The register table with added "Work ISSN", "Work venue" and
#'   "Work publication date" columns
add_openalex_work_fields <- function(register_table, paper_references = NULL,
                                     reference_others = NULL, cert_ids = NULL) {
  if (!"OpenAlex" %in% colnames(register_table)) {
    return(register_table)
  }
  cli::cli_alert_info("Looking up the publication of each work")

  fields <- lapply(seq_along(register_table$OpenAlex), function(i) {
    id <- register_table$OpenAlex[i]
    if (is.na(id)) return(list(issn = NA_character_, venue = NA_character_,
                               publication_date = NA_character_))
    tryCatch(
      get_openalex_work_fields_for(id, paper_references[i])$value,
      error = function(e) list(issn = NA_character_, venue = NA_character_,
                               publication_date = NA_character_)
    )
  })

  if (!is.null(paper_references) && !is.null(reference_others) && !is.null(cert_ids) &&
      length(reference_others) == length(fields) && length(cert_ids) == length(fields)) {
    for (i in seq_along(fields)) {
      suggest_reference_other(cert_ids[i], openalex_record_dois(fields[[i]]),
                              paper_references[i], reference_others[[i]])
    }
  }

  register_table$`Work ISSN` <- vapply(fields, function(f) f$issn %||% NA_character_, character(1))
  register_table$`Work venue` <- vapply(fields, function(f) f$venue %||% NA_character_, character(1))
  publication_dates <- vapply(fields, function(f) f$publication_date %||% NA_character_, character(1))

  # OpenAlex has no record at all for some works (an arXiv preprint, a
  # conference proceedings entry, an institutional repository item, ...), and
  # for a preprint merged into its published version only the article's - for
  # those, ask the DOI's registration agency, then read the date straight off
  # the paper's own reference URL: citation_* meta tags, schema.org JSON-LD, or
  # (for a reference that is itself a PDF) the PDF's own metadata.
  if (!is.null(paper_references) && length(paper_references) == length(publication_dates)) {
    found <- c(registry = 0L, page = 0L)
    for (i in seq_along(publication_dates)) {
      if (!is.na(publication_dates[i])) next
      reference <- paper_references[i]
      if (is.na(reference) || !nzchar(reference)) next
      result <- get_fallback_publication_date(reference)
      if (identical(result$status, "found")) {
        publication_dates[i] <- result$value
        found[[result$source]] <- found[[result$source]] + 1L
      }
    }
    if (found[["registry"]] > 0) {
      cli::cli_alert_success("Found {found[['registry']]} publication date{?s} in the DOI's own registry record (OpenAlex had none)")
    }
    if (found[["page"]] > 0) {
      cli::cli_alert_success("Found {found[['page']]} publication date{?s} directly from the paper's own page (OpenAlex had none)")
    }
  }

  register_table$`Work publication date` <- publication_dates
  register_table <- add_journal_venue_issn(register_table, CONFIG$VENUE_DATA)

  cli::cli_alert_success(
    "Found {sum(!is.na(register_table$`Work ISSN`))} publication ISSN{?s} and {sum(!is.na(register_table$`Work publication date`))} publication date{?s}"
  )
  register_table
}

#' The DOIs of every copy of a work an OpenAlex record lists
#'
#' @param fields The value of [get_openalex_work_fields_cached_result()]
#' @return Character vector of `https://doi.org/` URLs, possibly empty
#' @keywords internal
openalex_record_dois <- function(fields) {
  dois <- c(fields$doi %||% NA_character_,
            vapply(fields$locations %||% list(), function(l) l$doi %||% NA_character_, character(1)))
  unique(dois[!is.na(dois) & nzchar(dois)])
}

#' DOIs of a work's other copies that its references do not name
#'
#' OpenAlex merges the records of copies of one work - a preprint on two
#' servers, a preprint and its version of record - and lists each copy's DOI.
#' A DOI there that is neither the `paper.reference` nor in `reference-other`
#' is a candidate for `reference-other` (rule `CC-MET-010`). Only a candidate:
#' OpenAlex merges can be wrong, so a person decides.
#'
#' DOIs compare as [openalex_record_is_work()] compares them, and a DOI that
#' differs from a reference only by a trailing version (`v2`) is the same copy.
#'
#' @param record_dois The DOIs the record lists, see [openalex_record_dois()]
#' @param paper_reference The paper reference
#' @param reference_other The `reference-other` URLs, possibly empty
#' @return Character vector of the candidate DOIs, as `https://doi.org/` URLs
#'   in lower case
#' @keywords internal
missing_reference_other_dois <- function(record_dois, paper_reference, reference_other = character(0)) {
  key <- function(x) {
    if (length(x) == 0) return(character(0))
    k <- vapply(x, function(d) openalex_doi_key(d), character(1), USE.NAMES = FALSE)
    sub("[.]?v[0-9]+$", "", tolower(k))
  }
  record <- key(record_dois)
  named <- key(c(paper_reference %||% NA_character_, reference_other))
  # compared without the version, but suggested as OpenAlex has the DOI: the
  # version is part of some DOIs (Research Square's .../v1)
  missing <- !is.na(record) & !record %in% named[!is.na(named)] & !duplicated(record)
  if (!any(missing)) return(character(0))
  dois <- vapply(record_dois[missing], function(d) tolower(openalex_doi_key(d)), character(1),
                 USE.NAMES = FALSE)
  # not CONFIG$HYPERLINKS: the rule runs outside a render too
  paste0("https://doi.org/", dois)
}

#' Report a work's other copies as possible `reference-other` entries
#'
#' The render's side of rule `CC-MET-010`, which reports the same in
#' [validate_codecheck_yml_rules()]. Nothing is written: the message names the
#' certificate and gives the YAML to add to its `codecheck.yml`.
#'
#' @param cert_id The certificate identifier
#' @inheritParams missing_reference_other_dois
#' @return The candidate DOIs, invisibly
#' @keywords internal
suggest_reference_other <- function(cert_id, record_dois, paper_reference, reference_other = character(0)) {
  if (is.na(paper_reference %||% NA_character_)) return(invisible(character(0)))
  missing <- missing_reference_other_dois(record_dois, paper_reference, reference_other)
  if (length(missing) > 0) {
    # passed as a value, never as cli's glue template: a DOI may hold "{...}"
    message <- paste0(cert_id, " | OpenAlex lists further DOIs of this work, add them to ",
                      "paper.reference-other in codecheck.yml if they are copies of it (CC-MET-010): ",
                      "reference-other: [", paste(missing, collapse = ", "), "]")
    cli::cli_alert_info("{message}")
  }
  invisible(missing)
}

#' Fill in the publication of a journal's own works that OpenAlex cannot place
#'
#' The publication normally comes from the work's OpenAlex record and never
#' from the register's `Venue` column, because a conference venue spans several
#' publications over the years. A journal is the exception: a check of type
#' `journal` is of a work submitted to that journal, so the venue *is* the
#' publication. Lifecycle Journal is the case this exists for: CrossRef
#' registers its articles as posted content without an ISSN, so OpenAlex has
#' no source for them and the works got no "published in" statement
#' (codecheckers/register#50).
#'
#' Only a work OpenAlex knows but cannot place - an OpenAlex ID, and neither an
#' ISSN nor a source name - is filled in. A work whose record names a source,
#' such as a preprint server, keeps what OpenAlex says.
#'
#' @param register_table The register table, with `Type`, `Venue`, `OpenAlex`,
#'   `Work ISSN` and `Work venue` columns
#' @param venues The venues table from `venues.csv`, with `name`, `longname`
#'   and `identifiers`; `NULL` leaves the table unchanged
#' @return The register table, with `Work ISSN` and `Work venue` filled in
#'   from the venue where that applies
#' @keywords internal
add_journal_venue_issn <- function(register_table, venues) {
  needed <- c("Type", "Venue", "OpenAlex", "Work ISSN", "Work venue")
  if (is.null(venues) || !all(needed %in% names(register_table)) ||
      !all(c("name", "identifiers") %in% names(venues))) {
    return(register_table)
  }

  fill <- which(register_table$Type == "journal" &
                  !is.na(register_table$OpenAlex) &
                  is.na(register_table$`Work ISSN`) &
                  is.na(register_table$`Work venue`))
  n_filled <- 0L
  for (i in fill) {
    venue <- venues[match(register_table$Venue[i], venues$name), , drop = FALSE]
    if (is.na(venue$name)) next
    issn <- wikidata_transform(venue$identifiers, "issn")
    if (is.na(issn)) next
    register_table$`Work ISSN`[i] <- issn
    register_table$`Work venue`[i] <- if (is.null(venue$longname) || is.na(venue$longname)) venue$name else venue$longname
    n_filled <- n_filled + 1L
  }
  if (n_filled > 0) {
    cli::cli_alert_success("Took the publication ISSN of {n_filled} work{?s} from the journal's venue (OpenAlex had no source)")
  }
  register_table
}

#' Function for preprocessing the register to create and return the preprocessed register table.
#' 
#' @param register The register.
#' @param filter_by The filter (if applicable).
#' 
#' @return The preprocessed register table
preprocess_register <- function(register, filter_by) {
    register_table <- register

    # The Codechecker column is foundational, not just for the "codecheckers"
    # filter's own output pages: compute_annual_stats() reads it for the main
    # statistics.json and every venue's index.json, and the statistics
    # dashboard reads those. It must be added unconditionally - gating it on
    # "codecheckers" %in% filter_by silently dropped codechecker counts
    # register-wide once register_render()'s default filter_by stopped
    # including "codecheckers" (#123/#150).
    register_table <- add_codechecker(register_table, register)
    register_table <- add_cert_links(register_table)
    register_table <- add_report_links(register_table, register)
    register_table <- add_issue_number_links(register_table, register)
    register_table <- add_check_time(register_table, register)
    register_table <- add_paper_links(register_table, register)
    register_table <- add_openalex_ids(register_table, register)

    if ("works" %in% filter_by){
      register_table <- add_work_key(register_table, register)
    }
    if ("persons" %in% filter_by){
      register_table <- add_person_records(register_table, register)
    }
    # Organisations are derived from the people, so their records need the
    # Person column whether or not the person pages themselves are rendered.
    if ("organisations" %in% filter_by){
      if (!("Person" %in% names(register_table))) {
        register_table <- add_person_records(register_table, register)
      }
      register_table <- add_organisation_records(register_table)
    }

    # Create temp register CSV after all enrichment is complete
    # This ensures the CSV has all enriched columns for codechecker filtering
    if ("codecheckers" %in% filter_by){
      create_temp_register_with_codechecker(register_table)
    }

    return(register_table)
}
