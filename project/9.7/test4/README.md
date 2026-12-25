# test4: HA with an external database, Connection Server and eMessage Connector

Uses Azure Database for PostgreSQL Flexible Server. Create the server first, see the guide.

| Item | Value |
|------|-------|
| ThingWorx | 9.7.0, 2 replicas |
| Ignite, ZooKeeper | 3 replicas each |
| Database | external PostgreSQL |
| Property data | InfluxDB 1.8 in the cluster |
| Connection Server | 9.3.0, 1 replica |
| eMessage Connector | 2.6.0, 1 replica |

This example is for ThingWorx 9.7. For ThingWorx 10.x, see [the overview of the samples](../../README.md).

**Tested** on 2026-12-24: a new deployment on AKS with Kubernetes 1.35, Helm 4.3.1 and Helmsman 4.0.5. Login worked, and a property and a file could be written and read. The Connection Server and the eMessage Connector connected to ThingWorx, and the Ignite and ZooKeeper clusters were complete. No agent was connected. After this test, the passwords and keys of the example moved to `customer.env`. That change was checked with a dry-run only, not with a new deployment.

**Not tested:** an upgrade, a restore, an outage of a node and the certificate setting of this example. For the test, cert-manager made the certificate. See "Access" for the certificate.

Images: see [IMAGES.md](IMAGES.md). Push all of them to your registry first.

## Configure

**1. Passwords, keys and the license** go into `customer.env`, not into `common.env`:

```shell
cp customer.env.template customer.env
```

Remove the leading `#` of every key and fill in the value; the template explains each one. Each application key shows an example with the minimum length. Replace it with your own, for example from `uuidgen`, or `New-Guid` in PowerShell.

`EMESSAGE_AES_KEY` is only for older agents that encrypt their messages. Leave it out if you have none.

**2. All other settings** are in `common.env`:

| Key | Value |
|-----|-------|
| `DEPLOYMENT_CONTEXT` | a name for this deployment, see "Select the cluster" |
| `DEPLOYMENT_NAMESPACE` | namespace, default `test4` |
| `DOMAIN` | domain that points to your ingress controller |
| `THINGWORX_IMAGE_REGISTRY` | registry that holds the images |
| `TWX_DB_HOST`, `DB_ADMIN_USERNAME`, `TWX_DATABASE_USERNAME`, `TWX_DATABASE_SCHEMA` | the external PostgreSQL server, its accounts and the database |
| `*_POOL_NAME` | node pools for the pods, default `default`. Replicas of one component run on different nodes, so a pool needs three nodes or the autoscaler |
| `THINGWORX_STORAGE_CLASS` | storage class from the storage chapter of the guide |

<!-- Add the keys that customers change most often here. -->

**3. Check** `customer.env` in Bash. The script finds empty values and examples that you did not replace. Helmsman only stops when a key is missing.

```shell
../../../tools/check-env.sh .
```

`customer.env` is in `.gitignore`. Do not commit it.

## Select the cluster

Helmsman, `helm` and `kubectl` work on the cluster that is selected in your kubeconfig. `DEPLOYMENT_CONTEXT` does **not** select it: it is only a name that Helmsman stores with the releases. Keep the name after the first deployment.

Run this in Bash (on Windows in Git Bash or WSL), in this folder:

```shell
kubectl config use-context <your context>
../../../tools/check-target.sh <your context> <DEPLOYMENT_NAMESPACE>
```

Compare the API server and the namespace with what you expect. The script fails when another cluster is selected.

## Deploy

All charts come from [Velotic-Field/thingworx-charts](https://github.com/Velotic-Field/thingworx-charts). Helmsman adds the repository itself.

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
ThingWorx URL with the values in `common.env`:

<https://ha-thingworx-test4.dxudemo-aks.demo.edc.devops.twx.velotic.io/Thingworx/Composer/>

It is built as `https://<DEPLOYMENT_NAME>-thingworx-<DEPLOYMENT_NAMESPACE>.<DOMAIN>/Thingworx/Composer/`:

| Key | Value | From |
|-----|-------|------|
| `DEPLOYMENT_NAME` | `ha` | `common.env` |
| `DEPLOYMENT_NAMESPACE` | `test4` | `common.env` |
| `DOMAIN` | `dxudemo-aks.demo.edc.devops.twx.velotic.io` | `common.env` |

After you change a key, show your URL with this command, from the folder that holds `tools/`:

```shell
python tools/show_url.py project/9.7/test4
```
<!-- URL-END -->

Log in as `Administrator` with the password in `THINGWORX_INITIAL_ADMIN_PASSWORD`. The example uses the default certificate of the ingress controller, so that certificate must cover your domain. Otherwise browsers show a warning or block the page. If it does not, use cert-manager as the folders under `project/10.2` do: in `deployment/thingworx.yaml`, add the annotation `cert-manager.io/cluster-issuer` with your issuer and set `secretName` under `ingress.tls`.
