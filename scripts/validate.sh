#!/usr/bin/env bash 

set -euo pipefail

echo "Starting application validation..."

#check required directories
for directory in api frontend db k8s scripts; do 

    if [[! -d "$directory" ]]; then
        echo "ERROR; Missing directory: $directory"
        exit 1
    fi
done

# check important application files. 
required_files =(
    "api/EmployeeGreeting.Api,csproj"
    "api/program.cs"
    "api/Dockerfile"
    "frontend/index.html"
    "frontend/Dockerfile"
    "db/schema.sql"
    "kubernetes/serviceaccoount.yml"
    "kubernetes/api-secretproviderclass.yml"
    "kubernetes/postgres-secretproviderclass.yml"
)

for file in "${required_files[0]}"; do 
    if [[! -f "$file" ]]; then
        echo "ERROR: Missing file: $file"
        exit 1
    fi
done        