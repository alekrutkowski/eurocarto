// Standalone native regression and benchmark harness. No R installation needed.
// Run: c++ -std=c++17 -O2 tools/test-native.cpp -o test-native && ./test-native
#include "../src/assignment_core.h"
#include <cassert>
#include <chrono>
#include <iostream>
#include <set>

double loss(const std::vector<eurocarto::Point>& points,
            const std::vector<eurocarto::Point>& cells,
            const std::vector<std::size_t>& assignment) {
  double result = 0;
  for (std::size_t i = 0; i < points.size(); ++i)
    result += eurocarto::squared_distance(points[i], cells[assignment[i]]);
  return result;
}

int main() {
  using eurocarto::Point;
  using eurocarto::assign_grid;
  const std::vector<Point> simple{{0, 0}, {0, 1}, {1, 0}, {1, 1}};
  const std::vector<Point> permuted{{1, 1}, {0, 1}, {0, 0}, {1, 0}};
  const auto exact = assign_grid(simple, permuted, 5);
  assert(loss(simple, permuted, exact) == 0);
  assert(exact == assign_grid(simple, permuted, 5));
  assert(std::set<std::size_t>(exact.begin(), exact.end()).size() == simple.size());
  bool rejected = false;
  try { assign_grid({}, {}, 1); } catch (const std::invalid_argument&) { rejected = true; }
  assert(rejected);
  rejected = false;
  try { assign_grid({{NAN, 1}}, {{1, 1}}, 1); }
  catch (const std::invalid_argument&) { rejected = true; }
  assert(rejected);
  rejected = false;
  try { assign_grid({{1, 1}}, {{1, 1}, {1, 2}}, 1); }
  catch (const std::invalid_argument&) { rejected = true; }
  assert(rejected);

  std::vector<Point> points, cells;
  for (int i = 0; i < 1500; ++i) {
    cells.push_back({double(i % 50), double(i / 50)});
    points.push_back({double(i % 50) + 4 * std::sin(i * 0.37),
                      double(i / 50) + 4 * std::cos(i * 0.53)});
  }
  const auto start = std::chrono::steady_clock::now();
  const auto greedy = assign_grid(points, cells, 0);
  const auto improved = assign_grid(points, cells, 5);
  const auto elapsed = std::chrono::duration<double>(std::chrono::steady_clock::now() - start).count();
  assert(loss(points, cells, improved) <= loss(points, cells, greedy));
  assert(std::set<std::size_t>(improved.begin(), improved.end()).size() == points.size());
  assert(improved == assign_grid(points, cells, 5));
  std::cout << "Native assertions passed; n=1500; greedy+5 passes seconds=" << elapsed
            << "; greedy loss=" << loss(points, cells, greedy)
            << "; improved loss=" << loss(points, cells, improved) << "\n";
}
