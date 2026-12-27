#!/usr/bin/env bash
# dotnet test of one test project: all of it, or with $AURYN_TESTS (a pull request; see the select
# job of .github/workflows/Build.yml) only the test classes Auryn selected in it. That file holds one
# test class per line, as path/File.cs::Class (::Outer::Inner for a nested class).
set -euo pipefail
proj=$1
shift
# F# and Visual Basic test projects aren't recorded: they always run
if [ -z "${AURYN_TESTS:-}" ] || [[ "$proj" == *.fsproj ]] || [[ "$proj" == *.vbproj ]] \
    || [[ "$proj" == *FSharp* ]] || [[ "$proj" == *VisualBasic* ]]; then
  exec dotnet test "$proj" "$@"
fi
dir=${proj%/}
[[ "$dir" == *proj ]] && dir=$(dirname "$dir")
classes=()
while IFS= read -r id || [ -n "$id" ]; do
  id=${id%$'\r'}
  file=${id%%::*}
  [[ "$file" == "$dir"/* ]] || continue
  ns=$(sed -nE 's/^[[:space:]]*namespace[[:space:]]+@?([A-Za-z0-9_.]+).*/\1/p' "$file" | head -n 1)
  cls=${id#*::}
  classes+=("${ns:+$ns.}${cls//::/+}")
done < "$AURYN_TESTS"
if [ ${#classes[@]} -eq 0 ]; then
  echo "$proj: no test selected"
  exit 0
fi
echo "$proj: ${#classes[@]} test classes selected"
# a few hundred classes at a time (Windows limits a command line's length)
build=()
for ((i = 0; i < ${#classes[@]}; i += 200)); do
  filters=()
  for cls in "${classes[@]:i:200}"; do filters+=(--filter-class "$cls"); done
  dotnet test "$proj" ${build[@]+"${build[@]}"} "${filters[@]}" "$@"
  build=(--no-build)
done
