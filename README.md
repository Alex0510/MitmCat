# MitmCat iOS capture app

A minimal iOS Network Extension app with an embedded Go HTTP/HTTPS MITM proxy.

- The Packet Tunnel extension creates a local loopback tunnel and configures
  `NEProxySettings` so HTTP/HTTPS connections use a proxy running inside the
  extension at `127.0.0.1:19090`.
- The Go proxy forwards requests upstream, captures method/URL/status/headers
  and body previews, and exposes them to the app through the extension message
  channel.
- HTTPS uses the CVE-2026-114015 malformed-leaf certificate trick (the same
  idea as mitmproxy PR #8731 / `--boringfail`), so it works without installing
  a CA on vulnerable iOS versions.
- No WireGuard and no external mitmproxy process are required.

## Scope / limitations

- This intercepts HTTP/HTTPS traffic that respects the system proxy. Apps using
  custom sockets, raw TCP/UDP, or QUIC bypass the proxy and are not captured.
- On iOS versions with the CVE-2026-114015 fix, the malformed-leaf TLS
  handshake fails. Install and trust the mitmproxy CA and switch the proxy to a
  normal generated leaf if you need to support patched iOS versions.
- Non-443 CONNECT requests and hosts whose upstream certificate chain cannot be
  fetched are passed through as plain TCP tunnels.

## Build

Requirements: Xcode 15+, iOS 16+, Go 1.22+.

```bash
xcodegen generate
open MitmCat.xcodeproj
```

Set your development team and a unique bundle identifier for both `MitmCat`
and `PacketTunnel`. The extension bundle ID must be `<app-bundle-id>.tunnel`;
if you change it, update `TunnelManager.providerBundleIdentifier` as well.

Run the `MitmCat` scheme on your iPhone, allow the VPN configuration, tap
**Start VPN**, then open Safari or an app and pull to refresh / wait for the
capture list to update.

## Files

```text
MitmCat/        UIKit app: VPN control + capture list/detail UI
PacketTunnel/     NEPacketTunnelProvider + bridging header
MitmCatGo/      Embedded Go MITM proxy (built as libmitmcat_go.a)
Entitlements/     Network Extension entitlements
```
