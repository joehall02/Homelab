{ config, lib, private, host, ... }:

let
  # Where each app listens. qBittorrent, Prowlarr, Shelfmark and Audiobookshelf
  # run inside the VPN namespace, so they're reached at its address instead of
  # 127.0.0.1
  vpn = config.vpnNamespaces.vpn.namespaceAddress;
  # SearXNG can be switched in or out of the namespace (searxng.nix)
  searxngHost = if config.systemd.services.searx.vpnConfinement.enable then vpn else "127.0.0.1";
  services = {
    jellyfin = "127.0.0.1:${toString host.jellyfinPort}";
    sonarr = "127.0.0.1:${toString host.sonarrPort}";
    radarr = "127.0.0.1:${toString host.radarrPort}";
    lidarr = "127.0.0.1:${toString host.lidarrPort}";
    navidrome = "127.0.0.1:${toString host.navidromePort}";
    # immich = "127.0.0.1:${toString host.immichPort}";
    prowlarr = "${vpn}:${toString host.prowlarrPort}";
    qbittorrent = "${vpn}:${toString host.qbittorrentWebuiPort}";
    shelfmark = "${vpn}:${toString host.shelfmarkPort}";
    audiobookshelf = "${vpn}:${toString host.audiobookshelfPort}";
    beszel = "127.0.0.1:${toString config.services.beszel.hub.port}";
    open-webui = "127.0.0.1:${toString host.openWebuiPort}";
    searxng = "${searxngHost}:${toString host.searxngPort}";
  };
in
{
  services.caddy.enable = true;

  # https://<name>.<domain> for every entry above, using the wildcard cert
  # from certs.nix
  services.caddy.virtualHosts = lib.mapAttrs' (
    name: target:
    lib.nameValuePair "${name}.${private.domain}" {
      useACMEHost = private.domain;
      extraConfig = "reverse_proxy ${target}";
    }
  ) services;

  # HTTPS on Tailscale only; the LAN keeps using http://<lanIp>:<port>
  networking.firewall.interfaces.tailscale0.allowedTCPPorts = [ 443 ];
}
