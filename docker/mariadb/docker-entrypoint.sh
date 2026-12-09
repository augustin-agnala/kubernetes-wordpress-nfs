#!/bin/sh
# Initialise la base au premier démarrage (répertoire de données vide), puis lance mariadbd.
# Variables attendues : MYSQL_ROOT_PASSWORD, MYSQL_DATABASE, MYSQL_USER, MYSQL_PASSWORD.
set -eu

log() { echo "[entrypoint] $*"; }

: "${MYSQL_ROOT_PASSWORD:?variable obligatoire}"
: "${MYSQL_DATABASE:?variable obligatoire}"
: "${MYSQL_USER:?variable obligatoire}"
: "${MYSQL_PASSWORD:?variable obligatoire}"

# Échappe les apostrophes pour les littéraux SQL
sql_escape() { printf '%s' "$1" | sed "s/'/''/g"; }

DATADIR=/var/lib/mysql
chown mysql:mysql "$DATADIR"

if [ ! -d "$DATADIR/mysql" ]; then
    log "répertoire de données vide : initialisation"
    mariadb-install-db --user=mysql --datadir="$DATADIR" --skip-test-db >/dev/null

    root_pw=$(sql_escape "$MYSQL_ROOT_PASSWORD")
    app_pw=$(sql_escape "$MYSQL_PASSWORD")
    mariadbd --user=mysql --bootstrap --skip-networking <<EOSQL
USE mysql;
FLUSH PRIVILEGES;
DELETE FROM mysql.user WHERE User='';
ALTER USER 'root'@'localhost' IDENTIFIED BY '${root_pw}';
CREATE DATABASE IF NOT EXISTS \`${MYSQL_DATABASE}\` CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
CREATE USER IF NOT EXISTS '${MYSQL_USER}'@'%' IDENTIFIED BY '${app_pw}';
GRANT ALL PRIVILEGES ON \`${MYSQL_DATABASE}\`.* TO '${MYSQL_USER}'@'%';
FLUSH PRIVILEGES;
EOSQL
    log "base ${MYSQL_DATABASE} et utilisateur ${MYSQL_USER} créés"
else
    log "données existantes : démarrage normal"
fi

exec "$@"
