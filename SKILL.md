---
name: fix-claude-ios-session
description: Use when Claude iOS App is stuck on an old login session, opens with "Something went wrong", reinstalling the app does not help, or the user needs a Mac-based iPhone HTTP proxy to clear stale Claude session cookies.
---

# Fix Claude iOS Session

## Overview

Use a Mac-hosted mitmproxy instance to remove stale Claude iOS cookies (`sessionKey`, `routingHint`) from requests and expire them from responses. This is for clearing the user's own broken local login state, not for bypassing account restrictions.

## When to Use

- Claude iOS immediately shows `Something went wrong`.
- Deleting/reinstalling Claude iOS does not reset the bad login state.
- The user can put iPhone and Mac on the same Wi-Fi.
- The user accepts installing and trusting a local mitmproxy certificate on iPhone.

Do not use if the iPhone is only on cellular data or the same iPhone is providing hotspot to the Mac; iOS cannot set an HTTP proxy for cellular traffic.

## Workflow

1. Run the setup script:

```bash
$HOME/.agents/skills/fix-claude-ios-session/scripts/prepare_claude_ios_proxy.sh
```

2. If `launchctl bootstrap` or `ipconfig getifaddr en0` fails because of sandboxing or permissions, rerun the same command with escalation.

3. Read the script output. It prints the Mac Wi-Fi IP and proxy port.

4. Tell the user to configure iPhone:

```text
Wi-Fi -> current network -> HTTP Proxy -> Manual
Server: <printed Mac IP>
Port: 9091
```

5. If the iPhone has not trusted this mitmproxy certificate before, tell the user:

```text
Safari: http://mitm.it
Install iOS certificate
Settings -> General -> About -> Certificate Trust Settings
Trust the mitmproxy certificate
```

6. Ask the user to force quit Claude iOS and reopen it.

## Verification

Before saying the Mac side is ready, verify:

```bash
lsof -nP -iTCP:9091 -sTCP:LISTEN
launchctl print gui/$(id -u)/com.$(id -un).claude-cookie-reset-mitm
ipconfig getifaddr en0
```

Expected evidence:

- `mitmdump` is listening on `*:9091`.
- LaunchAgent state is `running`.
- `ipconfig` prints an IPv4 address for the current Wi-Fi.

## Troubleshooting

- `http://mitm.it` does not open: confirm the iPhone and Mac are on the same Wi-Fi, proxy server IP is current, and `9091` is listening.
- Claude still fails after certificate trust: inspect `~/claude_cookie_reset_mitm.log` and `~/claude_cookie_reset_mitm.err.log`.
- Mac IP changed after switching Wi-Fi: rerun the setup script and update iPhone proxy server.
- User used iPhone hotspot: switch both devices to a real Wi-Fi or to a second device's hotspot.

## Cleanup

To stop the Mac proxy:

```bash
launchctl bootout gui/$(id -u) "$HOME/Library/LaunchAgents/com.$(id -un).claude-cookie-reset-mitm.plist"
```
