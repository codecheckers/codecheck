#' @importFrom stats median setNames
#' @keywords internal
"_PACKAGE"

#' Custom HTTP GET with proper User-Agent header and a bounded timeout
#'
#' Wraps \code{httr::GET()} with a descriptive User-Agent to avoid being
#' blocked by services like Figshare that reject default libcurl requests,
#' especially from CI runner IPs (e.g., GitHub Actions).
#'
#' Also bounds the request to \code{timeout_seconds}: plain \code{httr::GET()}
#' has no timeout at all, so a server that accepts the connection but never
#' answers (rather than erroring or rate-limiting, which
#' \code{codecheck_GET_retry()} already handles) hangs the request - and with
#' it, the whole single-threaded render - indefinitely. A render touches many
#' certificates across several external APIs in one run, so any one of them
#' having a bad moment stalls everything after it with no log output to say
#' why. Bounding it here means the caller gets an error back to handle
#' (`codecheck_GET_retry()` retries it; a bare `codecheck_GET()` caller sees a
#' `try`/`tryCatch`-able failure) instead of a silent, unrecoverable hang.
#'
#' @param url The URL to request
#' @param ... Additional arguments passed to \code{httr::GET()} - a caller's
#'   own \code{httr::timeout()} here overrides the default.
#' @param timeout_seconds Maximum time for the whole request/response cycle.
#' @param record_outage Whether a server error, a rate limit or a failed
#'   connection is noted as an outage, see [note_outage()];
#'   \code{codecheck_GET_retry()} notes only the outcome of its attempts.
#' @return An \code{httr} response object
codecheck_GET <- function(url, ..., timeout_seconds = 30, record_outage = TRUE) {
  ua <- paste0("codecheck/", utils::packageVersion("codecheck"),
               " (https://codecheck.org.uk; mailto:daniel.nuest@tu-dresden.de)")
  response <- tryCatch(
    httr::GET(url,
      httr::user_agent(ua),
      httr::timeout(timeout_seconds),
      ...
    ),
    error = function(e) {
      if (record_outage && is_core_service(url) && is_outage_error(e)) {
        note_outage(paste(url, "-", conditionMessage(e)))
      }
      stop(e)
    })
  if (record_outage && is_core_service(url) && is_outage_status(httr::status_code(response))) {
    note_outage(paste(url, "- HTTP", httr::status_code(response)))
  }
  response
}

#' Whether an HTTP status says the service is unavailable for now
#'
#' A server error or a rate limit, as opposed to an answer: a 404 or a 400 will
#' be the same next time. See [record_lookup_failure()].
#'
#' @param status an HTTP status code
#' @return `TRUE` for 429 and 5xx
#' @keywords internal
is_outage_status <- function(status) {
  isTRUE(status == 429 || status >= 500)
}

#' How often a request is tried before it counts as failed
#'
#' The default of 4 attempts, with a wait that doubles between them, is kept
#' for the requests of \code{\link{codecheck_GET_retry}} and of the OSF requests
#' that fetch a codecheck.yml. Set \code{options(codecheck.max_attempts = 2)} to
#' give a service that is down less time, or a larger number to wait longer for
#' one. A render checks the option when it starts.
#'
#' @return the number of attempts, at least 1
#' @keywords internal
codecheck_max_attempts <- function() {
  value <- getOption("codecheck.max_attempts", 4L)
  attempts <- suppressWarnings(as.numeric(value))
  if (length(attempts) != 1 || is.na(attempts) || attempts < 1 || attempts != floor(attempts)) {
    stop("options(codecheck.max_attempts) must be a whole number of at least 1", call. = FALSE)
  }
  as.integer(attempts)
}

#' Custom HTTP GET that retries transient failures
#'
#' Wraps \code{codecheck_GET()} and retries when the server rate limits the
#' request (HTTP 429) or reports a server error, honouring a Retry-After
#' header when one is sent. A whole register render makes thousands of
#' requests to the same few APIs, so without backing off a short burst of 429
#' responses turns into missing metadata in the rendered register.
#'
#' Waiting only helps for a short burst. OpenAlex, for example, enforces a
#' daily quota and answers with a Retry-After of several hours once it is used
#' up, and no render can wait that long. When the required wait is longer than
#' `max_wait` the response is returned as it is, so the caller can report the
#' lookup as failed and the next render retries it.
#'
#' @param url The URL to request
#' @param ... Additional arguments passed to \code{codecheck_GET()}
#' @param max_attempts Maximum number of attempts, including the first one,
#'   see \code{\link{codecheck_max_attempts}}
#' @param max_wait Longest wait between attempts, in seconds
#' @return An \code{httr} response object, or NULL if every attempt errored
codecheck_GET_retry <- function(url, ..., max_attempts = codecheck_max_attempts(), max_wait = 60) {
  response <- NULL
  wait <- 1

  # only the outcome is noted, not an attempt that a later one makes good, see
  # note_outage()
  # of the services the register depends on, see is_core_service()
  outage <- function(detail) {
    if (is_core_service(url)) {
      note_outage(paste(url, "-", detail, "after", attempt, if (attempt == 1) "attempt" else "attempts"))
    }
  }
  error <- NULL
  attempt <- 0

  for (attempt in seq_len(max_attempts)) {
    response <- tryCatch(codecheck_GET(url, ..., record_outage = FALSE),
                         error = function(e) { error <<- e; NULL })

    if (!is.null(response)) {
      status <- httr::status_code(response)
      if (!is_outage_status(status)) {
        return(response)
      }

      # servers may tell us how long to wait, that beats guessing
      retry_after <- suppressWarnings(
        as.numeric(httr::headers(response)[["retry-after"]]))
      if (length(retry_after) == 1 && !is.na(retry_after) && retry_after > 0) {
        wait <- retry_after
      }

      # the quota is exhausted rather than the requests being too fast
      if (wait > max_wait) {
        outage(paste("HTTP", status, "with a wait of", wait, "seconds"))
        return(response)
      }
    }

    if (attempt < max_attempts) {
      Sys.sleep(min(wait, max_wait))
      wait <- wait * 2
    }
  }

  if (!is.null(response)) {
    outage(paste("HTTP", httr::status_code(response)))
  } else if (is.null(error) || is_outage_error(error)) {
    # a malformed URL or a host that does not resolve is an answer
    outage(if (is.null(error)) "no response" else conditionMessage(error))
  }
  return(response)
}

# Declare global variables used in NSE (non-standard evaluation)
# to avoid R CMD check NOTEs about "no visible binding for global variable"
utils::globalVariables(c(
  # Column names used in data.frame/dplyr operations
  "Certificate",
  "Certificate ID",
  "Check date",
  "codechecker_name",
  "venue_label",
  # Columns of the organisation/person/work tables
  "checks_per_type",
  "no_checks",
  "no_persons",
  "no_works",
  "Organisation",
  "Person",
  "Role",
  "title_cell",
  "Title",
  "Work"
))
