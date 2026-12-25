#!/bin/sh
set -eu

git config --global --add safe.directory '*'

buf lint
buf format -d --exit-code

failed=0
fail() {
  echo "check: $*" >&2
  failed=1
}

files=$(git ls-files --cached --others --exclude-standard)

for file in $files; do
  [ -f "$file" ] && [ "$file" != LICENSE ] || continue
  if grep -n '[[:space:]]$' "$file" >&2; then
    fail "$file has trailing white space"
  fi
done

if grep -rniwE 'float|double|floatvalue|doublevalue' proto >&2; then
  fail "proto has a floating-point type: money is text"
fi
if grep -rniE 'tenant[a-z0-9_]* *=' proto >&2; then
  fail "proto has a tenant field: the tenant comes from the token"
fi

anchors() {
  sed -n 's/^##* //p' "$1" | tr 'A-Z' 'a-z' | sed 's/[^a-z0-9 _-]//g; s/ /-/g'
}

for page in $files; do
  case "$page" in *.md) ;; *) continue ;; esac
  for link in $(grep -o '](\([^)]*\))' "$page" | sed 's/^](//; s/)$//'); do
    case "$link" in *:*) continue ;; esac
    path=${link%%#*}
    target=$page
    [ -z "$path" ] || target=$(dirname "$page")/$path
    if [ ! -e "$target" ]; then
      fail "$page links to $link, which is not there"
    elif [ "$path" != "$link" ]; then
      anchors "$target" | grep -qxF -- "${link#*#}" || fail "$page links to $link, which has no such heading"
    fi
  done
done

defined=' '
for proto in $(find proto -name '*.proto'); do
  if sed -E 's/"([^"\\]|\\.)*"//g' "$proto" | grep -nE '//|/\*' >&2; then
    fail "$proto has a comment: behaviour is written in docs/plugins"
  fi
  package=$(sed -n 's/^package \(.*\);$/\1/p' "$proto")
  methods=$(awk '/^service /{service=$2} /^ *rpc /{split($2, name, "("); print service "/" name[1]}' "$proto")
  for method in $methods; do
    defined="$defined$method $package.$method "
    scopes=$(cat docs/plugins/*.md | grep '^| `[a-z_]*\.[a-z_]*` |' | grep -o "\`$method\`" | wc -l)
    [ "$scopes" -eq 1 ] || fail "$method is in $scopes scopes of docs/plugins, not in one"
    grep -qFx "### \`$package.$method\`" docs/plugins/*.md || fail "docs/plugins has no section for $package.$method"
  done
done

documented=$({
  sed -n 's/^### `\([^`]*\/[^`]*\)`$/\1/p' docs/plugins/*.md
  grep -h '^| `[a-z_]*\.[a-z_]*` |' docs/plugins/*.md | grep -o '`[A-Za-z0-9]*/[A-Za-z0-9]*`' | tr -d '`'
})
for method in $documented; do
  case "$defined" in
    *" $method "*) ;;
    *) fail "docs/plugins has $method, which no .proto file defines" ;;
  esac
done

for page in docs/plugins/*.md; do
  contract=proto/magntre/$(basename "$page" .md)
  [ -d "$contract" ] || contract=proto
  names=$(find "$contract" -name '*.proto' -exec sed -nE 's/^ *(message|enum|service|rpc) +([A-Za-z0-9_]+).*/\2/p' {} +)
  for name in $(grep -ohE '`[A-Z][A-Za-z0-9]*[a-z][A-Za-z0-9]*`' "$page" | tr -d '`' | sort -u); do
    echo "$names" | grep -qx "$name" || fail "$page names $name, which $contract does not define"
  done
  fields=$(find "$contract" -name '*.proto' -exec sed -nE 's/^ *(optional |repeated )?([A-Za-z0-9_.]+|map<[^>]*>) +([a-z][a-z0-9_]*) = [0-9].*/\3/p' {} +)
  for field in $(grep -ohE '`[a-z][a-z0-9]*(_[a-z0-9]+)+`' "$page" | tr -d '`' | sort -u); do
    echo "$fields" | grep -qx "$field" || fail "$page names $field, which is no field of $contract"
  done
done

for proto in $(find proto -name '*.proto'); do
  page=docs/plugins/$(echo "$proto" | cut -d/ -f3).md
  for value in $(awk '
    $1 == "}" {prefix = ""}
    $2 == "=" && $3 + 0 == 0 && sub(/UNSPECIFIED$/, "", $1) {prefix = $1; next}
    prefix != "" && $2 == "=" && index($1, prefix) == 1 {print substr($1, length(prefix) + 1)}
  ' "$proto"); do
    grep -qF "\`$value\`" "$page" || fail "$page does not name $value, a value of an enum in $proto"
  done
done

exit "$failed"
