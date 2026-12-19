#!/usr/bin/env bash
set -euo pipefail

echo "Starting application validation..."

# Validate required directories
required_directories=(
    "api"
    "frontend"
    "db"
    "kubernetes"
    "scripts"
)

for directory in "${required_directories[@]}"; do
    if [[ ! -d "$directory" ]]; then
        echo "ERROR: Missing directory: $directory"
        exit 1
    fi
done

# Validate important application and deployment files
required_files=(
    "api/EmployeeGreeting.Api.csproj"
    "api/Program.cs"
    "api/Dockerfile"
    "frontend/index.html"
    "frontend/Dockerfile"
    "frontend/nginx.conf"
    "db/schema.sql"
    "kubernetes/namespace.yml"
    "kubernetes/serviceaccount.yml"
    "kubernetes/api-secretproviderclass.yml"
    "kubernetes/postgres-secretproviderclass.yml"
    "kubernetes/postgres-service.yml"
    "kubernetes/postgres-statefulset.yml"
    "kubernetes/db-init-job.yml"
    "kubernetes/api-deployment.yml"
    "kubernetes/api-service.yml"
    "kubernetes/frontend-deployment.yml"
    "kubernetes/frontend-service.yml"
    "kubernetes/gateway.yml"
    "kubernetes/hpa.yml"
    "kubernetes/pdb.yml"
    "scripts/deploy-workload.sh"
)

for file in "${required_files[@]}"; do
    if [[ ! -f "$file" ]]; then
        echo "ERROR: Missing file: $file"
        exit 1
    fi
done

# Validate deployment scripts for Bash syntax
echo "Checking Bash script syntax..."

bash -n scripts/deploy-workload.sh
bash -n scripts/verify-deployment.sh

echo "All required directories and files are present."
echo "Bash syntax validation completed successfully."