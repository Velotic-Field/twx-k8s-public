#!/usr/bin/env bash
# Check customer.env of a sample before you deploy. Shows the names of the keys, never the values.
#
#   tools/check-env.sh <sample folder>
#
# Fails when a value is empty, when an example or a placeholder is still there, when a password does not follow the
# rule in the template or has a "$", when an application key is too short or used twice, when a key is defined twice,
# or when the namespace is not a valid name. It cannot tell whether a password or key is hard to guess.
# Helmsman only notices a missing key.
set -euo pipefail
DIR=${1:-}
[ -n "$DIR" ] || { sed -n '2,9s/^# \{0,1\}//p' "$0"; exit 2; }
for f in common.env customer.env.template; do [ -f "$DIR/$f" ] || { echo "STOP: $DIR has no $f" >&2; exit 1; }; done
[ -f "$DIR/customer.env" ] || { echo "STOP: $DIR has no customer.env. Copy customer.env.template to customer.env and fill it in." >&2; exit 1; }

awk '
  function report(key, text) { print "  " key ": " text; bad++ }
  FILENAME ~ /\.template$/ { sub(/^#/, "") }     # the template shows each key as "#KEY="
  /^[ \t]*(#|$)/ { next }
  match($0, /^[ \t]*[A-Za-z_][A-Za-z0-9_]*[ \t]*[=:]/) {
    key = substr($0, 1, RLENGTH - 1); gsub(/[ \t]/, "", key)
    value = substr($0, RLENGTH + 1); sub(/\r$/, "", value); gsub(/^[ \t]+|[ \t]+$/, "", value)
    q = substr(value, 1, 1)
    if (q == "\"" || q == "\047") { value = substr(value, 2); p = index(value, q); if (p) value = substr(value, 1, p - 1) }
    else sub(/(^|[ \t]+)#.*$/, "", value)
    if (FILENAME ~ /\.template$/) { if (!(key in example)) order[++n] = key; example[key] = value }
    else {
      gsub(/^[ \t]+|[ \t]+$/, "", value)
      if (FILENAME ~ /customer\.env$/ && count[key]++) report(key, "is defined more than once in customer.env")
      env[key] = value
    }
  }
  END {
    for (i = 1; i <= n; i++) {
      key = order[i]; value = env[key]
      if (value == "") report(key, "has no value")
      else if (value ~ /^<.*>$/) report(key, "is still a placeholder")
      else if (key ~ /APP_KEY$/) {
        if (value == example[key]) report(key, "is still the example. Everybody knows it: create your own")
        else if (length(value) < 36) report(key, "is shorter than 36 characters")
        else if (value in owner) report(key, "is the same as " owner[value])
        owner[value] = key
      }
      else if (key ~ /^THINGWORX_(INITIAL_ADMIN|METRICSUSER|INITIAL_METRICS_USER)_PASSWORD$/ && length(value) < 14)
        report(key, "is shorter than 14 characters")
      else if (key ~ /^(MSSQL_ADMIN|INFLUXDB)_PASSWORD$/ && length(value) < 8) report(key, "is shorter than 8 characters")
      else if (key ~ /^MSSQL_ADMIN_PASSWORD$/ && !(value ~ /[ABCDEFGHIJKLMNOPQRSTUVWXYZ]/ && value ~ /[abcdefghijklmnopqrstuvwxyz]/ && value ~ /[0123456789]/))
        report(key, "needs upper case, lower case and digits")
      if (value ~ /\$/) report(key, "has a \"$\", which Helmsman reads as a variable. Use another character")
    }
    value = env["DEPLOYMENT_NAMESPACE"]
    if (value != "" && (length(value) > 63 || value !~ /^[abcdefghijklmnopqrstuvwxyz0123456789]([-abcdefghijklmnopqrstuvwxyz0123456789]*[abcdefghijklmnopqrstuvwxyz0123456789])?$/))
      report("DEPLOYMENT_NAMESPACE", "is not a valid name: use lower case letters, digits and -")
    if (bad) { print bad " problems. Correct customer.env before you deploy."; exit 1 }
    print n " values checked, no problem"
  }' "$DIR/common.env" "$DIR/customer.env.template" "$DIR/customer.env"
