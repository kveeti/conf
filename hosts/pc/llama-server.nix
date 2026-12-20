{ lib, inputs, ... }:

let
  llama-cpp = inputs.llama-cpp.packages.x86_64-linux.vulkan;
  modelsDir = "/var/lib/llama-models";
in {
  systemd.tmpfiles.rules = [
    "d ${modelsDir} 0755 veeti users -"
  ];

  systemd.services.llama-server = {
    description = "llama.cpp server";
    after = [ "network.target" ];
    serviceConfig = {
      ExecStart = lib.concatStringsSep " " [
        "${llama-cpp}/bin/llama-server"
        # "--model ${modelsDir}/Qwen4-35B-A3B-UD-IQ4_XS-00001-of-00002.gguf"
        "--model ${modelsDir}/Muse-Glimmer-1.5-30B-UD-IQ3_XXS.gguf"
        "--load-mode none"
        "--host 127.0.0.1 --port 8080"
        "--cors-origins localhost"
        # "-ot per_layer_token_embd=CPU"
        # "-ngl 99 --n-cpu-moe 20"
        # "-c 262144 -fa on --jinja -np 1"
        "-ngl 99"
        "-c 65536 -fa on --jinja -np 1"
        "--cache-type-k q4_0 --cache-type-v q4_0"
        "-b 2048 -ub 1024"
        # "--temp 1.0 --top-p 0.95 --top-k 20 --min-p 0.0"
        # "--presence-penalty 0.0 --repeat-penalty 1.0"
        "--temp 1.0 --top-p 0.95 --top-k 64 --min-p 0.0"
        "--reasoning on --reasoning-effort high"
      ];
      Restart = "on-failure";

      DynamicUser = true;
      CacheDirectory = "llama-server";
      Environment = [ "XDG_CACHE_HOME=/var/cache/llama-server" ];

      ProtectHome = true;
      ProtectSystem = "strict";
      PrivateTmp = true;
      ProtectProc = "invisible";
      NoNewPrivileges = true;
      CapabilityBoundingSet = "";

      DevicePolicy = "closed";
      DeviceAllow = [ "char-drm rw" ];

      IPAddressDeny = "any";
      IPAddressAllow = "localhost";
      RestrictAddressFamilies = [ "AF_INET" "AF_INET6" "AF_UNIX" ];

      ProtectKernelTunables = true;
      ProtectKernelModules = true;
      ProtectKernelLogs = true;
      ProtectControlGroups = true;
      ProtectClock = true;
      ProtectHostname = true;
      RestrictNamespaces = true;
      RestrictRealtime = true;
      LockPersonality = true;
      MemoryDenyWriteExecute = true;
      SystemCallArchitectures = "native";
      SystemCallFilter = [ "@system-service" ];
      UMask = "0077";
    };
  };
}
