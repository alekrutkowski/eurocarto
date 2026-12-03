.native_assignment <- function(points, cells, iterations = 5L) {
  .Call(eurocarto:::C_ec_assign_grid, points, cells, as.integer(iterations))
}

test_that("native assignment is a deterministic one-to-one map", {
  points <- matrix(c(0, 0, 1, 1, 0, 1, 0, 1), ncol = 2)
  cells <- points[c(4, 2, 1, 3), ]
  result <- .native_assignment(points, cells)
  expect_setequal(result, seq_len(nrow(points)))
  expect_equal(unname(cells[result, ]), unname(points))
  expect_identical(result, .native_assignment(points, cells))
  ties <- matrix(0, nrow = 4, ncol = 2)
  expect_identical(.native_assignment(ties, cells), .native_assignment(ties, cells))
})

test_that("native improvement never raises displacement cost", {
  points <- cbind(sin(seq_len(40)), cos(seq_len(40) * 0.7))
  cells <- cbind(rep(seq(-1, 1, length.out = 8), 5), rep(seq(-1, 1, length.out = 5), each = 8))
  loss <- function(index) sum((points - cells[index, ])^2)
  initial <- .native_assignment(points, cells, 0L)
  improved <- .native_assignment(points, cells, 5L)
  expect_lte(loss(improved), loss(initial) + 1e-10)
  expect_setequal(improved, seq_len(nrow(points)))
})

test_that("native entry point guards memory assumptions", {
  points <- matrix(c(0, 1, 0, 1), ncol = 2)
  expect_error(.native_assignment(matrix(1L, 2, 2), points), "numeric matrices")
  expect_error(.native_assignment(points, matrix(0, 2, 3)), "two columns")
  expect_error(.native_assignment(points, points[1, , drop = FALSE]), "equal row")
  expect_error(.native_assignment(matrix(numeric(), 0, 2), matrix(numeric(), 0, 2)), "row counts")
  points[1, 1] <- NA_real_
  expect_error(.native_assignment(points, points), "finite")
  points[1, 1] <- Inf
  expect_error(.native_assignment(points, points), "finite")
  points[1, 1] <- 0
  expect_error(.native_assignment(points, points, 101L), "iterations")
  expect_error(.native_assignment(points, points, NA_integer_), "iterations")
})
