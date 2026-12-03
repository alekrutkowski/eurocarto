.grid_fixture <- function(n = 3L) {
  shape <- sf::st_as_sfc(sf::st_bbox(c(xmin = 3500000, ymin = 2500000,
    xmax = 3800000, ymax = 2800000), crs = sf::st_crs(3035)))
  cells <- sf::st_make_grid(shape, n = c(n, n))
  sf::st_sf(geo = sprintf("R%02d", seq_along(cells)),
    name = paste("Region", seq_along(cells)), country = "XX", level = 3L,
    boundary_year = 2024L, value = seq_along(cells), geometry = cells)
}

test_that("country tiles cover all required groups without network access", {
  lapply(c("hex", "square"), function(type) {
    x <- euro_grid(type = type)
    expect_s3_class(x, "sf")
    expect_equal(nrow(x), 41L)
    expect_true(all(c("UA", "MT", "UK", "LI", "GE", "MD") %in% x$geo))
    expect_true(all(sf::st_is_valid(x)))
    expect_true(isTRUE(attr(x, "eurocarto_grid")))
    expect_identical(attr(x, "eurocarto_layout"), type)
    area <- as.numeric(sf::st_area(x))
    expect_lt(diff(range(area)), max(area) * 1e-8)
    expect_true(all(lengths(sf::st_overlaps(x)) == 0L))
  })
  expect_equal(nrow(euro_grid(countries = "eu")), 27L)
  expect_equal(nrow(euro_grid(countries = c("all", "potential"))), 42L)
  expect_setequal(euro_grid(countries = c("GB", "GR"))$geo, c("UK", "EL"))
})

test_that("country subsets retain the full map's positions", {
  all <- euro_grid()
  subset <- euro_grid(countries = c("MT", "DE", "UA"))
  expected <- all[match(subset$geo, all$geo), ]
  expect_equal(sf::st_geometry(subset), sf::st_geometry(expected))
})

test_that("regional grid retains IDs and data and is deterministic", {
  shapes <- .grid_fixture()
  first <- euro_grid(shapes)
  expect_equal(nrow(first), nrow(shapes))
  expect_identical(first$geo, shapes$geo)
  expect_identical(first$value, shapes$value)
  expect_identical(first$boundary_year, shapes$boundary_year)
  expect_true(all(lengths(sf::st_overlaps(first)) == 0L))
  expect_equal(sf::st_geometry(first), sf::st_geometry(euro_grid(shapes)))
  shuffled <- shapes[c(9, 2, 4, 1, 7, 5, 3, 8, 6), ]
  shuffled$value <- -shuffled$value
  second <- euro_grid(shuffled)
  expect_identical(second$geo, shuffled$geo)
  expect_equal(sf::st_geometry(second[match(first$geo, second$geo), ]), sf::st_geometry(first))
  expect_equal(nrow(euro_grid(shapes[1, ], type = "square")), 1L)
})

test_that("regional assignment cannot silently lose islands", {
  shapes <- .grid_fixture(2L)
  geometry <- sf::st_geometry(shapes)
  geometry[[4L]] <- geometry[[4L]] + c(3000000, 1000000)
  sf::st_geometry(shapes) <- geometry
  x <- euro_grid(shapes, type = "square")
  expect_setequal(x$geo, shapes$geo)
  expect_equal(nrow(x), nrow(shapes))
})

test_that("invalid grid inputs are rejected", {
  expect_error(euro_grid(type = "triangle"))
  expect_error(euro_grid(gap = 1), "gap")
  expect_error(euro_grid(gap = NA), "gap")
  expect_error(euro_grid(iterations = 2.5), "iterations")
  expect_error(euro_grid(iterations = 101), "iterations")
  x <- .grid_fixture()
  x$geo[2] <- x$geo[1]
  expect_error(euro_grid(x), "unique")
  x$geo <- as.character(seq_len(nrow(x)))
  expect_error(euro_grid(sf::st_set_crs(x, NA)), "known CRS")
  expect_error(euro_grid(x[FALSE, ]), "1 to 20000")
  line_polygon <- sf::st_polygon(list(rbind(c(0, 0), c(1, 0), c(2, 0), c(0, 0))))
  collapsed <- sf::st_sf(geo = "bad", geometry = sf::st_sfc(line_polygon, crs = 3035))
  expect_error(euro_grid(collapsed), "positive polygon area")
})

test_that("point bins conserve counts and numeric aggregates", {
  points <- sf::st_as_sf(data.frame(x = c(4, 4.1, 5, 6, 8),
    y = c(50, 50.1, 51, 52, 50), amount = c(2, 4, 6, 8, NA_real_)),
    coords = c("x", "y"), crs = 4326)
  lapply(c("hex", "square"), function(type) {
    counts <- euro_bin(points, type = type, cellsize = 100000)
    sums <- euro_bin(points, value = "amount", type = type, cellsize = 100000)
    expect_equal(sum(counts$n), nrow(points))
    expect_equal(sum(counts$value), nrow(points))
    expect_equal(sum(sums$value, na.rm = TRUE), 20)
    expect_equal(sum(sums$n_valid), 4)
    expect_true(anyNA(sums$value))
    full <- euro_bin(points, type = type, cellsize = 100000, drop_empty = FALSE)
    expect_gte(nrow(full), nrow(counts))
    expect_equal(sum(full$n), nrow(points))
  })
})

test_that("shared-edge points are counted only once", {
  points <- sf::st_as_sf(data.frame(x = c(0, 0.5, 1, 1.5, 2), y = c(0, 0.5, 1, 1.5, 2)),
    coords = c("x", "y"), crs = 3035)
  expect_equal(sum(euro_bin(points, cellsize = 1, type = "square")$n), 5)
  expect_equal(sum(euro_bin(points, cellsize = 1, type = "hex")$n), 5)
})

test_that("bin aggregation handles missing data and constant positions", {
  points <- sf::st_as_sf(data.frame(x = c(4, 4, 4), y = c(50, 50, 50),
    amount = c(2, NA_real_, 4)), coords = c("x", "y"), crs = 4326)
  expect_equal(euro_bin(points, "amount", fun = "mean")$value, 3)
  expect_true(is.na(euro_bin(points, "amount", fun = "sum", na.rm = FALSE)$value))
  expect_equal(euro_bin(points, "amount", fun = "count")$value, 3)
  points$amount <- NA_real_
  lapply(c("sum", "mean", "median", "min", "max"), function(fun)
    expect_true(is.na(euro_bin(points, "amount", fun = fun)$value)))
  expect_error(euro_bin(points, projection = "wgs84"), "projected metre")
  expect_error(euro_bin(points, value = "no_such_column"), "numeric column")
  points$amount[1L] <- Inf
  expect_error(euro_bin(points, "amount"), "finite or missing")
  expect_error(euro_bin(points, cellsize = 0), "cellsize")
  spread <- sf::st_as_sf(data.frame(x = c(4, 8), y = c(50, 54)),
    coords = c("x", "y"), crs = 4326)
  expect_error(euro_bin(spread, cellsize = 0.00001), "250000")
})
