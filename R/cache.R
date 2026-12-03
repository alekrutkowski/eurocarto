#' Locate the eurocarto download cache
#'
#' Raw GISCO GeoJSON and Eurostat JSON responses are cached by complete URL.
#' Set `options(eurocarto.cache_dir = "path")` to use a project-specific cache.
#' Cache entries are validated before use and before being stored. Downloads
#' are never attempted by a function called with `offline = TRUE`.
#'
#' @return The cache directory as one character string, created if necessary.
#' @examples
#' \dontrun{euro_cache_dir()}
#' @export
euro_cache_dir <- function() {
  out <- getOption("eurocarto.cache_dir", tools::R_user_dir("eurocarto", "cache"))
  stopifnot("eurocarto.cache_dir must be a nonempty character scalar" =
              is.character(out) && length(out) == 1L && !is.na(out) && nzchar(out))
  out <- path.expand(out)
  if (!dir.exists(out) && !dir.create(out, recursive = TRUE, showWarnings = FALSE))
    stop("Cannot create eurocarto cache directory: ", out, call. = FALSE)
  stopifnot("cache directory must exist" = dir.exists(out))
  out
}

#' Remove eurocarto's own cached downloads
#'
#' Only files matching eurocarto's versioned cache naming convention are
#' considered. Other files and subdirectories are left alone.
#'
#' @param dry_run If `TRUE`, report files without deleting them.
#' @return A `data.table` with `file`, `bytes` and `removed` columns.
#' @examples
#' \dontrun{euro_clear_cache(dry_run = TRUE)}
#' @export
euro_clear_cache <- function(dry_run = FALSE) {
  stopifnot("dry_run must be TRUE or FALSE" =
              is.logical(dry_run) && length(dry_run) == 1L && !is.na(dry_run))
  files <- list.files(euro_cache_dir(),
                      pattern = "^ec-v1-[0-9a-f]{16}\\.(geojson|json)$", full.names = TRUE)
  sizes <- if (length(files)) unname(file.info(files)$size) else numeric()
  removed <- if (dry_run) rep(FALSE, length(files)) else
    vapply(files, function(path) unlink(path) == 0L && !file.exists(path), logical(1))
  out <- data.table::data.table(file = files, bytes = sizes, removed = removed)
  stopifnot("cache report must have one row per selected file" = nrow(out) == length(files))
  out[]
}

.ec_cache_path <- function(url, extension) {
  file.path(euro_cache_dir(), paste0("ec-v1-",
    digest::digest(url, algo = "xxhash64", serialize = FALSE), ".", extension))
}

.ec_http_download <- function(url, path) {
  timeout <- getOption("eurocarto.timeout", 120)
  stopifnot("eurocarto.timeout must be a positive finite number" =
              is.numeric(timeout) && length(timeout) == 1L &&
              is.finite(timeout) && timeout > 0)
  httr2::request(url) %>%
    httr2::req_user_agent("eurocarto/0.1.0 (https://github.com/alekrutkowski/eurocarto)") %>%
    httr2::req_timeout(timeout) %>%
    httr2::req_retry(max_tries = 3L) %>%
    httr2::req_perform(path = path)
  invisible(path)
}

.ec_replace_file <- function(from, to) {
  # POSIX rename replaces atomically. Windows needs the previous file moved first.
  if (suppressWarnings(file.rename(from, to))) return(invisible(to))
  backup <- tempfile(pattern = ".ec-old-", tmpdir = dirname(to))
  old <- file.exists(to)
  if (old && !file.rename(to, backup))
    stop("Cannot replace cache entry: ", to, call. = FALSE)
  if (!file.rename(from, to)) {
    if (old) file.rename(backup, to)
    stop("Cannot store cache entry: ", to, call. = FALSE)
  }
  if (old) unlink(backup)
  invisible(to)
}

.ec_cached_read <- function(url, extension, reader, cache, offline, refresh) {
  flags <- list(cache = cache, offline = offline, refresh = refresh)
  stopifnot("cache, offline and refresh must each be TRUE or FALSE" =
              all(vapply(flags, function(x) is.logical(x) && length(x) == 1L &&
                           !is.na(x), logical(1))),
            "offline=TRUE requires cache=TRUE" = !offline || cache,
            "offline=TRUE cannot be combined with refresh=TRUE" = !offline || !refresh)
  path <- if (cache) .ec_cache_path(url, extension) else tempfile(fileext = paste0(".", extension))
  if (cache && file.exists(path) && !refresh) {
    out <- tryCatch(reader(path), error = function(e)
      stop("Cached response is invalid. Retry with refresh=TRUE. Details: ",
           conditionMessage(e), call. = FALSE))
    attr(out, "eurocarto_cached_at") <- as.character(file.info(path)$mtime)
    return(out)
  }
  if (offline)
    stop("No cached response is available for this request. Run once with offline=FALSE, ",
         "or use the exact previously cached options.", call. = FALSE)
  temporary <- tempfile(pattern = ".ec-download-", tmpdir = if (cache) dirname(path) else tempdir(),
                        fileext = paste0(".", extension))
  on.exit(unlink(temporary), add = TRUE)
  tryCatch(.ec_http_download(url, temporary), error = function(e)
    stop("Download failed: ", conditionMessage(e), "\nURL: ", url,
         "\nA previous cache entry, if present, was preserved.", call. = FALSE))
  out <- reader(temporary)
  stamp <- as.character(Sys.time())
  if (cache) .ec_replace_file(temporary, path)
  attr(out, "eurocarto_cached_at") <- stamp
  out
}
