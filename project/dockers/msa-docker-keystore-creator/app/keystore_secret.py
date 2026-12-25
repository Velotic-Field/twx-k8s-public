#!/usr/bin/env python3


"""
This application reads some environment variables and use k8s secrets to collect tls certs to create a java pfx keystore.

    NAMESPACE: namespace to create secrets in and read secrets from
    KEYSTORE_SECRET: name of secret to create keystore in
    SECRET_OWNER: name of a secret to own all the output secrets
    KEYSTORE_PASSWORD_SECRET: name of secret to hold password
    KEYSTORE_PASSWORD_SECRET_KEY: name of key to put the password in the KEYSTORE_PASSWORD_SECRET
    KEYSTORE_NAME: name of the keystore to create
    CERT_SECRET: name of the secret containing the certificate to put into a keystore
    ALIAS: alias to import the certificate under
"""

from kubernetes import client
import os
import sys
import logging
import shutil

from methods import get_logger, create_keystore, connect_to_api, get_local_path, read_secret, delete_secret, write_files_for_cert_secret, \
    wait_and_read_cert_secret, get_secret_password, create_secret_from_files, get_namespace, is_debug

logger = get_logger(__name__)

LOCAL_PATH = get_local_path()
os.mkdir(LOCAL_PATH)

current_namespace = get_namespace()
logger.debug(f"Namespace {current_namespace}")

connect_to_api()

# Collect arguments from environment variables and set defaults
output_secret = os.environ.get("KEYSTORE_SECRET", "keystore_secret")
output_secret_owner = os.environ.get('SECRET_OWNER', None)
output_password_secret = os.environ.get("KEYSTORE_PASSWORD_SECRET")
output_password_secret_key = os.environ.get('KEYSTORE_PASSWORD_SECRET_KEY', 'SSL_KEYSTORE_PASSWORD')
keystore_name = os.environ.get("KEYSTORE_NAME", None)
cert_secret = os.environ.get("CERT_SECRET", None)
alias = os.environ.get("ALIAS", None)
secret_owner=os.environ.get("SECRET_OWNER", None)

logger.debug(f"output_secret: {output_secret}")
logger.debug(f"output_secret_owner: {output_secret_owner}")
logger.debug(f"output_password_secret: {output_password_secret}")
logger.debug(f"output_password_secret_key: {output_password_secret_key}")
logger.debug(f"keystore_name: {keystore_name}")
logger.debug(f"secret_owner: {secret_owner}")
logger.debug(f"cert_secret: {cert_secret}")
logger.debug(f"alias: {alias}")

output_password = get_secret_password(output_password_secret,
                                      output_password_secret_key,
                                      owner=secret_owner)

# check if the secret already exists and delete if it does
try:
    secret = read_secret(current_namespace, output_secret)
    delete_secret(current_namespace, output_secret)
except:
    pass

try:
    cert_secret_data = wait_and_read_cert_secret(cert_secret)
except (KeyError, client.rest.ApiException):
    logger.error("Could not read secrets or secrets not available")
    sys.exit(1)

secret_files = write_files_for_cert_secret(cert_secret_data)

keystores = [create_keystore(keystore_name, output_password, secret_files['key'], secret_files['crt'], alias)]
create_secret_from_files(get_namespace(), output_secret, keystores, output_secret_owner)

shutil.rmtree(LOCAL_PATH)
