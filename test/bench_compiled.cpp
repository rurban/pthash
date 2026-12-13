/*
    Lookup benchmark of a function compiled to a C++ header with pthash --compile (static),
    and of the same function loaded at run-time from its binary file (dynamic),
    with the same keys and the same loop as pthash --lookup.

    Compiled by script/run_static_benchmark.sh, either with
      -DHEADER='"f.hpp"'                     static
      -DFUNCTION_TYPE='pthash::single_phf<...>'  dynamic, the type of f in the header
    usage: bench_compiled num_keys seed runs [f.bin]
    Prints the best of the runs, as json.
*/
#include <iostream>
#include <string>
#include <vector>
#include <stdint.h>

#ifdef HEADER
#include "pthash-static.hpp"
#include HEADER
#else
#include "pthash.hpp"
#endif
#include "src/util.hpp"  // for distinct_keys

int main(int argc, char** argv) {
    if (argc < 4) {
        std::cerr << "usage: " << argv[0] << " num_keys seed runs [f.bin]\n";
        return 2;
    }
    const uint64_t num_keys = std::stoull(argv[1]);
    const uint64_t seed = std::stoull(argv[2]);
    const uint64_t runs = std::stoull(argv[3]);
    std::vector<uint64_t> keys = pthash::distinct_keys<uint64_t>(num_keys, seed);
    typedef essentials::timer<std::chrono::high_resolution_clock, std::chrono::nanoseconds> timer;

    // the static function is constructed by its first lookup, the dynamic one is loaded
    timer t;
    t.start();
#ifdef HEADER
    uint64_t p = pthash_unordered_lookup(keys[0]);
    auto lookup = [](uint64_t key) { return pthash_unordered_lookup(key); };
#else
    if (argc < 5) {
        std::cerr << "missing f.bin\n";
        return 2;
    }
    FUNCTION_TYPE f;
    essentials::load(f, argv[4]);
    uint64_t p = f(keys[0]);
    auto lookup = [&f](uint64_t key) { return f(key); };
#endif
    t.stop();
    essentials::do_not_optimize_away(p);
    const double init_nanosec = t.elapsed();

    double best = 0;
    for (uint64_t r = 0; r != runs; ++r) {
        t.reset();
        t.start();
        for (uint64_t i = 0; i != num_keys; ++i) {
            p = lookup(keys[i]);
            essentials::do_not_optimize_away(p);
        }
        t.stop();
        const double nanosec_per_key = t.elapsed() / static_cast<double>(num_keys);
        if (r == 0 || nanosec_per_key < best) best = nanosec_per_key;
    }
    // fixed: no exponents for the shell
    std::cout << std::fixed << "{\"nanosec_per_key\": " << best
              << ", \"init_nanosec\": " << init_nanosec << "}\n";
    return 0;
}
