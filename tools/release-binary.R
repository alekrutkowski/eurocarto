# Build a platform-specific binary, then install and smoke-test the archive.
# Called by .github/workflows/release.yaml; never run it to publish directly.
local({
  package_root <- normalizePath(".", winslash = "/", mustWork = TRUE)
  description <- read.dcf(file.path(package_root, "DESCRIPTION"))
  package <- description[1L, "Package"]
  version <- description[1L, "Version"]
  expected <- Sys.getenv("EXPECTED_ARCH")
  target <- Sys.getenv("TARGET_LABEL")
  tag <- Sys.getenv("RELEASE_TAG")
  stopifnot("release tag must match DESCRIPTION" = identical(tag, paste0("v", version)),
    "target label must be a safe filename component" = grepl("^[a-zA-Z0-9._-]+$", target),
    "requested architecture must be supported" = expected %in% c("x86_64", "arm64"),
    "R must run natively on the requested architecture" = grepl(
      if (expected == "arm64") "aarch64|arm64" else "x86_64|x64", R.version$arch))

  destination <- file.path(package_root, "dist")
  dir.create(destination, recursive = TRUE, showWarnings = FALSE)
  build_dir <- tempfile("eurocarto-build-")
  dir.create(build_dir)
  original <- setwd(build_dir)
  on.exit({ setwd(original); unlink(build_dir, recursive = TRUE) }, add = TRUE)
  executable <- file.path(R.home("bin"), if (.Platform$OS.type == "windows") "R.exe" else "R")
  rscript <- file.path(R.home("bin"), if (.Platform$OS.type == "windows") "Rscript.exe" else "Rscript")
  run <- function(args) {
    result <- system2(executable, args)
    stopifnot("R build/install command must succeed" = identical(result, 0L))
    invisible(result)
  }
  run(c("CMD", "build", shQuote(package_root), "--no-build-vignettes", "--no-manual"))
  source_archive <- file.path(build_dir, paste0(package, "_", version, ".tar.gz"))
  stopifnot("source archive must exist" = file.exists(source_archive))
  before <- list.files(build_dir, full.names = TRUE)
  build_lib <- file.path(build_dir, "build-library")
  dir.create(build_lib)
  run(c("CMD", "INSTALL", "--build", "--preclean", "-l", shQuote(build_lib), shQuote(source_archive)))
  after <- list.files(build_dir, full.names = TRUE)
  binaries <- setdiff(after, before)
  binaries <- binaries[grepl("\\.(zip|tgz|tar\\.gz)$", binaries)]
  stopifnot("exactly one native binary archive must be produced" = length(binaries) == 1L)

  smoke_lib <- file.path(build_dir, "smoke-library")
  dir.create(smoke_lib)
  if (.Platform$OS.type == "windows" || identical(Sys.info()[["sysname"]], "Darwin")) {
    utils::install.packages(binaries[[1L]], lib = smoke_lib, repos = NULL, type = "binary")
  } else {
    run(c("CMD", "INSTALL", "-l", shQuote(smoke_lib), shQuote(binaries[[1L]])))
  }
  smoke_script <- file.path(build_dir, "smoke.R")
  writeLines(c(
    sprintf("library(%s, lib.loc = %s)", encodeString(package, quote = '"'),
            encodeString(smoke_lib, quote = '"')),
    "tiles <- euro_grid()",
    "stopifnot(nrow(tiles) == 41L)",
    "regional <- euro_grid(tiles[seq_len(6L), ], type = 'square')",
    "stopifnot(nrow(regional) == 6L, !anyDuplicated(regional$geo))"
  ), smoke_script)
  status <- system2(rscript, shQuote(smoke_script))
  stopifnot("the installed binary must pass its smoke test" = identical(status, 0L))

  extension <- if (grepl("\\.zip$", binaries)) ".zip" else if (grepl("\\.tgz$", binaries)) ".tgz" else ".tar.gz"
  stem <- sprintf("%s_%s_R-%s_%s", package, version, getRversion(), target)
  binary_output <- file.path(destination, paste0(stem, extension))
  stopifnot("binary must copy to dist" = file.copy(binaries, binary_output, overwrite = TRUE))
  if (target == "linux-x86_64-ubuntu24.04")
    stopifnot("source must copy to dist" = file.copy(source_archive, destination, overwrite = TRUE))

  declared <- strsplit(gsub("\\s*\\([^)]*\\)", "", description[1L, "Imports"]), ",")[[1L]]
  dependencies <- trimws(declared)
  installed <- installed.packages()
  manifest <- list(package = package, version = version, tag = tag, target = target,
    r_version = as.character(getRversion()), r_platform = R.version$platform,
    architecture = R.version$arch, operating_system = as.list(Sys.info()),
    linux_distribution = if (file.exists("/etc/os-release")) readLines("/etc/os-release", warn = FALSE) else NULL,
    built_utc = format(Sys.time(), "%Y-%m-%dT%H:%M:%SZ", tz = "UTC"),
    binary = basename(binary_output),
    dependencies = as.list(setNames(installed[dependencies, "Version"], dependencies)),
    spatial_libraries = as.list(sf::sf_extSoftVersion()),
    note = paste("Install only on a compatible OS, architecture and R version.",
      if (grepl("ubuntu24.04$", target))
        "This Linux archive targets Ubuntu 24.04 and its system-library ABI; it is not a universal Linux binary."
      else "Linux archives depend on the recorded distribution and system-library ABI; they are not universal Linux binaries."))
  jsonlite::write_json(manifest, file.path(destination, paste0(stem, ".json")),
                       auto_unbox = TRUE, pretty = TRUE)
  cat("Created tested native binary:", basename(binary_output), "\n")
})
