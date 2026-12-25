# ThingWorx 10.2.1: SQL Server in the cluster

One ThingWorx with a SQL Server pod, for development.

| Item | Value |
|------|-------|
| ThingWorx | 10.2.1, 1 replica, image `10.2.1-b148` |
| Database | SQL Server 2022 in the cluster, 1 pod, not highly available |
| AI Assistant | 1.0.1, database: PostgreSQL 17.9 in the cluster, only for AI Assistant |
| Releases | 14 |

**Tested** on 2026-12-24: a new deployment on AKS with Kubernetes 1.35, Helm 4.3.1 and Helmsman 4.0.5. Checked: login and a wrong password, writing and reading a property and a file, all releases deployed, all pods ready without a restart, valid certificates. The login to AI Assistant through ThingWorx worked.

**Not tested:** an upgrade, a backup and restore, an outage of a node, and an answer from AI Assistant: the test had no language model.

Images: see [IMAGES.md](IMAGES.md). Push all of them to your registry first.

## Database

**This sample is for developers, not for production.** SQL Server runs as one pod with the edition `Developer`, which Microsoft licenses for development and test only. The deployment accepts the [license terms of SQL Server](https://go.microsoft.com/fwlink/?linkid=857698) for you (`acceptEula` in `mssql/main.yaml`). Read them first.

ThingWorx for SQL Server uses its own images: `tw-platform-mssql` and `mssql-init-twx`. You cannot switch this sample to PostgreSQL by changing a key. The SQL Server images of this version have no build with the certificate patch (`eMudraCvePatch`) that the PostgreSQL images have.

AI Assistant does not support SQL Server, so this sample also has a PostgreSQL pod that only AI Assistant uses.

## Before you start

The cluster needs an ingress controller, cert-manager, the Prometheus operator and a DNS record. See [the overview of the samples](../../README.md) and, in the release package, the chapter [Deploying ThingWorx 10.x](../../../guide/17-deploying-thingworx-10.md).

Check that these defaults in `common.env` exist in your cluster. If a name differs, set the key in `customer.env`:

| Key | Default | Check with |
|-----|---------|------------|
| `CLUSTER_ISSUER_NAME` | `letsencrypt-cluster-issuer` | `kubectl get clusterissuer` |
| `TWX_URL_INGRESS_ID` | `nginx` | `kubectl get ingressclass` |
| `THINGWORX_STORAGE_PVC_CLASS` | `azurefile-csi` | `kubectl get storageclass`; it must allow `ReadWriteMany` |
| `POSTGRES_STORAGE_CLASS` | `managed-csi` | `kubectl get storageclass` |
| `MSSQL_STORAGE_CLASS` | `managed-csi` | `kubectl get storageclass` |
| `DOCKER_REGISTRY_PULL_SECRET` | `registry-credentials` | see below |

With a wrong issuer, everything is deployed but the certificate never becomes `Ready`.

If your issuer uses DNS-01 and your domain has a wildcard record, the host name may not resolve for some minutes after the first deployment. The temporary record for the certificate hides the wildcard, and DNS servers remember that. Wait, then try again.

**Pulling the images.** The nodes must be able to pull from `IMAGE_REGISTRY` without a secret, for example with `az aks update -g <resource group> -n <cluster> --attach-acr <registry>`. Most charts of the sample do not use the pull secret, so the secret alone is not enough. If it does not exist, Kubernetes shows a warning and still pulls the image.

## Configure

```shell
cp customer.env.template customer.env
```

In `customer.env`, remove the leading `#` of every key and fill in the value; the template explains each one. To change a default from `common.env`, set it in `customer.env` too. Do not edit `common.env`. Each application key shows an example with the minimum length. Replace it with your own, for example from `uuidgen`, or `New-Guid` in PowerShell.

Then check the file in Bash. The script finds empty values and examples that you did not replace. Helmsman only stops when a key is missing.

```shell
../../../tools/check-env.sh .
```

## Select the cluster

Helmsman, `helm` and `kubectl` work on the cluster that is selected in your kubeconfig. `DEPLOYMENT_CONTEXT` does **not** select it: it is only a name that Helmsman stores with the releases. Keep the name after the first deployment.

Run this in Bash (on Windows in Git Bash or WSL), in this folder:

```shell
kubectl config use-context <your context>
../../../tools/check-target.sh <your context> <DEPLOYMENT_NAMESPACE>
```

Compare the API server and the namespace with what you expect. The script fails when another cluster is selected.

## Deploy

```shell
helmsman -subst-env-values -f common.yaml -e common.env -e customer.env --dry-run
```

Then deploy. The two scripts run first, and stop the command when the settings, the cluster or the namespace are wrong. If you call `helmsman` alone, nothing checks this.

```shell
../../../tools/check-env.sh . && ../../../tools/check-target.sh <your context> <DEPLOYMENT_NAMESPACE> . \
  && helmsman -subst-env-values -f common.yaml -e common.env -e customer.env --apply
```

The dry-run output shows passwords and the license. Do not share it.

## Access

<!-- URL-START: written by tools/show_url.py -->
Example URL. The real one depends on your `customer.env`:

<https://sn-thingworx-thingworx.demo-aks.example.com/Thingworx/Composer/>

It is built as `https://<DEPLOYMENT_NAME>-thingworx-<DEPLOYMENT_NAMESPACE>.<CLUSTER_NAME>.<CLUSTER_DOMAIN>/Thingworx/Composer/`:

| Key | Value | From |
|-----|-------|------|
| `DEPLOYMENT_NAME` | `sn` | `common.env` |
| `DEPLOYMENT_NAMESPACE` | `thingworx` | example, set it in `customer.env` |
| `CLUSTER_NAME` | `demo-aks` | example, set it in `customer.env` |
| `CLUSTER_DOMAIN` | `example.com` | example, set it in `customer.env` |

After you change a key, show your URL with this command, from the folder that holds `tools/`:

```shell
python tools/show_url.py project/10.2/case2-sqlserver -e customer.env
```
<!-- URL-END -->

Log in as `Administrator` with the password in `THINGWORX_INITIAL_ADMIN_PASSWORD`.

## AI Assistant

Users reach the assistant through ThingWorx at `/Thingworx/Apps/AIAssistant`. It has no ingress of its own. It needs a language model service, which this sample does not contain:

| Key | Meaning |
|-----|---------|
| `LLM_PROVIDER` | kind of service, default `azure` |
| `LLM_API_BASE`, `LLM_API_KEY` | address and key of the service |
| `LLM_MODEL` | name of the model or deployment, default `gpt-4.1` |
| `LLM_API_VERSION` | API version, only if your service needs one |

The assistant starts without a working service, but it cannot answer then. Prompts and the ThingWorx data that belongs to them go to that service. Check that your company allows it.

AI Assistant uses two addresses of ThingWorx, set in `ai_assistant/provisioning.yaml`:

| Address | Used for |
|---------|----------|
| internal, `http://<DEPLOYMENT_NAME>-twx-thingworx:8080` | all calls from AI Assistant to ThingWorx. They stay in the cluster and need no public DNS name or certificate |
| external, the URL under "Access" | the login page and the way back from it, in the browser of the user |

## Limits

- AI Assistant runs without some security settings: its root file system is writable, and `allowPrivilegeEscalation` and `fsGroup` are not set, because the chart writes them in a place that Helm 4 rejects. If your cluster enforces rules for pods, for example the Pod Security Standard `restricted`, check them first.
- The tag of the SQL Server image, `2022-latest`, moves to newer builds, so you can get another build than the one in the test. For repeatable deployments, push a build with a fixed tag to your registry and set `MSSQL_IMAGE_TAG`.
- The upgrade chapter of the guide is **not** for this sample. Use the backup of your database server and of the file share.
