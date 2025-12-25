#!/bin/bash
# Input parameters
username="$1"
keySize="$2"
expirationDays="$3"
clusterName="$4"

usage() {
        cat <<EOF
Usage: $(basename "$0") username keySize expirationDays clusterName

Parameters:
    username        string - username for CSR
    keySize         integer - RSA key size (e.g., 2048)
    expirationDays  integer - certificate validity in days
    clusterName     string - kube cluster name to set in context

Options:
    -h, --help      Show this help message
EOF
}

# Show usage/help if requested
if [[ "$username" == "-h" || "$username" == "--help" ]]; then
        usage
        exit 0
fi

# Validate username is provided and is a string
if [[ -z "$username" ]]; then
    echo "Error: username parameter is required" >&2
    usage    
    exit 1
fi

# Validate keySize is provided and is an integer
if [[ -z "$keySize" ]]; then
    echo "Error: keySize parameter is required" >&2
    usage    
    exit 1
fi
if ! [[ "$keySize" =~ ^[0-9]+$ ]]; then
    echo "Error: keySize must be an integer" >&2
    usage    
    exit 1
fi

# Validate expirationDays is provided and is an integer
if [[ -z "$expirationDays" ]]; then
    echo "Error: expirationDays parameter is required" >&2
    usage
    exit 1
fi
if ! [[ "$expirationDays" =~ ^[0-9]+$ ]]; then
    echo "Error: expirationDays must be an integer" >&2
    usage
    exit 1
fi

# Validate clusterName is provided and is a string
if [[ -z "$clusterName" ]]; then
    echo "Error: clusterName parameter is required" >&2
    usage
    exit 1
fi

# Check if CertificateSigningRequest exists and delete if found
if kubectl get csr $username &>/dev/null; then
    echo "Deleting existing CertificateSigningRequest: $username"
    kubectl delete csr $username
fi

openssl genrsa -out $username.key $keySize
openssl req -new -key $username.key -out $username.csr -subj "/CN=$username"

b64=$(cat $username.csr | base64 | tr -d "\n")
expirationSeconds=$((expirationDays * 24 * 60 * 60))

echo "apiVersion: certificates.k8s.io/v1
kind: CertificateSigningRequest
metadata:
  name: $username
spec:
  request: $b64
  signerName: kubernetes.io/kube-apiserver-client
  expirationSeconds: $expirationSeconds
  usages:
    - client auth" | kubectl apply -f -

kubectl certificate approve $username

kubectl get csr $username -o jsonpath='{.status.certificate}'| base64 -d > $username.crt

kubectl config set-credentials $username \
   --client-key=$username.key \
   --client-certificate=$username.crt \
   --embed-certs=true

kubectl config set-context $username --cluster=$clusterName --user=$username

# Create role developer only if it doesn't already exist
if ! kubectl get role developer &>/dev/null; then
    kubectl create role developer --verb=create --verb=get --verb=list --verb=update --verb=delete --resource=pods
fi

# Create rolebinding for the user only if it doesn't already exist
if ! kubectl get rolebinding developer-binding-$username &>/dev/null; then
    kubectl create rolebinding developer-binding-$username --role=developer --user=$username
fi  

# Clean up temporary files
rm -f $username*
