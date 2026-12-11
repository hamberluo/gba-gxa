#!/bin/sh
# SPDX-License-Identifier: MIT
# Builds armips (pinned) into $ARMIPS_DIR (default .cache/armips) once, and prints its path.
# Needs git, cmake and a C++ compiler.
set -e
VER=v0.11.0
ROOT=$(cd "$(dirname "$0")/.." && pwd)
DIR=${ARMIPS_DIR:-$ROOT/.cache/armips}
BIN=$DIR/build/armips
if [ ! -x "$BIN" ]; then
	rm -rf "$DIR"
	git clone -q --depth 1 --branch "$VER" --recursive https://github.com/Kingcom/armips.git "$DIR" >&2
	# v0.11 on GCC 15: it uses uint32_t, numeric_limits and std::max without their headers, and its -std=c++11 rejects the Q literals in GCC's
	# <limits>; the Release flags come after its own, so gnu++11 wins
	cmake -S "$DIR" -B "$DIR/build" -DCMAKE_BUILD_TYPE=Release -DCMAKE_POLICY_VERSION_MINIMUM=3.5 \
		-DCMAKE_CXX_FLAGS="-include cstdint -include limits -include algorithm" -DCMAKE_CXX_FLAGS_RELEASE="-O3 -DNDEBUG -std=gnu++11" >&2
	cmake --build "$DIR/build" --target armips-bin -j 4 >&2
fi
echo "$BIN"
