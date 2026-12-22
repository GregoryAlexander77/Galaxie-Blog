<cfprocessingdirective pageencoding="utf-8">
<cfsetting showdebugoutput="false" requesttimeout="600">
<!---
The Sites window's check (multi-site management step 5, 2026-12-22). Called every 5 minutes by the blog's cfschedule task
(SitesWatch.cfc ensureTask, named galaxieSitesWatch<blogId>), only made while the Sites window has a site on its list. Checks each
site's home page and status address, and emails the blog's address when a site goes down or comes back. Calling it at other times
does no harm: nothing runs unless sitesPage=yes is in config/galaxie.ini.cfm, a run less than a minute after the last is skipped,
and it only asks the sites on the list.
--->
<cfscript>
	sitesWatchRan = { "ran": false, "checked": 0, "down": 0 };
	if (structKeyExists(application, "modelsComponentPath")) {
		sitesWatchObj = createObject("component", application.modelsComponentPath & ".services.SitesWatch").init();
		if (sitesWatchObj.enabled()) {
			sitesWatchRan = sitesWatchObj.checkAll(false);
		}
	}
	cfcontent(reset="true", type="text/plain");
</cfscript><cfoutput>sites checked: #sitesWatchRan.checked#, down: #sitesWatchRan.down#</cfoutput>
