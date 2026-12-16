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

- A GitHub account, and a fork of this repository in your organization. When you fork, **untick "Copy the `master` branch only"**, so the fork also gets the `release-githubactions` and `release-githubactions-azure` branches. Fork `health-campaign-config` the same way, so it keeps its `DEMO` branch.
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
| `AWS_DEFAULT_REGION` | The AWS region to install in, e.g. `ap-south-1` |
| `AWS_REGION` | The same region as `AWS_DEFAULT_REGION` |

The workflow takes the region only from these two secrets: Terraform, the state bucket and `kubectl` all use it, and the cluster is placed in the first two availability zones of that region. Any AWS region works; set both secrets to the same value.

### 3. Fill in the inputs

On the `release-githubactions` branch:

1. In `infra-as-code/terraform/sample-aws/input.yaml`, set `cluster_name`, `db_name`, `db_username`, `domain_name` and `terraform_state_bucket_name`.
2. In `config-as-code/environments/egov-demo.yaml`, set `egov-filestore.fixed-bucketname` to your S3 bucket.
3. In `config-as-code/environments/egov-demo-secrets.yaml`:
   - Under `cluster-configs.secrets.egov-filestore`, set `aws-key` and `aws-secret-key` to an IAM user that can access the filestore bucket.
   - Under `cluster-configs.secrets.git-sync`, put your SSH private key between the `BEGIN` and `END` lines.

The DB password `demo123456` in the secrets file must match the `db_password` the workflow passes to Terraform. Change both together if you change it.

### 4. Run it

Push the changes to `release-githubactions`. Open the **Actions** tab and watch `DIGITClusterworkflow`. When it finishes, the last step prints the load balancer hostname. Point your domain (the `domain_name` from `input.yaml`) at that hostname with a **CNAME** record.

To connect to the cluster from your machine:

```bash
aws eks update-kubeconfig --region <AWS_REGION> --name <cluster_name>
```

To read the load balancer hostname yourself (the ingress controller runs in the `default` namespace; the DIGIT services run in `egov`):

```bash
kubectl get svc nginx-ingress-controller -n default -o jsonpath='{.status.loadBalancer.ingress[0].hostname}'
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

To read the load balancer IP yourself (the ingress controller runs in the `default` namespace; the DIGIT services run in `egov`):

```bash
kubectl get svc nginx-ingress-controller -n default -o jsonpath='{.status.loadBalancer.ingress[0].ip}'
```

---

## Generate an SSH key pair

Use one of these:

- **OpenSSL:**

  ```bash
  openssl genpkey -algorithm RSA -out private_key.pem
  ssh-keygen -y -f private_key.pem > ssh_public_key
  ```

- An online generator such as https://8gwifi.org/sshfunctions.jsp. Use this for demos only, never for production.

Add the public key (`ssh_public_key`) to the GitHub account that can read the config and MDMS repositories. Put the private key in your cloud's secrets file, as described above: replace everything from the `BEGIN` line to the `END` line, keeping the same indentation.

Don't commit `private_key.pem` or `ssh_public_key` to the repository, and don't commit a real private key to a public fork. Only the indented copy of the private key goes into the secrets file.

## Service secrets and settings (both clouds)

Some services need secrets that are not shipped in this repository and that the installer does not create. **Get the values from the DevOps team or HCM Product Engineering.** The keys are listed for reference in your cloud's secrets file (`egov-demo-secrets.yaml` or `egov-demo-azure-secrets.yaml`) under `cluster-configs.secrets`:

| Secret | Key | Needed for |
|---|---|---|
| `project-factory` | `basesecret` | project-factory (campaign creation). The pod doesn't start without it. Never change it on a running cluster: it encrypts the user credentials project-factory stores. |
| `egov-notification-push` | `fcm-service-account-key-json` | Push notifications. Needed only if you turn push on (below). |

After the workflow has created the cluster, connect to it and create the secrets in the `egov` namespace:

```bash
kubectl create secret generic project-factory -n egov \
  --from-literal=basesecret='<value from DevOps / HCM Product Engineering>'

# Only if push notifications are turned on (fcm-enabled: "true")
kubectl create secret generic egov-notification-push -n egov \
  --from-file=fcm-service-account-key-json=<firebase-service-account.json>
```

Pods waiting for a secret start on their own once it exists.

In your cloud's environment file (`egov-demo.yaml` or `egov-demo-azure.yaml`):

- **Push notifications** are off by default (`egov-notification-push.fcm-enabled: "false"`). To turn them on, set it to `"true"` and add the Firebase service-account JSON above.
- **Malware alert mails** go to `egov-malware-detection.mail-alert-recipients`. Replace the placeholder `your-team@example.com` with your team's address(es).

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

## Updating an existing cluster

If you redeploy an existing cluster with this version of the repository:

- **zuul** is no longer installed (all traffic goes through `gateway`). A zuul deployment from an earlier install keeps running until you remove it: `helm uninstall zuul -n egov`.
- **url-shortening** no longer has a public route. Other services still reach it inside the cluster.
- **clamav on AWS** now uses the cluster's default storage class (`gp3`) instead of `gp2`. Kubernetes doesn't allow changing a StatefulSet's storage class, so on an AWS cluster where clamav already runs, run this once before the redeploy (it keeps the pod and its disk):

  ```bash
  kubectl delete statefulset clamav -n security --cascade=orphan
  ```

## Remove the installation

Each workflow has a `terraform_infra_destruction` job that deletes the load balancer and then destroys everything Terraform created.

1. Open the **Actions** tab.
2. Choose `DIGITClusterworkflow` (AWS) or `DIGITClusterworkflow-Azure` (Azure).
3. Click **Run workflow**, pick the branch for that cloud and type `destroy`.
4. Watch the job until it finishes. A green run means the infrastructure was destroyed. If a step fails, check its log before running it again.

On Azure, the destroy job does not delete the resource group, the Terraform state storage account or the filestore storage account. Delete them yourself if you no longer need them.
