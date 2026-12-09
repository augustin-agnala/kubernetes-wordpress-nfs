#!/bin/sh
# Copie WordPress sur le volume partagé s'il est vide, puis écrit wp-config.php
# à partir des variables d'environnement (DB_HOST, DB_NAME, DB_USER, DB_PASSWORD).
set -eu

log() { echo "[entrypoint] $*"; }
WEBROOT=/var/www/html

: "${DB_HOST:?variable obligatoire}"
: "${DB_NAME:?variable obligatoire}"
: "${DB_USER:?variable obligatoire}"
: "${DB_PASSWORD:?variable obligatoire}"

# Plusieurs réplicas peuvent démarrer en même temps sur le même volume :
# un verrou (mkdir est atomique, y compris sur NFS) évite deux copies concurrentes.
LOCK="$WEBROOT/.wp-install.lock"
until mkdir "$LOCK" 2>/dev/null; do
    log "copie en cours par un autre pod, attente"
    sleep 2
done
trap 'rmdir "$LOCK" 2>/dev/null || true' EXIT

if [ ! -f "$WEBROOT/wp-load.php" ]; then
    log "volume sans WordPress : copie depuis l'image"
    cp -a /usr/src/wordpress/. "$WEBROOT/"
    chown -R nobody:nobody "$WEBROOT"
fi

if [ ! -f "$WEBROOT/wp-config.php" ]; then
    log "écriture de wp-config.php"
    # Valeurs lues dans l'environnement par PHP : aucun secret écrit en clair dans le fichier
    {
        echo "<?php"
        echo "define('DB_NAME', getenv('DB_NAME'));"
        echo "define('DB_USER', getenv('DB_USER'));"
        echo "define('DB_PASSWORD', getenv('DB_PASSWORD'));"
        echo "define('DB_HOST', getenv('DB_HOST'));"
        echo "define('DB_CHARSET', 'utf8mb4');"
        echo "define('DB_COLLATE', '');"
        for key in AUTH_KEY SECURE_AUTH_KEY LOGGED_IN_KEY NONCE_KEY AUTH_SALT SECURE_AUTH_SALT LOGGED_IN_SALT NONCE_SALT; do
            salt=$(head -c 48 /dev/urandom | base64 | tr -d '\n/+=')
            echo "define('$key', '$salt');"
        done
        echo "\$table_prefix = 'wp_';"
        echo "define('WP_DEBUG', false);"
        echo "if (isset(\$_SERVER['HTTP_X_FORWARDED_PROTO']) && \$_SERVER['HTTP_X_FORWARDED_PROTO'] === 'https') { \$_SERVER['HTTPS'] = 'on'; }"
        echo "if (!defined('ABSPATH')) { define('ABSPATH', __DIR__ . '/'); }"
        echo "require_once ABSPATH . 'wp-settings.php';"
    } > "$WEBROOT/wp-config.php"
    chown nobody:nobody "$WEBROOT/wp-config.php"
    chmod 0640 "$WEBROOT/wp-config.php"
fi

rmdir "$LOCK"
trap - EXIT

exec "$@"
