#!/bin/sh
# Faster pages from the Docker blog (2026-11-24): run once when the image is built (Dockerfile).
# 1. Tomcat compresses pages, styles, scripts, feeds and JSON (a 453 KB script goes out as about 130 KB).
# 2. Browsers keep pictures and fonts for 30 days, and styles and scripts for 1 day. Styles and scripts get 1 day
#    because their names don't change with a new Galaxie version: after an update, readers have the new ones by the
#    next day at the latest. Pages and everything Lucee answers (.cfm, .cfc, the API) aren't cached.
# Both steps check first, so running this again changes nothing.
CONF=/usr/local/tomcat/conf

if ! grep -q 'compression="on"' "$CONF/server.xml"; then
	sed -i 's|protocol="HTTP/1.1"|protocol="HTTP/1.1" compression="on" compressionMinSize="1024" compressibleMimeType="text/html,text/css,text/plain,text/xml,text/javascript,application/javascript,application/json,application/xml,application/rss+xml,application/atom+xml,image/svg+xml,font/ttf,application/x-font-ttf"|' "$CONF/server.xml"
fi

if ! grep -q 'ExpiresFilter' "$CONF/web.xml"; then
	sed -i 's|</web-app>|    <filter>\
        <filter-name>galaxieExpires</filter-name>\
        <filter-class>org.apache.catalina.filters.ExpiresFilter</filter-class>\
        <init-param><param-name>ExpiresByType image</param-name><param-value>access plus 30 days</param-value></init-param>\
        <init-param><param-name>ExpiresByType font</param-name><param-value>access plus 30 days</param-value></init-param>\
        <init-param><param-name>ExpiresByType application/font-woff</param-name><param-value>access plus 30 days</param-value></init-param>\
        <init-param><param-name>ExpiresByType application/x-font-ttf</param-name><param-value>access plus 30 days</param-value></init-param>\
        <init-param><param-name>ExpiresByType text/css</param-name><param-value>access plus 1 day</param-value></init-param>\
        <init-param><param-name>ExpiresByType application/javascript</param-name><param-value>access plus 1 day</param-value></init-param>\
        <init-param><param-name>ExpiresByType text/javascript</param-name><param-value>access plus 1 day</param-value></init-param>\
    </filter>\
    <filter-mapping>\
        <filter-name>galaxieExpires</filter-name>\
        <url-pattern>/common/libs/*</url-pattern>\
        <url-pattern>/common/js/*</url-pattern>\
        <url-pattern>/common/css/*</url-pattern>\
        <url-pattern>/common/fonts/*</url-pattern>\
        <url-pattern>/common/images/*</url-pattern>\
        <url-pattern>/images/*</url-pattern>\
        <url-pattern>/enclosures/*</url-pattern>\
        <dispatcher>REQUEST</dispatcher>\
    </filter-mapping>\
\
</web-app>|' "$CONF/web.xml"
fi
