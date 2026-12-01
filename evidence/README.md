# CS 454 run evidence

Recorded November 30, 2026 (Central). The terminal blocks below contain excerpts from the same local Docker run.

## Setup and first apply

```text
$ docker build -t cs454-project3-api:1.0 ./app
#8 naming to docker.io/library/cs454-project3-api:1.0 done

$ terraform init -no-color -input=false
- Installed kreuzwerker/docker v4.6.0 (self-signed, key ID 0DCE698927DAF8EC)
Terraform has been successfully initialized!

$ terraform fmt -check -diff
(no output, exit 0)

$ terraform validate -no-color
Success! The configuration is valid.

$ terraform plan -no-color -input=false -out=initial.tfplan
Plan: 5 to add, 0 to change, 0 to destroy.

$ terraform apply -no-color -input=false initial.tfplan
Apply complete! Resources: 5 added, 0 changed, 0 destroyed.
endpoint = "http://127.0.0.1:8080"

$ terraform state list
data.docker_image.api
docker_container.api
docker_container.redis
docker_image.redis
docker_network.app
docker_volume.redis_data
```

## Port change and persistence

Changing `host_port` from 8080 to 8081 replaced only the API. Its first request on the new port started the local counter at 1 and took the Redis counter from 2 to 3. [Full port-change plan](port-change-plan.txt)

```text
$ terraform plan -no-color -input=false -var=host_port=8081 -out=change.tfplan
  # docker_container.api must be replaced
          ~ external = 8080 -> 8081 # forces replacement
Plan: 1 to add, 0 to change, 1 to destroy.

$ terraform apply -no-color -input=false change.tfplan
Apply complete! Resources: 1 added, 0 changed, 1 destroyed.
endpoint = "http://127.0.0.1:8081"
```

| Check | Before (8080) | After (8081) |
| --- | --- | --- |
| API container ID (first 12) | `3fb735375148` | `e441116268c4` |
| Redis container ID (first 12) | `58168d07449a` | `58168d07449a` |
| Redis volume and mount | `cs454-p3-dev-data at /data` | `cs454-p3-dev-data at /data` |
| Volume creation time (UTC) | `2026-12-01T03:49:15Z` | `2026-12-01T03:49:15Z` |
| HTTP `localCount` | `1, 2` | `1, 2` |
| HTTP `redisCount` | `1, 2` | `3, 4` |

<details>
<summary>Before — Docker inspection and both HTTP responses</summary>

```text
$ docker inspect --format '{{.Name}} {{.Id}} networks={{range $name, $settings := .NetworkSettings.Networks}}{{$name}} {{end}}ports={{json .HostConfig.PortBindings}}' cs454-p3-dev-api cs454-p3-dev-redis
/cs454-p3-dev-api 3fb735375148135ec29cb9f6657938dc38b834b5c8020f5915e3efb991aec79d networks=cs454-p3-dev ports={"3000/tcp":[{"HostIp":"127.0.0.1","HostPort":"8080"}]}
/cs454-p3-dev-redis 58168d07449ab17949afe9598bd6bb03a69fd15534ed142958682d57eba49b32 networks=cs454-p3-dev ports={}

$ docker volume inspect --format '{{.Name}} created={{.CreatedAt}}' cs454-p3-dev-data
cs454-p3-dev-data created=2026-12-01T03:49:15Z

$ docker inspect --format '{{range .Mounts}}{{.Name}} -> {{.Destination}}{{end}}' cs454-p3-dev-redis
cs454-p3-dev-data -> /data

$ curl -fsS --retry 5 --retry-connrefused http://127.0.0.1:8080
{
  "service": "cs454-p3-dev-api",
  "hostname": "3fb735375148",
  "pid": 1,
  "localCount": 1,
  "redisCount": 1,
  "redisHost": "cs454-p3-dev-redis",
  "redisError": null,
  "path": "/",
  "timestamp": "2026-12-01T03:49:31.641Z"
}

$ curl -fsS --retry 5 --retry-connrefused http://127.0.0.1:8080
{
  "service": "cs454-p3-dev-api",
  "hostname": "3fb735375148",
  "pid": 1,
  "localCount": 2,
  "redisCount": 2,
  "redisHost": "cs454-p3-dev-redis",
  "redisError": null,
  "path": "/",
  "timestamp": "2026-12-01T03:49:31.708Z"
}
```

</details>

<details>
<summary>After — Docker inspection and both HTTP responses</summary>

```text
$ docker inspect --format '{{.Name}} {{.Id}} networks={{range $name, $settings := .NetworkSettings.Networks}}{{$name}} {{end}}ports={{json .HostConfig.PortBindings}}' cs454-p3-dev-api cs454-p3-dev-redis
/cs454-p3-dev-api e441116268c4bcdc13e34bacb2129c3bb109954d5273be7d46ff543bd4e1fe55 networks=cs454-p3-dev ports={"3000/tcp":[{"HostIp":"127.0.0.1","HostPort":"8081"}]}
/cs454-p3-dev-redis 58168d07449ab17949afe9598bd6bb03a69fd15534ed142958682d57eba49b32 networks=cs454-p3-dev ports={}

$ docker volume inspect --format '{{.Name}} created={{.CreatedAt}}' cs454-p3-dev-data
cs454-p3-dev-data created=2026-12-01T03:49:15Z

$ docker inspect --format '{{range .Mounts}}{{.Name}} -> {{.Destination}}{{end}}' cs454-p3-dev-redis
cs454-p3-dev-data -> /data

$ curl -fsS --retry 5 --retry-connrefused http://127.0.0.1:8081
{
  "service": "cs454-p3-dev-api",
  "hostname": "e441116268c4",
  "pid": 1,
  "localCount": 1,
  "redisCount": 3,
  "redisHost": "cs454-p3-dev-redis",
  "redisError": null,
  "path": "/",
  "timestamp": "2026-12-01T03:49:36.686Z"
}

$ curl -fsS --retry 5 --retry-connrefused http://127.0.0.1:8081
{
  "service": "cs454-p3-dev-api",
  "hostname": "e441116268c4",
  "pid": 1,
  "localCount": 2,
  "redisCount": 4,
  "redisHost": "cs454-p3-dev-redis",
  "redisError": null,
  "path": "/",
  "timestamp": "2026-12-01T03:49:36.746Z"
}
```

</details>

## Destroy and cleanup

Destroy removed the named volume and its data. The final state list was empty, and Docker confirmed the containers, network, volume, and Redis image tag were gone. The separately built API image stayed on the machine.

```text
$ terraform destroy -auto-approve -input=false -no-color -var=host_port=8081
Plan: 0 to add, 0 to change, 5 to destroy.
Destroy complete! Resources: 5 destroyed.

$ terraform state list
(no output, exit 0)

$ docker ps -a --filter name=cs454-p3-dev --format '{{.Names}}'
(no output, exit 0)

$ docker network ls --filter name=cs454-p3-dev --format '{{.Name}}'
(no output, exit 0)

$ docker volume ls --filter name=cs454-p3-dev-data --format '{{.Name}}'
(no output, exit 0)

$ docker image ls redis:7-alpine --format '{{.Repository}}:{{.Tag}}'
(no output, exit 0)

$ docker image ls cs454-project3-api:1.0 --format '{{.Repository}}:{{.Tag}}'
cs454-project3-api:1.0
```
