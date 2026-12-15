CONFIG <- new.env()

utils::globalVariables(c("CONFIG"))

# REPOSITORY POLICY

# Organisations/groups a checked repository is allowed to live in, per
# platform, see `check_repository_org()`. "codecheckers" and "cdchck" are the
# project's own org/group; additional trusted orgs (e.g. community-run
# venues that host their own checks) can be added here.
CONFIG$ALLOWED_REPO_ORGS <- list(
  github = c("codecheckers", "reproducible-agile"),
  gitlab = c("cdchck")
)

# REGISTER TABLE

# Specifying the register table column widths
# The names in the list are the filter type
# For filters other than venues we use the general column widths
# Column widths: Work title doubled, Report reduced significantly
CONFIG$MD_TABLE_COLUMN_WIDTHS <- list(
  reg = list(
    # Main register and codecheckers: Certificate | Report | Work title | Venue | Type | Check date
    general = "|:-------|:--------------------------------------------------|:----------------------------------|:---------------|:---|:--------------------------|",
    # Venues filter: Certificate | Report | Work title | Check date
    # Work title carries the most content (full titles), Report is just a
    # short DOI/link - it previously had this backwards (register#84 followup).
    venues = "|:--------|:------------|:-------------------------------------------------------|:---------------|",
    # Works filter: Certificate | Report | Venue | Type | Check date |
    # Referenced as. The page's own h1 already names the work, so Work title
    # is dropped (like Venue/Type are for venues above). "Referenced as" says
    # whether the certificate's reference or one of its further references
    # (reference-other) is this page's DOI.
    works = "|:-------|:--------------------------------------------------|:---------------|:---|:-------------|:-------------|"
  ),

  non_reg = list(
    venues = "|:-----------|:---------------------|:----------|",
    venues_subcat = "|:---------------------|:----------|",
    codecheckers = "|:-----------|:---------------------|:----------|:------|",
    works = "|:---------------------------------------------|:---------------------------|:----------|",
    persons = "|:-----------|:---------------------|:----------|:----------|:------|",
    organisations = "|:-----------------------------|:-------------|:------------|:----------|:----------|:--------|"
  )
)

# Column configuration for register tables
# Hierarchical structure: filter -> file_type -> columns
# Special filter "default" is used for the main register and as fallback
# Per-filter configurations can override default for specific views
CONFIG$REGISTER_COLUMNS <- list(
  # Default configuration (main register, unfiltered)
  # Order per issue #101: Certificate, Report, Title, Venue, Type, Check date
  default = list(
    html = c("Certificate", "Report", "Work title", "Venue", "Type", "Check date"),
    md = c("Certificate", "Report", "Work title", "Venue", "Type", "Check date"),
    csv = c("Certificate ID", "Certificate Link", "Repository", "Repository Link", "Report", "Title", "Work reference", "OpenAlex", "Type", "Venue", "Check date"),
    # The table is subset by this list before render_register_json() sees it,
    # so a column missing here never reaches CONFIG$JSON_COLUMNS (register#50)
    json = c("Certificate ID", "Certificate Link", "Repository", "Repository Link", "Report", "Title", "Work reference", "OpenAlex", "Work ISSN", "Work venue", "Work publication date", "Type", "Venue", "Check date")
  ),

  # Venue-specific views (venue and type are redundant in page context)
  venues = list(
    html = c("Certificate", "Report", "Work title", "Check date"),
    md = c("Certificate", "Report", "Work title", "Check date"),
    csv = c("Certificate ID", "Certificate Link", "Repository", "Repository Link", "Report", "Title", "Work reference", "OpenAlex", "Check date"),
    json = c("Certificate ID", "Certificate Link", "Repository", "Repository Link", "Report", "Title", "Work reference", "OpenAlex", "Check date")
  ),

  # Codechecker-specific views (codechecker is redundant in page context)
  codecheckers = list(
    html = c("Certificate", "Report", "Work title", "Venue", "Type", "Check date"),
    md = c("Certificate", "Report", "Work title", "Venue", "Type", "Check date"),
    csv = c("Certificate ID", "Certificate Link", "Repository", "Repository Link", "Report", "Title", "Work reference", "OpenAlex", "Venue", "Type", "Check date"),
    json = c("Certificate ID", "Certificate Link", "Repository", "Repository Link", "Report", "Title", "Work reference", "OpenAlex", "Venue", "Type", "Check date")
  ),

  # Work-specific views (Work title is redundant - it's the page's own h1).
  # "Repository" and "OpenAlex" are kept in html/json (dropped again before the
  # visible table is built, see render_register_md()/render_register_json())
  # purely so generate_work_metadata_html()/schema.org can look up each row's
  # codecheck.yml and identifiers without needing the un-dropped
  # full_register_table.
  works = list(
    html = c("Certificate", "Report", "Venue", "Type", "Check date", "Referenced as", "Repository", "OpenAlex", "Work publication date"),
    md = c("Certificate", "Report", "Venue", "Type", "Check date", "Referenced as"),
    csv = c("Certificate ID", "Certificate Link", "Repository", "Repository Link", "Report", "Title", "Work reference", "OpenAlex", "Venue", "Type", "Check date", "Referenced as"),
    json = c("Certificate ID", "Certificate Link", "Repository", "Repository Link", "Report", "Title", "Work reference", "OpenAlex", "Venue", "Type", "Check date", "Referenced as")
  ),

  # Person-specific views. "Role" (author/codechecker) is what
  # create_persons_md_table() splits the two on-page tables by; every other
  # column is the same set codecheckers uses so both role-tables can share
  # one column subset. No "md" entry: see CONFIG$FILTERS_WITHOUT_MD.
  persons = list(
    html = c("Certificate", "Report", "Work title", "Venue", "Type", "Check date", "Role"),
    csv = c("Certificate ID", "Certificate Link", "Repository", "Repository Link", "Report", "Title", "Work reference", "OpenAlex", "Venue", "Type", "Check date", "Role"),
    json = c("Certificate ID", "Certificate Link", "Repository", "Repository Link", "Report", "Title", "Work reference", "OpenAlex", "Venue", "Type", "Check date", "Role")
  ),

  # Organisation pages show the same two role-tables as a person page, plus
  # the person each row is attributed through ("Person"), since an
  # organisation is only ever on a certificate by way of one of its people
  # (register#53). No "md" entry: see CONFIG$FILTERS_WITHOUT_MD.
  organisations = list(
    html = c("Certificate", "Report", "Work title", "Venue", "Type", "Check date", "Role", "Person"),
    csv = c("Certificate ID", "Certificate Link", "Repository", "Repository Link", "Report", "Title", "Work reference", "OpenAlex", "Venue", "Type", "Check date", "Role", "Person"),
    json = c("Certificate ID", "Certificate Link", "Repository", "Repository Link", "Report", "Title", "Work reference", "OpenAlex", "Venue", "Type", "Check date", "Role", "Person")
  )
)

CONFIG$DIR_TEMP_REGISTER_CODECHECKER <- "docs/temp_register_codechecker.csv"
CONFIG$FILTER_COLUMN_NAMES <- list(
  "venues" = "Venue",
  "codecheckers" = "Codechecker",
  "works" = "Work",
  "persons" = "Person",
  "organisations" = "Organisation"
)

# register.md is only worth publishing for a page whose main content is one
# table - venues, codecheckers and works all are, but a person page shows
# two (works authored, checks conducted), and a single markdown table can't
# represent that without collapsing the role distinction. Filters listed
# here get every other output (html, json, csv) but no register.md, and the
# HTML footer's "Markdown" link is omitted for them (see
# generate_html_postfix_hrefs_reg()).
CONFIG$FILTERS_WITHOUT_MD <- c("persons", "organisations")

CONFIG$NO_CODECHECKS_VENUE_TYPE <- list()

CONFIG$MD_TITLES <- list(
  "default" = function(table_details){
    "CODECHECK Register"
  },

  "codecheckers" = function(table_details){
    identifier <- table_details[["name"]]
    # Check if it's an ORCID (format: NNNN-NNNN-NNNN-NNNX) or GitHub username
    if (grepl("^\\d{4}-\\d{4}-\\d{4}-\\d{3}[0-9X]$", identifier)) {
      # ORCID format
      auth_name <- CONFIG$DICT_ORCID_ID_NAME[[identifier]]
    } else {
      # GitHub username
      auth_name <- CONFIG$DICT_GITHUB_USERNAME_NAME[[identifier]]
    }
    paste0("Codechecks by ", auth_name)
  },

  "venues" = function(table_details) {
    venue_name <- table_details[["name"]]
    paste0("CODECHECKs for ", venue_name)
  },

  # table_details$title is set by generate_table_details()'s "works" branch,
  # extracted from the group's own "Work title" column - the DOI itself
  # (table_details$name) is the fallback for the rare case that column is
  # missing.
  "works" = function(table_details) {
    title <- table_details[["title"]]
    if (is.null(title) || is.na(title) || !nzchar(title)) title <- table_details[["name"]]
    paste0("CODECHECKs of ", title)
  },

  # Bare name, not "Codechecks by X" - #123's person page covers both
  # authoring and checking, so a role-specific title would be wrong for the
  # ~79% of people who only ever appear as an author.
  "persons" = function(table_details) {
    orcid <- table_details[["name"]]
    person_name <- CONFIG$DICT_ORCID_ID_NAME[[orcid]]
    if (is.null(person_name)) person_name <- orcid
    person_name
  },

  # The organisation's name from ror.org, falling back to the bare ROR when
  # the record could not be read.
  "organisations" = function(table_details) {
    ror <- table_details[["name"]]
    name <- table_details[["title"]]
    if (is.null(name) || is.na(name) || !nzchar(name)) name <- ror
    name
  },

  "certs" = "CODECHECK Certificate"
)

CONFIG$HREF_DETAILS <- list(
  "csv_source" = list(base_url = "https://raw.githubusercontent.com/codecheckers/register/master/", ext = ".csv"),
  "searchable_csv" = list(base_url ="https://github.com/codecheckers/register/blob/master/", ext = ".csv"),
  "json" = list(base_url = "https://codecheck.org.uk/register/", ext = ".json"),
  "md" = list(base_url = "https://codecheck.org.uk/register/", ext = ".md")
)

# List of hyperlinks
CONFIG$HYPERLINKS <- list(
  certs = "https://codecheck.org.uk/register/certs/",
  venues = "https://codecheck.org.uk/register/venues/",
  register = "https://codecheck.org.uk/register/",
  codecheckers = "https://codecheck.org.uk/register/codecheckers/",
  works = "https://codecheck.org.uk/register/works/",
  persons = "https://codecheck.org.uk/register/persons/",
  organisations = "https://codecheck.org.uk/register/organisations/",
  orcid = "https://orcid.org/",
  osf = "https://osf.io/",
  gitlab = "https://gitlab.com/",
  github = "https://github.com/",
  doi = "https://doi.org/",
  codecheck_issue = "https://github.com/codecheckers/register/issues/",
  zenodo_deposit = "https://zenodo.org/deposit/",
  zenodo_community = "https://zenodo.org/communities/codecheck/",
  zenodo = "https://zenodo.org/records/",
  wikidata = "https://www.wikidata.org/entity/"
)

# Plural of venue subcategories 
CONFIG$VENUE_SUBCAT_PLURAL <- list(
  conference = "conferences",
  journal = "journals",
  community = "communities",
  institution = "institutions"
)

# Venues merged into another one, see generate_venue_redirects(): the old page
# below docs/venues/ redirects to the target's.
CONFIG$VENUE_REDIRECTS <- list(
  list(venue = "preprint", page = "communities/preprint",
       target = "communities/codecheck", name = "CODECHECK")
)

# Stable venue-type -> colour map. The statistics page used to derive these by
# position from the order the types happen to first appear in the data, which
# silently reassigns colours as the register grows; the codecheckers table
# (register#92) and the codechecker donut (register#207) need the same colours
# as that page, so the mapping is pinned here by name. The values are the
# colours the statistics page produced before this was pinned down.
CONFIG$VENUE_TYPE_COLORS <- list(
  journal = "#2c7a4b",
  community = "#3f7fbf",
  conference = "#c97a2c",
  institution = "#8a4fbf"
)

# Used for any venue type not listed above, so a new type is visibly neutral
# rather than borrowing another type's colour.
CONFIG$VENUE_TYPE_COLOR_FALLBACK <- "#8a8a8a"

# NON-REGISTER_TABLE
CONFIG$NON_REG_TITLE_BASE <- "CODECHECK List of"
CONFIG$NON_REG_TITLE_FNS <- list(
  codecheckers = function(subcat=NULL){
    return("All codecheckers")
  },

  venues = function(subcat){
    if (is.null(subcat)){
      return("All CODECHECK venues")
    }

    else{
      # Pluralizing the venue subcat
      plural_subcat <- switch (subcat,
        "conference" = "conferences",
        "journal" = "journals",
        "community" = "communities",
        "institution" = "institutions"
      )
      return(paste("CODECHECK List of", plural_subcat))
    }
  },

  works = function(subcat = NULL) {
    "All checked works"
  },

  # #123: the overview page's heading is "People", not "codecheckers" - it
  # now covers paper authors as well as codecheckers.
  persons = function(subcat = NULL) {
    "People"
  },

  organisations = function(subcat = NULL) {
    "Organisations"
  }
)

# The provenance note shown at the bottom of the organisation pages
# (register#53). Organisation affiliations are not recorded in the register
# itself: they are read off public ORCID profiles, so the pages are
# necessarily incomplete and must say so.
CONFIG$ORGANISATION_NOTE <- paste0(
  "<p class=\"page-note\"><strong>Best effort data.</strong> ",
  "Affiliations come from public ORCID profiles, matched against the publication date of ",
  "the work or the date of the check. People without a ROR-identified affiliation on ",
  "record are not listed here.</p>"
)

# Notes rendered below the content of an individual page (see
# CONFIG$NON_REG_EXTRA_TEXT for the same thing on a listing page).
CONFIG$PAGE_NOTES <- list(
  organisations = CONFIG$ORGANISATION_NOTE
)

CONFIG$NON_REG_EXTRA_TEXT <- list(
  codecheckers = "<i>\\*Note that the total number of codechecks is less than 
    the collective sum of individual codecheckers' number of codechecks. 
    This is because some codechecks involved more than one codechecker.</i>",

  organisations = CONFIG$ORGANISATION_NOTE
)

CONFIG$NON_REG_SUBTEXT <- list(
  codecheckers = function(table, subcat=NULL){
    no_codecheckers <- nrow(table)
    return(paste0("In total, ", no_codecheckers, " codecheckers contributed ", CONFIG$NO_CODECHECKS, " codechecks."))
  },

  venues = function(table, subcat = NULL){
    # Case there are no subcategories
    if (is.null(subcat)){
      no_venues <- nrow(table)
      return(paste0("In total, ", CONFIG$NO_CODECHECKS, " codechecks were completed for ", no_venues, " venues."))
    }

    # Case we have subcategories
    else{
      no_venues_subcat <- nrow(table)
      total_codechecks <- CONFIG$NO_CODECHECKS_VENUE_TYPE[[subcat]]
      codecheck_word <- if (total_codechecks == 1) "codecheck" else "codechecks"
      venue_name_subtext <- subcat

      # Making the venue_name_subtext plural if necessary
      if (no_venues_subcat > 1){
        venue_name_subtext <- CONFIG$VENUE_SUBCAT_PLURAL[[subcat]]
      }
      return(paste0("In total, ", total_codechecks, " ", codecheck_word, " were completed for ", no_venues_subcat, " ", venue_name_subtext, "."))
    }
  },

  works = function(table, subcat = NULL) {
    no_works <- nrow(table)
    paste0("In total, ", no_works, " checked works are listed here.")
  },

  persons = function(table, subcat = NULL) {
    no_persons <- nrow(table)
    # Columns are already renamed to their display names here, but still
    # numeric (hyperlinks are added later); a person can be in both groups.
    # No ": " in the text - it ends up in the YAML front matter unquoted.
    col_names <- CONFIG$NON_REG_TABLE_COL_NAMES[["persons"]]
    no_authors <- sum(table[[col_names[["no_works"]]]] > 0)
    no_checkers <- sum(table[[col_names[["no_checks"]]]] > 0)
    paste0("In total, ", no_persons, " people have authored or checked a work in the register - ",
           no_checkers, " conducted checks and ", no_authors, " authored checked works",
           " (some people are in both groups).")
  },

  organisations = function(table, subcat = NULL) {
    no_organisations <- nrow(table)
    paste0("In total, ", no_organisations, " organisations are affiliated with a work or a check in the register.")
  }
)

# Note that the order of the names in the list will be the order of table columns in html and json
CONFIG$NON_REG_TABLE_COL_NAMES <- list(
  "codecheckers" = c(
    "codechecker_name" = "Codechecker name",
    "Codechecker" = "ORCID",
    "no_codechecks" = "No. of codechecks",
    "check_types" = "Check types"
  ),

  "venues" = c(
    "Venue" = "Venue name",
    "Type" = "Venue type",
    "no_codechecks" = "No. of codechecks",
    "venue_label" = "Issue label"
  ),

  "works" = c(
    "Title" = "Work title",
    "Work" = "DOI",
    "no_checks" = "No. of checks"
  ),

  "persons" = c(
    "person_name" = "Name",
    "Person" = "ORCID",
    "no_works" = "Works authored",
    "no_checks" = "Checks conducted",
    "check_types" = "Check types"
  ),

  "organisations" = c(
    "organisation_name" = "Organisation",
    "Organisation" = "ROR",
    "country" = "Country",
    "no_works" = "Works authored",
    "no_checks" = "Checks conducted",
    "no_persons" = "People"
  )
)

# REGISTER FILTER SUBCATEGORIES
# Each filter can be further divided into each of these subgroups
CONFIG$FILTER_SUBCATEGORIES <- list(
  venues = list("community", "journal", "conference", "institution") 
)

# For each filter with subcategories we have a reference to the column
# in the register table that refers to the subcat name
CONFIG$FILTER_SUBCAT_COLUMNS <- list(
  venues = "Type"
)

# OTHERS
CONFIG$DICT_ORCID_ID_NAME <- list()
# DOI -> the other references of the same work, see build_work_relations()
CONFIG$WORK_RELATIONS <- list()
CONFIG$DICT_GITHUB_USERNAME_NAME <- list()  # Maps GitHub usernames to codechecker names

# Delaying requests by 1 second to adhere to the rate limit of 60 requests/minute for Zenodo
CONFIG$CERT_REQUEST_DELAY <- 1

# Number of items in the featured lists of certificates
CONFIG$FEATURED_COUNT <- 10

# CERT LINKS
CONFIG$CERT_LINKS <- list(
  osf_api = "https://api.osf.io/v2/",
  zenodo_api = "https://zenodo.org/api/records/",
  crossref_api = "https://api.crossref.org/works/",
  openalex_api = "https://api.openalex.org/works/",
  researchequals_api = "https://researchequals.com/api/"
)

CONFIG$CERTS_URL_PREFIX <- "https://doi.org/"

# Licences advertised through the FAIR Signposting `license` links
# (codecheckers/register#55). A certificate is CC-BY 4.0, which is what the
# Zenodo community curation policy requires of every deposited certificate;
# the register data is dedicated to the public domain under CC0 1.0, replacing
# ODC-By (codecheckers/register#225) - see the LICENSE file of the register
# repository, which puts the code under MIT and the data under CC0.
CONFIG$LICENSE_CERT <- "https://creativecommons.org/licenses/by/4.0/"
CONFIG$LICENSE_REGISTER <- "https://creativecommons.org/publicdomain/zero/1.0/"

# THE SOURCES OF THE INFORMATION ON THE REGISTER PAGES
# One entry per outside service, listed on the licensing page (see
# create_licensing_page()) and linked from the pages with the scales icon (see
# license_link_html()). The name of an entry is its anchor on that page.
# `license` is only given where the service's own documentation states it, with
# `terms_url` the page that does; checked 2026-11-27 (register#225). OSF's
# statement could not be verified, so no licence is claimed for it. For
# ResearchEquals, `terms_url` documents that a module's creator chooses its
# licence (checked 2026-12-01); that metadata are facts is the maintainer's
# statement.
CONFIG$DATA_SOURCES <- list(
  crossref = list(
    name = "Crossref", url = "https://www.crossref.org/",
    used_for = "Abstracts, publication dates, reference types and licences of works.",
    license = "Reusable without restriction, except abstracts",
    terms_url = "https://www.crossref.org/documentation/retrieve-metadata/",
    note = "The copyright of an abstract is held by the publisher or the authors."),
  openalex = list(
    name = "OpenAlex", url = "https://openalex.org/",
    used_for = "Work identifiers, publication dates and venues of works, abstracts where Crossref has none, and licences of works.",
    license = "CC0 1.0",
    terms_url = "https://help.openalex.org/access/overview/",
    note = "An abstract remains the work of its authors or publisher."),
  datacite = list(
    name = "DataCite", url = "https://datacite.org/",
    used_for = "Publication dates and reference types of DOIs registered with DataCite, and the citation preview on certificate pages (data.crosscite.org).",
    license = "CC0 1.0 (waiver of the DataCite Data File)",
    terms_url = "https://support.datacite.org/docs/datacite-data-file-use-policy",
    note = ""),
  orcid = list(
    name = "ORCID", url = "https://orcid.org/",
    used_for = "Identifiers of people and their affiliations.",
    license = "CC0 1.0 (ORCID Public Data File)",
    terms_url = "https://info.orcid.org/public-data-file-use-policy/",
    note = "The register reads the public API. The ORCID name and logos are excluded from the waiver."),
  ror = list(
    name = "ROR", url = "https://ror.org/",
    used_for = "Names, aliases, locations, founding years and websites of organisations.",
    license = "CC0 1.0",
    terms_url = "https://doi.org/10.5281/zenodo.6347574",
    note = ""),
  wikidata = list(
    name = "Wikidata", url = "https://www.wikidata.org/",
    used_for = "Item identifiers of certificates, works, people and organisations, and which logo an organisation has.",
    license = "CC0 1.0",
    terms_url = "https://www.wikidata.org/wiki/Wikidata:Licensing",
    note = ""),
  commons = list(
    name = "Wikimedia Commons", url = "https://commons.wikimedia.org/",
    used_for = "Logos of organisations.",
    license = "Set for each file on its description page",
    terms_url = "https://commons.wikimedia.org/wiki/Commons:Reusing_content_outside_Wikimedia",
    note = "Logos may also be protected as trademarks."),
  zenodo = list(
    name = "Zenodo", url = "https://zenodo.org/",
    used_for = "Certificates and the metadata of their records, and codecheck.yml files.",
    license = "Metadata CC0, except email addresses",
    terms_url = "https://about.zenodo.org/policies/",
    note = "The files of a record are under the licence of that record."),
  researchequals = list(
    name = "ResearchEquals", url = "https://www.researchequals.com/",
    used_for = "Certificates and the metadata of their records.",
    license = "Chosen by the creator of each module",
    terms_url = "https://docs.researchequals.com/chapters/first-module.html",
    note = "A certificate must be CC BY 4.0. Metadata are facts and in the public domain by default."),
  osf = list(
    name = "OSF", url = "https://osf.io/",
    used_for = "Certificates, the metadata of their records, and codecheck.yml files.",
    license = "",
    terms_url = "https://osf.io/terms/",
    note = "See the terms of the service; files are under the licence of their project."),
  github = list(
    name = "GitHub", url = "https://github.com/",
    used_for = "codecheck.yml files: title and authors of the work, codecheckers, and the summary of a check.",
    license = "The licence of each repository",
    terms_url = "https://docs.github.com/en/site-policy/github-terms/github-terms-of-service",
    note = ""),
  gitlab = list(
    name = "GitLab", url = "https://gitlab.com/",
    used_for = "codecheck.yml files, as for GitHub.",
    license = "The licence of each repository",
    terms_url = "https://about.gitlab.com/terms/",
    note = "")
)

# CITATION METADATA OF CERTIFICATE PAGES
# The publisher of a CODECHECK certificate as a work, used for the Highwire
# citation_publisher/citation_technical_report_institution tags and the
# schema.org publisher of a certificate page. Deliberately *not* the publisher
# the Zenodo curation policy prescribes for the record ("CODECHECK Community on
# Zenodo", see R/zenodo.R): that names one archived copy, while certificates are
# also published on OSF and ResearchEquals.
CONFIG$CERT_PUBLISHER <- "CODECHECK Initiative"

# Keywords every certificate page carries, joined with the certificate's venue
CONFIG$CERT_KEYWORDS <- c("CODECHECK", "reproducibility", "code execution")

# Language of the certificate pages, for citation_language and inLanguage
CONFIG$CERT_LANGUAGE <- "en"
CONFIG$CERT_DPI <- 72

CONFIG$CERT_DOWNLOAD_AND_CONVERT <- TRUE

# DIRECTORIES
CONFIG$CERTS_DIR <- list(
  cert = "docs/certs"
)

CONFIG$TEMPLATE_DIR<- list(
  "non_reg" = list(
    "postfix" = system.file("extdata", "templates/non_reg_tables/index_postfix_template.html", package = "codecheck"),
    "header" = system.file("extdata", "templates/general/index_header_template.html", package = "codecheck"),
    "prefix" = system.file("extdata", "templates/general/index_prefix_template.html", package = "codecheck"),
    "md_template" = system.file("extdata", "templates/non_reg_tables/template.md", package = "codecheck")
  ),
  "reg" = list(
    "postfix" = system.file("extdata", "templates/reg_tables/index_postfix_template.html", package = "codecheck"),
    "header" = system.file("extdata", "templates/general/index_header_template.html", package = "codecheck"),
    "prefix" = system.file("extdata", "templates/general/index_prefix_template.html", package = "codecheck"),
    "md_template" = system.file("extdata", "templates/reg_tables/template.md", package = "codecheck")
  ),
  "cert" = list(
    "postfix" = system.file("extdata", "templates/cert/index_postfix_template.html", package = "codecheck"),
    "header" = system.file("extdata", "templates/general/index_header_template.html", package = "codecheck"),
    "prefix" = system.file("extdata", "templates/general/index_prefix_template.html", package = "codecheck"),
    md_template_base = system.file("extdata", "templates/cert/template_base.md", package = "codecheck"),
    md_template_no_cert = system.file("extdata", "templates/cert/template_no_cert.md", package = "codecheck")
  )
)

# DICT OF VENUE NAMES
# This is loaded dynamically from venues.csv by load_venues_config()
# Initialize as empty list for compatibility
CONFIG$DICT_VENUE_NAMES <- list()

# JSON FILE INFORMATION
# List specifying the columns to keep for JSON files
# This is used by render_register_json() to filter columns
CONFIG$JSON_COLUMNS <- c(
  "Certificate ID",
  "Certificate Link",
  "Certificate PDF",
  "Repository",
  "Repository Link",
  "Report",
  "Title",
  "Work reference",
  "OpenAlex",
  # what the work's own OpenAlex record says about where and when it appeared
  # (register#50), which is not what the Venue column says
  "Work ISSN",
  "Work venue",
  "Work publication date",
  "Type",
  "Venue",
  "Check date"
)
