<cfsilent>
<cfprocessingdirective pageencoding="utf-8">
<!---
	Edit Comment (2026-12-12, owner: "We need to add a way to edit the comments ... both").
	- A signed-in member changes their own comment, for as long as Blog Options > Member Accounts > Edit comments allows (one hour
	  unless the owner changes it). mode=member (the default).
	- An admin changes any comment's text (mode=admin): the post page's Edit button, or Edit in the Comments grid. Save keeps the
	  comment approved or waiting as it was; a waiting one also has Save and Approve (2026-12-21, owner). Comments with HTML in them (from before 5.03, or saved in the comment window) open in the comment
	  window instead.
	Opened and saved by assets/js/galaxieCommentEdit.js (api/Comments.cfc memberEditComment, adminEditComment). The rules are in
	models/CommentEdits.cfc and are checked again when it's saved. The same Markdown comment editor as the comment form
	(commentFormatting.cfm), so the comment stays Markdown and keeps its formatting.
--->
<cfscript>
	param name="URL.commentId" default="";
	param name="URL.mode" default="member";
	editAdmin = URL.mode eq "admin";
	editState = { "ok": false, "message": application.blog.t("editComment.notFound") };
	if (isNumeric(URL.commentId)) {
		try {
			commentEditsObj = createObject("component", application.modelsComponentPath & ".CommentEdits").init();
			editState = editAdmin ? commentEditsObj.getAdminComment(val(URL.commentId)) : commentEditsObj.getMemberComment(val(URL.commentId));
		} catch (any cfcatch) {
			editState = { "ok": false, "message": application.blog.t("editComment.unavailable") };
			cflog(file="galaxieBlogErrors", type="warning", text=(request.galaxieLogSite ?: "") & "editComment.cfm: #cfcatch.message#");
		}
	}
	if (editState.ok) {
		// The comment as it was typed (stored encoded, Comments.cfc addComment), for the plain box; the editor shows it formatted.
		editText = decodeForHtml(editState.comment);
		editHtml = application.Udf.formatComment(editState.comment);
		if (editAdmin) {
			editCsrf = csrfGenerateToken("admin", false);
		} else {
			editMinutesLeft = max(1, ceiling(editState.secondsLeft / 60));
			editModerated = commentEditsObj.editGoesToModeration(editState.member.memberId);
			editCsrf = application.members.getCsrfToken();
		}
	}
	textAreaHeight = session.isMobile ? "150px" : "250px";
</cfscript>
</cfsilent>
<cfif not editState.ok>
	<cfoutput>
	<div class="k-content" style="padding: 15px;">
		<p>#encodeForHtml(editState.message)#</p>
		<cfif editAdmin and structKeyExists(editState, "htmlComment")>
		<!--- On the post page there's no createAdminInterfaceWindow (admin pages only): the comment window opens in the admin site, in a new tab
			(admin/index.cfm ?open=comment). --->
			<button type="button" class="k-button k-primary" onclick="window.galaxieCommentEdit && galaxieCommentEdit.close(); if (typeof createAdminInterfaceWindow === 'function') { createAdminInterfaceWindow(2, #val(URL.commentId)#); } else { window.open('#encodeForJavaScript(application.baseUrl)#/admin/index.cfm?open=comment&commentId=#val(URL.commentId)#', '_blank'); }">Open the comment window</button>
		</cfif>
		<button type="button" class="k-button" onclick="window.galaxieCommentEdit && galaxieCommentEdit.close();">#application.blog.t("form.close")#</button>
	</div>
	</cfoutput>
<cfelse>
	<cfoutput>
	<form id="editCommentForm" onsubmit="return false;" style="padding: 5px 10px;">
		<input type="hidden" id="editCommentCsrf" value="#encodeForHtmlAttribute(editCsrf)#" />
		<input type="hidden" id="editCommentMode" value="#editAdmin ? 'admin' : 'member'#" />
		<p class="k-form-hint" style="margin-top: 0;">
		<cfif editAdmin>
			Fix a typo, a code block or a link.
			<cfif editState.waiting>This comment is waiting for approval, so visitors can't see it yet. Save keeps it waiting.<cfelse>Saving doesn't change whether it's on the post.</cfif>
		<cfelse>
			#application.blog.t("editComment.minutesLeft", {count: editMinutesLeft})#
			<cfif editModerated>#application.blog.t("editComment.moderated")#</cfif>
		</cfif>
		</p>
		<label for="comments">#application.blog.t("form.comment")#</label>
		<textarea name="comments" id="comments" rows="5" cols="25" data-start-html="#encodeForHtmlAttribute(editHtml)#" style="height: #textAreaHeight#; width: 95%; font-family: Arial, 'Lucida Grande', 'DejaVu Sans', Verdana, sans-serif;">#encodeForHtml(editText)#</textarea>
	</cfoutput>
		<cfinclude template="../templates/commentFormatting.cfm">
	<cfoutput>
		<div style="display: flex; flex-wrap: wrap; gap: 8px; margin-top: 12px;">
			<button type="button" id="editCommentSave" class="k-button k-primary" style="min-width: 125px;" onclick="window.galaxieCommentEdit && galaxieCommentEdit.save(#val(editState.commentId)#);">#application.blog.t("form.save")#</button>
			<cfif editAdmin and editState.waiting>
			<button type="button" id="editCommentApprove" class="k-button" style="min-width: 125px;" title="Save the comment and show it on the post" onclick="window.galaxieCommentEdit && galaxieCommentEdit.save(#val(editState.commentId)#, true);">Save and Approve</button>
			</cfif>
			<button type="button" class="k-button" style="min-width: 125px;" onclick="window.galaxieCommentEdit && galaxieCommentEdit.close();">#application.blog.t("form.cancel")#</button>
		</div>
	</form>
	</cfoutput>
</cfif>
