test_that("joins use IDs and preserve geometry, row order and caller inputs", {
  shapes <- ec_fixture_shapes()
  data <- data.table::data.table(geo = c("MT", "DE", "PL"), value = c(30, 10, 20))
  old_shapes <- shapes
  old_data <- data.table::copy(data)
  x <- euro_join(shapes, data)
  expect_equal(x$value, c(10, 20, 30))
  expect_identical(x$geo, shapes$geo)
  expect_identical(sf::st_geometry(x), sf::st_geometry(shapes))
  expect_identical(shapes, old_shapes)
  expect_identical(data, old_data)
  expect_equal(attr(x, "eurocarto_join")$matched, 3L)
  expect_equal(attr(x, "eurocarto_join")$missing_values, 0L)
})

test_that("join keys may be renamed and national aliases are normalized", {
  shapes <- ec_fixture_shapes(c("EL", "UK"))
  x <- euro_join(shapes, data.frame(code = c(" gb ", "gr"), score = c(2, 1)),
                 by = c(geo = "code"), value = "score")
  expect_equal(x$score, c(1, 2))
  expect_identical(x$geo, c("EL", "UK"))
})

test_that("missing observations and extra data IDs are fully reported", {
  shapes <- ec_fixture_shapes()
  d <- data.frame(geo = c("PL", "XX"), value = c(0, 9))
  expect_warning(x <- euro_join(shapes, d), "2 shape IDs.*1 data IDs")
  expect_equal(x$value, c(NA_real_, 0, NA_real_))
  expect_equal(attr(x, "eurocarto_join")$unmatched_shapes, c("DE", "MT"))
  expect_equal(attr(x, "eurocarto_join")$unmatched_data, "XX")
  expect_error(euro_join(shapes, d, unmatched = "error"), "shape IDs")
  expect_no_warning(euro_join(shapes, d, unmatched = "ignore"))
  expect_equal(nrow(euro_join(shapes, d, unmatched = "drop")), 3L)
})

test_that("ambiguous joins and column collisions fail before data loss", {
  shapes <- ec_fixture_shapes()
  d <- data.frame(geo = c("DE", "DE"), value = 1:2)
  expect_error(euro_join(shapes, d), "duplicate geography")
  expect_error(euro_join(shapes[c(1, 1), ], d[1, ]), "Shape geography.*unique")
  expect_error(euro_join(ec_fixture_shapes(c("EL", "UK")),
    data.frame(geo = c("EL", "GR"), value = 1:2)), "duplicate")
  expect_error(euro_join(shapes, data.frame(geo = NA_character_, value = 1)), "nonmissing")
  expect_error(euro_join(shapes, data.frame(geo = "DE", name = "new", value = 1)), "already exist")
  expect_error(euro_join(shapes, data.frame(geo = "DE", value = Inf)), "finite")
  expect_error(euro_join(shapes, data.frame(geo = "DE", value = I(list(1)))), "numeric")
  expect_error(euro_join(shapes, data.frame(code = "DE", value = 1)), "join column")
  expect_error(euro_join(shapes, data.frame(geo = "DE")), "value column")
  expect_error(euro_join(shapes, shapes, value = NULL), "without geometry")
})

test_that("categorical values and no-value joins preserve their types", {
  shapes <- ec_fixture_shapes()
  d <- data.frame(geo = shapes$geo, value = factor(c("low", "high", "low")))
  x <- euro_join(shapes, d)
  expect_identical(x$value, d$value)
  expect_identical(sf::st_geometry(euro_join(shapes, d["geo"], value = NULL)),
                   sf::st_geometry(shapes))
  d$value <- c(TRUE, FALSE, NA)
  expect_identical(euro_join(shapes, d)$value, d$value)
  empty <- data.frame(geo = character(), value = numeric())
  expect_true(all(is.na(euro_join(shapes, empty, unmatched = "ignore")$value)))
})

test_that("joining retains geographic and statistical provenance", {
  shapes <- ec_fixture_shapes()
  attr(shapes, "eurocarto_attribution") <- "Geographic attribution"
  attr(shapes, "eurocarto_source") <- "https://example.test/boundaries"
  d <- data.frame(geo = shapes$geo, value = 1:3)
  attr(d, "eurocarto_attribution") <- "Synthetic demonstration data; not official statistics"
  attr(d, "eurocarto_data") <- list(label = "Synthetic example")
  attr(d, "eurocarto_demo") <- TRUE
  attr(d, "eurocarto_source") <- "https://example.test/data"
  x <- euro_join(shapes, d)
  expect_equal(attr(x, "eurocarto_attribution"),
    c("Geographic attribution", "Synthetic demonstration data; not official statistics"))
  expect_equal(attr(x, "eurocarto_data")$label, "Synthetic example")
  expect_true(attr(x, "eurocarto_demo"))
  expect_equal(attr(x, "eurocarto_source"), "https://example.test/boundaries")
  expect_equal(attr(x, "eurocarto_data_source"), "https://example.test/data")
})
