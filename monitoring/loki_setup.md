# Loki setup record

## 1. How the stack was started

```sh
docker compose -f monitoring/docker-compose.yaml up -d
docker compose -f monitoring/docker-compose.yaml ps
curl -s localhost:3100/ready          # "ready" once Loki is up
```

📋 PASTE `docker compose ps` and the `/ready` response.

## 2. Label set

| Label | Source |
|-------|--------|
| `container` | Docker container name (`__meta_docker_container_name`) |
| `job` | `nomad_job` container label set by the Nomad job (default `docker` for non-Nomad containers) |
| `nomad_alloc_id` | `nomad_alloc_id` container label (`${NOMAD_ALLOC_ID}`) |
| `service` | `service` container label (`nginx-app`) |
| `method`, `status` | parsed from the NGINX access line by a Promtail regex stage (job `nginx-app` only) |

When testing without Nomad (plain `docker run`), add the labels by hand:
`docker run -d --name nginx-app -p 8080:8080 --label nomad_job=nginx-app --label service=nginx-app devops-intern-final:local`.

## 3. Generate traffic

```sh
for i in 1 2 3; do curl -s -o /dev/null localhost:8080/; done
for i in 1 2 3; do curl -s -o /dev/null localhost:8080/does-not-exist; done
```

## 4. LogQL queries (Grafana → Explore → Loki)

```logql
{job="nginx-app"}                              # all app logs
{job="nginx-app", status!="200"}               # non-200 responses (label from pipeline)
{job="nginx-app"} |~ `" (404|5[0-9]{2}) `      # same via line filter, no label needed
sum by (status) (count_over_time({job="nginx-app"}[5m]))
```

📋 PASTE the results and add the screenshot: `![Explore](../docs/screenshots/grafana-explore.png)`

## 5. Problems and resolutions

📋 Record the real ones. Typical ones to check for:

* Promtail has no targets → confirm the Docker socket mount and `http://localhost:9080/targets`.
* `status` label missing → container lacks the `nomad_job=nginx-app` label so the `match` stage did not run.
* Loki rejects config → schema must be `v13` + `tsdb` for Loki 3.x with `allow_structured_metadata`.
