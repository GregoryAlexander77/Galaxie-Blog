<!--- description: Visitor locations: the IP address table gets columns for the country, region and city, and holds IPv6 addresses (45 characters). The old BlogCFC file manager is removed. --->
<!--- 2026-12-16, first shipped as galaxie-20261216-combined-*.sql, run by hand; a step since 2026-12-18. Safe to run again. --->
<cfscript>
	// Visitor locations (the plugin plugins/geolocation): where each IP address is, filled in when the plugin is on.
	// ORM adds these when the blog restarts with the new IpAddress.cfc; this makes it certain.
	ensureColumns("IpAddress", [
		{ name: "CountryCode", length: 2 },
		{ name: "Country", length: 80 },
		{ name: "Region", length: 100 },
		{ name: "City", length: 100 },
		{ name: "Latitude", length: 20 },
		{ name: "Longitude", length: 20 },
		{ name: "GeoSource", length: 40 }
	]);
	// IPv6 addresses are up to 45 characters; the column was 25. SQL Server has to drop the index on the column to change it;
	// ensureLogIndexes() makes it again.
	widenColumn("IpAddress", "IpAddress", 45, "IX_IpAddress_IpAddress");
	ensureLogIndexes();

	// The old BlogCFC file manager (admin/filemanager.cfm): it checked only that someone was signed in, didn't check download
	// paths for .., and deleted by a plain link with no CSRF token. Files (window 137) replaces it.
	removeFiles(["admin/filemanager.cfm"]);
</cfscript>
