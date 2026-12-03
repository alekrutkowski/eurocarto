# Rebuild the README illustrations from the actual package.
# Run from the repository root after installing eurocarto and optional backends:
# Rscript tools/render-tutorials.R
# Downloads use the standard project-local cache; all demo values are synthetic
# except the explicitly identified Eurostat density and GDP examples.
library(eurocarto)
library(data.table)
library(magrittr)
library(ggplot2)

options(eurocarto.cache_dir = file.path(getwd(), "_cache"))
dir.create("docs/figures", recursive = TRUE, showWarnings = FALSE)
dir.create("docs/interactive", recursive = TRUE, showWarnings = FALSE)
save_figure <- function(plot, name, width = 10, height = 7) {
  euro_save(plot, file.path("docs/figures", paste0(name, ".png")),
            width = width, height = height, dpi = 140)
  invisible(plot)
}
demo <- euro_demo()
countries <- euro_boundaries()

save_figure(euro_map(demo, layout = "hex", labels = TRUE,
  title = "Europe, with room for every country", legend_title = "Demo index",
  subtitle = "41 equal-size hexagons: EU27, candidates, EFTA and the UK"),
  "quickstart-hex")
save_figure(euro_map(demo, layout = "square", labels = TRUE,
  title = "One country, one square", legend_title = "Demo index",
  subtitle = "The same observations, with the same visual space for Malta and Germany"),
  "square")
save_figure(euro_map(demo, shapes = countries,
  title = "Geographic Europe", legend_title = "Demo index",
  subtitle = "Lambert azimuthal equal-area; GISCO 2024 national boundaries"),
  "geographic")

projection_names <- c("laea", "lcc", "albers", "mercator", "orthographic", "equalearth")
projection_maps <- lapply(projection_names, function(crs)
  euro_map(demo, shapes = countries, projection = crs, title = crs,
           caption = "Synthetic values") +
    theme(legend.position = "none", plot.title = element_text(size = 15),
          plot.caption = element_text(size = 6)))
grDevices::png("docs/figures/projections.png", width = 1500, height = 1020, res = 140)
grid::grid.newpage()
grid::pushViewport(grid::viewport(layout = grid::grid.layout(2, 3)))
invisible(lapply(seq_along(projection_maps), function(i)
  print(projection_maps[[i]], vp = grid::viewport(layout.pos.row = (i - 1L) %/% 3L + 1L,
    layout.pos.col = (i - 1L) %% 3L + 1L))))
grDevices::dev.off()

groups <- euro_countries()[, .(geo, membership = factor(group,
  levels = c("eu", "candidate", "efta", "uk"),
  labels = c("EU member", "EU candidate", "EFTA", "United Kingdom")))]
save_figure(euro_map(groups, value = "membership", shapes = countries,
  palette = c("EU member" = "#167d9a", "EU candidate" = "#dc9632",
              "EFTA" = "#765f9a", "United Kingdom" = "#607d8b"),
  title = "A wider European view", legend_title = "Country group",
  subtitle = "Ukraine, the other eight candidates, EFTA and the UK are included",
  caption = "Country groups: snapshot on 3 December 2026"), "coverage")

nuts <- euro_boundaries(level = 3, countries = "PL", resolution = "10")
density <- euro_data("demo_r_d3dens",
  filters = list(unit = "PER_KM2", geoLevel = "nuts3"), time = 2023) %>%
  .[geo %chin% nuts$geo]
density_map <- euro_map(density, shapes = nuts,
  breaks = c(0, 50, 100, 200, 500, 3000, 5000),
  title = "Population density in Poland", legend_title = "Residents per km²",
  subtitle = "Eurostat 2023 observations; NUTS 2024 level 3 geometry")
save_figure(density_map, "nuts3-density")

regional_tiles <- euro_grid(nuts, type = "hex")
save_figure(euro_map(density, shapes = regional_tiles,
  breaks = c(0, 50, 100, 200, 500, 3000, 5000),
  title = "The same regions, equal-size tiles", legend_title = "Residents per km²",
  subtitle = "Regional hexagon cartogram; approximate location, equal visual weight"),
  "nuts3-hex")
save_figure(euro_map(density, shapes = euro_grid(nuts, type = "square"),
  breaks = c(0, 50, 100, 200, 500, 3000, 5000),
  title = "Regional square cartogram", legend_title = "Residents per km²",
  subtitle = "Polish NUTS 3 regions; the same classifications as the geographic map"),
  "nuts3-square")

gdp <- euro_data("nama_10r_3gdp",
  filters = list(unit = "EUR_HAB", geoLevel = "nuts3"), time = 2023) %>%
  .[geo %chin% nuts$geo]
save_figure(euro_map(gdp, shapes = nuts, palette = "YlOrRd", breaks = "quantile",
  title = "GDP per resident in Polish regions", legend_title = "EUR per resident",
  subtitle = "Eurostat 2023; quantile classes"), "nuts3-gdp")

eu_regions <- euro_boundaries(level = 3, countries = "eu", resolution = "20")
eu_density <- euro_data("demo_r_d3dens",
  filters = list(unit = "PER_KM2", geoLevel = "nuts3"), time = 2023) %>%
  .[geo %chin% eu_regions$geo]
save_figure(euro_map(eu_density, shapes = eu_regions, linewidth = 0.08,
  breaks = c(0, 20, 50, 100, 200, 500, 2000, 50000),
  title = "A regional view of the European Union", legend_title = "Residents per km²",
  subtitle = "Population density: Eurostat 2023, NUTS 2024 level 3; European extent"),
  "nuts3-europe", width = 11, height = 8)

# Report every grey region, distinguishing an absent identifier from a missing
# observation. This records the actual response, without inferring why it is
# incomplete or treating unavailable observations as zero.
eu_density_metadata <- attr(eu_density, "eurocarto_data")
eu_gap_report <- sf::st_drop_geometry(eu_regions) %>% as.data.table() %>%
  .[, response_row := match(geo, eu_density$geo)] %>%
  .[, `:=`(value = eu_density$value[response_row],
           status = eu_density$status[response_row],
           gap_type = fifelse(is.na(response_row),
             "identifier_absent_from_response", "observation_missing"))] %>%
  .[is.na(value)] %>%
  .[, response_row := NULL] %>%
  .[, `:=`(dataset = "demo_r_d3dens", time = "2023", unit = "PER_KM2",
           dataset_updated = if (is.null(eu_density_metadata$updated))
             NA_character_ else eu_density_metadata$updated,
           source_url = eu_density_metadata$source)] %>%
  .[order(country, geo)]
setcolorder(eu_gap_report, c("geo", "name", "country", "level", "boundary_year",
  "dataset", "time", "unit", "gap_type", "value", "status", "dataset_updated",
  "source_url"))
fwrite(eu_gap_report, "docs/eu-density-gaps.csv", na = "NA")

classified <- copy(demo) %>% .[, band := euro_classify(value, n = 4,
  labels = c("Low", "Moderate", "High", "Highest"))]
save_figure(euro_map(classified, value = "band", layout = "square", labels = TRUE,
  palette = c("Low" = "#d8edf0", "Moderate" = "#8fc9ce", "High" = "#3296a1", "Highest" = "#145366"),
  title = "Four clear classes", legend_title = "Demo value band",
  subtitle = "Quantile intervals; tied observations always share a class"),
  "classes")
missing_demo <- copy(demo) %>% .[geo %chin% c("MT", "UA", "FI", "FR"), value := NA_real_]
save_figure(euro_map(missing_demo, layout = "hex", labels = TRUE, na_color = "#e5e7eb",
  title = "Missing observations stay visible", legend_title = "Demo index",
  subtitle = "Four deliberately missing values remain separate from zero"),
  "missing")

panel <- euro_demo("panel")
changes <- euro_change(panel, "2020", "2024")
save_figure(euro_map(changes, layout = "hex", labels = TRUE,
  palette = c("#326b9e", "#f4f3ef", "#c5553c"), limits = c(-15, 15),
  title = "Change between two years", legend_title = "Index-point change",
  subtitle = "2024 minus 2020; a fixed, symmetric colour range"), "change")
save_figure(euro_facets(panel[time %chin% c("2020", "2022", "2024")],
  layout = "hex", ncol = 3, title = "Compare years on one shared scale",
  caption = "Synthetic demonstration data; not official statistics",
  legend_title = "Demo index"), "facets", width = 12, height = 5)

bivariate <- euro_bivariate(demo, "value", "indicator_b")
save_figure(euro_map(bivariate, value = "bivariate", layout = "hex", labels = TRUE,
  palette = attr(bivariate, "eurocarto_palette"), title = "Two indicators in one map",
  subtitle = "Three classes on each axis; use the companion key",
  legend_title = "X class - Y class") + theme(legend.position = "none"), "bivariate")
save_figure(euro_bivariate_legend(bivariate, "Demo indicator A", "Demo indicator B"),
  "bivariate-key", width = 6, height = 4)

points <- euro_demo("points")
hex_bins <- euro_bin(points, value = "value", cellsize = 60000, fun = "sum")
square_bins <- euro_bin(points, value = "value", type = "square", cellsize = 60000, fun = "mean")
save_figure(euro_map(hex_bins, palette = "YlOrRd",
  title = "Point observations aggregated into geographic bins",
  subtitle = "60 km hexagons; synthetic observations around six European cities",
  caption = "Synthetic data and point locations; © EuroGeographics for the administrative boundaries", legend_title = "Sum in bin") +
  geom_sf(data = countries, fill = NA, colour = "#9aaab6", linewidth = 0.3),
  "point-hex")
save_figure(euro_map(square_bins, palette = "viridis",
  title = "Averages in square geographic bins",
  subtitle = "60 km squares; each point belongs to exactly one cell",
  caption = "Synthetic data and point locations; © EuroGeographics for the administrative boundaries", legend_title = "Mean in bin") +
  geom_sf(data = countries, fill = NA, colour = "#9aaab6", linewidth = 0.3),
  "point-square")

centres <- euro_join(countries, demo) %>%
  { suppressWarnings(sf::st_point_on_surface(.)) }
save_figure(euro_map(shapes = countries, value = NULL, title = "Add proportional symbols",
  subtitle = "A normal ggplot object can accept ordinary sf layers",
  caption = "Synthetic demonstration values") +
  geom_sf(data = centres, aes(size = value), colour = "#d96f38", alpha = 0.75) +
  scale_size_area(max_size = 12, name = "Demo index"), "symbols")
save_figure(euro_map(demo, layout = "hex", labels = TRUE, theme = "dark",
  title = "A dark theme for presentations", legend_title = "Demo index",
  subtitle = "Static output supports an explicit theme; interactive widgets also have a switch"),
  "dark")

grDevices::pdf(NULL)
base_map <- euro_map(demo, shapes = countries, backend = "base",
  title = "Base R graphics", legend_title = "Demo index")
grDevices::dev.off()
euro_save(base_map, "docs/figures/base.png", width = 10, height = 7, dpi = 140)

if (requireNamespace("leaflet", quietly = TRUE)) {
  widget <- euro_map(demo, layout = "hex", labels = TRUE, backend = "leaflet",
    title = "Interactive equal-size Europe", legend_title = "Demo index", theme = "auto")
  euro_save(widget, "docs/interactive/hex-map.html", width = 11, height = 7,
    selfcontained = TRUE)
  projected_widget <- euro_map(density, shapes = nuts, backend = "leaflet",
    projection = "laea", title = "Polish regional density", legend_title = "Residents per km²")
  euro_save(projected_widget, "docs/interactive/regions.html", width = 11, height = 7,
    selfcontained = TRUE)
  animation <- euro_animate(panel, layout = "hex", labels = TRUE,
    title = "Europe through time", legend_title = "Demo index", interval = 600,
    caption = "Synthetic demonstration data; not official statistics")
  euro_save(animation, "docs/interactive/timeline.html", width = 11, height = 7,
    selfcontained = TRUE)
}
if (requireNamespace("plotly", quietly = TRUE)) {
  widget <- euro_map(demo, shapes = countries, backend = "plotly", projection = "orthographic",
    title = "An interactive projected map", legend_title = "Demo index", theme = "auto")
  euro_save(widget, "docs/interactive/projected-plotly.html", width = 11, height = 7,
    selfcontained = TRUE)
}

data.table::fwrite(euro_coverage(countries), "docs/country-coverage.csv")
writeLines(capture.output(sessionInfo()), "docs/figure-session-info.txt")
cat("Tutorial illustrations and interactive examples generated.\n")
