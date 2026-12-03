# Tests for the record of where a certificate PDF came from, and for
# downloading the PDF again when the report link changes (register#254)

library(codecheck)
source("mocks.R")

config_path <- system.file("extdata", "config.R", package = "codecheck")
source(config_path)

# Never against the user's real cache: get_cert_link() caches on disk
old_root <- R.cache::getCacheRootPath()
R.cache::setCacheRootPath(tempfile("codecheck_cache"))

# A minimal real PDF, so that checksums and page images are those of a file
make_pdf <- function(path, pages = 1, label = "certificate") {
  dir.create(dirname(path), recursive = TRUE, showWarnings = FALSE)
  grDevices::pdf(path, width = 2, height = 2)
  for (page in seq_len(pages)) {
    graphics::plot.new()
    graphics::text(0.5, 0.5, paste(label, page))
  }
  grDevices::dev.off()
  invisible(path)
}

# A codecheck_GET_retry() that "downloads" a given PDF to the requested file
serve_pdf <- function(pdf, status = 200L) {
  force(pdf)
  function(url, config = NULL, ...) {
    if (!is.null(config$output$path)) file.copy(pdf, config$output$path, overwrite = TRUE)
    mock_response(url, status)
  }
}

# --- a download records its source -----------------------------------------

certs <- tempfile("certs")
dir.create(certs)
CONFIG$CERTS_DIR[["cert"]] <- certs
served <- make_pdf(tempfile(fileext = ".pdf"), label = "3D Land Use Planning")

with_mocked_codecheck(
  list(get_cert_link = function(report, cert_id) "https://osf.io/download/4ky3s/",
       codecheck_GET_retry = serve_pdf(served)),
  suppressMessages(status <- codecheck:::download_cert_pdf(
    "https://doi.org/10.17605/OSF.IO/fxkws", "2025-010")))
expect_equal(status, 1)
cert_dir <- file.path(certs, "2025-010")
record <- codecheck:::read_cert_source(cert_dir)
expect_equal(record$report, "https://doi.org/10.17605/OSF.IO/fxkws")
expect_equal(record$download_url, "https://osf.io/download/4ky3s/")
expect_equal(record$md5, unname(tools::md5sum(served)))
expect_true(grepl("^\\d{4}-\\d{2}-\\d{2}T", record$retrieved))
expect_true(setequal(list.files(cert_dir), c("cert-source.json", "cert.pdf")))

# A failed download leaves PDF and record as they were
before <- readLines(codecheck:::cert_source_path(cert_dir))
with_mocked_codecheck(
  list(get_cert_link = function(report, cert_id) "https://zenodo.org/f/cert.pdf",
       codecheck_GET_retry = function(url, ...) mock_response(url, 503L)),
  expect_warning(status <- codecheck:::download_cert_pdf(
    "https://doi.org/10.5281/zenodo.1", "2025-010"), "Unsuccessful"))
expect_equal(status, 0)
expect_equal(readLines(codecheck:::cert_source_path(cert_dir)), before)

# A download that is not a PDF, such as an HTML page with status 200, is refused
html <- tempfile(fileext = ".html")
writeLines("<html><body>Sign in</body></html>", html)
with_mocked_codecheck(
  list(get_cert_link = function(report, cert_id) "https://osf.io/download/xxxxx/",
       codecheck_GET_retry = serve_pdf(html)),
  expect_warning(status <- codecheck:::download_cert_pdf(
    "https://doi.org/10.17605/OSF.IO/xxxxx", "2025-010"), "not a PDF"))
expect_equal(status, 0)
expect_equal(readLines(codecheck:::cert_source_path(cert_dir)), before)
expect_true(codecheck:::is_pdf_file(file.path(cert_dir, "cert.pdf")))
expect_false(codecheck:::is_pdf_file(html))
expect_false(codecheck:::is_pdf_file(file.path(cert_dir, "missing.pdf")))

# --- when to download ------------------------------------------------------

reason <- codecheck:::cert_pdf_download_reason
expect_null(reason(cert_dir, "https://doi.org/10.17605/OSF.IO/fxkws"))
expect_null(reason(cert_dir, "https://doi.org/10.17605/osf.io/FXKWS"),
            info = "the same DOI written differently is the same report")
expect_null(reason(cert_dir, " 10.17605/OSF.IO/fxkws"),
            info = "with or without the resolver")
expect_equal(reason(cert_dir, "https://doi.org/10.17605/OSF.IO/gv2z4"),
             "report changed from https://doi.org/10.17605/OSF.IO/fxkws to https://doi.org/10.17605/OSF.IO/gv2z4")
expect_equal(reason(file.path(certs, "2099-001"), "https://doi.org/10.5281/zenodo.1"),
             "no certificate PDF yet")
expect_null(reason(cert_dir, ""), info = "no report to compare with keeps the PDF")

# A PDF from before the records is kept, see register_audit_cert_pdfs()
legacy_dir <- file.path(certs, "2025-009")
make_pdf(file.path(legacy_dir, "cert.pdf"))
expect_null(reason(legacy_dir, "https://doi.org/10.17605/OSF.IO/gv2z4"))

# An unreadable record counts as none
writeLines("{ not json", codecheck:::cert_source_path(legacy_dir))
expect_null(codecheck:::read_cert_source(legacy_dir))
expect_null(reason(legacy_dir, "https://doi.org/10.17605/OSF.IO/gv2z4"))
unlink(codecheck:::cert_source_path(legacy_dir))

# --- ensure_cert_pdf: download when needed, keep the PDF when that fails ---

ensure <- function(report, force = FALSE, get = serve_pdf(served)) {
  with_mocked_codecheck(
    list(get_cert_link = function(report, cert_id) paste0("https://osf.io/download/", basename(report)),
         codecheck_GET_retry = get),
    suppressWarnings(suppressMessages(codecheck:::ensure_cert_pdf("2025-010", report, force))))
}
current <- ensure("https://doi.org/10.17605/osf.io/FXKWS")
expect_equal(current[c("status", "downloaded")], list(status = 1, downloaded = FALSE))
expect_null(current$conversion)

forced <- ensure("https://doi.org/10.17605/OSF.IO/fxkws", force = TRUE)
expect_true(forced$downloaded)
expect_true(forced$conversion$success)
expect_equal(basename(codecheck:::cert_page_images(cert_dir)), "cert_1.png")

# A changed report whose download fails keeps the PDF and its record
outage <- ensure("https://doi.org/10.17605/OSF.IO/gv2z4",
                 get = function(url, ...) mock_response(url, 503L))
expect_equal(outage[c("status", "downloaded")], list(status = 1, downloaded = TRUE))
expect_null(outage$conversion)
expect_equal(codecheck:::read_cert_source(cert_dir)$report, "https://doi.org/10.17605/OSF.IO/fxkws")

# ... and once it succeeds, the record names the new report
changed <- ensure("https://doi.org/10.17605/OSF.IO/gv2z4")
expect_true(changed$downloaded)
expect_equal(codecheck:::read_cert_source(cert_dir)$report, "https://doi.org/10.17605/OSF.IO/gv2z4")
expect_equal(codecheck:::read_cert_source(cert_dir)$download_url, "https://osf.io/download/gv2z4")

# A refresh request downloads again under the same report and is then cleared
codecheck:::request_cert_pdf_refresh(cert_dir)
expect_true(codecheck:::read_cert_source(cert_dir)$refresh)
refreshed <- ensure("https://doi.org/10.17605/OSF.IO/gv2z4")
expect_true(refreshed$downloaded)
expect_null(codecheck:::read_cert_source(cert_dir)$refresh)
expect_null(codecheck:::request_cert_pdf_refresh(file.path(certs, "2099-003")),
            info = "nothing to refresh without a PDF")

# Without a PDF, a failed download leaves nothing to show
missing <- with_mocked_codecheck(
  list(get_cert_link = function(report, cert_id) NULL),
  suppressWarnings(codecheck:::ensure_cert_pdf("2099-002", "https://doi.org/10.5281/zenodo.2")))
expect_equal(missing$status, 0)

# --- page images of a previous PDF are removed -----------------------------

images_dir <- file.path(certs, "2025-011")
make_pdf(file.path(images_dir, "cert.pdf"), pages = 1)
for (page in 1:3) writeLines("old page", file.path(images_dir, paste0("cert_", page, ".png")))
writeLines("not a page image", file.path(images_dir, "cert_logo.png"))
conversion <- codecheck:::convert_cert_pdf_to_png("2025-011")
expect_true(conversion$success)
expect_true(setequal(list.files(images_dir, pattern = "\\.png$"), c("cert_1.png", "cert_logo.png")))
expect_false(identical(readLines(file.path(images_dir, "cert_1.png"), warn = FALSE), "old page"))

# --- the audit -------------------------------------------------------------

audit_certs <- tempfile("audit_certs")
same <- make_pdf(file.path(audit_certs, "2025-009", "cert.pdf"), label = "Mobility Vitality")
make_pdf(file.path(audit_certs, "2025-010", "cert.pdf"), label = "Mobility Vitality")
make_pdf(file.path(audit_certs, "2025-012", "cert.pdf"))
codecheck:::write_cert_source(file.path(audit_certs, "2025-012"), "https://doi.org/10.5281/zenodo.3", "u")
register <- data.frame(
  Certificate = c("2025-009", "2025-010", "2025-011", "2025-012", "2025-013"),
  Repository = c("osf::gv2z4", "osf::fxkws", "osf::GT5BW", "osf::956a8", "osf::BGY83"),
  Type = "conference", Venue = "AGILEGIS", Issue = 147, stringsAsFactors = FALSE)
make_pdf(file.path(audit_certs, "2025-013", "cert.pdf"))
reports <- c("osf::gv2z4" = "https://doi.org/10.17605/OSF.IO/gv2z4",
             "osf::fxkws" = "https://doi.org/10.17605/OSF.IO/fxkws",
             "osf::BGY83" = "https://doi.org/10.17605/OSF.IO/BGY83")

audit <- with_mocked_codecheck(
  list(get_codecheck_yml = function(x) list(report = reports[[x]]),
       get_cert_link = function(report, cert_id) paste0("https://osf.io/download/", basename(report)),
       codecheck_GET_retry = function(url, config = NULL, ...) {
         if (grepl("BGY83", url)) return(mock_response(url, 503L))
         serve_pdf(if (grepl("gv2z4", url)) same else served)(url, config)
       }),
  suppressWarnings(suppressMessages(
    register_audit_cert_pdfs(register = register, certs_dir = audit_certs, config = config_path))))

expect_equal(audit$certificate, register$Certificate)
expect_equal(audit$status, c("recorded", "differs", "skipped", "skipped", "failed"))
expect_equal(codecheck:::read_cert_source(file.path(audit_certs, "2025-009"))$download_url,
             "https://osf.io/download/gv2z4")
expect_equal(codecheck:::read_cert_source(file.path(audit_certs, "2025-009"))$md5,
             unname(tools::md5sum(same)))
expect_null(codecheck:::read_cert_source(file.path(audit_certs, "2025-010")),
            info = "a PDF that differs gets no record")
expect_equal(unname(tools::md5sum(file.path(audit_certs, "2025-010", "cert.pdf"))),
             unname(tools::md5sum(same)), info = "and is left as it is")
expect_null(codecheck:::read_cert_source(file.path(audit_certs, "2025-013")))
expect_true(setequal(list.files(file.path(audit_certs, "2025-009")), c("cert-source.json", "cert.pdf")),
             info = "the audit downloads elsewhere and leaves no page images")

empty <- register_audit_cert_pdfs(character(0), register = register, certs_dir = audit_certs,
                                  config = config_path)
expect_equal(nrow(empty), 0)
expect_equal(names(empty), c("certificate", "report", "status"))

expect_error(register_audit_cert_pdfs("2099-001", register = register, certs_dir = audit_certs,
                                      config = config_path),
             pattern = "Not in the register: 2099-001")

R.cache::setCacheRootPath(old_root)
