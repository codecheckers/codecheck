# The abstract is inserted into the certificate page as it is: its backslashes,
# e.g. of LaTeX maths, are not escapes of a regular expression replacement.

library(codecheck)
source(system.file("extdata", "config.R", package = "codecheck"))

abstract <- "We estimate $\\alpha \\leq 0.5$ for 10\\% of \\1 cases."
page <- codecheck:::add_abstract(
  "unused", "<i>$abstract_source$</i> <p>$abstract_content$</p>",
  abstract_data = list(source = "CrossRef", text = abstract))

expect_true(grepl(paste0("<p>", abstract, "</p>"), page, fixed = TRUE))

# Pandoc keeps them too: maths is typeset, other TeX commands stay as text
if (rmarkdown::pandoc_available()) {
  dir <- tempfile("codecheck_abstract")
  dir.create(file.path(dir, "page"), recursive = TRUE)
  old_wd <- setwd(dir)
  file.create(file.path("page", c("index_header.html", "index_prefix.html", "index_postfix.html")))
  codecheck:::generate_html_document_yml("page", md_extensions = "-raw_tex")
  writeLines("<p>We find $\\alpha$ with \\emph{care}.</p>", "page/temp.md")
  # resolved here: render() evaluates its arguments in the directory of the input
  yaml_path <- normalizePath("page/html_document.yml")
  rmarkdown::render("page/temp.md", output_file = "index.html",
                    output_yaml = yaml_path, quiet = TRUE)
  html <- paste(readLines("page/index.html"), collapse = " ")
  setwd(old_wd)
  expect_true(grepl("\\emph{care}", html, fixed = TRUE))
  expect_true(grepl("\u03b1", html, fixed = TRUE))
  unlink(dir, recursive = TRUE)
}
