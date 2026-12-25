#!/bin/bash

# Check if ACR name is provided
if [ -z "$1" ]; then
    echo "Error: Source ACR name is required"
    echo "Usage: $0 <source_acr_name>"
    exit 1
fi

# Source ACR name from command line
SOURCE_ACR="$1"

# Output file for repository and tag info
OUTPUT_FILE="repository_tags.txt"

# Clear the output file if it exists
> $OUTPUT_FILE

# Get list of all repositories in the source ACR
REPOSITORIES=$(az acr repository list --name $SOURCE_ACR --output tsv)

# Loop through each repository
for REPO in $REPOSITORIES; do
    # Get list of all tags for the current repository
    TAGS=$(az acr repository show-tags --name $SOURCE_ACR --repository $REPO --output tsv | tr '\n' ',')
    
    # Remove the trailing comma
    TAGS=${TAGS%,}
    
    # Write repository and tags to the output file
    echo "$REPO|$TAGS" >> $OUTPUT_FILE
done

echo "Repository and tag information exported successfully to $OUTPUT_FILE!"