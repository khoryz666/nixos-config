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
# UPDATE: change version and hash together. Take the sha512 for x86_64 from
# https://github.com/flathub/org.zotero.Zotero/blob/master/org.zotero.Zotero.yaml
# Going from 10 to 11 may upgrade ~/Zotero for good, so back it up first.
#
# DEBUG: nix build .#nixosConfigurations.thinkpad.pkgs.zotero
{
  lib, stdenv, fetchurl, makeDesktopItem, copyDesktopItems, writeText,
  wrapGAppsHook3, autoPatchelfHook, patchelfUnstable,
  gtk3, adwaita-icon-theme, alsa-lib, dbus-glib, libxtst,
  curl, pciutils, libva, libGL, pipewire, speechd-minimal,
}:
let
  # The store is read-only, so Zotero cannot update itself. Do not offer it.
  policies = writeText "policies.json" (builtins.toJSON { policies.DisableAppUpdate = true; });
in
stdenv.mkDerivation (finalAttrs: {
  pname = "zotero";
  version = "10.0.11";

  src = fetchurl {
    url = "https://download.zotero.org/client/release/${finalAttrs.version}/Zotero-${finalAttrs.version}_linux-x86_64.tar.xz";
    sha512 = "060d544c2d7ee551805b0d0556871af923aa985f5a8628eb2c8bb8eaede9e65521b7ba86f720d565e059d54e2ea79c7dbed8ba503390d57cd7bffb86ca331c73";
  };

  # The same libraries and flags nixpkgs uses for its prebuilt Firefox ESR 140,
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
