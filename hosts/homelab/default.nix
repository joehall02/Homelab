{ username, ... }:

{
  imports = [
    ./hardware-configuration.nix
    ../../modules/common
    ../../modules/nixos

    # This machine only
    ./system.nix
    ./networking.nix
    ./tailscale.nix
    ./vpn.nix
    ./graphics.nix

    # What the homelab runs
    ../../services/ssh.nix
    ../../services/certs.nix
    ../../services/reverse-proxy.nix
    ../../services/media-stack
    ../../services/file-sharing.nix
    # ../../services/immich.nix
    ../../services/monitoring.nix
    ../../services/open-webui.nix
    ../../services/searxng.nix
  ];

  # This machine's encrypted secrets
  sops.defaultSopsFile = ../../secrets/secrets.yaml;

  home-manager.users.${username} = import ../../home/homelab.nix;

  # Version of the first install; never change it (see the NixOS manual)
  system.stateVersion = "26.05";
}
