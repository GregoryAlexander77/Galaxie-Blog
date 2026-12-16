<!--- Roles (window 136, 2026-12-10, owner). Every role on the blog, what each may do (its capabilities) and who has it. Administrators
only (includes/windows/adminInterface.cfm and api/Roles.cfc). One row per role, and a window to change it or to add one. The roles
Galaxie comes with keep their names and can't be deleted, the Administrator role always has every capability (Manage plugins too, unless the owner takes it away), and a
role can't be deleted while a user has it. Only the blog's owner gives or takes away Manage plugins (it was the owner's checkbox in Plugins). Which role each person has is still chosen in Users (userDetail.cfm). The work is in models/services/Users.cfc.
Kendo UI Core has no grid (the Grid is in the paid Kendo UI), so the list is rows like the Plugins window's. --->
<cfsilent>
<cfset rlBlockClass = HtmlUtilsObj.getKendoClass('')>
</cfsilent>
<style>
	#rolesWindow .k-button .fontAwesomeIcon, .rlEdit .k-button .fontAwesomeIcon { margin-right: 6px; }
	/* Every other role is k-content / k-alt with a line between them, in a frame, like the Plugins window (2026-12-13, owner). The rows
	are div.adminDivBlock (blogContentCss.cfm), which take the theme's colors and its dark-theme line. */
	#rolesWindow #rlList .rlFrame { border: 1px solid rgba(128,128,128,.45); border-radius: 4px; overflow: hidden; margin-top: 4px; }
	#rolesWindow #rlList .adminDivBlock { padding: 8px 10px; }
	/* A light tint for every other row, not the theme's darker k-alt grey (2026-12-13, owner): grey at a low opacity over the window's
	own color, a faint shade in light themes and a faint lift in dark ones. The same tint is in the user window and Configure Menu. */
	#rolesWindow #rlList .adminDivBlock.k-alt, .rlEdit .rlFrame .adminDivBlock.k-alt { background-color: transparent; background-image: linear-gradient(rgba(128,128,128,.06), rgba(128,128,128,.06)); }
	#rolesWindow .rlRow { display: flex; align-items: center; gap: 10px; flex-wrap: wrap; }
	#rolesWindow .rlWho { flex: 1 1 280px; min-width: 0; }
	#rolesWindow .rlEmpty { padding: 8px 4px; opacity: .8; }
	#rolesWindow .rlAdd { margin-top: 12px; }
	/* The window for one role. */
	.rlEdit { padding: 4px 6px 8px; }
	.rlEdit h4 { margin: 18px 0 8px; }
	.rlEdit h4:first-child { margin-top: 0; }
	.rlEdit label.rlField { display: block; font-weight: bold; margin: 12px 0 4px; }
	.rlEdit label.rlField:first-child { margin-top: 0; }
	.rlEdit .k-textbox { width: 95%; }
	.rlEdit .rlCap { display: grid; grid-template-columns: auto 1fr; column-gap: 8px; align-items: start; margin: 0 0 10px; max-width: 95%; }
	.rlEdit .rlCap .k-checkbox { margin-top: .2em; }
	.rlEdit .rlCap .k-form-hint { display: block; margin: 0; grid-column: 2; }
	/* The capabilities alternate too, in a frame, like the list of roles (2026-12-13, owner). */
	.rlEdit .rlFrame { border: 1px solid rgba(128,128,128,.45); border-radius: 4px; overflow: hidden; max-width: 95%; }
	.rlEdit .rlFrame .adminDivBlock { padding: 8px 10px; }
	.rlEdit .rlFrame .rlCap { margin: 0; max-width: none; }
	.rlEdit ul { margin: 0 0 6px; padding-left: 1.3em; }
	.rlEdit blockquote { margin: 0 0 14px; }
	.rlEdit blockquote p { margin: 0; }
	.rlEdit .rlButtons { display: flex; gap: 6px; flex-wrap: wrap; margin-top: 18px; }
</style>
<cfoutput>
<table class="k-content adminBlocks" width="100%" cellpadding="5" cellspacing="0" border="0" style="table-layout: fixed">
	<tr data-rl="intro"><td class="#rlBlockClass#">
		<h4 class="adminBlockHeading">Roles</h4>
		A role is a set of things a person may do on the administrative site, such as writing posts or managing comments. Each user
		has a role, which you choose in <a href="javascript:createAdminInterfaceWindow(28);">Users</a>. Change what a role may do
		here, or add a role of your own.
	</td></tr>
	<cfset rlBlockClass = HtmlUtilsObj.getKendoClass(rlBlockClass)>
	<tr data-rl="list" class="blockSpacer"><td class="#rlBlockClass# border"></td></tr>
	<tr data-rl="list"><td class="#rlBlockClass#">
		<h4 class="adminBlockHeading">Your roles</h4>
		<div id="rlList"><div class="rlEmpty">Loading...</div></div>
		<div class="rlAdd"><button type="button" class="k-button normalFontWeight" id="rlAddButton" title="Make a role of your own"><i class="fontAwesomeIcon fas fa-plus"></i>Add a role</button></div>
	</td></tr>
	<cfset rlBlockClass = HtmlUtilsObj.getKendoClass(rlBlockClass)>
	<tr data-rl="help" class="blockSpacer"><td class="#rlBlockClass# border"></td></tr>
	<tr data-rl="help"><td class="#rlBlockClass#">
		<h4 class="adminBlockHeading">When a change takes effect</h4>
		Your own change takes effect right away. Everyone else who has the role gets it the next time they sign in.
	</td></tr>
</table>
</cfoutput>
<script>
(function () {
	var BASE = "<cfoutput>#application.baseUrl#</cfoutput>";
	var CSRF = "<cfoutput>#csrfToken#</cfoutput>";
	var roles = [], capabilities = [], isOwner = false, editWin = null;
	var PLUGINS = "ManagePlugins";

	function call(method, data, done) {
		jQuery.ajax({
			type: "post", url: BASE + "/api/Roles.cfc?method=" + method, dataType: "json",
			data: $.extend({ csrfToken: CSRF }, data || {}),
			success: function (r) {
				if (typeof r === "string") { try { r = JSON.parse(r); } catch (e) {} }
				done(r && typeof r === "object" ? r : { success: false, message: "Unexpected answer from the server." });
			},
			error: function (jqXHR) { if (jqXHR.status === 403) { createLoginWindow(); } else { done({ success: false, message: "The server could not be reached." }); } }
		});
	}

	function plural(n, one, many) { return n + " " + (n === 1 ? one : many); }

	function drawList(then) {
		call("getRoles", {}, function (r) {
			var box = $("#rlList").empty();
			if (!r.success) { box.append($('<div class="rlEmpty"></div>').text(r.message || "Couldn't be loaded.")); return; }
			roles = r.roles || []; capabilities = r.capabilities || []; isOwner = !!r.isOwner;
			var frame = roles.length ? $('<div class="rlFrame"></div>').appendTo(box) : box;
			$.each(roles, function (i, role) {
				var row = $('<div class="rlRow"></div>').attr("data-role", role.name);
				var count = !role.locked ? plural(role.capabilities.length, "capability", "capabilities") : (role.capabilities.length >= capabilities.length ? "Every capability" : "Every capability but Manage Plugins");
				var who = $('<div class="rlWho"></div>').append(
					$("<strong></strong>").text(role.name),
					role.builtIn ? $('<span class="k-form-hint"></span>').text(" (comes with Galaxie)") : "",
					"<br>",
					role.description ? $("<span></span>").text(role.description).add("<br>") : "",
					$('<span class="k-form-hint"></span>').text(count + ", " + plural(role.users.length, "user", "users"))
				);
				var button = $('<button type="button" class="k-button k-primary normalFontWeight rlOpen" title="What this role may do, and who has it"><i class="fontAwesomeIcon fas fa-user-shield"></i>Edit</button>')
					.on("click", function () { openRole(role.id); });
				$('<div class="adminDivBlock"></div>').addClass(i % 2 ? "k-alt" : "k-content").append(row.append(who, button)).appendTo(frame);
			});
			if (then) { then(); }
		});
	}

	function findRole(id) { return $.grep(roles, function (x) { return x.id === id; })[0]; }

	// The window for one role (id 0: a new one).
	function openRole(id) {
		var role = id ? findRole(id) : { id: 0, name: "", description: "", builtIn: false, locked: false, capabilities: [], users: [], groups: 0 };
		if (!role) { if (editWin) { editWin.close(); } return; }
		var box = $('<div class="rlEdit"></div>');
		box.append('<label class="rlField" for="rlName">Name</label>');
		var name = $('<input type="text" id="rlName" class="k-textbox" maxlength="50">').val(role.name).appendTo(box);
		if (role.builtIn) {
			name.prop("disabled", true);
			box.append($('<span class="k-form-hint"></span>').text("This role comes with Galaxie, so it keeps its name."));
		}
		box.append('<label class="rlField" for="rlDescription">What it is for</label>');
		$('<input type="text" id="rlDescription" class="k-textbox" maxlength="125">').val(role.description).appendTo(box);

		box.append($("<h4></h4>").text("What it may do"));
		if (role.locked) {
			box.append($('<blockquote class="k-notification-info"></blockquote>').append($("<p></p>").text("Administrators may always do everything, so that someone can always change roles and settings. Only Manage Plugins can be taken away, and only by the blog's owner.")));
		}
		var capFrame = $('<div class="rlFrame"></div>').appendTo(box);
		$.each(capabilities, function (i, cap) {
			// Manage plugins (2026-12-10): any role may have it, the Administrator role too, but only the blog's owner changes it.
			var plugins = cap.name === PLUGINS;
			var on = (role.locked && !plugins) || $.inArray(cap.id, role.capabilities) > -1;
			var locked = plugins ? !isOwner : role.locked;
			var check = $('<input type="checkbox" class="k-checkbox rlCapBox">').attr("id", "rlCap_" + cap.id).attr("data-name", cap.name).val(cap.id).prop("checked", on).prop("disabled", locked);
			var about = cap.about + (plugins && !isOwner ? " Only the blog's owner can change this." : "");
			var capRow = $('<div class="rlCap"></div>').append(check, $("<label></label>").attr("for", "rlCap_" + cap.id).text(cap.label), $('<span class="k-form-hint"></span>').text(about));
			$('<div class="adminDivBlock"></div>').addClass(i % 2 ? "k-alt" : "k-content").append(capRow).appendTo(capFrame);
		});

		if (id) {
			box.append($("<h4></h4>").text("Who has it"));
			if (role.users.length) {
				var ul = $("<ul></ul>").appendTo(box);
				$.each(role.users, function (i, u) { ul.append($("<li></li>").text(u)); });
			} else {
				box.append($("<p></p>").text("Nobody has this role."));
			}
			if (role.groups) {
				box.append($("<p></p>").text("Sign-in Options gives it to " + plural(role.groups, "group", "groups") + "."));
			}
		}

		var buttons = $('<div class="rlButtons"></div>').appendTo(box);
		$('<button type="button" class="k-button k-primary normalFontWeight rlSave"><i class="fontAwesomeIcon fas fa-save"></i>' + (id ? "Save" : "Add the role") + '</button>').on("click", function () { save(role, $(this)); }).appendTo(buttons);
		if (id && !role.builtIn) {
			var del = $('<button type="button" class="k-button normalFontWeight rlDelete"><i class="fontAwesomeIcon fas fa-trash-alt"></i>Delete</button>').appendTo(buttons);
			if (role.users.length || role.groups) {
				del.prop("disabled", true).attr("title", role.users.length ? "Give its users another role in Users first" : "Sign-in Options gives this role to a group");
			} else {
				del.on("click", function () { remove(role); });
			}
		}
		$('<button type="button" class="k-button normalFontWeight">Close</button>').on("click", function () { editWin.close(); }).appendTo(buttons);

		var title = id ? role.name : "Add a role";
		if (editWin) {
			editWin.content(box); editWin.title(title);
		} else {
			editWin = $('<div id="roleEditWindow"></div>').appendTo("body").append(box).kendoWindow({
				title: title, modal: true, width: "<cfoutput>#session.isMobile ? '92%' : '600px'#</cfoutput>", maxHeight: "85%", actions: ["Close"],
				close: function () { var w = editWin; editWin = null; setTimeout(function () { try { w.destroy(); } catch (e) {} }, 0); }
			}).data("kendoWindow");
		}
		editWin.center().open();
	}

	function save(role, btn) {
		var ids = $("#roleEditWindow .rlCapBox:checked").map(function () { return this.value; }).get().join(",");
		btn.prop("disabled", true);
		call("saveRole", { roleId: role.id, roleName: $("#rlName").val(), description: $("#rlDescription").val(), capabilityIds: ids }, function (r) {
			btn.prop("disabled", false);
			if (!r.success) { alert2("Not saved", r.message || "Please try again."); return; }
			galaxieNotify("Saved", r.message, "info");
			drawList(function () { openRole(r.roleId); });
		});
	}

	function remove(role) {
		galaxieConfirm("Delete " + role.name + "?", "Nobody has this role, so nothing else changes.", function () {
			call("deleteRole", { roleId: role.id }, function (r) {
				if (!r.success) { alert2("Not deleted", r.message || "Please try again."); return; }
				galaxieNotify("Deleted", r.message, "info");
				if (editWin) { editWin.close(); }
				drawList();
			});
		});
	}

	$("#rlAddButton").on("click", function () { openRole(0); });
	drawList();
})();
</script>
