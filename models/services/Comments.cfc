<cfcomponent displayName="Comments" extends="GalaxieService" output="true" hint="Comments, replies, moderation, subscribers and reactions. Split out of Galaxie.cfc (2026-11-22); reached as application.blog.comments.">

			
	<!--- //************************************************************************************************************
			Comments
	//**************************************************************************************************************--->

	<cffunction name="getComment" access="public" returnType="array" output="false"
			hint="Gets a specific comment by the commentId.">
		<cfargument name="commentId" type="numeric" required="true">
		
		<cfset var Data = "[]">
			
		<cftransaction>
			
			<cfquery name="Data" dbtype="hql">
				SELECT new Map (
					Comment.CommentId as CommentId,
					Post.PostId as PostId,
					Post.PostUuid as PostUuid,
					Post.Title as PostTitle,
					Post.PostAlias as PostAlias,
					Comment.CommentUuid as CommentUuid,
					Comment.Comment as Comment,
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
					AND Comment.CommentId = <cfqueryparam value="#arguments.commentId#" cfsqltype="integer">
			</cfquery>
			
		</cftransaction>

		<cfreturn Data>

	</cffunction>
			
	<cffunction name="getCommentByDate" access="public" returnType="array" output="false"
			hint="Gets a specific comment by the date including milliseconds.">
		<cfargument name="datePosted" type="string" required="true">
		
		<cfset var Data = "[]">
			
		<cftransaction>
			
			<cfquery name="Data" dbtype="hql">
				SELECT new Map (
					Comment.CommentId as CommentId,
					Post.PostId as PostId,
					Post.PostUuid as PostUuid,
					Post.Title as PostTitle,
					Post.PostAlias as PostAlias,
					Comment.CommentUuid as CommentUuid,
					Comment.Comment as Comment,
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
					<!--- Note: with ACF- this does not work with a cfqueryparam. However, with Lucee, it does. Using ACF, I have tried everything trying to match a certain date/time with ORM and a cfquery parmams- its probably a stupid CF ORM thing. I have some validation below. --->
			<cfif len(arguments.datePosted) lt 125 and isSimpleValue(arguments.datePosted)>
				<cfif application.serverProduct eq 'Lucee'>
					AND Comment.DatePosted = <cfqueryparam value="#dateTimeFormat(now())#" cfsqltype="timestamp">
				<cfelse>
					AND Comment.DatePosted = '#dateTimeFormat(arguments.datePosted, "medium")#'
				</cfif>
			</cfif>
			</cfquery>
			
		</cftransaction>


		<cfreturn Data>

	</cffunction>

	<cffunction name="getComments" access="public" returnType="array" output="false"
			hint="Gets comments by a variety of options">
		<cfargument name="postId" type="numeric" required="false">
		<cfargument name="commentId" type="numeric" required="false">
		<cfargument name="commenterFullName" required="no" default="">
		<cfargument name="CommenterFullNameLike" required="no" default="">	
		<cfargument name="postTitle" required="no" default="">
		<cfargument name="datePosted" required="no" default="">
		<cfargument name="approved" required="no" default="">
		<cfargument name="subscribe" required="no" default="">
		<cfargument name="hide" required="no" default="">
		<!--- Calculated logic --->
		<cfargument name="new" required="no" default="">
		<cfargument name="commentLike" type="string" required="false" default="">
		<cfargument name="sortDir" type="string" required="false" default="DESC">
		<cfargument name="publicOnly" type="boolean" required="false" default="false" hint="Only what visitors may see (2026-10-22): approved (or old comments with no value), not hidden.">

		<cfset var getC = "">
		<cfset var getO = "">

		<cfif structKeyExists(arguments, "postId") and not variables.blog.posts.postExists(arguments.postId)>
			<cfset variables.utils.throw("'#arguments.postId#' does not exist.")>
		</cfif>
			
		<cfset var Data = "[]">
			
		<!--- Note: ambiguous columns will not show up in the error message. Instead, you will see an 'org.hibernate.hql.internal.ast.QuerySyntaxException: unexpected token:' error. --->
		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				Comment.CommentId as CommentId,
				Post.PostId as PostId,
				Post.PostUuid as PostUuid,
				Post.IsPage as IsPage,
				Post.Title as PostTitle,
				Post.AllowComment as AllowComment,
				Post.PostAlias as PostAlias,
				Comment.CommentUuid as CommentUuid,
				Comment.Comment as Comment,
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
				AND Comment.Remove <> <cfqueryparam value="1" cfsqltype="cf_sql_bit">
				AND Comment.Spam <> <cfqueryparam value="1" cfsqltype="cf_sql_bit">
			<cfif structKeyExists(arguments, "postId") and len(arguments.postId)>
				AND Post.PostId = <cfqueryparam value="#arguments.postId#" cfsqltype="cf_sql_integer" maxlength="35">
			</cfif>
			<cfif structKeyExists(arguments, "commentId") and len(arguments.commentId)>
				AND Comment.CommentId = <cfqueryparam value="#arguments.commentId#" cfsqltype="cf_sql_integer" maxlength="35">
			</cfif>
			<cfif structKeyExists(arguments, "commenterFullName") and len(arguments.commenterFullName)>
				AND Commenter.FullName = <cfqueryparam value="#arguments.commenterFullName#" cfsqltype="cf_sql_varchar" maxlength="210">
			</cfif>
			<cfif structKeyExists(arguments, "commenterFullNameLike") and len(arguments.commenterFullNameLike)>
				AND Commenter.FullName LIKE <cfqueryparam value="%#arguments.CommenterFullName#%" cfsqltype="cf_sql_varchar">
			</cfif>
			<cfif structKeyExists(arguments, "postTitle") and len(arguments.postTitle)>
				AND Post.Title = <cfqueryparam value="#arguments.postTitle#" cfsqltype="cf_sql_varchar" maxlength="210">
			</cfif>
			<cfif structKeyExists(arguments, "datePosted") and len(arguments.datePosted)>
				AND Comment.DatePosted = <cfqueryparam value="#arguments.datePosted#" cfsqltype="cf_sql_varchar" maxlength="210">
			</cfif>
			<cfif structKeyExists(arguments, "approved") and len(arguments.approved)>
				AND Comment.Approved = <cfqueryparam value="#arguments.approved#" cfsqltype="cf_sql_bit" maxlength="35">
			</cfif>
			<cfif structKeyExists(arguments, "moderated") and len(arguments.moderated)>
				AND Comment.Moderated = <cfqueryparam value="#arguments.moderated#" cfsqltype="cf_sql_bit" maxlength="35">
			</cfif>
			<cfif structKeyExists(arguments, "subscribe") and len(arguments.subscribe)>
				AND Comment.Subscribe = <cfqueryparam value="#arguments.subscribe#" cfsqltype="cf_sql_bit" maxlength="35">
			</cfif>
			<cfif structKeyExists(arguments, "hide") and len(arguments.hide)>
				AND Comment.Hide = <cfqueryparam value="#arguments.hide#" cfsqltype="cf_sql_bit" maxlength="35">
			</cfif>
			<cfif structKeyExists(arguments, "new") and len(arguments.new)>
				<!--- Waiting for approval (2026-10-22): new comments are saved with Approved = false. Empty is only old imported comments, which are shown, so they count as approved. --->
				AND Comment.Approved = <cfqueryparam value="0" cfsqltype="cf_sql_bit"> AND (Comment.Remove = <cfqueryparam value="0" cfsqltype="cf_sql_bit"> OR Comment.Remove IS NULL) AND (Comment.Spam = <cfqueryparam value="0" cfsqltype="cf_sql_bit"> OR Comment.Spam IS NULL)
			</cfif>
			<cfif arguments.publicOnly>
				AND (Comment.Approved = <cfqueryparam value="1" cfsqltype="cf_sql_bit"> OR Comment.Approved IS NULL)
				AND (Comment.Hide = <cfqueryparam value="0" cfsqltype="cf_sql_bit"> OR Comment.Hide IS NULL)
			</cfif>
			<cfif structKeyExists(arguments, "commentLike") and len(arguments.commentLike)>
				AND Comment.Comment LIKE <cfqueryparam value="%#arguments.commentLike#%" cfsqltype="cf_sql_varchar">
			</cfif>
				AND Comment.BlogRef = #application.BlogDbObj.getBlogId()#
				ORDER BY 
					Comment.DatePosted #arguments.sortDir#, 
					Post.Title ASC,
					Commenter.FullName ASC
		</cfquery>

		<cfreturn Data>

	</cffunction>
				
	<cffunction name="getRecentCommentCount" access="public" returnType="numeric"  output="false"
			hint="Gets the number of recent comments that are not yet approved. This is used on the admin page to determine to prompt the admin to approve new comments.">
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var Data = "">
		<cfset var commentCount = "">

		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				count(CommentId) as CommentCount
			)
			FROM Comment
			WHERE 
				<!--- Waiting for approval (2026-10-22): new comments are saved with Approved = false, so "IS NULL" alone counted none and the
				admin home's "Unapproved Comments" prompt never showed. Empty is only old imported comments, which are shown, so they count
				as approved. Same rule as the admin home's Up next card (AdminHome.cfc). --->
				Comment.Approved = <cfqueryparam value="0" cfsqltype="cf_sql_bit"> AND (Comment.Remove = <cfqueryparam value="0" cfsqltype="cf_sql_bit"> OR Comment.Remove IS NULL) AND (Comment.Spam = <cfqueryparam value="0" cfsqltype="cf_sql_bit"> OR Comment.Spam IS NULL)
		</cfquery>	

		<cfif arrayLen(Data)>
			<cfset commentCount =  Data[1]["CommentCount"]>
		<cfelse>
			<cfset commentCount = 0>
		</cfif>
	
		<cfreturn CommentCount>
	</cffunction>
				
	<cffunction name="getCommentCountByPostId" access="public" returntype="numeric" output="false"
		hint="Returns number of comments for a postId.">	
		<cfargument name="postId" type="numeric" required="true">
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var Data = "">
		<!--- Get the number of comments --->
		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				count(Comment.CommentId) as CommentCount
			)
			FROM Post as Post 
			LEFT JOIN Post.Comments as Comment
			WHERE 0=0
				AND Post.Remove = <cfqueryparam value="0" cfsqltype="cf_sql_bit">
				AND Comment.Remove = <cfqueryparam value="0" cfsqltype="cf_sql_bit">
				<!--- What visitors see (2026-10-22): comments waiting for approval, spam and hidden ones were counted (and listed). --->
				AND (Comment.Approved = <cfqueryparam value="1" cfsqltype="cf_sql_bit"> OR Comment.Approved IS NULL)
				AND (Comment.Spam = <cfqueryparam value="0" cfsqltype="cf_sql_bit"> OR Comment.Spam IS NULL)
				AND (Comment.Hide = <cfqueryparam value="0" cfsqltype="cf_sql_bit"> OR Comment.Hide IS NULL)
				AND Post.PostId = #arguments.postId#
		</cfquery>
			
		<cfreturn Data[1]["CommentCount"]>
			
	</cffunction>
	
	<!--- Get the comment count for a given post --->
	<cffunction name="getCommentCount" access="public" returnType="numeric"  output="false"
				hint="Gets the total number of comments for a blog entry">
		<cfargument name="id" type="numeric" required="true">

			<cfquery name="Data" dbtype="hql">
				SELECT  new Map (
					count(CommentId) as CommentCount
				)
				FROM Comment
				WHERE 
					PostRef = #arguments.id#
				<cfif instance.moderate>
					AND Moderated = 1
				</cfif>
					AND Subscribe = 0 OR Subscribe IS NULL
			</cfquery>	
			
			<cfif arrayLen(Data)>
				<cfset CommentCount =  Data[1]["CommentCount"]>
			<cfelse>
				<cfset CommentCount = 0>
			</cfif>
	
		<cfreturn CommentCount>
	</cffunction>
				
	<cffunction name="getUnmoderatedComments" access="public" returnType="array" output="false"
				hint="Gets unmoderated comments for an entry.">
		<cfargument name="id" type="numeric" required="false">
		<cfargument name="sortdir" type="string" required="false" default="asc">

		<cfset var Data = "[]">

		<cfif structKeyExists(arguments, "id") and not variables.blog.posts.postExists(arguments.id)>
			<cfset variables.utils.throw("'#arguments.id#' does not exist.")>
		</cfif>

		<cfif arguments.sortDir is not "asc" and arguments.sortDir is not "desc">
			<cfset arguments.sortDir = "asc">
		</cfif>
			
		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				<!--- Note: ambiguous columns will not show up in the error message. Instead, you will see an 'org.hibernate.hql.internal.ast.QuerySyntaxException: unexpected token:' error. --->
				Comment.CommentId as CommentId,
				Post.PostId as PostId,
				Post.PostUuid as PostUuid,
				Post.Title as Title,
				Comment.CommentUuid as CommentUuid,
				Comment.Comment as Comment,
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
				Comment as Comment
				<!--- A comment can have either a User or a Commenter. --->
				LEFT OUTER JOIN Comment.UserRef as User
				LEFT OUTER JOIN Comment.CommenterRef as Commenter
				JOIN Comment.PostRef as Post
			WHERE 0=0
			<cfif structKeyExists(arguments, "id")>
				CommentUuid = <cfqueryparam value="#arguments.id#" cfsqltype="CF_SQL_VARCHAR" maxlength="35">
			</cfif>
				AND Comment.Moderated = <cfqueryparam value="1" cfsqltype="bit">
				<!--- This was not present in the original BlogCfc, I added it. There is a very tiny and miniscule chance that a duplicate UUID may be formed and it is an easy line to add. --->
				AND Comment.BlogRef = #application.BlogDbObj.getBlogId()#
			ORDER BY Post.DatePosted #arguments.sortdir#
		</cfquery>

		<cfreturn Data>

	</cffunction>
				
	<cffunction name="addComment" access="public" returnType="numeric" output="false"
			hint="Adds a comment.">
		
		<cfargument name="postId" type="numeric" required="true">
		<cfargument name="name" type="string" required="true">
		<cfargument name="email" type="string" required="true">
		<cfargument name="website" type="string" required="true">
		<cfargument name="comments" type="string" required="true">
		<cfargument name="user" type="string" required="false" default="">
		<cfargument name="subscribe" type="boolean" required="true">
		<cfargument name="subscribeOnly" type="boolean" required="false" default="false">
		<cfargument name="overrideModeration" type="boolean" required="false" default="false">
		<cfargument name="parentCommentId" type="numeric" required="false" default="0" hint="A reply (2026-10-22): the comment it answers. A reply to a reply joins the same thread (one level).">
		<cfargument name="sendEmail" type="boolean" required="false" default="true" hint="Sometimes you will want to override sending email out, for example, when importing data when upgrading to a newer version of the blog">
		<cfargument name="datePosted" cfsqltype="cf_sql_varchar" maxlength="210" required="false" default="">
		<cfargument name="showPendingPosts"  type="boolean" required="false" default="false">
			
		<!---//*****************************************************************************************
			Prepare the arguments
		//******************************************************************************************--->
			
		<cfset var newUuid = createUUID()>
		<cfset var entry = "">
		<cfset var spam = "">
		<cfset var kill = createUUID()>
		<cfset var returnValue = 0/>

		<!--- 
		With the new kendo editor, we are not using encodeForHTML to store the comments. 
		<cfset arguments.comments = htmleditformat(arguments.comments)>
		--->
		<cfset arguments.comments = encodeForHTML(arguments.comments)>
		<cfset arguments.name = left(arguments.name,125)>
		<cfset arguments.email = left(arguments.email,125)>
		<cfset arguments.website = left(arguments.website,255)>

		<cfif not variables.blog.posts.postExists(arguments.postId)>
			<cfset variables.utils.throw("#arguments.postId# is not a valid entry.")>
		</cfif>

		<!--- Get the entry so we can check for allowcomments ( variables.blog.posts.getPostByPostId(postId, showPendingPosts, showRemovedPosts) ) --->
		<cfset getPost = variables.blog.posts.getPostByPostId(arguments.postId,arguments.showPendingPosts,false)>
			
		<cfif arrayLen(getPost)>
			<!--- Validation --->
			<cfif structKeyExists(getPost[1], "AllowComment") and not getPost[1]["AllowComment"]>
				<cfset variables.utils.throw("#arguments.postId# does not allow for comments.")>
			</cfif>

			<!--- Check the spam list if the user made an actual comment and is just not subsribing to a post --->
			<cfif not arguments.subscribeOnly>
				<!--- check spam and IPs --->
				<cfloop index="spam" list="#instance.trackbackspamlist#">
					<cfif findNoCase(spam, arguments.comments) or
						  findNoCase(spam, arguments.name) or
						  findNoCase(spam, arguments.website) or
						  findNoCase(spam, arguments.email)>
						<cfset variables.utils.throw("Comment blocked for spam.")>
					</cfif>
				</cfloop>
			</cfif>

			<!--- Convert the subscribe to a boolean value --->
			<cfif arguments.subscribe>
				<cfset arguments.subscribe = 1>
			<cfelse>
				<cfset arguments.subscribe = 0>
			</cfif>

			<!--- The comment will be automatically approved if: the admin created the subscription: blog moderation is not turned on and: the override argument is set to false. --->
			<cfif not application.Udf.isLoggedIn() and instance.moderate and not arguments.overrideModeration>
				<cfset approved = 0>
			<cfelse>
				<cfset approved = 1>
			</cfif>	

			<!--- See if the comment exists. This gets the comment to the millisecond. --->
			<cfset getComment = this.getCommentByDate(datePosted=arguments.datePosted)>
			<cfif not arrayLen(getComment)>

				<!--- Wrap the db code with a transaction tag. --->
				<cftransaction>

					<!---//********************************************************************************************************
						Save the commenter
					//*********************************************************************************************************--->
					
					<!--- Get the top record that matches the email in the commenter table. --->
					<cfquery name="getCommenter" dbtype="hql" ormoptions="#{maxresults=1}#">		
						SELECT new Map (
							CommenterId as CommenterId)
						FROM Commenter as Commenter 
						WHERE Email = <cfqueryparam value="#arguments.email#">
					</cfquery>

					<!--- Load the commenter entity. If there are existing records, load the Comment object by the primary key. --->
					<cfif arrayLen(getCommenter)>
						<cfset CommenterRefDbObj = EntityLoadByPK("Commenter", getCommenter[1]["CommenterId"])>
					<!--- If the commenter was not found, create a new commenter object. --->
					<cfelse>
						<cfset CommenterRefDbObj = entityNew("Commenter")>
					</cfif>
						
					<!--- I could store the following user data from the anonymous table, but the records in the anonymous table have a set retention period and want to store the IP and user agent permenently --->
					<cfset CommenterRefDbObj.setIpAddress(application.blog.getIpAddress())>
					<cfset CommenterRefDbObj.setHttpUserAgent(CGI.Http_User_Agent)>
					<!--- And save the fullname, email, and website of the person whom made the comment or the person subscribing to the post. --->
					<cfset CommenterRefDbObj.setFullName(arguments.name)>
					<cfset CommenterRefDbObj.setEmail(arguments.email)>
					<cfset CommenterRefDbObj.setWebsite(arguments.website)>
					<cfset CommenterRefDbObj.setDate(variables.blog.blogNow())>
					<!--- Save the commenter entity --->
					<cfset EntitySave(CommenterRefDbObj)>

					<!---//***********************************************************************************************
						Save the comment
					//************************************************************************************************--->

					<!--- Load the blog table and get the first record (there only should be one record at this time). This will pass back an object with the value of the blogId. This is needed as the setBlogRef is a foreign key and for some odd reason ColdFusion or Hybernate must have an object passed as a reference instead of a hardcoded value. --->
					<cfset BlogDbObj = entityLoadByPK("Blog", application.BlogDbObj.getBlogId())>
					<!--- Get the post ref --->
					<cfset PostRefDbObj = entityLoad("Post", { PostId = arguments.postId }, "true" )>
					<!--- Create a new comment entity. --->
					<cfset CommentDbObj = entityNew("Comment")>

					<!--- Use the entity objects to set the data. --->
					<cfset CommentDbObj.setBlogRef(BlogDbObj)>
					<cfset CommentDbObj.setPostRef(PostRefDbObj)>
					<!--- The commenter's name, email and website, for every comment. A signed-in admin's comment is also linked to their
					account (2026-10-22): UserRefDbObj was checked here but never set, so the owner's comments looked like a visitor's. --->
					<cfset CommentDbObj.setCommenterRef(CommenterRefDbObj)>
					<cfif application.Udf.isLoggedIn() and structKeyExists(session, "userName") and len(session.userName)>
						<cfset local.commentUser = entityLoad("Users", { UserName = session.userName }, true)>
						<cfif not isNull(local.commentUser)><cfset CommentDbObj.setUserRef(local.commentUser)></cfif>
					</cfif>
					<cfset CommentDbObj.setComment(arguments.comments)>
					<!--- A reply (2026-10-22): the thread's first comment, on the same post. Replies are one level deep, so a reply to a reply
					is filed under the comment that started the thread. --->
					<cfif arguments.parentCommentId gt 0>
						<cfset local.parentComment = entityLoadByPK("Comment", arguments.parentCommentId)>
						<cfif not isNull(local.parentComment) and not isNull(local.parentComment.getParentCommentRef()) and val(local.parentComment.getParentCommentRef()) gt 0>
							<cfset local.parentComment = entityLoadByPK("Comment", val(local.parentComment.getParentCommentRef()))>
						</cfif>
						<cfif not isNull(local.parentComment) and local.parentComment.getPostRef().getPostId() eq arguments.postId>
							<cfset CommentDbObj.setParentCommentRef(local.parentComment.getCommentId())>
						</cfif>
					</cfif>
					<cfset CommentDbObj.setCommentUuid(newUuid)>
					<cfset CommentDbObj.setComment(arguments.comments)>
					<cfif len(arguments.datePosted)>
						<cfset CommentDbObj.setDatePosted(arguments.datePosted)>
					<cfelse>

						<cfset CommentDbObj.setDatePosted(application.blog.blogNow())>
					</cfif>
					<cfset CommentDbObj.setSubscribe(arguments.subscribe)>
					<cfset CommentDbObj.setApproved(approved)>
					<cfset CommentDbObj.setPromote(0)>	
					<cfset CommentDbObj.setHide(0)>		
					<!--- KillComment in BlogCfc is a UUID for some odd reason. I'm going to set this to false. --->
					<cfset CommentDbObj.setRemove(false)>	
					<cfset CommentDbObj.setDate(application.blog.blogNow())>

					<!---//*****************************************************************************************
						If the commenter unsubscribes from one comment, unsubscribe the commenter from all comments in this particular post.
					//******************************************************************************************--->
					<cfif not arguments.subscribe and len(CommenterRefDbObj.getCommenterId())>

						<cfquery name="Data" dbtype="hql">
							UPDATE Comment
							SET 
								Subscribe = false
							WHERE 
								PostRef = #PostRefDbObj.getPostId()#
								AND CommenterRef = #CommenterRefDbObj.getCommenterId()#
						</cfquery>
					</cfif><!---<cfif not arguments.subscribe>--->

					<!--- And save the comment entity --->
					<!---<cfset Post.addComment(CommentDbObj)>--->
					<cfset EntitySave(CommentDbObj)>

				</cftransaction>

				<!--- The post's cached comment list (2026-10-29): an approved comment was counted but not listed until the cache was cleared. --->
				<cfif approved>
					<cftry><cfset variables.blog.flushGalaxieCache(type = "comment", postId = PostRefDbObj.getPostId())><cfcatch type="any"></cfcatch></cftry>
				</cfif>

				<!--- Send out email to the subscribers if the comment was approved and the sendEmail argument is true (which it is by default). --->
				<cfif approved and arguments.sendEmail>

					<!--- Get the commentId from the entity --->
					<cfset commentId = CommentDbObj.getCommentId()>
					<!--- Get the comment. The comment table will have the postId --->
					<cfset getComment = application.blog.comments.getComment(commentId=commentId)>
					<!--- Get all post subscribers --->
					<cfset getPostSubscribers = application.blog.comments.getSubscriber(postId=postId, verifiedOnly=true)>

					<!--- Loop through the post subscribers --->
					<cfloop from="1" to="#arrayLen(getPostSubscribers)#" index="i">

						<!--- Set the recipient --->
						<!--- 2026-10-14: [i], not [1] - it sent every email to the first subscriber and none to the others. --->
						<cfset emailTo = getPostSubscribers[i]["SubscriberEmail"]>

						<!--- Render the email --->
						<cfinvoke component="#RendererObj#" method="renderCommentEmailToPostSubscribers" returnvariable="postSubscriberEmail">
							<cfinvokeargument name="commentId" value="#commentId#">
							<cfinvokeargument name="emailTo" value="#emailTo#">
						</cfinvoke>

						<!--- Email the rendered content to the post subscribers --->
						<cfset UtilsObj.mail(
							to=#emailTo#,
							subject="Message sent via #application.BlogDbObj.getBlogTitle()#",
							body=postSubscriberEmail)>

					</cfloop>

				</cfif><!---<cfif arguments.approved>--->

				<!--- Return the commentId --->
				<cfset returnValue = CommentDbObj.getCommentId()>
				<!--- The events (2026-11-22). --->
				<cfset announce("comment.added", { "commentId": val(returnValue), "postId": val(arguments.postId), "approved": approved eq 1 })>
				<cfif approved eq 1><cfset announce("comment.approved", { "commentId": val(returnValue), "postId": val(arguments.postId)})></cfif>
				<!--- Admin notifications (2026-11-16, owner): a new comment, or someone following a post's comments. --->
				<cfset variables.blog.visitors.adminActivity({ "kind": arguments.subscribeOnly ? "follow" : "comment", "postTitle": PostRefDbObj.getTitle(),
					"name": left(trim(arguments.name), 80), "email": arguments.subscribeOnly ? left(trim(arguments.email), 120) : "", "approved": approved eq 1 })>

			<cfelse>
				<!---Return the existing commentId --->
				<cfset returnValue = getComment[1]["CommentId"]>
			</cfif>

			<!--- Refresh the Galaxie Cache comment objects --->
			<cfset variables.blog.flushGalaxieCache(type='comment', postId='#arguments.postId#')>
			<!--- The admin home's Up next notices it at its next check (AdminHome.cfc changed, 2026-10-28). --->
			<cftry><cfset variables.blog.getAdminHome().changed()><cfcatch type="any"></cfcatch></cftry>

		</cfif><!---<cfif arrayLen(getPost)>--->

		<cfreturn returnValue>
		
	</cffunction>

	<cffunction name="sendCommentReplyEmail" access="public" returnType="boolean" output="false"
			hint="A reply (2026-10-22): emails the person whose comment it answers, once the reply is approved. Not when they wrote the reply themselves, and only to an address they gave with their comment, never shown to anyone.">
		<cfargument name="commentId" type="numeric" required="true">
		<cfset var reply = entityLoadByPK("Comment", arguments.commentId)>
		<cfset var parent = "">
		<cfset var toEmail = "">
		<cfset var fromName = "">
		<cfset var post = "">
		<cfset var link = "">
		<cfset var body = "">
		<cfif isNull(reply) or isNull(reply.getParentCommentRef()) or val(reply.getParentCommentRef()) eq 0 or not (reply.getApproved() eq true)>
			<cfreturn false>
		</cfif>
		<cfset parent = entityLoadByPK("Comment", val(reply.getParentCommentRef()))>
		<cfif isNull(parent) or isNull(parent.getCommenterRef())><cfreturn false></cfif>
		<cfset toEmail = trim(parent.getCommenterRef().getEmail() ?: "")>
		<cfset fromName = isNull(reply.getCommenterRef()) ? "Someone" : trim(reply.getCommenterRef().getFullName() ?: "Someone")>
		<cfif not isValid("email", toEmail) or (not isNull(reply.getCommenterRef()) and compareNoCase(toEmail, trim(reply.getCommenterRef().getEmail() ?: "")) eq 0)>
			<cfreturn false>
		</cfif>
		<cftry>
			<cfset post = reply.getPostRef()>
			<cfset link = variables.blog.makeLink(post.getPostId()) & "##c" & reply.getCommentId()>
			<cfsavecontent variable="body"><cfoutput><p>#encodeForHtml(fromName)# replied to your comment on <a href="#link#">#encodeForHtml(post.getTitle())#</a>:</p>
<blockquote style="margin: 0 0 1em 0; padding: 8px 14px; border-left: 4px solid ##cccccc;">#application.Udf.formatComment(reply.getComment())#</blockquote>
<p><a href="#link#">Read the reply and join the conversation</a></p></cfoutput></cfsavecontent>
			<cfset body = createObject("component", application.rendererComponentPath).renderEmail(email = toEmail, emailTitle = fromName & " replied to your comment", emailTitleLink = link, emailDesc = post.getTitle(), emailBody = body, callToActionText = "Read the reply", callToActionLink = link)>
			<cfset variables.utils.mail(to = toEmail, subject = fromName & " replied to your comment on " & post.getTitle(), body = body, cc = "")>
			<cfreturn true>
			<cfcatch type="any"><cfreturn false></cfcatch>
		</cftry>
	</cffunction>
				
	<cffunction name="tellMembersAboutComment" access="public" returnType="void" output="false"
			hint="Member notifications for a comment that is now on the page (2026-11-16, owner): the person it replies to (a reply), the members following the post (a new comment), and, when an admin just approved it, the person who wrote it. Each member once, never about their own comment. Members.cfc tellMember checks they are a member. Never stops the caller.">
		<cfargument name="commentId" type="numeric" required="true">
		<cfargument name="justApproved" type="boolean" required="false" default="false" hint="An admin just approved it: its writer is told.">
		<cfset var c = "">
		<cfset var told = {}>
		<cfset var writerEmail = "">
		<cfset var writerName = "">
		<cfset var postTitle = "">
		<cfset var parent = "">
		<cfset var email = "">
		<cfset var subscribers = []>
		<cfset var i = 0>
		<cftry>
			<cfif not structKeyExists(application, "members") or not application.members.isEnabled()><cfreturn></cfif>
			<cfset c = entityLoadByPK("Comment", arguments.commentId)>
			<cfif isNull(c) or not (c.getApproved() eq true)><cfreturn></cfif>
			<cfset writerEmail = isNull(c.getCommenterRef()) ? "" : lCase(trim(c.getCommenterRef().getEmail() ?: ""))>
			<cfset writerName = isNull(c.getCommenterRef()) ? "" : left(trim(c.getCommenterRef().getFullName() ?: ""), 80)>
			<cfset postTitle = c.getPostRef().getTitle()>
			<cfif len(writerEmail)><cfset told[writerEmail] = true></cfif>
			<cfif arguments.justApproved and len(writerEmail)>
				<cfset application.members.tellMember(writerEmail, { "kind": "approved", "postTitle": postTitle })>
			</cfif>
			<cfif not isNull(c.getParentCommentRef()) and val(c.getParentCommentRef()) gt 0>
				<cfset parent = entityLoadByPK("Comment", val(c.getParentCommentRef()))>
				<cfif not isNull(parent) and not isNull(parent.getCommenterRef())>
					<cfset email = lCase(trim(parent.getCommenterRef().getEmail() ?: ""))>
					<cfif len(email) and not structKeyExists(told, email)>
						<cfset told[email] = true>
						<cfset application.members.tellMember(email, { "kind": "reply", "name": writerName, "postTitle": postTitle })>
					</cfif>
				</cfif>
			</cfif>
			<cfset subscribers = getSubscriber(postId = c.getPostRef().getPostId(), verifiedOnly = true)>
			<cfloop from="1" to="#arrayLen(subscribers)#" index="i">
				<cfset email = lCase(trim(subscribers[i]["SubscriberEmail"] ?: ""))>
				<cfif len(email) and not structKeyExists(told, email)>
					<cfset told[email] = true>
					<cfset application.members.tellMember(email, { "kind": "newComment", "name": writerName, "postTitle": postTitle })>
				</cfif>
			</cfloop>
			<cfcatch type="any"></cfcatch>
		</cftry>
	</cffunction>
			
	<!---******************************************************************************************************** 
		Subscribers
	*********************************************************************************************************--->
			
	<cffunction name="hasSubscriberBeenVerified" access="public" returnType="boolean" output="false"
			hint="Determines if a subscriber has previously been verified. We don't  want to have a subsriber re-verify themselves everytime they want to subscribe to a post.">
		<cfargument name="subscriberEmail" type="string" required="true" default="">
			
		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				SubscriberId as SubscriberId
			)
			FROM Subscriber	
			WHERE SubscriberEmail = <cfqueryparam value="#arguments.subscriberEmail#" cfsqltype="cf_sql_varchar">
			AND SubscriberVerified = <cfqueryparam value="1" cfsqltype="cf_sql_bit">
		</cfquery>
			
		<cfif arrayLen(Data)>
			<cfset subscriberVerified = true>
		<cfelse>
			<cfset subscriberVerified = false>
		</cfif>

		<cfreturn subscriberVerified>
	</cffunction>
			
	<cffunction name="getSubscriberEmailList" access="public" returnType="string" output="false"
			hint="Returns a list of all people subscribed to the blog.">
		
		<cfparam name="local.subscriberEmailList" default="" type="string">
			
		<!--- Get the data.--->
		<cfinvoke method="getSubscriber" returnVariable="Data">
			<cfinvokeargument name="verifiedOnly" value="false">
		</cfinvoke>

		<!--- Loop through the data and build the list --->
		<cfif arrayLen(Data)>
			<!--- Loop through the array and set the subscribe flag to false.--->
			<cfloop from="1" to="#arrayLen(Data)#" index="i">
				<cfset subscriberEmailList = listAppend(subscriberEmailList, Data[i]["SubscriberEmail"])>
			</cfloop>
		</cfif>
			
		<cfreturn subscriberEmailList>
			
	</cffunction>
				
	<cffunction name="getSubscriber" access="public" returnType="array" output="false"
			hint="Get the subscriber details.">
		<cfargument name="subscriberId" type="string" required="false" default="">
		<cfargument name="postId" type="string" required="false" default="">
		<cfargument name="anonymousUserId" type="string" required="false" default="">
		<cfargument name="ipAddressId" type="string" required="false" default="">
		<cfargument name="subscriberEmail" type="string" required="false" default="">
		<cfargument name="subscriberToken" type="string" required="false" default="">
		<cfargument name="verifiedOnly" type="boolean" required="false" default="false">
		<cfargument name="subscribeAll" type="boolean" required="false" default="true">
		<cfargument name="active" type="boolean" required="false" default="true">
		
		<cfset var Data = "[]">
			
		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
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
				HttpUserAgent.HttpUserAgent as HttpUserAgent,
				IpAddress.IpAddressId as IpAddressId,
				IpAddress.IpAddress as IpAddress
				)
			FROM Subscriber as Subscriber 
			LEFT JOIN Subscriber.SubscriberPosts as SubscriberPosts
			LEFT JOIN Subscriber.AnonymousUserRef as AnonymousUser
			LEFT JOIN AnonymousUser.HttpUserAgentRef as HttpUserAgent
			LEFT JOIN AnonymousUser.IpAddressRef as IpAddress
			WHERE 0=0
			<cfif len(arguments.subscriberId)>
				AND Subscriber.SubscriberId = <cfqueryparam value="#arguments.subscriberId#" cfsqltype="cf_sql_integer">
			</cfif>
			<cfif len(arguments.anonymousUserId)>
				AND AnonymousUser.AnonymousUserId = <cfqueryparam value="#arguments.anonymousUserId#" cfsqltype="cf_sql_varchar">
			</cfif>
			<cfif len(arguments.ipAddressId)>
				AND IpAddress.IpAddressId = <cfqueryparam value="#arguments.ipAddressId#" cfsqltype="cf_sql_varchar">
			</cfif>
			<cfif len(arguments.subscriberEmail)>
				AND Subscriber.SubscriberEmail = <cfqueryparam value="#arguments.subscriberEmail#" cfsqltype="cf_sql_varchar">
			</cfif>
			<cfif len(arguments.subscriberToken)>
				AND Subscriber.SubscriberToken = <cfqueryparam value="#arguments.subscriberToken#" cfsqltype="cf_sql_varchar">
			</cfif>
			<cfif arguments.verifiedOnly>
				AND Subscriber.SubscriberVerified = <cfqueryparam value="#arguments.verifiedOnly#" cfsqltype="cf_sql_bit">
			</cfif>
			<cfif len(arguments.subscribeAll)>
				AND Subscriber.SubscribeAll = <cfqueryparam value="#arguments.subscribeAll#" cfsqltype="cf_sql_bit">
			</cfif>
			<cfif len(arguments.postId)>
				<!--- Validate the postId. This is an object so we can't use a cfqueryparam --->
				<cfif isValid("integer", arguments.postId)> 
					AND SubscriberPosts.PostId = #arguments.postId#
				</cfif>
			</cfif>
			<cfif len(arguments.active)>
				AND Subscriber.Active = <cfqueryparam value="#arguments.active#" cfsqltype="cf_sql_bit">
			</cfif>
				AND Subscriber.BlogRef = #application.BlogDbObj.getBlogId()#
			<!--- The newest subscriber first, for the Subscribers grid (owner 11-02). The other callers look up one subscriber or send to all. --->
			ORDER BY Subscriber.Date DESC, Subscriber.SubscriberId DESC
		</cfquery>

		<cfreturn Data>
	</cffunction>
			
	<cffunction name="addSubscriber" access="public" returnType="string" output="false"
			hint="Adds a subscriber to the blog.">
		<cfargument name="email" type="string" required="true">
		<cfargument name="postId" type="string" required="false" default="" hint="Allows a user to subscribe to a particular post. Only used when the user clicks on the subscribe button for a post.">
		<cfargument name="anonymousUserId" type="string" required="false" default="" hint="Will save the anonymousUserId if logging is enabled.">
			
		<cfset var token = createUUID()>
		<cfset var Data = "">

		<!--- Only a real email address is saved (2026-12-02). An empty token means nothing was added. --->
		<cfset arguments.email = trim(arguments.email)>
		<cfif not isValid("email", arguments.email)>
			<cfreturn "">
		</cfif>
			
		<!--- Load the post object if the user is only subscribing to a post. --->
		<cfif len(arguments.postId)>
			<!--- Verify the postId --->
			<cfif isValid("integer", arguments.postId)> 
				<!--- Load the post entity --->
				<cfset PostDbObj = entityLoadByPK("Post", arguments.postId)>
			</cfif>
		</cfif>

		<!--- Load the anonymousUser object if it exists --->
		<cfif len(arguments.anonymousUserId) and isNumeric(arguments.anonymousUserId)> 
			<!--- Load the anonymous user entity --->
			<cfset AnonymousUserDbObj = entityLoadByPK("AnonymousUser", arguments.anonymousUserId)>
		</cfif>

		<cfquery name="isSubscribedToAll" dbtype="hql">
			SELECT new Map (
				SubscriberId as SubscriberId
			)
			FROM Subscriber
			WHERE 
				SubscriberEmail = <cfqueryparam value="#arguments.email#" cfsqltype="cf_sql_varchar" maxlength="50">
				AND SubscribeAll = <cfqueryparam value="1" cfsqltype="cf_sql_bit">
				AND BlogRef = #application.BlogDbObj.getBlogId()#
		</cfquery>

		<!--- Check to see if the user is already subscribed to everything --->
		<cfif arrayLen(isSubscribedToAll)>
			<!--- The user is already subscribed. Just update the record with the most current anonymousUserId --->
			<cftransaction>
				<!--- Load the entity --->
				<cfset SubscriberDbObj = entityLoadByPK("Subscriber", isSubscribedToAll[1]["SubscriberId"])>
				<!--- Their own token (2026-12-02): a new one was returned but never saved, so the confirm link in a second email didn't work. --->
				<cfif len(SubscriberDbObj.getSubscriberToken() ?: "")><cfset token = SubscriberDbObj.getSubscriberToken()></cfif>
				<cfif len(arguments.anonymousUserId) and isDefined("AnonymousUserDbObj")>
					<cfset SubscriberDbObj.setAnonymousUserRef(AnonymousUserDbObj)>							   
				</cfif>
				<cfset SubscriberDbObj.setDate(now())>
				<!--- Save it. --->
				<cfset EntitySave(SubscriberDbObj)>
			</cftransaction>

		<!--- See if the user has already subscribed to this post --->
		<cfelseif len(arguments.postId) and isDefined("PostDbObj") and isNumeric(PostDbObj.getPostId())>
			
			<cfquery name="isSubscribedToPost" dbtype="hql">
				SELECT new Map (
					SubscriberId as SubscriberId
				)
				FROM Subscriber
				WHERE 
					SubscriberEmail = <cfqueryparam value="#arguments.email#" cfsqltype="cf_sql_varchar" maxlength="50">
					AND PostRef = #PostDbObj.getPostId()#
					AND SubscribeAll = <cfqueryparam value="0" cfsqltype="cf_sql_bit">
					AND BlogRef = #application.BlogDbObj.getBlogId()#
			</cfquery>

			<cfif arrayLen(isSubscribedToPost)>
				<!--- The user is already subscribed to this post. Just update the record with the most current anonymousUserId --->
				<cftransaction>
					<!--- Load the entity --->
					<cfset SubscriberDbObj = entityLoadByPK("Subscriber", isSubscribedToPost[1]["SubscriberId"])>
					<!--- Their own token (2026-12-02): a new one was returned but never saved, so the confirm link in a second email didn't work. --->
					<cfif len(SubscriberDbObj.getSubscriberToken() ?: "")><cfset token = SubscriberDbObj.getSubscriberToken()></cfif>
					<cfif len(arguments.anonymousUserId) and isDefined("AnonymousUserDbObj")>
						<cfset SubscriberDbObj.setAnonymousUserRef(AnonymousUserDbObj)>							   
					</cfif>
					<cfset SubscriberDbObj.setDate(now())>
					<!--- Save it. --->
					<cfset EntitySave(SubscriberDbObj)>
				</cftransaction>
			</cfif><!---<cfif arrayLen(isSubscribedToPost)>--->

		<cfelse><!---<cfif arrayLen(isSubscribedToAll)>--->

			<!--- Add the new subscriber --->
			<cftransaction>	
				<!--- Create a new entity. --->
				<cfset SubscriberDbObj = entityNew("Subscriber")>
				<!--- Use the entity objects to set the data. --->
				<cfset SubscriberDbObj.setBlogRef(application.BlogDbObj)>
				<!---The postRef should be left blank.It's not an option in BlogCfc.--->
				<cfset SubscriberDbObj.setSubscriberEmail(arguments.email)>
				<cfset SubscriberDbObj.setSubscriberToken(token)>
				<!--- The user has not yet been verified. The verification process is done in the administrative section--->
				<cfset SubscriberDbObj.setSubscriberVerified(false)>
				<!--- The anonymousUser may not exist --->
				<cfif len(arguments.anonymousUserId) and isDefined("AnonymousUserDbObj")>
					<cfset SubscriberDbObj.setAnonymousUserRef(AnonymousUserDbObj)>							   
				</cfif>
				<!--- The postId is optional --->
				<cfif len(arguments.postId) and isDefined("PostDbObj")>
					<!--- Subscribe to a post --->
					<cfset SubscriberDbObj.setPostRef(PostDbObj)>	
					<!--- Don't subscribe to everything --->
					<cfset SubscriberDbObj.setSubscribeAll(0)>	
				<cfelse>
					<!--- Subscribe to everything. --->
					<cfset SubscriberDbObj.setSubscribeAll(1)>	
				</cfif>
				<cfset SubscriberDbObj.setActive(1)>
				<cfset SubscriberDbObj.setDate(variables.blog.blogNow())>
				<!--- And save it. --->
				<cfset EntitySave(SubscriberDbObj)>
			</cftransaction>
			<!--- Admin notifications (2026-11-16, owner): a new subscriber, to the blog or to one post. --->
			<cfset variables.blog.visitors.adminActivity({ "kind": "subscriber", "email": left(trim(arguments.email), 120),
				"postTitle": len(arguments.postId) and isDefined("PostDbObj") ? PostDbObj.getTitle() : "" })>

		</cfif><!---<cfif arrayLen(isSubscribedToAll)>--->

		<!--- Return the token --->
		<cfreturn token>

	</cffunction>
			
	<cffunction name="confirmSubscription" access="public" returnType="void" output="false"
			hint="Confirms a user's subscription to the blog.">
		<cfargument name="token" type="uuid" required="false">
		<cfargument name="email" type="string" required="false">
			
		<!--- Load the entity by the email. --->
		<cfset CommentDbObj = entityLoad("Subscriber", { Email = arguments.email }, "true" )>
		<!--- Use the entity objects to set the data. --->
		<cfset SubscriberDbObj.setBlogRef(BlogRef)>
		<!--- The postRef should be left blank. its not an option in BlogCfc.--->
		<cfset SubscriberDbObj.setSubscriberEmail(email)>
		<cfset SubscriberDbObj.setSubscriberToken(token)>
		<cfset SubscriberDbObj.setSubscriberVerified(verified)>
		<!--- In BlogCfc, all subscribers subsribe to everything. --->
		<cfset SubscriberDbObj.setSubscribeAll(1)>	
		<cfset SubscriberDbObj.setDate(variables.blog.blogNow())>
			
		<cfquery name="Data" dbtype="hql">
			UPDATE Subscriber 
			SET
				SubscriberVerified = 1 
			WHERE 
				BlogRef = #application.BlogDbObj.getBlogId()#
			<cfif structKeyExists(arguments, "token")>
				AND SubscriberToken = <cfqueryparam cfsqltype="cf_sql_varchar" maxlength="35" value="#arguments.token#">
			<cfelseif structKeyExists(arguments, "email")>
				AND SubscriberEmail = <cfqueryparam value="#arguments.name#" cfsqltype="cf_sql_varchar" maxlength="100">
			<cfelse>
				<cfthrow message="Invalid call to confirmSubscription. Must pass token or email.">
			</cfif>
		</cfquery>

	</cffunction>
	
	<!--- I need to use this on the subscription interface on via the new subscription pod that I wrote. I need to rewrite this as I need to it return information. The current implementation is used on a different page and it fails when the token does not match the UUID in the database. I don't  want the index page to always fail as I am writing a SPA application, and need better error handling. However, the previous function which this is based on it used in the admin areas, and I don't  want to screw that side up, so here is my new function.--->
	<cffunction name="confirmSubscriptionViaToken" access="public" returnType="boolean" output="false"
			hint="Confirms a user's subscription to the blog. This should also confirm any post subscriptions.">
		<cfargument name="token" type="uuid" required="true">
			
		<cfparam name="local.subscribed" default="false" type="boolean">

		<cfif isValid("UUID", arguments.token)> 
			<!--- Get the email address from the token --->
			<cfquery name="Data" dbtype="hql">
				SELECT new Map (
					SubscriberEmail as SubscriberEmail
				)
				FROM
					Subscriber
				WHERE SubscriberToken = <cfqueryparam value="#arguments.token#" cfsqltype="cf_sql_varchar" maxlength="35">
			</cfquery>

			<cfif arrayLen(Data)>
				<cfquery name="updateSubscriber" dbtype="hql">
					UPDATE	Subscriber
					SET		SubscriberVerified = 1
					WHERE	SubscriberEmail = <cfqueryparam value="#Data[1]["SubscriberEmail"]#" cfsqltype="cf_sql_varchar" maxlength="125">
				</cfquery>
				<cfset subscribed = true>
			</cfif><!---<cfif arrayLen(Data) eq 0>--->
		</cfif><!---<cfif isValid("UUID", arguments.token)>--->
				
		<cfreturn subscribed>
	</cffunction>
			
	<cffunction name="unSubscribeFromPost" access="public" returnType="boolean" output="false"
			hint="Removes a subscriber from a post. This is not used yet.">
		<cfargument name="subscriberToken" type="string" required="true" />
		
		<cftransaction>
			<!--- Load the entity by the subscriberToken. --->
			<cfset SubscriberDbObj = entityLoad("Subscriber", { SubscriberToken = arguments.subscriberToken }, "true" )>
			<!--- Set the anonymousUserRef to null as it may cause a constraint error --->
			<cfset SubscriberDbObj.setAnonymousUserRef(javaCast("null",""))>
			<!--- Delete the entity --->
			<cfset EntityDelete(SubscriberDbObj)>
		</cftransaction>
			
		<cfreturn true />
	</cffunction>

	<cffunction name="removeSubscriber" access="public" returnType="boolean" output="false"
			hint="Removes a subscriber. This will remove all of the users subscriptions including posts.">
		<cfargument name="email" type="string" required="true">
		<cfargument name="token" type="uuid" required="false">

		<cfif not application.Udf.isLoggedIn() and not structKeyExists(arguments,"token")>
			<cfset variables.utils.throw("Unauthorized removal.")>
		</cfif>
			
		<!--- Verify the token before removing. This is a safety check. --->
		<cfquery name="Data" dbtype="hql">
			SELECT SubscriberEmail
			FROM Subscriber
			WHERE SubscriberEmail = <cfqueryparam value="#arguments.email#" cfsqltype="cf_sql_varchar" maxlength="125">
			AND SubscriberToken =  <cfqueryparam value="#arguments.token#" cfsqltype="cf_sql_varchar" maxlength="75">
		</cfquery>	

		<cfif arrayLen(Data)>

			<cftransaction>
				<!--- Load the entity by the subscriberToken. --->
				<cfset SubscriberDbObj = entityLoad("Subscriber", { SubscriberEmail = arguments.email }, "true" )>
				<!--- Set the anonymousUserRef to null as it may cause a constraint error --->
				<cfset SubscriberDbObj.setAnonymousUserRef(javaCast("null",""))>
				<!--- Delete the entity --->
				<cfset EntityDelete(SubscriberDbObj)>
			</cftransaction>
			
			<!--- Return true --->
			<cfreturn true>
		<cfelse>
			<!--- Return false --->
			<cfreturn false>
		</cfif>
				
	</cffunction>

	<cffunction name="removeUnverifiedSubscribers" access="public" returnType="void" output="false" 
			hint="Removes all subscribers who are not verified.">
		
		<cfif not application.Udf.isLoggedIn()>
			<cfset variables.utils.throw("Unauthorized removal.")>
		</cfif>
		
		<cfquery name="deleteSubscriber" dbtype="hql">
			DELETE FROM Subscriber
			WHERE Verified = <cfqueryparam value="0" cfsqltype="bit">
			AND BlogRef = #application.BlogDbObj.getBlogId()#
		</cfquery>

	</cffunction>
				
	<!---******************************************************************************************************** 
		Comments
	*********************************************************************************************************--->
			
	<cffunction name="getRecentComments" access="public" returnType="array" output="false"
        	hint="Returns the last N comments for a specific blog.">
        <cfargument name="maxEntries" type="numeric" required="false" default="9">
        
		<cfset var Data = [] />
			
		<cfquery name="Data" dbtype="hql" ormoptions="#{maxresults=arguments.maxEntries}#">
			SELECT new Map (
				Comment.CommentId as CommentId,
				Comment.CommentUuid as CommentUuid,
				Comment.Comment as Comment,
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
			FROM Post as Post 
			<!--- UserRef is the actual database foreign key pointing to the Users table. --->
			LEFT JOIN Post.UserRef as User
			<!--- Comments is a psuedo ORM column in the Post cfc --->
			LEFT JOIN Post.Comments as Comment
			<!--- CommenterRef is an actual DB key in the Comment table. --->
			JOIN Comment.CommenterRef as Commenter
			WHERE 0=0
				AND Post.Remove = <cfqueryparam value="0" cfsqltype="cf_sql_bit">
				AND Comment.Remove = <cfqueryparam value="0" cfsqltype="cf_sql_bit">
				<!--- Released posts only, and no spam or hidden comments (2026-10-14). --->
				AND Post.Released = <cfqueryparam value="1" cfsqltype="cf_sql_bit">
				<!--- Not the comments on a members-only post (2026-11-19): the pod is cached and shown to everyone. --->
				AND (Post.ReadAccess IS NULL OR Post.ReadAccess = '')
				AND Comment.Spam <> <cfqueryparam value="1" cfsqltype="cf_sql_bit">
				AND Comment.Hide <> <cfqueryparam value="1" cfsqltype="cf_sql_bit">
				<!--- Not comments waiting for approval (2026-10-22). --->
				AND (Comment.Approved = <cfqueryparam value="1" cfsqltype="cf_sql_bit"> OR Comment.Approved IS NULL)
			<!---<cfif instance.moderate>
				AND Comment.Moderated = <cfqueryparam value="1" cfsqltype="cf_sql_integer">
			</cfif>--->
				AND Post.BlogRef = #application.BlogDbObj.getBlogId()#
			ORDER BY Comment.DatePosted DESC
		</cfquery>

        <cfreturn Data>

    </cffunction>
			
	<cffunction name="getNumberUnmoderated" access="public" returntype="numeric" output="false"
			hint="Returns the number of unmodderated comments for a specific blog entry.">
		<cfset var Data = "[]" />
		
		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				count(Comment.Moderated )as NumModeratedPosts
			)
			FROM Comment as Comment 
			WHERE Comment.BlogRef = <cfqueryparam cfsqltype="cf_sql_integer" value="#application.BlogDbObj#">
		</cfquery>
			
		<cfif arrayLen(Data)>
			<cfset numModeratedPosts = Data[1]["NumModeratedPosts"]>
		<cfelse>
			<cfset numModeratedPosts = 0>
		</cfif>

		<cfreturn numModeratedPosts>
	</cffunction>

	<cffunction name="saveComment" access="public" output="false"
			hint="Saves a comment.">
		<cfargument name="commentId" type="numeric" required="true">
		<cfargument name="name" type="string" required="true">
		<cfargument name="email" type="string" required="true">
		<cfargument name="website" type="string" required="true">
		<cfargument name="ipAddress" type="string" required="true">
		<cfargument name="userAgent" type="string" required="true">
		<cfargument name="comments" type="string" required="true">
		<cfargument name="approved" type="boolean" required="true" default="false">
		<cfargument name="remove" type="boolean" required="false" default="false">
		<cfargument name="spam" type="boolean" required="false" default="false">
		<cfargument name="subscribe" type="boolean" required="false" default="false">
		<cfargument name="moderated" type="boolean" required="false" default="false">
		<cfargument name="promote" type="boolean" required="false" default="false">

		<!--- Note: comments are encoded on the proxyController page if they need to be --->
		<cfset arguments.comments = arguments.comments>
		<cfset arguments.name = left(arguments.name,125)>
		<cfset arguments.email = left(arguments.email,125)>
		<cfset arguments.website = left(arguments.website,255)>
			
		<!--- Automatically approve the comment if moderation is not turned on or if the user is logged in --->
		<cfif not arguments.moderated or application.Udf.isLoggedIn()>
			<cfset approved = 1>
		</cfif>	
			
		<cftransaction>
			
			<!--- **********************************************************************************************
			Save the user or commenter
			*************************************************************************************************--->

			<!--- The comment will use a UserRef if the commenter is a blog user (ie an admin or other role) --->
			<!--- 2026-12-07: by list; two records with one email stopped the save (NonUniqueResultException). --->
			<cfset structDelete(variables, "UserDbObj")>
			<cfset structDelete(variables, "CommenterDbObj")>
			<cfset local.matchingUsers = entityLoad("Users", { Email = trim(arguments.email) }, "UserId asc")>
			<cfif arrayLen(local.matchingUsers)><cfset UserDbObj = local.matchingUsers[1]></cfif>
			<!--- The person making the comment is a generic commenter.  --->
			<cfif not isDefined("UserDbObj")>
				<!--- See if the commenter already exists. --->
				<cfset local.matchingCommenters = entityLoad("Commenter", { Email = trim(arguments.email) }, "CommenterId asc")>
				<cfif len(arguments.commentId) and arrayLen(local.matchingCommenters) gt 1>
					<cfset local.currentComment = entityLoadByPK("Comment", val(arguments.commentId))>
					<cfif not isNull(local.currentComment) and not isNull(local.currentComment.getCommenterRef())>
						<cfloop array="#local.matchingCommenters#" index="local.thisCommenter">
							<cfif local.thisCommenter.getCommenterId() eq local.currentComment.getCommenterRef().getCommenterId()><cfset CommenterDbObj = local.thisCommenter><cfbreak></cfif>
						</cfloop>
					</cfif>
				</cfif>
				<cfif not isDefined("CommenterDbObj") and arrayLen(local.matchingCommenters)><cfset CommenterDbObj = local.matchingCommenters[1]></cfif>
				<!--- If commenter does not exist, create a new commenter entity. --->
				<cfif not isDefined("CommenterDbObj")>
					<cfset CommenterDbObj =  entityNew("Commenter")>
				</cfif>
					
				<!--- 2026-11-22: this looked up a visitor record here and set it on the commenter with setAnonymousUserRef. The Commenter
				entity has no such property, and the record it found was the admin's own (this request), not the commenter's, so saving a
				visitor's comment in the comment window always stopped with an error. The commenter's IP address and browser are saved below. --->
				<cfset CommenterDbObj.setFullName(arguments.name)>
				<cfset CommenterDbObj.setEmail(arguments.email)>
				<cfset CommenterDbObj.setWebsite(arguments.website)>
				<cfset CommenterDbObj.setIpAddress(arguments.ipAddress)>
				<cfset CommenterDbObj.setHttpUserAgent(arguments.userAgent)>
				<!--- Ban the user if this is spam --->
				<cfif arguments.spam>
					<cfset CommenterDbObj.setBanned(true)>
				</cfif>

			</cfif><!---<cfif not isDefined("UserDbObj")>--->
					
			<!--- **********************************************************************************************
			Save the comment
			*************************************************************************************************--->

			<!--- Load the entity by the comment id. This is only available on update. --->
			<cfif len(arguments.commentId)>
				<cfset CommentDbObj = entityLoad("Comment", { CommentId = trim(arguments.commentId) }, "true" )>
			<cfelse>
				<cfset CommentDbObj = entityNew("Comment")>
			</cfif>
			<!--- Save the user or commenter --->
			<cfif isDefined("UserDbObj")>
				<cfset CommentDbObj.setUserRef(UserDbObj)>
			<cfelse>
				<cfset CommentDbObj.setCommenterRef(CommenterDbObj)>
			</cfif>
			<cfset CommentDbObj.setComment(arguments.comments)>
			<!--- don't  update the date posted if we are editing an existing comment --->
			<cfif not len(arguments.commentId)>
				<cfset CommentDbObj.setDatePosted(variables.blog.blogNow())>
			</cfif>
			<cfset CommentDbObj.setSubscribe(arguments.subscribe)>
			<cfset CommentDbObj.setModerated(arguments.moderated)>
			<!--- Whether it was approved before this save (2026-11-22), so the post's subscribers are only emailed when it is just approved. --->
			<cfset local.wasApproved = not isNull(CommentDbObj.getApproved()) and isBoolean(CommentDbObj.getApproved()) and CommentDbObj.getApproved()>
			<cfset CommentDbObj.setApproved(arguments.approved)>
			<cfset CommentDbObj.setSpam(arguments.spam)>		
			<cfset CommentDbObj.setRemove(arguments.remove)>
			<!--- Hide is not yet used. It is intended to allow the post to be seen by someone that is under a temporary ban without showing it to the general public. I am not yet there in my code. --->
			<cfset CommentDbObj.setHide(0)>	
			<!--- Promote is not yet used. --->
			<cfset CommentDbObj.setPromote(0)>
			<cfset CommentDbObj.setDate(variables.blog.blogNow())>

			<!--- Save the commenter (a blog user's comment has none, 2026-12-07) --->
			<cfif isDefined("CommenterDbObj")><cfset EntitySave(CommenterDbObj)></cfif>
			<!--- Save the comment. --->
			<cfset EntitySave(CommentDbObj)>
			<!--- The post's cached comment list (2026-10-29): an approved or edited comment was counted but not listed until the cache was cleared. --->
			<cftry><cfset variables.blog.flushGalaxieCache(type = "comment", postId = CommentDbObj.getPostRef().getPostId())><cfcatch type="any"></cfcatch></cftry>
				
			<!--- **********************************************************************************************
			Email the post subscribers
			*************************************************************************************************--->
				
			<!--- Email the post subscribers when the comment was just approved (2026-11-22: not on every save of an approved comment, as the
			comment grid's approve does). --->
			<cfif arguments.approved and not local.wasApproved>
				<cfset announce("comment.approved", { "commentId": val(CommentDbObj.getCommentId()), "postId": val(CommentDbObj.getPostRef().getPostId())})>

				<!--- 2026-11-22: an email that can't be made or sent doesn't undo the save (this runs inside the transaction). --->
				<cftry>
				<!--- Get the commentId from the entity --->
				<cfset local.savedCommentId = CommentDbObj.getCommentId()>
				<!--- Get the comment. The comment table will have the postId --->
				<cfset local.savedComment = getComment(commentId=local.savedCommentId)>
				<!--- Get all post subscribers --->
				<!--- 2026-11-22: getSubscriber; this called getSubscribers, which doesn't exist, so approving a comment in the comment window
				saved it but then stopped with an error and the subscribers were never emailed. --->
				<cfset local.getPostSubscribers = getSubscriber(postId=local.savedComment[1]["PostId"], verifiedOnly=true)>

				<!--- Loop through the post subscribers --->
				<cfloop from="1" to="#arrayLen(local.getPostSubscribers)#" index="local.i">

					<!--- Set the recipient --->
					<!--- 2026-10-14: [i], not [1] - it sent every email to the first subscriber and none to the others. --->
					<cfset local.emailTo = local.getPostSubscribers[local.i]["SubscriberEmail"]>

					<!--- Render the email --->
					<cfinvoke component="#RendererObj#" method="renderCommentEmailToPostSubscribers" returnvariable="local.postSubscriberEmail">
						<cfinvokeargument name="commentId" value="#local.savedCommentId#">
						<cfinvokeargument name="emailTo" value="#local.emailTo#">
					</cfinvoke>

					<!--- Email the rendered content to the post subscribers --->
					<cfset UtilsObj.mail(
						to=#local.emailTo#,
						subject="Message sent via #application.BlogDbObj.getBlogTitle()#",
						body=local.postSubscriberEmail)>

				</cfloop>

				<cfcatch type="any">
					<cflog file="galaxieBlogErrors" type="error" text="saveComment: the email to the post's subscribers for comment #arguments.commentId# was not sent: #cfcatch.message#">
				</cfcatch>
				</cftry>
			</cfif><!---<cfif arguments.approved>--->
				
			<!--- **********************************************************************************************
			Remove ALL of the users comments if this is spam (note: we're not deleting, just removing for now)
			*************************************************************************************************--->
			<cfif arguments.spam>
				
				<!--- Load the commenter object that was just saved. --->
				<cfset CommentDbObj = entityLoad("Comment", { CommentId = trim(arguments.commentId) }, "true" )>
					
				<!--- Get all of the records for this user or commenter and set them to spam --->
				<cfquery name="updateComment" dbtype="hql">
					UPDATE Comment
					SET 
						Spam = <cfqueryparam value="1" cfsqltype="bit">,
						Remove = <cfqueryparam value="1" cfsqltype="bit">
					WHERE 0=0
						AND CommenterRef = #CommenterDbObj.getCommenterId()#
				</cfquery>
			
			</cfif><!---<cfif arguments.spam>--->
					
		</cftransaction>
		
		<!--- Refresh the galaxie cache --->
		<cfif arguments.approved>
			<cfset variables.blog.flushGalaxieCache(type='comment', postId=CommentDbObj.getPostRef().getPostId())>
		</cfif>

		<cfreturn serializeJson(arguments.commentId)>
	</cffunction>
					
	<cffunction name="setModeratedComment" access="public" returnType="void" output="false" 
				hint="Sets a comment to approved">
		<cfargument name="id" type="string" required="true">
			
		<cfquery name="Data" dbtype="hql">
			UPDATE Post
			SET Moderated = <cfqueryparam value="1" cfsqltype="bit">
			WHERE PostId = <cfqueryparam value="#arguments.id#" cfsqltype="cf_sql_integer">
		</cfquery>

	</cffunction>
			
	<cffunction name="killComment" access="public" returnType="void" output="false"
				hint="Deletes a comment based on a separate id to identify the comment in email to the blog admin.">
		<cfargument name="kid" type="numeric" required="true">
		<cfset var q = "">
			
		<cfquery name="Data" dbtype="hql">
			DELETE FROM Comment
			WHERE Remove = <cfqueryparam value="1" cfsqltype="bit">
		</cfquery>

	</cffunction>
			
	<!---******************************************************************************************************** 
		Reactions
	*********************************************************************************************************--->
			
	<cffunction name="getPostLikeCount" access="public" returnType="numeric" output="false"
			hint="Gets the current reactions (like or dislike)">
		<cfargument name="postId" type="numeric" required="false" default="">
			
		<cfparam name="local.likes" type="numeric" default="0">
			
		<!--- This is a bit redundant, but validate that the postId is numeric. Using cfqueryparams with primary keys causes an error when using ORM --->
		<cfif not isNumeric(arguments.postId)>
			<cfset variables.utils.throw("'#arguments.postid#' must be numeric.")>
		</cfif>
			
		<!--- See if this user already hit a like or dislike. I want to save unique results. I need to use the db objects to extract the IDs --->
		<cfquery name="getPostLikes" dbtype="hql">
			SELECT new Map (
				COUNT(PostRatingId) as LikeCount
			)
			FROM PostRating
			WHERE 0=0
				AND Helpful = 1
				AND PostRef = #arguments.postId#
		</cfquery>
			
		<!--- Insert a record if it does not exist --->
		<cfif arrayLen(getPostLikes)>
			<cfset likeCount = getPostLikes[1]["LikeCount"]>
		</cfif>			
			
		<cfreturn likeCount>
			
	</cffunction>
			
	<cffunction name="getPostDislikeCount" access="public" returnType="numeric" output="false"
			hint="Gets the current reactions (like or dislike)">
		<cfargument name="postId" type="numeric" required="false" default="">
			
		<cfparam name="local.dislikes" type="numeric" default="0">
			
		<!--- This is a bit redundant, but validate that the postId is numeric. Using cfqueryparams with primary keys causes an error when using ORM --->
		<cfif not isNumeric(arguments.postId)>
			<cfset variables.utils.throw("'#arguments.postid#' must be numeric.")>
		</cfif>

		<!--- See if this user already hit a like or dislike. I want to save unique results. I need to use the db objects to extract the IDs --->
		<cfquery name="getPostDislikes" dbtype="hql">
			SELECT new Map (
				COUNT(PostRatingId) as DislikeCount
			)
			FROM PostRating
			WHERE 0=0
				AND Unhelpful = 1
				AND PostRef = #arguments.postId#
		</cfquery>
			
		<!--- Insert a record if it does not exist --->
		<cfif arrayLen(getPostDislikes)>
			<cfset dislikeCount = getPostDislikes[1]["DislikeCount"]>
		</cfif>			
			
		<cfreturn dislikeCount>
			
	</cffunction>
			
	<cffunction name="myVotes" access="public" returntype="string" output="false"
			hint="Determines if the user already voted for a like or dislike. Returns a list separated by an underscore ('likes_dislikes')">
		<cfargument name="postId" type="numeric" required="false" default="">
		<cfargument name="anonymousUserId" type="numeric" required="false" default="">
			
		<!--- This is a bit redundant, but validate that the postId is numeric. Using cfqueryparams with primary keys causes an error when using ORM --->
		<cfif not isNumeric(arguments.postId)>
			<cfset variables.utils.throw("'#arguments.postid#' must be numeric.")>
		</cfif>
		<cfif not isNumeric(arguments.anonymousUserId)>
			<cfset variables.utils.throw("'#arguments.anonymousUserId#' must be numeric.")>
		</cfif>

		<!--- See if this user already hit a like or dislike. I want to save unique results. I need to use the db objects to extract the IDs --->
		<cfquery name="MyLikes" dbtype="hql">
			SELECT new Map (
				COUNT(Helpful) as HelpfulCount
			)
			FROM PostRating
			WHERE 0=0
				AND Helpful > 0
				AND PostRef = #arguments.postId#
				AND AnonymousUserRef = #arguments.anonymousUserId#
		</cfquery>	
			
		<cfquery name="MyDislikes" dbtype="hql">
			SELECT new Map (
				COUNT(Unhelpful) as UnhelpfulCount
			)
			FROM PostRating
			WHERE 0=0
				AND Unhelpful > 0
				AND PostRef = #arguments.postId#
				AND AnonymousUserRef = #arguments.anonymousUserId#
		</cfquery>	
			
		<cfset myVotesStr = MyLikes[1]["HelpfulCount"] & "_" & MyDislikes[1]["UnhelpfulCount"]>
			
		<cfreturn myVotesStr>
			
	</cffunction>
			
	<cffunction name="getReactions" access="public" returntype="array" output="false"
			hint="Gets reactions based upon various optional criteria. Returns an HQL array">
		<cfargument name="postId" type="string" required="false" default="">
		<cfargument name="anonymousUserId" type="string" required="false" default="">
		<cfargument name="postTitle" type="string" required="false" default="">
		<cfargument name="httpUserAgent" type="string" required="false" default="">
		<cfargument name="ipAddressId" type="string" required="false" default="">
		<cfargument name="ipAddress" type="string" required="false" default="">
		<cfargument name="helpful" type="string" required="false" default="">
		<cfargument name="unhelpful" type="string" required="false" default="">
			
			<cfquery name="Data" dbtype="hql">
			SELECT new Map (     
				PostRating.PostRatingId as PostRatingId,
				Post.PostId as PostId, 
				Post.Title as Title, 
				AnonymousUser.AnonymousUserId as AnonymousUserId, 
				HttpUserAgent.HttpUserAgentId as HttpUserAgentId, 
				HttpUserAgent.HttpUserAgent as HttpUserAgent, 
				IpAddress.IpAddressId as IpAddressId, 
				IpAddress.IpAddress as IpAddress, 
				PostRating.Helpful as Helpful, 
				PostRating.Unhelpful as Unhelpful, 
				PostRating.Date as Date
				)
			FROM           
				Post as Post INNER JOIN
				PostRating as PostRating ON Post.PostId = PostRating.PostRef INNER JOIN
				AnonymousUser as AnonymousUser ON PostRating.AnonymousUserRef = AnonymousUser.AnonymousUserId INNER JOIN
				IpAddress as IpAddress ON AnonymousUser.IpAddressRef = IpAddress.IpAddressId INNER JOIN
				HttpUserAgent as HttpUserAgent ON AnonymousUser.HttpUserAgentRef = HttpUserAgent.HttpUserAgentId
			WHERE 0=0
			<!--- isNumeric was given the names in quotes, which are never numbers, so these two filters never applied (fixed 11-02). --->
			<cfif isSimpleValue(arguments.postId) and len(arguments.postId) and isNumeric(arguments.postId)>
				AND PostRating.PostRef = <cfqueryparam value="#arguments.postId#" cfsqltype="integer">
			</cfif>
			<cfif isSimpleValue(arguments.anonymousUserId) and len(arguments.anonymousUserId) and isNumeric(arguments.anonymousUserId)>
				AND PostRating.AnonymousUserRef = <cfqueryparam value="#arguments.anonymousUserId#" cfsqltype="integer">
			</cfif>
			<cfif len(arguments.postTitle)>
				AND Post.Title = <cfqueryparam value="#arguments.postTitle#" cfsqltype="varchar">
			</cfif>
			<cfif len(arguments.httpUserAgent)>
				AND HttpUserAgent.HttpUserAgent LIKE <cfqueryparam value="%#arguments.httpUserAgent#%" cfsqltype="varchar">
			</cfif>
			<cfif len(arguments.ipAddressId) and isNumeric(arguments.ipAddressId)>
				AND IpAddress.IpAddressId = <cfqueryparam value="#arguments.ipAddressId#" cfsqltype="integer">
			</cfif>
			<cfif len(arguments.ipAddress)>
				AND IpAddress.IpAddress = <cfqueryparam value="#arguments.ipAddress#" cfsqltype="varchar">
			</cfif>
			<cfif len(arguments.helpful)>
				AND PostRating.Helpful = <cfqueryparam value="#arguments.helpful#" cfsqltype="bit">
			</cfif>
			<cfif len(arguments.unhelpful)>
				AND PostRating.Unhelpful = <cfqueryparam value="#arguments.unhelpful#" cfsqltype="bit">
			</cfif>
			<!--- The newest reaction first (owner 11-02). --->
			ORDER BY PostRating.Date DESC, PostRating.PostRatingId DESC
		</cfquery>
				
		<cfreturn Data>
						
	</cffunction>

	<cffunction name="saveReaction" access="public" returnType="boolean" output="false"
			hint="Saves a user reaction (like or dislike). This will return a 0 if the user has already voted or a 1 if the vote was saved.">
		<cfargument name="postId" type="numeric" required="true">
		<cfargument name="anonymousUserId" type="numeric" required="true">
		<cfargument name="selectedId" type="string" required="true">
			
		<cfparam name="local.returnValue" default="0">
 			
		<!--- Load the post and anonymous user objects --->
		<cfset PostDbObj = entityLoad("Post", trim(arguments.postId), "true" )>
		<cfset AnonymousUserDbObj = entityLoad("AnonymousUser", trim(arguments.anonymousUserId), "true" )>

		<!--- See if this user already hit a like or dislike. I want to save unique results. I need to use the db objects to extract the IDs --->
		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				PostRatingId  as PostRatingId
			)
			FROM PostRating
			WHERE 0=0
				AND PostRef = #PostDbObj.getPostId()#
				AND AnonymousUserRef = #AnonymousUserDbObj.getAnonymousUserId()#
		</cfquery>
			
		<cftransaction>
			
		<!--- Insert a record if it does not exist --->
		<cfif arrayLen(Data)>
			<!--- Load it --->
			<cfset PostRatingDbObj = entityLoadByPk("PostRating", Data[1]["PostRatingId"] )>
		<cfelse>
			<!--- Create a new Post entity --->
			<cfset PostRatingDbObj = entityNew("PostRating")>
		</cfif>
		<!--- Use the entity objects to set the data. --->
		<cfset PostRatingDbObj.setPostRef(PostDbObj)>
		<cfset PostRatingDbObj.setAnonymousUserRef(AnonymousUserDbObj)>
		<cfif arguments.selectedId eq 'like'>
			<cfset PostRatingDbObj.setHelpful(1)>
			<cfset PostRatingDbObj.setUnHelpful(0)>
		<cfelse>
			<cfset PostRatingDbObj.setHelpful(0)>
			<cfset PostRatingDbObj.setUnHelpful(1)>
		</cfif>
		<cfset PostRatingDbObj.setDate(variables.blog.blogNow())>
		<!--- Save it. --->
		<cfset EntitySave(PostRatingDbObj)>
			
		</cftransaction>

		<!--- Return success back to the user --->
		<cfset returnValue = 1>		
		
		<cfreturn returnValue>
	</cffunction>
</cfcomponent>
