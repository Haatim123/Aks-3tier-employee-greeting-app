# Employee Greeting Application

A full-stack application deployed on Azure Kubernetes Service (AKS) using Azure DevOps CI/CD pipelines.

This project was built to practise and demonstrate an end-to-end DevOps workflow, starting from application build and containerization to Kubernetes deployment, networking and secret management.

## Architecture

The application consists of three main components:

- **Frontend:** Web application served through Nginx.
- **Backend:** ASP.NET Core Web API running on .NET 10.
- **Database:** PostgreSQL 17 deployed inside AKS.

The frontend communicates with the backend through an Nginx reverse proxy. The backend connects to PostgreSQL using an internal Kubernetes Service.

External traffic is handled by Kubernetes Gateway API with the AKS-managed Istio implementation.

## Technology Stack

| Component          | Technology 
|---|---             |
| Cloud              | Microsoft Azure 
| Source Control     | Azure Repos, Git 
| CI/CD              | Azure DevOps YAML Pipelines 
| Infrastructure     | Terraform 
| Containerization   | Docker 
| Container Registry | Azure Container Registry 
| Orchestration      | Azure Kubernetes Service 
| Frontend           | Nginx 
| Backend            | ASP.NET Core Web API (.NET 10) 
| Database           | PostgreSQL 17 
| Ingress            | Kubernetes Gateway API, Istio 
| Secrets            | Azure Key Vault 
| Identity           | Managed Identity, Workload Identity 
| Monitoring         | Azure Monitor, Log Analytics 

## CI/CD Pipeline

The deployment process is automated using a multi-stage Azure DevOps YAML pipeline.

### Build
- Installs the required .NET SDK.
- Restores NuGet dependencies.
- Builds the backend application.

### BuildImages
- Builds the backend Docker image.
- Builds the frontend Docker image.
- Pushes both images to Azure Container Registry.
- Uses the Azure DevOps build ID as the image tag.

### DeployDev
- Authenticates with Azure using an Azure DevOps service connection.
- Retrieves AKS cluster credentials.
- Applies Kubernetes manifests.
- Deploys the application components.
- Verifies deployment rollout status.

## Kubernetes Deployment

The following Kubernetes resources were configured:

- Deployments for frontend and backend.
- ClusterIP Services for internal application communication.
- PostgreSQL StatefulSet with persistent storage.
- Kubernetes Job for database initialization.
- Gateway and HTTPRoute for external application access.
- Horizontal Pod Autoscaler for backend scaling.
- Pod Disruption Budgets for workload availability.
- Network Policies for controlling pod communication.

The frontend and backend were deployed with multiple replicas.

## Azure Key Vault Integration

Database credentials are stored in Azure Key Vault instead of being maintained directly in Kubernetes manifests.

AKS accesses Key Vault using Workload Identity.

The integration includes:

- User-assigned managed identity.
- AKS OIDC issuer.
- Federated identity credential.
- Kubernetes ServiceAccount.
- Azure Key Vault Secrets Provider.
- Secrets Store CSI Driver.

The database password is mounted into the required containers as a file.

## Application Routing

The application is exposed through an AKS-managed Istio Gateway using Kubernetes Gateway API.

The HTTPRoute is configured as follows:

| Path | Destination |
|---|---|
| `/` | Frontend Service |
| `/api` | Backend API Service |

The frontend uses Nginx to forward API requests to the backend Service within the Kubernetes cluster.

## Project Screenshots

Screenshots from the deployment are available in the `screenshots/` directory.

They include:

1. Application homepage and working functionality.
2. Successful Azure DevOps pipeline execution.
3. Container images in Azure Container Registry.
4. AKS deployments and pod status.
5. Kubernetes Services and Gateway configuration.
6. Azure Key Vault configuration.
7. Workload Identity and federated credential configuration.
8. HPA and PDB configuration.

## Repository Structure

```text
.
├── api/
├── frontend/
├── infrastructure/
│   └── terraform/
├── kubernetes/
├── scripts/
│   └── deploy-workload.sh
├── screenshots/
└── azure-pipelines.yml
```

## Deployment Status

The application was deployed successfully to AKS and verified using the application endpoint and Kubernetes workload status.

The Azure infrastructure has since been stopped and is being removed to avoid unnecessary cloud charges. The application source code, pipeline configuration and Kubernetes manifests are retained so the environment can be recreated when required.

## Notes

This is a personal hands-on project. Resource names, configurations and deployment scripts are included for reference. Before deploying, update the environment-specific variables, Azure service connections and secret references to match your subscription.
