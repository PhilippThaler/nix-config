{
  config,
  lib,
  pkgs,
  ...
}: let
  kickstartDir = "${config.home.homeDirectory}/Projects/kickstart.nvim";
in {
  xdg.configFile."nvim".source =
    config.lib.file.mkOutOfStoreSymlink kickstartDir;

  home.activation.cloneKickstart = lib.hm.dag.entryAfter ["writeBoundary"] ''
    if [ ! -e "${kickstartDir}" ]; then
      $DRY_RUN_CMD mkdir -p "$(dirname "${kickstartDir}")"
      $DRY_RUN_CMD ${pkgs.git}/bin/git clone https://github.com/PhilippThaler/kickstart.nvim "${kickstartDir}" \
        || echo "warning: could not clone kickstart.nvim; run 'git clone https://github.com/PhilippThaler/kickstart.nvim \"${kickstartDir}\"' later" >&2
    fi
  '';
}
