#!/usr/bin/env python3

"""
This application reads some environment variables and use k8s secrets to collect tls certs to create a java pfx keystore.


   TUSTSTORE_SECRET_NAME: trust_store
   TRUSTSTORE_CA_SECRET: SECRET_NAME
   TRUSTSTORE_PASSWORD_SECRET: password_secret
   TRUSTSTORE_ENVVAR: SSL_TRUSTSTORE_PASSWORD
   SECRET_OWNER: name of a secret to own all the output secrets
"""

from kubernetes import client
import os
import sys
import shutil

from methods import get_logger, connect_to_api, get_local_path, get_namespace, read_secret, delete_secret, wait_and_read_cert_secret, \
    write_files_for_cert_secret, get_secret_password, create_secret_from_files, create_platform_truststore, is_debug

logger = get_logger(__name__)

LOCAL_PATH = get_local_path()
os.mkdir(LOCAL_PATH)

current_namespace = get_namespace()
logger.debug(f"Namespace {current_namespace}")

connect_to_api()

truststore_secret_name = os.environ.get("TRUSTSTORE_SECRET_NAME", "truststore_secret")
password_secret_name = os.environ.get("TRUSTSTORE_PASSWORD_SECRET", "truststore_password")
secret_owner = os.environ.get("SECRET_OWNER", None)
field_name = os.environ.get('TRUSTSTORE_ENVVAR', 'SSL_TRUSTSTORE_PASSWORD')
ca_secret_name = os.environ.get("TRUSTSTORE_CA_SECRET")

output_file = 'trust_store_file'

logger.debug(f"ca secret: {ca_secret_name}")
logger.debug(f"owner: {secret_owner}")
logger.debug(f"password secret: {password_secret_name}")
logger.debug(f"truststore secret: {truststore_secret_name}")
logger.debug(f"field name: {field_name}")

# lookup the keystore password, if not found will create one
password = get_secret_password(password_secret_name, field_name, owner=secret_owner)

# check if the secret already exists and delete if it does, we want to recreate
try:
    secret = read_secret(current_namespace, truststore_secret_name)
    delete_secret(current_namespace, truststore_secret_name)
except:
    pass

truststores = []

# read in the ca certificate
try:
    secret_data = wait_and_read_cert_secret(ca_secret_name)
except (KeyError, client.rest.ApiException):
    logger.error("Could not read secrets or secrets not available")
    sys.exit(1)

secret_files = write_files_for_cert_secret(secret_data)
truststores.append(create_platform_truststore(output_file, password, secret_files))

logger.debug(f"Creating secret {truststore_secret_name}")
create_secret_from_files(get_namespace(), truststore_secret_name, truststores, owner=secret_owner)

shutil.rmtree(LOCAL_PATH)
