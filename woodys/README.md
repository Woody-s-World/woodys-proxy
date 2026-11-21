# woodys-proxy

A fork of [CLIProxyAPI](https://github.com/router-for-me/CLIProxyAPI) set up as Woodys Workers' proxy for chat replies.
The Go code is upstream's, unchanged. This folder adds only how it runs on the server:

| File | |
|---|---|
| `setup-woodys-proxy.sh` | Builds the binary from this checkout and installs the user, the config and the service. Safe to run again |
| `woodys-proxy.service` | systemd unit: user `woody-proxy`, its folder `/var/lib/woodys-proxy` only, no privileges |
| `config.yaml.template` | `127.0.0.1:8317`, one API key, management API and panel off, no request logs |

## What it is for

The runner in woodys-workers asks every model the same way through it (`POST /v1/chat/completions`) and reads every answer
the same way (the text and `usage`), whether Claude or ChatGPT is behind it. It is signed in to the **same subscriptions**
as the Claude Code and Codex CLIs, so a reply costs the same share of the plan. Nothing falls back to a paid API.

Only chat replies of Allan, Vincent and the agents you made available in chat use it, and only when you tick **Send chat
replies through the proxy on the server** in Agents › the agent. They have no tools. Pipeline jobs, Dev and Steve stay
on the CLIs. See woodys-workers' `runner/README.md`, "The proxy for chat replies".

**Account risk.** Using a subscription's sign-in outside the official CLIs may not be allowed by Anthropic or OpenAI.
Try it on one agent first. Turning the box off sends replies through the CLI again.

## Install (Ubuntu, as an admin with sudo)

You need Go at the version in `go.mod` to build it.

```bash
git clone https://github.com/Woody-s-World/woodys-proxy.git && cd woodys-proxy
```

```bash
sudo woodys/setup-woodys-proxy.sh
```

The first run writes `/etc/woodys-proxy/config.yaml` with a new key and prints it. Then sign it in once to each
subscription, as `woody-proxy`. Both commands print a link: open it on your own computer.

```bash
sudo -u woody-proxy /opt/woodys-proxy/cli-proxy-api -config /etc/woodys-proxy/config.yaml -claude-login -no-browser
```

Claude sends you back to `http://localhost:54545/callback`. Either paste that address into the prompt it shows, or open
an SSH tunnel first as it explains (`ssh -L 54545:127.0.0.1:54545 you@server`).

```bash
sudo -u woody-proxy /opt/woodys-proxy/cli-proxy-api -config /etc/woodys-proxy/config.yaml -codex-device-login
```

ChatGPT gives you a code to enter at the link, so it needs no tunnel. The sign-ins are kept in
`/var/lib/woodys-proxy/auths`, readable only by `woody-proxy`, and refreshed by the proxy itself.

Check it, with the key from the config:

```bash
curl -s -H "Authorization: Bearer $(sudo awk '/api-keys:/{getline; gsub(/[ "-]/,""); print}' /etc/woodys-proxy/config.yaml)" http://127.0.0.1:8317/v1/models
```

Then point the runner at it. In `~/.config/woodys-runner.env` of `woody-runner`:

```
PROXY_URL=http://127.0.0.1:8317
PROXY_API_KEY=<the key from /etc/woodys-proxy/config.yaml>
```

```bash
sudo systemctl restart woodys-runner
```

`journalctl -u woodys-runner -n 5` shows `Proxy: Up at http://127.0.0.1:8317, N models.` If a model's id there differs
from the app's (for example `claude-haiku-5-5`), map it in the runner with `PROXY_MODELS={"claude-haiku-5-5":"<id>"}`.

## Updating

Pull upstream into this fork (GitHub's **Sync fork**, or `git pull https://github.com/router-for-me/CLIProxyAPI main`),
then run `sudo woodys/setup-woodys-proxy.sh` again. It keeps the config, its key and the sign-ins.

## Logs

`journalctl -u woodys-proxy`. What was asked and answered is never written (`request-log: false`). The chats stay in
Woodys Workers. Besides the providers, upstream's code looks up a few public hosts every three hours for the current
versions of the clients it imitates (you will see a warning if one is blocked). That is harmless and sends no chats.
