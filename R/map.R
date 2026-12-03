#' Draw a European map with one consistent interface
#'
#' Map a table of regional values, an existing `sf` object, or national outlines.
#' Numeric and categorical values are supported. A square or hexagonal layout
#' gives every area the same visual space. With no supplied shapes, national
#' grid maps work entirely offline.
#'
#' @param data A data frame, data.table, or polygon `sf` object. `NULL` draws
#'   outlines. Each mapped area must have at most one observation.
#' @param value Name of the value column, or `NULL` for a single fill colour.
#' @param geo Name of the geographic ID column in `data`.
#' @param level Regional level, from 0 (countries) to 3.
#' @param countries Country codes or a group accepted by [euro_countries()].
#' @param year Boundary vintage, independent of the observation year.
#' @param resolution GISCO resolution: `"60"`, `"20"`, `"10"`, `"03"`, or `"01"`.
#' @param backend One of `"ggplot2"`, `"base"`, `"leaflet"`, or `"plotly"`.
#' @param layout `"geographic"`, `"hex"`, or `"square"`.
#' @param projection A name from [euro_projections()], EPSG code, or CRS.
#'   Defaults to equal-area LAEA for static/Plotly maps and Web Mercator for
#'   Leaflet. Grid maps retain their artificial coordinate system.
#' @param shapes Optional polygon `sf` object with a unique `geo` column.
#' @param palette An HCL palette name (see [grDevices::hcl.pals()]) or a vector
#'   of colours. A named vector can assign explicit colours to categories.
#' @param breaks `NULL` for a continuous scale, a number of equal-width bins,
#'   an increasing vector of break points, or `"quantile"` for up to five
#'   quantile bins. Tied quantiles are combined.
#' @param labels `FALSE`, `TRUE` to label geographic IDs, or a column name.
#' @param title,subtitle,caption Optional strings. Boundary attribution is
#'   appended to the caption automatically.
#' @param theme `"auto"`, `"light"`, or `"dark"`. Interactive maps include a
#'   light/dark switch, with `"auto"` following the operating system. For static
#'   output, `"auto"` uses `getOption("eurocarto.theme", "light")`.
#' @param limits Optional numeric vector of length two for a fixed colour
#'   range. Values outside this range use the nearest endpoint colour.
#' @param na_color Colour used for missing values.
#' @param border Boundary colour.
#' @param linewidth Boundary width, in ggplot2 millimetres or approximate
#'   equivalent pixels for interactive maps.
#' @param legend_title Legend title; defaults to `value`.
#' @param tiles Whether to add OpenStreetMap tiles to a geographic Leaflet map.
#'   Tiles require Web Mercator and an internet connection. Default `FALSE`.
#' @param extent,cache,offline,refresh Passed to [euro_boundaries()] when needed.
#' @param missing Behaviour for missing boundaries or unmatched data:
#'   `"warn"`, `"error"`, or `"ignore"`.
#' @param ... Reserved. Unknown arguments are rejected to catch spelling errors.
#'
#' @return A `ggplot`, a Leaflet/Plotly htmlwidget, or an invisibly returned
#'   `eurocarto_base` object which can be redrawn with `print()` or saved with
#'   [euro_save()].
#' @details Geography is transformed once before plotting. Leaflet supports
#'   its built-in projections and a documented set of Proj4Leaflet projections;
#'   use the other backends for projections unavailable in the browser. A
#'   cartogram is a schematic comparison and must not be used for measuring
#'   actual geographic distance or area.
#' @examples
#' d <- data.frame(geo = c("DE", "FR", "MT", "UA"), value = c(4, 6, 8, 3))
#' euro_map(d, countries = d$geo, layout = "hex", labels = TRUE)
#' euro_map(d, countries = d$geo, layout = "square", theme = "dark")
#' @export
euro_map <- function(data = NULL, value = "value", geo = "geo", level = 0,
                     countries = "all", year = 2024, resolution = "20",
                     backend = "ggplot2", layout = "geographic",
                     projection = NULL, shapes = NULL, palette = "viridis",
                     breaks = NULL, labels = FALSE, title = NULL,
                     subtitle = NULL, caption = NULL, theme = "auto",
                     limits = NULL, na_color = "#d9e0e6", border = "#ffffff",
                     linewidth = 0.25, legend_title = NULL, tiles = FALSE,
                     extent = "europe", cache = TRUE, offline = FALSE,
                     refresh = FALSE, missing = "warn", ...) {
  stopifnot("data must be NULL or a data frame" =
              is.null(data) || is.data.frame(data),
            "value must be NULL or one column name" =
              is.null(value) || .ec_string(value),
            "geo must name one column" = .ec_string(geo),
            "shapes must be NULL or an sf object" =
              is.null(shapes) || inherits(shapes, "sf"),
            "linewidth must be one finite non-negative number" =
              is.numeric(linewidth) && length(linewidth) == 1L &&
              is.finite(linewidth) && linewidth >= 0,
            "tiles must be TRUE or FALSE" = .ec_flag(tiles),
            "labels must be TRUE, FALSE, or one column name" =
              .ec_flag(labels) || .ec_string(labels),
            "title must be NULL or one string" = is.null(title) || .ec_string(title),
            "subtitle must be NULL or one string" =
              is.null(subtitle) || .ec_string(subtitle),
            "caption must be NULL or one string" =
              is.null(caption) || .ec_string(caption),
            "legend_title must be NULL or one string" =
              is.null(legend_title) || .ec_string(legend_title))
  if (length(list(...))) stop("Unknown arguments: ",
                            paste(names(list(...)), collapse = ", "), call. = FALSE)
  backend <- match.arg(backend, c("ggplot2", "base", "leaflet", "plotly"))
  layout <- match.arg(layout, c("geographic", "hex", "square"))
  theme <- match.arg(theme, c("auto", "light", "dark"))
  missing <- match.arg(missing, c("warn", "error", "ignore"))
  .ec_colour(na_color, "na_color")
  .ec_colour(border, "border")
  border <- .ec_css_colours(border)
  if (is.null(data) && !base::missing(value) && !is.null(value) &&
      (is.null(shapes) || !value %in% names(shapes)))
    stop("The value column '", value, "' is missing from shapes; supply data or use value = NULL.",
         call. = FALSE)
  if ((is.null(data) && (is.null(shapes) || is.null(value) || !value %in% names(shapes))) ||
      (inherits(data, "sf") && base::missing(value) &&
                        !"value" %in% names(data))) value <- NULL
  if (!is.null(data) && !is.null(value) && !value %in% names(data))
    stop("The value column '", value, "' is missing from data.", call. = FALSE)
  if (backend == "leaflet") .ec_require("leaflet")
  if (backend == "plotly") .ec_require("plotly")
  map_shapes <- .ec_shapes(data, geo, value, shapes, level, countries, year,
                           resolution, layout, projection, backend, extent,
                           cache, offline, refresh, missing)
  values <- if (is.null(value)) NULL else map_shapes[[value]]
  scale <- .ec_scale(values, palette, breaks, limits, na_color)
  caption <- .ec_caption(caption, map_shapes, data)
  legend_title <- if (is.null(legend_title)) value else legend_title
  label_values <- .ec_labels(map_shapes, labels)
  result <- switch(backend,
    ggplot2 = .ec_ggplot(map_shapes, scale, label_values, title, subtitle,
                        caption, theme, legend_title, border, linewidth),
    base = .ec_base(map_shapes, scale, label_values, title, subtitle, caption,
                    theme, legend_title, border, linewidth),
    leaflet = .ec_leaflet(map_shapes, scale, label_values, values, title,
                          subtitle, caption, theme, legend_title, border,
                          linewidth, tiles),
    plotly = .ec_plotly(map_shapes, scale, label_values, values, title,
                        subtitle, caption, theme, legend_title, border,
                        linewidth))
  stopifnot("the backend must return a supported map" =
              inherits(result, c("ggplot", "ggplot2::ggplot", "htmlwidget",
                                 "eurocarto_base")))
  if (backend == "base") invisible(result) else result
}

.ec_string <- function(x) is.character(x) && length(x) == 1L && !is.na(x)
.ec_flag <- function(x) is.logical(x) && length(x) == 1L && !is.na(x)
.ec_require <- function(package) {
  if (!requireNamespace(package, quietly = TRUE))
    stop("Install the optional '", package, "' package first: install.packages(\"",
         package, "\").", call. = FALSE)
  invisible(TRUE)
}
.ec_colour <- function(x, name) {
  if (!.ec_string(x) || inherits(try(grDevices::col2rgb(x), silent = TRUE), "try-error"))
    stop(name, " must be a single valid R colour.", call. = FALSE)
  invisible(TRUE)
}
.ec_css_colours <- function(x) {
  result <- vapply(unname(x), function(colour) {
    if (grepl("^#[0-9A-Fa-f]{6}([0-9A-Fa-f]{2})?$", colour)) return(colour)
    rgb <- grDevices::col2rgb(colour, alpha = TRUE)
    if (rgb[4, 1] == 255) grDevices::rgb(rgb[1, 1], rgb[2, 1], rgb[3, 1], maxColorValue = 255)
    else grDevices::rgb(rgb[1, 1], rgb[2, 1], rgb[3, 1], rgb[4, 1], maxColorValue = 255)
  }, character(1))
  names(result) <- names(x)
  result
}
.ec_static_theme <- function(theme) {
  if (theme != "auto") return(theme)
  result <- getOption("eurocarto.theme", "light")
  if (!result %in% c("light", "dark")) result <- "light"
  result
}
.ec_theme_colours <- function(theme) {
  if (.ec_static_theme(theme) == "dark")
    list(background = "#14212b", foreground = "#f3f6f9", muted = "#b3c2cd")
  else list(background = "#ffffff", foreground = "#182c3a", muted = "#526775")
}
.ec_contrast <- function(colours) {
  rgb <- grDevices::col2rgb(colours) / 255
  luminance <- as.numeric(c(0.2126, 0.7152, 0.0722) %*% rgb)
  ifelse(luminance < 0.55, "#ffffff", "#14212b")
}
.ec_id <- function(x) {
  x <- toupper(trimws(as.character(x)))
  x[x == "GR"] <- "EL"
  x[x == "GB"] <- "UK"
  x
}
.ec_shapes <- function(data, geo, value, shapes, level, countries, year,
                        resolution, layout, projection, backend, extent,
                        cache, offline, refresh, missing) {
  if (inherits(data, "sf")) {
    if (!is.null(shapes)) stop("Supply an sf data object or shapes, not both.", call. = FALSE)
    shapes <- data
    if (!geo %in% names(shapes)) stop("The geographic ID column is missing.", call. = FALSE)
    shapes$geo <- .ec_id(shapes[[geo]])
    data <- NULL
  }
  if (is.null(shapes)) {
    shapes <- if (layout != "geographic" && level == 0)
      euro_grid(type = layout, countries = countries)
    else euro_boundaries(level = level, countries = countries, year = year,
                         resolution = resolution, projection = "laea",
                         extent = extent, cache = cache, offline = offline,
                         refresh = refresh, missing = missing)
  }
  stopifnot("shapes must contain at least one polygon" =
              inherits(shapes, "sf") && nrow(shapes) > 0L,
            "shapes must have a geo column" = "geo" %in% names(shapes),
            "shapes must have a known coordinate reference system" =
              !is.na(sf::st_crs(shapes)),
            "shape geometry must be POLYGON or MULTIPOLYGON" =
              all(as.character(sf::st_geometry_type(shapes)) %in%
                    c("POLYGON", "MULTIPOLYGON")),
            "shapes must not contain empty geometries" =
              !any(sf::st_is_empty(shapes)))
  shapes$geo <- .ec_id(shapes$geo)
  stopifnot("shape IDs must be unique and non-missing" =
              !anyNA(shapes$geo) && all(nzchar(shapes$geo)) &&
              !anyDuplicated(shapes$geo))
  if (!"name" %in% names(shapes)) shapes$name <- shapes$geo
  if (!is.null(data)) shapes <- euro_join(shapes, data,
    by = stats::setNames(geo, "geo"), value = value, unmatched = missing)
  if (layout != "geographic" && !isTRUE(attr(shapes, "eurocarto_grid")))
    shapes <- euro_grid(shapes, type = layout)
  if (isTRUE(attr(shapes, "eurocarto_grid"))) {
    if (!is.null(projection) && !isTRUE(sf::st_crs(shapes) == euro_crs(projection)))
      stop("Grid cartograms retain their artificial CRS; use projection = NULL.",
           call. = FALSE)
  } else {
    target <- if (is.null(projection)) {
      if (backend == "leaflet") 3857 else "laea"
    } else projection
    shapes <- euro_project(shapes, target)
  }
  shapes
}
.ec_caption <- function(caption, shapes, data = NULL) {
  credit <- unique(c(attr(shapes, "eurocarto_attribution"),
                     attr(data, "eurocarto_attribution")))
  if (isTRUE(attr(shapes, "eurocarto_grid")))
    credit <- c(credit, "Schematic grid: one equal-size cell per area")
  parts <- unique(c(caption, credit))
  parts <- parts[!is.na(parts) & nzchar(parts)]
  if (!length(parts)) NULL else paste(parts, collapse = "\n")
}
.ec_format <- function(x, digits = 5L) {
  out <- if (is.numeric(x)) format(x, digits = digits, trim = TRUE,
                                   scientific = FALSE, big.mark = ",")
         else as.character(x)
  out[is.na(x)] <- "No data"
  if (is.numeric(x)) out <- chartr("-", "\u2212", out)
  out
}
.ec_escape <- function(x) {
  x <- gsub("&", "&amp;", as.character(x), fixed = TRUE)
  x <- gsub("<", "&lt;", x, fixed = TRUE)
  x <- gsub(">", "&gt;", x, fixed = TRUE)
  x <- gsub('"', "&quot;", x, fixed = TRUE)
  gsub("'", "&#39;", x, fixed = TRUE)
}
.ec_labels <- function(shapes, labels) {
  if (identical(labels, FALSE)) return(NULL)
  column <- if (identical(labels, TRUE)) "geo" else labels
  if (!column %in% names(shapes)) stop("Label column '", column, "' is missing.", call. = FALSE)
  .ec_format(shapes[[column]])
}
.ec_palette <- function(palette, n = 256L) {
  stopifnot("palette must be a non-empty character vector" =
              is.character(palette) && length(palette) > 0L && !anyNA(palette))
  if (length(palette) == 1L &&
      tolower(palette) %in% tolower(grDevices::hcl.pals()))
    return(grDevices::hcl.colors(n, palette = palette))
  if (inherits(try(grDevices::col2rgb(palette), silent = TRUE), "try-error"))
    stop("Unknown palette. Use an HCL palette name or a vector of R colours.", call. = FALSE)
  palette <- .ec_css_colours(palette)
  if (length(palette) == 1L) rep(unname(palette), n)
  else {
    alpha <- any(grDevices::col2rgb(palette, alpha = TRUE)[4, ] < 255)
    grDevices::colorRampPalette(unname(palette),
      space = if (alpha) "rgb" else "Lab", alpha = alpha)(n)
  }
}
.ec_scale <- function(x, palette, breaks = NULL, limits = NULL, na_color = "#d9e0e6") {
  edges <- NULL
  numeric_limits <- NULL
  .ec_colour(na_color, "na_color")
  na_color <- .ec_css_colours(na_color)
  stopifnot("limits must be NULL or two finite increasing numbers" =
              is.null(limits) || (is.numeric(limits) && length(limits) == 2L &&
                all(is.finite(limits)) && limits[1] < limits[2]))
  limits <- unname(limits)
  colors <- .ec_palette(palette)
  if (is.null(x)) return(list(values = NULL, colors = "#8faebf",
    continuous = FALSE, labels = character(), palette = colors,
    legend_colors = character(), limits = NULL, na_color = na_color))
  stopifnot("values must be numeric, logical, character, or a factor" =
              is.numeric(x) || is.logical(x) || is.character(x) || is.factor(x),
            "numeric values must be finite or missing" =
              !is.numeric(x) || all(is.finite(x) | is.na(x)))
  if (is.numeric(x)) {
    available <- x[is.finite(x)]
    domain <- if (!is.null(limits)) limits else if (length(available)) range(available) else c(0, 1)
    constant <- domain[1] == domain[2]
    if (constant) domain <- domain + c(-1, 1) * max(0.5, abs(domain[1]) * 0.01)
    numeric_limits <- domain
    clipped <- pmax(domain[1], pmin(domain[2], x))
    if (is.null(breaks)) {
      idx <- as.integer(round((clipped - domain[1]) / diff(domain) * 255)) + 1L
      mapped <- colors[idx]
      mapped[is.na(x)] <- na_color
      return(list(values = x, colors = mapped, continuous = TRUE,
        labels = .ec_format(domain), palette = colors, legend_colors = colors,
        limits = domain, na_color = na_color, all_missing = !length(available)))
    }
    if (is.character(breaks) && identical(breaks, "quantile")) {
      edges <- if (length(available)) unique(as.numeric(stats::quantile(
        pmax(domain[1], pmin(domain[2], available)), seq(0, 1, length.out = 6L),
        names = FALSE))) else domain
      if (length(edges) < 2L) edges <- domain
      edges[c(1L, length(edges))] <- domain
    } else if (is.numeric(breaks) && length(breaks) == 1L &&
               is.finite(breaks) && breaks >= 2 && breaks == as.integer(breaks)) {
      if (breaks > 100L) stop("Use at most 100 colour bins.", call. = FALSE)
      edges <- seq(domain[1], domain[2], length.out = breaks + 1L)
    } else {
      stopifnot("breaks must be 'quantile', a bin count, or increasing finite numbers" =
                  is.numeric(breaks) && length(breaks) >= 2L &&
                  all(is.finite(breaks)) && all(diff(breaks) > 0))
      edges <- breaks
      if (length(available) && (min(clipped, na.rm = TRUE) < min(edges) ||
                                max(clipped, na.rm = TRUE) > max(edges)))
        stop("Break points must cover the plotted values; set limits to clip values.", call. = FALSE)
    }
    labs <- paste0(c("[", rep("(", length(edges) - 2L)),
                    .ec_format(utils::head(edges, -1L)), ", ",
                    .ec_format(utils::tail(edges, -1L)), "]")
    x <- cut(clipped, breaks = edges, labels = labs, include.lowest = TRUE,
             ordered_result = TRUE)
  } else if (!is.null(breaks) || !is.null(limits))
    stop("breaks and limits apply only to numeric values.", call. = FALSE)
  if (!is.factor(x)) x <- factor(x, levels = sort(unique(x[!is.na(x)])))
  levels <- levels(x)
  if (!length(levels)) {
    mapped <- rep(na_color, length(x))
    pal <- character()
  } else {
    if (!is.null(names(palette))) {
      if (anyNA(names(palette)) || any(!nzchar(names(palette))) ||
          anyDuplicated(names(palette)) || !all(levels %in% names(palette)))
        stop("A named palette must give a unique colour for every category (including unused factor levels).",
             call. = FALSE)
      pal <- .ec_css_colours(palette[levels])
    } else pal <- stats::setNames(.ec_palette(palette, length(levels)), levels)
    mapped <- unname(pal[as.character(x)])
    mapped[is.na(x)] <- na_color
  }
  list(values = x, colors = mapped, continuous = FALSE, labels = levels,
       palette = pal, legend_colors = unname(pal), limits = NULL,
       na_color = na_color, all_missing = all(is.na(x)), edges = edges,
       numeric_limits = numeric_limits)
}
.ec_ggplot <- function(shapes, scale, labels, title, subtitle, caption,
                        theme, legend_title, border, linewidth) {
  colours <- .ec_theme_colours(theme)
  shapes$.ec_value <- if (isTRUE(scale$all_missing))
    factor(rep("No data", nrow(shapes))) else scale$values
  plot <- ggplot2::ggplot(shapes)
  plot <- if (is.null(scale$values)) plot + ggplot2::geom_sf(
    fill = scale$colors, colour = border, linewidth = linewidth)
  else plot + ggplot2::geom_sf(ggplot2::aes(fill = .data$.ec_value),
                              colour = border, linewidth = linewidth)
  if (!is.null(scale$values)) {
    plot <- if (isTRUE(scale$all_missing)) plot + ggplot2::scale_fill_manual(
      values = stats::setNames(scale$na_color, "No data"), name = legend_title)
    else if (scale$continuous) plot + ggplot2::scale_fill_gradientn(
      colours = scale$palette, limits = scale$limits, na.value = scale$na_color,
      oob = function(x, range, ...) pmax(range[1], pmin(range[2], x)),
      labels = .ec_format, name = legend_title)
    else plot + ggplot2::scale_fill_manual(values = scale$palette,
      limits = c(scale$labels, if (anyNA(scale$values)) NA_character_),
      drop = FALSE, na.translate = TRUE, na.value = scale$na_color,
      labels = function(x) { x[is.na(x)] <- "No data"; x }, name = legend_title)
  }
  if (!is.null(labels)) {
    centres <- suppressWarnings(sf::st_point_on_surface(shapes))
    centres$.ec_label <- labels
    plot <- plot + ggplot2::geom_sf_text(data = centres,
      ggplot2::aes(label = .data$.ec_label), inherit.aes = FALSE,
      colour = .ec_contrast(rep(scale$colors, length.out = nrow(centres))),
      size = 3, check_overlap = TRUE)
  }
  plot + ggplot2::coord_sf(crs = sf::st_crs(shapes), datum = NA, expand = FALSE) +
    ggplot2::labs(title = title, subtitle = subtitle, caption = caption) +
    ggplot2::theme_void(base_size = 12) + ggplot2::theme(
      text = ggplot2::element_text(colour = colours$foreground),
      plot.background = ggplot2::element_rect(fill = colours$background, colour = NA),
      panel.background = ggplot2::element_rect(fill = colours$background, colour = NA),
      legend.background = ggplot2::element_rect(fill = colours$background, colour = NA),
      legend.key = ggplot2::element_rect(fill = colours$background, colour = NA),
      legend.position = "right", plot.title = ggplot2::element_text(face = "bold", size = 18),
      plot.subtitle = ggplot2::element_text(colour = colours$muted),
      plot.caption = ggplot2::element_text(colour = colours$muted, size = 8, hjust = 0),
      plot.margin = ggplot2::margin(16, 16, 16, 16))
}
.ec_base <- function(shapes, scale, labels, title, subtitle, caption,
                      theme, legend_title, border, linewidth) {
  result <- structure(list(shapes = shapes, scale = scale, labels = labels,
    title = title, subtitle = subtitle, caption = caption, theme = theme,
    legend_title = legend_title, border = border, linewidth = linewidth),
    class = "eurocarto_base")
  print(result)
  result
}
#' Redraw a base graphics map
#' @param x A map returned by `euro_map(backend = "base")`.
#' @param ... Reserved for S3 compatibility.
#' @return `x`, invisibly.
#' @export
print.eurocarto_base <- function(x, ...) {
  stopifnot("x must be a eurocarto_base map" = inherits(x, "eurocarto_base"))
  colours <- .ec_theme_colours(x$theme)
  old <- graphics::par(no.readonly = TRUE)
  on.exit(graphics::par(old), add = TRUE)
  graphics::par(bg = colours$background, fg = colours$foreground,
                col.main = colours$foreground, col.sub = colours$muted,
                mar = c(3, 0, 3, 0))
  graphics::plot(sf::st_geometry(x$shapes), col = x$scale$colors,
                 border = x$border, lwd = x$linewidth * 2.8,
                 main = x$title, axes = FALSE)
  if (!is.null(x$subtitle)) graphics::mtext(x$subtitle, side = 3, line = 0.1,
                                           col = colours$muted, cex = 0.85)
  if (!is.null(x$labels)) {
    xy <- suppressWarnings(sf::st_coordinates(sf::st_point_on_surface(x$shapes)))
    graphics::text(xy[, 1], xy[, 2], x$labels, cex = 0.7,
      col = .ec_contrast(rep(x$scale$colors, length.out = nrow(x$shapes))))
  }
  if (!is.null(x$scale$values)) {
    scale <- x$scale
    legend_values <- if (scale$continuous && !isTRUE(scale$all_missing))
      seq(scale$limits[1], scale$limits[2], length.out = 5L) else NULL
    legend_labels <- if (isTRUE(scale$all_missing)) character()
      else if (scale$continuous) .ec_format(legend_values) else scale$labels
    legend_colors <- if (isTRUE(scale$all_missing)) character()
      else if (scale$continuous) scale$palette[round(seq(1, 256, length.out = 5L))] else scale$legend_colors
    if (anyNA(scale$values) || isTRUE(scale$all_missing)) {
      legend_labels <- c(legend_labels, "No data")
      legend_colors <- c(legend_colors, scale$na_color)
    }
    graphics::legend("bottomleft", legend = legend_labels, fill = legend_colors,
      title = x$legend_title, bty = "n", cex = 0.7, text.col = colours$foreground,
      title.col = colours$foreground, border = NA)
  }
  if (!is.null(x$caption)) graphics::mtext(x$caption, side = 1, line = 1,
                                          cex = 0.65, adj = 0, col = colours$muted)
  stopifnot("base rendering must preserve the map" = inherits(x, "eurocarto_base"))
  invisible(x)
}
.ec_tooltip <- function(shapes, values, title) {
  base <- paste0("<strong>", .ec_escape(shapes$name), "</strong><br>", .ec_escape(shapes$geo))
  if (is.null(values)) base else paste0(base, "<br>",
    .ec_escape(if (is.null(title)) "Value" else title), ": ", .ec_escape(.ec_format(values)))
}
.ec_leaflet_crs <- function(shapes) {
  crs <- sf::st_crs(shapes)
  if (isTRUE(crs == sf::st_crs(3857))) return(leaflet::leafletCRS())
  if (isTRUE(crs == sf::st_crs(4326)))
    return(leaflet::leafletCRS(crsClass = "L.CRS.EPSG4326"))
  def <- crs$proj4string
  kind <- if (is.null(def) || is.na(def)) "" else sub(".*\\+proj=([^ ]+).*", "\\1", def)
  allowed <- c("laea", "lcc", "aea", "aeqd", "eqc", "merc", "stere", "sterea",
               "utm", "tmerc", "longlat", "cea", "moll", "sinu", "eqdc")
  if (!kind %in% allowed)
    stop("This CRS is not supported by the Leaflet backend. Use ggplot2 or plotly.", call. = FALSE)
  box <- sf::st_bbox(shapes)
  span <- max(box[3] - box[1], box[4] - box[2])
  if (!is.finite(span) || span <= 0) stop("The map has an invalid projected extent.", call. = FALSE)
  leaflet::leafletCRS(crsClass = "L.Proj.CRS", code = "EUROCARTO:CUSTOM",
    proj4def = def, resolutions = span / 256 / 2^(0:18))
}
.ec_legend_html <- function(scale, title) {
  if (is.null(scale$values)) return(NULL)
  heading <- if (is.null(title)) "" else paste0("<strong>", .ec_escape(title), "</strong><br>")
  swatch <- function(colour, label) paste0(
    '<div style="white-space:nowrap;margin-top:3px"><span style="display:inline-block;width:12px;height:12px;',
    'margin-right:7px;background:', colour, '"></span>', .ec_escape(label), "</div>")
  core <- if (isTRUE(scale$all_missing)) "" else if (scale$continuous) paste0(
    '<div style="height:12px;width:170px;margin-top:6px;background:linear-gradient(to right,',
    paste(scale$palette[round(seq(1, 256, length.out = 9))], collapse = ","), ')"></div>',
    '<div style="display:flex;justify-content:space-between;font-size:11px;width:170px"><span>',
    .ec_escape(.ec_format(scale$limits[1])), "</span><span>",
    .ec_escape(.ec_format(scale$limits[2])), "</span></div>")
  else paste(vapply(seq_along(scale$labels), function(i)
    swatch(scale$legend_colors[i], scale$labels[i]), character(1)), collapse = "")
  if (anyNA(scale$values) || isTRUE(scale$all_missing))
    core <- paste0(core, swatch(scale$na_color, "No data"))
  paste0('<div class="eurocarto-panel" style="font:12px/1.5 system-ui,sans-serif;',
         'padding:10px 12px;border-radius:8px;max-height:40vh;overflow:auto">',
         heading, core, "</div>")
}
.ec_leaflet <- function(shapes, scale, labels, values, title, subtitle, caption,
                         theme, legend_title, border, linewidth, tiles) {
  .ec_require("leaflet")
  .ec_require("htmlwidgets")
  .ec_require("htmltools")
  crs <- .ec_leaflet_crs(shapes)
  if (tiles && (isTRUE(attr(shapes, "eurocarto_grid")) ||
                !isTRUE(sf::st_crs(shapes) == sf::st_crs(3857))))
    stop("Background tiles require a geographic Web Mercator map; set tiles = FALSE.", call. = FALSE)
  wgs <- sf::st_transform(shapes, 4326)
  tooltip <- .ec_tooltip(shapes, values, legend_title)
  widget <- leaflet::leaflet(wgs, options = leaflet::leafletOptions(
    crs = crs, preferCanvas = TRUE, minZoom = 0, worldCopyJump = FALSE))
  if (tiles) widget <- leaflet::addTiles(widget)
  widget <- leaflet::addPolygons(widget, layerId = shapes$geo,
    fillColor = scale$colors, fillOpacity = 0.92, color = border,
    weight = linewidth * 2.8, opacity = 1, smoothFactor = 0,
    label = lapply(tooltip, htmltools::HTML), popup = tooltip,
    highlightOptions = leaflet::highlightOptions(weight = 2, color = "#e0a934",
                                                  bringToFront = TRUE))
  if (!is.null(labels)) {
    centres <- suppressWarnings(sf::st_point_on_surface(shapes)) %>% sf::st_transform(4326)
    xy <- sf::st_coordinates(centres)
    widget <- leaflet::addLabelOnlyMarkers(widget, lng = xy[, 1], lat = xy[, 2],
      label = labels, labelOptions = leaflet::labelOptions(noHide = TRUE,
        direction = "center", textOnly = TRUE, className = "eurocarto-label"))
  }
  legend <- .ec_legend_html(scale, legend_title)
  if (!is.null(title) || !is.null(subtitle)) widget <- leaflet::addControl(widget,
    html = paste0('<div class="eurocarto-panel" style="padding:10px 12px;border-radius:8px;',
      'font:13px/1.45 system-ui,sans-serif;max-width:320px">',
      if (!is.null(title)) paste0("<strong>", .ec_escape(title), "</strong>"),
      if (!is.null(subtitle)) paste0("<br>", .ec_escape(subtitle)), "</div>"),
    position = "topleft")
  if (!is.null(caption)) widget <- leaflet::addControl(widget,
    html = paste0('<span style="font:10px system-ui,sans-serif">',
      gsub("\n", "<br>", .ec_escape(caption), fixed = TRUE), "</span>"),
    position = "bottomleft", className = "eurocarto-panel")
  # Bottom controls are prepended by Leaflet: add the legend after the caption
  # so it sits above the caption and does not cover south-eastern Europe.
  if (!is.null(legend)) widget <- leaflet::addControl(widget, html = legend,
                                                     position = "bottomleft")
  box <- sf::st_bbox(wgs)
  widget <- leaflet::fitBounds(widget, unname(box[1]), unname(box[2]),
                               unname(box[3]), unname(box[4]))
  .ec_widget_theme(widget, theme, "leaflet")
}
.ec_plotly <- function(shapes, scale, labels, values, title, subtitle, caption,
                        theme, legend_title, border, linewidth) {
  .ec_require("plotly")
  .ec_require("htmlwidgets")
  # Plotly's sf fortifier expects one geometry type, even though sf allows
  # a mixture of single-part and multipart polygons in the same column.
  shapes <- sf::st_cast(shapes, "MULTIPOLYGON", warn = FALSE)
  shapes$.ec_tooltip <- .ec_tooltip(shapes, values, legend_title)
  shapes$.ec_colour <- rep(scale$colors, length.out = nrow(shapes))
  widget <- plotly::plot_ly(shapes) %>% plotly::add_sf(
    split = ~geo, color = ~I(.ec_colour), text = ~.ec_tooltip,
    type = "scatter", mode = "lines", hoverinfo = "text", showlegend = FALSE,
    alpha = I(1), stroke = I(border), span = I(linewidth * 2.8))
  if (!is.null(labels)) {
    xy <- suppressWarnings(sf::st_coordinates(sf::st_point_on_surface(shapes)))
    widget <- plotly::add_text(widget, x = xy[, 1], y = xy[, 2],
      text = labels, textfont = list(color = .ec_contrast(shapes$.ec_colour), size = 11),
      inherit = FALSE, showlegend = FALSE, hoverinfo = "skip")
  }
  colours <- .ec_theme_colours(theme)
  heading <- paste0(if (is.null(title)) "" else .ec_escape(title),
    if (is.null(subtitle)) "" else paste0("<br><sup>", .ec_escape(subtitle), "</sup>"))
  notes <- if (is.null(caption)) list() else list(list(
    x = 0, y = -0.07, xref = "paper", yref = "paper", xanchor = "left",
    yanchor = "top", showarrow = FALSE, align = "left",
    text = gsub("\n", "<br>", .ec_escape(caption), fixed = TRUE),
    font = list(size = 10, color = colours$muted)))
  widget <- plotly::layout(widget,
    title = list(text = heading, x = 0.03),
    xaxis = list(showgrid = FALSE, zeroline = FALSE, showticklabels = FALSE, title = ""),
    yaxis = list(showgrid = FALSE, zeroline = FALSE, showticklabels = FALSE,
                 title = "", scaleanchor = "x", scaleratio = 1),
    paper_bgcolor = colours$background, plot_bgcolor = colours$background,
    font = list(color = colours$foreground), annotations = notes,
    margin = list(l = 20, r = 30, t = if (nzchar(heading)) 70 else 30, b = 70),
    dragmode = "pan")
  widget <- plotly::config(widget, displaylogo = FALSE, scrollZoom = TRUE,
                           modeBarButtonsToRemove = c("select2d", "lasso2d"))
  .ec_widget_theme(widget, theme, "plotly", .ec_legend_html(scale, legend_title))
}
.ec_asset <- function(name) {
  path <- system.file("htmlwidgets", name, package = "eurocarto")
  if (!nzchar(path)) stop("Missing installed eurocarto JavaScript asset: ", name, call. = FALSE)
  paste(readLines(path, warn = FALSE, encoding = "UTF-8"), collapse = "\n")
}
.ec_widget_theme <- function(widget, theme, backend, legend = NULL) {
  htmlwidgets::onRender(widget, .ec_asset("theme.js"),
                       data = list(theme = theme, backend = backend, legend = legend))
}

#' Compare several periods or groups with a shared colour scale
#'
#' Arrange maps in small multiples. Every panel uses the same shapes,
#' projection, colour limits, and missing-data colour.
#'
#' @inheritParams euro_map
#' @param facet Name of the column defining the panels, for example `"time"`.
#' @param ncol Number of panels per row, or `NULL` for ggplot2's choice.
#' @return A `ggplot` with a facet for every observed value of `facet`.
#' @examples
#' d <- expand.grid(geo = c("DE", "FR", "MT", "UA"), time = 2021:2023)
#' d$value <- seq_len(nrow(d))
#' euro_facets(d, countries = unique(d$geo), layout = "hex", ncol = 3)
#' @export
euro_facets <- function(data, facet = "time", value = "value", geo = "geo",
                        shapes = NULL, level = 0, countries = "all", year = 2024,
                        resolution = "20", layout = "geographic",
                        projection = NULL, palette = "viridis", breaks = NULL,
                        labels = FALSE, title = NULL, subtitle = NULL,
                        caption = NULL, theme = "auto", limits = NULL,
                        na_color = "#d9e0e6", border = "#ffffff", linewidth = 0.25,
                        legend_title = NULL, extent = "europe", cache = TRUE,
                        offline = FALSE, refresh = FALSE, missing = "warn",
                        ncol = NULL, ...) {
  stopifnot("data must be a non-empty non-spatial data frame" =
              is.data.frame(data) && !inherits(data, "sf") && nrow(data) > 0L,
            "facet must name a data column" = .ec_string(facet) && facet %in% names(data),
            "value must name a data column" = .ec_string(value) && value %in% names(data),
            "geo must name a data column" = .ec_string(geo) && geo %in% names(data),
            "facet, value and geo must name different columns" =
              length(unique(c(facet, value, geo))) == 3L,
            "facet values must not be missing" = !anyNA(data[[facet]]),
            "ncol must be NULL or one positive integer" =
              is.null(ncol) || (is.numeric(ncol) && length(ncol) == 1L &&
                is.finite(ncol) && ncol >= 1 && ncol == as.integer(ncol)),
            "labels must be TRUE, FALSE, or one column name" =
              .ec_flag(labels) || .ec_string(labels),
            "linewidth must be one finite non-negative number" =
              is.numeric(linewidth) && length(linewidth) == 1L &&
              is.finite(linewidth) && linewidth >= 0)
  if (length(list(...))) stop("Unknown arguments: ", paste(names(list(...)), collapse = ", "), call. = FALSE)
  layout <- match.arg(layout, c("geographic", "hex", "square"))
  theme <- match.arg(theme, c("auto", "light", "dark"))
  missing <- match.arg(missing, c("warn", "error", "ignore"))
  .ec_colour(na_color, "na_color")
  .ec_colour(border, "border")
  border <- .ec_css_colours(border)
  template <- .ec_shapes(NULL, "geo", NULL, shapes, level, countries, year,
    resolution, layout, projection, "ggplot2", extent, cache, offline, refresh, missing)
  panel_order <- if (is.factor(data[[facet]]))
    levels(droplevels(data[[facet]])) else as.character(sort(unique(data[[facet]])))
  pieces <- lapply(panel_order, function(panel) {
    part <- data[as.character(data[[facet]]) == panel, , drop = FALSE]
    joined <- euro_join(template, part, by = stats::setNames(geo, "geo"),
                        value = value, unmatched = missing)
    joined$.ec_facet <- factor(rep(panel, nrow(joined)), levels = panel_order)
    joined
  })
  joined <- do.call(rbind, pieces)
  scale <- .ec_scale(joined[[value]], palette, breaks, limits, na_color)
  legend_title <- if (is.null(legend_title)) value else legend_title
  result <- .ec_ggplot(joined, scale, .ec_labels(joined, labels), title, subtitle,
    .ec_caption(caption, template, data), theme, legend_title, border, linewidth) +
    ggplot2::facet_wrap(ggplot2::vars(.data$.ec_facet), ncol = ncol) +
    ggplot2::theme(strip.text = ggplot2::element_text(
      colour = .ec_theme_colours(theme)$foreground, face = "bold", size = 11))
  stopifnot("facets must return a ggplot" = inherits(result, c("ggplot", "ggplot2::ggplot")),
            "each panel must contain every shape" =
              nrow(joined) == nrow(template) * length(panel_order))
  result
}
