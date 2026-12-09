# Apache 2.4 en frontal : fichiers statiques depuis le volume partagé,
# scripts PHP transmis à PHP-FPM en FastCGI.
FROM alpine:3.20

RUN apk add --no-cache apache2 apache2-proxy curl \
    && mkdir -p /run/apache2 /var/www/html \
    && sed -i \
        -e 's/^#\(LoadModule rewrite_module\)/\1/' \
        -e 's/^#\(LoadModule proxy_module\)/\1/' \
        -e 's/^#\(LoadModule proxy_fcgi_module\)/\1/' \
        -e 's|^ErrorLog .*|ErrorLog /dev/stderr|' \
        -e 's|^\(\s*CustomLog\) .* combined|\1 /dev/stdout combined|' \
        /etc/apache2/httpd.conf \
    && echo "IncludeOptional /etc/apache2/conf.d/wordpress.conf" >> /etc/apache2/httpd.conf

COPY wordpress.conf /etc/apache2/conf.d/wordpress.conf
RUN echo ok > /etc/apache2/healthz.txt

# Valeurs par défaut, remplacées par l'environnement (compose ou Kubernetes)
ENV PHP_FPM_HOST=phpfpm \
    PHP_FPM_PORT=9000

EXPOSE 80
HEALTHCHECK --interval=30s --timeout=3s CMD curl -fsS -o /dev/null http://127.0.0.1/healthz || exit 1

CMD ["httpd", "-D", "FOREGROUND"]
