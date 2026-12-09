> Prior to SHA 3a50c36 (Dec 8 2026)

A bug in my .zshrc logic kept a lot of zombie ssh-agent processes running.
See for yourself:

```bash
pgrep -lf ssh-agent | wc -l
pkill -x -u $USER ssh-agent
rm -rf ~/.ssh-agent-env
tmux kill-server
exit
```

Quit Ghostty (or your terminal). Relaunch and open 3 terminal windows. Run `!pgrep` and
it'll show just one instance, despite running 3 sessions.
