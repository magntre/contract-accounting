#!/bin/sh
set -eu

git config --global --add safe.directory '*'

notes=docs/releases/next.md
work=$(mktemp -d)

declared() {
  awk '/^## /{inside = $0 == "## Breaking changes"} inside && /^- /' "$1"
}

compare() {
  base=$(mktemp -d)
  git archive --output="$base/tar" "$1" buf.yaml proto
  tar -xf "$base/tar" -C "$base"
  result=0
  buf breaking --against "$base" || result=$?
  [ "$result" -eq 0 ] || [ "$result" -eq 100 ] || exit "$result"
}

: > "$work/now"
[ ! -f "$notes" ] || declared "$notes" > "$work/now"

if ! main=$(git merge-base HEAD origin/main); then
  echo "breaking: no common commit with origin/main; fetch it with its history first" >&2
  exit 2
fi
: > "$work/main.md"
if git cat-file -e "$main:$notes" 2> /dev/null; then
  git show "$main:$notes" > "$work/main.md"
fi
declared "$work/main.md" > "$work/before"

failed=0

added() {
  awk 'FILENAME == ARGV[1] {old[$0] = 1; next} !($0 in old) {found = 1} END {exit !found}' "$work/before" "$work/now"
}

buf build -o /dev/null

compare "$main"
if [ "$result" -ne 0 ] && ! added; then
  echo "breaking: a break against main needs a new '- ' line under '## Breaking changes' in $notes" >&2
  failed=1
fi

release=$(git tag --list 'v[0-9]*' --merged HEAD --sort=-v:refname | head -n 1)
if [ -z "$release" ]; then
  echo "breaking: no release tag here, compared with main only" >&2
else
  compare "$release"
  if [ "$result" -ne 0 ] && [ ! -s "$work/now" ]; then
    echo "breaking: a break against $release needs a '- ' line under '## Breaking changes' in $notes" >&2
    failed=1
  fi
fi

exit "$failed"
