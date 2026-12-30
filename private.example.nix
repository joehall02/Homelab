
# private.nix: private but non-secret values.
# Listed in .gitignore, so it never reaches GitHub; rsync still deploys it.
# Never put passwords or keys here.
#
# Shared values at the top, then one attribute set per machine. Modules get
# `private` (this whole file) and `host` (the set for the machine being built).
{
  # Your domain, for service names like jellyfin.home.example.com
  domain = "home.example.com";

  # LAN subnet allowed to reach services inside the VPN namespace
  lanSubnet = "192.168.1.0/24";

  hosts = {
    homelab = {
      # Where deploy.sh copies this repo
      repoDir = "/home/<user>/nixos-config";

      # Static LAN address of the homelab
      lanIp = "192.168.1.10";

      # Root folder for TV, movies and downloads
      mediaDir = "/srv/media";

      # qBittorrent web UI port
      qbittorrentWebuiPort = 8080;
      # Web UI password hash: the WebUI\Password_PBKDF2 value from
      # /var/lib/qBittorrent/qBittorrent/config/qBittorrent.conf, without quotes
      qbittorrentPasswordHash = "@ByteArray(salt==:hash==)";

      # Arr stack web UI ports
      sonarrPort = 8989;
      radarrPort = 7878;
      lidarrPort = 8686;
      prowlarrPort = 9696;
      navidromePort = 4533;
      shelfmarkPort = 8084;
      audiobookshelfPort = 8000;
      immichPort = 2283;

      # Where Immich stores uploaded photos and videos
      cameraRollDir = "/srv/photos";

      # Jellyfin web UI port. NixOS can't set it: change it in Jellyfin's
      # dashboard (Networking) first, then here to match
      jellyfinPort = 8096;

      # Open WebUI port. Its default of 8080 is taken by qBittorrent
      openWebuiPort = 8082;

      # SearXNG port
      searxngPort = 8888;

      # Beszel hub's public key
      beszelHubKey = "ssh-ed25519 AAAA...";
    };

    macmini = {
      # LAN address. The homelab's Open WebUI uses the models and voice served here
      ip = "192.168.1.20";
      # LM Studio, which serves the models for Open WebUI
      lmStudioPort = 1234;
      # Kokoro text to speech, for Open WebUI
      kokoroPort = 8880;
    };
  };
}
