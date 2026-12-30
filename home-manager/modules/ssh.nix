{
  config,
  lib,
  pkgs,
  ...
}: let
  sshDir = "${config.home.homeDirectory}/.ssh";
  # agenix decrypts these to /run/agenix; btrbk_key belongs to the btrbk user.
  keyNames = ["id_ed25519" "ansible_key" "nix_builder_key"];
in {
  programs.ssh = {
    enable = true;
    enableDefaultConfig = false;
    settings = {
      server = {
        hostname = "10.69.20.50";
        user = "philipp";
        serverAliveInterval = 30;
        serverAliveCountMax = 3;
      };
      raspi = {
        hostname = "10.69.20.40";
        user = "philipp";
        serverAliveInterval = 30;
        serverAliveCountMax = 3;
      };
      "github.com" = {
        hostname = "ssh.github.com";
        port = 443;
        user = "git";
      };
      "git.thaler.fyi" = {
        identityFile = "/run/agenix/id_ed25519";
        identitiesOnly = true;
        user = "git";
      };
      "git-ssh.thaler.fyi" = {
        identityFile = "/run/agenix/id_ed25519";
        identitiesOnly = true;
        user = "git";
      };
    };
  };

  home.activation.writeSshPublicKeys = lib.hm.dag.entryAfter ["writeBoundary"] ''
    run install -d -m 0700 "${sshDir}"
    for name in ${builtins.concatStringsSep " " keyNames}; do
      key="/run/agenix/$name"
      pub="${sshDir}/$name.pub"
      if [ ! -e "$key" ]; then
        echo "warning: $key not present; skipping $pub" >&2
        continue
      fi
      # The public half is not encrypted; -e/-i reads it without the passphrase.
      if ! derived=$(${pkgs.openssh}/bin/ssh-keygen -e -f "$key" | ${pkgs.openssh}/bin/ssh-keygen -i -f /dev/stdin); then
        echo "warning: could not derive public key from $key" >&2
        continue
      fi
      if [ -f "$pub" ] && [ "$(cat "$pub")" = "$derived" ]; then
        continue
      fi
      run install -m 0644 /dev/stdin "$pub" <<< "$derived"
    done
  '';
}
