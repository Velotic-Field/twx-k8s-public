#!/bin/bash
source build.env

if [ -z "$NAME" ] || [ -z "$TAG_VERSION" ]; then
  echo "Error: Both NAME and TAG_VERSION must be set in build.env." >&2
  exit 1
fi

exit_status () {
    if [ $1 -ne 0 ]; then
        echo "${2}: Failed."
        exit $1
    else
        echo "${2}: Success"
    fi
}

setup_build_dir () {
  if [ ! -d "$1" ]; then
      echo "Failed to find Dockerfile dir: $1"
      exit 1
  fi
  mkdir build
  cp -r staging build/.
  cp -r "$1/." build/.
}

clean_build_dir () {
    rm -rf build
}

#Build extensions
build_ext () {
    setup_build_dir "dockerfiles"
    (
        cd build
        docker build  \
        -t thingworx/${NAME}:${TAG_VERSION}\
        -t <your-acr>.azurecr.io/thingworx/${NAME}:${TAG_VERSION}\
        -t thingworx/${NAME}:latest \
        .
    )
    exit_status $? "Build eMessage Connector Image"
    clean_build_dir
    # docker push <your-acr>.azurecr.io/thingworx/${NAME}:${TAG_VERSION}
    return 0
}

# Build all variants
build_all () {
    build_ext
    return 0
}

clean_build_dir

build_all