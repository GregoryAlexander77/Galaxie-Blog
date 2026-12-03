<!--- Who can read this (owner, 2026-12-03): one row right under Description, the same in Edit Post and Create Post. It's saved with the
rest of the post. Set before the include: raMode ("edit" or "create"), raSmall (a phone) and raValue (Post.ReadAccess: empty, members
or groups:,1,4,). galaxieReadAccess() in the script below gives the value to send. --->
<cfsilent>
<cfset raId = raMode eq "create" ? "newReadAccess" : "readAccess">
<cfset raMembersOn = structKeyExists(application, "members") and application.members.isEnabled()>
<cfset raGroups = structKeyExists(application, "memberGroups") ? application.memberGroups.getGroups() : []>
<cfset raGroupIds = structKeyExists(application, "memberGroups") ? application.memberGroups.groupIdsFromAccess(raValue) : "">
<cfset raChoice = len(raGroupIds) ? "groups" : (len(raValue) ? "members" : "")>
<cfset raWidth = raSmall ? "95%" : "66%">
</cfsilent>
<cfsavecontent variable="raLabel"><cfoutput><cfif raMode eq "create"><h4 class="adminBlockHeading"><label for="#raId#">Who can read this:</label></h4><cfelse><label for="#raId#">Who can read this:</label></cfif></cfoutput></cfsavecontent>
<cfsavecontent variable="raField"><cfoutput>
	<select id="#raId#" style="width: #raWidth#">
		<option value=""<cfif raChoice eq ""> selected</cfif>>Everyone</option>
		<option value="members"<cfif raChoice eq "members"> selected</cfif>>Signed-in members</option>
		<option value="groups"<cfif raChoice eq "groups"> selected</cfif>>Members in some groups</option>
	</select>
	<div id="#raId#GroupsRow" style="margin-top: 8px;<cfif raChoice neq "groups"> display: none;</cfif>">
		<cfif arrayLen(raGroups)>
		<select id="#raId#Groups" multiple="multiple" style="width: #raWidth#" data-placeholder="Pick one or more groups">
			<cfloop array="#raGroups#" index="raGroup">
			<option value="#raGroup.groupId#"<cfif listFind(raGroupIds, raGroup.groupId)> selected</cfif>>#encodeForHtml(raGroup.name)#</option>
			</cfloop>
		</select>
		<div class="k-form-hint" style="display: block;">Members in any of these groups can read it. With no group picked, it's for all signed-in members.</div>
		<cfelse>
		<div class="k-form-hint" style="display: block;">There are no groups yet, so it's for all signed-in members. Make one in <a href="javascript:createAdminInterfaceWindow(132);">Member Groups</a>.</div>
		</cfif>
	</div>
	<div id="#raId#Hint" class="k-form-hint" style="<cfif raChoice eq "">display: none;<cfelse>display: block;</cfif>">Everyone else sees the opening and a card asking them to sign in.<cfif not raMembersOn> Member accounts are off, so only you and the other admin users could read it. Turn them on in <a href="javascript:createAdminInterfaceWindow(38, 'memberAccounts');">Blog Options</a>.</cfif></div>
</cfoutput></cfsavecontent>
<cfoutput>
	<!-- Who can read this -->
	<cfif raSmall>
	  <tr valign="middle" class="field-readAccess">
		<td class="#thisContentClass#" colspan="2">#raLabel#</td>
	  </tr>
	  <tr class="field-readAccess">
		<td class="#thisContentClass#" colspan="2">#raField#</td>
	  </tr>
	<cfelse>
	  <tr valign="middle" height="35" class="field-readAccess">
		<td align="right" valign="middle" class="#thisContentClass#" style="width: <cfif raMode eq "create">15<cfelse>10</cfif>%">#raLabel#</td>
		<td align="left" class="#thisContentClass#">#raField#</td>
	  </tr>
	</cfif>
	<script>
		$(function () {
			$("###raId#").kendoDropDownList({ change: function () {
				$("###raId#GroupsRow").toggle(this.value() === "groups");
				$("###raId#Hint").toggle(this.value() !== "");
			} });
			if ($("###raId#Groups").length) { $("###raId#Groups").kendoMultiSelect({ autoClose: false }); }
		});
		// What to save: '' (everyone), members, or groups:,1,4,.
		function galaxieReadAccess(id) {
			var choice = $("##" + id).val() || "";
			return choice === "groups" ? "groups:," + ($("##" + id + "Groups").val() || []).join(",") + "," : choice;
		}
	</script>
</cfoutput>
