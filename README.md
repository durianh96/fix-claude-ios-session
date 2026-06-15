# Fix Claude iOS Session

Codex Skill for clearing a stale Claude iOS local login session by running a Mac-hosted mitmproxy that removes `sessionKey` and `routingHint` cookies for Claude/Anthropic domains.

This is for resetting your own broken local session state. It is not for bypassing account restrictions.

## Install

Clone this repo into your Codex skills directory:

```bash
mkdir -p "$HOME/.agents/skills"
git clone https://github.com/durianh96/fix-claude-ios-session.git "$HOME/.agents/skills/fix-claude-ios-session"
```

## Run

```bash
$HOME/.agents/skills/fix-claude-ios-session/scripts/prepare_claude_ios_proxy.sh
```

Then set the iPhone Wi-Fi HTTP proxy to the printed `Server` and `Port`, open `http://mitm.it` on the iPhone, install/trust the mitmproxy certificate, and force quit/reopen Claude iOS.

See `SKILL.md` for the full workflow and troubleshooting notes.
