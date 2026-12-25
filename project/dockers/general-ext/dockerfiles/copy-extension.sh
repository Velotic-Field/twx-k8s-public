#!/usr/bin/env bash

function log {
  echo "[$(date -I'seconds')] $*"
}

############## Main Function ################

SOURCEPATH="${SOURCEPATH:-/extensions/}"
TARGETPATH="${TARGETPATH:-/extensions-deployment/zips/}"
INVENTORYFILE="${INVENTORYFILE:-/ThingworxStorage/extensions-deployment/extensioninventory}"

log "source path--> ${SOURCEPATH}"
log "target path--> ${TARGETPATH}"

mkdir -p "${SOURCEPATH}"
mkdir -p "${TARGETPATH}"

# find the next extension number
NEW=$(ls -1 "${SOURCEPATH}" | wc -l)
log "Found ${NEW} extensions files to be copied in ${SOURCEPATH}"
START=$(ls -1 "${TARGETPATH}" | wc -l)
log "Found ${START} existing extensions files in ${TARGETPATH}"

mkdir -p "$(dirname "${INVENTORYFILE}")"
touch ${INVENTORYFILE}

for extension in $(ls -1 ${SOURCEPATH}); do
  if grep -qxF ${extension} "${INVENTORYFILE}"
  then
    log "Not copying ${extension} since this extension with same or higher version is already installed"
  else
    START=$((START + 1))
    name=$(printf "%03d-%s" ${START} "${extension}")
    log "Adding ${extension} as ${TARGETPATH}${name}"
    cp "${SOURCEPATH}${extension}" "${TARGETPATH}${name}"
  fi
done

log "Extensions copy finished"
