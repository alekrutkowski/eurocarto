#' Animate a time series on a reusable interactive map
#'
#' Create a Leaflet map with a time slider and play/pause button. Geometry is
#' sent to the browser once; each frame changes only colours and tooltips.
#' All frames share one colour scale. Missing observations stay visibly missing.
#'
#' @param data A data frame with one row per area and time value.
#' @param time Name of the time column. Values are ordered numerically for
#'   numeric input, chronologically for Date/POSIXt input, and lexically for
#'   character input. Use `frame_order` for another order.
#' @param value,geo,shapes,level,countries,year,resolution,layout,projection,palette
#'   See [euro_map()].
#' @param breaks,labels,title,subtitle,caption,theme,limits,na_color,border
#'   See [euro_map()].
#' @param linewidth,legend_title,tiles,extent,cache,offline,refresh,missing
#'   See [euro_map()].
#' @param interval Milliseconds between frames; at least 100. Playback begins
#'   only when the user presses Play.
#' @param frame_order Optional vector listing every time value exactly once.
#' @param loop Whether playback wraps from the final frame to the first.
#' @param ... Reserved. Unknown arguments are rejected.
#' @return A Leaflet htmlwidget. Save as HTML with [euro_save()].
#' @details Use a fixed boundary vintage for a time series. This function does
#'   not harmonise changing administrative boundaries or transform historical
#'   observations between regional classifications. The browser controls work
#'   without a Shiny server. Background tiles, when requested, need internet.
#' @examples
#' \dontrun{
#' d <- expand.grid(geo = c("DE", "FR", "MT", "UA"), time = 2020:2023)
#' d$value <- seq_len(nrow(d))
#' euro_animate(d, countries = unique(d$geo), layout = "hex")
#' }
#' @export
euro_animate <- function(data, time = "time", value = "value", geo = "geo",
                         shapes = NULL, level = 0, countries = "all", year = 2024,
                         resolution = "20", layout = "geographic",
                         projection = NULL, palette = "viridis", breaks = NULL,
                         labels = FALSE, title = NULL, subtitle = NULL,
                         caption = NULL, theme = "auto", limits = NULL,
                         na_color = "#d9e0e6", border = "#ffffff", linewidth = 0.25,
                         legend_title = NULL, tiles = FALSE, extent = "europe",
                         cache = TRUE, offline = FALSE, refresh = FALSE,
                         missing = "warn", interval = 800, frame_order = NULL,
                         loop = TRUE, ...) {
  stopifnot("data must be a non-empty data frame" =
              is.data.frame(data) && nrow(data) > 0L,
            "time must name a data column" = .ec_string(time) && time %in% names(data),
            "value must name a data column" = .ec_string(value) && value %in% names(data),
            "geo must name a data column" = .ec_string(geo) && geo %in% names(data),
            "time, value and geo must name different columns" =
              length(unique(c(time, value, geo))) == 3L,
            "time values must not be missing" = !anyNA(data[[time]]),
            "interval must be a finite number of at least 100 milliseconds" =
              is.numeric(interval) && length(interval) == 1L &&
              is.finite(interval) && interval >= 100,
            "loop must be TRUE or FALSE" = .ec_flag(loop),
            "labels must be TRUE, FALSE, or one column name" =
              .ec_flag(labels) || .ec_string(labels),
            "linewidth must be one finite non-negative number" =
              is.numeric(linewidth) && length(linewidth) == 1L &&
              is.finite(linewidth) && linewidth >= 0,
            "tiles must be TRUE or FALSE" = .ec_flag(tiles))
  if (inherits(data, "sf")) stop("Supply a non-spatial panel table and a separate shapes object.", call. = FALSE)
  if (length(list(...))) stop("Unknown arguments: ", paste(names(list(...)), collapse = ", "), call. = FALSE)
  .ec_require("leaflet")
  .ec_require("htmlwidgets")
  layout <- match.arg(layout, c("geographic", "hex", "square"))
  theme <- match.arg(theme, c("auto", "light", "dark"))
  missing <- match.arg(missing, c("warn", "error", "ignore"))
  .ec_colour(na_color, "na_color")
  .ec_colour(border, "border")
  border <- .ec_css_colours(border)
  ids <- .ec_id(data[[geo]])
  times <- as.character(data[[time]])
  stopifnot("geographic IDs must be non-empty and non-missing" =
              !anyNA(ids) && all(nzchar(ids)),
            "each geographic ID and time must identify one observation" =
              !anyDuplicated(data.frame(geo = ids, time = times)))
  ordered <- if (is.null(frame_order)) as.character(sort(unique(data[[time]])))
    else as.character(frame_order)
  stopifnot("frame_order must list every time value exactly once" =
              !anyNA(ordered) && !anyDuplicated(ordered) &&
              setequal(ordered, times))
  if (length(ordered) > 1000L)
    stop("Use at most 1,000 frames per widget, or aggregate the time series.", call. = FALSE)
  shapes <- .ec_shapes(NULL, "geo", NULL, shapes, level, countries, year,
    resolution, layout, projection, "leaflet", extent, cache, offline, refresh, missing)
  unknown <- setdiff(unique(ids), shapes$geo)
  if (length(unknown) && missing != "ignore") {
    msg <- paste0("Data IDs have no map geometry: ", paste(utils::head(unknown, 12L), collapse = ", "),
                  if (length(unknown) > 12L) " ..." else "", ".")
    if (missing == "error") stop(msg, call. = FALSE) else warning(msg, call. = FALSE)
  }
  known <- ids %in% shapes$geo
  scale <- .ec_scale(data[[value]][known], palette, breaks, limits, na_color)
  key <- data.table::data.table(geo = ids[known], frame = times[known],
                                row = which(known))
  data.table::setkeyv(key, c("frame", "geo"))
  frames <- lapply(ordered, function(current_frame) {
    query <- data.table::data.table(frame = current_frame, geo = shapes$geo)
    rows <- key[query, on = c("frame", "geo")][["row"]]
    vals <- data[[value]][rows]
    list(values = unname(vals), colors = .ec_scale_colors(vals, scale))
  })
  first_values <- frames[[1]]$values
  first_scale <- scale
  first_scale$colors <- frames[[1]]$colors
  first_scale$values <- if (is.numeric(data[[value]])) first_values else
    factor(first_values, levels = scale$labels)
  # Include missing-data swatches for gaps in any frame, not just frame one.
  has_gaps <- any(vapply(frames, function(frame) anyNA(frame$values), logical(1)))
  legend_scale <- scale
  if (has_gaps && !anyNA(legend_scale$values))
    legend_scale$values <- c(legend_scale$values, NA)
  caption <- .ec_caption(caption, shapes, data)
  legend_title <- if (is.null(legend_title)) value else legend_title
  # _ec_leaflet supplies the fixed global legend while drawing first-frame colours.
  first_scale$values <- legend_scale$values
  widget <- .ec_leaflet(shapes, first_scale, .ec_labels(shapes, labels), first_values,
    title, subtitle, caption, theme, legend_title, border, linewidth, tiles)
  payload <- list(ids = unname(shapes$geo), names = unname(shapes$name),
    times = unname(ordered), frames = unname(lapply(frames, function(frame)
      list(colors = unname(frame$colors), values = unname(.ec_format(frame$values))))),
    interval = interval, loop = loop, title = legend_title)
  widget <- htmlwidgets::onRender(widget, .ec_asset("timeline.js"), data = payload)
  attr(widget, "eurocarto_frames") <- length(frames)
  attr(widget, "eurocarto_scale") <- scale$limits
  stopifnot("animation must be a Leaflet htmlwidget" =
              inherits(widget, "leaflet") && inherits(widget, "htmlwidget"),
            "every frame must align with every shape" =
              all(vapply(frames, function(frame)
                length(frame$colors) == nrow(shapes), logical(1))))
  widget
}

.ec_scale_colors <- function(values, scale) {
  if (isTRUE(scale$all_missing)) return(rep(scale$na_color, length(values)))
  if (scale$continuous) {
    value <- pmax(scale$limits[1], pmin(scale$limits[2], values))
    idx <- as.integer(round((value - scale$limits[1]) / diff(scale$limits) * 255)) + 1L
    out <- scale$palette[idx]
  } else if (is.numeric(values)) {
    # Binned numeric scales are reconstructed from the labels' stored cut bounds.
    if (is.null(scale$edges)) stop("A binned scale must retain its break points.", call. = FALSE)
    clipped <- pmax(scale$numeric_limits[1], pmin(scale$numeric_limits[2], values))
    binned <- cut(clipped, breaks = scale$edges, labels = scale$labels,
                  include.lowest = TRUE, ordered_result = TRUE)
    out <- unname(scale$palette[as.character(binned)])
  } else out <- unname(scale$palette[as.character(values)])
  out[is.na(values)] <- scale$na_color
  out
}
