ec_fixture_shapes <- function(ids = c("DE", "PL", "MT")) {
  polygons <- lapply(seq_along(ids), function(i) {
    xy <- cbind(c(0, 1, 1, 0, 0) + 10 + 2 * i,
                c(0, 0, 1, 1, 0) + 45)
    sf::st_polygon(list(xy))
  })
  sf::st_sf(geo = ids, name = paste("Region", ids), country = substr(ids, 1L, 2L),
    level = as.integer(nchar(ids) - 2L), boundary_year = rep(2024L, length(ids)),
    geometry = sf::st_sfc(polygons, crs = 4326))
}

ec_fixture_jsonstat <- function() {
  list(version = "2.0", class = "dataset", label = "Fixture observations",
       id = list("freq", "geo", "time"), size = list(1L, 2L, 3L),
       dimension = list(
         freq = list(category = list(index = list(A = 0L), label = list(A = "Annual"))),
         geo = list(category = list(index = list(PL = 1L, DE = 0L),
                                    label = list(DE = "Germany", PL = "Poland"))),
         time = list(category = list(index = list(`2022` = 0L, `2023` = 1L, `2024` = 2L),
                                     label = list(`2022` = "2022", `2023` = "2023", `2024` = "2024")))),
       value = list(`0` = 0, `2` = 12, `4` = 24),
       status = list(`2` = "p", `4` = "b"))
}

ec_fixture_raw_countries <- function(ids = c("DE", "MT", "CY", "UA")) {
  coords <- list(DE = c(10, 50), MT = c(14.2, 35.8), CY = c(33, 35), UA = c(30, 48))
  polygons <- lapply(ids, function(id) {
    z <- coords[[id]]
    sf::st_polygon(list(cbind(c(0, .1, .1, 0, 0) + z[1],
                              c(0, 0, .1, .1, 0) + z[2])))
  })
  sf::st_sf(CNTR_ID = ids, NAME_ENGL = paste("Country", ids),
            geometry = sf::st_sfc(polygons, crs = 4326))
}
