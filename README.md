# korifi-login
A bash script to quickly create a login for Korifi

v1.0.0

Usage: korifi-login.sh username keySize expirationDays clusterName

Parameters:
    username        string - username for CSR
    keySize         integer - RSA key size (e.g., 2048)
    expirationDays  integer - certificate validity in days
    clusterName     string - kube cluster name to set in context

Options:
    -h, --help      Show this help message