#ifndef EUROCARTO_ASSIGNMENT_CORE_H
#define EUROCARTO_ASSIGNMENT_CORE_H

#include <algorithm>
#include <cmath>
#include <cstddef>
#include <limits>
#include <numeric>
#include <stdexcept>
#include <vector>

namespace eurocarto {
struct Point { double x; double y; };

inline double squared_distance(const Point& a, const Point& b) {
  const double dx = a.x - b.x, dy = a.y - b.y;
  return dx * dx + dy * dy;
}

// Deterministic greedy assignment followed by pair exchanges. This deliberately
// avoids an n-by-n cost matrix. It is a heuristic, not a Hungarian algorithm.
// Ties are settled by original index. Runtime O((iterations + 1) * n^2),
// auxiliary memory O(n); points and cells have equal lengths.
inline std::vector<std::size_t> assign_grid(
    const std::vector<Point>& points,
    const std::vector<Point>& cells,
    const unsigned int iterations,
    void (*check_interrupt)() = nullptr) {
  const std::size_t n = points.size();
  if (!n || cells.size() != n)
    throw std::invalid_argument("points and cells need the same nonzero size");
  for (const auto& p : points)
    if (!std::isfinite(p.x) || !std::isfinite(p.y))
      throw std::invalid_argument("point coordinates must be finite");
  for (const auto& p : cells)
    if (!std::isfinite(p.x) || !std::isfinite(p.y))
      throw std::invalid_argument("cell coordinates must be finite");
  Point centre{0, 0};
  for (const auto& p : points) {
    centre.x += p.x / static_cast<double>(n);
    centre.y += p.y / static_cast<double>(n);
  }
  std::vector<std::size_t> order(n), assignment(n);
  std::iota(order.begin(), order.end(), 0);
  std::stable_sort(order.begin(), order.end(), [&](std::size_t a, std::size_t b) {
    return squared_distance(points[a], centre) > squared_distance(points[b], centre);
  });
  std::vector<unsigned char> used(n, 0);
  std::size_t completed = 0;
  for (const auto i : order) {
    if (check_interrupt && (++completed % 128 == 0)) check_interrupt();
    double best = std::numeric_limits<double>::infinity();
    std::size_t selected = n;
    for (std::size_t j = 0; j < n; ++j) {
      if (used[j]) continue;
      const double cost = squared_distance(points[i], cells[j]);
      if (cost < best) { best = cost; selected = j; }
    }
    if (selected == n)
      throw std::overflow_error("coordinate magnitudes overflow squared distances");
    assignment[i] = selected;
    used[selected] = 1;
  }
  for (unsigned int pass = 0; pass < iterations; ++pass) {
    bool changed = false;
    for (std::size_t i = 0; i < n; ++i) {
      if (check_interrupt && (i % 128 == 0)) check_interrupt();
      for (std::size_t j = i + 1; j < n; ++j) {
        const auto ai = assignment[i], aj = assignment[j];
        const double current = squared_distance(points[i], cells[ai]) +
          squared_distance(points[j], cells[aj]);
        const double alternative = squared_distance(points[i], cells[aj]) +
          squared_distance(points[j], cells[ai]);
        const double tolerance = 16 * std::numeric_limits<double>::epsilon() *
          std::max(1.0, std::fabs(current));
        if (alternative + tolerance < current) {
          std::swap(assignment[i], assignment[j]);
          changed = true;
        }
      }
    }
    if (!changed) break;
  }
  return assignment;
}
} // namespace eurocarto
#endif
