{
  lib,
  stdenvNoCC,
  fetchurl,
}:
stdenvNoCC.mkDerivation {
  pname = "hekate";
  version = "6.5.6";

  src = fetchurl {
    url = "https://github.com/CTCaer/hekate/releases/download/v6.5.6/hekate_ctcaer_6.5.6.bin";
    hash = "sha256-XUUkCzDE9HhjIlwJzR/yNOKPUna6bpzjLWD/17EL8KU=";
  };

  dontUnpack = true;
  dontBuild = true;

  installPhase = ''
    install -Dm644 "$src" "$out/share/hekate/hekate.bin"
  '';

  meta = {
    description = "Custom bootloader and payload for the Nintendo Switch";
    homepage = "https://github.com/CTCaer/hekate";
    license = lib.licenses.gpl2Only;
    platforms = lib.platforms.linux;
  };
}
