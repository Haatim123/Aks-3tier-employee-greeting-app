
#!/usr/bin/env bash
set -Eeuo pipefail

echo "Starting Employee Greeting Application Deployment"

# --------------------------------------------------
# 1. Validate required environment variables
# --------------------------------------------------

required_variables=(
    RESOURCE_GROUP
    AKS_NAME
    IDENTITY_RESOURCE_GROUP
    MANAGED_IDENTITY_NAME
    KEYVAULT_NAME
    ACR_NAME
    IMAGE_TAG
)

for variable in "${required_variables[@]}"; do
    if [[ -z "${!variable:-}" ]]; then
        echo "ERROR: Missing required environment variable: $variable"
        exit 1
    fi
done

# --------------------------------------------------
# 2. Retrieve Azure identity information
# --------------------------------------------------

echo "Retrieving managed identity information..."

MANAGED_IDENTITY_CLIENT_ID="$(
    az identity show \
        --resource-group "$IDENTITY_RESOURCE_GROUP" \
        --name "$MANAGED_IDENTITY_NAME" \
        --query clientId \
        --output tsv
)"

AZURE_TENANT_ID="$(
    az account show \
        --query tenantId \
        --output tsv
)"

if [[ -z "$MANAGED_IDENTITY_CLIENT_ID" || -z "$AZURE_TENANT_ID" ]]; then
    echo "ERROR: Unable to retrieve Azure identity information."
    exit 1
fi

export MANAGED_IDENTITY_CLIENT_ID
export AZURE_TENANT_ID
export KEYVAULT_NAME
export IMAGE_TAG

# --------------------------------------------------
# 3. Retrieve ACR login server and construct images
# --------------------------------------------------

echo "Retrieving Azure Container Registry information..."

ACR_LOGIN_SERVER="$(
    az acr show \
        --name "$ACR_NAME" \
        --query loginServer \
        --output tsv
)"

if [[ -z "$ACR_LOGIN_SERVER" ]]; then
    echo "ERROR: Unable to retrieve ACR login server."
    exit 1
fi

export ACR_LOGIN_SERVER

# Construct application image references
export API_IMAGE="${ACR_LOGIN_SERVER}/employee-greeting-api:${IMAGE_TAG}"
export FRONTEND_IMAGE="${ACR_LOGIN_SERVER}/employee-greeting-web:${IMAGE_TAG}"

echo "Azure configuration retrieved successfully."
echo "ACR login server: $ACR_LOGIN_SERVER"
echo "API image: $API_IMAGE"
echo "Frontend image: $FRONTEND_IMAGE"

# --------------------------------------------------
# 4. Configure Kubernetes authentication
# --------------------------------------------------

export KUBECONFIG="${KUBECONFIG:-${TMPDIR:-/tmp}/employee-greeting-kubeconfig}"

echo "Retrieving AKS credentials..."

az aks get-credentials \
    --resource-group "$RESOURCE_GROUP" \
    --name "$AKS_NAME" \
    --file "$KUBECONFIG" \
    --overwrite-existing

echo "Configuring kubelogin..."

kubelogin convert-kubeconfig -l azurecli

kubectl cluster-info

# --------------------------------------------------
# 5. Kubernetes manifest deployment function
# --------------------------------------------------

deploy_manifest() {
    local file="$1"

    echo "Applying Kubernetes manifest: $file"

    if [[ ! -f "$file" ]]; then
        echo "ERROR: Manifest not found: $file"
        exit 1
    fi

    envsubst \
        '${MANAGED_IDENTITY_CLIENT_ID} ${AZURE_TENANT_ID} ${KEYVAULT_NAME} ${ACR_LOGIN_SERVER} ${IMAGE_TAG} ${API_IMAGE} ${FRONTEND_IMAGE}' \
        < "$file" | kubectl apply -f -
}

# --------------------------------------------------
# 6. Create application namespace
# --------------------------------------------------

echo "Creating application namespace..."

kubectl apply -f kubernetes/namespace.yml

# --------------------------------------------------
# 7. Deploy workload identity and Key Vault
# --------------------------------------------------

echo "Deploying workload identity and Key Vault configuration..."

deploy_manifest kubernetes/serviceaccount.yml

deploy_manifest kubernetes/api-secretproviderclass.yml

deploy_manifest kubernetes/postgres-secretproviderclass.yml

# --------------------------------------------------
# 8. Deploy PostgreSQL
# --------------------------------------------------

echo "Deploying PostgreSQL..."

deploy_manifest kubernetes/postgres-service.yml

deploy_manifest kubernetes/postgres-statefulset.yml

echo "Waiting for PostgreSQL StatefulSet..."

kubectl rollout status statefulset/postgres \
    -n employee-greeting \
    --timeout=300s

# --------------------------------------------------
# 9. Create database schema ConfigMap
# --------------------------------------------------

echo "Creating database schema ConfigMap..."

if [[ ! -f db/schema.sql ]]; then
    echo "ERROR: db/schema.sql not found."
    exit 1
fi

kubectl create configmap employee-greeting-db-schema \
    --namespace employee-greeting \
    --from-file=schema.sql=db/schema.sql \
    --dry-run=client \
    -o yaml | kubectl apply -f -

# --------------------------------------------------
# 10. Initialize database
# --------------------------------------------------

echo "Running database initialization Job..."

deploy_manifest kubernetes/db-init-job.yml

kubectl wait \
    --namespace employee-greeting \
    --for=condition=complete \
    job/db-init-v1 \
    --timeout=300s

# --------------------------------------------------
# 11. Deploy API
# --------------------------------------------------

echo "Deploying backend API..."

deploy_manifest kubernetes/api-deployment.yml

deploy_manifest kubernetes/api-service.yml

echo "Waiting for API Deployment..."

kubectl rollout status deployment/api \
    --namespace employee-greeting \
    --timeout=300s

# --------------------------------------------------
# 12. Deploy frontend
# --------------------------------------------------

echo "Deploying frontend..."

deploy_manifest kubernetes/frontend-deployment.yml

deploy_manifest kubernetes/frontend-service.yml

echo "Waiting for frontend Deployment..."

kubectl rollout status deployment/web \
    --namespace employee-greeting \
    --timeout=300s

# --------------------------------------------------
# 13. Deploy networking and availability resources
# --------------------------------------------------

echo "Deploying Gateway API resources..."

deploy_manifest kubernetes/gateway.yml

echo "Deploying HPA and Pod Disruption Budgets..."

deploy_manifest kubernetes/hpa.yml

deploy_manifest kubernetes/pdb.yml

# --------------------------------------------------
# 14. Final deployment verification
# --------------------------------------------------

echo "Waiting for Gateway programming..."

kubectl wait \
    --namespace employee-greeting \
    --for=condition=Programmed \
    gateway/employee-greeting-gateway \
    --timeout=300s

echo "Checking application resources..."

kubectl get deployments -n employee-greeting

kubectl get pods -n employee-greeting

kubectl get services -n employee-greeting

kubectl get gateway,httproute -n employee-greeting

echo "=================================================="
echo "Employee Greeting Application deployed successfully."
echo "API Image: $API_IMAGE"
echo "Frontend Image: $FRONTEND_IMAGE"
echo "=================================================="
