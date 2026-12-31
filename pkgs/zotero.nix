# Zotero, from the program zotero.org ships, in place of the nixpkgs build.
#
# INTENT
# - An install must not compile Zotero. The nixpkgs one embeds Firefox ESR 140,
#   which is marked insecure, so cache.nixos.org never has it. Every laptop then
#   built it from source, with seven npm downloads that fail on a weak network.
# - This is one download, which Nix retries, and nothing is compiled.
# - Zotero is still Zotero: ~/Zotero and the LibreOffice plugin work as before.
#   Flathub's build cannot install that plugin by itself.
# - A missing optional library must not stop an install, so it only warns.
#
# UPDATE: by itself. The version and checksum are read from Flathub's recipe, a
# flake input that Settings > Updates moves. If Flathub ever writes it another
# way, the update fails here and this laptop keeps the version it has.
#
# DEBUG: nix build .#nixosConfigurations.thinkpad.pkgs.zotero
{
  zotero-flathub, lib, stdenv, fetchurl, makeDesktopItem, copyDesktopItems, writeText,
  wrapGAppsHook3, autoPatchelfHook, patchelfUnstable,
  gtk3, adwaita-icon-theme, alsa-lib, dbus-glib, libxtst,
  curl, pciutils, libva, libGL, pipewire, speechd-minimal,
}:
let
  # [ url version sha512 ]
  release = builtins.match
    ".*url: (https://download[.]zotero[.]org/client/release/[0-9.]+/Zotero-([0-9.]+)_linux-x86_64[.]tar[.]xz)\n +sha512: ([0-9a-f]{128})\n.*"
    (builtins.readFile "${zotero-flathub}/org.zotero.Zotero.yaml");
  checkedRelease = assert lib.assertMsg (release != null)
    "pkgs/zotero.nix: could not parse Zotero URL and sha512 from zotero-flathub/org.zotero.Zotero.yaml"; release;
  # The store is read-only, so Zotero cannot update itself. Do not offer it.
  policies = writeText "policies.json" (builtins.toJSON { policies.DisableAppUpdate = true; });
in
stdenv.mkDerivation (finalAttrs: {
  pname = "zotero";
  version = builtins.elemAt checkedRelease 1;

  src = fetchurl {
    url = builtins.head checkedRelease;
    sha512 = builtins.elemAt checkedRelease 2;
  };

  # The same libraries and flags nixpkgs uses for its prebuilt Firefox,
  # because that is the engine inside.
  nativeBuildInputs = [ wrapGAppsHook3 autoPatchelfHook patchelfUnstable copyDesktopItems ];
  buildInputs = [ gtk3 adwaita-icon-theme alsa-lib dbus-glib libxtst ];
  runtimeDependencies = [ curl pciutils libva.out ];
  appendRunpaths = [ "${pipewire}/lib" ];
  patchelfFlags = [ "--no-clobber-old-sections" ];
  autoPatchelfIgnoreMissingDeps = true;
  dontStrip = true;

  installPhase = ''
    runHook preInstall

    mkdir -p $out/lib/zotero $out/bin
    cp -r . $out/lib/zotero
    ln -s $out/lib/zotero/zotero $out/bin/zotero
    install -Dm444 ${policies} $out/lib/zotero/distribution/policies.json
    for size in 32 64 128; do
      install -Dm444 icons/icon$size.png $out/share/icons/hicolor/''${size}x$size/apps/zotero.png
    done

    runHook postInstall
  '';

  preFixup = ''
    gappsWrapperArgs+=(--suffix LD_LIBRARY_PATH : ${lib.makeLibraryPath [ libGL pciutils speechd-minimal ]})
  '';

  desktopItems = [
    (makeDesktopItem {
      name = "zotero";
      exec = "zotero -url %U";
      icon = "zotero";
      desktopName = "Zotero";
      genericName = "Reference Management";
      comment = finalAttrs.meta.description;
      categories = [ "Office" "Database" ];
      startupNotify = true;
      mimeTypes = [ "x-scheme-handler/zotero" "text/plain" ];
    })
  ];

  meta = {
    homepage = "https://www.zotero.org";
    description = "Collect, organize, cite, and share your research sources";
    license = lib.licenses.agpl3Only;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    platforms = [ "x86_64-linux" ];
    mainProgram = "zotero";
  };
})
