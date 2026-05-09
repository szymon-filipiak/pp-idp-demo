SHELL := /bin/bash
.DEFAULT_GOAL := help

CLUSTER_NAME   := idp-demo
ARGOCD_NS      := argocd
ARGOCD_VERSION := stable
REPO_URL       := https://github.com/szymon-filipiak/pp-idp-demo.git
REPO_BRANCH    := main

# ──────────────────────────────────────────────
# Full lifecycle
# ──────────────────────────────────────────────

.PHONY: up
up: colima cluster argocd configure ## Bootstrap everything end-to-end
	@echo ""
	@echo "============================================="
	@echo " IDP Demo is ready!"
	@echo " ArgoCD UI:  https://localhost:8443"
	@echo " Username:   admin"
	@echo " Password:   $$(kubectl -n $(ARGOCD_NS) get secret argocd-initial-admin-secret -o jsonpath='{.data.password}' | base64 -d)"
	@echo "============================================="
	@echo ""
	@echo "To add a new service:"
	@echo "  1. Create developer/<name>/values.yaml"
	@echo "  2. Commit and push to $(REPO_URL)"
	@echo "  3. ArgoCD will auto-discover and deploy it"

.PHONY: down
down: ## Teardown: delete kind cluster and stop colima
	@echo ">>> Deleting kind cluster..."
	-kind delete cluster --name $(CLUSTER_NAME)
	@echo ">>> Stopping colima..."
	-colima stop
	@echo ">>> Done."

# ──────────────────────────────────────────────
# Individual targets
# ──────────────────────────────────────────────

.PHONY: colima
colima: ## Start colima (Docker runtime for macOS)
	@if colima status 2>/dev/null | grep -q "Running"; then \
		echo ">>> Colima is already running"; \
	else \
		echo ">>> Starting colima..."; \
		colima start --cpu 4 --memory 8 --disk 20; \
	fi

.PHONY: cluster
cluster: ## Create kind cluster
	@if kind get clusters 2>/dev/null | grep -q "$(CLUSTER_NAME)"; then \
		echo ">>> Kind cluster '$(CLUSTER_NAME)' already exists"; \
	else \
		echo ">>> Creating kind cluster '$(CLUSTER_NAME)'..."; \
		kind create cluster --config kind-config.yaml --wait 60s; \
	fi
	@echo ">>> Setting kubectl context..."
	@kubectl cluster-info --context kind-$(CLUSTER_NAME)

.PHONY: argocd
argocd: ## Install ArgoCD into the cluster
	@echo ">>> Creating ArgoCD namespace..."
	-kubectl create namespace $(ARGOCD_NS)
	@echo ">>> Installing ArgoCD $(ARGOCD_VERSION)..."
	kubectl apply -n $(ARGOCD_NS) -f https://raw.githubusercontent.com/argoproj/argo-cd/$(ARGOCD_VERSION)/manifests/install.yaml
	@echo ">>> Waiting for ArgoCD server to be ready..."
	kubectl -n $(ARGOCD_NS) rollout status deployment argocd-server --timeout=120s
	@echo ">>> Patching ArgoCD server to NodePort on 30443..."
	kubectl -n $(ARGOCD_NS) patch svc argocd-server --type merge -p '{"spec":{"type":"NodePort","ports":[{"name":"https","port":443,"targetPort":8080,"nodePort":30443,"protocol":"TCP"}]}}'
	@echo ">>> ArgoCD installed and exposed at https://localhost:8443"

.PHONY: configure
configure: ## Configure ArgoCD: add repo and apply ApplicationSet
	@echo ">>> Adding GitHub repo to ArgoCD..."
	kubectl apply -n $(ARGOCD_NS) -f platform/argocd/repo-secret.yaml
	@echo ">>> Applying ApplicationSet..."
	kubectl apply -n $(ARGOCD_NS) -f platform/argocd/applicationset.yaml
	@echo ">>> Configuration complete."

.PHONY: password
password: ## Print ArgoCD admin password
	@kubectl -n $(ARGOCD_NS) get secret argocd-initial-admin-secret -o jsonpath='{.data.password}' | base64 -d && echo

.PHONY: status
status: ## Show ArgoCD applications and cluster state
	@echo "=== Cluster Nodes ==="
	@kubectl get nodes -o wide
	@echo ""
	@echo "=== ArgoCD Applications ==="
	@kubectl get applications -n $(ARGOCD_NS) -o wide 2>/dev/null || echo "No applications found"
	@echo ""
	@echo "=== All Namespaces ==="
	@kubectl get namespaces
	@echo ""
	@echo "=== Pods (all namespaces) ==="
	@kubectl get pods -A

.PHONY: add-service
add-service: ## Scaffold a new service: make add-service NAME=myservice
	@if [ -z "$(NAME)" ]; then \
		echo "Usage: make add-service NAME=myservice"; \
		exit 1; \
	fi
	@if [ -d "developer/$(NAME)" ]; then \
		echo "Service '$(NAME)' already exists at developer/$(NAME)/"; \
		exit 1; \
	fi
	@mkdir -p developer/$(NAME)
	@cat > developer/$(NAME)/values.yaml <<'TMPL' ;\
# Service: $(NAME) \
# Customize these values and push to deploy via ArgoCD \
\
replicaCount: 1 \
\
image: \
  repository: nginx \
  tag: "1.27" \
\
service: \
  port: 80 \
\
ingress: \
  enabled: false \
\
monitoring: \
  enabled: false \
\
database: \
  enabled: false \
TMPL
	@echo ">>> Created developer/$(NAME)/values.yaml"
	@echo ">>> Commit and push to deploy via ArgoCD"

.PHONY: help
help: ## Show this help
	@grep -E '^[a-zA-Z_-]+:.*?## .*$$' $(MAKEFILE_LIST) | sort | awk 'BEGIN {FS = ":.*?## "}; {printf "\033[36m%-20s\033[0m %s\n", $$1, $$2}'
