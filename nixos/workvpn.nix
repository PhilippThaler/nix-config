{pkgs, ...}: let
  # Upstream waits only 50s (5x10s, hardcoded) for the browser SAML callback;
  # the Entra ID sign-in plus passkey/MFA prompt takes longer than that.
  openfortivpn = pkgs.openfortivpn.overrideAttrs (old: {
    postPatch =
      (old.postPatch or "")
      + ''
        substituteInPlace src/http_server.c \
          --replace 'int max_tries = 5;' 'int max_tries = 60;'
      '';
  });
in {
  environment.systemPackages = [openfortivpn];

  # Started/stopped on demand by ~/bin/workvpn (Type=simple: the SAML callback
  # only arrives after the browser round-trip, so start must not block on READY).
  systemd.services.workvpn = {
    description = "FortiGate SSL-VPN tunnel to work";
    after = ["network-online.target"];
    wants = ["network-online.target"];
    serviceConfig = {
      Type = "simple";
      ExecStart = "${openfortivpn}/bin/openfortivpn -c /home/philipp/.config/work/openfortivpn.conf";
      Restart = "no";
    };
  };
}
