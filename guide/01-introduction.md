# Introduction

<div class="chapter-preface">

Deploy ThingWorx on Azure Kubernetes Service with Helm, from a standalone instance to a highly available cluster.

By Desheng Xu · Unofficial guide

Velotic does not support this sample code. It is not a Velotic product and has not been reviewed for security. See the full disclaimer at the end of this chapter.

</div>

## Scope

### Audience

This series of articles is tailored for professionals who are already familiar with **Kubernetes** and have experience deploying applications within a Kubernetes environment. If you have successfully utilized Kubernetes to manage and deploy applications and are looking to expand your expertise by integrating the ThingWorx platform, this series is for you.

### What You Will Learn

Throughout these articles, you will learn how to deploy ThingWorx on Kubernetes using Helm charts, specifically within the Azure cloud environment. The series will guide you through:

- Adding the Helm repository that holds the charts.
- Preparing your Azure environment, including resource groups, virtual networks, and container registries.
- Creating and managing content repositories for Docker images.
- Deploying and configuring Azure Kubernetes Service (AKS) clusters.
- Implementing essential supporting components such as Monitoring Stacks, Certificate Managers, Ingress Controllers, Azure PostgreSQL Databases, and Storage Accounts to facilitate ThingWorx deployment.
- Detailed steps to deploy ThingWorx in various configurations, including **standalone**, **high availability (HA)**, and with eMessage Connector (eMC).
- Procedures for upgrading ThingWorx deployments.

### Focus of the Series

The primary focus of this series is the deployment of ThingWorx on Kubernetes. To support this deployment, we will introduce and configure several ancillary components:

- **Monitoring Stack:** Ensures the health and performance of your ThingWorx deployment.
- **Certificate Manager:** Manages SSL/TLS certificates for secure communications.
- **Ingress Controller:** Manages external access to the services deployed in your Kubernetes cluster.
- **Azure PostgreSQL Database:** Provides a robust and scalable database solution for ThingWorx.
- **Storage Account:** Facilitates persistent storage needs for your applications.

Please note that while these components are essential for deploying ThingWorx, **the series will cover their configuration only to the extent necessary for ThingWorx deployment**. We will not delve deeply into their underlying principles or comprehensive configurations. In a production environment, these components should be configured and managed according to your organization's specific requirements and security practices. Enterprises may need to adjust configurations such as Azure Cluster settings, PostgreSQL Database parameters, and Storage Account options based on their unique infrastructure and operational needs.

## Deployment Diagram

(The number of **pod**  is for illustration only)

<img src="docs/01-introduction/image-20250224001420194.png" alt="Azure resources, ingress and services in the ThingWorx deployment" style="zoom:50%;" />




In the above diagram, the number of pods is for illustration purposes only. Except for the ZooKeeper nodes, which need to be in odd numbers (1, 3, 5, etc.), all other nodes can be one or more. We will discuss this further in a later chapter.

Assuming you have sufficient permissions within an Azure Subscription, we will guide you step-by-step from creating an Azure resource group. The "MC resource group," an AKS-managed resource group, will be created automatically when you create an AKS cluster.

## Tools Used

Throughout this series, you will utilize several tools to manage and deploy your Kubernetes resources effectively. **Caution**: `helm` and `helmsman` must have the same major version. The samples were tested with the Helm 4 versions below. The ThingWorx 9.7 examples (`test0` to `test4`) were tested with the same versions.

- **Azure CLI:** A command-line tool for managing Azure resources.
  - **Description:** Facilitates the creation, management, and configuration of Azure services from the command line.
  - **Installation:** [Install Azure CLI](https://docs.microsoft.com/en-us/cli/azure/install-azure-cli)
  - **Version used in this series:** v2.65.0

- **Helm:** A package manager for Kubernetes, enabling the management of Kubernetes applications.
  - **Description:** Simplifies the deployment and management of applications through Helm charts.
  - **Installation:** [Install Helm](https://helm.sh/docs/intro/install/)
  - **Version used in this series:** v4.3.1

- **kubectl:** The Kubernetes command-line tool.
  - **Description:** Allows you to run commands against Kubernetes clusters to deploy applications, inspect and manage cluster resources, and view logs.
  - **Installation:** [Install kubectl](https://kubernetes.io/docs/tasks/tools/install-kubectl/)
  - **Version used in this series:** v1.32.1

- **Helmsman:** A Helm charts as code tool, used for managing Kubernetes clusters declaratively.
  - **Description:** Enables the automation and management of Helm charts deployments using declarative configuration files.
  - **Installation:** [Install Helmsman](https://github.com/Praqma/helmsman#installation)
  - **Version used in this series:** v4.0.5

- **Helm Diff:** A Helm plugin that shows a diff between the current state and the desired state of a Helm release.
  - **Description:** Useful for previewing changes before applying them to ensure that updates are as expected.
  - **Installation:** [Install Helm Diff](https://github.com/databus23/helm-diff#installation)
  - **Version used in this series:** v3.15.16

- **k9s:** A terminal-based UI to interact with your Kubernetes clusters.
  - **Description:** Provides an intuitive interface for managing and monitoring Kubernetes resources in real-time.
  - **Installation:** [Install k9s](https://k9scli.io/topics/install/)
  - **Version used in this series:** v0.27.1

- **envsubst:** A command-line tool for substituting environment variables in text files (Linux/Mac only).
  - **Description:** Used to replace environment variables in YAML templates and other configuration files. Windows users should use PowerShell's built-in environment variable expansion instead.
  - **Installation:** 
    - On Ubuntu/Debian: `sudo apt-get install gettext-base`
    - On Mac: `brew install gettext`
  - **On Windows**: Windows doesn't have a similar tool but we have provided a powershell script `Replace-EngVars.ps1` in the `helper` folder to serve the same purpose
  
  

## Prerequisites

Before diving into the series, ensure that you have the following:

- **Azure Subscription and Account:** You must have an active Azure subscription and an Azure account with sufficient permissions to create and manage resources. If you lack the necessary permissions, you may need assistance from your organization's Azure administrator to set up certain components.
- **Kubernetes Knowledge:** A solid understanding of Kubernetes concepts and experience with deploying applications on Kubernetes clusters.
- **Basic Networking Knowledge:** Familiarity with networking concepts, especially within the Azure environment, to effectively manage virtual networks and subnets.

### Additional Considerations

Creating components such as Azure Clusters, PostgreSQL Databases, and Storage Accounts will be covered to meet the basic requirements for deploying ThingWorx. These guides provide the foundational steps necessary for ThingWorx deployment; however, enterprises should tailor these configurations to align with their specific infrastructure, security policies, and operational practices. For example, organizations may implement additional firewalls, utilize different internal communication encryption methods, and adopt other security measures to comply with their internal standards and regulatory requirements.

In this series, Azure resources will be created using three primary methods:

1. **Azure Portal:** A web-based user interface for managing Azure resources.
2. **Azure CLI on Linux/Mac Shell:** Command-line interface for automating resource management on Linux and Mac systems.
3. **Azure CLI on Windows PowerShell:** Command-line interface for automating resource management on Windows systems.

These methods are provided to accommodate different user preferences and environments. However, deploying ThingWorx is not limited to these approaches. In real-world enterprise scenarios, infrastructure as code tools like Terraform may be employed to manage Azure resources. The use of such tools is independent of ThingWorx deployment and remains transparent to the process. Organizations should choose the method that best fits their existing workflows and infrastructure management practices.



## Work Folder and Common OS Environment Variables

<img src="docs/01-introduction/image-20250221105725169.png" alt="image-20250221105725169" style="zoom:50%;" />

Please download the zip file of the [latest release](https://github.com/Velotic-Field/twx-k8s-public/releases) and unzip it to a **working folder** you created. The commands in chapters 2 to 11 start in the `project` folder of the package. It holds:

- **helper** subfolder

- **templates** subfolder

- **dashboards** subfolder

- **cluster** subfolder (this folder may be empty at the beginning)

- **dockers** subfolder

- **9.7** subfolder: the examples `test0` to `test4` for ThingWorx 9.7, which the chapters 12 to 14 use
- **10.0, 10.1, 10.2** subfolders: samples for these versions, see [Deploying ThingWorx 10.x](17-deploying-thingworx-10.md)

Next to the `project` folder you find:

- **tools**: scripts that check your settings and the selected cluster, and show the URL and the images of a deployment


  

The **First step** of the preparation is to create a `.env` file in the `project` folder

```Shell
cp templates/.env.template ./.env
```

The new **.env** file would look like:

```shell

# Azure Configuration
SUBSCRIPTION_NAME="<your-subscription-name>"
TENANT_ID="<your-tenant-id>"

# recommand you search for `dxudemo` and replace it with your own name
# Resource Group and Location
RESOURCE_GROUP="dxudemo-rg"
LOCATION="eastus"

# Virtual Network Configuration
VNET_NAME="dxudemo-vnet"
VNET_ADDRESS_PREFIX="177.199.0.0/16"
DEFAULT_SUBNET_NAME="dxudemo-default-subnet"
DEFAULT_SUBNET_PREFIX="177.199.96.0/20"
FLEXIBLE_DB_SUBNET_NAME="dxudemo-flexdb-subnet"
FLEXIBLE_DB_SUBNET_PREFIX="177.199.120.0/24"
NODE_SUBNET_NAME="dxudemo-nodes-subnet"
NODE_SUBNET_PREFIX="177.199.121.0/24"

# Azure Container Registry for the container images
ACR_NAME="dxudemocr"

CLUSTER_NAME="dxudemo-aks"
#MC_GROUP_NAME="MC_${RESOURCE_GROUP}_${CLUSTER_NAME}_${LOCATION}"

# AKS Cluster Configuration
KUBERNETES_VERSION="1.30.7"
NODE_COUNT=1
NODE_VM_SIZE="Standard_D8s_v3"

# DNS Configuration, you don't need to change this two settings if you are using the same subscription as the one used in the book
DNS_ZONE_RESOURCE_GROUP="<your-dns-zone-resource-group>"
DNS_ZONE_NAME="demo.edc.devops.twx.velotic.io"

# usually you don't need to change these three settings
CERTIFICATE_NAME=letsencrypt-certificate
SECRET_NAME=cert-manager-azuredns-secret
CLUSTER_ISSUER_NAME=letsencrypt-cluster-issuer

# Public IP for the AKS Cluster
IP_NAME="dxudemo-publicip"

# Database Configuration
DB_SERVER_NAME="dxudemoflex"
DB_ADMIN_USER="postgres"
DB_ADMIN_PASSWORD="<your-database-admin-password>"

# Storage Configuration
STORAGE_ACCOUNT_NAME="dxudemopremium"
STORAGE_CLASS_NAME="twxfilereponfs"
STORAGE_CLASS_NAME_SMB="twxfilereposmb"
```

**Caution**: I recommend you search for `dxudemo` and replace it with your favorited term, shorter is better.

**Caution**: Slightly change the two leading digits in the 4 address prefix. For example: you can change all `177.199` to `177.200` or `178.199` etc.



For the`TENANT_ID`, you can login to your subscription on Azure and then follow the below screenshot to get the both values.

<img src="docs/01-introduction/image-20250205110605547.png" alt="image-20250205110605547" style="zoom:50%;" />

To find out the `SUBSCRIPTION_NAME`, you can use the following command, make sure to replace `<your-tenanet-id>` with your real tenant ID value.

On Linux/Mac:

```Shell
az account list --query "[?tenantId=='<your-tenant-id>'].[name]" --output table
```

On Powershell:

```Powershell
Get-AzSubscription | Where-Object { $_.TenantId -eq "<your-tenant-id>" } | Select-Object Name
```

<img src="docs/01-introduction/image-20250221110540929.png" alt="image-20250221110540929" style="zoom:50%;" />

The output looks like above, you can choose the first one or consult your administrator.



For all of other variables, please choose your value at your preference but you have to obey Azure's rule or limitation.

## Summary

By the end of this series, you will have a comprehensive understanding of deploying ThingWorx on Kubernetes within Azure, leveraging Helm charts for streamlined management, and configuring the necessary supporting infrastructure to ensure a robust and scalable deployment. This will empower you to effectively integrate ThingWorx into your Kubernetes-managed environments, utilizing Azure's cloud capabilities to their fullest potential.

## Disclaimer
This sample code is not a Velotic product, is not supported by Velotic, and has not been reviewed for security. Velotic will not accept support cases for it and has no obligation to maintain, update or fix it. It was written for specific product versions at a specific point in time and may not work with other versions. You assume all risk of using it, including security risk.

<sub>Author: Desheng Xu. The content of this guide and its repository is published automatically from another source, so a change made there is lost with the next update. To report a problem or suggest a change, please [open an issue](https://github.com/Velotic-Field/twx-k8s-public/issues).</sub>
