#!/usr/bin/env python3
"""
This application reads some environment variables and use k8s secrets to collect tls certs to create a java pfx keystore.
   KEYSTORE_SECRET_NAME: twx_pfx_secret
   KEYSTORE_FILE_[0-n]: KEYSTORE_FILE_NAME:SECRET_NAME
   KEYSTORE_PASSWORD_SECRET: password_secret
   KEYSTORE_ENVVAR: SSL_KEYSTORE_PASSWORD
   SECRET_OWNER: name of a secret to own all the output secrets
"""

from kubernetes import client
import os
import sys
import logging
import shutil

from methods import get_logger, connect_to_api, get_local_path, read_secret, delete_secret, write_files_for_cert_secret, get_secret_password, \
    create_secret_from_files, create_keystore, wait_and_read_cert_secret, get_namespace, is_debug

logger = get_logger(__name__)

LOCAL_PATH = get_local_path()
os.mkdir(LOCAL_PATH)

current_namespace = get_namespace()
logger.debug(f"Namespace {current_namespace}")

connect_to_api()

password_secret_name = os.environ.get("KEYSTORE_PASSWORD_SECRET")
keystore_secret_name = os.environ.get("KEYSTORE_SECRET_NAME", "keystore_secret")
secret_owner = os.environ.get("SECRET_OWNER", None)
field_name = os.environ.get('KEYSTORE_ENVVAR', 'SSL_KEYSTORE_PASSWORD')

logger.debug(f"owner: {secret_owner}")
logger.debug(f"password secret: {password_secret_name}")
logger.debug(f"keystore secret: {keystore_secret_name}")
logger.debug(f"field name: {field_name}")

password = get_secret_password(password_secret_name, field_name, owner=secret_owner)

# check if the secret already exists and delete if it does, we want to recreate
try:
    secret = read_secret(current_namespace, keystore_secret_name)
    delete_secret(current_namespace, keystore_secret_name)
except:
    pass

output_files = []
for key, value in dict(os.environ).items():
    if key.startswith("KEYSTORE_FILE_"):
        logger.debug(f"output file: {value}")
        output_files.append(value.split(":"))

keystores = []
for output in output_files:
    file_name = output[0]
    secret_name = output[1]

    try:
        secret = wait_and_read_cert_secret(secret_name)
    except (KeyError, client.rest.ApiException):
        logger.error("Could not read secrets or secrets not available")
        sys.exit(1)

    secret_files = write_files_for_cert_secret(secret)
    keystores.append(create_keystore(file_name, password, secret_files['key'], secret_files['crt']))

create_secret_from_files(get_namespace(), keystore_secret_name, keystores, owner=secret_owner)

shutil.rmtree(LOCAL_PATH)
