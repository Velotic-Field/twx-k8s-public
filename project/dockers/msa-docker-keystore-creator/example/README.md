# Requirements

  Must be running python3 for the below code to work.

# Example Usage

Create the sample issuer and ca and some app certificates.
```
kubectl -f certs.yaml apply
```

## Truststore

Test truststore creation, assumes default namespace.  Run the script _truststore.sh_
to create an initial truststore with name _sample-truststore_
```
./truststore.sh
```

Run again and will skip creation
```
./truststore.sh
```

## Keystore

Test keystore creation, assumes default namespace.  Run the script _keystore.sh_
to create an initial keystore with name _sample-keystore_
```
./keystore.sh
```

Run again and will skip creation
```
./keystore.sh
```

## Platform Keystore

Test platform keystore creation, assumes default namespace.  Run the script _platform.sh_
to create an initial keystore with name _sample-platform-keystore_
```
./platform.sh
```
Edit the file and chaneg the number of keystore files up or down

Run again and will recerate with the new number of entries
```
./platform.sh
```

## Cleanup

To cleanup all the test data run the script _cleanup.sh_

```
./cleanup.sh
```
