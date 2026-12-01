#!/bin/sh
# Tags the current commit as a release of the named packages:
#
#   ./tool/tag_release.sh flutter_lua_bridge flutter_lua_bridge_codegen
#
# The tag of a package is `<package>/<version>`, with the version of its
# pubspec.yaml, for example `flutter_lua_bridge/0.2.0`. Run it on the commit
# that was published, once per release, then push the tags it prints.
set -eu

[ "$#" -gt 0 ] || { echo "usage: $0 <package>..." >&2; exit 2; }
cd "$(dirname "$0")/.."

for package in "$@"; do
  pubspec="packages/$package/pubspec.yaml"
  [ -f "$pubspec" ] || { echo "No package $package under packages/" >&2; exit 1; }
  version=$(sed -n 's/^version: *//p' "$pubspec")
  tag="$package/$version"
  if git rev-parse -q --verify "refs/tags/$tag" >/dev/null; then
    echo "$tag exists already" >&2
    exit 1
  fi
  git tag -a "$tag" -m "$package $version"
  echo "$tag"
done
echo "Push with: git push origin <tag>..."
