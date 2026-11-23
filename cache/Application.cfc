component output="false" hint="The cache folder holds generated page fragments that the blog reads itself (includes/helpers/galaxieCache.cfm). They are never requested directly (2026-10-14)." {
	// 2026-11-21: converted from tags to script (no change in what it does).
	this.name = "galaxieCacheFolder";
	this.sessionManagement = false;
	this.clientManagement = false;
	public boolean function onRequestStart(required string targetPage) output="false" {
		cfheader(statuscode="404");
		cfcontent(reset="true");
		abort;
	}
}
