#!/bin/bash -e

###
# This method loops through each variable parameter passed to it and check to see if the specified environment variable is set.
# For each environment variable that is not set, it outputs the environment variables that are not set and exits.
#
# @param $@ -> list of environment variables
###

checkVariables() {
    required=
    for variable in $@; do
        if [ ! -v "$variable" ] || [ -z ${!variable} ]
        then
            required=$required$variable" "
        else
            # do not echo any app keys
            if [[ ! "${variable}" =~ .*_APP_KEY ]]
            then
                echo "${variable} set to '${!variable}'"
            else
                echo "${variable} is set"
            fi
        fi
    done

    if [ -n "$required" ]
    then
         echo "$0 requires the following environment variables to be set: $required"
         exit 1
    fi
}

testExistingAppKey() {
  echo "Checking for previously configured appKey..."
  if [ -v EMESSAGE_APP_KEY ]; then
    echo "Existing app key found.  Checking to see if it is usable..."

    entity_found=false

    # Invoke the CurrentSessionInfo.GetCurrentUserGroups service granted by the GrantEMessageConnectorPermissions service
    resultObj=`curl --silent -f -q -k -X POST \
      -H "Accept:application/json" -H "X-XSRF-TOKEN:TWX-XSRF-TOKEN-VALUE" \
      -H "Content-type:application/json"  -H "appKey:${EMESSAGE_APP_KEY}" \
      ${PROTO}://${TWX_PLATFORM_HOST}:${TWX_PLATFORM_PORT}/Thingworx/Resources/CurrentSessionInfo/Services/GetCurrentUserGroups` && entity_found=true

    if [ "${entity_found}" = true ]; then
      echo "Currently configured appkey able to connect to Thingworx.";
      appKey=${EMESSAGE_APP_KEY}
    else
      echo "Unsuccessful attempt to use the existing application key.  Continuing with normal provisioning."
    fi
  fi
}

checkCreateApplicationKey() {
    echo "Checking ThingWorx for application key"
    # Use the emessage app key instead of the provisioning app key for the check since the provisioning app key may be expired if a
    # pod is restarted or new pods are added.
    # The CurrentSessionInfo resource's GetCurrentUser service can be used to check if the app key is valid
    appKeyValid=false
    curl -q --silent -f -k --output /dev/null -X POST \
      -H "Content-Type:application/json" \
      -H "Accept:application/json" \
      -H "X-XSRF-TOKEN:TWX-XSRF-TOKEN-VALUE" \
      -H "appKey:${EMESSAGE_APP_KEY}" \
      ${PROTO}://${TWX_PLATFORM_HOST}:${TWX_PLATFORM_PORT}/Thingworx/Resources/CurrentSessionInfo/Services/GetCurrentUser && appKeyValid=true
    if [ "${appKeyValid}" = true ]; then
        echo "Requested application key '${EMESSAGE_APP_KEY_NAME}' appears to be valid."
    else
        echo "Creating user ${EMESSAGE_USER_NAME}."
        curl -q -f -k -X POST \
          -H "Content-type:application/json" \
          -H "X-XSRF-TOKEN:TWX-XSRF-TOKEN-VALUE" \
          -H "appKey:${PROVISIONING_APP_KEY}" \
          -d "{\"name\":\"${EMESSAGE_USER_NAME}\",\"description\":\"Programmatically created for eMessage Connection Server\"}" \
          ${PROTO}://${TWX_PLATFORM_HOST}:${TWX_PLATFORM_PORT}/Thingworx/Resources/EntityServices/Services/CreateUser

        HADelay
        echo "Creating key ${EMESSAGE_APP_KEY_NAME}."
        local expirationDate=`date -d '+5 years' +%F`
        local jsonPayload=$(cat <<EOF
{
  "name":"${EMESSAGE_APP_KEY_NAME}",
  "keyId":"${EMESSAGE_APP_KEY}",
  "userNameReference":"${EMESSAGE_USER_NAME}",
  "expirationDate":"${expirationDate}",
  "description":"Programmatically created for eMessage Connection Server",
  "ipWhitelist":"",
  "clientName":""
}
EOF
)
        curl -q -f -k -X PUT \
          -H "Content-type:application/json" \
          -H "X-XSRF-TOKEN:TWX-XSRF-TOKEN-VALUE" \
          -H "appKey:${PROVISIONING_APP_KEY}" \
          -d "${jsonPayload}" \
          ${PROTO}://${TWX_PLATFORM_HOST}:${TWX_PLATFORM_PORT}/Thingworx/ApplicationKeys
    fi
}

checkCreateUserGroup() {
    HADelay
    entity_found=false
    userGroup=`curl --silent -q -f -k -X GET \
      -H "Accept:application/json" -H "X-XSRF-TOKEN:TWX-XSRF-TOKEN-VALUE" \
      -H "appKey:${PROVISIONING_APP_KEY}" \
      ${PROTO}://${TWX_PLATFORM_HOST}:${TWX_PLATFORM_PORT}/Thingworx/Groups/${EMESSAGE_GROUP_NAME}` && entity_found=true

    if [ "${entity_found}" = true ]; then
        echo "Requested user group '${EMESSAGE_GROUP_NAME}' is already available inside thingworx core.";
    else
        echo "Creating user group ${EMESSAGE_GROUP_NAME}.";
        curl -q -f -k -X POST \
          -H "Content-type:application/json" -H "X-XSRF-TOKEN:TWX-XSRF-TOKEN-VALUE" \
          -H "appKey:${PROVISIONING_APP_KEY}" \
          -d "{\"name\":\"${EMESSAGE_GROUP_NAME}\",\"description\":\"User Group used by the eMessage Connector\"}" \
          ${PROTO}://${TWX_PLATFORM_HOST}:${TWX_PLATFORM_PORT}/Thingworx/Resources/EntityServices/Services/CreateGroup

        HADelay
        echo "Adding user to ${EMESSAGE_GROUP_NAME} group.";
        curl -q -f -k -X POST \
          -H "Content-type:application/json" -H "X-XSRF-TOKEN:TWX-XSRF-TOKEN-VALUE" \
          -H "appKey:${PROVISIONING_APP_KEY}" \
          -d "{\"member\":\"${EMESSAGE_USER_NAME}\",\"type\":\"User\"}" \
          ${PROTO}://${TWX_PLATFORM_HOST}:${TWX_PLATFORM_PORT}/Thingworx/Groups/${EMESSAGE_GROUP_NAME}/Services/AddMember
    fi
}

checkCreateOrganization() {
    HADelay
    entity_found=false
    organization=`curl --silent -q -f -k -X GET \
      -H "Accept:application/json" -H "X-XSRF-TOKEN:TWX-XSRF-TOKEN-VALUE" \
      -H "appKey:${PROVISIONING_APP_KEY}" \
      ${PROTO}://${TWX_PLATFORM_HOST}:${TWX_PLATFORM_PORT}/Thingworx/Organizations/${EMESSAGE_ORGANIZATION_NAME}` && entity_found=true

    if [ "${entity_found}" = true ]; then
        echo "Requested organization '${EMESSAGE_ORGANIZATION_NAME}' is already available inside thingworx core.";
    else
        echo "Creating user group ${EMESSAGE_ORGANIZATION_NAME}.";
        curl -q -f -k -X POST \
          -H "Content-type:application/json" -H "X-XSRF-TOKEN:TWX-XSRF-TOKEN-VALUE" \
          -H "appKey:${PROVISIONING_APP_KEY}" \
          -d "{\"name\":\"${EMESSAGE_ORGANIZATION_NAME}\",\"topOUName\":\"${EMESSAGE_ORGANIZATION_NAME}\",\"description\":\"Organization used by the eMessage Connector\"}" \
          ${PROTO}://${TWX_PLATFORM_HOST}:${TWX_PLATFORM_PORT}/Thingworx/Resources/EntityServices/Services/CreateOrganization

        HADelay
        echo "Adding user group ${EMESSAGE_GROUP_NAME} to organization ${EMESSAGE_ORGANIZATION_NAME}.";
        curl -q -f -k -X POST \
          -H "Content-type:application/json" -H "X-XSRF-TOKEN:TWX-XSRF-TOKEN-VALUE" \
          -H "appKey:${PROVISIONING_APP_KEY}" \
          -d "{\"name\":\"${EMESSAGE_ORGANIZATION_NAME}\",\"member\":\"${EMESSAGE_GROUP_NAME}\",\"type\":\"Group\"}" \
          ${PROTO}://${TWX_PLATFORM_HOST}:${TWX_PLATFORM_PORT}/Thingworx/Organizations/${EMESSAGE_ORGANIZATION_NAME}/Services/AddMember
    fi
}

configureEmessagePermissions() {
    HADelay
    echo "Executing GrantEMessageConnectorPermissions";
    curl -q -f -k -X POST \
      -H "Content-type:application/json" -H "X-XSRF-TOKEN:TWX-XSRF-TOKEN-VALUE" \
      -H "appKey:${PROVISIONING_APP_KEY}" \
      -d "{\"organization\":\"${EMESSAGE_ORGANIZATION_NAME}\",\"userGroup\":\"${EMESSAGE_GROUP_NAME}\"}" \
      ${PROTO}://${TWX_PLATFORM_HOST}:${TWX_PLATFORM_PORT}/Thingworx/Things/eMessageServices/Services/GrantEMessageConnectorPermissions

    echo "Executing GrantFileDownloadPermissions";
    curl -q -f -k -X POST \
      -H "Content-type:application/json" -H "X-XSRF-TOKEN:TWX-XSRF-TOKEN-VALUE" \
      -H "appKey:${PROVISIONING_APP_KEY}" \
      -d "{\"organization\":\"${EMESSAGE_ORGANIZATION_NAME}\",\"userGroup\":\"${EMESSAGE_GROUP_NAME}\",\"sourceRepository\":\"SystemRepository\"}" \
      ${PROTO}://${TWX_PLATFORM_HOST}:${TWX_PLATFORM_PORT}/Thingworx/Things/eMessageServices/Services/GrantFileDownloadPermissions

    echo "Executing GrantFileUploadPermissions";
    curl -q -f -k -X POST \
      -H "Content-type:application/json" -H "X-XSRF-TOKEN:TWX-XSRF-TOKEN-VALUE" \
      -H "appKey:${PROVISIONING_APP_KEY}" \
      -d "{\"organization\":\"${EMESSAGE_ORGANIZATION_NAME}\",\"userGroup\":\"${EMESSAGE_GROUP_NAME}\",\"targetRepository\":\"SystemRepository\"}" \
      ${PROTO}://${TWX_PLATFORM_HOST}:${TWX_PLATFORM_PORT}/Thingworx/Things/eMessageServices/Services/GrantFileUploadPermissions
}

setHADelay() {
  echo "Checking for the clustered mode flag to set the HA delay"
  if [ "x${ENABLE_CLUSTERED_MODE,,}" = "xtrue" ]
  then
    if [ -z ${HA_DELAY_SECONDS} ]
    then
      export HADelaySeconds=2
    else
      export HADelaySeconds=${HA_DELAY_SECONDS}
    fi
  else
    export HADelaySeconds=0
  fi
  echo "HADelaySeconds set to ${HADelaySeconds}"
}

HADelay() {
  if [ "${HADelaySeconds}" -gt "0" ]
  then
     echo "Sleeping for ${HADelaySeconds} seconds"
     sleep ${HADelaySeconds}
  fi
}

checkProtocol() {
  if [ "x${TWX_PLATFORM_TLS_ENABLED,,}" = "xtrue" ]; then
    export PROTO='https'
  else
    export PROTO='http'
  fi
}

# Check that the proper provisioning app key variable is set and check if it is valid (may be expired)
checkProvisioningAppKey() {
  echo "Checking ThingWorx for valid provisioning application key"

  # The provisioning app key can be specified with either PROVISIONING_APP_KEY or SECRET_PROVISIONING_APP_KEY
  # if PROVISIONING_APP_KEY is not set, then set PROVISIONING_APP_KEY to value of SECRET_PROVISIONING_APP_KEY if set
  if [ ! -v PROVISIONING_APP_KEY ] || [ -z ${PROVISIONING_APP_KEY} ]; then
    if [ -v SECRET_PROVISIONING_APP_KEY ] && [ -n "${SECRET_PROVISIONING_APP_KEY}" ]; then
      PROVISIONING_APP_KEY="${SECRET_PROVISIONING_APP_KEY}"
      echo "PROVISIONING_APP_KEY is not set, setting to value of SECRET_PROVISIONING_APP_KEY"
    else
      echo "Neither expected variable PROVISIONING_APP_KEY or SECRET_PROVISIONING_APP_KEY was set"
    fi
  fi

  # Make sure it is properly set before checking validity
  checkVariables PROVISIONING_APP_KEY

  # Check if the PROVISIONING_APP_KEY is valid
  provisioningAppKeyValid=false
  curl -q --silent -f -k --output /dev/null -X POST \
  -H "Content-Type:application/json" \
  -H "Accept:application/json" \
  -H "X-XSRF-TOKEN:TWX-XSRF-TOKEN-VALUE" \
  -H "appKey:${PROVISIONING_APP_KEY}" \
  ${PROTO}://${TWX_PLATFORM_HOST}:${TWX_PLATFORM_PORT}/Thingworx/Resources/CurrentSessionInfo/Services/GetCurrentUser && provisioningAppKeyValid=true

  if [ "x${provisioningAppKeyValid,,}" = "xtrue" ]; then
    echo "The provisioning application key appears to be valid."
  else
    echo "The provisioning application key is invalid or may be expired"
  fi
}

checkProtocol
checkProvisioningAppKey
checkVariables TWX_PLATFORM_HOST TWX_PLATFORM_PORT EMESSAGE_USER_NAME EMESSAGE_APP_KEY_NAME EMESSAGE_GROUP_NAME EMESSAGE_ORGANIZATION_NAME EMESSAGE_APP_KEY
setHADelay

testExistingAppKey
# The testExistingAppKey script will set the appKey if valid
if [ -z "${appKey}" ]; then
  if [ "x${provisioningAppKeyValid,,}" = "xtrue" ]; then
    checkCreateApplicationKey
    HADelay
    testExistingAppKey
    if [ -z "${appKey}" ]; then
      echo "Failed to create application key"
      exit 1
    fi
    checkCreateUserGroup
    checkCreateOrganization
  else
    echo "Could not run emessage setup, the provisioning application key is not valid"
    exit 1
  fi
fi

# If the provisioning app key is valid, grant permissions at every startup in case something has changed on the platform since the last start
if [ "x${provisioningAppKeyValid,,}" = "xtrue" ]; then
  configureEmessagePermissions
else
  echo "The services to grant permissions cannot be run. If this is a new install or an upgrade scenario, please contact the Administrator."
  echo "For new installs or upgrades, the permissions services will need to be run manually or the system will not function properly."
fi
