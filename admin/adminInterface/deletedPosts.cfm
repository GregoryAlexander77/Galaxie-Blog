<!--- Deleted posts and pages (window 131, 2026-11-18, owner: "backups for posts and pages"). Every post or page deleted in the last 30
days, newest first, from the copy kept when it was deleted (models/PostRevisions.cfc keepDeleted). Bring back imports that copy:
the post returns with its address, comments, categories and tags, and its revision history. History opens the Revision history
window (130) for it. Opened from the Blog Posts and Pages windows. --->
<cfsilent>
<cfscript>
	dpAllowed = structKeyExists(session, "capabilityList") and (listFindNoCase(session.capabilityList, "EditPost") or listFindNoCase(session.capabilityList, "ReleasePost"));
	dpList = dpAllowed ? application.blog.getPostRevisions().deletedList() : [];
	dpBlockClass = HtmlUtilsObj.getKendoClass('');
</cfscript>
</cfsilent>
<style>
	#deletedPostsTable td { vertical-align: top; }
	#deletedPostsTable .dpActions a { white-space: nowrap; margin-right: 12px; }
</style>
<cfoutput>
<cfif not dpAllowed>
	<table class="k-content adminBlocks" width="100%" cellpadding="5" cellspacing="0"><tr><td class="#dpBlockClass#">You can't see deleted posts. Ask an administrator for the Edit Post permission.</td></tr></table>
<cfelse>
	<table class="k-content adminBlocks" width="100%" cellpadding="5" cellspacing="0">
		<tr><td class="#dpBlockClass#">
			Posts and pages deleted in the last #application.blog.getPostRevisions().keepDays()# days. <b>Bring back</b> puts one back with the same address,
			its comments, categories and tags, and its revision history.
			<blockquote class="k-notification-warning"><p>After #application.blog.getPostRevisions().keepDays()# days a deleted post is gone for good.</p></blockquote>
		</td></tr>
	</table>
	<cfif not arrayLen(dpList)>
		<p>Nothing has been deleted in the last #application.blog.getPostRevisions().keepDays()# days.</p>
	<cfelse>
	<table id="deletedPostsTable" class="k-content adminBlocks" width="100%" cellpadding="5" cellspacing="0">
		<tr>
			<th class="#dpBlockClass#" align="left">Title</th>
			<th class="#dpBlockClass#" align="left">Deleted</th>
			<th class="#dpBlockClass#" align="left">By</th>
			<th class="#dpBlockClass#" align="left">Days left</th>
			<th class="#dpBlockClass#" align="left"></th>
		</tr>
		<cfloop array="#dpList#" index="d">
			<tr id="dpRow#d.postId#">
				<td class="#dpBlockClass#">#len(d.title) ? encodeForHtml(d.title) : "(no title)"#<cfif d.isPage> <span style="opacity: .7;">(page)</span></cfif></td>
				<td class="#dpBlockClass#" style="white-space: nowrap;">#dateFormat(d.deletedOn, year(d.deletedOn) eq year(now()) ? "mmm d" : "mmm d, yyyy")#, #timeFormat(d.deletedOn, "h:mm tt")#</td>
				<td class="#dpBlockClass#">#len(d.who) ? encodeForHtml(d.who) : "-"#</td>
				<td class="#dpBlockClass#">#d.daysLeft#</td>
				<td class="#dpBlockClass# dpActions">
					<a href="javascript:void(0);" onclick="dpBringBack(#d.postId#, this);" title="Put it back where it was, with the same address">Bring back</a><a href="javascript:void(0);" onclick="createAdminInterfaceWindow(130, #d.postId#);" title="The copies kept each time it was saved">History</a>
				</td>
			</tr>
		</cfloop>
	</table>
	</cfif>
</cfif>
</cfoutput>
<script>
	function dpBringBack(postId, link) {
		var title = $(link).closest("tr").find("td").first().text();
		galaxieConfirm("Bring it back?", "“" + title + "” goes back where it was, with the same address, comments, categories and tags. If it was removed (hidden from visitors) before it was deleted, it stays hidden until you uncheck Remove in Edit Post.", function () {
			$(link).closest("td").text("Bringing it back…");
			$.ajax({ type: "post", url: "<cfoutput>#application.baseUrl#</cfoutput>/api/Posts.cfc?method=bringBackPost",
				data: { csrfToken: "<cfoutput>#csrfToken#</cfoutput>", postId: postId }, dataType: "json" })
				.done(function (r) {
					if (typeof r === "string") { try { r = JSON.parse(r); } catch (e) {} }
					var row = $("#dpRow" + postId);
					if (r && r.success) {
						row.find("td").last().empty().append($('<a href="javascript:void(0);">Open it</a>').on("click", function () { createAdminInterfaceWindow(6, r.postId); }));
						row.find("td").eq(3).text("Back");
						<!--- The grids show it again. --->
						try { $("#PostsWindow").data("kendoWindow").refresh(); } catch (e) {}
						try { $("#PageWindow").data("kendoWindow").refresh(); } catch (e) {}
					} else {
						row.find("td").last().text((r && r.message) || "It couldn't be brought back.");
					}
				})
				.fail(function (x) { if (x.status === 403) { createLoginWindow(); } $("#dpRow" + postId).find("td").last().text("It couldn't be brought back."); });
		});
	}
</script>
