# Strata, the MoE inference engine with a VRAM/RAM/SSD expert cache, built for
# AMD GPUs through HIP.
#
# ## Why gfx1030 by default
#
# nixpkgs' rocBLAS has no gfx1032 (RX 6600) kernels, and Strata's CMake knows
# gfx1030 but not gfx1032, so RDNA2 cards below the 6800 run this build with
# HSA_OVERRIDE_GFX_VERSION=10.3.0. Strata's own tests pass on an RX 6600 that
# way, apart from CPU-side bit-exactness checks against ggml on AVX2.
#
# ## Why gyroPromptKernels does nothing
#
# It used to build llama.cpp's MMQ prompt kernels and Gyro's trellis overlay
# of them. Strata dropped MMQ in 0.2.16: every HIP build now compiles Strata's
# own prompt kernels, Gyro's trellis types included, so there is nothing left
# to switch. The argument is kept so existing overrides still evaluate, with a
# warning when set.
#
# ## Why generate.cpp is patched
#
# The engine's usage() is one fprintf with no arguments, and a help line reads
# "3% slower": printf takes "% s" for a %s conversion, so `strata --help`
# prints most of the text and then segfaults on a garbage pointer. The patch
# writes it as %%. Still unfixed on upstream's main as of 0.2.35.
#
# ## Why serve/telemetry.py is patched
#
# The server reads GPU load, VRAM, temperature and power from amdgpu's sysfs
# files, picking the card by counting the KFD topology's GPU nodes. It ignores
# ROCR_VISIBLE_DEVICES, so on a PC with two AMD cards and the engine pinned to
# the second one, /metrics, the Monitor and the free-VRAM check read the first.
# The patch filters the nodes the way the ROCm runtime does, by index or by
# GPU-<hex> UUID against each node's unique_id.
#
# ## Layout
#
# bin/strata is the engine. bin/strata-server is Strata's Python server
# (OpenAI and Anthropic APIs plus a web UI), which starts the engine from a
# JSON config. bin/strata-iq-pack prepares a pack from a native GGUF; build
# packs with the strata-iq-pack package (./iq-pack.nix) instead, so they
# outlive engine rebuilds.
# share/strata is Strata's terminal/ tree: the server and tools resolve data/,
# serve/ and tools/ relative to their own files. engine/third_party's
# strata-gguf-py goes in its third_party/, where an installed Terminal keeps it.
{
  lib,
  stdenv,
  cmake,
  ninja,
  makeWrapper,
  python3,
  rocmPackages,
  callPackage,
  gpuTargets ? [ "gfx1030" ],
  gyroPromptKernels ? null,
}:
let
  sources = callPackage ./sources.nix { };
  inherit (sources) version src;
  python = callPackage ./python.nix { };
in
lib.warnIf (gyroPromptKernels != null)
  "strata: gyroPromptKernels no longer does anything; since 0.2.16 every build has Strata's own prompt kernels, Gyro's included"
  stdenv.mkDerivation
  {
    pname = "strata";
    inherit version src;

    nativeBuildInputs = [
      cmake
      ninja
      makeWrapper
      python3
    ];
    buildInputs = with rocmPackages; [
      clr
      hipblas
      hipblas-common
      hipblaslt
      rocblas
      rocprim
      hipcub
    ];

    patches = [ ./patches/usage-printf-percent.patch ];

    cmakeDir = "../engine";
    cmakeFlags = [
      (lib.cmakeBool "STRATA_ENABLE_HIP" true)
      (lib.cmakeBool "STRATA_ENABLE_CUDA" false)
      (lib.cmakeBool "STRATA_BUILD_TESTS" false)
      (lib.cmakeFeature "CMAKE_HIP_ARCHITECTURES" (lib.concatStringsSep ";" gpuTargets))
      (lib.cmakeFeature "CMAKE_HIP_COMPILER" "${rocmPackages.clr.hipClangPath}/clang++")
    ];
    ninjaFlags = [ "strata" ];

    installPhase = ''
      runHook preInstall

      install -Dm755 strata $out/bin/strata
      mkdir -p $out/share/strata/third_party
      cp -r $src/terminal/. $out/share/strata/
      cp -r $src/engine/third_party/strata-gguf-py $out/share/strata/third_party/
      chmod -R u+w $out/share/strata
      patch -d $out/share/strata -p1 < ${./patches/telemetry-rocr-visible-devices.patch}

      makeWrapper ${lib.getExe python} $out/bin/strata-server \
        --add-flags "-m serve.server --engine strata" \
        --prefix PYTHONPATH : $out/share/strata
      makeWrapper ${lib.getExe python} $out/bin/strata-iq-pack \
        --add-flags $out/share/strata/tools/iq_pack.py

      runHook postInstall
    '';

    passthru = { inherit python; };

    meta = {
      description = "MoE inference engine with a VRAM/RAM/SSD expert cache (HIP build)";
      homepage = "https://github.com/Niko1221/Strata";
      license = lib.licenses.mit;
      mainProgram = "strata-server";
      platforms = [ "x86_64-linux" ];
    };
  }
