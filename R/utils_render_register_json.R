#' Function for adding repository links in the register table for the creation of the json file.
#' 
#' @param register_table The register table
#' @return Register table with adjusted repository links
add_repository_links_json <- function(register_table) {
  register_table$`Repository Link` <- sapply(
    X = register_table$Repository,
    FUN = function(repository) {
      # ! Needs refactoring
      spec <- parse_repository_spec(repository)
      if (spec[["type"]] == "github") {
        paste0(CONFIG$HYPERLINKS[["github"]], spec[["repo"]])
      } else if (spec[["type"]] == "osf") {
        paste0(CONFIG$HYPERLINKS[["osf"]], spec[["repo"]])
      } else if (spec[["type"]] == "gitlab") {
        paste0(CONFIG$HYPERLINKS[["gitlab"]], spec[["repo"]])
      } else if (spec[["type"]] == "zenodo") {
        paste0(CONFIG$HYPERLINKS[["zenodo"]], spec[["repo"]])
      } else {
        repository
      }
    }
  )
  return(register_table)
}

#' Set "Title" and "Paper reference" columns and values to the register_table
#' 
#' @param register_table The register table
#' @return Updated register table including "Title" and "Paper reference" columns
set_paper_title_references <- function(register_table){
  titles <- c()
  references <- c()
  for (i in seq_len(nrow(register_table))) {
    config_yml <- get_codecheck_yml_or_null(register_table[i, ]$Repository, register_table[i, ][["Certificate ID"]])

    title <- NA
    reference <- NA
    if (!is.null(config_yml)) {
      title <- config_yml$paper$title
      reference <- config_yml$paper$reference
    }

    titles <- c(titles, title)
    references <- c(references, reference)
  }
  register_table$Title <- stringr::str_trim(titles)
  register_table$`Paper reference` <- stringr::str_trim(references)

  return(register_table)
}

#' Add certificate PDF download URLs to the register table
#'
#' Resolves report DOIs to direct PDF download URLs using get_cert_link().
#'
#' @param register_table The register table (must have "Report" and "Certificate ID" columns)
#' @return Register table with added "Certificate PDF" column
add_cert_pdf_links <- function(register_table) {
  register_table$`Certificate PDF` <- sapply(
    seq_len(nrow(register_table)),
    function(i) {
      # use [[ ]] on the column: [i, "col"] returns a 1x1 tibble for tibble-backed
      # tables (venue and type sub-tables), which downstream HTTP calls reject
      report <- register_table[["Report"]][[i]]
      cert_id <- register_table[["Certificate ID"]][[i]]
      if (is.na(report) || is.null(report) || nchar(report) == 0) {
        return(NA_character_)
      }
      tryCatch(
        {
          link <- get_cert_link(report, cert_id)
          if (is.null(link)) NA_character_ else link
        },
        error = function(e) {
          warning(cert_id, " | Could not resolve certificate PDF URL: ", e$message)
          NA_character_
        }
      )
    }
  )
  return(register_table)
}

#' Build a full metadata register from the preprocessed register table
#'
#' Enriches the register with all available fields from each codecheck.yml,
#' including paper authors, codechecker details, summary, and source.
#' Writes register-full.json and register-full.csv (addresses register#57).
#'
#' @param register_table The full preprocessed register table
#' @param output_dir The output directory (e.g., "docs/")
render_register_full <- function(register_table, output_dir) {
  cli::cli_alert_info("Generating full register export (register-full.json, register-full.csv)")

  n <- nrow(register_table)

  # JSON entries as list-of-lists (supports nested authors/codecheckers arrays)
  json_entries <- vector("list", n)
  # CSV columns as flat vectors (semicolon-separated for multi-value fields)
  csv_report <- rep(NA_character_, n)
  csv_title <- rep(NA_character_, n)
  csv_paper_ref <- rep(NA_character_, n)
  csv_paper_authors <- rep(NA_character_, n)
  csv_paper_author_orcids <- rep(NA_character_, n)
  csv_codecheckers <- rep(NA_character_, n)
  csv_codechecker_orcids <- rep(NA_character_, n)
  csv_summary <- rep(NA_character_, n)
  csv_source <- rep(NA_character_, n)
  csv_repo_links <- rep(NA_character_, n)

  cli_pb_id <- cli::cli_progress_bar(
    format = "{cli::pb_spin} Full export [{cli::pb_current}/{cli::pb_total}] {cli::pb_bar} | {cli::pb_elapsed}",
    total = n,
    clear = FALSE
  )

  for (i in seq_len(n)) {
    cli::cli_progress_update(id = cli_pb_id)
    repo_spec <- register_table[i, "Repository"]

    # Repository link
    spec <- parse_repository_spec(repo_spec)
    hyperlink_key <- spec[["type"]]
    repo_link <- if (hyperlink_key %in% names(CONFIG$HYPERLINKS)) {
      paste0(CONFIG$HYPERLINKS[[hyperlink_key]], spec[["repo"]])
    } else {
      repo_spec
    }
    csv_repo_links[i] <- repo_link

    entry <- list(
      `Certificate ID` = register_table[i, "Certificate ID"],
      Repository = repo_spec,
      `Repository Link` = repo_link,
      Type = register_table[i, "Type"],
      Venue = register_table[i, "Venue"],
      `Check date` = if ("Check date" %in% names(register_table)) register_table[i, "Check date"] else NA_character_,
      OpenAlex = if ("OpenAlex" %in% names(register_table)) register_table[i, "OpenAlex"] else NA_character_,
      `Paper ISSN` = if ("Paper ISSN" %in% names(register_table)) register_table[i, "Paper ISSN"] else NA_character_,
      `Paper venue` = if ("Paper venue" %in% names(register_table)) register_table[i, "Paper venue"] else NA_character_,
      `Work publication date` = if ("Work publication date" %in% names(register_table)) register_table[i, "Work publication date"] else NA_character_
    )

    # Fetch full codecheck.yml metadata (cached from preprocessing)
    config_yml <- get_codecheck_yml_or_null(repo_spec, register_table[i, "Certificate ID"])

    if (!is.null(config_yml)) {
      # The full export keeps the check time at the precision the
      # codecheck.yml recorded it with, next to the day-precision "Check date"
      # every table and the register.json show (register#219)
      entry$`Check time` <- format_check_time_iso(config_yml$check_time)
      entry$Report <- config_yml$report %||% NA_character_
      csv_report[i] <- entry$Report
      entry$Title <- if (!is.null(config_yml$paper$title)) stringr::str_trim(config_yml$paper$title) else NA_character_
      csv_title[i] <- entry$Title
      entry$`Paper reference` <- if (!is.null(config_yml$paper$reference)) stringr::str_trim(config_yml$paper$reference) else NA_character_
      csv_paper_ref[i] <- entry$`Paper reference`

      # Paper authors as structured array for JSON
      if (!is.null(config_yml$paper$authors)) {
        entry$`Paper authors` <- lapply(config_yml$paper$authors, function(a) {
          obj <- list(name = a$name %||% NA_character_)
          if (!is.null(a$ORCID) && a$ORCID != "") obj$orcid <- a$ORCID
          obj
        })
        a_names <- vapply(config_yml$paper$authors, function(a) a$name %||% NA_character_, character(1))
        a_orcids <- vapply(config_yml$paper$authors, function(a) if (!is.null(a$ORCID) && a$ORCID != "") a$ORCID else NA_character_, character(1))
        csv_paper_authors[i] <- paste(a_names[!is.na(a_names)], collapse = "; ")
        orcids_valid <- a_orcids[!is.na(a_orcids)]
        csv_paper_author_orcids[i] <- if (length(orcids_valid) > 0) paste(orcids_valid, collapse = "; ") else NA_character_
      } else {
        entry$`Paper authors` <- list()
      }

      # Codecheckers as structured array for JSON
      if (!is.null(config_yml$codechecker)) {
        entry$Codecheckers <- lapply(config_yml$codechecker, function(cc) {
          obj <- list(name = cc$name %||% NA_character_)
          if (!is.null(cc$ORCID) && cc$ORCID != "") obj$orcid <- cc$ORCID
          obj
        })
        cc_names <- vapply(config_yml$codechecker, function(cc) cc$name %||% NA_character_, character(1))
        cc_orcids <- vapply(config_yml$codechecker, function(cc) if (!is.null(cc$ORCID) && cc$ORCID != "") cc$ORCID else NA_character_, character(1))
        csv_codecheckers[i] <- paste(cc_names[!is.na(cc_names)], collapse = "; ")
        cc_valid <- cc_orcids[!is.na(cc_orcids)]
        csv_codechecker_orcids[i] <- if (length(cc_valid) > 0) paste(cc_valid, collapse = "; ") else NA_character_
      } else {
        entry$Codecheckers <- list()
      }

      entry$Summary <- config_yml$summary %||% NA_character_
      csv_summary[i] <- entry$Summary
      entry$Source <- config_yml$source %||% NA_character_
      csv_source[i] <- entry$Source
    } else {
      entry$Report <- NA_character_
      entry$Title <- NA_character_
      entry$`Paper reference` <- NA_character_
      entry$`Paper authors` <- list()
      entry$Codecheckers <- list()
      entry$Summary <- NA_character_
      entry$Source <- NA_character_
    }

    json_entries[[i]] <- entry
  }

  cli::cli_progress_done(id = cli_pb_id)

  # Sort by Certificate ID for consistent diffs (as requested in issue)
  cert_ids <- vapply(json_entries, function(e) e$`Certificate ID`, character(1))
  sort_order <- order(cert_ids)
  json_entries <- json_entries[sort_order]

  # Write JSON (list-of-lists preserves nested author/codechecker arrays)
  jsonlite::write_json(
    json_entries,
    path = file.path(output_dir, "register-full.json"),
    pretty = TRUE,
    auto_unbox = TRUE,
    na = "null"
  )

  # Write CSV (flat columns with semicolon-separated multi-value fields)
  csv_df <- data.frame(
    `Certificate ID` = register_table$`Certificate ID`,
    Repository = register_table$Repository,
    `Repository Link` = csv_repo_links,
    Type = register_table$Type,
    Venue = register_table$Venue,
    `Check date` = if ("Check date" %in% names(register_table)) register_table$`Check date` else NA_character_,
    Report = csv_report,
    Title = csv_title,
    `Paper reference` = csv_paper_ref,
    OpenAlex = if ("OpenAlex" %in% names(register_table)) register_table$OpenAlex else NA_character_,
    `Paper authors` = csv_paper_authors,
    `Paper author ORCIDs` = csv_paper_author_orcids,
    Codecheckers = csv_codecheckers,
    `Codechecker ORCIDs` = csv_codechecker_orcids,
    Summary = csv_summary,
    Source = csv_source,
    stringsAsFactors = FALSE,
    check.names = FALSE
  )
  csv_df <- csv_df[sort_order, ]
  rownames(csv_df) <- NULL

  utils::write.csv(
    csv_df,
    file = file.path(output_dir, "register-full.csv"),
    row.names = FALSE,
    na = ""
  )

  cli::cli_alert_success("Written register-full.json and register-full.csv ({n} entries)")
}

#' Detect the publication platform from a report URL
#'
#' Extracts a human-readable platform name from the report URL's domain.
#' For doi.org URLs, resolves the DOI to determine the actual hosting platform.
#'
#' @param url A report URL string
#' @return A lowercase platform name (e.g., "zenodo", "osf", "researchequals")
detect_report_platform <- function(url) {
  # Known patterns (checked before any HTTP request)
  if (grepl("zenodo", url, ignore.case = TRUE)) return("zenodo")
  if (grepl("osf\\.io", url, ignore.case = TRUE)) return("osf")
  if (grepl("researchequals", url, ignore.case = TRUE)) return("researchequals")

  # For doi.org URLs, follow the redirect to find the actual platform. Cached
  # on disk: where a DOI resolves to does not change, and a failed request
  # here silently reports the platform as "doi.org", which is how the platform
  # statistics moved between renders.
  if (grepl("doi\\.org/", url, ignore.case = TRUE)) {
    resolved <- cached_lookup(
      key = list(report_url = url),
      dirs = c("codecheck", "report_platform"),
      lookup = function() {
        tryCatch({
          resp <- codecheck_GET(url, httr::config(followlocation = FALSE))
          loc <- httr::headers(resp)[["location"]]
          if (is.null(loc)) {
            list(status = "failed", value = url)
          } else {
            list(status = "found", value = loc)
          }
        }, error = function(e) list(status = "failed", value = url))
      }
    )
    # Re-check known patterns on the resolved URL
    if (grepl("zenodo", resolved, ignore.case = TRUE)) return("zenodo")
    if (grepl("osf\\.io", resolved, ignore.case = TRUE)) return("osf")
    if (grepl("researchequals", resolved, ignore.case = TRUE)) return("researchequals")
    # Extract domain name as platform
    domain <- gsub("^https?://([^/]+).*", "\\1", resolved)
    domain <- gsub("^www\\.", "", domain)
    return(domain)
  }

  # Fallback: extract domain name
  domain <- gsub("^https?://([^/]+).*", "\\1", url)
  domain <- gsub("^www\\.", "", domain)
  return(domain)
}

#' Compute annual statistics from the register table
#'
#' Computes per-year breakdowns of checks, venues, codecheckers, and report
#' platforms. Used to enrich statistics.json (addresses register#144).
#'
#' A page with no certificate that has both a check date and a type gets
#' empty per-type counts rather than an error (codecheckers/register#241).
#' Any other error is re-raised with `context` and the page's certificates
#' and check dates in its message, so a failed render names the page.
#'
#' @param register_table The full preprocessed register table (before column filtering)
#' @param context Optional description of the page, e.g. `"works page 10.1234/abc"`,
#'   used in the error message
#' @return A list of annual statistics
compute_annual_stats <- function(register_table, context = NULL) {
  tryCatch(
    compute_annual_stats_unchecked(register_table),
    error = function(e) {
      stop(annual_stats_error_message(register_table, context, e), call. = FALSE)
    }
  )
}

#' The error message for a page whose annual statistics failed
#'
#' @param register_table The page's register table
#' @param context Description of the page, or NULL
#' @param e The original error
#' @return A single string
#' @keywords internal
annual_stats_error_message <- function(register_table, context, e) {
  cert_col <- intersect(c("Certificate ID", "Certificate"), names(register_table))
  certs <- if (length(cert_col) > 0) as.character(unlist(register_table[[cert_col[1]]])) else character(0)
  dates <- if ("Check date" %in% names(register_table)) {
    as.character(unlist(register_table$`Check date`))
  } else {
    rep("<no Check date column>", length(certs))
  }
  types <- if ("Type" %in% names(register_table)) as.character(unlist(register_table$Type)) else rep(NA_character_, length(certs))
  rows <- if (length(certs) == length(dates) && length(certs) == length(types) && length(certs) > 0) {
    paste0(certs, " (check date ", ifelse(is.na(dates), "NA", dates),
           ", type ", ifelse(is.na(types), "NA", types), ")", collapse = ", ")
  } else {
    paste0(nrow(register_table), " row(s)")
  }
  paste0(
    "Could not compute annual statistics for ",
    if (is.null(context)) "a page" else context,
    " with ", nrow(register_table), " certificate(s): ", rows,
    ". Error: ", conditionMessage(e)
  )
}

#' Count unique values per group, as a list sorted by group name
#'
#' `tapply()` on zero rows (or on groups that are all NA) returns an array
#' without names, which `order(names(...))` cannot sort; this returns an
#' empty list instead.
#'
#' @param values Values to count
#' @param groups Group of each value; NA groups are dropped
#' @return A named list of integer counts, possibly empty
#' @keywords internal
count_unique_by <- function(values, groups) {
  keep <- !is.na(groups)
  if (!any(keep)) {
    return(list())
  }
  counts <- tapply(values[keep], groups[keep], function(v) length(unique(v)))
  as.list(counts[order(names(counts))])
}

#' Compute annual statistics without error context, see compute_annual_stats()
#'
#' @param register_table The full preprocessed register table
#' @return A list of annual statistics
#' @keywords internal
compute_annual_stats_unchecked <- function(register_table) {
  stats <- list()

  if (!("Check date" %in% names(register_table))) {
    return(stats)
  }

  # register_table here is a filter group's full_register_table (see caller),
  # which for a work/person page still carries the raw Work/Person list
  # columns alongside "Check date" - as.character() defensively unwraps
  # "Check date" itself to a plain vector before sort() touches it, in case
  # some upstream step (or a future new column) leaves it list-like for a
  # single-row group; sort() errors opaquely ("'x' must be atomic") rather
  # than coercing, so this is worth being defensive about.
  dates <- as.Date(as.character(register_table$`Check date`))
  years <- format(dates, "%Y")
  valid <- !is.na(years)
  all_years <- sort(unique(as.character(years[valid])))

  # --- Total venue count and per-type breakdown (addresses register#76) ---
  if ("Venue" %in% names(register_table)) {
    stats$venue_count <- length(unique(register_table$Venue[valid]))
    if ("Type" %in% names(register_table)) {
      type_vec <- register_table$Type[valid]
      venue_vec <- register_table$Venue[valid]
      # Count unique venues per type
      stats$venues_per_type <- count_unique_by(venue_vec, type_vec)

      # --- Checks per year, per venue type (non-cumulative) ---
      yr_vec_type <- years[valid]
      type_year_df <- data.frame(year = yr_vec_type, type = type_vec, stringsAsFactors = FALSE)
      checks_per_type_per_year <- list()
      for (y in all_years) {
        sub <- type_year_df$type[type_year_df$year == y & !is.na(type_year_df$type)]
        if (length(sub) > 0) {
          checks_per_type_per_year[[y]] <- as.list(table(sub)[order(names(table(sub)))])
        }
      }
      stats$checks_per_type_per_year <- checks_per_type_per_year
    }
  }

  # --- Checks per year (annual + cumulative) ---
  checks_tbl <- table(years[valid])
  checks_sorted <- checks_tbl[all_years]
  stats$checks_per_year <- as.list(checks_sorted)

  cumulative_checks <- cumsum(as.integer(checks_sorted))
  names(cumulative_checks) <- all_years
  stats$checks_cumulative <- as.list(cumulative_checks)

  # --- Interval between paper publication and check: captures the *spread*
  # of how much time separates a paper's formal
  # publication date from its CODECHECK certificate's check date - not a
  # speed metric (a fast turnaround and a check of a decades-old paper are
  # both notable), so this reports the full distribution rather than a
  # single mean/median, which would hide the shape entirely. ---
  if ("Work publication date" %in% names(register_table)) {
    pub_dates <- as.Date(as.character(register_table$`Work publication date`))
    check_dates_all <- as.Date(as.character(register_table$`Check date`))
    cert_key <- if ("Certificate ID" %in% names(register_table)) "Certificate ID" else "Certificate"
    cert_ids <- if (cert_key %in% names(register_table)) as.character(register_table[[cert_key]]) else rep(NA_character_, nrow(register_table))

    has_both <- !is.na(pub_dates) & !is.na(check_dates_all)
    interval_days <- as.integer(check_dates_all[has_both] - pub_dates[has_both])
    interval_certs <- cert_ids[has_both]

    stats$interval_n <- length(interval_days)
    stats$interval_excluded <- sum(!has_both)

    # Raw per-certificate points, for a strip/beeswarm plot showing every check.
    interval_points <- Map(function(id, d) list(id = id, days = d), interval_certs, interval_days)
    names(interval_points) <- NULL
    stats$interval_points <- interval_points

    # Bucketed counts, for a histogram of the same data. "Before publication"
    # is a first-class bucket, not an outlier to hide: it is the common
    # preprint-first workflow (check happens before the paper's formal/
    # journal publication date), not a data error.
    bucket_labels <- c("Before publication", "0-1mo", "1-3mo", "3-6mo", "6-12mo", "1-2y", "2-5y", "5y+")
    bucket_of <- function(d) {
      if (d < 0) return("Before publication")
      m <- d / 30.44
      if (m < 1) "0-1mo"
      else if (m < 3) "1-3mo"
      else if (m < 6) "3-6mo"
      else if (m < 12) "6-12mo"
      else if (m < 24) "1-2y"
      else if (m < 60) "2-5y"
      else "5y+"
    }
    if (length(interval_days) > 0) {
      bucketed <- vapply(interval_days, bucket_of, character(1))
      bucket_counts <- table(factor(bucketed, levels = bucket_labels))
      stats$interval_buckets <- as.list(bucket_counts)

      n <- length(interval_days)
      stats$interval_summary <- list(
        pct_before_publication = round(100 * sum(interval_days < 0) / n),
        pct_within_6mo = round(100 * sum(interval_days >= 0 & interval_days < 182.6) / n),
        max_years = round(max(interval_days) / 365.25)
      )
    }
  }

  # --- Unique venues per year (annual + cumulative) ---
  if ("Venue" %in% names(register_table)) {
    venue_vec <- register_table$Venue[valid]
    yr_vec <- years[valid]

    venues_by_year <- tapply(venue_vec, yr_vec, function(v) length(unique(v)))
    stats$venues_per_year <- as.list(venues_by_year[all_years])

    # Cumulative: count unique venues seen up to and including each year
    venues_cumulative <- setNames(integer(length(all_years)), all_years)
    seen_venues <- character(0)
    for (y in all_years) {
      seen_venues <- unique(c(seen_venues, venue_vec[yr_vec == y]))
      venues_cumulative[y] <- length(seen_venues)
    }
    stats$venues_cumulative <- as.list(venues_cumulative)
  }

  # --- Unique codecheckers: total count + per year + cumulative (addresses register#77) ---
  if ("Codechecker" %in% names(register_table)) {
    checkers <- register_table$Codechecker[valid]
    yr <- years[valid]
    pairs <- do.call(rbind, lapply(seq_along(checkers), function(i) {
      cc <- checkers[[i]]
      if (is.null(cc) || all(is.na(cc))) return(NULL)
      data.frame(year = yr[i], codechecker = cc, stringsAsFactors = FALSE)
    }))
    if (!is.null(pairs) && nrow(pairs) > 0) {
      stats$codechecker_count <- length(unique(pairs$codechecker))
      codecheckers_by_year <- tapply(pairs$codechecker, pairs$year, function(cc) length(unique(cc)))
      stats$codecheckers_per_year <- as.list(codecheckers_by_year[all_years[all_years %in% names(codecheckers_by_year)]])

      # Cumulative unique codecheckers
      cc_years <- sort(unique(as.character(pairs$year)))
      cc_cumulative <- setNames(integer(length(cc_years)), cc_years)
      seen_cc <- character(0)
      for (y in cc_years) {
        seen_cc <- unique(c(seen_cc, pairs$codechecker[pairs$year == y]))
        cc_cumulative[y] <- length(seen_cc)
      }
      stats$codecheckers_cumulative <- as.list(cc_cumulative)
    }
  }

  # --- Checks per platform per year (annual + cumulative) ---
  if ("Report" %in% names(register_table)) {
    report_vec <- register_table$Report[valid]
    yr_vec <- years[valid]
    has_report <- !is.na(report_vec) & nchar(report_vec) > 0

    # vapply(), not sapply(): on zero reports sapply() returns list(), which
    # sort() below rejects ("'x' must be atomic", register#241)
    platforms <- vapply(report_vec[has_report], function(url) {
      as.character(detect_report_platform(url))[1]
    }, character(1), USE.NAMES = FALSE)
    plat_years <- yr_vec[has_report]

    # Per-year breakdown by platform
    plat_df <- data.frame(year = plat_years, platform = platforms, stringsAsFactors = FALSE)
    platform_by_year <- list()
    for (y in all_years) {
      sub <- plat_df$platform[plat_df$year == y]
      if (length(sub) > 0) {
        platform_by_year[[y]] <- as.list(table(sub)[order(names(table(sub)))])
      }
    }
    stats$platform_per_year <- platform_by_year

    # Cumulative by platform
    all_plats <- sort(unique(platforms))
    platform_cumulative <- list()
    running <- setNames(rep(0L, length(all_plats)), all_plats)
    for (y in all_years) {
      sub <- plat_df$platform[plat_df$year == y]
      if (length(sub) > 0) {
        yr_tbl <- table(sub)
        for (p in names(yr_tbl)) {
          running[p] <- running[p] + as.integer(yr_tbl[p])
        }
      }
      platform_cumulative[[y]] <- as.list(running)
    }
    stats$platform_cumulative <- platform_cumulative
  }

  # --- Per-venue detail (metadata + cert count) and publisher grouping
  # (addresses register#33, register#48) ---
  if ("Venue" %in% names(register_table) && !is.null(CONFIG$VENUE_DATA)) {
    venue_vec <- register_table$Venue[valid]
    cert_counts <- table(venue_vec)
    venue_data <- CONFIG$VENUE_DATA

    # The venue overview pages under docs/venues/ are grouped by each
    # certificate's own `Type` column (community/journal/conference/institution),
    # not by venues.csv's `label` (which can carry other values, e.g. "check-nl",
    # used only for the GitHub issue label). To link a venue card to its actual
    # rendered page, resolve the page's type/slug from `Type` the same way, using
    # each venue's most common Type in case of any drift between the two.
    page_type_by_venue <- NULL
    if ("Type" %in% names(register_table)) {
      type_vec <- register_table$Type[valid]
      # NA_character_, not NULL, for a venue whose certificates all lack a
      # type: table() of only NAs has no names (register#241)
      page_type_by_venue <- tapply(type_vec, venue_vec, function(t) {
        counts <- table(t)
        if (length(counts) == 0) NA_character_ else names(sort(counts, decreasing = TRUE))[1]
      })
    }

    # First/last year a certificate was checked for each venue, e.g. "2021" or
    # "2021-2024", shown on the venue card.
    year_range_by_venue <- tapply(years[valid], venue_vec, function(y) {
      yy <- sort(unique(y))
      if (length(yy) == 0) NA_character_
      else if (length(yy) == 1) yy[1]
      else paste0(yy[1], "-", yy[length(yy)])
    })

    venues_detail <- lapply(seq_len(nrow(venue_data)), function(i) {
      row <- venue_data[i, ]
      count <- if (row$name %in% names(cert_counts)) as.integer(cert_counts[[row$name]]) else 0L
      page_type <- if (!is.null(page_type_by_venue) && row$name %in% names(page_type_by_venue)) {
        page_type_by_venue[[row$name]]
      } else {
        NA_character_
      }
      year_range <- if (row$name %in% names(year_range_by_venue)) year_range_by_venue[[row$name]] else NA_character_
      list(
        name = row$name,
        longname = row$longname,
        year_range = year_range,
        label = row$label,
        cert_count = count,
        page_type = page_type,
        page_type_plural = if (!is.na(page_type) && page_type %in% names(CONFIG$VENUE_SUBCAT_PLURAL)) {
          CONFIG$VENUE_SUBCAT_PLURAL[[page_type]]
        } else {
          NA_character_
        },
        # generate_table_details() (utils_render_register_general.R) uses the
        # venue name as-is (not slugified/lowercased) for the actual output
        # directory under docs/venues/ - URL-encode it (spaces -> %20) for the href.
        page_slug = utils::URLencode(row$name),
        # NA_character_ rather than NULL: jsonlite serializes a NULL list element as
        # `{}`, while NA_character_ becomes proper JSON `null` - easier for any
        # consumer (including render_statistics_page()) to check for a missing value.
        logo_url = if (!is.null(row$logo_url) && !is.na(row$logo_url) && nchar(row$logo_url) > 0) row$logo_url else NA_character_,
        website_url = if (!is.null(row$website_url) && !is.na(row$website_url) && nchar(row$website_url) > 0) row$website_url else NA_character_,
        policy_url = if (!is.null(row$policy_url) && !is.na(row$policy_url) && nchar(row$policy_url) > 0) row$policy_url else NA_character_,
        publisher = if (!is.null(row$publisher) && !is.na(row$publisher) && nchar(row$publisher) > 0) row$publisher else NA_character_
      )
    })
    # Only keep venues actually used in this register slice
    venues_detail <- Filter(function(v) v$cert_count > 0, venues_detail)
    stats$venues_detail <- venues_detail

    if ("publisher" %in% names(venue_data)) {
      publisher_key <- vapply(venues_detail, function(v) {
        if (is.null(v$publisher) || is.na(v$publisher)) "unknown" else v$publisher
      }, character(1))
      split_venues <- split(venues_detail, publisher_key)
      publishers <- Map(function(pub_name, vs) {
        list(
          name = pub_name,
          venue_count = length(vs),
          cert_count = sum(vapply(vs, function(v) v$cert_count, integer(1)))
        )
      }, names(split_venues), split_venues)
      names(publishers) <- NULL
      stats$publishers <- publishers[order(vapply(publishers, function(p) p$name, character(1)))]
    }
  }

  return(stats)
}

#' Build a venue's structured stats.json/index.json "venue" field
#'
#' Shared by [render_register_json()] (a full render, which already knows
#' the venue's name/type from `table_details`) and [register_update_stats()]
#' (which recovers them by parsing the venue's own directory path, since it
#' works from an already-rendered `register.json` with no `table_details` to
#' hand it) - both then need the exact same fields, sourced from
#' [get_venue_metadata_fields()], the same panel-and-JSON single source of
#' truth the venue landing page's metadata panel uses.
#'
#' @param venue_name The venue's name (register.csv `Venue` column).
#' @param venue_type The venue's type (register.csv `Type` column).
#' @return A list suitable for `stats_data$venue`/`sub_stats$venue`.
#' @keywords internal
build_venue_stats_field <- function(venue_name, venue_type) {
  venue_row <- lookup_venue_row(venue_name)
  fields <- get_venue_metadata_fields(venue_row, venue_type)
  nullable <- function(x) if (is.null(x)) NA_character_ else x
  list(
    name = venue_name,
    longname = if ("longname" %in% names(venue_row)) venue_row[["longname"]][1] else NA_character_,
    venue_type = fields$venue_type,
    logo_url = fields$logo_url,
    website_url = fields$website_url,
    contact_name = fields$contact_name,
    contact_email = fields$contact_email,
    description = fields$description,
    fediverse = fields$fediverse,
    hashtags = I(fields$hashtags),
    identifiers = lapply(fields$identifiers, function(i) list(
      name = i$name,
      icon = nullable(i$icon),
      value = i$value,
      url = nullable(i$link)
    ))
  )
}

#' Build a codechecker's structured stats.json "codechecker" field
#'
#' Shared by [render_register_json()] and [register_update_stats()] -
#' see [build_venue_stats_field()] for why the same field needs building
#' twice. Addresses register#78.
#'
#' @param identifier The codechecker's ORCID or GitHub handle.
#' @param register_table The codechecker's register rows, needs `Venue`/`Type`.
#' @return A list suitable for `stats_data$codechecker`/`sub_stats$codechecker`.
#' @keywords internal
build_codechecker_stats_field <- function(identifier, register_table) {
  profile <- resolve_codechecker_profile(identifier)
  venues <- get_codechecker_venues(register_table)
  nullable <- function(x) if (is.null(x) || !nzchar(x)) NA_character_ else x
  list(
    name = if (!is.null(profile$name)) profile$name else NA_character_,
    orcid = nullable(profile$orcid),
    github_username = nullable(profile$github_handle),
    fediverse = nullable(person_fediverse(profile$orcid, profile)),
    fields = I(split_codechecker_list_field(profile$fields)),
    languages = I(split_codechecker_list_field(profile$languages)),
    venue_count = nrow(venues),
    venues = lapply(seq_len(nrow(venues)), function(i) list(
      name = venues$Venue[i],
      type = venues$Type[i],
      cert_count = venues$cert_count[i]
    ))
  )
}

#' Build a work's structured index.json "work" field
#'
#' Shared by [render_register_json()] and [register_update_stats()] -
#' see [build_venue_stats_field()] for why the same field needs building
#' twice. Addresses codecheckers/register#150's machine-readable representation.
#'
#' @param doi The work's DOI.
#' @param register_table The work's register rows, see [get_work_metadata_fields()].
#' @return A list suitable for `stats_data$work`/`sub_stats$work`.
#' @keywords internal
build_work_stats_field <- function(doi, register_table) {
  fields <- get_work_metadata_fields(doi, register_table)
  nullable <- function(x) if (is.null(x) || (length(x) == 1 && is.na(x))) NA_character_ else x
  list(
    doi = fields$doi,
    type = nullable(get_reference_type(paste0(CONFIG$HYPERLINKS[["doi"]], doi))$type),
    title = nullable(fields$title),
    openalex = nullable(fields$openalex),
    wikidata = nullable(wikidata_id_for("paper", doi)),
    venues = fields$venues,
    check_count = fields$check_count,
    authors = lapply(fields$authors, function(a) list(
      name = a$name,
      orcid = nullable(a$orcid)
    )),
    # the other references of the same work, see build_work_relations()
    related = lapply(fields$related, function(r) list(
      url = r$url,
      doi = nullable(r$doi),
      type = nullable(r$type)
    ))
  )
}

#' Build a person's structured stats.json "person" field
#'
#' Shared by [render_register_json()] and [register_update_stats()] -
#' see [build_venue_stats_field()] for why the same field needs building
#' twice. The #123 analogue of [build_codechecker_stats_field()], extended
#' with the works-authored count a codechecker-only page never had.
#'
#' @param orcid The person's ORCID.
#' @param register_table The person's exploded, per-role register rows (see
#'   [explode_person_records()]), needs a `Role` column.
#' @return A list suitable for `stats_data$person`/`sub_stats$person`.
#' @keywords internal
build_person_stats_field <- function(orcid, register_table) {
  has_role <- "Role" %in% names(register_table)
  authored_certs <- if (has_role) unique(register_table$`Certificate ID`[register_table$Role == "author"]) else character(0)
  checked_table <- if (has_role) register_table[register_table$Role == "codechecker", , drop = FALSE] else register_table[0, , drop = FALSE]

  profile <- resolve_codechecker_profile(orcid)
  venues <- get_codechecker_venues(checked_table)
  nullable <- function(x) if (is.null(x) || !nzchar(x)) NA_character_ else x
  person_name <- CONFIG$DICT_ORCID_ID_NAME[[orcid]]
  if (is.null(person_name)) person_name <- if (!is.null(profile$name)) profile$name else orcid

  list(
    name = person_name,
    orcid = orcid,
    github_username = nullable(profile$github_handle),
    wikidata = nullable(wikidata_id_for("person", orcid)),
    fediverse = nullable(person_fediverse(orcid, profile)),
    # Self-described expertise from codecheckers.csv (register#168), always an
    # array - empty for anyone who is not a volunteer codechecker. I() keeps a
    # single item from being unboxed to a string by write_json(auto_unbox = TRUE).
    fields = I(split_codechecker_list_field(profile$fields)),
    languages = I(split_codechecker_list_field(profile$languages)),
    works_authored = length(authored_certs),
    checks_conducted = nrow(checked_table),
    venues = lapply(seq_len(nrow(venues)), function(i) list(
      name = venues$Venue[i],
      type = venues$Type[i],
      cert_count = venues$cert_count[i]
    ))
  )
}

#' Renders register json for a single register_table
#'
#' @param register_table The register table
#' @param table_details List containing details such as the table name, subcat name.
#' @param filter The filter
#' @param full_register_table Optional full preprocessed register table for computing
#'   annual statistics (only used for the main register statistics.json)
render_register_json <- function(register_table, table_details, filter, full_register_table = NULL) {
  register_table_json <- add_repository_links_json(register_table)

  # Set paper titles and references
  register_table_json <- set_paper_title_references(register_table_json)

  # Add certificate PDF download URLs (resolves report DOIs, addresses register#87)
  register_table_json <- add_cert_pdf_links(register_table_json)

  output_dir <- table_details[["output_dir"]]

  # Keeping only those columns that are mentioned in the json columns and those that
  # register table already has
  columns_to_keep <- intersect(CONFIG$JSON_COLUMNS, names(register_table_json))

  # A person's register.json additionally keeps "Role" (author/codechecker) -
  # not part of the global CONFIG$JSON_COLUMNS (every other filter's
  # register.json would gain an irrelevant null "Role" column otherwise),
  # but without it register_update_stats()'s fast re-derivation of
  # works_authored/checks_conducted from a saved register.json would have no
  # way to tell the two roles apart.
  if (!is.na(filter) && filter == "persons" && "Role" %in% names(register_table_json)) {
    columns_to_keep <- c(columns_to_keep, "Role")
  }
  # Likewise, a work's register.json keeps whether each certificate names
  # the work's DOI as its reference or as one of its further references.
  if (!is.na(filter) && filter == "works" && "Referenced as" %in% names(register_table_json)) {
    columns_to_keep <- c(columns_to_keep, "Referenced as")
  }

  # Main register.json: sorted by certificate identifier (done in render_register())
  jsonlite::write_json(
    register_table_json[, columns_to_keep],
    path = file.path(output_dir, "register.json"),
    pretty = TRUE,
    na = "null"
  )

  # featured.json: sorted by check date (most recent first)
  # (addresses codecheckers/register#160)
  featured_table <- register_table_json
  if ("Check date" %in% names(featured_table)) {
    featured_table <- featured_table %>% arrange(desc(`Check date`))
  }
  jsonlite::write_json(
    utils::head(featured_table, CONFIG$FEATURED_COUNT)[, columns_to_keep],
    path = file.path(output_dir, "featured.json"),
    pretty = TRUE,
    na = "null"
  )

  stats_data <- list(
    source = generate_href(filter, table_details, "json"),
    cert_count = nrow(register_table_json)
  )

  # Add the venue's structured metadata (the same information shown on its
  # landing page's metadata panel, via the shared get_venue_metadata_fields())
  # for individual venue pages (addresses register#183).
  is_venue_page <- filter == "venues" && isTRUE(table_details[["is_reg_table"]]) &&
    !is.null(table_details[["name"]]) && !is.na(table_details[["name"]])
  if (is_venue_page) {
    stats_data$venue <- build_venue_stats_field(table_details[["name"]], table_details[["subcat"]])
  }

  # Add the codechecker's identity and contributed-venues list (name, ORCID,
  # GitHub username, venue_count, venues) to their own stats.json (addresses
  # register#78). Shares get_codechecker_venues()/resolve_codechecker_profile()
  # with the HTML contributed-venues list and metadata panel (register#74/
  # #189/#83/#75), so the JSON and HTML views of the same facts agree.
  is_codechecker_page <- filter == "codecheckers" &&
    !is.null(table_details[["name"]]) && !is.na(table_details[["name"]])
  if (is_codechecker_page) {
    stats_data$codechecker <- build_codechecker_stats_field(table_details[["name"]], register_table)
  }

  # Add the work's identity (title, DOI, OpenAlex, venues, authors - the
  # same fields shown on its landing page's metadata panel, via the shared
  # get_work_metadata_fields()) to its own index.json (codecheckers/
  # register#150's machine-readable representation: a GET on a checked DOI's
  # index.json returns this).
  is_work_page <- filter == "works" && isTRUE(table_details[["is_reg_table"]]) &&
    !is.null(table_details[["name"]]) && !is.na(table_details[["name"]])
  if (is_work_page) {
    stats_data$work <- build_work_stats_field(table_details[["name"]], register_table)
  }

  # Add the person's identity and role counts (name, ORCID, GitHub username,
  # works authored, checks conducted, contributed-venues list for the
  # codechecker role) to their own stats.json - the #123 analogue of the
  # codechecker block above, extended with the works-authored count a
  # codechecker-only page never had.
  is_person_page <- filter == "persons" &&
    !is.null(table_details[["name"]]) && !is.na(table_details[["name"]])
  if (is_person_page) {
    stats_data$person <- build_person_stats_field(table_details[["name"]], register_table)
  }

  # Add annual statistics for the main register (addresses register#144).
  # Named statistics.json rather than stats.json for this one file - it is the
  # file the statistics dashboard (render_statistics_page()) reads and links
  # to, so its name should match the page's. Sub-register files (per venue,
  # per codechecker) carry no annual breakdown and are not read by that page,
  # so they keep the shorter stats.json name.
  is_main_register <- !is.null(full_register_table)
  if (is_main_register) {
    page_name <- table_details[["name"]]
    page_context <- if (is.na(filter)) {
      "the main register"
    } else if (is.null(page_name) || all(is.na(page_name))) {
      paste0("the ", filter, " overview")
    } else {
      paste0(filter, " page ", paste(page_name, collapse = " "), " (", output_dir, ")")
    }
    annual <- compute_annual_stats(full_register_table, context = page_context)
    stats_data <- c(stats_data, annual)
  }
  # A venue page's file carries structured venue metadata (name, type,
  # contact, description, identifiers, ...) alongside cert_count/source, not
  # just statistics - index.json (matching index.html) rather than
  # stats.json/statistics.json (addresses register#84 followup).
  # NOTE: full_register_table is passed non-NULL from every per-item render
  # call (create_register_files()), not just the main register, so
  # is_main_register alone cannot distinguish them - is_venue_page/
  # is_codechecker_page take priority here for filename purposes (pre-existing
  # behaviour, unrelated to register#78; also means every sub-register file
  # picks up the main register's annual-stats fields alongside its own
  # content, harmless but not cleaned up here as it is out of scope).
  stats_filename <- if (is_venue_page || is_work_page) {
    "index.json"
  } else if (is_codechecker_page || is_person_page) {
    "stats.json"
  } else if (is_main_register) {
    "statistics.json"
  } else {
    "stats.json"
  }

  jsonlite::write_json(
    stats_data,
    auto_unbox = TRUE,
    path = file.path(output_dir, stats_filename),
    pretty = TRUE,
    na = "null"
  )
}
