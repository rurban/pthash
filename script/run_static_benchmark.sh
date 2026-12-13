#!/usr/bin/env bash
# Lookup benchmark of the functions compiled to C++ headers (static), against the same
# functions loaded at run-time from their binary files (dynamic).
# Both with the same harness, test/bench_compiled.cpp, the best of RUNS lookups of all keys.
# Prints a markdown table. Run it on an idle machine.
#
# usage: script/run_static_benchmark.sh path/to/pthash
#        pthash should be a Release build, with PTHASH_ENABLE_ALL_ENCODERS for all encoders.
# env:   N            number of 64-bit random keys, default: 1000000
#        ENCODERS     default: all
#        PARTITIONS   default: "1 8", 1 is a single_phf, more a partitioned_phf
#        CXX, CXXFLAGS for the benchmarks, default: -O3 -march=native.
#                     Defines changing the types, as -DPTHASH_ENABLE_LARGE_BUCKET_ID_TYPE,
#                     must match the pthash build.
#        RUNS         default: 10
#        KEEP=1       keep the work directory

ROOT=$(cd "$(dirname "$0")/.." && pwd)
SEED=1234567890
N=${N:-1000000}
ENCODERS=${ENCODERS:-compact partitioned_compact compact_compact dictionary dictionary_dictionary elias_fano dictionary_elias_fano sdc}
PARTITIONS=${PARTITIONS:-1 8}
CXX=${CXX:-c++}
CXXFLAGS=${CXXFLAGS:--O3 -march=native}
RUNS=${RUNS:-10}

if [ $# != 1 ] || [ ! -x "$1" ]; then
    echo "usage: $0 path/to/pthash" >&2
    exit 2
fi
PTHASH=$1
WORK=$(mktemp -d "${TMPDIR:-/tmp}/pthash-bench.XXXXXX")
INCS=(-I"$ROOT/include" -I"$ROOT/external/bits/include"
      -I"$ROOT/external/bits/external/essentials/include" -I"$ROOT")

json() {  # json name < line
    sed -n "s/.*\"$1\": \"\{0,1\}\([^\",}]*\).*/\1/p"
}
now() {
    date +%s.%N
}
fail() {
    echo "| $encoder | $partitions | $1 |"
    failed=1
}

echo "n = $N keys, $CXX $CXXFLAGS, $(uname -m), best of $RUNS runs"
echo
echo "| encoder | partitions | bits/key | dynamic ns/key | static ns/key | static/dynamic | dynamic load µs | static init µs | header KiB | compile s |"
echo "|---|--:|--:|--:|--:|--:|--:|--:|--:|--:|"
failed=0
for encoder in $ENCODERS; do
    for partitions in $PARTITIONS; do
        name=$encoder-p$partitions
        args=(-n "$N" -c 6 -a 0.97 -e "$encoder" -s "$SEED" -p "$partitions" -t 1 --minimal)
        # the same seed builds the same function, compiled and serialized
        if ! "$PTHASH" "${args[@]}" -o "$WORK/$name.hpp" > "$WORK/$name.log" 2>&1 ||
                [ ! -s "$WORK/$name.hpp" ] ||
                ! "$PTHASH" "${args[@]}" -o "$WORK/$name.bin" >> "$WORK/$name.log" 2>&1; then
            fail "pthash failed: $(tail -n 1 "$WORK/$name.log")"
            continue
        fi
        bits=$(grep '^{' "$WORK/$name.log" | tail -n 1 | json bits_per_key)
        type=$(sed -n 's/^  static const \(.*\) f = .*/\1/p' "$WORK/$name.hpp")
        start=$(now)
        if ! $CXX -std=c++17 $CXXFLAGS "${INCS[@]}" -DHEADER="\"$WORK/$name.hpp\"" \
                -o "$WORK/$name-static" "$ROOT/test/bench_compiled.cpp" > "$WORK/$name.cc.log" 2>&1; then
            fail "static compile failed: $(grep -m 1 error "$WORK/$name.cc.log")"
            continue
        fi
        compile=$(echo "$(now) - $start" | bc)
        if ! $CXX -std=c++17 $CXXFLAGS "${INCS[@]}" -DFUNCTION_TYPE="$type" \
                -o "$WORK/$name-dynamic" "$ROOT/test/bench_compiled.cpp" >> "$WORK/$name.cc.log" 2>&1; then
            fail "dynamic compile failed: $(grep -m 1 error "$WORK/$name.cc.log")"
            continue
        fi
        static=$("$WORK/$name-static" "$N" "$SEED" "$RUNS")
        dynamic=$("$WORK/$name-dynamic" "$N" "$SEED" "$RUNS" "$WORK/$name.bin")
        s=$(json nanosec_per_key <<< "$static")
        d=$(json nanosec_per_key <<< "$dynamic")
        printf "| %s | %d | %.2f | %.2f | %.2f | %.2f | %.1f | %.1f | %d | %.1f |\n" \
            "$encoder" "$partitions" "$bits" "$d" "$s" "$(echo "$s / $d" | bc -l)" \
            "$(echo "$(json init_nanosec <<< "$dynamic") / 1000" | bc -l)" \
            "$(echo "$(json init_nanosec <<< "$static") / 1000" | bc -l)" \
            $(( $(stat -c %s "$WORK/$name.hpp") / 1024 )) "$compile"
    done
done
if [ "${KEEP:-}" = 1 ]; then echo "kept $WORK"; else rm -rf "$WORK"; fi
exit $failed
