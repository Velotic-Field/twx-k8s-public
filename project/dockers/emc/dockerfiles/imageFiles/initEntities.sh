#!/bin/bash -e

#####################################################################################################################################
# This script will validate the presence of all the necessary entities required for connecting eMessage connector with ThingWorx.
# And if the entities are not present, the entities will be created and appropriate permissions will be granted.
# This script creates User, User Group, Organization and Application key required for eMessage Connector to connect with ThingWorx.
# This script is another entrypoint for eMessage connector docker image and will be executed to provision entities.
#####################################################################################################################################

# Function that ensures all variables specified in the argument list have a non-empty value.
# If one or more variables are not defined or have an empty value, an error message is printed and the scripts exits with error code 1.
checkVariables() {
  local required=
  for variable in "$@"; do
    if [ ! -v "$variable" ] || [ -z "${!variable}" ]; then
      required="${required}"$'\n'"    ${variable}"
    fi
  done

  if [ -n "$required" ]; then
    echo "Error: the following environment variables are required to be set:${required}"
    exit 1
  fi
}

# Function to log an appropriate error message for the http code argument and then exits the script.
# Args:
#   $1 - http code
handleCurlError() {
  local http_code="$1"
  if [[ "${http_code}" == "000" ]]; then
    echo "Error: http_code=${http_code}: Can not connect to the specified host."
  elif [[ "${http_code}" == "401" ]]; then
    echo "Error: http_code=${http_code}: Authorization failure. Check Application Key exists and has not expired."
  elif [[ "${http_code}" == "500" ]]; then
    echo "Error: http_code=${http_code}: Unknown/unexpected error. Check ThingWorx logs."
  else
    echo "Error: http_code=${http_code}: Unknown/unexpected error."
  fi
  exit 1
}

###########################################################################################################
# Determine the Application Key to use for all requests to ThingWorx, setting it in the app_key variable.
# The Application Key will be specified with either PROVISIONING_APP_KEY or SECRET_PROVISIONING_APP_KEY.
# If the Application Key is not set, exit the script.
###########################################################################################################
app_key=
if [ -v PROVISIONING_APP_KEY ] && [ -n "${PROVISIONING_APP_KEY}" ]; then
  app_key="${PROVISIONING_APP_KEY}"
elif [ -v SECRET_PROVISIONING_APP_KEY ] && [ -n "${SECRET_PROVISIONING_APP_KEY}" ]; then
  app_key="${SECRET_PROVISIONING_APP_KEY}"
else
  echo "Error: one of the following environment variables are required to be set:"$'\n'"  PROVISIONING_APP_KEY"$'\n'"  SECRET_PROVISIONING_APP_KEY"
  exit 1
fi
readonly app_key

###################################################################################################
# Determine base URL used to contact ThingWorx Platform, setting it in the platform_url variable.
###################################################################################################
checkVariables TWX_PLATFORM_HOST TWX_PLATFORM_PORT
platform_url="http://${TWX_PLATFORM_HOST}:${TWX_PLATFORM_PORT}"
if [ "x${TWX_PLATFORM_TLS_ENABLED,,}" = "xtrue" ]; then
  platform_url="https://${TWX_PLATFORM_HOST}:${TWX_PLATFORM_PORT}"
fi
readonly platform_url

###################################################################################################
# If running against an HA ThingWorx, we need to ensure that any Thing model changes propagate
# across the cluster before executing the next service call since the requests can go to any
# ThingWorx Platform. Since we don't have a good way to detect when the model changes propagate
# across the entire cluster, the script will choose to sleep after any model changes.
###################################################################################################
readonly default_ha_delay=2
ha_delay=0
if [[ "${ENABLE_CLUSTERED_MODE,,}" == "true" ]]; then
  if [[ -z "${HA_DELAY_SECONDS}" ]]; then
    # Use default delay if no explicit delay is set
    ha_delay=$default_ha_delay
  elif [[ "${HA_DELAY_SECONDS}" =~ ^[1-9][0-9]*$ ]]; then
    # Make sure delay seconds is positive integer
    ha_delay="${HA_DELAY_SECONDS}"
  else
    echo "Warn: HA_DELAY_SECONDS is not a positive integer. Using default value."
    ha_delay=$default_ha_delay
  fi
  echo "HA propagation delay: ${ha_delay} seconds"
fi
readonly ha_delay

function waitForHAPropagation() {
  if [[ "${ha_delay}" -gt 0 ]]; then
    echo "Sleeping to allow model change propagation across the cluster."
    sleep "${ha_delay}"
  fi
}

#########################################################
# Verify Organization exists, creating it if it doesn't.
#########################################################
checkVariables EMESSAGE_ORGANIZATION_NAME
echo "Checking existence of Organization '${EMESSAGE_ORGANIZATION_NAME}' ..."

allow_failure=${EMESSAGE_ALLOW_OU_FAILURES:=false}
http_code=$(curl --silent --show-error --insecure -X GET \
  -H "Accept:application/json" \
  -H "X-XSRF-TOKEN:TWX-XSRF-TOKEN-VALUE" \
  -H "appKey:${app_key}" \
  -o /dev/null \
  -w '%{http_code}' \
  "${platform_url}/Thingworx/Organizations/${EMESSAGE_ORGANIZATION_NAME}")

create_org=false
if [[ "${http_code}" == "200" ]]; then
  echo "Organization '${EMESSAGE_ORGANIZATION_NAME}' already exists."
elif [[ "${http_code}" == "404" ]]; then
  echo "Organization '${EMESSAGE_ORGANIZATION_NAME}' does not exist."
  create_org=true
else
  handleCurlError "${http_code}"
fi

if [[ "${create_org}" == "true" ]]; then
  echo "Creating Organization '${EMESSAGE_ORGANIZATION_NAME}' ..."
  readonly organization_description="Organization used by the eMessage Connector"
  http_code=$(curl --silent --show-error --insecure -X POST \
    -H "Content-type:application/json" \
    -H "X-XSRF-TOKEN:TWX-XSRF-TOKEN-VALUE" \
    -H "appKey:${app_key}" \
    -d '{"name":"'"${EMESSAGE_ORGANIZATION_NAME}"'","topOUName":"'"${EMESSAGE_ORGANIZATION_NAME}"'","description":"'"${organization_description}"'"}' \
    -o /dev/null \
    -w '%{http_code}' \
    "${platform_url}/Thingworx/Resources/EntityServices/Services/CreateOrganization")
  if [[ "${http_code}" == "200" ]]; then
    echo "Organization '${EMESSAGE_ORGANIZATION_NAME}' created."
  elif [[ "${http_code}" == "406" ]]; then
    echo "Error: http_code=${http_code}: Organization '${EMESSAGE_ORGANIZATION_NAME}' already exists or contains invalid characters."
    exit 1
  else
    handleCurlError "${http_code}"
  fi


  waitForHAPropagation
fi

#######################################################
# Verify User Group exists, creating it if it doesn't.
#######################################################
checkVariables EMESSAGE_GROUP_NAME
echo "Checking existence of User Group '${EMESSAGE_GROUP_NAME}' ..."

http_code=$(curl --silent --show-error --insecure -X GET \
  -H "Accept:application/json" \
  -H "X-XSRF-TOKEN:TWX-XSRF-TOKEN-VALUE" \
  -H "appKey:${app_key}" \
  -o /dev/null \
  -w '%{http_code}' \
  "${platform_url}/Thingworx/Groups/${EMESSAGE_GROUP_NAME}")

create_user_group=false
if [[ "${http_code}" == "200" ]]; then
  echo "User Group '${EMESSAGE_GROUP_NAME}' already exists."
elif [[ "${http_code}" == "404" ]]; then
  echo "User Group '${EMESSAGE_GROUP_NAME}' does not exist."
  create_user_group=true
else
  handleCurlError "${http_code}"
fi

if [[ "${create_user_group}" == "true" ]]; then
  echo "Creating User Group '${EMESSAGE_GROUP_NAME}' ..."
  readonly user_group_description="User Group used by the eMessage Connector"
  http_code=$(curl --silent --show-error --insecure -X POST \
    -H "Content-type:application/json" \
    -H "X-XSRF-TOKEN:TWX-XSRF-TOKEN-VALUE" \
    -H "appKey:${app_key}" \
    -d '{"name":"'"${EMESSAGE_GROUP_NAME}"'","description":"'"${user_group_description}"'"}' \
    -o /dev/null \
    -w '%{http_code}' \
    "${platform_url}/Thingworx/Resources/EntityServices/Services/CreateGroup")

  if [[ "${http_code}" == "200" ]]; then
    echo "User Group '${EMESSAGE_GROUP_NAME}' created."
  elif [[ "${http_code}" == "406" ]]; then
    echo "Error: http_code=${http_code}: User Group '${EMESSAGE_GROUP_NAME}' already exists or contains invalid characters."
    exit 1
  else
    handleCurlError "${http_code}"
  fi

  waitForHAPropagation
fi

########################################################################
# Adding the User Group to the Organization when it already belongs to
# the Organization is ok.
########################################################################

echo "Adding User Group '${EMESSAGE_GROUP_NAME}' to Organization '${EMESSAGE_ORGANIZATION_NAME}'."
http_code=$(curl --silent --show-error --insecure -X POST \
  -H "Content-type:application/json" \
  -H "X-XSRF-TOKEN:TWX-XSRF-TOKEN-VALUE" \
  -H "appKey:${app_key}" \
  -d '{"name":"'"${EMESSAGE_ORGANIZATION_NAME}"'","member":"'"${EMESSAGE_GROUP_NAME}"'","type":"Group"}' \
  -o /dev/null \
  -w '%{http_code}' \
  "${platform_url}/Thingworx/Organizations/${EMESSAGE_ORGANIZATION_NAME}/Services/AddMember")
echo "Allowing the http 404 failure: ${allow_failure}"

if [[ "${http_code}" == "200" ]]; then
  echo "User Group '${EMESSAGE_GROUP_NAME}' added to Organization '${EMESSAGE_ORGANIZATION_NAME}'."
elif [[ "${http_code}" == "404" ]]; then
  echo "Error: http_code=${http_code}: User Group '${EMESSAGE_GROUP_NAME}' or Organization '${EMESSAGE_ORGANIZATION_NAME}' does not exist"
  if [[ "${allow_failure}" == "false" ]]; then
    exit 1
  fi
else
  handleCurlError "${http_code}"
fi


waitForHAPropagation

#################################################
# Verify User exists, creating it if it doesn't.
#################################################
checkVariables EMESSAGE_USER_NAME
echo "Checking existence of User '${EMESSAGE_USER_NAME}' ..."

http_code=$(curl --silent --show-error --insecure -X GET \
  -H "Accept:application/json" \
  -H "X-XSRF-TOKEN:TWX-XSRF-TOKEN-VALUE" \
  -H "appKey:${app_key}" \
  -o /dev/null \
  -w '%{http_code}' \
  "${platform_url}/Thingworx/Users/${EMESSAGE_USER_NAME}")

create_user=false
if [[ "${http_code}" == "200" ]]; then
  echo "User '${EMESSAGE_USER_NAME}' already exists."
elif [[ "${http_code}" == "404" ]]; then
  echo "User '${EMESSAGE_USER_NAME}' does not exist."
  create_user=true
else
  handleCurlError "${http_code}"
fi

if [[ "${create_user}" == "true" ]]; then
  echo "Creating User '${EMESSAGE_USER_NAME}' ..."
  readonly user_description="User used by the eMessage Connector"
  http_code=$(curl --silent --show-error --insecure -X POST \
    -H "Content-type:application/json" \
    -H "X-XSRF-TOKEN:TWX-XSRF-TOKEN-VALUE" \
    -H "appKey:${app_key}" \
    -d '{"name":"'"${EMESSAGE_USER_NAME}"'","description":"'"${user_description}"'"}' \
    -o /dev/null \
    -w '%{http_code}' \
    "${platform_url}/Thingworx/Resources/EntityServices/Services/CreateUser")

  if [[ "${http_code}" == "200" ]]; then
    echo "User '${EMESSAGE_USER_NAME}' created."
  elif [[ "${http_code}" == "406" ]]; then
    echo "Error: http_code=${http_code}: User '${EMESSAGE_USER_NAME}' already exists or contains invalid characters."
    exit 1
  else
    handleCurlError "${http_code}"
  fi

  waitForHAPropagation
fi

####################################################################
# Adding the User to the User Group when it already belongs to
# the User Group is ok.
####################################################################

echo "Adding User '${EMESSAGE_USER_NAME}' to User Group '${EMESSAGE_GROUP_NAME}'."

http_code=$(curl --silent --show-error --insecure -X POST \
  -H "Content-type:application/json" \
  -H "X-XSRF-TOKEN:TWX-XSRF-TOKEN-VALUE" \
  -H "appKey:${app_key}" \
  -d '{"member":"'"${EMESSAGE_USER_NAME}"'","type":"User"}' \
  -o /dev/null \
  -w '%{http_code}' \
  "${platform_url}/Thingworx/Groups/${EMESSAGE_GROUP_NAME}/Services/AddMember")
if [[ "${http_code}" == "200" ]]; then
  echo "User '${EMESSAGE_USER_NAME}' added to User Group '${EMESSAGE_GROUP_NAME}'."
elif [[ "${http_code}" == "404" ]]; then
  echo "Error: http_code=${http_code}: User '${EMESSAGE_USER_NAME}' or User Group '${EMESSAGE_GROUP_NAME}' not found."
  exit 1
else
  handleCurlError "${http_code}"
fi

waitForHAPropagation

###########################################################################
# Verify Application Key for Connector exists, creating it if it doesn't.
###########################################################################
checkVariables EMESSAGE_APP_KEY EMESSAGE_APP_KEY_NAME
echo "Checking existence of Application Key '${EMESSAGE_APP_KEY_NAME}' ..."

http_code=$(curl --silent --show-error --insecure -X GET \
  -H "Accept:application/json" \
  -H "X-XSRF-TOKEN:TWX-XSRF-TOKEN-VALUE" \
  -H "appKey:${app_key}" \
  -o /dev/null \
  -w '%{http_code}' \
  "${platform_url}/Thingworx/ApplicationKeys/${EMESSAGE_APP_KEY_NAME}")

create_app_key=false
if [[ "${http_code}" == "200" ]]; then
  echo "Application Key '${EMESSAGE_APP_KEY_NAME}' already exists."
elif [[ "${http_code}" == "404" ]]; then
  echo "Application Key '${EMESSAGE_APP_KEY_NAME}' does not exist."
  create_app_key=true
else
  handleCurlError "${http_code}"
fi

if [[ "${create_app_key}" == "true" ]]; then
  echo "Creating Application Key '${EMESSAGE_APP_KEY_NAME}' ..."

  # Determine app key expiration date, defaulting to 5 years if not set
  app_key_expiration_date=$(date -d '+5 years' +%F)
  if [[ -n "${EMESSAGE_APP_KEY_EXPIRATION_DATE}" ]]; then
    app_key_expiration_date="${EMESSAGE_APP_KEY_EXPIRATION_DATE}"
  fi
  readonly app_key_expiration_date
  echo "Application Key will expire on ${app_key_expiration_date}"

  readonly app_key_description="Application Key used by the eMessage Connector"
  readonly app_key_payload=$(
    cat <<EOF
{
  "name":"${EMESSAGE_APP_KEY_NAME}",
  "keyId":"${EMESSAGE_APP_KEY}",
  "userNameReference":"${EMESSAGE_USER_NAME}",
  "expirationDate":"${app_key_expiration_date}",
  "description":"${app_key_description}",
  "ipWhitelist":"",
  "clientName":""
}
EOF
  )

  http_code=$(curl --silent --show-error --insecure -X PUT \
    -H "Content-type:application/json" \
    -H "X-XSRF-TOKEN:TWX-XSRF-TOKEN-VALUE" \
    -H "appKey:${app_key}" \
    -d "${app_key_payload}" \
    -o /dev/null \
    -w '%{http_code}' \
    "${platform_url}/Thingworx/ApplicationKeys")

  if [[ "${http_code}" == "200" ]]; then
    echo "Application Key '${EMESSAGE_APP_KEY_NAME}' created."
  elif [[ "${http_code}" == "409" ]]; then
    echo "Error: http_code=${http_code}: Application Key '${EMESSAGE_APP_KEY_NAME}' already exists."
    exit 1
  else
    handleCurlError "${http_code}"
  fi

  waitForHAPropagation
fi

##################################################################
# Check if eMessage File Upload Target Repository is configured.
# If is is configured then create the File Repository Thing.
###################################################################
upload_repo="SystemRepository"
if [ -v "$EMSG_UPLOAD_REPOSITORY" ] || [ -n "${EMSG_UPLOAD_REPOSITORY}" ]; then
  upload_repo=${EMSG_UPLOAD_REPOSITORY}
  echo "Checking existence of File Repository Thing '${EMSG_UPLOAD_REPOSITORY}' ..."

  http_code=$(curl --silent --show-error --insecure -X GET \
    -H "Accept:application/json" \
    -H "X-XSRF-TOKEN:TWX-XSRF-TOKEN-VALUE" \
    -H "appKey:${app_key}" \
    -o /dev/null \
    -w '%{http_code}' \
    "${platform_url}/Thingworx/Things/${EMSG_UPLOAD_REPOSITORY}")

  create_file_repo=false
  if [[ "${http_code}" == "200" ]]; then
    echo "File Repository Thing'${EMSG_UPLOAD_REPOSITORY}' already exists."
  elif [[ "${http_code}" == "404" ]]; then
    echo "File Repository Thing '${EMSG_UPLOAD_REPOSITORY}' does not exist."
    create_file_repo=true
  else
    handleCurlError "${http_code}"
  fi

  if [[ "${create_file_repo}" == "true" ]]; then
    echo "Creating File Repository Thing '${EMSG_UPLOAD_REPOSITORY}' ..."

    http_code=$(curl --silent --show-error --insecure -X POST \
      -H "Content-type:application/json" \
      -H "X-XSRF-TOKEN:TWX-XSRF-TOKEN-VALUE" \
      -H "appKey:${app_key}" \
      -d '{"name":"'"${upload_repo}"'","thingTemplateName":"FileRepository","description":"'"${file_repo_description}"'"}' \
      -o /dev/null \
      -w '%{http_code}' \
      "${platform_url}/Thingworx/Resources/EntityServices/Services/CreateThing")

    if [[ "${http_code}" == "200" ]]; then
      echo "File Repository Thing '${EMSG_UPLOAD_REPOSITORY}' created."
    elif [[ "${http_code}" == "409" ]]; then
      echo "Error: http_code=${http_code}: File Repository Thing '${EMSG_UPLOAD_REPOSITORY}' already exists."
      exit 1
    else
      handleCurlError "${http_code}"
    fi

    waitForHAPropagation

    echo "Enabling File Repository Thing '${EMSG_UPLOAD_REPOSITORY}' ..."

    http_code=$(curl --silent --show-error --insecure -X POST \
      -H "Content-type:application/json" \
      -H "X-XSRF-TOKEN:TWX-XSRF-TOKEN-VALUE" \
      -H "appKey:${app_key}" \
      -o /dev/null \
      -w '%{http_code}' \
      "${platform_url}/Thingworx/Things/${upload_repo}/Services/EnableThing")

    if [[ "${http_code}" == "200" ]]; then
      echo "File Repository Thing '${EMSG_UPLOAD_REPOSITORY}' enabled."
    else
      handleCurlError "${http_code}"
    fi

    waitForHAPropagation

    echo "Restarting File Repository Thing '${EMSG_UPLOAD_REPOSITORY}' ..."

    http_code=$(curl --silent --show-error --insecure -X POST \
      -H "Content-type:application/json" \
      -H "X-XSRF-TOKEN:TWX-XSRF-TOKEN-VALUE" \
      -H "appKey:${app_key}" \
      -o /dev/null \
      -w '%{http_code}' \
      "${platform_url}/Thingworx/Things/${upload_repo}/Services/RestartThing")

    if [[ "${http_code}" == "200" ]]; then
      echo "File Repository Thing '${EMSG_UPLOAD_REPOSITORY}' restarted."
    else
      handleCurlError "${http_code}"
    fi

  fi

  waitForHAPropagation

fi

############################################################
# Granting permissions required by eMessage Connector.
# Granting permission when they are already granted is ok.
############################################################
echo "Granting eMessage Connector permissions ..."

http_code=$(curl --silent --show-error --insecure -X POST \
  -H "Content-type:application/json" \
  -H "X-XSRF-TOKEN:TWX-XSRF-TOKEN-VALUE" \
  -H "appKey:${app_key}" \
  -d '{"organization":"'"${EMESSAGE_ORGANIZATION_NAME}"'","userGroup":"'"${EMESSAGE_GROUP_NAME}"'"}' \
  -o /dev/null \
  -w '%{http_code}' \
  "${platform_url}/Thingworx/Things/eMessageServices/Services/GrantEMessageConnectorPermissions")

if [[ "${http_code}" == "200" ]]; then
  echo "Permissions granted to eMessage Connector."
else
  handleCurlError "${http_code}"
fi

# Not sure if permissions are handled as a model change, but it doesn't hurt to wait here anyways.
waitForHAPropagation

##########################################################################
# Granting permissions required by eMessage Connector for File Downloads.
# Granting permission when they are already granted is ok.
##########################################################################
echo "Granting eMessage Connector File Download permissions on SystemRepository..."

http_code=$(curl --silent --show-error --insecure -X POST \
  -H "Content-type:application/json" \
  -H "X-XSRF-TOKEN:TWX-XSRF-TOKEN-VALUE" \
  -H "appKey:${app_key}" \
  -d '{"organization":"'"${EMESSAGE_ORGANIZATION_NAME}"'","userGroup":"'"${EMESSAGE_GROUP_NAME}"'","sourceRepository":"'"SystemRepository"'"}' \
  -o /dev/null \
  -w '%{http_code}' \
  "${platform_url}/Thingworx/Things/eMessageServices/Services/GrantFileDownloadPermissions")

if [[ "${http_code}" == "200" ]]; then
  echo "Permissions granted for File Download on SystemRepository as source repository."
else
  handleCurlError "${http_code}"
fi

# Not sure if permissions are handled as a model change, but it doesn't hurt to wait here anyways.
waitForHAPropagation

########################################################################
# Granting permissions required by eMessage Connector for File Uploads.
# Granting permission when they are already granted is ok.
########################################################################
echo "Granting eMessage Connector File Upload permissions on '${upload_repo}'..."

http_code=$(curl --silent --show-error --insecure -X POST \
  -H "Content-type:application/json" \
  -H "X-XSRF-TOKEN:TWX-XSRF-TOKEN-VALUE" \
  -H "appKey:${app_key}" \
  -d '{"organization":"'"${EMESSAGE_ORGANIZATION_NAME}"'","userGroup":"'"${EMESSAGE_GROUP_NAME}"'","targetRepository":"'"${upload_repo}"'"}' \
  -o /dev/null \
  -w '%{http_code}' \
  "${platform_url}/Thingworx/Things/eMessageServices/Services/GrantFileUploadPermissions")

if [[ "${http_code}" == "200" ]]; then
  echo "Permissions granted for File Upload on '${upload_repo}' as source repository."
else
  handleCurlError "${http_code}"
fi

# Not sure if permissions are handled as a model change, but it doesn't hurt to wait here anyways.
waitForHAPropagation

###########
# Success
###########
echo "Success"
