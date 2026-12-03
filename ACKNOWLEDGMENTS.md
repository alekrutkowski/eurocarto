# Acknowledgments and dependencies

`eurocarto` is authored and maintained by **Alek Rutkowski**
(alek.rutkowski@gmail.com). It builds on the work of the R community and the
maintainers and contributors of the following projects. Their software remains
under its own licence; the package does not claim authorship of their code.

| Dependency                                                        | How eurocarto uses it                                  |
|-------------------------------------------------------------------|-------------------------------------------------------|
| [R](https://www.r-project.org/)                                    | Runtime, base graphics, statistics, colours, utilities |
| [sf](https://r-spatial.github.io/sf/)                               | Spatial objects, projections, geometry operations      |
| [data.table](https://rdatatable.gitlab.io/data.table/)              | Efficient tabular data and grouped calculations        |
| [magrittr](https://magrittr.tidyverse.org/)                         | Functional pipelines                                  |
| [ggplot2](https://ggplot2.tidyverse.org/)                           | Static maps, facets, and bivariate keys                |
| [rlang](https://rlang.r-lib.org/)                                  | Safe references to data columns in plotting            |
| [httr2](https://httr2.r-lib.org/)                                  | HTTP requests, validation, retries, and downloads      |
| [jsonlite](https://jeroen.r-universe.dev/jsonlite)                  | Eurostat JSON-stat decoding                            |
| [digest](https://eddelbuettel.github.io/digest/)                    | Deterministic cache keys                               |
| [leaflet](https://rstudio.github.io/leaflet/)                      | Optional interactive maps and animation               |
| [plotly](https://plotly.com/r/)                                   | Optional interactive projected vector maps             |
| [htmlwidgets](https://www.htmlwidgets.org/)                       | Interactive widget rendering and HTML export          |
| [htmltools](https://rstudio.github.io/htmltools/)                  | Safe HTML content and interactive dependencies         |
| [testthat](https://testthat.r-lib.org/)                            | Offline unit and regression tests                     |
| [withr](https://withr.r-lib.org/)                                  | Isolated test settings and temporary resources         |
| [covr](https://covr.r-lib.org/)                                    | Optional test-coverage analysis                        |
| [knitr](https://yihui.org/knitr/)                                  | Reproducible tutorials and vignettes                    |
| [rmarkdown](https://rmarkdown.rstudio.com/)                        | Building HTML vignettes                                |

Developer-only tools include [roxygen2](https://roxygen2.r-lib.org/) for help
files, [pkgload](https://pkgload.r-lib.org/) for source development,
[remotes](https://remotes.r-lib.org/) as an optional installation helper, and
[Playwright](https://playwright.dev/) for browser smoke tests. They are not
required to draw static maps with an installed package. The tutorial renderer
uses the `grid` package distributed with R.

Through `sf`, the package uses [GDAL](https://gdal.org/),
[GEOS](https://libgeos.org/), [PROJ](https://proj.org/), and the S2 geometry
library. Through the R widgets it uses [Leaflet](https://leafletjs.com/),
[Proj4Leaflet](https://github.com/kartena/Proj4Leaflet),
[Proj4js](https://github.com/proj4js/proj4js), and
[Plotly.js](https://plotly.com/javascript/), together with their transitive
dependencies. Background tiles, when requested, come from
[OpenStreetMap contributors](https://www.openstreetmap.org/copyright).

The C++ grid assignment routine and the small widget controls in this package
are original implementations. Grid assignment uses a documented greedy and
local-swap heuristic and is not presented as an implementation of another
package's globally optimal algorithm.

Data and boundaries are supplied by [Eurostat](https://ec.europa.eu/eurostat/),
[GISCO](https://ec.europa.eu/eurostat/web/gisco/), and their data partners.
**© EuroGeographics for the administrative boundaries.** See
[DATA-LICENSE.md](DATA-LICENSE.md) for the applicable terms and the distinction
between original synthetic demo data and official observations.

Continuous integration uses [GitHub Actions](https://docs.github.com/actions),
[r-lib/actions](https://github.com/r-lib/actions), and the R toolchains maintained
by [R Core](https://www.r-project.org/contributors.html), including Rtools on
Windows. Release workflows record the actual R version and platform so users
can select a compatible compiled artifact.
