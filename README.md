# CS 454 Project 3 — API and Redis with Terraform

This project runs the Exercise 03 app on local Docker. Each request adds one to two counters. The API keeps `localCount` in memory. Redis keeps `redisCount` so it survives replacing the API.

```text
curl → 127.0.0.1:8080 → API :3000 ── private Docker network ──→ Redis :6379
                                                                    │
                                                              volume at /data
```

Only the API publishes a host port. It finds Redis by container name through `REDIS_HOST`. Terraform starts Redis first. If a request comes in before Redis is ready, try again and check that the response shows `redisError: null`.

## Run it

Start Docker with Linux containers. Run these commands from the project folder with Terraform 1.5+ and curl installed. The first run needs internet access for the provider and images. The test used Docker 29.7.2, Terraform 1.14.0, Docker provider 4.6.0, and curl 8.7.1 on macOS.

```sh
docker build -t cs454-project3-api:1.0 ./app
cp terraform.tfvars.example terraform.tfvars
terraform init
terraform fmt -check
terraform validate
terraform plan -out=initial.tfplan
terraform apply initial.tfplan
terraform state list
terraform output endpoint
curl -fsS "$(terraform output -raw endpoint)"
curl -fsS "$(terraform output -raw endpoint)"
```

In `terraform.tfvars`, `host_port` sets the local port, `environment` labels the resources, and `network_subnet` sets the private network range. The example uses port 8080, the label `dev`, and `10.254.45.0/24`. Pick a free port and a subnet that doesn't overlap your existing networks.

[Setup and first apply output](evidence/README.md#setup-and-first-apply)

## Change the port and check the counters

```sh
terraform plan -var='host_port=8081' -out=change.tfplan
terraform apply change.tfplan
terraform output endpoint
curl -fsS "$(terraform output -raw endpoint)"
curl -fsS "$(terraform output -raw endpoint)"
```

| Two requests at each port | API counter | Redis counter |
| --- | --- | --- |
| Before, on 8080 | 1, 2 | 1, 2 |
| After, on 8081 | 1, 2 | 3, 4 |

Docker sets port bindings when it creates a container, so changing the port replaced the API. Its counter started over at 1. The Redis container ID and volume creation time stayed the same, and the next Redis count was 3. [Port change and persistence evidence](evidence/README.md#port-change-and-persistence)

A test of Redis disk persistence would save the current count to the volume, replace just the Redis container, and mount the same volume again. Reading the `requests` key before the next HTTP request should give the saved count.

## State and cleanup

The `.tf` files describe what should exist. State records which Docker objects Terraform manages. Here that's the two containers, Redis image, network, and volume. The API image is a lookup because it was built separately. If the API container is deleted by hand, the next plan shows Terraform will recreate it.

```sh
terraform destroy -var='host_port=8081'
terraform state list
docker ps -a --filter name=cs454-p3-dev --format '{{.Names}}'
docker network ls --filter name=cs454-p3-dev --format '{{.Name}}'
docker volume ls --filter name=cs454-p3-dev-data --format '{{.Name}}'
```

Enter `yes` to confirm. Destroy removed all five resources, including the volume and its counter data. The final state list was empty. The API image stayed on the machine. [Destroy and cleanup evidence](evidence/README.md#destroy-and-cleanup)

## Compose and cloud equivalents

In Exercise 03, Docker Compose started the API and Redis together. With Terraform, the plan showed exactly which container the port change would replace before it happened.

| What the cloud service does | AWS example | Azure example |
| --- | --- | --- |
| Runs the API image and starts a new instance when needed | ECS on Fargate | Azure Container Apps |
| Keeps Redis on a private network and limits who can connect | VPC private subnet and security group | Virtual network subnet and network security group |
| Keeps saved Redis data when the machine running Redis is replaced | EBS volume on a Redis VM | Managed Disk on a Redis VM |
| Gives clients one address that routes HTTP requests to the API | Application Load Balancer | Container Apps HTTP ingress |

## Sources and assistance

The app and Dockerfile came from the [course starter](https://github.com/UAH-Computer-Science/cs454-Course-Exercises/tree/c949cdfdf7d8f43a9f52917c4a941215ea4876c8/project-3-starter). The project follows [Exercise 03](https://github.com/UAH-Computer-Science/cs454-Course-Exercises/tree/c949cdfdf7d8f43a9f52917c4a941215ea4876c8/exercise-03-compose-services) and the [Exercise 06 Terraform examples](https://github.com/UAH-Computer-Science/cs454-Course-Exercises/tree/c949cdfdf7d8f43a9f52917c4a941215ea4876c8/exercise-06-terraform-iac). I used OpenAI Codex to write the Terraform configuration and README, run the tests, and collect the logs in `evidence/`.
