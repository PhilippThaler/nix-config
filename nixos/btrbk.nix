# btrbk: btrfs snapshots of /home + off-machine send to home server (10.69.20.50)
#
# - Local snapshots of the `home` subvolume live in /btrbk_snapshots (7 days).
# - Snapshots are sent incrementally to the server's dedicated btrfs disk
#   (/mnt/disk5/backup/x1c, 14 daily + 4 weekly retained).
# - ~/Nextcloud is its own subvolume (home/philipp/Nextcloud) and is therefore
#   excluded automatically: btrfs snapshots/sends never cross subvolume
#   boundaries (it is synced to the server by Nextcloud anyway).
# - Every run pushes heartbeat_ok 1 or 0 to the pushgateway on the server
#   (job/heartbeat, instance btrbk) with a 7-day grace, so a missed or failed
#   backup alerts from this host.
{
  config,
  lib,
  pkgs,
  ...
}: let
  btrbkRun = pkgs.writeShellApplication {
    name = "btrbk-run";
    runtimeInputs = [pkgs.bash pkgs.btrbk pkgs.coreutils pkgs.curl];
    text = ''
      push() {
        # push_time_seconds moves on any POST, so a failed run sends
        # heartbeat_ok 0 to fire PushJobStale at once.
        printf 'heartbeat_ok %s\nheartbeat_max_age_seconds 604800\n' "$1" |
          curl --silent --show-error --fail --max-time 20 \
            --data-binary @- \
            'http://10.69.20.50:9091/metrics/job/heartbeat/instance/btrbk' || true
      }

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
        push 0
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
        push 1
      else
        push 0
      fi

      exit "$status"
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
      };
    };
  };

  # mkForce, so the wrapper replaces the module's ExecStart instead of adding a
  # second one (a oneshot unit would run both).
  systemd.services."btrbk-main".serviceConfig.ExecStart = lib.mkForce "${btrbkRun}/bin/btrbk-run";

  # covers cold boots, where the timer fires before the network is up
  systemd.services."btrbk-main".unitConfig = {
    Wants = [ "network-online.target" ];
    After = [ "network-online.target" ];
  };

  # btrbk does not create snapshot_dir itself
  systemd.tmpfiles.rules = [
    "d /btrbk_snapshots 0755 root root -"
  ];
}
