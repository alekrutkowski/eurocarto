# Validation of eurocarto 0.1.0

Checked on **3 December 2026**. These are results from executing the package,
compiling its native code, obtaining real source data, and opening the generated
HTML files in a browser. The repository includes reproducible checks as well as
the rendered examples.

## Recorded results

| Check                              | Result                                                                  |
|------------------------------------|-------------------------------------------------------------------------|
| `R CMD build`                      | Source archive built, including the rendered vignette                    |
| `R CMD check --no-manual`           | **Status: OK**, with no errors, warnings, or notes                        |
| Offline R regression suite         | **505 passing expectations**, zero failures, errors, or warnings          |
| Opt-in live service suite          | **26 passing expectations**, zero failures, errors, or warnings           |
| Compiled native harness            | Passed ordinary, AddressSanitizer, and UndefinedBehaviorSanitizer runs    |
| Local Linux binary                 | Built, installed into a fresh library, and passed native smoke checks    |
| Browser examples                   | **4 HTML files passed**, with zero JavaScript errors or HTTP requests    |
| README recipes                     | **21 recipes**, with actual rendered maps and interactive examples       |

The full R suite contains 69 test blocks. Three live-service blocks are skipped
by default; the other 66 run offline. The live blocks were also run separately
with network testing explicitly enabled. Expectation counts are assertions,
not distinct user scenarios. Optional Leaflet and Plotly dependencies were
installed for the local validation.

The check used `--no-manual`, so it did not build the PDF reference manual. It
did check the help pages, documentation/code agreement, examples, compiled code,
tests, and the vignette, including rebuilding the vignette. This is a local
package check, not a CRAN submission or an executed GitHub Actions run.

Evidence:

* [R CMD check transcript](docs/validation/check.log)
* [Offline regression transcript](docs/validation/offline-tests.log)
* [Live service transcript](docs/live-tests.log) and [per-block results](docs/live-test-results.csv)
* [Browser check receipt](docs/browser-validation.json)
* [Figure-generation session information](docs/figure-session-info.txt)

## What the regression tests cover

The tests exercise country selection and aliases, explicit coverage reporting,
regional and national boundary schemas, small-island cropping, sparse and dense
JSON-stat decoding, observation flags, cache keys and offline replay, corrupted
cache recovery, identifier joins and duplicate protection, and input validation.
They also check projections, geometry validity, equal tile areas, stable layouts
under row reordering, one-to-one native assignments, point-bin accounting,
all-missing groups, classification, two-variable colour keys, period changes,
shared scales, HTML escaping, animation frame alignment, themes, and exports.

The C++ harness checks invalid input, deterministic assignment, uniqueness,
and non-increasing displacement after improvement passes. The sanitizer runs
found no address or undefined-behaviour errors in that harness. LeakSanitizer
was disabled locally because of the tracing environment; the hosted sanitizer
job uses its normal defaults. This is not a claim of exhaustive memory-safety
verification.

The local release exercise built a Linux binary from the source archive,
reinstalled that binary into a fresh R library, and checked both the curated
national grid and the compiled regional grid. It ran on Debian 13, x86-64,
with R 4.5.0. That temporary binary is not distributed as an Ubuntu release.

## Browser checks

`tools/browser-smoke.py` opens the actual exported files in Chromium, checks
them, then captures the README screenshots and animation GIF. The examples are:

* A labelled, equal-size country hexagon map in Leaflet.
* A projected Polish NUTS 3 density map in Leaflet.
* An orthographic country map in Plotly.
* A five-period country animation with a slider and play/pause controls.

Checks include OS light/dark theme tracking, the manual theme switch, transparent
and centred permanent labels in both themes, actual layers for Malta, Ukraine, the UK,
Liechtenstein and Georgia, and projected Plotly traces. Animation checks verify
that the selected time changes both country colours and tooltip content, play
advances the frame, and pause stops it. The four self-contained exports use no
background tiles and made no HTTP or HTTPS requests during these checks.

The browser engine version and timestamp are in the JSON receipt. Browser
screenshots are observations of the live widgets. They are not design mockups.

## Data verification and limits

The national GISCO 2024 download contains all 41 default countries: EU27, nine
candidates, EFTA4, and the UK. The bundled original national tile arrangement
also contains those 41, with Kosovo available separately.

The downloaded 2024 level-3 file has 1,345 geometries across 37 country codes,
including Kosovo. It has no level-3 geometry for Bosnia and Herzegovina,
Ukraine, Moldova, Georgia, or the UK. Bosnia and Herzegovina is present at
levels 1 and 2. Selecting historical UK 2021 level-3 boundaries returns 179
regions and explicitly records that source year. These counts describe the
downloaded files, not a promise of statistical observations for every region.

The real-data illustrations use Eurostat population density and GDP observations
for 2023 with GISCO 2024 geometry. In the illustrated EU density map, 21 displayed
boundary identifiers are absent from the returned statistical response and 18
have explicit missing observations. All 39 remain visible as missing. Their
IDs, names, flags, boundary year, query, and gap type are recorded in the
[gap report](docs/eu-density-gaps.csv). No automatic crosswalk, imputation, or
replacement with zero was applied. Data-service revisions can change this
snapshot on a later run.

The geographic extent is European by default. Overseas regions can therefore
fall outside the displayed map even when present in the source. Use
`extent = "full"` or an explicit bounding box when the broader extent is needed,
and inspect `euro_coverage()`.

Primary sources checked during development:

* [GISCO 2024 regional source](https://gisco-services.ec.europa.eu/distribution/v2/nuts/geojson/NUTS_RG_20M_2024_4326_LEVL_3.geojson)
* [GISCO 2021 regional source](https://gisco-services.ec.europa.eu/distribution/v2/nuts/geojson/NUTS_RG_20M_2021_4326_LEVL_3.geojson)
* [GISCO 2024 country source](https://gisco-services.ec.europa.eu/distribution/v2/countries/geojson/CNTR_RG_20M_2024_4326.geojson)
* [NUTS classification overview](https://ec.europa.eu/eurostat/web/nuts/overview)
* [Eurostat Statistics API](https://ec.europa.eu/eurostat/web/user-guides/data-browser/api-data-access/api-detailed-guidelines/api-statistics)
* [EU enlargement and candidates](https://www.consilium.europa.eu/en/topics/eu-enlargement/)
* [EFTA membership](https://www.efta.int/about-efta/european-free-trade-association)

The code is MIT-licensed. Downloaded boundaries and boundary-derived figures
retain the separate GISCO terms documented in [DATA-LICENSE.md](DATA-LICENSE.md).

## Performance and interpretation

Regional tile placement uses a registered C++17 routine without Rcpp. It makes
a deterministic greedy assignment and improves it through pair swaps. Work is
quadratic in the number of regions per improvement pass; auxiliary assignment
memory is linear. It does not allocate a full pairwise distance matrix.

An illustrative local run assigned 1,500 synthetic points in about 0.033 seconds
for the greedy stage plus five improvement passes. A complete `sf` hex-grid
layout of a 1,000-region rectangular fixture took about 0.63 seconds and retained
all regions with valid, non-overlapping tiles. These are machine-specific
observations, not a cross-package benchmark. Downloading, spatial preparation,
and drawing have different costs and are excluded from the native-only timing.

Regional cartograms preserve one cell per region and approximate placement.
They do not guarantee optimal displacement or preservation of every neighbour.
National tile positions are curated and work offline. Point bins aggregate
actual locations and have a different meaning from one-cell-per-region maps.

## Environment and hosted build status

The local runtime used R 4.5.0 on Debian 13 x86-64, GCC/G++ 14.2, sf 1.0-19,
GEOS 3.13.1, GDAL 3.10.3, PROJ 9.6.0, data.table 1.17.0, ggplot2 3.5.1,
testthat 3.2.3, Leaflet's R package 2.2.3, and Plotly's R package 4.12.1.

The repository includes check and release workflows for Windows, Linux, and
macOS on both x86-64 and ARM64. Those hosted workflows have **not** been executed
during this delivery. They will run after the repository is uploaded and the
appropriate event or version tag is pushed. All six release builds must pass
before publication. See [CONTRIBUTING.md](CONTRIBUTING.md) for reproduction,
native architecture checks, dependency requirements, and release procedure.

No remote GitHub repository or release was created as part of this source
delivery. The metadata points to the intended `alekrutkowski/eurocarto` repository.
