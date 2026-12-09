#!/bin/zsh
set -e
cd "$(dirname "$0")"
kinds=(${=KINDS})
for kind in $kinds; do
  swiftc -O probe.swift -o probe-$kind -Xlinker -sectcreate -Xlinker __TEXT -Xlinker __info_plist -Xlinker $kind.plist 2>&1 | tail -3
  echo "== $kind"
  ./probe-$kind "$@" | sort
done
