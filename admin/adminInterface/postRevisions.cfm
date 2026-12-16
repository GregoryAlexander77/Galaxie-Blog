<!--- Revision history (window 130, 2026-11-18, owner: "revision history and backups for posts and pages"). Opened from Edit Post with the
post's id in optArgs. Lists the copies kept each time the post was saved (models/PostRevisions.cfc), newest first. View shows one;
Restore puts its title, description and text back in Edit Post, unsaved: pressing Submit there is what keeps it, and the version it
replaces is already in this list. Autosaves are never here (PostAutosave.cfc).
Compare (step 3, 2026-11-18): Changes on a row shows what that save changed (against the copy below it), and any two checked copies can
be compared (assets/js/galaxieDiff.js). --->
<cfsilent>
<cfscript>
	prPostId = val(URL.optArgs ?: 0);
	prAllowed = structKeyExists(session, "capabilityList") and (listFindNoCase(session.capabilityList, "EditPost") or listFindNoCase(session.capabilityList, "ReleasePost") or application.blog.users.sessionPostRights().ownOnly);
	prPost = prPostId ? application.blog.posts.getPostByPostId(prPostId, true, true) : [];
	// A deleted post's history too (2026-11-18), from Deleted posts and pages: no Restore, and Bring back instead.
	prDeleted = prAllowed and not arrayLen(prPost) and prPostId and application.blog.getPostRevisions().isDeleted(prPostId);
	prList = prAllowed and (arrayLen(prPost) or prDeleted) ? application.blog.getPostRevisions().list(prPostId) : [];
	prBlockClass = HtmlUtilsObj.getKendoClass('');
	prNoun = arrayLen(prPost) and prPost[1]['IsPage'] ? "page" : "post";
	prTitle = arrayLen(prPost) ? prPost[1]['Title'] : (arrayLen(prList) ? prList[1].title : "");
</cfscript>
</cfsilent>
<style>
	#postRevisionsTable td, #postRevisionsTable th { vertical-align: top; border-bottom: 1px solid rgba(128,128,128,.3); }
	<!--- The checkbox column only as wide as the checkbox; the actions column takes what's left, so the others sit together. --->
	#postRevisionsTable .prPickCell { width: 1%; padding-right: 2px; }
	#postRevisionsTable .prActions { width: 100%; }
	#postRevisionsTable td:not(.prActions):not(.prPickCell), #postRevisionsTable th { padding-right: 18px; }
	<!--- On a wider screen each copy is one line; on a phone the columns may wrap. --->
	@media (min-width: 768px) { #postRevisionsTable td, #postRevisionsTable th { white-space: nowrap; } }
	#postRevisionsTable .prActions a { white-space: nowrap; margin-right: 12px; }
	#postRevisionsTable tr.prCurrent td { font-weight: bold; }
	#prDownload { margin-top: 34px; padding: 8px 5px; border-top: 1px solid rgba(128,128,128,.3); border-bottom: 1px solid rgba(128,128,128,.3); }
	<!--- A blank line above the list, where the Autosaves line was. --->
	.prIntroList { margin: 1.2em 0 0.6em 0; padding-left: 22px; }
	.prIntroList li { margin-bottom: 3px; }
	#prView { margin-top: 12px; display: none; }
	#prView iframe { width: 100%; height: 360px; border: 1px solid rgba(128,128,128,.4); background: #fff; }
	#prCompare { margin-top: 12px; display: none; }
	#postRevisionsTable input[type=checkbox] { margin: 0; }
	#prView pre { white-space: pre-wrap; word-break: break-word; max-height: 160px; overflow: auto; border: 1px solid rgba(128,128,128,.4); padding: 8px; }
</style>
<cfoutput>
<cfif not prAllowed>
	<table class="k-content adminBlocks" width="100%" cellpadding="5" cellspacing="0"><tr><td class="#prBlockClass#">You can't see the revision history of posts. Ask an administrator for the Edit Post permission.</td></tr></table>
<cfelseif not arrayLen(prPost) and not prDeleted>
	<table class="k-content adminBlocks" width="100%" cellpadding="5" cellspacing="0"><tr><td class="#prBlockClass#">That #prNoun# no longer exists.</td></tr></table>
<cfelse>
	<table class="k-content adminBlocks" width="100%" cellpadding="5" cellspacing="0">
		<tr><td class="#prBlockClass#">
			<!--- The intro, a blank line, then a list of what each link does (owner 11-19). --->
			<cfif prDeleted>
			<b>#encodeForHtml(prTitle)#</b> was deleted. Its copies are kept for #application.blog.getPostRevisions().keepDays()# days after that.<br>
			<a href="javascript:void(0);" onclick="createAdminInterfaceWindow(131);">Deleted posts and pages</a> can bring it back.
			<cfelse>
			Each time <b>#encodeForHtml(prTitle)#</b> is saved, a copy is kept here, newest first (the newest #application.blog.getPostRevisions().keepCount()#).
			</cfif>
			<cfif not prDeleted or arrayLen(prList) gt 1>
			<ul class="prIntroList">
				<cfif not prDeleted><li><b>Restore</b> puts a copy's title, description and text back in the post editor and closes this window.</li></cfif>
				<cfif arrayLen(prList) gt 1>
				<li><b>Changes</b> shows what that save changed.</li>
				<li>To compare any two copies, check them, then <a href="javascript:void(0);" onclick="prCompareChecked();">compare the two checked</a>.</li>
				</cfif>
			</ul>
			</cfif>
			<cfif not prDeleted><blockquote class="k-notification-info"><p>Restoring saves nothing yet: click Submit in the post editor to keep it.</p></blockquote></cfif>
		</td></tr>
	</table>
	<cfif not arrayLen(prList)>
		<p>There are no copies yet. The first one is kept the next time this #prNoun# is saved.</p>
	<cfelse>
	<table id="postRevisionsTable" class="k-content adminBlocks" width="100%" cellpadding="5" cellspacing="0">
		<tr>
			<th class="#prBlockClass# prPickCell" align="left"></th>
			<th class="#prBlockClass#" align="left">Saved</th>
			<th class="#prBlockClass#" align="left">What</th>
			<th class="#prBlockClass#" align="left">Who</th>
			<th class="#prBlockClass#" align="left">Words</th>
			<th class="#prBlockClass# prActions" align="left"></th>
		</tr>
		<!--- Alternating rows, white (k-content) first. --->
		<cfset prRowClass = "">
		<cfloop from="1" to="#arrayLen(prList)#" index="i">
			<cfscript>
				r = prList[i];
				prRowClass = HtmlUtilsObj.getKendoClass(prRowClass);
			</cfscript>
			<tr<cfif i eq 1> class="prCurrent" title="The #prNoun# as it is now"</cfif>>
				<td class="#prRowClass# prPickCell"><input type="checkbox" class="k-checkbox prPick" value="#r.id#" data-index="#i#" aria-label="Compare this copy"></td>
				<td class="#prRowClass#" style="white-space: nowrap;">#dateFormat(r.date, year(r.date) eq year(now()) ? "mmm d" : "mmm d, yyyy")#, #timeFormat(r.date, "h:mm tt")#</td>
				<td class="#prRowClass#"><cfif r.kind eq "Original">As it was before revision history<cfelse>#encodeForHtml(r.kind)#</cfif><cfif i eq 1 and not prDeleted> (now)</cfif></td>
				<td class="#prRowClass#">#len(r.who) ? encodeForHtml(r.who) : "-"#</td>
				<td class="#prRowClass#">#numberFormat(r.words)#</td>
				<td class="#prRowClass# prActions">
					<a href="javascript:void(0);" onclick="prView(#r.id#);" title="See this copy as it was">View</a><cfif i lt arrayLen(prList)><a href="javascript:void(0);" onclick="prChanges(#r.id#, #prList[i + 1].id#);" title="What changed from the copy before it">Changes</a></cfif><cfif i gt 1 and not prDeleted><a href="javascript:void(0);" onclick="prRestore(#r.id#);" title="Bring this copy back as the current one">Restore</a></cfif>
				</td>
			</tr>
		</cfloop>
	</table>
	</cfif>
	<div id="prCompare"></div>
	<div id="prView">
		<h3 id="prViewHeading" style="margin-bottom: 4px;"></h3>
		<p id="prViewMeta" class="k-form-hint" style="margin-top: 0;"></p>
		<!--- The text in a sandboxed frame: nothing in it runs. --->
		<iframe id="prViewFrame" sandbox="" title="The text of this copy"></iframe>
		<div id="prViewExtras"></div>
	</div>
	<!--- At the very bottom, between two lines (owner 11-19). --->
	<cfif not prDeleted and application.blog.users.sessionMay("EditPost,ReleasePost")>
	<div id="prDownload"><i class="fa-solid fa-floppy-disk"></i>&nbsp;<a href="#application.baseUrl#/api/Posts.cfc?method=exportPostPackage&postId=#prPostId#&csrfToken=#encodeForUrl(csrfToken)#">Download this #prNoun#</a> as a Galaxie Blog package (a .zip) to keep a copy or move it to another Galaxie blog with Backup, Import and Export.</div>
	</cfif>
</cfif>
</cfoutput>
<script src="<cfoutput>#application.baseUrl#</cfoutput>/assets/js/galaxieDiff.js?v=20261118"></script>
<script>
	var prPostId = <cfoutput>#prPostId#</cfoutput>;
	var prCsrf = "<cfoutput>#csrfToken#</cfoutput>";
	function prGet(revisionId, then) {
		$.ajax({ type: "post", url: "<cfoutput>#application.baseUrl#</cfoutput>/api/Posts.cfc?method=getPostRevision",
			data: { csrfToken: prCsrf, postId: prPostId, revisionId: revisionId }, dataType: "json" })
			.done(function (r) {
				if (typeof r === "string") { try { r = JSON.parse(r); } catch (e) {} }
				if (r && r.success) { then(r); }
				else { kendo.ui.ExtAlertDialog.show({ title: "Not found", message: "That copy is no longer there.", icon: "k-ext-warning", width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>" }); }
			})
			.fail(function (x) { if (x.status === 403) { createLoginWindow(); } });
	}
	function prView(revisionId) {
		prGet(revisionId, function (r) {
			$("#prViewHeading").text(r.title || "(no title)");
			var meta = r.when + " (" + (r.kind === "Original" ? "as it was before revision history" : r.kind) + ")";
			if (r.categories && r.categories.length) { meta += " · Categories: " + r.categories.join(", "); }
			if (r.tags && r.tags.length) { meta += " · Tags: " + r.tags.join(", "); }
			$("#prViewMeta").text(meta);
			document.getElementById("prViewFrame").srcdoc = '<!doctype html><meta charset="utf-8"><body style="font-family: sans-serif; padding: 8px;">'
				+ (r.description ? '<p style="color:#555"><i>' + $("<div>").text(r.description).html() + '</i></p><hr>' : '') + (r.body || '') + '</body>';
			var extras = $("#prViewExtras").empty();
			[["Post header", r.header], ["CSS", r.css], ["JavaScript", r.javaScript]].forEach(function (x) {
				if (x[1]) { extras.append($("<h4></h4>").text(x[0])).append($("<pre></pre>").text(x[1])); }
			});
			$("#prCompare").hide();
			$("#prView").show();
			prScrollTo("prView");
		});
	}
	<!--- Scrolls only this window to a part of it (scrollIntoView would move the admin page behind it too). --->
	function prScrollTo(id) {
		var win = $("#postRevisionsWindow"), el = $("#" + id);
		if (win.length && el.length) { win.animate({ scrollTop: win.scrollTop() + el.position().top - 10 }, 300); }
	}
	function prLabel(r) { return r.when + " (" + (r.kind === "Original" ? "as it was before revision history" : r.kind.toLowerCase()) + ")"; }
	function prShowCompare(olderId, newerId) {
		prGet(olderId, function (older) {
			prGet(newerId, function (newer) {
				$("#prView").hide();
				galaxieDiff.show("#prCompare", older, newer, prLabel(older), prLabel(newer));
				prScrollTo("prCompare");
			});
		});
	}
	<!--- What one save changed: this copy against the one before it. --->
	function prChanges(revisionId, olderId) { prShowCompare(olderId, revisionId); }
	function prCompareChecked() {
		var picked = $(".prPick:checked");
		if (picked.length !== 2) {
			kendo.ui.ExtAlertDialog.show({ title: "Check two copies", message: "Check the two copies you want to compare, then try again.", icon: "k-ext-information", width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>" });
			return;
		}
		<!--- The list is newest first, so the one further down is the older. --->
		var a = picked.eq(0), b = picked.eq(1);
		var older = Number(a.data("index")) > Number(b.data("index")) ? a : b, newer = older.is(a) ? b : a;
		prShowCompare(older.val(), newer.val());
	}
	function prRestore(revisionId) {
		prGet(revisionId, function (r) {
			var open = $("#postDetails").length && $("#postId").val() == prPostId && window.galaxieRestoreRevision;
			var go = function () {
				if (open) {
					window.galaxieRestoreRevision(r);
				} else {
					<!--- Edit Post isn't open: open it, and it puts this copy in once the editor is ready. --->
					window.galaxiePendingRevision = { postId: prPostId, data: r };
					createAdminInterfaceWindow(6, prPostId);
				}
				$("#postRevisionsWindow").data("kendoWindow").close();
			};
			if (open && window.galaxiePostHasUnsavedChanges && window.galaxiePostHasUnsavedChanges()) {
				galaxieConfirm("Replace your unsaved changes?", "Edit Post has changes you haven't saved. Restoring this copy replaces them.", go);
			} else {
				go();
			}
		});
	}
</script>
