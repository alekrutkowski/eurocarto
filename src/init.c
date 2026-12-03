#include <R.h>
#include <Rinternals.h>
#include <R_ext/Rdynload.h>
#include <R_ext/Visibility.h>

extern SEXP ec_assign_grid(SEXP, SEXP, SEXP);

static const R_CallMethodDef CallEntries[] = {
  {"ec_assign_grid", (DL_FUNC) &ec_assign_grid, 3},
  {NULL, NULL, 0}
};

void attribute_visible R_init_eurocarto(DllInfo *dll) {
  R_registerRoutines(dll, NULL, CallEntries, NULL, NULL);
  R_useDynamicSymbols(dll, FALSE);
  R_forceSymbols(dll, TRUE);
}
