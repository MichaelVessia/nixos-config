{
  lib,
  clangStdenv,
  blood,
}:
clangStdenv.mkDerivation {
  pname = "laptop-watch";
  version = "0.1.0";
  src = lib.fileset.toSource {
    root = ./.;
    fileset = lib.fileset.fileFilter (f: f.hasExt "blood") ./.;
  };
  nativeBuildInputs = [blood];
  buildPhase = ''
    runHook preBuild
    export HOME=$TMPDIR BLOOD_OFFLINE=1 BLOOD_CC=$(command -v clang)
    blood build laptop_watch.main -o laptop-watch
    runHook postBuild
  '';
  doCheck = true;
  checkPhase = ''
    runHook preCheck
    blood test
    runHook postCheck
  '';
  installPhase = "install -Dm755 laptop-watch $out/bin/laptop-watch";
  meta = {
    description = "Report software on this Mac that is new since the last accepted scan";
    mainProgram = "laptop-watch";
    platforms = ["aarch64-darwin"];
  };
}
