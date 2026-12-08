#!/bin/bash
set -u
S="$(cd "$(dirname "$0")" && pwd)"
PSQL="runuser -u postgres -- psql -h $S/sock -p 5433 -U postgres -v ON_ERROR_STOP=1 -q"
runuser -u postgres -- psql -h $S/sock -p 5433 -U postgres -d postgres -q -c "drop database if exists madrasa_test;" -c "create database madrasa_test;"
DB="runuser -u postgres -- psql -h $S/sock -p 5433 -U postgres -d madrasa_test -q"
M=$S/../migrations; for f in supabase_stub.sql 001_enums_and_tables.sql 002_functions_and_triggers.sql 003_rls_and_grants.sql 004_views_storage_seed.sql 005_cron.sql helpers.sql; do
  $DB -v ON_ERROR_STOP=1 -f $( [ -f $S/$f ] && echo $S/$f || echo $M/$f ) >/dev/null 2>$S/err_$f.log || { echo "MIGRATION FAILED: $f"; head -3 $S/err_$f.log; exit 1; }
done
echo "migrations ok"
$DB -f $S/test_flow.sql 2>&1 | sed -n 's/^psql:[^:]*:[0-9]*: NOTICE:  //p; /ERROR/p'
