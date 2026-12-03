#' Named projections for European maps
#'
#' A compact catalogue of useful projections. Every definition is passed to
#' PROJ through sf; custom EPSG codes, WKT and PROJ strings are also accepted
#' by [euro_crs()]. Equal-area projections are useful for thematic maps;
#' conformal projections preserve local angles. No projection preserves all
#' distances, areas and angles at once.
#'
#' @return A data.table with columns `name`, `description`, `property`,
#'   `definition` and `leaflet`. `leaflet` identifies definitions suitable for
#'   Proj4Leaflet; the rendering backend may impose further restrictions.
#' @examples
#' euro_projections()
#' euro_crs("laea")
#' euro_crs(3035)
#' @export
euro_projections <- function() {
  out <- data.table::data.table(
    name = c("laea", "lcc", "albers", "mercator", "wgs84", "equalearth",
             "robinson", "mollweide", "naturalearth", "orthographic",
             "stereographic", "azimuthal", "equidistant_conic", "bonne",
             "equirectangular", "utm32", "utm35"),
    description = c("ETRS89 / LAEA Europe (EPSG:3035)",
      "ETRS89 / Lambert conformal conic Europe (EPSG:3034)",
      "Albers equal-area conic, centred on Europe",
      "WGS 84 / Pseudo-Mercator (EPSG:3857)", "Longitude and latitude (EPSG:4326)",
      "Equal Earth, central meridian 15 degrees east",
      "Robinson, central meridian 15 degrees east",
      "Mollweide, central meridian 15 degrees east",
      "Natural Earth, central meridian 15 degrees east",
      "Orthographic globe view, centred on Europe",
      "Oblique stereographic, centred on Europe",
      "Azimuthal equidistant, centred on Europe",
      "Equidistant conic, European standard parallels",
      "Bonne equal-area, European standard parallel",
      "Equirectangular, standard parallel 50 degrees north",
      "ETRS89 / UTM zone 32N (EPSG:25832)",
      "ETRS89 / UTM zone 35N (EPSG:25835)"),
    property = c("equal-area", "conformal", "equal-area", "web display",
      "geographic", "equal-area", "compromise", "equal-area", "compromise",
      "perspective", "conformal", "distance from centre", "selected distances",
      "equal-area", "selected distances", "local conformal", "local conformal"),
    definition = c("EPSG:3035", "EPSG:3034",
      "+proj=aea +lat_1=43 +lat_2=62 +lat_0=52 +lon_0=10 +datum=WGS84 +units=m +no_defs",
      "EPSG:3857", "EPSG:4326",
      "+proj=eqearth +lon_0=15 +datum=WGS84 +units=m +no_defs",
      "+proj=robin +lon_0=15 +datum=WGS84 +units=m +no_defs",
      "+proj=moll +lon_0=15 +datum=WGS84 +units=m +no_defs",
      "+proj=natearth +lon_0=15 +datum=WGS84 +units=m +no_defs",
      "+proj=ortho +lat_0=52 +lon_0=15 +datum=WGS84 +units=m +no_defs",
      "+proj=stere +lat_0=52 +lon_0=15 +k=1 +datum=WGS84 +units=m +no_defs",
      "+proj=aeqd +lat_0=52 +lon_0=15 +datum=WGS84 +units=m +no_defs",
      "+proj=eqdc +lat_1=43 +lat_2=62 +lat_0=52 +lon_0=15 +datum=WGS84 +units=m +no_defs",
      "+proj=bonne +lat_1=50 +lon_0=15 +datum=WGS84 +units=m +no_defs",
      "+proj=eqc +lat_ts=50 +lon_0=15 +datum=WGS84 +units=m +no_defs",
      "EPSG:25832", "EPSG:25835"),
    leaflet = c(TRUE, TRUE, TRUE, TRUE, TRUE, FALSE, FALSE, TRUE, FALSE,
                FALSE, TRUE, TRUE, TRUE, FALSE, TRUE, TRUE, TRUE)
  )
  stopifnot("projection names must be unique" = !anyDuplicated(out$name),
            "projection catalogue must contain complete definitions" =
              nrow(out) >= 12L && all(nzchar(out$definition)))
  out
}

#' Resolve a projection name, EPSG code or custom definition
#'
#' @param projection A name from [euro_projections()], a positive EPSG integer,
#'   a PROJ or WKT string, or an sf `crs` object.
#' @return A valid sf `crs` object.
#' @examples
#' euro_crs("albers")
#' euro_crs("EPSG:3035")
#' @export
euro_crs <- function(projection = "laea") {
  stopifnot("projection must be one CRS, name, EPSG code, or definition" =
    inherits(projection, "crs") ||
      (length(projection) == 1L && !is.na(projection) &&
       (is.character(projection) || (is.numeric(projection) &&
          is.finite(projection) && projection > 0 && projection == floor(projection)))))
  if (is.character(projection)) {
    catalogue <- euro_projections()
    alias <- match(tolower(projection), catalogue$name)
    if (!is.na(alias)) projection <- catalogue$definition[[alias]]
    if (grepl("^[0-9]+$", projection)) projection <- as.numeric(projection)
  }
  out <- tryCatch(sf::st_crs(projection), error = function(e)
    stop("Cannot resolve projection: ", conditionMessage(e), call. = FALSE))
  stopifnot("projection must resolve to a known coordinate reference system" =
              inherits(out, "crs") && !is.na(out))
  out
}

#' Transform map geometries to a different projection
#'
#' @param shapes An sf or sfc object with a known CRS and nonempty geometries.
#' @param projection A value accepted by [euro_crs()].
#' @return The same sf or sfc structure, transformed to the requested CRS.
#' @details A regional grid cartogram already uses a synthetic layout. Changing
#'   its projection can change tile appearance; this does not restore geography.
#'   Orthographic and other limited-domain projections can fail for features on
#'   the far side of the globe. Crop to the intended map extent first.
#' @examples
#' euro_project(euro_grid(), "lcc")
#' @export
euro_project <- function(shapes, projection = "laea") {
  stopifnot("shapes must be an sf or sfc object" =
              inherits(shapes, "sf") || inherits(shapes, "sfc"),
            "shapes must have a known CRS" = !is.na(sf::st_crs(shapes)),
            "shapes must not contain empty geometries" =
              !any(sf::st_is_empty(shapes)))
  out <- sf::st_transform(shapes, euro_crs(projection))
  stopifnot("projection must preserve the number of geometries" =
              length(sf::st_geometry(out)) == length(sf::st_geometry(shapes)),
            "projection produced empty or non-finite geometries; crop first" =
              !any(sf::st_is_empty(out)) && all(is.finite(sf::st_bbox(out))))
  out
}
