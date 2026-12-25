# Keystore Creator Dockerfile

## Overview
This package provides a Dockerfile and a build script to build the Keystore Creator docker image.
This image is used by the ThingWorx deployment into Kubernetes to assist in managing the environment's KeyStore and TrustStore.

## Operating System
Docker images can be run on any platform that supports Docker.

Building the Docker images is supported only for Linux operating systems. The scripts have been validated on Ubuntu and should work on other Linux operating systems that support Docker.
Note that PTC has not validated on other operating systems.

## Docker Versions
Docker Version 19 or higher is recommended.

## Building Keystore Creator Image
To build the Keystore Creator image run the command `./build.sh`.
This will create the following image in your local Repository `thingworx/msa-tools-keystore-creator`.

Authenticate to a repository that is available for your Kubernetes Cluster and run `docker push ...` to make the `msa-tools-keystore-creator` available for your ThingWorx deployment.
