#' Reproducible offline demonstration data
#'
#' All values and point locations are synthetic. They are designed to demonstrate
#' mapping features and must not be interpreted as measured national statistics.
#' This function never downloads data or changes the random-number generator.
#'
#' @param kind One of `"countries"`, `"panel"`, or `"points"`.
#' @param years Integer years for the panel demonstration.
#' @return A `data.table` with country observations or a panel; for `"points"`,
#'   an `sf` point layer in EPSG:4326 with a numeric `value` column.
#' @export
#' @examples
#' euro_demo()
#' euro_map(euro_demo(), layout = "hex", labels = TRUE)
euro_demo <- function(kind = c("countries", "panel", "points"), years = 2020:2024) {
  kind <- match.arg(kind)
  stopifnot("years must be distinct finite integer years" =
              is.numeric(years) && length(years) > 0L &&
              all(is.finite(years)) && all(years == as.integer(years)) &&
              !anyDuplicated(years))
  ids <- euro_countries()$geo
  index <- seq_along(ids)
  countries <- data.table::data.table(
    geo = ids,
    value = round(35 + ((index * 17) %% 63) + sin(index) * 4, 1),
    indicator_b = round(20 + ((index * 29) %% 71), 1),
    category = factor(c("Group A", "Group B", "Group C")[(index %% 3) + 1L],
                      levels = c("Group A", "Group B", "Group C"))
  )
  out <- switch(kind,
    countries = countries,
    panel = data.table::rbindlist(lapply(sort(as.integer(years)), function(yr) {
      delta <- yr - min(years)
      data.table::data.table(geo = ids, time = as.character(yr),
        value = round(countries$value + delta * (2.5 * sin(index * 0.6) + 1), 1))
    })),
    points = {
      j <- seq_len(480L)
      centers <- matrix(c(4.35, 50.85, 21.01, 52.23, -3.70, 40.42,
                          12.50, 41.90, 16.37, 48.21, 24.94, 60.17),
                        ncol = 2L, byrow = TRUE)
      k <- (j - 1L) %% nrow(centers) + 1L
      points <- data.table::data.table(
        point_id = sprintf("demo%03d", j),
        lon = centers[k, 1L] + sin(j * 2.399963) * sqrt(j %% 61) / 8,
        lat = centers[k, 2L] + cos(j * 2.399963) * sqrt(j %% 43) / 12,
        value = as.numeric(1L + ((j * 7L) %% 13L)))
      sf::st_as_sf(points, coords = c("lon", "lat"), crs = 4326)
    })
  attr(out, "eurocarto_demo") <- TRUE
  attr(out, "eurocarto_attribution") <- "Synthetic demonstration data; not official statistics"
  stopifnot("demo output must contain a numeric value column" =
              is.data.frame(out) && "value" %in% names(out) && is.numeric(out$value),
            "demo must contain observations" = nrow(out) > 0L)
  out
}
