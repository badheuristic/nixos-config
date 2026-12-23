{ config, lib, pkgs, ... }:

# Fortnite / Easy Anti-Cheat Linux v2 test setup (branch eac-fortnite).
#
# eacnix adds a separate "NixOS EAC" firmware boot entry that boots this same
# NixOS system on Fedora's signed kernel, through Fedora's Microsoft-signed
# shim and grub. The normal entry (systemd-boot, linuxPackages_latest) is not
# changed. Everything below the eacnix options applies to the eac boot only.
#
# Switched by `eac.enable` (set in hosts/flow/configuration.nix).
#
# To undo: set eac.enable = false and rebuild, then remove what eacnix left
# outside the Nix store:
#   sudo rm -rf /boot/EFI/eacnix
#   sudo efibootmgr            # find the "NixOS EAC" entry number
#   sudo efibootmgr -b <num> -B
#   sudo rm -rf /var/lib/easyanticheat_eos
# and turn Secure Boot back off in the firmware if it was enabled for this.
let
  # Epic's EAC v2 service, from Epic's own CDN. One binary that is both a
  # distro installer and the socket-activated service; only the service half
  # is used here, with the units it embeds declared natively below (its
  # installer writes to /usr/local/bin and /usr/lib/systemd/system).
  # The CDN republishes in place: when the hash stops matching, refresh with
  #   nix store prefetch-file <url>
  easyanticheat_eos = pkgs.stdenv.mkDerivation {
    pname = "easyanticheat_eos";
    version = "0-unstable-2026-12-03";
    src = pkgs.fetchurl {
      url = "https://modules-cdn.eac-prod.on.epicgames.com/service/linux_x64/easyanticheat_eos_setup";
      hash = "sha256-98oWSxibiBl+2KcEG65UMQ9R2FntJoU8g3A+G+jUWAw=";
    };
    dontUnpack = true;
    nativeBuildInputs = [ pkgs.autoPatchelfHook ];
    buildInputs = [
      (lib.getLib pkgs.systemdMinimal) # libsystemd.so.0
      pkgs.libgcc # libgcc_s.so.1
    ];
    installPhase = ''
      runHook preInstall
      install -Dm555 $src $out/bin/easyanticheat_eos
      runHook postInstall
    '';
    meta = {
      description = "Easy Anti-Cheat (Epic Online Services) Linux v2 service";
      homepage = "https://easy.ac";
      license = lib.licenses.unfree;
      mainProgram = "easyanticheat_eos";
      platforms = [ "x86_64-linux" ];
    };
  };
in
{
  options.eac.enable = lib.mkEnableOption "the Fortnite / EAC Linux v2 boot entry";

  config = lib.mkIf config.eac.enable {
    eacnix = {
      enable = true;
      vendor = "fedora"; # AMD graphics: no signed out-of-tree modules needed
      # List "NixOS EAC" in the firmware boot menu. Append-only: the normal
      # entry stays the default.
      boot.addToBootOrder = true;
    };

    # Epic Games launcher front end, on the normal system too so the game can
    # be downloaded before rebooting into the eac entry.
    environment.systemPackages = [ pkgs.heroic ];

    specialisation.eac.configuration = {
      # EAC wants kexec disabled from boot, not only by the sysctl service
      # eacnix sets (reported in samos667/eacnix#3). The kernel applies
      # `sysctl.*` command-line parameters itself before init starts.
      boot.kernelParams = [ "sysctl.kernel.kexec_load_disabled=1" ];

      # Locally built kernel modules can't be built for (no headers) or loaded
      # by (unsigned, lockdown) Fedora's kernel. So on the eac entry there is no
      # z13ctl undervolting, and Xbox pads over Bluetooth use the in-tree driver.
      hardware.cpu.amd.ryzen-smu.enable = lib.mkForce false;
      hardware.xpadneo.enable = lib.mkForce false;

      # For `sudo easyanticheat_eos authorizeuser --uid=1000` (once).
      environment.systemPackages = [ easyanticheat_eos ];

      # The two units and the sockets.target drop-in embedded in Epic's binary.
      systemd.sockets.easyanticheat_eos = {
        description = "Easy Anti-Cheat (Epic Online Services) - starts the anti-cheat service when a protected game launches";
        socketConfig.ListenSequentialPacket = "@easyanticheat_eos";
        wantedBy = [ "sockets.target" ];
        upheldBy = [ "sockets.target" ];
      };

      systemd.services.easyanticheat_eos = {
        description = "Easy Anti-Cheat (Epic Online Services)";
        requires = [ "easyanticheat_eos.socket" ];
        # Socket-activated only: a game connecting to the socket starts it.
        startLimitIntervalSec = 10;
        startLimitBurst = 20;
        environment.EAC_MODE_SERVICE = "1";
        serviceConfig = {
          ExecStart = lib.getExe easyanticheat_eos;
          Type = "notify";
          NotifyAccess = "main";
          NonBlocking = true;
          TimeoutStartSec = 10;
          StateDirectory = "easyanticheat_eos"; # authorizedusers/<uid>
        };
      };
    };
  };
}
