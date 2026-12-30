{
  # Decrypt using the machine's SSH host key. Each machine sets its own
  # sops.defaultSopsFile.
  sops.age.sshKeyPaths = [ "/etc/ssh/ssh_host_ed25519_key" ];
}
