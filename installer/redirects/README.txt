Old picture addresses (2026-12-09)
==================================
The blog's pictures moved from images/ and enclosures/ to assets/images/ and assets/enclosures/. Blog Updates changes the
addresses saved in the blog, but other sites, search engines (Google Images) and old emails still use the old ones. Add one
of these to your web server so the old addresses send visitors (with a permanent 301 redirect) to the new ones.

Add the redirect when you upload the new files, before you press the button in Blog Updates: until the update has run,
the blog's own pages still use the old addresses, and the pictures move when the files are uploaded.

If the blog is in a folder of the site (eg. https://www.example.com/blog/), use the lines for a blog in a folder.

IIS (Windows): web.config.txt (the same rule for a blog in the root or in a folder). Needs the IIS URL Rewrite module (https://www.iis.net/downloads/microsoft/url-rewrite).
Apache: apache.txt (in the site's configuration, or .htaccess in the blog's folder).
nginx: nginx.txt (in the site's server block).
