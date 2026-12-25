# clear out all key data
rm -rf /tmp/keys

# setup environment
export NAMESPACE=default
export DEBUG=true
export KUBECONFIG=~/.kube/config
export SECRET_OWNER=sample-owner
export KEYSTORE_CA_SECRET=sample-ca-certificate
export KEYSTORE_SECRET_NAME=sample-platform-keystore
export KEYSTORE_PASSWORD_SECRET=sample-platform-keystore-password
export KEYSTORE_FILE_0=sample-platform-secret-0:sample-0
export KEYSTORE_FILE_1=sample-platform-secret-1:sample-1
#export KEYSTORE_FILE_2=sample-secert-2:sample-2
#export KEYSTORE_FILE_3=sample-secert-3:sample-3

# run script
python3 ../app/platform_secret.py
