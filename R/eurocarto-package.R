#' Easy static and interactive maps of Europe
#'
#' Download Eurostat statistics and GISCO shapes, create geographic or equal-cell
#' maps, and draw them with a consistent interface. Start with [euro_demo()],
#' [euro_map()], [euro_grid()], and [euro_boundaries()].
#'
#' @keywords internal
#' @useDynLib eurocarto, .registration = TRUE, .fixes = "C_"
#' @import data.table
#' @importFrom magrittr %>%
#' @importFrom rlang .data
"_PACKAGE"

# data.table columns and magrittr placeholders are resolved in their data masks.
utils::globalVariables(c(".", "available", "boundary_year", "geo", "iso2",
  "ix", "iy", "n_regions", "n_source_regions", "observation", "period",
  "status", "value"))
