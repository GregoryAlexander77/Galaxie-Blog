component displayName="Comments" output="true" hint="Comments, replies, moderation, subscribers and reactions. Split out of Galaxie.cfc (2026-11-22); reached as application.blog.comments." {
	// What every service shares (galaxieServiceShared.cfm, 2026-12-09: included instead of extending a base component, which made
	// every call with named arguments slow on Adobe ColdFusion).
	include "galaxieServiceShared.cfm";

	// //************************************************************************************************************
	// 		Comments
	// //**************************************************************************************************************

	public array function getComment(required numeric commentId) output="false" hint="Gets a specific comment by the commentId." {
		var Data = "[]";
		transaction {
			cfquery(name="Data", dbtype="hql") {
				writeOutput(" SELECT new Map (
					Comment.CommentId as CommentId,
					Post.PostId as PostId,
					Post.PostUuid as PostUuid,
					Post.Title as PostTitle,
					Post.PostAlias as PostAlias,
					Post.IsPage as IsPage,
					Post.AllowComment as AllowComment,
					Post.DatePosted as PostDatePosted,
					Post.Released as PostReleased,
					Post.Remove as PostRemoved,
					Comment.CommentUuid as CommentUuid,
					Comment.CommentString as Comment,
					User.UserName as UserName,
					Commenter.FullName as CommenterFullName,
					Commenter.Email as CommenterEmail,
					Commenter.Website as CommenterWebsite,
					Comment.DatePosted as DatePosted,
					Comment.Subscribe as Subscribe,
					Comment.Moderated as Moderated,
					Comment.Approved as Approved,
					Comment.Promote as Promote,
					Comment.Hide as Hide,
					Comment.Spam as Spam,
					Comment.Remove as Remove
					)
					FROM
					Comment as Comment
					LEFT OUTER JOIN Comment.UserRef as User
					LEFT OUTER JOIN Comment.CommenterRef as Commenter
					JOIN Comment.PostRef as Post
					WHERE 0 = 0
					AND Comment.CommentId = ");
				cfqueryparam(value=arguments.commentId, cfsqltype="integer");
			}
			if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
		}
		// An old comment with no Approved value is on the page, so it counts as approved (2026-12-21, owner).
		for (var row in Data) {
			row["Approved"] = countsAsApproved(row);
		}
		return Data;
	}

	public boolean function countsAsApproved(required any comment hint="A row from getComment or getComments") output="false" hint="Approved, or an old comment with no Approved value, which is on the page like an approved one (publicOnly in getComments; 2026-12-21, owner)." {
		// Not with ?: here: on Adobe ColdFusion that takes a false for no value, and a waiting comment would count as approved.
		if (not structKeyExists(arguments.comment, "Approved") or isNull(arguments.comment["Approved"]) or not isBoolean(arguments.comment["Approved"])) {
			return true;
		}
		return arguments.comment["Approved"] ? true : false;
	}

	public boolean function hasNoApprovedValue(required numeric commentId) output="false" hint="Whether it's an old comment with no Approved value (2026-12-21). Asked of the database: on Adobe ColdFusion the entity's getApproved() says false for it. Ask before loading or changing the entity, as this can flush it." {
		return val(ormExecuteQuery("SELECT count(c.CommentId) FROM Comment c WHERE c.CommentId = :commentId AND c.Approved IS NULL", { commentId: javacast("int", arguments.commentId) }, true)) gt 0;
	}

	public string function getShownLink(required any comment hint="A row from getComment or getComments") output="false" hint="The address of a comment on its post (the post's link, then the number sign, c and the comment's id), for the admin's 'On the post' buttons (2026-12-21, owner). Empty when visitors can't see it: not approved, hidden, spam or removed, or its post or page doesn't show it." {
		var row = arguments.comment;
		// A value that was never saved is missing or empty. Old comments with no Approved value are shown on the post (publicOnly in getComments).
		var isOn = function(name, whenEmpty) {
			var value = structKeyExists(row, name) ? row[name] : "";
			return isBoolean(value) ? (value ? true : false) : whenEmpty;
		};
		if (not isOn("Approved", true) or isOn("Hide", false) or isOn("Spam", false) or isOn("Remove", false)) {
			return "";
		}
		if (not isOn("PostReleased", false) or isOn("PostRemoved", false) or not structKeyExists(row, "PostDatePosted") or not isDate(row["PostDatePosted"])) {
			return "";
		}
		// A page only lists its comments while commenting is on (blogContentHtml.cfm).
		if (isOn("IsPage", false) and not isOn("AllowComment", false)) {
			return "";
		}
		return variables.blog.makeLink(isPage = isOn("IsPage", false), postAlias = row["PostAlias"] ?: "", datePosted = row["PostDatePosted"], commentId = row["CommentId"]);
	}

	public array function getCommentByDate(required string datePosted) output="false" hint="Gets a specific comment by the date including milliseconds." {
		var Data = "[]";
		// No date, no comment (2026-12-20). An empty date matched nothing on SQL Server and MySQL; PostgreSQL rejects it.
		if (not (isSimpleValue(arguments.datePosted) and len(arguments.datePosted) lt 125 and isDate(arguments.datePosted))) {
			return [];
		}
		transaction {
			cfquery(name="Data", dbtype="hql") {
				writeOutput(" SELECT new Map (
					Comment.CommentId as CommentId,
					Post.PostId as PostId,
					Post.PostUuid as PostUuid,
					Post.Title as PostTitle,
					Post.PostAlias as PostAlias,
					Comment.CommentUuid as CommentUuid,
					Comment.CommentString as Comment,
					User.UserName as UserName,
					Commenter.FullName as CommenterFullName,
					Commenter.Email as CommenterEmail,
					Commenter.Website as CommenterWebsite,
					Comment.DatePosted as DatePosted,
					Comment.Subscribe as Subscribe,
					Comment.Moderated as Moderated,
					Comment.Approved as Approved,
					Comment.Promote as Promote,
					Comment.Hide as Hide,
					Comment.Spam as Spam,
					Comment.Remove as Remove
					)
					FROM
					Comment as Comment
					LEFT OUTER JOIN Comment.UserRef as User
					LEFT OUTER JOIN Comment.CommenterRef as Commenter
					JOIN Comment.PostRef as Post
					WHERE 0 = 0 ");
				if (listFindNoCase('postgre,oracle,sqlite,apacheDerby,db2', application.databaseType)) {
					writeOutput(" AND Comment.DatePosted = ");
					cfqueryparam(value=parseDateTime(arguments.datePosted), cfsqltype="timestamp");
				} else if (application.serverProduct eq 'Lucee') {
					writeOutput(" AND Comment.DatePosted = ");
					cfqueryparam(value=dateTimeFormat(now()), cfsqltype="timestamp");
				} else {
					writeOutput(" AND Comment.DatePosted = '#replace(dateTimeFormat(arguments.datePosted, "medium"), "'", "''", "all")#' ");
				}
			}
			if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
		}
		return Data;
	}

	public array function getComments(numeric postId, numeric commentId, any commenterFullName="", any CommenterFullNameLike="", any postTitle="", any datePosted="", any approved="", any subscribe="", any hide="", any new="", string commentLike="", string sortDir="DESC", boolean publicOnly="false" hint="Only what visitors may see (2026-10-22): approved (or old comments with no value), not hidden.") output="false" hint="Gets comments by a variety of options" {
		// Calculated logic
		var getC = "";
		var getO = "";
		if (structKeyExists(arguments, "postId") and not variables.blog.posts.postExists(arguments.postId)) {
			variables.utils.throw("'#arguments.postId#' does not exist.");
		}
		var Data = "[]";
		// Note: ambiguous columns will not show up in the error message. Instead, you will see an 'org.hibernate.hql.internal.ast.QuerySyntaxException: unexpected token:' error.
		cfquery(name="Data", dbtype="hql") {
			writeOutput(" SELECT new Map (
				Comment.CommentId as CommentId,
				Post.PostId as PostId,
				Post.PostUuid as PostUuid,
				Post.IsPage as IsPage,
				Post.Title as PostTitle,
				Post.AllowComment as AllowComment,
				Post.PostAlias as PostAlias,
				Post.DatePosted as PostDatePosted,
				Post.Released as PostReleased,
				Post.Remove as PostRemoved,
				Comment.CommentUuid as CommentUuid,
				Comment.CommentString as Comment,
				User.UserName as UserName,
				Commenter.FullName as CommenterFullName,
				Commenter.Email as CommenterEmail,
				Commenter.Website as CommenterWebsite,
				Comment.DatePosted as DatePosted,
				Comment.Subscribe as Subscribe,
				Comment.Moderated as Moderated,
				Comment.Approved as Approved,
				Comment.Promote as Promote,
				Comment.Hide as Hide,
				Comment.Spam as Spam,
				Comment.Remove as Remove,
				Comment.ParentCommentRef as ParentCommentId
				)
				FROM
				Comment as Comment
				LEFT OUTER JOIN Comment.UserRef as User
				LEFT OUTER JOIN Comment.CommenterRef as Commenter
				JOIN Comment.PostRef as Post
				WHERE 0 = 0
				AND Comment.Remove <> ");
			cfqueryparam(value="1", cfsqltype="cf_sql_bit");
			writeOutput(" AND Comment.Spam <> ");
			cfqueryparam(value="1", cfsqltype="cf_sql_bit");
			if (structKeyExists(arguments, "postId") and len(arguments.postId)) {
				writeOutput(" AND Post.PostId = ");
				cfqueryparam(value=arguments.postId, cfsqltype="cf_sql_integer", maxlength="35");
			}
			if (structKeyExists(arguments, "commentId") and len(arguments.commentId)) {
				writeOutput(" AND Comment.CommentId = ");
				cfqueryparam(value=arguments.commentId, cfsqltype="cf_sql_integer", maxlength="35");
			}
			if (structKeyExists(arguments, "commenterFullName") and len(arguments.commenterFullName)) {
				writeOutput(" AND Commenter.FullName = ");
				cfqueryparam(value=arguments.commenterFullName, cfsqltype="cf_sql_varchar", maxlength="210");
			}
			if (structKeyExists(arguments, "commenterFullNameLike") and len(arguments.commenterFullNameLike)) {
				writeOutput(" AND Commenter.FullName LIKE ");
				cfqueryparam(value="%#arguments.CommenterFullName#%", cfsqltype="cf_sql_varchar");
			}
			if (structKeyExists(arguments, "postTitle") and len(arguments.postTitle)) {
				writeOutput(" AND Post.Title = ");
				cfqueryparam(value=arguments.postTitle, cfsqltype="cf_sql_varchar", maxlength="210");
			}
			if (structKeyExists(arguments, "datePosted") and len(arguments.datePosted)) {
				writeOutput(" AND Comment.DatePosted = ");
				if (listFindNoCase('postgre,oracle,sqlite,apacheDerby,db2', application.databaseType) and isDate(arguments.datePosted)) {
					cfqueryparam(value=parseDateTime(arguments.datePosted), cfsqltype="timestamp");
				} else {
					cfqueryparam(value=arguments.datePosted, cfsqltype="cf_sql_varchar", maxlength="210");
				}
			}
			if (structKeyExists(arguments, "approved") and len(arguments.approved)) {
				writeOutput(" AND (Comment.Approved = ");
				cfqueryparam(value=arguments.approved, cfsqltype="cf_sql_bit", maxlength="35");
				// Old comments with no value count as approved (2026-12-21).
				writeOutput((isBoolean(arguments.approved) and arguments.approved) ? " OR Comment.Approved IS NULL)" : ")");
			}
			if (structKeyExists(arguments, "moderated") and len(arguments.moderated)) {
				writeOutput(" AND Comment.Moderated = ");
				cfqueryparam(value=arguments.moderated, cfsqltype="cf_sql_bit", maxlength="35");
			}
			if (structKeyExists(arguments, "subscribe") and len(arguments.subscribe)) {
				writeOutput(" AND Comment.Subscribe = ");
				cfqueryparam(value=arguments.subscribe, cfsqltype="cf_sql_bit", maxlength="35");
			}
			if (structKeyExists(arguments, "hide") and len(arguments.hide)) {
				writeOutput(" AND Comment.Hide = ");
				cfqueryparam(value=arguments.hide, cfsqltype="cf_sql_bit", maxlength="35");
			}
			if (structKeyExists(arguments, "new") and len(arguments.new)) {
				writeOutput(" AND Comment.Approved = ");
				cfqueryparam(value="0", cfsqltype="cf_sql_bit");
				writeOutput(" AND (Comment.Remove = ");
				cfqueryparam(value="0", cfsqltype="cf_sql_bit");
				writeOutput(" OR Comment.Remove IS NULL) AND (Comment.Spam = ");
				cfqueryparam(value="0", cfsqltype="cf_sql_bit");
				writeOutput(" OR Comment.Spam IS NULL) ");
			}
			if (arguments.publicOnly) {
				writeOutput(" AND (Comment.Approved = ");
				cfqueryparam(value="1", cfsqltype="cf_sql_bit");
				writeOutput(" OR Comment.Approved IS NULL)
					AND (Comment.Hide = ");
				cfqueryparam(value="0", cfsqltype="cf_sql_bit");
				writeOutput(" OR Comment.Hide IS NULL) ");
			}
			if (structKeyExists(arguments, "commentLike") and len(arguments.commentLike)) {
				writeOutput(" AND Comment.CommentString LIKE ");
				cfqueryparam(value="%#arguments.commentLike#%", cfsqltype="cf_sql_varchar");
			}
			writeOutput(" AND Comment.BlogRef.BlogId = #application.BlogDbObj.getBlogId()#
				ORDER BY
				Comment.DatePosted #arguments.sortDir#,
				Post.Title ASC,
				Commenter.FullName ASC ");
		}
		if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
		return Data;
	}

	public numeric function getRecentCommentCount() output="false" hint="Gets the number of recent comments that are not yet approved. This is used on the admin page to determine to prompt the admin to approve new comments." {
		// Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values.
		var Data = "";
		var commentCount = "";
		cfquery(name="Data", dbtype="hql") {
			writeOutput(" SELECT new Map (
				count(Comment.CommentId) as CommentCount
				)
				FROM Comment as Comment
				WHERE ");
			writeOutput(" Comment.Approved = ");
			cfqueryparam(value="0", cfsqltype="cf_sql_bit");
			writeOutput(" AND (Comment.Remove = ");
			cfqueryparam(value="0", cfsqltype="cf_sql_bit");
			writeOutput(" OR Comment.Remove IS NULL) AND (Comment.Spam = ");
			cfqueryparam(value="0", cfsqltype="cf_sql_bit");
			writeOutput(" OR Comment.Spam IS NULL) ");
		}
		if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
		if (arrayLen(Data)) {
			commentCount =  Data[1]["CommentCount"];
		} else {
			commentCount = 0;
		}
		return CommentCount;
	}

	public numeric function getCommentCountByPostId(required numeric postId) output="false" hint="Returns number of comments for a postId." {
		// Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values.
		var Data = "";
		// Get the number of comments
		cfquery(name="Data", dbtype="hql") {
			writeOutput(" SELECT new Map (
				count(Comment.CommentId) as CommentCount
				)
				FROM Post as Post
				LEFT JOIN Post.Comments as Comment
				WHERE 0=0
				AND Post.Remove = ");
			cfqueryparam(value="0", cfsqltype="cf_sql_bit");
			writeOutput(" AND Comment.Remove = ");
			cfqueryparam(value="0", cfsqltype="cf_sql_bit");
			writeOutput(" AND (Comment.Approved = ");
			cfqueryparam(value="1", cfsqltype="cf_sql_bit");
			writeOutput(" OR Comment.Approved IS NULL)
				AND (Comment.Spam = ");
			cfqueryparam(value="0", cfsqltype="cf_sql_bit");
			writeOutput(" OR Comment.Spam IS NULL)
				AND (Comment.Hide = ");
			cfqueryparam(value="0", cfsqltype="cf_sql_bit");
			writeOutput(" OR Comment.Hide IS NULL)
				AND Post.PostId = #arguments.postId# ");
		}
		if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
		return Data[1]["CommentCount"];
	}

	// Get the comment count for a given post
	public numeric function getCommentCount(required numeric id) output="false" hint="Gets the total number of comments for a blog entry" {
		cfquery(name="Data", dbtype="hql") {
			writeOutput(" SELECT  new Map (
				count(CommentId) as CommentCount
				)
				FROM Comment as Comment
				WHERE
				Comment.PostRef.PostId = #arguments.id# ");
			if (instance.moderate) {
				writeOutput(" AND Moderated = true ");
			}
			writeOutput(" AND Subscribe = false OR Subscribe IS NULL ");
		}
		if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
		if (arrayLen(Data)) {
			CommentCount =  Data[1]["CommentCount"];
		} else {
			CommentCount = 0;
		}
		return CommentCount;
	}

	public array function getUnmoderatedComments(numeric id, string sortdir="asc") output="false" hint="Gets unmoderated comments for an entry." {
		var Data = "[]";
		if (structKeyExists(arguments, "id") and not variables.blog.posts.postExists(arguments.id)) {
			variables.utils.throw("'#arguments.id#' does not exist.");
		}
		if (arguments.sortDir is not "asc" and arguments.sortDir is not "desc") {
			arguments.sortDir = "asc";
		}
		cfquery(name="Data", dbtype="hql") {
			writeOutput(" SELECT new Map ( ");
			writeOutput(" Comment.CommentId as CommentId,
				Post.PostId as PostId,
				Post.PostUuid as PostUuid,
				Post.Title as Title,
				Comment.CommentUuid as CommentUuid,
				Comment.CommentString as Comment,
				User.UserName as UserName,
				Commenter.FullName as CommenterFullName,
				Commenter.Website as Website,
				Comment.DatePosted as DatePosted,
				Comment.Subscribe as Subscribe,
				Comment.Moderated as Moderated,
				Comment.Approved as Approved,
				Comment.Promote as Promote,
				Comment.Hide as Hide,
				Comment.Spam as Spam,
				Comment.Remove as Remove
				)
				FROM
				Comment as Comment ");
			writeOutput(" LEFT OUTER JOIN Comment.UserRef as User
				LEFT OUTER JOIN Comment.CommenterRef as Commenter
				JOIN Comment.PostRef as Post
				WHERE 0=0 ");
			if (structKeyExists(arguments, "id")) {
				writeOutput(" CommentUuid = ");
				cfqueryparam(value=arguments.id, cfsqltype="CF_SQL_VARCHAR", maxlength="35");
			}
			writeOutput(" AND Comment.Moderated = ");
			cfqueryparam(value="1", cfsqltype="bit");
			writeOutput(" AND Comment.BlogRef.BlogId = #application.BlogDbObj.getBlogId()#
				ORDER BY Post.DatePosted #arguments.sortdir# ");
		}
		if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
		return Data;
	}

	public numeric function addComment(required numeric postId, required string name, required string email, required string website, required string comments, string user="", required boolean subscribe, boolean subscribeOnly="false", boolean overrideModeration="false", numeric parentCommentId="0" hint="A reply (2026-10-22): the comment it answers. A reply to a reply joins the same thread (one level).", boolean sendEmail="true" hint="Sometimes you will want to override sending email out, for example, when importing data when upgrading to a newer version of the blog", any datePosted="" cfsqltype="cf_sql_varchar" maxlength="210", boolean showPendingPosts="false", boolean forceModeration="false" hint="2026-12-13: it waits for approval even when the blog doesn't moderate comments (a plugin's comment from elsewhere, eg. a reply on the fediverse).") output="false" hint="Adds a comment." {
		// //*****************************************************************************************
		// 	Prepare the arguments
		// //******************************************************************************************
		var newUuid = createUUID();
		var entry = "";
		var spam = "";
		var kill = createUUID();
		var returnValue = 0;
		// With the new kendo editor, we are not using encodeForHTML to store the comments.
		// cfset arguments.comments = htmleditformat(arguments.comments)
		arguments.comments = encodeForHTML(arguments.comments);
		arguments.name = left(arguments.name,125);
		arguments.email = left(arguments.email,125);
		arguments.website = left(arguments.website,255);
		if (not variables.blog.posts.postExists(arguments.postId)) {
			variables.utils.throw("#arguments.postId# is not a valid entry.");
		}
		// Get the entry so we can check for allowcomments ( variables.blog.posts.getPostByPostId(postId, showPendingPosts, showRemovedPosts) )
		local.getPost = variables.blog.posts.getPostByPostId(arguments.postId,arguments.showPendingPosts,false);
		if (arrayLen(getPost)) {
			// Validation
			if (structKeyExists(getPost[1], "AllowComment") and not getPost[1]["AllowComment"]) {
				variables.utils.throw("#arguments.postId# does not allow for comments.");
			}
			// Check the spam list if the user made an actual comment and is just not subsribing to a post
			if (not arguments.subscribeOnly) {
				// check spam and IPs
				cfloop(index="spam", list=instance.trackbackspamlist) {
					if (findNoCase(spam, arguments.comments) or
						  findNoCase(spam, arguments.name) or
						  findNoCase(spam, arguments.website) or
						  findNoCase(spam, arguments.email)) {
						variables.utils.throw("Comment blocked for spam.");
					}
				}
			}
			// Convert the subscribe to a boolean value
			if (arguments.subscribe) {
				arguments.subscribe = 1;
			} else {
				arguments.subscribe = 0;
			}
			// The comment will be automatically approved if: the admin created the subscription: blog moderation is not turned on and: the override argument is set to false.
			if (arguments.forceModeration) {
				approved = 0;
			} else if (not application.Udf.isLoggedIn() and instance.moderate and not arguments.overrideModeration) {
				approved = 0;
			} else {
				approved = 1;
			}
			// See if the comment exists. This gets the comment to the millisecond.
			local.getComment = this.getCommentByDate(datePosted=arguments.datePosted);
			if (not arrayLen(getComment)) {
				// Wrap the db code with a transaction tag.
				transaction {
					// //********************************************************************************************************
					// 	Save the commenter
					// //*********************************************************************************************************
					// Get the top record that matches the email in the commenter table.
					cfquery(name="getCommenter", dbtype="hql", ormoptions={maxresults=1}) {
						writeOutput(" SELECT new Map (
							CommenterId as CommenterId)
							FROM Commenter as Commenter
							WHERE Email = ");
						cfqueryparam(value=arguments.email);
					}
					if (application.oracleEmptyText ?: false) { getCommenter = application.emptyTextObj.fix(getCommenter); }
					// Load the commenter entity. If there are existing records, load the Comment object by the primary key.
					if (arrayLen(getCommenter)) {
						CommenterRefDbObj = EntityLoadByPK("Commenter", getCommenter[1]["CommenterId"]);
						// If the commenter was not found, create a new commenter object.
					} else {
						CommenterRefDbObj = entityNew("Commenter");
					}
					// I could store the following user data from the anonymous table, but the records in the anonymous table have a set retention period and want to store the IP and user agent permenently
					CommenterRefDbObj.setIpAddress(application.blog.getIpAddress());
					CommenterRefDbObj.setHttpUserAgent(CGI.Http_User_Agent);
					// And save the fullname, email, and website of the person whom made the comment or the person subscribing to the post.
					CommenterRefDbObj.setFullName(arguments.name);
					CommenterRefDbObj.setEmail(arguments.email);
					CommenterRefDbObj.setWebsite(arguments.website);
					CommenterRefDbObj.setDate(variables.blog.blogNow());
					// Save the commenter entity
					EntitySave(CommenterRefDbObj);
					// //***********************************************************************************************
					// 	Save the comment
					// //************************************************************************************************
					// Load the blog table and get the first record (there only should be one record at this time). This will pass back an object with the value of the blogId. This is needed as the setBlogRef is a foreign key and for some odd reason ColdFusion or Hybernate must have an object passed as a reference instead of a hardcoded value.
					BlogDbObj = entityLoadByPK("Blog", application.BlogDbObj.getBlogId());
					// Get the post ref
					PostRefDbObj = entityLoad("Post", { PostId = arguments.postId }, "true" );
					// Create a new comment entity.
					CommentDbObj = entityNew("Comment");
					// Use the entity objects to set the data.
					CommentDbObj.setBlogRef(BlogDbObj);
					CommentDbObj.setPostRef(PostRefDbObj);
					// The commenter's name, email and website, for every comment. A signed-in admin's comment is also linked to their
					// account (2026-10-22): UserRefDbObj was checked here but never set, so the owner's comments looked like a visitor's.
					CommentDbObj.setCommenterRef(CommenterRefDbObj);
					if (application.Udf.isLoggedIn() and structKeyExists(session, "userName") and len(session.userName)) {
						local.commentUser = entityLoad("Users", { UserName = session.userName }, true);
						if (not isNull(local.commentUser)) {
							CommentDbObj.setUserRef(local.commentUser);
						}
					}
					CommentDbObj.setCommentString(arguments.comments);
					// A reply (2026-10-22): the thread's first comment, on the same post. Replies are one level deep, so a reply to a reply
					// is filed under the comment that started the thread.
					if (arguments.parentCommentId gt 0) {
						local.parentComment = entityLoadByPK("Comment", arguments.parentCommentId);
						if (not isNull(local.parentComment) and not isNull(local.parentComment.getParentCommentRef()) and val(local.parentComment.getParentCommentRef()) gt 0) {
							local.parentComment = entityLoadByPK("Comment", val(local.parentComment.getParentCommentRef()));
						}
						if (not isNull(local.parentComment) and local.parentComment.getPostRef().getPostId() eq arguments.postId) {
							CommentDbObj.setParentCommentRef(local.parentComment.getCommentId());
						}
					}
					CommentDbObj.setCommentUuid(newUuid);
					CommentDbObj.setCommentString(arguments.comments);
					if (len(arguments.datePosted)) {
						CommentDbObj.setDatePosted(arguments.datePosted);
					} else {
						CommentDbObj.setDatePosted(application.blog.blogNow());
					}
					CommentDbObj.setSubscribe(arguments.subscribe);
					CommentDbObj.setApproved(approved);
					CommentDbObj.setPromote(0);
					CommentDbObj.setHide(0);
					// KillComment in BlogCfc is a UUID for some odd reason. I'm going to set this to false.
					CommentDbObj.setRemove(false);
					CommentDbObj.setDate(application.blog.blogNow());
					// //*****************************************************************************************
					// 	If the commenter unsubscribes from one comment, unsubscribe the commenter from all comments in this particular post.
					// //******************************************************************************************
					if (not arguments.subscribe and len(CommenterRefDbObj.getCommenterId())) {
						// The object itself, not its id (2026-12-20): CommenterRef is mapped missingRowIgnored, so Hibernate 5 adds a join for its id, which an UPDATE can't have.
						ormExecuteQuery("UPDATE Comment as Comment SET Comment.Subscribe = false WHERE Comment.PostRef = :post AND Comment.CommenterRef = :commenter", { post = PostRefDbObj, commenter = CommenterRefDbObj });
						// And their follow of this post, if they had one (2026-12-10): the Subscribe box on the comment form adds one.
						removePostSubscription(email = arguments.email, postId = PostRefDbObj.getPostId());
					}
					// cfif not arguments.subscribe
					// And save the comment entity
					// cfset Post.addComment(CommentDbObj)
					EntitySave(CommentDbObj);
				}
				// The post's cached comment list (2026-10-29): an approved comment was counted but not listed until the cache was cleared.
				if (approved) {
					try {
						variables.blog.flushGalaxieCache(type = "comment", postId = PostRefDbObj.getPostId());
					} catch (any cfcatch) {
					}
				}
				// Send out email to the subscribers if the comment was approved and the sendEmail argument is true (which it is by default).
				if (approved and arguments.sendEmail) {
					// One place for this email now (2026-12-10): emailPostSubscribers.
					emailPostSubscribers(CommentDbObj.getCommentId());
				}
				// cfif arguments.approved
				// Return the commentId
				returnValue = CommentDbObj.getCommentId();
				// The events (2026-11-22).
				announce("comment.added", { "commentId": val(returnValue), "postId": val(arguments.postId), "approved": approved eq 1, "repliedTo": val(arguments.parentCommentId) });
				if (approved eq 1) {
					announce("comment.approved", { "commentId": val(returnValue), "postId": val(arguments.postId)});
				}
				// Admin notifications (2026-11-16, owner): a new comment, or someone following a post's comments.
				variables.blog.visitors.adminActivity({ "kind": arguments.subscribeOnly ? "follow" : "comment", "postTitle": PostRefDbObj.getTitle(),
					"name": left(trim(arguments.name), 80), "email": arguments.subscribeOnly ? left(trim(arguments.email), 120) : "", "approved": approved eq 1 });
			} else {
				// Return the existing commentId
				returnValue = getComment[1]["CommentId"];
			}
			// Refresh the Galaxie Cache comment objects
			variables.blog.flushGalaxieCache(type='comment', postId='#arguments.postId#');
			// The admin home's Up next notices it at its next check (AdminHome.cfc changed, 2026-10-28).
			try {
				variables.blog.getAdminHome().changed();
			} catch (any cfcatch) {
			}
		}
		// cfif arrayLen(getPost)
		return returnValue;
	}

	public boolean function sendCommentReplyEmail(required numeric commentId) output="false" hint="A reply (2026-10-22): emails the person whose comment it answers, once the reply is approved. Not when they wrote the reply themselves, and only to an address they gave with their comment, never shown to anyone." {
		var reply = entityLoadByPK("Comment", arguments.commentId);
		var parent = "";
		var toEmail = "";
		var fromName = "";
		var post = "";
		var link = "";
		var body = "";
		var replyLanguage = "";
		if (isNull(reply) or isNull(reply.getParentCommentRef()) or val(reply.getParentCommentRef()) eq 0 or not (reply.getApproved() eq true)) {
			return false;
		}
		// Approved again after its writer changed it (2026-12-12): they were told when it first showed.
		if (shownBeforeEdit(arguments.commentId)) {
			return false;
		}
		parent = entityLoadByPK("Comment", val(reply.getParentCommentRef()));
		if (isNull(parent) or isNull(parent.getCommenterRef())) {
			return false;
		}
		toEmail = trim(parent.getCommenterRef().getEmail() ?: "");
		fromName = isNull(reply.getCommenterRef()) ? "" : trim(reply.getCommenterRef().getFullName() ?: "");
		// A comment that came from elsewhere (a plugin's, eg. a fediverse reply, 2026-12-13) has an address ending in .invalid: no email.
		if (not isValid("email", toEmail) or reFindNoCase("\.invalid$", toEmail) or (not isNull(reply.getCommenterRef()) and compareNoCase(toEmail, trim(reply.getCommenterRef().getEmail() ?: "")) eq 0)) {
			return false;
		}
		try {
			post = reply.getPostRef();
			// In the post's language (5.35): the one the commenter read and wrote in. Empty is the blog's main language.
			replyLanguage = trim(post.getLanguage() ?: "");
			if (not len(replyLanguage)) {
				replyLanguage = application.blog.getMainLanguage();
			}
			if (not len(fromName)) {
				fromName = variables.blog.t("email.someone", {}, replyLanguage);
			}
			link = variables.blog.makeLink(post.getPostId()) & "##c" & reply.getCommentId();
			savecontent variable="body" {
				writeOutput("<p>#replace(encodeForHtml(variables.blog.t("email.replyIntro", { name: fromName }, replyLanguage)), encodeForHtml("{link}"), "<a href=""#link#"">#encodeForHtml(post.getTitle())#</a>")#</p>
<blockquote style=""margin: 0 0 1em 0; padding: 8px 14px; border-left: 4px solid ##cccccc;"">#application.Udf.formatComment(reply.getCommentString())#</blockquote>
<p><a href=""#link#"">#encodeForHtml(variables.blog.t("email.replyJoin", {}, replyLanguage))#</a></p>");
			}
			body = createObject("component", application.rendererComponentPath).renderEmail(email = toEmail, emailTitle = variables.blog.t("email.replyTitle", { name: fromName }, replyLanguage), emailTitleLink = link, emailDesc = post.getTitle(), emailBody = body, language = replyLanguage, callToActionText = variables.blog.t("email.replyButton", {}, replyLanguage), callToActionLink = link);
			variables.utils.mail(to = toEmail, subject = variables.blog.t("email.replySubject", { name: fromName, post: post.getTitle() }, replyLanguage), body = body, cc = "");
			return true;
		} catch (any cfcatch) {
			return false;
		}
	}

	public void function tellMembersAboutComment(required numeric commentId, boolean justApproved="false" hint="An admin just approved it: its writer is told.") output="false" hint="Member notifications for a comment that is now on the page (2026-11-16, owner): the person it replies to (a reply), the members following the post (a new comment), and, when an admin just approved it, the person who wrote it. Each member once, never about their own comment. Members.cfc tellMember checks they are a member. Never stops the caller." {
		var c = "";
		var told = {};
		var writerEmail = "";
		var writerName = "";
		var postTitle = "";
		var parent = "";
		var email = "";
		var subscribers = [];
		var i = 0;
		try {
			if (not structKeyExists(application, "members") or not application.members.isEnabled()) {
				return;
			}
			c = entityLoadByPK("Comment", arguments.commentId);
			if (isNull(c) or not (c.getApproved() eq true)) {
				return;
			}
			writerEmail = isNull(c.getCommenterRef()) ? "" : lCase(trim(c.getCommenterRef().getEmail() ?: ""));
			writerName = isNull(c.getCommenterRef()) ? "" : left(trim(c.getCommenterRef().getFullName() ?: ""), 80);
			postTitle = c.getPostRef().getTitle();
			if (len(writerEmail)) {
				told[writerEmail] = true;
			}
			// The writer hears that it's approved, also when an admin approves their edited comment again (2026-12-12, owner).
			if (arguments.justApproved and len(writerEmail)) {
				application.members.tellMember(writerEmail, { "kind": "approved", "postTitle": postTitle });
			}
			// Approved again after its writer changed it (2026-12-12): everyone else was told when it first showed.
			if (shownBeforeEdit(arguments.commentId)) {
				return;
			}
			if (not isNull(c.getParentCommentRef()) and val(c.getParentCommentRef()) gt 0) {
				parent = entityLoadByPK("Comment", val(c.getParentCommentRef()));
				if (not isNull(parent) and not isNull(parent.getCommenterRef())) {
					email = lCase(trim(parent.getCommenterRef().getEmail() ?: ""));
					if (len(email) and not structKeyExists(told, email)) {
						told[email] = true;
						application.members.tellMember(email, { "kind": "reply", "name": writerName, "postTitle": postTitle });
					}
				}
			}
			subscribers = getSubscriber(postId = c.getPostRef().getPostId(), verifiedOnly = true);
			cfloop(from="1", to=arrayLen(subscribers), index="i") {
				email = lCase(trim(subscribers[i]["SubscriberEmail"] ?: ""));
				if (len(email) and not structKeyExists(told, email)) {
					told[email] = true;
					application.members.tellMember(email, { "kind": "newComment", "name": writerName, "postTitle": postTitle });
				}
			}
		} catch (any cfcatch) {
		}
	}

	public numeric function emailPostSubscribers(required numeric commentId) output="false" hint="Emails the post's confirmed subscribers about a comment that is on the page now (2026-12-10). Everyone who follows the post, site-wide subscribers and per-post ones alike, once each, and never the person who wrote it. Every path that adds or approves a comment calls this, so one comment is one email. Returns how many were sent; never stops the caller." {
		var c = "";
		var sent = 0;
		var told = {};
		var subscribers = [];
		var subscriber = {};
		var email = "";
		var body = "";
		try {
			// The entity, not an HQL read: inside saveComment's transaction it already has the new Approved value.
			c = entityLoadByPK("Comment", arguments.commentId);
			if (isNull(c) or not (c.getApproved() eq true)) {
				return 0;
			}
			// Approved again after its writer changed it (2026-12-12): the subscribers were emailed when it first showed.
			if (shownBeforeEdit(arguments.commentId)) {
				return 0;
			}
			if (not isNull(c.getCommenterRef())) {
				email = lCase(trim(c.getCommenterRef().getEmail() ?: ""));
				if (len(email)) {
					told[email] = true;
				}
			}
			// A reply: the person it answers has sendCommentReplyEmail's email about it, so not this one as well.
			if (not isNull(c.getParentCommentRef()) and val(c.getParentCommentRef()) gt 0) {
				local.parent = entityLoadByPK("Comment", val(c.getParentCommentRef()));
				if (not isNull(local.parent) and not isNull(local.parent.getCommenterRef())) {
					email = lCase(trim(local.parent.getCommenterRef().getEmail() ?: ""));
					if (isValid("email", email)) {
						told[email] = true;
					}
				}
			}
			subscribers = getSubscriber(postId = c.getPostRef().getPostId(), verifiedOnly = true);
			for (subscriber in subscribers) {
				email = lCase(trim(subscriber["SubscriberEmail"] ?: ""));
				if (not len(email) or structKeyExists(told, email)) {
					continue;
				}
				told[email] = true;
				// One address or mail problem doesn't stop the others (the Email Log has it).
				try {
					body = RendererObj.renderCommentEmailToPostSubscribers(commentId = arguments.commentId, emailTo = subscriber["SubscriberEmail"]);
					UtilsObj.mail(to = subscriber["SubscriberEmail"], subject = application.blog.t("email.commentSubject", { blog: application.BlogDbObj.getBlogTitle() }), body = body);
					sent++;
				} catch (any cfcatch) {
				}
			}
		} catch (any cfcatch) {
			cflog(file="galaxieBlogErrors", type="error", text=(request.galaxieLogSite ?: "") & "emailPostSubscribers: comment #arguments.commentId#: #cfcatch.message#");
		}
		return sent;
	}

	// ********************************************************************************************************
	// 	Subscribers
	// *********************************************************************************************************

	private boolean function shownBeforeEdit(required numeric commentId) output="false" hint="Whether the comment was on the page before its writer changed it and it went back into moderation (models/CommentEdits.cfc, 2026-12-12)." {
		try {
			return createObject("component", application.modelsComponentPath & ".CommentEdits").init().wasShownBefore(arguments.commentId);
		} catch (any cfcatch) {
			return false;
		}
	}

	public boolean function hasSubscriberBeenVerified(required string subscriberEmail="") output="false" hint="Determines if a subscriber has previously been verified. We don't  want to have a subsriber re-verify themselves everytime they want to subscribe to a post." {
		cfquery(name="Data", dbtype="hql") {
			writeOutput(" SELECT new Map (
				SubscriberId as SubscriberId
				)
				FROM Subscriber
				WHERE SubscriberEmail = ");
			cfqueryparam(value=arguments.subscriberEmail, cfsqltype="cf_sql_varchar");
			writeOutput(" AND SubscriberVerified = ");
			cfqueryparam(value="1", cfsqltype="cf_sql_bit");
		}
		if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
		if (arrayLen(Data)) {
			subscriberVerified = true;
		} else {
			subscriberVerified = false;
		}
		return subscriberVerified;
	}

	public string function getSubscriberEmailList() output="false" hint="Returns a list of all people subscribed to the blog." {
		param name="local.subscriberEmailList" default="" type="string";
		// Get the data.
		cfinvoke(method="getSubscriber", returnVariable="Data") {
			cfinvokeargument(name="verifiedOnly", value="false");
		}
		// Loop through the data and build the list
		if (arrayLen(Data)) {
			// Loop through the array and set the subscribe flag to false.
			cfloop(from="1", to=arrayLen(Data), index="i") {
				subscriberEmailList = listAppend(subscriberEmailList, Data[i]["SubscriberEmail"]);
			}
		}
		return subscriberEmailList;
	}

	public array function getSubscriber(string subscriberId="", string postId="", string anonymousUserId="", string ipAddressId="", string subscriberEmail="", string subscriberToken="", boolean verifiedOnly="false", any subscribeAll="" hint="true or false to filter on it. Left out: true, unless a postId is given (2026-12-10), so a post's list has its per-post subscribers as well as the site-wide ones that follow it.", boolean active="true") output="false" hint="Get the subscriber details. One row a subscriber, except with a postId (2026-12-10): a subscriber who follows several posts used to come back once a post, so a new-post email reached them as many times." {
		var Data = "[]";
		var seen = {};
		var row = {};
		var result = [];
		if (not len(arguments.subscribeAll) and not len(arguments.postId)) {
			arguments.subscribeAll = true;
		}
		cfquery(name="Data", dbtype="hql") {
			writeOutput(" SELECT new Map (
				Subscriber.SubscriberId as SubscriberId,
				Subscriber.SubscriberEmail as SubscriberEmail,
				Subscriber.SubscriberToken as SubscriberToken,
				Subscriber.SubscriberVerified as SubscriberVerified,
				Subscriber.SubscribeAll as SubscribeAll,
				Subscriber.Active as Active,
				Subscriber.Date as Date,
				SubscriberPosts.PostId as PostId,
				SubscriberPosts.Title as PostTitle,
				AnonymousUser.AnonymousUserId as AnonymousUserId,
				HttpUserAgent.HttpUserAgentId as HttpUserAgentId,
				HttpUserAgent.HttpUserAgentString as HttpUserAgent,
				IpAddress.IpAddressId as IpAddressId,
				IpAddress.IpAddressString as IpAddress
				)
				FROM Subscriber as Subscriber
				LEFT JOIN Subscriber.SubscriberPosts as SubscriberPosts
				LEFT JOIN Subscriber.AnonymousUserRef as AnonymousUser
				LEFT JOIN AnonymousUser.HttpUserAgentRef as HttpUserAgent
				LEFT JOIN AnonymousUser.IpAddressRef as IpAddress
				WHERE 0=0 ");
			if (len(arguments.subscriberId)) {
				writeOutput(" AND Subscriber.SubscriberId = ");
				cfqueryparam(value=arguments.subscriberId, cfsqltype="cf_sql_integer");
			}
			if (len(arguments.anonymousUserId)) {
				writeOutput(" AND AnonymousUser.AnonymousUserId = ");
				cfqueryparam(value=arguments.anonymousUserId, cfsqltype="cf_sql_varchar");
			}
			if (len(arguments.ipAddressId)) {
				writeOutput(" AND IpAddress.IpAddressId = ");
				cfqueryparam(value=arguments.ipAddressId, cfsqltype="cf_sql_varchar");
			}
			if (len(arguments.subscriberEmail)) {
				writeOutput(" AND Subscriber.SubscriberEmail = ");
				cfqueryparam(value=arguments.subscriberEmail, cfsqltype="cf_sql_varchar");
			}
			if (len(arguments.subscriberToken)) {
				writeOutput(" AND Subscriber.SubscriberToken = ");
				cfqueryparam(value=arguments.subscriberToken, cfsqltype="cf_sql_varchar");
			}
			if (arguments.verifiedOnly) {
				writeOutput(" AND Subscriber.SubscriberVerified = ");
				cfqueryparam(value=arguments.verifiedOnly, cfsqltype="cf_sql_bit");
			}
			if (isBoolean(arguments.subscribeAll)) {
				writeOutput(" AND Subscriber.SubscribeAll = ");
				cfqueryparam(value=arguments.subscribeAll ? true : false, cfsqltype="cf_sql_bit");
			}
			if (len(arguments.postId)) {
				// Bound (2026-12-10). A postId that isn't a number matches nothing, instead of every subscriber.
				writeOutput(" AND SubscriberPosts.PostId = "); cfqueryparam(value=isValid("integer", arguments.postId) ? arguments.postId : 0, cfsqltype="integer"); writeOutput(" ");
			}
			if (len(arguments.active)) {
				writeOutput(" AND Subscriber.Active = ");
				cfqueryparam(value=arguments.active, cfsqltype="cf_sql_bit");
			}
			writeOutput(" AND Subscriber.BlogRef.BlogId = "); cfqueryparam(value=application.BlogDbObj.getBlogId(), cfsqltype="integer"); writeOutput(" ");
			writeOutput(" ORDER BY Subscriber.Date DESC, Subscriber.SubscriberId DESC ");
		}
		if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
		if (len(arguments.postId)) {
			return Data;
		}
		for (row in Data) {
			if (not structKeyExists(seen, row["SubscriberId"])) {
				seen[row["SubscriberId"]] = true;
				arrayAppend(result, row);
			}
		}
		return result;
	}

	public string function addSubscriber(required string email, string postId="" hint="Subscribes them to the new comments on this post (the post's Subscribe button, or the Subscribe box on the comment form). Left out: to the whole blog.", string anonymousUserId="" hint="Will save the anonymousUserId if logging is enabled.") output="false" hint="Adds a subscriber to the blog, or to one post. Returns the subscriber's token, for the confirmation email; an empty string when nothing was added." {
		/* Rewritten 2026-12-10 (owner: per-post subscriptions). A post subscription is a PostSubscriber row (the post and the
		subscriber), and one Subscriber a blog and an address, whatever they follow. Before, a new post subscriber was saved with a
		setPostRef that Subscriber doesn't have, so it stopped with an error and nothing was linked; the 'already following' check
		asked for that missing PostRef too; and a site-wide subscriber who subscribed to a post was never linked to it. */
		var token = createUUID();
		var subscribers = [];
		var links = [];
		var SubscriberDbObj = "";
		var PostDbObj = "";
		var AnonymousUserDbObj = "";
		var isNew = false;
		var linked = false;
		// Only a real email address is saved (2026-12-02). An empty token means nothing was added.
		arguments.email = trim(arguments.email);
		if (not isValid("email", arguments.email)) {
			return "";
		}
		// The post, when they're subscribing to one. A postId that isn't a post adds nothing.
		if (len(arguments.postId)) {
			if (isValid("integer", arguments.postId)) {
				PostDbObj = entityLoadByPK("Post", arguments.postId);
			}
			if (isNull(PostDbObj) or isSimpleValue(PostDbObj)) {
				return "";
			}
		}
		// Load the anonymousUser object if it exists
		if (len(arguments.anonymousUserId) and isNumeric(arguments.anonymousUserId)) {
			AnonymousUserDbObj = entityLoadByPK("AnonymousUser", arguments.anonymousUserId);
		}
		// Their subscriber row on this blog: with a post, any of theirs (a site-wide one first); without one, a site-wide one, as before.
		cfquery(name="subscribers", dbtype="hql") {
			writeOutput(" SELECT new Map (
				Subscriber.SubscriberId as SubscriberId
				)
				FROM Subscriber as Subscriber
				WHERE Subscriber.SubscriberEmail = ");
			cfqueryparam(value=arguments.email, cfsqltype="cf_sql_varchar", maxlength="255");
			if (not len(arguments.postId)) {
				writeOutput(" AND Subscriber.SubscribeAll = true ");
			}
			writeOutput(" AND Subscriber.BlogRef.BlogId = "); cfqueryparam(value=application.BlogDbObj.getBlogId(), cfsqltype="integer"); writeOutput("
				ORDER BY Subscriber.SubscribeAll DESC, Subscriber.SubscriberId ");
		}
		if (application.oracleEmptyText ?: false) { subscribers = application.emptyTextObj.fix(subscribers); }
		transaction {
			if (arrayLen(subscribers)) {
				// Already a subscriber: the most current anonymousUserId and date.
				SubscriberDbObj = entityLoadByPK("Subscriber", subscribers[1]["SubscriberId"]);
				// Their own token (2026-12-02): a new one was returned but never saved, so the confirm link in a second email didn't work.
				if (len(SubscriberDbObj.getSubscriberToken() ?: "")) {
					token = SubscriberDbObj.getSubscriberToken();
				} else {
					SubscriberDbObj.setSubscriberToken(token);
				}
			} else {
				isNew = true;
				SubscriberDbObj = entityNew("Subscriber");
				// The row from this request, not the copy Application.cfc keeps between requests (as Members.cfc, 2026-12-09).
				SubscriberDbObj.setBlogRef(entityLoadByPK("Blog", application.BlogDbObj.getBlogId()));
				SubscriberDbObj.setSubscriberEmail(arguments.email);
				SubscriberDbObj.setSubscriberToken(token);
				// Not verified until they click the link in the confirmation email.
				SubscriberDbObj.setSubscriberVerified(false);
				// A post subscriber follows that post only; the post is linked below.
				SubscriberDbObj.setSubscribeAll(len(arguments.postId) ? false : true);
				SubscriberDbObj.setActive(true);
			}
			if (not isNull(AnonymousUserDbObj) and not isSimpleValue(AnonymousUserDbObj)) {
				SubscriberDbObj.setAnonymousUserRef(AnonymousUserDbObj);
			}
			SubscriberDbObj.setDate(variables.blog.blogNow());
			EntitySave(SubscriberDbObj);
			// The post (2026-12-10): one PostSubscriber row a subscriber and a post.
			if (len(arguments.postId)) {
				cfquery(name="links", dbtype="hql") {
					writeOutput(" SELECT new Map (
						PostSubscriber.PostSubscriberId as PostSubscriberId
						)
						FROM PostSubscriber as PostSubscriber
						WHERE PostSubscriber.SubscriberRef.SubscriberId = "); cfqueryparam(value=SubscriberDbObj.getSubscriberId(), cfsqltype="integer"); writeOutput("
						AND PostSubscriber.PostRef.PostId = "); cfqueryparam(value=PostDbObj.getPostId(), cfsqltype="integer"); writeOutput(" ");
				}
				if (application.oracleEmptyText ?: false) { links = application.emptyTextObj.fix(links); }
				if (not arrayLen(links)) {
					local.PostSubscriberDbObj = entityNew("PostSubscriber");
					local.PostSubscriberDbObj.setPostRef(PostDbObj);
					local.PostSubscriberDbObj.setSubscriberRef(SubscriberDbObj);
					local.PostSubscriberDbObj.setDate(variables.blog.blogNow());
					EntitySave(local.PostSubscriberDbObj);
					linked = true;
				}
			}
		}
		// Admin notifications (2026-11-16, owner): a new subscriber, to the blog or to one post (2026-12-10: and a subscriber's new post).
		if (isNew or linked) {
			variables.blog.visitors.adminActivity({ "kind": "subscriber", "email": left(trim(arguments.email), 120),
				"postTitle": len(arguments.postId) ? PostDbObj.getTitle() : "" });
		}
		// Return the token
		return token;
	}

	public void function removePostSubscription(required string email, required numeric postId) output="false" hint="Stops one address's new-comment emails for one post (2026-12-10): its PostSubscriber row, whichever of their subscriber rows has it. A site-wide subscription stays." {
		cfquery(name="local.removed", dbtype="hql") {
			writeOutput(" DELETE FROM PostSubscriber as PostSubscriber
				WHERE PostSubscriber.PostRef.PostId = "); cfqueryparam(value=arguments.postId, cfsqltype="integer"); writeOutput("
				AND PostSubscriber.SubscriberRef.SubscriberId IN (
					SELECT Subscriber.SubscriberId FROM Subscriber as Subscriber
					WHERE Subscriber.SubscriberEmail = "); cfqueryparam(value=trim(arguments.email), cfsqltype="cf_sql_varchar", maxlength="255"); writeOutput("
					AND Subscriber.BlogRef.BlogId = "); cfqueryparam(value=application.BlogDbObj.getBlogId(), cfsqltype="integer"); writeOutput("
				) ");
		}
	}

	public void function deleteSubscriberById(required numeric subscriberId) output="false" hint="Deletes a subscriber and their PostSubscriber rows, the posts they follow (2026-12-10). With HQL, not entityDelete: Subscriber's SubscriberPosts is cascade=all, so deleting the entity would try to delete the posts it follows too." {
		cfquery(name="local.removedLinks", dbtype="hql") {
			writeOutput(" DELETE FROM PostSubscriber as PostSubscriber WHERE PostSubscriber.SubscriberRef.SubscriberId = "); cfqueryparam(value=arguments.subscriberId, cfsqltype="integer"); writeOutput(" ");
		}
		cfquery(name="local.removedSubscriber", dbtype="hql") {
			writeOutput(" DELETE FROM Subscriber as Subscriber WHERE Subscriber.SubscriberId = "); cfqueryparam(value=arguments.subscriberId, cfsqltype="integer"); writeOutput("
				AND Subscriber.BlogRef.BlogId = "); cfqueryparam(value=application.BlogDbObj.getBlogId(), cfsqltype="integer"); writeOutput(" ");
		}
	}

	public void function confirmSubscription(uuid token, string email) output="false" hint="Confirms a user's subscription to the blog." {
		// Load the entity by the email.
		CommentDbObj = entityLoad("Subscriber", { Email = arguments.email }, "true" );
		// Use the entity objects to set the data.
		SubscriberDbObj.setBlogRef(BlogRef);
		// The postRef should be left blank. its not an option in BlogCfc.
		SubscriberDbObj.setSubscriberEmail(email);
		SubscriberDbObj.setSubscriberToken(token);
		SubscriberDbObj.setSubscriberVerified(verified);
		// In BlogCfc, all subscribers subsribe to everything.
		SubscriberDbObj.setSubscribeAll(1);
		SubscriberDbObj.setDate(variables.blog.blogNow());
		cfquery(name="Data", dbtype="hql") {
			writeOutput(" UPDATE Subscriber as Subscriber
				SET
				SubscriberVerified = true
				WHERE
				Subscriber.BlogRef.BlogId = #application.BlogDbObj.getBlogId()# ");
			if (structKeyExists(arguments, "token")) {
				writeOutput(" AND SubscriberToken = ");
				cfqueryparam(cfsqltype="cf_sql_varchar", maxlength="35", value=arguments.token);
			} else if (structKeyExists(arguments, "email")) {
				writeOutput(" AND SubscriberEmail = ");
				cfqueryparam(value=arguments.name, cfsqltype="cf_sql_varchar", maxlength="100");
			} else {
				throw(message="Invalid call to confirmSubscription. Must pass token or email.");
			}
		}
	}

	// I need to use this on the subscription interface on via the new subscription pod that I wrote. I need to rewrite this as I need to it return information. The current implementation is used on a different page and it fails when the token does not match the UUID in the database. I don't  want the index page to always fail as I am writing a SPA application, and need better error handling. However, the previous function which this is based on it used in the admin areas, and I don't  want to screw that side up, so here is my new function.
	public boolean function confirmSubscriptionViaToken(required uuid token) output="false" hint="Confirms a user's subscription to the blog. This should also confirm any post subscriptions." {
		param name="local.subscribed" default="false" type="boolean";
		if (isValid("UUID", arguments.token)) {
			// Get the email address from the token
			cfquery(name="Data", dbtype="hql") {
				writeOutput(" SELECT new Map (
					SubscriberEmail as SubscriberEmail
					)
					FROM
					Subscriber
					WHERE SubscriberToken = ");
				cfqueryparam(value=arguments.token, cfsqltype="cf_sql_varchar", maxlength="35");
			}
			if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
			if (arrayLen(Data)) {
				cfquery(name="updateSubscriber", dbtype="hql") {
					writeOutput(" UPDATE	Subscriber
						SET		SubscriberVerified = true
						WHERE	SubscriberEmail = ");
					cfqueryparam(value=Data[1]["SubscriberEmail"], cfsqltype="cf_sql_varchar", maxlength="125");
				}
				subscribed = true;
			}
			// cfif arrayLen(Data) eq 0
		}
		// cfif isValid("UUID", arguments.token)
		return subscribed;
	}

	public boolean function unSubscribeFromPost(required string subscriberToken) output="false" hint="Removes a subscriber from a post. This is not used yet." {
		// deleteSubscriberById (2026-12-10): entityDelete would cascade to the posts they follow.
		var rows = entityLoad("Subscriber", { SubscriberToken = arguments.subscriberToken });
		var row = "";
		transaction {
			for (row in rows) {
				deleteSubscriberById(row.getSubscriberId());
			}
		}
		return true;
	}

	public boolean function removeSubscriber(required string email, uuid token) output="false" hint="Removes a subscriber. This will remove all of the users subscriptions including posts." {
		if (not application.Udf.isLoggedIn() and not structKeyExists(arguments,"token")) {
			variables.utils.throw("Unauthorized removal.");
		}
		// Verify the token before removing. This is a safety check.
		cfquery(name="Data", dbtype="hql") {
			writeOutput(" SELECT SubscriberEmail
				FROM Subscriber
				WHERE SubscriberEmail = ");
			cfqueryparam(value=arguments.email, cfsqltype="cf_sql_varchar", maxlength="125");
			writeOutput(" AND SubscriberToken = ");
			cfqueryparam(value=arguments.token, cfsqltype="cf_sql_varchar", maxlength="75");
		}
		if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
		if (arrayLen(Data)) {
			/* Every row for the address on this blog, and the posts it follows (2026-12-10): with HQL in deleteSubscriberById, as
			entityDelete would cascade to the posts. entityLoad with unique stopped with an error when an address had two rows. */
			cfquery(name="local.rows", dbtype="hql") {
				writeOutput(" SELECT new Map (Subscriber.SubscriberId as SubscriberId)
					FROM Subscriber as Subscriber
					WHERE Subscriber.SubscriberEmail = ");
				cfqueryparam(value=arguments.email, cfsqltype="cf_sql_varchar", maxlength="255");
				writeOutput(" AND Subscriber.BlogRef.BlogId = "); cfqueryparam(value=application.BlogDbObj.getBlogId(), cfsqltype="integer"); writeOutput(" ");
			}
			if (application.oracleEmptyText ?: false) { local.rows = application.emptyTextObj.fix(local.rows); }
			transaction {
				for (local.row in local.rows) {
					deleteSubscriberById(local.row["SubscriberId"]);
				}
			}
			// Return true
			return true;
		} else {
			// Return false
			return false;
		}
	}

	public void function removeUnverifiedSubscribers() output="false" hint="Removes all subscribers who are not verified." {
		if (not application.Udf.isLoggedIn()) {
			variables.utils.throw("Unauthorized removal.");
		}
		// SubscriberVerified, and the posts they follow first (2026-12-10): Verified isn't a Subscriber property, so this stopped with an error.
		cfquery(name="local.rows", dbtype="hql") {
			writeOutput(" SELECT new Map (Subscriber.SubscriberId as SubscriberId)
				FROM Subscriber as Subscriber
				WHERE (Subscriber.SubscriberVerified = false OR Subscriber.SubscriberVerified IS NULL)
				AND Subscriber.BlogRef.BlogId = "); cfqueryparam(value=application.BlogDbObj.getBlogId(), cfsqltype="integer"); writeOutput(" ");
		}
		if (application.oracleEmptyText ?: false) { local.rows = application.emptyTextObj.fix(local.rows); }
		transaction {
			for (local.row in local.rows) {
				deleteSubscriberById(local.row["SubscriberId"]);
			}
		}
	}

	// ********************************************************************************************************
	// 	Comments
	// *********************************************************************************************************

	public array function getRecentComments(numeric maxEntries="9") output="false" hint="Returns the last N comments for a specific blog." {
		var Data = [];
		cfquery(name="Data", dbtype="hql", ormoptions={maxresults=arguments.maxEntries}) {
			writeOutput(" SELECT new Map (
				Comment.CommentId as CommentId,
				Comment.CommentUuid as CommentUuid,
				Comment.CommentString as Comment,
				Post.PostId as PostId,
				Post.PostUuid as PostUuid,
				Post.PostAlias as PostAlias,
				Post.Title as PostTitle,
				Post.DatePosted as PostDatePosted,
				User.UserId as UserId,
				User.FullName as UserFullName,
				User.Email as UserEmail,
				Commenter.FullName as CommenterFullName,
				Commenter.Email as CommenterEmail,
				Comment.DatePosted as DatePosted
				)
				FROM Post as Post ");
			writeOutput(" LEFT JOIN Post.UserRef as User ");
			writeOutput(" LEFT JOIN Post.Comments as Comment ");
			writeOutput(" JOIN Comment.CommenterRef as Commenter
				WHERE 0=0
				AND Post.Remove = ");
			cfqueryparam(value="0", cfsqltype="cf_sql_bit");
			writeOutput(" AND Comment.Remove = ");
			cfqueryparam(value="0", cfsqltype="cf_sql_bit");
			writeOutput(" AND Post.Released = ");
			cfqueryparam(value="1", cfsqltype="cf_sql_bit");
			writeOutput(" AND (Post.ReadAccess IS NULL OR Post.ReadAccess = '')
				AND Comment.Spam <> ");
			cfqueryparam(value="1", cfsqltype="cf_sql_bit");
			writeOutput(" AND Comment.Hide <> ");
			cfqueryparam(value="1", cfsqltype="cf_sql_bit");
			writeOutput(" AND (Comment.Approved = ");
			cfqueryparam(value="1", cfsqltype="cf_sql_bit");
			writeOutput(" OR Comment.Approved IS NULL) ");
			writeOutput(" AND Post.BlogRef.BlogId = #application.BlogDbObj.getBlogId()# #variables.blog.shownLanguagesHql()#
				ORDER BY Comment.DatePosted DESC ");
		}
		if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
		return Data;
	}

	public numeric function getNumberUnmoderated() output="false" hint="Returns the number of unmodderated comments for a specific blog entry." {
		var Data = "[]";
		cfquery(name="Data", dbtype="hql") {
			writeOutput(" SELECT new Map (
				count(Comment.Moderated )as NumModeratedPosts
				)
				FROM Comment as Comment
				WHERE Comment.BlogRef.BlogId = ");
			cfqueryparam(cfsqltype="cf_sql_integer", value=application.BlogDbObj.getBlogId());
		}
		if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
		if (arrayLen(Data)) {
			numModeratedPosts = Data[1]["NumModeratedPosts"];
		} else {
			numModeratedPosts = 0;
		}
		return numModeratedPosts;
	}

	public function saveComment(required numeric commentId, required string name, required string email, required string website, required string ipAddress, required string userAgent, required string comments, required boolean approved="false", boolean remove="false", boolean spam="false", boolean subscribe="false", boolean moderated="false", boolean promote="false") output="false" hint="Saves a comment." {
		// The comment comes from the Comment Detail window's editor as HTML, and it is shown as HTML on the post and in the Comments grid. Clean it so that a script or an event handler (such as onerror) can't be saved with it (2026-12-19). A visitor's comment is encoded by addComment instead.
		arguments.comments = createObject("component", application.jsoupComponentPath).sanitizeCommentHtml(arguments.comments);
		arguments.name = left(arguments.name,125);
		arguments.email = left(arguments.email,125);
		arguments.website = left(arguments.website,255);
		// Automatically approve a new comment if moderation is not turned on or if the user is logged in. Only a new one (2026-12-20):
		// it also ran when the comment window saved, so unticking Approved there did nothing.
		if (not len(arguments.commentId) and (not arguments.moderated or application.Udf.isLoggedIn())) {
			arguments.approved = 1;
		}
		// An old comment with no Approved value is on the page: saving it isn't approving it, so no emails (2026-12-21).
		local.noApprovedValue = isNumeric(arguments.commentId) and hasNoApprovedValue(val(arguments.commentId));
		transaction {
			// **********************************************************************************************
			// Save the user or commenter
			// *************************************************************************************************
			// The comment will use a UserRef if the commenter is a blog user (ie an admin or other role)
			// 2026-12-07: by list; two records with one email stopped the save (NonUniqueResultException).
			structDelete(variables, "UserDbObj");
			structDelete(variables, "CommenterDbObj");
			local.matchingUsers = entityLoad("Users", { Email = trim(arguments.email) }, "UserId asc");
			if (arrayLen(local.matchingUsers)) {
				UserDbObj = local.matchingUsers[1];
			}
			// The person making the comment is a generic commenter.
			if (not isDefined("UserDbObj")) {
				// See if the commenter already exists.
				local.matchingCommenters = entityLoad("Commenter", { Email = trim(arguments.email) }, "CommenterId asc");
				if (len(arguments.commentId) and arrayLen(local.matchingCommenters) gt 1) {
					local.currentComment = entityLoadByPK("Comment", val(arguments.commentId));
					if (not isNull(local.currentComment) and not isNull(local.currentComment.getCommenterRef())) {
						for (local.thisCommenter in local.matchingCommenters) {
							if (local.thisCommenter.getCommenterId() eq local.currentComment.getCommenterRef().getCommenterId()) {
								CommenterDbObj = local.thisCommenter;
								break;
							}
						}
					}
				}
				if (not isDefined("CommenterDbObj") and arrayLen(local.matchingCommenters)) {
					CommenterDbObj = local.matchingCommenters[1];
				}
				// If commenter does not exist, create a new commenter entity.
				if (not isDefined("CommenterDbObj")) {
					CommenterDbObj =  entityNew("Commenter");
				}
				// 2026-11-22: this looked up a visitor record here and set it on the commenter with setAnonymousUserRef. The Commenter
				// entity has no such property, and the record it found was the admin's own (this request), not the commenter's, so saving a
				// visitor's comment in the comment window always stopped with an error. The commenter's IP address and browser are saved below.
				CommenterDbObj.setFullName(arguments.name);
				CommenterDbObj.setEmail(arguments.email);
				CommenterDbObj.setWebsite(arguments.website);
				CommenterDbObj.setIpAddress(arguments.ipAddress);
				CommenterDbObj.setHttpUserAgent(arguments.userAgent);
				// Ban the user if this is spam
				if (arguments.spam) {
					CommenterDbObj.setBanned(true);
				}
			}
			// cfif not isDefined("UserDbObj")
			// **********************************************************************************************
			// Save the comment
			// *************************************************************************************************
			// Load the entity by the comment id. This is only available on update.
			if (len(arguments.commentId)) {
				CommentDbObj = entityLoad("Comment", { CommentId = trim(arguments.commentId) }, "true" );
			} else {
				CommentDbObj = entityNew("Comment");
			}
			// Save the user or commenter
			if (isDefined("UserDbObj")) {
				CommentDbObj.setUserRef(UserDbObj);
			} else {
				CommentDbObj.setCommenterRef(CommenterDbObj);
			}
			CommentDbObj.setCommentString(arguments.comments);
			// don't  update the date posted if we are editing an existing comment
			if (not len(arguments.commentId)) {
				CommentDbObj.setDatePosted(variables.blog.blogNow());
			}
			CommentDbObj.setSubscribe(arguments.subscribe);
			CommentDbObj.setModerated(arguments.moderated);
			// Whether it was approved before this save (2026-11-22), so the post's subscribers are only emailed when it is just approved.
			local.wasApproved = local.noApprovedValue or (not isNull(CommentDbObj.getApproved()) and isBoolean(CommentDbObj.getApproved()) and CommentDbObj.getApproved());
			CommentDbObj.setApproved(arguments.approved);
			CommentDbObj.setSpam(arguments.spam);
			// Spam is removed too (2026-12-20): the update below does it for all of the person's comments, but on Lucee this comment's own save came after it.
			CommentDbObj.setRemove(arguments.remove or arguments.spam);
			// Hide is not yet used. It is intended to allow the post to be seen by someone that is under a temporary ban without showing it to the general public. I am not yet there in my code.
			CommentDbObj.setHide(0);
			// Promote is not yet used.
			CommentDbObj.setPromote(0);
			CommentDbObj.setDate(variables.blog.blogNow());
			// Save the commenter (a blog user's comment has none, 2026-12-07)
			if (isDefined("CommenterDbObj")) {
				EntitySave(CommenterDbObj);
			}
			// Save the comment.
			EntitySave(CommentDbObj);
			// The post's cached comment list (2026-10-29): an approved or edited comment was counted but not listed until the cache was cleared.
			try {
				variables.blog.flushGalaxieCache(type = "comment", postId = CommentDbObj.getPostRef().getPostId());
			} catch (any cfcatch) {
			}
			// **********************************************************************************************
			// Remove ALL of the users comments if this is spam (note: we're not deleting, just removing for now)
			// *************************************************************************************************
			if (arguments.spam) {
				// Load the commenter object that was just saved.
				CommentDbObj = entityLoad("Comment", { CommentId = trim(arguments.commentId) }, "true" );
				// Get all of the records for this user or commenter and set them to spam
				// The object itself, not its id (2026-12-20): CommenterRef is mapped missingRowIgnored, so Hibernate 5 adds a join for its id, which an UPDATE can't have.
				// A comment by one of the blog's users has no commenter (2026-12-20: marking it as spam stopped with an error).
				if (isDefined("UserDbObj")) {
					ormExecuteQuery("UPDATE Comment as Comment SET Comment.Spam = true, Comment.Remove = true WHERE Comment.UserRef = :user", { user = UserDbObj });
				} else {
					ormExecuteQuery("UPDATE Comment as Comment SET Comment.Spam = true, Comment.Remove = true WHERE Comment.CommenterRef = :commenter", { commenter = CommenterDbObj });
				}
			}
			// cfif arguments.spam
		}
		// Refresh the galaxie cache
		if (arguments.approved) {
			variables.blog.flushGalaxieCache(type='comment', postId=CommentDbObj.getPostRef().getPostId());
		}
		// A waiting comment was just approved in the comment window: the same as the grids' approve (2026-12-22, owner). The person a reply
		// answers, its writer and the post's members, and the post's subscribers, once each. After the transaction, so an email can't
		// undo the save. Not when it is marked as spam or removed in the same save: then it isn't on the post.
		if (arguments.approved and not local.wasApproved and not arguments.spam and not arguments.remove) {
			local.approvedId = val(CommentDbObj.getCommentId());
			try { announce("comment.approved", { "commentId": local.approvedId, "postId": val(CommentDbObj.getPostRef().getPostId()) }); } catch (any hookError) {}
			try { sendCommentReplyEmail(local.approvedId); } catch (any cfcatch) {}
			tellMembersAboutComment(local.approvedId, true);
			emailPostSubscribers(local.approvedId);
		}
		return serializeJson(arguments.commentId);
	}

	public void function setModeratedComment(required string id) output="false" hint="Sets a comment to approved" {
		cfquery(name="Data", dbtype="hql") {
			writeOutput(" UPDATE Post
				SET Moderated = ");
			cfqueryparam(value="1", cfsqltype="bit");
			writeOutput(" WHERE PostId = ");
			cfqueryparam(value=arguments.id, cfsqltype="cf_sql_integer");
		}
	}

	public void function killComment(required numeric kid) output="false" hint="Deletes a comment based on a separate id to identify the comment in email to the blog admin." {
		var q = "";
		cfquery(name="Data", dbtype="hql") {
			writeOutput(" DELETE FROM Comment
				WHERE Remove = ");
			cfqueryparam(value="1", cfsqltype="bit");
		}
	}

	// ********************************************************************************************************
	// 	Reactions
	// *********************************************************************************************************

	public numeric function getPostLikeCount(numeric postId="") output="false" hint="Gets the current reactions (like or dislike)" {
		param name="local.likes" type="numeric" default="0";
		// This is a bit redundant, but validate that the postId is numeric. Using cfqueryparams with primary keys causes an error when using ORM
		if (not isNumeric(arguments.postId)) {
			variables.utils.throw("'#arguments.postid#' must be numeric.");
		}
		// See if this user already hit a like or dislike. I want to save unique results. I need to use the db objects to extract the IDs
		cfquery(name="getPostLikes", dbtype="hql") {
			writeOutput(" SELECT new Map (
				COUNT(PostRatingId) as LikeCount
				)
				FROM PostRating as PostRating
				WHERE 0=0
				AND Helpful = true
				AND PostRating.PostRef.PostId = #arguments.postId# ");
		}
		if (application.oracleEmptyText ?: false) { getPostLikes = application.emptyTextObj.fix(getPostLikes); }
		// Insert a record if it does not exist
		if (arrayLen(getPostLikes)) {
			likeCount = getPostLikes[1]["LikeCount"];
		}
		return likeCount;
	}

	public numeric function getPostDislikeCount(numeric postId="") output="false" hint="Gets the current reactions (like or dislike)" {
		param name="local.dislikes" type="numeric" default="0";
		// This is a bit redundant, but validate that the postId is numeric. Using cfqueryparams with primary keys causes an error when using ORM
		if (not isNumeric(arguments.postId)) {
			variables.utils.throw("'#arguments.postid#' must be numeric.");
		}
		// See if this user already hit a like or dislike. I want to save unique results. I need to use the db objects to extract the IDs
		cfquery(name="getPostDislikes", dbtype="hql") {
			writeOutput(" SELECT new Map (
				COUNT(PostRatingId) as DislikeCount
				)
				FROM PostRating as PostRating
				WHERE 0=0
				AND Unhelpful = true
				AND PostRating.PostRef.PostId = #arguments.postId# ");
		}
		if (application.oracleEmptyText ?: false) { getPostDislikes = application.emptyTextObj.fix(getPostDislikes); }
		// Insert a record if it does not exist
		if (arrayLen(getPostDislikes)) {
			dislikeCount = getPostDislikes[1]["DislikeCount"];
		}
		return dislikeCount;
	}

	public string function myVotes(numeric postId="", numeric anonymousUserId="") output="false" hint="Determines if the user already voted for a like or dislike. Returns a list separated by an underscore ('likes_dislikes')" {
		// This is a bit redundant, but validate that the postId is numeric. Using cfqueryparams with primary keys causes an error when using ORM
		if (not isNumeric(arguments.postId)) {
			variables.utils.throw("'#arguments.postid#' must be numeric.");
		}
		if (not isNumeric(arguments.anonymousUserId)) {
			variables.utils.throw("'#arguments.anonymousUserId#' must be numeric.");
		}
		// See if this user already hit a like or dislike. I want to save unique results. I need to use the db objects to extract the IDs
		cfquery(name="MyLikes", dbtype="hql") {
			writeOutput(" SELECT new Map (
				COUNT(Helpful) as HelpfulCount
				)
				FROM PostRating as PostRating
				WHERE 0=0
				AND Helpful = true
				AND PostRating.PostRef.PostId = #arguments.postId#
				AND PostRating.AnonymousUserRef.AnonymousUserId = #arguments.anonymousUserId# ");
		}
		if (application.oracleEmptyText ?: false) { MyLikes = application.emptyTextObj.fix(MyLikes); }
		cfquery(name="MyDislikes", dbtype="hql") {
			writeOutput(" SELECT new Map (
				COUNT(Unhelpful) as UnhelpfulCount
				)
				FROM PostRating as PostRating
				WHERE 0=0
				AND Unhelpful = true
				AND PostRating.PostRef.PostId = #arguments.postId#
				AND PostRating.AnonymousUserRef.AnonymousUserId = #arguments.anonymousUserId# ");
		}
		if (application.oracleEmptyText ?: false) { MyDislikes = application.emptyTextObj.fix(MyDislikes); }
		myVotesStr = MyLikes[1]["HelpfulCount"] & "_" & MyDislikes[1]["UnhelpfulCount"];
		return myVotesStr;
	}

	public array function getReactions(string postId="", string anonymousUserId="", string postTitle="", string httpUserAgent="", string ipAddressId="", string ipAddress="", string helpful="", string unhelpful="") output="false" hint="Gets reactions based upon various optional criteria. Returns an HQL array" {
		cfquery(name="Data", dbtype="hql") {
			writeOutput(" SELECT new Map (
				PostRating.PostRatingId as PostRatingId,
				Post.PostId as PostId,
				Post.Title as Title,
				AnonymousUser.AnonymousUserId as AnonymousUserId,
				HttpUserAgent.HttpUserAgentId as HttpUserAgentId,
				HttpUserAgent.HttpUserAgentString as HttpUserAgent,
				IpAddress.IpAddressId as IpAddressId,
				IpAddress.IpAddressString as IpAddress,
				PostRating.Helpful as Helpful,
				PostRating.Unhelpful as Unhelpful,
				PostRating.Date as Date
				)
				FROM
				Post as Post INNER JOIN
				PostRating as PostRating ON Post.PostId = PostRating.PostRef.PostId INNER JOIN
				AnonymousUser as AnonymousUser ON PostRating.AnonymousUserRef.AnonymousUserId = AnonymousUser.AnonymousUserId INNER JOIN
				IpAddress as IpAddress ON AnonymousUser.IpAddressRef.IpAddressId = IpAddress.IpAddressId INNER JOIN
				HttpUserAgent as HttpUserAgent ON AnonymousUser.HttpUserAgentRef.HttpUserAgentId = HttpUserAgent.HttpUserAgentId
				WHERE 0=0 ");
			if (isSimpleValue(arguments.postId) and len(arguments.postId) and isNumeric(arguments.postId)) {
				writeOutput(" AND PostRating.PostRef.PostId = ");
				cfqueryparam(value=arguments.postId, cfsqltype="integer");
			}
			if (isSimpleValue(arguments.anonymousUserId) and len(arguments.anonymousUserId) and isNumeric(arguments.anonymousUserId)) {
				writeOutput(" AND PostRating.AnonymousUserRef.AnonymousUserId = ");
				cfqueryparam(value=arguments.anonymousUserId, cfsqltype="integer");
			}
			if (len(arguments.postTitle)) {
				writeOutput(" AND Post.Title = ");
				cfqueryparam(value=arguments.postTitle, cfsqltype="varchar");
			}
			if (len(arguments.httpUserAgent)) {
				writeOutput(" AND HttpUserAgent.HttpUserAgentString LIKE ");
				cfqueryparam(value="%#arguments.httpUserAgent#%", cfsqltype="varchar");
			}
			if (len(arguments.ipAddressId) and isNumeric(arguments.ipAddressId)) {
				writeOutput(" AND IpAddress.IpAddressId = ");
				cfqueryparam(value=arguments.ipAddressId, cfsqltype="integer");
			}
			if (len(arguments.ipAddress)) {
				writeOutput(" AND IpAddress.IpAddressString = ");
				cfqueryparam(value=arguments.ipAddress, cfsqltype="varchar");
			}
			if (len(arguments.helpful)) {
				writeOutput(" AND PostRating.Helpful = ");
				cfqueryparam(value=arguments.helpful, cfsqltype="bit");
			}
			if (len(arguments.unhelpful)) {
				writeOutput(" AND PostRating.Unhelpful = ");
				cfqueryparam(value=arguments.unhelpful, cfsqltype="bit");
			}
			writeOutput(" ORDER BY PostRating.Date DESC, PostRating.PostRatingId DESC ");
		}
		if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
		return Data;
	}

	public boolean function saveReaction(required numeric postId, required numeric anonymousUserId, required string selectedId) output="false" hint="Saves a user reaction (like or dislike). This will return a 0 if the user has already voted or a 1 if the vote was saved." {
		param name="local.returnValue" default="0";
		// Load the post and anonymous user objects
		PostDbObj = entityLoad("Post", trim(arguments.postId), "true" );
		AnonymousUserDbObj = entityLoad("AnonymousUser", trim(arguments.anonymousUserId), "true" );
		// See if this user already hit a like or dislike. I want to save unique results. I need to use the db objects to extract the IDs
		cfquery(name="Data", dbtype="hql") {
			writeOutput(" SELECT new Map (
				PostRatingId  as PostRatingId
				)
				FROM PostRating as PostRating
				WHERE 0=0
				AND PostRating.PostRef.PostId = #PostDbObj.getPostId()#
				AND PostRating.AnonymousUserRef.AnonymousUserId = #AnonymousUserDbObj.getAnonymousUserId()# ");
		}
		if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
		transaction {
			// Insert a record if it does not exist
			if (arrayLen(Data)) {
				// Load it
				PostRatingDbObj = entityLoadByPk("PostRating", Data[1]["PostRatingId"] );
			} else {
				// Create a new Post entity
				PostRatingDbObj = entityNew("PostRating");
			}
			// Use the entity objects to set the data.
			PostRatingDbObj.setPostRef(PostDbObj);
			PostRatingDbObj.setAnonymousUserRef(AnonymousUserDbObj);
			if (arguments.selectedId eq 'like') {
				PostRatingDbObj.setHelpful(1);
				PostRatingDbObj.setUnHelpful(0);
			} else {
				PostRatingDbObj.setHelpful(0);
				PostRatingDbObj.setUnHelpful(1);
			}
			PostRatingDbObj.setDate(variables.blog.blogNow());
			// Save it.
			EntitySave(PostRatingDbObj);
		}
		// Return success back to the user
		returnValue = 1;
		return returnValue;
	}
}
