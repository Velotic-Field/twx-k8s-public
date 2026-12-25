# Samples

Each folder is a complete deployment: Helm releases, settings, a `README.md` with the commands and the URL, and an `IMAGES.md` with the container images it needs.

## Choose a version and a case

The folders `10.0`, `10.1` and `10.2` have the same four cases:

| Folder | ThingWorx | Database | Other components |
|--------|-----------|----------|------------------|
| `case1-postgres` | 1 pod | PostgreSQL pod | |
| `case2-sqlserver` | 1 pod | SQL Server pod | |
| `case3-ha-cx-scm` | HA, 2 pods | external PostgreSQL | Connection Server, SCM |
| `case4-ha-scm-emessage` | HA, 2 pods | external PostgreSQL | SCM, eMessage Connector; Connection Server included, but off |

`10.2` has one more case:

| Folder | ThingWorx | Database | Other components |
|--------|-----------|----------|------------------|
| `case5-ha-scm-emessage-tls` | HA, 2 pods | external PostgreSQL | like case 4, with TLS between the components inside the cluster |

All cases for 10.2 also have AI Assistant. It keeps its data in PostgreSQL, also in `case2-sqlserver`.

**The cases with a database pod are for developers.** The pod is not highly available. The SQL Server pod uses the Developer edition, which is not licensed for production.

| Folder | ThingWorx | Images | Image tag for SQL Server |
|--------|-----------|--------|--------------------------|
| `10.2` | 10.2.1 | `10.2.1-b148-eMudraCvePatch` | `10.2.1-b148` |
| `10.1` | 10.1.3 | `10.1.3-b727-eMudraCvePatch` | `10.1.3-b727` |
| `10.0` | 10.0.5 | `10.0.5-b1252-eMudraCvePatch` | `10.0.5-b1252` |
| `9.7` | 9.7.0 | see `IMAGES.md` | |

`9.7` has five examples that the guide explains step by step:

| Folder | ThingWorx | Database | Other components |
|--------|-----------|----------|------------------|
| `test0` | 1 pod | PostgreSQL pod | |
| `test1` | 1 pod | external PostgreSQL | InfluxDB, Connection Server |
| `test2` | 1 pod | external PostgreSQL | InfluxDB, eMessage Connector |
| `test3` | HA, 2 pods | external PostgreSQL | InfluxDB, Connection Server |
| `test4` | HA, 2 pods | external PostgreSQL | InfluxDB, Connection Server, eMessage Connector |

The other folders, `dashboards`, `dockers`, `helper` and `templates`, hold files that the guide uses.

## What was tested

Every sample was installed on AKS with Kubernetes 1.35, Helm 4.3.1, Helmsman 4.0.5 and helm-diff 3.15.16. The README of each sample says what was checked and what was not. The samples in `9.7` were installed before their passwords and keys moved to `customer.env`; after that, they were checked with a dry-run only.

## Prerequisites

- An AKS cluster with ingress-nginx, cert-manager with a `ClusterIssuer`, and the Prometheus operator CRDs. The guide describes all three: open `guide/SUMMARY.md` in the release package.
- A DNS record for `*.<cluster name>.<domain>` that points to the ingress controller.
- All images from `IMAGES.md` in one registry that the nodes can pull from without a secret, for example an attached Azure Container Registry.
- For an external database: an Azure Database for PostgreSQL Flexible Server that the cluster can reach.
- Helm, the helm-diff plugin and Helmsman.
- Bash for the scripts in `tools/`. On Windows use Git Bash or WSL.

## Deploy a 10.x sample

First select the cluster and check it with `tools/check-target.sh`, as described in the README of the sample. `DEPLOYMENT_CONTEXT` does not select the cluster.

```shell
cp customer.env.template customer.env     # remove the # and fill in every value
helmsman -subst-env-values -f common.yaml -e common.env -e customer.env --dry-run
../../../tools/check-env.sh . && ../../../tools/check-target.sh <your context> <DEPLOYMENT_NAMESPACE> . \
  && helmsman -subst-env-values -f common.yaml -e common.env -e customer.env --apply
```

- `check-env.sh` names every value that is empty, still an example or not allowed. `check-target.sh` stops when another cluster or namespace is selected. Helmsman itself only stops when a key is missing.
- To change a default from `common.env`, set it in `customer.env`. Do not edit `common.env`: a new product version replaces it.
- A `$` in a value has a special meaning. Avoid it in passwords.
- `customer.env` holds passwords and the license, and dry-run output shows them. Keep both out of git and tickets.
- cert-manager requests the certificate because of the `cert-manager.io/cluster-issuer` annotation in `thingworx/main.yaml`. To use your own certificate, remove that line and create the TLS secret `<deployment name>-thingworx-ingress-tls`.

The samples in `9.7` keep most settings in `common.env`. Follow the README in the folder.

## Limits

- The upgrade chapter of the guide is only for `case1-postgres`. It does not cover the database of AI Assistant.
- An upgrade of the SQL Server and HA samples was not tested.
