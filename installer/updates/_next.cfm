<!--- description: The new file manager (Tools, Files) replaces the old one from BlogCFC, which is removed: any signed-in user could upload, download and delete any file with it. Visitor locations: the IP address table gets columns for the country, region and city, and holds IPv6 addresses. Statistics: charts of visits, reads, sources, posts, countries and engagement, from a daily summary of the visitor log that is kept after the log lets old visits go. Documents: files for readers to download, in folders, open to everyone, to members or to some groups, with versions and a download log. Access from work accounts (Microsoft and Windows groups) is checked again after 8 hours. --->
<!--- RELEASE: rename this file to the version number (eg. 5.3.cfm) when the version is set. The updater only runs files named
	by a version number, so this one doesn't run until then (2026-12-16). Fold it into the release's own update file if there
	is one by then. --->
<cfscript>
	// The old BlogCFC file manager (admin/filemanager.cfm, 2026-12-16): it checked only that someone was signed in, didn't check
	// download paths for .., and deleted by a plain link with no CSRF token. Files (window 137) replaces it. The FileLog table
	// is made the first time Files writes to it (models/services/FileManager.cfc ensureTable).
	removeFiles(["admin/filemanager.cfm"]);

	// Visitor locations (2026-12-16, the plugin plugins/geolocation): where each IP address is, filled in when the plugin is on.
	// ORM adds these when the blog restarts with the new IpAddress.cfc; this makes the update certain.
	ensureColumns("IpAddress", [
		{ name: "CountryCode", length: 2 },
		{ name: "Country", length: 80 },
		{ name: "Region", length: 100 },
		{ name: "City", length: 100 },
		{ name: "Latitude", length: 20 },
		{ name: "Longitude", length: 20 },
		{ name: "GeoSource", length: 40 }
	]);
	// IPv6 addresses are up to 45 characters; the column was 25, so long ones couldn't be logged. SQL Server has to drop the index
	// on the column to change it; ensureLogIndexes() makes it again.
	widenColumn("IpAddress", "IpAddress", 45, "IX_IpAddress_IpAddress");
	ensureLogIndexes();

	// Statistics (2026-12-17): the StatDaily table (the visitor log's daily summary) is made the first time it's needed
	// (models/services/Statistics.cfc ensureTable), and filled from what the log still has. Nothing to do here.

	// Documents (2026-12-17): the tables DocumentFolder, Document, DocumentVersion and DocumentDownload are made the first time they're
	// needed, and so is the Manage Documents capability, given to Administrators (models/services/Documents.cfc). Nothing to do here.
</cfscript>
