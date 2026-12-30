{
  services.tailscale = {
    enable = true;
    # Tailscale's own UDP port, for direct connections between devices
    openFirewall = true;
  };
}
