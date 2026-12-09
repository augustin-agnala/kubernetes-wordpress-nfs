# PHP-FPM 8.3 sur Alpine avec les fichiers WordPress.
# WordPress est copié dans l'image puis recopié au premier démarrage sur le volume
# partagé (NFS), que le conteneur Apache monte en lecture seule.
FROM alpine:3.20

ARG WORDPRESS_VERSION=6.6.2

RUN apk add --no-cache \
        php83 php83-fpm php83-mysqli php83-openssl php83-curl php83-zlib php83-xml \
        php83-phar php83-intl php83-dom php83-xmlreader php83-ctype php83-session \
        php83-mbstring php83-gd php83-zip php83-tokenizer php83-iconv php83-fileinfo \
        curl \
    && curl -fsSL -o /tmp/wp.tar.gz "https://wordpress.org/wordpress-${WORDPRESS_VERSION}.tar.gz" \
    && curl -fsSL -o /tmp/wp.tar.gz.sha1 "https://wordpress.org/wordpress-${WORDPRESS_VERSION}.tar.gz.sha1" \
    && echo "$(cat /tmp/wp.tar.gz.sha1)  /tmp/wp.tar.gz" | sha1sum -c - \
    && mkdir -p /usr/src/wordpress /var/www/html \
    && tar -xzf /tmp/wp.tar.gz -C /usr/src/wordpress --strip-components=1 \
    && rm -f /tmp/wp.tar.gz /tmp/wp.tar.gz.sha1 \
    && chown -R nobody:nobody /usr/src/wordpress /var/www/html

COPY www.conf /etc/php83/php-fpm.d/www.conf
COPY docker-entrypoint.sh /usr/local/bin/docker-entrypoint.sh
RUN chmod 0755 /usr/local/bin/docker-entrypoint.sh

WORKDIR /var/www/html
VOLUME ["/var/www/html"]
EXPOSE 9000

ENTRYPOINT ["docker-entrypoint.sh"]
CMD ["php-fpm83", "-F"]
