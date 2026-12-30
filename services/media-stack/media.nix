{ username, host, ... }:

{
  # Shared group for every media service (Jellyfin, Sonarr, Radarr, etc.).
  # A service joins it with: users.users.<name>.extraGroups = [ "media" ];
  users.groups.media = { };
  users.users.${username}.extraGroups = [ "media" ];

  # Create the folders if missing. The setgid bit (the 2 in 2775) makes new
  # files belong to the media group.
  systemd.tmpfiles.rules = [
    "d ${host.mediaDir}           2775 ${username} media -"
    "d ${host.mediaDir}/tv        2775 ${username} media -"
    "d ${host.mediaDir}/movies    2775 ${username} media -"
    "d ${host.mediaDir}/music     2775 ${username} media -"
    "d ${host.mediaDir}/books     2775 ${username} media -"
    "d ${host.mediaDir}/audiobooks 2775 ${username} media -"
    "d ${host.mediaDir}/podcasts  2775 ${username} media -"
    "d ${host.mediaDir}/downloads 2775 ${username} media -"
  ];
}
