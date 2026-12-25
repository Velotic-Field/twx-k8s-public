<a id="deploying-thingworx-10x"></a>

# ThingWorx 10.x

The earlier chapters explain each part of a deployment with ThingWorx 9.7 examples (`test0` to `test4` in `project/9.7`). For ThingWorx 10, start from the folders `project/10.0`, `project/10.1` and `project/10.2` instead. They were made for ThingWorx 10.0.5, 10.1.3 and 10.2.1 and deployed on AKS. Each has the same four cases:

| Folder | Contents |
|--------|----------|
| `case1-postgres` | **Development only** — one ThingWorx, PostgreSQL in the cluster |
| `case2-sqlserver` | **Development only** — one ThingWorx, SQL Server in the cluster |
| `case3-ha-cx-scm` | HA with two ThingWorx, three Ignite and three ZooKeeper, two Connection Servers, SCM, external PostgreSQL |
| `case4-ha-scm-emessage` | HA like case 3 with the eMessage Connector. The Connection Server is included, but off |

The cases for 10.2 also have AI Assistant. `project/10.2` has a fifth case, `case5-ha-scm-emessage-tls`: case 4 with TLS inside the cluster.

> **Use case 1 and case 2 for development only.** Their database is one pod. SQL Server runs with the Developer edition, which is not licensed for production.

This chapter uses `project/10.2/case1-postgres`. The commands are the same in the other folders, and the README of each folder lists what is different there.

## Before you start

You need the AKS cluster, monitoring stack, certificate manager, ingress and DNS record from the earlier chapters, and:

- **Helm 4 and Helmsman 4.** The samples were tested with Helm v4.3.1, Helmsman v4.0.5 and helm-diff v3.15.16.
- **Python 3** for the check script: `pip install -r tools/requirements.txt`.
- **The container images in your own registry.** `IMAGES.md` in each sample lists the exact names and tags, and the keys that set them. SQL Server needs its own ThingWorx images. The samples use the same repository names below `IMAGE_REGISTRY`, so keep those names when you push.
- **A ThingWorx license file.** An expired license does not stop the deployment. Composer then shows a red banner.
- **Names that match your cluster.** The README of each sample lists the cluster issuer, ingress class and storage classes that it expects, and how to check them.
- **Nodes that can pull the images** from your registry without a secret.

## Fill in your values

```Shell
cd project/10.2/case1-postgres
cp customer.env.template customer.env
```

`customer.env.template` explains every value. Remove the leading `#` of every key and fill in the value. Each application key shows an example with the minimum length: replace it with your own, for example from `uuidgen`, or `New-Guid` in PowerShell. Then check the file in Bash:

```Shell
../../../tools/check-env.sh .
```

The script names every value that is empty or still an example. Helmsman only stops when a key is missing.

To encode the license on Linux:

```Shell
base64 -w0 license.bin
```

On Powershell:

```Powershell
[Convert]::ToBase64String([IO.File]::ReadAllBytes("$PWD\license.bin"))
```

Three files take part in a deployment:

| File | Purpose | Edit it? |
|------|---------|----------|
| `common.yaml` | the list of Helm releases and chart versions | no |
| `common.env` | default values for this ThingWorx version | no, a new version replaces it |
| `customer.env` | your values; they override `common.env` | yes |

**Caution**: `customer.env` holds passwords and the license. Keep it out of version control. The output of `--dry-run` shows the same values, so do not share it.

## Deploy

Select the cluster and check it first. `DEPLOYMENT_CONTEXT` in `customer.env` is only a name that Helmsman stores with the releases. It does not select the cluster.

```Shell
kubectl config use-context <your context>
../../../tools/check-target.sh <your context> <namespace>
```

```Shell
helmsman -subst-env-values -f common.yaml -e common.env \
    -e customer.env --dry-run
```

Then deploy. The two scripts stop the command when the settings, the cluster or the namespace are wrong:

```Shell
../../../tools/check-env.sh . \
  && ../../../tools/check-target.sh <your context> <namespace> . \
  && helmsman -subst-env-values -f common.yaml -e common.env \
    -e customer.env --apply
```

ThingWorx is then at `https://sn-thingworx-<namespace>.<cluster name>.<domain>/Thingworx`. For the HA samples the name starts with `ha-`.

## Check the result

```Shell
kubectl get pods,certificate -n <namespace>
```

All pods must be `Running` or `Completed` and every certificate `True`. Then log in to Composer as `Administrator`.

For the HA samples, also check that the cluster formed. ZooKeeper must have one leader:

```Shell
kubectl exec ha-zookeeper-0 -n <namespace> \
    -c zookeeper -- zkServer.sh status
```

Ignite must report three servers and two clients, one client for each ThingWorx:

```Shell
kubectl logs ha-ignite-0 -n <namespace> --all-containers \
    | grep -oE 'servers=[0-9]+, clients=[0-9]+' | tail -1
```

## AI Assistant

AI Assistant needs PostgreSQL, also when ThingWorx uses SQL Server. It uses two addresses of ThingWorx:

- the **internal** address of the service in the cluster, for all calls from AI Assistant to ThingWorx. They do not leave the cluster and need no public DNS name or certificate.
- the **external** address, only for the login page in the browser of the user.

The samples set both in `ai_assistant/provisioning.yaml`. Users open AI Assistant at `https://<ThingWorx host>/Thingworx/Apps/AIAssistant` and log in with their ThingWorx account. ThingWorx forwards the requests, so AI Assistant has no ingress.

It starts without a language model, but it can answer only when `LLM_API_BASE`, `LLM_API_KEY` and `LLM_MODEL` point to a working service. The README of each sample says whether the test covered real answers.

## TLS inside the cluster

In cases 1 to 4, HTTPS ends at the ingress controller. Behind it, the components talk to each other mostly without TLS. That is enough when you trust the network of the cluster. If your rules ask for encryption there too, use `project/10.2/case5-ha-scm-emessage-tls`.

The deployment creates private CAs with cert-manager, so you do not prepare certificates. Read the section "TLS inside the cluster" in its [README](https://github.com/Velotic-Field/twx-k8s-public/blob/main/project/10.2/case5-ha-scm-emessage-tls/README.md) before you choose it. It lists which connections use TLS, how each certificate is checked, what still has no TLS, what happens when a certificate is renewed, and which security settings your cluster must allow.

To move from case 4 to case 5, test it on a copy first: that change was not tested in place.

## Helm 4 rejects unknown fields

Helm 4 sends new releases to the API server with server-side apply. A field that is misspelled or in the wrong place is now an error; Helm 3 ignored it. If you add your own values and see `field not declared in schema`, test the change against your cluster before you apply it:

```Shell
python tools/check_sample.py project/10.2/case1-postgres \
    -e project/10.2/case1-postgres/customer.env --context <context>
```
