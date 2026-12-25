# ThingWorx 10.0.5: HA with SCM and eMessage Connector

A ThingWorx cluster with Ignite, ZooKeeper, Software Content Management, the eMessage Connector and an external database. The Connection Server is included, but off.

| Item | Value |
|------|-------|
| ThingWorx | 10.0.5, 2 replicas, image `10.0.5-b1252-eMudraCvePatch` |
| Ignite | 4.3.5.3, 3 replicas |
| ZooKeeper | 3.8.6, 3 replicas |
| Database | external PostgreSQL (Azure Database for PostgreSQL Flexible Server) |
| Connection Server | 9.3.0.4, 2 replicas, **off** by default, see "Connection Server" |
| SCM | 10.0.0 extensions (Utilities Core and Software Content Management) |
| eMessage Connector | 2.7.0.15, 1 replica |
| Releases | 19 |

**Tested** on 2026-12-24: a new deployment on AKS with Kubernetes 1.35, Helm 4.3.1 and Helmsman 4.0.5. Checked: login and a wrong password, writing and reading a property and a file, all releases deployed, all pods ready without a restart, valid certificates. Ignite had three servers and two clients. The SCM extensions were installed. The eMessage Connector was connected to ThingWorx.

**Not tested:** the sample with `CXSERVER_ENABLED=true`, an upgrade, a backup and restore, an outage of a node.

Images: see [IMAGES.md](IMAGES.md). Push all of them to your registry first.

## Database

Create an Azure Database for PostgreSQL Flexible Server first; the guide has a chapter about it. The cluster must reach it on port 5432.

| Key | Meaning |
|-----|---------|
| `POSTGRES_HOST` | host name of the server |
| `POSTGRES_ADMIN_USERNAME`, `POSTGRES_ADMIN_PASSWORD` | administrator of the server |
| `TWX_DATABASE_SCHEMA`, `TWX_DATABASE_USERNAME`, `TWX_DATABASE_PASSWORD` | database and user of ThingWorx |

The deployment creates the database and the user. If several deployments share one server, give each of them other names in `customer.env`. Otherwise they write to the same database.

## Before you start

The cluster needs an ingress controller, cert-manager, the Prometheus operator and a DNS record. See [the overview of the samples](../../README.md) and, in the release package, the chapter [Deploying ThingWorx 10.x](../../../guide/17-deploying-thingworx-10.md).

The cluster needs at least three nodes, because the replicas of a component run on different nodes.

Check that these defaults in `common.env` exist in your cluster. If a name differs, set the key in `customer.env`:

| Key | Default | Check with |
|-----|---------|------------|
| `CLUSTER_ISSUER_NAME` | `letsencrypt-cluster-issuer` | `kubectl get clusterissuer` |
| `TWX_URL_INGRESS_ID` | `nginx` | `kubectl get ingressclass` |
| `THINGWORX_STORAGE_PVC_CLASS` | `azurefile-csi` | `kubectl get storageclass`; it must allow `ReadWriteMany` |
| `ZOOKEEPER_PVC_STORAGECLASS` | `managed-csi` | `kubectl get storageclass` |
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

<https://ha-thingworx-thingworx.demo-aks.example.com/Thingworx/Composer/>

It is built as `https://<DEPLOYMENT_NAME>-thingworx-<DEPLOYMENT_NAMESPACE>.<CLUSTER_NAME>.<CLUSTER_DOMAIN>/Thingworx/Composer/`:

| Key | Value | From |
|-----|-------|------|
| `DEPLOYMENT_NAME` | `ha` | `common.env` |
| `DEPLOYMENT_NAMESPACE` | `thingworx` | example, set it in `customer.env` |
| `CLUSTER_NAME` | `demo-aks` | example, set it in `customer.env` |
| `CLUSTER_DOMAIN` | `example.com` | example, set it in `customer.env` |

After you change a key, show your URL with this command, from the folder that holds `tools/`:

```shell
python tools/show_url.py project/10.0/case4-ha-scm-emessage -e customer.env
```
<!-- URL-END -->

Log in as `Administrator` with the password in `THINGWORX_INITIAL_ADMIN_PASSWORD`.

## Connection Server

The sample contains the Connection Server, but does not install it. To use it, set this in `customer.env` and deploy again:

```shell
CXSERVER_ENABLED=true
```

This installs six more releases and changes the ingress, so that `/Thingworx/WS` goes to the Connection Server. Without it, that path goes to ThingWorx itself. `CXSERVER_APP_KEY` must have a value in both cases.

## eMessage Connector

eMessage agents connect to a host name of their own, not to the ThingWorx host:

```
https://<DEPLOYMENT_NAME>-emessage-<DEPLOYMENT_NAMESPACE>.<CLUSTER_NAME>.<CLUSTER_DOMAIN>
```

It gets its own certificate from the same issuer. The host answers only after that certificate is `Ready`, which can take some minutes longer than the rest of the deployment. `EMESSAGE_AES_KEY` is only for older agents that encrypt their messages. Leave it empty if you have none. The key has a special format: with random text the connector does not start.

## Limits

- The upgrade chapter of the guide is **not** for this sample. Use the backup of your database service and of the file share.
- The replica counts are fixed in the generated files, because certificates and addresses depend on them.
