# cleanup certificates
kubectl delete certificate sample-0 sample-1 sample-2 sample-3 sample-4 sample-5
kubectl delete certificate sample-ca-certificate

# delete issuers
kubectl delete issuer sample-ca-issuer sample-selfsigned-issuer

# cleanup all the secrets
kubectl delete secret sample-keystore sample-keystore-password
kubectl delete secret sample-platform-keystore sample-platform-keystore-password
kubectl delete secret sample-truststore sample-truststore-password
kubectl delete secret sample-secret-0 sample-secret-1 sample-secret-2 sample-secret-3 sample-secret-4 sample-secret-5
kubectl delete secret sample-0 sample-1 sample-2 sample-3 sample-4 sample-5
kubectl delete secret sample-owner sample-ca-certificate
