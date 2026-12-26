<a id="deploying-first-thingworx"></a>

# Standalone deployment

Prepare the files for your first ThingWorx instance on AKS. This example uses the 9.7 project layout.

> **Before you start**
>
> Run the commands from `project/9.7/test0`. Keep credentials, license files and dry-run output private.

## Understand the folder structure

```
test0
├── deployment — values files of all components
├── common.env — values of the variables
├── common.yaml — list of the components to deploy
├── IMAGES.md — container images that the deployment needs
└── README.md — settings, commands and the ThingWorx URL
```

The `deployment` folder holds the values files of all components:

<img src="docs/12-test0-deploying-first-standalone-thingworx/image-20250218234615241.png" alt="Deployment folder with one YAML values file per component" style="zoom:50%;" />

<a id="1211-which-components-should-be-involved-in-the-deployment"></a>

### Select components

<img src="docs/12-test0-deploying-first-standalone-thingworx/image-20250218235245063.png" alt="image-20250218235245063" style="zoom:50%;" />

In the `common.yaml` file, the `enabled` field defines whether the component will be deployed or not. In the above example, `twx` and `twx-keystore-setup` will be deployed, but `twx-ingress-tls-secrets-provisioning` will be ignored.

The `priority` defines the order of execution, the lower the earlier. So, the `twx-keystore-setup` will be executed before the deployment of `twx`.

<a id="where-those-varaibles-are-defined"></a>

### Define variables

<img src="docs/12-test0-deploying-first-standalone-thingworx/image-20250218235639395.png" alt="image-20250218235639395" style="zoom:50%;" />

The variables used in the `common.yaml` file are defined in the `common.env` file.



<a id="where-the-dependency-to-the-infrastructure-are-defined"></a>

### Configure infrastructure dependencies

We know the ThingWorx deployment has dependencies, like the storage, ingress and database.

<img src="docs/12-test0-deploying-first-standalone-thingworx/image-20250218235914909.png" alt="image-20250218235914909" style="zoom:50%;" />

The dependency to the `ingress` is defined in the `thingworx.yaml` file under the `deployment` folder.

<img src="docs/12-test0-deploying-first-standalone-thingworx/image-20250219000018795.png" alt="image-20250219000018795" style="zoom:50%;" />

<img src="docs/12-test0-deploying-first-standalone-thingworx/image-20250219000042186.png" alt="image-20250219000042186" style="zoom:50%;" />

The dependency to the `storage` is defined in the `thingworx-pvc.yaml` file and also the `common.env` file. From this example, you can see that the `storageClass` can be directly defined in the `thingworx-pvc.yaml` file, or it can be a variable in the `thingworx-pvc.yaml` file and with a value in the `common.env` file. 

You can use either way to handle the variables. If you prefer to using some script language to drive the deployment, puting the value in the `common.env` may be more convincing.

The dependency to the database will be discussed later.

<a id="how-the-charts-are-located"></a>

### Locate the charts

All charts come from the repository in the [Helm repository](04-helm-chart-repository.md) chapter. The `common.yaml` file names it in the `helmRepos` section:

```yaml
helmRepos:
  thingworx-charts: "${THINGWORX_CHART_REPOSITORY}"
```

Each component then refers to a chart as `thingworx-charts/<chart name>`, directly or through a variable in `common.env`:

```yaml
  ${DEPLOYMENT_NAME}-twx-pvc-provisioning:
    chart: $PROVISION_CHART
    version: "$PROVISION_CHART_VERSION"
```

```shell
PROVISION_CHART: thingworx-charts/provisioning
PROVISION_CHART_VERSION: 1.0.11
```

## Prepare a license before your test

Please get a ThingWorx license file and make sure it includes the support of HA if you want to test HA later.

Then please use the following command to convert it to a base64 encoded string.

On Linux:

```
base64 -w 0 license.bin
```

On Mac:

```
base64 license.bin | tr -d '\n'
```

On Powershell:

```
[Convert]::ToBase64String([IO.File]::ReadAllBytes("license.bin"))
```

## Fill in passwords, keys and the license

Passwords, application keys and the license do not belong in `common.env`. They go into `customer.env`, which overrides `common.env` and is not committed:

```shell
cp customer.env.template customer.env
```

Remove the leading `#` of every key and fill in the value; paste the base64 encoded license into `THINGWORX_LICENSE_VALUE`. Each application key shows an example with the minimum length. Replace it with your own, for example from `uuidgen`, or `New-Guid` in PowerShell. Then check the file in Bash:

```shell
../../../tools/check-env.sh .
```

The script names every value that is empty or still an example. Helmsman only stops when a key is missing. Do this in each test folder that you use.



## Dry-run, deploy and destroy

### Select the cluster

Helmsman, `helm` and `kubectl` all work on the cluster that is selected in your kubeconfig. The `DEPLOYMENT_CONTEXT` key does **not** select it. It is only a name that Helmsman stores with the releases to know which deployment they belong to. Do not change it after the first deployment.

Select the cluster and check it, from the `test0` folder, in Bash (on Windows use Git Bash or WSL):

```shell
kubectl config use-context <your context>
../../../tools/check-target.sh <your context> test0
```

The script shows the API server and what is already in the namespace. It fails when another cluster is selected. Run it again in every new console.

### Dry-run

```shell
helmsman -subst-env-values -f common.yaml -e common.env \
    -e customer.env --dry-run
```

The `helmsman` command receives both YAML files (`-f`) and environment files (`-e`) as the input. You can provide multiple files:

```shell
helmsman -subst-env-values -f yaml1.yaml -f yaml2.yaml -e env1.env \
  -e env2.env -e env3.env --dry-run
```

When multiple files are provided, the later one will overwrite the earlier one for the same key.

At the end, the output looks like:

<img src="docs/12-test0-deploying-first-standalone-thingworx/image-20250219005214040.png" alt="image-20250219005214040" style="zoom:50%;" />

### Deploy

```shell
../../../tools/check-env.sh . \
  && ../../../tools/check-target.sh <your context> test0 . \
  && helmsman -subst-env-values -f common.yaml -e common.env \
    -e customer.env --apply
```

The above command will start to deploy a ThingWorx instance. The server name generated will be in the pattern `${DEPLOYMENT_NAME}-thingworx-${DEPLOYMENT_NAMESPACE}.${DOMAIN}`, which is defined in the `thingworx.yaml` file under the `deployment` folder.

 <img src="docs/12-test0-deploying-first-standalone-thingworx/image-20250219013458590.png" alt="image-20250219013458590" style="zoom:50%;" />



<img src="docs/12-test0-deploying-first-standalone-thingworx/image-20250219011446070.png" alt="image-20250219011446070" style="zoom:50%;" />

<img src="docs/12-test0-deploying-first-standalone-thingworx/image-20250219011535164.png" alt="image-20250219011535164" style="zoom:50%;" />

<img src="docs/12-test0-deploying-first-standalone-thingworx/image-20250219011629564.png" alt="image-20250219011629564" style="zoom:50%;" />

<a id="detroy-a-deployment"></a>

### Destroy a deployment

```shell
helmsman -subst-env-values -f common.yaml -e common.env \
    -e customer.env --destroy
```
