{
  pkgs,
  lib,
  inputs,
  ...
}: {
  nixpkgs.overlays = [
    inputs.nur.overlays.default
    # libinput 1.33.0 asserts on palm/hover release (kills sway); 1.33.1 fixes it
    (final: prev: {
      libinput = prev.libinput.overrideAttrs (old: {
        version = "1.33.1";
        src = prev.fetchFromGitLab {
          domain = "gitlab.freedesktop.org";
          owner = "libinput";
          repo = "libinput";
          tag = "1.33.1";
          hash = "sha256-LwAxnx+/nnWavsEXnmYxHkxHukm/wvupmS5enK2ShaA=";
        };
      });
    })
    # Cargo 1.100 moved build script output to build/<pkg>/<hash>/out
    (final: prev: {
      bat = prev.bat.overrideAttrs (old: {
        postInstall = prev.lib.replaceStrings ["build/bat-*/out"] ["build/bat/*/out"] old.postInstall;
      });
      lsd = prev.lsd.overrideAttrs (old: {
        postInstall = prev.lib.replaceStrings ["build/lsd-*/out"] ["build/lsd/*/out"] old.postInstall;
      });
    })
  ];

  imports = [
    ./hardware-configuration.nix
    ./thinkfan.nix
    ./btrbk.nix
    ./agenix.nix
    ./wireguard.nix
    ./workvpn.nix
    ./remote-builder.nix
  ];

  # ── Boot ──────────────────────────────────────────────────────────
  boot.loader.systemd-boot.enable = lib.mkForce false;
  boot.loader.systemd-boot.configurationLimit = 10;
  boot.loader.efi.canTouchEfiVariables = true;
  boot.lanzaboote = {
    enable = true;
    pkiBundle = "/var/lib/sbctl";
    sortKey = "lanza";
  };

  boot.kernelParams = [
    "psmouse.synaptics_intertouch=0" # touchpad: flaky RMI4/SMBus probe kills the PS/2 pointer device
    "oops=panic"
    "panic=10"
  ];
  boot.kernel.sysctl."kernel.printk" = "3 4 1 7";
  boot.kernel.sysctl."kernel.sysrq" = 1; # default 16 disables REISUB, leaving power-off as the only recovery
  boot.tmp.cleanOnBoot = true;

  boot.crashDump.enable = true;
  boot.crashDump.reservedMemory = "256M";

  # Intel 8265 (ibt-12-16) hangs on BT audio teardown when the radio is autosuspended
  boot.extraModprobeConfig = ''
    options btusb enable_autosuspend=0
  '';

  boot.initrd.systemd.tpm2.enable = true;
  boot.resumeDevice = "/dev/mapper/luks-24967593-22f2-49cd-8aee-1d03c77a9c05";

  # ── Networking ────────────────────────────────────────────────────
  networking.hostName = "nixos";
  networking.networkmanager.enable = true;
  networking.firewall.extraCommands = ''
    # KDE Connect, LAN only
    iptables -w -A nixos-fw -s 10.69.0.0/16 -p tcp --dport 1714:1764 -j nixos-fw-accept
    iptables -w -A nixos-fw -s 10.69.0.0/16 -p udp --dport 1714:1764 -j nixos-fw-accept
  '';

  # ── Locale / keymap ───────────────────────────────────────────────
  time.timeZone = "Europe/Vienna";
  i18n.defaultLocale = "en_US.UTF-8";
  i18n.extraLocaleSettings = {
    LC_ADDRESS = "de_AT.UTF-8";
    LC_IDENTIFICATION = "de_AT.UTF-8";
    LC_MEASUREMENT = "de_AT.UTF-8";
    LC_MONETARY = "de_AT.UTF-8";
    LC_NAME = "de_AT.UTF-8";
    LC_NUMERIC = "de_AT.UTF-8";
    LC_PAPER = "de_AT.UTF-8";
    LC_TELEPHONE = "de_AT.UTF-8";
    LC_TIME = "de_AT.UTF-8";
  };
  console.keyMap = "de";
  services.xserver.xkb = {
    layout = "de";
    variant = "deadgraveacute";
  };

  environment.variables = {
    EDITOR = "nvim";
    VISUAL = "nvim";
  };

  # ── User ──────────────────────────────────────────────────────────
  users.users.philipp = {
    isNormalUser = true;
    description = "philipp";
    extraGroups = ["networkmanager" "wheel" "video" "input" "docker"];
    shell = pkgs.zsh;
  };

  security.sudo.wheelNeedsPassword = false;

  # ── Nix ───────────────────────────────────────────────────────────
  nixpkgs.config.allowUnfree = true;
  nix.settings = {
    experimental-features = ["nix-command" "flakes"];
    trusted-users = ["philipp"];
    auto-optimise-store = false;
    max-jobs = 1;
    cores = 2;
    substituters = ["https://nix-cache.thaler.fyi" "https://cache.nixos.org"];
    trusted-public-keys = [
      "nix-cache.thaler.fyi-1:M/zZ53+dc/tiJ9nJu1Mj6WxAKqTt4dwTuQFRHSXk/Bk="
      "cache.nixos.org-1:6NCHdD59X431o0gWypbMrAURkbJ16ZPMQFGspcDShjY="
    ];
  };
  nix.optimise.automatic = true;
  nix.gc = {
    automatic = true;
    dates = "weekly";
    options = "--delete-older-than 30d";
  };
  systemd.services.nix-gc.serviceConfig = {
    Nice = 19;
    CPUWeight = 10;
    IOWeight = 10;
    IOSchedulingClass = "idle";
  };
  systemd.services.nix-optimise.serviceConfig = {
    Nice = 19;
    CPUWeight = 10;
    IOWeight = 10;
    IOSchedulingClass = "idle";
  };

  # build processes are children of nix-daemon, so weights must live there
  nix.daemonCPUSchedPolicy = "batch";
  nix.daemonIOSchedPriority = 6;
  systemd.services.nix-daemon.serviceConfig = {
    Nice = 10;
    CPUWeight = 60;
  };

  # disk swap is on the encrypted nvme: compress in RAM first instead of thrashing kcryptd
  zramSwap = {
    enable = true;
    memoryPercent = 50;
    algorithm = "zstd";
  };
  # default 10%/20% of 15 GiB means ~1.5 GiB of dirty pages before writeback starts
  boot.kernel.sysctl = {
    "vm.dirty_background_ratio" = 5;
    "vm.dirty_ratio" = 10;
  };

  programs.nix-ld.enable = true;

  # ── Shell ─────────────────────────────────────────────────────────
  programs.zsh.enable = true;

  # ── Sway (swayfx) + Wayland stack ─────────────────────────────────
  programs.sway = {
    enable = true;
    package = pkgs.swayfx;
    wrapperFeatures.gtk = true;
  };
  security.pam.services.swaylock = {};
  security.pam.services.login = {
    gnupg = {
      enable = true;
      storeOnly = true;
      noAutostart = true;
    };
  };

  xdg.portal = {
    enable = true;
    wlr.enable = true;
    extraPortals = [pkgs.xdg-desktop-portal-gtk];
  };

  # ── Login greeter (ReGreet) ───────────────────────────────────────
  services.displayManager.regreet = {
    enable = true;
    theme = {
      package = pkgs.catppuccin-gtk.override {
        variant = "frappe";
        accents = ["pink"];
      };
      name = "catppuccin-frappe-pink-standard";
    };
    iconTheme = {
      name = "Qogir-dark";
      package = pkgs.qogir-icon-theme;
    };
    cursorTheme = {
      name = "capitaine-cursors";
      package = pkgs.capitaine-cursors;
    };
    font = {
      package = pkgs.nerd-fonts.inconsolata;
      name = "Inconsolata Nerd Font";
      size = 14;
    };
    settings = {
      background = {
        path = "${./wallpaper.jpg}";
        fit = "Fill";
      };
      GTK.application_prefer_dark_theme = true;
      skip_selection = true;
      widget.clock = {
        format = "%A, %e %B %Y%n%H:%M";
        valign = "top";
      };
    };
  };

  # cage/wlroots reads the keymap from XKB_DEFAULT_*, mirroring sway's xkb settings
  services.greetd.settings.default_session.command = "${pkgs.coreutils}/bin/env XKB_DEFAULT_LAYOUT=de XKB_DEFAULT_VARIANT=deadgraveacute XKB_DEFAULT_OPTIONS=caps:swapescape ${pkgs.dbus}/bin/dbus-run-session ${lib.getExe pkgs.cage} -s -d -- ${lib.getExe pkgs.regreet}";

  # ── Audio (PipeWire) ──────────────────────────────────────────────
  security.rtkit.enable = true;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;
    wireplumber.enable = true;
    # A2DP only: HSP/HFP locks headsets to mono 16 kHz and lets capture streams be dragged onto their mic
    wireplumber.configPackages = [
      (pkgs.writeTextDir "share/wireplumber/wireplumber.conf.d/51-bluetooth-a2dp-only.conf" ''
        monitor.bluez.properties = {
          bluez5.roles = [ a2dp_sink a2dp_source ]
          bluez5.codecs = [ sbc_xq sbc ]
        }
      '')
    ];
  };

  # ── Bluetooth ─────────────────────────────────────────────────────
  hardware.bluetooth.enable = true;
  hardware.bluetooth.powerOnBoot = true;
  services.blueman.enable = true;

  # ── Printing (driverless IPP Everywhere, pinned by IP) ────────────
  services.printing = {
    enable = true;
    browsed.enable = false;
  };
  programs.system-config-printer.enable = true;
  hardware.printers = {
    ensurePrinters = [
      {
        name = "Brother_MFC_L2710DW_series";
        location = "Home";
        deviceUri = "ipp://10.69.30.50:631/ipp/print";
        model = "everywhere";
      }
    ];
    ensureDefaultPrinter = "Brother_MFC_L2710DW_series";
  };
  systemd.services.cups.postStart = lib.mkAfter ''
    ${pkgs.cups}/bin/lpadmin -p Brother_MFC_L2710DW_series -o PageSize=A4 -o Duplex=DuplexNoTumble
  '';
  services.avahi = {
    enable = true;
    nssmdns4 = true;
    openFirewall = true;
  };

  # ── Hardware helpers ──────────────────────────────────────────────
  # GPU drivers (not enabled by default without xserver!) — required for sway
  hardware.graphics = {
    enable = true;
    extraPackages = with pkgs; [intel-vaapi-driver intel-media-driver]; # Kaby Lake (X1 Carbon 5th): iHD for full HEVC decode
  };
  services.udev.packages = [pkgs.brightnessctl];
  # Nintendo Switch in RCM mode (Tegra APX) — lets ~/bin/switch run without root
  services.udev.extraRules = ''
    SUBSYSTEM=="usb", ATTR{idVendor}=="0955", ATTR{idProduct}=="7321", MODE="0660", GROUP="video", TAG+="uaccess"
  '';
  services.auto-cpufreq = {
    enable = true;
    settings = {
      battery = {
        governor = "powersave";
        turbo = "auto";
      };
      charger = {
        governor = "performance";
        turbo = "auto";
      };
    };
  };
  services.upower = {
    enable = true;
    usePercentageForPolicy = true;
    percentageAction = 5;
    criticalPowerAction = "Hibernate";
  };
  systemd.services.battery-charge-threshold = {
    description = "Cap ThinkPad battery charging";
    wantedBy = ["multi-user.target"];
    serviceConfig.Type = "oneshot";
    script = ''
      echo 75 > /sys/class/power_supply/BAT0/charge_control_start_threshold
      echo 90 > /sys/class/power_supply/BAT0/charge_control_end_threshold
    '';
  };

  # ── Services ──────────────────────────────────────────────────────
  services.journald.settings.Journal.SystemMaxUse = "500M";
  services.journald.settings.Journal.SyncIntervalSec = "5s";
  services.gvfs.enable = true;
  services.fwupd.enable = true;
  services.gnome.gnome-keyring.enable = true;
  # gcr-ssh-agent competes with gpg-agent-as-ssh-agent for SSH_AUTH_SOCK; disable it.
  services.gnome.gcr-ssh-agent.enable = false;
  security.polkit.enable = true;
  # let the fwupd-check user timer refresh LVFS metadata without an interactive prompt
  security.polkit.extraConfig = ''
    polkit.addRule(function(action, subject) {
      if (subject.user == "philipp" && action.id == "org.freedesktop.fwupd.refresh-remote") {
        return polkit.Result.YES;
      }
    });
  '';
  programs.dconf.enable = true;
  virtualisation.docker.enable = true;

  # ── Fonts ─────────────────────────────────────────────────────────
  fonts.packages = with pkgs; [
    noto-fonts
    noto-fonts-cjk-sans
    noto-fonts-color-emoji
    liberation_ttf
    dejavu_fonts
    font-awesome
    nerd-fonts.inconsolata
    nerd-fonts.inconsolata-lgc
    nerd-fonts.iosevka
    nerd-fonts.symbols-only
    source-sans
    source-sans-pro
    roboto
  ];

  # ── System packages (system-wide tools only; user apps live in home-manager) ──
  environment.systemPackages = with pkgs; [
    vim
    git
    wget
    curl
    htop
    libqalculate
    pciutils
    usbutils
    psmisc
    procps
    file
    sbctl
    dnsutils
    age # runtime dep for the agenix CLI + decrypting
    jq # runtime dep for the agenix CLI
    easyeffects
    pwvucontrol
    inputs.agenix.packages.${pkgs.system}.default
  ];

  # This value determines the NixOS release from which the default
  # settings for stateful data were taken. Don't change without reading
  # `man configuration.nix`.
  system.stateVersion = "26.05";
}
