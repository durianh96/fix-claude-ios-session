#!/usr/bin/env bash
set -euo pipefail

LABEL="com.$(id -un).claude-cookie-reset-mitm"
PORT="${PORT:-9091}"
WIFI_DEVICE="${WIFI_DEVICE:-en0}"
HOME_DIR="${HOME}"
SUPPORT_DIR="${HOME_DIR}/.local/share/claude-ios-session-proxy"
ADDON_PATH="${SUPPORT_DIR}/claude_cookie_reset_mitm.py"
PLIST_PATH="${HOME_DIR}/Library/LaunchAgents/${LABEL}.plist"
STDOUT_LOG="${HOME_DIR}/claude_cookie_reset_mitm.log"
STDERR_LOG="${HOME_DIR}/claude_cookie_reset_mitm.err.log"
MITMDUMP="$(command -v mitmdump || true)"
UID_VALUE="$(id -u)"

if ! command -v brew >/dev/null 2>&1; then
  echo "ERROR: Homebrew is required to install mitmproxy." >&2
  exit 1
fi

if [[ -z "${MITMDUMP}" || ! -x "${MITMDUMP}" ]]; then
  brew install mitmproxy
  MITMDUMP="$(command -v mitmdump || true)"
fi

if [[ -z "${MITMDUMP}" || ! -x "${MITMDUMP}" ]]; then
  echo "ERROR: mitmdump was not found after installing mitmproxy." >&2
  exit 1
fi

mkdir -p "${SUPPORT_DIR}" "${HOME_DIR}/Library/LaunchAgents"

cat > "${ADDON_PATH}" <<'PY'
from mitmproxy import http


CLAUDE_DOMAINS = (
    "claude.ai",
    "claude.com",
    "anthropic.com",
    "a-api.anthropic.com",
)

COOKIE_NAMES = ("sessionKey", "routingHint")


def _is_claude_host(host: str) -> bool:
    host = (host or "").lower()
    return any(host == domain or host.endswith("." + domain) for domain in CLAUDE_DOMAINS)


def _strip_cookie_header(cookie_header: str) -> str:
    parts = []
    for item in cookie_header.split(";"):
        item = item.strip()
        if not item:
            continue
        if any(item.startswith(name + "=") for name in COOKIE_NAMES):
            continue
        parts.append(item)
    return "; ".join(parts)


def request(flow: http.HTTPFlow) -> None:
    if not _is_claude_host(flow.request.pretty_host):
        return

    cookie_header = flow.request.headers.get("cookie")
    if not cookie_header:
        return

    stripped = _strip_cookie_header(cookie_header)
    if stripped:
        flow.request.headers["cookie"] = stripped
    else:
        del flow.request.headers["cookie"]


def response(flow: http.HTTPFlow) -> None:
    if not _is_claude_host(flow.request.pretty_host):
        return

    for name in COOKIE_NAMES:
        flow.response.headers.add(
            "set-cookie",
            f"{name}=; Path=/; Max-Age=0; Secure; HttpOnly; SameSite=Lax",
        )
PY

cat > "${PLIST_PATH}" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN"
  "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key>
  <string>${LABEL}</string>
  <key>ProgramArguments</key>
  <array>
    <string>${MITMDUMP}</string>
    <string>-q</string>
    <string>--listen-host</string>
    <string>0.0.0.0</string>
    <string>--listen-port</string>
    <string>${PORT}</string>
    <string>-s</string>
    <string>${ADDON_PATH}</string>
  </array>
  <key>RunAtLoad</key>
  <true/>
  <key>KeepAlive</key>
  <true/>
  <key>StandardOutPath</key>
  <string>${STDOUT_LOG}</string>
  <key>StandardErrorPath</key>
  <string>${STDERR_LOG}</string>
  <key>WorkingDirectory</key>
  <string>${HOME_DIR}</string>
</dict>
</plist>
PLIST

plutil -lint "${PLIST_PATH}" >/dev/null
python3 -m py_compile "${ADDON_PATH}"

if launchctl print "gui/${UID_VALUE}/${LABEL}" >/dev/null 2>&1; then
  launchctl bootout "gui/${UID_VALUE}" "${PLIST_PATH}" >/dev/null 2>&1 || true
fi

launchctl bootstrap "gui/${UID_VALUE}" "${PLIST_PATH}"

sleep 1
MAC_IP="$(ipconfig getifaddr "${WIFI_DEVICE}")"

if ! lsof -nP -iTCP:${PORT} -sTCP:LISTEN >/dev/null; then
  echo "ERROR: mitmdump is not listening on port ${PORT}." >&2
  echo "Check ${STDERR_LOG}" >&2
  exit 1
fi

echo "Mac proxy is ready."
echo "Server: ${MAC_IP}"
echo "Port: ${PORT}"
echo "iPhone certificate URL: http://mitm.it"
echo "Logs: ${STDOUT_LOG} ${STDERR_LOG}"
