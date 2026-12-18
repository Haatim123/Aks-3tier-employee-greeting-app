#!/usr/bin/env bash 

set -euo pipefail 

Namespace="employee-greeting"
echo "verufying Application ...."

# verify backend rollout. 
kubectl -n "$NAMESPACE" rollout status \
    deployment/api \
    --timeout=300s

# verify frontend rollout. 
kubectl -n "$NAMESPACE" rollout status \
    deployment/web \
    --timeout=300s

# verify PostgreSQL. 
kubectl -n "$NAMESPACE" rollout status \
    deployment/postgre \
    --timeout=300s    

# verify database initialization. 
kubectl -n "$NAMESPACE" wait \
    job/db-init-v1 \
    --timeout=120s  

# Display application resources. 
kubectl -n "$NAMESPACE" get pods
kubectl -n "$NAMESPACE" get deployments
kubectl -n "$NAMESPACE" get services
kubectl -n "$NAMESPACE" get hpa
kubectl -n "$NAMESPACE" get gateway, httproute

# check whether the Gateway is programmed. 
kubectl -n "$NAMESPACE" wait \
   --for=condition=programmed \
   gateway/employee-greeting-gateway \
   --timeout=180s

echo "kubernetes deployment verification completed"   

