# What the export to Wikidata would look like (codecheckers/register#50).
#
# Wikidata is not written by this code. The batches are pasted into
# QuickStatements by a person under their own account, which keeps this within
# bot policy without operating a bot - so what the package owes them is an exact
# preview: which items already exist, which would be created, and the commands
# themselves, generated from the same model the Wikibase mirror is built from.
#
# QuickStatements v1 can only refer to an item it just created, as LAST. A
# certificate therefore cannot name a paper created in the same batch, and the
# export is two batches in order: the checked works first, then the
# certificates, once the works have QIDs to point at.

#' Which of these identifiers already have items on Wikidata
#'
#' Batched with `VALUES`: one query per 60 identifiers rather than one per
#' identifier, and against the endpoint that actually serves the kind - the
#' query service was split in 2025 and asking the wrong one returns no match
#' rather than an error.
#'
#' @param kind an entity kind from [wikidata_entity_kinds()]
#' @param keys the identifier values, as the model's resolve transform produces
#' @return a named character vector, identifier to QID, holding only what exists
#' @keywords internal
wikidata_resolve <- function(kind, keys, method = c("search", "sparql")) {
  method <- match.arg(method)
  model <- WIKIDATA_MODEL[[kind]]$resolve
  keys <- unique(stats::na.omit(keys))
  found <- stats::setNames(character(0), character(0))
  if (length(keys) == 0) return(found)

  if (method == "search") {
    return(wikidata_search_by_statement(model$property, keys, exclude = model$exclude))
  }

  exclude <- if (length(model$exclude) > 0) {
    paste0(" FILTER NOT EXISTS { VALUES ?class { ", paste0("wd:", model$exclude, collapse = " "),
           " } ?item wdt:P31 ?class. }")
  } else ""
  for (chunk in wikibase_values_chunks(keys, size = 60)) {
    query <- paste0("SELECT ?item ?value WHERE { VALUES ?value { ", chunk,
                    " } ?item wdt:", model$property, " ?value.", exclude, " }")
    result <- wikibase_sparql(query, model$endpoint)
    if (nrow(result) == 0) next
    qids <- sub("^.*/", "", result$item)
    found[result$value] <- qids
  }
  found
}

#' The search string that asks for any of these statement values
#'
#' One `haswbstatement` keyword with the values OR'd inside it. Repeating the
#' keyword instead ANDs the terms, and no item carries two of these identifiers
#' at once, so that form quietly finds almost nothing - it returned 3 of 33
#' known works before this was written the right way round.
#'
#' @param property the property to match on
#' @param values the values, any of which may match
#' @return the `srsearch` string
#' @keywords internal
haswbstatement_search <- function(property, values) {
  paste0("haswbstatement:", paste0(property, "=", values, collapse = "|"))
}

#' Find items by a statement they carry, through the search index
#'
#' The query service is not the right tool immediately after a batch has run:
#' its updater can be hours behind, and the scholarly endpoint is the slower of
#' the two, so a work created ten minutes ago is invisible there and would be
#' created a second time. The Action API's `haswbstatement` search indexes the
#' same fact within minutes and does not care which graph an item ended up in.
#'
#' Values are searched in batches - `haswbstatement` ORs them with `|` - and the
#' matches are then read back with `wbgetentities`, since a search result says
#' which items matched but not which value each one matched on.
#'
#' @param property the Wikidata property to match on, e.g. `"P356"`
#' @param values the identifier values
#' @param size how many values to put in one search
#' @param exclude classes whose instances never match: an item that is an
#'   instance (`P31`) of one of them is skipped even though it carries the value
#' @return a named character vector, value to QID, holding only what exists
#' @keywords internal
wikidata_search_by_statement <- function(property, values, size = 20,
                                         exclude = character(0)) {
  values <- unique(stats::na.omit(values))
  found <- stats::setNames(character(0), character(0))
  if (length(values) == 0) return(found)

  for (chunk in split(values, ceiling(seq_along(values) / size))) {
    search <- haswbstatement_search(property, chunk)
    hits <- wikidata_answer(wikibase_get(NULL, list(
      action = "query", list = "search", srsearch = search,
      srnamespace = 0, srlimit = length(chunk) * 2
    ), api = WIKIDATA_API), search)$query$search
    if (length(hits) == 0) next
    ids <- vapply(hits, function(hit) hit$title, character(1))

    # Which item matched which value: the search does not say, so the statement
    # is read off the items themselves.
    # Wikidata mostly stores DOIs uppercased, but not always - the search is
    # case-insensitive and the stored value may not match the one asked for, so
    # the comparison is too. The key kept is the one the caller passed in.
    wanted <- stats::setNames(chunk, toupper(chunk))

    for (batch in split(ids, ceiling(seq_along(ids) / 50))) {
      entities <- wikidata_answer(wikibase_get(NULL, list(
        action = "wbgetentities", ids = paste(batch, collapse = "|"), props = "claims"
      ), api = WIKIDATA_API), "reading the items found")$entities
      for (id in names(entities)) {
        classes <- vapply(entities[[id]]$claims$P31 %||% list(), function(claim) {
          claim$mainsnak$datavalue$value$id %||% NA_character_
        }, character(1))
        if (any(classes %in% exclude)) next
        for (claim in entities[[id]]$claims[[property]]) {
          value <- claim$mainsnak$datavalue$value
          if (!is.character(value)) next
          key <- unname(wanted[toupper(value)])
          if (!is.na(key)) found[key] <- id
        }
      }
    }
  }
  found
}

#' Stop on an API answer that is an error
#'
#' An error answer has no search hits and no entities, which would otherwise
#' read as "no item": with Wikidata's search overloaded, an export once planned
#' to create 40 works and 24 certificates that were already there.
#'
#' @param answer the parsed API answer
#' @param what what was asked, for the message
#' @return `answer`, if it is not an error
#' @keywords internal
wikidata_answer <- function(answer, what) {
  code <- answer$error$code
  if (!is.null(code)) {
    stop("Wikidata answered ", code, " for ", what, ": ",
         answer$error$info %||% "no details", ". Nothing resolved, run this again later.",
         call. = FALSE)
  }
  answer
}

#' Whether a DOI resolves
#'
#' Asks the DOI resolver's handle API, which answers 200 for a registered DOI
#' and 404 for one that is not, without following the DOI to its landing page.
#'
#' @param doi the DOI, bare
#' @return `TRUE`, `FALSE`, or `NA` when the resolver could not be asked
#' @keywords internal
doi_registered <- function(doi) {
  response <- tryCatch(
    codecheck_GET(paste0("https://doi.org/api/handles/", utils::URLencode(doi, reserved = TRUE))),
    error = function(e) NULL)
  if (is.null(response)) return(NA)
  status <- httr::status_code(response)
  if (status == 200) TRUE else if (status == 404) FALSE else NA
}

#' Render one value as QuickStatements v1 writes it
#'
#' QuickStatements takes a statement's string value literally between its
#' enclosing quotes, so a quote inside it must not be escaped: the batch that
#' created the works stored the backslashes of `How close is \\"close\\"?` as
#' part of the title (Q141269461). A label or description is unescaped by
#' QuickStatements - the same item's label came out right - so those keep the
#' escaping.
#'
#' @param datatype the property's Wikibase datatype
#' @param value the value
#' @param escape whether to escape double quotes, for labels and descriptions
#' @return the value as a QuickStatements token
#' @keywords internal
quickstatements_value <- function(datatype, value, escape = FALSE) {
  if (escape) value <- gsub("\"", "\\\\\"", value)
  switch(
    datatype,
    "wikibase-item" = value,
    # Day precision, which is all a check date claims.
    time = paste0("+", value, "T00:00:00Z/11"),
    monolingualtext = paste0("en:\"", value, "\""),
    paste0("\"", value, "\"")
  )
}

#' The values the label and description templates of the model can use
#'
#' Mustache addresses a key by name and cannot express a space, so every column
#' is also offered under an underscored alias: "Certificate ID" is
#' `{{Certificate_ID}}` in the model's templates. `{{Publication}}` is the venue
#' of a check for a journal or a conference; a community or an institution does
#' not publish the checked work, so it is absent for those.
#'
#' @param row the register row
#' @return a named list
#' @keywords internal
entity_template_data <- function(row) {
  data <- as.list(row)
  data <- c(data, stats::setNames(data, gsub(" ", "_", names(data), fixed = TRUE)))
  if (isTRUE(data$Type %in% c("journal", "conference"))) data$Publication <- data$Venue
  data
}

#' The QuickStatements commands for one entity
#'
#' @param kind an entity kind
#' @param row the register row
#' @param qid the existing item to add to, or `NULL` to create one
#' @param resolve a function `(entity_kind, key) -> QID`
#' @return a character vector of commands, tab separated
#' @keywords internal
quickstatements_for_entity <- function(kind, row, qid = NULL, resolve = NULL) {
  model <- WIKIDATA_MODEL[[kind]]
  subject <- if (is.null(qid)) "LAST" else qid
  commands <- if (is.null(qid)) "CREATE" else character(0)

  render <- function(template) {
    if (is.null(template)) return(NULL)
    text <- trimws(whisker::whisker.render(template, entity_template_data(row)))
    if (!nzchar(text)) NULL else text
  }

  # Labels and descriptions only on a new item: an item that already exists has
  # a label somebody chose, and overwriting it is not this export's business.
  if (is.null(qid)) {
    label <- render(model$label)
    description <- render(model$description)
    if (!is.null(label)) {
      if (nchar(label) > 250) label <- paste0(substr(label, 1, 247), "...")
      commands <- c(commands, paste(subject, "Len", quickstatements_value("string", label, escape = TRUE), sep = "\t"))
    }
    if (!is.null(description)) {
      commands <- c(commands, paste(subject, "Den",
                                    quickstatements_value("string", description, escape = TRUE), sep = "\t"))
    }
  }

  reference <- character(0)
  for (block in WIKIDATA_REFERENCE) {
    values <- evaluate_model_value(block$value, row, resolve)
    if (length(values) == 0) next
    reference <- c(reference, block$property, quickstatements_value(block$datatype, values[1]))
  }

  for (statement in wikidata_statements(kind)) {
    values <- evaluate_model_value(statement$value, row, resolve)
    if (length(values) == 0) next

    qualifiers <- character(0)
    for (qualifier in statement$qualifiers) {
      qualifier_values <- evaluate_model_value(qualifier$value, row, resolve)
      if (length(qualifier_values) == 0) next
      qualifiers <- c(qualifiers, qualifier$property,
                      quickstatements_value(qualifier$datatype, qualifier_values[1]))
    }

    for (value in values) {
      commands <- c(commands, paste(c(
        subject, statement$property, quickstatements_value(statement$datatype, value),
        qualifiers, reference
      ), collapse = "\t"))
    }
  }
  commands
}

#' What an entity kind is called outside the model
#'
#' The model's `paper` kind is a checked *work*, which is what the register, the
#' certificates and every message here call it. Anything a person reads or types
#' - a batch file name, a count in a warning - uses this rather than the kind.
#'
#' @param kind an entity kind
#' @return the noun, singular
#' @keywords internal
wikidata_kind_noun <- function(kind) {
  nouns <- c(paper = "work")
  if (kind %in% names(nouns)) unname(nouns[kind]) else kind
}

#' Name of the QuickStatements batch for an entity kind
#'
#' This is what a person types when recording a batch they pasted by hand, so it
#' is named after what the batch contains.
#'
#' @param kind an entity kind
#' @return the batch name, without the `.qs` extension
#' @keywords internal
wikidata_batch_name <- function(kind) {
  paste0("wikidata-", wikidata_kind_noun(kind), "s")
}

#' Whether a batch of creates would repeat one that was already submitted
#'
#' QuickStatements' `CREATE` has no idempotency and Wikidata will not stop a
#' second paste: running the works batch twice makes a second item for every
#' work, which then has to be merged by hand. The dangerous moment is narrow and
#' predictable - a batch has been submitted, and the entities it created still
#' do not resolve, either because the index has not caught up or because the
#' batch failed. Either way the answer is to wait and look, not to paste again.
#'
#' @param kind the entity kind the batch is for
#' @param creates how many entities the new batch would create
#' @param log_file the edit log to consult
#' @return the time of the last submission that looks unaccounted for, or `NA`
#' @keywords internal
wikidata_batch_conflict <- function(kind, creates, log_file = NULL) {
  if (creates == 0) return(NA_character_)
  log <- wikibase_log_read(log_file)
  if (nrow(log) == 0) return(NA_character_)

  # A split batch is several numbered batches in the log; any of them having
  # been submitted is the situation this guards against.
  batch <- wikidata_batch_name(kind)
  part <- log$batch == batch | startsWith(log$batch, paste0(batch, "-"))
  submitted <- log[which(part & log$status == "submitted"), ]
  if (nrow(submitted) == 0) return(NA_character_)
  submitted$time[nrow(submitted)]
}

#' Resolve the register against Wikidata
#'
#' The part of [preview_wikidata_export()] that only reads: which checked works
#' and certificates exist on Wikidata, and the QuickStatements commands that
#' would create the rest. Shared with [publish_wikibase_pages()], which needs
#' the same answer without writing any batch files.
#'
#' @param records the output of [read_register_records()]
#' @param method how to resolve against Wikidata, see [preview_wikidata_export()]
#' @return a `data.frame` with one row per entity - `kind`, `key`, `wikidata`,
#'   `action` and `commands` - with the batches attached as `"batches"` and the
#'   resolved items as `"known"`
#' @keywords internal
wikidata_export_plan <- function(records, method = c("search", "sparql")) {
  method <- match.arg(method)
  rows <- wikibase_export_rows(records)
  # On Wikidata a collision is unrecoverable: the item that loses is gone, and
  # nothing records that it was ever there.
  check_export_keys(rows, kinds = c("paper", "certificate"))

  planned <- list()
  batches <- list()
  known <- list()

  # Venues are resolved but never created here: a journal item belongs to the
  # community that maintains it. Resolving them is still worth a query, because
  # a work this export creates should say where it appeared, and most journals
  # do have an item.
  issns <- unique(stats::na.omit(c(records$certificates$`Work ISSN`,
                                   records$other_works$`Work ISSN`)))
  if (length(issns) > 0) {
    known$venue <- wikidata_resolve("venue", issns, method = method)
    cli::cli_alert_info("venue: {length(issns)} publication{?s} in the register, {length(known$venue)} on Wikidata")
  }

  for (kind in c("paper", "certificate")) {
    if (!wikidata_creates(kind, "wikidata")) next
    table <- rows[[kind]]
    keys <- wikibase_key_column(table, kind)
    existing <- wikidata_resolve(kind, keys, method = method)
    known[[kind]] <- existing
    cli::cli_alert_info(
      "{kind}: {length(keys)} in the register, {sum(keys %in% names(existing))} already on Wikidata"
    )

    resolve <- function(entity_kind, key) {
      model <- WIKIDATA_MODEL[[entity_kind]]$resolve
      value <- wikidata_transform(key, model$transform)
      if (length(value) == 0 || is.na(value[1])) return(NA_character_)
      unname((known[[entity_kind]] %||% character(0))[value[1]])
    }

    commands <- character(0)
    for (i in seq_len(nrow(table))) {
      key <- keys[i]
      if (is.na(key)) next
      qid <- unname(existing[key])
      row <- table[i, , drop = FALSE]
      # A DOI that does not resolve yet - the register often holds a paper
      # before its publisher has registered the DOI - is not created: a bot
      # removes it from the item as invalid, and the item is then lost to an
      # export that finds works by their DOI. 2026-025's work was created on
      # 2026-10-07, its DOI removed on 2026-10-11 and registered on 2026-10-16.
      held <- is.na(qid) && !isTRUE(doi_registered(key))
      # An item that exists already keeps its statements: this preview is about
      # what is missing, not about re-asserting what Wikidata has.
      entity_commands <- if (is.na(qid) && !held) {
        quickstatements_for_entity(kind, row, qid = NULL, resolve = resolve)
      } else {
        character(0)
      }
      commands <- c(commands, entity_commands)
      planned[[length(planned) + 1]] <- data.frame(
        kind = kind, key = key, wikidata = qid %||% NA_character_,
        action = if (!is.na(qid)) "exists" else if (held) "held" else "create",
        commands = length(entity_commands), stringsAsFactors = FALSE
      )
    }
    batches[[kind]] <- commands
  }

  out <- do.call(rbind, planned)
  rownames(out) <- NULL
  attr(out, "batches") <- batches
  attr(out, "known") <- known
  out
}

#' Preview the export to Wikidata
#'
#' Resolves every checked work and certificate against Wikidata, works out what
#' exists and what would be created, and writes the QuickStatements batches a
#' person would paste in. Nothing is sent: Wikidata is written by hand, and this
#' is what makes that hand-work reviewable beforehand.
#'
#' Two batches, in order. The checked works come first, because QuickStatements
#' can only refer to an item it just created as `LAST`, so a certificate can
#' only name a work that already has a QID. After the works batch has run,
#' generate the preview again: the works then resolve, and the certificates get
#' their `review of` statements.
#'
#' @param dir the register repository to read from
#' @param out_dir where to write the `.qs` batches
#' @param log_file where to append the edit log, or `NULL` for the option
#' @param records already-read records, as from [read_register_records()]
#' @param publish also write the preview onto the CODECHECK Wikibase, as
#'   `Project:Wikidata export`; needs `WIKIBASE_USER`/`WIKIBASE_TOKEN`
#' @param method how to resolve against Wikidata: `"search"` (the default) asks
#'   the Action API, which indexes a new item within minutes and sees every
#'   graph; `"sparql"` asks the query service, which is hours behind and only
#'   sees the graph the entity kind is served from
#' @param force write a batch of creates even when the log says a batch of the
#'   same name was already submitted - see [wikidata_batch_conflict()]
#' @return a `data.frame` with one row per entity, invisibly, saying whether it
#'   exists on Wikidata and how many commands it contributes
#' @examples
#' \dontrun{
#' preview_wikidata_export("../register")
#' }
#' @export
preview_wikidata_export <- function(dir = "../register", out_dir = ".",
                                    log_file = NULL, records = NULL,
                                    publish = FALSE,
                                    method = c("search", "sparql"),
                                    force = FALSE) {
  method <- match.arg(method)
  cli::cli_h2("What the export to Wikidata would look like")

  if (is.null(records)) records <- read_register_records(dir)
  out <- wikidata_export_plan(records, method = method)
  batches <- attr(out, "batches")
  known <- attr(out, "known")
  rows <- wikibase_export_rows(records)

  for (kind in names(batches)) {
    if (length(batches[[kind]]) == 0) {
      # A batch with nothing left to create has been run. Leaving the file from
      # the run behind is the whole duplicate-paste hazard sitting on disk with
      # a name that says paste me, so it goes.
      base <- wikidata_batch_name(kind)
      stale <- list.files(out_dir, pattern = paste0("^", base, "(-[0-9]+)?\\.qs$"),
                          full.names = TRUE)
      if (length(stale) > 0) {
        file.remove(stale)
        cli::cli_alert_info(
          "Nothing left to create for {wikidata_kind_noun(kind)}s: removed {length(stale)} batch file{?s} that {?has/have} already been run"
        )
      }
      next
    }
    creates <- sum(out$action == "create" & out$kind == kind)
    conflict <- if (force) NA_character_ else wikidata_batch_conflict(kind, creates, log_file)
    if (!is.na(conflict)) {
      # Plain R rather than cli's pluralisation: an interpolated noun resets the
      # quantity {?s} would agree with, so it reads "90 work".
      singular <- wikidata_kind_noun(kind)
      noun <- if (creates == 1) singular else paste0(singular, "s")
      cli::cli_alert_danger(
        "Not writing the {singular} batch: one was submitted at {conflict}, and {creates} {noun} still do not resolve."
      )
      cli::cli_alert_info(
        "Either the search index has not caught up - wait and run this again - or that batch failed, which its QuickStatements page will say. Pasting it again would create every one of them a second time."
      )
      cli::cli_alert_info("Pass {.code force = TRUE} once you know which it was.")
      next
    }
    quickstatements_write(batches[[kind]], wikidata_batch_name(kind),
                          dir = out_dir, target = "wikidata", file = log_file)
  }

  certificates <- out[which(out$kind == "certificate"), ]
  papers <- out[which(out$kind == "paper"), ]
  unlinked <- sum(vapply(seq_len(nrow(rows$certificate)), function(i) {
    key <- wikidata_transform(rows$certificate$`Work reference`[i], "doi")
    is.na(key) || !key %in% names(known$paper %||% character(0))
  }, logical(1)))

  cli::cli_alert_success("{sum(papers$action == 'create')} work{?s} to create, {sum(papers$action == 'exists')} already on Wikidata")
  cli::cli_alert_success("{sum(certificates$action == 'create')} certificate{?s} to create, {sum(certificates$action == 'exists')} already there")
  held <- out[which(out$action == "held"), ]
  if (nrow(held) > 0) {
    cli::cli_alert_warning("Held back, their DOI does not resolve (yet): {.val {held$key}}")
    cli::cli_alert_info("A bot removes an unregistered DOI from an item; run this again once the publisher has registered it")
  }
  if (unlinked > 0 && sum(papers$action == "create") > 0) {
    cli::cli_alert_warning("{unlinked} certificate{?s} cannot state {.emph review of} until the works batch has run")
    cli::cli_alert_info("Run the works batch first, then generate this again: QuickStatements can only refer to an item it just created")
  } else if (unlinked > 0) {
    # Every work that can be resolved has been. What is left cannot be fixed by
    # running anything again: these certificates name a work with no DOI, and
    # the DOI is what the export resolves on.
    cli::cli_alert_warning("{unlinked} certificate{?s} cannot state {.emph review of}: the checked work has no DOI to resolve on")
    cli::cli_alert_info("Nothing to re-run - give those works a DOI in the register, or add the statement by hand later")
  }

  if (publish) {
    write_wikibase_pages(wikibase_session(), list(wikidata_export = wikidata_preview_wikitext(
      out, records$certificates, batches,
      submitted = wikidata_submitted_batches(log_file),
      register_qids = read_register_wikidata(dir)
    )), summary = "generated by codecheck::preview_wikidata_export()", log_file = log_file)
  }

  invisible(out)
}

#' The wiki page showing the state of the Wikidata export
#'
#' The Wikibase mirror is where this work can be looked at by somebody who does
#' not run R, so the export's state belongs there too: which certificates and
#' checked works have items on Wikidata, which are still to be created, the
#' commands for those, and the batches that have already run. The page says
#' which of those stages the export is at, so that it stays true after the
#' batches have been pasted rather than describing the export as it was before.
#'
#' @param preview the table [wikidata_export_plan()] built
#' @param certificates the certificate rows, one table row each
#' @param batches the QuickStatements batches, as attached to the preview
#' @param submitted the batches recorded as run, see
#'   [wikidata_submitted_batches()]
#' @param register_qids the certificates' items as `register.csv` records them,
#'   see [read_register_wikidata()]; empty to leave the column out
#' @param generated_at the timestamp to stamp the page with
#' @return the page's wikitext
#' @keywords internal
wikidata_preview_wikitext <- function(preview, certificates, batches,
                                      submitted = NULL,
                                      register_qids = character(0),
                                      generated_at = Sys.time()) {
  text <- function(x) if (is.null(x) || length(x) == 0 || is.na(x[1])) "" else as.character(x)[1]
  wikidata_link <- function(qid) paste0("[https://www.wikidata.org/wiki/", qid, " ", qid, "]")
  # A pipe would end the table cell it is written in.
  cell <- function(x) gsub("|", "&#124;", text(x), fixed = TRUE)

  papers <- preview[which(preview$kind == "paper"), ]
  certs <- preview[which(preview$kind == "certificate"), ]
  by_paper <- stats::setNames(seq_len(nrow(papers)), papers$key)
  # A certificate is keyed on the DOI of its report, which is what the model
  # resolves it by - see WIKIDATA_MODEL$certificate$resolve.
  by_cert <- stats::setNames(seq_len(nrow(certs)), certs$key)

  # What the export did, or would do, for one entity: the item Wikidata holds
  # for it, or the fact that this run would create one.
  status <- function(rows, i) {
    if (length(i) == 0 || is.na(i)) return("&mdash;")
    if (rows$action[i] == "exists") wikidata_link(rows$wikidata[i])
    else if (rows$action[i] == "held") "held: DOI not registered yet" else "'''to create'''"
  }

  # Whether register.csv records the item Wikidata holds for the certificate -
  # the register is what the certificate pages link from, so a missing or
  # different QID there is a certificate page linking nothing, or the wrong item.
  in_register <- function(id, cert) {
    recorded <- unname(register_qids[id])
    found <- if (length(cert) == 0 || is.na(cert) || certs$action[cert] != "exists") NA else certs$wikidata[cert]
    if (is.na(found)) return(if (is.na(recorded)) "&mdash;" else recorded)
    if (is.na(recorded)) return("'''missing'''")
    if (identical(recorded, found)) "yes" else paste0("'''differs''': ", recorded)
  }
  with_register <- length(register_qids) > 0

  rows <- lapply(seq_len(nrow(certificates)), function(i) {
    source <- certificates[i, ]
    work <- wikidata_transform(text(source$`Work reference`), "doi")
    cert <- unname(by_cert[wikidata_transform(text(source$Report), "doi")])
    c(
      cell(source$`Certificate ID`),
      if (is.na(work)) "&mdash;" else paste0("[https://doi.org/", work, " ", work, "]"),
      substr(cell(source$Title), 1, 80),
      cell(source$Venue),
      if (is.na(work)) "&mdash;" else status(papers, unname(by_paper[work])),
      status(certs, cert),
      if (with_register) in_register(text(source$`Certificate ID`), cert)
    )
  })

  on_wikidata <- sum(preview$action == "exists")
  to_create <- sum(preview$action == "create")
  no_work <- sum(is.na(wikidata_transform(certificates$`Work reference`, "doi")))
  stage <- if (on_wikidata == 0) {
    "'''Nothing has been sent yet.''' The tables below are what the export would do."
  } else if (to_create > 0) {
    paste0("'''The export has partly run.''' ", on_wikidata, " items are on Wikidata, and ",
           to_create, " are still to be created by the batches below.")
  } else {
    paste("'''The export has run.''' Every certificate, and every checked work with a DOI,",
          "has an item on Wikidata.")
  }

  example <- utils::head(if (length(batches$certificate %||% character(0)) > 0) {
    batches$certificate
  } else {
    batches$paper %||% character(0)
  }, 16)

  submitted <- submitted %||% data.frame()
  batch_rows <- lapply(seq_len(nrow(submitted)), function(i) {
    record <- text(submitted$id[i])
    c(
      sub("^([0-9-]+)T([0-9]{2}:[0-9]{2}).*$", "\\1 \\2", text(submitted$time[i])),
      paste0("<code>", cell(submitted$batch[i]), "</code>"),
      if (grepl("^https?://", record)) paste0("[", record, " record]") else "&mdash;",
      cell(submitted$detail[i])
    )
  })

  table <- function(header, rows) {
    c(paste0("! ", paste(header, collapse = " !! ")),
      unlist(lapply(rows, function(row) c("|-", paste0("| ", paste(row, collapse = " || "))))))
  }

  c(
    "The export of the CODECHECK certificates, and the works they check, to Wikidata,",
    "generated by <code>codecheck::preview_wikidata_export()</code> from the same model",
    "this instance is built from",
    "([https://github.com/codecheckers/register/issues/50 register#50]). Nothing is",
    "written to Wikidata from here: the batches are pasted into",
    "[https://quickstatements.toolforge.org/ QuickStatements] by a person, under their",
    "own account, which is what keeps this within bot policy without running a bot.",
    "",
    stage,
    if (no_work > 0) c("", paste0(
      no_work, if (no_work == 1) " certificate checks a work" else " certificates check works",
      " with no DOI, which cannot be resolved on Wikidata, so ",
      if (no_work == 1) "its certificate states" else "their certificates state",
      " no ''review of''."
    )),
    "",
    "== Where the export stands ==",
    "",
    "{| class=\"wikitable\"",
    "! Entity !! On Wikidata !! Still to create !! Commands",
    "|-",
    paste0("| checked works || ", sum(papers$action == "exists"), " || ",
           sum(papers$action == "create"), " || ", length(batches$paper %||% character(0))),
    "|-",
    paste0("| certificates || ", sum(certs$action == "exists"), " || ",
           sum(certs$action == "create"), " || ", length(batches$certificate %||% character(0))),
    "|}",
    "",
    "Only certificates and the works they check are created on Wikidata. The people",
    "and venues a certificate refers to are resolved against items the communities",
    "that own them maintain, and are mirrored on this instance instead.",
    "",
    if (to_create > 0) c(
      "=== The order matters ===",
      "",
      "QuickStatements can only refer to an item it has just created, as <code>LAST</code>,",
      "so a certificate cannot name a work created in the same batch. The works batch",
      "runs first; the preview is then generated again, and the certificates get their",
      "''review of'' statements pointing at the new items.",
      ""
    ),
    "== Certificates and the works they check ==",
    "",
    "One row per certificate: the item Wikidata holds for the work it checked, and the",
    "item for the certificate itself.",
    if (with_register) c(
      "The last column says whether <code>register.csv</code> records that item, which is",
      "what the certificate's page in the register links to."
    ),
    "",
    "{| class=\"wikitable sortable\"",
    table(c("Certificate", "Checked work", "Title", "Venue", "Wikidata work",
            "Wikidata certificate", if (with_register) "In register.csv"), rows),
    "|}",
    "",
    if (nrow(submitted) > 0) c(
      "== Batches run ==",
      "",
      "The batches recorded as run on Wikidata, oldest first, each with the",
      "QuickStatements or EditGroups record of what it did.",
      "",
      "{| class=\"wikitable\"",
      table(c("Submitted", "Batch", "Record", "Note"), batch_rows),
      "|}",
      ""
    ),
    if (length(example) > 0) c(
      "== What the commands look like ==",
      "",
      "The first item of the next batch, as pasted:",
      "",
      "<pre>",
      gsub("\t", "    ", example),
      "</pre>",
      ""
    ),
    paste0("Generated ", format(generated_at, "%Y-%m-%d %H:%M:%S %Z"), "."),
    ""
  )
}

#' Check what actually arrived on Wikidata
#'
#' The step after a batch has run, and the one that proves the model's central
#' decision worked: a certificate and the work it reviews have to be in the
#' *same* graph of the split query service, or a query cannot join them. The
#' search index says whether an item exists; only SPARQL says whether it is
#' reachable from the graph its certificate lives in.
#'
#' Run it after the query service has caught up - hours rather than minutes,
#' and the scholarly endpoint is the slower of the two. An item that exists but
#' is not yet visible here is a lag, not a failure; the same result days later
#' is a failure.
#'
#' @param dir the register repository to read from
#' @param records already-read records, as from [read_register_records()]
#' @param update_register whether to write the items found back into
#'   `register.csv`, see [update_register_wikidata()]. Off by default: this is
#'   a check, and editing the register is a separate decision.
#' @return a `data.frame` with one row per certificate, invisibly: its
#'   certificate ID, its report DOI, its item if it has one, whether the query
#'   service can see it, and the work it states `review of` on
#' @examples
#' \dontrun{
#' verify_wikidata_export("../register")
#' }
#' @export
verify_wikidata_export <- function(dir = "../register", records = NULL,
                                  update_register = FALSE) {
  cli::cli_h2("Checking what arrived on Wikidata")

  if (is.null(records)) records <- read_register_records(dir)
  rows <- wikibase_export_rows(records)
  keys <- wikibase_key_column(rows$certificate, "certificate")
  keys <- stats::na.omit(keys)

  # Two questions, two sources: does the item exist at all, and can a query
  # reach it from the graph its certificate is in.
  existing <- wikidata_resolve("certificate", keys, method = "search")

  joined <- stats::setNames(character(0), character(0))
  visible <- character(0)
  for (chunk in wikibase_values_chunks(keys, size = 60)) {
    query <- paste0(
      "SELECT ?item ?doi ?paper WHERE { VALUES ?doi { ", chunk, " } ",
      "?item wdt:P356 ?doi. OPTIONAL { ?item wdt:P6977 ?paper } }"
    )
    result <- wikibase_sparql(query, "scholarly")
    if (nrow(result) == 0) next
    visible <- c(visible, result$doi)
    reviewed <- result[!is.na(result$paper), ]
    if (nrow(reviewed) > 0) joined[reviewed$doi] <- sub("^.*/", "", reviewed$paper)
  }

  out <- data.frame(
    certificate = rows$certificate$`Certificate ID`[match(keys, wikibase_key_column(rows$certificate, "certificate"))],
    doi = keys,
    item = unname(existing[keys]),
    in_scholarly_graph = keys %in% visible,
    review_of = unname(joined[keys]),
    stringsAsFactors = FALSE
  )
  rownames(out) <- NULL

  cli::cli_alert_info("{sum(!is.na(out$item))} of {nrow(out)} certificate{?s} exist on Wikidata")
  cli::cli_alert_info("{sum(out$in_scholarly_graph)} visible in the scholarly graph")
  cli::cli_alert_info("{sum(!is.na(out$review_of))} state {.emph review of} on the work they checked")

  missing_graph <- out$doi[!is.na(out$item) & !out$in_scholarly_graph]
  if (length(missing_graph) > 0) {
    cli::cli_alert_warning(
      "{length(missing_graph)} certificate{?s} exist but are not in the scholarly graph. If the query service has caught up, check that each carries P13046 - that statement is what puts it there."
    )
  }
  unlinked <- out$doi[!is.na(out$item) & is.na(out$review_of)]
  if (length(unlinked) > 0) {
    cli::cli_alert_warning("{length(unlinked)} certificate{?s} state no {.emph review of}: the work they checked has no item, or the certificates batch ran before the works batch")
  }
  if (isTRUE(update_register)) update_register_wikidata(dir, out)

  if (all(!is.na(out$item)) && all(out$in_scholarly_graph) && all(!is.na(out$review_of))) {
    cli::cli_alert_success("Every certificate is on Wikidata, in the scholarly graph, linked to the work it checked")
  }

  invisible(out)
}

#' Record the certificates' Wikidata items in register.csv
#'
#' The QID is the one fact about a certificate that only Wikidata can tell us,
#' and it is what a landing page needs to link the record it exported. Nothing
#' in the pipeline can re-derive it offline, so it is written back into the
#' register - the register is the authority, and a fact that lives only in a
#' query result is a fact the next render loses.
#'
#' Edited line by line rather than read and rewritten as a table: `register.csv`
#' holds a commented-out row (a check that was withdrawn), and a
#' `read.csv()`/`write.csv()` round trip would silently drop it along with any
#' other comment.
#'
#' Only cells with a QID are filled: a certificate not yet on Wikidata keeps an
#' empty cell rather than losing one it already had.
#'
#' @param dir the register repository holding `register.csv`
#' @param verified the table [verify_wikidata_export()] built, needing its
#'   `certificate` and `item` columns
#' @return the number of rows changed, invisibly
#' @keywords internal
update_register_wikidata <- function(dir, verified) {
  path <- file.path(dir, "register.csv")
  if (!file.exists(path)) stop("No register.csv in '", dir, "'")

  lines <- readLines(path)
  is_data <- !grepl("^\\s*(#|$)", lines)
  if (!any(is_data)) stop("register.csv holds no rows")
  header_at <- which(is_data)[1]

  header <- strsplit(lines[header_at], ",", fixed = TRUE)[[1]]
  rows_at <- setdiff(which(is_data), header_at)

  # The file is plain comma-separated with no quoting; a quoted field holding a
  # comma would split into more fields than the header has, and editing on that
  # basis would corrupt the register, so refuse instead. Fewer fields is not a
  # symptom of the same thing: strsplit() drops trailing empty ones, which is
  # exactly what a row whose QID is still unknown looks like.
  widths <- vapply(lines[rows_at], function(line) {
    length(strsplit(line, ",", fixed = TRUE)[[1]])
  }, integer(1), USE.NAMES = FALSE)
  if (any(widths > length(header))) {
    stop("register.csv has rows that split into more than ", length(header),
         " fields; refusing to edit it")
  }

  column <- match(WIKIDATA_REGISTER_COLUMN, header)
  if (is.na(column)) {
    header <- c(header, WIKIDATA_REGISTER_COLUMN)
    column <- length(header)
    lines[rows_at] <- paste0(lines[rows_at], ",")
    lines[header_at] <- paste(header, collapse = ",")
  }

  known <- stats::setNames(verified$item, verified$certificate)
  known <- known[!is.na(known)]

  changed <- 0
  for (at in rows_at) {
    fields <- strsplit(lines[at], ",", fixed = TRUE)[[1]]
    length(fields) <- length(header)
    fields[is.na(fields)] <- ""
    qid <- unname(known[fields[1]])
    if (is.na(qid) || identical(qid, fields[column])) next
    fields[column] <- qid
    lines[at] <- paste(fields, collapse = ",")
    changed <- changed + 1
  }

  if (changed > 0) writeLines(lines, path)
  cli::cli_alert_success("{changed} certificate{?s} recorded in {.file {path}}")
  invisible(changed)
}
