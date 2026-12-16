<!--- description: The new file manager (Tools, Files) replaces the old one from BlogCFC, which is removed: any signed-in user could upload, download and delete any file with it. --->
<!--- RELEASE: rename this file to the version number (eg. 5.3.cfm) when the version is set. The updater only runs files named
	by a version number, so this one doesn't run until then (2026-12-16). Fold it into the release's own update file if there
	is one by then. --->
<cfscript>
	// The old BlogCFC file manager (admin/filemanager.cfm, 2026-12-16): it checked only that someone was signed in, didn't check
	// download paths for .., and deleted by a plain link with no CSRF token. Files (window 137) replaces it. The FileLog table
	// is made the first time Files writes to it (models/services/FileManager.cfc ensureTable).
	removeFiles(["admin/filemanager.cfm"]);
</cfscript>
