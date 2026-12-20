# strata-iq-pack on its own: Strata's terminal/tools/iq_pack.py, which turns a native
# GGUF into the pack the engine's --pack reads.
#
# ## Why it is not just the engine's bin/strata-iq-pack
#
# Packing is Python over Strata's source (its own GGUF reader, with the gguf-py
# vendored in engine/third_party beside it); it never runs the HIP engine. A
# pack built with this changes only when Strata's source does, not when the engine is rebuilt for another GPU or kernel set.
{
  lib,
  stdenvNoCC,
  makeWrapper,
  callPackage,
}:
let
  sources = callPackage ./sources.nix { };
  python = callPackage ./python.nix { };
in
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "strata-iq-pack";
  inherit (sources) version;

  dontUnpack = true;
  nativeBuildInputs = [ makeWrapper ];

  installPhase = ''
    runHook preInstall
    makeWrapper ${lib.getExe python} $out/bin/strata-iq-pack \
      --add-flags ${sources.src}/terminal/tools/iq_pack.py
    runHook postInstall
  '';

  passthru = {
    inherit python;
    inherit (sources) src;
    mkPack = callPackage ./mk-pack.nix { strata-iq-pack = finalAttrs.finalPackage; };
  };

  meta = {
    description = "Strata's pack builder, which prepares a pack from a native GGUF";
    homepage = "https://github.com/Niko1221/Strata";
    license = lib.licenses.mit;
    mainProgram = "strata-iq-pack";
    platforms = lib.platforms.linux;
  };
})
