#define R_NO_REMAP
#include <R.h>
#include <Rinternals.h>
#include <R_ext/Utils.h>
#include <cstdio>
#include "assignment_core.h"

namespace {
void r_interrupt(void*) { R_CheckUserInterrupt(); }
void check_interrupt() {
  // Catch R's nonlocal jump before returning through C++ stack objects.
  if (!R_ToplevelExec(r_interrupt, nullptr))
    throw std::runtime_error("Grid assignment interrupted");
}
}

extern "C" SEXP ec_assign_grid(SEXP targets, SEXP cells, SEXP iterations) {
  if (!Rf_isReal(targets) || !Rf_isMatrix(targets) ||
      !Rf_isReal(cells) || !Rf_isMatrix(cells))
    Rf_error("targets and cells must be numeric matrices");
  const SEXP td = Rf_getAttrib(targets, R_DimSymbol);
  const SEXP cd = Rf_getAttrib(cells, R_DimSymbol);
  const int n = INTEGER(td)[0];
  if (INTEGER(td)[1] != 2 || INTEGER(cd)[1] != 2 ||
      INTEGER(cd)[0] != n || n < 1 || n > 20000)
    Rf_error("targets and cells must have equal row counts (1 to 20000) and two columns");
  if (Rf_length(iterations) != 1 || !Rf_isInteger(iterations) ||
      INTEGER(iterations)[0] == NA_INTEGER ||
      INTEGER(iterations)[0] < 0 || INTEGER(iterations)[0] > 100)
    Rf_error("iterations must be one integer between 0 and 100");
  for (int i = 0; i < 2 * n; ++i)
    if (!R_FINITE(REAL(targets)[i]) || !R_FINITE(REAL(cells)[i]))
      Rf_error("coordinates must be finite");
  SEXP result = PROTECT(Rf_allocVector(INTSXP, n));
  char failure[512] = {0};
  bool failed = false;
  try {
    std::vector<eurocarto::Point> target_points(n), cell_points(n);
    for (int i = 0; i < n; ++i) {
      target_points[i] = {REAL(targets)[i], REAL(targets)[i + n]};
      cell_points[i] = {REAL(cells)[i], REAL(cells)[i + n]};
    }
    const auto assignment = eurocarto::assign_grid(target_points, cell_points,
      static_cast<unsigned int>(INTEGER(iterations)[0]), check_interrupt);
    for (int i = 0; i < n; ++i)
      INTEGER(result)[i] = static_cast<int>(assignment[i]) + 1;
  } catch (const std::exception& e) {
    failed = true;
    std::snprintf(failure, sizeof(failure), "%s", e.what());
  } catch (...) {
    failed = true;
    std::snprintf(failure, sizeof(failure), "%s", "Unknown native assignment error");
  }
  if (failed) {
    UNPROTECT(1);
    Rf_error("Grid assignment failed: %s", failure);
  }
  UNPROTECT(1);
  return result;
}
