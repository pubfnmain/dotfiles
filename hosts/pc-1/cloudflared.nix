# Cloudflare Tunnel: *.pc-1.pubfnmain.com -> caddy on localhost, which routes by Host header.
# One-time setup (not declarative): `cloudflared tunnel login`, `cloudflared tunnel create pc-1`,
# `cloudflared tunnel route dns pc-1 '*.pc-1.pubfnmain.com'`, then move the generated
# ~/.cloudflared/<id>.json to credentialsFile below. The unit reads it via LoadCredential, so root-owned 0600 is fine.
{ ... }:
let
  tunnelId = "TUNNEL_ID";
in
{
  services.cloudflared = {
    enable = true;
    tunnels.${tunnelId} = {
      credentialsFile = "/etc/cloudflared/pc-1.json";
      ingress."*.pc-1.pubfnmain.com" = "http://localhost:80";
      default = "http_status:404";
    };
  };

  # Cloudflare terminates TLS, so sites are plain http; port 80 stays closed in the firewall.
  # Add a service with e.g.:
  #   virtualHosts."http://foo.pc-1.pubfnmain.com".extraConfig = "reverse_proxy localhost:3000";
  services.caddy.enable = true;
}
