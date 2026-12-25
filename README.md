# ThingWorx on Kubernetes

Guidance and sample deployments for running ThingWorx on Kubernetes. It is written for readers who already know Kubernetes and have deployed applications on it.

[Read online](https://velotic-field.github.io/twx-k8s-public/) · [Download the PDF](https://velotic-field.github.io/twx-k8s-public/field-guides.pdf) · [Releases](https://github.com/Velotic-Field/twx-k8s-public/releases)

| Folder | Content |
|--------|---------|
| [`guide/`](guide/SUMMARY.md) | the guide, from the Azure resources to upgrades. It is easier to read [as a web site](https://velotic-field.github.io/twx-k8s-public/) |
| [`project/`](project/README.md) | samples for ThingWorx 10.2, 10.1, 10.0 and 9.7, one folder for each version. Start here |
| `tools/` | scripts that check your settings and the selected cluster, show the URL and the container images of a deployment |

Each sample has a `README.md` with its settings, commands and URL, and an `IMAGES.md` with the container images it needs.

## Helm charts

All charts are in [Velotic-Field/thingworx-charts](https://github.com/Velotic-Field/thingworx-charts) and need no token:

```bash
helm repo add thingworx-charts https://velotic-field.github.io/thingworx-charts/
helm repo update
```

## Container images

Container images are not provided. Build them from the Dockerfiles and push them to your own registry.

<sub>Author: Desheng Xu. The content of this repository is published automatically from another source, so a change made here is lost with the next update. To report a problem or suggest a change, please [open an issue](https://github.com/Velotic-Field/twx-k8s-public/issues).</sub>

<!-- VELOTIC-LEGAL-START (INTERIM) -->
### Disclaimer
This sample code is not a Velotic product, is not supported by Velotic, and has not been reviewed for security. Velotic will not accept support cases for it and has no obligation to maintain, update or fix it. It was written for specific product versions at a specific point in time and may not work with other versions. You assume all risk of using it, including security risk.

### License
MIT License

Copyright (c) 2026 InnovatePro Management USA LLC d/b/a Velotic

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
<!-- VELOTIC-LEGAL-END -->
