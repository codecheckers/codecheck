# The outside sources of the information on the register pages: the licensing
# page that lists them, the link to it, and the licence of a paper as Crossref
# and OpenAlex report it (codecheckers/register#225).

#' The relative link from a page to the licensing page
#'
#' @param output_dir The directory of the page below "docs", e.g.
#'   "docs/certs/2024-001"
#' @return A relative link such as "../../licensing/index.html"
#' @keywords internal
#' @noRd
licensing_href <- function(output_dir) {
  paste0(strrep("../", docs_depth(output_dir)), "licensing/index.html")
}

#' The public URL of the licensing page
#' @keywords internal
#' @noRd
licensing_url <- function() {
  # CONFIG only exists inside register_render(), and generate_404_page() can
  # be called on its own
  register <- if (exists("CONFIG")) {
    CONFIG$HYPERLINKS[["register"]]
  } else {
    "https://codecheck.org.uk/register/"
  }
  paste0(register, "licensing/")
}

#' The page about an entity in the JSON-LD, pointing to the licensing page
#'
#' Said about the register's page, not about the entity itself: the licensing
#' information does not apply to e.g. the paper or the person described.
#'
#' @param url The URL of the register page
#' @return The `mainEntityOfPage` of the entity
#' @keywords internal
#' @noRd
licensed_web_page <- function(url) {
  list(`@type` = "WebPage", url = url, usageInfo = licensing_url())
}

#' The relative link from a certificate page to the licensing page
#'
#' Certificate pages are `docs/certs/<certificate>/`; only the depth counts.
#' @keywords internal
#' @noRd
cert_licensing_href <- function() {
  licensing_href("docs/certs/certificate")
}

#' The footer of a page that is a plain HTML template
#'
#' @param licensing_href The link to the licensing page, see `licensing_href()`
#' @keywords internal
#' @noRd
render_footer_html <- function(licensing_href) {
  # CONFIG only exists inside register_render(); standalone, build the metadata
  build_metadata <- if (exists("CONFIG") && exists("BUILD_METADATA", envir = CONFIG) &&
                        !is.null(CONFIG$BUILD_METADATA)) {
    CONFIG$BUILD_METADATA
  } else {
    get_build_metadata()
  }
  whisker::whisker.render(template_text("general/footer.html"), list(
    build_info = generate_footer_build_info(build_metadata),
    licensing_href = licensing_href))
}

#' An entry of `CONFIG$DATA_SOURCES`
#'
#' @param source_id The name of the entry; the source names stored with looked up
#'   values, such as "CrossRef", work too
#' @return The entry, with its name as `id`; an unknown source is an error
#' @keywords internal
#' @noRd
data_source <- function(source_id) {
  id <- tolower(source_id)
  source <- CONFIG$DATA_SOURCES[[id]]
  if (is.null(source)) stop("Unknown data source: ", source_id)
  c(list(id = id), source)
}

#' The scales icon linking to a source on the licensing page
#'
#' @param source_id The source, see `data_source()`
#' @param licensing_href The link to the licensing page, see `licensing_href()`
#' @return The HTML of the link
#' @keywords internal
#' @noRd
license_link_html <- function(source_id, licensing_href) {
  source <- data_source(source_id)
  whisker::whisker.render(template_text("general/license_link.html"), list(
    licensing_href = licensing_href, source_id = source$id, source_name = source$name))
}

#' The open licence of a paper as Crossref reports it
#'
#' Only Creative Commons licences and dedications are taken: Crossref's other
#' entries are mostly text and data mining or publisher terms, which say nothing
#' about reusing the abstract. Only an entry for the published version, or for
#' no particular version, counts: the licence of an accepted manuscript, often
#' under an embargo, is not that of the paper, nor is a licence that has not
#' started yet.
#'
#' @param message The `message` of a Crossref works response
#' @return A list with `name` and `url`, or NULL
#' @keywords internal
#' @noRd
crossref_license <- function(message) {
  pattern <- paste0(
    "^https?://(?:www\\.)?creativecommons\\.org/(?:licenses/(by(?:-nc)?(?:-sa|-nd)?)|publicdomain/(zero|mark))",
    "/([0-9]\\.[0-9])(?:/(?!legalcode|deed)([a-z]+))?(?:/(?:legalcode|deed[^/]*))?/?$")
  for (entry in message$license) {
    if (!(entry$`content-version` %||% "unspecified") %in% c("vor", "unspecified")) next
    start <- entry$start$`date-time`
    if (!is.null(start) && isTRUE(as.Date(substr(start, 1, 10)) > Sys.Date())) next
    parts <- regmatches(entry$URL %||% "", regexec(pattern, entry$URL %||% "", perl = TRUE))[[1]]
    if (length(parts) == 0) next
    kind <- switch(parts[3], zero = "CC0", mark = "Public Domain Mark",
                   paste("CC", toupper(parts[2])))
    # a country or IGO port is part of the licence's name
    name <- trimws(paste(kind, parts[4], toupper(parts[5])))
    return(list(name = name, url = sub("^http:", "https:", entry$URL)))
  }
  NULL
}

#' The open licence of a paper as OpenAlex reports it
#'
#' Only the licence of the primary location, the published version, is taken: a
#' repository copy may be under another one. OpenAlex names no version.
#'
#' @param work A parsed OpenAlex work
#' @param paper_reference The paper's reference: the record of another work,
#'   such as the published version OpenAlex merged a preprint into, says nothing
#'   about its licence, see [openalex_record_is_work()]
#' @return A list with `name` and `url`, or NULL
#' @keywords internal
#' @noRd
openalex_license <- function(work, paper_reference = NULL) {
  if (!is.null(work) && !is.null(paper_reference) &&
      !openalex_record_is_work(work$doi %||% NA_character_, paper_reference)) {
    return(NULL)
  }
  slug <- work$primary_location$license
  if (is.null(slug) || !grepl("^(cc0|cc-by(-nc)?(-sa|-nd)?|public-domain)$", slug)) {
    return(NULL)
  }
  name <- switch(slug,
    cc0 = "CC0",
    `public-domain` = "Public domain",
    paste("CC", toupper(sub("^cc-", "", slug))))
  list(name = name, url = work$primary_location$license_id %||%
         paste0("https://openalex.org/licenses/", slug))
}

#' Generate the licensing page of the register
#'
#' Lists the register's own licences and every source in
#' `CONFIG$DATA_SOURCES`, each under an anchor named after it. Must run while
#' `CONFIG` is loaded, i.e. within [register_render()].
#'
#' @param output_dir The register's "docs" folder (default: "docs"). The page
#'   links to the libraries in its `libs/`, which a full HTML render creates,
#'   and finds them by the folder's name.
#' @return Invisibly returns the path of the page
#' @export
create_licensing_page <- function(output_dir = "docs") {
  sources <- lapply(names(CONFIG$DATA_SOURCES), function(id) {
    source <- data_source(id)
    c(source, list(has_license = nzchar(source$license), has_note = nzchar(source$note)))
  })

  content_html <- whisker::whisker.render(template_text("general/licensing_content.html"), list(
    license_register = CONFIG$LICENSE_REGISTER,
    license_certificate = CONFIG$LICENSE_CERT,
    sources = sources))

  # a raw block, so Pandoc passes the HTML through as it is
  page_path <- render_content_page(
    output_dir = file.path(output_dir, "licensing"),
    page_id = "licensing",
    title = "Licensing and data sources",
    description = "The licences of the CODECHECK Register and of the data sources it uses.",
    content_html = paste0("```{=html}\n", content_html, "\n```"))

  cli::cli_alert_success("Generated the licensing page {.path {page_path}}")
  invisible(page_path)
}
