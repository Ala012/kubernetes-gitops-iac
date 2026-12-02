terraform {
  required_version = ">= 1.6"
  required_providers {
    kubernetes = { source = "hashicorp/kubernetes", version = "~> 2.33" }
    helm       = { source = "hashicorp/helm", version = "~> 2.16" }
    random     = { source = "hashicorp/random", version = "~> 3.6" }
  }
}

variable "kube_context" {
  type    = string
  default = "docker-desktop"
}

provider "kubernetes" {
  config_path    = "~/.kube/config"
  config_context = var.kube_context
}

provider "helm" {
  kubernetes {
    config_path    = "~/.kube/config"
    config_context = var.kube_context
  }
}

resource "kubernetes_namespace" "platform" {
  metadata { name = "task-platform" }
}

# Mot de passe Grafana généré, jamais écrit dans le dépôt
resource "random_password" "grafana" {
  length  = 24
  special = false
}

resource "kubernetes_secret" "grafana_admin" {
  metadata {
    name      = "grafana-admin"
    namespace = kubernetes_namespace.platform.metadata[0].name
  }
  data = { password = random_password.grafana.result }
}

# Argo CD installé via Helm : il synchronise ensuite k8s/ depuis GitHub
resource "helm_release" "argocd" {
  name             = "argocd"
  namespace        = "argocd"
  create_namespace = true
  repository       = "https://argoproj.github.io/argo-helm"
  chart            = "argo-cd"
  version          = "7.7.10"
}

output "grafana_password" {
  value     = random_password.grafana.result
  sensitive = true
}
