#!/usr/bin/env bash
set -euo pipefail

# Run via `nix run .#update`. The wrapper provides git, curl, jq, sed and nix on
# PATH.

TAG=$(git ls-remote --tags --refs https://github.com/Niko1221/Strata 'v*' \
  | sed 's|.*refs/tags/||' | grep -E '^v[0-9]+(\.[0-9]+)+$' | sort -V | tail -1)
VERSION=${TAG#v}
echo "Latest version: $VERSION"

SRC_HASH=$(nix store prefetch-file --unpack --json \
  "https://github.com/Niko1221/Strata/archive/refs/tags/${TAG}.tar.gz" | jq -r .hash)
echo "srcHash: $SRC_HASH"

cat > versions.nix <<NIX
{
  version = "${VERSION}";
  srcHash = "${SRC_HASH}";
}
NIX

echo "Done."
