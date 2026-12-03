# Where a certificate PDF came from
#
# A certificate's PDF is downloaded once, from the record its codecheck.yml
# names as `report`, and kept in docs/certs/<ID>/ from then on. Without a note
# of which record that was, a corrected `report` never reached the register:
# 2025-010 showed 2025-009's certificate for over a year after its codecheck.yml
# was fixed (register#254). So every download leaves a small record next to the
# PDF, and a render compares it with the `report` the codecheck.yml names today.
#
# The record lives in docs/, not in the R.cache, because it describes a file
# that is committed there: it travels with the PDF into CI and survives a
# cleared cache.

#' Path of the record of where a certificate PDF came from
#'
#' @param cert_dir the certificate's directory, e.g. `docs/certs/2025-010`
#' @return The path of `cert-source.json` in `cert_dir`.
#' @keywords internal
cert_source_path <- function(cert_dir) {
  file.path(cert_dir, "cert-source.json")
}

#' Record where a certificate PDF came from
#'
#' @param cert_dir the certificate's directory, holding `cert.pdf`
#' @param report_link the `report` of the certificate's `codecheck.yml`
#' @param download_url the URL the PDF was downloaded from
#' @return The path of the record, invisibly.
#' @keywords internal
write_cert_source <- function(cert_dir, report_link, download_url) {
  path <- cert_source_path(cert_dir)
  record <- list(
    report = report_link,
    download_url = download_url,
    md5 = unname(tools::md5sum(file.path(cert_dir, "cert.pdf"))),
    retrieved = format(Sys.time(), "%Y-%m-%dT%H:%M:%SZ", tz = "UTC")
  )
  jsonlite::write_json(record, path, auto_unbox = TRUE, pretty = TRUE)
  invisible(path)
}

#' Read the record of where a certificate PDF came from
#'
#' @inheritParams write_cert_source
#' @return The record as a list, or `NULL` when there is none or it cannot be read.
#' @keywords internal
read_cert_source <- function(cert_dir) {
  path <- cert_source_path(cert_dir)
  if (!file.exists(path)) return(NULL)
  tryCatch(jsonlite::read_json(path), error = function(e) NULL)
}

#' The page images of a certificate PDF in a certificate's directory
#'
#' @param cert_dir the certificate's directory
#' @return The paths of its `cert_<page>.png` files.
#' @keywords internal
cert_page_images <- function(cert_dir) {
  list.files(cert_dir, pattern = "^cert_[0-9]+\\.png$", full.names = TRUE)
}

#' Have the next render download a certificate PDF again
#'
#' Marks the record of the PDF's source instead of deleting the PDF, so the PDF
#' stays on its page if that download fails.
#'
#' @param cert_dir the certificate's directory
#' @return The path of the record, invisibly, or `NULL` if there is no PDF.
#' @keywords internal
request_cert_pdf_refresh <- function(cert_dir) {
  if (!file.exists(file.path(cert_dir, "cert.pdf"))) return(invisible(NULL))
  record <- read_cert_source(cert_dir) %||% list()
  record$refresh <- TRUE
  path <- cert_source_path(cert_dir)
  jsonlite::write_json(record, path, auto_unbox = TRUE, pretty = TRUE)
  invisible(path)
}

#' Why a certificate PDF has to be downloaded, if it does
#'
#' A PDF is downloaded when there is none yet, or when the `report` it was
#' downloaded from differs from the one the certificate's `codecheck.yml` names
#' now. A PDF without a record of its source is kept: it predates the records,
#' and [register_audit_cert_pdfs()] is the way to check it and write one.
#'
#' @param cert_dir the certificate's directory
#' @param report_link the `report` of the certificate's `codecheck.yml`
#' @return `NULL` if the PDF in `cert_dir` is current, otherwise a sentence
#'   saying why it has to be downloaded.
#' @keywords internal
cert_pdf_download_reason <- function(cert_dir, report_link) {
  if (!file.exists(file.path(cert_dir, "cert.pdf"))) {
    return("no certificate PDF yet")
  }
  source <- read_cert_source(cert_dir)
  if (isTRUE(source$refresh)) {
    return("refresh requested by register_clear_cache()")
  }
  if (is.null(source) || !is_nonempty_string(report_link)) {
    return(NULL)
  }
  # DOIs are case-insensitive and written with or without a resolver, so
  # https://doi.org/10.17605/OSF.IO/fxkws and 10.17605/osf.io/FXKWS are one report
  if (!identical(normalize_doi(source$report %||% ""), normalize_doi(report_link))) {
    return(paste0("report changed from ", source$report, " to ", report_link))
  }
  NULL
}

#' Make sure a certificate has a current PDF and page images
#'
#' Downloads the certificate PDF when [cert_pdf_download_reason()] says so, or
#' always with `force_download`, and converts it to page images. A download
#' that fails leaves the PDF that was there untouched (see
#' [download_cert_pdf()]), and showing it is better than showing none while an
#' archive is down; its source record is unchanged too, so the next render
#' tries again.
#'
#' @param cert_id the certificate identifier
#' @param report_link the `report` of the certificate's `codecheck.yml`
#' @param force_download download even when the PDF is current
#' @return A list with `status` (1 if there is a PDF to show, else 0),
#'   `downloaded` (whether a download was attempted) and `conversion` (the
#'   result of [convert_cert_pdf_to_png()] for a new PDF, else `NULL`).
#' @keywords internal
ensure_cert_pdf <- function(cert_id, report_link, force_download = FALSE) {
  cert_dir <- file.path(CONFIG$CERTS_DIR[["cert"]], cert_id)
  reason <- cert_pdf_download_reason(cert_dir, report_link)
  if (is.null(reason) && !force_download) {
    return(list(status = 1, downloaded = FALSE, conversion = NULL))
  }
  had_pdf <- file.exists(file.path(cert_dir, "cert.pdf"))
  if (!is.null(reason) && had_pdf) {
    cli::cli_alert_info("{cert_id} | Downloading the certificate again: {reason}")
  }

  status <- tryCatch(download_cert_pdf(report_link, cert_id, cert_dir),
                     error = function(e) {
                       cli::cli_alert_warning("{cert_id} | Error downloading PDF: {conditionMessage(e)}")
                       0
                     })
  conversion <- if (status == 1) convert_cert_pdf_to_png(cert_id) else NULL
  if (status != 1 && had_pdf) {
    cli::cli_alert_warning("{cert_id} | Download failed, keeping the existing certificate PDF")
    status <- 1
  }
  list(status = status, downloaded = TRUE, conversion = conversion)
}

#' Check the certificate PDFs in the register against their source
#'
#' A one-off check for a local working copy of the register, not part of a
#' render: it downloads the certificate of every selected certificate again
#' from the `report` its `codecheck.yml` names and compares it with the PDF in
#' `docs/certs/<ID>/`. Where they are the same file, it writes the record of the
#' PDF's source (`cert-source.json`) that later renders compare the `report`
#' with. Where they differ, it changes nothing and lists the certificate, so the
#' PDF can be looked at and replaced with [register_render_cert()].
#'
#' Certificates without a PDF, and those that already have a record, are
#' skipped.
#'
#' @param certificates certificate identifiers to check; `NULL` for all in the register
#' @param register a `data.frame` of the register, or the path of the register CSV file
#' @param certs_dir the directory of the rendered certificates
#' @param config configuration files to source, see [register_render()]
#' @return A `data.frame` with one row per checked certificate and the columns
#'   `certificate`, `report` and `status`: `"recorded"` (same file, record
#'   written), `"differs"` (the PDF is not what the report holds now),
#'   `"failed"` (no download) or `"skipped"`.
#'
#' @author Daniel Nuest
#' @export
register_audit_cert_pdfs <- function(certificates = NULL,
                                     register = "register.csv",
                                     certs_dir = "docs/certs",
                                     config = system.file("extdata", "config.R", package = "codecheck")) {
  register <- register_with_certificates(register, certificates)
  if (is.null(certificates)) certificates <- register$Certificate
  for (file in config) source(file)

  check_one <- function(cert) {
    cert_dir <- file.path(certs_dir, cert)
    result <- function(report, status) {
      data.frame(certificate = cert, report = report, status = status,
                 stringsAsFactors = FALSE)
    }
    if (!file.exists(file.path(cert_dir, "cert.pdf")) || !is.null(read_cert_source(cert_dir))) {
      return(result(NA_character_, "skipped"))
    }
    repository <- register$Repository[register$Certificate == cert][1]
    report <- tryCatch(get_codecheck_yml(repository)$report, error = function(e) NULL)
    if (!is_nonempty_string(report)) {
      cli::cli_alert_warning("{cert} | no report in codecheck.yml of {repository}")
      return(result(NA_character_, "failed"))
    }

    fresh_dir <- tempfile(paste0("audit-", cert))
    on.exit(unlink(fresh_dir, recursive = TRUE), add = TRUE)
    status <- tryCatch(download_cert_pdf(report, cert, cert_dir = fresh_dir),
                       error = function(e) 0)
    if (status != 1) {
      cli::cli_alert_warning("{cert} | could not download the certificate from {report}")
      return(result(report, "failed"))
    }

    # The download into fresh_dir wrote the record this PDF needs, checksum included
    if (identical(read_cert_source(fresh_dir)$md5,
                  unname(tools::md5sum(file.path(cert_dir, "cert.pdf"))))) {
      file.copy(cert_source_path(fresh_dir), cert_source_path(cert_dir))
      return(result(report, "recorded"))
    }
    cli::cli_alert_danger("{cert} | the PDF differs from the certificate at {report}")
    result(report, "differs")
  }

  results <- do.call(rbind, c(
    list(data.frame(certificate = character(), report = character(), status = character(),
                    stringsAsFactors = FALSE)),
    lapply(certificates, check_one)))
  counts <- table(factor(results$status, levels = c("recorded", "differs", "failed", "skipped")))
  cli::cli_alert_info(paste0("{counts[['recorded']]} recorded, {counts[['differs']]} differ, ",
                             "{counts[['failed']]} failed, {counts[['skipped']]} skipped"))
  results
}
