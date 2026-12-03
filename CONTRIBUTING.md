# Developing eurocarto

## Set up a checkout

Use a supported R installation and a C++17 compiler. On Windows, install the
Rtools version and CPU architecture matching R. The `sf` dependency also needs
its spatial system libraries when built from source; see [README.md](README.md).

From the repository root:

```r
install.packages("remotes")
remotes::install_deps(dependencies = TRUE)
install.packages(c("pkgload", "roxygen2", "rcmdcheck"))
pkgload::load_all()
```

`load_all()` compiles and loads the package's native code. Run it again after
editing R or C++ files. The package uses registered native symbols and does not
depend on Rcpp.

## Make and verify a change

Keep the public API consistent with the examples. Prefer functional R code,
explicit data.table joins, namespace-qualified dependencies, and clear input
and output checks. Do not silently drop regions, merge different observation
units, or replace missing data with zero. Tile layouts must remain independent
of observation values and stable under row reordering.

Edit roxygen comments in `R/`, then regenerate `man/` and `NAMESPACE`:

```r
roxygen2::roxygenise()
testthat::test_local()
rcmdcheck::rcmdcheck(args = c("--no-manual", "--as-cran"),
                   check_dir = "../eurocarto-check", error_on = "warning")
```

The regression suite uses offline fixtures. Add a focused regression test for
behavioural fixes, including failure cases where useful. Keep network-dependent
examples separate from these tests. Optional backend tests need the backend's
packages installed. `covr::package_coverage()` provides an additional coverage
report; a percentage alone does not establish correctness.

The standalone C++ test checks deterministic one-to-one assignment, invalid
inputs and non-increasing displacement after improvement passes:

```sh
c++ -std=c++17 -O2 tools/test-native.cpp -o ../eurocarto-native
../eurocarto-native
```

GitHub Actions also runs this harness with address and undefined-behaviour
sanitizers and checks the R package on all six OS/CPU combinations listed in the
README. A native timing excludes spatial preparation, downloading and drawing;
report those costs separately when making performance claims.

## Update examples and documentation

After installing the current package and optional interactive backends, run:

```sh
Rscript tools/render-tutorials.R
```

This retrieves the documented Eurostat/GISCO examples, refreshes the static map
illustrations and creates HTML widgets under `docs/`. It requires an internet
connection on a first run and Pandoc for self-contained HTML. The project-local
`_cache/` is excluded from source builds. Inspect the figures, verify their
captions, and check browser examples with both themes, keyboard controls, zoom,
tooltips and time playback. Browser screenshots and GIFs are separate captures
of the generated widgets; they are not produced by the R script itself.

The included browser script checks the exported files and refreshes the browser
screenshots and animation GIF. Its dependencies are only needed for development:

```sh
python -m pip install playwright pillow
python -m playwright install chromium
python tools/browser-smoke.py
```

It checks rendering, OS theme changes, manual theme changes, labels, country
layers, time selection, tooltips, playback, and pause. It also checks that the
self-contained examples make no HTTP requests and have no JavaScript errors.
Results are written to `docs/browser-validation.json`.

Keep example values clearly identified as synthetic or official. Preserve
source dates, boundary vintages, required attributions and external data terms
from [DATA-LICENSE.md](DATA-LICENSE.md). The MIT licence covers package code and
the original national tile arrangement; it does not replace geodata licences.

## Create a release

Update `Version` in `DESCRIPTION`, regenerate documentation, run the checks,
inspect the tutorials and commit the resulting source. The intended repository
is [alekrutkowski/eurocarto](https://github.com/alekrutkowski/eurocarto).

A pushed version tag starts `.github/workflows/release.yaml`. For version 0.1.0:

```sh
git tag -a v0.1.0 -m "eurocarto 0.1.0"
git push origin v0.1.0
```

The tag must exactly match `v` plus the package version. The workflow can also
be dispatched manually with an existing tag. Each of six native runners checks
the package, builds a binary with `R CMD INSTALL --build`, reinstalls the actual
archive, and tests both the offline country layout and native regional layout.
Release dependency caching is disabled, and native-architecture assertions
prevent an x86-64 installation from being labelled ARM64.

All six builds must succeed before the publishing job creates or updates the
GitHub Release. It attaches the source archive, native binaries, a JSON build
manifest for each platform and `SHA256SUMS`. The publish job needs the normal
repository `GITHUB_TOKEN` with contents-write permission; no personal access
token is hard-coded. Failed checks stop publication.

Choose an archive matching the user's R version, operating system and CPU.
Linux release archives target Ubuntu 24.04 and its system-library ABI; they do
not work on every Linux distribution. Dependencies are not bundled. Windows
ARM64 relies on the community-maintained native R and matching dependencies
described by the [R Windows ARM64 project](https://contributor.r-project.org/windows-arm64/).
Source installation is the fallback when a compatible binary is unavailable.

Runner availability and R toolchains can change. Before changing the matrix,
check the [GitHub runner reference](https://docs.github.com/en/actions/reference/runners/github-hosted-runners)
and [r-lib Actions documentation](https://github.com/r-lib/actions). Keep
explicit architecture assertions and the all-builds publication gate.
