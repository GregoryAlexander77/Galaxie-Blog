<!--- A plugin's own settings page (window 135, 2026-11-23): plugins/<name>/admin.cfm, opened from the Plugins window (134).
optArgs = the plugin's folder name. The plugin's page finds its PluginContext as the variable "plugin" (models/services/PluginContext.cfc),
and the window's token as csrfToken. Only for someone who may turn plugins on and off, and (2026-12-13) locked while the plugin is off. --->
<cfscript>
	psName = toString(URL.optArgs ?: "");
	psPlugins = application.blog.plugins;
</cfscript>
<cfif not psPlugins.isPluginName(psName) or not psPlugins.canManage()>
	<p>Only the blog's owner can open a plugin's settings, unless the owner lets administrators do it.</p>
<cfelseif not psPlugins.hasAdminPage(psName)>
	<p>This plugin has no settings page. See the Plugins window.</p>
<cfelse>
	<!--- 2026-12-13 (owner): while the plugin is off, its page shows locked (pluginOffLock.cfm), under a notice with a Turn on button. --->
	<cfset psOn = isObject(psPlugins.getLoaded(psName))>
	<cfset psTitle = psPlugins.getPluginTitle(psName)>
	<cfset plugin = psOn ? psPlugins.getContext(psName) : psPlugins.getSettingsContext(psName)>
	<cfif not psOn>
		<cfoutput>
		<div class="k-content plOffNotice" style="padding: 12px; margin-bottom: 12px">
			<strong>#encodeForHtml(psTitle)# is off.</strong> Its settings are below, but they can't be changed until it is turned on.
			<div class="plOffButtons">
				<button type="button" class="k-button k-primary normalFontWeight" id="psTurnOn" title="Turn this plugin on"><i class="fontAwesomeIcon fas fa-power-off"></i>Turn on #encodeForHtml(psTitle)#</button>
			</div>
		</div>
		</cfoutput>
	</cfif>
	<div id="psSettings">
	<cfif isObject(plugin)>
		<cftry>
			<cfinclude template="../../plugins/#psName#/admin.cfm">
			<cfcatch type="any">
				<cflog file="galaxiePlugins" type="error" text="#(request.galaxieLogSite ?: '')##psName# settings page: #cfcatch.message#">
				<p>The plugin's settings page has a problem: <cfoutput>#encodeForHtml(cfcatch.message)#</cfoutput></p>
			</cfcatch>
		</cftry>
	<cfelse>
		<p>This plugin can't be turned on. See the Plugins window.</p>
	</cfif>
	</div>
	<cfif not psOn>
		<cfinclude template="pluginOffLock.cfm">
		<cfoutput>
		<script>
		(function () {
			var name = #serializeJson(psName)#, title = #serializeJson(psTitle)#;
			galaxiePluginOffLock($("##psSettings"), title);
			$("##psTurnOn").on("click", function () {
				var btn = $(this);
				btn.prop("disabled", true);
				jQuery.ajax({
					type: "post", url: "#application.baseUrl#/api/Plugins.cfc?method=enablePlugin", dataType: "json", data: { csrfToken: "#csrfToken#", name: name },
					success: function (r) {
						if (typeof r === "string") { try { r = JSON.parse(r); } catch (e) { r = {}; } }
						btn.prop("disabled", false);
						if (!r || !r.success) { alert2("Not turned on", (r && r.message) || "Please try again."); return; }
						galaxieNotify("Turned on", title + " is on.", "info");
						var win = btn.closest(".k-window-content").data("kendoWindow");
						if (win) { win.close(); }
						createAdminInterfaceWindow(135, name, title);
					},
					error: function (jqXHR) { btn.prop("disabled", false); if (jqXHR.status === 403) { createLoginWindow(); } else { alert2("Not turned on", "The server could not be reached."); } }
				});
			});
		})();
		</script>
		</cfoutput>
	</cfif>
</cfif>
