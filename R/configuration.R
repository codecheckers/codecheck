#' Retrieve a codecheck.yml file from a remote repository
#' 
#' @author Daniel Nuest
#' @param x the repo specification
get_codecheck_yml_uncached <- function(x) {
  spec <- parse_repository_spec(x)
  
  result <- switch (spec[["type"]],
    "github" = get_codecheck_yml_github(spec[["repo"]]),
    "osf" = get_codecheck_yml_osf(spec[["repo"]]),
    "gitlab" = get_codecheck_yml_gitlab(spec[["repo"]]),
    "zenodo" = get_codecheck_yml_zenodo(spec[["repo"]]),
    "zenodo-sandbox" = get_codecheck_yml_zenodo(spec[["repo"]], sandbox = TRUE),
  )

  result <- normalize_person_lists(result)

  return(result)
}

#' Normalize person fields of a codecheck.yml to lists of persons
#'
#' The spec requires `codechecker` and `paper$authors` to be lists of persons,
#' but a single person is often written as a plain mapping, which yaml parses
#' into a named character vector instead of a list of lists. Wrap such cases so
#' consumers can always iterate over persons and use `$name`/`$ORCID`.
#'
#' @param config_yml the parsed codecheck.yml, may be NULL
#' @return the codecheck.yml with normalized person lists
normalize_person_lists <- function(config_yml) {
  if (is.null(config_yml)) {
    return(config_yml)
  }

  as_person_list <- function(persons) {
    # a single person mapping has names ("name", "ORCID", ...), a list of
    # persons does not
    if (!is.null(persons) && !is.null(names(persons))) {
      list(as.list(persons))
    } else {
      persons
    }
  }

  config_yml$codechecker <- as_person_list(config_yml$codechecker)
  if (!is.null(config_yml$paper)) {
    config_yml$paper$authors <- as_person_list(config_yml$paper$authors)
  }

  return(config_yml)
}

#' Retrieve a codecheck.yml file from a GitHub repository
#' 
#' @author Daniel Nuest
#' @importFrom gh gh
#' @param x the org/repo to download the file from
get_codecheck_yml_github <- function(x) {
  spec <- split_github_repo_spec(x)
  path <- spec$path

  repo_files <- gh::gh("GET /repos/:org/:repo/contents/:path",
                       org = spec$org,
                       repo = spec$repo,
                       path = path,
                       .accept = "application/vnd.github.VERSION.raw")
  repo_file_names <- sapply(repo_files, "[[", "name")
  
  if ("codecheck.yml" %in% repo_file_names) {
    config_file_response <- gh::gh(
      "GET /repos/:org/:repo/contents/:file",
      org = spec$org,
      repo = spec$repo,
      file = ifelse(path == "", "codecheck.yml", paste0(path, "/codecheck.yml")),
      .accept = "application/vnd.github.VERSION.raw")
    config_file <- yaml::read_yaml(text = config_file_response$message)
    return(config_file)
  } else {
    warning("codecheck.yml not found in repository ", x)
    return(NULL)
  }
}

#' Retrieve a codecheck.yml file from an OSF project
#' 
#' @author Daniel Nuest
#' @param x the OSF id (5 characters)
#' @importFrom osfr osf_retrieve_node osf_ls_files osf_download
get_codecheck_yml_osf <- function(x) {
  # osfr does its own HTTP and parses the response as JSON, so an OSF outage
  # arrives as "lexical error: invalid char in json text" from an HTML error
  # page rather than as a status code. Retry the way codecheck_GET_retry() does
  # for the calls we make ourselves.
  retry_osf <- function(expr, max_attempts = codecheck_max_attempts(), max_wait = 30) {
    wait <- 1
    for (attempt in seq_len(max_attempts)) {
      result <- tryCatch(expr(), error = function(e) e)
      if (!inherits(result, "error")) return(result)
      if (attempt == max_attempts) {
        stop("OSF request failed after ", max_attempts, " attempts: ",
             conditionMessage(result), call. = FALSE)
      }
      Sys.sleep(min(wait, max_wait))
      wait <- wait * 2
    }
  }

  repo <- retry_osf(function() osfr::osf_retrieve_node(x))
  repo_files <- retry_osf(function() osfr::osf_ls_files(repo, pattern = "codecheck.yml"))
  
  if (nrow(repo_files) == 1) {
    temp_dir <- tempdir()
    # The download goes to OSF's file server (WaterButler), which rate limits
    # anonymous requests independently of the API - a whole register render
    # fetches one file per OSF entry, so this is the call most likely to be
    # rejected, and it needs the same retry as the two API calls above.
    retry_osf(function() osfr::osf_download(repo_files, path = temp_dir,
                                            conflicts = "overwrite"))
    local_file <- file.path(temp_dir, "codecheck.yml")
    config_file <- yaml::read_yaml(file = local_file)
    file.remove(local_file)
    return(config_file)
  } else {
    warning("codecheck.yml not found in repository https://osf.io/", x)
    return(NULL)
  }
}

#' Retrieve a codecheck.yml file from an GitLab.com project
#' 
#' It seems https://statnmap.github.io/gitlabr/ always requires authentication
#' 
#' @author Daniel Nuest
#' @param x the project name on GitLab.com
#' @importFrom httr GET content
#' @importFrom yaml yaml.load
get_codecheck_yml_gitlab <- function(x) {
  link <- paste0("https://gitlab.com/", x, "/-/raw/main/codecheck.yml?inline=false")
  response <- codecheck_GET_retry(link)
  if (is.null(response)) stop_noted_outage("GitLab did not answer for https://gitlab.com/", x)

  if (response$status == 200) {
    content <- httr::content(response, as = "text", encoding = "UTF-8")
    config_file <- yaml::yaml.load(content)
    return(config_file)
  } else if (is_outage_status(response$status)) {
    # GitLab is down or rate limits, which says nothing about the file
    stop_noted_outage("GitLab answered ", response$status, " for https://gitlab.com/", x)
  } else {
    warning("codecheck.yml not found in repository https://gitlab.com/", x)
    return(NULL)
  }
}

#' Split a GitHub repo spec into org, repo and an optional sub-path
#'
#' Repository specs from `register.csv` are `org/repo` or `org/repo|path`
#' (the latter used when the `codecheck.yml` lives in a sub-directory). Repo
#' metadata (archived status, README, license) applies to the whole repo, so
#' callers that only need `org`/`repo` can drop the `path` piece.
#'
#' @param x the `org/repo` or `org/repo|path` spec
#' @return a named list with `org`, `repo` and `path`, which is `""` without a
#'   sub-path
split_github_repo_spec <- function(x) {
  parts <- split_repository_path(x)
  org_repo <- regmatches(parts[["project"]], regexpr("/", parts[["project"]]), invert = TRUE)[[1]]

  if (length(org_repo) != 2) {
    stop("Incomplete repo specification for type 'github', need 'org/repo(|path)' but have '", x, "'")
  }

  list(org = org_repo[[1]], repo = org_repo[[2]], path = parts[["path"]])
}

#' Split the directory off a repository, `project|path`
#'
#' @param repo the repository as in `register.csv`, without its platform
#' @return a named character vector with `project` and `path`, which is `""`
#'   when the repository names no directory
#' @keywords internal
#' @noRd
split_repository_path <- function(repo) {
  c(project = sub("\\|.*$", "", repo),
    path = if (grepl("|", repo, fixed = TRUE)) sub("^[^|]*\\|", "", repo) else "")
}

#' Retrieve repository metadata from the GitHub API
#'
#' Thin wrapper around the repo endpoint so callers (and tests, via
#' `with_mocked_codecheck()`) only need to deal with the fields they use, e.g.
#' `archived` and `license`.
#'
#' @author Daniel Nuest
#' @importFrom gh gh
#' @param repo the `org/repo` or `org/repo|path` spec
#' @return the parsed API response, or `NULL` if the repository could not be retrieved
get_github_repo_metadata <- function(repo) {
  org_repo <- split_github_repo_spec(repo)

  tryCatch(
    gh::gh("GET /repos/:org/:repo", org = org_repo$org, repo = org_repo$repo),
    error = function(e) NULL
  )
}

#' Retrieve the rendered README of a GitHub repository, as raw text
#'
#' @author Daniel Nuest
#' @importFrom gh gh
#' @param repo the `org/repo` or `org/repo|path` spec
#' @return the README text, or `NULL` if none was found
get_github_readme_raw <- function(repo) {
  org_repo <- split_github_repo_spec(repo)

  tryCatch(
    gh::gh("GET /repos/:org/:repo/readme",
           org = org_repo$org, repo = org_repo$repo,
           .accept = "application/vnd.github.VERSION.raw"),
    error = function(e) NULL
  )
}

#' Retrieve repository metadata from the GitLab.com API
#'
#' @author Daniel Nuest
#' @importFrom httr GET content status_code
#' @importFrom jsonlite fromJSON
#' @param repo the project path, e.g. `cdchck/Piccolo-2020`
#' @return the parsed API response, or `NULL` if the project could not be retrieved
get_gitlab_project_metadata <- function(repo) {
  # license=true is required for the API to include the `license` field at all
  link <- paste0("https://gitlab.com/api/v4/projects/", utils::URLencode(repo, reserved = TRUE),
                 "?license=true")
  response <- tryCatch(codecheck_GET(link), error = function(e) NULL)

  if (is.null(response) || httr::status_code(response) != 200) {
    return(NULL)
  }

  jsonlite::fromJSON(httr::content(response, as = "text", encoding = "UTF-8"), simplifyVector = FALSE)
}

#' Retrieve the README of a GitLab.com project, as raw text
#'
#' Tries the `main` branch first, then falls back to `master`.
#'
#' @author Daniel Nuest
#' @importFrom httr content status_code
#' @param repo the project path, e.g. `cdchck/Piccolo-2020`
#' @return the README text, or `NULL` if none was found
get_gitlab_readme_raw <- function(repo) {
  for (branch in c("main", "master")) {
    link <- paste0("https://gitlab.com/", repo, "/-/raw/", branch, "/README.md?inline=false")
    response <- tryCatch(codecheck_GET(link), error = function(e) NULL)

    if (!is.null(response) && httr::status_code(response) == 200) {
      return(httr::content(response, as = "text", encoding = "UTF-8"))
    }
  }

  NULL
}

#' Retrieve a codecheck.yml file from a Zenodo record
#' 
#' @author Daniel Nuest
#' @param x the record ID on Zenodo
#' @param sandbox connect with the Zenodo Sandbox instead of the real service
#' @importFrom httr GET content
#' @importFrom yaml yaml.load
#' @importFrom zen4R ZenodoManager
get_codecheck_yml_zenodo <- function(x, sandbox = FALSE) {
  record <- zenodo_record(x, sandbox = sandbox)

  # zen4R answers NULL for a record it could not read, whatever the reason, and
  # NULL is memoised as "no codecheck.yml": ask Zenodo itself, and read the
  # record from its answer if it has recovered since.
  # TODO(zen4R): file an upstream issue at https://github.com/eblondel/zen4R
  # that getRecordById() does not tell a missing record from a failed request
  downloads <- NULL
  if (is.null(record) || inherits(record, "ZenodoException")) {
    api <- if (sandbox) "https://sandbox.zenodo.org/api/records/" else "https://zenodo.org/api/records/"
    probe <- codecheck_GET_retry(paste0(api, x))
    if (is.null(probe) || is_outage_status(httr::status_code(probe))) {
      stop_noted_outage("Zenodo could not be asked for record ", x, ": ",
                        if (is.null(probe)) "no response" else paste("HTTP", httr::status_code(probe)))
    }
    if (httr::status_code(probe) == 200) {
      body <- httr::content(probe, as = "parsed")
      downloads <- stats::setNames(
        vapply(body$files %||% list(), function(f) f$links$self %||% NA_character_, character(1)),
        vapply(body$files %||% list(), function(f) f$key %||% NA_character_, character(1)))
    }
  } else {
    downloads <- stats::setNames(
      vapply(record$files %||% list(), function(f) f$download %||% NA_character_, character(1)),
      vapply(record$files %||% list(), function(f) f$filename %||% NA_character_, character(1)))
  }

  link <- unname(downloads["codecheck.yml"])
  if (length(link) == 1 && !is.na(link)) {
    response <- codecheck_GET_retry(link)
    if (is.null(response) || is_outage_status(httr::status_code(response))) {
      stop_noted_outage("Zenodo answered ",
                        if (is.null(response)) "nothing" else paste("HTTP", httr::status_code(response)),
                        " for the codecheck.yml of record ", x)
    }
    content <- httr::content(response, as = "text", encoding = "UTF-8")
    return(yaml::yaml.load(content))
  }
  
  # record is null, or no file with the required name was in the list of files
  warning("codecheck.yml not found in record ", x, " (sandbox? ", sandbox, ")")
  return(NULL)
}

#' The Zenodo record behind a record id
#'
#' Its own function so that a test can serve a record instead of reaching for
#' Zenodo, the way [is_zenodo_concept_doi()] takes a `fetch_record`. Zenodo
#' being slow or rate-limiting is not a reason for a test of this package's own
#' logic to fail.
#'
#' @param x the Zenodo record id
#' @param sandbox connect with the Zenodo Sandbox instead of the real service
#' @return the record, or `NULL`
#' @keywords internal
zenodo_record <- function(x, sandbox = FALSE) {
  zenodo <- ZenodoManager$new(
    url = "https://zenodo.org/api",
    sandbox = sandbox,
    logger = "INFO"
  )
  zenodo$getRecordById(x)
}

#' The organisations that hold the repositories of checks at every venue
#'
#' `CONFIG$CODECHECK_ORGANISATIONS`, or the setting of the packaged `config.R`
#' when no configuration is loaded, which is only so within a render or a
#' register check.
#'
#' @return Organisations with their platform, e.g. `github::codecheckers`
#' @keywords internal
#' @noRd
codecheck_organisations <- function() {
  if (exists("CONFIG") && !is.null(CONFIG$CODECHECK_ORGANISATIONS)) {
    return(CONFIG$CODECHECK_ORGANISATIONS)
  }
  # below the global environment, not this function's: config.R calls
  # globalVariables(), which is an error from inside the locked namespace
  packaged <- new.env(parent = globalenv())
  source(system.file("extdata", "config.R", package = "codecheck"), local = packaged)
  packaged$CONFIG$CODECHECK_ORGANISATIONS
}

#' Whether URLs are of repositories in one of the `codecheck_organisations()`
#' @param urls Character vector of URLs
#' @keywords internal
#' @noRd
in_codecheck_organisation_url <- function(urls) {
  # https://github.com/codecheckers/paper is github::codecheckers/paper
  repositories <- sub("^(https?://)?(www\\.)?(github|gitlab)\\.com/", "\\L\\3\\E::", urls,
                      ignore.case = TRUE, perl = TRUE)
  organisations <- codecheck_organisations()
  vapply(repositories, function(repository) isTRUE(in_organisation(repository, organisations)),
         logical(1), USE.NAMES = FALSE)
}

#' Parse the repository specification in the column "Repo" in the register CSV file
#' 
#' Based roughly on [`remotes::parse_one_extra`](https://github.com/r-lib/remotes/blob/master/R/deps.R#L519)
#' 
#' Supported variants:
#' 
#' - `osf::ABC12`
#' - `github::codecheckers/Piccolo-2020`
#' - `gitlab::cdchck/Piccolo-2020`
#' - `github::reproducible-agile/reviews-2025|reports/08`, with the directory of
#'   the `codecheck.yml`
#' 
#' @author Daniel Nuest
#' @param x the repository specification to parse
#' @return a named character vector with the items `type`, `repo` (as written),
#'   and its parts `project` and `path` (`""` without a directory)
parse_repository_spec <- function(x) {
  pieces <- strsplit(x, "::", fixed = TRUE)[[1]]
  
  if (length(pieces) == 2) {
    type <- pieces[1]
    repo <- pieces[2]
  } else {
    stop("Malformed repository specification '", x, "'")
  }
  
  # rule: CC-REG-003 repository-spec-format
  supported_repos <- c("github", "osf", "gitlab", "zenodo", "zenodo-sandbox")
  if (! type %in% supported_repos) {
    stop("Unsupported repository type '", type, "' - must be one of ", toString(supported_repos))
  }
  
  return(c(type = type, repo = repo, split_repository_path(repo)))
}

get_codecheck_yml_cached <- R.cache::addMemoization(get_codecheck_yml_uncached)

# The repositories whose codecheck.yml could not be fetched during the render
# now running, each with its error. A render reads a certificate's
# codecheck.yml in a dozen steps, and a fetch that fails is not memoised, so
# during an OSF outage every step asked again, each time with all its retries:
# 61 certificates at ~8 s made a render of 85 minutes. Emptied by
# start_lookup_failures() and stop_lookup_failures().
codecheck_yml_failures <- new.env(parent = emptyenv())

# a new render, or the end of one, starts with no repository remembered
forget_codecheck_yml_failures <- function() {
  rm(list = ls(codecheck_yml_failures, all.names = TRUE), envir = codecheck_yml_failures)
}

#' Fetch a codecheck.yml, trying a repository that failed only once per render
#'
#' Within a render, a repository whose fetch failed (after the attempts of
#' \code{\link{codecheck_max_attempts}}) is not asked again: the error is raised
#' again, as it was. Outside a render nothing is remembered, so a console
#' session can try again once a service has recovered. The next render starts
#' afresh. The workers of a render on a cluster (Windows) start with nothing
#' remembered, and ask once each; forked workers inherit what the render
#' learned before them, which is every repository, see
#' \code{\link{preprocess_register}}.
#'
#' @param x the repository specification
#' @return the parsed codecheck.yml; an error if the fetch failed
#' @keywords internal
get_codecheck_yml_once <- function(x) {
  # a malformed specification is raised as it is, by the fetch, and not kept
  rendering <- nzchar(Sys.getenv("CODECHECK_LOOKUP_FAILURES")) &&
    is.character(x) && length(x) == 1 && !is.na(x)
  key <- paste0("repository:", x)

  failure <- if (rendering) codecheck_yml_failures[[key]] else NULL
  if (!is.null(failure)) {
    # no request is made now, so the HTTP layer notes no outage: note the one
    # that is still in the way, as the fetch did
    if (inherits(failure, "codecheck_noted_outage")) {
      note_outage(paste("codecheck.yml from", x, "-", conditionMessage(failure)))
    }
    stop(failure)
  }

  tryCatch(get_codecheck_yml_cached(x), error = function(e) {
    if (rendering) codecheck_yml_failures[[key]] <- e
    stop(e)
  })
}

#' Get the CODECHECK configuration file from a repository
#' 
#' @param x Repository in the codecheckers organisation on GitHub
#' 
#' @author Daniel Nuest
#' @importFrom R.cache addMemoization
#' 
#' @export
get_codecheck_yml <- function(x) {
  # rule: CC-BUN-004 repository-reachable
  # A fetch that fails is not memoised, and not retried for the rest of a
  # render, see get_codecheck_yml_once(); one that fails because a service was
  # down fails the render at its end, see collect_outages(). osfr and gh report
  # an outage only in their error message.
  configuration <- collect_outages(tryCatch(get_codecheck_yml_once(x), error = function(e) {
    # an outage the HTTP layer noted already is not listed a second time
    if (!inherits(e, "codecheck_noted_outage") && is_outage_error(e)) {
      note_outage(paste("codecheck.yml from", x, "-", conditionMessage(e)))
    }
    stop(e)
  }))
  return(configuration)
}

#' Validate YAML syntax of a codecheck.yml file
#'
#' This function checks whether a YAML file has valid syntax that can be parsed.
#' It does not validate the content or structure against the CODECHECK specification.
#' Use \code{\link{validate_codecheck_yml}} for full validation.
#'
#' @param yml_file Path to the YAML file to validate
#' @param stop_on_error If TRUE (default), stop execution with an error message if YAML is invalid.
#'   If FALSE, return FALSE on invalid YAML instead of stopping.
#'
#' @return Invisibly returns TRUE if YAML is valid. If stop_on_error is FALSE, returns FALSE
#'   on invalid YAML. If stop_on_error is TRUE, stops execution with an error message.
#'
#' @examples
#' \dontrun{
#' # Validate a codecheck.yml file
#' validate_yaml_syntax("codecheck.yml")
#'
#' # Check without stopping on error
#' is_valid <- validate_yaml_syntax("codecheck.yml", stop_on_error = FALSE)
#' }
#'
#' @author Daniel Nuest
#' @export
validate_yaml_syntax <- function(yml_file, stop_on_error = TRUE) {
  if (!file.exists(yml_file)) {
    stop("File does not exist: ", yml_file)
  }

  result <- tryCatch({
    yaml::read_yaml(yml_file)
    TRUE
  }, error = function(e) {
    error_msg <- paste0("Invalid YAML syntax in '", yml_file, "':\n", e$message)
    if (stop_on_error) {
      stop(error_msg, call. = FALSE)
    } else {
      message(error_msg)
      return(FALSE)
    }
  })

  invisible(result)
}

#' Get certificate identifier from GitHub issues by matching author names
#'
#' This function retrieves open issues from the codecheckers/register repository
#' and attempts to match author names from a codecheck.yml file with issue titles
#' to find the corresponding certificate identifier.
#'
#' Issue titles in the register follow the format: "Author Last, Author First | YYYY-NNN"
#' where YYYY-NNN is the certificate identifier. An issue matches when its title
#' has the family name of one of the authors as a whole word. A certificate is
#' only returned when exactly one issue matches and has one identifier.
#'
#' @param yml_file Path to the codecheck.yml file, or a list with codecheck metadata
#' @param repo GitHub repository in the format "owner/repo". Defaults to "codecheckers/register"
#' @param state Issue state to search. One of "open", "closed", or "all". Defaults to "open"
#' @param max_issues Maximum number of issues to retrieve. Defaults to 100
#'
#' @return A list with the following elements:
#'   \itemize{
#'     \item certificate: The certificate identifier (e.g., "2025-028") if found, otherwise NULL
#'     \item issue_number: The GitHub issue number if found, otherwise NULL
#'     \item issue_title: The full issue title if found, otherwise NULL
#'     \item matched_author: The author name that was matched, otherwise NULL
#'     \item message: Which issues match, only if they do not give one certificate
#'   }
#'
#' @examples
#' \dontrun{
#' # Get certificate ID from open issues
#' result <- get_certificate_from_github_issue("codecheck.yml")
#' if (!is.null(result$certificate)) {
#'   cat("Found certificate:", result$certificate, "in issue", result$issue_number, "\n")
#' }
#'
#' # Search closed issues
#' result <- get_certificate_from_github_issue("codecheck.yml", state = "closed")
#'
#' # Pass metadata directly
#' metadata <- codecheck_metadata(".")
#' result <- get_certificate_from_github_issue(metadata)
#' }
#'
#' @author Daniel Nuest
#' @importFrom gh gh
#' @export
get_certificate_from_github_issue <- function(yml_file,
                                               repo = "codecheckers/register",
                                               state = "open",
                                               max_issues = 100) {

  # Load configuration
  if (is.character(yml_file) && file.exists(yml_file)) {
    config <- yaml::read_yaml(yml_file)
  } else if (inherits(yml_file, "list")) {
    config <- yml_file
  } else {
    stop("yml_file must be a path to a codecheck.yml file or a codecheck metadata list")
  }

  # Extract author names
  if (!assertthat::has_name(config, "paper") ||
      !assertthat::has_name(config$paper, "authors")) {
    stop("codecheck.yml must have paper.authors field")
  }

  authors <- config$paper$authors
  # an author without a name is passed over
  author_names <- as.character(unlist(lapply(authors, function(a) a$name)))

  # Split repo into owner and name
  repo_parts <- strsplit(repo, "/")[[1]]
  if (length(repo_parts) != 2) {
    stop("repo must be in format 'owner/repo'")
  }

  # Retrieve issues from GitHub
  issues <- gh::gh("GET /repos/:owner/:repo/issues",
                   owner = repo_parts[1],
                   repo = repo_parts[2],
                   state = state,
                   per_page = max_issues)

  # The endpoint lists pull requests too
  issues <- Filter(function(issue) is.null(issue$pull_request), issues)
  named <- lapply(issues, function(issue) {
    author_names[vapply(author_names, title_names_author, logical(1), title = issue$title)]
  })
  matching <- which(lengths(named) > 0)

  # The only issue of these authors, with one identifier. An issue without one
  # counts as well: it may be this check's, and the identifier in another
  # issue another check's. A range is of a group, and does not say which.
  if (length(matching) == 1) {
    issue <- issues[[matching]]
    certificate <- title_certificate_ids(issue$title)
    if (length(certificate) == 1) {
      return(list(
        certificate = certificate,
        issue_number = issue$number,
        issue_title = issue$title,
        matched_author = named[[matching]][1]
      ))
    }
  }

  no_match <- list(certificate = NULL, issue_number = NULL, issue_title = NULL,
                   matched_author = NULL)
  if (length(matching) > 0) {
    described <- vapply(issues[matching], function(issue) paste0("#", issue$number, " ", issue$title),
                        character(1))
    no_match$message <- paste("not exactly one issue with one identifier matches:",
                              paste(described, collapse = "; "))
  }
  no_match
}

#' Whether an issue title names an author, by the family name as a whole word
#'
#' The family name is what comes before a comma, or else the last part of the
#' name, without a suffix such as "Jr". If that is a single letter or an initial,
#' nothing matches: what is before it may be the family name ("Doe J.") or a
#' given name ("Jane D."), and given names match too many titles.
#' `split_person_name()` does not read suffixes and names of one part.
#'
#' @param author The name, as "Jane Doe", "J. Doe" or "Doe, Jane"
#' @keywords internal
#' @noRd
title_names_author <- function(author, title) {
  family <- trimws(sub(",.*$", "", author))
  if (!grepl(",", author)) {
    family <- sub("\\s+(jr|sr|ii|iii|iv)\\.?$", "", family, ignore.case = TRUE)
    family <- sub("^.*\\s", "", family)
  }
  if (nchar(family) < 2 || endsWith(family, ".")) {
    return(FALSE)
  }
  grepl(paste0("(*UCP)(?<![\\p{L}-])\\Q", family, "\\E(?![\\p{L}-])"), title,
        ignore.case = TRUE, perl = TRUE)
}

#' Set one top-level field of a `codecheck.yml` to a single value
#'
#' Edits the text instead of writing the parsed file back, which would lose the
#' YAML directive, the `---` marker (`CC-CFG-002`) and all comments.
#'
#' @param field Name of the field, added at the end when the file does not have it
#' @param value The value, a string that needs no quotes in YAML
#' @return Nothing; an error, and the file unchanged, when replacing the line
#'   would not set the field or would change anything else
#' @keywords internal
#' @noRd
set_codecheck_yml_field <- function(yml_file, field, value) {
  text <- rawToChar(readBin(yml_file, "raw", file.size(yml_file)))
  Encoding(text) <- "UTF-8"
  # keep the line endings and a byte order mark
  eol <- if (grepl("\r\n", text, fixed = TRUE)) "\r\n" else "\n"
  bom <- if (startsWith(text, "\ufeff")) "\ufeff" else ""
  lines <- strsplit(substring(text, nchar(bom) + 1), "\r?\n")[[1]]
  parse <- function(lines) yaml::yaml.load(paste0(lines, "\n", collapse = ""))

  expected <- parse(lines)
  expected[[field]] <- value

  line <- paste0(field, ": ", value)
  node <- grep(paste0("^[\"']?", field, "[\"']?\\s*:"), lines)
  if (length(node) == 0) {
    end <- match("...", lines, nomatch = length(lines) + 1)
    lines <- append(lines, line, after = end - 1)
  } else {
    node <- node[1]
    comment <- regmatches(lines[node], regexpr("\\s+#.*$", lines[node]))
    lines[node] <- paste0(line, comment)
    # the old value may go on below, indented or as a list, with blank lines
    below <- seq_along(lines) > node
    ends <- which(below & grepl("^[^ \t-]|^---", lines))
    value_lines <- which(below & grepl("^[ \t]+\\S|^- ", lines))
    value_lines <- value_lines[value_lines < min(ends, length(lines) + 1)]
    if (length(value_lines) > 0) {
      lines <- lines[-seq(node + 1, max(value_lines))]
    }
  }

  written <- tryCatch(parse(lines), error = function(e) NULL)
  if (!identical(written[names(expected)], expected)) {
    stop("could not set only the ", field, " in ", yml_file)
  }
  text <- enc2utf8(paste0(bom, paste0(lines, eol, collapse = "")))
  writeBin(charToRaw(text), yml_file)
}

#' The rules `validate_codecheck_yml()` enforces
#'
#' The structural MUSTs this function has always stopped on, as rule
#' identifiers. Kept explicit rather than "every error-severity rule" because
#' this function gates the register rendering: a rule added to the catalogue,
#' or hardened in a new specification version, must be adopted here on purpose
#' and not by surprise.
#'
#' @keywords internal
#' @noRd
VALIDATE_YML_RULES <- c(
  "CC-CFG-001", # yaml-parses, including the UTF-8 encoding
  "CC-CFG-002", # explicit-document
  "CC-CFG-004", # manifest-present
  "CC-CFG-005", # manifest-item-file
  "CC-CFG-008", # codechecker-present
  "CC-CFG-009", # codechecker-name
  "CC-CFG-019", # paper-author-name
  "CC-CFG-025", # certificate-present
  "CC-CFG-026", # certificate-id-format
  "CC-CFG-027", # reference-is-url
  "CC-MET-001"  # orcid-format
)

#' Validate a CODECHECK configuration
#'
#' Checks the `MUST`-contents of the configuration file specification, see
#' <https://codecheck.org.uk/spec/config/latest/>.
#'
#' The structural checks are the rules of the specification version the file
#' declares, run by [validate_codecheck_yml_rules()] - this function does not
#' implement them a second time. It stops at the first failure, as it always
#' has, whereas [validate_codecheck_yml_rules()] reports every rule.
#'
#' Which rules are enforced here is deliberately the set this function has
#' always enforced, see `VALIDATE_YML_RULES`: it gates the register rendering,
#' so widening it rejects certificates that are recorded and published today.
#' Use [validate_codecheck_yml_rules()] for the full picture of a file.
#'
#' @param configuration R object of class `list`, or a path to a file
#' @param spec_version Specification version to validate against, defaulting to
#'   the version the file declares, see [codecheck_spec_version()].
#' @return `TRUE` if the provided configuration is valid, otherwise the function stops with an error
#' @author Daniel Nuest
#' @importFrom rorcid check_dois
#' @importFrom httr http_error http_status GET
#' @seealso [validate_codecheck_yml_rules()] for all rules and their severities
#'
#' @export
validate_codecheck_yml <- function(configuration, spec_version = NULL) {
  # Only the gate's own rules run, so that validating every certificate in
  # register_check() makes no requests to ORCID, OpenAlex or the report DOI.
  results <- validate_codecheck_yml_rules(configuration,
                                          spec_version = spec_version,
                                          rules = VALIDATE_YML_RULES,
                                          stop_on_error = FALSE,
                                          quiet = TRUE)
  # Every rule in the set is a MUST as far as this gate is concerned, whatever
  # severity the declared specification version gives it: the register has
  # always required a certificate identifier, which 1.0 only advises.
  failed <- results[results$outcome %in% c("error", "warning", "info"), ]
  if (nrow(failed) > 0) {
    # One rule, so it is reported with what the rule says, not just its number.
    stop(rule_result_text(failed[1, ]), call. = FALSE)
  }

  codecheck_yml <- if (is.character(configuration) &&
                       file.exists(configuration)) {
    yaml::read_yaml(configuration)
  } else {
    configuration
  }

  assertthat::assert_that(length(codecheck_yml$report) <= 1,
                          msg = several_values(codecheck_yml$report, "report identifier"))

  # rule: CC-REP-001 report-doi-version-specific, CC-REP-002 report-doi-newest-version
  # the report MUST be a valid DOI
  assertthat::assert_that(codecheck_yml$report %in% rorcid::check_dois(codecheck_yml$report)$good,
                          msg = paste0(codecheck_yml$report, " is not a valid DOI"))

  # if the report is on Zenodo, it MUST be the version-specific DOI, not the concept DOI, see #36
  if (grepl("zenodo", codecheck_yml$report, ignore.case = TRUE)) {
    assertthat::assert_that(!is_zenodo_concept_doi(codecheck_yml$report),
                            msg = paste0(codecheck_yml$report,
                                         " is a Zenodo concept DOI, which always resolves to the ",
                                         "latest version (see https://zenodo.org/help/versioning). ",
                                         "Use the version-specific DOI for this report instead."))

    # ... and it MUST be the latest version of that record: metadata should
    # always point at the current version, and a newer version having since
    # been published means the checked metadata may no longer be accurate,
    # see #36. A new check against the current version is preferable for
    # transparency to accepting an outdated report DOI.
    assertthat::assert_that(is_zenodo_latest_version(codecheck_yml$report),
                            msg = paste0(codecheck_yml$report,
                                         " is not the latest version of its Zenodo record. ",
                                         "A newer version has since been published; either update ",
                                         "the report DOI to the latest version or check that version ",
                                         "instead, for transparency."))
  }

  # Check if the paper_link contains a valid URL. We only check that it starts with https?://
  url_regex <- "^https?://"
  assertthat::assert_that(grepl(url_regex, codecheck_yml$paper$reference),
                          msg = paste0(codecheck_yml$paper$reference, " is not a valid URL"))
  
  # if ORCID are used, they must be without URL prefix and valid form, actual checking requires login, see #11
  orcid_regex <- "^(\\d{4}\\-\\d{4}\\-\\d{4}\\-\\d{3}(\\d|X))$"
  if(is.list(codecheck_yml$paper$authors)) {
    for(a in codecheck_yml$paper$authors) {
      if(assertthat::has_name(a, "ORCID")) {
        assertthat::assert_that(grepl(pattern = orcid_regex, x = a$ORCID, perl = TRUE),
                                msg = paste0("ORCIDs must be well-formed and without URL prefix, ",
                                             "but the author's ORCID '", a$ORCID, "' is not"))
      }
    }
  }
  if(is.list(codecheck_yml$codechecker)) {
    for(a in codecheck_yml$codechecker) {
      if(assertthat::has_name(a, "ORCID")) {
        assertthat::assert_that(grepl(pattern = orcid_regex, x = a$ORCID, perl = TRUE),
                                msg = paste0("ORCIDs must be well-formed and without URL prefix, ",
                                             "but the checker's ORCID '", a$ORCID, "' is not"))
      }
    }
  }
  
  # the repository URL should exist
  if(assertthat::has_name(codecheck_yml, "repository")) {
    if(is.vector(codecheck_yml$repository)) {
      for(r in codecheck_yml$repository) {
        if(!is.null(r) && nchar(r) > 0) {
          response <- tryCatch(codecheck_GET(r), error = function(e) NULL)
          if(!is.null(response)) {
            assertthat::assert_that(httr::http_error(response) == FALSE,
                                    msg = paste0(r, " - URL returns error: ",
                                                 toString(httr::http_status(response)))
                                    )
          }
        }
      }
    } else {
      if(!is.null(codecheck_yml$repository) && nchar(codecheck_yml$repository) > 0) {
        response <- tryCatch(codecheck_GET(codecheck_yml$repository), error = function(e) NULL)
        if(!is.null(response)) {
          assertthat::assert_that(httr::http_error(response) == FALSE,
                                  msg = paste0(codecheck_yml$repository, " - URL returns error: ",
                                               toString(httr::http_status(response)))
          )
        }
      }
    }
  }
  
  return(TRUE)
}

#' Load venues configuration from CSV file
#'
#' Reads a venues.csv file and constructs the CONFIG$DICT_VENUE_NAMES dictionary
#' and stores full venue information including labels.
#'
#' @param venues_file Path to the venues.csv file. If NULL, defaults to
#'   "venues.csv" in the current working directory.
#' @return A data frame with the required columns name, longname, label, plus
#'   whatever optional metadata columns the file carries (e.g. logo_url,
#'   website_url, policy_url, publisher) - passed through unchanged for
#'   consumers like [compute_annual_stats()].
#' @author Daniel Nuest
#' @importFrom utils read.csv
#' @export
load_venues_config <- function(venues_file = NULL) {
  if (is.null(venues_file)) {
    venues_file <- "venues.csv"
  }

  if (!file.exists(venues_file)) {
    stop("Venues configuration file not found: ", venues_file,
         "\nPlease provide a valid path to venues.csv")
  }

  # Read the venues CSV
  venues_data <- read.csv(venues_file, stringsAsFactors = FALSE)

  # Validate required columns
  required_cols <- c("name", "longname", "label")
  missing_cols <- setdiff(required_cols, names(venues_data))
  if (length(missing_cols) > 0) {
    stop("Venues CSV missing required columns: ", paste(missing_cols, collapse = ", "))
  }

  # Construct the venue names dictionary
  venue_dict <- as.list(setNames(venues_data$longname, venues_data$name))

  # Store in CONFIG
  CONFIG$DICT_VENUE_NAMES <- venue_dict

  # Also store the full venue data including labels for later use
  CONFIG$VENUE_DATA <- venues_data

  cli::cli_alert_success("Loaded {nrow(venues_data)} venues from {.path {venues_file}}")

  return(venues_data)
}
