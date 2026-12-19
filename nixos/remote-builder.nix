{config, ...}: {
  # nix-daemon (root) reads philipp's agenix key to reach the server.
  nix.buildMachines = [
    {
      hostName = "10.69.20.50";
      sshUser = "philipp";
      sshKey = config.age.secrets.id_ed25519.path;
      protocol = "ssh-ng";
      system = "x86_64-linux";
      maxJobs = 4;
      speedFactor = 1;
      # server has /dev/kvm (VT-x); uid-range stays off unless auto-allocate-uids is set there
      supportedFeatures = ["benchmark" "big-parallel" "nixos-test" "kvm"];
    }
  ];
  nix.distributedBuilds = true;
}
