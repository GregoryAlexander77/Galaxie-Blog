<!--- Who can read this (owner, 2026-12-03): one row right under Description, the same in Edit Post and Create Post. It's saved with the
rest of the post. Set before the include: raMode ("edit" or "create"), raSmall (a phone) and raValue (Post.ReadAccess: empty, members
or groups:,1,4,). galaxieReadAccess() in the script below gives the value to send. --->
<cfsilent>
<cfset raId = raMode eq "create" ? "newReadAccess" : "readAccess">
<cfset raMembersOn = structKeyExists(application, "members") and application.members.isEnabled()>
<cfset raGroups = structKeyExists(application, "memberGroups") ? application.memberGroups.getGroups() : []>
<cfset raGroupIds = structKeyExists(application, "memberGroups") ? application.memberGroups.groupIdsFromAccess(raValue) : "">
<cfset raChoice = len(raGroupIds) ? "groups" : (len(raValue) ? "members" : "")>
<cfset raCanAdd = structKeyExists(application, "memberGroups") and structKeyExists(session, "capabilityList") and listFindNoCase(session.capabilityList, "EditUser")>
<!--- How many members each group has, so picking an empty one can open Member Groups (owner, 2026-12-03). --->
<cfset raCounts = {}>
<cfloop array="#raGroups#" index="raGroup"><cfset raCounts["g" & raGroup.groupId] = val(raGroup.members)></cfloop>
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
		<select id="#raId#Groups" multiple="multiple" style="width: #raWidth#" data-placeholder="Pick one or more groups">
			<cfloop array="#raGroups#" index="raGroup">
			<option value="#raGroup.groupId#"<cfif listFind(raGroupIds, raGroup.groupId)> selected</cfif>>#encodeForHtml(raGroup.name)#</option>
			</cfloop>
		</select>
		<!--- Nothing found: offers to add what was typed as a new group, like Categories and Tags. --->
		<script id="#raId#NoGroup" type="text/x-kendo-tmpl">
			## var value = $.trim(instance.input.val().replace(instance.options.placeholder, "")); ##
			## if (value) { ##
			<div>Group not found.<cfif raCanAdd> Do you want to add a new group - '##: value ##' ?</cfif></div>
			<cfif raCanAdd><br /><button type="button" class="k-button" data-group="##: value ##" onclick="galaxieAddReadGroup('#raId#', this)" ontouchend="galaxieAddReadGroup('#raId#', this)" title="Make a new group with this name and pick it">Add group</button></cfif>
			## } else { ##
			<div>There are no groups<cfif raCanAdd> to pick. Type a name to add one<cfelse> to pick</cfif>.</div>
			## } ##
		</script>
		<div class="k-form-hint" style="display: block;">Members in any of these groups can read it. With no group picked, it's for all signed-in members.<cfif raCanAdd> To choose who is in a group, open <a href="javascript:createAdminInterfaceWindow(132);">Member Groups</a>.</cfif></div>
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
		window.galaxieGroupCounts = #serializeJSON(raCounts)#;
		$(function () {
			$("###raId#").kendoDropDownList({ change: function () {
				$("###raId#GroupsRow").toggle(this.value() === "groups");
				$("###raId#Hint").toggle(this.value() !== "");
			} });
			$("###raId#Groups").kendoMultiSelect({ autoClose: false, filter: "contains", noDataTemplate: $("###raId#NoGroup").html()<cfif raCanAdd>, select: function (e) {
				// Nobody is in this group, so nobody could read the post: open Member Groups on it.
				var picker = this, id = e.dataItem && e.dataItem.value;
				if (!id || Number(window.galaxieGroupCounts["g" + id]) > 0) { return; }
				setTimeout(function () { picker.close(); createAdminInterfaceWindow(132, id); }, 50);
			}</cfif> });
		});
		// Adds the group that was typed, picks it, and opens Member Groups on it, since nobody is in it yet. (A touch can send both events, so the button works once.)
		function galaxieAddReadGroup(id, button) {
			if (button.disabled) { return; }
			button.disabled = true;
			var name = $(button).attr("data-group");
			var failed = function (message) {
				button.disabled = false;
				kendo.ui.ExtAlertDialog.show({ title: "The group wasn't added", message: kendo.htmlEncode(message || "Please try again."), icon: "k-ext-error", width: "#application.kendoExtendedUiWindowWidth#" });
			};
			$.ajax({
				type: "post", dataType: "json",
				url: "#application.baseUrl#/common/cfc/ProxyController.cfc?method=saveMemberGroup",
				data: { csrfToken: "#csrfToken#", groupId: 0, name: name }
			}).done(function (response) {
				if (!response || !response.success) { failed(response && response.message); return; }
				var picker = $("##" + id + "Groups").data("kendoMultiSelect");
				var picked = picker.value().slice();
				picker.input.val("");
				picker.dataSource.filter([]);
				picker.dataSource.add({ text: name, value: String(response.groupId) });
				picked.push(String(response.groupId));
				picker.value(picked);
				picker.close();
				createAdminInterfaceWindow(132, response.groupId);
			}).fail(function (jqXHR) { failed(jqXHR.status === 403 ? "Sign in again, then try once more." : ""); });
		}
		// What to save: '' (everyone), members, or groups:,1,4,.
		function galaxieReadAccess(id) {
			var choice = $("##" + id).val() || "";
			return choice === "groups" ? "groups:," + ($("##" + id + "Groups").val() || []).join(",") + "," : choice;
		}
	</script>
</cfoutput>
