<!--- The example plugin's settings page (2026-11-23). Galaxie shows it in a window from the Plugins window. It finds:
	plugin      this plugin's PluginContext (getSetting, setSetting...)
	csrfToken   the window's token, sent with every call
and saves through api/Plugins.cfc pluginAction, which calls Plugin.cfc adminAction. --->
<cfset exRecent = deserializeJSON(plugin.getSetting("recent", "[]"))>
<cfoutput>
<table class="k-content adminBlocks" width="100%" cellpadding="5" cellspacing="0" border="0" style="table-layout: fixed">
	<colgroup><col style="width: 25%"><col></colgroup>
	<tr><td colspan="2" class="k-content">
		<h4 class="adminBlockHeading">Example plugin</h4>
		It has counted #val(plugin.getSetting("count", "0"))# events since it was turned on or reset.
	</td></tr>
	<tr><td colspan="2" class="k-alt">
		<h4 class="adminBlockHeading">The last events</h4>
		<cfif arrayLen(exRecent)>
			<cfloop array="#exRecent#" index="exEvent">#encodeForHtml(exEvent.name)# <span class="k-form-hint">#encodeForHtml(exEvent.occurred)#</span><br></cfloop>
		<cfelse>
			None yet.
		</cfif>
	</td></tr>
	<tr>
		<td class="k-content" align="right"><label for="exGreeting">Greeting:</label></td>
		<td class="k-content"><input type="text" id="exGreeting" class="k-textbox" style="width: 95%" maxlength="200" value="#encodeForHtmlAttribute(plugin.getSetting("greeting"))#"></td>
	</tr>
	<tr>
		<td class="k-content"></td>
		<td class="k-content">
			<button type="button" class="k-button k-primary normalFontWeight" id="exSave" title="Save the greeting">Save</button>
			<button type="button" class="k-button normalFontWeight" id="exReset" title="Start counting again from zero">Reset the count</button>
		</td>
	</tr>
</table>
</cfoutput>
<script>
(function () {
	function send(action, data) {
		jQuery.post("<cfoutput>#application.baseUrl#</cfoutput>/api/Plugins.cfc?method=pluginAction", {
			csrfToken: "<cfoutput>#csrfToken#</cfoutput>", name: "example", action: action, data: JSON.stringify(data || {})
		}, function (r) {
			if (typeof r === "string") { try { r = JSON.parse(r); } catch (e) { r = {}; } }
			if (r.success) { galaxieNotify("Example plugin", r.message || "Done.", "info"); } else { alert2("Example plugin", r.message || "Please try again."); }
		});
	}
	$("#exSave").on("click", function () { send("save", { greeting: $("#exGreeting").val() }); });
	$("#exReset").on("click", function () { send("reset"); });
})();
</script>
