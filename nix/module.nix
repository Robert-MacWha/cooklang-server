self:
{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.services.cooklang-server;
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
      description = "Git URL of the recipes repository. The app hard-resets its recipes to this repo on startup, on an interval and on manual refresh.";
      example = "https://github.com/you/recipes.git";
    };

    ref = lib.mkOption {
      type = lib.types.str;
      default = "main";
      description = "Branch or ref to track.";
    };

    syncInterval = lib.mkOption {
      type = lib.types.ints.unsigned;
      default = 60;
      description = "Minutes between automatic re-syncs from the repo. 0 disables them (startup and manual refresh still sync).";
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
      after = [ "network.target" ];
      path = [ pkgs.git ];

      environment = {
        RECIPES_DIR = "/var/lib/cooklang-server/recipes";
        RECIPES_REPO = cfg.repo;
        RECIPES_REF = cfg.ref;
        SYNC_INTERVAL_MINUTES = toString cfg.syncInterval;
        PORT = toString cfg.port;
        HOST = cfg.host;
      };

      serviceConfig = {
        ExecStart = lib.getExe cfg.package;
        User = "cooklang-server";
        Group = "cooklang-server";
        StateDirectory = "cooklang-server/recipes";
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
        # AF_UNIX is for git's DNS lookups (nscd / systemd-resolved).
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

    networking.firewall.allowedTCPPorts = lib.mkIf cfg.openFirewall [ cfg.port ];
  };
}
