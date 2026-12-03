ec_test_shapes <- function() {
  polygon <- function(x, y) sf::st_polygon(list(rbind(c(x, y), c(x + 2, y),
    c(x + 2, y + 2), c(x, y + 2), c(x, y))))
  result <- sf::st_sf(geo = c("DE", "FR", "MT", "UA"),
    name = c("Germany", "France", "Malta", "Ukraine"),
    country = c("DE", "FR", "MT", "UA"), level = 0L, boundary_year = 2024L,
    geometry = sf::st_sfc(polygon(10, 50), polygon(2, 46),
      polygon(14, 35), polygon(30, 48), crs = 4326)) %>% sf::st_transform(3035)
  attr(result, "eurocarto_attribution") <- "Synthetic polygons for tests"
  result
}

ec_test_panel <- function() {
  data.frame(geo = c("FR", "DE", "UA", "MT", "DE", "MT", "FR"),
             time = c(2021, 2021, 2021, 2021, 2022, 2022, 2022),
             value = c(20, 10, 40, 30, 11, NA, 21))
}

ec_timeline_payload <- function(widget) {
  hooks <- widget$jsHooks$render
  index <- which(vapply(hooks, function(hook)
    grepl("_eurocartoTimeline", hook$code, fixed = TRUE), logical(1)))
  hooks[[index]]$data
}
