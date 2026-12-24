<!--- Documents (window 139, 2026-12-17, owner): files for readers to download, in folders, and who can open each. It looks and works like the
File Manager (the same styles, fileManagerStyles.cfm: the address row, the toolbar, folders on the left, files in the middle, details on the
right, drag and drop), but these files are not in the website: see models/services/Documents.cfc. Everything is done by api/Documents.cfc.
Opened from Posts, Pages and Comments > Documents. What can't be done isn't shown. --->
<cfif not application.blog.getDocuments().canManage()>
<div style="padding: 16px 20px">
	<blockquote class="k-notification-info"><p><b>Documents aren't part of your role.</b></p><p>An administrator can add <b>Manage Documents</b> to it in Roles.</p></blockquote>
</div>
<cfelse>
<cfset fmRootId = "docs">
<cfset fmWindowName = "documentsWindow">
<cfinclude template="fileManagerStyles.cfm">
<style>
	#docs .dcWho { white-space: normal; min-width: 110px; }
	#docs .dcWho .fontAwesomeIcon { opacity: .75; }
	#docs .dcRest { opacity: .7; font-size: 12px; }
	#docs table.fmTable td.fmName { word-break: normal; overflow-wrap: anywhere; min-width: 150px; }
	#docs .fmExt.pdf { background: #b3261e; } #docs .fmExt.word { background: #1d5fa8; } #docs .fmExt.sheet { background: #1f7a45; } #docs .fmExt.slides { background: #b3541e; }
	#docs .fmPanel label.dcField { display: block; margin: 0 0 12px; }
	#docs .fmPanel label.dcField .k-textbox { width: 100%; box-sizing: border-box; margin-top: 4px; }
	#docs .dcGroups { margin: 0 0 10px; max-height: 260px; overflow: auto; border: 1px solid rgba(128,128,128,.35); border-radius: 4px; }
	#docs .dcGroups label { display: flex; gap: 8px; align-items: flex-start; padding: 7px 10px; cursor: pointer; }
	#docs .dcGroups label:nth-child(even) { background: rgba(128,128,128,.07); }
	#docs .dcGroups small { display: block; opacity: .75; }
	#docs .dcAdd { display: none; padding: 10px 12px; margin: 8px 0; border: 1px solid rgba(128,128,128,.35); border-radius: 4px; }
	#docs .fmPanel div.dcField { margin: 0 0 12px; } #docs .fmPanel div.dcField label { display: block; margin: 0 0 4px; }
	#docs .dcProblem { color: #c41a10; font-weight: 600; min-height: 1.3em; margin: 8px 0 0; }
	#docs .fmDetails table { width: 100%; border-collapse: collapse; } #docs .fmDetails td { padding: 5px 4px; border-bottom: 1px solid rgba(128,128,128,.2); vertical-align: top; }
	#docs .fmDetails td a { white-space: nowrap; margin-right: 8px; }
	#docs .fmPanel:focus { outline: none; }
	#docs .fmPanel.dcWide { width: min(1000px, 96%); }
</style>
<div id="docs" tabindex="-1">
	<div class="fmNav">
		<button type="button" class="k-button" data-nav="back" title="Back (Alt+Left)" aria-label="Back (Alt+Left)"><i class="fontAwesomeIcon fas fa-arrow-left"></i></button>
		<button type="button" class="k-button" data-nav="forward" title="Forward (Alt+Right)" aria-label="Forward (Alt+Right)"><i class="fontAwesomeIcon fas fa-arrow-right"></i></button>
		<button type="button" class="k-button" data-nav="up" title="Up to the folder above (Alt+Up)" aria-label="Up to the folder above (Alt+Up)"><i class="fontAwesomeIcon fas fa-arrow-up"></i></button>
		<button type="button" class="k-button" data-nav="refresh" title="Refresh this folder (F5)" aria-label="Refresh this folder (F5)"><i class="fontAwesomeIcon fas fa-sync-alt"></i></button>
		<div class="fmCrumb" role="navigation" aria-label="Folder path"></div>
		<input type="search" class="k-textbox fmSearch" maxlength="200" placeholder="Search all documents" aria-label="Search all documents">
		<button type="button" class="k-button fmFind" title="Search all documents" aria-label="Search all documents"><i class="fontAwesomeIcon fas fa-search"></i></button>
	</div>
	<div class="fmBar">
		<button type="button" class="k-button fmPair" data-act="newFolder" title="A new folder here"><i class="fontAwesomeIcon fas fa-folder-plus"></i><span class="fmText fmLabel">New Folder</span></button>
		<button type="button" class="k-button k-primary fmPair" data-act="upload" title="Upload files here (or drop them on the files)"><i class="fontAwesomeIcon fas fa-upload"></i><span class="fmText fmLabel">Upload</span></button>
		<button type="button" class="k-button fmPair" data-act="download" title="Download what is picked"><i class="fontAwesomeIcon fas fa-download"></i><span class="fmText fmLabel">Download</span></button>
		<button type="button" class="k-button fmPair" data-act="access" title="Who can open what is picked"><i class="fontAwesomeIcon fas fa-user-lock"></i><span class="fmText fmLabel">Who Can Open</span></button>
		<button type="button" class="k-button fmPair" data-act="edit" title="The name and description"><i class="fontAwesomeIcon fas fa-i-cursor"></i><span class="fmText fmLabel">Edit</span></button>
		<button type="button" class="k-button fmPair" data-act="delete" title="Delete what is picked"><i class="fontAwesomeIcon fas fa-trash-alt"></i><span class="fmText fmLabel">Delete</span></button>
		<span class="fmGroup">
			<button type="button" class="k-button" data-act="viewTiles" title="Tiles" aria-label="Tiles"><i class="fontAwesomeIcon fas fa-th-large"></i></button>
			<button type="button" class="k-button" data-act="viewList" title="List" aria-label="List"><i class="fontAwesomeIcon fas fa-list"></i></button>
		</span>
		<span class="fmGap"></span>
		<button type="button" class="k-button fmPair" data-act="deleted" title="Files deleted in the last 30 days"><i class="fontAwesomeIcon fas fa-trash-restore"></i><span class="fmText fmLabel">Deleted Files</span></button>
		<button type="button" class="k-button fmPair" data-act="log" title="Who downloaded what"><i class="fontAwesomeIcon fas fa-clipboard-list"></i><span class="fmText fmLabel">Download Log</span></button>
		<button type="button" class="k-button fmPair" data-act="settings" title="The largest file"><i class="fontAwesomeIcon fas fa-cog"></i><span class="fmText fmLabel">Settings</span></button>
		<input type="file" class="fmFileInput" multiple style="display:none">
	</div>
	<div class="fmLevel"></div>
	<div class="fmProgress"></div>
	<div class="fmWrap">
		<div id="fmSplit">
			<div class="fmPane fmTree"><ul></ul></div>
			<div class="fmPane fmFiles"><div class="fmDrop"></div><div class="fmView"></div></div>
			<div class="fmPane"><div class="fmDetails"></div></div>
		</div>
		<div class="fmModal"><div class="fmPanel k-content" role="dialog" aria-modal="true" tabindex="-1"></div></div>
	</div>
	<div class="fmStatus" role="status"></div>
	<ul class="fmMenu" style="display:none">
		<li data-act="open">Open</li>
		<li data-act="download">Download</li>
		<li data-act="access">Who can open it</li>
		<li data-act="edit">Edit</li>
		<li data-act="copyLink">Copy link</li>
		<li data-act="delete">Delete</li>
	</ul>
</div>
<cfoutput><script>var galaxieDocumentsWindow = { base: "#encodeForJavaScript(application.baseUrl)#", site: "#encodeForJavaScript(application.blogHostUrl)#", csrf: "#encodeForJavaScript(csrfToken)#" };</script></cfoutput>
<script>
(function () {
	var BASE = galaxieDocumentsWindow.base, CSRF = galaxieDocumentsWindow.csrf, SITE = galaxieDocumentsWindow.site;
	var API = BASE + "/api/Documents.cfc?method=";
	var root = $("#docs");
	// An item's key is f (folder) or d (document) and its id.
	var state = { folder: 0, path: [], folders: [], files: [], who: "", access: "", picked: [], view: "list", back: [], forward: [], loaded: false, sort: "name", asc: true, search: "", maxMb: 100, kinds: [], server: {}, busy: false };
	try { state.view = localStorage.getItem("galaxieDocumentsView") || "list"; } catch (e) {}

	function esc(s) { return $("<div>").text(s === null || s === undefined ? "" : String(s)).html().replace(/"/g, "&quot;").replace(/'/g, "&#39;"); }
	function size(n) { n = Number(n) || 0; if (n < 1024) { return n + " B"; } if (n < 1048576) { return (n / 1024).toFixed(n < 10240 ? 1 : 0) + " KB"; } return (n / 1048576).toFixed(1) + " MB"; }
	function when(s) { if (!s) { return ""; } var d = new Date(s); return isNaN(d) ? s : d.toLocaleString(); }
	function status(text, ok) { root.find(".fmStatus").text(text || "").toggleClass("fmOk", ok === true).toggleClass("fmBad", ok === false).removeClass("fmBusy"); }
	function busy(text) { status(text); root.find(".fmStatus").addClass("fmBusy"); }
	function progress(pct) { root.find(".fmProgress").css("width", pct ? pct + "%" : 0); }
	function plural(n, one, many) { return n + " " + (n === 1 ? one : many); }
	function call(method, data, done) {
		$.ajax({
			type: "post", url: API + method, dataType: "json", data: $.extend({ csrfToken: CSRF }, data || {}),
			success: function (r) { done(r || { success: false, message: "No answer." }); },
			error: function (x) { if (x.status === 403) { createLoginWindow(); } else { done({ success: false, message: "The server could not be reached." }); } }
		});
	}
	function pair(icon, text) { return "<span class='fmPair'>" + icon + "<span class='fmText'>" + text + "</span></span>"; }   // text: already escaped
	function icon(name, more) { return "<i class='fontAwesomeIcon fas fa-" + name + (more ? " " + more : "") + "'></i>"; }
	function callout(html) { return "<blockquote class='k-notification-info'><p>" + html + "</p></blockquote>"; }
	function kind(ext) { return /^pdf$/.test(ext) ? "pdf" : /^(doc|docx|odt|rtf)$/.test(ext) ? "word" : /^(xls|xlsx|ods|csv)$/.test(ext) ? "sheet" : /^(ppt|pptx|odp)$/.test(ext) ? "slides" : /^(jpe?g|png|gif|webp)$/.test(ext) ? "media" : ""; }
	function badge(x) { return "<span class='fmExt " + kind(x.ext) + "'>" + esc(String(x.ext).toUpperCase()) + "</span>"; }
	function whoIcon(w) { return icon(w === "Everyone" ? "globe" : w === "Admin users only" ? "lock" : w === "Signed-in members" ? "user-check" : "users"); }

	/* ---------- The panels inside the window ---------- */
	function openPanel(html, wide) { root.find(".fmPanel").toggleClass("dcWide", !!wide).html(html).find(".fmNo").on("click", closePanel); root.find(".fmModal").addClass("fmOpen"); return root.find(".fmPanel").trigger("focus"); }   // in focus, so Escape closes the panel and not the window
	function closePanel() { root.find(".fmModal").removeClass("fmOpen"); kendo.destroy(root.find(".fmPanel")); root.find(".fmPanel").empty(); root[0].focus({ preventScroll: true }); }
	function buttons(yes, no) { return "<div class='fmButtons'><button type='button' class='k-button fmNo'>" + (no || "Cancel") + "</button>" + (yes ? "<button type='button' class='k-button k-primary fmYes'>" + esc(yes) + "</button>" : "") + "</div>"; }
	function confirmPanel(title, html, yes, onYes) {
		var p = openPanel("<h4>" + esc(title) + "</h4><p>" + html + "</p>" + buttons(yes));
		p.find(".fmYes").on("click", function () { closePanel(); onYes(); }).trigger("focus");
	}

	/* ---------- Folders on the left ---------- */
	function treeNode(f) {
		var li = $("<li>").attr("data-id", f.id);
		var div = $("<div>").html("<span class='fmToggle'>" + (f.hasFolders ? "&#9656;" : "&nbsp;") + "</span>" + pair(f.id ? icon("folder", "fmFolderIcon") : icon("book"), esc(f.name))).attr("title", f.who ? "Who can open it: " + f.who : "").appendTo(li);
		div.on("click", function (e) { e.stopPropagation(); if ($(e.target).hasClass("fmToggle") && f.hasFolders) { toggle(li); } else { load(f.id); } });
		dropTarget(div, f.id);
		return li;
	}
	function toggle(li, open) {
		var ul = li.children("ul");
		if (ul.length && open !== true) { ul.remove(); li.find("> div .fmToggle").html("&#9656;"); return; }
		if (ul.length) { return; }
		call("list", { folder: li.attr("data-id") }, function (r) {
			if (!r.success || li.children("ul").length) { return; }
			ul = $("<ul>").appendTo(li);
			$.each(r.folders, function (i, f) { ul.append(treeNode(f)); });
			li.find("> div .fmToggle").html(r.folders.length ? "&#9662;" : "&nbsp;");
			markTree();
		});
	}
	function drawTree() {
		var ul = root.find(".fmTree > ul").empty(), top = treeNode({ id: 0, name: "Documents", hasFolders: true });
		ul.append(top); toggle(top, true);
	}
	function markTree() {
		root.find(".fmTree li > div").removeClass("k-state-selected");
		root.find(".fmTree li[data-id='" + state.folder + "'] > div").addClass("k-state-selected");
	}

	/* ---------- Files in the middle ---------- */
	function load(id, how, keep) {
		var from = state.folder, first = !state.loaded;
		id = Number(id) || 0;
		if (state.search) { state.search = ""; root.find(".fmSearch").val(""); }
		call("list", { folder: id }, function (r) {
			if (!r.success) {
				if (how === "back") { state.back.pop(); } else if (how === "forward") { state.forward.pop(); }
				drawNav(); status(r.message, false);
				if (!state.loaded || id === state.folder) { if (id) { load(0); } }
				return;
			}
			state.loaded = true;
			if (how === "back") { state.back.pop(); state.forward.push(from); }
			else if (how === "forward") { state.forward.pop(); state.back.push(from); }
			else if (!first && id !== from) { state.back.push(from); state.forward = []; }
			state.folder = id; state.path = r.path; state.folders = r.folders; state.files = r.documents; state.who = r.who; state.access = r.access;
			var all = allItems();
			state.picked = $.grep(keep || [], function (k) { return $.grep(all, function (x) { return key(x) === k; }).length > 0; });
			drawCrumb(); drawFiles(); drawDetails(); markTree(); drawWho();
		});
	}
	function reload(keep) { var q = state.search; if (q) { search(q, keep); } else { load(state.folder, "", keep === undefined ? state.picked.slice() : keep); } }
	function search(words, keep) {
		call("search", { words: words }, function (r) {
			if (words !== state.search) { return; }
			if (!r.success) { status(r.message, false); return; }
			state.folders = []; state.files = r.documents; state.picked = keep || [];
			drawFiles(); drawDetails(); drawWho();
		});
	}
	function drawWho() {
		var bar = root.find(".fmLevel");
		if (state.search || !state.folder) { bar.hide(); fit(); return; }
		bar.show().html("<span>Who can open this folder: <b>" + esc(state.who) + "</b></span> <a href='#' class='dcChange'>Change</a>");
		bar.find(".dcChange").on("click", function (e) { e.preventDefault(); accessPanel(thisFolder()); });
		fit();
	}
	function thisFolder() { var last = state.path[state.path.length - 1]; return { folder: true, id: state.folder, name: last.name, access: state.access, who: state.who, parent: state.path.length > 1 ? state.path[state.path.length - 2].id : 0 }; }
	function drawCrumb() {
		var html = "<a data-p='0'>" + pair(icon("book"), "Documents") + "</a>";
		$.each(state.path, function (i, p) { html += "<span class='fmSep'>&rsaquo;</span><a data-p='" + p.id + "'>" + esc(p.name) + "</a>"; });
		root.find(".fmCrumb").html(html).find("a[data-p]").on("click", function () { load($(this).attr("data-p")); });
		drawNav();
	}
	function drawNav() {
		var can = { back: state.back.length, forward: state.forward.length, up: !!state.folder, refresh: true };
		root.find("[data-nav]").each(function () { var on = !!can[$(this).attr("data-nav")]; $(this).toggleClass("fmOff", !on).attr("aria-disabled", on ? "false" : "true"); });
	}
	function nav(what) {
		if (what === "back" && state.back.length) { load(state.back[state.back.length - 1], "back"); }
		else if (what === "forward" && state.forward.length) { load(state.forward[state.forward.length - 1], "forward"); }
		else if (what === "up" && state.folder) { load(state.path.length > 1 ? state.path[state.path.length - 2].id : 0); }
		else if (what === "refresh") { reload(); drawTree(); }
	}
	root.find("[data-nav]").on("click", function () { nav($(this).attr("data-nav")); });
	root.on("keydown", function (e) {
		var typing = $(e.target).is("input, textarea, select"), what = "";
		if (root.find(".fmModal").hasClass("fmOpen")) { if (e.key === "Escape") { e.stopPropagation(); root.find(".fmPanel .fmNo").first().trigger("click"); } return; }
		if (e.altKey && !e.ctrlKey && !e.shiftKey) { what = { ArrowLeft: "back", ArrowRight: "forward", ArrowUp: "up" }[e.key]; }
		else if (e.key === "F5" && !e.ctrlKey && !e.shiftKey) { what = "refresh"; }
		else if (e.key === "Backspace" && !typing && !e.ctrlKey) { what = "back"; }
		if (what) { e.preventDefault(); e.stopPropagation(); nav(what); }
	});
	root.find(".fmFind").on("click", function () {
		var on = !root.hasClass("fmSearching"); root.toggleClass("fmSearching", on);
		if (on) { root.find(".fmSearch").trigger("focus"); } else if (state.search) { load(state.folder); }
	});
	var typed = 0;
	root.find(".fmSearch").on("input", function () {
		var q = $.trim($(this).val()); clearTimeout(typed);
		typed = setTimeout(function () { if (q === state.search) { return; } if (q) { state.search = q; search(q); } else { load(state.folder); } }, 250);
	});

	function key(x) { return (x.folder === true ? "f" : "d") + x.id; }
	function allItems() { return $.map(state.folders, function (f) { return $.extend({}, f, { folder: true }); }).concat($.map(state.files, function (d) { return $.extend({}, d, { folder: false, inFolder: d.folder }); })); }
	function items() {
		var list = allItems();
		list.sort(function (a, b) {
			if (a.folder !== b.folder) { return a.folder ? -1 : 1; }
			var k = state.sort, v = k === "size" ? (a.size || 0) - (b.size || 0) : k === "updated" ? String(a.updated || "").localeCompare(String(b.updated || "")) : k === "who" ? a.who.localeCompare(b.who) : a.name.toLowerCase().localeCompare(b.name.toLowerCase());
			return state.asc ? v : -v;
		});
		return list;
	}
	function pickedItems() { return $.grep(allItems(), function (x) { return state.picked.indexOf(key(x)) >= 0; }); }
	function drawButtons() {
		var sel = pickedItems(), docs = $.grep(sel, function (x) { return !x.folder; });
		function show(where, act, on) { where.filter("[data-act='" + act + "']").toggle(!!on); }
		$.each([ root.find(".fmBar [data-act]"), root.add(document.body).find(".fmMenu [data-act]") ], function (i, where) {
			show(where, "newFolder", !state.search); show(where, "upload", !!state.folder && !state.search);
			show(where, "download", docs.length > 0 && docs.length === sel.length);
			show(where, "access", sel.length === 1); show(where, "edit", sel.length === 1); show(where, "delete", sel.length > 0);
			show(where, "open", sel.length === 1 && sel[0].folder); show(where, "copyLink", sel.length === 1 && !sel[0].folder);
		});
	}
	function drawFiles() {
		var view = root.find(".fmView").empty(), list = items();
		drawButtons(); root.find(".fmDrop").text(state.folder && !state.search ? "Drop to upload here" : "Open a folder first");
		if (!list.length) {
			if (state.search) { view.html("<div class='fmEmpty'>No documents match.</div>"); }
			else if (!state.folder) { view.html(callout("<b>Files for your readers to download.</b></p><p>Make a folder first and choose who can open it: everyone, signed-in members, or some groups. Then drop files in it. Nobody gets to a file without being checked, and the Download Log says who downloaded what.</p><p><button type='button' class='k-button k-primary dcFirst'>" + pair(icon("folder-plus"), "New folder") + "</button>")); view.find(".dcFirst").on("click", function () { act("newFolder"); }); }
			else { view.html("<div class='fmEmpty'>This folder is empty. Drop files here to add them. Files up to " + state.maxMb + " MB.</div>"); }
			return;
		}
		if (state.view === "tiles") {
			var grid = $("<div class='fmTiles'>").appendTo(view);
			$.each(list, function (i, x) {
				grid.append(row($("<div class='fmTile fmRow'>").html("<div class='fmThumb'>" + (x.folder ? "<i class='fontAwesomeIcon fas fa-folder fmFolderIcon'></i>" : badge(x)) + "</div>" + esc(x.name) + "<div class='dcRest'>" + esc(x.who) + "</div>"), x));
			});
			return;
		}
		var t = $("<table class='fmTable'><thead><tr class='k-grid-header'><th class='k-header' data-s='name'>Name</th><th class='k-header' data-s='who'>Who can open it</th><th class='k-header' data-s='updated'>Date modified</th><th class='k-header' data-s='size'>Size</th></tr></thead><tbody></tbody></table>").appendTo(view);
		t.find("th").on("click", function () { var s = $(this).attr("data-s"); state.asc = state.sort === s ? !state.asc : true; state.sort = s; drawFiles(); });
		$.each(list, function (i, x) {
			var more = [];
			if (state.search) { more.push(x.path); }
			if (x.description) { more.push(x.description.length > 120 ? x.description.substring(0, 117) + "..." : x.description); }
			var name = pair(x.folder ? icon("folder", "fmFolderIcon") : badge(x), esc(x.name) + (more.length ? "<br><span class='dcRest'>" + esc(more.join(" - ")) + "</span>" : ""));
			t.find("tbody").append(row($("<tr class='fmRow" + (i % 2 ? " k-alt" : "") + "'>").html("<td class='fmName'>" + name + "</td><td class='dcWho'>" + pair(whoIcon(x.who), esc(x.who)) + "</td><td>" + (x.folder ? "" : esc(when(x.updated))) + "</td><td>" + (x.folder ? "" : size(x.size)) + "</td>"), x));
		});
		markPicked();
	}
	function markPicked() { root.find(".fmRow").each(function () { $(this).toggleClass("k-state-selected", state.picked.indexOf($(this).attr("data-key")) >= 0); }); }
	function row(el, x) {
		el.data("item", x).attr("data-key", key(x));
		el.on("click", function (e) { pick(x, e.ctrlKey || e.metaKey, e.shiftKey); });
		el.on("dblclick", function () { if (x.folder) { load(x.id); } else { download([x]); } });
		el.attr("draggable", "true").on("dragstart", function (e) {
			if (state.picked.indexOf(key(x)) < 0) { pick(x, false, false); }
			e.originalEvent.dataTransfer.setData("text/x-galaxie-documents", JSON.stringify(state.picked));
			e.originalEvent.dataTransfer.effectAllowed = "move";
		});
		if (x.folder) { dropTarget(el, x.id); }
		return el;
	}
	function pick(x, add, range) {
		var k = key(x);
		if (range && state.picked.length) {
			var keys = $.map(items(), key), a = keys.indexOf(state.picked[state.picked.length - 1]), b = keys.indexOf(k);
			if (a >= 0 && b >= 0) { state.picked = keys.slice(Math.min(a, b), Math.max(a, b) + 1); }
		} else if (add) {
			var at = state.picked.indexOf(k);
			if (at >= 0) { state.picked.splice(at, 1); } else { state.picked.push(k); }
		} else { state.picked = [k]; }
		markPicked(); drawButtons(); drawDetails();
	}

	/* ---------- Details on the right ---------- */
	function drawDetails() {
		var pane = root.find(".fmDetails"), sel = pickedItems(), x = sel[0];
		if (!sel.length) { pane.html("<div class='fmEmpty'>Pick a file to see its versions and downloads.</div>"); return; }
		if (sel.length > 1) { pane.html("<p><b>" + sel.length + " picked</b></p><p>Drag them to a folder to move them, or use Download or Delete.</p>"); return; }
		if (x.folder) {
			pane.html("<div class='fmBig'><i class='fontAwesomeIcon fas fa-folder fmFolderIcon' style='font-size:48px'></i></div><dl><dt>Folder</dt><dd>" + esc(x.name) + "</dd><dt>Who can open it</dt><dd>" + esc(x.who) + "</dd></dl>"
				+ "<button type='button' class='k-button' data-d='open'>" + pair(icon("folder-open"), "Open") + "</button><button type='button' class='k-button' data-d='access'>" + pair(icon("user-lock"), "Who can open it") + "</button>");
			pane.find("[data-d]").on("click", function () { act($(this).attr("data-d")); });
			return;
		}
		pane.html("<div class='fmBig'><span class='fmExt " + kind(x.ext) + "' style='font-size:20px;padding:6px 10px'>" + esc(x.ext.toUpperCase()) + "</span></div>"
			+ "<dl><dt>Name</dt><dd>" + esc(x.name) + "</dd>" + (x.description ? "<dt>About</dt><dd>" + esc(x.description) + "</dd>" : "") + "<dt>Who can open it</dt><dd>" + esc(x.who) + "</dd><dt>Folder</dt><dd>" + esc(x.path) + "</dd><dt>Size</dt><dd>" + size(x.size) + "</dd><dt>Modified</dt><dd>" + esc(when(x.updated)) + (x.by ? " by " + esc(x.by) : "") + "</dd><dt>Version</dt><dd>" + x.version + "</dd><dt class='dcTimes'></dt><dd class='dcTimesValue'></dd></dl>"
			+ "<button type='button' class='k-button' data-d='download'>" + pair(icon("download"), "Download") + "</button><button type='button' class='k-button' data-d='access'>" + pair(icon("user-lock"), "Who can open it") + "</button><button type='button' class='k-button' data-d='edit'>" + pair(icon("i-cursor"), "Edit") + "</button><button type='button' class='k-button' data-d='copyLink'>" + pair(icon("link"), "Copy link") + "</button><div class='dcVersions'></div>");
		pane.find("[data-d]").on("click", function () { act($(this).attr("data-d")); });
		call("details", { id: x.id }, function (r) {
			if (!r.success || state.picked.length !== 1 || state.picked[0] !== key(x)) { return; }
			pane.find(".dcTimes").text("Downloads");
			pane.find(".dcTimesValue").html(r.downloads ? r.downloads + " <a href='#' class='dcSee'>See who</a>" : "None yet").find(".dcSee").on("click", function (e) { e.preventDefault(); openLog(x); });
			var rows = "";
			$.each(r.versions, function (i, v) {
				rows += "<tr><td><b>" + v.number + "</b></td><td>" + esc(when(v.created)) + "<br><span class='dcRest'>" + esc([size(v.size), v.by, v.note].filter(Boolean).join(", ")) + "</span><br>"
					+ (v.newest ? "<span class='dcRest'>Readers get this one</span>" : "<a href='#' data-v='get' data-id='" + v.id + "'>Download</a><a href='#' data-v='back' data-id='" + v.id + "' data-n='" + v.number + "'>Restore</a><a href='#' data-v='gone' data-id='" + v.id + "' data-n='" + v.number + "'>Delete</a>") + "</td></tr>";
			});
			pane.find(".dcVersions").html("<h5>Versions</h5><table>" + rows + "</table><p class='dcRest'>To add a version, upload a file with the same name to this folder.</p>").find("a[data-v]").on("click", function (e) {
				e.preventDefault();
				var id = $(this).attr("data-id"), n = $(this).attr("data-n"), what = $(this).attr("data-v");
				function after(a) { status(a.message, a.success); reload(); }
				if (what === "get") { fetchFile(x.id, id); }
				else if (what === "back") { confirmPanel("Restore version " + n + "?", "Readers get it again, as the newest version. The versions after it are kept.", "Restore", function () { call("restoreVersion", { id: id }, after); }); }
				else { confirmPanel("Delete version " + n + " for good?", "This version of " + esc(x.name) + " can't be brought back. The other versions stay.", "Delete", function () { call("removeVersion", { id: id }, after); }); }
			});
		});
	}

	/* ---------- Uploads ---------- */
	function dropTarget(el, id) {
		el.on("dragover", function (e) { e.preventDefault(); e.stopPropagation(); el.addClass("fmDropHere"); })
			.on("dragleave", function () { el.removeClass("fmDropHere"); })
			.on("drop", function (e) {
				e.preventDefault(); e.stopPropagation(); el.removeClass("fmDropHere"); dragDepth = 0; root.find(".fmFiles").removeClass("fmDragging");
				var dt = e.originalEvent.dataTransfer, moving = dt.getData("text/x-galaxie-documents");
				if (moving) { moveTo(JSON.parse(moving), id); } else if (dt.files && dt.files.length) { uploadAll(dt.files, id); }
			});
	}
	var pane = root.find(".fmFiles"), dragDepth = 0;
	function hasFiles(e) { var t = e.originalEvent.dataTransfer && e.originalEvent.dataTransfer.types; return t && $.inArray("Files", t) >= 0; }
	pane.on("dragenter", function (e) { if (hasFiles(e)) { dragDepth++; pane.addClass("fmDragging"); } })
		.on("dragleave", function (e) { if (hasFiles(e)) { dragDepth = Math.max(0, dragDepth - 1); if (!dragDepth) { pane.removeClass("fmDragging"); } } })
		.on("dragover", function (e) { if (hasFiles(e)) { e.preventDefault(); } })
		.on("drop", function (e) { dragDepth = 0; pane.removeClass("fmDragging"); if (!hasFiles(e)) { return; } e.preventDefault(); uploadAll(e.originalEvent.dataTransfer.files, state.search ? 0 : state.folder); });
	root.find(".fmFileInput").on("change", function () { if (this.files.length) { uploadAll(this.files, state.folder); } this.value = ""; });

	function uploadAll(list, folder) {
		var queue = $.makeArray(list), ok = [], problems = [], zips = [];
		folder = Number(folder) || 0;
		if (!folder) { status("Open or make a folder first. Files go in a folder, which says who can open them.", false); return; }
		if (state.busy) { status("Wait until the files before these are uploaded.", false); return; }
		// Said before anything is sent.
		queue = $.grep(queue, function (f) {
			var ext = f.name.indexOf(".") > 0 ? f.name.split(".").pop().toLowerCase() : "";
			if (state.kinds.indexOf(ext) < 0) { problems.push(f.name + ": this kind of file can't be added."); return false; }
			if (f.size > state.maxMb * 1048576) { problems.push(f.name + " is " + size(f.size) + ", more than the " + state.maxMb + " MB allowed (Settings)."); return false; }
			if (ext === "zip") { zips.push(f); return false; }
			return true;
		});
		state.busy = true;
		next();
		function next() {
			if (queue.length) { put(queue.shift(), false); return; }
			if (zips.length) { askZip(zips.shift()); return; }
			state.busy = false; progress(0);
			status((ok.length > 3 ? ok.length + " files uploaded." : ok.join(" ")) + (problems.length ? (ok.length ? " " : "") + "Not added: " + problems.join(" ") : ""), problems.length ? false : ok.length ? true : undefined);
			reload(); drawTree();
		}
		function put(f, unzip) { sendFile(f, folder, unzip, function (r) { (r.success ? ok : problems).push(r.message); next(); }); }
		// A zip: kept as it is, or its files put in this folder.
		function askZip(f) {
			var p = openPanel("<h4>" + esc(f.name) + "</h4><p>Keep it as one zip for people to download, or unzip it into this folder? Unzipping adds the kinds of files that are allowed, in the zip's own folders. They can be opened by the same people as this folder.</p><div class='fmButtons'><button type='button' class='k-button fmNo'>Cancel</button><button type='button' class='k-button dcUnzip'>Unzip it</button><button type='button' class='k-button k-primary dcKeep'>Keep the zip</button></div>");
			p.find(".fmNo").on("click", next);
			p.find(".dcUnzip, .dcKeep").on("click", function () { var unzip = $(this).hasClass("dcUnzip"); closePanel(); put(f, unzip); });
		}
	}
	// One file, in parts, so the server's own limit for one request doesn't matter.
	function sendFile(f, folder, unzip, done) {
		busy("Uploading " + f.name + "...");
		call("startUpload", { folder: folder, name: f.name, size: f.size }, function (r) {
			if (!r.success) { done(r); return; }
			var at = 0, number = 1;
			(function part() {
				if (at >= f.size) {
					busy((unzip ? "Unzipping " : "Saving ") + f.name + "...");
					call("finishUpload", { upload: r.upload, unzip: unzip ? "true" : "false" }, done);
					return;
				}
				var piece = f.slice(at, at + r.partSize), data = new FormData(), xhr = new XMLHttpRequest();
				data.append("csrfToken", CSRF); data.append("upload", r.upload); data.append("number", number); data.append("part", piece, "part.part");
				function failed(message) { call("cancelUpload", { upload: r.upload }, function () {}); done({ success: false, message: f.name + ": " + message }); }
				xhr.open("POST", API + "addPart");
				xhr.setRequestHeader("X-Requested-With", "XMLHttpRequest");   // so a session that ran out answers 403
				xhr.upload.onprogress = function (e) { progress(Math.max(1, Math.round((at + e.loaded) / f.size * 100))); };
				xhr.onload = function () {
					var a; try { a = JSON.parse(xhr.responseText); } catch (e) { a = { success: false, message: xhr.status === 403 ? "your session ran out. Sign in again and try once more." : "the server didn't take a part of it." }; }
					if (xhr.status === 403) { createLoginWindow(); }
					if (!a.success) { failed(a.message); return; }
					at += piece.size; number++; part();
				};
				xhr.onerror = function () { failed("the upload didn't reach the server."); };
				xhr.send(data);
			})();
		});
	}

	/* ---------- Moving ---------- */
	function moveTo(keys, folder) {
		var list = keys.slice(), moved = 0, problems = [];
		(function next() {
			if (!list.length) { if (moved || problems.length) { status((moved ? plural(moved, "item", "items") + " moved. " : "") + problems.join(" "), !problems.length); } reload([]); drawTree(); return; }
			var k = list.shift();
			(function send(sure) {
				call("moveItem", { kind: k.charAt(0) === "f" ? "folder" : "document", id: k.substring(1), folder: folder, sure: sure ? "true" : "false" }, function (r) {
					if (r.ask) {
						var p = openPanel("<h4>Other people could open it there</h4><p><b>" + esc(r.name) + "</b></p><dl><dt>Now</dt><dd>" + esc(r.before) + "</dd><dt>There</dt><dd>" + esc(r.after) + "</dd></dl>" + buttons("Move it"));
						p.find(".fmNo").on("click", next);
						p.find(".fmYes").on("click", function () { closePanel(); send(true); });
						return;
					}
					if (r.success) { if (r.message) { moved++; } } else { problems.push(r.message); }
					next();
				});
			})(false);
		})();
	}

	/* ---------- Who can open it ---------- */
	// The choices, for the Access panel and a new folder. x: { folder, id, parent, access }. ready(get): get() gives the value, or false with a message shown.
	function accessFields(holder, x, ready) {
		holder.html("<p>Loading...</p>");
		var isTop = x.folder && !x.parent;
		function build(r, parentWho) {
			var now = x.access || "", picked = /^groups:/.test(now) ? now.substring(7).split(",").filter(Boolean).map(Number) : [];
			var value = picked.length || /^groups:/.test(now) ? "groups" : now;
			function choice(v, title, text) { return "<label class='fmChoice'><input type='radio' name='dcAccess' value='" + v + "'" + (value === v ? " checked" : "") + "><b>" + title + "</b>" + (text ? "<br><span>" + text + "</span>" : "") + "</label>"; }
			var narrow = isTop || parentWho === "Everyone";
			holder.html((isTop ? choice("", "Everyone", "Anyone who visits the site, signed in or not.") : choice("", "The same as its folder", esc(parentWho) + ".")) + (narrow || value === "members" ? choice("members", "Signed-in members", "Anyone with a member account.") : "") + choice("groups", "Members in some groups", isTop ? "" : "Only those who can open its folder too.")
				+ "<div class='dcPick'><div class='dcGroups'></div><div class='dcTools'></div><div class='dcAdd'></div></div>"
				+ "<p class='dcRest'>Admin users can open every document." + (r.membersOn ? "" : " <b>Member accounts are off</b>, so for now only admin users could open it. Turn them on in Blog Options.") + "</p><p class='dcProblem' role='alert'></p>");
			function drawGroups() {
				holder.find(".dcGroups").html(r.groups.length ? $.map(r.groups, function (g) {
					return "<label><input type='checkbox' value='" + g.id + "'" + (picked.indexOf(g.id) >= 0 ? " checked" : "") + "><span>" + esc(g.name) + "<small>" + esc([plural(g.members, "member", "members")].concat(g.rules).join(". ")) + "</small></span></label>";
				}).join("") : "<p style='padding:8px 12px;margin:0'>There are no groups yet.</p>").find("input").on("change", function () { var id = Number(this.value), at = picked.indexOf(id); if (this.checked && at < 0) { picked.push(id); } else if (!this.checked && at >= 0) { picked.splice(at, 1); } });
			}
			function showPick() { holder.find(".dcPick").toggle(holder.find("input[name=dcAccess]:checked").val() === "groups"); holder.find(".dcProblem").text(""); }
			drawGroups(); showPick();
			holder.find("input[name=dcAccess]").on("change", showPick);
			// A group from Windows or Microsoft: a member group with one rule. Needs Manage Users, like Member Groups.
			if (r.mayAddGroups) {
				holder.find(".dcTools").html("<button type='button' class='k-button dcWork'>" + pair(icon("building"), "Use a group from work") + "</button> <a href='#' class='dcMember'>Member Groups</a>");
				holder.find(".dcMember").on("click", function (e) { e.preventDefault(); createAdminInterfaceWindow(132); });
				holder.find(".dcWork").on("click", function () {
					var add = holder.find(".dcAdd"), options = "";
					if (add.is(":visible")) { add.hide(); return; }
					$.each(r.work, function (i, w) { options += "<option value='" + i + "'>" + esc(w.value + " (" + (w.kind === "roles" ? "app role" : "group") + (w.source ? ", " + w.source : "") + ")") + "</option>"; });
					kendo.destroy(add);
					add.html("<p>People are in it as long as their Windows or Microsoft account is. It becomes one of your member groups.</p>"
						+ (options ? "<div class='dcField'><label for='dcSeen'>Groups people have signed in with</label><select id='dcSeen' class='dcSeen' style='width:100%'><option value=''>Pick one, or type it below</option>" + options + "</select></div>" : "<p class='dcRest'>Nobody has signed in with a work account that gives groups yet, so type the name.</p>")
						+ "<label class='dcField'>Group, as the work account names it (Microsoft sends a group's ID unless the app is set to send names)<input type='text' class='k-textbox dcValue' maxlength='255'></label><div class='dcField'><label for='dcKind'>This is</label><select id='dcKind' class='dcKind' style='width:240px;max-width:100%'><option value='groups'>a group</option><option value='roles'>an app role (Microsoft)</option></select></div>"
						+ "<label class='dcField'>Name to show here<input type='text' class='k-textbox dcName' maxlength='100'></label><button type='button' class='k-button k-primary dcSave'>Add group</button>").show();
					// The change of a Kendo dropdown also reaches its select, so these listen there.
					var kind = add.find(".dcKind").kendoDropDownList().data("kendoDropDownList");
					add.find(".dcSeen").kendoDropDownList();
					add.find(".dcSeen").on("change", function () { var w = r.work[this.value]; if (!w) { return; } add.find(".dcValue").val(w.value); kind.value(w.kind); add.find(".dcName").val(w.isId ? "" : w.value); if (w.isId) { add.find(".dcName").attr("placeholder", "This one is an ID: give it a name you'll know").trigger("focus"); } });
					add.find(".dcSave").on("click", function () {
						call("addWorkGroup", { kind: kind.value(), value: add.find(".dcValue").val(), name: add.find(".dcName").val() }, function (a) {
							if (!a.success) { holder.find(".dcProblem").text(a.message); return; }
							holder.find(".dcProblem").text(""); picked.push(Number(a.id)); add.hide();
							call("accessChoices", {}, function (again) { if (again.success) { r = again; drawGroups(); } });
						});
					});
				});
			}
			ready(function () {
				var v = holder.find("input[name=dcAccess]:checked").val();
				if (v === undefined) { holder.find(".dcProblem").text("Choose who can open it."); return false; }
				if (v === "groups") { if (!picked.length) { holder.find(".dcProblem").text("Pick at least one group."); return false; } return "groups:," + picked.join(",") + ","; }
				return v;
			}, function (text) { holder.find(".dcProblem").text(text); });
		}
		call("accessChoices", {}, function (r) {
			if (!r.success) { holder.html("<p class='dcProblem'>" + esc(r.message) + "</p>"); return; }
			if (isTop) { build(r, ""); return; }
			call("list", { folder: x.parent }, function (p) { build(r, p.success ? p.who : "The people who can open its folder"); });
		});
	}
	function accessPanel(x) {
		var p = openPanel("<h4>Who can open " + esc(x.name) + "</h4><div class='dcHolder'></div>" + buttons("Save")), get = null, say = null;
		accessFields(p.find(".dcHolder"), { folder: x.folder, parent: x.folder ? x.parent : x.inFolder, access: x.access }, function (g, s) { get = g; say = s; });
		p.find(".fmYes").on("click", function () {
			var v = get ? get() : false;
			if (v === false) { return; }
			call("setAccess", { kind: x.folder ? "folder" : "document", id: x.id, access: v }, function (r) { if (!r.success) { say(r.message); return; } closePanel(); status(r.message, true); reload(); drawTree(); });
		});
	}

	/* ---------- The toolbar and the right-click menu ---------- */
	function newFolder() {
		var p = openPanel("<h4>New folder" + (state.folder ? " in " + esc(state.path[state.path.length - 1].name) : "") + "</h4><label class='dcField'>Name<input type='text' class='k-textbox dcFolder' maxlength='150'></label><p style='margin:0 0 6px'><b>Who can open it</b></p><div class='dcHolder'></div>" + buttons("Make it")), get = null, say = null;
		// A new folder at the top starts as members only, so nothing is open to everyone by accident.
		accessFields(p.find(".dcHolder"), { folder: true, parent: state.folder, access: state.folder ? "" : "members" }, function (g, s) { get = g; say = s; });
		p.find(".dcFolder").trigger("focus").on("keydown", function (e) { if (e.key === "Enter") { p.find(".fmYes").trigger("click"); } });
		p.find(".fmYes").on("click", function () {
			var v = get ? get() : false, name = $.trim(p.find(".dcFolder").val());
			if (v === false) { return; }
			if (!name) { say("Give the folder a name."); p.find(".dcFolder").trigger("focus"); return; }
			call("saveFolder", { id: 0, parent: state.folder, name: name, access: v }, function (r) { if (!r.success) { say(r.message); return; } closePanel(); status(r.message, true); drawTree(); if (state.folder) { reload([]); } else { load(r.id); } });
		});
	}
	function editPanel(x) {
		var p = openPanel("<h4>" + (x.folder ? "Rename " : "Edit ") + esc(x.name) + "</h4><label class='dcField'>Name<input type='text' class='k-textbox dcNew' maxlength='200'></label>" + (x.folder ? "" : "<label class='dcField'>Description (readers see it, and search looks in it)<textarea class='k-textbox dcAbout' rows='4' maxlength='1000'></textarea></label>") + "<p class='dcProblem' role='alert'></p>" + buttons("Save"));
		var name = p.find(".dcNew").val(x.name).trigger("focus"); p.find(".dcAbout").val(x.description || "");
		if (!x.folder) { name[0].setSelectionRange(0, x.name.lastIndexOf(".")); }
		function go() {
			call(x.folder ? "saveFolder" : "saveDocument", x.folder ? { id: x.id, parent: 0, name: name.val() } : { id: x.id, name: name.val(), description: p.find(".dcAbout").val() }, function (r) {
				if (!r.success) { p.find(".dcProblem").text(r.message); return; }
				closePanel(); status(r.message, true); reload(); if (x.folder) { drawTree(); }
			});
		}
		name.on("keydown", function (e) { if (e.key === "Enter") { go(); } }); p.find(".fmYes").on("click", go);
	}
	function removeItems(sel) {
		var files = $.grep(sel, function (x) { return !x.folder; }).length;
		confirmPanel("Delete " + (sel.length === 1 ? sel[0].name : plural(sel.length, "item", "items")) + "?", (files ? "Readers can't download " + (files === 1 ? "the file" : "the files") + " any more. " + (files === 1 ? "It stays" : "They stay") + " in Deleted Files for 30 days. " : "") + (files < sel.length ? "Only an empty folder can be deleted." : ""), "Delete", function () {
			var list = sel.slice(), gone = 0, problems = [];
			(function next() {
				if (!list.length) { status((gone ? plural(gone, "item", "items") + " deleted. " : "") + problems.join(" "), !problems.length); reload([]); drawTree(); return; }
				var x = list.shift();
				call(x.folder ? "removeFolder" : "removeDocument", { id: x.id }, function (r) { if (r.success) { gone++; } else { problems.push(x.name + ": " + r.message); } next(); });
			})();
		});
	}
	function fetchFile(id, version) {
		var frame = $("<iframe style='display:none'>").on("load", function () {
			// A file doesn't load in the frame. If a page does, it says why there is no file.
			var said = ""; try { said = $.trim($(this.contentDocument.body).find("p").first().text()); } catch (e) {}
			if (said) { status("The download didn't start: " + said, false); }
		}).attr("src", BASE + "/documents/get.cfm?id=" + id + (version ? "&v=" + version : "")).appendTo(document.body);
		setTimeout(function () { frame.remove(); }, 600000);
	}
	function download(list) { $.each(list, function (i, x) { setTimeout(function () { fetchFile(x.id); }, i * 700); }); status("Your browser saves " + (list.length === 1 ? list[0].name : plural(list.length, "file", "files")) + ".", true); }
	function act(what) {
		var sel = pickedItems();
		switch (what) {
			case "open": if (sel.length === 1 && sel[0].folder) { load(sel[0].id); } break;
			case "newFolder": newFolder(); break;
			case "upload": root.find(".fmFileInput").trigger("click"); break;
			case "download": if (sel.length) { download(sel); } break;
			case "access": if (sel.length === 1) { accessPanel(sel[0]); } break;
			case "edit": if (sel.length === 1) { editPanel(sel[0]); } break;
			case "delete": if (sel.length) { removeItems(sel); } break;
			case "copyLink": if (sel.length === 1 && navigator.clipboard) { navigator.clipboard.writeText(SITE + "/documents/get.cfm?id=" + sel[0].id); status("Link copied. Only the people who can open the file can use it.", true); } break;
			case "viewTiles": case "viewList": state.view = what === "viewTiles" ? "tiles" : "list"; try { localStorage.setItem("galaxieDocumentsView", state.view); } catch (e) {} drawFiles(); break;
			case "deleted": openDeleted(); break;
			case "log": openLog(null); break;
			case "settings": openSettings(); break;
		}
	}
	root.find(".fmBar [data-act]").on("click", function () { act($(this).attr("data-act")); });
	try {
		root.find(".fmMenu").show().kendoContextMenu({
			target: root.find(".fmView"), filter: ".fmRow",
			open: function (e) { var x = $(e.target).data("item"); if (x && state.picked.indexOf(key(x)) < 0) { pick(x, false, false); } drawButtons(); },
			select: function (e) { act($(e.item).attr("data-act")); }
		});
	} catch (menuError) {}

	/* ---------- Deleted files, the log, settings ---------- */
	function openDeleted() {
		call("deleted", {}, function (r) {
			if (!r.success) { status(r.message, false); return; }
			var rows = "";
			$.each(r.documents, function (i, d) { rows += "<tr" + (i % 2 ? " class='k-alt'" : "") + "><td>" + esc(d.name) + "<br><span class='dcRest'>" + esc(d.path || "Its folder is gone") + "</span></td><td style='white-space:nowrap'>" + esc(when(d.deleted)) + "</td><td style='white-space:nowrap'><button type='button' class='k-button' data-back='" + d.id + "'>Restore</button> <button type='button' class='k-button' data-gone='" + d.id + "' data-name='" + esc(d.name) + "'>Delete for good</button></td></tr>"; });
			var p = openPanel("<h4>Deleted files</h4><p>Files stay here for 30 days, with all their versions. After that they go for good.</p>" + (rows ? "<table><thead><tr><th>File</th><th>Deleted</th><th></th></tr></thead><tbody>" + rows + "</tbody></table>" : "<p>There are none.</p>") + "<p class='dcProblem' role='alert'></p>" + buttons("", "Close"));
			p.find("[data-back]").on("click", function () { call("restoreDocument", { id: $(this).attr("data-back"), folder: state.folder }, function (a) { if (!a.success) { p.find(".dcProblem").text(a.message); return; } closePanel(); status(a.message, true); reload(); }); });
			p.find("[data-gone]").on("click", function () { var id = $(this).attr("data-gone"), name = $(this).attr("data-name"); confirmPanel("Delete " + name + " for good?", "The file and all its versions are removed from the server. They can't be brought back.", "Delete for good", function () { call("deleteForGood", { id: id }, function (a) { status(a.message, a.success); openDeleted(); }); }); });
		});
	}
	function openLog(x) {
		call("readLog", { id: x ? x.id : 0 }, function (r) {
			if (!r.success) { status(r.message, false); return; }
			var rows = "";
			$.each(r.rows, function (i, l) {
				var who = l.kind === "visitor" ? "Not signed in" : (l.person || l.email || "?") + (l.kind === "admin" ? " (admin user)" : "");
				rows += "<tr" + (i % 2 ? " class='k-alt'" : "") + "><td style='white-space:nowrap'>" + esc(when(l.when)) + "</td><td>" + esc(who) + (l.email && l.email !== l.person ? "<br><span class='dcRest'>" + esc(l.email) + "</span>" : "") + "</td><td>" + (l.outcome === "sent" ? "Downloaded" : "<span class='fmRefused'>Refused</span>") + "</td>" + (x ? "" : "<td>" + esc(l.name) + "<br><span class='dcRest'>" + esc(l.path) + "</span></td>") + "<td>" + l.version + "</td><td>" + esc(l.ip) + "</td></tr>";
			});
			openPanel("<h4>Download log" + (x ? ": " + esc(x.name) : "") + "</h4><p>Every download, and every time a signed-in person was refused. A file that can't be logged isn't sent. The log is kept when a file or a member is deleted.</p>"
				+ (rows ? "<table><thead><tr><th>When</th><th>Who</th><th>Result</th>" + (x ? "" : "<th>File</th>") + "<th>Version</th><th>IP address</th></tr></thead><tbody>" + rows + "</tbody></table>" + (r.rows.length === 500 ? "<p class='dcRest'>The newest 500. The spreadsheet has all of them.</p>" : "") : "<p>Nothing yet.</p>")
				+ "<div class='fmButtons'>" + (rows ? "<a class='k-button' href='" + esc(API + "logCsv&id=" + (x ? x.id : 0)) + "'>" + pair(icon("file-csv"), "Download as a spreadsheet (CSV)") + "</a>" : "") + "<button type='button' class='k-button k-primary fmNo'>Close</button></div>", true);
		});
	}
	function openSettings() {
		var s = state.server || {}, limits = [];
		if (s.engineMb) { limits.push((s.engine || "The server") + ": " + s.engineMb + " MB"); }
		if (s.iisMb) { limits.push("IIS: " + s.iisMb + " MB"); }
		var p = openPanel("<h4>Settings</h4><label class='dcField'>Largest file, in MB<input type='number' class='k-textbox dcMax' min='1' max='2000' style='width:120px;display:block'></label>"
			+ "<p>Files are sent in pieces of " + size(s.partSize) + ", so the server's own limit for one request" + (limits.length ? " (" + esc(limits.join(", ")) + ")" : "") + " doesn't need to change.</p>"
			+ "<p>Kinds of files: " + esc(state.kinds.join(", ")) + ".</p><p class='dcRest'>Stored in " + esc(state.storage || "(the folder couldn't be made)") + (state.insideSite ? ". The blog couldn't make a folder beside the website, so this one is inside it. It has files that tell Apache and IIS to keep it closed, and the stored names can't be guessed, but outside is better: let the web server's account make a folder named galaxieDocuments beside the website's folder." : ", outside the website.") + " Include it in your server's backups.</p><p class='dcProblem' role='alert'></p>" + buttons("Save"));
		p.find(".dcMax").val(state.maxMb);
		p.find(".fmYes").on("click", function () { call("saveSettings", { maxMb: p.find(".dcMax").val() }, function (r) { if (!r.success) { p.find(".dcProblem").text(r.message); return; } closePanel(); status(r.message, true); loadState(function () { drawFiles(); }); }); });
	}
	function loadState(then) {
		call("getState", {}, function (r) {
			if (!r.success) { status(r.message, false); return; }
			state.maxMb = r.maxMb; state.kinds = r.kinds; state.server = r.server; state.storage = r.folder; state.insideSite = r.insideSite;
			root.find(".fmFileInput").attr("accept", "." + r.kinds.join(",."));
			root.find(".fmBar [data-act='upload']").attr("title", "Upload files here, up to " + r.maxMb + " MB each (or drop them on the files)");
			then();
		});
	}

	/* ---------- Start: the panes, as in the File Manager ---------- */
	var splitter = null, ownSizes = false, lastWidth = 0;
	function widths() {
		var w = root.find("#fmSplit").width() || 1000;
		return { tree: Math.round(Math.max(170, Math.min(250, w * .2))), details: Math.round(Math.max(230, Math.min(320, w * .26))), showTree: w >= 560, showDetails: w >= 760 };
	}
	function arrange() {
		var w = widths(), panes = root.find("#fmSplit > .fmPane"), now = root.find("#fmSplit").width();
		if (!splitter || ownSizes || !now || now === lastWidth) { return; }
		lastWidth = now;
		splitter.size(panes.eq(0), w.tree + "px"); splitter.size(panes.eq(2), w.details + "px");
		splitter[w.showTree ? "expand" : "collapse"](panes.eq(0)); splitter[w.showDetails ? "expand" : "collapse"](panes.eq(2));
	}
	try {
		var first = widths();
		splitter = root.find("#fmSplit").kendoSplitter({ orientation: "horizontal", panes: [ { size: first.tree + "px", collapsible: true, collapsed: !first.showTree, min: "120px" }, { min: "240px" }, { size: first.details + "px", collapsible: true, collapsed: !first.showDetails, min: "180px" } ] }).data("kendoSplitter");
		root.find("#fmSplit").on("mousedown touchstart keydown", "> .k-splitbar", function () { ownSizes = true; });
	} catch (splitError) { root.find("#fmSplit").css({ display: "grid", gridTemplateColumns: "minmax(0,220px) 1fr minmax(0,300px)" }); }
	function fit() { try { root.toggleClass("fmNarrow", root.width() < 620); root.find("#fmSplit").height(root.find(".fmWrap").height()); arrange(); if (splitter) { splitter.resize(true); } } catch (e) {} }
	$(window).on("resize", fit);
	$("#documentsWindow").closest(".k-window").on("resize", fit);
	loadState(function () { drawTree(); load(0); setTimeout(fit, 50); if (!$(document.activeElement).is("input, textarea")) { root[0].focus({ preventScroll: true }); } });
})();
</script>
</cfif>
