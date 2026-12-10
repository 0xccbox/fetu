#!/usr/bin/env bash
set -euo pipefail

if [[ "$GITHUB_REF_TYPE" == tag ]]; then
  tag="$GITHUB_REF_NAME"
elif [[ -n "${REQUESTED_TAG:-}" ]]; then
  tag="$REQUESTED_TAG"
else
  version=$(awk '/^version:/ {split($2, parts, /\+/); print parts[1]}' pubspec.yaml)
  tag="v$version"
fi

# Both package names and version flags consume this value.
export LC_ALL=C
if [[ ${#tag} -gt 80 || ! "$tag" =~ ^v(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)(-[a-zA-Z0-9]+([.-][a-zA-Z0-9]+)*)?$ ]]; then
  echo '::error::Expected a version tag like v1.2.3 or v1.2.3-beta.1.' >&2
  exit 1
fi
printf 'tag=%s\nversion=%s\n' "$tag" "${tag#v}" >> "$GITHUB_OUTPUT"
