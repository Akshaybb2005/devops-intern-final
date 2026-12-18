# Deploy:  nomad job run -var="image_tag=<commit-sha>" nomad/nginx-app.nomad.hcl
variable "image_repo" {
  type        = string
  description = "Image repository on GHCR (lower-case)"
  default     = "ghcr.io/YOUR_GITHUB_USER/devops-intern-final"
}

variable "image_tag" {
  type        = string
  description = "Image tag to deploy (commit SHA). No default on purpose: never deploy an implicit 'latest'."
}

job "nginx-app" {
  datacenters = ["dc1"]
  type        = "service"

  update {
    max_parallel      = 1
    min_healthy_time  = "10s"
    healthy_deadline  = "2m"
    progress_deadline = "5m"
    health_check      = "checks"
    auto_revert       = true
  }

  group "web" {
    count = 1

    network {
      port "http" {
        to = 8080 # host port is allocated dynamically
      }
    }

    restart {
      attempts = 3
      interval = "5m"
      delay    = "15s"
      mode     = "fail"
    }

    reschedule {
      delay          = "30s"
      delay_function = "exponential"
      max_delay      = "10m"
      unlimited      = true
    }

    service {
      name = "nginx-app"
      port = "http"
      tags = ["nginx", "web"]

      check {
        type     = "http"
        path     = "/healthz"
        interval = "10s"
        timeout  = "2s"
      }
    }

    task "nginx" {
      driver = "docker"

      config {
        image = "${var.image_repo}:${var.image_tag}"
        ports = ["http"]

        # Picked up by Promtail's docker service discovery as labels
        labels {
          nomad_job      = "nginx-app"
          nomad_alloc_id = "${NOMAD_ALLOC_ID}"
          service        = "nginx-app"
        }
      }

      resources {
        cpu    = 100
        memory = 64
      }
    }
  }
}