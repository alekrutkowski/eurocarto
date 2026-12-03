#' Download European national or regional boundaries from Eurostat GISCO
#'
#' Level 0 uses GISCO country polygons, including Ukraine, Moldova, Georgia,
#' Bosnia and Herzegovina and the UK. Levels 1 to 3 use the actual polygons in
#' the selected GISCO NUTS/statistical-region release. Availability differs
#' between countries and years. Missing regional boundaries are reported and
#' are never replaced with country polygons. Use [euro_coverage()] to inspect
#' the result. Eurostat statistics and boundary releases can have different
#' vintages; choosing a boundary year does not convert statistical codes.
#'
#' @param level Geographic level, from 0 (country) to 3 (NUTS-3 or comparable
#'   statistical regions, where GISCO supplies polygons).
#' @param countries Country codes, country names, or groups from
#'   [euro_countries()]. ISO aliases `GR` and `GB` are accepted.
#' @param year GISCO boundary release year. The default is the 2024 release.
#' @param resolution GISCO map scale: `"01"`, `"03"`, `"10"`, `"20"` or
#'   `"60"` (millions). Smaller numbers contain more coastline detail.
#' @param projection Named projection, EPSG code, PROJ string or WKT accepted
#'   by [euro_crs()].
#' @param extent `"europe"` crops to longitude 25 degrees west through 47
#'   degrees east and latitude 34 through 72 degrees north. `"full"` retains
#'   every supplied territory. A numeric vector `c(xmin,ymin,xmax,ymax)` gives
#'   a custom longitude/latitude crop. Cropping does not change region IDs.
#' @param cache Use the local raw-download cache.
#' @param offline Read only an existing cache entry; never access the network.
#' @param refresh Replace an existing cache entry after a successful download.
#' @param missing Action for unavailable countries: `"warn"`, `"error"`, or
#'   `"drop"` (retain coverage metadata but do not warn).
#' @param uk_year Optional explicit historical GISCO NUTS release for UK
#'   regions, for example `2021`. The 2024 regional polygons do not contain
#'   UK regions. This creates a mixed-vintage map and records the actual year
#'   in every row's `boundary_year`; no conversion to current UK ITL is made.
#' @return An `sf` object with unique `geo`, `name`, `country`, `level`,
#'   `boundary_year`, and geometry columns. Attributes record source URLs,
#'   attribution, requested countries, and source availability.
#' @source <https://gisco-services.ec.europa.eu/distribution/v2/nuts/>
#'   and <https://gisco-services.ec.europa.eu/distribution/v2/countries/>.
#' @examples
#' \dontrun{
#' europe <- euro_boundaries()
#' regions <- euro_boundaries(level = 3, countries = c("PL", "DE"))
#' uk <- euro_boundaries(level = 3, countries = "UK", uk_year = 2021)
#' euro_coverage(europe)
#' }
#' @export
euro_boundaries <- function(level = 0, countries = "all", year = 2024,
                            resolution = "20", projection = "laea",
                            extent = "europe", cache = TRUE, offline = FALSE,
                            refresh = FALSE, missing = "warn", uk_year = NULL) {
  stopifnot("level must be an integer from 0 to 3" =
              is.numeric(level) && length(level) == 1L && !is.na(level) &&
              level %in% 0:3,
            "year must be an integer GISCO release year" =
              is.numeric(year) && length(year) == 1L && is.finite(year) &&
              year == as.integer(year) && year >= 2000 && year <= 2100)
  stopifnot("resolution must be an integer scale code, optionally ending in M" =
              length(resolution) == 1L && !is.na(resolution) &&
              grepl("^[0-9]{1,2}[Mm]?$", as.character(resolution)))
  resolution <- sprintf("%02d", as.integer(sub("[Mm]$", "", as.character(resolution))))
  stopifnot("resolution must be 01, 03, 10, 20, or 60" =
              length(resolution) == 1L && !is.na(resolution) &&
              resolution %in% c("01", "03", "10", "20", "60"),
            "uk_year must be NULL or an integer historical year through 2021" =
              is.null(uk_year) || (is.numeric(uk_year) && length(uk_year) == 1L &&
                is.finite(uk_year) && uk_year == as.integer(uk_year) &&
                uk_year >= 2000 && uk_year <= 2021))
  missing <- match.arg(missing, c("warn", "error", "drop", "ignore"))
  codes <- .ec_country_codes(countries)
  crop <- .ec_extent(extent)
  target_crs <- euro_crs(projection)
  mixed_uk <- level > 0L && "UK" %in% codes && !is.null(uk_year) && uk_year != year
  if (!is.null(uk_year) && level == 0L)
    stop("uk_year is only used for regional levels 1 to 3.", call. = FALSE)
  years <- if (mixed_uk && identical(codes, "UK")) uk_year else
    unique(c(year, if (mixed_uk) uk_year))
  urls <- vapply(years, function(y) .ec_boundary_url(level, y, resolution), character(1))
  pieces <- Map(function(y, url) {
    raw <- .ec_cached_read(url, "geojson", .ec_read_geojson, cache, offline, refresh)
    shape <- .ec_standardize_shapes(raw, level, y)
    wanted <- if (mixed_uk && y == uk_year) "UK" else if (mixed_uk) setdiff(codes, "UK") else codes
    shape[shape$country %in% wanted, , drop = FALSE]
  }, years, urls)
  out <- if (length(pieces) == 1L) pieces[[1L]] else do.call(rbind, pieces)
  absent <- setdiff(codes, unique(out$country))
  if (length(absent)) {
    msg <- paste0("GISCO level ", level, " polygons are unavailable for ",
                  paste(absent, collapse = ", "), " in the requested release(s). ",
                  "Use level=0 for national maps, another explicit year, or your own sf shapes.",
                  if ("UK" %in% absent && level > 0L)
                    " For historical UK regions, explicitly set uk_year=2021." else "")
    if (missing == "error") stop(msg, call. = FALSE)
    if (missing == "warn") warning(msg, call. = FALSE)
  }
  if (!nrow(out))
    stop("No polygons are available for the requested countries and level.", call. = FALSE)
  source_counts <- .ec_coverage_table(out, codes)
  out <- out[order(out$geo), , drop = FALSE]
  out <- sf::st_make_valid(out)
  if (!is.null(crop)) {
    # Clip along constant longitude/latitude lines. A spherical rectangle
    # would bow north along its southern edge and can incorrectly omit Malta.
    planar <- suppressWarnings(sf::st_set_crs(sf::st_transform(out, 4326), NA))
    bbox <- sf::st_bbox(stats::setNames(crop, c("xmin", "ymin", "xmax", "ymax")))
    out <- suppressWarnings(sf::st_crop(planar, bbox))
    out <- sf::st_set_crs(out, 4326)
    out <- out[!sf::st_is_empty(out), , drop = FALSE]
  }
  if (!nrow(out)) stop("The requested extent contains no polygons.", call. = FALSE)
  out <- sf::st_transform(out, target_crs)
  attr(out, "eurocarto_attribution") <- "\u00a9 EuroGeographics for the administrative boundaries"
  attr(out, "eurocarto_source") <- unname(urls)
  attr(out, "eurocarto_requested_countries") <- codes
  attr(out, "eurocarto_missing_countries") <- absent
  attr(out, "eurocarto_boundary_year") <- as.integer(year)
  attr(out, "eurocarto_source_coverage") <- source_counts
  attr(out, "eurocarto_extent") <- extent
  stopifnot("boundaries must be sf with unique nonmissing region IDs" =
              inherits(out, "sf") && !anyNA(out$geo) && !anyDuplicated(out$geo),
            "boundaries must have the requested regional level" = all(out$level == level),
            "returned geometries must be nonempty" = !any(sf::st_is_empty(out)))
  out
}

.ec_boundary_url <- function(level, year, resolution) {
  base <- "https://gisco-services.ec.europa.eu/distribution/v2/"
  if (level == 0L)
    paste0(base, "countries/geojson/CNTR_RG_", resolution, "M_", year, "_4326.geojson")
  else paste0(base, "nuts/geojson/NUTS_RG_", resolution, "M_", year,
              "_4326_LEVL_", level, ".geojson")
}

.ec_read_geojson <- function(path) {
  out <- sf::st_read(path, quiet = TRUE, stringsAsFactors = FALSE)
  if (!inherits(out, "sf") || !nrow(out) || is.na(sf::st_crs(out)))
    stop("GISCO response is not a nonempty georeferenced vector dataset.", call. = FALSE)
  out
}

.ec_standardize_shapes <- function(x, level, year) {
  id <- if (level == 0L) "CNTR_ID" else "NUTS_ID"
  required <- c(id, if (level > 0L) c("CNTR_CODE", "LEVL_CODE"))
  if (!all(required %in% names(x)))
    stop("GISCO response is missing expected fields: ",
         paste(setdiff(required, names(x)), collapse = ", "), call. = FALSE)
  if (level > 0L) x <- x[!is.na(x$LEVL_CODE) & x$LEVL_CODE == level, , drop = FALSE]
  choices <- if (level == 0L) c("NAME_ENGL", "CNTR_NAME", id) else c("NAME_LATN", "NUTS_NAME", id)
  label <- choices[choices %in% names(x)][1L]
  out <- sf::st_sf(geo = .ec_normalize_geo(x[[id]]), name = as.character(x[[label]]),
                  country = .ec_normalize_geo(if (level == 0L) x[[id]] else x$CNTR_CODE),
                  level = rep(as.integer(level), nrow(x)),
                  boundary_year = rep(as.integer(year), nrow(x)),
                  geometry = sf::st_geometry(x))
  out$name[is.na(out$name) | !nzchar(out$name)] <- out$geo[is.na(out$name) | !nzchar(out$name)]
  out
}

.ec_extent <- function(extent) {
  if (is.character(extent)) {
    stopifnot("extent must be europe, full, or a numeric longitude/latitude bbox" =
                length(extent) == 1L && !is.na(extent) && extent %in% c("europe", "full"))
    return(if (extent == "europe") c(-25, 34, 47, 72) else NULL)
  }
  stopifnot("extent must be finite c(xmin,ymin,xmax,ymax) in longitude/latitude" =
              is.numeric(extent) && length(extent) == 4L && all(is.finite(extent)) &&
              extent[1L] < extent[3L] && extent[2L] < extent[4L] &&
              all(extent[c(1L, 3L)] >= -180 & extent[c(1L, 3L)] <= 180) &&
              all(extent[c(2L, 4L)] >= -90 & extent[c(2L, 4L)] <= 90))
  unname(extent)
}

.ec_coverage_table <- function(shapes, codes) {
  registry <- euro_countries(c("all", "potential"))
  if (!length(codes)) return(data.table::data.table(
    country = character(), name = character(), requested = logical(),
    available = logical(), n_regions = integer(), boundary_year = integer()))
  rows <- lapply(codes, function(code) {
    ids <- shapes$country == code
    years <- sort(unique(shapes$boundary_year[ids]))
    data.table::data.table(country = code,
      name = registry$name[match(code, registry$geo)], requested = TRUE,
      available = any(ids), n_regions = sum(ids),
      boundary_year = if (length(years) == 1L) as.integer(years) else NA_integer_)
  })
  data.table::rbindlist(rows)
}

#' Inspect actual geographic coverage of a map
#'
#' Source availability and displayed geometry counts are separate: an available
#' country's regions may have been removed by a crop or subsequent subsetting.
#'
#' @param shapes An `sf` object returned by [euro_boundaries()] or [euro_grid()],
#'   with `country` and `boundary_year` columns.
#' @return A `data.table` with `country`, `name`, `requested`, `available`,
#'   `n_regions` (currently present), `boundary_year`, and `n_source_regions`.
#'   `available` refers to the downloaded source when that metadata exists.
#' @examples
#' \dontrun{euro_coverage(euro_boundaries(level = 3))}
#' @export
euro_coverage <- function(shapes) {
  stopifnot("shapes must be sf with country and boundary_year columns" =
              inherits(shapes, "sf") && all(c("country", "boundary_year") %in% names(shapes)),
            "country identifiers must not be missing" = !anyNA(shapes$country))
  codes <- unique(c(attr(shapes, "eurocarto_requested_countries", exact = TRUE), shapes$country))
  out <- .ec_coverage_table(shapes, codes)
  source <- attr(shapes, "eurocarto_source_coverage", exact = TRUE)
  if (!is.null(source)) {
    at <- match(out$country, source$country)
    out[, n_source_regions := as.integer(source$n_regions[at])]
    out[, available := !is.na(source$available[at]) & source$available[at]]
    out[, boundary_year := as.integer(source$boundary_year[at])]
  } else out[, n_source_regions := as.integer(n_regions)]
  stopifnot("coverage must have unique countries and nonnegative counts" =
              !anyDuplicated(out$country) && all(out$n_regions >= 0L))
  out[]
}
