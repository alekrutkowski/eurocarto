#' Retrieve a filtered Eurostat table
#'
#' Calls Eurostat's Statistics API and decodes JSON-stat 2.0, including sparse
#' values and observation-status flags. Every returned dimension is retained,
#' so callers can inspect units, age groups, frequency and other distinctions
#' before mapping. Missing observations remain `NA`; zero is preserved as zero.
#'
#' @param dataset Eurostat dataset code, for example `"nama_10r_3gdp"`.
#' @param filters Named list of API filters. Values may be vectors, which are
#'   sent as repeated parameters. For example,
#'   `list(unit="EUR_HAB", geo=c("DE111","PL911"))`. `geoLevel="nuts3"`
#'   requests a geographic level and cannot be combined with `geo`.
#' @param time Optional time code or vector of codes, for example `2023` or
#'   `c("2021","2022")`. Time is returned as character, allowing annual,
#'   quarterly and monthly codes. Use `filters=list(lastTimePeriod=1)` for
#'   the latest time period in a dataset; it need not be nonmissing everywhere.
#' @param lang Response-label language: `"en"`, `"fr"`, or `"de"`.
#' @param cache Use the local response cache.
#' @param offline Read the exact cached query without accessing the network.
#' @param refresh Replace a previous response after a successful download.
#' @return A `data.table` with the original dimension codes and numeric `value`
#'   plus character `status`. Geographic datasets normally contain `geo` and
#'   `time`. The `eurocarto_data` attribute contains dataset label, update time,
#'   source URL and dimension labels. The cache is a snapshot; set
#'   `refresh=TRUE` to request revisions. The option `eurocarto.max_cells`
#'   (default five million) limits the decoded table size.
#' @source <https://ec.europa.eu/eurostat/web/user-guides/data-browser/api-data-access/api-detailed-guidelines/api-statistics>
#' @examples
#' \dontrun{
#' gdp <- euro_data("nama_10r_3gdp",
#'   filters = list(unit = "EUR_HAB", geo = c("DE111", "PL911")), time = 2023)
#' gdp[]
#' }
#' @export
euro_data <- function(dataset, filters = list(), time = NULL, lang = "en",
                       cache = TRUE, offline = FALSE, refresh = FALSE) {
  stopifnot("dataset must be one alphanumeric Eurostat dataset code" =
              is.character(dataset) && length(dataset) == 1L && !is.na(dataset) &&
              grepl("^[A-Za-z0-9_]+$", dataset),
            "lang must be en, fr or de" = is.character(lang) && length(lang) == 1L &&
              !is.na(lang) && tolower(lang) %in% c("en", "fr", "de"))
  query <- .ec_eurostat_filters(filters, time)
  url <- .ec_eurostat_url(dataset, query, lang)
  out <- .ec_cached_read(url, "json", .ec_read_jsonstat, cache, offline, refresh)
  meta <- attr(out, "eurocarto_data", exact = TRUE)
  meta$dataset <- dataset
  meta$source <- url
  meta$filters <- query
  meta$cached_at <- attr(out, "eurocarto_cached_at", exact = TRUE)
  attr(out, "eurocarto_data") <- meta
  attr(out, "eurocarto_source") <- url
  attr(out, "eurocarto_attribution") <- paste0("Data: Eurostat, ", dataset)
  stopifnot("Eurostat response must be a data.table with numeric value and status" =
              data.table::is.data.table(out) && is.numeric(out$value) &&
              is.character(out$status),
            "observation values must be finite or missing" =
              all(is.finite(out$value) | is.na(out$value)))
  out[]
}

.ec_eurostat_filters <- function(filters, time) {
  stopifnot("filters must be a named list with unique nonempty names" =
              is.list(filters) && (length(filters) == 0L ||
                (!is.null(names(filters)) && !anyNA(names(filters)) &&
                 all(nzchar(names(filters))) && !anyDuplicated(tolower(names(filters))))))
  keys <- tolower(names(filters))
  if (length(filters)) {
    stopifnot("filter names may contain only letters, digits and underscore" =
                all(grepl("^[A-Za-z][A-Za-z0-9_]*$", names(filters))),
              "lang and format are not dimension filters" =
                !any(keys %in% c("lang", "format")),
              "each filter must contain nonmissing scalar codes or a vector of codes" =
                all(vapply(filters, function(x) (is.character(x) || is.numeric(x)) &&
                    length(x) > 0L && !anyNA(x) && all(nzchar(as.character(x))) &&
                    (!is.numeric(x) || all(is.finite(x))), logical(1))))
  }
  if (!is.null(time)) {
    stopifnot("time must contain nonmissing time codes" =
                (is.character(time) || is.numeric(time)) && length(time) > 0L &&
                !anyNA(time) && all(nzchar(as.character(time))) &&
                (!is.numeric(time) || all(is.finite(time))),
              "use time only once, either as an argument or a filter" =
                !any(keys %in% c("time", "time_period")))
    filters$time <- time
    keys <- tolower(names(filters))
  }
  if (all(c("geo", "geolevel") %in% keys))
    stop("Eurostat does not accept geo and geoLevel in the same query.", call. = FALSE)
  time_keys <- intersect(keys, c("time", "time_period", "lasttimeperiod",
                                 "sincetimeperiod", "untiltimeperiod"))
  if (length(time_keys) > 1L &&
      !setequal(time_keys, c("sincetimeperiod", "untiltimeperiod")))
    stop("Use one time filter, or the sinceTimePeriod/untilTimePeriod pair.", call. = FALSE)
  canonical <- c(geolevel = "geoLevel", lasttimeperiod = "lastTimePeriod",
                 sincetimeperiod = "sinceTimePeriod", untiltimeperiod = "untilTimePeriod",
                 time_period = "time")
  if (length(filters)) {
    names(filters) <- vapply(keys, function(k) if (k %in% names(canonical)) canonical[[k]] else k, character(1))
    filters <- lapply(filters, function(x) sort(unique(as.character(x))))
    if ("geo" %in% names(filters)) filters$geo <- sort(unique(.ec_normalize_geo(filters$geo)))
    if ("lastTimePeriod" %in% names(filters)) {
      z <- suppressWarnings(as.numeric(filters$lastTimePeriod))
      stopifnot("lastTimePeriod must be one positive integer" =
                  length(z) == 1L && is.finite(z) && z > 0 && z == floor(z))
    }
    filters <- filters[order(names(filters))]
  }
  filters
}

.ec_eurostat_url <- function(dataset, filters, lang) {
  query <- c(list(format = "JSON", lang = toupper(lang)), filters)
  encoded <- unlist(Map(function(key, values)
    paste0(utils::URLencode(key, reserved = TRUE), "=",
           vapply(values, utils::URLencode, character(1), reserved = TRUE)),
    names(query), query), use.names = FALSE)
  paste0("https://ec.europa.eu/eurostat/api/dissemination/statistics/1.0/data/",
         tolower(dataset), "?", paste(encoded, collapse = "&"))
}

.ec_read_jsonstat <- function(path) {
  object <- jsonlite::fromJSON(path, simplifyVector = FALSE)
  if (!is.null(object$error))
    stop("Eurostat API error: ", paste(unlist(object$error), collapse = " "), call. = FALSE)
  if (!is.null(object$warning))
    stop("Eurostat API warning: ", paste(unlist(object$warning), collapse = " "),
         ". Narrow the filters or retry later; no partial response was cached.", call. = FALSE)
  .ec_decode_jsonstat(object)
}

.ec_decode_jsonstat <- function(x) {
  ids <- unlist(x$id, use.names = FALSE)
  sizes <- unlist(x$size, use.names = FALSE)
  if (!is.character(ids) || !length(ids) || anyNA(ids) || anyDuplicated(ids) ||
      length(ids) != length(sizes) || !is.numeric(sizes) || anyNA(sizes) ||
      any(sizes < 0 | sizes != floor(sizes)) ||
      !is.list(x$dimension) || !all(ids %in% names(x$dimension)))
    stop("Malformed JSON-stat dimensions.", call. = FALSE)
  if (any(ids %in% c("value", "status")))
    stop("JSON-stat dimension names collide with value or status.", call. = FALSE)
  n <- prod(sizes)
  limit <- getOption("eurocarto.max_cells", 5e6)
  stopifnot("eurocarto.max_cells must be a positive finite number" =
              is.numeric(limit) && length(limit) == 1L && is.finite(limit) && limit >= 1)
  if (!is.finite(n) || n > limit || n > .Machine$integer.max)
    stop("Eurostat response has too many cells (", format(n, scientific = FALSE),
         "). Narrow filters or raise options(eurocarto.max_cells=...).", call. = FALSE)
  labels <- vector("list", length(ids))
  names(labels) <- ids
  categories <- Map(function(id, size) {
    category <- x$dimension[[id]]$category
    index <- category$index
    if (is.null(index) && size <= 1L) index <- names(category$label)
    if (is.null(index) && size == 0L) index <- character()
    if (is.null(index)) stop("Missing JSON-stat category index for ", id, call. = FALSE)
    if (!is.null(names(index))) {
      positions <- suppressWarnings(as.numeric(unlist(index, use.names = FALSE)))
      if (length(positions) != size || anyNA(positions) ||
          !identical(sort(positions), as.numeric(seq_len(size) - 1L)))
        stop("Invalid JSON-stat category positions for ", id, call. = FALSE)
      codes <- names(index)[order(positions)]
    } else codes <- if (size == 0L) character() else unlist(index, use.names = FALSE)
    if (!is.character(codes) || length(codes) != size || anyNA(codes) || anyDuplicated(codes))
      stop("Invalid JSON-stat category codes for ", id, call. = FALSE)
    codes
  }, ids, sizes)
  names(categories) <- ids
  labels <- lapply(ids, function(id) unlist(x$dimension[[id]]$category$label, use.names = TRUE))
  names(labels) <- ids
  rows <- seq_len(n) - 1L
  columns <- lapply(seq_along(ids), function(i) {
    stride <- if (i == length(sizes)) 1 else prod(sizes[seq.int(i + 1L, length(sizes))])
    if (n == 0L) character() else categories[[i]][(rows %/% stride) %% sizes[i] + 1L]
  })
  names(columns) <- ids
  out <- data.table::as.data.table(columns)
  out[, value := .ec_expand_json_field(x$value, n, numeric = TRUE)]
  out[, status := .ec_expand_json_field(x$status, n, numeric = FALSE)]
  if ("geo" %in% names(out)) out[, geo := .ec_normalize_geo(geo)]
  attr(out, "eurocarto_data") <- list(label = x$label, updated = x$updated,
    dimension_labels = labels, dimension_codes = categories,
    status_labels = x$extension$status$label)
  out[]
}

.ec_expand_json_field <- function(field, n, numeric) {
  missing <- if (numeric) NA_real_ else NA_character_
  out <- rep(missing, n)
  if (is.null(field) || !length(field)) return(out)
  named <- !is.null(names(field))
  if (named) {
    if (any(!grepl("^(0|[1-9][0-9]*)$", names(field))))
      stop("JSON-stat sparse indices must be zero-based integers.", call. = FALSE)
    at <- suppressWarnings(as.numeric(names(field))) + 1
    if (any(!is.finite(at)) || any(at < 1 | at > n) || anyDuplicated(at))
      stop("JSON-stat sparse indices are outside the dataset or duplicated.", call. = FALSE)
  } else {
    if (length(field) != n) stop("JSON-stat dense field has incorrect length.", call. = FALSE)
    at <- seq_len(n)
  }
  values <- vapply(field, function(item) {
    if (is.null(item)) return(missing)
    if (length(item) != 1L || (numeric && (!is.numeric(item) || !is.finite(item))) ||
        (!numeric && !is.character(item)))
      stop("JSON-stat observations must be numeric and status flags character.", call. = FALSE)
    item
  }, if (numeric) numeric(1L) else character(1L))
  out[at] <- values
  out
}
