#' Replaces a placeholder in Markdown content with a hyperlink to the repository, based on the repository type (e.g., GitHub, OSF, GitLab). 
#'
#' @param md_content A character string containing Markdown content with a placeholder for the repository link.
#' @param repo_link A character string containing the repository URL to be converted into a hyperlink.
#' @return The modified markdown content.
add_repository_hyperlink <- function(md_content, repo_link) {
  
  spec <- parse_repository_spec(repo_link)
  if (!any(is.na(spec))) {
    urrl <- "#"

    switch(spec["type"],
      "github" = {
        repo_link <- paste0(CONFIG$HYPERLINKS[["github"]], spec[["repo"]])
        paste0("[", spec[["repo"]], "](", repo_link, ")")
      },
      "osf" = {
        repo_link <- paste0(CONFIG$HYPERLINKS[["osf"]], spec[["repo"]])
        paste0("[", spec[["repo"]], "](", repo_link, ")")
      },
      "gitlab" = {
        repo_link <- paste0(CONFIG$HYPERLINKS[["gitlab"]], spec[["repo"]])
        paste0("[", spec[["repo"]], "](", repo_link, ")")
      },
      "zenodo" = {
        repo_link <- paste0(CONFIG$HYPERLINKS[["zenodo"]], spec[["repo"]])
        paste0("[", spec[["repo"]], "](", repo_link, ")")
      },

      # Type is none of the above
      {
        repo_link
      }
    )
  } else {
    repository
  }

  md_content <- gsub("\\$codecheck_repo\\$", repo_link, md_content)

  return(md_content)
}

#' Retrieves the abstract of a research paper from CrossRef or OpenAlex.
#'
#' This function attempts to retrieve a paper's abstract from Crossref first.
#' If Crossref has none it then asks OpenAlex.
#'
#' @param register_repo URL or path to the repository containing the paper's configuration.
#'
#' @return A list with `source` ("Crossref" or "OpenAlex" if found), `text` (the
#'   abstract text as a string, or NULL if unavailable), `record_url` (the record
#'   the abstract was obtained from) and, where the requests made for the
#'   abstract report an open licence for the paper, `license`, a list with
#'   `name` and `url`. OpenAlex is only asked when Crossref has no abstract.
get_abstract <- function(register_repo) {
  # Every certificate is rendered into markdown, HTML and JSON, each of which
  # asks for the abstract again, so this is cached on disk. Only conclusive
  # results are cached, otherwise a rate limited request would remove the
  # abstract from the register until the cache is cleared.
  abstract <- cached_lookup(
    key = list("abstract", register_repo),
    # resolve_external_field() keeps the previous value
    counts = FALSE,
    dirs = c("codecheck", "abstract"),
    lookup = function() get_abstract_result(register_repo)
  )
  # the cache holds the abstract as delivered, so it is cleaned on the way out
  clean_abstract(abstract)
}

#' An abstract with its text as plain text
#'
#' Cleans the `text` with [abstract_plain_text()] and records that with
#' `format = "text"`, which the certificate's `index.json` keeps. An abstract
#' that carries the mark is returned as it is: cleaning is not idempotent (a
#' second pass would decode an entity spelled out in the text once more and
#' strip what then looks like a tag), and an abstract read back from an
#' `index.json` may or may not have been cleaned, depending on the render that
#' wrote it. So every place an abstract enters a render calls this, and no text
#' is cleaned twice.
#'
#' @param abstract An abstract as from [get_abstract()] or a certificate's
#'   `index.json`, or `NULL`
#' @return The abstract, its `text` plain text and marked `format = "text"`
#' @keywords internal
#' @noRd
clean_abstract <- function(abstract) {
  if (is.null(abstract$text) || identical(abstract$format, "text")) return(abstract)
  abstract$text <- abstract_plain_text(abstract$text)
  abstract$format <- "text"
  abstract
}

#' Cached version of get_abstract, with the lookup status
#'
#' Same lookup as \code{\link{get_abstract}}, but returns the full
#' `\{status, value\}` result so a caller can distinguish a confirmed absence
#' from an inconclusive failure, see \code{\link{resolve_external_field}}.
#'
#' @param register_repo URL or path to the repository containing the paper's configuration.
#' @return A list with `status` ("found", "absent" or "failed") and `value`
#' @noRd
get_abstract_cached_result <- function(register_repo) {
  cached_lookup_result(
    key = list("abstract", register_repo),
    # resolve_external_field() keeps the previous value
    counts = FALSE,
    dirs = c("codecheck", "abstract"),
    lookup = function() get_abstract_result(register_repo)
  )
}

#' An abstract as plain text
#'
#' Crossref delivers abstracts as JATS XML (`<jats:title>`, `<jats:sec>`,
#' `<jats:p>`, `<jats:italic>`, ...), and any abstract may carry markup that
#' must never reach a page as HTML. This keeps only the text: the content of
#' `script` and `style` elements and comments goes, the leading "Abstract"
#' heading goes (the pages label the abstract already), inline elements such
#' as sub- and superscripts are removed without a gap ("CO<sub>2</sub>" reads
#' "CO2"), every other tag becomes a space, entities are decoded and white
#' space is collapsed. Only namespaced tags (`<jats:p>`) and known HTML and
#' JATS elements count as tags, so "n<N and N>m" or "p < 0.05" is text and
#' stays, and so do backslashes, e.g. of LaTeX maths. Whatever is left is made
#' safe by escaping it for HTML, with [escape_html_attribute()]; stripping only
#' makes the text readable.
#'
#' Use [clean_abstract()], which marks the result: this is not idempotent.
#'
#' @param text The abstract, or `NULL`
#' @return The plain text, or `text` unchanged if it is `NULL` or `NA`
#' @keywords internal
abstract_plain_text <- function(text) {
  if (is.null(text) || length(text) != 1 || is.na(text)) return(text)
  # the optional namespace prefix of a tag name, e.g. "jats:"
  ns <- "(?:[A-Za-z][\\w.-]*:)?"
  # the end of a tag name: "sub" is not "sub-article"
  end <- "(?=[\\s/>])"
  text <- gsub(paste0("(?is)<(", ns, "(?:script|style))", end, "[^>]*>.*?</\\1\\s*>"), " ", text, perl = TRUE)
  text <- gsub("(?s)<!--.*?-->", " ", text, perl = TRUE)
  text <- sub(paste0("(?i)^\\s*<(", ns, "title)", end, "[^>]*>\\s*abstract\\s*</\\1\\s*>"), "", text, perl = TRUE)
  inline <- "italic|bold|sub|sup|sc|underline|monospace|i|b|em|strong|u|span|a|ext-link|inline-formula|named-content|uri|xref"
  text <- gsub(paste0("(?i)</?", ns, "(?:", inline, ")", end, "[^<>]*>"), "", text, perl = TRUE)
  # a namespaced tag, or a known element: a "<" before any other word is text
  block <- paste0("p|br|hr|div|sec|title|abstract|trans-abstract|label|caption|list|list-item|",
                  "def-list|def-item|term|def|disp-quote|disp-formula|fig|graphic|table-wrap|table|",
                  "thead|tbody|tr|td|th|ul|ol|li|dl|dt|dd|h[1-6]|blockquote|pre|code|section|article|",
                  "header|footer|img|svg|math|iframe|object|embed|form|input|button|",
                  "link|meta|base|html|head|body")
  tag_name <- paste0("(?:[A-Za-z][\\w.-]*:[A-Za-z][\\w.-]*|(?i:", block, "))")
  text <- gsub(paste0("</?", tag_name, end, "[^<>]*>"), " ", text, perl = TRUE)
  text <- decode_html_entities(text)
  # \s does not match a no-break space, e.g. from &nbsp;
  trimws(gsub("[\\s\\x{00a0}]+", " ", text, perl = TRUE))
}

#' Decode the HTML entities of a text
#'
#' Every entity on its own, by the HTML parser of xml2, so all named entities
#' are known (`&ndash;`, `&eacute;`, ...) and the rest of the text, which may
#' hold a "<" that is no tag, is never parsed. In one pass, so `&amp;lt;`
#' reads `&lt;`. An entity the parser does not know stays as it is.
#'
#' @param text A character value
#' @return The text with the entities replaced by their characters
#' @keywords internal
#' @noRd
decode_html_entities <- function(text) {
  matches <- gregexpr("&(?:#[0-9]+|#[xX][0-9a-fA-F]+|[A-Za-z][A-Za-z0-9]*);", text, perl = TRUE)
  found <- regmatches(text, matches)
  # each distinct entity parsed once, however often it occurs
  entities <- unique(unlist(found))
  decoded <- vapply(entities, function(entity) {
    value <- tryCatch(xml2::xml_text(xml2::read_html(paste0("<p>", entity, "</p>"))),
                      error = function(e) NA_character_)
    if (length(value) != 1 || is.na(value) || !nzchar(value)) entity else value
  }, character(1))
  regmatches(text, matches) <- lapply(found, function(e) unname(decoded[e]))
  text
}

#' Retrieves the abstract and reports whether the answer is conclusive
#'
#' Same lookup as \code{\link{get_abstract}} without the caching, and with the
#' information needed to decide whether the result may be cached: a paper for
#' which neither API has an abstract is a conclusive answer, a paper whose
#' requests failed is not, see \code{\link{cached_lookup}}.
#'
#' @param register_repo URL or path to the repository containing the paper's configuration.
#' @return A list with `status` ("found", "absent" or "failed") and `value`, the
#'   latter being the list described in \code{\link{get_abstract}}
get_abstract_result <- function(register_repo) {
  # Try to get the abstract from Crossref first
  crossref <- get_abstract_text_crossref_result(register_repo)
  hit <- crossref
  source <- "Crossref"

  # If Crossref has no abstract, try OpenAlex
  openalex <- NULL
  if (is.null(crossref$value)) {
    openalex <- get_abstract_text_openalex_result(register_repo)
    hit <- openalex
    source <- "OpenAlex"
  }

  if (!is.null(hit$value)) {
    # Crossref names the licence version, so it is preferred, and its answer
    # often has the licence even when it has no abstract
    # when Crossref did not answer, the next render has to ask it again
    return(list(status = "found", cache = !identical(crossref$status, "failed"),
                value = list(
                  source = source, text = hit$value,
                  license = crossref$license %||% openalex$license,
                  record_url = hit$record_url)))
  }
  value <- list(source = NULL, text = NULL)

  # without an abstract the result is only conclusive if both APIs answered
  answered <- identical(crossref$status, "absent") &&
    (!is.null(openalex) && identical(openalex$status, "absent"))

  return(list(status = if (answered) "absent" else "failed", value = value))
}

#' Retrieves the abstract of a research paper using the OpenAlex API.
#'
#' @param register_repo URL or path to the repository containing the paper's configuration.
#' @importFrom httr GET status_code content
#'
#' @return The abstract text as a string if available; otherwise, NULL.
get_abstract_text_openalex <- function(register_repo){
  get_abstract_text_openalex_result(register_repo)$value
}

#' Retrieves the abstract from OpenAlex and reports whether the API answered
#'
#' @param register_repo URL or path to the repository containing the paper's configuration.
#' @importFrom httr GET status_code content
#'
#' @return A list with `status` ("found", "absent" or "failed") and `value`, the
#'   abstract text as a string or NULL; where the record was read also `license`
#'   (see `openalex_license()`) and `record_url`
get_abstract_text_openalex_result <- function(register_repo){

  abstract <- NULL
  # the OpenAlex work, once it was found
  data <- NULL

  config_yml <- get_codecheck_yml(register_repo)
  doi <- config_yml$paper$reference

  # First, attempt to retrieve the abstract using the DOI directly
  doi_api_url <- paste0(CONFIG$CERT_LINKS[["openalex_api"]], doi)
  # Correcting the api_url if it is malformed
  doi_api_url <- gsub("\\n", "", doi_api_url)
  response <- codecheck_GET_openalex(doi_api_url)

  if (!is.null(response) && httr::status_code(response) != 200){
    # Checking for redirects and retrieving the final doi from there
    redirect_doi <- response$url
    redirect_doi_api_url <- paste0(CONFIG$CERT_LINKS[["openalex_api"]], redirect_doi)
    response <- codecheck_GET_openalex(redirect_doi_api_url)
  }

  if (is.null(response)) {
    return(list(status = "failed", value = NULL))
  }

  # a DOI OpenAlex does not know is an answer, any other error is not
  if (httr::status_code(response) != 200 && httr::status_code(response) != 404) {
    warning("Failed to retrieve abstract from OpenAlex for DOI ", doi)
    return(list(status = "failed", value = NULL))
  }

  if (httr::status_code(response) == 200){
    data <- httr::content(response, "parsed")
    if ("abstract_inverted_index" %in% names(data)){
      # Extract the inverted index from the response
      inverted_index <- data$abstract_inverted_index

      if (is.null(inverted_index)){
        return(list(status = "absent", value = NULL,
                    license = openalex_license(data, doi)))
      }

      # Initialize an empty character vector to store the words by position
      abstract_vector <- character()

      # Iterate over the inverted index to place each word at its correct position
      for (word in names(inverted_index)) {
        positions <- inverted_index[[word]]
        
        # For each position, assign the word in that position
        for (position in positions) {
          abstract_vector[position + 1] <- word  # +1 to account for R's 1-based indexing
        }
      }
      # Combine the words into a single string to form the abstract
      abstract <- paste(abstract_vector, collapse = " ")
    }
  }

  return(list(status = if (is.null(abstract)) "absent" else "found", value = abstract,
              license = openalex_license(data, doi), record_url = data$id))
}

#' Look up the OpenAlex work ID for a paper reference URL
#'
#' Queries the OpenAlex API by DOI. If the DOI lookup fails, falls back to
#' a title search filtered by first author name (accepts only a single exact match).
#'
#' @param paper_reference The paper reference URL (typically a DOI URL)
#' @param paper_title Optional paper title for fallback search
#' @param first_author_name Optional first author name for fallback search
#' @return The OpenAlex work URL (e.g., "https://openalex.org/W1234567890") or NA_character_
get_openalex_id <- function(paper_reference, paper_title = NULL, first_author_name = NULL) {
  get_openalex_id_result(paper_reference, paper_title, first_author_name)$value
}

#' Look up the OpenAlex work ID and report whether the answer is conclusive
#'
#' Same lookup as \code{\link{get_openalex_id}}, but distinguishes an ID that
#' OpenAlex does not have from a request that did not succeed, so that only the
#' former is cached, see \code{\link{cached_lookup}}.
#'
#' @param paper_reference The paper reference URL (typically a DOI URL)
#' @param paper_title Optional paper title for fallback search
#' @param first_author_name Optional first author name for fallback search
#' @return A list with `status` ("found", "absent" or "failed") and `value`
get_openalex_id_result <- function(paper_reference, paper_title = NULL, first_author_name = NULL) {
  if (is.null(paper_reference) || is.na(paper_reference) || nchar(paper_reference) == 0) {
    return(list(status = "absent", value = NA_character_))
  }

  # set once an API answered that it has no match, as opposed to not answering
  answered <- FALSE

  # Try DOI-based lookup first
  api_url <- paste0(CONFIG$CERT_LINKS[["openalex_api"]], gsub("\\n", "", paper_reference))
  response <- codecheck_GET_openalex(api_url)

  if (!is.null(response) && httr::status_code(response) != 200) {
    # Follow redirects (some DOIs redirect)
    redirect_url <- response$url
    if (!is.null(redirect_url) && redirect_url != api_url) {
      api_url2 <- paste0(CONFIG$CERT_LINKS[["openalex_api"]], redirect_url)
      response <- codecheck_GET_openalex(api_url2)
    }
  }

  if (!is.null(response)) {
    response_status <- httr::status_code(response)
    if (response_status == 200) {
      data <- httr::content(response, "parsed")
      if (!is.null(data$id)) {
        return(list(status = "found", value = data$id))
      }
      answered <- TRUE
    } else if (response_status == 404) {
      # OpenAlex does not index this DOI, the title search may still find it
      answered <- TRUE
    }
  }

  # Fallback: search by title and first author
  if (!is.null(paper_title) && nchar(paper_title) > 0) {
    search_url <- paste0(
      "https://api.openalex.org/works?filter=title.search:",
      utils::URLencode(paper_title, reserved = TRUE)
    )
    if (!is.null(first_author_name) && nchar(first_author_name) > 0) {
      search_url <- paste0(
        search_url,
        # OpenAlex dropped the authorships.author.display_name filter and
        # answers 400 for it, so every title search failed
        ",raw_author_name.search:",
        utils::URLencode(first_author_name, reserved = TRUE)
      )
    }
    search_response <- codecheck_GET_openalex(search_url)
    if (!is.null(search_response) && httr::status_code(search_response) == 200) {
      search_data <- httr::content(search_response, "parsed")
      if (!is.null(search_data$meta$count) && search_data$meta$count == 1) {
        return(list(status = "found", value = search_data$results[[1]]$id))
      }
      # the search ran, it just did not return exactly one match
      answered <- TRUE
    } else {
      # the search could have found what the DOI lookup missed, so without it
      # the result is inconclusive regardless of what the DOI lookup said
      answered <- FALSE
    }
  }

  return(list(status = if (answered) "absent" else "failed", value = NA_character_))
}

#' Cached version of get_openalex_id
#'
#' Caches on disk, but only when OpenAlex actually answered, see
#' \code{\link{cached_lookup}}. Cleared by \code{\link{register_clear_cache}}.
#'
#' @inheritParams get_openalex_id_result
#' @return The OpenAlex work URL or NA_character_
#' @noRd
get_openalex_id_cached <- function(paper_reference, paper_title = NULL, first_author_name = NULL) {
  cached_lookup(
    key = list("openalex_id", paper_reference, paper_title, first_author_name),
    # resolve_external_field() keeps the previous value
    counts = FALSE,
    dirs = c("codecheck", "openalex_id"),
    lookup = function() {
      get_openalex_id_result(paper_reference, paper_title, first_author_name)
    }
  )
}

#' Cached version of get_openalex_id, with the lookup status
#'
#' Same lookup as \code{\link{get_openalex_id_cached}}, but returns the full
#' `\{status, value\}` result so a caller can distinguish a confirmed absence
#' from an inconclusive failure, see \code{\link{resolve_external_field}}.
#'
#' @inheritParams get_openalex_id_result
#' @return A list with `status` ("found", "absent" or "failed") and `value`
#' @noRd
get_openalex_id_cached_result <- function(paper_reference, paper_title = NULL, first_author_name = NULL) {
  cached_lookup_result(
    key = list("openalex_id", paper_reference, paper_title, first_author_name),
    # resolve_external_field() keeps the previous value
    counts = FALSE,
    dirs = c("codecheck", "openalex_id"),
    lookup = function() {
      get_openalex_id_result(paper_reference, paper_title, first_author_name)
    }
  )
}

#' Look up the publication facts OpenAlex holds about a work
#'
#' The OpenAlex ID is not worth much on its own: what the linked data export
#' needs is what the record behind it says about *where* and *when* the work
#' appeared, and that is the one place it can be had. The register's own `Venue`
#' column cannot answer the first question - a register venue names the
#' conference or journal that commissioned the check, and one such venue spans
#' several publications over the years (codecheckers/register#50).
#'
#' Only the ISSN identifies a publication well enough to resolve it to an item,
#' so a source without one yields nothing rather than a name to guess from.
#'
#' @param openalex_id The OpenAlex work URL or ID
#' @return A list with `status` ("found", "absent" or "failed") and `value`, a
#'   list with `issn`, `venue`, `publication_date` and `doi`, each possibly `NA`
#' @noRd
get_openalex_work_fields_result <- function(openalex_id) {
  empty <- list(issn = NA_character_, venue = NA_character_,
                publication_date = NA_character_, doi = NA_character_)
  if (is.null(openalex_id) || length(openalex_id) != 1 || is.na(openalex_id) ||
      !nzchar(openalex_id)) {
    return(list(status = "absent", value = empty))
  }

  work <- sub("^https?://openalex\\.org/", "", openalex_id)
  response <- codecheck_GET_openalex(paste0("https://api.openalex.org/works/", work))
  if (is.null(response)) {
    return(list(status = "failed", value = empty))
  }
  if (httr::status_code(response) != 200) {
    # 404 is an answer - OpenAlex does not have this work - anything else is
    # not, and must not be cached as an absence.
    return(list(status = if (httr::status_code(response) == 404) "absent" else "failed",
                value = empty))
  }

  data <- openalex_drop_preprint_journals(httr::content(response, "parsed"))
  primary <- openalex_source_fields(data$primary_location$source)

  list(status = "found", value = list(
    issn = primary$issn,
    # The publication's name, for the venue item the mirror creates for it:
    # the register's own venues.csv only covers the venues that commission
    # checks, not the journals the checked works appeared in.
    venue = primary$venue,
    publication_date = data$publication_date %||% NA_character_,
    # The DOI of the work the record describes, which is not always the one it
    # was found by: see openalex_record_is_work().
    doi = data$doi %||% NA_character_,
    # The record's own ID, which is not the one asked for when OpenAlex has
    # merged that record into this one: see report_openalex_merge().
    id = data$id %||% NA_character_,
    # "preprint", "article", ...: whether a merged record is the same kind of
    # copy as the work, see openalex_record_is_copy()
    type = data$type %||% NA_character_,
    # Every copy of the work OpenAlex knows, with its own publication: a record
    # merged from a preprint and another copy of it (2025-019: arXiv and SSRN)
    # has the other copy as its primary location, and the referenced copy only
    # here, see openalex_location_fields().
    locations = openalex_locations(data$locations)
  ))
}

#' An OpenAlex work without the journal sources of a preprint
#'
#' A preprint did not appear in a journal, whatever source OpenAlex gives its
#' locations (2024-016: a Zenodo preprint naming the journal it was submitted
#' to). Such a source is dropped, as if the location had none, unless the
#' location is the published version: a record OpenAlex merged from a preprint
#' and its article may be typed a preprint, and the article keeps its journal.
#'
#' @param data An OpenAlex work, as parsed from the API
#' @return `data` with those sources set to `NULL`
#' @keywords internal
openalex_drop_preprint_journals <- function(data) {
  if (!identical(data$type, "preprint")) return(data)
  drop <- function(location) {
    if (identical(location$source$type, "journal") &&
        !identical(location$version, "publishedVersion")) {
      location$source <- NULL
    }
    location
  }
  if (!is.null(data$primary_location)) data$primary_location <- drop(data$primary_location)
  data$locations <- lapply(data$locations, drop)
  data
}

#' The ISSN and name of an OpenAlex source
#'
#' @param source A `source` of an OpenAlex location, or `NULL`
#' @return A list with `issn` and `venue`, each possibly `NA`
#' @keywords internal
openalex_source_fields <- function(source) {
  # issn_l is the linking ISSN, the one identifier a publication has exactly one
  # of; the issn list holds the print and electronic ones separately.
  issn <- source$issn_l %||% (if (length(source$issn) > 0) source$issn[[1]] else NULL)
  list(issn = if (is.null(issn)) NA_character_ else as.character(issn),
       venue = source$display_name %||% NA_character_)
}

#' The locations of an OpenAlex work that carry a DOI
#'
#' A location without a DOI (an OAI-PMH harvest, a repository landing page)
#' identifies no copy that `paper.reference` or `reference-other` could name,
#' so it is left out.
#'
#' @param locations The `locations` of an OpenAlex work
#' @return A list of lists with `doi` (a `https://doi.org/` URL), `issn` and
#'   `venue`
#' @keywords internal
openalex_locations <- function(locations) {
  locations <- Filter(function(l) is.character(l$doi) && length(l$doi) == 1 &&
                        !is.na(l$doi) && nzchar(l$doi), locations %||% list())
  lapply(unname(locations), function(l) {
    c(list(doi = l$doi), openalex_source_fields(l$source))
  })
}

#' The comparable form of a DOI, as [openalex_record_is_work()] compares them
#'
#' @param x A DOI, as a URL or bare, or `NA`
#' @return The bare, lower-case DOI with `_` read as `/`, or `NA`
#' @keywords internal
openalex_doi_key <- function(x) {
  # "doi:10..." as well: reference-other accepts that spelling, see get_reference_other()
  x <- sub("^doi:\\s*", "", trimws(x %||% NA_character_), ignore.case = TRUE)
  doi <- wikidata_transform(x, "doi")
  gsub("_", "/", doi, fixed = TRUE)
}

#' The publication of the copy of a work a reference names
#'
#' When an OpenAlex record describes another copy of the work as its primary
#' location, the location whose DOI is the reference's still says where the
#' referenced copy appeared.
#'
#' @param fields The value of [get_openalex_work_fields_cached_result()]
#' @param paper_reference The paper reference from the register
#' @return A list with `issn` and `venue`, both `NA` when no location carries
#'   the reference's DOI
#' @keywords internal
openalex_location_fields <- function(fields, paper_reference) {
  none <- list(issn = NA_character_, venue = NA_character_)
  paper <- openalex_doi_key(paper_reference)
  if (is.na(paper)) return(none)
  for (location in fields$locations %||% list()) {
    if (identical(openalex_doi_key(location$doi), paper)) {
      return(list(issn = location$issn %||% NA_character_,
                  venue = location$venue %||% NA_character_))
    }
  }
  none
}

#' Cached version of get_openalex_work_fields_result
#'
#' Keyed on the OpenAlex ID, which is stable, so this costs one request per work
#' per cache lifetime. Cleared by \code{\link{register_clear_cache}}.
#'
#' @inheritParams get_openalex_work_fields_result
#' @return A list with `status` and `value`
#' @noRd
get_openalex_work_fields_cached_result <- function(openalex_id) {
  cached_lookup_result(
    # Bump the version whenever the shape or meaning of the cached value
    # changes: a stale cache is worse than one refetch per work.
    key = list("openalex_work_fields", openalex_id, "v6"),
    dirs = c("codecheck", "openalex_work_fields"),
    lookup = function() get_openalex_work_fields_result(openalex_id)
  )
}

#' Whether an OpenAlex record describes the work the register references
#'
#' OpenAlex merges a preprint into its published version: looking up the
#' preprint's DOI answers with the journal article's record, so its venue,
#' ISSN and publication date are the article's, not the preprint's. The bioRxiv
#' preprint of certificate 2023-011 came back as the PLOS ONE article, and the
#' export stated that the preprint was published in PLOS ONE. A Zenodo record
#' found by its version DOI answers with the concept DOI's record likewise.
#'
#' The comparison treats `_` and `/` alike, because OpenAlex spells some old
#' DOIs with slashes where CrossRef registered underscores - 2020-002's
#' `10.1088/0954-898X_3_1_008` is `10.1088/0954-898x/3/1/008` there.
#'
#' @param record_doi The DOI of the OpenAlex record
#' @param paper_reference The paper reference from the register
#' @return `FALSE` only when both are DOIs and they differ; a record without a
#'   DOI or a reference that is not one cannot be compared, and passes
#' @keywords internal
openalex_record_is_work <- function(record_doi, paper_reference) {
  record <- openalex_doi_key(record_doi)
  paper <- openalex_doi_key(paper_reference)
  if (is.na(record) || is.na(paper)) return(TRUE)
  identical(record, paper)
}

#' Whether an OpenAlex record of another copy is the record of the work too
#'
#' OpenAlex merges copies of a work into one record, whose DOI is then one of
#' them: the arXiv preprint of 2025-019 is a location of the record of its SSRN
#' copy, the version DOI of 2024-016's Zenodo preprint one of the record of the
#' concept DOI. Such a record is the work's when it lists the work's DOI as a
#' location and is of the same kind. A preprint merged into its published
#' article (2023-011, PLOS ONE) is not: the record is the article's.
#'
#' @param fields the value of [get_openalex_work_fields_cached_result()]
#' @param paper_reference the paper reference
#' @param paper_kind `"preprint"` or `"article"`, see [paper_kind()]
#' @return `TRUE` or `FALSE`
#' @keywords internal
openalex_record_is_copy <- function(fields, paper_reference, paper_kind) {
  paper <- openalex_doi_key(paper_reference)
  located <- vapply(fields$locations %||% list(), function(l) openalex_doi_key(l$doi), character(1))
  !is.na(paper) && paper %in% located &&
    isTRUE(paper_kind %in% c("preprint", "article")) && identical(fields$type, paper_kind)
}

#' The publication facts of a work, if its OpenAlex record is the work's own
#'
#' [get_openalex_work_fields_cached_result()] for a work and its reference: when
#' the record describes another work (see [openalex_record_is_work()]), the
#' ISSN, venue and publication date are those of that other work. The
#' publication date is returned as `NA`, so the callers fall back as they would
#' for a work without a record; the ISSN and venue are those of the record's
#' location with the reference's DOI, if it has one (see
#' [openalex_location_fields()]), and `NA` otherwise.
#'
#' @param openalex_id The OpenAlex work URL or ID
#' @param paper_reference The paper reference from the register
#' @return A list with `status` and `value`, as the cached lookup
#' @keywords internal
get_openalex_work_fields_for <- function(openalex_id, paper_reference) {
  result <- get_openalex_work_fields_cached_result(openalex_id)
  if (!openalex_record_is_work(result$value$doi, paper_reference)) {
    located <- openalex_location_fields(result$value, paper_reference)
    result$value$issn <- located$issn
    result$value$venue <- located$venue
    result$value$publication_date <- NA_character_
  }
  result
}

#' Extracts the paper DOI from the config_yml of the paper,
#' constructs a CrossRef API request, and returns the abstract text if available.
#'
#' @param register_repo URL or path to the repository containing the paper's configuration.
#' 
#' @importFrom httr GET status_code content
#'
#' @return The abstract text as a string if available; otherwise, NULL.
get_abstract_text_crossref <- function(register_repo) {
  get_abstract_text_crossref_result(register_repo)$value
}

#' Retrieves the abstract from CrossRef and reports whether the API answered
#'
#' @param register_repo URL or path to the repository containing the paper's configuration.
#'
#' @importFrom httr GET status_code content
#'
#' @return A list with `status` ("found", "absent" or "failed") and `value`, the
#'   abstract text as a string or NULL; for a known DOI also `license` (see
#'   `crossref_license()`) and, with an abstract, `record_url`
get_abstract_text_crossref_result <- function(register_repo) {
  config_yml <- get_codecheck_yml(register_repo)

  # Retrieving the paper DOI
  paper_link <- config_yml$paper$reference
  doi <- sub(CONFIG$CERTS_URL_PREFIX, "", paper_link)

  # Construct the URL to access the CrossRef API
  # Make the HTTP GET request
  api_url <- paste0(CONFIG$CERT_LINKS[["crossref_api"]], doi)
  # Correcting the api_url if it is malformed
  api_url <- gsub("\\n", "", api_url)

  response <- codecheck_GET_retry(api_url)

  if (is.null(response)) {
    warning(paste("Failed to retrieve abstract text for DOI", doi))
    return(list(status = "failed", value = NULL))
  }

  # Check if the request was successful
  if (httr::status_code(response) == 200) {
    data <- httr::content(response, "parsed")
    license <- crossref_license(data$message)
    # Retrieve the abstract from the response data, if available
    if (!is.null(data$message$abstract)) {
      return(list(status = "found", value = data$message$abstract,
                  license = license, record_url = api_url))
    }

    # No abstract was found, returning NULL
    warning(paste("No abstract available for DOI", doi))
    return(list(status = "absent", value = NULL, license = license))
  }

  # A DOI CrossRef does not know is an answer, any other error is not
  if (httr::status_code(response) == 404) {
    warning(paste("No CrossRef record for DOI", doi))
    return(list(status = "absent", value = NULL))
  }

  # Could not retrieve data for DOI
  warning(paste("Failed to retrieve abstract text for DOI", doi))
  return(list(status = "failed", value = NULL))
}

#' The credit line of an abstract
#'
#' Names the service the abstract was obtained from, links its entry on the
#' licensing page and, where known, gives the work's open licence; shared by
#' certificate and work pages.
#'
#' @param abstract An abstract as from [get_abstract()], with `source` and,
#'   optionally, `license`.
#' @param licensing_href The link from the page to the licensing page.
#' @return An HTML string.
#' @keywords internal
abstract_credit_html <- function(abstract, licensing_href) {
  source <- data_source(abstract$source)
  whisker::whisker.render(template_text("general/source_credit.html"), list(
    source_url = source$url,
    source_name = source$name,
    license_link_html = license_link_html(source$id, licensing_href),
    license = abstract$license))
}

#' Inserts the abstract text and source link into the Markdown content if an abstract is found for the given repository.
#' If no abstract is found, an empty string is inserted in place of the abstract content.
#'
#' @param repo_link A character string containing the repository link from which to retrieve the abstract.
#' @param md_content A character string containing the Markdown content with placeholders for abstract details.
#' @param abstract_data Optional pre-resolved abstract (as from \code{\link{get_abstract}}, see
#'   \code{\link{resolve_external_field}}); when `NULL`, looked up here directly.
#' @return The markdown content with filled abstract placeholder
add_abstract <- function(repo_link, md_content, abstract_data = NULL){
  abstract <- if (is.null(abstract_data)) get_abstract(repo_link) else abstract_data

  # No abstract found so we add empty string
  if (is.null(abstract$text)) {  
    md_content <- gsub("\\$abstract_content\\$", "", md_content)
    return(md_content)
  }
  
  # Abstract found- we add the abstract details, crediting the service it came
  # from and, where known, the paper's licence
  credit <- abstract_credit_html(abstract, cert_licensing_href())

  md_content <- gsub("\\$abstract_source\\$", credit, md_content)
  # plain text already (see abstract_plain_text()), so only escaped. A literal
  # replacement: as a regular expression one, the backslashes of the abstract,
  # e.g. of LaTeX maths, would be lost
  md_content <- gsub("$abstract_content$", escape_html_attribute(abstract$text),
                     md_content, fixed = TRUE)
  return(md_content)
}

#' Generates a Markdown file for a certificate based on a specified template, filling in details about the
#' paper, authors, codecheck information, and the certificate images if available. The resulting Markdown file is later rendered to HTML.
#'
#' @param cert_id A character string representing the unique identifier of the certificate.
#' @param repo_link A character string containing the repository link associated with the certificate.
#' @param download_cert_status An integer (0 or 1) indicating whether the certificate PDF was downloaded (1) or not (0).
#' @param cert_type A character string containing the venue type (journal, conference, community, institution).
#' @param cert_venue A character string containing the venue name.
#' @param openalex_id Optional pre-resolved OpenAlex ID (see \code{\link{resolve_external_field}});
#'   when `NULL`, looked up here directly.
#' @param abstract_data Optional pre-resolved abstract; when `NULL`, looked up here directly.
create_cert_md <- function(cert_id, repo_link, download_cert_status, cert_type, cert_venue,
                           openalex_id = NULL, abstract_data = NULL){
  cert_dir <- file.path(CONFIG$CERTS_DIR[["cert"]], cert_id)
  
  # Create the directory if it does not exist (e.g., because no PDFs are downloaded)
  if (!dir.exists(cert_dir)) {
    dir.create(cert_dir, recursive = TRUE) 
  }
  
  # Loading the correct template based on whether the cert has pages to show
  has_pages <- cert_has_pages(download_cert_status, cert_dir)
  if (!has_pages) {
    template_type <- "md_template_no_cert"
  }

  else{
    template_type <- "md_template_base"
  }

  # Load the template
  md_content <- readLines(CONFIG$TEMPLATE_DIR[["cert"]][[template_type]])
  
  md_file_path <- file.path(cert_dir, "temp.md")
  writeLines(md_content, md_file_path)

  # We add the report link in the subtext when we do not have cert
  if (!has_pages){
    config_yml <- get_codecheck_yml(repo_link)
    report_hyperlink <- paste0("[link](", config_yml$report, ")")
    md_content <- gsub("\\$codecheck_report_subtext\\$", report_hyperlink, md_content)
  }

  md_content <- add_paper_details_md(md_content, repo_link, openalex_id = openalex_id, abstract_data = abstract_data)
  md_content <- add_codecheck_details_md(md_content, repo_link, cert_type, cert_venue)

  # Inserting the cert 
  if (has_pages){
    md_content <- fill_cert_pages_md(md_content, length(cert_page_images(cert_dir)))
  }

  # Saving the md file
  md_file_path <- file.path(cert_dir, "temp.md")
  writeLines(md_content, md_file_path)
}

#' Does a certificate have pages to show in the slider?
#'
#' A downloaded PDF can still yield no page images, when converting it failed;
#' the page then gets the template without a certificate preview, as if no PDF
#' had been downloaded, instead of a slider with an empty image list.
#'
#' @param download_cert_status 1 if the certificate PDF was downloaded, 0 if not.
#' @param cert_dir The certificate's directory.
#' @return `TRUE` if the PDF was downloaded and `cert_dir` holds page images.
#' @noRd
cert_has_pages <- function(download_cert_status, cert_dir) {
  download_cert_status == 1 && length(cert_page_images(cert_dir)) > 0
}

#' Fills the certificate page placeholders of a markdown template.
#'
#' @param md_content A character vector with the Markdown template content.
#' @param no_cert_pages The number of pages of the certificate.
#' @return The markdown content with the list of images for the slider in
#'   `$var_images$`, and `$paging_controls_hidden$` set to `hidden` for a
#'   certificate of a single page, which has nothing to page through.
#' @noRd
fill_cert_pages_md <- function(md_content, no_cert_pages) {
  list_images <- paste0('"cert_', seq_len(no_cert_pages), '.png"', collapse = ", ")
  md_content <- gsub("\\$var_images\\$", paste0("var images = [", list_images, "];"), md_content)
  gsub("\\$paging_controls_hidden\\$", if (no_cert_pages > 1) "" else "hidden", md_content)
}

#' Populates an existing markdown content template with details about the codechecked paper.
#'
#' @param md_content A character string containing the Markdown template content with placeholders.
#' @param repo_link A character string containing the repository link associated with the certificate.
#' @param openalex_id Optional pre-resolved OpenAlex ID; when `NULL`, looked up here directly.
#' @param abstract_data Optional pre-resolved abstract; when `NULL`, looked up here directly.
#' @return The markdown content, with paper details placeholders filled.
add_paper_details_md <- function(md_content, repo_link, openalex_id = NULL, abstract_data = NULL){
  config_yml <- get_codecheck_yml(repo_link)

  # Replacing the title
  title <- paste(CONFIG$MD_TITLES[["certs"]], config_yml$certificate)
  md_content <- gsub("\\$title\\$", title, md_content)

  # Formatting the paper title as hyperlink: to its own /works/<DOI>/ landing
  # page (codecheckers/register#150) when the reference is a DOI, since that
  # page shows this certificate alongside any others checking the same
  # paper; falls back to the external reference URL otherwise (no DOI means
  # no work page, per #150).
  work_key <- normalize_work_key(config_yml$paper$reference)
  paper_title_url <- if (!is.na(work_key)) paste0("../../works/", work_key, "/") else config_yml$paper$reference
  paper_title_hyperlink <- paste0("[", config_yml$paper$title, "]", "(", paper_title_url, ")")
  # The type of work the reference is, e.g. "Journal article", for comparison
  # with the types of the other references below
  paper_title_hyperlink <- paste(c(paper_title_hyperlink,
                                   reference_type_html(get_reference_type(config_yml$paper$reference))),
                                 collapse = " ")
  md_content <- gsub("$paper_title$", paper_title_hyperlink, md_content, fixed = TRUE)
  md_content <- gsub("$paper_reference_other$",
                     paper_reference_other_html(config_yml),
                     md_content, fixed = TRUE)
  # md_content <- gsub("\\$paper_link\\$", config_yml$paper$reference, md_content)

  # Formatting the authors list: each ORCID-bearing author's name links to
  # their own /persons/<ORCID>/ page (codecheckers/register#150's "we can
  # link authors ... if we have the ORCID" - #123 gives every ORCID-bearing
  # person a page now, not just codecheckers, so unlike #150's original text
  # this is no longer conditional on also being a codechecker), plus the
  # ORCID icon linking out to the ORCID record itself.
  paper_authors <- paste(lapply(config_yml$paper$authors, function(author) {
    if (!is.null(author$ORCID) && author$ORCID != "") {
      # Certificate pages are at docs/certs/YYYY-NNN/, two levels above persons/
      paste0("[", author$name, "](../../persons/", author$ORCID, "/) ",
      '<a href="', CONFIG$HYPERLINKS[["orcid"]], author$ORCID, '" title="ORCID iD">',
      '<i class="ai ai-orcid orcid-icon-large"></i></a>')
    }

    # If ORCID is missing, just return the name
    else {
      author$name
    }
  }), collapse = ", ")
  md_content <- gsub("\\$paper_authors\\$", paper_authors, md_content)

  # Adjusting the paper author name/ names
  num_authors <- length(config_yml$paper$authors)
  if (num_authors > 1){
    authors_heading <- "Authors"
  }
  
  else{
    authors_heading <- "Author"
  }
  md_content <- gsub("\\$author_names_heading\\$", authors_heading, md_content)

  # Adding abstract
  md_content <- add_abstract(repo_link, md_content, abstract_data = abstract_data)

  # The OpenAlex ID, for the link below and the publication date. The link
  # (register#185) is on the work page, which the "All details" button leads
  # to; only a work without a DOI, which has no work page, keeps it here.
  if (is.null(openalex_id)) {
    openalex_id <- tryCatch(
      get_openalex_id_cached(
        config_yml$paper$reference,
        paper_title = config_yml$paper$title,
        first_author_name = if (length(config_yml$paper$authors) > 0) config_yml$paper$authors[[1]]$name else NULL
      ),
      error = function(e) NA_character_
    )
  }
  # A work page exists only for a DOI-identified work (register#150)
  work_page_html <- trimws(whisker::whisker.render(template_text("cert/work_page_link.html"), list(
    work_page_url = if (!is.na(work_key)) paper_title_url,
    openalex = if (!is.na(openalex_id)) openalex_id)))
  md_content <- gsub("$work_page_link$", work_page_html, md_content, fixed = TRUE)

  # Adding the work's publication date: the same fact the statistics
  # dashboard's publication-to-check interval is computed from, so a reader
  # can see the concrete date behind that chart. Re-derived here (mirroring
  # the openalex_id fallback just above) rather than threaded through as a
  # parameter, since this function is also called standalone
  # (create_cert_md() -> add_paper_details_md()) without the full register
  # table in scope.
  publication_date <- if (!is.na(openalex_id)) {
    tryCatch(
      get_openalex_work_fields_for(openalex_id, config_yml$paper$reference)$value$publication_date,
      error = function(e) NA_character_
    )
  } else {
    NA_character_
  }
  if (is.null(publication_date) || is.na(publication_date)) {
    fallback <- get_fallback_publication_date(config_yml$paper$reference %||% NA_character_)
    if (identical(fallback$status, "found")) {
      publication_date <- fallback$value
    }
  }
  if (!is.null(publication_date) && !is.na(publication_date)) {
    publication_date_html <- paste0('<p class="mt-3"><strong>Work publication date</strong>: ', publication_date, '</p>')
  } else {
    publication_date_html <- ""
  }
  md_content <- gsub("\\$publication_date_link\\$", publication_date_html, md_content)

  return(md_content)
}

#' Populates an existing markdown content template with details about the CODECHECK details.
#'
#' @param md_content A character string containing the Markdown template content with placeholders.
#' @param repo_link A character string containing the repository link associated with the certificate.
#' @param cert_type A character string containing the venue type (journal, conference, community, institution).
#' @param cert_venue A character string containing the venue name.
#' @return The markdown content, with CODECHECK details placeholders filled.
add_codecheck_details_md <- function(md_content, repo_link, cert_type, cert_venue){
  config_yml <- get_codecheck_yml(repo_link)

  # Adding the codechecker name
  codechecker_names <- c()

  for (checker in config_yml$codechecker){
    # Creating a hyperlink to the codechecker's person landing page (#123
    # replaces /codecheckers/ with /persons/) if ORCID ID available
    if ("ORCID" %in% names(checker)){
      # Use relative path: certificate pages are at docs/certs/YYYY-NNN/
      # so we need to go up 2 levels to reach persons/
      # The icon links directly to the ORCID profile page.
      codechecker <- paste0("[", checker$name, "](../../persons/", checker$ORCID, "/) ",
      '<a href="', CONFIG$HYPERLINKS[["orcid"]], checker$ORCID, '" title="ORCID iD">',
      '<i class="ai ai-orcid orcid-icon-large"></i></a>')
    }

    else{
      codechecker <- checker$name
    }
    codechecker_names <- append(codechecker_names, codechecker)
  }
  # Concatenate all entries into a single string separated by commas
  codechecker_names <- paste(codechecker_names, collapse = ", ")

  # Adjusting the codechecker name heading 
  # Multiple codecheckers
  if (length(config_yml$codechecker) > 1){
    codechecker_names_heading <- "Codechecker names"
  }
  
  else{
    codechecker_names_heading <- "Codechecker name"
  }
  md_content <- gsub("\\$codechecker_names_heading\\$", codechecker_names_heading, md_content)
  md_content <- gsub("\\$codechecker_names\\$", codechecker_names, md_content)
  
  # Adding check date, summary and cert no. The page shows the day only, even
  # where the codecheck.yml records a full timestamp - the hour of a check is
  # noise to a reader (register#219). The machine-readable variants of the
  # certificate keep whatever precision was recorded.
  check_date <- format_check_date(config_yml$check_time)
  if (is.na(check_date)) check_date <- config_yml$check_time %||% ""
  md_content <- gsub("\\$codecheck_time\\$", check_date, md_content)

  # Adding summary if it exists else adding empty string
  if ("summary" %in% names(config_yml)){
    md_content <- gsub("\\$codecheck_summary\\$", config_yml$summary, md_content)
  }
  else{
    md_content <- gsub("\\$codecheck_summary\\$", "", md_content)
  }

  md_content <- gsub("\\$codecheck_cert\\$", config_yml$certificate, md_content)

  # Adjusting the repo and report links
  md_content <- add_repository_hyperlink(md_content, repo_link)
  md_content <- gsub("\\$codecheck_full_certificate\\$", config_yml$report, md_content)

  # The record on Wikidata, where the export created one (register#50). The
  # whole line goes when there is none: an empty entry in the details box would
  # read as a certificate that failed to reach Wikidata rather than one that
  # has not been sent.
  # The template is a vector of lines, so the entry is dropped by dropping its
  # line - leaving the placeholder behind would render as pandoc inline maths.
  cert_qid <- wikidata_id_for("certificate", config_yml$certificate)
  md_content <- if (is.null(cert_qid)) {
    md_content[!grepl("$codecheck_wikidata$", md_content, fixed = TRUE)]
  } else {
    gsub("\\$codecheck_wikidata\\$",
         paste0("[", cert_qid, "](https://www.wikidata.org/wiki/", cert_qid, ")"),
         md_content)
  }

  # Adding Type and Venue links
  # Create venue slug (lowercase and replace spaces with underscores)
  venue_slug <- gsub(" ", "_", tolower(cert_venue))

  # Get plural form of type from CONFIG
  type_plural <- CONFIG$VENUE_SUBCAT_PLURAL[[cert_type]]

  # Create relative links: certificate pages are at docs/certs/YYYY-NNN/
  # so we need to go up 2 levels to reach venues/
  type_link <- paste0("[", cert_type, "](../../venues/", type_plural, "/)")
  venue_link <- paste0("[", cert_venue, "](../../venues/", type_plural, "/", venue_slug, "/)")

  # Replace placeholders
  md_content <- gsub("\\$codecheck_type\\$", type_link, md_content)
  md_content <- gsub("\\$codecheck_venue\\$", venue_link, md_content)

  return(md_content)
}

#' The certificate page's "Other references" paragraph
#'
#' The paper's further references (`paper.reference-other`, see
#' [get_reference_other()]) in the style of the authors line: a DOI links to
#' its own work page, its DOI icon to doi.org, and a web address links out.
#'
#' @param config_yml The parsed `codecheck.yml`
#' @return An HTML string, `""` when there are no further references
#' @keywords internal
paper_reference_other_html <- function(config_yml) {
  refs <- typed_reference_other(config_yml)
  if (nrow(refs) == 0) {
    return("")
  }
  references <- lapply(seq_len(nrow(refs)), function(i) as.list(refs[i, , drop = FALSE]))
  # Certificate pages are at docs/certs/YYYY-NNN/, two levels above works/
  whisker::whisker.render(template_text("cert/reference_other.html"),
                          list(references = reference_list_data(references, "../../works/")),
                          partials = reference_partials())
}
