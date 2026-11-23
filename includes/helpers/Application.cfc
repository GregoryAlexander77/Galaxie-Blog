component output="false" hint="includes/helpers holds the pages the blog includes itself (the page cache, the URL parsing, the page functions). None of them is ever requested directly, so every request here gets a 404 (2026-11-22; they were in /tags and /common/function)." {
	this.name = "galaxieIncludesHelpersFolder";
	this.sessionManagement = false;
	this.clientManagement = false;
	public boolean function onRequestStart(required string targetPage) output="false" {
		cfheader(statuscode="404");
		cfcontent(reset="true");
		abort;
	}
}
