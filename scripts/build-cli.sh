#!/bin/zsh
# Собирает пакет и падает, если сборка не прошла: оценка не должна молча идти на старом бинарнике.
cd "${0:A:h}/../Packages/MeantKit" || exit 1
log=$(mktemp)
if ! swift build "$@" >"$log" 2>&1; then
  grep -E "error:" "$log" | grep -v "Command line" | cut -c1-300 | head -20
  rm -f "$log"; exit 1
fi
grep -E "warning:" "$log" | grep -v "Command line" | cut -c1-200 | sort -u | head -10
rm -f "$log"; echo "build ok"
