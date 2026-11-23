<cfcomponent displayName="Comments" extends="ApiBase" output="false" hint="Comments, reactions, subscribers (subscribe, confirm, unsubscribe), the captcha, trusted commenters and admin replies. Called by the browser (2026-11-22, split out of ProxyController.cfc).">

	
	<!---******************************************************************************************************
		UI Specific functions
	*******************************************************************************************************--->

	<!--- Captcha.  --->
	<cffunction name="getCaptchaAsJson" access="remote" returnformat="json" output="false" 
			hint="Returns a json object to populate the captcha UI in the addComment and addCommentSub templates. This is used to populate a kendo.observable model (a Kendo UI MVVM framework) on the page.">
		<cfargument name="csrfToken" required="yes" default="">
			
		<!--- Anyone can access this function --->

		<!--- There are no arguments for this function. --->
		<cfsetting enablecfoutputonly="true" />
				
		<!--- Create a random string --->
		<cfset session.captchaText = application.blog.makeRandomString()>
		<!--- A random reference for the image, unrelated to the word (2026-10-14). The word itself is checked on the server. --->
		<cfset session.captchaHash = lCase(hash(createUUID() & rand("SHA1PRNG"), "SHA-256"))>
		<!--- Create a URL --->
		<cfset captchaUrl = application.baseUrl & "/showCaptcha.cfm?hashReference=" & session.captchaHash>
			
		<!--- Create a two column query with the hash and URL, specifying the column data types --->
		<cfset data = queryNew("captchaImageUrl, captchaHash", "varchar, varchar")> 
		<!--- Add one row. --->
		<cfset newRow = queryAddRow(data, 1)>
		<!--- Populate the image URL--->
		<cfset temp = querySetCell(data, "captchaImageUrl", captchaUrl, 1)> 
		<!--- Populate the hash reference with the session var. --->
		<cfset temp = querySetCell(data, "captchaHash", session.captchaHash, 1)> 

		<!--- Since Lucee automatically converts a ColdFusion object to JSON when the returnformat="json" is set, and that we need to serialize the query to a structure using serializeJson(data,"struct"), we will serialize the query to a structure and then deserialize it to a plain object and return it. --->
		<cfif application.serverProduct eq 'Lucee'>
			<!--- Serialize the ColdFusion query into an array of structures --->
			<cfset data = serializeJson(data,"struct")>
			<!--- Now deserialize --->
			<cfset jsonString = deserializeJSON(data)>
		<cfelse>
			<!--- Package the data. --->
			<cfinvoke component="#application.modelsComponentPath#.cfJson" method="convertCfQuery2JsonStruct" returnvariable="jsonString" >
				<cfinvokeargument name="queryObj" value="#data#">
				<cfinvokeargument name="contentType" value="json">
				<cfinvokeargument name="includeTotal" value="false">
				<!--- don't  include the data handle for dropdown menu's ---> 
				<cfinvokeargument name="includeDataHandle" value="false">
				<!--- Force the database columns coming from the database into lower case. --->
				<cfinvokeargument name="convertColumnNamesToLowerCase" value="false">
			</cfinvoke>
		</cfif>

		<!--- And sent it. --->
		<cfreturn jsonString>

	</cffunction>

	<!--- Helper functions for interfaces (addComments, addSub, etc.). Important note on function tags- they must have a returnFormat="json". Otherwise, ColdFusion will return the value wraped in a wddx tag.--->
	<cffunction name="validateCaptcha" access="remote" returnType="boolean" returnFormat="json" output="false" 
			hint="Remote method accessed via ajax. Returns a boolean value to determine if the users entered value matches the captcha image.">
		<cfargument name="csrfToken" required="yes" default="" hint="Pass in the csrfToken">
		<cfargument name="captchaText" required="yes" hint="What did the user enter into the form?" />
		<cfargument name="captchaHash" required="yes" hint="The hashed value of the proper answer. This must match the captcha text in order to pass true." />
		<cfargument name="debugging" required="no" type="boolean" default="false" hint="For testing purposes, we may need to not use the session.captchValidated value to prevent a true value from being incorreclty reset." />
			
		<!--- Does the text that the user entered match the word in the session (the one drawn in the image)? This only helps the
		form tell the visitor while they type; postCommentSubscribe checks the word again on the server when the form is sent.
		2026-10-12: removed the shortcut that also answered true whenever the request carried a captchaValidated cookie - any
		client can send that cookie. It isn't needed: the word stays the same until the comment is accepted, so checking again on
		blur gives the same answer. --->
		<cfset var captchaPass = structKeyExists(session, "captchaText") and len(session.captchaText) and len(trim(arguments.captchaText)) and trim(arguments.captchaText) eq session.captchaText>

		<!---Return it.--->
		<cfreturn captchaPass />
			
	</cffunction>
					
	<cffunction name="postCommentSubscribe" returnFormat="json" output="false" access="remote" 
			hint="Handles the generic web contact, subscribe to a given post, and adding a comment to a post.">
		<cfargument name="csrfToken" required="yes" default="" hint="Pass in the csrfToken. This is not used yet to handle non authenticated users.">
		<cfargument name="anonymousUserId" required="false" default="" hint="Pass in the anonymousUserId if it exists for logging purposes." />
		<cfargument name="postId" required="true" default="" hint="Pass in the postId." />
		<cfargument name="uiInterface" required="true" default="" hint="either 'addComment' or 'subscribe'. This function supports both the addComment and subscribe interfaces. We need to know what interface is being used to determine the proper logical pathway." />
		<cfargument name="postTitle" required="true" default="" hint="Pass in the entry title. This will be used as the subject for the sent email." />
		<cfargument name="commenterName" required="true" default="" hint="Pass in the name." />
		<cfargument name="commenterEmail" required="true" default="" hint="Pass in the email." />
		<cfargument name="commenterWebSite" required="false" default="" hint="Pass in the website." />
		<cfargument name="comments" required="true" default="" hint="Pass in the users comments." />
		<cfargument name="captchaText" required="false" default="" hint="Pass in the captcha that the user entered." />
		<cfargument name="captchaHash" required="false" default="" hint="Pass in the captcha hash that is inside a hidden form." />
		<cfargument name="subscribe" required="false" default="true" hint="Does the user want to subscribe?" />
		<!--- Args required after CF Update in May 25 --->
		<cfargument name="rememberMe" required="false" default="true" hint="Drops a cookie on client machine for identification purposes" />
		<cfargument name="parentCommentId" required="false" default="0" hint="A reply (2026-10-22): the comment it answers." />
		
		<cfset valid = true>
		<!--- Set the default response object. --->
		<cfset response = {} />
		<cfset response[ "validToken" ] = true />
		<cfset response[ "isAuth" ] = true />
		<cfset response[ "postId" ] = arguments.postId />
		<cfset response[ "success" ] = true />
		<cfset response[ "valid" ] = true />
		<cfset response[ "validName" ] = true />
		<cfset response[ "validEmail" ] = true />
		<cfset response[ "validWebsite" ] = true />
		<cfset response[ "validComment" ] = true />
		<cfset response[ "sessionExpired" ] = false />
		<cfset response[ "errorMessage" ] = "" />
		<cfset response[ "dbSuccess" ] = true />
		<cfset response[ "dbErrorMessage" ] = "" />
		<!--- A members-only post (2026-11-19): only someone who can read it can comment on it. The page hides the form; this is the check
		that counts. Subscribing to the blog (the other use of this function) is open to everyone. --->
		<cfif arguments.uiInterface eq "addComment" and structKeyExists(application, "members") and not application.members.canReadPostId(arguments.postId)>
			<cfset response[ "success" ] = false />
			<cfset response[ "valid" ] = false />
			<cfset response[ "validComment" ] = false />
			<cfset response[ "errorMessage" ] = "This post is for members. Sign in to comment on it." />
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<!--- Commenter responses --->
		<cfset commenterName = trim(arguments.commenterName)>
		<cfset commenterEmail = trim(arguments.commenterEmail)>
		<cfset commenterWebSite = trim(arguments.commenterWebSite)>
		<!--- The comment or message arrives past Global Script Protection (blogJsContent.cfm bypassScriptProtection, 5.03). It is encoded
		for HTML before it is saved or emailed, so code in it is only ever shown as text. --->
		<cfset arguments.comments = application.Udf.unpackFromBrowser(arguments.comments)>
		<cfset comments = trim(arguments.comments)>
		<!--- Subscription responses --->
		<cfset response[ "alreadySubscribed" ] = false />
		<!--- Email related responses --->
		<cfset response[ "adminEmailedContact" ] = false />
		<cfset response[ "adminEmailedNewComment" ] = false />
		<cfset response[ "confirmationEmailSent" ] = false />
		<cfset response[ "newCommentEmailSentToPostSubscribers" ] = false />

		<!--- if website is just http://, remove it --->
		<cfif commenterWebSite is "http://" or commenterWebsite eq "https://">
			<cfset commenterWebSite = "">
		</cfif>
		
		<!--- Track errors. --->
		<!--- Authorize this request using my custom security tokens. This is used to prevent cross site injection. The csrfToken method is only used for authenticated users and these custom tokens are only used for external requests. If the session has expired, the encryptionKey will not be available. For now, we will allow the user to continue as the default blog setting is using captcha and this should prevent any tampering. --->
		<cfif isDefined("session.encryptionKey")>
			<cfinvoke component="#this#" method="isClientKeyAuthorized" returnvariable="isAuth">
				<!--- The 'serviceKey' is actually a key created by the combination of a key phrase and an encyption key created using ColdFusion's generateKey method. --->
				<cfinvokeargument name="encryptionKey" value="#session.encryptionKey#">
				<cfinvokeargument name="serviceKey" value="#session.serviceKey#">
			</cfinvoke>
			<cfset response[ "isAuth" ] = isAuth />
		<cfelse>
			<cfset response[ "sessionExpired" ] = true />
			<cfset response[ "isAuth" ] = false />
		</cfif>
				
		<cfif arguments.uiInterface neq 'subscribe' and not len(commenterName)>
			<cfset valid = false>
			<cfset response[ "validName" ] = false />
		</cfif>
			
		<!--- The subscribe interface does not require email --->
		<cfif not len(commenterEmail) or not isValid("email", commenterEmail)>
			<cfset valid = false>
			<cfset response[ "validEmail" ] = false />
		</cfif>
			
		<!--- The subscribe interface does not require a valid web site url. --->
		<cfif arguments.uiInterface neq 'subscribe' and len(commenterWebSite) and not isValid("URL", commenterWebSite)>
			<cfset valid = false>
			<cfset response[ "validWebsite" ] = false />
		</cfif>
			
		<!--- And the subscribe interface does not require any comments. --->
		<cfif arguments.uiInterface neq 'subscribe' and not len(Comments)>
			<cfset valid = false>
			<cfset response[ "validComment" ] = false />
		</cfif>
			
		<!--- Captcha, checked here on the server (2026-10-12). It used to be checked only in the browser (validateCaptcha, while
		typing), so anything posting straight to this method - which is what spam bots do - skipped it. The rule is the same one the
		comment window uses to show the captcha and blogJsContent.cfm uses to send it: Use Captcha is on and nobody is signed in.
		The word is the one getCaptchaAsJson put in the session for the image. It is used once: after a comment is accepted it is
		removed, so the same request can't be replayed, and the next comment gets a new image when the window opens. --->
		<cfset response[ "validCaptcha" ] = true />
		<cfif captchaRequired()>
			<cfif not structKeyExists(session, "captchaText") or not len(session.captchaText) or not len(trim(arguments.captchaText)) or trim(arguments.captchaText) neq session.captchaText>
				<cfset valid = false>
				<cfset response[ "validCaptcha" ] = false />
			</cfif>
		</cfif>
		<cfif not isDefined("session.encryptionKey")>
			<cfset response[ "sessionExpired" ] = true />
		</cfif>
		<!--- Set the valid response. success follows it: an invalid request used to come back with success true, so the page said
		the comment was posted when nothing was saved. --->
		<cfset response[ "valid" ] = valid />
		<cfset response[ "success" ] = valid />
		<cfif valid and captchaRequired()>
			<cfset structDelete(session, "captchaText")>
		</cfif>
		
		<!--- See https://www.telerik.com/blogs/extending-the-kendo-ui-validator-with-custom-rules on how we are going to get server side validation working on the client end. --->

		<!--- If there are no errors, proceed. --->
		<cfif valid>
			<!--- Remember me (2026-10-22): the comment window fills in the name, email and website from these cookies
			(includes/windows/addCommentSubscribe.cfm), but nothing ever saved them. Kept for a year; unchecking the box forgets them. --->
			<cftry>
				<cfif isBoolean(arguments.rememberMe) and arguments.rememberMe>
					<cfset local.rememberSecure = (cgi.https eq "on" or cgi.server_port_secure eq 1)>
					<cfif len(trim(arguments.commenterName))><cfset cookie.blog_name = { value = left(trim(arguments.commenterName), 255), path = "/", expires = 365, httponly = true, secure = local.rememberSecure }></cfif>
					<cfif len(trim(arguments.commenterEmail))><cfset cookie.blog_email = { value = left(trim(arguments.commenterEmail), 150), path = "/", expires = 365, httponly = true, secure = local.rememberSecure }></cfif>
					<cfif len(trim(arguments.commenterWebSite))><cfset cookie.blog_website = { value = left(trim(arguments.commenterWebSite), 255), path = "/", expires = 365, httponly = true, secure = local.rememberSecure }></cfif>
				<cfelse>
					<!--- In capitals: that is how they were saved, and a browser treats blog_name and BLOG_NAME as two cookies. --->
					<cfloop list="blog_name,blog_email,blog_website" index="local.rememberCookie">
						<cfif structKeyExists(cookie, local.rememberCookie)><cfset cookie[uCase(local.rememberCookie)] = { value = "", path = "/", expires = "now" }></cfif>
					</cfloop>
				</cfif>
				<cfcatch type="any"></cfcatch>
			</cftry>

			<!--- Handle the contact form. Note: this does not save the data to the db --->
			<cfif arguments.uiInterface eq 'contact'>
				
				<!--- *************Render email to blog owner informing them of a new contanct message --->
				<cfset commentTime = application.blog.blogNow()>
				<cfsavecontent variable="contactEmailBody">
					<cfoutput>
					<table cellpadding="5" cellspacing="5" border="0" align="left">
						<tr>
							<td align="right" width="20%">Blog Contact</td>
							<td align="left">#dateFormat(commentTime)# / #timeFormat(commentTime)#</td> 
						</tr>
						<tr>
							<td align="right">Name:</td>
							<td align="left">#encodeForHtml(commenterName)# (#encodeForHtml(commenterEmail)#)</td>
						</tr>
						<tr>
							<td align="right">Message:</td>
							<!--- What the visitor typed, encoded (5.03), with the same formatting as a comment. --->
							<td align="left">#application.Udf.formatComment(encodeForHtml(comments))#</td>
						</tr>
						<tr>
							<td align="right">Website:</td>
							<td align="left">#encodeForHtml(commenterWebSite)#</td>
						</tr>
						<tr>
							<td align="right">IP Address:</td>
							<td align="left">#cgi.REMOTE_ADDR#</td>
						</tr>
					</table>
					</cfoutput>
				</cfsavecontent>
					
				<!--- Now that we have the content body, pass it to the render component and render the rest of the email --->
				<cfinvoke component="#RendererObj#" method="renderEmail" returnvariable="emailBody">
					<cfinvokeargument name="email" value="#application.BlogDbObj.getBlogEmail()#">
					<cfinvokeargument name="emailTitle" value="#commenterName# has contacted you">
					<cfinvokeargument name="emailDesc" value="Message sent via #application.BlogDbObj.getBlogTitle()#">
					<cfinvokeargument name="emailBody" value="#contactEmailBody#">
					<!--- There is no call to action button here. --->
					<cfinvokeargument name="callToActionText" value="">
					<cfinvokeargument name="callToActionLink" value="">
				</cfinvoke>

				<!--- Email the owner of the blog. --->
				<cfset UtilsObj.mail(
					to=#application.BlogDbObj.getBlogEmail()#,
					subject="Message sent via #application.BlogDbObj.getBlogTitle()#",
					body=emailBody)>
					
				<!--- Send a response indicating that an email was sent to the admin --->
				<cfset response[ "adminEmailedContact" ] = true />
				
			<!--- This subscribes a user to a given post. This allows the subscriber to be notified when there are new comments. --->
			<cfelseif arguments.uiInterface eq 'subscribe'>
				
				<!--- Add the subscriber and assign them to a post. This will add the user to the subscriber table and set the PostRef. We don't  need to do anything else or email anything when a user subscribes to a post. Note: this will return the new subscriber token --->
				<cfset subscribeToPostAndReturnToken = application.blog.comments.addSubscriber(arguments.commenterEmail, arguments.postId)>
					
				<!--- See if the user has confirmed a prior subscription (there are subscriptions to the blog as well as individual posts) --->
				<cfset hasSubscriberBeenVerified = application.blog.comments.hasSubscriberBeenVerified(arguments.commenterEmail)>
					
				<cfif not hasSubscriberBeenVerified>
					
					<!--- ************* Render email to new subscriber asking them to double opt in ************* --->
					<cfset email = arguments.commenterEmail>
					<cfset emailTitle = application.BlogDbObj.getBlogTitle() & " subscription confirmation">
					<cfset emailTitleLink = application.baseUrl & '?confirmSubscription=true&token=' & subscribeToPostAndReturnToken>
					<cfset emailDesc = "Please confirm your subscription to " & application.BlogDbObj.getBlogTitle()>
					<cfset emailBody = "Please click on the 'Confirm Subscription' button below to confirm your subscription.">
					<cfset callToActionText = "Confirm Subscription">
					<cfset callToActionLink = emailTitleLink>
				
					<!--- Render the email --->
					<cfinvoke component="#RendererObj#" method="renderEmail" returnvariable="emailBody">
						<cfinvokeargument name="email" value="#email#">
						<cfinvokeargument name="emailTitle" value="#emailTitle#">
						<cfinvokeargument name="emailTitleLink" value="#emailTitleLink#">
						<cfinvokeargument name="emailDesc" value="#emailDesc#">
						<cfinvokeargument name="emailBody" value="#emailBody#">
						<cfinvokeargument name="callToActionText" value="#callToActionText#">
						<cfinvokeargument name="callToActionLink" value="#callToActionLink#">
					</cfinvoke>

					<!--- Email the subscriber asking them to confirm ---> 
					<cfset UtilsObj.mail(
						to=#email#,
						subject="Subscription Confirmation",
						body=emailBody)>
						
					<!--- Send a response back to the client to determine the messages shown in the popup --->
					<cfset response[ "confirmationEmailSent" ] = true />
						
				<cfelse><!---<cfif not hasSubscriberBeenVerified>--->
					<!--- Send a response back to the client to determine the messages shown in the popup --->
					<cfset response[ "alreadySubscribed" ] = true />
				</cfif><!---<cfif not hasSubscriberBeenVerified>--->
					
			<!--- The user is adding a comment. --->
			<cfelseif arguments.uiInterface eq 'addComment'><!---<cfif arguments.uiInterface eq 'contact'>--->
				<!--- Trusted commenters (2026-11-07): a member on the Trusted Commenters list (window 125) who is signed in as that
				member gets their comment approved straight away. It is the member sign-in that counts, never the email typed in the
				form (anyone can type an address), and the comment is saved under the account's own email. --->
				<cfset trustedMember = {}>
				<cfif not application.Udf.isLoggedIn() and structKeyExists(application, "members")>
					<cftry>
						<cfset trustedMember = application.members.getTrustedCommenter()>
						<cfcatch type="any"><cfset trustedMember = {}></cfcatch>
					</cftry>
				</cfif>
				<cfset isTrustedComment = not structIsEmpty(trustedMember)>
				<cfif isTrustedComment>
					<cfset arguments.commenterEmail = trustedMember.email>
					<cfset commenterEmail = trustedMember.email>
				</cfif>
				<cfset response[ "autoApproved" ] = isTrustedComment />
				<cftry>
					<cfinvoke component="#application.blog.comments#" method="addComment" returnVariable="commentId">
						<cfinvokeargument name="postId" value="#arguments.postId#">
						<cfinvokeargument name="name" value="#left(arguments.commenterName, 255)#">
						<cfinvokeargument name="email" value="#left(arguments.commenterEmail,150)#">
						<cfinvokeargument name="website" value="#left(arguments.commenterWebSite, 255)#">
						<cfinvokeargument name="comments" value="#arguments.comments#">
						<cfinvokeargument name="subscribe" value="#arguments.subscribe#">
						<cfif application.Udf.isLoggedIn() or isTrustedComment>
							<cfinvokeargument name="overrideModeration" value="true">
						</cfif>
						<cfinvokeargument name="parentCommentId" value="#val(arguments.parentCommentId)#">
					</cfinvoke>	
					<!--- Nothing saved (2026-10-31): addComment returns 0 for a post that can't take comments (removed, or not out yet),
					and the page used to say the comment was posted. --->
					<cfif not val(commentId)>
						<cfset response[ "success" ] = false />
						<cfset response[ "dbSuccess" ] = false />
						<cfset response[ "dbErrorMessage" ] = "This post isn't taking comments." />
						<cfset response[ "errorMessage" ] = "This post isn't taking comments." />
						<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
					</cfif>
					<!--- A member signed in with their own email: the comment shows their picture (2026-11-15). Members.cfc checks both. --->
					<cfif structKeyExists(application, "members")>
						<cfset application.members.linkComment(commentId, left(arguments.commenterEmail, 150))>
					</cfif>
					<!--- A reply that is approved straight away tells the person it answers (2026-10-22); a waiting one does when it's approved. --->
					<cfif val(arguments.parentCommentId) gt 0>
						<cftry><cfset application.blog.comments.sendCommentReplyEmail(commentId)><cfcatch type="any"></cfcatch></cftry>
					</cfif>
					<!--- Member notifications (2026-11-16): the person it replies to and the members following the post, if it is on the page now. --->
					<cfset application.blog.comments.tellMembersAboutComment(val(commentId))>
							
					<!--- ******** Render email to blog owner and potentially to the post subscribers informing them of a new comment ******** --->

					<!--- Create the main email content --->
					<cfsavecontent variable="contentBody">
					<cfoutput>
						<table cellpadding="5" cellspacing="5" border="0" align="left">
							<tr>
								<td>
									<div id="avatar" style="text-align: center;margin:30px 0 0 0; padding:20px 0 20px 0; width: 100%; height: 100%;">
										<!--- The picture shown next to the comment on the site: a signed-in member's own, else their Gravatar (2026-11-15). --->
										<img src="#encodeForHtmlAttribute(structKeyExists(application, 'members') ? application.members.getCommentEmailPicture(commentId, commenterEmail) : application.Udf.gravatarUrl(commenterEmail))#" id="avatar_image" border="0" title="#encodeForHtmlAttribute(arguments.commenterName)#" alt="" align="left" style="width:80px; height:80px; object-fit: cover; padding:5px; background:white; border:1px solid ##e4e8af; border-radius: 50%; -moz-border-radius: 50%; -webkit-border-radius: 50%;" />
										<cfif len(arguments.commenterWebSite)><a href="#arguments.commenterWebSite#"></cfif>#arguments.commenterName#<cfif len(arguments.commenterWebSite)></a></cfif>
									</div>
								</td>
							</tr>
							<tr>
								<td colspan="2">
									#application.Udf.formatComment(encodeForHTML(arguments.comments))#
								</td>
							</tr>
						</table>
					</cfoutput>
					</cfsavecontent>
							
					<!--- Now that we have the content body, pass it to the render component and render the rest of the email --->
					<cfinvoke component="#RendererObj#" method="renderEmail" returnvariable="emailBody">
						<cfinvokeargument name="email" value="#application.BlogDbObj.getBlogEmail()#">
						<cfinvokeargument name="emailTitle" value="Comment added to #arguments.postTitle#">
						<cfinvokeargument name="emailTitleLink" value="#application.blog.makeLink(arguments.postId)###c#commentId#">
						<cfinvokeargument name="emailDesc" value="#arguments.commenterName# added a comment#isTrustedComment ? ' (a trusted commenter: it is already showing)' : ''#">
						<cfinvokeargument name="emailBody" value="#contentBody#">
						<cfif application.commentModeration and not isTrustedComment>
							<cfinvokeargument name="callToActionText" value="Approve Comment">
							<!--- The full address (2026-10-22): baseUrl is only the path (eg. /blog), which an email can't open. --->
							<cfinvokeargument name="callToActionLink" value="#application.blogHostUrl#/admin/">
						</cfif>
					</cfinvoke>
							
					<!--- Email the owner of the blog - not about a comment they wrote themselves while signed in (2026-10-22): it is already
					approved, and the email's Approve Comment button made it look as if it wasn't. --->
					<cfif not application.Udf.isLoggedIn()>
					<cfset UtilsObj.mail(
						to=#application.BlogDbObj.getBlogEmail()#,
						subject="New comment made by #arguments.commenterName#",
						body=emailBody)>
					</cfif>
						
					<!--- Send a response back to the client to determine the messages shown in the popup (only when the email went out). --->
					<cfset response[ "adminEmailedNewComment" ] = not application.Udf.isLoggedIn() />
						
					<!--- ************* Render email to all post subscribers informing them of the new comment ************* --->
					<!--- Note: if one of the admins is creating the comment it does not need to be approved. --->
					<cfif not application.BlogOptionDbObj.getBlogModerated() or application.Udf.isLoggedIn() or isTrustedComment>
						
						<!--- Get all post subscribers --->
						<cfset postSubscribers = application.blog.comments.getSubscriber(postId=arguments.postId, verifiedOnly=true)>
							
						<cfif arrayLen(postSubscribers)>
							
							<!--- Loop through the subscribers --->
							<cfloop from="1" to="#arrayLen(postSubscribers)#" index="i">
								<cfset thisSubscriberEmail = postSubscribers[i]["SubscriberEmail"]>
									
								<!--- Craft the email. We have already created the email content above. --->
								<cfinvoke component="#RendererObj#" method="renderEmail" returnvariable="emailBody">
									<cfinvokeargument name="email" value="#thisSubscriberEmail#">
									<cfinvokeargument name="emailTitle" value="Comment added to #arguments.postTitle#">
									<cfinvokeargument name="emailTitleLink" value="#application.blog.makeLink(arguments.postId)###c#commentId#">
									<cfinvokeargument name="emailDesc" value="#arguments.commenterName# added a comment">
									<cfinvokeargument name="emailBody" value="#contentBody#">
									<cfinvokeargument name="callToActionText" value="View on web">
									<cfinvokeargument name="callToActionLink" value="#application.blog.makeLink(arguments.postId)###c#commentId#">
								</cfinvoke>
							
								<!--- Email the post subscriber. --->
								<cfset UtilsObj.mail(
									to=#thisSubscriberEmail#,
									subject="New comment made by #arguments.commenterName#",
									body=emailBody)>

							</cfloop><!---<cfloop from="1" to="#arrayLen(postSubscribers)#" index="i">--->
					
							<!--- Send a response back to the client to determine the messages shown in the popup --->
							<cfset response[ "newCommentEmailSentToPostSubscribers" ] = true />
										
						</cfif><!---<cfif arrayLen(postSubscribers)>--->
						
					</cfif><!---<cfif not application.BlogOptionDbObj.getBlogModerated() or application.Udf.isLoggedIn()>--->

					<cfcatch>
						<cfset valid = false>
						<cfif cfcatch.message eq "Comment blocked for spam.">
							<cfset response[ "errorMessage" ] = "Your comment has been flagged as spam." />
						<cfelse>
							<cfset response[ "errorMessage" ] = cfcatch.message & ',' & cfcatch.detail />		
						</cfif>
					</cfcatch>

				</cftry>
			</cfif><!---<cfif arguments.uiInterface eq 'contact'>--->	

		</cfif><!---<cfif valid>--->
			
		<cfif application.serverProduct eq 'Lucee'>
			<!--- Do not serialize the response --->
			<cfreturn response>
		<cfelse>
			<!--- Serialize the response --->
			<cfset serializedResponse = serializeJSON( response ) />
			<!--- Send the response back to the client. --->
			<cfreturn serializedResponse>
		</cfif>
		
	</cffunction>
							
	<cffunction name="confirmSubscription" returnFormat="json" output="false" access="remote" 
			hint="Confirms a user subscription to the blog. This is used on the admin interfaces.">
		<cfargument name="email" required="true" default="" hint="Pass in the subscribers email address." />
		<cfargument name="token" required="true" default="" hint="Pass in the user token." />
		
		<!--- Preset the message var --->
		<cfset message = "">
		
		<!--- Set the default response object. --->
		<cfset response = {} />
		<cfset response[ "message" ] = "" />
			
		<!--- The csrftoken logic will not work here as the user is not always logged in. --->
			
		<!--- Confirm the subscription --->
		<cfif len(arguments.email) and len(arguments.token)>
			<cfinvoke component="#application.blog.comments#" method="confirmSubscription" returnVariable="confirmSubscription">
				<cfinvokeargument name="email" value="#arguments.email#">
				<cfinvokeargument name="token" value="#arguments.token#">
			</cfinvoke>
			<cfif confirmSubscription>
				<cfset message = " Thank-you for your confirmation.">
			</cfif>
		</cfif>
			
		<!--- Prepare the response object. --->
		<cfset response[ "message" ] = message />
					
		<cfif application.serverProduct eq 'Lucee'>
			<!--- Do not serialize the response --->
			<cfreturn response>
		<cfelse>
			<!--- Serialize the response --->
			<cfset serializedResponse = serializeJSON( response ) />
			<!--- Send the response back to the client. --->
			<cfreturn serializedResponse>
		</cfif>

	</cffunction>
					
	<cffunction name="confirmSubscriptionViaToken" returnFormat="json" output="false" access="remote" 
			hint="Confirms a user subscription to the blog. The confirm subscription email is sent out with just the token and an Ajax request is made to confirm the users subscription once the user clicks on the call to action link.">
		<cfargument name="token" required="true" default="" hint="Pass in the subscription token." />
		
		<!--- Preset the message var --->
		<cfset message = "">
		
		<!--- Set the default response object. --->
		<cfset response = {} />
		<cfset response[ "message" ] = "" />
			
		<!--- The csrftoken logic will not work here as the user is not always logged in. --->
			
		<!--- Confirm the subscription --->
		<cfif len(arguments.token)>
			<cfinvoke component="#application.blog.comments#" method="confirmSubscriptionViaToken" returnVariable="confirmSubscription">
				<cfinvokeargument name="token" value="#arguments.token#">
			</cfinvoke>
			<cfif confirmSubscription>
				<cfset message = " Thank-you for your confirmation">
			<cfelse>
				<cfset message = "Subscription record does not exist">
			</cfif>
		<cfelse>
			<cfset message = "Invalid token">
		</cfif>
			
		<!--- Prepare the response object. --->
		<cfset response[ "message" ] = message />
		<!--- Return it --->
		<cfif application.serverProduct eq 'Lucee'>
			<!--- Do not serialize the response --->
			<cfreturn response>
		<cfelse>
			<!--- Serialize the response --->
			<cfset serializedResponse = serializeJSON( response ) />
			<!--- Send the response back to the client. --->
			<cfreturn serializedResponse>
		</cfif>

	</cffunction>
								
	<cffunction name="unSubscribe" returnFormat="json" output="false" access="remote" 
			hint="Unsubscribes a user to the blog.">
		<cfargument name="email" required="true" default="" hint="Pass in the subscribers email address." />
		<cfargument name="token" required="true" default="" hint="Pass in the user token." />
		<cfargument name="postId" required="false" default="" hint="Pass in the postId if unsubscribing to a post." />
		
		<!--- Preset the message var --->
		<cfset message = "">
		
		<!--- Set the default response object. --->
		<cfset response = {} />
		<cfset response[ "message" ] = "" />
			
		<!--- The csrftoken logic will not work here as the user is not always logged in. --->
		
		<!--- Unsubscribe from a post.--->
		<cfif len(arguments.postId)>
			<cfinvoke component="#application.blog.comments#" method="unSubscribeFromPost" returnVariable="unSubscribeFromPost">
				<cfinvokeargument name="postId" value="#arguments.postId#">
				<cfinvokeargument name="email" value="#arguments.email#">
			</cfinvoke>
			<cfset message = "You are now usubscribed from this post.">
		</cfif>
			
		<!--- Unsubscribe from the blog --->
		<cfif len(arguments.email) and len(arguments.token)>
			<cfinvoke component="#application.blog.comments#" method="removeSubscriber" returnVariable="unsubscribeBlog">
				<cfinvokeargument name="email" value="#arguments.email#">
				<cfinvokeargument name="token" value="#arguments.token#">
			</cfinvoke>
			<cfif unsubscribeBlog>
				<cfset message = " You are now usubscribed.">
			</cfif>
		</cfif>
			
		<!--- Prepare the response object. --->
		<cfset response[ "message" ] = message />
		<!--- Return it --->
		<cfif application.serverProduct eq 'Lucee'>
			<!--- Do not serialize the response --->
			<cfreturn response>
		<cfelse>
			<!--- Serialize the response --->
			<cfset serializedResponse = serializeJSON( response ) />
			<!--- Send the response back to the client. --->
			<cfreturn serializedResponse>
		</cfif>

	</cffunction>
				
	<!---****************************************************************************************************
		Reactions
	******************************************************************************************************--->
				
	<!--- Reaction grid functions --->
				
	<cffunction name="getReactionsForGrid" access="remote" returnformat="json" output="false" 
		hint="Returns a json array to populate the recent comments grid.">
		<cfargument name="csrfToken" default="" required="true">
		<cfargument name="gridType" required="yes" default="kendo" hint="Either kendo or jsGrid">			
			
		<!--- Arguments that may be supplied by the client jsGrid when filters are in place. These arguments are passed through the URL. --->
		<cfargument name="anonymousUserId" required="no" default="">
		<cfargument name="title" required="no" default="">
		<cfargument name="httpUserAgent" required="no" default="">
		<cfargument name="ipAddressId" required="no" default="">
		<cfargument name="ipAddress" required="no" default="">
		<cfargument name="helpful" required="no" default="">
		<cfargument name="unhelpful" required="no" default="">
		<cfargument name="date" required="no" default="">
			
		<!--- Verify the token --->
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<!--- Set the response --->
			<cfset response = false>
			<!--- Return it --->
			<cfif application.serverProduct eq 'Lucee'>
				<!--- Do not serialize the response --->
				<cfreturn response>
			<cfelse>
				<!--- Serialize the response --->
				<cfset serializedResponse = serializeJSON( response ) />
				<!--- Send the response back to the client. --->
				<cfreturn serializedResponse>
			</cfif>	
			<!--- Abort the process if the token is not validated. --->
			<cfabort>
		</cfif>
			
		<!--- Secure this function. This will set a 403 status code and abort the page if the user is not logged in --->
		<cfset secureFunction('AssetEditor,EditComment,EditPost,ReleasePost')>
			
		<cfinvoke component="#application.blog.comments#" method="getReactions" returnvariable="Data">
			<!--- Note: the following options are used on the open source jsGrid. The Kendo commercial grid has client side filtering and these are not used. --->
			<cfif arguments.anonymousUserId neq ''>
				<cfinvokeargument name="anonymousUserId" value="#arguments.anonymousUserId#"/>
			</cfif>
			<cfif arguments.title neq ''>
				<cfinvokeargument name="postTitle" value="#arguments.title#"/>
			</cfif>
			<cfif arguments.httpUserAgent neq ''>
				<cfinvokeargument name="httpUserAgent" value="#arguments.httpUserAgent#"/>
			</cfif>
			<cfif arguments.ipAddressId neq ''>
				<cfinvokeargument name="ipAddressId" value="#arguments.ipAddressId#"/>
			</cfif>
			<cfif arguments.ipAddress neq ''>
				<cfinvokeargument name="ipAddress" value="#arguments.ipAddress#"/>
			</cfif>
			<cfif arguments.helpful neq ''>
				<cfinvokeargument name="helpful" value="#arguments.helpful#"/>
			</cfif>
			<cfif arguments.unhelpful neq ''>
				<cfinvokeargument name="unhelpful" value="#arguments.unhelpful#"/>
			</cfif>
		</cfinvoke>
		
		<!--- Return the data as a json object. --->
		<cfinvoke component="#jsonArray#" method="convertHqlQuery2JsonStruct" returnvariable="jsonString">
			<cfinvokeargument name="hqlQueryObj" value="#Data#">
			<cfinvokeargument name="includeTotal" value="false">
			<!--- When we use server side paging, we need to override the total and specify a new total which is the sum of the entire query. --->
			<cfinvokeargument name="overRideTotal" value="false">
			<cfinvokeargument name="newTotal" value="">
			<!--- The Kendo grid is not using the data handle, the jsGrid does. --->
			<cfif gridType eq 'jsGrid'>
				<!--- The includeDataHandle is used when the format is json (or jsonp), however, the data handle is not included when you want to make a javascript object embedded in the page. ---> 
				<cfinvokeargument name="includeDataHandle" value="true">
				<!--- If the data handle is not used, this can be left blank. If you are going to use a service on the cfc, typically, the value would be 'data'. --->
				<cfinvokeargument name="dataHandleName" value="data">
			<cfelse>
				<cfinvokeargument name="includeDataHandle" value="false">
				<cfinvokeargument name="dataHandleName" value="">
			</cfif>
			<!--- Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee. --->
			<cfif application.serverProduct eq 'Lucee'>
				<cfinvokeargument name="serializeData" value="false">	
			</cfif>
		</cfinvoke>
		
		<!--- Return the json string. --->
		<cfreturn jsonString>
    
	</cffunction>
					
	<cffunction name="deleteReactionViaJsGrid" access="remote" returnformat="json" output="false" 
			hint="Deletes a reaction via the jsGrid.">
		<cfargument name="csrfToken" required="yes" default="" hint="Pass in the csrfToken">
		<cfargument name="postRatingId" hint="Pass in the Post Rating Id" required="yes">
			
		<!--- Verify the csrftoken. --->
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<!--- Set the response --->
			<cfset response = "Invalid token">
			<!--- Return it --->
			<cfif application.serverProduct eq 'Lucee'>
				<!--- Do not serialize the response --->
				<cfreturn response>
			<cfelse>
				<!--- Serialize the response --->
				<cfset serializedResponse = serializeJSON( response ) />
				<!--- Send the response back to the client. --->
				<cfreturn serializedResponse>
			</cfif>	
			<!--- Abort further processing --->
			<cfabort>
		</cfif>
			
		<!--- Secure this function. This will abort the page and set a 403 status code if the user is not logged in --->
		<cfset secureFunction('EditComment,EditPost,ReleasePost')>
			
		<cftransaction>

			<!--- Update the database. --->
			<!--- Load the post rating entity. --->
			<cfset PostRatingDbObj = entityLoad("PostRating", { PostRatingId = arguments.postRatingId }, "true" )>
			<!--- Remove the postRef so that we don't get a constraint errors --->
			<cfset PostRatingDbObj.setPostRef(javaCast("null",""))>
			<!--- And the anonymous user ref --->
			<cfset PostRatingDbObj.setAnonymousUserRef(javaCast("null",""))>
			<!--- Delete it --->
			<cfset EntityDelete(PostRatingDbObj)>

		</cftransaction>

		<!--- Set the response --->
		<cfset response = arguments.postRatingId>
		<!--- Return it --->
		<cfif application.serverProduct eq 'Lucee'>
			<!--- Do not serialize the response --->
			<cfreturn response>
		<cfelse>
			<!--- Serialize the response --->
			<cfset serializedResponse = serializeJSON( response ) />
			<!--- Send the response back to the client. --->
			<cfreturn serializedResponse>
		</cfif>	
	</cffunction>
					
	<cffunction name="getReactionVisitorId" access="private" returnType="string" output="false"
			hint="Returns the anonymous user id of the current visitor, or an empty string if the visitor is not known. The visitor is identified by the gauid cookie that the visitor tracking sets. The id must come from the cookie and not from the page: the post html is cached and shared by all visitors, so anything that is embedded in it belongs to whoever viewed the post first.">

		<cfif structKeyExists(cookie, "gauid") and isNumeric(cookie.gauid) and not isNull(entityLoadByPK("AnonymousUser", cookie.gauid))>
			<cfreturn int(cookie.gauid)>
		</cfif>

		<cfreturn "">
	</cffunction>

	<cffunction name="getPostReactionState" access="remote" returnformat="json" output="false"
			hint="Returns the total likes and dislikes of a post and how the current visitor voted. This is requested by the post page after it loads, as the post html is cached and can't contain anything that is specific to the visitor.">
		<!--- Not required (2026-11-19): a bot calling this with no post got an error each time (33 on GA in a day); now it gets zeros. --->
		<cfargument name="postId" required="false" default="">

		<cfset var response = { "likes": 0, "dislikes": 0, "myVote": "" }>
		<cfset var visitorId = "">
		<cfset var myVotes = "">

		<cfif isNumeric(arguments.postId)>
			<cfset response["likes"] = application.blog.comments.getPostLikeCount(arguments.postId)>
			<cfset response["dislikes"] = application.blog.comments.getPostDislikeCount(arguments.postId)>
			<!--- How did this visitor vote? myVotes returns a list separated by an underscore (likes_dislikes) --->
			<cfset visitorId = getReactionVisitorId()>
			<cfif len(visitorId)>
				<cfset myVotes = application.blog.comments.myVotes(arguments.postId, visitorId)>
				<cfif listGetAt(myVotes, 1, "_") gt 0>
					<cfset response["myVote"] = "like">
				<cfelseif listGetAt(myVotes, 2, "_") gt 0>
					<cfset response["myVote"] = "dislike">
				</cfif>
			</cfif>
		</cfif>

		<cfif application.serverProduct eq 'Lucee'>
			<!--- Do not serialize the response --->
			<cfreturn response>
		<cfelse>
			<!--- Serialize the response and send it back to the client. --->
			<cfreturn serializeJSON( response )>
		</cfif>

	</cffunction>

	<cffunction name="saveReaction" access="remote" returnformat="json" output="false"
			hint="Saves a user reaction (like/dislike). The visitor is identified by the gauid cookie and not by the anonymousUserId argument, which is only accepted for the pages that were cached before this change (the post html is cached, and the id in it belongs to whoever viewed the post first).">
		<!--- Not required (2026-11-19), as getPostReactionState: a call with no post saves nothing. --->
		<cfargument name="postId" required="false" default="">
		<cfargument name="anonymousUserId" required="false" default="" hint="Ignored. The visitor comes from the gauid cookie.">
		<cfargument name="selectedId" default="" />

		<cfset var success = 0>
		<cfset var visitorId = getReactionVisitorId()>

		<!--- Set the default response object. --->
		<cfset response = {} />

		<!--- Save the vote if we know who is voting. --->
		<cfif len(visitorId) and isNumeric(arguments.postId) and listFindNoCase("like,dislike", arguments.selectedId)>
			<cfinvoke component="#application.blog.comments#" method="saveReaction" returnvariable="success">
				<cfinvokeargument name="postId" value="#arguments.postId#">
				<cfinvokeargument name="anonymousUserId" value="#visitorId#">
				<cfinvokeargument name="selectedId" value="#arguments.selectedId#">
			</cfinvoke>
		</cfif>
			
		<!--- Create a JSON response to send back to the client --->
		<cfif success eq 1>
			<!--- Note: using cfset response["data"] = x will create a handle. We don't want this here --->
			<cfif arguments.selectedId eq 'like'>
				<cfset response = [{ "like": 1, "dislike": 0 }]>
			<cfelse>
				<cfset response = [{ "like": 0, "dislike": 1 }]>
			</cfif>
		<cfelse>
			<cfset response = [{ "like": 0, "dislike": 0 }]>
		</cfif>
				
		<!--- Return it --->
		<cfif application.serverProduct eq 'Lucee'>
			<!--- Do not serialize the response --->
			<cfreturn response>
		<cfelse>
			<!--- Serialize the response --->
			<cfset serializedResponse = serializeJSON( response ) />
			<!--- Send the response back to the client. --->
			<cfreturn serializedResponse>
		</cfif>	
				
	</cffunction>
			
	<!--- Comment reactions (2026-11-16, owner): thumbs up and down on comments. See models/CommentReactions.cfc. --->
	<cffunction name="getCommentReactions" access="remote" returnformat="json" output="false"
			hint="Every comment of a post that has reactions: { commentId: { up, down, mine } }. Asked once per post after the page loads (the comment html is cached).">
		<cfargument name="postId" required="false" default="0">
		<cfset var response = {}>
		<cftry>
			<cfif isNumeric(arguments.postId)>
				<cfset response = createObject("component", application.modelsComponentPath & ".CommentReactions").init().getForPost(val(arguments.postId), getReactionVisitorId())>
			</cfif>
			<cfcatch type="any"><cfset response = {}></cfcatch>
		</cftry>
		<cfheader name="Cache-Control" value="no-store">
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="saveCommentReaction" access="remote" returnformat="json" output="false"
			hint="A visitor's thumbs up (vote=1) or down (vote=-1) on a comment; the same again takes it back. POST only; the visitor comes from the gauid cookie. { success, up, down, mine }.">
		<cfargument name="commentId" required="false" default="0">
		<cfargument name="vote" required="false" default="0">
		<cfset var response = { "success": false, "up": 0, "down": 0, "mine": 0 }>
		<cfset var visitorId = getReactionVisitorId()>
		<cftry>
			<cfif cgi.request_method eq "POST" and len(visitorId) and isNumeric(arguments.commentId) and listFind("1,-1", arguments.vote)>
				<cfset response = createObject("component", application.modelsComponentPath & ".CommentReactions").init().vote(val(arguments.commentId), val(visitorId), val(arguments.vote))>
			</cfif>
			<cfcatch type="any"></cfcatch>
		</cftry>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<!---****************************************************************************************************
		Subscriber Grid
	******************************************************************************************************--->
			
	<cffunction name="getSubscribersForGrid" access="remote" returnformat="json" output="false" 
			hint="Returns a json array to populate the subscribers grid.">
		<cfargument name="csrfToken" default="" required="true">
		<cfargument name="gridType" required="false" default="kendo" />
		<cfargument name="ipAddressId" required="false" default="" />
		<cfargument name="subscriberName" required="false" default="" />
		<cfargument name="subscriberEmail" required="false" default="" />
		<cfargument name="subscriberToken"  required="false" default="" />
		<cfargument name="subscribeAll" required="false" default="true" />
		<cfargument name="verifiedOnly" required="false" default="" />
		<!--- This is a duplicate of verified only and used by the grid which requires the actual db column name --->
		<cfargument name="subscriberVerified" required="false" default="" />
		<!--- Unused argument needed after CF update in June of 2025 --->
		<cfargument name="date" required="false" default="" />
			
		<!--- If the SubscriberVerified column is filled out, change the value of the verifiedOnly local variable --->
		<cfif len(arguments.subscriberVerified)>
			<cfset arguments.verifiedOnly = arguments.subscriberVerified>
		</cfif>
		
		<!--- Verify the token --->
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfif application.serverProduct eq 'Lucee'>
				<!--- Do not serialize the response --->
				<cfreturn false>
			<cfelse>
				<!--- Serialize the response --->
				<cfset serializedResponse = serializeJSON( false ) />
				<!--- Send the response back to the client. --->
				<cfreturn serializedResponse>
			</cfif>
			<!--- Abort the process if the token is not validated. --->
			<cfabort>
		</cfif>
			
		<!--- Secure this function. This will abort the page and set a 403 status code if the user is not logged in --->
		<cfset secureFunction('EditSubscriber')>
			
		<!--- Get the categories, don't  use the cached values. --->
		<cfinvoke component="#application.blog.comments#" method="getSubscriber" returnvariable="Data">
			<cfinvokeargument name="ipAddressId" value="#arguments.ipAddressId#">
			<cfinvokeargument name="subscriberName" value="#arguments.subscriberName#">
			<cfinvokeargument name="subscriberEmail" value="#arguments.SubscriberEmail#">
			<cfinvokeargument name="subscriberToken" value="#arguments.subscriberToken#">
			<cfinvokeargument name="verifiedOnly" value="#arguments.verifiedOnly#">
			<cfinvokeargument name="subscribeAll" value="#arguments.subscribeAll#">
		</cfinvoke>
		
		<!--- Return the data as a json object. --->
		<!--- Return the data as a json object. --->
		<cfinvoke component="#jsonArray#" method="convertHqlQuery2JsonStruct" returnvariable="jsonString">
			<cfinvokeargument name="hqlQueryObj" value="#Data#">
			<cfinvokeargument name="includeTotal" value="false">
			<!--- When we use server side paging, we need to override the total and specify a new total which is the sum of the entire query. --->
			<cfinvokeargument name="overRideTotal" value="false">
			<cfinvokeargument name="newTotal" value="">
			<!--- The Kendo grid is not using the data handle, the jsGrid does. --->
			<cfif gridType eq 'jsGrid'>
				<!--- The includeDataHandle is used when the format is json (or jsonp), however, the data handle is not included when you want to make a javascript object embedded in the page. ---> 
				<cfinvokeargument name="includeDataHandle" value="true">
				<!--- If the data handle is not used, this can be left blank. If you are going to use a service on the cfc, typically, the value would be 'data'. --->
				<cfinvokeargument name="dataHandleName" value="data">
			<cfelse>
				<cfinvokeargument name="includeDataHandle" value="false">
				<cfinvokeargument name="dataHandleName" value="">
			</cfif>
			<!--- Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee. --->
			<cfif application.serverProduct eq 'Lucee'>
				<cfinvokeargument name="serializeData" value="false">	
			</cfif>
		</cfinvoke>
		
		<!--- Return the json string. --->
		<cfreturn jsonString>
    
	</cffunction>
				
	<cffunction name="updateSubscriberViaJsGrid" access="remote" returnformat="json" output="false" 
			hint="Updates the subscriber via the jsGrid.">
		<cfargument name="csrfToken" required="yes" default="" hint="Pass in the csrfToken">
		<cfargument name="subscriberId" type="numeric" required="no">
		<cfargument name="subscriberEmail" type="string" required="no">
		<cfargument name="subscriberToken" type="string" required="no">
		<cfargument name="subscriberVerified" type="boolean" required="no">
		<cfargument name="subscribeAll" type="boolean" required="no">
			
		<cfparam name="error" type="boolean" default="false">
		<cfparam name="errorMessage" type="string" default="">
			
		<!--- See if the subscriber email and token exists before proceeding. --->
		<cfinvoke component="#application.blog.comments#" method="getSubscriber" returnvariable="getSubscriberEmail">
			<cfinvokeargument name="subscriberEmail" value="#arguments.subscriberEmail#">
		</cfinvoke>
		<cfinvoke component="#application.blog.comments#" method="getSubscriber" returnvariable="getSubscriberToken">
			<cfinvokeargument name="subscriberToken" value="#arguments.subscriberToken#">
		</cfinvoke>
			
		<!--- Validate the data --->
		<!--- Verify the csrftoken. --->
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset error = true>
			<cfset errorMessage = errorMessage & "<li>Invalid token</li>">
		</cfif>
		<cfif arrayLen(getSubscriberToken) and getSubscriberToken[1]["SubscriberToken"] neq arguments.subscriberToken>
			<cfset error = true>
			<cfset errorMessage = errorMessage & "<li>Subscriber token does not match</li>">
		</cfif>
			
		<cfif not error>
			
			<!--- Secure this function. This will abort the page and set a 403 status code if the user is not logged in --->
			<cfset secureFunction('EditSubscriber')>

			<cftransaction>

				<!--- Update the database. --->
				<!--- Load the entity. --->
				<cfset SubscriberDbObj = entityLoad("Subscriber", { SubscriberId = arguments.subscriberId }, "true" )>
				<!--- Set the values --->
				<cfset SubscriberDbObj.setSubscriberEmail( arguments.subscriberEmail )>
				<cfset SubscriberDbObj.setSubscriberToken( arguments.subscriberToken )>
				<cfset SubscriberDbObj.setSubscriberVerified( arguments.subscriberVerified )>
				<!--- Save it --->
				<cfset EntitySave(SubscriberDbObj)>

			</cftransaction>

			<!---For the jsGrid, we need to return: updatedItem: 1 (ie the primary key)--->
			<cfset response[ "success" ] = true />
			<cfset response[ "subscriberId" ] = arguments.subscriberId />
		
		<cfelse><!---<cfif application.Udf.isLoggedIn()>--->
			<cfset response[ "success" ] = false />
			<cfset response[ "errorMessage" ] = errorMessage />
		</cfif>
		
		<!--- Return it --->
		<cfif application.serverProduct eq 'Lucee'>
			<!--- Do not serialize the response --->
			<cfreturn response>
		<cfelse>
			<!--- Serialize the response --->
			<cfset serializedResponse = serializeJSON( response ) />
			<!--- Send the response back to the client. --->
			<cfreturn serializedResponse>
		</cfif>	
		
	</cffunction>
				
	<cffunction name="deleteSubscriberViaKendoGrid" access="remote" returnformat="json" output="false" 
			hint="Deletes subscribers from the Kendo grid, one row at a time through deleteSubscriberViaJsGrid.">
		<cfargument name="csrfToken" required="yes" default="" hint="Pass in the csrfToken">
		<!--- Note: when using the Kendo grid, the incoming string arguments will be like so:
		models: [{"Hide":false,"PostUuid":"23B17AD3-B14A-1408-C282B3B6C49B0AC0","Comment":"test 3","UserName":null,"Approved":true,"Promote":false,"Subscribe":false,"Remove":false,"CommenterWebsite":"http://www.gregoryalexander.com","PostTitle":"test","PostId":13,"DatePosted":"August, 25 2020 23:44:00","Spam":false,"CommentId":32,"CommentUuid":"9F051589-CF87-E1AF-D2505B6B468293C4","CommenterFullName":"Gregory Alexander","CommenterEmail":"gregoryalexander77@gmail.com","Moderated":false,"PostAlias":"test"}]  --->
		<cfargument name="models" type="string" required="yes" default="" hint="This argument is bound to the model of the kendo grid. The models is a json string that is sent to this function via ajax whenever a change has been made to the grid. Query kendo grid model or look at the comments in this function for clarification.">
			
		<!--- Verify the csrftoken. --->
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'>
				<!--- Do not serialize the response --->
				<cfreturn response>
			<cfelse>
				<!--- Serialize the response --->
				<cfset serializedResponse = serializeJSON( response ) />
				<!--- Send the response back to the client. --->
				<cfreturn serializedResponse>
			</cfif>	
			<!--- Abort further processing --->
			<cfabort>
		</cfif>
			
		<!--- Secure this function. This will abort the page and set a 403 status code if the user is not logged in --->
		<cfset secureFunction('EditSubscriber')>

		<!--- Remove the models in the string ---> 
		<cfset thisStr = replaceNoCase(models, 'models=', '', 'one')>
		<!--- Decode the string and make it into an array --->
		<cfset thisStr = urlDecode(thisStr)>
		<!--- Use the deserialize function to get at the underlying data. --->
		<cfset thisStruct = deserializeJson(thisStr, false)>

		<!--- 2026-10-24: this used to be a copy of the comments grid's version (it loaded a Comment by CommentId, or flagged a
		column nothing reads), so deleting a subscriber from the Kendo grid never worked. Each row now goes through deleteSubscriberViaJsGrid,
		which the jsGrid has always used. --->
		<cfloop array="#thisStruct#" index="i">
			<cfif structKeyExists(i, "SubscriberId") and isNumeric(i["SubscriberId"])>
				<cfset deleteSubscriberViaJsGrid(csrfToken=arguments.csrfToken, subscriberId=i["SubscriberId"])>
			</cfif>
		</cfloop>
								
    	<cfset jsonString = []><!--- '{"data":null}', --->
    	
		<cfreturn jsonString>
	</cffunction>
				
	<cffunction name="deleteSubscriberViaJsGrid" access="remote" returnformat="json" output="false" 
			hint="Deletes a subscriber via the jsGrid.">
		<cfargument name="csrfToken" required="yes" default="" hint="Pass in the csrfToken">
		<cfargument name="subscriberId" hint="Pass in the subscriberId" required="yes">
			
		<!--- Verify the csrftoken. --->
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			
			<!--- Set the response --->
			<cfset response = "Invalid token">
			<!--- Return it --->
			<cfif application.serverProduct eq 'Lucee'>
				<!--- Do not serialize the response --->
				<cfreturn response>
			<cfelse>
				<!--- Serialize the response --->
				<cfset serializedResponse = serializeJSON( response ) />
				<!--- Send the response back to the client. --->
				<cfreturn serializedResponse>
			</cfif>	
			<!--- Abort processing --->
			<cfabort>
		</cfif>
			
		<!--- Secure this function. This will abort the page and set a 403 status code if the user is not logged in --->
		<cfset secureFunction('EditSubscriber')>
			
			<cftransaction>
				<!--- Delete the association to the blog table. --->
				<!--- Load the comment entity. --->
				<cfset SubscriberDbObj = entityLoad("Subscriber", { SubscriberId = arguments.subscriberId }, "true" )>
				<!--- Remove the reference sin order to delete this record --->
				<cfset SubscriberDbObj.setBlogRef(javaCast("null",""))>
				<cfset SubscriberDbObj.setPostRef(javaCast("null",""))>
				<!--- Save it --->
				<cfset EntitySave(SubscriberDbObj)>
			</cftransaction>
					
			<cftransaction>
				<!--- Now, in a different transaction, delete the record. --->
				<!--- Load the entity. --->
				<cfset SubscriberDbObj = entityLoad("Subscriber", { SubscriberId = arguments.subscriberId }, "true" )>
				<!--- Delete it --->
				<cfset EntityDelete(SubscriberDbObj)>
			</cftransaction>
			<!--- Set the response --->
			<cfset response = arguments.subscriberId>
			<!--- Return it --->
			<cfif application.serverProduct eq 'Lucee'>
				<!--- Do not serialize the response --->
				<cfreturn response>
			<cfelse>
				<!--- Serialize the response --->
				<cfset serializedResponse = serializeJSON( response ) />
				<!--- Send the response back to the client. --->
				<cfreturn serializedResponse>
			</cfif>	
				
	</cffunction>
							
	<!---*****************************************************************************************************
		Comment grid functions
	******************************************************************************************************--->
				
	<cffunction name="getCommentsForGrid" access="remote" returnformat="json" output="false" 
		hint="Returns a json array to populate the recent comments grid.">
		<cfargument name="csrfToken" default="" required="true">
		<cfargument name="gridType" required="yes" default="kendo" hint="Either Kendo or jsGrid">
		<cfargument name="commentType" required="yes" default="all" hint="Either recent or all">
			
		<!--- Arguments that may be supplied by the client jsGrid when filters are in place. These arguments are passed through the URL. --->
		<cfargument name="commenterFullName" required="no" default="">
		<cfargument name="commenterFullNameLike" required="no" default="">
		<cfargument name="postTitle" required="no" default="">
		<cfargument name="datePosted" required="no" default="">
		<cfargument name="comment" required="no" default="">
		<cfargument name="approved" required="no" default="">
			
		<!--- Verify the token --->
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<!--- Set the response --->
			<cfset response = false>
			<!--- Return it --->
			<cfif application.serverProduct eq 'Lucee'>
				<!--- Do not serialize the response --->
				<cfreturn response>
			<cfelse>
				<!--- Serialize the response --->
				<cfset serializedResponse = serializeJSON( response ) />
				<!--- Send the response back to the client. --->
				<cfreturn serializedResponse>
			</cfif>	
			<!--- Abort the process if the token is not validated. --->
			<cfabort>
		</cfif>
			
		<!--- Secure this function. This will set a 403 status code and abort the page if the user is not logged in --->
		<cfset secureFunction('AssetEditor,EditComment,EditPost,ReleasePost')>
			
		<cfinvoke component="#application.blog.comments#" method="getComments" returnvariable="Data">
			<!--- Get either the new comments (where approved is either 0 or null) or all comments depending upon the comment type URL arg. --->
			<cfif arguments.commentType eq 'recentComments'>
				<!--- Get recent comments --->
				<cfinvokeargument name="new" value="1"/>
			</cfif>
			<!--- Note: the following options are used on the open source jsGrid. The Kendo commercial grid has client side filtering and these are not used. --->
			<cfif arguments.CommenterFullNameLike neq ''>
				<cfinvokeargument name="commenterFullNameLike" value="#arguments.commenterFullName#"/>
			</cfif>
			<cfif arguments.PostTitle neq ''>
				<cfinvokeargument name="postTitle" value="#arguments.postTitle#"/>
			</cfif>
			<cfif arguments.DatePosted neq ''>
				<cfinvokeargument name="datePosted" value="#arguments.datePosted#"/>
			</cfif>
			<cfif arguments.Comment neq ''>
				<cfinvokeargument name="commentLike" value="#arguments.comment#"/>
			</cfif>
			<cfif arguments.approved neq ''>
				<cfinvokeargument name="approved" value="#arguments.approved#"/>
			</cfif>
		</cfinvoke>
		
		<!--- Return the data as a json object. --->
		<cfinvoke component="#jsonArray#" method="convertHqlQuery2JsonStruct" returnvariable="jsonString">
			<cfinvokeargument name="hqlQueryObj" value="#Data#">
			<cfinvokeargument name="includeTotal" value="false">
			<!--- When we use server side paging, we need to override the total and specify a new total which is the sum of the entire query. --->
			<cfinvokeargument name="overRideTotal" value="false">
			<cfinvokeargument name="newTotal" value="">
			<!--- The Kendo grid is not using the data handle, the jsGrid does. --->
			<cfif gridType eq 'jsGrid'>
				<!--- The includeDataHandle is used when the format is json (or jsonp), however, the data handle is not included when you want to make a javascript object embedded in the page. ---> 
				<cfinvokeargument name="includeDataHandle" value="true">
				<!--- If the data handle is not used, this can be left blank. If you are going to use a service on the cfc, typically, the value would be 'data'. --->
				<cfinvokeargument name="dataHandleName" value="data">
			<cfelse>
				<cfinvokeargument name="includeDataHandle" value="false">
				<cfinvokeargument name="dataHandleName" value="">
			</cfif>
			<!--- Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee. --->
			<cfif application.serverProduct eq 'Lucee'>
				<cfinvokeargument name="serializeData" value="false">	
			</cfif>
		</cfinvoke>
		
		<!--- Return the json string. --->
		<cfreturn jsonString>
    
	</cffunction>
			
	<cffunction name="updateCommentViaJsGrid" access="remote" returnformat="json" output="false" 
			hint="Updates the comments via the jsGrid.">
		<cfargument name="csrfToken" required="yes" default="" hint="Pass in the csrfToken">
		<cfargument name="commentId" type="numeric" required="yes" 
			hint="Pass in the commentId">
		<cfargument name="approved" type="boolean" required="yes"
			hint="Is this comment approved?">
			
		<!--- Verify the csrftoken. --->
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<!--- Set the response --->
			<cfset response = "Invalid token">
			<!--- Return it --->
			<cfif application.serverProduct eq 'Lucee'>
				<!--- Do not serialize the response --->
				<cfreturn response>
			<cfelse>
				<!--- Serialize the response --->
				<cfset serializedResponse = serializeJSON( response ) />
				<!--- Send the response back to the client. --->
				<cfreturn serializedResponse>
			</cfif>	
			<!--- Abort further processing --->
			<cfabort>
		</cfif>
			
		<!--- Secure this function. This will abort the page and set a 403 status code if the user is not logged in --->
		<cfset secureFunction('EditComment,EditPost')>

		<cftransaction>

			<!--- Update the database. --->
			<!--- Load the comment entity. --->
			<cfset CommentDbObj = entityLoad("Comment", { CommentId = arguments.commentId }, "true" )>
			<cfset local.wasApproved = CommentDbObj.getApproved() eq true>
			<!--- Set the approved column --->
			<cfset CommentDbObj.setApproved( "#arguments.approved#" )>
			<!--- Save it --->
			<cfset EntitySave(CommentDbObj)>

		</cftransaction>
		<!--- The post's cached comment list (2026-10-29): an approved comment was counted but not listed until the cache was cleared. --->
		<cftry><cfset application.blog.flushGalaxieCache(type = "comment", postId = CommentDbObj.getPostRef().getPostId())><cfcatch type="any"></cfcatch></cftry>
		<!--- A reply just approved tells the person it answers (2026-10-22). --->
		<cfif isBoolean(arguments.approved) and arguments.approved and not local.wasApproved>
			<cftry><cfset application.blog.comments.sendCommentReplyEmail(val(arguments.commentId))><cfcatch type="any"></cfcatch></cftry>
			<!--- Member notifications (2026-11-16): its writer (approved), the person it replies to, and the post's followers. --->
			<cfset application.blog.comments.tellMembersAboutComment(val(arguments.commentId), true)>
		</cfif>
				
		<!--- Email the post subscribers if the comment was approved --->
		<cfif isBoolean(arguments.approved) and arguments.approved and not local.wasApproved><!--- Only when it was just approved (2026-10-22). --->

			<!--- Get the commentId from the entity --->
			<cfset commentId = arguments.commentId>
			<!--- Get the comment. The comment table will have the postId --->
			<cfset getComment = application.blog.comments.getComment(commentId=commentId)>
			<!--- Get all post subscribers --->
			<cfset getPostSubscribers = application.blog.comments.getSubscriber(postId=getComment[1]["PostId"], verifiedOnly=true)>

			<!--- Loop through the post subscribers --->
			<cfloop from="1" to="#arrayLen(getPostSubscribers)#" index="i">

				<!--- Set the recipient --->
				<cfset emailTo = getPostSubscribers[i]["SubscriberEmail"]><!--- Each subscriber (2026-10-22): it always used the first. --->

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
						
		</cfif>
				
		<!--- For the jsGrid, we need to return: updatedItem: 1 (ie the commentId)--->
   
		<!--- Set the response --->
		<cfset response = arguments.commentId>
		<!--- Return it --->
		<cfif application.serverProduct eq 'Lucee'>
			<!--- Do not serialize the response --->
			<cfreturn response>
		<cfelse>
			<!--- Serialize the response --->
			<cfset serializedResponse = serializeJSON( response ) />
			<!--- Send the response back to the client. --->
			<cfreturn serializedResponse>
		</cfif>	
		
	</cffunction>
				
	<cffunction name="deleteCommentViaKendoGrid" access="remote" returnformat="json" output="false" 
			hint="Returns a json array to populate the comments grid.">
		<cfargument name="csrfToken" required="yes" default="" hint="Pass in the csrfToken">
		<!--- Note: when using the Kendo grid, the incoming string arguments will be like so:
		models: [{"Hide":false,"PostUuid":"23B17AD3-B14A-1408-C282B3B6C49B0AC0","Comment":"test 3","UserName":null,"Approved":true,"Promote":false,"Subscribe":false,"Remove":false,"CommenterWebsite":"http://www.gregoryalexander.com","PostTitle":"test","PostId":13,"DatePosted":"August, 25 2020 23:44:00","Spam":false,"CommentId":32,"CommentUuid":"9F051589-CF87-E1AF-D2505B6B468293C4","CommenterFullName":"Gregory Alexander","CommenterEmail":"gregoryalexander77@gmail.com","Moderated":false,"PostAlias":"test"}]  --->
		<cfargument name="models" type="string" required="yes" default="" hint="This argument is bound to the model of the kendo grid. The models is a json string that is sent to this function via ajax whenever a change has been made to the grid. Query kendo grid model or look at the comments in this function for clarification.">
			
		<!--- Verify the csrftoken. --->
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<!--- Set the response --->
			<cfset response = "Invalid token">
			<!--- Return it --->
			<cfif application.serverProduct eq 'Lucee'>
				<!--- Do not serialize the response --->
				<cfreturn response>
			<cfelse>
				<!--- Serialize the response --->
				<cfset serializedResponse = serializeJSON( response ) />
				<!--- Send the response back to the client. --->
				<cfreturn serializedResponse>
			</cfif>	
			<!--- Abort further processing --->
			<cfabort>
		</cfif>
			
		<!--- Secure this function. This will abort the page and set a 403 status code if the user is not logged in --->
		<cfset secureFunction('EditComment,EditPost,ReleasePost')>

		<!--- Remove the models in the string ---> 
		<cfset thisStr = replaceNoCase(models, 'models=', '', 'one')>
		<!--- Decode the string and make it into an array --->
		<cfset thisStr = urlDecode(thisStr)>
		<!--- Use the deserialize function to get at the underlying data. --->
		<cfset thisStruct = deserializeJson(thisStr, false)>

		<cfset local.removedFromPostIds = []>
		<cftransaction>
			<!--- Now that we have a clean array of structures, loop thru the array and get to the underlying values that were sent in the grid. ---> 
			<!--- Loop thru the struct. --->
			<cfloop array="#thisStruct#" index="i">
				<!--- Extract the needed fields. Note: some of the variables may not come thru if they are empty. Use error catching here to catch and continue processing if there is an error.  --->
				<cfparam name="commentId" default="" type="any">
				<cftry>
					<!--- Get the selected values of the fields --->
					<cfset commentId = i['CommentId']>
					<cfcatch type="any">
						<cfset error = "one of the variables was not defined.">
					</cfcatch>
				</cftry>

				<!--- Update the database. --->
				<!--- Load the comment entity. --->
				<cfset CommentDbObj = entityLoad("Comment", { CommentId = commentId }, "true" )>
				<!--- Set the remove column to true --->
				<cfset CommentDbObj.setRemove(1)>
				<!--- Save it --->
				<cfset EntitySave(CommentDbObj)>
				<!--- The post whose cached comments must be cleared (2026-10-14). --->
				<cfif not isNull(CommentDbObj.getPostRef())>
					<cfset arrayAppend(local.removedFromPostIds, CommentDbObj.getPostRef().getPostId())>
				</cfif>

			</cfloop>

		</cftransaction>

		<!--- Clear the cached comments of those posts (2026-10-14), or visitors kept seeing a deleted comment until the cache expired. --->
		<cfloop array="#local.removedFromPostIds#" index="local.removedFromPostId">
			<cftry>
				<cfset application.blog.flushGalaxieCache(type = "comment", postId = local.removedFromPostId)>
				<cfcatch type="any"></cfcatch>
			</cftry>
		</cfloop>
								
    	<cfset jsonString = []><!--- '{"data":null}', --->
    	
		<cfreturn jsonString>
	</cffunction>
				
	<cffunction name="deleteCommentViaJsGrid" access="remote" returnformat="json" output="false" 
			hint="Deletes a comment via the jsGrid.">
		<cfargument name="csrfToken" required="yes" default="" hint="Pass in the csrfToken">
		<cfargument name="commentId" hint="Pass in the commentId" required="yes">
			
		<!--- Verify the csrftoken. --->
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<!--- Set the response --->
			<cfset response = "Invalid token">
			<!--- Return it --->
			<cfif application.serverProduct eq 'Lucee'>
				<!--- Do not serialize the response --->
				<cfreturn response>
			<cfelse>
				<!--- Serialize the response --->
				<cfset serializedResponse = serializeJSON( response ) />
				<!--- Send the response back to the client. --->
				<cfreturn serializedResponse>
			</cfif>	
			<!--- Abort further processing --->
			<cfabort>
		</cfif>
			
		<!--- Secure this function. This will abort the page and set a 403 status code if the user is not logged in --->
		<cfset secureFunction('EditComment,EditPost,ReleasePost')>
			
		<cftransaction>

			<!--- Update the database. --->
			<!--- Load the comment entity. --->
			<cfset CommentDbObj = entityLoad("Comment", { CommentId = arguments.commentId }, "true" )>
			<!--- Set the remove column to true --->
			<cfset CommentDbObj.setRemove(1)>
			<!--- Save it --->
			<cfset EntitySave(CommentDbObj)>

		</cftransaction>

		<!--- Clear the post's cached comments (2026-10-14), or visitors kept seeing the deleted comment until the cache expired. --->
		<cftry>
			<cfif not isNull(CommentDbObj.getPostRef())>
				<cfset application.blog.flushGalaxieCache(type = "comment", postId = CommentDbObj.getPostRef().getPostId())>
			</cfif>
			<cfcatch type="any"></cfcatch>
		</cftry>

		<!--- Set the response --->
		<cfset response = arguments.commentId>
		<!--- Return it --->
		<cfif application.serverProduct eq 'Lucee'>
			<!--- Do not serialize the response --->
			<cfreturn response>
		<cfelse>
			<!--- Serialize the response --->
			<cfset serializedResponse = serializeJSON( response ) />
			<!--- Send the response back to the client. --->
			<cfreturn serializedResponse>
		</cfif>	
	</cffunction>
			
	<cffunction name="saveComment" access="remote" returnformat="json" output="false" 
			hint="Saves data from the comment detail page.">
		<cfargument name="csrfToken" default="" required="true">
		<cfargument name="action" hint="Either insert or update" default="">
		<cfargument name="commentId" type="numeric" required="true">
		<cfargument name="commenter" type="string" required="true">
		<cfargument name="commenterEmail" type="string" required="true">
		<cfargument name="commenterWebsite" type="string" required="true">
		<cfargument name="commenterIp" type="string" required="true">
		<cfargument name="commenterHttpUserAgent" type="string" required="true">
		<cfargument name="comment" type="string" required="true">
		<cfargument name="approved" type="boolean" required="false">
		<cfargument name="remove" type="boolean" required="false">
		<cfargument name="spam" type="boolean" required="false">
		<cfargument name="subscribe" type="boolean" required="false">
		<cfargument name="moderated" type="boolean" required="false">
			
		<cfparam name="error" type="boolean" default="false">
		<cfparam name="errorMessage" type="string" default="">
		
		<!---Set the default response objects.--->
  		<cfset response[ "success" ] = false />
    	<cfset response[ "errorMessage" ] = "" />
			
		<!--- Verify the token --->
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<!--- Set the response --->
			<cfset response = false>
			<!--- Return it --->
			<cfif application.serverProduct eq 'Lucee'>
				<!--- Do not serialize the response --->
				<cfreturn response>
			<cfelse>
				<!--- Serialize the response --->
				<cfset serializedResponse = serializeJSON( response ) />
				<!--- Send the response back to the client. --->
				<cfreturn serializedResponse>
			</cfif>	
			<!--- Abort the process if the token is not validated. --->
			<cfabort>
		</cfif>
			
		<!--- Secure this function. This will abort the page and set a 403 status code if the user is not logged in --->
		<cfset secureFunction('EditComment,EditPost')>
		
		<cfif arguments.action eq 'update'>
			<!--- Only admins can update this. --->
			<cfif application.Udf.isLoggedIn()>
				
				<!--- Validate the data --->
				<cfif not isValid("email", arguments.commenterEmail)>
					<cfset error = true>
					<cfset errorMessage = "<li>Email is not valid</li>">
				</cfif>
				<cfif len(commenterWebsite) and not isValid("url", arguments.commenterWebsite)>
					<cfset error = true>
					<cfset errorMessage = errorMessage & "<li>Website is not valid</li>">
				</cfif>
				<cfif not len(comment)>
					<cfset error = true>
					<cfset errorMessage = errorMessage & "<li>Comment is required</li>">
				</cfif>
						
				<cfif not error>
					<!--- Update the comment --->
					<cfinvoke component="#application.blog.comments#" method="saveComment">
						<cfinvokeargument name="commentId" value="#arguments.commentId#">
						<cfinvokeargument name="name" value="#arguments.commenter#">
						<cfinvokeargument name="email" value="#arguments.commenterEmail#">
						<cfinvokeargument name="website" value="#arguments.commenterWebsite#">
						<cfinvokeargument name="ipAddress" value="#arguments.commenterIp#">
						<cfinvokeargument name="userAgent" value="#arguments.commenterHttpUserAgent#">
						<cfinvokeargument name="comments" value="#arguments.comment#">
						<cfinvokeargument name="approved" value="#arguments.approved#">
						<cfinvokeargument name="remove" value="#arguments.remove#">
						<cfinvokeargument name="spam" value="#arguments.spam#">
						<cfinvokeargument name="subscribe" value="#arguments.subscribe#">
						<cfinvokeargument name="moderated" value="#arguments.moderated#">
					</cfinvoke>
					<!--- Set the success resopnse --->
					<cfset response[ "success" ] = true />
				</cfif><!---<cfif not error>--->
			<cfelse><!---<cfif application.Udf.isLoggedIn()>--->	
				<cfset error = true>
				<cfset errorMessage = errorMessage & "<li>Not logged on</li>">	
			</cfif><!---<cfif application.Udf.isLoggedIn()>--->
		</cfif><!---<cfif arguments.action eq 'update'>--->
		
		<!--- Prepare the default response objects --->
		<cfif error>
			<cfset response[ "errorMessage" ] = "<ul>" & errorMessage & "</ul>" />
		</cfif>

		<!--- Return it --->
		<cfif application.serverProduct eq 'Lucee'>
			<!--- Do not serialize the response --->
			<cfreturn response>
		<cfelse>
			<!--- Serialize the response --->
			<cfset serializedResponse = serializeJSON( response ) />
			<!--- Send the response back to the client. --->
			<cfreturn serializedResponse>
		</cfif>	

	</cffunction>
				
	<!---//*****************************************************************************************
		Email functions
	//******************************************************************************************--->
			
	<cffunction name="sendPostEmailToSubscribers" access="remote" returnformat="json" output="false"
			hint="Allows new posts to be emailed to the subscribers via ajax functions. Used when an admin approves a post using the grids.">
		<cfargument name="csrfToken" default="" required="true">
		<cfargument name="postId" required="yes">
		
			
		<!--- Verify the token --->
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<!--- Set the response --->
			<cfset response = false>
			<!--- Return it --->
			<cfif application.serverProduct eq 'Lucee'>
				<!--- Do not serialize the response --->
				<cfreturn response>
			<cfelse>
				<!--- Serialize the response --->
				<cfset serializedResponse = serializeJSON( response ) />
				<!--- Send the response back to the client. --->
				<cfreturn serializedResponse>
			</cfif>	
			<!--- Abort the process if the token is not validated. --->
			<cfabort>
		</cfif>
				
		<cfset secureFunction('ReleasePost')>
			
		<cfinvoke component="#application.blog.posts#" method="sendPostEmailToSubscribers" returnvariable="emailSent">
			<cfinvokeargument name="postId" value="#arguments.postId#"/>
		</cfinvoke>
			
		<cfset response[ "emailSent" ] = emailSent />
			
		<!--- Set the response --->
		<cfset response = "sucess">
		<!--- Return it --->
		<cfif application.serverProduct eq 'Lucee'>
			<!--- Do not serialize the response --->
			<cfreturn response>
		<cfelse>
			<!--- Serialize the response --->
			<cfset serializedResponse = serializeJSON( response ) />
			<!--- Send the response back to the client. --->
			<cfreturn serializedResponse>
		</cfif>	
	
	</cffunction>
				
	<cffunction name="updateCommentViaKendoGrid" access="remote" returnformat="json" output="false" 
			hint="Returns a json array to populate the comments grid.">
		<cfargument name="csrfToken" required="yes" default="" hint="Pass in the csrfToken">
		<!--- Note: when using the Kendo grid, the incoming string arguments will be like so:
		models: [{"Hide":false,"PostUuid":"23B17AD3-B14A-1408-C282B3B6C49B0AC0","Comment":"test 3","UserName":null,"Approved":true,"Promote":false,"Subscribe":false,"Remove":false,"CommenterWebsite":"http://www.gregoryalexander.com","PostTitle":"test","PostId":13,"DatePosted":"August, 25 2020 23:44:00","Spam":false,"CommentId":32,"CommentUuid":"9F051589-CF87-E1AF-D2505B6B468293C4","CommenterFullName":"Gregory Alexander","CommenterEmail":"gregoryalexander77@gmail.com","Moderated":false,"PostAlias":"test"}]  --->
		<cfargument name="models" type="string" required="no" default="" hint="This argument is bound to the model of the kendo grid. The models is a json string that is sent to this function via ajax whenever a change has been made to the grid. Query kendo grid model or look at the comments in this function for clarification.">
			
		<!--- Secure this function. This will abort the page and set a 403 status code if the user is not logged in --->
		<cfset secureFunction('EditComment,EditPost')>

		<!--- Remove the models in the string ---> 
		<cfset thisStr = replaceNoCase(models, 'models=', '', 'one')>
		<!--- Decode the string and make it into an array --->
		<cfset thisStr = urlDecode(thisStr)>
		<!--- Use the deserialize function to get at the underlying data. --->
		<cfset thisStruct = deserializeJson(thisStr, false)>
		<!--- Now that we have a clean array of structures, loop thru the array and get to the underlying values that were sent in the grid. ---> 
		
		<!--- Rewritten 2026-10-22 (owner: approvals "came undone"). The subscriber email below read arguments.approved, which this
		function never receives, so every Save threw an error after setting the first comment, the transaction was rolled back, and
		the grid still showed the comments as approved - until it was opened again. Its loop also reused this loop's index, and sent
		to the first subscriber only. Now the approvals are saved first, and the emails go out afterwards, only for comments that
		were just approved, so a mail problem can't undo the save. --->
		<cfset local.justApproved = []>
		<cfset local.changedPostIds = {}>
		<cftransaction>
			<cfloop array="#thisStruct#" index="local.row">
				<cfif isStruct(local.row) and structKeyExists(local.row, "CommentId") and isNumeric(local.row["CommentId"]) and structKeyExists(local.row, "Approved") and isBoolean(local.row["Approved"])>
					<cfset local.commentEntity = entityLoad("Comment", { CommentId = local.row["CommentId"] }, true)>
					<cfif not isNull(local.commentEntity)>
						<cfset local.wasApproved = local.commentEntity.getApproved() eq true>
						<cfset local.commentEntity.setApproved(local.row["Approved"] ? true : false)>
						<cfset entitySave(local.commentEntity)>
						<cfif local.row["Approved"] and not local.wasApproved><cfset arrayAppend(local.justApproved, val(local.row["CommentId"]))></cfif>
						<cfset local.changedPostIds[local.commentEntity.getPostRef().getPostId()] = true>
					</cfif>
				</cfif>
			</cfloop>
		</cftransaction>
		<cfset ormFlush()>
		<!--- The post's cached comment list (2026-10-29): an approved comment was counted but not listed until the cache was cleared. --->
		<cfloop collection="#local.changedPostIds#" item="local.changedPostId">
			<cftry><cfset application.blog.flushGalaxieCache(type = "comment", postId = local.changedPostId)><cfcatch type="any"></cfcatch></cftry>
		</cfloop>

		<!--- Comments just approved: tell the person a reply answers, and email the post's subscribers. --->
		<cfloop array="#local.justApproved#" index="local.approvedId">
			<cftry><cfset application.blog.comments.sendCommentReplyEmail(local.approvedId)><cfcatch type="any"></cfcatch></cftry>
			<cfset application.blog.comments.tellMembersAboutComment(local.approvedId, true)>
			<cftry>
				<cfset local.getComment = application.blog.comments.getComment(commentId = local.approvedId)>
				<cfif arrayLen(local.getComment)>
					<cfset local.subscribers = application.blog.comments.getSubscriber(postId = local.getComment[1]["PostId"], verifiedOnly = true)>
					<cfloop array="#local.subscribers#" index="local.subscriber">
						<cfinvoke component="#RendererObj#" method="renderCommentEmailToPostSubscribers" returnvariable="local.postSubscriberEmail">
							<cfinvokeargument name="commentId" value="#local.approvedId#">
							<cfinvokeargument name="emailTo" value="#local.subscriber["SubscriberEmail"]#">
						</cfinvoke>
						<cfset UtilsObj.mail(to = local.subscriber["SubscriberEmail"], subject = "Message sent via #application.BlogDbObj.getBlogTitle()#", body = local.postSubscriberEmail)>
					</cfloop>
				</cfif>
				<cfcatch type="any"></cfcatch>
			</cftry>
		</cfloop>
    
    	<cfset jsonString = []><!--- '{"data":null}', --->
    
    	<cfreturn jsonString>
		
	</cffunction>

	<cffunction name="exportSubscribers" access="remote" returnformat="plain" output="false"
			hint="The subscribers as an Excel file (2026-10-31, owner): the same rows as the Subscribers grid (one IP's with ipAddressId). The unsubscribe token is left out: it works like a password for that subscriber. ExcelExport.cfc.">
		<cfargument name="csrfToken" default="" required="true">
		<cfargument name="ipAddressId" required="no" default="">
		<cfset var rows = []>
		<cfset var exporter = "">
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfheader statuscode="403">
			<cfreturn "Invalid token">
		</cfif>
		<cfset secureFunction('EditSubscriber')>
		<cfinvoke component="#application.blog.comments#" method="getSubscriber" returnvariable="rows">
			<cfinvokeargument name="ipAddressId" value="#arguments.ipAddressId#">
			<cfinvokeargument name="verifiedOnly" value="false">
			<cfinvokeargument name="subscribeAll" value="true">
		</cfinvoke>
		<cfset exporter = createObject("component", application.modelsComponentPath & ".ExcelExport")>
		<cfset exporter.send(exporter.build(rows, [
			{ field: "SubscriberId", title: "Subscriber Id", type: "number" },
			{ field: "SubscriberEmail", title: "Email", width: 36 },
			{ field: "SubscriberVerified", title: "Verified", type: "boolean" },
			{ field: "SubscribeAll", title: "All posts", type: "boolean" },
			{ field: "Date", title: "Subscribed", type: "date" },
			{ field: "IpAddress", title: "IP address", width: 18 }
		], "Subscribers"), "subscribers-" & dateFormat(now(), "yyyy-mm-dd") & ".xlsx")>
	</cffunction>

	<cffunction name="exportComments" access="remote" returnformat="plain" output="false"
			hint="The comments as an Excel file (2026-10-31, owner): the same rows as the Comments grid (commentType recentComments for the new ones only). ExcelExport.cfc.">
		<cfargument name="csrfToken" default="" required="true">
		<cfargument name="commentType" required="no" default="all">
		<cfset var rows = []>
		<cfset var exporter = "">
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfheader statuscode="403">
			<cfreturn "Invalid token">
		</cfif>
		<cfset secureFunction('AssetEditor,EditComment,EditPost,ReleasePost')>
		<cfinvoke component="#application.blog.comments#" method="getComments" returnvariable="rows">
			<cfif arguments.commentType eq 'recentComments'>
				<cfinvokeargument name="new" value="1"/>
			</cfif>
		</cfinvoke>
		<cfset exporter = createObject("component", application.modelsComponentPath & ".ExcelExport")>
		<cfset exporter.send(exporter.build(rows, [
			{ field: "CommentId", title: "Comment Id", type: "number" },
			{ field: "DatePosted", title: "Date", type: "date" },
			{ field: "PostTitle", title: "Post", width: 45 },
			{ field: "CommenterFullName", title: "Name", width: 24 },
			{ field: "CommenterEmail", title: "Email", width: 30 },
			{ field: "CommenterWebsite", title: "Website", width: 30 },
			{ field: "Comment", title: "Comment", type: "html", width: 80 },
			{ field: "Approved", title: "Approved", type: "boolean" },
			{ field: "Spam", title: "Spam", type: "boolean" },
			{ field: "ParentCommentId", title: "Reply to", type: "number" }
		], "Comments"), "comments-" & dateFormat(now(), "yyyy-mm-dd") & ".xlsx")>
	</cffunction>

	<!--- ************************************************************************************************************
		Reply to a comment from the admin site (window 126, 2026-11-07, owner: a Reply button in the Comments grid that opens its own
		window, closed when the reply is sent). The reply is posted as the signed-in admin through the same path as a reply from the
		post page (postCommentSubscribe), so it shows straight away and the person it answers gets the reply email. The name and
		email come from the admin's own account, never from the browser.
	************************************************************************************************************* --->
	<cffunction name="adminReplyToComment" access="remote" returnformat="json" output="false" hint="Posts the signed-in admin's reply to a comment, approving the comment first when asked.">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="commentId" required="false" default="0">
		<cfargument name="comments" type="string" required="false" default="" hint="The reply, packed in the browser (bypassScriptProtection) as the comment window sends it.">
		<cfargument name="approveComment" required="false" default="false" hint="Approve the comment being answered first, if it is waiting.">
		<cfset var response = { "success": false, "message": "" }>
		<cfset var parent = []>
		<cfset var admin = "">
		<cfset var name = "">
		<cfset var email = "">
		<cfset var website = "">
		<cfset var posted = "">
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<cfset secureFunction('EditComment')>
		<cfif not (application.Udf.isLoggedIn() and isValid("integer", arguments.commentId) and arguments.commentId gt 0)>
			<cfset response[ "message" ] = "Please sign in again.">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<cfif not len(trim(application.Udf.unpackFromBrowser(arguments.comments)))>
			<cfset response[ "message" ] = "Write your reply first.">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<cfset parent = application.blog.comments.getComment(val(arguments.commentId))>
		<cfif not arrayLen(parent)>
			<cfset response[ "message" ] = "That comment no longer exists.">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<!--- The admin's own name, email and website (as the comment window fills them in for a signed-in admin). --->
		<cfif structKeyExists(session, "userName") and len(session.userName)>
			<cfset admin = entityLoad("Users", { UserName = session.userName }, true)>
			<cfif not isNull(admin)>
				<cfset name = len(trim(admin.getDisplayName() ?: "")) ? trim(admin.getDisplayName()) : trim(admin.getFullName() ?: "")>
				<cfset email = trim(admin.getEmail() ?: "")>
				<cfset website = trim(admin.getWebsite() ?: "")>
			</cfif>
		</cfif>
		<cfif not len(name) or not isValid("email", email)>
			<cfset response[ "message" ] = "Your account needs a name and an email address to reply. Add them in Users.">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<cfif len(website) and not isValid("URL", website)><cfset website = ""></cfif>
		<!--- Approve the comment first, the same way the grid's Save does (the reply email and the post's subscribers included). --->
		<cfif isBoolean(arguments.approveComment) and arguments.approveComment and not (parent[1]["Approved"] eq true)>
			<cfset updateCommentViaKendoGrid(csrfToken = arguments.csrfToken, models = serializeJSON([ { "CommentId": val(arguments.commentId), "Approved": true } ]))>
		</cfif>
		<cfset posted = postCommentSubscribe(csrfToken = arguments.csrfToken, postId = parent[1]["PostId"], uiInterface = "addComment",
			postTitle = parent[1]["PostTitle"], commenterName = name, commenterEmail = email, commenterWebSite = website,
			comments = arguments.comments, subscribe = false, rememberMe = false, parentCommentId = val(arguments.commentId))>
		<cfif isSimpleValue(posted) and isJSON(posted)><cfset posted = deserializeJSON(posted)></cfif>
		<!--- postCommentSubscribe leaves success true when a check fails (it reports each check, and errorMessage, instead). --->
		<cfif isStruct(posted) and (posted.success ?: false) and not len(trim(posted.errorMessage ?: ""))
			and (posted.validComment ?: true) and (posted.validName ?: true) and (posted.validEmail ?: true) and (posted.validCaptcha ?: true) and (posted.dbSuccess ?: true)>
			<cfset response[ "success" ] = true>
		<cfelse>
			<cfset response[ "message" ] = isStruct(posted) and len(trim(posted.errorMessage ?: "")) ? posted.errorMessage : "The reply could not be posted.">
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<!--- ************************************************************************************************************
		Trusted Commenters (window 125, 2026-11-07): members whose comments are approved straight away while they're signed in.
	************************************************************************************************************* --->

	<cffunction name="getTrustedCommenters" access="remote" returnformat="json" output="false" hint="The Trusted Commenters list (admin).">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfset var response = { "success": false, "data": [] }>
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<cfset secureFunction('EditComment')>
		<cfif application.Udf.isLoggedIn()>
			<cfset response[ "data" ] = application.members.getTrustedCommenters()>
			<cfset response[ "success" ] = true>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="findMembersToTrust" access="remote" returnformat="json" output="false" hint="Members who can be added to the Trusted Commenters list (admin).">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="term" type="string" required="false" default="">
		<cfset var response = { "success": false, "data": [] }>
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<cfset secureFunction('EditComment')>
		<cfif application.Udf.isLoggedIn()>
			<cfset response[ "data" ] = application.members.findMembersToTrust(left(arguments.term, 100))>
			<cfset response[ "success" ] = true>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="addTrustedCommenter" access="remote" returnformat="json" output="false" hint="Adds a member to the Trusted Commenters list (admin).">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="memberId" required="false" default="0">
		<cfset var response = { "success": false, "message": "" }>
		<cfset var result = "">
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<cfset secureFunction('EditComment')>
		<cfif application.Udf.isLoggedIn() and isValid("integer", arguments.memberId)>
			<cfset result = application.members.addTrustedCommenter(val(arguments.memberId))>
			<cfset response[ "success" ] = result.success>
			<cfset response[ "message" ] = result.message>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="removeTrustedCommenter" access="remote" returnformat="json" output="false" hint="Takes a member off the Trusted Commenters list (admin).">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="memberId" required="false" default="0">
		<cfset var response = { "success": false }>
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<cfset secureFunction('EditComment')>
		<cfif application.Udf.isLoggedIn() and isValid("integer", arguments.memberId)>
			<cfset response[ "success" ] = application.members.removeTrustedCommenter(val(arguments.memberId))>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

</cfcomponent>
	
