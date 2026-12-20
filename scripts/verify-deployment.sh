#!/usr/bin/env bash
set -euo pipefail

NAMESPACE="employee-greeting"

echo "Verifying Employee Greeting application..."

# Verify backend Deployment
echo "Checking backend Deployment..."
kubectl -n "$NAMESPACE" rollout status \
    deployment/api \
    --timeout=300s

# Verify frontend Deployment
echo "Checking frontend Deployment..."
kubectl -n "$NAMESPACE" rollout status \
    deployment/frontend \
    --timeout=300s

# Verify PostgreSQL StatefulSet
echo "Checking PostgreSQL StatefulSet..."
kubectl -n "$NAMESPACE" rollout status \
    statefulset/postgres \
    --timeout=300s

# Verify database initialization Job
echo "Checking database initialization..."
kubectl -n "$NAMESPACE" wait \
    --for=condition=complete \
    job/db-init-v1 \
    --timeout=120s

# Display Kubernetes resources
echo "Displaying application resources..."

kubectl -n "$NAMESPACE" get pods
kubectl -n "$NAMESPACE" get deployments
kubectl -n "$NAMESPACE" get statefulsets
kubectl -n "$NAMESPACE" get services
kubectl -n "$NAMESPACE" get jobs
kubectl -n "$NAMESPACE" get hpa
kubectl -n "$NAMESPACE" get pdb

# Display Gateway and HTTPRoute resources
echo "Checking Gateway API resources..."

kubectl -n "$NAMESPACE" get gateway
kubectl -n "$NAMESPACE" get httproute

# Verify Gateway is programmed by its controller
echo "Waiting for Gateway to become programmed..."

kubectl -n "$NAMESPACE" wait \
    --for=condition=Programmed \
    gateway/employee-greeting-gateway \
    --timeout=180s

echo "Employee Greeting deployment verification completed successfully."