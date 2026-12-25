#!/bin/bash
source build.env

exit_status () {
    if [ $1 -ne 0 ]; then
        echo "${2}: Failed."
        exit $1
    else
        echo "${2}: Success"
    fi
}

build_keystore_creator () {
    docker build -t thingworx/msa-tools-keystore-creator:${TAG_VERSION}\
    -t thingworx/msa-tools-keystore-creator:latest \
    .

    exit_status $? "Build Keystore Creator Image"
    return 0
}

build_keystore_creator
