component output="false" hint="The config folder holds galaxie.ini.cfm, the blog's own settings (the datasource, the database type, the keys for saved secrets). Nothing in it is ever requested directly (2026-11-22)." {
	this.name = "galaxieConfigFolder";
	this.sessionManagement = false;
	this.clientManagement = false;
	public boolean function onRequestStart(required string targetPage) output="false" {
		cfheader(statuscode="404");
		cfcontent(reset="true");
		abort;
	}
}
