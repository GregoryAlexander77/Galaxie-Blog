/*
	This folder holds the galaxie commands for CommandBox. They run in CommandBox, never in the blog, so the blog answers
	"not found" for anything in here.
*/
component output="false" {

	this.name = "galaxieCommandBoxFolder";
	this.sessionManagement = false;

	public boolean function onRequestStart(required string targetPage) output="true" {
		cfheader(statuscode="404");
		cfcontent(reset="true", type="text/plain");
		writeOutput("Not found");
		abort;
	}

}
