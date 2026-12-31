{ sourceInfo }:

final: prev: {
  crychic = final.callPackage ./crychic/package.nix { };
  crychic-unwrapped = final.callPackage ./crychic/unwrapped.nix { inherit sourceInfo; };
  crychic-app = final.callPackage ../dist/darwin/app.nix { };
  inherit (final.crychic-unwrapped) nsgo;
  crychic-ffmpeg =
    if final.stdenv.hostPlatform.isDarwin then
      final.callPackage ./crychic-ffmpeg/darwin.nix { }
    else if final.stdenv.hostPlatform.isWindows then
      final.callPackage ./crychic-ffmpeg/windows.nix { }
    else
      final.callPackage ./crychic-ffmpeg/package.nix { };
  crychic-ffmpeg-portable = final.callPackage ./crychic-ffmpeg/portable.nix { };
  crychic-tinyasr =
    if final.stdenv.hostPlatform.isDarwin then
      final.callPackage ./crychic-tinyasr/darwin.nix { }
    else if final.stdenv.hostPlatform.isWindows then
      final.callPackage ./crychic-tinyasr/windows.nix { }
    else if final.stdenv.hostPlatform.isAndroid then
      final.callPackage ./crychic-tinyasr/android.nix { }
    else
      final.callPackage ./crychic-tinyasr/package.nix { };
  crychic-tinyasr-portable = final.callPackage ./crychic-tinyasr/portable.nix { };
  iphoneos-sdk = final.callPackage ./iphoneos-sdk/package.nix { };

  # Backport image-rs/image-webp#178 (fixed in 0.2.5) without pinning nixpkgs' cargoDeps.
  glycin-loaders =
    let
      frameDisposalPatch = final.fetchpatch {
        name = "image-webp-fix-frame-disposal.patch";
        url = "https://github.com/image-rs/image-webp/commit/28bed2274df92d600a823004e2fedd498ead4619.patch";
        hash = "sha256-5yorFOI872qKsY01XV6/LsXOWMnSEVGks77Td5aGlpA=";
      };
    in
    prev.glycin-loaders.overrideAttrs (old: {
      postPatch = (old.postPatch or "") + ''
        for crate in "$cargoDepsCopy"/{,source-registry-*/}image-webp-0.2.4; do
          [ -d "$crate" ] || continue
          patch -d "$crate" -p1 < ${frameDisposalPatch}
          checksum="$crate/.cargo-checksum.json"
          ${final.buildPackages.jq}/bin/jq \
            --arg hash "$(sha256sum "$crate/src/extended.rs" | cut -d' ' -f1)" \
            '.files["src/extended.rs"] = $hash' "$checksum" > "$checksum.tmp"
          mv "$checksum.tmp" "$checksum"
        done
      '';
    });

  # valgrind 3.28.0's configure aborts when cross compiling (KDE bug 527723,
  # fixed upstream in 74e91f2). Only cross builds take the patch, so native
  # builds keep the cached package. Drop once nixpkgs' valgrind ships the fix.
  valgrind =
    if final.stdenv.buildPlatform.canExecute final.stdenv.hostPlatform then
      prev.valgrind
    else
      prev.valgrind.overrideAttrs (old: {
        patches = old.patches ++ [
          (final.fetchpatch {
            name = "valgrind-cross-compile-probes.patch";
            url = "https://sourceware.org/git/?p=valgrind.git;a=patch;h=74e91f2970fc90a76f616c679a81b98e1f303257";
            excludes = [ "NEWS" ];
            hash = "sha256-ESIF3kvjtBKT21IY5u9P25oS18gj/Hvw3ZY+SUDWC8s=";
          })
        ];
      });

  cargoBuildStdHook = final.callPackage ./cargo-build-std-hook/package.nix { };
  checkGlibcFloorHook = final.callPackage ./check-glibc-floor-hook/package.nix { };
  renderSvgIcons = final.callPackage ./render-svg-icons/package.nix { };
  libdmg-hfsplus = final.callPackage ./libdmg-hfsplus/package.nix { };
  appimage-type2-runtime = final.callPackage ./appimage-type2-runtime/package.nix { };
}
