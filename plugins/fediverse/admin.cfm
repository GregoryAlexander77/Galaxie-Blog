<!--- Fediverse (ActivityPub): the plugin's own Settings page (window 135, opened from the Plugins window), 2026-12-13. Its settings are a
card in Integrations (window 133, settings.cfm). Someone who may open Integrations (EditServerSetting) gets a pointer and a button to it;
someone who may manage plugins but not open Integrations gets the same settings here. --->
<cfset fvCanOpenIntegrations = structKeyExists(session, "capabilityList") and listFindNoCase(session.capabilityList, "EditServerSetting")>
<cfif fvCanOpenIntegrations>
	<cfset fvClass = HtmlUtilsObj.getKendoClass('')>
	<cfoutput>
	<table class="k-content adminBlocks" width="100%" cellpadding="5" cellspacing="0" border="0" style="table-layout: fixed">
		<tr><td class="#fvClass#">
			<h4 class="adminBlockHeading">Fediverse</h4>
			<p>Its settings are in <strong>Integrations</strong>, under <strong>Fediverse</strong>: the blog's handle, its profile, Check my setup,
			trusted and blocked accounts, followers and what was sent.</p>
			<button type="button" class="k-button k-primary normalFontWeight" id="fvOpenIntegrations" title="Open Integrations"><i class="fontAwesomeIcon fas fa-plug" style="margin-right: 6px"></i>Open Integrations</button>
		</td></tr>
	</table>
	</cfoutput>
	<script>
	$("#fvOpenIntegrations").on("click", function () {
		var win = $(this).closest(".k-window-content").data("kendoWindow");
		if (win) { win.close(); }
		createAdminInterfaceWindow(133, "fediverse");
	});
	</script>
<cfelse>
	<table class="k-content adminBlocks" width="100%" cellpadding="5" cellspacing="0" border="0" style="table-layout: fixed">
		<colgroup><col style="width: 20%"><col></colgroup>
		<cfinclude template="settings.cfm">
	</table>
</cfif>
