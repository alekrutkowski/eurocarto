#' Save a static or interactive map
#'
#' Export static maps to common graphics formats and interactive maps to HTML.
#' No screenshot service or external account is needed for either path.
#'
#' @param map A map returned by [euro_map()], [euro_facets()], or [euro_animate()].
#' @param file Destination filename. Use `.html` for an interactive map and
#'   `.png`, `.pdf`, `.svg`, `.jpg`, `.jpeg`, `.tiff`, or `.bmp` for a static map.
#' @param width,height Output size in inches. For HTML these are converted to
#'   CSS pixels at 96 pixels per inch.
#' @param dpi Raster resolution, in dots per inch.
#' @param selfcontained For HTML, embed JavaScript and CSS in one file. This
#'   uses Pandoc through htmlwidgets. Set `FALSE` to write a companion asset
#'   directory when Pandoc is unavailable. Requested background map tiles
#'   remain external in either mode.
#' @param ... Additional arguments passed to [ggplot2::ggsave()] or the base
#'   graphics device. Interactive exports reject extra arguments.
#' @return The normalised filename, invisibly.
#' @examples
#' p <- euro_map(layout = "hex", countries = c("DE", "FR", "MT", "UA"))
#' f <- tempfile(fileext = ".png")
#' euro_save(p, f, width = 6, height = 4)
#' unlink(f)
#' @export
euro_save <- function(map, file, width = 10, height = 7, dpi = 150,
                      selfcontained = TRUE, ...) {
  stopifnot("file must be one non-empty filename" = .ec_string(file) && nzchar(file),
            "width must be one finite positive number" =
              is.numeric(width) && length(width) == 1L && is.finite(width) && width > 0,
            "height must be one finite positive number" =
              is.numeric(height) && length(height) == 1L && is.finite(height) && height > 0,
            "dpi must be one finite positive number" =
              is.numeric(dpi) && length(dpi) == 1L && is.finite(dpi) && dpi > 0,
            "selfcontained must be TRUE or FALSE" = .ec_flag(selfcontained),
            "map must be a supported static or interactive map" =
              inherits(map, c("ggplot", "ggplot2::ggplot", "htmlwidget", "eurocarto_base")))
  ext <- tolower(tools::file_ext(file))
  if (!nzchar(ext)) stop("Give file a graphics or .html extension.", call. = FALSE)
  if (inherits(map, "htmlwidget") && !ext %in% c("html", "htm"))
    stop("Interactive maps are saved as HTML. Use a static backend for image/PDF output.", call. = FALSE)
  if (!inherits(map, "htmlwidget") &&
      !ext %in% c("png", "pdf", "svg", "jpg", "jpeg", "tiff", "bmp"))
    stop("Unsupported static format. Use png, pdf, svg, jpg, jpeg, tiff, or bmp.", call. = FALSE)
  if (!dir.exists(dirname(file))) dir.create(dirname(file), recursive = TRUE, showWarnings = FALSE)
  if (!dir.exists(dirname(file))) stop("The output directory could not be created.", call. = FALSE)
  if (inherits(map, "htmlwidget")) {
    .ec_require("htmlwidgets")
    if (length(list(...))) stop("Interactive exports do not accept extra arguments.", call. = FALSE)
    map$width <- width * 96
    map$height <- height * 96
    htmlwidgets::saveWidget(map, file = file, selfcontained = selfcontained)
  } else if (inherits(map, c("ggplot", "ggplot2::ggplot"))) {
    ggplot2::ggsave(filename = file, plot = map, width = width, height = height,
                   units = "in", dpi = dpi, ...)
  } else {
    args <- c(list(filename = file, width = width, height = height), list(...))
    if (ext %in% c("pdf", "svg")) {
      names(args)[names(args) == "filename"] <- "file"
      device <- if (ext == "pdf") grDevices::pdf else grDevices::svg
    } else {
      args <- c(args, list(units = "in", res = dpi))
      device <- switch(ext, png = grDevices::png, jpg = grDevices::jpeg,
        jpeg = grDevices::jpeg, tiff = grDevices::tiff, bmp = grDevices::bmp)
    }
    do.call(device, args)
    on.exit(grDevices::dev.off(), add = TRUE)
    print(map)
    grDevices::dev.off()
    on.exit(NULL, add = FALSE)
  }
  result <- normalizePath(file, winslash = "/", mustWork = TRUE)
  stopifnot("saved output must be a non-empty file" =
              file.exists(result) && file.info(result)$size > 0)
  invisible(result)
}
