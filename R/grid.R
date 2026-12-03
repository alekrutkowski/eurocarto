#' Equal-size hexagon or square maps
#'
#' Give each country or region one equally sized tile. With `shapes = NULL`,
#' use a bundled, curated European country layout without downloading anything.
#' With regional polygons, create a reproducible layout using a native C++
#' assignment routine. Values never influence placement.
#'
#' @param shapes An sf polygon object with a unique, nonmissing `geo` column and
#'   a known CRS, or `NULL` for the curated country layout.
#' @param type Either `"hex"` or `"square"`.
#' @param countries Country codes or groups accepted by [euro_countries()]. Used
#'   only when `shapes` is `NULL`. Subsets retain the full layout's positions.
#' @param gap Fraction of each cell width reserved for gaps, from 0 to less than
#'   1. The default 0.08 gives a small visible gap.
#' @param iterations Number of native pair-swap improvement passes, from 0 to
#'   100. Five is a useful default; zero retains the initial greedy assignment.
#' @return An sf object in EPSG:3035 with one polygon per input area and all
#'   original attributes. Attributes `eurocarto_grid`, `eurocarto_layout` and
#'   `eurocarto_grid_info` describe its synthetic layout.
#' @details These are tile cartograms: tile sizes do not represent land area,
#'   population or statistical magnitude. Neighbours, directions and distances
#'   are approximate. Projected coordinates are a drawing canvas and must not
#'   be used to calculate geographic distances or areas. Reprojection may
#'   distort equal tile sizes. [euro_bin()] instead aggregates actual points
#'   into a geographic grid.
#'
#'   The regional algorithm chooses lattice centres inside the input polygons,
#'   uses a deterministic greedy one-to-one assignment, and improves the sum of
#'   squared displacement with pair swaps. It uses O(n) native memory and
#'   O((iterations + 1) * n^2) native work; it does not guarantee a global optimum
#'   or preserve all neighbours. Rows are sorted by ID internally, so shuffling
#'   input rows does not change the layout. Crop overseas polygons before
#'   fitting a regional cartogram. Reuse the resulting sf object across years.
#' @examples
#' tiles <- euro_grid(type = "hex")
#' euro_grid(type = "square", countries = c("eu", "UK", "UA"))
#' @export
euro_grid <- function(shapes = NULL, type = "hex", countries = "all",
                      gap = 0.08, iterations = 5L) {
  type <- match.arg(type, c("hex", "square"))
  stopifnot("gap must be a finite number from 0 to less than 1" =
    is.numeric(gap) && length(gap) == 1L && is.finite(gap) && gap >= 0 && gap < 1,
    "iterations must be an integer from 0 to 100" = is.numeric(iterations) &&
      length(iterations) == 1L && is.finite(iterations) &&
      iterations == floor(iterations) && iterations >= 0 && iterations <= 100,
    "shapes must be NULL or an sf object" = is.null(shapes) || inherits(shapes, "sf"))
  out <- if (is.null(shapes)) {
    .ec_country_grid(countries, type, gap)
  } else {
    .ec_region_grid(shapes, type, gap, as.integer(iterations))
  }
  attr(out, "eurocarto_grid") <- TRUE
  attr(out, "eurocarto_layout") <- type
  stopifnot("grid must have one nonempty polygon per unique area" =
    inherits(out, "sf") && nrow(out) > 0L && !anyDuplicated(out$geo) &&
      !any(sf::st_is_empty(out)),
    "grid polygons must have equal areas" = {
      a <- as.numeric(sf::st_area(out)); max(a) - min(a) < max(a) * 1e-8
    })
  out
}

.ec_grid_polygons <- function(xy, width, gap, type, crs = 3035) {
  unit <- if (type == "square") {
    rbind(c(-0.5, -0.5), c(0.5, -0.5), c(0.5, 0.5), c(-0.5, 0.5))
  } else {
    theta <- (seq_len(6L) * 60 - 30) * pi / 180
    cbind(cos(theta), sin(theta)) / sqrt(3)
  }
  offsets <- unit * width * (1 - gap)
  sf::st_sfc(lapply(seq_len(nrow(xy)), function(i) {
    vertices <- sweep(offsets, 2L, xy[i, ], `+`)
    sf::st_polygon(list(rbind(vertices, vertices[1L, ])))
  }), crs = crs)
}

.ec_country_grid <- function(countries, type, gap) {
  codes <- .ec_country_codes(countries)
  path <- system.file("extdata", "country-grid.csv", package = "eurocarto")
  if (!nzchar(path)) stop("Bundled country grid is missing; reinstall eurocarto.", call. = FALSE)
  layout <- data.table::fread(path)
  selected <- match(codes, layout$geo)
  stopifnot("every selected country needs a bundled grid cell" = !anyNA(selected))
  layout <- layout[selected]
  catalogue <- euro_countries(c("all", "potential"))
  meta <- as.data.frame(catalogue[match(layout$geo, catalogue$geo)])
  width <- 300000
  xy <- cbind(
    1000000 + (layout$col + if (type == "hex") (layout$row %% 2) / 2 else 0) * width,
    1000000 + layout$row * width * if (type == "hex") sqrt(3) / 2 else 1
  )
  meta$country <- meta$geo
  meta$level <- 0L
  meta$boundary_year <- NA_integer_
  out <- sf::st_sf(meta, geometry = .ec_grid_polygons(xy, width, gap, type))
  attr(out, "eurocarto_grid_info") <- list(method = "curated country layout",
    type = type, cellsize = width, gap = gap, geographic = FALSE,
    attribution = "Country tile arrangement: eurocarto contributors, MIT license")
  out
}

.ec_region_grid <- function(shapes, type, gap, iterations) {
  stopifnot("shapes must contain 1 to 20000 rows" = nrow(shapes) >= 1L && nrow(shapes) <= 20000L,
    "shapes need a unique nonmissing character geo column" =
      "geo" %in% names(shapes) && is.character(shapes$geo) &&
      !anyNA(shapes$geo) && all(nzchar(shapes$geo)) && !anyDuplicated(shapes$geo),
    "shapes must have a known CRS" = !is.na(sf::st_crs(shapes)),
    "shapes must contain nonempty polygons" = !any(sf::st_is_empty(shapes)) &&
      all(as.character(sf::st_geometry_type(shapes)) %in% c("POLYGON", "MULTIPOLYGON")))
  sorted <- order(shapes$geo, method = "radix")
  projected <- euro_project(shapes[sorted, , drop = FALSE], "laea")
  if (!all(sf::st_is_valid(projected))) projected <- sf::st_make_valid(projected)
  stopifnot("regional shapes must have positive polygon area after repair" =
    all(sf::st_dimension(projected) == 2L) &&
      all(as.numeric(sf::st_area(projected)) > 0))
  points <- sf::st_point_on_surface(sf::st_geometry(projected))
  xy <- unname(sf::st_coordinates(points)[, 1:2, drop = FALSE])
  n <- nrow(shapes)
  if (n == 1L) {
    width <- sqrt(as.numeric(sf::st_area(projected)))
    if (!is.finite(width) || width <= 0) width <- 100000
    cell_xy <- xy
    assignment <- 1L
  } else {
    bb <- sf::st_bbox(projected)
    width <- sqrt((bb[[3L]] - bb[[1L]]) * (bb[[4L]] - bb[[2L]]) / n)
    stopifnot("regional extent must have positive area" = is.finite(width) && width > 0)
    candidates <- Reduce(function(state, attempt) {
      if (!is.null(state$centres) && length(state$centres) >= n) return(state)
      size <- width * 0.82^(attempt - 1L)
      estimate <- (ceiling((bb[[3L]] - bb[[1L]]) / size) + 3) *
        (ceiling((bb[[4L]] - bb[[2L]]) / size) + 3) * if (type == "hex") 1.3 else 1
      if (estimate > 250000) stop("The regional grid would be too large. Crop distant islands or use a smaller regional subset.", call. = FALSE)
      centres <- sf::st_make_grid(projected, cellsize = size, what = "centers", square = type == "square")
      inside <- lengths(sf::st_intersects(centres, projected)) > 0L
      list(centres = centres[inside], width = size)
    }, seq_len(24L), init = list(centres = NULL, width = width))
    stopifnot("could not find enough regional grid cells; check geometry validity" = length(candidates$centres) >= n)
    near <- sf::st_nearest_feature(candidates$centres, points)
    distances <- as.numeric(sf::st_distance(candidates$centres, points[near], by_element = TRUE))
    keep <- order(distances, seq_along(distances), method = "radix")[seq_len(n)]
    cell_xy <- unname(sf::st_coordinates(candidates$centres[keep])[, 1:2, drop = FALSE])
    width <- candidates$width
    # Native coordinates are centred/scaled to avoid overflow on unusual CRSs.
    origin <- colMeans(xy)
    target <- sweep(xy, 2L, origin, `-`) / width
    slots <- sweep(cell_xy, 2L, origin, `-`) / width
    assignment <- .Call(C_ec_assign_grid, target, slots, iterations)
  }
  geometry <- .ec_grid_polygons(cell_xy[assignment, , drop = FALSE], width, gap, type)
  out <- sf::st_set_geometry(shapes[sorted, , drop = FALSE], geometry)[order(sorted), , drop = FALSE]
  attr(out, "eurocarto_grid_info") <- list(method = "native greedy assignment with pair swaps",
    type = type, cellsize = width, gap = gap, iterations = iterations,
    mean_displacement_m = mean(sqrt(rowSums((xy - cell_xy[assignment, , drop = FALSE])^2))),
    geographic = FALSE)
  out
}

#' Aggregate real point data into hexagonal or square geographic bins
#'
#' @param points An sf object with one POINT geometry per row and a known CRS.
#' @param value Numeric column name to aggregate, or NULL to count points.
#' @param type `"hex"` or `"square"`.
#' @param cellsize Cell width in metres, measured between opposite edges for
#'   hexagons. Default 100000 means 100 km.
#' @param fun Aggregation: `"sum"`, `"mean"`, `"median"`, `"min"`, `"max"` or
#'   `"count"`. NULL `value` always counts points.
#' @param projection A projected metre-based CRS accepted by [euro_crs()].
#' @param na.rm Remove missing values during aggregation. Even with `TRUE`, an
#'   all-missing group has value NA for every numeric aggregation, including sum.
#' @param drop_empty Omit empty cells. If FALSE, return them with `n = 0` and
#'   `value = NA`, or zero for a count map.
#' @return An sf object with `geo`, `name`, `country`, `level`, `boundary_year`,
#'   `n`, `n_valid`, `value` and geometry. A point on a shared edge is assigned
#'   once, to the first intersecting cell in stable grid order.
#' @details Bins represent actual locations in the selected projection. Grid
#'   placement depends on the input extent; bin the complete data once for
#'   comparisons across subsets. This differs from [euro_grid()], where one
#'   equal-sized tile represents each administrative area.
#' @examples
#' points <- sf::st_as_sf(data.frame(x = c(4, 5, 6), y = c(50, 51, 52)),
#'                        coords = c("x", "y"), crs = 4326)
#' euro_bin(points, cellsize = 200000)
#' @export
euro_bin <- function(points, value = NULL, type = "hex", cellsize = 100000,
                     fun = "sum", projection = "laea", na.rm = TRUE,
                     drop_empty = TRUE) {
  type <- match.arg(type, c("hex", "square"))
  fun <- match.arg(fun, c("sum", "mean", "median", "min", "max", "count"))
  stopifnot("points must be a nonempty sf object" = inherits(points, "sf") && nrow(points) > 0L,
    "points must have a known CRS" = !is.na(sf::st_crs(points)),
    "points must have one nonempty POINT per row" =
      !any(sf::st_is_empty(points)) && all(as.character(sf::st_geometry_type(points)) == "POINT"),
    "cellsize must be a positive finite number in metres" =
      is.numeric(cellsize) && length(cellsize) == 1L && is.finite(cellsize) && cellsize > 0,
    "value must be NULL or the name of a numeric column" = is.null(value) ||
      (is.character(value) && length(value) == 1L && !is.na(value) &&
         value %in% names(points) && is.numeric(points[[value]])),
    "na.rm must be TRUE or FALSE" = is.logical(na.rm) && length(na.rm) == 1L && !is.na(na.rm),
    "drop_empty must be TRUE or FALSE" = is.logical(drop_empty) && length(drop_empty) == 1L && !is.na(drop_empty))
  crs <- euro_crs(projection)
  stopifnot("bin projection must use projected metre coordinates" =
    !isTRUE(sf::st_is_longlat(crs)) && crs$units_gdal %in% c("metre", "meter", "m"))
  values <- if (is.null(value)) rep(1, nrow(points)) else points[[value]]
  stopifnot("point values must be finite or missing" = all(is.na(values) | is.finite(values)))
  projected <- euro_project(points, crs)
  bb <- sf::st_bbox(projected)
  bb[c(1L, 2L)] <- floor(bb[c(1L, 2L)] / cellsize) * cellsize - cellsize / 2
  bb[c(3L, 4L)] <- ceiling(bb[c(3L, 4L)] / cellsize) * cellsize + cellsize / 2
  estimate <- (ceiling((bb[[3L]] - bb[[1L]]) / cellsize) + 3) *
    (ceiling((bb[[4L]] - bb[[2L]]) / cellsize) + 3) * if (type == "hex") 1.3 else 1
  stopifnot("requested grid exceeds 250000 cells; increase cellsize or crop points" = estimate <= 250000)
  cells <- sf::st_make_grid(sf::st_as_sfc(bb), cellsize = cellsize, square = type == "square")
  matches <- sf::st_intersects(projected, cells)
  stopifnot("all points must intersect a grid cell" = all(lengths(matches) > 0L))
  id <- vapply(matches, min, integer(1L))
  reducer <- switch(fun, sum = sum, mean = mean, median = stats::median,
                    min = min, max = max, count = length)
  grouped <- split(seq_along(id), id)
  summaries <- lapply(grouped, function(index) {
    v <- values[index]
    c(n = length(index), n_valid = sum(!is.na(v)),
      value = if (is.null(value) || fun == "count") length(index)
      else if (all(is.na(v))) NA_real_ else reducer(v, na.rm = na.rm))
  })
  used <- if (drop_empty) as.integer(names(grouped)) else seq_along(cells)
  tab <- data.frame(geo = sprintf("BIN%07d", used), name = sprintf("Bin %s", used),
    country = NA_character_, level = NA_integer_, boundary_year = NA_integer_,
    n = 0L, n_valid = 0L, value = if (is.null(value) || fun == "count") 0 else NA_real_)
  joined <- match(as.integer(names(grouped)), used)
  tab[joined, c("n", "n_valid", "value")] <- do.call(rbind, summaries)
  out <- sf::st_sf(tab, geometry = cells[used])
  attr(out, "eurocarto_bins") <- list(type = type, cellsize = cellsize,
                                     fun = if (is.null(value)) "count" else fun)
  stopifnot("bin counts must account for every input point exactly once" = sum(out$n) == nrow(points),
    "bins must have unique nonempty geometries" = !anyDuplicated(out$geo) && !any(sf::st_is_empty(out)))
  out
}
