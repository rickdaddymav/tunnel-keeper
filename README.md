# tunnel-keeper

A small SSH tunnel manager for people who keep forgetting which ports are forwarded. Tunnels live in `config/tunnels.json` under a name, so starting one is just `bin/tunnel start db`.

Each entry has `local_port`, `remote_host`, `remote_port`, and an optional `host`. The tool writes pid files under `.run/` and refuses to start the same tunnel twice. Set `TUNNEL_DRY_RUN=1` to print the ssh command without opening anything.

```sh
bin/tunnel list
bin/tunnel start db
bin/tunnel stop db
```

Test it with `bash tests/test_registry.sh`.
