<!--- Revision history (window 130, 2026-11-18, owner: "revision history and backups for posts and pages"). Opened from Edit Post with the
post's id in optArgs. Lists the copies kept each time the post was saved (common/cfc/PostRevisions.cfc), newest first. View shows one;
Restore puts its title, description and text back in Edit Post, unsaved: pressing Submit there is what keeps it, and the version it
replaces is already in this list. Autosaves are never here (PostAutosave.cfc). --->
<cfsilent>
<cfset prPostId = val(URL.optArgs ?: 0)>
<cfset prAllowed = structKeyExists(session, "capabilityList") and (listFindNoCase(session.capabilityList, "EditPost") or listFindNoCase(session.capabilityList, "ReleasePost"))>
<cfset prPost = prPostId ? application.blog.getPostByPostId(prPostId, true, true) : []>
<cfset prList = prAllowed and arrayLen(prPost) ? application.blog.getPostRevisions().list(prPostId) : []>
<cfset prBlockClass = HtmlUtilsObj.getKendoClass('')>
<cfset prNoun = arrayLen(prPost) and prPost[1]['IsPage'] ? "page" : "post">
</cfsilent>
<style>
	#postRevisionsTable td { vertical-align: top; }
	#postRevisionsTable .prActions a { white-space: nowrap; margin-right: 12px; }
	#postRevisionsTable tr.prCurrent td { font-weight: bold; }
	#prView { margin-top: 12px; display: none; }
	#prView iframe { width: 100%; height: 360px; border: 1px solid rgba(128,128,128,.4); background: #fff; }
	#prView pre { white-space: pre-wrap; word-break: break-word; max-height: 160px; overflow: auto; border: 1px solid rgba(128,128,128,.4); padding: 8px; }
</style>
<cfoutput>
<cfif not prAllowed>
	<table class="k-content adminBlocks" width="100%" cellpadding="5" cellspacing="0"><tr><td class="#prBlockClass#">You can't see the revision history of posts. Ask an administrator for the Edit Post permission.</td></tr></table>
<cfelseif not arrayLen(prPost)>
	<table class="k-content adminBlocks" width="100%" cellpadding="5" cellspacing="0"><tr><td class="#prBlockClass#">That #prNoun# no longer exists.</td></tr></table>
<cfelse>
	<table class="k-content adminBlocks" width="100%" cellpadding="5" cellspacing="0">
		<tr><td class="#prBlockClass#">
			Each time <b>#encodeForHtml(prPost[1]['Title'])#</b> is saved, a copy is kept here, newest first (the newest #application.blog.getPostRevisions().keepCount()#).
			<b>Restore</b> puts a copy's title, description and text back in Edit Post without saving it: press Submit there to keep it.
			Autosaves aren't kept here.
		</td></tr>
	</table>
	<cfif not arrayLen(prList)>
		<p>There are no copies yet. The first one is kept the next time this #prNoun# is saved.</p>
	<cfelse>
	<table id="postRevisionsTable" class="k-content adminBlocks" width="100%" cellpadding="5" cellspacing="0">
		<tr>
			<th class="#prBlockClass#" align="left">Saved</th>
			<th class="#prBlockClass#" align="left">What</th>
			<th class="#prBlockClass#" align="left">Who</th>
			<th class="#prBlockClass#" align="left">Words</th>
			<th class="#prBlockClass#" align="left"></th>
		</tr>
		<cfloop from="1" to="#arrayLen(prList)#" index="i">
			<cfset r = prList[i]>
			<tr<cfif i eq 1> class="prCurrent" title="The #prNoun# as it is now"</cfif>>
				<td class="#prBlockClass#" style="white-space: nowrap;">#dateFormat(r.date, year(r.date) eq year(now()) ? "mmm d" : "mmm d, yyyy")#, #timeFormat(r.date, "h:mm tt")#</td>
				<td class="#prBlockClass#"><cfif r.kind eq "Original">As it was before revision history<cfelse>#encodeForHtml(r.kind)#</cfif><cfif i eq 1> (now)</cfif></td>
				<td class="#prBlockClass#">#len(r.who) ? encodeForHtml(r.who) : "-"#</td>
				<td class="#prBlockClass#">#numberFormat(r.words)#</td>
				<td class="#prBlockClass# prActions">
					<a href="javascript:void(0);" onclick="prView(#r.id#);">View</a><cfif i gt 1><a href="javascript:void(0);" onclick="prRestore(#r.id#);">Restore</a></cfif>
				</td>
			</tr>
		</cfloop>
	</table>
	</cfif>
	<div id="prView">
		<h3 id="prViewHeading" style="margin-bottom: 4px;"></h3>
		<p id="prViewMeta" class="k-form-hint" style="margin-top: 0;"></p>
		<!--- The text in a sandboxed frame: nothing in it runs. --->
		<iframe id="prViewFrame" sandbox="" title="The text of this copy"></iframe>
		<div id="prViewExtras"></div>
	</div>
</cfif>
</cfoutput>
<script>
	var prPostId = <cfoutput>#prPostId#</cfoutput>;
	var prCsrf = "<cfoutput>#csrfToken#</cfoutput>";
	function prGet(revisionId, then) {
		$.ajax({ type: "post", url: "<cfoutput>#application.baseUrl#</cfoutput>/common/cfc/ProxyController.cfc?method=getPostRevision",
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
			$("#prView").show();
			document.getElementById("prView").scrollIntoView({ behavior: "smooth", block: "start" });
		});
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
