component output="false" hint="Galaxie's components moved to models/ and api/ (2026-11-22). A blog that was updated by uploading the new files still has the old copies here until the database update removes them; this keeps them from being requested in the meantime." {
	this.name = "galaxieOldComponentsFolder";
	this.sessionManagement = false;
	this.clientManagement = false;
	public boolean function onRequestStart(required string targetPage) output="false" {
		cfheader(statuscode="404");
		cfcontent(reset="true");
		abort;
	}
}
