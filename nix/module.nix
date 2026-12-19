self:
{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.services.cooklang-server;
  recipesDir = "/var/lib/cooklang-server/recipes";
  # Shared by the app and the sync service for manual refresh requests.
  runtimeDir = "/run/cooklang-server";
  syncRequestFile = "${runtimeDir}/sync-request";
  syncStatusFile = "${runtimeDir}/sync-status";
in
{
  options.services.cooklang-server = {
    enable = lib.mkEnableOption "the cooklang-server recipe web app";

    package = lib.mkOption {
      type = lib.types.package;
      default = self.packages.${pkgs.system}.default;
      description = "The cooklang-server package to run.";
    };

    repo = lib.mkOption {
      type = lib.types.str;
      description = "Git URL of the recipes repository. Recipes are hard-reset to this repo on a timer.";
      example = "https://github.com/you/recipes.git";
    };

    ref = lib.mkOption {
      type = lib.types.str;
      default = "main";
      description = "Branch or ref to track.";
    };

    syncInterval = lib.mkOption {
      type = lib.types.str;
      default = "hourly";
      description = "systemd calendar expression for how often to re-sync recipes from the repo.";
    };

    port = lib.mkOption {
      type = lib.types.port;
      default = 3000;
      description = "Port to listen on.";
    };

    host = lib.mkOption {
      type = lib.types.str;
      default = "0.0.0.0";
      description = "Address to listen on.";
    };

    openFirewall = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Whether to open the configured port in the firewall.";
    };
  };

  config = lib.mkIf cfg.enable {
    users.users.cooklang-server = {
      isSystemUser = true;
      group = "cooklang-server";
    };
    users.groups.cooklang-server = { };

    systemd.services.cooklang-server = {
      description = "cooklang-server recipe web app";
      wantedBy = [ "multi-user.target" ];
      after = [
        "network.target"
        "cooklang-server-recipes-sync.service"
      ];
      wants = [ "cooklang-server-recipes-sync.service" ];

      environment = {
        RECIPES_DIR = recipesDir;
        PORT = toString cfg.port;
        HOST = cfg.host;
        SYNC_REQUEST_FILE = syncRequestFile;
        SYNC_STATUS_FILE = syncStatusFile;
      };

      serviceConfig = {
        ExecStart = lib.getExe cfg.package;
        RuntimeDirectory = "cooklang-server";
        User = "cooklang-server";
        Group = "cooklang-server";
        Restart = "on-failure";

        # Node's JIT needs W+X pages, so MemoryDenyWriteExecute is deliberately not set.
        CapabilityBoundingSet = [ "" ] ++ lib.optional (cfg.port < 1024) "CAP_NET_BIND_SERVICE";
        AmbientCapabilities = lib.optional (cfg.port < 1024) "CAP_NET_BIND_SERVICE";
        NoNewPrivileges = true;
        ProtectSystem = "strict";
        ProtectHome = true;
        PrivateTmp = true;
        PrivateDevices = true;
        ProtectClock = true;
        ProtectHostname = true;
        ProtectKernelLogs = true;
        ProtectKernelModules = true;
        ProtectKernelTunables = true;
        ProtectControlGroups = true;
        ProtectProc = "invisible";
        ProcSubset = "pid";
        RestrictAddressFamilies = [
          "AF_INET"
          "AF_INET6"
        ];
        RestrictNamespaces = true;
        RestrictRealtime = true;
        RestrictSUIDSGID = true;
        LockPersonality = true;
        RemoveIPC = true;
        UMask = "0077";
        SystemCallArchitectures = "native";
        SystemCallFilter = [
          "@system-service"
          "~@privileged"
          "~@resources"
        ];
      };
    };

    systemd.services.cooklang-server-recipes-sync = {
      description = "Hard-reset cooklang-server recipes to ${cfg.repo}";
      path = [ pkgs.git ];

      # Report the outcome for the app's manual refresh. Skipped when the app isn't running.
      script = ''
        set -euo pipefail
        trap 'rc=$?; if [ -d "${runtimeDir}" ]; then
          if [ "$rc" -eq 0 ]; then echo ok; else echo error; fi > "${syncStatusFile}"
        fi' EXIT
        if [ -d "${recipesDir}/.git" ]; then
          git -C "${recipesDir}" fetch --depth 1 origin "${cfg.ref}"
          git -C "${recipesDir}" reset --hard "origin/${cfg.ref}"
          git -C "${recipesDir}" clean -fdx
        else
          find "${recipesDir}" -mindepth 1 -delete
          git clone --depth 1 --branch "${cfg.ref}" "${cfg.repo}" "${recipesDir}"
        fi
      '';

      serviceConfig = {
        Type = "oneshot";
        User = "cooklang-server";
        Group = "cooklang-server";
        StateDirectory = "cooklang-server/recipes";
        ReadWritePaths = [ "-${runtimeDir}" ];

        CapabilityBoundingSet = [ "" ];
        NoNewPrivileges = true;
        ProtectSystem = "strict";
        ProtectHome = true;
        PrivateTmp = true;
        PrivateDevices = true;
        ProtectClock = true;
        ProtectHostname = true;
        ProtectKernelLogs = true;
        ProtectKernelModules = true;
        ProtectKernelTunables = true;
        ProtectControlGroups = true;
        ProtectProc = "invisible";
        ProcSubset = "pid";
        RestrictAddressFamilies = [
          "AF_INET"
          "AF_INET6"
          "AF_UNIX"
        ];
        RestrictNamespaces = true;
        RestrictRealtime = true;
        RestrictSUIDSGID = true;
        LockPersonality = true;
        RemoveIPC = true;
        UMask = "0077";
        SystemCallArchitectures = "native";
        SystemCallFilter = [
          "@system-service"
          "~@privileged"
          "~@resources"
        ];
      };
    };

    systemd.timers.cooklang-server-recipes-sync = {
      description = "Periodic timer for cooklang-server-recipes-sync";
      wantedBy = [ "timers.target" ];
      timerConfig = {
        OnCalendar = cfg.syncInterval;
        Persistent = true;
      };
    };

    # Lets the app trigger a sync without running git or talking to systemd itself.
    systemd.paths.cooklang-server-recipes-sync = {
      description = "Start cooklang-server-recipes-sync on a manual refresh request";
      wantedBy = [ "paths.target" ];
      pathConfig.PathModified = syncRequestFile;
    };

    networking.firewall.allowedTCPPorts = lib.mkIf cfg.openFirewall [ cfg.port ];
  };
}
