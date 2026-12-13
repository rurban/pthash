#!/usr/bin/env bash
# Test matrix of the functions compiled to C++ headers (pthash --compile):
#   encoders x single/partitioned x minimal/non-minimal x uint64_t/std::string keys
#   x pthash_lookup appended to the header (--ordered) or in its own header (--keys).
# Each header is compiled with test/check_compiled.cpp, which checks all keys.
#
# usage: test/compiled_matrix.sh path/to/pthash
# env:   CXX, CXXFLAGS     compiler and flags for the headers. Defines changing the types,
#                          as -DPTHASH_ENABLE_LARGE_BUCKET_ID_TYPE, must match the pthash build.
#        ENCODERS          default: all, which needs pthash built with PTHASH_ENABLE_ALL_ENCODERS
#        JOBS              parallel jobs, default: nproc
#        KEEP=1            keep the work directory

ROOT=$(cd "$(dirname "$0")/.." && pwd)
SEED=1234567890

one() {
    local name=$1 encoder=$2 partitions=$3 minimal=$4 keys=$5 lookup=$6
    local n=$((10000 * partitions))
    local args=(-n "$n" -c 6 -a 0.97 -e "$encoder" -s "$SEED" -p "$partitions"
                -o "$WORK/$name.hpp")
    local defs=(-DHEADER="\"$WORK/$name.hpp\"")
    local run=("$WORK/$name" "$n" "$SEED" "$minimal")
    [ "$minimal" = 1 ] && args+=(--minimal)
    if [ "$keys" = string ]; then
        args+=(-i "$WORK/strings.txt")
        defs+=(-DSTRING_KEYS)
        run+=("$WORK/strings.txt")
    fi
    if [ "$lookup" = appended ]; then
        args+=(--ordered)
    else
        args+=(--keys "$WORK/$name-keys.hpp")
        defs+=(-DKEYS_HEADER="\"$WORK/$name-keys.hpp\"")
    fi
    local log="$WORK/$name.log"
    {
        echo "pthash ${args[*]}"
        # an unknown encoder is no error, but there is no header
        "$PTHASH" "${args[@]}" && [ -s "$WORK/$name.hpp" ] || { echo "FAIL: pthash"; false; } &&
        $CXX -std=c++17 $CXXFLAGS -I"$ROOT/include" -I"$ROOT/external/bits/include" \
            -I"$ROOT/external/bits/external/essentials/include" -I"$ROOT" "${defs[@]}" \
            -o "$WORK/$name" "$ROOT/test/check_compiled.cpp" || { echo "FAIL: compile"; false; } &&
        "${run[@]}" || { echo "FAIL: check"; false; }
    } > "$log" 2>&1
    local status=$?
    # one file per job, as the parallel outputs would interleave
    if [ $status = 0 ]; then
        echo "ok   $name: $(tail -n 1 "$log")"
    else
        echo "FAIL $name"
        tail -n 30 "$log" | sed 's/^/     /'
    fi > "$WORK/$name.result"
    return $status
}

if [ "${1:-}" = --one ]; then
    shift
    one "$@"
    exit
fi

if [ $# != 1 ] || [ ! -x "$1" ]; then
    echo "usage: $0 path/to/pthash" >&2
    exit 2
fi
export ROOT SEED
export PTHASH=$(cd "$(dirname "$1")" && pwd)/$(basename "$1")
export CXX=${CXX:-c++}
export CXXFLAGS=${CXXFLAGS:--O1 -g -Wall -Wextra -Wno-missing-braces -Wno-unused-function -march=native -fsanitize=address,undefined -fno-sanitize-recover=all -fno-omit-frame-pointer}
export WORK=$(mktemp -d "${TMPDIR:-/tmp}/pthash-compiled.XXXXXX")
ENCODERS=${ENCODERS:-compact partitioned_compact compact_compact dictionary dictionary_dictionary elias_fano dictionary_elias_fano sdc}
JOBS=${JOBS:-$(nproc)}

# distinct string keys, as many as for the most partitions
awk 'BEGIN { for (i = 0; i < 30000; i++) printf "key-%d-%08x\n", i, (i * 2654435761) % 4294967296 }' \
    > "$WORK/strings.txt"

for encoder in $ENCODERS; do
    for partitions in 1 3; do
        for minimal in 1 0; do
            for keys in uint64 string; do
                for lookup in appended separate; do
                    echo "$encoder-p$partitions-m$minimal-$keys-$lookup $encoder $partitions $minimal $keys $lookup"
                done
            done
        done
    done
done | xargs -P "$JOBS" -L 1 bash "$0" --one

cat "$WORK"/*.result
total=$(cat "$WORK"/*.result | grep -c '^ok\|^FAIL')
failed=$(cat "$WORK"/*.result | grep -c '^FAIL')
echo "$((total - failed)) of $total compiled functions ok"
if [ "${KEEP:-}" = 1 ]; then echo "kept $WORK"; else rm -rf "$WORK"; fi
[ "$failed" = 0 ] && [ "$total" -gt 0 ]
