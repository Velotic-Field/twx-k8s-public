# clear out all key data
rm -rf /tmp/keys

# setup environment
export NAMESPACE=default
export DEBUG=true
export KUBECONFIG=~/.kube/config
export SECRET_OWNER=sample-owner
export TRUSTSTORE_CA_SECRET=sample-ca-certificate
export TRUSTSTORE_SECRET_NAME=sample-truststore
export TRUSTSTORE_PASSWORD_SECRET=sample-truststore-password

# run script
python3 ../app/trust_store.py
