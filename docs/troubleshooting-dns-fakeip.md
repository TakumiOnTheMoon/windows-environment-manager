# Troubleshooting: DNS Fake-IP hijacking breaks apps after enabling IPv6

Reusable SOP distilled from a real incident on this machine (2026-12). Generic; no machine-private data.

## Symptom pattern

- An app (e.g., WeChat desktop) fails to log in with a connection error **only while IPv6 is enabled**.
- Disabling IPv6 → login works; re-enabling IPv6 afterward → already-logged-in sessions keep working.
- Typical of proxy tools (Surge / Clash / mihomo / sing-box) running TUN mode with **fake-IP DNS hijacking**.

## Evidence checklist (all read-only)

1. Adapter DNS servers:
   ```powershell
   Get-DnsClientServerAddress -AddressFamily IPv6 | Where-Object {$_.ServerAddresses}
   ```
   Red flags: IPv6 DNS entries inside `2001:2::/48` (RFC 5180 benchmark prefix) or IPv4 DNS `198.18.0.0/15` — both are fake-IP pools, not real resolvers.

2. Resolve the failing app's domains:
   ```powershell
   Resolve-DnsName login.weixin.qq.com -Type AAAA
   Resolve-DnsName login.weixin.qq.com -Type A
   ```
   Red flags: AAAA returns a reserved/benchmark prefix (`2001:2::…`), A record empty → the system picks the fake IPv6 and connects to nothing.

3. Confirm the real nature of the prefix: `2001:2::/48` is documentation/benchmark reserved (RFC 5180); no real service routes there.

## Root cause

The proxy tool hijacks DNS and hands out fake-IPs. With IPv6 enabled, its IPv6 fake-IP pool/resolver is preferred, so direct-connect apps resolve to unreachable fake addresses.

## Fix (in the proxy tool, not the OS)

- Disable DNS hijacking for direct-connect domains, or add them to `always-real-ip` / DNS exclusion list (e.g., `*.qq.com`, `*.weixin.qq.com`).
- Alternatively set fake-IP to IPv4 only (`ipv6: false` in Clash-style configs) or turn off IPv6 inside the TUN settings.
- Afterward: `ipconfig /flushdns`, then verify:
  ```powershell
  Resolve-DnsName login.weixin.qq.com -Type AAAA
  ```
  Result must no longer start with `2001:2:`.

## Rollback

Restore the app's previous proxy/DNS settings; OS-side no change is required for diagnosis (all steps read-only).
