#!/bin/sh
set -eu

git config --global --add safe.directory '*'

notes=docs/releases/next.md
work=$(mktemp -d)

declared() {
  awk '
    function flush() {if (item != "") print item; item = ""}
    /^## /{flush(); inside = $0 == "## Breaking changes"; next}
    inside && /^- / {flush(); item = $0; next}
    item != "" && /^  / {sub(/^ +/, " "); item = item $0; next}
    {flush()}
    END {flush()}
  ' "$1"
}

compare() {
  base=$(mktemp -d)
  git archive --output="$base/tar" "$1" buf.yaml proto
  tar -xf "$base/tar" -C "$base"
  result=0
  buf breaking --against "$base" > "$work/breaks" || result=$?
  cat "$work/breaks"
  [ "$result" -eq 0 ] || [ "$result" -eq 100 ] || exit "$result"
}

: > "$work/now"
[ ! -f "$notes" ] || declared "$notes" > "$work/now"

if ! main=$(git merge-base HEAD origin/main); then
  echo "breaking: no common commit with origin/main; fetch it with its history first" >&2
  exit 2
fi
declared_at() {
  : > "$work/then.md"
  if git cat-file -e "$1:$notes" 2> /dev/null; then
    git show "$1:$notes" > "$work/then.md"
  fi
  declared "$work/then.md"
}

failed=0

declares() {
  declared_at "$1" > "$work/before"
  awk 'FILENAME == ARGV[1] {old[$0] = 1; next} !($0 in old)' "$work/before" "$work/now" > "$work/new"
  [ -s "$work/new" ] || return 1
  packages=$(grep -oE 'magntre/([a-z0-9_]+/)+v[0-9a-z]+' "$work/breaks" | tr / . | sort -u)
  [ -n "$packages" ] || return 1
  for package in $packages; do
    grep -qF "\`$package\`" "$work/new" || return 1
  done
}

needs="a new '- ' line under '## Breaking changes' in $notes that names each broken package, such as \`magntre.bank.v1\`"

buf build -o /dev/null

compare "$main"
if [ "$result" -ne 0 ] && ! declares "$main"; then
  echo "breaking: a break against main needs $needs" >&2
  failed=1
fi

release=$(git tag --list 'v[0-9]*' --merged HEAD --sort=-v:refname | head -n 1)
if [ -z "$release" ]; then
  echo "breaking: no release tag here, compared with main only" >&2
else
  compare "$release"
  if [ "$result" -ne 0 ] && ! declares "$release"; then
    echo "breaking: a break against $release needs $needs" >&2
    failed=1
  fi
fi

exit "$failed"
