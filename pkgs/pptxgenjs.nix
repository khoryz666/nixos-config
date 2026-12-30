# pptxgenjs and its runtime dependencies for opencode's pptx skill. It is not
# in nixpkgs. modules/software.nix puts it in NODE_PATH so require sees it.
{ lib, buildNpmPackage }:
buildNpmPackage {
  pname = "pptxgenjs";
  version = "4.0.1";
  src = ./pptxgenjs;
  npmDepsHash = "sha256-TNWD2j7KvMs7L69gnxJ6Lb8h5/fQOaB88ICoz+RubAk=";
  dontNpmBuild = true;
  dontNpmPrune = true;
  installPhase = ''
    runHook preInstall
    mkdir -p $out/lib/node_modules
    cp -r node_modules/* $out/lib/node_modules/
    runHook postInstall
  '';
  meta = {
    description = "JavaScript library that creates PowerPoint presentations";
    homepage = "https://github.com/gitbrent/PptxGenJS";
    license = lib.licenses.mit;
  };
}
