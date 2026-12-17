# Test the certificate page templates are well-formed

tinytest::using(ttdo)

cert_templates <- c("template_base.md", "template_no_cert.md")

for (template in cert_templates) {
  template_path <- system.file("extdata", "templates", "cert", template, package = "codecheck")
  lines <- readLines(template_path, warn = FALSE)

  # An unclosed <div> is closed implicitly by pandoc at the end of the file,
  # with a "Div at temp.md line 8 column 1 unclosed" warning for every
  # rendered certificate
  # The register stylesheet comes from the page header; a second <link> in the
  # body loads it twice (register#260)
  expect_false(any(grepl("codecheck-register.css", lines, fixed = TRUE)),
               info = paste(template, "does not link the register stylesheet again"))

  opened <- sum(lengths(regmatches(lines, gregexpr("<div[ >]", lines))))
  closed <- sum(lengths(regmatches(lines, gregexpr("</div>", lines))))
  expect_equal(opened, closed,
               info = paste(template, "opens as many <div>s as it closes"))

  # The JSON link sits in a full-width row of its own below the card columns,
  # so it aligns with the cards
  link_line <- grep("cert-footer-link", lines)
  expect_equal(length(link_line), 1, info = paste(template, "has one footer link"))
  expect_true(any(grepl('<div class="col-12">', lines[link_line - 1])),
              info = paste(template, "wraps the footer link in a full-width column"))

  # The certificate page links to the certificate's DOI (its landing page on the
  # publishing platform, not the PDF copy in the register) next to the slider
  # buttons; the no-certificate variant has no slider and so no button
  read_btn <- grep('id="view-cert-btn"', lines, fixed = TRUE)
  if (template == "template_base.md") {
    expect_equal(length(read_btn), 1, info = "base template has one View certificate button")
    expect_true(grepl('href="$codecheck_full_certificate$"', lines[read_btn], fixed = TRUE),
                info = "button links to the certificate DOI")
    expect_false(grepl("cert.pdf", lines[read_btn], fixed = TRUE),
                 info = "button does not link to the PDF in the register")
  } else {
    expect_equal(length(read_btn), 0, info = "no-cert template has no View certificate button")
  }

  # The work details box leads to the work page, which carries the OpenAlex
  # link; the box itself no longer shows it
  expect_equal(sum(grepl("$work_page_link$", lines, fixed = TRUE)), 1,
               info = paste(template, "has the All details button placeholder"))
  expect_false(any(grepl("$openalex_link$", lines, fixed = TRUE)),
               info = paste(template, "has no OpenAlex link"))

  # The CODECHECK details box labels the certificate's Wikidata item plainly
  expect_true(any(grepl("<strong>Wikidata</strong>: $codecheck_wikidata$", lines, fixed = TRUE)),
              info = paste(template, "labels the Wikidata item \"Wikidata\""))
}

# The three boxes share one structure: a card-header, then a card-body. The
# View certificate button sits in the preview box's header, where the other
# two boxes have their titles; Previous and Next page through the image, so
# they come below it, inside the body
base_lines <- readLines(system.file("extdata", "templates", "cert", "template_base.md",
                                    package = "codecheck"), warn = FALSE)
header_at <- grep('class="card-header', base_lines)
body_at <- grep('class="card-body', base_lines)
view_at <- grep('id="view-cert-btn"', base_lines)
paging_at <- grep('id="(prev|next)-btn"', base_lines)
image_at <- grep('id="image-slider"', base_lines)
expect_true(length(header_at) == 3 && length(body_at) == 3 && length(view_at) == 1 &&
              length(image_at) == 1,
            info = "base template: three boxes with a header and a body, one button, one image")
expect_true(view_at > header_at[1] && view_at < body_at[1],
            info = "the View certificate button is in the preview box's header")
expect_false(any(grepl("justify-content-center", base_lines[header_at[1]:body_at[1]])),
             info = "the header's button is left-aligned like the other headers' titles")
expect_true(image_at > body_at[1], info = "the certificate image is in the preview box's body")
expect_true(length(paging_at) == 2 && all(paging_at > image_at & paging_at < header_at[2]),
            info = "Previous and Next are in the preview box's body, below the image")

# A "Page x of y" counter below the paging buttons says what they page through
counter_at <- grep('id="page-counter"', base_lines, fixed = TRUE)
expect_equal(length(counter_at), 1, info = "base template has one page counter")
expect_true(counter_at > max(paging_at) && counter_at < header_at[2],
            info = "the page counter is below the Previous and Next buttons, in the preview box")

# Previous, Next and the counter share one wrapper, which the render hides
# for a certificate of a single page: there is nothing to page through
wrapper_at <- grep('id="paging-controls"', base_lines, fixed = TRUE)
expect_equal(length(wrapper_at), 1, info = "base template has one paging-controls wrapper")
expect_true(grepl("$paging_controls_hidden$", base_lines[wrapper_at], fixed = TRUE),
            info = "the wrapper carries the placeholder the render fills with `hidden`")
expect_true(wrapper_at > image_at && wrapper_at < min(paging_at),
            info = "the wrapper opens below the image, before the buttons")

# The render fills in the image list and hides the controls for a single page
page_lines <- c("$var_images$", '<div id="paging-controls" $paging_controls_hidden$>')
several <- codecheck:::fill_cert_pages_md(page_lines, 3)
expect_equal(several[1], 'var images = ["cert_1.png", "cert_2.png", "cert_3.png"];')
expect_false(grepl("hidden", several[2]), info = "several pages: the controls stay visible")
single <- codecheck:::fill_cert_pages_md(page_lines, 1)
expect_equal(single[1], 'var images = ["cert_1.png"];')
expect_true(grepl("<div id=\"paging-controls\" hidden>", single[2], fixed = TRUE),
            info = "a single page: the controls are hidden")

# A downloaded PDF that produced no page images (the conversion failed) has
# nothing for the slider: the page gets the template without a certificate
# preview, as when no PDF was downloaded, not an empty image list
cert_dir <- tempfile("cert")
dir.create(cert_dir)
expect_false(codecheck:::cert_has_pages(0, cert_dir), info = "no PDF: no pages")
expect_false(codecheck:::cert_has_pages(1, cert_dir), info = "PDF without page images: no pages")
file.create(file.path(cert_dir, "cert_1.png"))
expect_true(codecheck:::cert_has_pages(1, cert_dir), info = "PDF with a page image: pages")
expect_false(codecheck:::cert_has_pages(0, cert_dir), info = "no PDF downloaded: pages ignored")
unlink(cert_dir, recursive = TRUE)

# The counter follows every page change: the buttons and the automatic
# advance both go through changeImage(), which the script runs against a
# stub page here (skipped without node)
node <- Sys.which("node")
if (nzchar(node)) {
  js_path <- system.file("extdata", "js", "cert-utils.js", package = "codecheck")
  driver <- tempfile(fileext = ".js")
  writeLines(c(
    "const fs = require('fs'), vm = require('vm');",
    "const el = {}; ['image-slider', 'page-counter', 'prev-btn', 'next-btn'].forEach(function(id) { el[id] = {textContent: '', title: '', src: ''}; });",
    "let tick = null;",
    "const ctx = {document: {getElementById: function(id) { return el[id] || null; }, querySelectorAll: function() { return []; }},",
    "  console: {log: function() {}}, setInterval: function(f) { tick = f; return 1; }, clearInterval: function() {}};",
    "vm.createContext(ctx);",
    sprintf("vm.runInContext(fs.readFileSync(%s, 'utf8'), ctx);", jsonlite::toJSON(js_path, auto_unbox = TRUE)),
    "vm.runInContext(\"var images = ['a.png', 'b.png', 'c.png']; var currentIndex = 0;\", ctx);",
    "const out = [];",
    "const see = function() { out.push(el['page-counter'].textContent); };",
    "ctx.changeImage(0); see();",                          # page load
    "ctx.changeImage(1); see();",                          # Next
    "ctx.changeImage(-1); ctx.changeImage(-1); see();",    # Previous, wraps to the last
    "ctx.startAutoPagination(); tick(); see();",           # automatic advance wraps to the first
    "tick(); see();",
    "console.log(JSON.stringify(out));"), driver)
  shown <- jsonlite::fromJSON(system2(node, driver, stdout = TRUE))
  unlink(driver)
  expect_equal(shown, c("Page 1 of 3", "Page 2 of 3", "Page 3 of 3", "Page 1 of 3", "Page 2 of 3"),
               info = "the counter follows the buttons and the automatic advance")
}

# The page content sits on the lines above and below it: no horizontal padding
# around the cards, and the outer columns drop their gutter, so the cards start
# and end where the navigation's divider does
css <- paste(readLines(system.file("extdata", "templates", "assets", "codecheck-register.css",
                                   package = "codecheck"), warn = FALSE), collapse = "\n")
container_rule <- regmatches(css, regexpr("\\.cert-container \\{[^}]*\\}", css))
expect_false(grepl("padding:\\s*0 1rem", container_rule),
             info = ".cert-container has no horizontal padding")
expect_true(grepl("\\.cert-container > \\.row > \\[class\\*=\"col-\"\\]:first-child \\{ padding-left: 0; \\}", css),
            info = "the first column drops its left gutter")
expect_true(grepl("\\.cert-container > \\.row > \\[class\\*=\"col-\"\\]:last-child \\{ padding-right: 0; \\}", css),
            info = "the last column drops its right gutter")

# Bootstrap 5's .container-fluid pads by 0.75rem (12px); the page container
# keeps the 15px it had with Bootstrap 3
expect_true(grepl("\\.container-fluid\\.main-container \\{ padding-left: 15px; padding-right: 15px; \\}", css),
            info = "the page container keeps its 15px padding")

# The work details box: "All details" to the work page of a DOI-identified
# work; a work without a DOI has no work page and keeps its OpenAlex link
render_work_link <- function(...) {
  trimws(whisker::whisker.render(codecheck:::template_text("cert/work_page_link.html"), list(...)))
}
with_page <- render_work_link(work_page_url = "../../works/10.1/x/", openalex = "https://openalex.org/W1")
expect_true(grepl('href="../../works/10.1/x/"', with_page, fixed = TRUE))
expect_true(grepl(">All details</a>", with_page, fixed = TRUE))
expect_false(grepl("openalex.org", with_page, fixed = TRUE),
             info = "the OpenAlex link is on the work page, not beside the button")
without_page <- render_work_link(openalex = "https://openalex.org/W1")
expect_false(grepl("All details", without_page, fixed = TRUE))
expect_true(grepl('<strong>OpenAlex</strong>: <a href="https://openalex.org/W1">', without_page, fixed = TRUE),
            info = "a work without a work page keeps its OpenAlex link")
expect_equal(render_work_link(), "", info = "neither a work page nor OpenAlex: nothing")

# The Previous and Next buttons wrap an <h4>, which is 24px in Bootstrap 5 and
# was 18px in Bootstrap 3 (register#260); they are now the label of View certificate
expect_true(grepl("#prev-btn h4,\\s*#next-btn h4 \\{[^}]*font-size: 1rem", css),
            info = "the paging labels are as small as the View certificate label")

# Certificate landing page and navigation details (register#260)
css_rule <- function(selector) {
  m <- regmatches(css, regexpr(paste0(gsub("([.#:>*\\[\\]()])", "\\\\\\1", selector), " \\{[^}]*\\}"), css))
  if (length(m)) m else ""
}
# the box headings are 1.6rem, not Bootstrap 5's 2rem
expect_true(grepl("font-size: 1.6rem", css_rule(".cert-container .card-header .cert-card-title")),
            info = "box headings are 1.6rem")
# the header is as tall as its content, with no minimum height
expect_false(grepl("min-height", css_rule(".cert-container .card-header")),
             info = "the header has no minimum height")
# the View certificate button is as tall as the 1.6rem heading (1.2 line height)
expect_true(grepl("font-size: 1rem", css_rule(".btn-codecheck h4")),
            info = "the button label is small")
expect_true(grepl("padding: 0.3rem 0.75rem", css_rule("#work-page-btn")),
            info = "the button has little padding")
# the View certificate button sits in the middle of the header
expect_true(grepl("align-items: center", css_rule(".cert-container .card-header")),
            info = "the header centres its button vertically")
for (template in cert_templates) {
  lines <- readLines(system.file("extdata", "templates", "cert", template, package = "codecheck"), warn = FALSE)
  expect_false(any(grepl('class="card-header pt-4"', lines, fixed = TRUE)),
               info = paste(template, "headers carry no extra top padding"))
}
# the main menu and the breadcrumbs are green, and the menu is highlighted by
# its background alone
# (css_rule() finds a rule by its last selector)
expect_true(grepl("\\.navbar-menu \\.nav-link,[^{}]*\\{\\s*color: #008033", css), info = "the menu is green")
expect_true(grepl("color: #005522", css_rule(".navbar-menu .nav-link:focus")),
            info = "the menu is dark green on hover and focus")
expect_true(grepl("color: #008033", css_rule(".breadcrumb-item a")))
expect_true(grepl("color: #005522", css_rule(".breadcrumb-item a:focus")))
expect_true(grepl("\n\\.navbar-menu \\.nav-link \\{[^}]*text-decoration: none", css),
            info = "no underline on the menu, also not on hover")
expect_false(grepl("underline", css_rule(".navbar-menu .nav-link:focus")))
# one place each: the general link rule no longer has to be overridden
expect_false(grepl("\\.main-container \\.(navbar-menu|breadcrumb-item)", css))

# Previous, Next and All details are as big as View certificate: one rule gives
# all four the same padding, label size and line height
expect_true(grepl("\\.btn-codecheck,\\s*#prev-btn,\\s*#next-btn,\\s*#work-page-btn \\{", css),
            info = "View certificate, Previous, Next and All details share one rule")
btn_rule <- css_rule("#work-page-btn")
expect_true(grepl("font-size: 1rem", btn_rule), info = "the buttons share the label size")
expect_true(grepl("line-height: 1.2", btn_rule), info = "the buttons share the line height")

# The footer links are green, like the menu and the breadcrumbs: the general
# blue link rule of .main-container must not win
expect_true(grepl("\\.main-container \\.footer-content a:not\\(\\.btn\\) \\{[^}]*color: #008033", css),
            info = "the footer links are green")
expect_true(grepl("\\.main-container \\.footer-content a:not\\(\\.btn\\):hover,\\s*\\.main-container \\.footer-content a:not\\(\\.btn\\):focus \\{[^}]*color: #005522", css),
            info = "the footer links are dark green on hover and focus")
