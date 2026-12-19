{...}: {
  # Notify when the server's daily build produced a newer system closure.
  # The user timer can fire before Wi-Fi is up; the script exits 0 silently
  # when ssh fails, so the next 30-minute tick retries.
  systemd.user.services.nix-build-notice = {
    Unit = {
      Description = "Notify when the server built a newer NixOS closure";
      After = ["network-online.target"];
      Wants = ["network-online.target"];
    };
    Service = {
      Type = "oneshot";
      ExecStart = "%h/bin/nix-build-notice";
    };
  };

  systemd.user.timers.nix-build-notice = {
    Unit = {
      Description = "Check the server-built NixOS closure every 30 minutes";
    };
    Timer = {
      OnStartupSec = "3min";
      OnUnitActiveSec = "30min";
    };
    Install.WantedBy = ["timers.target"];
  };
}
