#!/bin/bash
set -e
source build.env

PLATFORM=${PLATFORM:-linux/amd64}


function build() {
	docker build --build-arg BASE_IMAGE_TAG=${BASE_IMAGE_TAG} \
    -t thingworx/${NAME}:${TAG_VERSION} \
    -t thingworx/${NAME}:latest \
    .

}

build