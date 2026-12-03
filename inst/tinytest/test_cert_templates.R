# Test the certificate page templates are well-formed

tinytest::using(ttdo)

cert_templates <- c("template_base.md", "template_no_cert.md")

for (template in cert_templates) {
  template_path <- system.file("extdata", "templates", "cert", template, package = "codecheck")
  lines <- readLines(template_path, warn = FALSE)

  # An unclosed <div> is closed implicitly by pandoc at the end of the file,
  # with a "Div at temp.md line 8 column 1 unclosed" warning for every
  # rendered certificate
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
}
