#include <fstream>
#include <iostream>
#include <vector>
#include <stdint.h>

#include "pthash-static.hpp"
#include "pthash-example.hpp"  // by example-c dumped hash function

/*
    Checks the function compiled by example-c against its keys.
    The keys are read from its files, as the order of its random keys depends on the
    C++ library (std::shuffle), and so the indices of the order-preserving lookup.
*/
static std::vector<uint64_t> read_keys(const char* filename) {
    std::ifstream file(filename);
    std::vector<uint64_t> keys;
    for (uint64_t key; file >> key;) keys.push_back(key);
    return keys;
}

int main() {
    // the keys in their original order, and in lookup order
    const std::vector<uint64_t> keys = read_keys("pthash-example-keys.dat");
    const std::vector<uint64_t> table = read_keys("pthash-example-sorted-keys.dat");
    if (keys.empty() || keys.size() != table.size()) {
        std::cerr << "ERROR: missing keys of example-c\n";
        return 1;
    }
    const uint64_t num_keys = keys.size();
    uint64_t errs = 0;
    for (uint64_t i = 0; i < num_keys; i++) {
        const uint64_t key = keys[i];
        const pthash::bucket_id_type p = pthash_unordered_lookup(key);
        if (p >= num_keys || table[p] != key) {
            if (errs++ < 10) {
                std::cerr << "ERROR: pthash_unordered_lookup(" << key << ") = " << p << '\n';
            }
            continue;
        }
        /* the builtin ordered pthash_lookup with the included index table */
        const pthash::bucket_id_type index = pthash_lookup(key);
        if (index != i) {
            if (errs++ < 10) {
                std::cerr << "ERROR: pthash_lookup(" << key << ") = " << index << " != " << i
                          << '\n';
            }
        }
        if (i < 10) {
            std::cout << i << ": pthash_unordered_lookup(" << key << ") = " << p
                      << ", pthash_lookup = " << index << '\n';
        }
    }
    /* a key not in the set is mapped to some position: a false-positive, detected by the table */
    const uint64_t invalid = 3;
    const pthash::bucket_id_type p = pthash_unordered_lookup(invalid);
    std::cout << "pthash_unordered_lookup(" << invalid << ") = " << p << ", table[" << p
              << "] = " << table[p] << (table[p] != invalid ? " (false-positive)" : "") << '\n';
    std::cout << num_keys << " keys, " << errs << " errors\n";
    return errs ? 1 : 0;
}
