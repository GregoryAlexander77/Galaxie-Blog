<!--- Files (window 137, 2026-12-16, owner; the proposal "Galaxie file manager"). Laid out like Kendo's File Manager (a toolbar, a
breadcrumb, folders on the left, files in the middle as a list or tiles, details on the right), built from Kendo Core's Splitter,
ContextMenu and buttons, since the FileManager widget itself is in the paid Kendo UI. Drop files from your computer on the files to
upload them; a zip shows what it would add and replace before it is unzipped. Everything is done by api/Files.cfc; who may change
what, backups and the log are in models/services/FileManager.cfc. Opened from Tools > File Manager.
What a person's role doesn't include isn't shown (2026-12-16, owner): no locked folders, no buttons that only refuse. A hint, or a
callout (the blog's own, blockquote.k-notification-info) when a view would be empty, says what would open it. --->
<cfsilent>
<cfset fmCanAccess = createObject("component", application.modelsComponentPath & ".services.FileManager").init(application.rootDirectoryPath).context().files>
<!--- Where it opens (2026-12-16): a plugin's data folder, when a plugin's card asks (eg. Visitor locations' "Upload it in File Manager"). --->
<cfset fmStart = (structKeyExists(URL, "optArgs") and reFind("^plugins/[A-Za-z][A-Za-z0-9_-]{0,49}/data$", URL.optArgs)) ? URL.optArgs : "">
</cfsilent>
<cfif not fmCanAccess>
<div style="padding: 16px 20px">
	<blockquote class="k-notification-info"><p><b>The File Manager isn't part of your role.</b></p><p>An administrator can add <b>Manage Files</b> to it in Roles.</p></blockquote>
</div>
<cfelse>
<style>
	#fileManagerWindow { padding: 0 !important; }
	#fm { display: flex; flex-direction: column; height: 100%; min-height: 420px; font-size: 14px; }
	#fm .fmBar { display: flex; flex-wrap: wrap; gap: 6px; align-items: center; padding: 8px 10px; border-bottom: 1px solid rgba(128,128,128,.35); }
	#fm .fmBar .k-button { padding: 4px 10px; }
	/* An icon or a file type, then its name: one rule for every such pair (2026-12-16, owner), so the gap never depends on a space in
	   the markup. In a list, the folder's icon is as wide as a file type, so all names start in one column. */
	#fm .fmPair { display: inline-flex; align-items: center; gap: 7px; }
	#fm .fmPair > .fontAwesomeIcon, #fm .fmPair > .fmExt { flex: 0 0 auto; margin: 0; }
	#fm .fmPair > .fmText { min-width: 0; }
	#fm .fmName .fmPair { display: flex; }
	#fm .fmName .fmPair > .fontAwesomeIcon, #fm .fmName .fmPair > .fmExt { box-sizing: border-box; width: 48px; text-align: center; }
	#fm .fmName .fmPair > .fmExt { overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
	#fm .fmBar .fmGap { flex: 1 1 auto; }
	/* The address row (2026-12-16, owner), as in Windows Explorer: back, forward, up, refresh, the path, the search box. */
	#fm:focus { outline: none; }
	#fm .fmNav { position: relative; z-index: 6; display: flex; gap: 4px; align-items: center; padding: 8px 10px; border-bottom: 1px solid rgba(128,128,128,.35); }
	#fm .fmNav .k-button { flex: 0 0 auto; width: 32px; padding: 4px 0; text-align: center; justify-content: center; }
	#fm .fmNav .k-button.fmOff { opacity: .35; cursor: default; }
	#fm .fmNav .fmCrumb { flex: 1 1 auto; min-width: 0; display: flex; align-items: center; overflow: hidden; white-space: nowrap; margin: 0 4px; padding: 0 6px; min-height: 30px; border: 1px solid rgba(128,128,128,.35); border-radius: 4px; font-size: 13px; }
	#fm .fmCrumb a { flex: 0 0 auto; cursor: pointer; text-decoration: none; padding: 3px 6px; border-radius: 3px; }
	#fm .fmCrumb a:last-of-type { flex: 0 1 auto; overflow: hidden; text-overflow: ellipsis; font-weight: 600; }
	#fm .fmCrumb a:hover { background: rgba(128,128,128,.2); }
	#fm .fmCrumb .fmSep { flex: 0 0 auto; opacity: .6; }
	#fm .fmNav input.fmSearch { flex: 0 1 300px; min-width: 200px; height: 32px; box-sizing: border-box; }
	#fm .fmNav .fmFind { display: none; }
	#fm.fmNarrow .fmNav .fmFind { display: inline-block; }
	#fm.fmNarrow .fmNav input.fmSearch { display: none; }
	#fm.fmNarrow.fmSearching .fmNav input.fmSearch { display: block; flex: 1 1 auto; min-width: 0; }
	#fm.fmNarrow.fmSearching .fmNav .fmCrumb { display: none; }
	#fm .fmMore { display: none; position: absolute; top: 100%; min-width: 160px; max-width: 90%; margin: 0; padding: 4px; list-style: none; border: 1px solid rgba(128,128,128,.5); border-radius: 4px; box-shadow: 0 6px 18px rgba(0,0,0,.3); }
	#fm .fmMore li { padding: 6px 10px; border-radius: 3px; cursor: pointer; overflow: hidden; text-overflow: ellipsis; }
	#fm .fmMore li:hover { background: rgba(128,128,128,.25); }
	#fm .fmGroup { display: inline-flex; }
	#fm .fmGroup .k-button { border-radius: 0; }
	#fm .fmGroup .k-button:first-child { border-radius: 4px 0 0 4px; }
	#fm .fmGroup .k-button:last-child { border-radius: 0 4px 4px 0; margin-left: -1px; }
	#fm .fmLevel { padding: 6px 12px; font-size: 13px; border-bottom: 1px solid rgba(128,128,128,.35); display: flex; gap: 10px; align-items: center; flex-wrap: wrap; }
	#fm .fmLevel.fmWhole { background: #c41a10; color: #fff; font-weight: 600; }
	#fm .fmLevel.fmWhole a { color: #fff; }
	#fm #fmSplit { flex: 1 1 auto; min-height: 300px; border: 0; isolation: isolate; }
	#fm .fmPane { overflow: auto; height: 100%; }
	#fm .fmTree ul { list-style: none; margin: 0; padding: 0 0 0 14px; }
	#fm .fmTree > ul { padding: 6px 0; }
	#fm .fmTree li > div { padding: 3px 8px; cursor: pointer; white-space: nowrap; overflow: hidden; text-overflow: ellipsis; border-radius: 3px; }
	#fm .fmTree li > div.k-state-selected { font-weight: 600; }
	#fm .fmTree li > div.fmDropHere { outline: 2px dashed currentColor; }
	#fm .fmTree .fmToggle { display: inline-block; width: 14px; opacity: .7; }
	#fm .fmFolderIcon { color: #e3a21a; }
	#fm .fmTree .fmLocked { opacity: .6; }
	#fm .fmFiles { position: relative; height: 100%; }
	#fm table.fmTable { width: 100%; border-collapse: collapse; }
	#fm table.fmTable th { text-align: left; font-weight: 600; padding: 6px 8px; position: sticky; top: 0; cursor: pointer; white-space: nowrap; }
	#fm table.fmTable td { padding: 5px 8px; border-bottom: 1px solid rgba(128,128,128,.18); white-space: nowrap; }
	#fm table.fmTable td.fmName { white-space: normal; word-break: break-all; }
	#fm table.fmTable tr.fmRow { cursor: default; }
	#fm .fmExt { display: inline-block; min-width: 34px; text-align: center; font-size: 11px; font-weight: 600; border-radius: 3px; padding: 1px 4px; color: #fff; background: #6c757d; }
	#fm .fmExt.code { background: #c41a10; } #fm .fmExt.media { background: #1d6fa8; } #fm .fmExt.refused { background: #555; }
	#fm .fmTiles { display: grid; grid-template-columns: repeat(auto-fill, minmax(120px, 1fr)); gap: 10px; padding: 10px; }
	#fm .fmTile { border: 1px solid rgba(128,128,128,.3); border-radius: 4px; padding: 8px; text-align: center; word-break: break-all; font-size: 12px; cursor: default; }
	#fm .fmTile .fmThumb { height: 70px; display: grid; place-items: center; margin-bottom: 6px; overflow: hidden; }
	#fm .fmTile .fmThumb img { max-width: 100%; max-height: 70px; }
	#fm .fmTile .fmThumb .fontAwesomeIcon { font-size: 34px; opacity: .8; }
	#fm .fmEmpty { padding: 20px; opacity: .75; }
	#fm blockquote { margin: 14px; }
	#fm .fmDrop { display: none; position: absolute; inset: 8px; border: 3px dashed #1d6fa8; border-radius: 8px; background: rgba(29,111,168,.12); z-index: 5; place-items: center; text-align: center; font-size: 18px; font-weight: 600; pointer-events: none; }
	#fm .fmFiles.fmDragging .fmDrop { display: grid; }
	#fm .fmDetails { padding: 12px; font-size: 13px; }
	#fm .fmDetails .fmBig { display: grid; place-items: center; height: 110px; border: 1px solid rgba(128,128,128,.25); border-radius: 4px; margin-bottom: 10px; overflow: hidden; }
	#fm .fmDetails .fmBig img { max-width: 100%; max-height: 110px; }
	#fm .fmDetails dl { display: grid; grid-template-columns: auto minmax(0,1fr); gap: 4px 10px; margin: 0 0 10px; }
	#fm .fmDetails dt { opacity: .7; } #fm .fmDetails dd { margin: 0; word-break: break-all; }
	#fm .fmDetails .k-button { margin: 3px 4px 3px 0; }
	#fm .fmDetails h5 { margin: 12px 0 6px; font-size: 13px; }
	#fm .fmDetails ul { margin: 0; padding-left: 1.1em; }
	#fm .fmStatus { padding: 6px 12px; border-top: 1px solid rgba(128,128,128,.35); font-size: 13px; min-height: 30px; }
	#fm .fmStatus.fmOk { border-left: 4px solid #37b400; } #fm .fmStatus.fmBad { border-left: 4px solid #c41a10; }
	#fm .fmStatus.fmOk { background: rgba(55,180,0,.14); } #fm .fmStatus.fmBad { background: rgba(196,26,16,.14); }
	#fm .fmStatus.fmBusy { border-left: 4px solid #1d6fa8; background: rgba(29,111,168,.14); }
	#fm .fmStatus.fmBusy::before { content: ""; display: inline-block; width: 11px; height: 11px; margin-right: 8px; vertical-align: -1px; border: 2px solid currentColor; border-right-color: transparent; border-radius: 50%; animation: fmSpin .8s linear infinite; }
	@keyframes fmSpin { to { transform: rotate(360deg); } }
	#fm .fmProgress { height: 4px; background: #1d6fa8; width: 0; transition: width .2s; }
	/* The window's own panels (a code, a zip's preview, settings, backups, the log): over the files, inside the window. */
	#fm .fmModal { display: none; position: absolute; inset: 0; z-index: 20; background: rgba(0,0,0,.35); }
	#fm .fmModal.fmOpen { display: grid; place-items: center; }
	#fm .fmPanel { width: min(760px, 94%); max-height: 88%; overflow: auto; border-radius: 6px; padding: 16px 18px; box-shadow: 0 10px 30px rgba(0,0,0,.35); }
	#fm .fmPanel h4 { margin: 0 0 10px; }
	#fm .fmPanel .fmButtons { display: flex; gap: 8px; flex-wrap: wrap; margin-top: 14px; justify-content: flex-end; }
	#fm .fmPanel table { width: 100%; border-collapse: collapse; font-size: 13px; }
	#fm .fmPanel td, #fm .fmPanel th { padding: 4px 6px; border-bottom: 1px solid rgba(128,128,128,.2); text-align: left; vertical-align: top; }
	#fm .fmPanel .fmNew { color: #2a8a00; font-weight: 600; } #fm .fmPanel .fmReplaces { color: #b26b00; font-weight: 600; } #fm .fmPanel .fmRefused { color: #c41a10; font-weight: 600; }
	#fm .fmPanel label.fmChoice { display: block; padding: 8px 10px; border: 1px solid rgba(128,128,128,.35); border-radius: 4px; margin-bottom: 8px; cursor: pointer; }
	#fm .fmPanel label.fmChoice input { margin-right: 8px; }
	#fm .fmPanel input.fmCode { font-size: 18px; letter-spacing: 3px; width: 10em; }
	#fm .fmWrap { position: relative; flex: 1 1 auto; display: flex; flex-direction: column; min-height: 0; overflow: hidden; }
	@media (max-width: 700px) { #fm .fmBar .fmLabel { display: none; } }
</style>
<cfoutput>
<div id="fm" tabindex="-1">
	<div class="fmNav">
		<button type="button" class="k-button" data-nav="back" title="Back (Alt+Left)" aria-label="Back (Alt+Left)"><i class="fontAwesomeIcon fas fa-arrow-left"></i></button>
		<button type="button" class="k-button" data-nav="forward" title="Forward (Alt+Right)" aria-label="Forward (Alt+Right)"><i class="fontAwesomeIcon fas fa-arrow-right"></i></button>
		<button type="button" class="k-button" data-nav="up" title="Up to the folder above (Alt+Up)" aria-label="Up to the folder above (Alt+Up)"><i class="fontAwesomeIcon fas fa-arrow-up"></i></button>
		<button type="button" class="k-button" data-nav="refresh" title="Refresh this folder (F5)" aria-label="Refresh this folder (F5)"><i class="fontAwesomeIcon fas fa-sync-alt"></i></button>
		<div class="fmCrumb" role="navigation" aria-label="Folder path"></div>
		<input type="search" class="k-textbox fmSearch" placeholder="Search this folder" aria-label="Search this folder">
		<button type="button" class="k-button fmFind" title="Search this folder" aria-label="Search this folder"><i class="fontAwesomeIcon fas fa-search"></i></button>
		<ul class="fmMore k-content"></ul>
	</div>
	<div class="fmBar">
		<button type="button" class="k-button fmPair" data-act="newFolder" title="A new folder here"><i class="fontAwesomeIcon fas fa-folder-plus"></i><span class="fmText fmLabel">New Folder</span></button>
		<button type="button" class="k-button k-primary fmPair" data-act="upload" title="Upload files here (or drop them on the files)"><i class="fontAwesomeIcon fas fa-upload"></i><span class="fmText fmLabel">Upload</span></button>
		<button type="button" class="k-button fmPair" data-act="download" title="Download what is picked, or this whole folder when nothing is picked. Folders and several files come as a zip."><i class="fontAwesomeIcon fas fa-download"></i><span class="fmText fmLabel">Download</span></button>
		<button type="button" class="k-button fmPair" data-act="rename" title="Rename the file or folder picked"><i class="fontAwesomeIcon fas fa-i-cursor"></i><span class="fmText fmLabel">Rename</span></button>
		<button type="button" class="k-button fmPair" data-act="delete" title="Delete what is picked (files are backed up first)"><i class="fontAwesomeIcon fas fa-trash-alt"></i><span class="fmText fmLabel">Delete</span></button>
		<button type="button" class="k-button fmPair" data-act="clearCache" title="Clear ColdFusion's template cache for the files or folders picked"><i class="fontAwesomeIcon fas fa-broom"></i><span class="fmText fmLabel">Clear Cache</span></button>
		<span class="fmGroup">
			<button type="button" class="k-button" data-act="viewTiles" title="Tiles"><i class="fontAwesomeIcon fas fa-th-large"></i></button>
			<button type="button" class="k-button" data-act="viewList" title="List"><i class="fontAwesomeIcon fas fa-list"></i></button>
		</span>
		<span class="fmGap"></span>
		<button type="button" class="k-button fmPair" data-act="backups" data-owner="1" title="Backups and content exports"><i class="fontAwesomeIcon fas fa-history"></i><span class="fmText fmLabel">Backups</span></button>
		<button type="button" class="k-button fmPair" data-act="log" title="Who changed what"><i class="fontAwesomeIcon fas fa-clipboard-list"></i><span class="fmText fmLabel">Log</span></button>
		<button type="button" class="k-button fmPair" data-act="settings" data-owner="1" title="Code uploads: off, the plugins folder, or the whole site"><i class="fontAwesomeIcon fas fa-shield-alt"></i><span class="fmText fmLabel">Settings</span></button>
		<input type="file" class="fmFileInput" multiple style="display:none">
	</div>
	<div class="fmLevel"></div>
	<div class="fmProgress"></div>
	<div class="fmWrap">
		<div id="fmSplit">
			<div class="fmPane fmTree"><ul></ul></div>
			<div class="fmPane fmFiles"><div class="fmDrop"></div><div class="fmView"></div></div>
			<div class="fmPane"><div class="fmDetails"><div class="fmEmpty">Pick a file to see its details.</div></div></div>
		</div>
		<div class="fmModal"><div class="fmPanel k-content"></div></div>
	</div>
	<div class="fmStatus"></div>
	<ul class="fmMenu" style="display:none">
		<li data-act="open">Open</li>
		<li data-act="download">Download</li>
		<li data-act="rename">Rename</li>
		<li data-act="delete">Delete</li>
		<li data-act="clearCache">Clear cache</li>
		<li data-act="copyPath">Copy path</li>
	</ul>
</div>
<script>
(function () {
	var BASE = "#application.baseUrl#";
	var CSRF = "#csrfToken#";
	var API = BASE + "/api/Files.cfc?method=";
	var root = $("##fm");
	var state = { path: "", files: [], folders: [], picked: [], view: "list", back: [], forward: [], loaded: false, uploadFolders: [], sort: "name", asc: true, owner: false, fresh: false, level: {}, search: "", hint: "" };
	try { state.view = localStorage.getItem("galaxieFilesView") || "list"; } catch (e) {}

	function esc(s) { return $("<div>").text(s == null ? "" : String(s)).html(); }
	function size(n) { n = Number(n) || 0; if (n < 1024) { return n + " B"; } if (n < 1048576) { return (n / 1024).toFixed(n < 10240 ? 1 : 0) + " KB"; } return (n / 1048576).toFixed(1) + " MB"; }
	function when(s) { if (!s) { return ""; } var d = new Date(s); return isNaN(d) ? s : d.toLocaleString(); }
	function status(text, ok) { root.find(".fmStatus").text(text || "").toggleClass("fmOk", ok === true).toggleClass("fmBad", ok === false).removeClass("fmBusy"); }
	function progress(pct) { root.find(".fmProgress").css("width", pct ? pct + "%" : 0); }

	function call(method, data, done) {
		$.ajax({
			type: "post", url: API + method, dataType: "json",
			data: $.extend({ csrfToken: CSRF }, data || {}),
			success: function (r) { handle(r, method, data, done); },
			error: function (x) { if (x.status === 403) { createLoginWindow(); } else { done({ success: false, message: "The server could not be reached." }); } }
		});
	}
	// getState also says fresh (with success) when the second step is still in force: that isn't a question.
	// An answer that asks for a fresh second step opens it, and the call is made again once it passes.
	function handle(r, method, data, done) {
		if (r && r.needsTwoStep) { showNeedsTwoStep(r.message); return; }
		if (r && r.fresh && !r.success) { askFresh(function () { call(method, data, done); }); return; }
		done(r || { success: false, message: "No answer." });
	}

	function pair(icon, text) { return "<span class='fmPair'>" + icon + "<span class='fmText'>" + text + "</span></span>"; }   // text: already escaped
	function icon(name, more) { return "<i class='fontAwesomeIcon fas fa-" + name + (more ? " " + more : "") + "'></i>"; }
	/* ---------- The panels inside the window ---------- */
	function openPanel(html) { root.find(".fmPanel").html(html); root.find(".fmModal").addClass("fmOpen"); return root.find(".fmPanel"); }
	function closePanel() { root.find(".fmModal").removeClass("fmOpen"); root.find(".fmPanel").empty(); }
	function confirmPanel(title, text, yes, onYes) {
		var p = openPanel("<h4>" + esc(title) + "</h4><p>" + text + "</p><div class='fmButtons'><button type='button' class='k-button fmNo'>Cancel</button><button type='button' class='k-button k-primary fmYes'>" + esc(yes) + "</button></div>");
		p.find(".fmNo").on("click", closePanel);
		p.find(".fmYes").on("click", function () { closePanel(); onYes(); });
	}
	function promptPanel(title, label, value, yes, onYes) {
		var p = openPanel("<h4>" + esc(title) + "</h4><label>" + esc(label) + "<br><input type='text' class='k-textbox fmPrompt' style='width:100%'></label><div class='fmButtons'><button type='button' class='k-button fmNo'>Cancel</button><button type='button' class='k-button k-primary fmYes'>" + esc(yes) + "</button></div>");
		var input = p.find(".fmPrompt").val(value);
		function go() { var v = $.trim(input.val()); if (v) { closePanel(); onYes(v); } }
		p.find(".fmNo").on("click", closePanel);
		p.find(".fmYes").on("click", go);
		input.on("keydown", function (e) { if (e.key === "Enter") { go(); } }).trigger("focus");
		if (value && value.lastIndexOf(".") > 0) { input[0].setSelectionRange(0, value.lastIndexOf(".")); }
	}
	function showNeedsTwoStep(message) {
		root.find(".fmBar .k-button").prop("disabled", true);
		root.find(".fmView").html("<div class='fmEmpty'><p>" + esc(message) + "</p><p><button type='button' class='k-button k-primary fmProfile'>Open my profile</button></p></div>");
		root.find(".fmProfile").on("click", function () { try { createAdminInterfaceWindow(7); } catch (e) {} });
	}

	/* A fresh second step: a code from the app, or a passkey. Good for 15 minutes. */
	function fromB64url(v) { var s = String(v).replace(/-/g, "+").replace(/_/g, "/"); while (s.length % 4) { s += "="; } var b = atob(s), a = new Uint8Array(b.length); for (var i = 0; i < b.length; i++) { a[i] = b.charCodeAt(i); } return a.buffer; }
	function toB64url(buf) { var a = new Uint8Array(buf), b = ""; for (var i = 0; i < a.length; i++) { b += String.fromCharCode(a[i]); } return btoa(b).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, ""); }
	function askFresh(then) {
		var p = openPanel("<h4>Confirm it's you</h4><p>Changing code files and the code level needs a fresh second step. It lasts 15 minutes. A remembered device doesn't count.</p>"
			+ (state.hasCode ? "<p><label>Code from your authenticator app<br><input type='text' inputmode='numeric' autocomplete='one-time-code' class='k-textbox fmCode' maxlength='12'></label></p>" : "")
			+ "<p class='fmFreshNote' style='color:##c41a10'></p><div class='fmButtons'><button type='button' class='k-button fmNo'>Cancel</button>"
			+ (state.hasPasskey && window.PublicKeyCredential ? "<button type='button' class='k-button fmKey'>" + pair(icon("fingerprint"), "Use a passkey") + "</button>" : "")
			+ (state.hasCode ? "<button type='button' class='k-button k-primary fmYes'>Confirm</button>" : "") + "</div>");
		function passed() { closePanel(); state.fresh = true; status("Confirmed. Code changes are open to you for 15 minutes.", true); then(); }
		function failed(m) { p.find(".fmFreshNote").text(m); }
		p.find(".fmNo").on("click", closePanel);
		p.find(".fmYes").on("click", function () {
			$.ajax({ type: "post", url: API + "freshCode", dataType: "json", data: { csrfToken: CSRF, code: p.find(".fmCode").val() },
				success: function (r) { if (r && r.success) { passed(); } else { failed((r && r.message) || "That code didn't work."); } } });
		});
		p.find(".fmCode").on("keydown", function (e) { if (e.key === "Enter") { p.find(".fmYes").trigger("click"); } }).trigger("focus");
		p.find(".fmKey").on("click", function () {
			$.ajax({ type: "post", url: API + "freshPasskeyOptions", dataType: "json", data: { csrfToken: CSRF } }).then(function (r) {
				if (!r || !r.success) { throw new Error((r && r.message) || "No passkey."); }
				var o = r.options;
				return navigator.credentials.get({ publicKey: { challenge: fromB64url(o.challenge), rpId: o.rpId, timeout: o.timeout, userVerification: "preferred",
					allowCredentials: (o.allowCredentials || []).map(function (id) { return { type: "public-key", id: fromB64url(id) }; }) } });
			}).then(function (cred) {
				return $.ajax({ type: "post", url: API + "freshPasskey", dataType: "json", data: { csrfToken: CSRF, credential: JSON.stringify({
					id: cred.id, clientDataJSON: toB64url(cred.response.clientDataJSON), authenticatorData: toB64url(cred.response.authenticatorData), signature: toB64url(cred.response.signature) }) } });
			}).then(function (r) { if (r && r.success) { passed(); } else { failed((r && r.message) || "That passkey didn't work."); } },
				function (e) { failed(e && e.name === "NotAllowedError" ? "The passkey wasn't used." : ((e && e.message) || "The passkey didn't work.")); });
		});
	}

	/* ---------- Where this person can upload, as links ---------- */
	function folderLinks() { return $.map(state.uploadFolders || [], function (f) { return "<a href='##' data-go='" + esc(f) + "'>" + esc(f) + "</a>"; }).join(", "); }
	function folderClicks(el) { el.find("[data-go]").on("click", function (e) { e.preventDefault(); load($(this).attr("data-go")); }); }
	/* ---------- The code level bar ---------- */
	function drawLevel() {
		var l = state.level || {}, bar = root.find(".fmLevel"), text, where = "";
		if (l.effective === "everywhere") {
			text = "Whole site is on: code can be changed anywhere in the blog until " + (l.wholeSiteUntil ? new Date(l.wholeSiteUntil.replace(" ", "T")).toLocaleTimeString() : "it is turned off") + ".";
		} else if (l.effective === "plugins") {
			text = "Code uploads: the plugins folder only. You can upload to"; where = folderLinks();
		} else {
			text = "Code uploads are off. Pictures, fonts and other media can be uploaded to"; where = folderLinks();
		}
		// Anyone but the owner: only when the level is about something their role includes.
		if (!state.owner) {
			text = "";
			// When they are off, the callout in the plugins folder says so.
			if (state.plugins && l.effective !== "off") { text = "You can upload and change plugins."; }
			if (state.themes && l.effective === "everywhere") { text += (text ? " " : "") + "Styles and scripts in the theme folders can be changed while the owner has Whole site on."; }
		}
		bar.toggle(!!text).toggleClass("fmWhole", state.owner && l.effective === "everywhere").html("<span>" + esc(text) + (where ? " " + where + "." : "") + "</span>" + (state.owner ? " <a href='##' class='fmLevelLink'>" + (l.effective === "everywhere" ? "Turn it off now" : l.effective === "plugins" ? "Settings" : "Turn on code uploads") + "</a>" : ""));
		bar.find(".fmLevelLink").on("click", function (e) { e.preventDefault(); if (l.effective === "everywhere") { setLevel(l.base === "plugins" ? "plugins" : "off"); } else { openSettings(); } });
		folderClicks(bar);
		root.find("[data-owner]").toggle(state.owner);
		fit();
	}
	function loadState(then) {
		call("getState", {}, function (r) {
			if (!r.success) { status(r.message, false); return; }
			state.uploadFolders = r.uploadFolders || []; state.owner = r.owner; state.themes = r.themes; state.plugins = r.plugins; state.fresh = r.fresh; state.level = r.level; state.hasCode = r.hasCode; state.hasPasskey = r.hasPasskey; state.engine = r.engine; state.backupFolder = r.backupFolder;
			drawLevel();
			if (then) { then(); }
		});
	}
	function openSettings() {
		var l = state.level || {};
		var cur = l.effective || "off";
		var choice = function (v, title, text) { return "<label class='fmChoice'><input type='radio' name='fmLevel' value='" + v + "'" + (cur === v ? " checked" : "") + (l.cap && ["off","plugins","everywhere"].indexOf(v) > ["off","plugins","everywhere"].indexOf(l.cap) ? " disabled" : "") + "><b>" + title + "</b><br><span>" + text + "</span></label>"; };
		var p = openPanel("<h4>Code uploads</h4><p>Who changes code: you, the blog's owner. People whose role has Manage Plugins can also change the plugins folder when this is on, and with Whole site on, people with Manage Themes can change styles and scripts in the theme folders. They need a fresh code or passkey too. Pictures, fonts and other media can always be uploaded to the media folders.</p>"
			+ choice("off", "Off", "No .cfm, .cfc, .js or .css files can be changed with the File Manager.")
			+ choice("plugins", "Plugins folder", "Upload and change plugins. The template cache is cleared and the plugins are made again after each upload.")
			+ choice("everywhere", "Whole site", "Change any file of the blog, for a quick fix. It turns itself off after 60 minutes.")
			+ (l.cap && l.cap !== "everywhere" ? "<p>This server's galaxie.ini allows at most: " + esc(l.cap) + ".</p>" : "")
			+ (l.pending ? "<p>A confirmation link for " + esc(l.pending) + " was emailed and is waiting.</p>" : "")
			+ "<p>Turning it up needs a fresh code or passkey, then a click on a link we email to your address. Turning it down is instant.</p>"
			+ "<div class='fmButtons'><button type='button' class='k-button fmNo'>Close</button><button type='button' class='k-button k-primary fmYes'>Save</button></div>");
		p.find(".fmNo").on("click", closePanel);
		p.find(".fmYes").on("click", function () { var v = p.find("input[name=fmLevel]:checked").val(); closePanel(); if (v && v !== cur) { setLevel(v); } });
	}
	function setLevel(v) {
		call("setLevel", { level: v }, function (r) { status(r.message, r.success); loadState(function () { load(state.path); }); });
	}

	/* ---------- Folders on the left ---------- */
	function treeNode(f) {
		var li = $("<li>").attr("data-path", f.path);
		var div = $("<div>").html("<span class='fmToggle'>&##9656;</span>" + pair(icon("folder", "fmFolderIcon"), esc(f.name))).appendTo(li);
		// Only the owner sees folders that can't be changed now: the code switch is theirs. Not dimmed: where files can be uploaded.
		var takes = $.grep(state.uploadFolders || [], function (u) { return u === f.path || u.indexOf(f.path + "/") === 0; }).length > 0;
		if (!f.writable && !takes && state.owner) { div.addClass("fmLocked").attr("title", "Code uploads (Settings) don't reach this folder now"); }
		div.on("click", function (e) { e.stopPropagation(); if ($(e.target).hasClass("fmToggle")) { toggle(li); } else { load(f.path); } });
		dropTarget(div, f.path);
		return li;
	}
	function toggle(li, open) {
		var ul = li.children("ul");
		if (ul.length && open !== true) { ul.remove(); li.find("> div .fmToggle").html("&##9656;"); return; }
		if (ul.length) { return; }
		call("list", { path: li.attr("data-path") }, function (r) {
			if (!r.success) { return; }
			ul = $("<ul>").appendTo(li);
			$.each(r.folders, function (i, f) { ul.append(treeNode(f)); });
			li.find("> div .fmToggle").html(r.folders.length ? "&##9662;" : "&nbsp;");
		});
	}
	function drawTreeRoot() {
		var ul = root.find(".fmTree > ul").empty();
		var top = treeNode({ name: "blog", path: "", writable: true });
		ul.append(top); toggle(top, true);
	}
	function markTree() {
		root.find(".fmTree li > div").removeClass("k-state-selected");
		root.find(".fmTree li").filter(function () { return $(this).attr("data-path") === state.path; }).children("div").addClass("k-state-selected");
	}

	/* ---------- Files in the middle ---------- */
	// how: "back" or "forward" when it comes from the history; anything else is a new step in it.
	function load(path, how) {
		var from = state.path, first = !state.loaded;
		call("list", { path: path }, function (r) {
			if (!r.success) {
				// A folder in the history that is gone now: out of it.
				if (how === "back") { state.back.pop(); } else if (how === "forward") { state.forward.pop(); }
				drawNav(); status(r.message, false); return;
			}
			state.loaded = true;
			if (how === "back") { state.back.pop(); state.forward.push(from); }
			else if (how === "forward") { state.forward.pop(); state.back.push(from); }
			else if (!first && r.path !== from) { state.back.push(from); state.forward = []; }
			state.path = r.path; state.files = r.files; state.folders = r.folders; state.picked = []; state.canAdd = r.canAdd; state.canAddFolder = r.canAddFolder; state.needsFresh = r.needsFresh; state.hint = r.hint || "";
			drawCrumb(); drawFiles(); drawDetails(); markTree();
		});
	}
	function callout(text) { return "<blockquote class='k-notification-info'><p>" + esc(text) + "</p></blockquote>"; }
	// The buttons and menu items that can do something here, for this person. Server: the same rules, whatever is shown.
	function isCode(x) { return x.folder || /^(cfm|cfc|cfml|bx|bxs|bxm)$/i.test(x.ext || ""); }
	function canClear(x) { return state.owner || (state.plugins && x.writable && /^plugins(\/|$)/i.test(x.path)); }
	function drawButtons() {
		var all = items(), some = function (f) { return $.grep(all, f).length > 0; };
		function show(act, on) { root.find(".fmBar [data-act='" + act + "']").toggle(!!on); }
		show("newFolder", state.canAddFolder); show("upload", state.canAdd);
		show("rename", some(function (x) { return x.writable; })); show("delete", some(function (x) { return x.writable; }));
		show("download", some(function (x) { return x.download; }));
		show("clearCache", state.owner || some(function (x) { return isCode(x) && canClear(x); }));
	}
	function drawMenu() {
		var sel = pickedItems(), every = function (f) { return sel.length > 0 && $.grep(sel, f).length === sel.length; };
		function show(act, on) { root.add(document.body).find(".fmMenu [data-act='" + act + "'], .fmMenu[data-act='" + act + "']").toggle(!!on); }
		show("open", sel.length === 1); show("download", every(function (x) { return x.download; }));
		show("rename", sel.length === 1 && sel[0].writable); show("delete", every(function (x) { return x.writable; }));
		show("clearCache", every(function (x) { return isCode(x) && canClear(x); }));
	}
	function drawCrumb() {
		var parts = state.path ? state.path.split("/") : [], html = "<a data-p=''>" + pair(icon("home"), "blog") + "</a>", acc = "";
		$.each(parts, function (i, p) { acc += (acc ? "/" : "") + p; html += (i === 0 ? "<a class='fmDots' title='The folders in between'>&hellip;</a>" : "") + "<span class='fmSep'>&rsaquo;</span><a data-p='" + esc(acc) + "'>" + esc(p) + "</a>"; });
		root.find(".fmCrumb").html(html).find("a[data-p]").on("click", function () { load($(this).attr("data-p")); });
		root.find(".fmDots").on("click", function () { root.find(".fmMore").css("left", this.offsetLeft).toggle(); });
		drawNav(); fitCrumb();
	}
	// A path that doesn't fit: the middle goes into a list behind "...", then the top folder, so the folder you are in always shows.
	function fitCrumb() {
		var bar = root.find(".fmCrumb"), links = bar.find("a[data-p]"), more = bar.find(".fmDots"), hidden = [];
		root.find(".fmMore").hide(); links.show(); bar.find(".fmSep").show(); more.hide();
		if (!bar.is(":visible") || links.length < 2) { return; }
		function tooWide() { var w = 0; bar.children(":visible").each(function () { w += this === links[links.length - 1] ? Math.min(this.scrollWidth + 12, bar.width()) : $(this).outerWidth(true); }); return w > bar.width() + 1; }
		var order = links.slice(1, -1).get().concat(links[0]);
		while (order.length && tooWide()) {
			var a = $(order.shift()); a.hide().next(".fmSep").hide(); hidden.push(a[0]); more.show();
		}
		root.find(".fmMore").empty().append($.map(links.get(), function (a) {
			return hidden.indexOf(a) < 0 ? null : $("<li>").text($(a).text()).on("click", function () { root.find(".fmMore").hide(); load($(a).attr("data-p")); })[0];
		}));
	}
	// Back, forward and up stay where they are and dim when there is nowhere to go.
	function drawNav() {
		var can = { back: state.back.length, forward: state.forward.length, up: !!state.path, refresh: true };
		root.find("[data-nav]").each(function () { var on = !!can[$(this).attr("data-nav")]; $(this).toggleClass("fmOff", !on).attr("aria-disabled", on ? "false" : "true"); });
	}
	function nav(what) {
		if (what === "back" && state.back.length) { load(state.back[state.back.length - 1], "back"); }
		else if (what === "forward" && state.forward.length) { load(state.forward[state.forward.length - 1], "forward"); }
		else if (what === "up" && state.path) { load(state.path.indexOf("/") < 0 ? "" : state.path.substring(0, state.path.lastIndexOf("/"))); }
		else if (what === "refresh") { load(state.path); }
	}
	root.find("[data-nav]").on("click", function () { nav($(this).attr("data-nav")); });
	root.on("keydown", function (e) {
		var typing = $(e.target).is("input, textarea, select"), what = "";
		if (root.find(".fmModal").hasClass("fmOpen")) { return; }
		if (e.altKey && !e.ctrlKey && !e.shiftKey) { what = { ArrowLeft: "back", ArrowRight: "forward", ArrowUp: "up" }[e.key]; }
		else if (e.key === "F5" && !e.ctrlKey && !e.shiftKey) { what = "refresh"; }
		else if (e.key === "Backspace" && !typing && !e.ctrlKey) { what = "back"; }
		if (what) { e.preventDefault(); e.stopPropagation(); nav(what); }
	});
	root.on("click", function (e) { if (!$(e.target).closest(".fmDots, .fmMore").length) { root.find(".fmMore").hide(); } });
	root.find(".fmFind").on("click", function () {
		var on = !root.hasClass("fmSearching"); root.toggleClass("fmSearching", on);
		if (on) { root.find(".fmSearch").trigger("focus"); } else { root.find(".fmSearch").val("").trigger("input"); fitCrumb(); }
	});
	function items() {
		var q = state.search.toLowerCase();
		var list = $.map(state.folders, function (f) { return $.extend({ folder: true }, f); }).concat(state.files);
		if (q) { list = $.grep(list, function (x) { return x.name.toLowerCase().indexOf(q) >= 0; }); }
		list.sort(function (a, b) {
			if (a.folder !== b.folder) { return a.folder ? -1 : 1; }
			var k = state.sort, v = k === "size" ? (a.size || 0) - (b.size || 0) : (k === "modified" ? String(a.modified || "").localeCompare(String(b.modified || "")) : a.name.toLowerCase().localeCompare(b.name.toLowerCase()));
			return state.asc ? v : -v;
		});
		return list;
	}
	function isPicture(x) { return /^(jpg|jpeg|png|gif|webp|avif|bmp|ico)$/i.test(x.ext || ""); }
	function fileUrl(x) { return BASE + "/" + x.path.split("/").map(encodeURIComponent).join("/"); }
	function drawFiles() {
		var view = root.find(".fmView").empty(), list = items();
		drawButtons(); root.find(".fmDrop").text(state.canAdd ? "Drop to upload here" : "You can't upload to this folder");
		if (state.hint) { view.append(callout(state.hint)); }
		if (!list.length && state.hint && !state.search) { return; }
		if (!list.length) { view.html("<div class='fmEmpty'>" + (state.search ? "Nothing here matches." : "This folder is empty." + (state.canAdd ? " Drop files here to upload them." : "")) + "</div>"); return; }
		if (state.view === "tiles") {
			var grid = $("<div class='fmTiles'>").appendTo(view);
			$.each(list, function (i, x) {
				var thumb = x.folder ? "<i class='fontAwesomeIcon fas fa-folder fmFolderIcon'></i>" : (isPicture(x) && x.download ? "<img loading='lazy' alt='' src='" + esc(fileUrl(x)) + "'>" : "<span class='fmExt " + esc(x.kind) + "'>" + esc((x.ext || "").toUpperCase()) + "</span>");
				grid.append(row($("<div class='fmTile fmRow'>").html("<div class='fmThumb'>" + thumb + "</div>" + esc(x.name)), x));
			});
		} else {
			var t = $("<table class='fmTable'><thead><tr class='k-grid-header'><th class='k-header' data-s='name'>Name</th><th class='k-header' data-s='modified'>Date modified</th><th class='k-header' data-s='size'>Size</th></tr></thead><tbody></tbody></table>").appendTo(view);
			t.find("th").on("click", function () { var s = $(this).attr("data-s"); state.asc = state.sort === s ? !state.asc : true; state.sort = s; drawFiles(); });
			$.each(list, function (i, x) {
				var name = pair(x.folder ? icon("folder", "fmFolderIcon") : "<span class='fmExt " + esc(x.kind) + "' title='" + esc(x.ext || "") + "'>" + esc((x.ext || "-").toUpperCase()) + "</span>", esc(x.name));
				t.find("tbody").append(row($("<tr class='fmRow" + (i % 2 ? " k-alt" : "") + "'>").html("<td class='fmName'>" + name + "</td><td>" + (x.folder ? "" : esc(when(x.modified))) + "</td><td>" + (x.folder ? "" : size(x.size)) + "</td>"), x));
			});
		}
	}
	function row(el, x) {
		el.data("item", x).attr("data-path", x.path);
		el.on("click", function (e) { pick(x, e.ctrlKey || e.metaKey, e.shiftKey); });
		el.on("dblclick", function () { if (x.folder) { load(x.path); } });
		if (x.writable) {
			el.attr("draggable", "true").on("dragstart", function (e) {
				if (state.picked.indexOf(x.path) < 0) { pick(x, false, false); }
				e.originalEvent.dataTransfer.setData("text/x-galaxie-files", JSON.stringify(state.picked));
				e.originalEvent.dataTransfer.effectAllowed = "move";
			});
		}
		if (x.folder) { dropTarget(el, x.path); }
		return el;
	}
	function pick(x, add, range) {
		if (range && state.picked.length) {
			var list = items(), a = -1, b = -1;
			$.each(list, function (i, y) { if (y.path === state.picked[state.picked.length - 1]) { a = i; } if (y.path === x.path) { b = i; } });
			if (a >= 0 && b >= 0) { state.picked = $.map(list.slice(Math.min(a, b), Math.max(a, b) + 1), function (y) { return y.path; }); }
		} else if (add) {
			var at = state.picked.indexOf(x.path);
			if (at >= 0) { state.picked.splice(at, 1); } else { state.picked.push(x.path); }
		} else {
			state.picked = [x.path];
		}
		root.find(".fmRow").each(function () { $(this).toggleClass("k-state-selected", state.picked.indexOf($(this).attr("data-path")) >= 0); });
		drawDetails();
	}
	function pickedItems() { var all = state.folders.map(function (f) { return $.extend({ folder: true }, f); }).concat(state.files); return $.grep(all, function (x) { return state.picked.indexOf(x.path) >= 0; }); }

	/* ---------- Details on the right ---------- */
	function drawDetails() {
		var pane = root.find(".fmDetails"), sel = pickedItems();
		if (!sel.length) { pane.html("<div class='fmEmpty'>Pick a file to see its details.<br><br>" + (state.canAdd ? "Drop files on the middle to upload them to <b>" + esc(state.path || "blog") + "</b>." : "") + "</div>"); return; }
		if (sel.length > 1) { pane.html("<p><b>" + sel.length + " picked</b></p><p>The toolbar and the right-click menu work on all of them.</p>"); return; }
		var x = sel[0];
		if (x.folder) { pane.html("<div class='fmBig'><i class='fontAwesomeIcon fas fa-folder fmFolderIcon' style='font-size:48px'></i></div><dl><dt>Folder</dt><dd>" + esc(x.path) + "</dd></dl><button type='button' class='k-button fmOpen'>Open</button>"); pane.find(".fmOpen").on("click", function () { load(x.path); }); return; }
		pane.html("<div class='fmBig'>" + (isPicture(x) && x.download ? "<img alt='' src='" + esc(fileUrl(x)) + "'>" : "<span class='fmExt " + esc(x.kind) + "' style='font-size:20px;padding:6px 10px'>." + esc(x.ext) + "</span>") + "</div>"
			+ "<dl><dt>Name</dt><dd>" + esc(x.name) + "</dd><dt>Size</dt><dd>" + size(x.size) + "</dd><dt>Modified</dt><dd>" + esc(when(x.modified)) + "</dd><dt>Path</dt><dd>" + esc(x.path) + "</dd>"
			+ (x.writable && x.needsFresh ? "<dt>To change it</dt><dd>Confirm it's you first</dd>" : "") + "</dl>"
			+ (x.download ? "<button type='button' class='k-button' data-d='download'>" + pair(icon("download"), "Download") + "</button>" : "")
			+ (isCode(x) && canClear(x) ? "<button type='button' class='k-button' data-d='clearCache'>" + pair(icon("broom"), "Clear cache") + "</button>" : "")
			+ "<div class='fmBackups'></div>");
		pane.find("[data-d]").on("click", function () { act($(this).attr("data-d")); });
		if (state.owner) {
			call("details", { path: x.path }, function (r) {
				if (!r.success || !r.backups.length) { return; }
				var html = "<h5>Earlier copies</h5><ul>";
				$.each(r.backups.slice(0, 10), function (i, b) { html += "<li>" + esc(when(b.created)) + " (" + esc(b.action) + ", " + size(b.size) + ") <a href='##' data-set='" + esc(b.setId) + "'>Restore</a></li>"; });
				pane.find(".fmBackups").html(html + "</ul>").find("a[data-set]").on("click", function (e) { e.preventDefault(); var id = $(this).attr("data-set"); confirmPanel("Restore " + x.name + "?", "The copy from " + esc(when(r.backups[0].created)) + " replaces the file. The file as it is now is backed up first.", "Restore", function () { restore(id, x.path); }); });
			});
		}
	}

	/* ---------- Uploads: the Upload button, or files dropped on the middle or on a folder ---------- */
	function dropTarget(el, path) {
		el.on("dragover", function (e) { e.preventDefault(); e.stopPropagation(); el.addClass("fmDropHere"); })
			.on("dragleave", function () { el.removeClass("fmDropHere"); })
			.on("drop", function (e) {
				e.preventDefault(); e.stopPropagation(); el.removeClass("fmDropHere"); root.find(".fmFiles").removeClass("fmDragging");
				var dt = e.originalEvent.dataTransfer, moving = dt.getData("text/x-galaxie-files");
				if (moving) { moveTo(JSON.parse(moving), path); } else if (dt.files && dt.files.length) { uploadAll(dt.files, path); }
			});
	}
	var files = root.find(".fmFiles"), dragDepth = 0;
	files.on("dragenter", function (e) { if (hasFiles(e)) { dragDepth++; files.addClass("fmDragging"); } })
		.on("dragleave", function () { dragDepth = Math.max(0, dragDepth - 1); if (!dragDepth) { files.removeClass("fmDragging"); } })
		.on("dragover", function (e) { if (hasFiles(e)) { e.preventDefault(); } })
		.on("drop", function (e) { dragDepth = 0; files.removeClass("fmDragging"); if (!hasFiles(e)) { return; } e.preventDefault(); uploadAll(e.originalEvent.dataTransfer.files, state.path); });
	function hasFiles(e) { var t = e.originalEvent.dataTransfer && e.originalEvent.dataTransfer.types; return t && $.inArray("Files", t) >= 0; }
	root.find(".fmFileInput").on("change", function () { if (this.files.length) { uploadAll(this.files, state.path); } this.value = ""; });

	function uploadAll(list, folder) {
		var queue = $.makeArray(list), done = 0, ok = 0, problems = [], zips = [];
		if (!queue.length) { return; }
		if (folder === state.path && !state.canAdd) {
			status("You can't upload to " + (folder || "the top folder") + ".", false);
			if (state.uploadFolders && state.uploadFolders.length) { folderClicks(root.find(".fmStatus").append(" You can upload to " + folderLinks() + ".")); }
			return;
		}
		// A zip is never unzipped straight away: it is listed first (zipPreview), unless you choose to keep it as a zip.
		function next() {
			if (!queue.length) {
				progress(0);
				status(ok + " of " + done + " uploaded" + (problems.length ? ". " + problems.join(" ") : "."), !problems.length);
				load(state.path);
				if (zips.length) { askUnzip(zips); }
				return;
			}
			var f = queue.shift();
			if (/\.zip$/i.test(f.name)) { zips.push({ file: f, folder: folder }); next(); return; }
			send(f, folder, false, function (r) {
				done++;
				if (r.success) { ok++; if (r.cache && r.cache.message) { problems.push(r.cache.message); } followUps(r.cache); }
				else { problems.push(f.name + ": " + r.message); }
				next();
			});
		}
		next();
	}
	function send(f, folder, unzip, cb) {
		// A server's own limit ends a large upload before Files sees it, so this is the only place that can say so.
		var tooLarge = f.size > 18 * 1024 * 1024 ? " It may be larger than the server takes in one upload (ColdFusion's Maximum size of post data, or 30 MB on IIS)." : "";
		var data = new FormData();
		data.append("csrfToken", CSRF); data.append("folder", folder); data.append("unzip", unzip ? "true" : "false"); data.append("file", f, f.name);
		status("Uploading " + f.name + "...");
		var xhr = new XMLHttpRequest();
		xhr.open("POST", API + "upload");
		xhr.upload.onprogress = function (e) { if (e.lengthComputable) { progress(Math.round(e.loaded / e.total * 100)); } };
		xhr.onload = function () {
			var r; try { r = JSON.parse(xhr.responseText); } catch (e) { r = { success: false, message: xhr.status === 403 ? "Your session ran out." : "The server didn't take it." + tooLarge }; }
			if (r.needsTwoStep) { showNeedsTwoStep(r.message); return; }
			if (r.fresh && !r.success) { askFresh(function () { send(f, folder, unzip, cb); }); return; }
			cb(r);
		};
		xhr.onerror = function () { cb({ success: false, message: "The upload didn't reach the server." + tooLarge }); };
		xhr.send(data);
	}
	function askUnzip(zips) {
		var z = zips.shift();
		var p = openPanel("<h4>" + esc(z.file.name) + "</h4><p>Unzip it into <b>" + esc(z.folder || "blog") + "</b>, or keep it as a zip file?</p><div class='fmButtons'><button type='button' class='k-button fmNo'>Cancel</button><button type='button' class='k-button fmKeep'>Keep the zip</button><button type='button' class='k-button k-primary fmYes'>Show what's in it</button></div>");
		function after() { if (zips.length) { askUnzip(zips); } }
		p.find(".fmNo").on("click", function () { closePanel(); after(); });
		p.find(".fmKeep").on("click", function () { closePanel(); send(z.file, z.folder, false, function (r) { status(r.success ? z.file.name + " uploaded." : r.message, r.success); load(state.path); after(); }); });
		p.find(".fmYes").on("click", function () { closePanel(); send(z.file, z.folder, true, function (r) { progress(0); if (!r.success) { status(r.message, false); after(); return; } status(""); zipPreview(z.file.name, r, after); }); });
	}
	function zipPreview(name, r, after) {
		var counts = { "new": 0, replaces: 0, refused: 0 }, rows = "";
		$.each(r.entries, function (i, e) {
			counts[e.status]++;
			rows += "<tr><td>" + (e.status === "refused" ? "" : "<input type='checkbox' checked value='" + esc(e.path) + "'>") + "</td><td>" + esc(e.path) + "</td><td>" + size(e.size) + "</td><td class='" + (e.status === "new" ? "fmNew" : e.status === "replaces" ? "fmReplaces" : "fmRefused") + "'>" + (e.status === "new" ? "New" : e.status === "replaces" ? "Replaces" : "Refused") + "</td><td>" + esc(e.message) + "</td></tr>";
		});
		var p = openPanel("<h4>Unzip " + esc(name) + " into " + esc(r.folder || "blog") + "?</h4><p>" + counts["new"] + " new, " + counts.replaces + " replace files that are there (they are backed up first, together), " + counts.refused + " refused.</p>"
			+ (r.needsFresh ? "<p>Some are code files: you'll be asked to confirm it's you.</p>" : "")
			+ "<table><thead><tr><th></th><th>File</th><th>Size</th><th></th><th></th></tr></thead><tbody>" + rows + "</tbody></table>"
			+ "<div class='fmButtons'><button type='button' class='k-button fmNo'>Cancel</button><button type='button' class='k-button k-primary fmYes'>Unzip</button></div>");
		p.find(".fmNo").on("click", function () { closePanel(); call("zipDiscard", { jobId: r.jobId }, function () {}); after(); });
		p.find(".fmYes").on("click", function () {
			var paths = p.find("input:checked").map(function () { return this.value; }).get();
			closePanel(); status("Unzipping...");
			call("zipApply", { jobId: r.jobId, paths: JSON.stringify(paths) }, function (a) {
				status(a.success ? a.written.length + " files unzipped" + (a.refused.length ? ", " + a.refused.length + " refused" : "") + "." + (a.cache && a.cache.message ? " " + a.cache.message : "") : a.message, a.success && !a.refused.length);
				if (a.success) { followUps(a.cache); }
				load(state.path); after();
			});
		});
	}
	// After code is written: an entity needs the ORM reloaded, Application.cfc a reinitialize. Offered, not done unasked.
	function followUps(c) {
		if (!c) { return; }
		if (c.ormReload && typeof reloadOrmObjects === "function") { confirmPanel("Reload the ORM?", "A file in models/entities changed. Reload how the blog reads its database so it takes effect?", "Reload ORM", function () { reloadOrmObjects(); }); }
		else if (c.reinit && typeof refreshSite === "function") { confirmPanel("Reinitialize the blog?", "Application.cfc changed. Reinitialize the blog so it takes effect?", "Reinitialize", function () { refreshSite(); }); }
	}

	/* ---------- The toolbar and the right-click menu ---------- */
	function act(what) {
		var sel = pickedItems();
		switch (what) {
			case "upload": root.find(".fmFileInput").trigger("click"); break;
			case "newFolder": promptPanel("New folder in " + (state.path || "blog"), "Name", "", "Make it", function (n) { call("makeFolder", { path: state.path, name: n }, function (r) { status(r.success ? "Folder made." : r.message, r.success); load(state.path); drawTreeRoot(); }); }); break;
			case "download": 
				if (sel.length) { download(state.picked); }
				else if (state.path) { download([state.path]); }
				else { confirmPanel("Download the whole blog?", "Nothing is picked, so this makes a zip of every folder listed. It can take a few minutes. To download less, pick files or folders first, or open a folder.", "Download", function () { download([""]); }); }
				break;
			case "rename":
				if (sel.length !== 1) { status("Pick one file or folder to rename.", false); return; }
				promptPanel("Rename " + sel[0].name, "New name", sel[0].name, "Rename", function (n) {
					var dir = sel[0].path.indexOf("/") >= 0 ? sel[0].path.substring(0, sel[0].path.lastIndexOf("/") + 1) : "";
					call("move", { fromPath: sel[0].path, toPath: dir + n }, function (r) { status(r.success ? "Renamed." + (r.cache && r.cache.message ? " " + r.cache.message : "") : r.message, r.success); load(state.path); });
				}); break;
			case "delete":
				if (!sel.length) { status("Pick what to delete.", false); return; }
				confirmPanel("Delete " + (sel.length === 1 ? sel[0].name : sel.length + " items") + "?", "Files are copied to Backups first, so they can be restored. Only empty folders can be deleted.", "Delete", function () {
					call("remove", { paths: JSON.stringify(state.picked) }, function (r) { status(r.success ? r.removed.length + " deleted" + (r.refused.length ? "; not deleted: " + $.map(r.refused, function (x) { return x.path + " (" + x.message + ")"; }).join(", ") : ".") : r.message, r.success && !r.refused.length); load(state.path); });
				}); break;
			case "clearCache":
				var paths = sel.length ? state.picked : (state.path ? [state.path] : []);
				if (!paths.length) { status("Pick the files or folders to clear (or open a folder).", false); return; }
				status("Clearing...");
				call("clearCache", { paths: JSON.stringify(paths) }, function (r) { status(r.message, r.success); }); break;
			case "viewTiles": case "viewList": state.view = what === "viewTiles" ? "tiles" : "list"; try { localStorage.setItem("galaxieFilesView", state.view); } catch (e) {} drawFiles(); break;
			case "open": if (sel.length === 1 && sel[0].folder) { load(sel[0].path); } else if (sel.length === 1) { window.open(fileUrl(sel[0]), "_blank", "noopener"); } break;
			case "copyPath": if (sel.length && navigator.clipboard) { navigator.clipboard.writeText(sel.map(function (x) { return x.path; }).join("\n")); status("Copied.", true); } break;
			case "settings": openSettings(); break;
			case "backups": openBackups(); break;
			case "log": openLog(); break;
		}
	}
	root.find(".fmBar [data-act]").on("click", function () { act($(this).attr("data-act")); });
	root.find(".fmSearch").on("input", function () { state.search = $(this).val(); drawFiles(); });
	try {
		root.find(".fmMenu").show().kendoContextMenu({
			target: root.find(".fmView"), filter: ".fmRow",
			open: function (e) { var x = $(e.target).data("item"); if (x && state.picked.indexOf(x.path) < 0) { pick(x, false, false); } drawMenu(); },
			select: function (e) { act($(e.item).attr("data-act")); }
		});
	} catch (menuError) {}

	function moveTo(paths, folder) {
		var list = paths.slice(), moved = 0, problems = [];
		(function next() {
			if (!list.length) { status(moved + " moved" + (problems.length ? "; " + problems.join(" ") : "."), !problems.length); load(state.path); return; }
			var p = list.shift(), name = p.split("/").pop();
			if ((folder ? folder + "/" : "") + name === p || folder === p) { next(); return; }
			call("move", { fromPath: p, toPath: (folder ? folder + "/" : "") + name }, function (r) { if (r.success) { moved++; } else { problems.push(name + ": " + r.message); } next(); });
		})();
	}
	function download(paths) {
		var button = root.find(".fmBar [data-act='download']").prop("disabled", true);
		status("Preparing the download..."); root.find(".fmStatus").addClass("fmBusy");
		call("downloadTicket", { paths: JSON.stringify(paths) }, function (r) {
			button.prop("disabled", false);
			if (!r.success) { status(r.message, false); return; }
			// A file doesn't load in the frame. If a page does, it is the server saying why there is no file.
			var frame = $("<iframe style='display:none'>").on("load", function () {
				var said = ""; try { said = $.trim($(this.contentDocument.body).text()); } catch (e) {}
				if (said) { status("The download didn't start: " + said.substring(0, 200), false); }
			}).attr("src", API + "download&ticket=" + encodeURIComponent(r.ticket)).appendTo(document.body);
			setTimeout(function () { frame.remove(); }, 600000);
			status("Downloading " + r.fileName + " (" + size(r.size) + "). Your browser saves it.", true);
		});
	}
	function restore(setId, path) {
		call("restore", { setId: setId, path: path || "" }, function (r) {
			status(r.success ? r.restored.length + " restored" + (r.refused.length ? "; not restored: " + $.map(r.refused, function (x) { return x.path + " (" + x.message + ")"; }).join(", ") : ".") + (r.cache && r.cache.message ? " " + r.cache.message : "") : r.message, r.success && !r.refused.length);
			if (r.success) { followUps(r.cache); }
			load(state.path);
		});
	}

	/* ---------- Backups, the log ---------- */
	function openBackups() {
		call("backups", {}, function (r) {
			if (!r.success) { status(r.message, false); return; }
			var rows = "";
			$.each(r.sets, function (i, s) {
				var names = $.map(s.files, function (f) { return f.path; });
				rows += "<tr><td>" + esc(when(s.created)) + "</td><td>" + esc(s.action) + "<br><small>" + esc(s.user) + "</small></td><td>" + esc(names.slice(0, 4).join(", ")) + (names.length > 4 ? " and " + (names.length - 4) + " more" : "") + "</td><td style='white-space:nowrap'>"
					+ (s.action === "content-export" ? "" : "<button type='button' class='k-button' data-restore='" + esc(s.id) + "'>Restore</button> ") + "<button type='button' class='k-button' data-dl='" + esc(s.id) + "'>Download</button></td></tr>";
			});
			var p = openPanel("<h4>Backups</h4><p>Every file the File Manager replaces, moves or deletes is copied here first, one set for each change. The newest " + r.sets.length + " are listed. They are kept in <code>" + esc(r.folder) + "</code>.</p>"
				+ "<p><button type='button' class='k-button k-primary fmExport'>" + pair(icon("file-export"), "Export the blog's content") + "</button> <button type='button' class='k-button fmImport'>Import content</button></p>"
				+ (rows ? "<table><thead><tr><th>When</th><th>What</th><th>Files</th><th></th></tr></thead><tbody>" + rows + "</tbody></table>" : "<p>No backups yet.</p>")
				+ "<div class='fmButtons'><button type='button' class='k-button fmNo'>Close</button></div>");
			p.find(".fmNo").on("click", closePanel);
			p.find("[data-dl]").on("click", function () { download(["@backups/" + $(this).attr("data-dl")]); });
			p.find("[data-restore]").on("click", function () { var id = $(this).attr("data-restore"); confirmPanel("Restore this set?", "Its files replace the ones there now. Those are backed up first.", "Restore", function () { restore(id, ""); }); });
			p.find(".fmExport").on("click", function () { status("Exporting the content (this can take a while)..."); closePanel(); call("exportContent", {}, function (x) { status(x.message, x.success); if (x.success) { openBackups(); } }); });
			p.find(".fmImport").on("click", function () { closePanel(); try { createAdminInterfaceWindow(41); } catch (e) {} });
		});
	}
	function openLog() {
		call("readLog", {}, function (r) {
			if (!r.success) { status(r.message, false); return; }
			var rows = "";
			$.each(r.rows, function (i, x) { rows += "<tr><td style='white-space:nowrap'>" + esc(when(x.when)) + "</td><td>" + esc(x.user) + "<br><small>" + esc(x.ip) + "</small></td><td>" + esc(x.action) + "</td><td style='word-break:break-all'>" + esc(x.path) + (x.detail ? "<br><small>" + esc(x.detail) + "</small>" : "") + "</td></tr>"; });
			var p = openPanel("<h4>Log</h4>" + (rows ? "<table><thead><tr><th>When</th><th>Who</th><th>What</th><th>Where</th></tr></thead><tbody>" + rows + "</tbody></table>" : "<p>Nothing yet.</p>") + "<div class='fmButtons'><button type='button' class='k-button fmNo'>Close</button></div>");
			p.find(".fmNo").on("click", closePanel);
		});
	}

	/* ---------- Start ---------- */
	// The files get the room (2026-12-16, owner): the folders and the details have a set width, and on a narrow screen they start
	// closed (the arrow on the bar opens them). Sized again when the window is, until someone drags a bar or closes a pane.
	var splitter = null, ownSizes = false, lastWidth = 0;
	function widths() {
		var w = root.find("##fmSplit").width() || 1000;
		return { tree: Math.round(Math.max(170, Math.min(250, w * .2))), details: Math.round(Math.max(220, Math.min(300, w * .24))), showTree: w >= 560, showDetails: w >= 760 };
	}
	function arrange() {
		var w = widths(), panes = root.find("##fmSplit > .fmPane"), now = root.find("##fmSplit").width();
		if (!splitter || ownSizes || !now || now === lastWidth) { return; }
		lastWidth = now;
		splitter.size(panes.eq(0), w.tree + "px"); splitter.size(panes.eq(2), w.details + "px");
		splitter[w.showTree ? "expand" : "collapse"](panes.eq(0)); splitter[w.showDetails ? "expand" : "collapse"](panes.eq(2));
	}
	try {
		var start = widths();
		splitter = root.find("##fmSplit").kendoSplitter({ orientation: "horizontal", panes: [ { size: start.tree + "px", collapsible: true, collapsed: !start.showTree, min: "120px" }, { min: "240px" }, { size: start.details + "px", collapsible: true, collapsed: !start.showDetails, min: "180px" } ] }).data("kendoSplitter");
		root.find("##fmSplit").on("mousedown touchstart keydown", "> .k-splitbar", function () { ownSizes = true; });
	} catch (splitError) { root.find("##fmSplit").css({ display: "grid", gridTemplateColumns: "minmax(0,220px) 1fr minmax(0,300px)" }); }
	function fit() { try { root.toggleClass("fmNarrow", root.width() < 620); fitCrumb(); root.find("##fmSplit").height(root.find(".fmWrap").height()); arrange(); splitter && splitter.resize(true); } catch (e) {} }
	$(window).on("resize", fit);
	$("##fileManagerWindow").closest(".k-window").on("resize", fit);
	loadState(function () { drawTreeRoot(); load(#serializeJSON(fmStart)#); setTimeout(fit, 50); if (!$(document.activeElement).is("input, textarea")) { root[0].focus({ preventScroll: true }); } });
})();
</script>
</cfoutput>
</cfif>
