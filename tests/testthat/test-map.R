test_that("geographic rendering matches IDs and preserves source objects", {
  s <- ec_test_shapes()
  before <- s
  d <- data.table::data.table(geo = c("UA", "DE", "FR", "MT"), value = c(4, 1, 2, 3))
  p <- euro_map(d, shapes = s)
  expect_s3_class(p, "ggplot")
  expect_equal(p$data$value, c(1, 2, 3, 4))
  expect_identical(s, before)
  expect_equal(nrow(ggplot2::ggplot_build(p)$data[[1]]), 4)
  expect_match(p$labels$caption, "Synthetic polygons", fixed = TRUE)
  expect_match(euro_map(d, shapes = s, caption = "My source")$labels$caption,
               "My source\nSynthetic polygons", fixed = TRUE)
})

test_that("sf input, outline mode, custom keys and arbitrary CRS are supported", {
  s <- ec_test_shapes()
  expect_s3_class(euro_map(s), "ggplot")
  s$value <- c(3, 1, NA, 4)
  expect_equal(euro_map(s)$data$value, s$value)
  expect_equal(euro_map(shapes = s, value = "value")$data$.ec_value, s$value)
  s$value <- NULL
  d <- data.frame(code = s$geo, score = 1:4)
  p <- euro_map(d, geo = "code", value = "score", shapes = s, projection = 3034)
  expect_true(sf::st_crs(p$data) == sf::st_crs(3034))
  expect_equal(p$data$score, 1:4)
  expect_s3_class(euro_map(d, geo = "code", value = NULL, shapes = s), "ggplot")
  expect_error(euro_map(shapes = s, value = "typo"), "missing from shapes")
})

test_that("numeric scales handle clipping, constants, missingness and tied breaks", {
  s <- .ec_scale(c(-10, 0, 10, NA), "viridis", limits = c(0, 5))
  expect_identical(s$colors[1], s$colors[2])
  expect_identical(s$colors[3], tail(s$palette, 1))
  expect_identical(s$colors[4], s$na_color)
  expect_true(all(is.finite(.ec_scale(rep(7, 4), "viridis")$limits)))
  expect_identical(.ec_scale(rep(NA_real_, 4), "viridis")$colors,
                   rep("#d9e0e6", 4))
  binned <- .ec_scale(c(0, 0, 0, 1, 1, NA), "viridis", breaks = "quantile")
  expect_false(anyNA(head(binned$values, -1)))
  expect_true(all(diff(binned$edges) > 0))
  expect_equal(.ec_scale_colors(c(0, 1, NA), binned),
                c(binned$colors[1], binned$colors[4], binned$na_color))
  expect_error(.ec_scale(c(0, 10), "viridis", breaks = c(2, 8)), "cover")
  expect_error(.ec_scale(c(1, Inf), "viridis"), "finite")
  expect_error(.ec_scale(1:4, "viridis", breaks = c(0, 2, 2, 5)), "increasing")
  binned <- .ec_scale(c(-5, 15), "viridis", breaks = c(-10, 0, 5, 10, 20),
                      limits = c(0, 10))
  expect_identical(.ec_scale_colors(c(-5, 15), binned), binned$colors)
})

test_that("named categorical palettes are exact and preserve factor order", {
  x <- factor(c("high", NA, "low"), levels = c("low", "high", "unused"))
  pal <- c(high = "#123456", low = "#abcdef", unused = "#111111")
  scale <- .ec_scale(x, pal)
  expect_identical(scale$labels, levels(x))
  expect_identical(scale$colors, c("#123456", "#d9e0e6", "#abcdef"))
  expect_error(.ec_scale(x, pal, limits = c(0, 1)), "numeric")
  expect_error(.ec_scale(1:2, "unrecognised"), "Unknown palette")
  expect_error(.ec_scale(c("low", "high", "middle"),
    c(low = "#ff0000", high = "#0000ff")), "every category")
  expect_error(.ec_scale(c("low", "high"),
    c(low = "red", low = "blue", high = "black")), "unique colour")
  s <- ec_test_shapes()
  s$category <- factor(rep(NA_character_, 4))
  p <- euro_map(s, value = "category")
  expect_silent(ggplot2::ggplot_build(p))
  s$value <- NA_real_
  p <- euro_map(s)
  expect_identical(levels(p$data$.ec_value), "No data")
  expect_true(p$scales$scales[[1]]$is_discrete())
  html <- .ec_legend_html(.ec_scale(rep(NA_real_, 4), "viridis"), "Value")
  expect_false(grepl("linear-gradient", html, fixed = TRUE))
  expect_match(html, "No data", fixed = TRUE)
})

test_that("contrasting labels, static themes and label columns work", {
  expect_identical(.ec_contrast(c("black", "white")), c("#ffffff", "#14212b"))
  s <- ec_test_shapes()
  s$value <- 1:4
  p <- euro_map(s, labels = TRUE, theme = "dark")
  expect_equal(length(p$layers), 2)
  expect_identical(p$theme$plot.background$fill, "#14212b")
  expect_error(euro_map(s, labels = "absent"), "Label column")
  expect_error(euro_map(s, typo = TRUE), "Unknown arguments")
  expect_error(euro_map(s, border = "made-up"), "valid R colour")
  expect_error(euro_map(s, linewidth = -1), "non-negative")
})

test_that("national grids are offline and keep their regular coordinate system", {
  p <- euro_map(layout = "hex", countries = c("DE", "FR", "MT", "UA"), offline = TRUE)
  expect_s3_class(p, "ggplot")
  expect_true(isTRUE(attr(p$data, "eurocarto_grid")))
  expect_equal(nrow(p$data), 4)
  expect_error(euro_map(layout = "square", countries = "MT", projection = 4326),
                "artificial CRS")
})

test_that("facets retain complete shapes and one shared range", {
  d <- ec_test_panel()
  expect_warning(p <- euro_facets(d, shapes = ec_test_shapes(), ncol = 2),
                 "no observation")
  expect_s3_class(p, "ggplot")
  expect_equal(nrow(p$data), 8)
  expect_equal(sum(is.na(p$data$value)), 2)
  expect_equal(p$scales$scales[[1]]$limits, c(10, 40))
  expect_equal(nrow(ggplot2::ggplot_build(p)$layout$layout), 2)
  expect_error(euro_facets(rbind(d, d[1, ]), shapes = ec_test_shapes()),
                "[Dd]uplicate|unique|one observation")
})

test_that("R colour names are normalised to browser-compatible hex colours", {
  expect_identical(.ec_css_colours("grey60"), "#999999")
  expect_identical(.ec_css_colours("transparent"), "#FFFFFF00")
  expect_identical(.ec_palette("grey60", 2), rep("#999999", 2))
  scale <- .ec_scale(c("low", "high", NA),
    c(low = "grey60", high = "steelblue4"), na_color = "grey80")
  expect_identical(scale$colors, c("#999999", "#36648B", "#CCCCCC"))
  expect_null(names(.ec_palette(c(value = "grey60"), 2)))
})

test_that("facets preserve data attribution alongside shape attribution", {
  d <- ec_test_panel()
  attr(d, "eurocarto_attribution") <- "Synthetic panel data"
  p <- euro_facets(d, shapes = ec_test_shapes(), missing = "ignore")
  expect_match(p$labels$caption, "Synthetic panel data", fixed = TRUE)
  expect_match(p$labels$caption, "Synthetic polygons", fixed = TRUE)
})

test_that("base graphics returns a redrawable map", {
  path <- tempfile(fileext = ".pdf")
  grDevices::pdf(path)
  on.exit({ grDevices::dev.off(); unlink(path) }, add = TRUE)
  p <- euro_map(layout = "square", countries = c("DE", "MT"), backend = "base")
  expect_s3_class(p, "eurocarto_base")
  expect_invisible(print(p))
})

test_that("Leaflet supports custom projected vectors and rejects mismatched tiles", {
  skip_if_not_installed("leaflet")
  skip_if_not_installed("htmlwidgets")
  p <- euro_map(shapes = ec_test_shapes(), backend = "leaflet", projection = 3035)
  expect_s3_class(p, "leaflet")
  expect_identical(p$x$options$crs$crsClass, "L.Proj.CRS")
  expect_true(any(vapply(p$jsHooks$render, function(hook)
    grepl("prefers-color-scheme", hook$code, fixed = TRUE), logical(1))))
  expect_error(euro_map(shapes = ec_test_shapes(), backend = "leaflet",
                        projection = 3035, tiles = TRUE), "Web Mercator")
  expect_error(euro_map(layout = "hex", backend = "leaflet", tiles = TRUE), "Web Mercator")
})

test_that("Plotly keeps projected coordinates, feature colors and an equal aspect", {
  skip_if_not_installed("plotly")
  p <- euro_map(data.frame(geo = c("DE", "FR", "MT", "UA"), value = 1:4),
                shapes = ec_test_shapes(), backend = "plotly", labels = TRUE)
  built <- plotly::plotly_build(p)
  expect_s3_class(p, "plotly")
  expect_identical(built$x$layout$yaxis$scaleanchor, "x")
  expect_equal(length(built$x$data), 5)
  expect_true(all(vapply(head(built$x$data, 4), function(trace)
    !is.null(trace$fillcolor), logical(1))))
})

test_that("Plotly accepts mixed single-part and multipart polygon geometry", {
  skip_if_not_installed("plotly")
  s <- ec_test_shapes()
  geometry <- lapply(sf::st_geometry(s), identity)
  geometry[[1]] <- sf::st_multipolygon(list(geometry[[1]]))
  sf::st_geometry(s) <- sf::st_sfc(geometry, crs = sf::st_crs(s))
  expect_equal(length(unique(sf::st_geometry_type(s))), 2)
  p <- euro_map(s, backend = "plotly", projection = "orthographic")
  built <- plotly::plotly_build(p)
  expect_equal(length(built$x$data), 4)
})

test_that("HTML tooltips escape values and geographic labels", {
  s <- ec_test_shapes()[1, ]
  s$name <- '<img src=x onerror="alert(1)">'
  text <- .ec_tooltip(s, "<script>x</script>", "A & B")
  expect_false(grepl("<script>|<img", text))
  expect_match(text, "&lt;img", fixed = TRUE)
  expect_match(text, "A &amp; B", fixed = TRUE)
})
