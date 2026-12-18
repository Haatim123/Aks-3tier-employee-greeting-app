#!/uer/bin/env bash
set -euo pipefail

echo "Starting Employee Application Deployment"

#------------------------------------------------
# Validate required environment varibales/
#------------------------------------------------

required_variables=(
      RESOURCE_GROUP
      AKS_NAME
      IDENTITY_RESOURCE_GROUP
      MANAGED_IDENTITY_NAME
      KEYVAULT_NAME
      ACR_LOGIN_SERVER
      IMAGE_TAG
)

for varibale in "${required_varibales[@]}" ; do 

    if [[ -z "${!variable:- }" ]]; then 
       echo "ERROR:  Missing variable: $variable"
       exit 1
    fi
done

# ------------------------------------------
# Retrieve Azure identity information 
# ------------------------------------------

export MANAGED_IDENTITY_CLIENT_ID=$(
  az identity show \
     --resource-group "${IDENTITY_RESOURCE_GROUP}"\
     --name "${MANAGED_IDENTITY_NAME}"\
     --query clientId \
     --output tsv
)

# ------------------------------------------
# Retrieve Azure Tenant Id 
# ------------------------------------------

export AZURE_TENANT_ID=$(
  az account show \ 
     --query tenantId \ 
    --output tsv
)
export ACR_LOGIN_SERVER = "${ACR_NAME}.azurecr.io"
export KEYVAULT_NAME
export IMAGE_TAG
                     

# --------------------------------------------------
#  Validate Azure Configuration
# --------------------------------------------------

if [[ -z "${MANAGED_IDENTITY_CLIENT_ID:-}" ||
      -z "${AZURE_TENANT_ID:-}" ]]; then

    echo "ERROR: Unable to retrieve Azure identity information."
    exit 1
fi

echo "Azure configuration retrieved successfully."

# --------------------------------------------------
#  Connect to AKS
# --------------------------------------------------

export KUBECONFIG="${KUBECONFIG:-${TMPDIR:-/tmp}/employee-greeting-kubeconfig}"

az aks get-credentials \
    --resource-group "$RESOURCE_GROUP" \
    --name "$AKS_NAME" \
    --file "$KUBECONFIG" \
    --overwrite-existing

kubelogin convert-kubeconfig -l azurecli

echo "Successfully connected to AKS."

# --------------------------------------------------
#  Helper Function to Render Kubernetes Manifests
# --------------------------------------------------

deploy_manifest() {
    local file="$1"

    echo "Applying Kubernetes manifest: $file"

    envsubst '${MANAGED_IDENTITY_CLIENT_ID} ${AZURE_TENANT_ID} ${KEYVAULT_NAME}' \
        < "$file" | kubectl apply -f -
}

# --------------------------------------------------
# Create Kubernetes Namespace
# --------------------------------------------------

kubectl apply -f kubernetes/namespace.yaml

# --------------------------------------------------
# Deploy Workload Identity and Key Vault Integration
# --------------------------------------------------

deploy_manifest kubernetes/serviceaccount.yaml

deploy_manifest kubernetes/api-secretproviderclass.yaml

deploy_manifest kubernetes/postgres-secretproviderclass.yaml

# --------------------------------------------------
# Deploy PostgreSQL
# --------------------------------------------------

deploy_manifest kubernetes/postgres-service.yaml

deploy_manifest kubernetes/postgres-statefulset.yaml

kubectl -n employee-greeting rollout status \
    statefulset/postgres \
    --timeout=300s

# --------------------------------------------------
# Create Database Schema ConfigMap
# --------------------------------------------------

kubectl -n employee-greeting create configmap \
    employee-greeting-db-schema \
    --from-file=schema.sql=db/schema.sql \
    --dry-run=client \
    -o yaml | kubectl apply -f -

# --------------------------------------------------
# Initialize Database
# --------------------------------------------------

deploy_manifest kubernetes/db-init-job.yaml

kubectl -n employee-greeting wait \
    --for=condition=complete \
    job/db-init-v1 \
    --timeout=300s

# --------------------------------------------------
# Deploy .NET Backend
# --------------------------------------------------

deploy_manifest kubernetes/api-deployment.yaml

deploy_manifest kubernetes/api-service.yaml

# --------------------------------------------------
# Deploy Frontend
# --------------------------------------------------

deploy_manifest kubernetes/frontend-deployment.yaml

deploy_manifest kubernetes/frontend-service.yaml

# --------------------------------------------------
# Configure Gateway API
# --------------------------------------------------

deploy_manifest kubernetes/gateway.yaml

# --------------------------------------------------
#Configure Autoscaling and Availability
# --------------------------------------------------

deploy_manifest kubernetes/hpa.yaml

deploy_manifest kubernetes/pdb.yaml

# --------------------------------------------------
# Deployment Completed
# --------------------------------------------------

echo "Kubernetes resources applied successfully."