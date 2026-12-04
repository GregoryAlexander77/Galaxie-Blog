<!--- Member Groups (window 132, 2026-11-19, owner, members-only step 3): the groups a post or page can be limited to (Edit Post, Who can
read this), and who is in them. People are added here by hand; later, group rules, bookings and purchases add rows of their own kind,
each saying how the person got in and until when. common/cfc/MemberGroups.cfc; the actions are ProxyController.cfc saveMemberGroup,
deleteMemberGroup, addMemberToGroup and removeGroupMembership (EditUser). --->
<cfsilent>
<cfset groupsList = application.memberGroups.getGroups()>
<!--- Opened for one group (optArgs; a new or empty group picked in Edit Post or Create Post, owner 2026-12-03): that group is first, and open. --->
<cfset groupsOnlyId = isNumeric(URL.optArgs ?: "") ? int(URL.optArgs) : 0>
<cfset groupsFromPost = false>
<cfloop from="1" to="#arrayLen(groupsList)#" index="groupsAt"><cfif groupsOnlyId and groupsList[groupsAt].groupId eq groupsOnlyId>
	<cfset groupsFromPost = true><cfset groupsFirst = groupsList[groupsAt]><cfset arrayDeleteAt(groupsList, groupsAt)><cfset arrayPrepend(groupsList, groupsFirst)><cfbreak>
</cfif></cfloop>
<cfset groupsAllMembers = application.members.getMembersForAdmin()>
<!--- Admin users, for the message when one is typed in Add a member: [full name, first name, last name, user name, email]. --->
<cfset groupsUsers = []>
<cfset groupsUserRows = queryExecute("SELECT FullName, FirstName, LastName, UserName, Email FROM Users WHERE BlogRef = :blogId AND Active = :active",
	{ blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" }, active = { value = 1, cfsqltype = "cf_sql_bit" } })>
<cfloop query="groupsUserRows"><cfset arrayAppend(groupsUsers, [trim(groupsUserRows.FullName), trim(groupsUserRows.FirstName), trim(groupsUserRows.LastName), trim(groupsUserRows.UserName), trim(groupsUserRows.Email)])></cfloop>
<!--- Members' own pictures, read once for every group. The table is made when the first picture is saved. --->
<cfset groupsPictures = {}>
<cftry>
	<cfset groupsPictureRows = queryExecute("SELECT MemberRef, Picture FROM MemberPicture WHERE BlogRef = :blogId", { blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" } })>
	<cfloop query="groupsPictureRows"><cfset groupsPictures["m" & groupsPictureRows.MemberRef] = groupsPictureRows.Picture></cfloop>
	<cfcatch type="any"></cfcatch>
</cftry>
<cfset groupsSourceWords = { "rule": "By a rule", "booking": "Booked", "purchase": "Bought", "subscription": "Subscribed" }>
<!--- Group rules (step 4): the details a condition can look at, and how it compares them. --->
<cfset groupsDetailLabels = application.members.detailLabels()>
<cfset groupsOperators = application.memberGroups.ruleOperators()>
<cfset blockClass = HtmlUtilsObj.getKendoClass('')>
</cfsilent>
<style>
	#memberGroupsBox .mgPeople { border-collapse: collapse; }
	#memberGroupsBox .mgPeople th { text-align: left; white-space: nowrap; }
	#memberGroupsBox .mgPeople th, #memberGroupsBox .mgPeople td { padding: 5px 8px; border: none; border-bottom: 1px solid rgba(128,128,128,.3); }
	#memberGroupsBox .mgPeople td { overflow-wrap: anywhere; }
	#memberGroupsBox .mgPeople .mgAlt { background-color: rgba(128,128,128,.14); }
	#memberGroupsBox .mgPeople .mgFace { width: 32px; padding-right: 3px; }
	#memberGroupsBox .mgFace > * { display: flex; align-items: center; justify-content: center; width: 32px; height: 32px; border-radius: 50%; object-fit: cover; font-size: 12px; font-weight: bold; }
	<!--- On a phone the email goes under the name. --->
	#memberGroupsBox .mgPeople .mgNarrow { display: none; }
	@media (max-width: 700px) { #memberGroupsBox .mgPeople .mgWide { display: none; } #memberGroupsBox .mgPeople .mgNarrow { display: block; } }
	#memberGroupsBox .mgAddRow { display: flex; flex-wrap: wrap; gap: 8px; align-items: center; margin-top: 8px; }
	#memberGroupsPanelBar, #memberGroupsPanelBar .k-item, #memberGroupsPanelBar .k-link, #memberGroupsPanelBar .k-header, #memberGroupsPanelBar .k-content,
	#memberGroupsPanelBar > .k-item > *, #memberGroupsPanelBar > .k-item > * > * { border: none !important; box-shadow: none !important; background-image: none !important; }
	#memberGroupsPanelBar .mgPanel { padding: 12px 15px; }
	#memberGroupsPanelBar .k-form-hint { font-size: inherit; }
	#memberGroupsPanelBar { margin-top: 10px; }
	#memberGroupsBox .mgRunOut { opacity: .6; }
	#memberGroupsBox .mgRules { margin-top: 14px; padding-top: 10px; border-top: 1px solid rgba(128,128,128,.3); }
	#memberGroupsBox .mgRuleRow { display: flex; align-items: center; gap: 8px; padding: 4px 0; }
	#memberGroupsBox .mgCondition { display: flex; flex-wrap: wrap; gap: 8px; align-items: center; margin-top: 6px; }
</style>
<cfoutput>
<div id="memberGroupsBox" data-users="#encodeForHtmlAttribute(serializeJSON(groupsUsers))#">
<table align="center" class="k-content adminBlocks" width="100%" cellpadding="5" cellspacing="0" border="0" style="table-layout: fixed">
	<cfif groupsFromPost>
	<tr><td class="#blockClass#">
		<b>#encodeForHtml(groupsFirst.name)#</b> is picked for your post. Add the members who can read it, then close this window to go back to your post.
	</td></tr>
	<cfelse>
	<tr><td class="#blockClass#">
		Groups allow you to restrict posts and pages to certain members. When you create or edit a post, set <b>Who can read this</b> to <b>Members in some groups</b>, then pick the groups.
		Click a group below to add members to it. You can also give a group rules, which add and remove members for you.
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

</table>
<!--- One line per group, opened with a click, like Blog Options (owner, 2026-12-03). --->
<ul id="memberGroupsPanelBar">
	<cfloop array="#groupsList#" index="thisGroup">
	<cfset thisGroupPeople = application.memberGroups.getGroupMembers(thisGroup.groupId)>
	<!--- By name; someone without one goes by their email address. --->
	<cfset arraySort(thisGroupPeople, function(a, b) { return compareNoCase(len(trim(a.name)) ? trim(a.name) : a.email, len(trim(b.name)) ? trim(b.name) : b.email); })>
	<li data-group="#thisGroup.groupId#"><span class="mgTitle"><b>#encodeForHtml(thisGroup.name)#</b>&nbsp; #thisGroup.members# member#thisGroup.members eq 1 ? "" : "s"#</span>
	<div class="k-content"><div class="mgPanel">
		<cfif len(thisGroup.description)><div class="k-form-hint" style="display: block; margin-bottom: 8px;">#encodeForHtml(thisGroup.description)#</div></cfif>
		<cfif arrayLen(thisGroupPeople)>
		<table class="mgPeople" width="100%" cellpadding="4" cellspacing="0" border="0">
			<tr><th class="mgWide"></th><th>Name</th><th class="mgWide">Email</th><th class="mgWide">Added by</th><th class="mgWide">Added</th><th>End date</th><th></th></tr>
			<cfset thisPersonRow = 0>
			<cfloop array="#thisGroupPeople#" index="thisPerson">
			<cfset thisPersonRow++>
			<tr class="<cfif thisPersonRow mod 2>mgAlt</cfif><cfif not thisPerson.current> mgRunOut</cfif>">
				<cfset thisPersonWords = listToArray(trim(len(trim(thisPerson.name)) ? thisPerson.name : thisPerson.email), " ")>
				<cfset thisPersonInitials = arrayLen(thisPersonWords) ? uCase(left(thisPersonWords[1], 1) & (arrayLen(thisPersonWords) gt 1 ? left(thisPersonWords[arrayLen(thisPersonWords)], 1) : "")) : "">
				<td class="mgWide mgFace"><cfif len(groupsPictures["m" & thisPerson.memberId] ?: "")><img src="#encodeForHtmlAttribute(groupsPictures["m" & thisPerson.memberId])#" alt="" loading="lazy"><cfelse><span class="k-state-selected">#encodeForHtml(thisPersonInitials)#</span></cfif></td>
				<td>#encodeForHtml(thisPerson.name)#<cfif thisPerson.status eq "blocked"> (blocked)</cfif><div class="mgNarrow"><a href="mailto:#encodeForHtmlAttribute(thisPerson.email)#" title="Email this member">#encodeForHtml(thisPerson.email)#</a></div></td>
				<td class="mgWide"><a href="mailto:#encodeForHtmlAttribute(thisPerson.email)#" title="Email this member">#encodeForHtml(thisPerson.email)#</a></td>
				<td class="mgWide"><cfif thisPerson.source eq "hand">#encodeForHtml(reReplace(thisPerson.sourceDetail, "^by ", ""))#<cfelse>#encodeForHtml(groupsSourceWords[thisPerson.source] ?: thisPerson.source)#<cfif len(thisPerson.sourceDetail)>: #encodeForHtml(thisPerson.sourceDetail)#</cfif></cfif></td>
				<td class="mgWide" nowrap="nowrap"><cfif isDate(thisPerson.added)>#dateFormat(thisPerson.added, "mmm d, yyyy")#</cfif></td>
				<td nowrap="nowrap"><cfif isDate(thisPerson.until)>#dateFormat(thisPerson.until, "mmm d, yyyy")#<cfif not thisPerson.current> (ended)</cfif></cfif></td>
				<td align="right" nowrap="nowrap"><button type="button" class="k-button mgRemove" title="Take this person out of this group" data-row="#thisPerson.rowId#" data-name="#encodeForHtmlAttribute(len(thisPerson.name) ? thisPerson.name : thisPerson.email)#">Remove</button></td>
			</tr>
			</cfloop>
		</table>
		<cfelse>
		Nobody is in this group yet.
		</cfif>
		<div class="mgAddRow">
			<select class="mgMemberPick" data-group="#thisGroup.groupId#" multiple="multiple" data-placeholder="Add members..." style="width: 420px; max-width: 100%;">
				<cfloop array="#groupsAllMembers#" index="thisMember">
				<option value="#thisMember.memberId#">#encodeForHtml(len(thisMember.name) ? thisMember.name & " (" & thisMember.email & ")" : thisMember.email)#</option>
				</cfloop>
			</select>
			<input class="mgUntil" data-group="#thisGroup.groupId#" style="width: 220px;" placeholder="End date (optional)" title="When the members you add come out of this group; leave it empty to keep them in">
			<button type="button" class="k-button mgAddMember" title="Add the members you picked to this group" data-group="#thisGroup.groupId#">Add</button>
		</div>
		<cfif not arrayLen(groupsAllMembers)><div class="k-form-hint" style="display: block;">You don't have any members yet. Click Add members, then type a name or an email address.</div></cfif>
		<!--- Rules (step 4). --->
		<cfset thisGroupRules = application.memberGroups.getRules(thisGroup.groupId)>
		<!--- Most blogs never need rules, so the boxes open with the Add a rule button (owner, 2026-12-03). --->
		<div class="mgRules mgRuleBox"<cfif not arrayLen(thisGroupRules)> style="display: none;"</cfif>>
			<b>Rules</b>
			<cfif arrayLen(thisGroupRules)>
				<cfloop array="#thisGroupRules#" index="thisRule">
				<div class="mgRuleRow"><span style="flex: 1 1 auto;">#encodeForHtml(thisRule.text)#</span><button type="button" class="k-button mgDeleteRule" title="Delete this rule; people only it put in come out" data-rule="#thisRule.ruleId#" data-text="#encodeForHtmlAttribute(thisRule.text)#">Delete</button></div>
				</cfloop>
			</cfif>
			<div class="mgRuleBuilder" data-group="#thisGroup.groupId#" style="display: none;">
				<div class="k-form-hint" style="display: block;">Adds every member who matches, including people who join later.</div>
				<div class="mgCondition">
					<select class="mgDetail" style="width: 200px;"><cfloop collection="#groupsDetailLabels#" item="thisDetail"><option value="#thisDetail#">#encodeForHtml(groupsDetailLabels[thisDetail])#</option></cfloop></select>
					<select class="mgOperator" style="width: 130px;"><cfloop collection="#groupsOperators#" item="thisOperator"><option value="#thisOperator#">#encodeForHtml(groupsOperators[thisOperator])#</option></cfloop></select>
					<input type="text" class="k-textbox mgValue" maxlength="255" style="flex: 1 1 260px;" placeholder="eg. example.com or Readers">
				</div>
				<div class="mgAddRow">
					<button type="button" class="k-button mgAndCondition" title="Add another condition; members must match all of them">+ and</button>
					<button type="button" class="k-button mgAddRule" title="Save this rule; members who match it are in the group" data-group="#thisGroup.groupId#">Save rule</button>
				</div>
			</div>
		</div>
		<div class="mgRules mgEditBox" style="display: none;">
			<b>Edit group</b>
			<div class="mgAddRow">
				<input type="text" class="k-textbox mgEditName" maxlength="100" style="width: 260px; max-width: 100%;" value="#encodeForHtmlAttribute(thisGroup.name)#" placeholder="Name, eg. Clients" aria-label="Name">
				<input type="text" class="k-textbox mgEditDescription" maxlength="500" style="flex: 1 1 260px;" value="#encodeForHtmlAttribute(thisGroup.description)#" placeholder="What it's for (optional, only you see it)" aria-label="Description">
				<button type="button" class="k-button mgSaveGroup" title="Save the name and description" data-group="#thisGroup.groupId#">Save</button>
			</div>
		</div>
		<div class="mgRules">
			<button type="button" class="k-button mgShowRule" title="Add members automatically, eg. everyone in the Finance department">Add a rule</button>
			<button type="button" class="k-button mgEdit" title="Change this group's name or description">Edit</button>
			<button type="button" class="k-button mgDelete" title="Delete this group; its members lose what it gave them" data-group="#thisGroup.groupId#" data-name="#encodeForHtmlAttribute(thisGroup.name)#">Delete</button>
		</div>
	</div></div></li>
	</cfloop>
</ul>
</div>
</cfoutput>
<!--- Nobody found: offers to add what was typed as a new member, in this group. --->
<script id="mgNoMember" type="text/x-kendo-tmpl">
	# var value = $.trim(instance.input.val().replace(instance.options.placeholder, "")); #
	# var user = window.galaxieAdminUserTyped(value); #
	# if (value) { #
	# if (user) { #
	<div>#: user # is already an admin user and can read everything. Do you want to add '#: value #' anyway?</div>
	# } else { #
	<div>Member not found. Do you want to add '#: value #' ?</div>
	# } #
	<br />
	<button type="button" class="k-button mgNewMember" data-group="#: instance.element.attr('data-group') #" data-typed="#: value #" title="Add a new member and put them in this group">Add member</button>
	# } else { #
	<div>There are no members yet.</div>
	# } #
</script>
<script>
	(function () {
		var proxy = "<cfoutput>#application.baseUrl#</cfoutput>/common/cfc/ProxyController.cfc?method=";
		var token = "<cfoutput>#csrfToken#</cfoutput>";
		var win = function () { return $("#memberGroupsWindow").data("kendoWindow"); };
		<!--- After a message, the focus comes back to this window; otherwise Kendo moves it on the next click, which closes a dropdown as it opens. --->
		var backHere = function () { setTimeout(function () { if (win()) { win().wrapper[0].focus({ preventScroll: true }); } }, 50); };
		var say = function (title, message) { $.when(kendo.ui.ExtAlertDialog.show({ title: title, message: message, icon: "k-ext-warning", width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>" })).done(backHere); };
		<!--- The groups that are open stay open when the window is read again after a change; a new group opens too. --->
		$("#memberGroupsPanelBar").kendoPanelBar({ expandMode: "multiple", animation: false });
		var keepOpen = function (added) {
			if (!win()) { return; }
			var open = $("#memberGroupsPanelBar > li").filter(function () { return $(this).hasClass("k-state-active") || $(this).attr("aria-expanded") === "true"; }).map(function () { return Number($(this).attr("data-group")); }).get();
			if (added) { open.push(Number(added)); }
			<!--- So do the members picked but not added yet. --->
			var picks = {};
			$("#memberGroupsBox select.mgMemberPick").each(function () {
				var id = $(this).attr("data-group"), ids = $(this).data("kendoMultiSelect").value();
				if (ids.length) { picks[id] = { ids: ids.slice(), until: $('.mgUntil[data-group="' + id + '"]').data("kendoDatePicker").value() }; }
			});
			win().element.data("openGroups", { ids: open, added: added, picks: picks, top: win().element.scrollTop() });
		};
		(function () {
			var kept = win() && win().element.data("openGroups");
			var items = $("#memberGroupsPanelBar > li");
			var open = kept ? kept.ids : (<cfoutput>#groupsFromPost#</cfoutput> || items.length === 1 ? [Number(items.first().attr("data-group"))] : []);
			$.each(open, function (i, id) { var li = items.filter("[data-group='" + id + "']"); if (li.length) { $("#memberGroupsPanelBar").data("kendoPanelBar").expand(li, false); } });
			if (kept) {
				backHere();
				setTimeout(function () {
					if (!win()) { return; }
					win().element.scrollTop(kept.top);
					if (kept.added) { var li = items.filter("[data-group='" + kept.added + "']")[0]; if (li) { li.scrollIntoView({ block: "nearest" }); } }
				}, 150);
			}
		})();
		<!--- Edit Post and Create Post: which groups are empty now. --->
		window.galaxieGroupCounts = {};
		<cfoutput><cfloop array="#groupsList#" index="thisGroup">window.galaxieGroupCounts.g#thisGroup.groupId# = #val(thisGroup.members)#; </cfloop></cfoutput>
		var memberPicker = function (group) { return $('select.mgMemberPick[data-group="' + group + '"]').data("kendoMultiSelect"); };
		var send = function (method, data) {
			data.csrfToken = token;
			return $.ajax({ type: "post", url: proxy + method, data: data, dataType: "json" }).done(function (r) {
				if (r && r.success) {
					if (method === "addMemberToGroup" && data.memberId) { memberPicker(data.groupId).value([]); }
					keepOpen(method === "saveMemberGroup" && !Number(data.groupId) ? r.groupId : 0);
					if (win()) { win().refresh(); }
				}
				else { say("Not saved", (r && r.message) || "That couldn't be saved. Please try again."); }
			}).fail(function () { say("Not saved", "That couldn't be saved. Please try again."); });
		};
		<!--- The admin user whose name, user name or email is exactly what was typed, or "". --->
		var users = $("#memberGroupsBox").data("users") || [];
		window.galaxieAdminUserTyped = function (typed) {
			var found = "", wanted = String(typed).toLowerCase().replace(/\s+/g, " ");
			$.each(wanted ? users : [], function (i, u) {
				if ($.inArray(wanted, $.map(u, function (v) { return String(v).toLowerCase(); })) >= 0) { found = String(u[0] || u[3]); return false; }
			});
			return found;
		};
		$("#memberGroupsBox .mgMemberPick").kendoMultiSelect({ autoClose: false, filter: "contains", noDataTemplate: $("#mgNoMember").html() });
		<!--- The list is outside this window, so its button is caught on the page. A new member needs an email address, to sign in with. --->
		$(document).off("click.mgNewMember").on("click.mgNewMember", ".mgNewMember", function () {
			var group = $(this).attr("data-group"), typed = $(this).attr("data-typed"), isEmail = /^\S+@\S+\.\S+$/.test(typed);
			var add = function (email) {
				var until = $('.mgUntil[data-group="' + group + '"]').data("kendoDatePicker").value();
				send("addMemberToGroup", { groupId: group, memberId: "", email: email, name: isEmail ? "" : typed, until: until ? kendo.toString(until, "yyyy-MM-dd") : "" });
			};
			var picker = memberPicker(group);
			picker.close();
			picker.input.val("");
			picker._prev = ""; <!--- Or typing the same name again would not search. --->
			picker.dataSource.filter([]);
			if (isEmail) { add(typed); return; }
			$.when(kendo.ui.ExtInputDialog.show({ title: "Add a member", message: "Email address for " + kendo.htmlEncode(typed) + ":", required: true, width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>" })).done(function (answer) {
				if (answer.button === "OK") { add($.trim(answer.input)); } else { backHere(); }
			});
		});
		$("#memberGroupsBox .mgUntil").kendoDatePicker();
		$.each(((win() && win().element.data("openGroups")) || {}).picks || {}, function (id, kept) {
			if (!memberPicker(id)) { return; }
			memberPicker(id).value(kept.ids);
			$('.mgUntil[data-group="' + id + '"]').data("kendoDatePicker").value(kept.until);
		});
		$("#memberGroupsBox").on("click", ".mgShowRule", function () {
			var panel = $(this).closest(".mgPanel"), builder = panel.find(".mgRuleBuilder");
			builder.toggle();
			panel.find(".mgRuleBox").toggle(builder.css("display") !== "none" || panel.find(".mgRuleRow").length > 0);
		});
		<!--- Rule conditions (step 4): a copy of the first row for each "+ and", made before Kendo dresses the dropdowns. --->
		var conditionTemplate = $("#memberGroupsBox .mgCondition").first().clone();
		var dressCondition = function (row) { row.find(".mgDetail, .mgOperator").kendoDropDownList(); };
		$("#memberGroupsBox .mgCondition").each(function () { dressCondition($(this)); });
		$("#memberGroupsBox").on("click", ".mgAndCondition", function () {
			var row = conditionTemplate.clone();
			$(this).closest(".mgRuleBuilder").find(".mgCondition").last().after(row);
			dressCondition(row);
		});
		$("#memberGroupsBox").on("click", ".mgAddRule", function () {
			var conditions = [];
			$(this).closest(".mgRuleBuilder").find(".mgCondition").each(function () {
				var row = $(this);
				conditions.push({ detail: row.find("select.mgDetail").val(), operator: row.find("select.mgOperator").val(), value: $.trim(row.find(".mgValue").val()) });
			});
			send("saveGroupRule", { groupId: $(this).data("group"), conditions: JSON.stringify(conditions) });
		});
		$("#memberGroupsBox").on("click", ".mgDeleteRule", function () {
			var b = $(this);
			$.when(kendo.ui.ExtYesNoDialog.show({ title: "Delete rule?", message: "Delete the rule " + b.data("text") + "? People it alone put in this group come out.", icon: "k-ext-question", width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>" })).done(function (answer) {
				if (answer.button === "Yes") { send("deleteGroupRule", { ruleId: b.data("rule") }); }
			});
		});
		$("#mgAddGroup").on("click", function () {
			send("saveMemberGroup", { groupId: 0, name: $("#mgNewName").val(), description: $("#mgNewDescription").val() });
		});
		$("#memberGroupsBox").on("click", ".mgEdit", function () {
			var box = $(this).closest(".mgPanel").find(".mgEditBox").toggle();
			if (box.css("display") !== "none") { box.find(".mgEditName").trigger("focus"); }
		});
		$("#memberGroupsBox").on("click", ".mgSaveGroup", function () {
			var box = $(this).closest(".mgEditBox");
			send("saveMemberGroup", { groupId: $(this).data("group"), name: box.find(".mgEditName").val(), description: box.find(".mgEditDescription").val() });
		});
		$("#memberGroupsBox").on("click", ".mgDelete", function () {
			var b = $(this);
			$.when(kendo.ui.ExtYesNoDialog.show({ title: "Delete group?", message: "Delete " + b.data("name") + "? Its members lose what it gave them. A post or page limited only to it can then be read only by you and the other admin users.", icon: "k-ext-question", width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>" })).done(function (answer) {
				if (answer.button === "Yes") { send("deleteMemberGroup", { groupId: b.data("group") }); }
			});
		});
		$("#memberGroupsBox").on("click", ".mgAddMember", function () {
			var group = $(this).data("group");
			var memberId = memberPicker(group).value().join(",");
			var until = $('.mgUntil[data-group="' + group + '"]').data("kendoDatePicker").value();
			if (!memberId) { say("Pick members", "Pick the members to add first."); return; }
			send("addMemberToGroup", { groupId: group, memberId: memberId, until: until ? kendo.toString(until, "yyyy-MM-dd") : "" });
		});
		$("#memberGroupsBox").on("click", ".mgRemove", function () {
			var b = $(this);
			$.when(kendo.ui.ExtYesNoDialog.show({ title: "Remove from group?", message: "Take " + b.data("name") + " out of this group? If they got in another way too, that stays.", icon: "k-ext-question", width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>" })).done(function (answer) {
				if (answer.button === "Yes") { send("removeGroupMembership", { rowId: b.data("row") }); }
			});
		});
	})();
</script>
