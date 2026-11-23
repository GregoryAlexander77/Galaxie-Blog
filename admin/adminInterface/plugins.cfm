<!--- Plugins (window 134, 2026-11-23, public API design step 4). Lists the plugins in the plugins folder and turns them on and off.
Administrators see the list; only the blog's owner can turn them on and off, unless the owner lets administrators do it. The work is in
models/services/Plugins.cfc; this window calls api/Plugins.cfc. A plugin's own settings page opens in window 135. --->
<cfsilent>
<cfset plBlockClass = HtmlUtilsObj.getKendoClass('')>
</cfsilent>
<style>
	#pluginsWindow .k-button .fontAwesomeIcon { margin-right: 6px; }
	#pluginsWindow .plRow { display: flex; align-items: center; gap: 10px; padding: 10px 4px; border-top: 1px solid rgba(128,128,128,.25); flex-wrap: wrap; }
	#pluginsWindow .plRow:first-child { border-top: none; }
	#pluginsWindow .plWho { flex: 1 1 280px; min-width: 0; }
	#pluginsWindow .plButtons { display: flex; gap: 6px; flex-wrap: wrap; }
	#pluginsWindow .plEmpty { padding: 8px 4px; opacity: .8; }
	#pluginsWindow pre.plCode { white-space: pre-wrap; font-size: 90%; margin: 6px 0 0; }
</style>
<cfoutput>
<table class="k-content adminBlocks" width="100%" cellpadding="5" cellspacing="0" border="0" style="table-layout: fixed">
	<colgroup><col style="width: 20%"><col></colgroup>

	<tr data-pl="intro"><td colspan="2" class="#plBlockClass#">
		<h4 class="adminBlockHeading">Plugins</h4>
		A plugin adds something to your blog without changing Galaxie's own files: it can act when something happens (a post goes
		live, a comment comes in), keep its own settings, and answer in the blog's API. Each plugin is a folder in your blog's
		<code>plugins</code> folder, put there by whoever looks after the server; this list shows the ones that are there. Each one
		is off until you turn it on.
	</td></tr>
	<cfset plBlockClass = HtmlUtilsObj.getKendoClass(plBlockClass)>
	<tr data-pl="list" class="blockSpacer"><td colspan="2" class="#plBlockClass# border"></td></tr>
	<tr data-pl="list"><td colspan="2" class="#plBlockClass#">
		<h4 class="adminBlockHeading">Your plugins</h4>
		<div id="plList"><div class="plEmpty">Loading...</div></div>
	</td></tr>
	<cfset plOwnerClass = HtmlUtilsObj.getKendoClass(plBlockClass)>
	<tr data-pl="owner" class="plOwnerRow blockSpacer" style="display: none"><td colspan="2" class="#plOwnerClass# border"></td></tr>
	<tr data-pl="owner" class="plOwnerRow" style="display: none">
		<td class="#plOwnerClass#" align="right"><input type="checkbox" class="k-checkbox" id="plAdmins"></td>
		<td class="#plOwnerClass#"><label for="plAdmins">Let administrators turn plugins on and off too.</label> <span class="k-form-hint">Only you, the blog's owner, can change this.</span></td>
	</tr>
	<cfset plHelpClass = HtmlUtilsObj.getKendoClass(plOwnerClass)>
	<tr data-pl="help" class="blockSpacer"><td colspan="2" class="#plHelpClass# border"></td></tr>
	<tr data-pl="help"><td colspan="2" class="#plHelpClass#">
		<h4 class="adminBlockHeading">Before you turn one on</h4>
		A plugin runs with all of your blog's rights: it can read and change anything the blog can. Only turn on plugins you trust,
		from someone you know, and only after reading what it does. A plugin that fails when the blog starts is turned off by
		itself, and you get a notice.
	</td></tr>
	<tr data-pl="help"><td colspan="2" class="#plHelpClass#">
		<h4 class="adminBlockHeading">Writing a plugin</h4>
		Copy the <code>example</code> folder, rename it, and change <code>plugin.json</code> and <code>Plugin.cfc</code>.
		<code>plugins/README.md</code> explains everything a plugin can do. The smallest one:
<pre class="plCode">component {
    function onLoad(plugin) {
        plugin.listen("post.published", "onPublished");
    }
    function onPublished(event) {
        // event.data.postId is the post that just went live.
    }
}</pre>
	</td></tr>
</table>
</cfoutput>
<script>
(function () {
	var BASE = "<cfoutput>#application.baseUrl#</cfoutput>";
	var CSRF = "<cfoutput>#csrfToken#</cfoutput>";

	// One color per section, alternating, counting only the sections that are showing (owner's rule).
	function recolor() {
		var color = "k-content";
		$.each(["intro", "list", "owner", "help"], function (i, name) {
			var rows = $('#pluginsWindow tr[data-pl="' + name + '"]').filter(function () { return $(this).css("display") !== "none"; });
			if (!rows.length) { return; }
			rows.children("td").removeClass("k-content k-alt").addClass(color);
			color = color === "k-content" ? "k-alt" : "k-content";
		});
	}

	function call(method, data, done) {
		jQuery.ajax({
			type: "post", url: BASE + "/api/Plugins.cfc?method=" + method, dataType: "json",
			data: $.extend({ csrfToken: CSRF }, data || {}),
			success: function (r) {
				if (typeof r === "string") { try { r = JSON.parse(r); } catch (e) {} }
				done(r && typeof r === "object" ? r : { success: false, message: "Unexpected answer from the server." });
			},
			error: function (jqXHR) { if (jqXHR.status === 403) { createLoginWindow(); } else { done({ success: false, message: "The server could not be reached." }); } }
		});
	}

	function drawList() {
		call("getPlugins", {}, function (r) {
			var box = $("#plList").empty();
			if (!r.success) { box.append($('<div class="plEmpty"></div>').text(r.message || "Couldn't be loaded.")); return; }
			$(".plOwnerRow").toggle(!!r.isOwner);
			$("#plAdmins").prop("checked", !!r.administratorsMayManage);
			recolor();
			var rows = r.plugins || [];
			if (!rows.length) { box.append('<div class="plEmpty">There are no plugins in the plugins folder.</div>'); return; }
			$.each(rows, function (i, p) {
				var row = $('<div class="plRow"></div>');
				var who = $('<div class="plWho"></div>')
					.append($("<strong></strong>").text(p.title), p.version ? $('<span class="k-form-hint"></span>').text(" " + p.version) : "", p.enabled ? ' <span class="k-form-hint">(on)</span>' : "", "<br>");
				if (p.description) { who.append(document.createTextNode(p.description), "<br>"); }
				var by = [];
				if (p.author) { by.push("By " + p.author); }
				by.push("Folder: " + p.name);
				if (p.enabled && p.enabledAt) { by.push("Turned on " + p.enabledAt + (p.enabledBy ? " by " + p.enabledBy : "")); }
				who.append($('<span class="k-form-hint"></span>').text(by.join(". ") + "."));
				if (p.homepage && /^https?:\/\//i.test(p.homepage)) { who.append(" ", $('<a target="_blank" rel="noopener"></a>').attr("href", p.homepage).text("Its web site")); }
				if (p.problem) { who.append("<br>", $('<span></span>').text("Can't be turned on: " + p.problem)); }
				else if (p.lastError && !p.enabled) { who.append("<br>", $('<span class="k-form-hint"></span>').text(p.lastError + (p.lastErrorAt ? " (" + p.lastErrorAt + ")" : ""))); }
				var buttons = $('<div class="plButtons"></div>');
				if (p.enabled && p.loaded && p.hasAdminPage) {
					$('<button type="button" class="k-button normalFontWeight" title="This plugin\'s own settings"><i class="fontAwesomeIcon fas fa-sliders-h"></i>Settings</button>').on("click", function () { createAdminInterfaceWindow(135, p.name, p.title); }).appendTo(buttons);
				}
				if (r.canManage) {
					if (p.enabled) {
						$('<button type="button" class="k-button normalFontWeight" title="Turn this plugin off; its settings are kept"><i class="fontAwesomeIcon fas fa-power-off"></i>Turn off</button>').on("click", function () { turnOff(p, $(this)); }).appendTo(buttons);
					} else if (!p.problem) {
						$('<button type="button" class="k-button k-primary normalFontWeight" title="Turn this plugin on"><i class="fontAwesomeIcon fas fa-power-off"></i>Turn on</button>').on("click", function () { turnOn(p, $(this)); }).appendTo(buttons);
					}
				}
				row.append(who, buttons);
				box.append(row);
			});
		});
	}

	function turnOn(p, btn) {
		galaxieConfirm("Turn on " + p.title + "?", "It will run with all of your blog's rights. Only turn it on if you trust " + (p.author ? p.author : "whoever wrote it") + " and know what it does.", function () {
			btn.prop("disabled", true);
			call("enablePlugin", { name: p.name }, function (r) {
				btn.prop("disabled", false);
				if (!r.success) { alert2("Not turned on", r.message || "Please try again."); drawList(); return; }
				galaxieNotify("Turned on", p.title + " is on.", "info");
				drawList();
			});
		});
	}

	function turnOff(p, btn) {
		btn.prop("disabled", true);
		call("disablePlugin", { name: p.name }, function (r) {
			btn.prop("disabled", false);
			if (!r.success) { alert2("Not turned off", r.message || "Please try again."); return; }
			galaxieNotify("Turned off", p.title + " is off. Its settings are kept.", "info");
			drawList();
		});
	}

	$("#plAdmins").on("change", function () {
		var box = $(this);
		call("setAdministratorsMayManage", { allow: box.prop("checked") }, function (r) {
			if (!r.success) { alert2("Not saved", r.message || "Please try again."); box.prop("checked", !box.prop("checked")); return; }
			galaxieNotify("Saved", box.prop("checked") ? "Administrators can turn plugins on and off." : "Only you can turn plugins on and off.", "info");
		});
	});

	recolor();
	drawList();
})();
</script>
