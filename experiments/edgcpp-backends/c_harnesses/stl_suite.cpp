/**
 * ## Overview
 * C++20 STL header, explicit template instantiation, and coroutine frontend
 * compilation benchmark workload (Experiment 1).
 *
 * ## Usage
 * Compiled by the edgcpp-backends benchmark harness (`c++ -std=c++20 stl_suite.cpp`).
 */

#include <algorithm>
#include <coroutine>
#include <cstdint>
#include <map>
#include <string>
#include <vector>

template class std::vector<int>;
template class std::vector<std::uint64_t>;
template class std::vector<std::string>;
template class std::map<int, std::string>;
template class std::basic_string<char>;

struct MinimalTask {
  struct promise_type {
    MinimalTask get_return_object() noexcept { return {}; }
    std::suspend_never initial_suspend() noexcept { return {}; }
    std::suspend_never final_suspend() noexcept { return {}; }
    void return_void() noexcept {}
    void unhandled_exception() noexcept {}
  };
};

/**
 * ## run_minimal_coro
 * @brief Sorts an integer vector inside a minimal C++20 coroutine frame.
 */
static MinimalTask run_minimal_coro(std::vector<int> &v) {
  std::sort(v.begin(), v.end());
  co_return;
}

/**
 * ## main
 * @brief Exercises instantiated STL containers and minimal C++20 coroutine lowering.
 */
int main(int argc, char **argv) {
  (void)argv;
  std::vector<int> vals = {9, 4, 7, 1, argc};
  std::map<int, std::string> labels;
  labels[vals[0]] = "edgcpp";
  run_minimal_coro(vals);
  return (vals[0] <= vals[4] && !labels.empty()) ? 0 : 1;
}
