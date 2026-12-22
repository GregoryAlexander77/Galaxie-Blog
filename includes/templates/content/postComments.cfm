<!--- The post's comments (moved out of includes/templates/blogContentHtml.cfm on 2026-11-07, unchanged, so live updates can show
new comments with exactly the same markup: api/liveComments.cfm includes it too). Approved comments only, with their
replies one level deep. Needs: postId, postLink (the post's address) and allowComment. Has its own cfoutput (an include doesn't inherit the caller's). --->
<cfoutput>
									<table cellpadding="5" cellspacing="0" border="0" class="fixedCommentTable">
									 <tr width="100%">
									 <cftry>
									 <!--- Get the comments and loop through them. --->
									 <!--- Only approved comments (2026-10-22): comments waiting for approval were shown to everyone. --->
									 <cfset comments = application.blog.comments.getComments(postId = postId, publicOnly = true)>
									 <cfsilent>
									 <!--- Replies (2026-10-22, owner): one level deep, under the comment that started the thread, oldest first. The
									 comments come newest first; a reply whose comment isn't shown is listed on its own. --->
									 <cfscript>
										commentById = {};
										for (oneComment in comments) {
											commentById[oneComment["CommentId"]] = true;
										}
										topComments = [];
										repliesByParent = {};
										for (oneComment in comments) {
											oneParentId = structKeyExists(oneComment, "ParentCommentId") and isNumeric(oneComment["ParentCommentId"]) ? oneComment["ParentCommentId"] : 0;
											if (oneParentId gt 0 and structKeyExists(commentById, oneParentId)) {
												if (not structKeyExists(repliesByParent, oneParentId)) {
													repliesByParent[oneParentId] = [];
												}
												arrayPrepend(repliesByParent[oneParentId], oneComment);
											} else {
												arrayAppend(topComments, oneComment);
											}
										}
										// Members' pictures (2026-11-15): a comment posted by a signed-in member shows their picture instead of Gravatar.
										// One query for the whole post; Members.cfc never matches by the email typed in the form.
										commentPictures = {};
										if (structKeyExists(application, "members") and arrayLen(comments)) {
											commentPictures = application.members.getCommentPictures(structKeyArray(commentById));
										}
										// Edited (2026-12-12): the comments their writer changed after posting them say so (models/CommentEdits.cfc).
										commentEdited = {};
										if (arrayLen(comments)) {
											try {
												commentEdited = createObject("component", application.modelsComponentPath & ".CommentEdits").init().getEdited(structKeyArray(commentById));
											} catch (any cfcatch) {
												commentEdited = {};
											}
										}
									 </cfscript>
									 </cfsilent>
									 <cfparam name="commentLoopCount" default="1">
								<cfloop from="1" to="#arrayLen(topComments)#" index="i">
									 <cfscript>
										thread = [ topComments[i] ];
										if (structKeyExists(repliesByParent, topComments[i]["CommentId"])) {
											arrayAppend(thread, repliesByParent[topComments[i]["CommentId"]], true);
										}
										rowClass = commentLoopCount mod 2 ? "k-content" : "k-alt";
									 </cfscript>
									 <cfloop from="1" to="#arrayLen(thread)#" index="threadIndex">
										 <cfsilent>
										 <cfscript>
											c = thread[threadIndex];
											isReply = threadIndex gt 1;
											commentId = c["CommentId"];
											comment = c["Comment"];
											// Visitors type the name and website, so both are encoded for the page; a website that isn't an
											// http(s) address is left out (2026-10-14).
											commenterFullName = encodeForHtml(c["CommenterFullName"] ?: "");
											commenterEmail = structKeyExists(c, "CommenterEmail") ? c["CommenterEmail"] : "";
											commenterWebsite = structKeyExists(c, "CommenterWebsite") and reFindNoCase("^https?://[^\s""'<>]+$", trim(c["CommenterWebsite"])) ? encodeForHtmlAttribute(trim(c["CommenterWebsite"])) : "";
											// The blog's own author (a signed-in admin's comment is linked to their account).
											commentByAuthor = structKeyExists(c, "UserName") and len(c["UserName"]);
											commentDatePosted = c["DatePosted"];
											// The post's own link plus #c and the comment's id (2026-10-31): it was built from the comment's date, not the
											// post's, so a comment made on a later day linked to a page that does not exist, and with #60 instead of #c60.
											commentLink = postLink & "##c" & c["CommentId"];
										 </cfscript>
										 </cfsilent>
										 <!--- Note: the URL is appended with an extra 'c' in front of the commentId. --->
										 <tr id="c#commentId#" name="" class="#rowClass#">
											<td class="fixedCommentTableContent<cfif isReply> galaxieCommentReply</cfif>">
												 <cfif isReply>&##8627;<cfelse><a class="comment-id" href="#commentLink#" aria-label="#encodeForHtmlAttribute(application.blog.t('comments.by', {name: commenterFullName}))#" class="k-content">###i#</a></cfif> #application.blog.t("comments.byWord")# <b>
												 <cfif len(commenterWebsite)>
													<a href="#commenterWebsite#" aria-label="#commenterFullName#" rel="nofollow">#commenterFullName#</a>
												 <cfelse>
													#commenterFullName#
												 </cfif></b><cfif commentByAuthor> &middot; #application.blog.t("comments.author")#</cfif>
												 #application.blog.t("comments.onDateAtTime", {date: application.blog.formatPageDate(commentDatePosted, "long"), time: application.blog.formatPageTime(commentDatePosted)})#<cfif structKeyExists(commentEdited, commentId) and isDate(commentEdited[commentId])> &middot; <span class="galaxieCommentEdited" title="#encodeForHtmlAttribute(application.blog.t('comments.editedOn', {date: application.blog.formatPageDate(commentEdited[commentId], 'long'), time: application.blog.formatPageTime(commentEdited[commentId])}))#">#application.blog.t("comments.edited")#</span></cfif></p>
											</td>
										 </tr>
										 <tr class="#rowClass#">
											<td<cfif isReply> class="galaxieCommentReply"</cfif>>
												<cfif structKeyExists(commentPictures, commentId)>
												<img src="#encodeForHtmlAttribute(commentPictures[commentId])#" title="#commenterFullName#" alt="#encodeForHtmlAttribute(application.blog.t('comments.picture', {name: commenterFullName}))#" border="0" class="avatar avatar-64 photo" height="64" width="64" align="left" style="padding: 5px; object-fit: cover;" />
												<cfelse>
												<img src="#encodeForHtmlAttribute(application.Udf.gravatarUrl(commenterEmail))#" title="#encodeForHtmlAttribute(application.blog.t('comments.gravatar', {name: commenterFullName}))#" alt="#encodeForHtmlAttribute(application.blog.t('comments.gravatar', {name: commenterFullName}))#" border="0" class="avatar avatar-64 photo" height="64" width="64" align="left" style="padding: 5px"  />
												</cfif>
												<!--- Its own div (2026-12-12), so a member's edit can show at once (assets/js/galaxieCommentEdit.js). --->
												<div class="galaxieCommentText" data-comment-id="#commentId#">#application.Udf.formatComment(comment)#</div>
												<!--- The comment's footer (2026-11-16, owner): reactions on the left, Reply on the right. The counts and the visitor's own
												choice aren't in this html (it's cached and shared); assets/js/galaxieCommentReactions.js fills them in. --->
												<div class="galaxieCommentFooter">
													<span class="galaxieCommentReactions" data-post-id="#postId#" data-comment-id="#commentId#">
														<button type="button" class="k-button galaxieReact" data-vote="1" aria-label="#encodeForHtmlAttribute(application.blog.t('comments.thumbsUp'))#" aria-pressed="false"><i class="far fa-thumbs-up" aria-hidden="true"></i></button><span class="galaxieReactCount" data-vote="1">0</span>
														<button type="button" class="k-button galaxieReact" data-vote="-1" aria-label="#encodeForHtmlAttribute(application.blog.t('comments.thumbsDown'))#" aria-pressed="false"><i class="far fa-thumbs-down" aria-hidden="true"></i></button><span class="galaxieReactCount" data-vote="-1">0</span>
													</span>
													<!--- Reply (2026-10-22): a reply to a reply joins the same thread. --->
													<!--- Edit (2026-12-12): hidden in this html (it's cached and shared); assets/js/galaxieCommentEdit.js shows it to the
													comment's writer, signed in, while they can still change it, and to an admin. --->
													<button type="button" class="k-button galaxieCommentEditLink" data-post-id="#postId#" data-comment-id="#commentId#" aria-label="#encodeForHtmlAttribute(application.blog.t('comments.editThis'))#" style="display: none;">#application.blog.t("comments.edit")#</button>
													<cfif allowComment><button type="button" class="k-button galaxieCommentReplyLink" onclick="createAddCommentSubscribeWindow('#postId#', 'addComment', #session.isMobile#, #topComments[i]["CommentId"]#);" aria-label="#encodeForHtmlAttribute(application.blog.t('comments.replyTo', {name: commenterFullName}))#">#application.blog.t("comments.reply")#</button></cfif>
												</div>
											</td>
										 </tr>
									 </cfloop>
									 <!--- If the number of records is even, create the bottom border.--->
									 <cfif arrayLen(topComments) mod 2 is 0>
										 <tr class="<cfif commentLoopCount mod 2>k-alt<cfelse>k-content</cfif>">
											<td class="border"></td>
										 </tr>
									 </cfif>
									 <cfset commentLoopCount = commentLoopCount + 1>
								</cfloop>
								 <cfcatch type="any">
									<tr>
										<td>
											#cfcatch.detail#
										</td>
									</tr>
								 </cfcatch>
								 </cftry>
								</table>
</cfoutput>
