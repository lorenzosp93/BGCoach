#!/bin/sh
# All tests, in three processes. Run from the repository root; LUA=path/to/lua5.1 if it is not in the PATH.
dir=$(mktemp -d); bad=0
for p in copies advice rest; do
  (PART=$p "${LUA:-lua5.1}" tests/run.lua >"$dir/$p" 2>&1 || touch "$dir/failed") &
done
wait
for p in copies advice rest; do echo "== $p"; grep -A1 'FAIL\|lua5.1:' "$dir/$p"; tail -1 "$dir/$p"; done
[ -e "$dir/failed" ] && bad=1
rm -r "$dir"; exit $bad
