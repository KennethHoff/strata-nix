# Strata's source, as pinned in ./versions.nix. Shared by the engine,
# strata-iq-pack, strata-vision and strata-dflash2.
#
# The tree is split in two: engine/ is the CMake project, and terminal/ holds
# the Python server and its data/, serve/ and tools/. Since 0.2.16 nothing
# needs llama.cpp: the ggml Strata builds and the gguf-py its tools fall back
# on are both vendored under engine/third_party.
{ fetchzip }:
let
  inherit (import ./versions.nix) version srcHash;
in
{
  inherit version;
  src = fetchzip {
    url = "https://github.com/Niko1221/Strata/archive/refs/tags/v${version}.tar.gz";
    hash = srcHash;
  };
}
