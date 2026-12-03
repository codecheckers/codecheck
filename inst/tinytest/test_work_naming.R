# The register calls the checked item a "work"; no page template shows "paper"
# to a reader. Placeholders such as $paper_title$ fill in data from the
# codecheck.yml `paper:` key and are not visible text.

tinytest::using(ttdo)

templates_dir <- system.file("extdata", "templates", package = "codecheck")
page_dirs <- c("cert", "general", "non_reg_tables", "reg_tables")
template_files <- list.files(file.path(templates_dir, page_dirs),
                             pattern = "\\.(html|md)$", full.names = TRUE)
expect_true(length(template_files) > 0, info = "page templates found")

for (template_file in template_files) {
  text <- paste(readLines(template_file, warn = FALSE), collapse = "\n")
  text <- gsub("\\$paper_[a-z_]+\\$", "", text)
  expect_false(grepl("\\bpapers?\\b", text, ignore.case = TRUE, perl = TRUE),
               info = paste(basename(template_file), "says \"work\", not \"paper\""))
}
