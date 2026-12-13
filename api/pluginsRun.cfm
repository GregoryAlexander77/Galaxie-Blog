<cfprocessingdirective pageencoding="utf-8">
<cfsetting showdebugoutput="false" requesttimeout="120">
<!---
Plugins' recurring work (2026-12-13, ActivityPub plan Stage 0). Called every minute by the blog's recurring task galaxiePlugins<blogId>
(Plugins.cfc ensureTickTask, made the first time a plugin asks for it with plugin.every). Calls each plugin function that is due
(Plugins.cfc runTicks). Calling it at other times does no harm: it only runs what is due, and each one at most once at a time.
--->
<cfif structKeyExists(application, "blog") and structKeyExists(application.blog, "plugins")>
	<cfscript>
		try {
			application.blog.ensureListeners();
		} catch (any loadError) {}
		pluginsRan = application.blog.plugins.runTicks();
		cfcontent(reset="true", type="text/plain");
	</cfscript><cfoutput>plugin tasks run: #pluginsRan#</cfoutput>
</cfif>
