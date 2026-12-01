# PROJECT 3 STARTER: student work begins here.
#
# Use the Docker provider declared in versions.tf to provision the existing
# application with Redis. Do not use docker compose up for the submitted stack.
#
# Requirements:
#   1. A private Docker network shared by the API and Redis.
#   2. A named Docker volume for Redis data.
#   3. A Redis 7-alpine image and running Redis container attached to the network.
#   4. The prebuilt cs454-project3-api:1.0 image and running API container.
#   5. API environment: REDIS_HOST must resolve to the Redis container on
#      the shared Docker network; SERVICE_NAME can identify your environment.
#   6. Publish only the API's internal port 3000 to var.host_port.
#   7. No Redis host port publication.
#
# Consult Exercise 06 for Terraform resource syntax and lifecycle.

resource "docker_network" "app" {
  name = "cs454-p3-${var.environment}"

  ipam_config {
    subnet  = var.network_subnet
    gateway = cidrhost(var.network_subnet, 1)
  }
}

resource "docker_volume" "redis_data" {
  name = "cs454-p3-${var.environment}-data"
}

data "docker_image" "api" {
  name = "cs454-project3-api:1.0"
}

resource "docker_image" "redis" {
  name = "redis:7-alpine"
}

resource "docker_container" "redis" {
  name  = "cs454-p3-${var.environment}-redis"
  image = docker_image.redis.image_id

  networks_advanced {
    name = docker_network.app.name
  }

  volumes {
    volume_name    = docker_volume.redis_data.name
    container_path = "/data"
  }
}

# NOTE: An API container depends on Redis DNS availability and eventual
# readiness. Explain startup ordering / retry behavior in your README.
resource "docker_container" "api" {
  name  = "cs454-p3-${var.environment}-api"
  image = data.docker_image.api.id
  env = [
    "REDIS_HOST=${docker_container.redis.name}",
    "SERVICE_NAME=cs454-p3-${var.environment}-api",
  ]

  networks_advanced {
    name = docker_network.app.name
  }

  ports {
    ip       = "127.0.0.1"
    internal = 3000
    external = var.host_port
  }
}
