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
	#pluginsWindow .plState { margin-left: 6px; }
	/* A plugin's details window (2026-12-10, owner): one row per plugin in the list, everything else in here. */
	.plDetails { padding: 4px 6px 8px; }
	.plDetails h4 { margin: 16px 0 6px; }
	.plDetails h4:first-child { margin-top: 0; }
	.plDetails ul { margin: 0 0 14px; padding-left: 1.3em; }
	.plDetails li { margin: 0 0 4px; }
	.plDetails .plFacts { margin: 0; }
	.plDetails blockquote.k-notification-warning, .plDetails blockquote.k-notification-error { margin: 14px 0 0; }
	.plDetails blockquote p { margin: 0; }
	.plDetails .plDetailButtons { display: flex; gap: 6px; flex-wrap: wrap; margin-top: 18px; }
	.plDetails .k-button .fontAwesomeIcon { margin-right: 6px; }
</style>
<cfoutput>
<table class="k-content adminBlocks" width="100%" cellpadding="5" cellspacing="0" border="0" style="table-layout: fixed">
	<colgroup><col style="width: 20%"><col></colgroup>

	<tr data-pl="intro"><td colspan="2" class="#plBlockClass#">
		<h4 class="adminBlockHeading">Plugins</h4>
		A plugin adds something to your blog without changing Galaxie's own files: it can act when something happens (a post goes
		live, a comment comes in), keep its own settings, and answer in the blog's API. Each plugin is a folder in your blog's
		<code>plugins</code> folder, put there by whoever looks after the server; this list shows the ones that are there.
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
				// One row per plugin (2026-12-10, owner): its name, whether it's on, one line, and a button for the details window.
				var row = $('<div class="plRow"></div>');
				var state = p.enabled ? "On" : (p.problem ? "Can't be turned on" : "Off");
				var who = $('<div class="plWho"></div>')
					.append($("<strong></strong>").text(p.title), p.version ? $('<span class="k-form-hint"></span>').text(" " + p.version) : "", $('<span class="k-form-hint plState"></span>').text("(" + state.toLowerCase() + ")"), "<br>");
				if (p.summary || p.description) { who.append($("<span></span>").text(p.summary || p.description)); }
				var buttons = $('<div class="plButtons"></div>');
				$('<button type="button" class="k-button k-primary normalFontWeight plOpen" title="What it does and doesn\'t do, and turning it on or off"><i class="fontAwesomeIcon fas fa-info-circle"></i>Details</button>').on("click", function () { openDetails(p.name); }).appendTo(buttons);
				row.append(who, buttons);
				box.append(row);
			});
			plugins = rows; canManage = !!r.canManage;
			if (detailsFor) { openDetails(detailsFor); }
		});
	}

	// ********************************************************************************************
	//	The details window
	// ********************************************************************************************
	var plugins = [], canManage = false, detailsFor = "", detailsWin = null;

	function list(title, items) {
		if (!items || !items.length) { return $(); }
		var ul = $("<ul></ul>");
		$.each(items, function (i, line) { ul.append($("<li></li>").text(line)); });
		return $("<div></div>").append($("<h4></h4>").text(title), ul);
	}

	function openDetails(name) {
		var p = $.grep(plugins, function (x) { return x.name === name; })[0];
		if (!p) { if (detailsWin) { detailsWin.close(); } return; }
		detailsFor = name;
		var box = $('<div class="plDetails"></div>');
		box.append($("<h4></h4>").text("About it"), $("<p></p>").text(p.description || p.summary || "Its plugin.json doesn't say."));
		box.append(list("What it does", p.does), list("What it doesn't do", p.doesNot), list("What it sends to other sites", p.sends));
		var facts = [];
		if (p.author) { facts.push("By " + p.author + "."); }
		facts.push("Folder: plugins/" + p.name + ".");
		if (p.requires) { facts.push("Needs Galaxie Blog " + p.requires + " or later."); }
		facts.push(p.enabled ? "On" + (p.enabledAt ? " since " + p.enabledAt : "") + (p.enabledBy ? ", turned on by " + p.enabledBy : "") + "." : "Off.");
		var factsBox = $('<p class="plFacts"></p>').text(facts.join(" "));
		if (p.homepage && /^https?:\/\//i.test(p.homepage)) { factsBox.append(" ", $('<a target="_blank" rel="noopener"></a>').attr("href", p.homepage).text("Its web site")); }
		box.append($("<h4></h4>").text("Details"), factsBox);
		if (p.problem) {
			box.append($('<blockquote class="k-notification-error"></blockquote>').append($("<p></p>").append($("<b></b>").text("It can't be turned on. "), document.createTextNode(p.problem))));
		} else if (p.lastError && !p.enabled) {
			box.append($('<blockquote class="k-notification-warning"></blockquote>').append($("<p></p>").append($("<b></b>").text("It was turned off by itself. "), document.createTextNode(p.lastError + (p.lastErrorAt ? " (" + p.lastErrorAt + ")" : "")))));
		}
		if (!p.enabled && !p.problem) {
			box.append($('<blockquote class="k-notification-warning"></blockquote>').append($("<p></p>").text("A plugin runs with all of your blog's rights: it can read and change anything the blog can. Turn it on only if you trust " + (p.author || "whoever wrote it") + " and know what it does.")));
		}
		var buttons = $('<div class="plDetailButtons"></div>').appendTo(box);
		if (canManage) {
			if (p.enabled) {
				$('<button type="button" class="k-button normalFontWeight plTurnOff" title="Turn this plugin off; its settings are kept"><i class="fontAwesomeIcon fas fa-power-off"></i>Turn off</button>').on("click", function () { turnOff(p, $(this)); }).appendTo(buttons);
			} else if (!p.problem) {
				$('<button type="button" class="k-button k-primary normalFontWeight plTurnOn" title="Turn this plugin on"><i class="fontAwesomeIcon fas fa-power-off"></i>Turn on</button>').on("click", function () { turnOn(p, $(this)); }).appendTo(buttons);
			}
		} else {
			buttons.append($('<span class="k-form-hint"></span>').text("Only the blog's owner can turn plugins on and off."));
		}
		if (p.enabled && p.loaded && p.hasAdminPage) {
			$('<button type="button" class="k-button normalFontWeight" title="This plugin\'s own settings"><i class="fontAwesomeIcon fas fa-sliders-h"></i>Settings</button>').on("click", function () { detailsWin.close(); createAdminInterfaceWindow(135, p.name, p.title); }).appendTo(buttons);
		}
		$('<button type="button" class="k-button normalFontWeight">Close</button>').on("click", function () { detailsWin.close(); }).appendTo(buttons);
		var title = p.title + (p.version ? " " + p.version : "");
		if (detailsWin) {
			detailsWin.content(box); detailsWin.title(title);
		} else {
			detailsWin = $('<div id="pluginDetailsWindow"></div>').appendTo("body").append(box).kendoWindow({
				title: title, modal: true, width: "<cfoutput>#session.isMobile ? '92%' : '640px'#</cfoutput>", maxHeight: "85%", actions: ["Close"],
				close: function () { detailsFor = ""; var w = detailsWin; detailsWin = null; setTimeout(function () { try { w.destroy(); } catch (e) {} }, 0); }
			}).data("kendoWindow");
		}
		detailsWin.center().open();
	}

	// The details window says what a plugin may do (the warning above its Turn on button), so turning one on asks nothing more
	// (2026-12-10). The list is drawn again and the window shows the plugin as it is now.
	function turnOn(p, btn) {
		btn.prop("disabled", true);
		call("enablePlugin", { name: p.name }, function (r) {
			btn.prop("disabled", false);
			if (!r.success) { alert2("Not turned on", r.message || "Please try again."); drawList(); return; }
			galaxieNotify("Turned on", p.title + " is on.", "info");
			drawList();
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
