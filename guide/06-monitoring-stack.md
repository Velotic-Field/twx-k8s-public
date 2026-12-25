<a id="monitoring-stack"></a>

# Monitoring



<a id="load-os-variables-every-time-when-you-open-a-new-console"></a>

## Load OS variables every time you open a console

### Using Environment Variables in Kubernetes

Start each session in the working directory and load the variables from `.env`.

On Linux/Mac:

```shell
. ./helper/load-envfile.sh
```

In PowerShell:

```Powershell
helper\Load-EnvFile.ps1
```



## Introduction to the Monitoring Stack

A Monitoring Stack is essential for observing and managing the health and performance of your applications and infrastructure. It provides insights into system performance, resource utilization, and application behavior, enabling proactive issue resolution and optimization.

Add the **Prometheus Community Charts** repository using the example for your shell.

Bash:

```bash
helm repo add prometheus-community \
  https://prometheus-community.github.io/helm-charts

helm repo update
```

PowerShell:

```powershell
helm repo add prometheus-community `
  https://prometheus-community.github.io/helm-charts

helm repo update
```



## Installing Required Custom Resource Definitions (CRDs)

Custom Resource Definitions (CRDs) extend Kubernetes capabilities by allowing you to define custom resources. To set up a monitoring stack, you need to install the necessary CRDs:

1. **Install CRDs**:
   - Apply all eight definitions with the block for your shell.

     Bash:

     ```bash
     base=https://raw.githubusercontent.com/prometheus-operator
     crds="$base/prometheus-operator/v0.55.0/example/prometheus-operator-crd"
     kubectl apply --server-side -f \
       "$crds/monitoring.coreos.com_alertmanagerconfigs.yaml"
     kubectl apply --server-side -f \
       "$crds/monitoring.coreos.com_alertmanagers.yaml"
     kubectl apply --server-side -f \
       "$crds/monitoring.coreos.com_podmonitors.yaml"
     kubectl apply --server-side -f \
       "$crds/monitoring.coreos.com_probes.yaml"
     kubectl apply --server-side -f \
       "$crds/monitoring.coreos.com_prometheuses.yaml"
     kubectl apply --server-side -f \
       "$crds/monitoring.coreos.com_prometheusrules.yaml"
     kubectl apply --server-side -f \
       "$crds/monitoring.coreos.com_servicemonitors.yaml"
     kubectl apply --server-side -f \
       "$crds/monitoring.coreos.com_thanosrulers.yaml"
     ```

     PowerShell:

     ```powershell
     $base = 'https://raw.githubusercontent.com/prometheus-operator'
     $crds = "$base/prometheus-operator/v0.55.0/example/prometheus-operator-crd"
     kubectl apply --server-side -f `
       "$crds/monitoring.coreos.com_alertmanagerconfigs.yaml"
     kubectl apply --server-side -f `
       "$crds/monitoring.coreos.com_alertmanagers.yaml"
     kubectl apply --server-side -f `
       "$crds/monitoring.coreos.com_podmonitors.yaml"
     kubectl apply --server-side -f `
       "$crds/monitoring.coreos.com_probes.yaml"
     kubectl apply --server-side -f `
       "$crds/monitoring.coreos.com_prometheuses.yaml"
     kubectl apply --server-side -f `
       "$crds/monitoring.coreos.com_prometheusrules.yaml"
     kubectl apply --server-side -f `
       "$crds/monitoring.coreos.com_servicemonitors.yaml"
     kubectl apply --server-side -f `
       "$crds/monitoring.coreos.com_thanosrulers.yaml"
     ```
   
   

## Installing a Monitoring Stack using Helm

Helm is a package manager for Kubernetes that simplifies the deployment of applications. Follow these steps to install a monitoring stack using Helm:

1. **Add Helm Repository**:
   - If you skipped the [repository setup](#introduction-to-the-monitoring-stack), complete it now.

2. **Prepare values.yaml file**

   Copy the `stable-prometheus-operator-values.yaml` file from the templates folder to the cluster subfolder and modify the `adminPassword: thingworx` to what you need.

   On Linux/Mac:

   ```
   envsubst < templates/prometheus-operator-values.tpl.yaml \
     > cluster/prometheus-operator-values.yaml
   ```

   

   

3. **Install the Monitoring Stack**:

   - Use Helm to install the monitoring stack:
     
     On Linux/Mac:
     
     ```bash
     helm upgrade --install stable-prometheus-operator \
         -f cluster/prometheus-operator-values.yaml \
         prometheus-community/kube-prometheus-stack \
         --version 34.10.0 \
         --namespace monitoring \
         --create-namespace
     ```
     
     In PowerShell:
     ```Powershell
     helm upgrade --install stable-prometheus-operator `
         -f cluster/prometheus-operator-values.yaml `
         prometheus-community/kube-prometheus-stack `
         --version 34.10.0 `
         --namespace monitoring `
         --create-namespace
     ```
   
   4. Check the pods deployment status:
   
      ```
      kubectl get pods -n monitoring
      ```
   
      <img src="docs/06-monitoring-stack/image-20250208023236402.png" alt="image-20250208023236402" style="zoom:50%;" />
   
   5. Validate the installation of `Prometheus`
   
      Bash:

      ```bash
      kubectl port-forward --namespace=monitoring \
        svc/stable-prometheus-operator-prometheus 9090:9090
      ```

      PowerShell:

      ```powershell
      kubectl port-forward --namespace=monitoring `
        svc/stable-prometheus-operator-prometheus 9090:9090
      ```
   
      <img src="docs/06-monitoring-stack/image-20250208023337507.png" alt="image-20250208023337507" style="zoom:50%;" />
   
      You can access the **Prometheus** user interface at: **http://localhost:9090/**
   
      <img src="docs/06-monitoring-stack/image-20250208023507172.png" alt="image-20250208023507172" style="zoom:50%;" />
   
      Press **Ctrl+C** to stop the port forward
   
   
   
   4. Validate the installation of `Grafana`
   
      Bash:

      ```bash
      kubectl port-forward --namespace=monitoring \
        svc/stable-prometheus-operator-grafana 8080:80
      ```

      PowerShell:

      ```powershell
      kubectl port-forward --namespace=monitoring `
        svc/stable-prometheus-operator-grafana 8080:80
      ```
   
      <img src="docs/06-monitoring-stack/image-20250208023708768.png" alt="image-20250208023708768" style="zoom:50%;" />
   
      You can access the interface at: http://localhost:8080/ ; the default credential is: **admin/thingworx**
   
      <img src="docs/06-monitoring-stack/image-20250208023747449.png" alt="image-20250208023747449" style="zoom:50%;" />
   
   

## Load additional dashboards

There are about 15 dashboards in the `dashboards` folder, you can load all of them into the monitoring stack.

On Linux/Mac:

```Shell
helper/label-dashboards.sh ./dashboards/
```

In PowerShell:

```Powershell
helper\Label-Dashboards.sh .\dashboards\
```

You will see new loaded dashboards in Grafana:

<img src="_images/image-20250213012459324.png" alt="image-20250213012459324" style="zoom:50%;" />
