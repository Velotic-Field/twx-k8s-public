#!/bin/bash

PROJECT_DIR="project"  # Define project directory path

# if `.env` is not exist in current directory, exit, error out.
# if `project` directory is not exist in current directory, exit, error out.
# if `project/env.template` is exist, remove it.
# copy all lines from .env to project/env.template
# if it's a comment line, copy it as is
# if it's a empty line, copy it as is
# if it's a variable line, remove the value, keep the name, unless the name is the following:
#  - SUBSCRIPTION_NAME
#  - TENANT_ID
#  - DB_ADMIN_PASSWORD

# Implementation
if [ ! -f ".env" ]; then
    echo "Error: .env file not found in current directory" >&2
    exit 1
fi

if [ ! -d "$PROJECT_DIR" ]; then
    echo "Error: $PROJECT_DIR directory not found in current directory" >&2
    exit 1
fi

if [ -f "$PROJECT_DIR/env.template" ]; then
    rm "$PROJECT_DIR/env.template"
fi

while IFS= read -r line; do
    if [[ -z "$line" || "$line" =~ ^# ]]; then
        echo "$line" >> "$PROJECT_DIR/env.template"
        continue
    fi
    
    var_name=$(echo "$line" | cut -d= -f1)
    
    if [[ "$var_name" == "SUBSCRIPTION_NAME" || \
          "$var_name" == "TENANT_ID" || \
          "$var_name" == "DB_ADMIN_PASSWORD" ]]; then
        echo "$line" >> "$PROJECT_DIR/env.template"
    else
        echo "$var_name=" >> "$PROJECT_DIR/env.template"
    fi
done < ".env"

echo "env.template created successfully in $PROJECT_DIR directory"
