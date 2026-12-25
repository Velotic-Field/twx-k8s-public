FROM docker.io/alpine:latest

ENV APP_USER=twadmin
ENV SOURCEPATH="/extensions/"
ENV TARGETPATH="/extensions-deployment/zips/"
ENV INVENTORYFILEPATH="/ThingworxStorage/extensions-deployment/"

RUN apk add --update --no-cache bash curl jq

RUN adduser --uid 1337 --disabled-password --gecos "" "${APP_USER}"

RUN mkdir -p "${SOURCEPATH}" && \
    mkdir -p "${TARGETPATH}" && \
    mkdir -p "${INVENTORYFILEPATH}"

COPY staging/ ${SOURCEPATH}

RUN chown -R "${APP_USER}" "${SOURCEPATH}" "${TARGETPATH}" "${INVENTORYFILEPATH}" && \
    chown "${APP_USER}" ${SOURCEPATH}*

USER "${APP_USER}"

ADD copy-extension.sh /copy-extension.sh

CMD ["/bin/bash", "/copy-extension.sh"]
