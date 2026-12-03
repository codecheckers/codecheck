# Package index

## All functions

- [`add_abstract()`](http://codecheck.org.uk/codecheck/reference/add_abstract.md)
  : Inserts the abstract text and source link into the Markdown content
  if an abstract is found for the given repository. If no abstract is
  found, an empty string is inserted in place of the abstract content.

- [`add_all_codecheckers_hyperlink()`](http://codecheck.org.uk/codecheck/reference/add_all_codecheckers_hyperlink.md)
  : Add Hyperlinks to Codecheckers Table

- [`add_all_venues_hyperlinks_non_reg()`](http://codecheck.org.uk/codecheck/reference/add_all_venues_hyperlinks_non_reg.md)
  : Add Hyperlinks to All Venues Table

- [`add_cert_links()`](http://codecheck.org.uk/codecheck/reference/add_cert_links.md)
  : Function for adding certificate identifier and link as extra columns

- [`add_cert_pdf_links()`](http://codecheck.org.uk/codecheck/reference/add_cert_pdf_links.md)
  : Add certificate PDF download URLs to the register table

- [`add_check_time()`](http://codecheck.org.uk/codecheck/reference/add_check_time.md)
  : Function for adding check time to each report in the register table.

- [`add_codecheck_details_md()`](http://codecheck.org.uk/codecheck/reference/add_codecheck_details_md.md)
  : Populates an existing markdown content template with details about
  the CODECHECK details.

- [`add_codechecker()`](http://codecheck.org.uk/codecheck/reference/add_codechecker.md)
  : Function for adding codechecker to each report in the register
  table.

- [`add_column_priority_classes()`](http://codecheck.org.uk/codecheck/reference/add_column_priority_classes.md)
  : Marks the lower-priority columns of the register tables so the
  stylesheet can hide them on a phone (see codecheck-register.css).

- [`add_issue_number_links()`](http://codecheck.org.uk/codecheck/reference/add_issue_number_links.md)
  : Function for adding clickable links to the issue number of each
  report in the register table.

- [`add_markdown_title()`](http://codecheck.org.uk/codecheck/reference/add_markdown_title.md)
  : Function to add the markdown title based on the specific register
  table name.

- [`add_openalex_ids()`](http://codecheck.org.uk/codecheck/reference/add_openalex_ids.md)
  : Add OpenAlex work IDs to the register table (addresses register#185)

- [`add_openalex_work_fields()`](http://codecheck.org.uk/codecheck/reference/add_openalex_work_fields.md)
  : Add the publication facts behind each OpenAlex ID (register#50)

- [`add_paper_details_md()`](http://codecheck.org.uk/codecheck/reference/add_paper_details_md.md)
  : Populates an existing markdown content template with details about
  the codechecked paper.

- [`add_paper_links()`](http://codecheck.org.uk/codecheck/reference/add_paper_links.md)
  : Function for adding clickable links to the paper for each entry in
  the register table.

- [`add_report_hyperlinks_reg()`](http://codecheck.org.uk/codecheck/reference/add_report_hyperlinks_reg.md)
  : Format Report column for display by creating markdown links with
  shortened text

- [`add_report_links()`](http://codecheck.org.uk/codecheck/reference/add_report_links.md)
  : Function for adding report URLs for each entry in the register
  table.

- [`add_repository_hyperlink()`](http://codecheck.org.uk/codecheck/reference/add_repository_hyperlink.md)
  : Replaces a placeholder in Markdown content with a hyperlink to the
  repository, based on the repository type (e.g., GitHub, OSF, GitLab).

- [`add_repository_links_csv()`](http://codecheck.org.uk/codecheck/reference/add_repository_links_csv.md)
  : Function for adding repository links in the register table for CSV
  files.

- [`add_repository_links_json()`](http://codecheck.org.uk/codecheck/reference/add_repository_links_json.md)
  : Function for adding repository links in the register table for the
  creation of the json file.

- [`add_sortable_th_attributes()`](http://codecheck.org.uk/codecheck/reference/add_sortable_th_attributes.md)
  : Adds data-sort hints to \<th\> cells so stupidtable.js (see
  table-sort-init.js) knows which columns are sortable and how to
  compare their values.

- [`add_venue_hyperlinks_reg()`](http://codecheck.org.uk/codecheck/reference/add_venue_hyperlinks_reg.md)
  : Function for adding clickable links to the codecheck venue pages for
  each entry in the register table. Uses relative paths for HTML display
  (absolute URLs used in JSON/CSV).

- [`add_venue_type_hyperlinks_non_reg()`](http://codecheck.org.uk/codecheck/reference/add_venue_type_hyperlinks_non_reg.md)
  : Add Hyperlinks to Venue Type-Specific Table

- [`add_venue_type_hyperlinks_reg()`](http://codecheck.org.uk/codecheck/reference/add_venue_type_hyperlinks_reg.md)
  : Function for adding clickable links to the codecheck venue type
  pages for each entry in the register table. Uses relative paths for
  HTML display (absolute URLs used in JSON/CSV).

- [`add_venues_hyperlinks_non_reg()`](http://codecheck.org.uk/codecheck/reference/add_venues_hyperlinks_non_reg.md)
  : Add Hyperlinks to Venues Table

- [`adjust_cert_links_relative()`](http://codecheck.org.uk/codecheck/reference/adjust_cert_links_relative.md)
  : Turn the plain Certificate column into a relative markdown link

- [`as_latex_url()`](http://codecheck.org.uk/codecheck/reference/as_latex_url.md)
  : Wrap URL for LaTeX

- [`bootstrap_wikibase()`](http://codecheck.org.uk/codecheck/reference/bootstrap_wikibase.md)
  : Build the CODECHECK Wikibase from the model

- [`cached_lookup()`](http://codecheck.org.uk/codecheck/reference/cached_lookup.md)
  : Cache the result of a metadata lookup on disk, but only when
  conclusive

- [`cached_lookup_result()`](http://codecheck.org.uk/codecheck/reference/cached_lookup_result.md)
  :

  Same as `cached_lookup`, but returns the full result

- [`calculate_breadcrumb_base_path()`](http://codecheck.org.uk/codecheck/reference/calculate_breadcrumb_base_path.md)
  : Calculate base path for breadcrumb links

- [`cert_link_cache`](http://codecheck.org.uk/codecheck/reference/cert_link_cache.md)
  : In-session cache of resolved certificate download links, see
  get_cert_link()

- [`check_certificate_id()`](http://codecheck.org.uk/codecheck/reference/check_certificate_id.md)
  : Function for checking ceritificate id if there is a codecheck_yaml.
  If there is a mismatch a stop is sent. Else a warning is thrown.

- [`check_issue_status()`](http://codecheck.org.uk/codecheck/reference/check_issue_status.md)
  : Function issue status. If the issue is not closed a warning is
  thrown stating that the issue is still open.

- [`check_register_researchequals_policy()`](http://codecheck.org.uk/codecheck/reference/check_register_researchequals_policy.md)
  : Check a register's ResearchEquals certificates against the CODECHECK
  curation policy

- [`check_register_zenodo_policy()`](http://codecheck.org.uk/codecheck/reference/check_register_zenodo_policy.md)
  : Check a register's Zenodo records against the CODECHECK curation
  policy

- [`check_repository_archived()`](http://codecheck.org.uk/codecheck/reference/check_repository_archived.md)
  : Check that a repository is archived

- [`check_repository_badge()`](http://codecheck.org.uk/codecheck/reference/check_repository_badge.md)
  : Check that a repository advertises the CODECHECK badge

- [`check_repository_license()`](http://codecheck.org.uk/codecheck/reference/check_repository_license.md)
  : Check that a repository has a license

- [`check_repository_org()`](http://codecheck.org.uk/codecheck/reference/check_repository_org.md)
  : Check that a repository is in an allowed organisation/group

- [`check_repository_topic()`](http://codecheck.org.uk/codecheck/reference/check_repository_topic.md)
  : Check that a repository advertises the "codecheck" topic tag

- [`check_researchequals_record()`](http://codecheck.org.uk/codecheck/reference/check_researchequals_record.md)
  : Audit a ResearchEquals certificate against the CODECHECK curation
  policy

- [`check_zenodo_record()`](http://codecheck.org.uk/codecheck/reference/check_zenodo_record.md)
  : Audit a Zenodo record against the CODECHECK curation policy

- [`cite_certificate()`](http://codecheck.org.uk/codecheck/reference/cite_certificate.md)
  : Print a citation for the codecheck certificate.

- [`classify_poppler_log()`](http://codecheck.org.uk/codecheck/reference/classify_poppler_log.md)
  : Poppler (via pdftools) reports PDF parsing problems by printing "PDF
  error: ..." lines directly to R's message connection rather than
  raising a condition on them, so they bypass ordinary error handling
  and, uncaptured, flood the console - one line per malformed glyph or
  object, sometimes hundreds per certificate. This splits captured
  poppler output into messages that mean the PDF is genuinely broken
  (unparsable, not really a PDF) versus cosmetic rendering quirks that
  poppler recovers from on its own (e.g. malformed embedded fonts) and
  that don't affect the resulting page images.

- [`clear_cert_link_cache()`](http://codecheck.org.uk/codecheck/reference/clear_cert_link_cache.md)
  : Clear the in-session cache of resolved certificate download links

- [`clear_researchequals_policy_cache()`](http://codecheck.org.uk/codecheck/reference/clear_researchequals_policy_cache.md)
  : Drop the cached policy metadata of one ResearchEquals module

- [`clear_zenodo_policy_cache()`](http://codecheck.org.uk/codecheck/reference/clear_zenodo_policy_cache.md)
  : Drop the cached policy metadata of one Zenodo record

- [`codecheck_GET()`](http://codecheck.org.uk/codecheck/reference/codecheck_GET.md)
  : Custom HTTP GET with proper User-Agent header and a bounded timeout

- [`codecheck_GET_openalex()`](http://codecheck.org.uk/codecheck/reference/codecheck_GET_openalex.md)
  : GET an OpenAlex API URL with the configured API key and retries

- [`codecheck_GET_retry()`](http://codecheck.org.uk/codecheck/reference/codecheck_GET_retry.md)
  : Custom HTTP GET that retries transient failures

- [`codecheck_metadata()`](http://codecheck.org.uk/codecheck/reference/codecheck_metadata.md)
  : Return the metadata for the codecheck project in root folder of
  project

- [`codecheck_rule()`](http://codecheck.org.uk/codecheck/reference/codecheck_rule.md)
  : One CODECHECK validation rule

- [`codecheck_rules()`](http://codecheck.org.uk/codecheck/reference/codecheck_rules.md)
  [`codecheck_spec_versions()`](http://codecheck.org.uk/codecheck/reference/codecheck_rules.md)
  : The CODECHECK validation rules

- [`codecheck_rules_provenance()`](http://codecheck.org.uk/codecheck/reference/codecheck_rules_provenance.md)
  : Where the bundled rules came from

- [`codecheck_spec_version()`](http://codecheck.org.uk/codecheck/reference/codecheck_spec_version.md)
  : The specification version a \`codecheck.yml\` is validated against

- [`compare_figures()`](http://codecheck.org.uk/codecheck/reference/compare_figures.md)
  : Create side-by-side comparisons of published and reproduced figures

- [`complete_codecheck_yml()`](http://codecheck.org.uk/codecheck/reference/complete_codecheck_yml.md)
  : Analyze and complete codecheck.yml with missing fields

- [`compute_annual_stats()`](http://codecheck.org.uk/codecheck/reference/compute_annual_stats.md)
  : Compute annual statistics from the register table

- [`convert_cert_pdf_to_png()`](http://codecheck.org.uk/codecheck/reference/convert_cert_pdf_to_png.md)
  : Converts each page of a certificate PDF to PNG images, saving them
  in the specified certificate directory.

- [`copy_manifest_files()`](http://codecheck.org.uk/codecheck/reference/copy_manifest_files.md)
  : Copy files from manifest into the codecheck folder and summarise.

- [`copy_package_javascript()`](http://codecheck.org.uk/codecheck/reference/copy_package_javascript.md)
  : Copy Package JavaScript Files to Output Directory

- [`create_all_codecheckers_table()`](http://codecheck.org.uk/codecheck/reference/create_all_codecheckers_table.md)
  : Create Codecheckers Table

- [`create_all_venues_table()`](http://codecheck.org.uk/codecheck/reference/create_all_venues_table.md)
  : Create All Venues Table

- [`create_cert_md()`](http://codecheck.org.uk/codecheck/reference/create_cert_md.md)
  : Generates a Markdown file for a certificate based on a specified
  template, filling in details about the paper, authors, codecheck
  information, and the certificate images if available. The resulting
  Markdown file is later rendered to HTML.

- [`create_cert_page_section_files()`](http://codecheck.org.uk/codecheck/reference/create_cert_page_section_files.md)
  : Generates section files for a certificate HTML page, including
  prefix, postfix, and header HTML components.

- [`create_codecheck_files()`](http://codecheck.org.uk/codecheck/reference/create_codecheck_files.md)
  : Create template files for the codecheck process.

- [`create_filtered_reg_csvs()`](http://codecheck.org.uk/codecheck/reference/create_filtered_reg_csvs.md)
  : Creates filtered CSV files from a register based on specified
  filters.

- [`create_index_header_html()`](http://codecheck.org.uk/codecheck/reference/create_index_header_html.md)
  : Dynamically generates the index_header.html from a template file

- [`create_index_postfix_html()`](http://codecheck.org.uk/codecheck/reference/create_index_postfix_html.md)
  : Dynamically generates the index_postfix.html from a template file

- [`create_index_prefix_html()`](http://codecheck.org.uk/codecheck/reference/create_index_prefix_html.md)
  : Dynamically generates the index_prefix.html with navigation header
  and breadcrumbs

- [`create_index_section_files()`](http://codecheck.org.uk/codecheck/reference/create_index_section_files.md)
  : Creates index postfix, prefix and the header

- [`create_licensing_page()`](http://codecheck.org.uk/codecheck/reference/create_licensing_page.md)
  : Generate the licensing page of the register

- [`create_md_table()`](http://codecheck.org.uk/codecheck/reference/create_md_table.md)
  : Creates a markdown table from a register template Adds title to the
  markdown and adjusts the column widths of the table before returning
  it.

- [`create_non_register_files()`](http://codecheck.org.uk/codecheck/reference/create_non_register_files.md)
  : Create Non-Register Files

- [`create_original_register_files()`](http://codecheck.org.uk/codecheck/reference/create_original_register_files.md)
  : Generates original register files in various output formats.

- [`create_register_files()`](http://codecheck.org.uk/codecheck/reference/create_register_files.md)
  : Create Register Files

- [`create_tables_non_register()`](http://codecheck.org.uk/codecheck/reference/create_tables_non_register.md)
  : Create Non-Register Tables

- [`create_temp_register_with_codechecker()`](http://codecheck.org.uk/codecheck/reference/create_temp_register_with_codechecker.md)
  : Creates a temporary CSV register with a "Codechecker" column.

- [`create_venue_type_tables()`](http://codecheck.org.uk/codecheck/reference/create_venue_type_tables.md)
  : Create Venue Type-Specific Tables

- [`create_venues_tables()`](http://codecheck.org.uk/codecheck/reference/create_venues_tables.md)
  : Create Venues Tables

- [`curate_register_zenodo_records()`](http://codecheck.org.uk/codecheck/reference/curate_register_zenodo_records.md)
  : Curate all Zenodo records of a register

- [`curate_zenodo_record()`](http://codecheck.org.uk/codecheck/reference/curate_zenodo_record.md)
  : Curate a published Zenodo record per the CODECHECK curation policy

- [`detect_report_platform()`](http://codecheck.org.uk/codecheck/reference/detect_report_platform.md)
  : Detect the publication platform from a report URL

- [`docs_depth()`](http://codecheck.org.uk/codecheck/reference/docs_depth.md)
  : The number of directory levels a directory is below the "docs"
  folder

- [`download_cert_pdf()`](http://codecheck.org.uk/codecheck/reference/download_cert_pdf.md)
  : Downloads a certificate PDF from a report link and saves it locally.
  If the download link is a ZIP file, it extracts the PDF from the
  archive. Returns status based on success.

- [`edit_html_lib_paths()`](http://codecheck.org.uk/codecheck/reference/edit_html_lib_paths.md)
  : Loads a html file and replaces the libs path in the html file to the
  libs folder in "docs/libs" This is done so all html files can share
  one libs folder.

- [`extract_cert_pdf_from_zip()`](http://codecheck.org.uk/codecheck/reference/extract_cert_pdf_from_zip.md)
  : Downloads a ZIP file from the given URL, searches for
  "codecheck.pdf" within its contents, renames it to "cert.pdf," and
  saves it in the specified directory.

- [`extract_pdf_figures()`](http://codecheck.org.uk/codecheck/reference/extract_pdf_figures.md)
  : Extract figures from the PDF of a published article

- [`filter_and_drop_register_columns()`](http://codecheck.org.uk/codecheck/reference/filter_and_drop_register_columns.md)
  : Filter and Drop Columns from Register Table

- [`generate_404_page()`](http://codecheck.org.uk/codecheck/reference/generate_404_page.md)
  : Generate the register's 404 page

- [`generate_breadcrumb()`](http://codecheck.org.uk/codecheck/reference/generate_breadcrumb.md)
  : Generate breadcrumb navigation HTML

- [`generate_cert_citation_meta()`](http://codecheck.org.uk/codecheck/reference/generate_cert_citation_meta.md)
  : Generate Highwire citation meta tags for a certificate page

- [`generate_cert_json()`](http://codecheck.org.uk/codecheck/reference/generate_cert_json.md)
  : Generates a JSON file with all certificate metadata

- [`generate_cert_schema_org()`](http://codecheck.org.uk/codecheck/reference/generate_cert_schema_org.md)
  : Generate Schema.org JSON-LD for Certificate Page

- [`generate_cert_signposting()`](http://codecheck.org.uk/codecheck/reference/generate_cert_signposting.md)
  : Signposting links for a certificate page

- [`generate_certs_redirect()`](http://codecheck.org.uk/codecheck/reference/generate_certs_redirect.md)
  : Generate redirect page for /certs/ directory

- [`generate_codechecker_metadata_html()`](http://codecheck.org.uk/codecheck/reference/generate_codechecker_metadata_html.md)
  : Generate the codechecker metadata HTML panel (avatar + ORCID +
  GitHub + expertise + venues)

- [`generate_codechecker_metadata_yaml()`](http://codecheck.org.uk/codecheck/reference/generate_codechecker_metadata_yaml.md)
  : Generate the codechecker metadata YAML frontmatter block for
  register.md

- [`generate_codechecker_redirect()`](http://codecheck.org.uk/codecheck/reference/generate_codechecker_redirect.md)
  : Generate HTML redirect page for codechecker

- [`generate_codechecker_redirects()`](http://codecheck.org.uk/codecheck/reference/generate_codechecker_redirects.md)
  : Generate redirect pages for all codecheckers with ORCID

- [`generate_codechecker_schema_org()`](http://codecheck.org.uk/codecheck/reference/generate_codechecker_schema_org.md)
  : Generate Schema.org JSON-LD for codechecker pages

- [`generate_footer_build_info()`](http://codecheck.org.uk/codecheck/reference/generate_footer_build_info.md)
  : Generate Footer Build Information HTML

- [`generate_href()`](http://codecheck.org.uk/codecheck/reference/generate_href.md)
  : Generate full href for for different href types.

- [`generate_html_document_yml()`](http://codecheck.org.uk/codecheck/reference/generate_html_document_yml.md)
  : Dynamically generates a html_document.yml with the full paths to the
  index header, prefix and postfix.html files.

- [`generate_html_extra_text_non_register()`](http://codecheck.org.uk/codecheck/reference/generate_html_extra_text_non_register.md)
  : Generates the extra text of the HTML pages for non registers. This
  extra text is to be placed under the table. There is only extra text
  for the codecheckers HTML page to explain the reason for discrepancy
  between total_codechecks != SUM(no.of codechecks)

- [`generate_html_postfix_hrefs_non_reg()`](http://codecheck.org.uk/codecheck/reference/generate_html_postfix_hrefs_non_reg.md)
  : Generates postfix hrefs for the venues/ codecheckers list pages

- [`generate_html_postfix_hrefs_reg()`](http://codecheck.org.uk/codecheck/reference/generate_html_postfix_hrefs_reg.md)
  : Generates the hrefs to set in the postfix.html file for the
  rendering of register tables.

- [`generate_html_subtext_non_register()`](http://codecheck.org.uk/codecheck/reference/generate_html_subtext_non_register.md)
  : Generates the subtext of the HTML pages for non registers with a
  summary of the number of codechecks and number of codechecks/ venues
  etc.

- [`generate_html_title_non_registers()`](http://codecheck.org.uk/codecheck/reference/generate_html_title_non_registers.md)
  : Generate HTML Title for Non-Register Pages

- [`generate_list_signposting()`](http://codecheck.org.uk/codecheck/reference/generate_list_signposting.md)
  : Signposting links for a listing or overview page

- [`generate_meta_generator_content()`](http://codecheck.org.uk/codecheck/reference/generate_meta_generator_content.md)
  : Generate Meta Generator Content

- [`generate_navigation_header()`](http://codecheck.org.uk/codecheck/reference/generate_navigation_header.md)
  : Generate navigation header with logo and menu

- [`generate_output_dir()`](http://codecheck.org.uk/codecheck/reference/generate_output_dir.md)
  : Generate Output Directory Path

- [`generate_page_signposting()`](http://codecheck.org.uk/codecheck/reference/generate_page_signposting.md)
  : Signposting links for any non-certificate register page

- [`generate_person_schema_org()`](http://codecheck.org.uk/codecheck/reference/generate_person_schema_org.md)
  : Generate Schema.org JSON-LD for a person page
  (codecheckers/register#123)

- [`generate_person_signposting()`](http://codecheck.org.uk/codecheck/reference/generate_person_signposting.md)
  : Signposting links for a person page

- [`generate_robots_txt()`](http://codecheck.org.uk/codecheck/reference/generate_robots_txt.md)
  : Generate robots.txt for the register

- [`generate_rules_pages()`](http://codecheck.org.uk/codecheck/reference/generate_rules_pages.md)
  : Generate the human-readable pages of the validation rules

- [`generate_sitemap()`](http://codecheck.org.uk/codecheck/reference/generate_sitemap.md)
  : Generate sitemap.xml for the register

- [`generate_table_details()`](http://codecheck.org.uk/codecheck/reference/generate_table_details.md)
  : Generate Table Details

- [`generate_table_details_non_reg()`](http://codecheck.org.uk/codecheck/reference/generate_table_details_non_reg.md)
  : Generate Table Details for Non-Register Files

- [`generate_venue_schema_org()`](http://codecheck.org.uk/codecheck/reference/generate_venue_schema_org.md)
  : Generate Schema.org JSON-LD for venue pages

- [`generate_venue_signposting()`](http://codecheck.org.uk/codecheck/reference/generate_venue_signposting.md)
  : Signposting links for a venue page

- [`generate_work_schema_org()`](http://codecheck.org.uk/codecheck/reference/generate_work_schema_org.md)
  : Generate Schema.org JSON-LD for a work page
  (codecheckers/register#150)

- [`generate_work_signposting()`](http://codecheck.org.uk/codecheck/reference/generate_work_signposting.md)
  : Signposting links for a work page

- [`get_abstract()`](http://codecheck.org.uk/codecheck/reference/get_abstract.md)
  : Retrieves the abstract of a research paper from CrossRef or
  OpenAlex.

- [`get_abstract_result()`](http://codecheck.org.uk/codecheck/reference/get_abstract_result.md)
  : Retrieves the abstract and reports whether the answer is conclusive

- [`get_abstract_text_crossref()`](http://codecheck.org.uk/codecheck/reference/get_abstract_text_crossref.md)
  : Extracts the paper DOI from the config_yml of the paper, constructs
  a CrossRef API request, and returns the abstract text if available.

- [`get_abstract_text_crossref_result()`](http://codecheck.org.uk/codecheck/reference/get_abstract_text_crossref_result.md)
  : Retrieves the abstract from CrossRef and reports whether the API
  answered

- [`get_abstract_text_openalex()`](http://codecheck.org.uk/codecheck/reference/get_abstract_text_openalex.md)
  : Retrieves the abstract of a research paper using the OpenAlex API.

- [`get_abstract_text_openalex_result()`](http://codecheck.org.uk/codecheck/reference/get_abstract_text_openalex_result.md)
  : Retrieves the abstract from OpenAlex and reports whether the API
  answered

- [`get_agile_codecheckers_data()`](http://codecheck.org.uk/codecheck/reference/get_agile_codecheckers_data.md)
  : Fetch and cache agile-codecheckers.csv data from GitHub

- [`get_build_metadata()`](http://codecheck.org.uk/codecheck/reference/get_build_metadata.md)
  : Get Build Metadata

- [`get_cert_link()`](http://codecheck.org.uk/codecheck/reference/get_cert_link.md)
  : Retrieves the download link for a certificate file from Zenodo, OSF,
  or ResearchEquals.

- [`get_cert_link_uncached()`](http://codecheck.org.uk/codecheck/reference/get_cert_link_uncached.md)
  : Resolves the download link for a certificate file without caching,
  see get_cert_link().

- [`get_certificate_from_github_issue()`](http://codecheck.org.uk/codecheck/reference/get_certificate_from_github_issue.md)
  : Get certificate identifier from GitHub issues by matching author
  names

- [`get_codecheck_yml()`](http://codecheck.org.uk/codecheck/reference/get_codecheck_yml.md)
  : Get the CODECHECK configuration file from a repository

- [`get_codecheck_yml_github()`](http://codecheck.org.uk/codecheck/reference/get_codecheck_yml_github.md)
  : Retrieve a codecheck.yml file from a GitHub repository

- [`get_codecheck_yml_gitlab()`](http://codecheck.org.uk/codecheck/reference/get_codecheck_yml_gitlab.md)
  : Retrieve a codecheck.yml file from an GitLab.com project

- [`get_codecheck_yml_or_null()`](http://codecheck.org.uk/codecheck/reference/get_codecheck_yml_or_null.md)
  : Fetch a \`codecheck.yml\` without aborting the whole render

- [`get_codecheck_yml_osf()`](http://codecheck.org.uk/codecheck/reference/get_codecheck_yml_osf.md)
  : Retrieve a codecheck.yml file from an OSF project

- [`get_codecheck_yml_uncached()`](http://codecheck.org.uk/codecheck/reference/get_codecheck_yml_uncached.md)
  : Retrieve a codecheck.yml file from a remote repository

- [`get_codecheck_yml_zenodo()`](http://codecheck.org.uk/codecheck/reference/get_codecheck_yml_zenodo.md)
  : Retrieve a codecheck.yml file from a Zenodo record

- [`get_codechecker_profile()`](http://codecheck.org.uk/codecheck/reference/get_codechecker_profile.md)
  : Get codechecker profile information by ORCID

- [`get_codechecker_profile_by_handle()`](http://codecheck.org.uk/codecheck/reference/get_codechecker_profile_by_handle.md)
  : Get codechecker profile information by GitHub handle

- [`get_codechecker_venues()`](http://codecheck.org.uk/codecheck/reference/get_codechecker_venues.md)
  : Compute a codechecker's contributed venues, with per-venue check
  counts

- [`get_codecheckers_data()`](http://codecheck.org.uk/codecheck/reference/get_codecheckers_data.md)
  : Fetch and cache codecheckers.csv data from GitHub

- [`get_git_info()`](http://codecheck.org.uk/codecheck/reference/get_git_info.md)
  : Get git repository information

- [`get_github_handle_by_name()`](http://codecheck.org.uk/codecheck/reference/get_github_handle_by_name.md)
  : Get GitHub handle for a codechecker by name

- [`get_github_readme_raw()`](http://codecheck.org.uk/codecheck/reference/get_github_readme_raw.md)
  : Retrieve the rendered README of a GitHub repository, as raw text

- [`get_github_repo_metadata()`](http://codecheck.org.uk/codecheck/reference/get_github_repo_metadata.md)
  : Retrieve repository metadata from the GitHub API

- [`get_gitlab_project_metadata()`](http://codecheck.org.uk/codecheck/reference/get_gitlab_project_metadata.md)
  : Retrieve repository metadata from the GitLab.com API

- [`get_gitlab_readme_raw()`](http://codecheck.org.uk/codecheck/reference/get_gitlab_readme_raw.md)
  : Retrieve the README of a GitLab.com project, as raw text

- [`get_institutional_codecheckers_data()`](http://codecheck.org.uk/codecheck/reference/get_institutional_codecheckers_data.md)
  : Fetch and cache institutional-codecheckers.csv data from GitHub

- [`get_lifecycle_metadata()`](http://codecheck.org.uk/codecheck/reference/get_lifecycle_metadata.md)
  : Retrieve metadata from Lifecycle Journal

- [`get_openalex_id()`](http://codecheck.org.uk/codecheck/reference/get_openalex_id.md)
  : Look up the OpenAlex work ID for a paper reference URL

- [`get_openalex_id_result()`](http://codecheck.org.uk/codecheck/reference/get_openalex_id_result.md)
  : Look up the OpenAlex work ID and report whether the answer is
  conclusive

- [`get_or_create_zenodo_record()`](http://codecheck.org.uk/codecheck/reference/get_or_create_zenodo_record.md)
  : Create or retrieve Zenodo record, submit to CODECHECK community, and
  update codecheck.yml

- [`get_osf_cert_link()`](http://codecheck.org.uk/codecheck/reference/get_osf_cert_link.md)
  : Retrieves the link to a certificate PDF file from an OSF project
  node. It retrieves its files, and searches for a single PDF
  certificate file within the node. If multiple or no PDF files are
  found, it returns NULL with a warning.

- [`get_researchequals_cert_link()`](http://codecheck.org.uk/codecheck/reference/get_researchequals_cert_link.md)
  : Accesses a codecheck's ResearchEquals record via its report link and
  download the main file of the module

- [`get_researchequals_collection()`](http://codecheck.org.uk/codecheck/reference/get_researchequals_collection.md)
  : Retrieve a collection on ResearchEquals

- [`get_researchequals_collections()`](http://codecheck.org.uk/codecheck/reference/get_researchequals_collections.md)
  : Retrieve the collections a certificate must be part of

- [`get_researchequals_version_metadata()`](http://codecheck.org.uk/codecheck/reference/get_researchequals_version_metadata.md)
  : Retrieve a ResearchEquals version's metadata

- [`get_zenodo_cert_link()`](http://codecheck.org.uk/codecheck/reference/get_zenodo_cert_link.md)
  : Accesses a codecheck's Zenodo record via its report link, retrieves
  the record ID, and searches for a certificate PDF or ZIP file within
  the record's files using the Zenodo API.

- [`get_zenodo_id()`](http://codecheck.org.uk/codecheck/reference/get_zenodo_id.md)
  : Extract the Zenodo record number from the report URL

- [`get_zenodo_record()`](http://codecheck.org.uk/codecheck/reference/get_zenodo_record.md)
  : Get the full zenodo record using the record number stored in the
  metadata.

- [`get_zenodo_record_metadata()`](http://codecheck.org.uk/codecheck/reference/get_zenodo_record_metadata.md)
  : Fetch metadata of a published Zenodo record

- [`is_placeholder_certificate()`](http://codecheck.org.uk/codecheck/reference/is_placeholder_certificate.md)
  : Check if certificate identifier or DOI is a placeholder

- [`is_zenodo_concept_doi()`](http://codecheck.org.uk/codecheck/reference/is_zenodo_concept_doi.md)
  : Check whether a report DOI is a Zenodo concept DOI

- [`is_zenodo_latest_version()`](http://codecheck.org.uk/codecheck/reference/is_zenodo_latest_version.md)
  : Check whether a report DOI is the latest version of its Zenodo
  record

- [`latex_codecheck_logo()`](http://codecheck.org.uk/codecheck/reference/latex_codecheck_logo.md)
  : Print the latex code to include the CODECHECK logo

- [`latex_summary_of_manifest()`](http://codecheck.org.uk/codecheck/reference/latex_summary_of_manifest.md)
  : Print a latex table to summarise CODECHECK metadata

- [`latex_summary_of_metadata()`](http://codecheck.org.uk/codecheck/reference/latex_summary_of_metadata.md)
  : Print a latex table to summarise CODECHECK metadata

- [`list_manifest_files()`](http://codecheck.org.uk/codecheck/reference/list_manifest_files.md)
  : Summarise manifest files.

- [`load_venues_config()`](http://codecheck.org.uk/codecheck/reference/load_venues_config.md)
  : Load venues configuration from CSV file

- [`load_wikibase_register()`](http://codecheck.org.uk/codecheck/reference/load_wikibase_register.md)
  : Load the register into the CODECHECK Wikibase

- [`normalize_person_lists()`](http://codecheck.org.uk/codecheck/reference/normalize_person_lists.md)
  : Normalize person fields of a codecheck.yml to lists of persons

- [`openalex_api_key()`](http://codecheck.org.uk/codecheck/reference/openalex_api_key.md)
  : The configured OpenAlex API key

- [`openalex_url_with_key()`](http://codecheck.org.uk/codecheck/reference/openalex_url_with_key.md)
  : Add the OpenAlex API key to a request URL

- [`orcid_rors()`](http://codecheck.org.uk/codecheck/reference/orcid_rors.md)
  : The RORs a person's ORCID profile asserts

- [`parse_repository_spec()`](http://codecheck.org.uk/codecheck/reference/parse_repository_spec.md)
  : Parse the repository specification in the column "Repo" in the
  register CSV file

- [`prefetch_cert_links()`](http://codecheck.org.uk/codecheck/reference/prefetch_cert_links.md)
  : Resolves every certificate's PDF link up front, in parallel

- [`preprocess_register()`](http://codecheck.org.uk/codecheck/reference/preprocess_register.md)
  : Function for preprocessing the register to create and return the
  preprocessed register table.

- [`preview_wikidata_export()`](http://codecheck.org.uk/codecheck/reference/preview_wikidata_export.md)
  : Preview the export to Wikidata

- [`preview_wikidata_updates()`](http://codecheck.org.uk/codecheck/reference/preview_wikidata_updates.md)
  : Preview the additions to items already on Wikidata

- [`prune_libs()`](http://codecheck.org.uk/codecheck/reference/prune_libs.md)
  : Prune Unreferenced Library Directories

- [`publish_wikibase_pages()`](http://codecheck.org.uk/codecheck/reference/publish_wikibase_pages.md)
  : Rewrite the generated pages on the CODECHECK Wikibase

- [`quickstatements_submitted()`](http://codecheck.org.uk/codecheck/reference/quickstatements_submitted.md)
  : Record that a QuickStatements batch was actually submitted

- [`quickstatements_write()`](http://codecheck.org.uk/codecheck/reference/quickstatements_write.md)
  : Write a QuickStatements batch out for somebody to paste

- [`register_audit_cert_pdfs()`](http://codecheck.org.uk/codecheck/reference/register_audit_cert_pdfs.md)
  : Check the certificate PDFs in the register against their source

- [`register_check()`](http://codecheck.org.uk/codecheck/reference/register_check.md)
  : Function for checking all entries in the register

- [`register_clear_cache()`](http://codecheck.org.uk/codecheck/reference/register_clear_cache.md)
  : Function for clearing the register cache

- [`register_render()`](http://codecheck.org.uk/codecheck/reference/register_render.md)
  : Function for rendering the register into different view

- [`register_render_cert()`](http://codecheck.org.uk/codecheck/reference/register_render_cert.md)
  : Render a single certificate page by its ID

- [`register_ror_coverage()`](http://codecheck.org.uk/codecheck/reference/register_ror_coverage.md)
  : How many register persons have a ROR in their ORCID profile

- [`register_update_stats()`](http://codecheck.org.uk/codecheck/reference/register_update_stats.md)
  : Regenerate all statistics files from existing register.json files

- [`remove_render_temp_files()`](http://codecheck.org.uk/codecheck/reference/remove_render_temp_files.md)
  : Removes the temporary files a page render writes into its output
  directory

- [`render_cert_html()`](http://codecheck.org.uk/codecheck/reference/render_cert_html.md)
  : Renders an HTML certificate file from a Markdown template for a
  specific certificate.

- [`render_cert_htmls()`](http://codecheck.org.uk/codecheck/reference/render_cert_htmls.md)
  : Generates HTML files for each certificate listed in the given
  register table. It checks for the existence of the certificate PDF,
  downloads it if necessary, and converts it to JPEG format for
  embedding.

- [`render_figure_comparisons()`](http://codecheck.org.uk/codecheck/reference/render_figure_comparisons.md)
  : Include figure comparisons in the certificate

- [`render_html()`](http://codecheck.org.uk/codecheck/reference/render_html.md)
  : Renders html for a single table

- [`render_manifest_files()`](http://codecheck.org.uk/codecheck/reference/render_manifest_files.md)
  : Render manifest files for certificate output

- [`render_non_register_md()`](http://codecheck.org.uk/codecheck/reference/render_non_register_md.md)
  : Render Non-Register Markdown Table

- [`render_register()`](http://codecheck.org.uk/codecheck/reference/render_register.md)
  : Render Register in Specified Output Format

- [`render_register_full()`](http://codecheck.org.uk/codecheck/reference/render_register_full.md)
  : Build a full metadata register from the preprocessed register table

- [`render_register_json()`](http://codecheck.org.uk/codecheck/reference/render_register_json.md)
  : Renders register json for a single register_table

- [`render_register_md()`](http://codecheck.org.uk/codecheck/reference/render_register_md.md)
  : Renders register md for a single register_table

- [`render_statistics_page()`](http://codecheck.org.uk/codecheck/reference/render_statistics_page.md)
  : Render the register-wide statistics dashboard page

- [`report_researchequals_policy_findings()`](http://codecheck.org.uk/codecheck/reference/report_researchequals_policy_findings.md)
  : Report ResearchEquals curation policy findings

- [`report_zenodo_policy_findings()`](http://codecheck.org.uk/codecheck/reference/report_zenodo_policy_findings.md)
  : Report curation policy findings

- [`researchequals_policy_check()`](http://codecheck.org.uk/codecheck/reference/researchequals_policy_check.md)
  : Check a ResearchEquals module against the CODECHECK curation policy

- [`resolve_researchequals_version_id()`](http://codecheck.org.uk/codecheck/reference/resolve_researchequals_version_id.md)
  : Resolve a certificate ID or ResearchEquals reference to a version ID

- [`resolve_zenodo_record_id()`](http://codecheck.org.uk/codecheck/reference/resolve_zenodo_record_id.md)
  : Resolve a certificate ID or Zenodo reference to a Zenodo record ID

- [`ror_coverage_summary()`](http://codecheck.org.uk/codecheck/reference/ror_coverage_summary.md)
  : Summarise ROR coverage over the register

- [`rule_severity()`](http://codecheck.org.uk/codecheck/reference/rule_severity.md)
  : The severity of a CODECHECK validation rule

- [`set_paper_title_references()`](http://codecheck.org.uk/codecheck/reference/set_paper_title_references.md)
  : Set "Title" and "Work reference" columns and values to the
  register_table

- [`set_paper_title_references_csv()`](http://codecheck.org.uk/codecheck/reference/set_paper_title_references_csv.md)
  : Set "Title" and "Work reference" columns for CSV files

- [`setup_external_libraries()`](http://codecheck.org.uk/codecheck/reference/setup_external_libraries.md)
  : Download and Setup External Libraries Locally

- [`split_github_repo_spec()`](http://codecheck.org.uk/codecheck/reference/split_github_repo_spec.md)
  : Split a GitHub repo spec into org, repo and an optional sub-path

- [`split_person_name()`](http://codecheck.org.uk/codecheck/reference/split_person_name.md)
  : Split a person name into given and family name

- [`update_certificate_from_github()`](http://codecheck.org.uk/codecheck/reference/update_certificate_from_github.md)
  : Update certificate ID from GitHub issue

- [`update_codecheck_rules()`](http://codecheck.org.uk/codecheck/reference/update_codecheck_rules.md)
  : Refresh the bundled CODECHECK validation rules

- [`update_codecheck_yml_from_lifecycle()`](http://codecheck.org.uk/codecheck/reference/update_codecheck_yml_from_lifecycle.md)
  : Update codecheck.yml with Lifecycle Journal metadata

- [`upload_zenodo_certificate()`](http://codecheck.org.uk/codecheck/reference/upload_zenodo_certificate.md)
  [`set_zenodo_certificate()`](http://codecheck.org.uk/codecheck/reference/upload_zenodo_certificate.md)
  : Upload the CODECHECK certificate and additional files to Zenodo.

- [`upload_zenodo_metadata()`](http://codecheck.org.uk/codecheck/reference/upload_zenodo_metadata.md)
  : Upload metadata to Zenodo

- [`validate_certificate_for_rendering()`](http://codecheck.org.uk/codecheck/reference/validate_certificate_for_rendering.md)
  : Validate certificate for rendering with visual warning

- [`validate_certificate_github_issue()`](http://codecheck.org.uk/codecheck/reference/validate_certificate_github_issue.md)
  : Validate certificate identifier exists in GitHub register issues

- [`validate_codecheck_yml()`](http://codecheck.org.uk/codecheck/reference/validate_codecheck_yml.md)
  : Validate a CODECHECK configuration

- [`validate_codecheck_yml_crossref()`](http://codecheck.org.uk/codecheck/reference/validate_codecheck_yml_crossref.md)
  : Validate codecheck.yml metadata against CrossRef

- [`validate_codecheck_yml_metadata()`](http://codecheck.org.uk/codecheck/reference/validate_codecheck_yml_metadata.md)
  : Validate codecheck.yml metadata against an open scholarly database

- [`validate_codecheck_yml_orcid()`](http://codecheck.org.uk/codecheck/reference/validate_codecheck_yml_orcid.md)
  : Validate codecheck.yml metadata against ORCID

- [`validate_codecheck_yml_rules()`](http://codecheck.org.uk/codecheck/reference/validate_codecheck_yml_rules.md)
  : Validate a \`codecheck.yml\` against the CODECHECK rules

- [`validate_contents_references()`](http://codecheck.org.uk/codecheck/reference/validate_contents_references.md)
  : Validate codecheck.yml metadata against external references

- [`validate_register_rules()`](http://codecheck.org.uk/codecheck/reference/validate_register_rules.md)
  : Validate the register against the CODECHECK rules

- [`validate_wikidata_model()`](http://codecheck.org.uk/codecheck/reference/validate_wikidata_model.md)
  : Check the model's invariants

- [`validate_yaml_syntax()`](http://codecheck.org.uk/codecheck/reference/validate_yaml_syntax.md)
  : Validate YAML syntax of a codecheck.yml file

- [`verify_wikidata_export()`](http://codecheck.org.uk/codecheck/reference/verify_wikidata_export.md)
  : Check what actually arrived on Wikidata

- [`wikidata_creates()`](http://codecheck.org.uk/codecheck/reference/wikidata_creates.md)
  : Whether the export may create this kind of entity on a target

- [`wikidata_endpoint()`](http://codecheck.org.uk/codecheck/reference/wikidata_endpoint.md)
  : The SPARQL endpoint serving a kind of entity

- [`wikidata_entity_kinds()`](http://codecheck.org.uk/codecheck/reference/wikidata_entity_kinds.md)
  : The entity kinds of the model

- [`wikidata_model()`](http://codecheck.org.uk/codecheck/reference/wikidata_model.md)
  : The CODECHECK Wikidata model

- [`wikidata_pending()`](http://codecheck.org.uk/codecheck/reference/wikidata_pending.md)
  : The statements waiting on an item that does not exist yet

- [`wikidata_properties()`](http://codecheck.org.uk/codecheck/reference/wikidata_properties.md)
  : Every property the model uses, as a flat table

- [`wikidata_statements()`](http://codecheck.org.uk/codecheck/reference/wikidata_statements.md)
  : The statement definitions of one entity kind

- [`with_elapsed_log()`](http://codecheck.org.uk/codecheck/reference/with_elapsed_log.md)
  : Prefix every log line with the time elapsed since the render started

- [`write_meta_json()`](http://codecheck.org.uk/codecheck/reference/write_meta_json.md)
  : Write Build Metadata to JSON File

- [`zenodo_policy_check()`](http://codecheck.org.uk/codecheck/reference/zenodo_policy_check.md)
  : Check Zenodo record metadata against the CODECHECK curation policy
