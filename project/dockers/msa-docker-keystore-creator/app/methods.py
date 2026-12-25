#!/usr/bin/env python3


from kubernetes import client, config
import os
import sys
import logging
import base64
import random
import backoff
import delegator

MAX_TIME = int(os.environ.get("MAX_TIME", 120))
current_namespace=''
try:
    current_namespace = os.environ.get('NAMESPACE')
except:
    current_namespace = open("/var/run/secrets/kubernetes.io/serviceaccount/namespace", "r").readline()

def is_debug():
    debug = os.environ.get('DEBUG', 'false')
    return debug.lower() == 'true'

def get_local_path():
    local_path = "/app/keys"
    if is_debug():
        local_path = '/tmp/keys/'
    return local_path

def get_logger(name):
    logging.basicConfig(stream=sys.stdout)
    logger = logging.getLogger(name)

    if is_debug() :
        logger.setLevel(logging.DEBUG)

    return logger

def connect_to_api():
    logger = get_logger(__name__)
    logger.info("Connecting to cluster")
    if os.environ.get("KUBECONFIG", None):
        logger.debug(f"connecting via {os.environ.get('KUBECONFIG')}")
        config.load_kube_config()
    else:
        logger.debug("connecting in cluster")
        config.load_incluster_config()


# this gets secret names.
def update_secret_owner(namespace, child, owner):
    logger = get_logger(__name__)

    # read the secret
    child_secret = read_secret(namespace, child)
    owner_secret = read_secret(namespace, owner)

    #Check child's owner references
    api_instance = client.CoreV1Api()
    body = client.V1Secret()
    body.metadata = client.V1ObjectMeta()

    owner_ref = client.V1OwnerReference( uid = owner_secret.metadata.uid, kind = 'Secret', name = owner_secret.metadata.name, api_version = owner_secret.api_version)
    body.metadata.owner_references = [owner_ref]

    api_response = api_instance.patch_namespaced_secret(child, namespace, body)


def read_secret(namespace, secret_name):
    logger = get_logger(__name__)

    api_instance = client.CoreV1Api()
    sec  = client.V1Secret()

    logger.info(f"Reading secret {secret_name} from namespace {namespace}")
    secret = api_instance.read_namespaced_secret(namespace=namespace, name=secret_name)
    return secret

def create_secret(namespace, secret_name, data, binary=False, owner=None):
    logger = get_logger(__name__)
    api_instance = client.CoreV1Api()
    sec  = client.V1Secret()

    sec.metadata = client.V1ObjectMeta(name=secret_name)
    sec.type = "Opaque"
    if binary:
        sec.data = data
    else:
        sec.string_data = data

    logger.info(f"Creating secret {secret_name} in namespace {namespace}")
    api_instance.create_namespaced_secret(namespace=namespace, body=sec)
    if owner:
        logger.debug(f"Update secret {secret_name} owner to {owner}")
        update_secret_owner(namespace, sec.metadata.name, owner)

def delete_secret(namespace, secret_name):
    logger = get_logger(__name__)
    api_instance = client.CoreV1Api()

    logger.info(f"Deleting secret {secret_name} from namespace {namespace}")
    api_instance.delete_namespaced_secret(namespace=namespace, name=secret_name)

def write_files_for_cert_secrets(secrets: list):
    return map(write_files_for_cert_secret, secrets)

def write_files_for_cert_secret(secret: dict):
    output = {}
    for t in ['ca', 'key', 'crt']:
        file_name = f"{get_local_path()}/{secret['name']}.{t}"
        with open(file_name, "w") as f:
            f.write(base64.b64decode(secret[t]).decode("utf-8"))
        output[t] = file_name
    return output

def write_key(name, key):
    key_path = f"{get_local_path()}/{name}"
    with open(key_path) as f:
        f.write(key)
    return key_path

def get_namespace():
    return current_namespace

@backoff.on_exception(backoff.expo,
                      (KeyError, client.rest.ApiException),
                      max_time=MAX_TIME)
def wait_and_read_cert_secrets(secret_names: list):
    return map(wait_and_read_cert_secret, secret_names)

@backoff.on_exception(backoff.expo,
                      (KeyError, client.rest.ApiException),
                      max_time=MAX_TIME)
def wait_and_read_cert_secret(secret_name):
    logger = get_logger(__name__)
    secret = {}
    tls_secret = read_secret(namespace=current_namespace, secret_name=secret_name)
    secret['name'] = secret_name
    secret['ca'] = tls_secret.data.get("ca.crt", None)
    secret['key'] = tls_secret.data.get("tls.key", None)
    secret['crt'] = tls_secret.data.get("tls.crt", None)

    if 'key' not in secret or len(secret['key']) < 3 or 'crt' not in secret or len(secret['crt']) < 3:
        logger.error(f"Missing key or crt in secret {secret_name}")
        raise KeyError()

    return secret

def create_keystore(output_filename, output_password, key_path, cert_path, alias=None):
    logger = get_logger(__name__)
    local_path = get_local_path()
    command = f"openssl pkcs12 -export -out  {local_path}/{output_filename} -inkey {key_path} -in {cert_path} -password 'pass:{output_password}'"
    if alias:
        command += f" -name {alias}"
    o = delegator.run(command)
    logger.info(o.out)

    if o.err:
        logger.error("keystore creation failed")
        logger.error(o.err)
        sys.exit(o.err)

    logger.info("keystore creation success")
    return output_filename

def create_platform_truststore(output_filename, output_password, secret):
    logger = get_logger(__name__)
    local_path = get_local_path()
    java_home = os.getenv('JAVA_HOME')

    command = f"keytool -importcert -file  {secret['crt']} -alias ca -keystore {local_path}/{output_filename} -deststoretype PKCS12 -v -trustcacerts -deststorepass '{output_password}' -noprompt"

    o = delegator.run(command)
    logger.info(o.out)
    logger.error(o.err)

    # Add default root certificates
    import_default_certs_command = f"keytool -importkeystore -srckeystore {java_home}/lib/security/cacerts -destkeystore {local_path}/{output_filename} -deststorepass {output_password} -deststoretype PKCS12 -srcstorepass changeit -noprompt"

    o = delegator.run(import_default_certs_command)
    logger.info(o.out)
    logger.error(o.err)

    logger.info("keystore creation success")
    return output_filename

def create_secret_from_files(namespace, output_secret, files, owner=None):
    local_path = get_local_path()
    data = {}
    for output_filename in files:
        with open(f"{local_path}/{output_filename}", "rb") as f:
            data[output_filename] = base64.b64encode(f.read()).decode("utf-8")

    create_secret(namespace, output_secret, data, binary=True, owner=owner)

def random_password(length=10):
    chars ="abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ1234567890_"
    password=""
    for i in range(length+1):
        password += random.choice(chars)
    return password

def get_secret_password(name, key='SSL_KEYSTORE_PASSWORD', owner=None):
    logger = get_logger(__name__)
    try:
        # if the secret is available already read the password from that one.
        encoded_secret = read_secret(current_namespace, name)
        logger.info(f"Loaded password from {name} with {key}")
        secret = base64.b64decode(encoded_secret.data.get(key)).decode("utf-8")
    except:
        logger.info(f"Creating password {name} at {key}")
        secret = random_password()
        create_secret(current_namespace, name, {key: secret}, owner=owner)
    return secret
