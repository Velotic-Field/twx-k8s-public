#!/bin/bash

# This script labels the dashboards in the Grafana dashboard directory
# with the appropriate labels for the dashboards.
#
# Usage:
#   ./label_dashboards.sh <json_file_or_directory>
#
# If the input is a file, it simply processes that JSON file.
# If the input is a directory, it recursively finds all "*.json" files
# and applies the same processing logic to each file.
#
# Processing for a JSON file:
#  1. Get the FULLNAME (absolute path) of the file.
#  2. Extract the filename (without the .json extension and path) and:
#      a. Replace spaces with underscores.
#      b. Convert to lower case.
#      c. Transform the name to be compliant with Kubernetes configmap naming rules:
#         - Only lowercase alphanumeric characters or '-'
#         - Must start and end with an alphanumeric character.
#  3. In the "monitoring" namespace, check if a configmap with the same name exists.
#      - If it exists, delete it.
#  4. Create a new configmap with the name, using --from-file=<FULLNAME> in the "monitoring" namespace.
#  5. Add a label (grafana_dashboard="1") to the configmap.
#
set -euo pipefail

usage() {
    echo "Usage: $0 <json_file_or_directory>"
    exit 1
}

# Function: get_fullpath
# This function provides an absolute path to a given file.
# On Linux, it uses 'readlink -f'. On macOS where 'readlink -f' isn't available,
# it falls back to a combination of 'cd' and 'pwd'.
get_fullpath() {
    if readlink -f / >/dev/null 2>&1; then
        readlink -f "$1"
    else
        # Fallback for macOS. Note: This does not resolve symlinks.
        echo "$(cd "$(dirname "$1")" && pwd)/$(basename "$1")"
    fi
}

# Function: sanitize_filename
# This function converts a given JSON file's name to a Kubernetes compliant configmap name.
sanitize_filename() {
    local fullname="$1"  # full path of the JSON file
    local base
    base=$(basename "$fullname" .json)
    # Replace spaces with underscores and convert to lowercase
    base=$(echo "$base" | tr ' ' '_' | tr '[:upper:]' '[:lower:]')
    # For Kubernetes DNS-1123 label compliance, underscores are not allowed.
    # So, replace underscores with dashes.
    base="${base//_/-}"
    # Remove any characters that are not lowercase letters, digits, or dashes.
    base=$(echo "$base" | sed 's/[^a-z0-9-]//g')
    # Remove any leading or trailing dashes
    base=$(echo "$base" | sed 's/^-*//; s/-*$//')
    echo "$base"
}

# Function: process_json_file
# This function implements the logic for one JSON file:
#  - Determine its full path.
#  - Generate a compliant configmap name.
#  - Delete any pre-existing configmap with that name in the 'monitoring' namespace.
#  - Create a new configmap and label it.
process_json_file() {
    local json_file="$1"

    if [ ! -f "$json_file" ]; then
        echo "File not found: $json_file"
        return
    fi

    # Get the absolute path of the JSON file (compatible on both Linux and macOS)
    local fullname
    fullname=$(get_fullpath "$json_file")

    # Generate a Kubernetes compliant configmap name
    local configmap_name
    configmap_name=$(sanitize_filename "$json_file")

    # Check if the configmap already exists in the "monitoring" namespace.
    if kubectl get configmap "$configmap_name" -n monitoring &> /dev/null; then
        kubectl delete configmap "$configmap_name" -n monitoring
    fi

    # Create a new configmap using the JSON file.
    kubectl create configmap "$configmap_name" --from-file="$fullname" -n monitoring

    # Add label to the configmap.
    kubectl label configmap "$configmap_name" grafana_dashboard=1 -n monitoring --overwrite
}

# Main Script Logic

# Ensure exactly one argument is provided.
if [ $# -ne 1 ]; then
    usage
fi

input="$1"

# Check whether the input exists.
if [ ! -e "$input" ]; then
    echo "Error: Input '$input' does not exist."
    exit 1
fi

# Process input:
#   - If it is a file ending in .json, process it.
#   - If it is a directory, find and process every '*.json' file recursively.
if [ -f "$input" ]; then
    if [[ "$input" == *.json ]]; then
        process_json_file "$input"
    else
        echo "Error: File '$input' is not a .json file."
        exit 1
    fi
elif [ -d "$input" ]; then
    # Recursively find all .json files in the directory.
    json_files=()
    while IFS= read -r file; do
        json_files+=("$file")
    done < <(find "$input" -type f -name "*.json")
    
    if [ ${#json_files[@]} -eq 0 ]; then
        echo "No .json files found in directory '$input'."
        exit 0
    fi
    for file in "${json_files[@]}"; do
        process_json_file "$file"
    done
else
    echo "Error: Input '$input' is neither a file nor a directory."
    exit 1
fi
