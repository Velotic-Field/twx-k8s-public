<a id="upgrading-thingworx"></a>

# Upgrades

This chapter upgrades a standalone deployment that was made from `case1-postgres`, for example from `project/10.1/case1-postgres` to `project/10.2/case1-postgres`. The steps were tested with these two samples, from ThingWorx 10.1.3 to 10.2.1 and back. For another starting version, check the supported upgrade paths in the ThingWorx documentation first. An HA upgrade and an upgrade with an external database were not tested.

ThingWorx is not available during the upgrade.

**Use Bash for every command in this chapter.** On Windows, open Git Bash or WSL. PowerShell cannot run these commands.

Run each command only after the one before it succeeded.

## Step 1: Prepare

- Push the images of the new version to your registry.
- Check that your extensions support the new version.
- **Keep the folder of the sample you deployed from**, with its `customer.env`. You need it to go back.
- Get the sample for the new version in another folder and copy your `customer.env` into it. Compare it with the new `customer.env.template`: a new version can need more values. Remove any image tag you set in `customer.env`, or the old image stays.
- **Keep the PostgreSQL version.** Read the tag from the **running** database pod, with the command below, and set it in the new `customer.env`, for example `POSTGRES_IMAGE_TAG=16.6-jammy-bnt-rfcurated`. The sample for 10.2 has PostgreSQL 17, and PostgreSQL 17 does not start with the data files of version 16.
- The sample for 10.2 also installs AI Assistant, so `customer.env` needs its keys: `LLM_API_BASE`, `LLM_API_KEY` and those that start with `TWX_AI_`. The backup in this chapter does not include its database.
- Do not change passwords, `DEPLOYMENT_CONTEXT`, `DEPLOYMENT_NAMESPACE`, `DEPLOYMENT_NAME` or `THINGWORX_KEYSTORE_PASSWORD` during an upgrade.

Set these variables for your deployment. `NAME` is your `DEPLOYMENT_NAME`; it is `sn` if you did not change it.

```Shell
CONTEXT="my-cluster"
NS="my-namespace"
NAME="sn"
OLD="/path/to/project/10.1/case1-postgres"
NEW="/path/to/project/10.2/case1-postgres"
BACKUP="/path/to/a/folder/that/does/not/exist/yet"
```

Check that you work on the right cluster and that the deployment is there. All commands must succeed. The last one shows the image of the database; its tag must be `POSTGRES_IMAGE_TAG` in the new `customer.env`:

```Shell
"$NEW/../../../tools/check-env.sh" "$NEW"
"$NEW/../../../tools/check-target.sh" "$CONTEXT" "$NS" "$NEW"
kubectl --context "$CONTEXT" -n "$NS" get statefulset "$NAME-twx-thingworx"
kubectl --context "$CONTEXT" -n "$NS" get pod \
    "$NAME-postgres-postgresql-0" -o jsonpath='{.spec.containers[0].image}'
```

## Step 2: Stop ThingWorx and back up

If you already have a backup procedure for the database and the volumes, for example snapshots, use it instead of the backup commands here, and also to go back. You still have to stop ThingWorx as below. Otherwise save three things: the files on the storage, your sample folder with `customer.env`, and the database.

The storage holds the keystore. Without it, the encrypted values in the database cannot be read. Save the files while ThingWorx still runs, at a quiet time:

```Shell
mkdir "$BACKUP" \
  && kubectl --context "$CONTEXT" -n "$NS" exec "$NAME-twx-thingworx-0" \
    -c twx -- sh -c 'cd /ThingworxStorage && tar -czf - .' \
    > "$BACKUP/storage.tgz" \
  && cp -R "$OLD" "$BACKUP/sample"
```

Stop ThingWorx:

```Shell
kubectl --context "$CONTEXT" -n "$NS" scale statefulset \
    "$NAME-twx-thingworx" --replicas=0
kubectl --context "$CONTEXT" \
    -n "$NS" wait --for=delete "pod/$NAME-twx-thingworx-0" --timeout=300s
```

Save the database. `thingworx` is its name if you did not change `TWX_DATABASE_SCHEMA`:

```Shell
kubectl --context "$CONTEXT" -n "$NS" exec "$NAME-postgres-postgresql-0" \
    -- sh -c \
    'PGPASSWORD="${POSTGRES_PASSWORD:-$(cat "$POSTGRES_PASSWORD_FILE")}" \
    pg_dump -U postgres -C -Fc thingworx' > "$BACKUP/thingworx.dump"
```

Check that both files can be read to the end:

```Shell
tar -tzf "$BACKUP/storage.tgz" > "$BACKUP/storage.list" \
  && grep keystore.pfx "$BACKUP/storage.list"
kubectl --context "$CONTEXT" -n "$NS" exec -i \
    "$NAME-postgres-postgresql-0" -- sh -c 'pg_restore -f - > /dev/null' \
    < "$BACKUP/thingworx.dump" && echo "The dump is readable"
```

> **Go on only when you see `keystore.pfx` and `The dump is readable`.** The backup holds passwords and the license: keep it in a safe place outside the cluster.

## Step 3: Delete the old database job

```Shell
kubectl --context "$CONTEXT" -n "$NS" delete job \
    "$NAME-twxdb-thingworx-database-create-upgrade" --ignore-not-found
```

Kubernetes removes this job one day after it finished. If you upgrade earlier and skip this step, Helmsman stops with `Job.batch ... is invalid: spec.template`, because a job cannot be changed.

## Step 4: Upgrade

```Shell
cd "$NEW"
../../../tools/check-target.sh "$CONTEXT" "$NS" . \
  && helmsman -subst-env-values -f common.yaml -e common.env \
    -e customer.env --dry-run
../../../tools/check-env.sh . \
  && ../../../tools/check-target.sh "$CONTEXT" "$NS" . \
  && helmsman -subst-env-values -f common.yaml -e common.env \
    -e customer.env --apply
```

ThingWorx updates its database schema when it starts. This also sets the number of replicas back to its normal value.

## Step 5: Check

```Shell
helm --kube-context "$CONTEXT" -n "$NS" list
kubectl --context "$CONTEXT" -n "$NS" get statefulset \
    "$NAME-twx-thingworx" \
    -o jsonpath='{.spec.template.spec.containers[0].image}'
kubectl --context "$CONTEXT" -n "$NS" logs \
    "job/$NAME-twxdb-thingworx-database-create-upgrade" --all-containers \
    | grep -E 'SUCCESS|FAIL|ERROR'
```

Every release must be `deployed`, the image must have the new tag, and the job must report `SUCCESS`. Then log in to Composer and check:

- the version in the About dialog
- a Thing that existed before, with the values of its properties
- a file in a file repository
- the functions that matter to you

## Go back to the old version

A new ThingWorx version changes the database, so starting the old image is not enough: the database must come from the backup. **Everything that was written to the database since the backup is lost.**

These steps use the backup from step 2. Set the variables from step 1 again, with `BACKUP` as the folder of that backup.

1. Check that the backup can still be read and that its sample is for this namespace. Make sure yourself that it is the backup of this deployment:

   ```Shell
   "$NEW/../../../tools/check-env.sh" "$BACKUP/sample" \
     && "$NEW/../../../tools/check-target.sh" "$CONTEXT" "$NS" \
       "$BACKUP/sample" \
     && kubectl --context "$CONTEXT" -n "$NS" exec -i \
       "$NAME-postgres-postgresql-0" -- sh -c 'pg_restore -f - > /dev/null' \
       < "$BACKUP/thingworx.dump" \
     && echo "The backup can be used"
   ```

   > **Go on only when you see `The backup can be used`.** The next steps delete the current database, and a damaged backup cannot replace it.

2. Stop ThingWorx with the two commands in step 2, and delete the job (step 3).

3. Restore the database. The command deletes the current database and creates it again from the backup. If it fails, correct the cause and run it again:

   ```Shell
   kubectl --context "$CONTEXT" -n "$NS" exec -i \
       "$NAME-postgres-postgresql-0" -- sh -c \
       'PGPASSWORD="${POSTGRES_PASSWORD:-$(cat "$POSTGRES_PASSWORD_FILE")}" \
       pg_restore -U postgres -d postgres --clean --if-exists \
       --create --exit-on-error' < "$BACKUP/thingworx.dump"
   ```

4. Deploy the old version:

   ```Shell
   cd "$BACKUP/sample"
   "$NEW/../../../tools/check-env.sh" . \
     && "$NEW/../../../tools/check-target.sh" "$CONTEXT" "$NS" . \
     && helmsman -subst-env-values -f common.yaml -e common.env \
       -e customer.env --apply
   ```

   Helmsman uninstalls the releases that the old sample does not have. Coming from 10.2, that is AI Assistant. Its database `twx_ai_assistant` stays in PostgreSQL, and a later upgrade uses it again if you keep the same `TWX_AI_` values.

5. Check the deployment as in step 5 of the upgrade.

The files on the storage stay as they are, so changes to files after the backup are not undone. The way back does not need `storage.tgz`. Keep it in case the volume is lost or damaged. That case was not tested.

## ThingWorx 9.x deployments

A deployment made from the `test0` to `test4` examples has other release names and chart versions. Do not apply a 10.2 sample over it. Deploy the new version in a new namespace and move the data as described in the ThingWorx documentation. This path was not tested here.
