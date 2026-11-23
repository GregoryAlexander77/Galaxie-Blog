component output="false" hint="The models folder holds Galaxie's components. The blog creates them itself; none of them is ever requested from the web, so every request here gets a 404 (2026-11-22). What the browser calls is in api/." {
	this.name = "galaxieModelsFolder";
	this.sessionManagement = false;
	this.clientManagement = false;
	public boolean function onRequestStart(required string targetPage) output="false" {
		cfheader(statuscode="404");
		cfcontent(reset="true");
		abort;
	}
}
