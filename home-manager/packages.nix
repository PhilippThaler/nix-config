{
  pkgs,
  scrolly,
  siggy,
  cymbal,
  hadolint,
  yaak-bin,
}:
with pkgs; [
  # Wayland / Sway
  kitty
  rofimoji
  swaybg
  gammastep
  autotiling
  brightnessctl
  playerctl
  grim
  slurp
  wf-recorder
  wl-clipboard
  cliphist
  libnotify
  networkmanagerapplet
  pavucontrol
  pcmanfm
  wdisplays
  wtype
  jq
  pipewire
  wireplumber
  kdePackages.kdeconnect-kde # kdeconnect-indicator (sway autostart)
  scrolly
  siggy
  signal-cli
  xdg-terminal-exec
  glib.bin

  # Shell / CLI
  lsd
  bat
  ripgrep
  fd
  keychain
  tree-sitter
  highlight
  atool
  mediainfo
  ffmpegthumbnailer
  poppler-utils
  w3m
  tldr
  duf
  gtrash
  tree
  unzip
  zip
  unrar
  p7zip
  rsync
  sshfs
  nmap
  rtk
  cymbal
  ffmpeg
  yt-dlp
  opencode

  # Dev
  neovim
  gcc
  gnumake
  go
  gopls
  delve
  goland
  python3
  uv
  ansible
  ansible-lint
  hadolint
  gh
  cargo
  yaak-bin
  git-filter-repo
  nil
  alejandra
  stylua
  lua-language-server
  clang-tools
  rust-analyzer
  tinymist
  typst
  pandoc
  pre-commit
  docker-compose
  nodejs_22

  # Android / phone
  scrcpy
  android-tools

  # Nintendo Switch (RCM payload injection)
  fusee-nano

  # GUI apps
  obsidian
  chromium
  spotify
  # mqtt-explorer's mocha test fails on nodejs 26 (yargs ESM); build it with 24
  (mqtt-explorer.override {nodejs = nodejs_24;})
  tiny-rdm
  dbeaver-bin
  libreoffice-stable
  gimp
  mpv
  imv
  galculator
  simple-scan
  nextcloud-client
  filezilla
  inkscape
  seahorse
  xarchiver

  # Work PC (RDP behind FortiGate SSL-VPN; VPN itself is system-level, see nixos/workvpn.nix)
  remmina
  # nixpkgs builds freerdp without its AAD auth helper; the xdg one is pure
  # python and opens the system browser for the Entra ID sign-in.
  # 3.34.0 broke AAD (JWK member order -> bad thumbprint); fixed in 3.34.1.
  (freerdp.overrideAttrs (o:
    {
      cmakeFlags = o.cmakeFlags ++ ["-DWITH_XDG_AAD_AUTH_HELPER=ON"];
    }
    // lib.optionalAttrs (lib.versionOlder o.version "3.34.1") {
      version = "3.34.2";
      src = fetchFromGitHub {
        owner = "FreeRDP";
        repo = "FreeRDP";
        tag = "3.34.2";
        hash = "sha256-Jf3oKW0cfC4uV1PV/AYKan0kD3n1w55vqQvHE5gk9jE=";
      };
    }))
  # the aad helper registers a ms-appx-web:// handler for the browser callback
  desktop-file-utils

  (symlinkJoin {
    name = "tome4-x11";
    paths = [tome4];
    nativeBuildInputs = [makeWrapper];
    postBuild = ''
      unlink $out/bin/tome4
      makeWrapper ${tome4}/bin/tome4 $out/bin/tome4 --set SDL_VIDEODRIVER x11
    '';
  })
]
