# Data sources, rights, and interpretation

## Code and original examples

The original package code, abstract country-grid positions, synthetic demonstration
observations, tests, and original documentation use the MIT licence. Copyright
(c) 2026 Alek Rutkowski. `euro_demo()` values are invented teaching data, not
Eurostat estimates. The illustrative point locations are also synthetic.

## Eurostat GISCO boundaries

`euro_boundaries()` downloads geographic data from the European Commission's
Eurostat GISCO service. The source code licence does not grant rights to these
external data. No GISCO boundary dataset is bundled in the installed package.

The GISCO administrative-unit and statistical-unit pages, checked on 3 December
2026, specify non-commercial use under their standard download provisions,
require acknowledgment, and direct commercial users to EuroGeographics for
licensing. Consult the current terms for the intended use:

* [Administrative-unit terms](https://ec.europa.eu/eurostat/web/gisco/geodata/administrative-units)
* [Statistical-unit terms](https://ec.europa.eu/eurostat/web/gisco/geodata/statistical-units)
* [EuroGeographics](https://eurogeographics.org/)

The required English acknowledgment is:

> © EuroGeographics for the administrative boundaries

Maps made from GISCO layers retain this acknowledgment in their captions or
interactive attribution. The geographic tutorial illustrations are derived from
GISCO 2024 boundaries and carry that attribution. Treat these illustrations as
subject to the underlying data terms, separately from the MIT-licensed code.
Cropping, projection changes, and grid conversion do not remove source terms.

GISCO is the boundary source. It is not a guarantee of official border status,
positional accuracy at every scale, or complete regional coverage. The scale
is a generalisation level, not a promise of survey accuracy. A boundary year
and an observation year answer different questions and are kept separate.

## Eurostat statistical observations

`euro_data()` downloads observations from the Eurostat Statistics API. Attribute
the observations to Eurostat, identify the dataset, filters, observation years,
and retrieval date, and preserve relevant status flags. Eurostat's general
copyright policy applies, including its exceptions for third-party material,
some trade statistics, and data for countries outside the EU, EFTA, and official
acceding or candidate countries. Consult those exceptions before commercial
reuse, particularly for UK statistics:

* [Eurostat copyright and reuse policy](https://ec.europa.eu/eurostat/help/copyright-notice)
* [Statistics API documentation](https://ec.europa.eu/eurostat/web/user-guides/data-browser/api-data-access/api-detailed-guidelines/api-statistics)

Statistical reuse terms and GISCO boundary terms are distinct. A missing value
is not zero. A missing polygon does not establish that the corresponding
statistical unit or statistical observation is absent.

## Optional background tiles

Leaflet maps use no external background tiles by default. `tiles = TRUE` uses
OpenStreetMap tiles and needs a network connection. Retain the supplied
OpenStreetMap attribution and respect the service's usage policy. A saved HTML
file can contain its JavaScript and data while still depending on external
tiles if tiles were enabled.

* [OpenStreetMap copyright](https://www.openstreetmap.org/copyright)
* [OpenStreetMap tile usage policy](https://operations.osmfoundation.org/policies/tiles/)

## Country groups and regional coverage

The bundled country groups are a dated convenience snapshot as of 3 December
2026. They contain EU27, nine candidates, EFTA4, and the UK. Kosovo can be
selected separately as a potential candidate; this designation does not imply
a position on status. Political group membership is not refreshed silently.

* [EU enlargement and candidate countries](https://www.consilium.europa.eu/en/topics/eu-enlargement/)
* [EFTA](https://www.efta.int/about-efta/european-free-trade-association)
* [NUTS overview](https://ec.europa.eu/eurostat/web/nuts)
* [GISCO NUTS downloads](https://gisco-services.ec.europa.eu/distribution/v2/nuts/)
* [GISCO country downloads](https://gisco-services.ec.europa.eu/distribution/v2/countries/)

Availability is checked against the geometries actually downloaded. Non-EU
regional units are formally statistical regions. They must not be presented as
EU NUTS units merely because they share similar codes or hierarchical levels.
