# Checks the software metadata files against DESCRIPTION, the source of truth:
#
# * codemeta.json is what codemetar generates from DESCRIPTION now (no drift);
# * CITATION.cff is valid CFF 1.2.0, names the authors of DESCRIPTION (by ORCID)
#   and the version of the last release.
#
# Run from the package root: Rscript tools/check_metadata.R
# Needs codemetar and cffr. Regenerate codemeta.json with
#   Rscript -e 'source("tools/check_metadata.R"); write_package_codemeta()'
# CI: .github/workflows/metadata.yaml. These files are not part of the built
# package (.Rbuildignore), so the package's tinytest suite cannot see them.

# The options both the file and the check use: no file size (it counts whatever
# lies in the working copy, such as built tarballs) and the default branch
# (codemetar links NEWS.md on "main" otherwise)
codemeta_options <- function() {
  options(codemeta_branch = "master")
}

write_package_codemeta <- function(path = "codemeta.json") {
  codemeta_options()
  # write_codemeta() takes `path` relative to the package, and so cannot write
  # to a temporary file; this writes what it writes, wherever `path` is
  jsonlite::write_json(codemetar::create_codemeta(".", use_filesize = FALSE, verbose = FALSE),
                       path, pretty = TRUE, auto_unbox = TRUE)
}

check_codemeta <- function() {
  fresh <- tempfile(fileext = ".json")
  on.exit(unlink(fresh))
  write_package_codemeta(fresh)
  committed <- jsonlite::read_json("codemeta.json")
  regenerated <- jsonlite::read_json(fresh)
  # the R version the file was generated with, not a property of the package
  committed$runtimePlatform <- regenerated$runtimePlatform <- NULL
  # codemetar ignores use_filesize = FALSE: codemeta::write_codemeta() always
  # adds the size of whatever lies in the working copy (built tarballs, check
  # directories), so it differs between any two checkouts
  # TODO: link the upstream issue once filed at https://github.com/ropensci/codemetar/issues
  committed$fileSize <- regenerated$fileSize <- NULL
  if (!identical(committed, regenerated)) {
    differing <- union(setdiff(names(committed), names(regenerated)),
                       Filter(function(n) !identical(committed[[n]], regenerated[[n]]),
                              names(regenerated)))
    return(paste0("codemeta.json differs from DESCRIPTION in: ",
                  paste(differing, collapse = ", "),
                  "; regenerate it with write_package_codemeta()"))
  }
  character(0)
}

check_citation_cff <- function() {
  problems <- character(0)
  if (!isTRUE(cffr::cff_validate("CITATION.cff", verbose = FALSE))) {
    problems <- c(problems, "CITATION.cff is not valid CFF, see cffr::cff_validate(\"CITATION.cff\")")
  }
  cff <- yaml::read_yaml("CITATION.cff")
  description <- desc::desc("DESCRIPTION")

  orcid <- function(x) sub("^https?://orcid.org/", "", x)
  cff_orcids <- vapply(cff$authors, function(a) orcid(a$orcid %||% NA_character_), character(1))
  description_orcids <- vapply(description$get_authors(), function(p) {
    unname(p$comment[["ORCID"]] %||% NA_character_)
  }, character(1))
  if (!setequal(cff_orcids, description_orcids)) {
    problems <- c(problems, paste0(
      "CITATION.cff authors (ORCID) differ from DESCRIPTION: ",
      "only in CITATION.cff: ", toString(setdiff(cff_orcids, description_orcids)), "; ",
      "only in DESCRIPTION: ", toString(setdiff(description_orcids, cff_orcids))))
  }

  # CITATION.cff describes the last release: 0.35.0 while DESCRIPTION is 0.35.0.9000
  release <- sub("\\.9[0-9]{3}$", "", as.character(description$get_version()))
  if (!identical(as.character(cff$version), release)) {
    problems <- c(problems, paste0("CITATION.cff has version ", cff$version,
                                   ", the release in DESCRIPTION is ", release))
  }
  problems
}

`%||%` <- function(x, y) if (is.null(x)) y else x

if (sys.nframe() == 0L) {
  problems <- c(check_codemeta(), check_citation_cff())
  if (length(problems) > 0) {
    message(paste("✖", problems, collapse = "\n"))
    quit(status = 1)
  }
  message("✔ codemeta.json and CITATION.cff match DESCRIPTION")
}
