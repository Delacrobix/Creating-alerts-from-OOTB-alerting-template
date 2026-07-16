# NGINX OTel demo data

Generates the three data streams the `[Nginx OTel]` alerting rule templates
query, so the templates validate and fire against real data:

| Data stream                  | Source                          |
| ---------------------------- | ------------------------------- |
| `logs-nginx.access.otel-*`   | `filelog/nginx_access` receiver |
| `logs-nginx.error.otel-*`    | `filelog/nginx_error` receiver  |
| `metrics-nginxreceiver.otel-*` | `nginx` receiver (stub_status) |

The collector config is adapted from the
[integration setup](https://www.elastic.co/docs/reference/integrations/nginx_otel).

## Run

1. Start Docker Desktop.
2. Create an API key in Kibana: **Management > Stack Management > API keys**.
   Copy the **encoded** value.
3. `cp .env.example .env` and fill in `ELASTICSEARCH_URL` and
   `ELASTICSEARCH_API_KEY`.
4. `docker compose up -d`
5. Watch the collector: `docker compose logs -f otelcol`. A clean start is
   quiet. Auth or endpoint problems show up here as 401s or connection errors.

Verify the data landed, in Kibana Dev Tools:

```
GET logs-nginx.access.otel-*/_search
GET metrics-nginxreceiver.otel-*/_search
```

Everything reports `host.name: nginx-demo`, which is what the templates group by.

Stop with `docker compose down`, or `docker compose down -v` to also drop the
log and checkpoint volumes for a clean re-run.

## Traffic mix

`traffic.sh` runs 44 requests per cycle, then sleeps 30s: ~18% 5xx and ~5% 4xx.
The 5xx share counts both the 4 requests to `/boom` (500) and the 4 to
`/upstream-down`, which return 502 as well as writing `[error]` entries to the
error log. That sits well above the template's 5% default threshold.

The 5xx template needs >50 requests per host in its 15 minute window before it
evaluates, so give it a few minutes before expecting rows. Adjust the mix with
`OK_COUNT`, `ERROR_COUNT`, `NOT_FOUND_COUNT`, `UPSTREAM_FAIL_COUNT`, and
`CYCLE_SLEEP` in `docker-compose.yml`.

To push the 4xx rate over its 15% default threshold, raise `NOT_FOUND_COUNT`.

Endpoints, reachable on `http://localhost:8080` if you want to hit them by hand:

| Path             | Result                                 |
| ---------------- | -------------------------------------- |
| `/`              | 200                                    |
| `/missing`       | 404                                    |
| `/boom`          | 500                                    |
| `/upstream-down` | 502 plus an `[error]` error log entry  |
| `/nginx_status`  | stub_status, scraped every 10s         |

## Notes

- `allow all` on `/nginx_status` replaces the docs' `allow 127.0.0.1`, because
  the collector is a separate container. The port is not published outside the
  compose network.
- The images are deliberately Debian-based, not Alpine. Alpine images fail with
  `exec format error` on some Docker Desktop installs; `busybox` is fine because
  it is statically linked.
- `otelcol` runs as `user: "0:0"` so the filelog receivers can write their read
  checkpoints to the `file_storage` volume.
- Logs go to `/var/log/nginx-demo`, not `/var/log/nginx`. The stock nginx image
  symlinks the latter to stdout/stderr, which `filelog` cannot tail.
- Both containers set `hostname: nginx-demo` so `host.name` is stable.
