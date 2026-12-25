#!/bin/bash
source build.env

# determine the java version from the archive name
if [[ "$JAVA_ARCHIVE" =~ [0-9]+u[0-9]+ ]]; then
   JAVA_VERSION="${BASH_REMATCH[0]}"
   JAVA_PRODUCT_VERSION="${JAVA_VERSION%%u*}"
elif [[ "$JAVA_ARCHIVE" =~ [0-9]+(\.[0-9]+){2} ]]; then
   JAVA_VERSION="${BASH_REMATCH[0]}"
   JAVA_PRODUCT_VERSION="${JAVA_VERSION%%.*}"
else
  exit_status 1 "Unable to determine Java version from archive"
fi

#TAG_VERSION="${APP_NAME}-${APP_VERSION}"
TAG_VERSION="${APP_VERSION}"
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

#Build emessage connector
#-t <your-acr>.azurecr.io/thingworx/emc-twx:${TAG_VERSION}\
        
build_emc () {
    setup_build_dir "dockerfiles"
    (
        cd build
        docker build --build-arg APP_VERSION=${APP_VERSION} \
        --build-arg APP_ARCHIVE=${APP_ARCHIVE} \
        --build-arg BASE_OS_IMAGE=${BASE_OS_IMAGE} \
        --build-arg BASE_JAVA_IMAGE=${BASE_JAVA_IMAGE} \
        --build-arg TEMPLATE_PROCESSOR_ARCHIVE=${TEMPLATE_PROCESSOR_ARCHIVE} \
        --build-arg JAVA_ARCHIVE=${JAVA_ARCHIVE} \
        --build-arg APP_NAME=${APP_NAME} \
        -t thingworx/emc-twx:${TAG_VERSION}\
        -t <your-acr>.azurecr.io/thingworx/emc-twx:${TAG_VERSION} \
        -t thingworx/emc-twx:latest \
        .
    )
    exit_status $? "Build eMessage Connector Image"
    clean_build_dir
    
    docker push <your-acr>.azurecr.io/thingworx/emc-twx:${TAG_VERSION}
    return 0
}

# Build all variants
build_all () {
    build_emc
    return 0
}

clean_build_dir

build_all