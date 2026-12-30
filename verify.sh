#!/bin/zsh
set -eu
cd "$(dirname "$0")"
check_binary="$(mktemp -t shizhang-checks)"
trap 'rm -f "$check_binary"' EXIT
swiftc -parse-as-library MyApp/Ledger.swift Checks/LedgerChecks.swift -o "$check_binary"
"$check_binary"
