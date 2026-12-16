# Tests for parsing the Repository column of register.csv, see
# parse_repository_spec(). No network needed.

library(codecheck)
parse <- codecheck:::parse_repository_spec

# Test 1: a specification without a directory ----
expect_equal(parse("github::codecheckers/Piccolo-2020"),
             c(type = "github", repo = "codecheckers/Piccolo-2020",
               project = "codecheckers/Piccolo-2020", path = ""))
expect_equal(parse("osf::ABC12")[["project"]], "ABC12")
expect_equal(parse("gitlab::cdchck/group/paper")[["project"]], "cdchck/group/paper")

# Test 2: the directory is apart from the project, and repo stays as written ----
expect_equal(parse("github::reproducible-agile/reviews-2025|reports/08"),
             c(type = "github", repo = "reproducible-agile/reviews-2025|reports/08",
               project = "reproducible-agile/reviews-2025", path = "reports/08"))
# only the first | separates
expect_equal(parse("github::org/paper|a|b")[["path"]], "a|b")
# nothing after it is no directory
expect_equal(parse("github::org/paper|")[["path"]], "")
expect_equal(parse("github::org/paper|")[["project"]], "org/paper")

# Test 3: malformed specifications are still errors ----
for (malformed in c("", "org/paper", "github::", "svn::org/paper", "a::b::c")) {
  expect_error(parse(malformed), pattern = "Malformed|Unsupported", info = malformed)
}

# Test 4: a GitHub repo spec in its parts ----
split_spec <- codecheck:::split_github_repo_spec
expect_equal(split_spec("org/paper"), list(org = "org", repo = "paper", path = ""))
expect_equal(split_spec("org/paper|reports/08"),
             list(org = "org", repo = "paper", path = "reports/08"))
expect_error(split_spec("org"), pattern = "Incomplete repo specification")
# a slash in the directory does not make up for a missing repository
expect_error(split_spec("org|reports/08"), pattern = "Incomplete repo specification")

# Test 5: the web address of a repository, with its directory ----
source(system.file("extdata", "config.R", package = "codecheck"))
url <- codecheck:::repository_url
expect_equal(url("github::codecheckers/Piccolo-2020"), "https://github.com/codecheckers/Piccolo-2020")
expect_equal(url("github::reproducible-agile/reviews-2026|reports/007"),
             "https://github.com/reproducible-agile/reviews-2026/tree/HEAD/reports/007")
expect_equal(url("gitlab::cdchck/group/paper"), "https://gitlab.com/cdchck/group/paper")
expect_equal(url("gitlab::cdchck/paper|check"), "https://gitlab.com/cdchck/paper/-/tree/HEAD/check")
expect_equal(url("github::org/paper|my reports/a#1"),
             "https://github.com/org/paper/tree/HEAD/my%20reports/a%231")
expect_equal(url("github::org/paper|a%20b c"), "https://github.com/org/paper/tree/HEAD/a%2520b%20c")
expect_equal(url("github::org/paper|"), "https://github.com/org/paper")
# platforms without a page for a directory get the page of the project
expect_equal(url("osf::ABC12|check"), "https://osf.io/ABC12")
expect_equal(url("zenodo::1234567"), paste0(CONFIG$HYPERLINKS[["zenodo"]], "1234567"))

# both users of it link it: the column of the JSON and CSV files, and the certificate page
in_directory <- "github::reproducible-agile/reviews-2026|reports/007"
table <- data.frame(Repository = c(in_directory, "osf::ABC12"))
links <- c(url(in_directory), "https://osf.io/ABC12")
expect_equal(unname(codecheck:::add_repository_links(table)$`Repository Link`), links)
expect_equal(codecheck:::add_repository_hyperlink("at $codecheck_repo$", in_directory),
             paste("at", url(in_directory)))
