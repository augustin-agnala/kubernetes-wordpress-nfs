# MariaDB construite à partir d'Alpine (sujet du TP : pas d'image MariaDB officielle).
FROM alpine:3.20

RUN apk add --no-cache mariadb mariadb-client tzdata \
    && mkdir -p /run/mysqld /var/lib/mysql \
    && chown -R mysql:mysql /run/mysqld

COPY server.cnf /etc/my.cnf.d/zz-server.cnf
COPY docker-entrypoint.sh /usr/local/bin/docker-entrypoint.sh
RUN chmod 0755 /usr/local/bin/docker-entrypoint.sh

# Le volume est souvent un export NFS : l'entrypoint démarre en root pour
# initialiser le répertoire, puis mysqld bascule sur l'utilisateur mysql.
VOLUME ["/var/lib/mysql"]
EXPOSE 3306

HEALTHCHECK --interval=10s --timeout=5s --start-period=30s --retries=5 \
    CMD mariadb-admin ping -h 127.0.0.1 --silent || exit 1

ENTRYPOINT ["docker-entrypoint.sh"]
CMD ["mariadbd", "--user=mysql"]
