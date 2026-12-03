#' Turn numeric observations into explicit map classes
#'
#' Quantile boundaries that coincide are collapsed, so tied values always receive
#' the same class. Missing and non-finite observations remain missing. Fixed
#' breaks must cover every finite observation; no observation is silently dropped.
#'
#' @param x Numeric vector.
#' @param method `"quantile"`, `"equal"`, `"pretty"`, or `"fixed"`.
#' @param n Desired number of classes. Ties can reduce the actual number.
#' @param breaks Strictly increasing boundaries for `method = "fixed"`.
#' @param labels Optional label for each resulting interval.
#' @return An ordered factor with a `breaks` attribute. The actual intervals are
#'   closed on the right, with the smallest boundary included.
#' @export
#' @examples
#' euro_classify(c(1, 1, 2, 4, 8, NA), n = 3)
#' euro_classify(c(5, 22, 65), "fixed", breaks = c(0, 20, 50, Inf))
euro_classify <- function(x, method = c("quantile", "equal", "pretty", "fixed"),
                          n = 5L, breaks = NULL, labels = NULL) {
  method <- match.arg(method)
  stopifnot("x must be numeric" = is.numeric(x),
            "n must be a positive integer" = is.numeric(n) && length(n) == 1L &&
              is.finite(n) && n >= 1 && n == as.integer(n),
            "labels must be NULL or unique nonmissing text" = is.null(labels) ||
              (is.character(labels) && !anyNA(labels) && !anyDuplicated(labels)))
  finite <- x[is.finite(x)]
  if (method == "fixed") {
    stopifnot("fixed breaks must be strictly increasing numeric boundaries" =
                is.numeric(breaks) && length(breaks) >= 2L &&
                !anyNA(breaks) && all(diff(breaks) > 0),
              "fixed breaks must cover all finite x values" =
                !length(finite) || (min(finite) >= min(breaks) &&
                                     max(finite) <= max(breaks)))
  } else if (!length(finite)) {
    breaks <- c(-Inf, Inf)
  } else if (length(unique(finite)) == 1L) {
    breaks <- c(-Inf, Inf)
  } else {
    breaks <- switch(method,
      quantile = unique(as.numeric(stats::quantile(finite,
        probs = seq(0, 1, length.out = n + 1L), na.rm = TRUE, names = FALSE))),
      equal = seq(min(finite), max(finite), length.out = n + 1L),
      pretty = pretty(range(finite), n = n))
  }
  stopifnot("labels must match the actual number of classes" =
              is.null(labels) || length(labels) == length(breaks) - 1L)
  out <- cut(replace(x, !is.finite(x), NA_real_), breaks = breaks,
             include.lowest = TRUE, right = TRUE, ordered_result = TRUE,
             labels = labels)
  if (is.null(labels)) levels(out) <- gsub("-", "\u2212", levels(out), fixed = TRUE)
  attr(out, "breaks") <- breaks
  stopifnot("classification must preserve length and missing observations" =
              is.ordered(out) && length(out) == length(x) &&
              all(is.na(out) == !is.finite(x)))
  out
}

#' Make a two-variable map classification
#'
#' Each axis is classified separately. A compact, blended colour scheme shows
#' the two classes together. Equal values share a class. Inspect the returned
#' `eurocarto_bivariate` metadata for the exact numeric boundaries.
#'
#' @param data A data frame, `data.table`, or `sf` object.
#' @param x,y Names of numeric columns.
#' @param n Desired classes per axis, from 2 to 5.
#' @param method Classification method, `"quantile"` or `"equal"`.
#' @param name Name for the new factor column.
#' @return A copy of `data` with the added ordered factor. Attributes
#'   `eurocarto_palette` and `eurocarto_bivariate` hold the named colours and
#'   classification details. The input is never modified by reference.
#' @export
#' @examples
#' b <- euro_bivariate(euro_demo(), "value", "indicator_b")
#' euro_map(b, value = "bivariate", layout = "hex",
#'          palette = attr(b, "eurocarto_palette"))
#' euro_bivariate_legend(b)
euro_bivariate <- function(data, x, y, n = 3L,
                           method = c("quantile", "equal"), name = "bivariate") {
  method <- match.arg(method)
  stopifnot("data must be a data frame" = is.data.frame(data),
            "x and y must name numeric columns" =
              is.character(x) && length(x) == 1L && x %in% names(data) &&
              is.character(y) && length(y) == 1L && y %in% names(data) &&
              is.numeric(data[[x]]) && is.numeric(data[[y]]),
            "n must be an integer from 2 to 5" = is.numeric(n) && length(n) == 1L &&
              is.finite(n) && n >= 2L && n <= 5L && n == as.integer(n),
            "name must be a new nonempty column name" =
              is.character(name) && length(name) == 1L && !is.na(name) &&
              nzchar(name) && !name %in% names(data))
  cx <- euro_classify(data[[x]], method, n)
  cy <- euro_classify(data[[y]], method, n)
  nx <- nlevels(cx)
  ny <- nlevels(cy)
  cells <- data.table::CJ(ix = seq_len(nx), iy = seq_len(ny), sorted = TRUE)
  cells[, key := paste(ix, iy, sep = "-")]
  corner <- grDevices::col2rgb(c("#e8e8e8", "#64acbe", "#c85a5a", "#57477f"))
  colours <- vapply(seq_len(nrow(cells)), function(i) {
    a <- if (nx == 1L) 0 else (cells$ix[i] - 1) / (nx - 1)
    b <- if (ny == 1L) 0 else (cells$iy[i] - 1) / (ny - 1)
    rgb <- (1 - a) * (1 - b) * corner[, 1L] + a * (1 - b) * corner[, 2L] +
      (1 - a) * b * corner[, 3L] + a * b * corner[, 4L]
    grDevices::rgb(rgb[1L], rgb[2L], rgb[3L], maxColorValue = 255)
  }, character(1))
  palette <- stats::setNames(colours, cells$key)
  keys <- paste(as.integer(cx), as.integer(cy), sep = "-")
  keys[is.na(cx) | is.na(cy)] <- NA_character_
  out <- data.table::copy(data)
  out[[name]] <- factor(keys, levels = cells$key, ordered = TRUE)
  attr(out, "eurocarto_palette") <- palette
  attr(out, "eurocarto_bivariate") <- list(x = x, y = y, name = name,
    x_breaks = attr(cx, "breaks"), y_breaks = attr(cy, "breaks"),
    x_labels = levels(cx), y_labels = levels(cy), nx = nx, ny = ny)
  stopifnot("bivariate output must preserve rows and class" =
              nrow(out) == nrow(data) && identical(class(out), class(data)),
            "each complete pair must receive a class" =
              all(is.na(out[[name]]) == (is.na(cx) | is.na(cy))))
  out
}

#' Draw the key for a bivariate map
#'
#' @param data An object returned by [euro_bivariate()].
#' @param xlab,ylab Axis titles, defaulting to the original column names.
#' @param theme `"light"` or `"dark"`.
#' @return A `ggplot` legend whose axes show the exact classification intervals.
#' @export
euro_bivariate_legend <- function(data, xlab = NULL, ylab = NULL,
                                  theme = c("light", "dark")) {
  theme <- match.arg(theme)
  spec <- attr(data, "eurocarto_bivariate")
  palette <- attr(data, "eurocarto_palette")
  stopifnot("data must come from euro_bivariate" =
              is.list(spec) && is.character(palette) && length(palette) > 0L,
            "xlab and ylab must be NULL or single text values" =
              (is.null(xlab) || (is.character(xlab) && length(xlab) == 1L && !is.na(xlab))) &&
              (is.null(ylab) || (is.character(ylab) && length(ylab) == 1L && !is.na(ylab))))
  cells <- data.table::CJ(ix = seq_len(spec$nx), iy = seq_len(spec$ny)) %>%
    .[, key := paste(ix, iy, sep = "-")]
  bg <- if (theme == "dark") "#111827" else "white"
  fg <- if (theme == "dark") "#e5e7eb" else "#172b4d"
  out <- ggplot2::ggplot(cells, ggplot2::aes(x = .data$ix, y = .data$iy,
                                           fill = .data$key)) +
    ggplot2::geom_tile(colour = bg, linewidth = 1) +
    ggplot2::scale_fill_manual(values = palette, guide = "none") +
    ggplot2::scale_x_continuous(breaks = seq_len(spec$nx), labels = spec$x_labels) +
    ggplot2::scale_y_continuous(breaks = seq_len(spec$ny), labels = spec$y_labels) +
    ggplot2::coord_equal(expand = FALSE) +
    ggplot2::labs(x = if (is.null(xlab)) spec$x else xlab,
                  y = if (is.null(ylab)) spec$y else ylab) +
    ggplot2::theme_minimal(base_size = 11) +
    ggplot2::theme(panel.grid = ggplot2::element_blank(),
                   plot.background = ggplot2::element_rect(fill = bg, colour = NA),
                   panel.background = ggplot2::element_rect(fill = bg, colour = NA),
                   text = ggplot2::element_text(colour = fg),
                   axis.text = ggplot2::element_text(colour = fg))
  stopifnot("legend must be a ggplot object" = inherits(out, "ggplot"))
  out
}

#' Compare two periods without losing unmatched regions
#'
#' The output includes the union of regions in the two selected periods. Missing
#' endpoints produce missing changes. Relative change uses `100 * (after / before
#' - 1)`; a zero baseline gives `NA` and a warning.
#'
#' @param data A data frame with one observation per region and period after
#'   filtering its other statistical dimensions.
#' @param from,to Period labels, compared as text.
#' @param value,geo,time Column names for values, region IDs, and periods.
#' @param relative Whether to return percentage changes.
#' @return A `data.table` with `geo`, `before`, `after`, and `value` (the change).
#' @export
#' @examples
#' euro_change(euro_demo("panel"), "2020", "2024")
euro_change <- function(data, from, to, value = "value", geo = "geo", time = "time",
                        relative = FALSE) {
  columns <- c(value, geo, time)
  stopifnot("data must contain the requested columns" =
              is.data.frame(data) && is.character(columns) && length(columns) == 3L &&
              !anyNA(columns) && !anyDuplicated(columns) && all(columns %in% names(data)),
            "values must be numeric" = is.numeric(data[[value]]),
            "from and to must be distinct single period labels" =
              length(from) == 1L && length(to) == 1L && !is.na(from) && !is.na(to) &&
              as.character(from) != as.character(to),
            "relative must be TRUE or FALSE" =
              is.logical(relative) && length(relative) == 1L && !is.na(relative))
  dt <- data.table::data.table(geo = .ec_normalize_geo(data[[geo]]),
    period = as.character(data[[time]]), observation = data[[value]]) %>%
    .[period %in% as.character(c(from, to))]
  stopifnot("both requested periods must exist" =
              all(as.character(c(from, to)) %in% dt$period),
            "selected region IDs must be nonempty and nonmissing" =
              !anyNA(dt$geo) && all(nzchar(dt$geo)),
            "filter other dimensions: duplicate region-period observations found" =
              !anyDuplicated(dt[, c("geo", "period"), with = FALSE]))
  before <- dt[period == as.character(from), list(geo, before = observation)]
  after <- dt[period == as.character(to), list(geo, after = observation)]
  out <- merge(before, after, by = "geo", all = TRUE, sort = TRUE)
  if (relative && any(out$before == 0, na.rm = TRUE)) {
    warning("Relative change is undefined for zero baselines; returning NA for those regions.",
            call. = FALSE)
  }
  out[, value := if (relative) {
    result <- 100 * (after / before - 1)
    result[!is.finite(result) | before == 0] <- NA_real_
    result
  } else after - before]
  out[!is.finite(value), value := NA_real_]
  attr(out, "eurocarto_comparison") <- list(from = as.character(from),
    to = as.character(to), relative = relative)
  attr(out, "eurocarto_demo") <- attr(data, "eurocarto_demo", exact = TRUE)
  attr(out, "eurocarto_attribution") <- attr(data, "eurocarto_attribution", exact = TRUE)
  stopifnot("change output must contain one numeric result per region" =
              data.table::is.data.table(out) && !anyDuplicated(out$geo) &&
              is.numeric(out$value) && all(is.finite(out$value) | is.na(out$value)))
  out
}
