<!--- description: The new file manager (Tools, Files) replaces the old one from BlogCFC, which is removed: any signed-in user could upload, download and delete any file with it. Visitor locations: the IP address table gets columns for the country, region and city, and holds IPv6 addresses. Statistics: charts of visits, reads, sources, posts, countries and engagement, from a daily summary of the visitor log that is kept after the log lets old visits go. Documents: files for readers to download, in folders, open to everyone, to members or to some groups, with versions and a download log. Access from work accounts (Microsoft and Windows groups) is checked again after 8 hours. --->
<!--- RELEASE: rename this file to the version number (eg. 5.3.cfm) when the version is set. The updater only runs files named
	by a version number, so this one doesn't run until then (2026-12-16). Fold it into the release's own update file if there
	is one by then. --->
<cfscript>
	// The visitor locations columns, the longer IpAddress column and the removal of the old BlogCFC file manager are the database
	// step installer/updates/steps/20261216-1-visitor-locations.cfm now (2026-12-18), which every blog runs on its next start or
	// reinit. Nothing more is needed for them here.

	// Statistics (2026-12-17): the StatDaily table (the visitor log's daily summary) is made the first time it's needed
	// (models/services/Statistics.cfc ensureTable), and filled from what the log still has. Nothing to do here.

	// Documents (2026-12-17): the tables DocumentFolder, Document, DocumentVersion and DocumentDownload are made the first time they're
	// needed, and so is the Manage Documents capability, given to Administrators (models/services/Documents.cfc). Nothing to do here.
</cfscript>
