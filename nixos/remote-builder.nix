{config, ...}: {
  # passphrase-less key; nix-daemon (root) cannot unlock id_ed25519 in BatchMode
  nix.buildMachines = [
    {
      hostName = "10.69.20.50";
      sshUser = "philipp";
      sshKey = config.age.secrets.btrbk_key.path;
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
