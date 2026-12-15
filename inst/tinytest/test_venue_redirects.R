# Pages of venues that were merged into another one redirect to it. The venue
# "preprint" described the checked work, not where the check was made, and its
# checks are now part of the CODECHECK community.

source(system.file("extdata", "config.R", package = "codecheck"))

docs <- file.path(tempfile("venue-redirects"), "docs")
old <- file.path(docs, "venues", "communities", "preprint")
dir.create(old, recursive = TRUE)
writeLines("old page", file.path(old, "index.html"))
writeLines("[]", file.path(old, "register.json"))

# While the register still has checks for the venue, its pages stay
codecheck:::generate_venue_redirects(data.frame(Venue = c("codecheck", "preprint")), docs)
expect_equal(readLines(file.path(old, "index.html")), "old page")
expect_true(file.exists(file.path(old, "register.json")))

# Afterwards the page redirects, and the outdated data files are gone
codecheck:::generate_venue_redirects(data.frame(Venue = c("codecheck", "AGILEGIS")), docs)
expect_equal(list.files(old), "index.html")
html <- paste(readLines(file.path(old, "index.html")), collapse = "\n")
expect_true(grepl('content="0; url=../../../venues/communities/codecheck/"', html, fixed = TRUE))
expect_true(grepl('rel="canonical" href="https://codecheck.org.uk/register/venues/communities/codecheck/"',
                  html, fixed = TRUE))
expect_false(grepl("{{", html, fixed = TRUE))
