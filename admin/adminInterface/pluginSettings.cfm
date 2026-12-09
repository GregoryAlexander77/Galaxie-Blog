<!--- A plugin's own settings page (window 135, 2026-11-23): plugins/<name>/admin.cfm, opened from the Plugins window (134).
optArgs = the plugin's folder name. The plugin's page finds its PluginContext as the variable "plugin" (models/services/PluginContext.cfc),
and the window's token as csrfToken. Only for someone who may turn plugins on and off, and only while the plugin is on. --->
<cfscript>
	psName = toString(URL.optArgs ?: "");
	psPlugins = application.blog.plugins;
</cfscript>
<cfif not psPlugins.isPluginName(psName) or not psPlugins.canManage()>
	<p>Only the blog's owner can open a plugin's settings, unless the owner lets administrators do it.</p>
<cfelseif not isObject(psPlugins.getLoaded(psName)) or not psPlugins.hasAdminPage(psName)>
	<p>This plugin isn't on, or it has no settings page. See the Plugins window.</p>
<cfelse>
	<cfset plugin = psPlugins.getContext(psName)>
	<cftry>
		<cfinclude template="../../plugins/#psName#/admin.cfm">
		<cfcatch type="any">
			<cflog file="galaxiePlugins" type="error" text="#psName# settings page: #cfcatch.message#">
			<p>The plugin's settings page has a problem: <cfoutput>#encodeForHtml(cfcatch.message)#</cfoutput></p>
		</cfcatch>
	</cftry>
</cfif>
