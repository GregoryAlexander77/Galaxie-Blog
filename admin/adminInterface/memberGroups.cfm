<!--- Member Groups (window 132, 2026-11-19, owner, members-only step 3): the groups a post or page can be limited to (Edit Post, Who can
read this), and who is in them. People are added here by hand; later, group rules, bookings and purchases add rows of their own kind,
each saying how the person got in and until when. common/cfc/MemberGroups.cfc; the actions are ProxyController.cfc saveMemberGroup,
deleteMemberGroup, addMemberToGroup and removeGroupMembership (EditUser). --->
<cfsilent>
<cfset groupsList = application.memberGroups.getGroups()>
<!--- Opened for one group (optArgs; a group just added in Edit Post or Create Post, owner 2026-12-03): only that group shows. --->
<cfset groupsOnlyId = isNumeric(URL.optArgs ?: "") ? int(URL.optArgs) : 0>
<cfset groupsOnly = []>
<cfloop array="#groupsList#" index="thisGroup"><cfif groupsOnlyId and thisGroup.groupId eq groupsOnlyId><cfset arrayAppend(groupsOnly, thisGroup)></cfif></cfloop>
<cfif arrayLen(groupsOnly)><cfset groupsList = groupsOnly></cfif>
<cfset groupsAllMembers = application.members.getMembersForAdmin()>
<cfset groupsSourceWords = { "hand": "Added by hand", "rule": "By a rule", "booking": "Booked", "purchase": "Bought", "subscription": "Subscribed" }>
<!--- Group rules (step 4): the details a condition can look at, and how it compares them. --->
<cfset groupsDetailLabels = application.members.detailLabels()>
<cfset groupsOperators = application.memberGroups.ruleOperators()>
<cfset blockClass = HtmlUtilsObj.getKendoClass('')>
</cfsilent>
<style>
	#memberGroupsTable .mgPeople td { border-bottom: 1px solid rgba(128,128,128,.3); padding-top: 6px; padding-bottom: 6px; vertical-align: top; }
	#memberGroupsTable .mgPeople tr:last-child td { border-bottom: none; }
	#memberGroupsTable .mgAddRow { display: flex; flex-wrap: wrap; gap: 8px; align-items: center; margin-top: 8px; }
	#memberGroupsTable .mgRunOut { opacity: .6; }
	#memberGroupsTable .mgRules { margin-top: 14px; padding-top: 10px; border-top: 1px solid rgba(128,128,128,.3); }
	#memberGroupsTable .mgRuleRow { display: flex; align-items: center; gap: 8px; padding: 4px 0; }
	#memberGroupsTable .mgCondition { display: flex; flex-wrap: wrap; gap: 8px; align-items: center; margin-top: 6px; }
</style>
<cfoutput>
<table id="memberGroupsTable" align="center" class="k-content adminBlocks" width="100%" cellpadding="5" cellspacing="0" border="0" style="table-layout: fixed">
	<cfif arrayLen(groupsOnly)>
	<tr><td class="#blockClass#">
		Your new group is picked for the post. Add the people who can read it, then close this window to go back to your post.
		<a href="javascript:createAdminInterfaceWindow(132);">Show all groups</a>
	</td></tr>
	<cfelse>
	<tr><td class="#blockClass#">
		Groups decide who can read a post or page limited to them: in Edit Post, set <b>Who can read this</b> to <b>Members in some groups</b>.
		Add members to a group here, or give the group rules: a member whose sign-in matches a rule is put in at once, and taken out when they no longer match.
		A member is in a group while any of the ways they got in is current; a blocked member can't read anything until you unblock them.
	</td></tr>
	<tr class="blockSpacer"><td class="#blockClass#"></td></tr>
	<cfset blockClass = HtmlUtilsObj.getKendoClass(blockClass)>
	<tr class="blockSpacer"><td class="border #blockClass#"></td></tr>
	<tr><td class="#blockClass#"><h4 class="adminBlockHeading">Add a group</h4></td></tr>
	<tr class="blockSpacer"><td class="border #blockClass#"></td></tr>
	<tr><td class="#blockClass#">
		<div class="mgAddRow">
			<input type="text" id="mgNewName" class="k-textbox" maxlength="100" style="width: 260px;" placeholder="Name, eg. Clients">
			<input type="text" id="mgNewDescription" class="k-textbox" maxlength="500" style="flex: 1 1 260px;" placeholder="What it's for (optional, only you see it)">
			<button type="button" class="k-button k-primary" id="mgAddGroup">Add group</button>
		</div>
	</td></tr>
	</cfif>

	<cfif not arrayLen(groupsList)>
	<tr class="blockSpacer"><td class="#blockClass#"></td></tr>
	<cfset blockClass = HtmlUtilsObj.getKendoClass(blockClass)>
	<tr class="blockSpacer"><td class="border #blockClass#"></td></tr>
	<tr><td class="#blockClass#">There are no groups yet.</td></tr>
	</cfif>

	<cfloop array="#groupsList#" index="thisGroup">
	<cfset thisGroupPeople = application.memberGroups.getGroupMembers(thisGroup.groupId)>
	<tr class="blockSpacer"><td class="#blockClass#"></td></tr>
	<cfset blockClass = HtmlUtilsObj.getKendoClass(blockClass)>
	<tr class="blockSpacer"><td class="border #blockClass#"></td></tr>
	<tr><td class="#blockClass#">
		<h4 class="adminBlockHeading" style="display: inline;">#encodeForHtml(thisGroup.name)#</h4>
		&nbsp;#thisGroup.members# member#thisGroup.members eq 1 ? "" : "s"#
		<span style="float: right;">
			<button type="button" class="k-button mgRename" data-group="#thisGroup.groupId#" data-name="#encodeForHtmlAttribute(thisGroup.name)#" data-description="#encodeForHtmlAttribute(thisGroup.description)#">Rename</button>
			<button type="button" class="k-button mgDelete" title="Delete this group; its members lose what it gave them" data-group="#thisGroup.groupId#" data-name="#encodeForHtmlAttribute(thisGroup.name)#">Delete</button>
		</span>
		<cfif len(thisGroup.description)><div class="k-form-hint" style="display: block;">#encodeForHtml(thisGroup.description)#</div></cfif>
	</td></tr>
	<tr class="blockSpacer"><td class="border #blockClass#"></td></tr>
	<tr><td class="#blockClass#">
		<cfif arrayLen(thisGroupPeople)>
		<table class="mgPeople" width="100%" cellpadding="4" cellspacing="0" border="0">
			<cfloop array="#thisGroupPeople#" index="thisPerson">
			<tr<cfif not thisPerson.current> class="mgRunOut"</cfif>>
				<td>#len(thisPerson.name) ? encodeForHtml(thisPerson.name) & "<br>" : ""#<span class="k-form-hint" style="display: inline;">#encodeForHtml(thisPerson.email)#</span><cfif thisPerson.status eq "blocked"> (blocked)</cfif></td>
				<td>#encodeForHtml(groupsSourceWords[thisPerson.source] ?: thisPerson.source)#<cfif len(thisPerson.sourceDetail)>: #encodeForHtml(thisPerson.sourceDetail)#</cfif><cfif isDate(thisPerson.added)><br><span class="k-form-hint" style="display: inline;">#dateFormat(thisPerson.added, "mmm d, yyyy")#</span></cfif></td>
				<td><cfif isDate(thisPerson.until)><cfif thisPerson.current>Until<cfelse>Ran out</cfif> #dateFormat(thisPerson.until, "mmm d, yyyy")#<cfelse>No end</cfif></td>
				<td align="right" nowrap="nowrap"><button type="button" class="k-button mgRemove" title="Take this person out of this group" data-row="#thisPerson.rowId#" data-name="#encodeForHtmlAttribute(len(thisPerson.name) ? thisPerson.name : thisPerson.email)#">Remove</button></td>
			</tr>
			</cfloop>
		</table>
		<cfelse>
		Nobody is in this group yet.
		</cfif>
		<div class="mgAddRow">
			<select class="mgMemberPick" data-group="#thisGroup.groupId#" style="width: 320px;">
				<option value="">Add a member...</option>
				<cfloop array="#groupsAllMembers#" index="thisMember">
				<option value="#thisMember.memberId#">#encodeForHtml(len(thisMember.name) ? thisMember.name & " (" & thisMember.email & ")" : thisMember.email)#</option>
				</cfloop>
			</select>
			<input class="mgUntil" data-group="#thisGroup.groupId#" style="width: 170px;" placeholder="Until (optional)">
			<button type="button" class="k-button mgAddMember" title="Add the chosen member to this group" data-group="#thisGroup.groupId#">Add</button>
		</div>
		<cfif not arrayLen(groupsAllMembers)><div class="k-form-hint" style="display: block;">You don't have any members yet. People become members the first time they sign in, and then you can add them here.</div></cfif>
		<!--- Rules (step 4). --->
		<cfset thisGroupRules = application.memberGroups.getRules(thisGroup.groupId)>
		<div class="mgRules">
			<b>Rules</b>
			<cfif arrayLen(thisGroupRules)>
				<cfloop array="#thisGroupRules#" index="thisRule">
				<div class="mgRuleRow"><span style="flex: 1 1 auto;">#encodeForHtml(thisRule.text)#</span><button type="button" class="k-button mgDeleteRule" title="Delete this rule; people only it put in come out" data-rule="#thisRule.ruleId#" data-text="#encodeForHtmlAttribute(thisRule.text)#">Delete</button></div>
				</cfloop>
			<cfelse>
				<div class="k-form-hint" style="display: block;">No rules: only the people added here are in it.</div>
			</cfif>
			<div class="mgRuleBuilder" data-group="#thisGroup.groupId#">
				<div class="mgCondition">
					<select class="mgDetail" style="width: 200px;"><cfloop collection="#groupsDetailLabels#" item="thisDetail"><option value="#thisDetail#">#encodeForHtml(groupsDetailLabels[thisDetail])#</option></cfloop></select>
					<select class="mgOperator" style="width: 130px;"><cfloop collection="#groupsOperators#" item="thisOperator"><option value="#thisOperator#">#encodeForHtml(groupsOperators[thisOperator])#</option></cfloop></select>
					<input type="text" class="k-textbox mgValue" maxlength="255" style="width: 220px;" placeholder="eg. example.com or Readers">
				</div>
				<div class="mgAddRow">
					<button type="button" class="k-button mgAndCondition" title="Add another condition; members must match all of them">+ and</button>
					<button type="button" class="k-button mgAddRule" title="Add this rule; members who match it are in the group" data-group="#thisGroup.groupId#">Add rule</button>
				</div>
			</div>
		</div>
	</td></tr>
	</cfloop>
</table>
</cfoutput>
<script>
	(function () {
		var proxy = "<cfoutput>#application.baseUrl#</cfoutput>/common/cfc/ProxyController.cfc?method=";
		var token = "<cfoutput>#csrfToken#</cfoutput>";
		var win = function () { return $("#memberGroupsWindow").data("kendoWindow"); };
		var say = function (title, message) { $.when(kendo.ui.ExtAlertDialog.show({ title: title, message: message, icon: "k-ext-warning", width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>" })); };
		var send = function (method, data) {
			data.csrfToken = token;
			return $.ajax({ type: "post", url: proxy + method, data: data, dataType: "json" }).done(function (r) {
				if (r && r.success) { if (win()) { win().refresh(); } }
				else { say("Not saved", (r && r.message) || "That couldn't be saved. Please try again."); }
			}).fail(function () { say("Not saved", "That couldn't be saved. Please try again."); });
		};
		$("#memberGroupsTable .mgMemberPick").kendoDropDownList({ filter: "contains" });
		$("#memberGroupsTable .mgUntil").kendoDatePicker();
		<!--- Rule conditions (step 4): a copy of the first row for each "+ and", made before Kendo dresses the dropdowns. --->
		var conditionTemplate = $("#memberGroupsTable .mgCondition").first().clone();
		var dressCondition = function (row) { row.find(".mgDetail, .mgOperator").kendoDropDownList(); };
		$("#memberGroupsTable .mgCondition").each(function () { dressCondition($(this)); });
		$("#memberGroupsTable").on("click", ".mgAndCondition", function () {
			var row = conditionTemplate.clone();
			$(this).closest(".mgRuleBuilder").find(".mgCondition").last().after(row);
			dressCondition(row);
		});
		$("#memberGroupsTable").on("click", ".mgAddRule", function () {
			var conditions = [];
			$(this).closest(".mgRuleBuilder").find(".mgCondition").each(function () {
				var row = $(this);
				conditions.push({ detail: row.find("select.mgDetail").val(), operator: row.find("select.mgOperator").val(), value: $.trim(row.find(".mgValue").val()) });
			});
			send("saveGroupRule", { groupId: $(this).data("group"), conditions: JSON.stringify(conditions) });
		});
		$("#memberGroupsTable").on("click", ".mgDeleteRule", function () {
			var b = $(this);
			$.when(kendo.ui.ExtYesNoDialog.show({ title: "Delete rule?", message: "Delete the rule " + b.data("text") + "? People it alone put in this group come out.", icon: "k-ext-question", width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>" })).done(function (answer) {
				if (answer.button === "Yes") { send("deleteGroupRule", { ruleId: b.data("rule") }); }
			});
		});
		$("#mgAddGroup").on("click", function () {
			send("saveMemberGroup", { groupId: 0, name: $("#mgNewName").val(), description: $("#mgNewDescription").val() });
		});
		$("#memberGroupsTable").on("click", ".mgRename", function () {
			var b = $(this);
			$.when(kendo.ui.ExtInputDialog.show({ title: "Rename group", message: "New name for " + b.data("name") + ":", required: true, width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>" })).done(function (answer) {
				if (answer.button === "OK") { send("saveMemberGroup", { groupId: b.data("group"), name: answer.input, description: b.data("description") || "" }); }
			});
		});
		$("#memberGroupsTable").on("click", ".mgDelete", function () {
			var b = $(this);
			$.when(kendo.ui.ExtYesNoDialog.show({ title: "Delete group?", message: "Delete " + b.data("name") + "? Its members lose what it gave them. A post or page limited only to it can then be read only by you and the other admin users.", icon: "k-ext-question", width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>" })).done(function (answer) {
				if (answer.button === "Yes") { send("deleteMemberGroup", { groupId: b.data("group") }); }
			});
		});
		$("#memberGroupsTable").on("click", ".mgAddMember", function () {
			var group = $(this).data("group");
			var memberId = $('.mgMemberPick[data-group="' + group + '"]').val();
			var until = $('.mgUntil[data-group="' + group + '"]').data("kendoDatePicker").value();
			if (!memberId) { say("Pick a member", "Pick the member to add first."); return; }
			send("addMemberToGroup", { groupId: group, memberId: memberId, until: until ? kendo.toString(until, "yyyy-MM-dd") : "" });
		});
		$("#memberGroupsTable").on("click", ".mgRemove", function () {
			var b = $(this);
			$.when(kendo.ui.ExtYesNoDialog.show({ title: "Remove from group?", message: "Take " + b.data("name") + " out of this group? If they got in another way too, that stays.", icon: "k-ext-question", width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>" })).done(function (answer) {
				if (answer.button === "Yes") { send("removeGroupMembership", { rowId: b.data("row") }); }
			});
		});
	})();
</script>
