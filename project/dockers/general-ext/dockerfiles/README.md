# Base Extension Container

This is a base docker container than can be used for installing extensions into the platform.    A new docker container should be created with the required extension archives placed into a */extensions* folder.  It can then be run as part of the platform initialization or run separately to do a remote installation.

## Platform Init Installation

When installing to the platform the extension docker container will be run as part of the dbinit.    The extensions will be copied onto the platform storage folder which is mounted to the container.   The a installer init container will run and install all extensions that have been copied to the storage folder.  In this case the installer stands up a platform, installs the extensions and then will shut platform back down.   Platform container then starts normal.

These containers should be configured in the thingworx server helm, using the extensions.images array.

## Remote Installation

The extension installer script is part of the thingworx-server-helm chart.  It is deployed in a config map which can be mounted into your extension container and run.  It can be run as a job or init container for another deployment.   Requires an appkey and thignworx url which is typically just the service endpoint.