# Installing DIGIT (HCM v2.2) with GitHub Actions on AWS or Azure

This guide explains how to install DIGIT with the one-click GitHub Actions workflows. You can install on **AWS (EKS)** or **Azure (AKS)**. Pick a cloud and follow only its section. Each cloud has its own workflow, Terraform folder and environment file.

| | AWS | Azure |
|---|---|---|
| Workflow | `.github/workflows/create_cluster.yaml` (`DIGITClusterworkflow`) | `.github/workflows/create_cluster_azure.yaml` (`DIGITClusterworkflow-Azure`) |
| Branch that starts it | `release-githubactions` (and `master`) | `release-githubactions-azure` (or `githubactions-azure-hcm-2.2`) |
| Terraform folder | `infra-as-code/terraform/sample-aws` | `infra-as-code/terraform/sample-azure` |
| Input file | `sample-aws/input.yaml` | `sample-azure/input.yaml` |
| Environment file | `config-as-code/environments/egov-demo.yaml` | `config-as-code/environments/egov-demo-azure.yaml` |
| Secrets file | `config-as-code/environments/egov-demo-secrets.yaml` | `config-as-code/environments/egov-demo-azure-secrets.yaml` |
| File storage | S3 bucket | Azure Blob storage container |

The Azure workflow sets `DIGIT_ENV_NAME=egov-demo-azure` so the scripts use the Azure files. Without it they use `egov-demo` (AWS).

## Prerequisites

- A GitHub account, and a fork of this repository in your organization.
- An AWS account **or** an Azure subscription.
- An SSH key pair whose public key has read access to the config and MDMS repositories (used by git-sync). See [Generate an SSH key pair](#generate-an-ssh-key-pair).

---

## Install on AWS

### 1. Create an IAM user

- Create an IAM user in your AWS account.
- Generate an access key and secret key for it.
- Give it Administrator Access.

### 2. Add GitHub secrets

In your fork, open **Settings → Secrets and variables → Actions** and add these repository secrets:

| Secret | Value |
|---|---|
| `AWS_ACCESS_KEY_ID` | The IAM user's access key |
| `AWS_SECRET_ACCESS_KEY` | The IAM user's secret key |
| `AWS_DEFAULT_REGION` | e.g. `ap-south-1` |
| `AWS_REGION` | e.g. `ap-south-1` |

### 3. Fill in the inputs

On the `release-githubactions` branch:

1. In `infra-as-code/terraform/sample-aws/input.yaml`, set `cluster_name`, `db_name`, `db_username`, `domain_name` and `terraform_state_bucket_name`.
2. In `config-as-code/environments/egov-demo.yaml`, set `egov-filestore.fixed-bucketname` to your S3 bucket.
3. In `config-as-code/environments/egov-demo-secrets.yaml`:
   - Under `cluster-configs.secrets.egov-filestore`, set `aws-key` and `aws-secret-key` to an IAM user that can access the filestore bucket.
   - Under `cluster-configs.secrets.git-sync`, put your SSH private key between the `BEGIN` and `END` lines.

The DB password `demo123456` in the secrets file must match the `db_password` the workflow passes to Terraform. Change both together if you change it.

### 4. Run it

Push the changes to `release-githubactions`. Open the **Actions** tab and watch `DIGITClusterworkflow`. When it finishes, the last step prints the load balancer hostname. Point your domain (the `domain_name` from `input.yaml`) at that hostname.

To connect to the cluster from your machine:

```bash
aws eks update-kubeconfig --region ap-south-1 --name <cluster_name>
```

---

## Install on Azure

### 1. Create a service principal

Create a service principal with these roles on the subscription (or on the resource group you will use):

- **Contributor**
- **User Access Administrator**. Terraform needs this to give the AKS identity the Network Contributor role on the VNet and subnet, so AKS can create load balancers.

Note its client ID, client secret, tenant ID and subscription ID.

### 2. Create the filestore storage account

Terraform does **not** create the storage account used for file uploads. Create it yourself:

- A StorageV2 storage account.
- A **private** container in it whose name matches `egov-filestore.fixed-bucketname` in `egov-demo-azure.yaml` (default: `egov-filestore`).

Note the account name and one of its access keys.

### 3. Add GitHub secrets

In your fork, open **Settings → Secrets and variables → Actions** and add these repository secrets:

| Secret | Value |
|---|---|
| `ARM_CLIENT_ID` | Service principal client (app) ID |
| `ARM_CLIENT_SECRET` | Service principal secret |
| `ARM_TENANT_ID` | Azure AD tenant ID |
| `ARM_SUBSCRIPTION_ID` | Azure subscription ID |
| `DB_PASSWORD` | Postgres admin password (more than 8 characters) |
| `AZURE_FILESTORE_ACCOUNT_NAME` | Filestore storage account name |
| `AZURE_FILESTORE_ACCOUNT_KEY` | Filestore storage account key |

If any of the `ARM_*` secrets is missing, the workflow fails at **Azure Login**. If `DB_PASSWORD` or either `AZURE_FILESTORE_*` secret is missing, it fails at **Inject secrets**.

### 4. Fill in the inputs

On the `release-githubactions-azure` branch:

1. In `infra-as-code/terraform/sample-azure/input.yaml`, set:
   - `cluster_name`, `resource_group`, `location`
   - `db_name`, `db_username`
   - `domain_name`
   - `storage_account_name` and `storage_container_name`: where the Terraform state is kept. The workflow creates them if they don't exist. The account name must be globally unique, 3–24 lowercase letters and numbers.
   - `environment`: used for resource tags.
2. In `config-as-code/environments/egov-demo-azure-secrets.yaml`, put your SSH private key under `cluster-configs.secrets.git-sync`, between the `BEGIN` and `END` lines.

Leave the DB passwords (`demo123456`) and the filestore placeholders (`aswedfghew`, `xdefghgdxc`) in `egov-demo-azure-secrets.yaml` as they are. The workflow replaces them with the GitHub secrets at run time, so the real values are never committed.

### 5. Run it

Push the changes to `release-githubactions-azure`. Open the **Actions** tab and watch `DIGITClusterworkflow-Azure`. When it finishes, the last step prints the load balancer IP. Point your domain (the `domain_name` from `input.yaml`) at that IP.

To connect to the cluster from your machine:

```bash
az aks get-credentials --resource-group <resource_group> --name <cluster_name>
```

---

## Generate an SSH key pair

Use one of these:

- **OpenSSL:**

  ```bash
  openssl genpkey -algorithm RSA -out private_key.pem
  openssl rsa -pubout -in private_key.pem -out public_key.pem
  ```

- An online generator such as https://8gwifi.org/sshfunctions.jsp. Use this for demos only, never for production.

Add the public key to the GitHub account that can read the config and MDMS repositories. Put the private key in your cloud's secrets file, as described above. Don't commit a real private key to a public fork.

## Create a superuser

Connect to the cluster (see the command for your cloud above), then forward the user service:

```bash
kubectl port-forward svc/egov-user -n egov 8080:8080
```

In another terminal, run:

```bash
curl --location 'http://localhost:8080/user/users/_createnovalidate' \
--header 'Content-Type: application/json' \
--data-raw '{
  "requestInfo": {
    "apiId": "Rainmaker",
    "ver": ".01",
    "ts": null,
    "action": "_update",
    "did": "1",
    "key": "",
    "msgId": "20170310130900|en_IN",
    "authToken": "51e00caf-3218-4f15-ba70-a45f7d40abc1"
  },
  "user": {
    "userName": "<<USERNAME>>",
    "name": "Admin User",
    "gender": null,
    "mobileNumber": "9898989898",
    "type": "EMPLOYEE",
    "active": true,
    "password": "<<PASSWORD>>",
    "roles": [
      {
        "name": "Super User",
        "code": "SUPERUSER",
        "tenantId": "mz"
      }
    ],
    "emailId": "xyz@gmail.com",
    "tenantId": "mz"
  }
}'
```

## Remove the installation

Each workflow has a `terraform_infra_destruction` job that deletes the load balancer and then destroys everything Terraform created.

1. Open the **Actions** tab.
2. Choose `DIGITClusterworkflow` (AWS) or `DIGITClusterworkflow-Azure` (Azure).
3. Click **Run workflow**, pick the branch for that cloud and type `destroy`.
4. Watch the job until it finishes. A green run means the infrastructure was destroyed. If a step fails, check its log before running it again.

On Azure, the destroy job does not delete the resource group, the Terraform state storage account or the filestore storage account. Delete them yourself if you no longer need them.
