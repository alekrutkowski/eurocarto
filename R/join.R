#' Join one observation per region without changing map geometry
#'
#' Matching uses region codes, never row position. Both sides must have unique
#' nonmissing keys; a table containing several years, units, sexes or age groups
#' must be filtered first. The input objects are not modified. Identifiers are
#' trimmed, made uppercase, and national `GR`/`GB` aliases match `EL`/`UK`.
#'
#' @param shapes An `sf` object with a unique geography column.
#' @param data A data frame or `data.table`, with at most one row per region.
#' @param by One column name shared by both inputs, or a named mapping such as
#'   `c(geo="region_code")`, with the shape column on the left.
#' @param value Optional value-column name for validation. Numeric, character,
#'   logical and factor columns are accepted. `NULL` joins without selecting a
#'   value. Numeric infinity is rejected; missing values are allowed.
#' @param unmatched Action if either side has unmatched identifiers: `"warn"`,
#'   `"error"`, or `"ignore"`. `"drop"` is an alias for `"ignore"`; shapes are
#'   always retained. Values without matching shapes are not plotted.
#' @return An `sf` object in the original shape order. Non-key column-name
#'   collisions are errors, preventing accidental overwriting. The
#'   `eurocarto_join` attribute lists unmatched shape IDs, unmatched data IDs,
#'   the matched count, and the number of missing mapped values.
#' @examples
#' \dontrun{
#' shapes <- euro_boundaries(countries = c("MT", "LU"))
#' euro_join(shapes, data.frame(geo=c("LU","MT"), value=c(20,30)))
#' }
#' @export
euro_join <- function(shapes, data, by = "geo", value = "value", unmatched = "warn") {
  stopifnot("shapes must be an sf object" = inherits(shapes, "sf"),
            "data must be a data frame without geometry" =
              is.data.frame(data) && !inherits(data, "sf"),
            "by must be one column name or one named column mapping" =
              is.character(by) && length(by) == 1L && !is.na(by) && nzchar(by),
            "value must be NULL or one column name" = is.null(value) ||
              (is.character(value) && length(value) == 1L && !is.na(value) && nzchar(value)))
  stopifnot("a named join mapping must have a nonmissing name" =
              is.null(names(by)) || !anyNA(names(by)))
  left <- if (is.null(names(by)) || !nzchar(names(by))) unname(by) else names(by)
  right <- unname(by)
  stopifnot("the shape join column must exist" = left %in% names(shapes),
            "the data join column must exist" = right %in% names(data),
            "shape and data column names must be unique" =
              !anyDuplicated(names(shapes)) && !anyDuplicated(names(data)))
  unmatched <- match.arg(unmatched, c("warn", "error", "ignore", "drop"))
  skey <- .ec_normalize_geo(shapes[[left]])
  dkey <- .ec_normalize_geo(data[[right]])
  stopifnot("shape keys must be nonmissing and nonempty" = !anyNA(skey) && all(nzchar(skey)),
            "data keys must be nonmissing and nonempty" = !anyNA(dkey) && all(nzchar(dkey)))
  if (anyDuplicated(skey)) stop("Shape geography identifiers must be unique.", call. = FALSE)
  if (anyDuplicated(dkey))
    stop("Data contain duplicate geography identifiers. Filter to one time, unit, sex, ",
         "age group and other dimensions, or aggregate explicitly before joining.", call. = FALSE)
  if (!is.null(value)) {
    stopifnot("the value column must exist in data" = value %in% names(data),
              "value must be numeric, logical, character, or factor" =
                is.numeric(data[[value]]) || is.logical(data[[value]]) ||
                is.character(data[[value]]) || is.factor(data[[value]]),
              "numeric values must be finite or missing" =
                !is.numeric(data[[value]]) || all(is.finite(data[[value]]) | is.na(data[[value]])))
  }
  add <- setdiff(names(data), right)
  collisions <- intersect(add, names(shapes))
  if (length(collisions))
    stop("Data columns already exist in shapes: ", paste(collisions, collapse = ", "),
         ". Rename them or remove the old attributes before joining.", call. = FALSE)
  index <- data.table::chmatch(skey, dkey)
  no_shape <- unique(dkey[!dkey %in% skey])
  no_data <- unique(skey[is.na(index)])
  if (length(no_shape) || length(no_data)) {
    msg <- paste0(length(no_data), " shape IDs have no observation; ", length(no_shape),
                  " data IDs have no shape.",
                  if (length(no_shape)) paste0(" Unmatched data: ",
                    paste(utils::head(no_shape, 8L), collapse = ", "),
                    if (length(no_shape) > 8L) ", ..." else "", ".") else "",
                  " See attr(result, 'eurocarto_join') for all IDs.")
    if (unmatched == "error") stop(msg, call. = FALSE)
    if (unmatched == "warn") warning(msg, call. = FALSE)
  }
  out <- shapes
  joined <- data.table::as.data.table(data)[index, add, with = FALSE]
  out[add] <- as.data.frame(joined)
  attribution <- unique(c(attr(shapes, "eurocarto_attribution", exact = TRUE),
                          attr(data, "eurocarto_attribution", exact = TRUE)))
  if (length(attribution)) attr(out, "eurocarto_attribution") <- attribution
  out <- Reduce(function(shape, key) {
    object <- attr(data, key, exact = TRUE)
    if (!is.null(object)) attr(shape, key) <- object
    shape
  }, c("eurocarto_data", "eurocarto_demo"), init = out)
  data_source <- attr(data, "eurocarto_source", exact = TRUE)
  if (!is.null(data_source)) attr(out, "eurocarto_data_source") <- data_source
  attr(out, "eurocarto_join") <- list(unmatched_shapes = no_data, unmatched_data = no_shape,
    matched = sum(!is.na(index)), missing_values = if (is.null(value)) NA_integer_ else sum(is.na(out[[value]])))
  stopifnot("join must preserve the number and order of shapes" =
              nrow(out) == nrow(shapes) && identical(out[[left]], shapes[[left]]),
            "join must preserve geometry exactly" =
              inherits(out, "sf") && identical(sf::st_geometry(out), sf::st_geometry(shapes)))
  out
}
