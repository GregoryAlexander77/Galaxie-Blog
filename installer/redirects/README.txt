Old picture addresses (2026-12-09)
==================================
The blog's pictures moved from images/ and enclosures/ to assets/images/ and assets/enclosures/. Blog Updates changes the
addresses saved in the blog, but other sites, search engines (Google Images) and old emails still use the old ones. Add one
of these to your web server so the old addresses send visitors (with a permanent 301 redirect) to the new ones.

Add the redirect right after Blog Updates has moved the pictures. (Before that, the old addresses still work.)

If the blog is in a folder of the site (eg. https://www.example.com/blog/), use the lines for a blog in a folder.

IIS (Windows): web.config.txt (the same rule for a blog in the root or in a folder). Needs the IIS URL Rewrite module (https://www.iis.net/downloads/microsoft/url-rewrite).
Apache: apache.txt (in the site's configuration, or .htaccess in the blog's folder).
nginx: nginx.txt (in the site's server block).
