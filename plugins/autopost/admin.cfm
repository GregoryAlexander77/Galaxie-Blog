<!--- Auto-post to social media: the plugin's own Settings page (window 135, opened from the Plugins window). 2026-12-12 (owner): the
settings moved to Integrations (window 133), above Webhooks, as "Post to social media" (settings.cfm). Here, someone who may open
Integrations (EditServerSetting) gets a pointer and a button to it. Someone who may manage plugins but not open Integrations (a role
with only Manage plugins) gets the same settings here, in a table of their own, so they don't lose them. --->
<cfset apCanOpenIntegrations = structKeyExists(session, "capabilityList") and listFindNoCase(session.capabilityList, "EditServerSetting")>
<cfif apCanOpenIntegrations>
	<cfset apClass = HtmlUtilsObj.getKendoClass('')>
	<cfoutput>
	<table class="k-content adminBlocks" width="100%" cellpadding="5" cellspacing="0" border="0" style="table-layout: fixed">
		<tr><td class="#apClass#">
			<h4 class="adminBlockHeading">Auto-post to social media</h4>
			<p>Its settings are in <strong>Integrations</strong> now, under <strong>Post to social media</strong>, beside webhooks and the API:
			a card for each network, with its keys, an On switch and Test connection.</p>
			<button type="button" class="k-button k-primary normalFontWeight" id="apOpenIntegrations" title="Open Integrations"><i class="fontAwesomeIcon fas fa-plug" style="margin-right: 6px"></i>Open Integrations</button>
		</td></tr>
	</table>
	</cfoutput>
	<script>
	$("#apOpenIntegrations").on("click", function () {
		var win = $(this).closest(".k-window-content").data("kendoWindow");
		if (win) { win.close(); }
		createAdminInterfaceWindow(133, "autopost");
	});
	</script>
<cfelse>
	<table class="k-content adminBlocks" width="100%" cellpadding="5" cellspacing="0" border="0" style="table-layout: fixed">
		<colgroup><col style="width: 20%"><col></colgroup>
		<cfinclude template="settings.cfm">
	</table>
</cfif>
