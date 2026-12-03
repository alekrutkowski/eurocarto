#' European country groups and identifiers
#'
#' A small, offline country registry for selecting maps. Membership is a dated
#' snapshot (3 December 2026), not a live political-status service. Eurostat uses
#' `EL` for Greece and `UK` for the United Kingdom; `iso2` contains `GR` and `GB`.
#'
#' @param group One or more of `"all"`, `"eu"`, `"candidate"`, `"efta"`, `"uk"`,
#'   or `"potential"`. `"all"` contains the EU27, nine candidates, EFTA4 and the
#'   UK. `"potential"` adds Kosovo (the use of this designation is without
#'   prejudice to positions on status).
#' @return A fresh `data.table` with `geo`, `name`, `iso2`, and `group` columns.
#' @source <https://www.consilium.europa.eu/en/topics/eu-enlargement/>
#'   and <https://www.efta.int/about-efta/european-free-trade-association>.
#' @examples
#' euro_countries()
#' euro_countries(c("eu", "efta"))
#' @export
euro_countries <- function(group = "all") {
  if (is.factor(group)) group <- as.character(group)
  stopifnot("group must be nonempty character without missing values" =
              is.character(group) && length(group) > 0L && !anyNA(group))
  aliases <- c(all = "all", eu = "eu", eu27 = "eu", candidates = "candidate",
               candidate = "candidate", efta = "efta", uk = "uk",
               potential = "potential")
  chosen <- unname(aliases[tolower(trimws(group))])
  stopifnot("group must be all, eu, candidate, efta, uk, or potential" =
              !anyNA(chosen))
  if ("all" %in% chosen) chosen <- unique(c(setdiff(chosen, "all"),
                                           "eu", "candidate", "efta", "uk"))
  out <- data.table::data.table(
    geo = c("AT", "BE", "BG", "HR", "CY", "CZ", "DK", "EE", "FI", "FR",
            "DE", "EL", "HU", "IE", "IT", "LV", "LT", "LU", "MT", "NL",
            "PL", "PT", "RO", "SK", "SI", "ES", "SE", "AL", "BA", "GE",
            "MD", "ME", "MK", "RS", "TR", "UA", "IS", "LI", "NO", "CH",
            "UK", "XK"),
    name = c("Austria", "Belgium", "Bulgaria", "Croatia", "Cyprus", "Czechia",
             "Denmark", "Estonia", "Finland", "France", "Germany", "Greece",
             "Hungary", "Ireland", "Italy", "Latvia", "Lithuania", "Luxembourg",
             "Malta", "Netherlands", "Poland", "Portugal", "Romania", "Slovakia",
             "Slovenia", "Spain", "Sweden", "Albania", "Bosnia and Herzegovina",
             "Georgia", "Moldova", "Montenegro", "North Macedonia", "Serbia",
             "T\u00fcrkiye", "Ukraine", "Iceland", "Liechtenstein", "Norway",
             "Switzerland", "United Kingdom", "Kosovo"),
    group = c(rep("eu", 27L), rep("candidate", 9L), rep("efta", 4L),
              "uk", "potential")
  ) %>% .[get("group") %in% chosen]
  out[, iso2 := ifelse(geo == "EL", "GR", ifelse(geo == "UK", "GB", geo))]
  data.table::setcolorder(out, c("geo", "name", "iso2", "group"))
  stopifnot("country registry must have unique nonmissing identifiers" =
              !anyNA(out$geo) && !anyDuplicated(out$geo),
            "country registry must be a data.table" = data.table::is.data.table(out))
  out[]
}

.ec_normalize_geo <- function(x) {
  out <- toupper(trimws(as.character(x)))
  out[!is.na(out) & out == "GR"] <- "EL"
  out[!is.na(out) & out == "GB"] <- "UK"
  out
}

.ec_country_codes <- function(countries) {
  if (is.factor(countries)) countries <- as.character(countries)
  stopifnot("countries must be nonempty character without missing values" =
              is.character(countries) && length(countries) > 0L &&
              !anyNA(countries) && all(nzchar(trimws(countries))))
  registry <- euro_countries(c("all", "potential"))
  groups <- c("all", "eu", "eu27", "candidate", "candidates", "efta", "uk", "potential")
  resolve <- function(x) {
    low <- tolower(trimws(x))
    # Uppercase UK is a country code; either interpretation selects the same row.
    if (low %in% groups) return(euro_countries(low)$geo)
    code <- .ec_normalize_geo(x)
    if (grepl("^[A-Z]{2}$", code)) return(code)
    if (low == "turkey") return("TR")
    if (low %in% c("czech republic")) return("CZ")
    hit <- which(tolower(registry$name) == low)
    if (length(hit)) return(registry$geo[hit])
    stop("Unknown country or group: ", x,
         ". Use euro_countries() or two-letter country codes.", call. = FALSE)
  }
  out <- unique(unlist(lapply(countries, resolve), use.names = FALSE))
  stopifnot("resolved countries must be unique nonempty codes" =
              length(out) > 0L && !anyNA(out) && !anyDuplicated(out))
  out
}
