# Tests for sizes and links under Bootstrap 5 (codecheckers/register#260) in the
# register's stylesheet and the statistics page. No network needed.

library(codecheck)
source(system.file("extdata", "config.R", package = "codecheck"))

css <- paste(readLines(system.file("extdata", "templates", "assets", "codecheck-register.css",
                                   package = "codecheck"), warn = FALSE), collapse = "\n")
css <- gsub("/\\*[^*]*\\*+([^/*][^*]*\\*+)*/", "", css, perl = TRUE)

# The value of a property in the first rule with exactly this selector
css_value <- function(text, selector, property) {
  rule <- regmatches(text, regexpr(paste0("(?<![^\\s}>])\\Q", selector, "\\E\\s*\\{[^}]*\\}"), text, perl = TRUE))
  if (length(rule) == 0) return(NA_character_)
  value <- regmatches(rule, regexec(paste0("[{;]\\s*", property, ":\\s*([^;}]*)"), rule))[[1]]
  if (length(value) == 2) trimws(value[[2]]) else NA_character_
}

# Test 1: pages without Bootstrap have a 16px root, and never had Bootstrap 3's 10px ----
expect_equal(css_value(css, ".rules-table", "font-size"), "0.9rem")
expect_equal(css_value(css, ".rules-severity", "font-size"), "0.8rem")
expect_equal(css_value(css, ".redirect-title", "font-size"), "1.75rem")
expect_equal(css_value(css, ".redirect-text", "font-size"), "1.1rem")
expect_equal(css_value(css, ".redirect-text-small", "font-size"), "1rem")

# Test 2: the statistics page has the sizes it had with Bootstrap 3's 10px root ----
statistics <- codecheck:::build_statistics_content_html(list())
expect_equal(css_value(statistics, ".stats-summary-card .stats-value", "font-size"), "1.5625rem")
expect_equal(css_value(statistics, ".stats-summary-card", "padding"), "0.9375rem 0.625rem")
expect_equal(css_value(statistics, ".venue-card .venue-count", "font-size"), "0.8125rem")

# small texts follow the page's 14px text, scaled like the rest they would be 8px
for (selector in c(".chart-reset-link", ".interval-note", ".venue-card .venue-badge")) {
  expect_equal(css_value(statistics, selector, "font-size"), "0.85em", info = selector)
}

# Test 3: the general link rule gives way to a link's own class ----
# :where() has no specificity, so what is left is that of the element `a`
for (state in c("", ":hover", ":focus")) {
  expect_true(grepl(paste0(":where(.main-container) a:where(:not(.btn)", state, ")"), css, fixed = TRUE),
              info = paste("link rule", state))
}
expect_false(grepl("(^|\n)\\.main-container a:not\\(\\.btn\\)", css))

# Test 4: Bootstrap 5 fades every hr to a quarter ----
expect_equal(css_value(css, ".footer-separator", "opacity"), "1")
