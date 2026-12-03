test_that("the dated country registry covers the requested minimum", {
  x <- euro_countries()
  expect_s3_class(x, "data.table")
  expect_equal(nrow(x), 41L)
  expect_equal(sum(x$group == "eu"), 27L)
  expect_equal(sum(x$group == "candidate"), 9L)
  expect_equal(sum(x$group == "efta"), 4L)
  expect_true(all(c("UA", "MD", "GE", "BA", "UK", "MT", "LI") %in% x$geo))
  expect_equal(x$iso2[x$geo == "EL"], "GR")
  expect_equal(x$iso2[x$geo == "UK"], "GB")
  expect_false("XK" %in% x$geo)
  expect_equal(euro_countries("potential")$geo, "XK")
  expect_equal(nrow(euro_countries(c("all", "potential"))), 42L)
})

test_that("country selections resolve names, groups and ISO aliases", {
  expect_equal(.ec_country_codes(c("GR", "GB", "Greece", "United Kingdom")), c("EL", "UK"))
  expect_equal(.ec_country_codes(c("Ukraine", "Moldova", "Turkey")), c("UA", "MD", "TR"))
  expect_equal(length(.ec_country_codes(c("eu", "efta"))), 31L)
  expect_equal(euro_countries("EU27")$geo, euro_countries("eu")$geo)
  expect_error(euro_countries("not-a-group"), "group")
  expect_error(.ec_country_codes("Atlantis"), "Unknown country")
  expect_error(.ec_country_codes(c("FR", NA_character_)), "countries")
  expect_error(.ec_country_codes(character()), "countries")
  expect_error(euro_countries(NA_character_), "group")
})

test_that("country tables cannot mutate the registry by reference", {
  x <- euro_countries()
  x[, name := "changed"]
  expect_false(any(euro_countries()$name == "changed"))
})
test_that("factor country selectors work with ordinary data.frame workflows", {
  codes <- factor(c("DE", "FR", "MT", "UA"))
  expect_equal(.ec_country_codes(codes), as.character(codes))
  expect_equal(euro_countries(factor("eu")), euro_countries("eu"))
  expect_equal(nrow(euro_grid(countries = codes)), 4L)
})

