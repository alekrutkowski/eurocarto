# eurocarto

**Easy static and interactive maps of Europe, from countries to NUTS 3.**

Use one mapping interface with **ggplot2, base R, Leaflet, or Plotly**. Retrieve
official Eurostat statistics, select GISCO boundaries, choose a projection, and
draw a map. Switch to equal-size hexagons or squares when small countries need
the same visual space as large ones. Animate a time series in a browser with
no Shiny server.

**Author and maintainer:** Alek Rutkowski
([alek.rutkowski@gmail.com](mailto:alek.rutkowski@gmail.com)).  
**Repository:** [alekrutkowski/eurocarto](https://github.com/alekrutkowski/eurocarto)
(the intended repository for this initial source release).  
**Code licence:** MIT. Downloaded geographical data have separate terms.

![Europe as 41 equally sized hexagons, with legible country codes. Values are synthetic.](docs/figures/quickstart-hex.png)

```r
library(eurocarto)
euro_map(euro_demo(), layout = "hex", labels = TRUE)
```

This example works **offline**. `euro_demo()` supplies synthetic teaching data,
clearly marked as such. The national grid includes **41 countries**: EU27,
the nine EU candidates including Ukraine, EFTA4, and the UK. Kosovo is an
additional, optional selection.

## Contents

* [Install](#install)
* [Choose the right kind of map](#choose-the-right-kind-of-map)
* [Geographic coverage and boundary years](#geographic-coverage-and-boundary-years)
* [Illustrated cookbook](#illustrated-cookbook)
* [Performance and reproducibility](#performance-and-reproducibility)
* [Tests and native releases](#tests-and-native-releases)
* [Reference, attribution, and dependencies](#reference-attribution-and-dependencies)

## Install

### From the supplied source archive

Install the required R packages once, then install the downloaded source file:

```r
install.packages(c("sf", "data.table", "ggplot2", "httr2", "jsonlite",
                   "digest", "magrittr", "rlang"))
install.packages("eurocarto_0.1.0.tar.gz", repos = NULL, type = "source")
```

The package contains a small C++17 routine. Source installation therefore needs
a compiler: the Rtools version matching your R on Windows, or a C++ compiler
on Linux. If `sf` must also be built from source on Ubuntu, its usual system
dependencies can be installed with:

```sh
sudo apt-get install build-essential libgdal-dev libgeos-dev libproj-dev libudunits2-dev
```

On x86-64 Windows, `sf` and other dependencies are normally available as CRAN
binaries. Windows ARM64 uses the separate native R and dependency setup described
under [Tests and native releases](#tests-and-native-releases).
The included release workflow builds native package binaries for all
six operating-system/CPU combinations after this project is pushed to GitHub
and a version tag is created. See [Tests and native releases](#tests-and-native-releases).

### From GitHub, once the repository is uploaded

```r
install.packages("remotes")
remotes::install_github("alekrutkowski/eurocarto")
```

### Optional interactive backends

```r
install.packages(c("leaflet", "plotly", "htmlwidgets", "htmltools"))
```

Static maps do not require these packages. `euro_save()` uses Pandoc to make a
self-contained HTML file. RStudio and Quarto commonly supply it; otherwise use
`selfcontained = FALSE` and keep the generated companion directory with the HTML.

The examples below use:

```r
library(eurocarto)
library(data.table)
library(magrittr)
```

## Choose the right kind of map

| Goal                                      | Function or option                                      | What the geometry means                                  |
|-------------------------------------------|---------------------------------------------------------|----------------------------------------------------------|
| Show actual countries or regions          | `euro_map(..., layout = "geographic")`                  | Administrative boundaries in the chosen projection       |
| Give each country equal visual space      | `euro_map(..., layout = "hex")` or `"square"`           | One equal-size cell per country                          |
| Give each region equal visual space       | `euro_grid(regions, type = "hex")` or `"square"`        | One equal-size cell per region                           |
| Aggregate individual point records        | `euro_bin(points, cellsize = 60000)`                    | Regular geographic bins, here about 60 km wide           |
| Compare years side by side                | `euro_facets(panel, facet = "time")`                    | One shared geometry and colour scale across panels       |
| Play a time series in the browser         | `euro_animate(panel)`                                   | One geometry set, changing colours and tooltips          |
| Show differences between two periods      | `euro_change(panel, from, to)`                          | Absolute or percentage change, matched by region ID      |
| Show two indicators together              | `euro_bivariate()` and `euro_bivariate_legend()`        | Joint classes with a two-dimensional key                 |

**A tile cartogram and spatial binning answer different questions.** A country
tile remains one tile regardless of the country's area or population. A
geographic bin collects points that fall inside a particular location. Both
hexagons and squares are supported for both tasks.

| Backend       | Result                  | Main strengths                                             | Projection support                                      |
|---------------|-------------------------|------------------------------------------------------------|---------------------------------------------------------|
| ggplot2       | `ggplot`                | Publication graphics, extra layers, facets, PDF/SVG        | All suitable definitions supported by `sf`/PROJ         |
| base          | `eurocarto_base`        | Familiar R graphics; redraw and save                       | All suitable definitions supported by `sf`/PROJ         |
| Leaflet       | `leaflet` widget        | Zoom, pan, hover, optional tiles, browser time controls    | Built-ins plus validated Proj4Leaflet projections       |
| Plotly        | `plotly` widget         | Interactive projected vector maps and hover                | Coordinates transformed by `sf` before rendering        |

Interactive maps have a **light/dark switch** and follow the OS theme initially.
Static maps use `theme = "light"` or `"dark"`; `theme = "auto"` reads
`getOption("eurocarto.theme", "light")` because an image device has no browser
theme state. Tiles are disabled by default, so a simple interactive map does
not make background tile requests.

## Geographic coverage and boundary years

The package's default country registry is a snapshot dated **3 December 2026**,
checked against the [Council's candidate-country list](https://www.consilium.europa.eu/en/topics/eu-enlargement/)
and the [EFTA membership list](https://www.efta.int/about-efta/european-free-trade-association).
It uses Eurostat country codes: `EL` for Greece and `UK` for the United Kingdom.
National aliases `GR` and `GB` are normalised automatically. Use
`euro_countries()` to inspect names, codes and groups.

```r
euro_countries()
euro_countries(c("eu", "efta"))
euro_map(countries = c("UA", "MD", "GE", "UK"))
euro_grid(countries = c("all", "potential"))  # Adds Kosovo
```

Actual regional polygon availability is narrower than country availability:

| Countries                                               | National maps     | Regional polygons in GISCO NUTS 2024                     |
|---------------------------------------------------------|-------------------|----------------------------------------------------------|
| All 27 EU members                                       | Yes               | Available at levels 1, 2 and 3                           |
| Iceland, Liechtenstein, Norway, Switzerland             | Yes               | Comparable statistical regions available                 |
| Albania, Montenegro, North Macedonia, Serbia, Türkiye   | Yes               | Comparable statistical regions available                 |
| Bosnia and Herzegovina                                  | Yes               | 1 region at level 1, 3 at level 2; no level-3 polygons   |
| Georgia, Moldova, Ukraine                               | Yes               | Absent from the checked 2024 regional polygon files      |
| United Kingdom                                          | Yes               | Use explicitly selected historical 2021 polygons         |
| Kosovo, when selected                                   | Yes               | Available; not part of the default 41-country group      |

The checked GISCO 2024 NUTS-3 file has **1,345 polygon rows across 37 country
codes**. This count includes non-EU statistical regions and Kosovo. A
classification table listing Ukrainian regions does not mean that GISCO has
published their corresponding polygons. The package checks the actual file,
reports missing countries, and never substitutes a country polygon labelled as
a NUTS-3 region. The [GISCO file catalogue](https://gisco-services.ec.europa.eu/distribution/v2/nuts/nuts-2024-files.html)
and [NUTS overview](https://ec.europa.eu/eurostat/web/nuts) describe the source.

```r
regions <- euro_boundaries(level = 3, countries = c("PL", "UA"))
euro_coverage(regions)  # Ukraine is explicitly reported as unavailable regionally

# Mix vintages only after making that choice explicitly:
uk <- euro_boundaries(level = 3, countries = "UK", year = 2024, uk_year = 2021)
unique(uk$boundary_year)  # 2021
```

There are 179 UK NUTS-3 polygons in the checked 2021 file. These are historical
boundaries, with no claim that they are the latest UK ITL geography.

`year` selects the **boundary classification**. `time` in `euro_data()` selects
the **observation period**. They need not be the same number, but their region
codes must refer to compatible geography. No automatic harmonisation across
NUTS revisions is performed. NUTS 2027 takes effect on 1 January 2027; this
release defaults to the verified GISCO 2024 geometry distribution.

The default `extent = "europe"` crops to 25°W–47°E and 34°N–72°N. This deliberately
excludes distant territories. Use `extent = "full"` to retain all polygons or
provide `c(xmin, ymin, xmax, ymax)` in longitude/latitude. `euro_coverage()`
separates counts in the source file from currently displayed counts.

![National coverage including EU candidate countries, EFTA, and the UK.](docs/figures/coverage.png)

## Illustrated cookbook

Every illustration below was produced by the package. Synthetic data are used
for teaching, except the explicitly identified Eurostat density and GDP maps.
`tools/render-tutorials.R` reproduces the static map figures and the complete
HTML examples. The interactive illustrations are browser captures of those
HTML examples; their validation is described in [VALIDATION.md](VALIDATION.md).

### 1. Start with an equal-size country map

```r
d <- euro_demo()
euro_map(d, layout = "hex", labels = TRUE,
         title = "Europe, with room for every country", legend_title = "Demo index")
```

The opening illustration shows this map. Malta, Luxembourg and Liechtenstein
have the same visual space as Germany, France and Ukraine. The layout is
schematic: direction, adjacency and distance are approximate. Subsetting
countries retains their positions in the full national grid.

### 2. Change to square tiles

```r
euro_map(d, layout = "square", labels = TRUE,
         title = "One country, one square", legend_title = "Demo index")
```

![The same country values drawn with square tiles.](docs/figures/square.png)

Both national layouts are bundled and work without GISCO downloads. To adjust
spacing, create the layout once and pass it as `shapes`:

```r
tiles <- euro_grid(type = "hex", gap = 0.15)
euro_map(d, shapes = tiles, labels = TRUE)
```

### 3. Draw the geographic map

```r
countries <- euro_boundaries(year = 2024, resolution = "20")
euro_map(d, shapes = countries, title = "Geographic Europe",
         legend_title = "Demo index")
```

![A geographic choropleth using GISCO national boundaries.](docs/figures/geographic.png)

The first request downloads the GISCO file. Later requests reuse the validated
disk cache. Static maps default to the European Lambert azimuthal equal-area
projection, EPSG:3035. Automatic captions preserve the boundary acknowledgment.

For your own data, a table with two columns is enough:

```r
my_data <- data.table(geo = c("DE", "FR", "MT", "UA"), value = c(12, 18, 25, 16))
euro_map(my_data, countries = my_data$geo, layout = "hex", labels = TRUE)
```

### 4. Choose among 17 named projections or supply your own

```r
euro_projections()[, .(name, property, leaflet)]
euro_map(d, shapes = countries, projection = "albers")
euro_map(d, shapes = countries, projection = "orthographic")
euro_map(d, shapes = countries, projection = 3034)
```

![Six different projections of the same observations and boundaries.](docs/figures/projections.png)

The named set contains `laea`, `lcc`, `albers`, `mercator`, `wgs84`, `equalearth`,
`robinson`, `mollweide`, `naturalearth`, `orthographic`, `stereographic`,
`azimuthal`, `equidistant_conic`, `bonne`, `equirectangular`, `utm32`, and `utm35`.
For a custom definition:

```r
euro_map(d, shapes = countries,
  projection = "+proj=aea +lat_1=43 +lat_2=62 +lat_0=52 +lon_0=10 +datum=WGS84 +units=m")
```

Equal-area projections suit comparisons of geographic areas. Conformal
projections preserve local angles. UTM zones suit local work inside their
intended region, rather than a whole-continent comparison. Orthographic
views have a limited visible hemisphere. Crop the intended area before using
limited-domain projections. Reprojecting an abstract grid can distort the
equal-size cells, so `euro_map()` retains their drawing CRS.

### 5. Plot real Eurostat observations at NUTS 3

This example maps population density in Poland's 73 NUTS-3 regions. It downloads
2023 observations and uses 2024 boundaries.

```r
pl <- euro_boundaries(level = 3, countries = "PL", year = 2024, resolution = "10")
density <- euro_data("demo_r_d3dens",
  filters = list(unit = "PER_KM2", geoLevel = "nuts3"), time = 2023) %>%
  .[geo %chin% pl$geo]

euro_map(density, shapes = pl,
  breaks = c(0, 50, 100, 200, 500, 3000, 5000),
  title = "Population density in Poland", legend_title = "Residents per km²")
```

![Real Eurostat population density in Polish NUTS-3 regions.](docs/figures/nuts3-density.png)

`euro_data()` retains all dimensions and the observation `status` flags. A `p`
flag, for example, indicates a provisional observation in Eurostat's data.
Inspect the returned table and its metadata before publication:

```r
density[]
attr(density, "eurocarto_data")
```

The source is [Eurostat demo_r_d3dens](https://ec.europa.eu/eurostat/databrowser/view/demo_r_d3dens/default/table).
To retrieve only selected regions, use `geo` instead of `geoLevel`:

```r
euro_data("demo_r_d3dens",
  filters = list(unit = "PER_KM2", geo = c("PL911", "PL913")), time = 2023)
```

### 6. Reuse those regions as hexagons or squares

```r
pl_hex <- euro_grid(pl, type = "hex")
pl_square <- euro_grid(pl, type = "square")

euro_map(density, shapes = pl_hex,
  breaks = c(0, 50, 100, 200, 500, 3000, 5000),
  legend_title = "Residents per km²")
euro_map(density, shapes = pl_square,
  breaks = c(0, 50, 100, 200, 500, 3000, 5000),
  legend_title = "Residents per km²")
```

![Polish regional data represented by a hexagon cartogram.](docs/figures/nuts3-hex.png)

![The same regional data represented by a square cartogram.](docs/figures/nuts3-square.png)

Values do not influence cell placement. The native assignment is deterministic
for the same shapes and is stable when input rows are reordered. It uses
greedy assignment plus improving swaps, so it does not guarantee a global
optimum or preserve every geographical neighbour. Reuse `pl_hex` across years
to keep comparisons stable.

### 7. Map the EU at NUTS 3

```r
eu_regions <- euro_boundaries(level = 3, countries = "eu", resolution = "20")
eu_density <- euro_data("demo_r_d3dens",
  filters = list(unit = "PER_KM2", geoLevel = "nuts3"), time = 2023) %>%
  .[geo %chin% eu_regions$geo]

euro_map(eu_density, shapes = eu_regions, linewidth = 0.08,
  breaks = c(0, 20, 50, 100, 200, 500, 2000, 50000),
  legend_title = "Residents per km²")
```

![A pan-European NUTS-3 population-density map.](docs/figures/nuts3-europe.png)

For a continent-wide view, a generalised boundary file often gives better
responsiveness with little visible loss. Regional counts in a cropped map can
be smaller than classification totals because overseas areas are excluded.

In the illustrated snapshot, 21 displayed region IDs have no matching 2023
row and another 18 have an explicit missing observation. Those 39 regions
remain grey. This records the actual source gaps without assigning a cause or
treating them as zero; inspect [the gap list](docs/eu-density-gaps.csv) before
using this particular snapshot for analysis. Future source updates can change
availability.

### 8. Map GDP with a different palette and quantile classes

```r
gdp <- euro_data("nama_10r_3gdp",
  filters = list(unit = "EUR_HAB", geoLevel = "nuts3"), time = 2023) %>%
  .[geo %chin% pl$geo]

euro_map(gdp, shapes = pl, breaks = "quantile", palette = "YlOrRd",
         title = "GDP per resident", legend_title = "EUR per resident")
```

![Eurostat GDP per resident classified into quantiles.](docs/figures/nuts3-gdp.png)

Source: [Eurostat nama_10r_3gdp](https://doi.org/10.2908/NAMA_10R_3GDP).
This is GDP per resident at the specified unit, not household disposable
income. The package does not choose economic definitions on the user's behalf.

### 9. Use explicit classes or categorical data

```r
classified <- copy(d) %>%
  .[, band := euro_classify(value, n = 4,
       labels = c("Low", "Moderate", "High", "Highest"))]

euro_map(classified, value = "band", layout = "square", labels = TRUE,
  palette = c("Low" = "#d8edf0", "Moderate" = "#8fc9ce",
              "High" = "#3296a1", "Highest" = "#145366"))

euro_map(d, value = "category", layout = "hex", labels = TRUE,
  palette = c("Group A" = "#167d9a", "Group B" = "#dc9632", "Group C" = "#765f9a"))
```

![A country map using four named classes.](docs/figures/classes.png)

`euro_classify()` supports quantile, equal-width, pretty, and fixed breaks.
Tied values are kept together; duplicate quantile boundaries are collapsed.
The returned factor carries its actual `breaks` attribute. For custom fixed
classes, provide boundaries covering all finite values:

```r
euro_classify(c(5, 22, 65), method = "fixed",
              breaks = c(0, 20, 50, Inf), labels = c("Low", "Middle", "High"))
```

Palette names such as `"viridis"` refer to R's HCL palettes from
`grDevices::hcl.colors()`. They are not a claim to reproduce another package's
palette implementation exactly. Any valid vector of R colours is accepted.

### 10. Keep missing observations visible

```r
incomplete <- copy(d) %>%
  .[geo %chin% c("MT", "UA", "FI", "FR"), value := NA_real_]
euro_map(incomplete, layout = "hex", labels = TRUE, na_color = "#e5e7eb")
```

![Four deliberately missing observations displayed in grey.](docs/figures/missing.png)

Missing data are not interpreted as zero. Shape IDs without observations remain
on the map, and unmatched observations are reported. Set `missing = "error"`
when every ID must match. Use `missing = "ignore"` only for intentionally partial
data. Detailed join diagnostics are available after an explicit join:

```r
joined <- euro_join(countries, incomplete)
attr(joined, "eurocarto_join")
```

Duplicate IDs are an error. For Eurostat tables, filter every dimension that
would otherwise give several observations for one region. The package never
silently averages different years, sexes, units, or age groups.

### 11. Compare two years

```r
panel <- euro_demo("panel")
change <- euro_change(panel, from = "2020", to = "2024")
euro_map(change, layout = "hex", labels = TRUE,
  palette = c("#326b9e", "#f4f3ef", "#c5553c"), limits = c(-15, 15),
  legend_title = "Index-point change")

percentage_change <- euro_change(panel, "2020", "2024", relative = TRUE)
```

![An absolute change map using a symmetric diverging scale.](docs/figures/change.png)

Absolute change is `after - before`. Relative change is
`100 * (after / before - 1)`. A zero baseline yields `NA` with a warning for
relative changes. The union of regions is retained, and a missing endpoint
produces a missing change. The output contains `geo`, `before`, `after`, and
`value`, so it works directly with `euro_map()`.

### 12. Draw small multiples with one colour scale

```r
euro_facets(panel[time %chin% c("2020", "2022", "2024")],
  layout = "hex", facet = "time", ncol = 3, legend_title = "Demo index")
```

![Three years shown side by side with a shared legend.](docs/figures/facets.png)

Every panel contains every selected shape, including missing observations.
The colour scale is fitted across all panels. `facet` can also be a scenario,
indicator, demographic group, or any other column defining one observation per
region within a panel. A factor controls panel order explicitly.

### 13. Map two indicators together

```r
b <- euro_bivariate(d, "value", "indicator_b", n = 3)
euro_map(b, value = "bivariate", layout = "hex", labels = TRUE,
         palette = attr(b, "eurocarto_palette"))
euro_bivariate_legend(b, xlab = "Demo indicator A", ylab = "Demo indicator B")
```

![A bivariate map with a blended colour for each pair of classes.](docs/figures/bivariate.png)

![The two-dimensional key with actual interval boundaries.](docs/figures/bivariate-key.png)

Read this map with its two-dimensional key. Horizontal position in the key
represents the first indicator and vertical position the second. Missing either
indicator produces a missing map value. The original columns and geometries are
preserved, and the input table is not modified by reference.

### 14. Aggregate point observations into real geographic bins

```r
points <- euro_demo("points")  # Synthetic locations and measurements
hex_bins <- euro_bin(points, value = "value", type = "hex",
                     cellsize = 60000, fun = "sum")
euro_map(hex_bins, palette = "YlOrRd", legend_title = "Sum in bin")

square_bins <- euro_bin(points, value = "value", type = "square",
                        cellsize = 60000, fun = "mean")
euro_map(square_bins, legend_title = "Mean in bin")
```

![Synthetic point data aggregated into actual geographic hexagonal cells.](docs/figures/point-hex.png)

![The same point data summarised by square cells.](docs/figures/point-square.png)

The figures add national outlines for orientation. Bin size is specified in
metres in a projected CRS, defaulting to EPSG:3035. For a hexagon, this is the
distance between opposite edges. Each point is assigned
exactly once, including points lying on a shared edge. The output includes
`n`, `n_valid`, and `value`. Functions include sum, mean, median, minimum,
maximum, and count. `value = NULL` counts points; `drop_empty = FALSE` retains
empty cells. An all-missing measured bin stays missing. The bin lattice depends
on the point extent, so separate calls on changing locations can move the cells.
For comparable time slices, derive a grid from all locations once and aggregate
each slice into those cells explicitly with `sf`; `euro_bin()` currently does
not accept a precomputed grid.

### 15. Add layers and proportional symbols

The static return value is an ordinary ggplot object:

```r
library(ggplot2)
centres <- euro_join(countries, d) %>%
  { suppressWarnings(sf::st_point_on_surface(.)) }

euro_map(shapes = countries, value = NULL, title = "Proportional symbols") +
  geom_sf(data = centres, aes(size = value), colour = "#d96f38", alpha = 0.75) +
  scale_size_area(max_size = 12, name = "Demo index")
```

![A geographic map with size-scaled point symbols.](docs/figures/symbols.png)

`st_point_on_surface()` places a point inside each region, which is often more
useful for labels than a centroid outside a concave or multipart polygon.
You can add your own `sf` points, lines, or polygon overlays in the same way.

### 16. Make an interactive map

```r
m <- euro_map(d, layout = "hex", backend = "leaflet", labels = TRUE,
              title = "Interactive equal-size Europe", theme = "auto")
m
euro_save(m, "hex-map.html")

# A projected vector Leaflet map without background tiles:
euro_map(density, shapes = pl, backend = "leaflet", projection = "laea")

# Background tiles require Web Mercator and an internet connection:
euro_map(d, shapes = countries, backend = "leaflet", tiles = TRUE)
```

![An actual Leaflet widget with country tiles and a light/dark switch.](docs/figures/interactive.png)

Hover or click a region for its name, code, and value. Zoom and pan as usual.
The theme switch is keyboard accessible. To move through controls, use
<kbd>Tab</kbd>; press <kbd>Enter</kbd> or <kbd>Space</kbd> on a focused button.

The complete example is included in `docs/interactive/hex-map.html`.
`docs/interactive/regions.html` demonstrates the projected regional map.
Ordinary OpenStreetMap tiles cannot simply be placed beneath an arbitrary
projection, so incompatible tile/projection combinations produce an error.

### 17. Animate years with a slider and play/pause button

```r
timeline <- euro_animate(panel, layout = "hex", labels = TRUE,
  title = "Europe through time", interval = 600, theme = "auto")
timeline
euro_save(timeline, "timeline.html")
```

![Actual browser frames from the interactive time series.](docs/figures/timeline.gif)

The full interactive example is in `docs/interactive/timeline.html`. The slider
and buttons work without Shiny. Geometry is transmitted once; subsequent
frames update colours and tooltips. One colour domain is fitted across the
series, so the same colour has the same meaning in each frame. Missing
observations in any frame remain missing. `frame_order` sets a custom time
order; `loop = FALSE` stops playback at the last frame.

Keep the same boundary vintage for a comparable time series. The function
does not convert data across changing regional definitions. Up to 1,000
frames are allowed; aggregate excessively detailed time series before export.

### 18. Use Plotly for interactive projected maps

```r
p <- euro_map(d, shapes = countries, backend = "plotly",
              projection = "orthographic", title = "A projected European view")
p
euro_save(p, "projected-map.html")
```

![An actual Plotly widget showing a projected vector map.](docs/figures/plotly.png)

The file `docs/interactive/projected-plotly.html` is a complete example. Plotly
receives already projected vector coordinates. This supports projections beyond
Leaflet's browser projection set. The map is a projected two-dimensional
drawing, with hover and navigation, rather than a rotatable 3D globe.

### 19. Change theme or use base graphics

```r
euro_map(d, layout = "hex", labels = TRUE, theme = "dark")
options(eurocarto.theme = "dark")  # Static default for theme = "auto"
euro_map(d, shapes = countries, backend = "base")
options(eurocarto.theme = "light")
```

![A static dark-themed country tile map.](docs/figures/dark.png)

![The geographic map drawn through base R graphics.](docs/figures/base.png)

The base result can be retained, redrawn with `print()`, and passed to
`euro_save()`. Labels automatically switch between light and dark text for
readability against their fill.

### 20. Bring your own regional boundaries

Any polygon `sf` layer with a known CRS and unique region IDs can be used. This
is the path for regional geographies not distributed in the selected GISCO
file, including appropriate Ukrainian administrative boundaries from a source
you have verified and are entitled to use.

```r
custom <- sf::st_read("my-regions.gpkg", quiet = TRUE)
custom$geo <- as.character(custom$region_code)
custom$name <- custom$region_name
attr(custom, "eurocarto_attribution") <- "Your actual boundary source and required credit"

observations <- data.table(geo = custom$geo, value = seq_len(nrow(custom)))
euro_map(observations, shapes = custom, projection = "laea")
euro_map(observations, shapes = euro_grid(custom, "hex"))
```

The example's observations are deliberately synthetic. Use IDs that genuinely
match your statistical data. Rename or remove colliding non-key columns before
joining, and aggregate explicitly if your input contains several polygons or
observations per intended region.

### 21. Export and cache work for repeatable use

```r
p <- euro_map(d, layout = "hex", labels = TRUE)
euro_save(p, "europe.png", width = 10, height = 7, dpi = 300)
euro_save(p, "europe.pdf", width = 10, height = 7)
euro_save(p, "europe.svg", width = 10, height = 7)

options(eurocarto.cache_dir = "project-cache")
shapes <- euro_boundaries(countries = "eu", resolution = "20")
shapes_again <- euro_boundaries(countries = "eu", resolution = "20", offline = TRUE)
saveRDS(shapes, "boundaries-2024.rds")

euro_clear_cache(dry_run = TRUE)  # Inspect before removing cached responses
```

Offline mode requires an existing entry for the exact download request.
Geographic subsets and projections can reuse the same underlying source file;
different statistical filters create separate query entries. Cache keys are
canonical, so reordering equivalent filters does not create a new query.
`refresh = TRUE` requests revised data and replaces a previous entry only after
a successful, validated download. The cache has no automatic expiry.

HTML export supports `selfcontained = TRUE` or a companion asset directory.
External map tiles remain external in both cases. An interactive widget cannot
be saved as a static PNG simply by changing the filename; choose a static
backend for that output.

## Performance and reproducibility

Most spatial work runs in the compiled GDAL, GEOS, PROJ and S2 libraries used by
`sf`. Tabular operations use `data.table`; the regional grid assignment uses
an original C++17 routine with no Rcpp dependency. Its working memory is linear
in the number of regions, and its assignment work is quadratic per improvement
pass: O(n) auxiliary memory and O((iterations + 1) × n²) work in the native
routine. Geometry preparation also has a cost, so a native-kernel
timing is not an end-to-end rendering benchmark.

For responsive work:

1. Select the required countries and statistical dimensions early.
2. Use `resolution = "60"` or `"20"` for overview maps; reserve `"10"`, `"03"`,
   and `"01"` for closer inspection. These codes mean generalisation scales of
   1:60 million through 1:1 million.
3. Keep the returned `sf` object and reuse it across variables and years.
4. Compute a regional grid once; reuse it for facets and animation.
5. Use `limits` or explicit breaks to keep independent maps comparable.
6. Preserve dataset codes, filters, download dates, boundary years and flags.

The package does not secretly parallelise a large number of public API requests.
It makes filtered requests with timeouts and retries. The default JSON-stat
decoding limit is five million cells; change `options(eurocarto.max_cells = ...)`
deliberately for larger extractions. Point grids are guarded against more than
250,000 candidate cells. These guards give an actionable error before an
accidental request consumes excessive memory.

## Tests and native releases

The package includes offline regression tests for identifier handling, input
validation, geometry preservation, small-island cropping, sparse and dense
JSON-stat decoding, flags and missing values, cache failure recovery,
projection transforms, equal-area grid cells, row-order stability, native
assignment, point accounting, shared colour scales, HTML escaping, animation
frame alignment, themes, and file export. Browser checks additionally exercise
real map interaction; see [VALIDATION.md](VALIDATION.md) for the recorded results.

```r
install.packages(c("testthat", "withr", "pkgload", "roxygen2", "covr"))
testthat::test_local()
covr::package_coverage()

# Optional real-service tests, separate from the offline suite:
withr::with_envvar(c(NOT_CRAN = "true", EUROCARTO_NETWORK_TESTS = "true"),
                  testthat::test_local(filter = "live"))
```

```sh
R CMD build .
R CMD check --as-cran eurocarto_0.1.0.tar.gz
```

`.github/workflows/check.yaml` checks the package on the supported runner
matrix. `.github/workflows/release.yaml` builds, reinstalls and smoke-tests
native archives before attaching them to a GitHub Release when a matching
`v0.1.0`-style tag is pushed:

| Operating system     | x86-64 runner     | ARM64 runner           | Native package form     |
|----------------------|-------------------|------------------------|-------------------------|
| Windows              | windows-2025      | windows-11-arm         | `.zip`                  |
| Linux                | ubuntu-24.04      | ubuntu-24.04-arm       | `.tar.gz`               |
| macOS                | macos-15-intel    | macos-15               | `.tgz`                  |

Each release artifact records its R version, architecture, operating system,
dependency versions, spatial-library versions, and a checksum. The workflows
assert native architecture so an emulated x86 build cannot be labelled ARM64.
All six builds must succeed before the publishing job runs. Release publication
occurs in GitHub Actions after you push the tag; this source delivery does not
create a remote repository or publish a release.

Linux binaries target **Ubuntu 24.04 and compatible system-library ABIs**. They
are not universal binaries for every distribution. A package binary does not
bundle all R dependencies. Install the matching dependencies and choose an
artifact compatible with your operating system, CPU and R version. Windows
ARM64 also requires a compatible native ARM64 R installation and ARM64
dependencies. Building from source needs ARM64 Rtools; installing a compatible
binary does not. Current Windows ARM64 R builds are community maintained, as
explained by the [R Windows ARM64 project](https://contributor.r-project.org/windows-arm64/).
The workflow runs its installation checks on a native ARM64 runner.

See [CONTRIBUTING.md](CONTRIBUTING.md) for source development, documentation,
testing and release instructions.

## Reference, attribution, and dependencies

| Function                        | Purpose                                                 |
|---------------------------------|---------------------------------------------------------|
| `euro_map()`                    | Draw a static or interactive map                        |
| `euro_facets()`                 | Draw small multiples with a shared scale                |
| `euro_animate()`                | Build a browser time series                             |
| `euro_save()`                   | Save graphics or an HTML widget                         |
| `euro_boundaries()`             | Download, select and project GISCO polygons             |
| `euro_coverage()`               | Inspect source and displayed coverage                   |
| `euro_countries()`              | Inspect country codes, names and groups                 |
| `euro_data()`                   | Retrieve filtered Eurostat observations and flags       |
| `euro_join()`                   | Match data to shapes safely by ID                       |
| `euro_grid()`                   | Create equal-size country or regional tiles             |
| `euro_bin()`                    | Aggregate actual points into geographic cells           |
| `euro_projections()`            | List named projections and their properties             |
| `euro_crs()`                    | Resolve a name, EPSG number, PROJ or WKT                |
| `euro_project()`                | Transform an existing spatial object                    |
| `euro_classify()`               | Create transparent classes with recorded breaks         |
| `euro_bivariate()`              | Create classes and colours for two indicators           |
| `euro_bivariate_legend()`       | Draw the companion two-dimensional key                  |
| `euro_change()`                 | Calculate absolute or percentage changes                |
| `euro_demo()`                   | Get reproducible synthetic observations or points       |
| `euro_cache_dir()`              | Locate or create the download cache                     |
| `euro_clear_cache()`            | Inspect or remove the package's cached responses        |

The return values use familiar R classes: `sf`, `data.table`, `ggplot` and
`htmlwidget`. No proprietary account or API key is required.

### Data terms

**© EuroGeographics for the administrative boundaries.** Eurostat supplies the
statistical observations. GISCO supplies the geographical boundaries.

The code is MIT-licensed. GISCO's current standard download provisions include
non-commercial-use conditions and required source acknowledgment; commercial
boundary use needs appropriate rights from the provider. See
[DATA-LICENSE.md](DATA-LICENSE.md), the
[administrative-unit terms](https://ec.europa.eu/eurostat/web/gisco/geodata/administrative-units),
the [statistical-unit terms](https://ec.europa.eu/eurostat/web/gisco/geodata/statistical-units),
and [Eurostat's general statistical reuse policy](https://ec.europa.eu/eurostat/help/copyright-notice).
The original abstract national grid and synthetic examples are covered by the
code licence. Boundary-derived figures retain their source terms.

### Software acknowledgments

The package depends on the work of the maintainers and contributors of
[R](https://www.r-project.org/) (including `stats`, `utils`, `tools`, `graphics`
and `grDevices`), [sf](https://r-spatial.github.io/sf/),
[data.table](https://rdatatable.gitlab.io/data.table/),
[magrittr](https://magrittr.tidyverse.org/),
[ggplot2](https://ggplot2.tidyverse.org/), [rlang](https://rlang.r-lib.org/),
[httr2](https://httr2.r-lib.org/),
[jsonlite](https://jeroen.r-universe.dev/jsonlite), and
[digest](https://eddelbuettel.github.io/digest/).

Optional features and development use
[leaflet](https://rstudio.github.io/leaflet/), [plotly](https://plotly.com/r/),
[htmlwidgets](https://www.htmlwidgets.org/),
[htmltools](https://rstudio.github.io/htmltools/),
[testthat](https://testthat.r-lib.org/), [withr](https://withr.r-lib.org/),
[covr](https://covr.r-lib.org/), [knitr](https://yihui.org/knitr/),
[rmarkdown](https://rmarkdown.rstudio.com/),
[roxygen2](https://roxygen2.r-lib.org/), [pkgload](https://pkgload.r-lib.org/),
[remotes](https://remotes.r-lib.org/), and [Playwright](https://playwright.dev/).
Documentation rendering and browser captures also use [Pandoc](https://pandoc.org/),
[Python](https://www.python.org/), and [Pillow](https://python-pillow.org/).
Package checks and release automation use [rcmdcheck](https://github.com/r-lib/rcmdcheck)
and [r-lib Actions](https://github.com/r-lib/actions).
The R widgets use Leaflet, Proj4Leaflet, Proj4js and Plotly.js; `sf` uses GDAL,
GEOS, PROJ and S2. Optional tiles are from OpenStreetMap contributors. Their
licences remain applicable. [ACKNOWLEDGMENTS.md](ACKNOWLEDGMENTS.md) lists the
roles and upstream links, including release tooling.
