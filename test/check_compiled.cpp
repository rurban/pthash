/*
    Checks a function compiled to a C++ header with pthash --compile, against all its keys:
    pthash_unordered_lookup() must map the keys to distinct positions (below num_keys if minimal),
    and the order-preserving pthash_lookup() must return the index of the key.

    Compiled by test/compiled_matrix.sh with:
      -DHEADER='"f.hpp"'           the compiled function, with the appended pthash_lookup or not
      -DKEYS_HEADER='"keys.hpp"'   the pthash_lookup in its own header
      -DSTRING_KEYS                the keys are the lines of a file, else random 64-bit keys
    usage: check_compiled num_keys seed minimal [keys_file]
*/
#include <fstream>
#include <iostream>
#include <string>
#include <unordered_set>
#include <vector>
#include <stdint.h>

#include "pthash-static.hpp"
#include HEADER
#ifdef KEYS_HEADER
#include KEYS_HEADER
#endif
#include "src/util.hpp"  // for distinct_keys

int main(int argc, char** argv) {
    if (argc < 4) {
        std::cerr << "usage: " << argv[0] << " num_keys seed minimal [keys_file]\n";
        return 2;
    }
    const uint64_t num_keys = std::stoull(argv[1]);
    const uint64_t seed = std::stoull(argv[2]);
    const bool minimal = std::stoi(argv[3]);
#ifdef STRING_KEYS
    if (argc < 5) {
        std::cerr << "missing keys_file\n";
        return 2;
    }
    std::vector<std::string> keys;
    std::ifstream input(argv[4]);
    for (std::string line; keys.size() < num_keys && std::getline(input, line);) {
        keys.push_back(line);
    }
#else
    std::vector<uint64_t> keys = pthash::distinct_keys<uint64_t>(num_keys, seed);
#endif
    (void)seed;
    if (keys.size() != num_keys) {
        std::cerr << "only " << keys.size() << " of " << num_keys << " keys\n";
        return 1;
    }

    std::unordered_set<uint64_t> positions;
    uint64_t errors = 0;
    for (uint64_t i = 0; i != num_keys; ++i) {
        const uint64_t p = pthash_unordered_lookup(keys[i]);
        if ((minimal && p >= num_keys) || !positions.insert(p).second) {
            if (errors++ < 10) std::cerr << "key " << i << ": bad position " << p << '\n';
            continue;
        }
        const uint64_t index = pthash_lookup(keys[i]);
        if (index != i) {
            if (errors++ < 10) std::cerr << "key " << i << ": pthash_lookup = " << index << '\n';
        }
    }
    std::cout << num_keys << " keys, " << errors << " errors\n";
    return errors ? 1 : 0;
}
