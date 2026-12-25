ARG BASE_OS_IMAGE
ARG BASE_JAVA_IMAGE

FROM ${BASE_OS_IMAGE} as builder

ARG APP_ARCHIVE
ARG TEMPLATE_PROCESSOR_ARCHIVE

COPY staging/ /tmp/

RUN apt-get update \
    && apt-get install -y --no-install-recommends unzip \
    && unzip -d /opt/ /tmp/${APP_ARCHIVE} \
    && rm /tmp/${APP_ARCHIVE} \
    && mkdir -p /opt/template-processor \
    && tar -xvzf "/tmp/${TEMPLATE_PROCESSOR_ARCHIVE}" -C "/opt/template-processor" --strip-components=1 \
    && ls -l /opt/


FROM thingworx/base:latest

ARG APP_NAME
ARG APP_VERSION
ARG APP_ARCHIVE
ARG JAVA_ARCHIVE

# COPY staging/${JAVA_ARCHIVE} /tmp/
# RUN mkdir -p /opt/jdk && \
#     tar -C /opt/jdk --strip-components=1 -xavf "/tmp/${JAVA_ARCHIVE}"

ENV APP_NAME emessage-connector
ENV APP_HOME /opt/${APP_NAME}
ENV JAVA_HOME=/opt/jdk \
    PATH=${PATH}:/opt/jdk/bin \
    LANG=C.UTF-8

COPY --from=builder /opt/ /opt/
COPY imageFiles/* /opt/

RUN apt-get update \
    && apt-get install -y --no-install-recommends curl \
    && ln -s /opt/emessage-connector-${APP_VERSION} ${APP_HOME} \
    && echo "${APP_VERSION}" > /opt/${APP_NAME}.version \
    && chmod +x /opt/start-app /opt/platformConfig.sh /opt/initEntities.sh\
    && chown -R ${APP_USER}.${APP_USER} /opt/*

# setting secure permissions on all existing log files - see CIS Security Benchmark ID 4.2.3
RUN find /var/log -type f -exec chmod g-wx,o-rwx "{}" + -o -type d -exec chmod g-w,o-rwx "{}" +

# Make sure no unowned/ungrouped files or directories in image
RUN if find / -ignore_readdir_race -nouser | grep -q .; then echo "Unowned files or directories were found" && exit 1; fi && \
    if find / -ignore_readdir_race -nogroup | grep -q .; then echo "Ungrouped files or directories were found" && exit 1; fi

ENTRYPOINT ["/opt/start-app"]
