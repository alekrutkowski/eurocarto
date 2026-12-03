library(eurocarto)
library(data.table)
library(magrittr)

# Boundary and observation vintages are deliberately explicit.
shapes <- euro_boundaries(level = 3, countries = "PL", year = 2024)
density <- euro_data("demo_r_d3dens",
  filters = list(unit = "PER_KM2", geoLevel = "nuts3"), time = 2023) %>%
  .[geo %chin% shapes$geo]

print(euro_coverage(shapes))
euro_map(density, shapes = shapes, breaks = "quantile")
euro_map(density, shapes = euro_grid(shapes, type = "hex"), breaks = "quantile")
euro_map(density, shapes = euro_grid(shapes, type = "square"), breaks = "quantile")

# Read the same raw files from the exact-query cache, with no network request.
euro_boundaries(level = 3, countries = "PL", year = 2024, offline = TRUE)
