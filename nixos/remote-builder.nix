{config, ...}: {
  # passphrase-less key with an unrestricted entry on the server; btrbk_key is
  # restricted to ssh_filter_btrbk.sh, id_ed25519 needs pam_gnupg to unlock
  nix.buildMachines = [
    {
      hostName = "10.69.20.50";
      sshUser = "philipp";
      sshKey = config.age.secrets.nix_builder_key.path;
      protocol = "ssh-ng";
      system = "x86_64-linux";
      maxJobs = 4;
      speedFactor = 1;
      # matches `nix config show system-features` on the server; no kvm because
      # /dev/kvm is root:kvm 660 and philipp is not in group kvm
      supportedFeatures = ["benchmark" "big-parallel" "nixos-test" "uid-range"];
    }
  ];
  nix.distributedBuilds = true;
}
