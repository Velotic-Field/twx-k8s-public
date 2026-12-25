<a id="helm-chart-repository"></a>

# Helm repository

All Helm charts that the deployments in this guide use are in one public repository, [Velotic-Field/thingworx-charts](https://github.com/Velotic-Field/thingworx-charts). It needs no user name or token.

## Add the repository

The commands are the same on Linux, Mac and PowerShell:

```shell
helm repo add thingworx-charts https://velotic-field.github.io/thingworx-charts/
helm repo update
```

If you added `thingworx-charts` from another address before, replace it with the following command in Bash:

```shell
helm repo add thingworx-charts \
  https://velotic-field.github.io/thingworx-charts/ --force-update
```

In PowerShell, use a backtick for continuation.

```powershell
helm repo add thingworx-charts `
  https://velotic-field.github.io/thingworx-charts/ --force-update
```

## Update and check

Run this command to get new chart versions:

```shell
helm repo update thingworx-charts
```

List the charts, and all versions of one chart:

```shell
helm search repo thingworx-charts
helm search repo thingworx-charts/thingworx-server --versions
```

Get one fixed version, to check that your computer reaches the repository. This needs no login:

```shell
helm pull thingworx-charts/thingworx-server --version 1.3.4
```

## How the deployments use it

Every deployment names the repository in its `common.yaml`, and Helmsman adds it when it runs:

```yaml
helmRepos:
  thingworx-charts: "${THINGWORX_CHART_REPOSITORY}"
```

The address is in `common.env`:

```shell
THINGWORX_CHART_REPOSITORY: 'https://velotic-field.github.io/thingworx-charts/'
```

Each deployment also fixes the version of every chart, so a new version in the repository does not change it. Do not change these versions unless you have tested the combination.

The monitoring stack, cert-manager and the ingress controller are installed once for each cluster. Their chapters show where their charts come from.
