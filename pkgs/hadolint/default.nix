{
  lib,
  stdenvNoCC,
  fetchurl,
}:
stdenvNoCC.mkDerivation rec {
  pname = "hadolint";
  version = "2.15.1";

  # Upstream musl static release: skips the GHC/Hackage closure that keeps
  # breaking on nixpkgs-unstable RC compilers
  src = fetchurl {
    url = "https://github.com/hadolint/hadolint/releases/download/v${version}/hadolint-linux-x86_64";
    hash = "sha256-xxh9uU7u7KlWUZpq8XGtwxRTlBoed3lh9uaA9pfIxQc=";
  };

  dontUnpack = true;

  installPhase = ''
    runHook preInstall
    install -Dm755 $src $out/bin/hadolint
    runHook postInstall
  '';

  meta = {
    description = "Dockerfile linter";
    homepage = "https://github.com/hadolint/hadolint";
    license = lib.licenses.gpl3Only;
    mainProgram = "hadolint";
    platforms = ["x86_64-linux"];
    sourceProvenance = [lib.sourceTypes.binaryNativeCode];
  };
}
