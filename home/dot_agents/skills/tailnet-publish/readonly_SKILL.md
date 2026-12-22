---
name: tailnet-publish
description:
  'Share a URL, file, or dev server with the user over the tailnet. Covers
  Tailscale Serve, Caddy, Pitchfork portless URLs, and port ownership. Read
  this before the user must load anything served from the devbox VM.'
user-invocable: false
---

# tailnet-publish

The user's browser runs on another machine, so hand over a full HTTPS tailnet
URL, never a localhost one.

## Files and ad-hoc servers

Serve on loopback, then publish it on its own port with
`tailscale serve --bg --https=<port> <loopback-port>`. The host name is in
`tailscale status --json`.

- Pick a port in 8443–8499 that `tailscale serve status` shows is free. 8443 is
  T3 Code's, and a page published there would share its origin.
- Never use Serve's default, 443. Caddy owns it, so remove any Serve mapping
  you find there. Leave mappings on other ports to their owners.

## Dev servers

App dev servers get `https://<slug>.lab.sahandamini.dev`. Caddy terminates TLS
on the Tailscale IP and proxies to Pitchfork on loopback port 9443, so the
`:9443` URLs that Pitchfork prints don't work from another machine. The
certificate is public, so clients need no setup.

`wt switch --create` registers a URL for each new worktree of a repo with a
Worktrunk hook, and `wt remove` removes it. To register a checkout by hand, run
`pitchfork-register <slug> --daemon dev --dir <checkout-root>`. It turns the
slug into one DNS label (`app.worktree` becomes `app-worktree`), because the
wildcard certificate covers one level. If another checkout owns the slug, it
registers `<slug>-<hash>`: use the URL that it prints.
`pitchfork proxy status` lists every URL.

In a T3 Code checkout, use `vp run dev --share` instead.

Caddy runs as the `caddy-lab` system service with the config in
`home/dot_config/caddy-lab/Caddyfile.tmpl` of the dotfiles.
