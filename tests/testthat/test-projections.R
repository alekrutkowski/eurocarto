test_that("projection catalogue is complete and definitions resolve", {
  catalogue <- euro_projections()
  expect_s3_class(catalogue, "data.table")
  expect_gte(nrow(catalogue), 12L)
  expect_false(anyDuplicated(catalogue$name) > 0L)
  lapply(catalogue$name, function(alias) {
    expect_s3_class(euro_crs(alias), "crs")
    expect_false(is.na(euro_crs(alias)))
  })
  expect_equal(euro_crs("laea"), sf::st_crs(3035))
  expect_equal(euro_crs("3035"), euro_crs(3035))
  expect_equal(euro_crs("LAEA"), euro_crs("laea"))
  expect_equal(euro_crs(sf::st_crs(4326)), sf::st_crs(4326))
})

test_that("invalid projection inputs fail with context", {
  lapply(list(NULL, NA, -1, 0, c(3035, 4326), 3035.1), function(x)
    expect_error(euro_crs(x), "projection"))
  expect_error(suppressWarnings(euro_crs("unrecognised projection")), "projection")
  expect_error(euro_crs(sf::NA_crs_), "projection")
})

test_that("all catalogue projections support a European sample", {
  original <- sf::st_as_sf(data.frame(geo = c("a", "b", "c"),
    lon = c(-8, 15, 30), lat = c(39, 50, 60)), coords = c("lon", "lat"), crs = 4326)
  lapply(euro_projections()$name, function(projection) {
    result <- euro_project(original, projection)
    expect_identical(result$geo, original$geo)
    expect_true(all(is.finite(sf::st_coordinates(result))))
    back <- sf::st_coordinates(sf::st_transform(result, 4326))
    expect_equal(unname(back), unname(sf::st_coordinates(original)), tolerance = 1e-5)
  })
  expect_error(euro_project(data.frame(x = 1)), "sf or sfc")
  expect_error(euro_project(sf::st_set_crs(original, NA)), "known CRS")
})
