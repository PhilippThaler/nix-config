# btrbk: btrfs snapshots of /home + system state + send to home server (10.69.20.50)
#
# - Local snapshots of `home` and `btrbk-state` live in /btrbk_snapshots (7 days).
# - Snapshots are sent incrementally to the server's dedicated btrfs disk
#   (/mnt/disk5/backup/x1c, 14 daily + 4 weekly retained).
# - ~/Nextcloud is its own subvolume (home/philipp/Nextcloud) and is therefore
#   excluded automatically: btrfs snapshots/sends never cross subvolume
#   boundaries (it is synced to the server by Nextcloud anyway).
# - `var/lib/btrbk-state` is staged before each run with /var/lib/sbctl, /boot
#   (vfat ESP, copied) and LUKS header backups for both encrypted devices.
#   /var/lib/docker stays out: a live copy is not crash-consistent and too
#   large for the remaining space on the 466 GiB backup disk.
# - Every run pushes heartbeat_ok 1 or 0 to the pushgateway on the server
#   (job/heartbeat, instance btrbk) with a 7-day grace, so a missed or failed
#   backup alerts from this host.
{
  config,
  lib,
  pkgs,
  ...
}: let
  btrbkHeartbeat = pkgs.writeShellApplication {
    name = "btrbk-heartbeat";
    runtimeInputs = [pkgs.curl];
    text = ''
      # push_time_seconds moves on any POST, so a failed run sends
      # heartbeat_ok 0 to fire PushJobStale at once. The script runs once for
      # normal exits and again from the OnFailure unit when systemd fails.
      printf 'heartbeat_ok %s\nheartbeat_max_age_seconds 604800\n' "$1" |
        curl --silent --show-error --fail --max-time 20 \
          --data-binary @- \
          'http://10.69.20.50:9091/metrics/job/heartbeat/instance/btrbk' || true
    '';
  };

  btrbkRun = pkgs.writeShellApplication {
    name = "btrbk-run";
    runtimeInputs = [pkgs.bash pkgs.btrbk pkgs.coreutils btrbkHeartbeat];
    text = ''
      # The timer is overdue while the laptop sleeps and fires on resume, before
      # wifi has re-associated: wait for the server instead of failing instantly.
      wait_for_target() {
        for i in $(seq 1 60); do
          if timeout 2 bash -c '</dev/tcp/10.69.20.50/22' 2>/dev/null; then
            return 0
          fi
          if [ "$i" -eq 1 ]; then
            echo "waiting for 10.69.20.50:22 to become reachable" >&2
          fi
          sleep 5
        done
        return 1
      }

      run_btrbk() {
        set +e
        btrbk -c /etc/btrbk/main.conf run
        status=$?
        set -e
      }

      if ! wait_for_target; then
        echo "10.69.20.50:22 unreachable after 5min" >&2
        btrbk-heartbeat 0
        exit 1
      fi

      run_btrbk
      if [ "$status" -ne 0 ]; then
        echo "btrbk failed (exit $status), retrying in 2min" >&2
        sleep 120
        wait_for_target || true
        run_btrbk
      fi

      if [ "$status" -eq 0 ]; then
        btrbk-heartbeat 1
      else
        btrbk-heartbeat 0
      fi

      exit "$status"
    '';
  };

  btrbkState = pkgs.writeShellApplication {
    name = "btrbk-state-prepare";
    runtimeInputs = [pkgs.btrfs-progs pkgs.coreutils pkgs.cryptsetup pkgs.findutils];
    text = ''
      stage=/var/lib/btrbk-state

      if [ ! -e "$stage" ]; then
        btrfs subvolume create "$stage" >/dev/null
      fi
      chmod 0700 "$stage"
      find "$stage" -mindepth 1 -delete

      install -d -m 0700 "$stage/boot" "$stage/sbctl" "$stage/luks"
      cp -a --reflink=auto /var/lib/sbctl/. "$stage/sbctl/"
      cp -a /boot/. "$stage/boot/"

      for uuid in \
        d6cdecef-37b5-4e45-bbb8-3c85eb24ef19 \
        24967593-22f2-49cd-8aee-1d03c77a9c05; do
        cryptsetup luksHeaderBackup "/dev/disk/by-uuid/$uuid" \
          --header-backup-file "$stage/luks/$uuid.header"
      done
      chmod 0600 "$stage/luks/"*.header
    '';
  };
in {
  services.btrbk.instances.main = {
    onCalendar = "daily";
    settings = {
      backend = "btrfs-progs-sudo";
      stream_compress = "zstd";

      snapshot_preserve_min = "2d";
      snapshot_preserve = "7d";
      target_preserve_min = "no";
      target_preserve = "14d 4w";

      ssh_identity = config.age.secrets.btrbk_key.path;
      ssh_user = "philipp";

      volume."/" = {
        snapshot_dir = "/btrbk_snapshots";
        target = "ssh://10.69.20.50/mnt/disk5/backup/x1c";
        subvolume.home = {
          snapshot_create = "always";
        };
        subvolume."var/lib/btrbk-state" = {
          snapshot_create = "always";
        };
      };
    };
  };

  # mkForce, so the wrapper replaces the module's ExecStart instead of adding a
  # second one (a oneshot unit would run both). "+" runs the state staging as
  # root although the btrbk service runs as the btrbk user.
  systemd.services."btrbk-main".serviceConfig = {
    ExecStart = lib.mkForce "${btrbkRun}/bin/btrbk-run";
    ExecStartPre = "+${btrbkState}/bin/btrbk-state-prepare";
  };

  # OnFailure covers failures before the wrapper can push (staging failed,
  # ExecStart not started, killed).
  systemd.services."btrbk-main-failed" = {
    description = "Report a failed btrbk run to the pushgateway heartbeat";
    serviceConfig = {
      Type = "oneshot";
      ExecStart = "${btrbkHeartbeat}/bin/btrbk-heartbeat 0";
    };
  };

  # covers cold boots, where the timer fires before the network is up
  systemd.services."btrbk-main".unitConfig = {
    Wants = [ "network-online.target" ];
    After = [ "network-online.target" ];
    OnFailure = [ "btrbk-main-failed.service" ];
  };

  # btrbk does not create snapshot_dir itself
  systemd.tmpfiles.rules = [
    "d /btrbk_snapshots 0755 root root -"
  ];
}
