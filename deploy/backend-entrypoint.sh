#!/bin/sh
set -eu

SUPABASE_DB_PASSWORD="$(cat /run/secrets/supabase_db_password)"
MAIL_PASSWORD="$(cat /run/secrets/mail_password)"
export SUPABASE_DB_PASSWORD MAIL_PASSWORD

exec java -jar /app/app.jar
