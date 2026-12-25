FROM docker.io/amazoncorretto:11-al2023

RUN dnf update -y && \
    dnf upgrade -y && \
    dnf install python3 python3-pip openssl shadow-utils -y && \
    dnf clean all && \
    rm -rf /var/cache/dnf/*

ENV APP_USER twadmin

RUN mkdir /home/twadmin
RUN useradd -u 1337 ${APP_USER}
RUN chown -R ${APP_USER}:${APP_USER} /home/twadmin

COPY --chown=${APP_USER} app /app

RUN pip3 install -r /app/requirements.txt

USER ${APP_USER}