#!/usr/bin/env bash
# Shut down the idle Veervrat environments (UAT and prod), backups first.
#
#   bash shutdown-azure.sh check      read-only: what exists, what is running
#   bash shutdown-azure.sh stop       takes both apps offline and pauses the release workflows (reversible)
#   bash shutdown-azure.sh backup     fresh dump of each database, copied here and test-restored
#   bash shutdown-azure.sh delete     DELETES both databases, both Redis instances and the nightly jobs
#   bash shutdown-azure.sh registry   DELETES the image registry (optional; images rebuild from Git)
#   bash shutdown-azure.sh verify     read-only: confirm what is gone and what remains
#
# Run from any folder, signed in with `az login` and `gh auth login`.
# "delete" refuses to run without a restored backup of both databases taken after "stop", or if
# either app has been started since, so that nothing people saved is missing from it.
# If it is interrupted, run it again: it skips what is already gone.
# Kept on purpose: Container Apps environments and apps (the web addresses point at them), Key
# Vaults, storage accounts (uploads, dumps, Terraform state) and identities.
set -Eeuo pipefail

SUB=3ffcc513-dca6-453c-b9ff-83b096ea1381
REPO=omchavan-jp/veervrat-app
ARCHIVE="${VEERVRAT_ARCHIVE_DIR:-$HOME/veervrat-final-backup}"
KEYS="${VEERVRAT_BACKUP_KEY_DIR:-$HOME/.secrets/veervrat}"
POLL="${POLL_SECONDS:-15}"
ENVS="uat prod"

say() { echo "[shutdown] $*"; }
die() { echo "STOPPED: $*" >&2; exit 1; }
azs() { az "$@" --subscription "$SUB"; }
confirm() {
  local answer
  read -r -p "Type '$1' to continue: " answer
  [ "$answer" = "$1" ] || die "not confirmed, nothing further was changed"
}

check() {
  for e in $ENVS shared; do
    say "veervrat-$e:"
    azs resource list -g "veervrat-$e" --query "[].{name:name,type:type}" -o table
  done
  for e in $ENVS; do
    for a in api web; do
      say "active revisions of veervrat-$e-$a:"
      azs containerapp revision list -n "veervrat-$e-$a" -g "veervrat-$e" \
        --query "[?properties.active].name" -o tsv
    done
  done
}

no_deployment_running() {
  local running
  running=$(gh api "repos/$REPO/actions/runs?per_page=50" \
    --jq '[.workflow_runs[]|select((.path|test("cd.yml|production-release.yml")) and .status!="completed")]|length')
  [ "$running" = 0 ] || die "a deployment is in progress; wait for it to finish"
}

stop() {
  local g a rev revs
  no_deployment_running
  # First, so that a merge to main cannot start anything again part-way through.
  gh workflow disable cd.yml -R "$REPO"
  gh workflow disable production-release.yml -R "$REPO"
  for e in $ENVS; do
    g="veervrat-$e"
    for a in api web; do
      revs=$(azs containerapp revision list -n "$g-$a" -g "$g" --query "[?properties.active].name" -o tsv)
      for rev in $revs; do
        say "stopping $rev"; azs containerapp revision deactivate -n "$g-$a" -g "$g" --revision "$rev" -o none
      done
      revs=$(azs containerapp revision list -n "$g-$a" -g "$g" --query "[?properties.active].name" -o tsv)
      [ -z "$revs" ] || die "$g-$a is still running"
    done
  done
  mkdir -p "$ARCHIVE"; chmod 700 "$ARCHIVE"
  date -u +%s > "$ARCHIVE/stopped"
  say "Both apps are offline. Now take the final backup."
}

# Currently stopped is not enough: an app started and stopped again could have saved something
# after the backup. The log must also show our own stop, or an empty answer would look like a pass.
not_started_since_stop() {
  local g="veervrat-$1" stopped="$2" from since log
  from=$(iso $((stopped - 3600))); since=$(iso "$stopped")
  log=$(azs monitor activity-log list -g "$g" --start-time "$from" --max-events 1000 \
    --query "[].[eventTimestamp,operationName.value]" -o tsv)
  grep -qi 'containerApps/revisions/deactivate' <<< "$log" \
    || die "the $g activity log does not show the apps being stopped, so it cannot be relied on"
  if awk -v s="$since" 'substr($1,1,19) > substr(s,1,19)' <<< "$log" \
      | grep -iE 'containerApps/(revisions/(activate|restart)|write|start)'; then
    die "an app in $g was changed or started after the backup; run '$0 stop' and '$0 backup' again"
  fi
  say "$g: no app started since $since"
}
iso() { date -u -r "$1" +%Y-%m-%dT%H:%M:%SZ 2>/dev/null || date -u -d "@$1" +%Y-%m-%dT%H:%M:%SZ; }

backup() {
  docker info >/dev/null 2>&1 || die "Docker is not running; it is needed to test-restore the backups"
  for e in $ENVS; do [ -f "$KEYS/$e-backup-encryption-key" ] || die "no backup key for $e in $KEYS"; done
  mkdir -p "$ARCHIVE"; chmod 700 "$ARCHIVE"
  local start; start=$(date -u +%Y%m%dT%H%M%SZ)

  for e in $ENVS; do
    say "starting a fresh backup of $e"
    # Never pass --image here: it silently replaces the job's command and settings.
    local run status=Running i=0
    run=$(azs containerapp job start -n "veervrat-$e-backup" -g "veervrat-$e" --query name -o tsv)
    [ -n "$run" ] || die "the $e backup job did not start"
    while [ "$status" != Succeeded ]; do
      case "$status" in Failed|Stopped|Degraded) die "the $e backup job ended as $status";; esac
      i=$((i + 1)); [ "$i" -le 130 ] || die "the $e backup job is taking too long"
      sleep "$POLL"
      status=$(azs containerapp job execution show -n "veervrat-$e-backup" -g "veervrat-$e" \
        --job-execution-name "$run" --query properties.status -o tsv)
    done
  done

  for e in $ENVS; do
    local newest stamp
    newest=$(azs storage blob list --account-name "veervrat${e}backups" --container-name database-dumps \
      --auth-mode login --query "sort([].name)[-1]" -o tsv)
    [ -n "$newest" ] || die "no backup of $e found in Azure"
    stamp=$(basename "$newest" .dump.enc); stamp="${stamp##*-}"
    [[ ! "$stamp" < "$start" ]] || die "newest $e backup ($stamp) is older than this run ($start)"
    # Downloaded here, not with pull-backups.sh: that script uses whichever subscription is the
    # default on this computer, and deletes its own copies after 30 days.
    azs storage blob download --account-name "veervrat${e}backups" --container-name database-dumps \
      --name "$newest" --file "$ARCHIVE/$newest" --auth-mode login --no-progress -o none
    chmod 600 "$ARCHIVE/$newest"
    restore_test "$e" "$ARCHIVE/$newest"
  done
  say "Both backups restored. They are in $ARCHIVE."
  say "Copy that folder somewhere other than this computer, and keep the keys in Bitwarden."
}

restore_test() {
  local e="$1" file="$2" c="veervrat-restore-$1-$$" i=0 ready=0 tables users
  say "test-restoring $e"
  docker run -d --rm --name "$c" -e POSTGRES_PASSWORD=local postgres:18 >/dev/null
  trap 'docker stop "'"$c"'" >/dev/null 2>&1 || true' EXIT
  # Two passes in a row: the image restarts Postgres once while it initialises.
  while [ "$ready" -lt 2 ]; do
    i=$((i + 1)); [ "$i" -le 60 ] || die "the local test database did not start"
    if docker exec "$c" pg_isready -h 127.0.0.1 -U postgres >/dev/null 2>&1; then ready=$((ready + 1)); else ready=0; fi
    sleep 1
  done
  openssl enc -d -aes-256-cbc -pbkdf2 -iter 600000 -in "$file" -pass "file:$KEYS/$e-backup-encryption-key" \
    | docker exec -i "$c" pg_restore -U postgres -d postgres --no-owner --no-privileges --exit-on-error
  tables=$(docker exec "$c" psql -U postgres -Atc "select count(*) from information_schema.tables where table_schema='public'")
  users=$(docker exec "$c" psql -U postgres -Atc "select count(*) from users")
  [ "$tables" -gt 0 ] || die "$e restored with no tables"
  say "$e restored: $tables tables, $users users"
  docker stop "$c" >/dev/null; trap - EXIT
  printf '%s %s tables=%s users=%s\n' "$(date -u +%s)" "$(basename "$file")" "$tables" "$users" > "$ARCHIVE/$e.verified"
}

delete() {
  local at file age stopped a revs
  [ -f "$ARCHIVE/stopped" ] || die "the apps have not been stopped; run '$0 stop' first"
  stopped=$(cat "$ARCHIVE/stopped")
  for e in $ENVS; do
    [ -f "$ARCHIVE/$e.verified" ] || die "no verified backup of $e; run '$0 backup' first"
    read -r at file _ < "$ARCHIVE/$e.verified"
    age=$(( $(date -u +%s) - at ))
    [ "$age" -lt 604800 ] || die "the verified $e backup is over 7 days old; run '$0 backup' again"
    [ "$at" -gt "$stopped" ] || die "the $e backup was taken before the apps stopped; run '$0 backup' again"
    [ -s "$ARCHIVE/$file" ] || die "the verified $e backup file is missing"
    say "$e backup: $(cat "$ARCHIVE/$e.verified")"
  done
  # Checked for both environments before anything is deleted in either.
  for e in $ENVS; do
    for a in api web; do
      revs=$(azs containerapp revision list -n "veervrat-$e-$a" -g "veervrat-$e" --query "[?properties.active].name" -o tsv)
      [ -z "$revs" ] || die "veervrat-$e-$a is running again; run '$0 stop' and '$0 backup' again"
    done
    not_started_since_stop "$e" "$stopped"
  done
  no_deployment_running

  say "This permanently deletes both Postgres servers and both Redis instances, plus the nightly jobs."
  confirm "delete uat and prod"

  for e in $ENVS; do
    local g="veervrat-$e" j have
    # Skip what is already gone, so an interrupted run can simply be repeated.
    have=$(azs resource list -g "$g" --query "[].name" -o tsv)
    grep -qx "$g-kv" <<< "$have" || die "could not list the resources in $g"
    for j in backup cleanup-expired; do
      grep -qx "$g-$j" <<< "$have" || continue
      say "deleting job $g-$j"; azs containerapp job delete -n "$g-$j" -g "$g" --yes -o none
    done
    if grep -qx "$g-redis" <<< "$have"; then
      say "deleting $g-redis"; azs redisenterprise delete --cluster-name "$g-redis" -g "$g" --yes
    fi
    if grep -qx "$g-psql" <<< "$have"; then
      say "deleting $g-psql"; azs postgres flexible-server delete -n "$g-psql" -g "$g" --yes
    fi
  done
  verify
}

registry() {
  [ -f "$ARCHIVE/uat.verified" ] || die "run the backup and delete steps first"
  say "This permanently deletes the image registry veervratacr and every image in it."
  confirm "delete registry"
  azs acr delete -n veervratacr -g veervrat-shared --yes
}

verify() {
  local bad=0 list revs
  for e in $ENVS; do
    list=$(azs resource list -g "veervrat-$e" --query "[].name" -o tsv)
    # Control: these must be listed, otherwise an empty answer would look like success.
    for keep in "veervrat-$e-kv" "veervrat${e}backups" "veervrat-$e-cae"; do
      grep -qx "$keep" <<< "$list" || { say "UNEXPECTED: $keep is missing"; bad=1; }
    done
    for gone in "veervrat-$e-psql" "veervrat-$e-redis" "veervrat-$e-backup" "veervrat-$e-cleanup-expired"; do
      if grep -qx "$gone" <<< "$list"; then say "STILL THERE: $gone"; bad=1; else say "gone: $gone"; fi
    done
    for a in api web; do
      revs=$(azs containerapp revision list -n "veervrat-$e-$a" -g "veervrat-$e" --query "[?properties.active].name" -o tsv)
      if [ -n "$revs" ]; then say "STILL RUNNING: veervrat-$e-$a"; bad=1; else say "stopped: veervrat-$e-$a"; fi
    done
  done
  [ "$bad" = 0 ] || die "something is not as expected; see the lines above"
  say "All as expected. Check Cost analysis in two days to confirm the spend has dropped."
}

case "${1:-}" in
  check|stop|backup|delete|registry|verify) "$1" ;;
  *) sed -n '2,16p' "$0"; exit 1 ;;
esac
