variable "host_port" {
  description = "Host port for the HTTP API. Choose a free, unprivileged local port."
  type        = number
  default     = 8080
}

variable "environment" {
  description = "A short label to distinguish your local stack (example: dev)."
  type        = string
  default     = "dev"
}

variable "network_subnet" {
  description = "Unused private IPv4 subnet for the project's Docker network."
  type        = string
  default     = "10.254.45.0/24"
}
