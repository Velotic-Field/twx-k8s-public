#!/bin/bash
#
# load-envfile.sh
#
# SYNOPSIS:
#   Loads environment variables from a .env file.
#
# DESCRIPTION:
#   Reads a .env file and exports each entry as an environment variable,
#   similar to the command: export $(grep -v '^#' .env | xargs)
#
# USAGE:
#   source ./load-envfile.sh [envPath]
#
# PARAMETERS:
#   envPath     - Optional. Path to the .env file. Defaults to ".env" in the current folder.
#

# Determine the .env file to use
ENV_FILE="${1:-./.env}"

if [ ! -f "$ENV_FILE" ]; then
    echo "Warning: No .env file found at: $ENV_FILE" >&2
    exit 1
fi

# Export environment variables similarly to:
# export $(grep -v '^#' "$ENV_FILE" | xargs)
export $(grep -v '^#' "$ENV_FILE" | xargs)

echo "Environment variables loaded from $ENV_FILE" 