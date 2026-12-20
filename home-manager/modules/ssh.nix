{...}: {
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
}
