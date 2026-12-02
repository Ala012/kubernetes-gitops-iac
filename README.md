# Kubernetes, Infrastructure as Code et GitOps

[![Validate](https://github.com/Ala012/kubernetes-gitops-iac/actions/workflows/validate.yml/badge.svg)](https://github.com/Ala012/kubernetes-gitops-iac/actions/workflows/validate.yml)
![Kubernetes](https://img.shields.io/badge/Kubernetes-326CE5?logo=kubernetes&logoColor=white)
![Terraform](https://img.shields.io/badge/Terraform-844FBA?logo=terraform&logoColor=white)
![Argo CD](https://img.shields.io/badge/Argo%20CD-EF7B4D?logo=argo&logoColor=white)
![Grafana](https://img.shields.io/badge/Grafana-F46800?logo=grafana&logoColor=white)

Déploiement de l'API [cicd-docker-api](https://github.com/Ala012/cicd-docker-api) sur Kubernetes, avec mise à l'échelle automatique, supervision Prometheus et Grafana, et livraison GitOps : le cluster se synchronise seul sur ce dépôt.

## Architecture

```mermaid
flowchart TB
    tf[Terraform] -->|crée| ns[Namespace task-platform]
    tf -->|génère| secret[Secret Grafana<br/>mot de passe aléatoire]
    tf -->|installe via Helm| argo[Argo CD]
    git[(Ce dépôt GitHub<br/>dossier k8s/)] -->|surveillé par| argo
    argo -->|synchronise| cluster
    subgraph cluster[Cluster Kubernetes]
      api[task-api<br/>2 à 6 pods, HPA] --> svc[Service]
      prom[Prometheus<br/>découverte des pods] -->|scrape /metrics| api
      graf[Grafana :30300] --> prom
    end
```

## Contenu

| Dossier | Rôle |
|---|---|
| [`k8s/`](k8s) | manifests Kustomize : API, Prometheus (RBAC minimal), Grafana provisionné |
| [`terraform/`](terraform) | namespace, secret Grafana, installation d'Argo CD par Helm |
| [`argocd/`](argocd) | `Application` Argo CD avec synchronisation automatique, `prune` et `selfHeal` |

## Déploiement

Prérequis : un cluster local (Kubernetes de Docker Desktop, Minikube ou Kind), `kubectl`, `terraform`.

```bash
# 1. Infrastructure : namespace, secret, Argo CD
cd terraform
terraform init && terraform apply

# 2. Livraison GitOps : Argo CD applique k8s/ et le garde synchronisé
kubectl apply -f ../argocd/application.yaml

# 3. Accès
terraform output -raw grafana_password      # mot de passe admin
# Grafana : http://localhost:30300
```

Sans Argo CD :

```bash
kubectl create namespace task-platform
kubectl -n task-platform create secret generic grafana-admin --from-literal=password='<mot-de-passe>'
kubectl apply -k k8s
```

## Points clés

- **Haute disponibilité** : 2 réplicas minimum, `PodDisruptionBudget`, sondes `readiness` et `liveness`.
- **Mise à l'échelle** : `HorizontalPodAutoscaler` de 2 à 6 pods au-delà de 70 % de CPU.
- **Sécurité** : pods non-root, `allowPrivilegeEscalation: false`, capacités Linux retirées, limites CPU et mémoire. Prometheus n'a qu'un `Role` en lecture sur les pods de son namespace.
- **Aucun secret dans Git** : Terraform génère le mot de passe Grafana et le stocke dans un `Secret`.
- **Découverte automatique** : Prometheus trouve les pods par leurs annotations `prometheus.io/*`, sans configuration à modifier quand le HPA ajoute des pods.
- **GitOps** : un commit sur `k8s/` suffit à mettre à jour le cluster ; une modification manuelle du cluster est annulée (`selfHeal`).

## Validation continue

[`.github/workflows/validate.yml`](.github/workflows/validate.yml) vérifie à chaque push :
- le rendu Kustomize et la conformité des manifests aux schémas Kubernetes (`kubeconform --strict`) ;
- le formatage et la validité de la configuration Terraform (`terraform fmt -check`, `terraform validate`).
