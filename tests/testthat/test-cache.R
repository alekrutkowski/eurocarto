test_that("cache keys distinguish complete queries and use only package-owned files", {
  dir <- tempfile("eurocarto-cache-")
  withr::local_options(eurocarto.cache_dir = dir)
  on.exit(unlink(dir, recursive = TRUE), add = TRUE)
  a <- .ec_cache_path("https://example.test/a?time=2023", "json")
  b <- .ec_cache_path("https://example.test/a?time=2024", "json")
  expect_false(identical(a, b))
  expect_match(basename(a), "^ec-v1-[0-9a-f]{16}\\.json$")
  writeLines("{}", a)
  unrelated <- file.path(dir, "keep-me.txt")
  writeLines("user file", unrelated)
  expect_false(any(euro_clear_cache(dry_run = TRUE)$removed))
  expect_true(file.exists(a))
  expect_true(all(euro_clear_cache()$removed))
  expect_false(file.exists(a))
  expect_true(file.exists(unrelated))
})

test_that("offline reads never call the downloader and require the exact cache entry", {
  dir <- tempfile("eurocarto-cache-")
  withr::local_options(eurocarto.cache_dir = dir)
  on.exit(unlink(dir, recursive = TRUE), add = TRUE)
  url <- "https://example.test/data"
  path <- .ec_cache_path(url, "json")
  writeLines('{"value":42}', path)
  local_mocked_bindings(.ec_http_download = function(...) stop("Network should not run"),
                        .package = "eurocarto")
  out <- .ec_cached_read(url, "json", jsonlite::fromJSON, TRUE, TRUE, FALSE)
  expect_equal(out$value, 42)
  expect_error(.ec_cached_read(paste0(url, "2"), "json", jsonlite::fromJSON,
                               TRUE, TRUE, FALSE), "No cached response")
  expect_error(.ec_cached_read(url, "json", jsonlite::fromJSON,
                               FALSE, TRUE, FALSE), "requires cache")
  expect_error(.ec_cached_read(url, "json", jsonlite::fromJSON,
                               TRUE, TRUE, TRUE), "cannot be combined")
})

test_that("a validated download is cached and failed refresh preserves the old bytes", {
  dir <- tempfile("eurocarto-cache-")
  withr::local_options(eurocarto.cache_dir = dir)
  on.exit(unlink(dir, recursive = TRUE), add = TRUE)
  url <- "https://example.test/data"
  local_mocked_bindings(.ec_http_download = function(url, path) writeLines('{"value":7}', path),
                        .package = "eurocarto")
  expect_equal(.ec_cached_read(url, "json", jsonlite::fromJSON, TRUE, FALSE, FALSE)$value, 7)
  path <- .ec_cache_path(url, "json")
  before <- readBin(path, "raw", n = file.info(path)$size)
  local_mocked_bindings(.ec_http_download = function(...) stop("simulated outage"),
                        .package = "eurocarto")
  expect_error(.ec_cached_read(url, "json", jsonlite::fromJSON, TRUE, FALSE, TRUE), "simulated outage")
  expect_identical(readBin(path, "raw", n = file.info(path)$size), before)
})

test_that("malformed responses and corrupted caches do not masquerade as success", {
  dir <- tempfile("eurocarto-cache-")
  withr::local_options(eurocarto.cache_dir = dir)
  on.exit(unlink(dir, recursive = TRUE), add = TRUE)
  url <- "https://example.test/broken"
  local_mocked_bindings(.ec_http_download = function(url, path) writeLines("not json", path),
                        .package = "eurocarto")
  expect_error(.ec_cached_read(url, "json", jsonlite::fromJSON, TRUE, FALSE, FALSE))
  path <- .ec_cache_path(url, "json")
  expect_false(file.exists(path))
  writeLines("also invalid", path)
  expect_error(.ec_cached_read(url, "json", jsonlite::fromJSON, TRUE, TRUE, FALSE), "Cached response is invalid")
  expect_error(.ec_cached_read(url, "json", jsonlite::fromJSON, NA, FALSE, FALSE), "TRUE or FALSE")
})
