# These contract checks are opt-in and never run on CRAN. They use a temporary
# cache removed at test exit, so the normal suite does not download or persist
# anything. Run deliberately with:
# Sys.setenv(NOT_CRAN = "true", EUROCARTO_NETWORK_TESTS = "true")
# testthat::test_local(filter = "live")

test_that("live Eurostat responses preserve dimensions, flags and offline replay", {
  skip_on_cran()
  skip_if(Sys.getenv("EUROCARTO_NETWORK_TESTS") != "true",
          "Set EUROCARTO_NETWORK_TESTS=true to run live service checks")
  cache <- withr::local_tempdir(pattern = "eurocarto-live-data-")
  withr::local_options(eurocarto.cache_dir = cache)
  live <- euro_data("nama_10r_3gdp",
    filters = list(freq = "A", unit = "EUR_HAB", geo = c("DE111", "PL911")),
    time = 2023)
  expect_s3_class(live, "data.table")
  expect_setequal(live$geo, c("DE111", "PL911"))
  expect_true(all(live$time == "2023"))
  expect_true(all(live$freq == "A" & live$unit == "EUR_HAB"))
  expect_true(all(is.finite(live$value) & live$value > 0))
  expect_type(live$status, "character")
  expect_match(attr(live, "eurocarto_data")$label, "Gross domestic product")
  replay <- euro_data("nama_10r_3gdp",
    filters = list(geo = c("PL911", "DE111"), unit = "EUR_HAB", freq = "A"),
    time = 2023, offline = TRUE)
  expect_identical(replay$geo, live$geo)
  expect_identical(replay$value, live$value)
  expect_identical(replay$status, live$status)
})

test_that("live GISCO Malta NUTS-3 polygons have the expected IDs and geometry", {
  skip_on_cran()
  skip_if(Sys.getenv("EUROCARTO_NETWORK_TESTS") != "true",
          "Set EUROCARTO_NETWORK_TESTS=true to run live service checks")
  cache <- withr::local_tempdir(pattern = "eurocarto-live-malta-")
  withr::local_options(eurocarto.cache_dir = cache)
  regions <- euro_boundaries(level = 3, countries = "MT", year = 2024,
                            resolution = "20", missing = "error")
  expect_s3_class(regions, "sf")
  expect_setequal(regions$geo, c("MT001", "MT002"))
  expect_true(all(regions$country == "MT" & regions$level == 3L))
  expect_true(all(regions$boundary_year == 2024L))
  expect_true(all(sf::st_is_valid(regions)))
  expect_false(any(sf::st_is_empty(regions)))
  expect_true(sf::st_crs(regions) == euro_crs("laea"))
  report <- euro_coverage(regions)
  expect_equal(report$n_regions, 2L)
  expect_equal(report$n_source_regions, 2L)
})

test_that("live GISCO national coverage includes every default country", {
  skip_on_cran()
  skip_if(Sys.getenv("EUROCARTO_NETWORK_TESTS") != "true",
          "Set EUROCARTO_NETWORK_TESTS=true to run live service checks")
  cache <- withr::local_tempdir(pattern = "eurocarto-live-national-")
  withr::local_options(eurocarto.cache_dir = cache)
  countries <- euro_boundaries(level = 0, countries = "all", year = 2024,
                              resolution = "20", missing = "error")
  expected <- euro_countries()$geo
  expect_setequal(countries$geo, expected)
  expect_equal(nrow(countries), 41L)
  expect_true(all(c("MT", "CY", "UA", "MD", "GE", "BA", "UK") %in% countries$geo))
  expect_true(all(sf::st_is_valid(countries)))
  expect_false(any(sf::st_is_empty(countries)))
  report <- euro_coverage(countries)
  expect_true(all(report$available))
  expect_true(all(report$n_regions == 1L & report$n_source_regions == 1L))
})
