#!/bin/zsh
set -e
cd "$(dirname "$0")"
mkdir -p build
make -j 8 build/sea build/surge build/wetfilm
