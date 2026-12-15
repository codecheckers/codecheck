# The links and licence statement of the page footers.

footers <- c("general/footer.html", "cert/index_postfix_template.html",
             "reg_tables/index_postfix_template.html",
             "non_reg_tables/index_postfix_template.html")
other_footers <- c("general/certs_redirect_template.html",
                   "general/codechecker_redirect_template.html",
                   "general/venue_redirect_template.html", "general/404_template.html")
read_template <- function(template) {
  paste(readLines(system.file("extdata", "templates", template, package = "codecheck")),
        collapse = "\n")
}
matches <- function(pattern, text) regmatches(text, gregexpr(pattern, text))[[1]]

# every footer link with an icon keeps the two together, without a space that
# the underline of the link would run under
for (template in c(footers, other_footers)) {
  footer <- read_template(template)
  icons <- matches('<(i|span) class="[^"]*(fa|ai|footer-icon)[ "][^>]*>[^<]*</(i|span)>.', footer)
  if (template %in% footers) expect_true(length(icons) >= 3, info = template)
  expect_true(all(grepl("footer-icon", icons) & !grepl("\\s$", icons)), info = template)
  expect_equal(length(matches("footer-icon-link", footer)), length(icons), info = template)
}

# the footers name the licence of the register data only
for (template in footers) {
  footer <- read_template(template)
  expect_true(grepl("publicdomain/zero/1.0/", footer, fixed = TRUE), info = template)
  expect_false(grepl("licenses/by", footer, fixed = TRUE), info = template)
}

# every footer links to the licensing page
for (template in footers) {
  expect_true(grepl("{{licensing_href}}", read_template(template), fixed = TRUE),
              info = template)
}
for (template in other_footers) {
  expect_true(grepl("Licensing and data sources</a>", read_template(template), fixed = TRUE),
              info = template)
}
