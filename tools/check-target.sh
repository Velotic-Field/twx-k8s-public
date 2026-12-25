#!/usr/bin/env bash
# Check that kubectl, helm and Helmsman work on the cluster you expect. Changes nothing.
#
#   tools/check-target.sh <kubectl context> <namespace> [<sample folder>]
#
# With a sample folder, it also checks that the sample deploys to this namespace.
# Fails when another context is selected or the cluster does not answer, so you can put it before a command:
#   tools/check-target.sh my-cluster twx . && helmsman ... --apply
set -euo pipefail
die() { echo "STOP: $*" >&2; exit 1; }

# setting <sample folder> <KEY>: the value that Helmsman uses. customer.env overrides common.env.
setting() {
  awk -v key="$2" '
    match($0, /^[ \t]*[A-Za-z_][A-Za-z0-9_]*[ \t]*[=:]/) {
      name = substr($0, 1, RLENGTH - 1); gsub(/[ \t]/, "", name)
      if (name != key) next
      value = substr($0, RLENGTH + 1); sub(/\r$/, "", value); gsub(/^[ \t]+|[ \t]+$/, "", value)
      q = substr(value, 1, 1)
      if (q == "\"" || q == "\047") { value = substr(value, 2); p = index(value, q); if (p) value = substr(value, 1, p - 1) }
      else sub(/[ \t]*#.*$/, "", value)
    }
    END { print value }' "$1/common.env" "$1/customer.env"
}

if [ $# -lt 2 ] || [ $# -gt 3 ]; then
  sed -n '2,9s/^# \{0,1\}//p' "$0"; exit 2
fi
context=$1 namespace=$2 sample=${3:-}

if [ -n "$sample" ]; then
  [ -f "$sample/common.env" ] && [ -f "$sample/customer.env" ] || die "$sample has no common.env or no customer.env"
  value=$(setting "$sample" DEPLOYMENT_NAMESPACE)
  [ "$value" = "$namespace" ] || die "the sample in $sample deploys to the namespace '$value', not to '$namespace'."
fi

current=$(kubectl config current-context 2>/dev/null || true)
[ "$current" = "$context" ] || die "the selected context is '${current:-none}', not '$context'. Select it with: kubectl config use-context $context"
server=$(kubectl config view --minify -o jsonpath='{.clusters[0].cluster.server}')
found=$(kubectl get namespace "$namespace" --ignore-not-found -o name --request-timeout=20s) \
  || die "cannot read the namespace '$namespace' on $server, see the message above"
echo "Context:    $context"
echo "API server: $server"
if [ -n "$found" ]; then
  echo "Namespace:  $namespace exists. Releases in it:"
  helm list -n "$namespace"
else
  echo "Namespace:  $namespace does not exist yet"
fi
