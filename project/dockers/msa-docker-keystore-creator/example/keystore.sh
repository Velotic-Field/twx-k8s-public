# clear out all key data
rm -rf /tmp/keys

# setup environment
export NAMESPACE=default
export DEBUG=true
export KUBECONFIG=~/.kube/config
export SECRET_OWNER=sample-owner
export CERT_SECRET=sample-ca-certificate
export ALIAS=sample-alias
export KEYSTORE_SECRET=sample-keystore
export KEYSTORE_PASSWORD_SECRET=sample-keystore-password
export KEYSTORE_NAME=sample-keystore-name

# run script
python3 ../app/keystore_secret.py
