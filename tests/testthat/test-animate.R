test_that("animation aligns observations by ID and time and preserves gaps", {
  skip_if_not_installed("leaflet")
  p <- euro_animate(ec_test_panel(), shapes = ec_test_shapes())
  payload <- ec_timeline_payload(p)
  expect_identical(payload$ids, c("DE", "FR", "MT", "UA"))
  expect_identical(payload$times, c("2021", "2022"))
  expect_identical(payload$frames[[1]]$values, c("10", "20", "30", "40"))
  expect_identical(payload$frames[[2]]$values, c("11", "21", "No data", "No data"))
  expect_identical(tail(payload$frames[[2]]$colors, 2), rep("#d9e0e6", 2))
  expect_equal(attr(p, "eurocarto_scale"), c(10, 40))
  expect_equal(sum(vapply(p$x$calls, function(call) identical(call$method, "addPolygons"),
                          logical(1))), 1)
  expect_equal(attr(p, "eurocarto_frames"), 2)
})

test_that("animation scale is fixed for quantile bins and categories", {
  skip_if_not_installed("leaflet")
  d <- ec_test_panel()
  a <- euro_animate(d, shapes = ec_test_shapes(), breaks = c(0, 20, 40))
  payload <- ec_timeline_payload(a)
  expect_identical(payload$frames[[1]]$colors[1], payload$frames[[2]]$colors[1])
  d$value <- ifelse(d$value < 25, "lower", "higher")
  b <- euro_animate(d, shapes = ec_test_shapes(),
    palette = c(lower = "#123456", higher = "#abcdef"))
  payload <- ec_timeline_payload(b)
  expect_identical(payload$frames[[1]]$colors, c("#123456", "#123456", "#abcdef", "#abcdef"))
})

test_that("animation validates duplicates, frame order, missing shapes and intervals", {
  skip_if_not_installed("leaflet")
  d <- ec_test_panel()
  s <- ec_test_shapes()
  expect_error(euro_animate(rbind(d, d[1, ]), shapes = s), "one observation")
  expect_error(euro_animate(d, shapes = s, interval = 0), "at least 100")
  expect_error(euro_animate(d, shapes = s, frame_order = "2021"), "every time")
  expect_error(euro_animate(d, shapes = s[1:3, ], missing = "error"), "no map geometry")
  expect_warning(euro_animate(d, shapes = s[1:3, ]), "no map geometry")
  p <- euro_animate(d, shapes = s, frame_order = c(2022, 2021), loop = FALSE)
  expect_identical(ec_timeline_payload(p)$times, c("2022", "2021"))
  expect_false(ec_timeline_payload(p)$loop)
})

test_that("one-area one-frame and all-missing animations remain well defined", {
  skip_if_not_installed("leaflet")
  s <- ec_test_shapes()[1, ]
  p <- euro_animate(data.frame(geo = "DE", time = "2024", value = NA_real_), shapes = s)
  payload <- ec_timeline_payload(p)
  expect_equal(length(payload$frames), 1)
  expect_identical(payload$frames[[1]]$values, "No data")
  expect_identical(payload$frames[[1]]$colors, "#d9e0e6")
  expect_match(p$jsHooks$render[[2]]$code, "times.length < 2", fixed = TRUE)
})

test_that("animations preserve data provenance in a visible control", {
  skip_if_not_installed("leaflet")
  d <- ec_test_panel()
  attr(d, "eurocarto_attribution") <- "Synthetic panel data"
  p <- euro_animate(d, shapes = ec_test_shapes())
  controls <- p$x$calls[vapply(p$x$calls, function(call)
    identical(call$method, "addControl"), logical(1))]
  expect_true(any(vapply(controls, function(call)
    grepl("Synthetic panel data", call$args[[1]], fixed = TRUE), logical(1))))
})
