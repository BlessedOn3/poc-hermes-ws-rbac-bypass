# CVE — hermes-control-interface WebSocket RBAC Bypass + File Write

**Severity:** Critical (CVSS 3.1: 9.9) / High (CVSS 3.1: 7.5)  
**Affected:** xaspx/hermes-control-interface (latest)  
**Reporter:** Mateus Gama (theblessone.sec@gmail.com)  
**Disclosure:** Coordinated — 2026-05-25  

---

## Vulnerabilities

### FINDING-01 — WebSocket Terminal RBAC Bypass (CVSS 9.9)

The WebSocket handler at `/ws` processes `terminal-input` messages from **any authenticated
user** without checking the `terminal` permission. The REST API (`POST /api/terminal/exec`)
correctly enforces `requirePerm('terminal.exec')`, but the WebSocket path was overlooked.

**Root cause** — `src/server.js` line ~5083:
```javascript
// Only checks socket.authed — no RBAC check
if (msg.type === 'terminal-input' && socket.authed) {
    const session = ensureTerminalSession();
    if (session.proc) session.proc.write(data);   // shared PTY
}
```

**Aggravating factors:**
- The terminal session is a **singleton shared by all clients** — a viewer injects into the admin's active shell
- Upon connection, the full terminal history buffer is sent to all authenticated users

### FINDING-02 — File Write Missing Permission Check (CVSS 7.5)

`POST /api/file` applies CSRF validation but is missing `requirePerm('files.write')`.
A viewer with `files.read` can overwrite any file within the configured explorer roots.

**Root cause** — `src/server.js` line ~2792:
```javascript
app.post('/api/file', requireCsrf, (req, res) => {   // missing requirePerm('files.write')
  const result = writeFileSafe(filePath, content);
  return res.json({ ok: true, ...result });
});
```

---

## Proof of Concept

### FINDING-01 — Viewer executes OS commands

```bash
# Install dependency
pip install websockets requests

# Run PoC
python3 poc/ws_rbac_bypass.py http://target:3000 viewer viewer123
```

Expected output:
```
[+] Logged in as: viewer
[+] WebSocket connected
[+] Terminal history received (admin session hijacked)
[+] Command output: uid=1000(ubuntu) gid=1000(ubuntu)
```

### FINDING-02 — Viewer overwrites protected file

```bash
bash poc/file_write_bypass.sh http://target:3000 viewer viewer123
```

---

## Payloads

| File | Description |
|------|-------------|
| `payloads/reverse_shell.txt` | Bash reverse shell command to inject via terminal |
| `payloads/malicious_profile.json` | Overwrites Hermes gateway profile |

---

## Remediation

**FINDING-01:** Add RBAC check in the WebSocket message handler:
```javascript
if (msg.type === 'terminal-input' && socket.authed) {
  if (!socket.hciUser?.permissions?.['terminal']) {
    socket.send(JSON.stringify({ type: 'error', error: 'permission required: terminal' }));
    return;
  }
  // ... existing write
}
```

**FINDING-02:** Add `requirePerm('files.write')`:
```javascript
app.post('/api/file', requireCsrf, requirePerm('files.write'), (req, res) => { ... });
```

---

## Timeline

| Date | Event |
|------|-------|
| 2026-05-25 | Vulnerabilities discovered |
| 2026-05-25 | DM sent to maintainer @bayendor on X |
| 2026-05-27 | GitHub issue opened (maintainer did not respond) |
