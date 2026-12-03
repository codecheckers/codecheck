# The "Works authored" table on a person or organisation page links each row
# to its certificate page, as the "Checks conducted" table does.

tinytest::using(ttdo)

config_path <- system.file("extdata", "config.R", package = "codecheck")
if (config_path == "" || !file.exists(config_path)) {
  exit_file("Package not installed properly")
}
source(config_path)

rows <- data.frame(
  Certificate = c("[2024-001](../../certs/2024-001/)", "[2024-002](../../certs/2024-002/)"),
  Report = c("[report](https://doi.org/10.5281/zenodo.1)", "[report](https://doi.org/10.5281/zenodo.2)"),
  `Work title` = c("[Authored work](../../works/10.1/a/)", "[Checked work](../../works/10.1/b/)"),
  Venue = c("Journal", "Journal"),
  Type = c("journal", "journal"),
  `Check date` = c("2024-01-01", "2024-02-01"),
  Role = c("author", "codechecker"),
  Person = c("A B", "A B"),
  check.names = FALSE, stringsAsFactors = FALSE
)

table_section <- function(md, heading) {
  start <- grep(heading, md, fixed = TRUE)
  after <- seq(start + 1, length(md))
  header <- md[after[startsWith(md[after], "|")][1]]
  trimws(strsplit(header, "|", fixed = TRUE)[[1]])
}

person_md <- codecheck:::create_persons_md_table(
  rows[, setdiff(names(rows), "Person")],
  list(name = "A B", slug_name = "0000-0000-0000-0000", subcat = NULL))
authored_header <- table_section(person_md, "## Works authored")
expect_equal(authored_header[2], "Certificate",
             info = "person page: Works authored starts with the Certificate column")
expect_true(any(grepl("[2024-001](../../certs/2024-001/)", person_md, fixed = TRUE)),
            info = "person page: authored row links to its certificate page")

org_md <- codecheck:::create_organisations_md_table(
  rows, list(name = "Org", slug_name = "org", subcat = NULL))
expect_equal(table_section(org_md, "## Works authored")[2], "Certificate",
             info = "organisation page: Works authored starts with the Certificate column")
