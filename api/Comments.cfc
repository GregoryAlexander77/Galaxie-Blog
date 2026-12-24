component displayName="Comments" extends="ApiBase" output="false" hint="Comments, reactions, subscribers (subscribe, confirm, unsubscribe), the captcha, trusted commenters and admin replies. Called by the browser (2026-11-22, split out of ProxyController.cfc)." {


	/******************************************************************************************************
		UI Specific functions
	*******************************************************************************************************/

	// Captcha.
	remote function getCaptchaAsJson(
		required any csrfToken=""
	) returnformat="json" output="false" hint="Returns a json object to populate the captcha UI in the addComment and addCommentSub templates. This is used to populate a kendo.observable model (a Kendo UI MVVM framework) on the page." {

		// Anyone can access this function

		// There are no arguments for this function.
		setting enablecfoutputonly="true";

		// Create a random string
		session.captchaText = application.blog.makeRandomString();
		// A random reference for the image, unrelated to the word (2026-10-14). The word itself is checked on the server.
		session.captchaHash = lCase(hash(createUUID() & rand("SHA1PRNG"), "SHA-256"));
		// Create a URL
		captchaUrl = application.baseUrl & "/showCaptcha.cfm?hashReference=" & session.captchaHash;

		// Create a two column query with the hash and URL, specifying the column data types
		data = queryNew("captchaImageUrl, captchaHash", "varchar, varchar");
		// Add one row.
		newRow = queryAddRow(data, 1);
		// Populate the image URL
		temp = querySetCell(data, "captchaImageUrl", captchaUrl, 1);
		// Populate the hash reference with the session var.
		temp = querySetCell(data, "captchaHash", session.captchaHash, 1);

		// Since Lucee automatically converts a ColdFusion object to JSON when the returnformat="json" is set, and that we need to serialize the query to a structure using serializeJson(data,"struct"), we will serialize the query to a structure and then deserialize it to a plain object and return it.
		if (application.serverProduct eq 'Lucee') {
			// Serialize the ColdFusion query into an array of structures
			data = serializeJson(data,"struct");
			// Now deserialize
			jsonString = deserializeJSON(data);
		} else {
			// Package the data.
			jsonString = createObject("component", application.modelsComponentPath & ".cfJson").convertCfQuery2JsonStruct(
				queryObj = data,
				contentType = "json",
				includeTotal = "false",
				// don't  include the data handle for dropdown menu's
				includeDataHandle = "false",
				// Force the database columns coming from the database into lower case.
				convertColumnNamesToLowerCase = "false"
			);
		}

		// And sent it.
		return jsonString;

	}

	// Helper functions for interfaces (addComments, addSub, etc.). Important note on function tags- they must have a returnFormat="json". Otherwise, ColdFusion will return the value wraped in a wddx tag.
	remote boolean function validateCaptcha(
		required any csrfToken="" hint="Pass in the csrfToken",
		any captchaText="" hint="What did the user enter into the form? Not required (2026-12-09): a crawler (Googlebot) calls this with nothing, which logged an error; it now just answers false.",
		any captchaHash="" hint="The hashed value of the proper answer. This must match the captcha text in order to pass true.",
		boolean debugging="false" hint="For testing purposes, we may need to not use the session.captchValidated value to prevent a true value from being incorreclty reset."
	) returnFormat="json" output="false" hint="Remote method accessed via ajax. Returns a boolean value to determine if the users entered value matches the captcha image." {

		/* Does the text that the user entered match the word in the session (the one drawn in the image)? This only helps the
		form tell the visitor while they type; postCommentSubscribe checks the word again on the server when the form is sent.
		2026-10-12: removed the shortcut that also answered true whenever the request carried a captchaValidated cookie - any
		client can send that cookie. It isn't needed: the word stays the same until the comment is accepted, so checking again on
		blur gives the same answer. */
		var captchaPass = structKeyExists(session, "captchaText") and len(session.captchaText) and len(trim(arguments.captchaText)) and trim(arguments.captchaText) eq session.captchaText;

		//Return it.
		return captchaPass;

	}

	remote function postCommentSubscribe(
		required any csrfToken="" hint="Pass in the csrfToken. This is not used yet to handle non authenticated users.",
		any anonymousUserId="" hint="Pass in the anonymousUserId if it exists for logging purposes.",
		required any postId="" hint="Pass in the postId.",
		required any uiInterface="" hint="either 'addComment' or 'subscribe'. This function supports both the addComment and subscribe interfaces. We need to know what interface is being used to determine the proper logical pathway.",
		required any postTitle="" hint="Pass in the entry title. This will be used as the subject for the sent email.",
		required any commenterName="" hint="Pass in the name.",
		required any commenterEmail="" hint="Pass in the email.",
		any commenterWebSite="" hint="Pass in the website.",
		required any comments="" hint="Pass in the users comments.",
		any captchaText="" hint="Pass in the captcha that the user entered.",
		any captchaHash="" hint="Pass in the captcha hash that is inside a hidden form.",
		any subscribe="true" hint="Does the user want to subscribe?",
		// Args required after CF Update in May 25
		any rememberMe="true" hint="Drops a cookie on client machine for identification purposes",
		any parentCommentId="0" hint="A reply (2026-10-22): the comment it answers.",
		// 2026-12-06: never used. Bots send the sidebar's subscribe field here too, and strict argument matching turned that into an error.
		any subscribeViaPanel="" hint="Ignored."
	) returnFormat="json" output="false" hint="Handles the generic web contact, subscribe to a given post, and adding a comment to a post." {

		valid = true;
		// Set the default response object.
		response = {};
		response[ "validToken" ] = true;
		response[ "isAuth" ] = true;
		response[ "postId" ] = arguments.postId;
		response[ "success" ] = true;
		response[ "valid" ] = true;
		response[ "validName" ] = true;
		response[ "validEmail" ] = true;
		response[ "validWebsite" ] = true;
		response[ "validComment" ] = true;
		response[ "sessionExpired" ] = false;
		response[ "errorMessage" ] = "";
		response[ "dbSuccess" ] = true;
		response[ "dbErrorMessage" ] = "";
		/* A members-only post (2026-11-19): only someone who can read it can comment on it. The page hides the form; this is the check
		that counts. Subscribing to the blog (the other use of this function) is open to everyone. */
		if (arguments.uiInterface eq "addComment" and structKeyExists(application, "members") and not application.members.canReadPostId(arguments.postId)) {
			response[ "success" ] = false;
			response[ "valid" ] = false;
			response[ "validComment" ] = false;
			response[ "errorMessage" ] = "This post is for members. Sign in to comment on it.";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		// Commenter responses
		commenterName = trim(arguments.commenterName);
		commenterEmail = trim(arguments.commenterEmail);
		commenterWebSite = trim(arguments.commenterWebSite);
		/* The comment or message arrives past Global Script Protection (blogJsContent.cfm bypassScriptProtection, 5.03). It is encoded
		for HTML before it is saved or emailed, so code in it is only ever shown as text. */
		arguments.comments = application.Udf.unpackFromBrowser(arguments.comments);
		comments = trim(arguments.comments);
		// Subscription responses
		response[ "alreadySubscribed" ] = false;
		// Email related responses
		response[ "adminEmailedContact" ] = false;
		response[ "adminEmailedNewComment" ] = false;
		response[ "confirmationEmailSent" ] = false;
		response[ "newCommentEmailSentToPostSubscribers" ] = false;

		// if website is just http://, remove it
		if (commenterWebSite is "http://" or commenterWebsite eq "https://") {
			commenterWebSite = "";
		}

		// Track errors.
		// Authorize this request using my custom security tokens. This is used to prevent cross site injection. The csrfToken method is only used for authenticated users and these custom tokens are only used for external requests. If the session has expired, the encryptionKey will not be available. For now, we will allow the user to continue as the default blog setting is using captcha and this should prevent any tampering.
		if (isDefined("session.encryptionKey")) {
			isAuth = this.isClientKeyAuthorized(
				// The 'serviceKey' is actually a key created by the combination of a key phrase and an encyption key created using ColdFusion's generateKey method.
				encryptionKey = session.encryptionKey,
				serviceKey = session.serviceKey
			);
			response[ "isAuth" ] = isAuth;
		} else {
			response[ "sessionExpired" ] = true;
			response[ "isAuth" ] = false;
		}

		if (arguments.uiInterface neq 'subscribe' and not len(commenterName)) {
			valid = false;
			response[ "validName" ] = false;
		}

		// The subscribe interface does not require email
		if (not len(commenterEmail) or not isValid("email", commenterEmail)) {
			valid = false;
			response[ "validEmail" ] = false;
		}

		// The subscribe interface does not require a valid web site url.
		if (arguments.uiInterface neq 'subscribe' and len(commenterWebSite) and not isValid("URL", commenterWebSite)) {
			valid = false;
			response[ "validWebsite" ] = false;
		}

		// And the subscribe interface does not require any comments.
		if (arguments.uiInterface neq 'subscribe' and not len(Comments)) {
			valid = false;
			response[ "validComment" ] = false;
		}

		/* Captcha, checked here on the server (2026-10-12). It used to be checked only in the browser (validateCaptcha, while
		typing), so anything posting straight to this method - which is what spam bots do - skipped it. The rule is the same one the
		comment window uses to show the captcha and blogJsContent.cfm uses to send it: Use Captcha is on and nobody is signed in.
		The word is the one getCaptchaAsJson put in the session for the image. It is used once: after a comment is accepted it is
		removed, so the same request can't be replayed, and the next comment gets a new image when the window opens. */
		response[ "validCaptcha" ] = true;
		if (captchaRequired()) {
			if (not structKeyExists(session, "captchaText") or not len(session.captchaText) or not len(trim(arguments.captchaText)) or trim(arguments.captchaText) neq session.captchaText) {
				valid = false;
				response[ "validCaptcha" ] = false;
			}
		}
		if (not isDefined("session.encryptionKey")) {
			response[ "sessionExpired" ] = true;
		}
		/* Set the valid response. success follows it: an invalid request used to come back with success true, so the page said
		the comment was posted when nothing was saved. */
		response[ "valid" ] = valid;
		response[ "success" ] = valid;
		if (valid and captchaRequired()) {
			structDelete(session, "captchaText");
		}

		// See https://www.telerik.com/blogs/extending-the-kendo-ui-validator-with-custom-rules on how we are going to get server side validation working on the client end.

		// If there are no errors, proceed.
		if (valid) {
			/* Remember me (2026-10-22): the comment window fills in the name, email and website from these cookies
			(includes/windows/addCommentSubscribe.cfm), but nothing ever saved them. Kept for a year; unchecking the box forgets them. */
			try {
				if (isBoolean(arguments.rememberMe) and arguments.rememberMe) {
					local.rememberSecure = (cgi.https eq "on" or cgi.server_port_secure eq 1);
					if (len(trim(arguments.commenterName))) { cookie.blog_name = { value = left(trim(arguments.commenterName), 255), path = "/", expires = 365, httponly = true, secure = local.rememberSecure }; }
					if (len(trim(arguments.commenterEmail))) { cookie.blog_email = { value = left(trim(arguments.commenterEmail), 150), path = "/", expires = 365, httponly = true, secure = local.rememberSecure }; }
					if (len(trim(arguments.commenterWebSite))) { cookie.blog_website = { value = left(trim(arguments.commenterWebSite), 255), path = "/", expires = 365, httponly = true, secure = local.rememberSecure }; }
				} else {
					// In capitals: that is how they were saved, and a browser treats blog_name and BLOG_NAME as two cookies.
					for (local.rememberCookie in listToArray("blog_name,blog_email,blog_website")) {
						if (structKeyExists(cookie, local.rememberCookie)) { cookie[uCase(local.rememberCookie)] = { value = "", path = "/", expires = "now" }; }
					}
				}
			} catch (any cfcatch) {}

			// Handle the contact form. Note: this does not save the data to the db
			if (arguments.uiInterface eq 'contact') {

				// *************Render email to blog owner informing them of a new contanct message
				commentTime = application.blog.blogNow();
				savecontent variable="contactEmailBody" {
					writeOutput('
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
							');
					// What the visitor typed, encoded (5.03), with the same formatting as a comment.
					writeOutput('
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
					');
				}

				// Now that we have the content body, pass it to the render component and render the rest of the email
				emailBody = RendererObj.renderEmail(
					email = application.BlogDbObj.getBlogEmail(),
					emailTitle = "#commenterName# has contacted you",
					emailDesc = "Message sent via #application.BlogDbObj.getBlogTitle()#",
					emailBody = contactEmailBody,
					// There is no call to action button here.
					callToActionText = "",
					callToActionLink = ""
				);

				// Email the owner of the blog.
				UtilsObj.mail(
					to=application.BlogDbObj.getBlogEmail(),
					subject="Message sent via #application.BlogDbObj.getBlogTitle()#",
					body=emailBody);

				// Send a response indicating that an email was sent to the admin
				response[ "adminEmailedContact" ] = true;

			// This subscribes a user to a given post. This allows the subscriber to be notified when there are new comments.
			} else if (arguments.uiInterface eq 'subscribe') {

				/* Add the subscriber and link them to the post (a PostSubscriber row, 2026-12-10). With no postId (the ?subscribe link),
				to the whole blog. Returns the subscriber's token. Then the confirmation email, unless the address is confirmed already. */
				subscribeToPostAndReturnToken = application.blog.comments.addSubscriber(arguments.commenterEmail, arguments.postId);

				if (sendSubscriptionConfirmation(arguments.commenterEmail, subscribeToPostAndReturnToken)) {
					// Send a response back to the client to determine the messages shown in the popup
					response[ "confirmationEmailSent" ] = true;
				} else {
					response[ "alreadySubscribed" ] = true;
				}

			// The user is adding a comment.
			} else if (arguments.uiInterface eq 'addComment') { // cfif arguments.uiInterface eq 'contact'
				/* Trusted commenters (2026-11-07): a member on the Trusted Commenters list (window 125) who is signed in as that
				member gets their comment approved straight away. It is the member sign-in that counts, never the email typed in the
				form (anyone can type an address), and the comment is saved under the account's own email. */
				trustedMember = {};
				if (not application.Udf.isLoggedIn() and structKeyExists(application, "members")) {
					try {
						trustedMember = application.members.getTrustedCommenter();
					} catch (any cfcatch) { trustedMember = {}; }
				}
				isTrustedComment = not structIsEmpty(trustedMember);
				if (isTrustedComment) {
					arguments.commenterEmail = trustedMember.email;
					commenterEmail = trustedMember.email;
				}
				response[ "autoApproved" ] = isTrustedComment;
				try {
					// The arguments for addComment (overrideModeration only when it applies, as the cfinvoke had it).
					local.addCommentArgs = {
						postId = arguments.postId,
						name = left(arguments.commenterName, 255),
						email = left(arguments.commenterEmail,150),
						website = left(arguments.commenterWebSite, 255),
						comments = arguments.comments,
						subscribe = arguments.subscribe,
						// The post's subscribers are emailed below (2026-12-10): addComment emailed them as well, so they had two.
						sendEmail = false
					};
					if (application.Udf.isLoggedIn() or isTrustedComment) {
						local.addCommentArgs.overrideModeration = "true";
					}
					local.addCommentArgs.parentCommentId = val(arguments.parentCommentId);
					commentId = application.blog.comments.addComment(argumentCollection = local.addCommentArgs);
					/* Nothing saved (2026-10-31): addComment returns 0 for a post that can't take comments (removed, or not out yet),
					and the page used to say the comment was posted. */
					if (not val(commentId)) {
						response[ "success" ] = false;
						response[ "dbSuccess" ] = false;
						response[ "dbErrorMessage" ] = application.blog.t("commentForm.error.notTaking");
						response[ "errorMessage" ] = response[ "dbErrorMessage" ];
						if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
					}
					// A member signed in with their own email: the comment shows their picture (2026-11-15). Members.cfc checks both.
					if (structKeyExists(application, "members")) {
						application.members.linkComment(commentId, left(arguments.commenterEmail, 150));
					}
					// A reply that is approved straight away tells the person it answers (2026-10-22); a waiting one does when it's approved.
					if (val(arguments.parentCommentId) gt 0) {
						try { application.blog.comments.sendCommentReplyEmail(commentId); } catch (any cfcatch) {}
					}
					// Member notifications (2026-11-16): the person it replies to and the members following the post, if it is on the page now.
					application.blog.comments.tellMembersAboutComment(val(commentId));

					// ******** Render email to blog owner and potentially to the post subscribers informing them of a new comment ********

					// Create the main email content
					savecontent variable="contentBody" {
						writeOutput('
						<table cellpadding="5" cellspacing="5" border="0" align="left">
							<tr>
								<td>
									<div id="avatar" style="text-align: center;margin:30px 0 0 0; padding:20px 0 20px 0; width: 100%; height: 100%;">
										');
						// The picture shown next to the comment on the site: a signed-in member's own, else their Gravatar (2026-11-15).
						writeOutput('
										<img src="' & encodeForHtmlAttribute(structKeyExists(application, 'members') ? application.members.getCommentEmailPicture(commentId, commenterEmail) : application.Udf.gravatarUrl(commenterEmail)) & '" id="avatar_image" border="0" title="' & encodeForHtmlAttribute(arguments.commenterName) & '" alt="" align="left" style="width:80px; height:80px; object-fit: cover; padding:5px; background:white; border:1px solid ##e4e8af; border-radius: 50%; -moz-border-radius: 50%; -webkit-border-radius: 50%;" />
										');
						if (len(arguments.commenterWebSite)) { writeOutput('<a href="#arguments.commenterWebSite#">'); }
						writeOutput(arguments.commenterName);
						if (len(arguments.commenterWebSite)) { writeOutput('</a>'); }
						writeOutput('
									</div>
								</td>
							</tr>
							<tr>
								<td colspan="2">
									#application.Udf.formatComment(encodeForHTML(arguments.comments))#
								</td>
							</tr>
						</table>
					');
					}

					// Now that we have the content body, pass it to the render component and render the rest of the email
					local.renderEmailArgs = {
						email = application.BlogDbObj.getBlogEmail(),
						emailTitle = "Comment added to #arguments.postTitle#",
						emailTitleLink = "#application.blog.makeLink(arguments.postId)###c#commentId#",
						emailDesc = "#arguments.commenterName# added a comment" & (isTrustedComment ? ' (a trusted commenter: it is already showing)' : ''),
						emailBody = contentBody
					};
					if (application.commentModeration and not isTrustedComment) {
						local.renderEmailArgs.callToActionText = "Approve Comment";
						// The full address (2026-10-22): baseUrl is only the path (eg. /blog), which an email can't open.
						local.renderEmailArgs.callToActionLink = "#application.blogHostUrl#/admin/";
					}
					emailBody = RendererObj.renderEmail(argumentCollection = local.renderEmailArgs);

					/* Email the owner of the blog - not about a comment they wrote themselves while signed in (2026-10-22): it is already
					approved, and the email's Approve Comment button made it look as if it wasn't. */
					if (not application.Udf.isLoggedIn()) {
					UtilsObj.mail(
						to=application.BlogDbObj.getBlogEmail(),
						subject="New comment made by #arguments.commenterName#",
						body=emailBody);
					}

					// Send a response back to the client to determine the messages shown in the popup (only when the email went out).
					response[ "adminEmailedNewComment" ] = not application.Udf.isLoggedIn();

					/* The post's subscribers, if the comment is on the page now (a waiting one, when it's approved): once each, never its
					writer (emailPostSubscribers, 2026-12-10). It has the subscriber's own unsubscribe link, which this email didn't. */
					response[ "newCommentEmailSentToPostSubscribers" ] = application.blog.comments.emailPostSubscribers(val(commentId)) gt 0;

					/* The Subscribe box (2026-12-10): it only marked the comment, and nothing emailed them. Now it subscribes the address to
					this post, with the same confirmation email as the post's Subscribe button when it isn't confirmed yet. Not for a
					signed-in admin. Unticked, addComment stops their emails for this post. */
					if (isBoolean(arguments.subscribe) and arguments.subscribe and not application.Udf.isLoggedIn()) {
						try {
							local.subscribeToken = application.blog.comments.addSubscriber(left(arguments.commenterEmail, 150), arguments.postId);
							if (len(local.subscribeToken) and sendSubscriptionConfirmation(left(arguments.commenterEmail, 150), local.subscribeToken)) {
								response[ "confirmationEmailSent" ] = true;
							}
						} catch (any cfcatch) {
							cflog(file="galaxieBlogErrors", type="error", text=(request.galaxieLogSite ?: "") & "postCommentSubscribe: subscribing the commenter to post #arguments.postId#: #cfcatch.message#");
						}
					}

				} catch (any cfcatch) {
					valid = false;
					if (cfcatch.message eq "Comment blocked for spam.") {
						response[ "errorMessage" ] = "Your comment has been flagged as spam.";
					} else {
						response[ "errorMessage" ] = errorText(cfcatch.message) & ',' & errorText(cfcatch.detail);
					}
				}

			} // cfif arguments.uiInterface eq 'contact'

		} // cfif valid

		if (application.serverProduct eq 'Lucee') {
			// Do not serialize the response
			return response;
		} else {
			// Serialize the response
			serializedResponse = serializeJSON( response );
			// Send the response back to the client.
			return serializedResponse;
		}

	}

	private boolean function sendSubscriptionConfirmation(required string email, required string token) output="false" hint="The double opt-in email (2026-12-10: one copy, for the post's Subscribe button and the comment form's Subscribe box). Sent only when the address isn't confirmed yet; true when it was sent." {
		var emailTitleLink = "";
		var emailBody = "";
		// See if the user has confirmed a prior subscription (there are subscriptions to the blog as well as individual posts)
		if (not len(arguments.token) or application.blog.comments.hasSubscriberBeenVerified(arguments.email)) {
			return false;
		}
		// ************* Render email to new subscriber asking them to double opt in *************
		emailTitleLink = application.blog.getVisitorLink('confirmSubscription=true&token=' & arguments.token);
		emailBody = RendererObj.renderEmail(
			email = arguments.email,
			emailTitle = application.blog.t("email.subscriptionTitle", {blog: application.BlogDbObj.getBlogTitle()}),
			emailTitleLink = emailTitleLink,
			emailDesc = application.blog.t("email.subscriptionDesc", {blog: application.BlogDbObj.getBlogTitle()}),
			emailBody = encodeForHtml(application.blog.t("email.subscriptionBody")),
			callToActionText = application.blog.t("email.subscriptionButton"),
			callToActionLink = emailTitleLink,
			language = application.blog.getPageLanguage()
		);
		// Email the subscriber asking them to confirm
		UtilsObj.mail(
			to=arguments.email,
			subject=application.blog.t("email.subscriptionSubject"),
			body=emailBody);
		return true;
	}

	remote function confirmSubscription(
		required any email="" hint="Pass in the subscribers email address.",
		required any token="" hint="Pass in the user token."
	) returnFormat="json" output="false" hint="Confirms a user subscription to the blog. This is used on the admin interfaces." {

		// Preset the message var
		message = "";

		// Set the default response object.
		response = {};
		response[ "message" ] = "";

		// The csrftoken logic will not work here as the user is not always logged in.

		// Confirm the subscription
		if (len(arguments.email) and len(arguments.token)) {
			confirmSubscription = application.blog.comments.confirmSubscription(
				email = arguments.email,
				token = arguments.token
			);
			if (confirmSubscription) {
				message = " Thank-you for your confirmation.";
			}
		}

		// Prepare the response object.
		response[ "message" ] = message;

		if (application.serverProduct eq 'Lucee') {
			// Do not serialize the response
			return response;
		} else {
			// Serialize the response
			serializedResponse = serializeJSON( response );
			// Send the response back to the client.
			return serializedResponse;
		}

	}

	remote function confirmSubscriptionViaToken(
		required any token="" hint="Pass in the subscription token."
	) returnFormat="json" output="false" hint="Confirms a user subscription to the blog. The confirm subscription email is sent out with just the token and an Ajax request is made to confirm the users subscription once the user clicks on the call to action link." {

		// Preset the message var
		message = "";

		// Set the default response object.
		response = {};
		response[ "message" ] = "";

		// The csrftoken logic will not work here as the user is not always logged in.

		// Confirm the subscription
		if (len(arguments.token)) {
			confirmSubscription = application.blog.comments.confirmSubscriptionViaToken(
				token = arguments.token
			);
			if (confirmSubscription) {
				message = " Thank-you for your confirmation";
			} else {
				message = "Subscription record does not exist";
			}
		} else {
			message = "Invalid token";
		}

		// Prepare the response object.
		response[ "message" ] = message;
		// Return it
		if (application.serverProduct eq 'Lucee') {
			// Do not serialize the response
			return response;
		} else {
			// Serialize the response
			serializedResponse = serializeJSON( response );
			// Send the response back to the client.
			return serializedResponse;
		}

	}

	remote function unSubscribe(
		required any email="" hint="Pass in the subscribers email address.",
		required any token="" hint="Pass in the user token.",
		any postId="" hint="Pass in the postId if unsubscribing to a post."
	) returnFormat="json" output="false" hint="Unsubscribes a user to the blog." {

		// Preset the message var
		message = "";

		// Set the default response object.
		response = {};
		response[ "message" ] = "";

		// The csrftoken logic will not work here as the user is not always logged in.

		// Unsubscribe from a post.
		if (len(arguments.postId)) {
			unSubscribeFromPost = application.blog.comments.unSubscribeFromPost(
				postId = arguments.postId,
				email = arguments.email
			);
			message = "You are now usubscribed from this post.";
		}

		// Unsubscribe from the blog
		if (len(arguments.email) and len(arguments.token)) {
			unsubscribeBlog = application.blog.comments.removeSubscriber(
				email = arguments.email,
				token = arguments.token
			);
			if (unsubscribeBlog) {
				message = " You are now usubscribed.";
			}
		}

		// Prepare the response object.
		response[ "message" ] = message;
		// Return it
		if (application.serverProduct eq 'Lucee') {
			// Do not serialize the response
			return response;
		} else {
			// Serialize the response
			serializedResponse = serializeJSON( response );
			// Send the response back to the client.
			return serializedResponse;
		}

	}

	/****************************************************************************************************
		Reactions
	******************************************************************************************************/

	// Reaction grid functions

	remote function getReactionsForGrid(
		required any csrfToken="",
		required any gridType="kendo" hint="Either kendo or jsGrid",
		// Arguments that may be supplied by the client jsGrid when filters are in place. These arguments are passed through the URL.
		any anonymousUserId="",
		any title="",
		any httpUserAgent="",
		any ipAddressId="",
		any ipAddress="",
		any helpful="",
		any unhelpful="",
		any date=""
	) returnformat="json" output="false" hint="Returns a json array to populate the recent comments grid." {

		// Verify the token
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			// Set the response
			response = false;
			// Return it
			if (application.serverProduct eq 'Lucee') {
				// Do not serialize the response
				return response;
			} else {
				// Serialize the response
				serializedResponse = serializeJSON( response );
				// Send the response back to the client.
				return serializedResponse;
			}
			// Abort the process if the token is not validated.
			abort;
		}

		// Secure this function. This will set a 403 status code and abort the page if the user is not logged in
		secureFunction('AssetEditor,EditComment,EditPost,ReleasePost');

		// The arguments for getReactions (each one only when it is filled in, as the cfinvoke had it).
		local.getReactionsArgs = {};
		// Note: the following options are used on the open source jsGrid. The Kendo commercial grid has client side filtering and these are not used.
		if (arguments.anonymousUserId neq '') {
			local.getReactionsArgs.anonymousUserId = arguments.anonymousUserId;
		}
		if (arguments.title neq '') {
			local.getReactionsArgs.postTitle = arguments.title;
		}
		if (arguments.httpUserAgent neq '') {
			local.getReactionsArgs.httpUserAgent = arguments.httpUserAgent;
		}
		if (arguments.ipAddressId neq '') {
			local.getReactionsArgs.ipAddressId = arguments.ipAddressId;
		}
		if (arguments.ipAddress neq '') {
			local.getReactionsArgs.ipAddress = arguments.ipAddress;
		}
		if (arguments.helpful neq '') {
			local.getReactionsArgs.helpful = arguments.helpful;
		}
		if (arguments.unhelpful neq '') {
			local.getReactionsArgs.unhelpful = arguments.unhelpful;
		}
		Data = application.blog.comments.getReactions(argumentCollection = local.getReactionsArgs);

		// Return the data as a json object.
		local.jsonArgs = {
			hqlQueryObj = Data,
			includeTotal = "false",
			// When we use server side paging, we need to override the total and specify a new total which is the sum of the entire query.
			overRideTotal = "false",
			newTotal = ""
		};
		// The Kendo grid is not using the data handle, the jsGrid does.
		if (gridType eq 'jsGrid') {
			// The includeDataHandle is used when the format is json (or jsonp), however, the data handle is not included when you want to make a javascript object embedded in the page.
			local.jsonArgs.includeDataHandle = "true";
			// If the data handle is not used, this can be left blank. If you are going to use a service on the cfc, typically, the value would be 'data'.
			local.jsonArgs.dataHandleName = "data";
		} else {
			local.jsonArgs.includeDataHandle = "false";
			local.jsonArgs.dataHandleName = "";
		}
		// Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee.
		if (application.serverProduct eq 'Lucee') {
			local.jsonArgs.serializeData = "false";
		}
		jsonString = jsonArray.convertHqlQuery2JsonStruct(argumentCollection = local.jsonArgs);

		// Return the json string.
		return jsonString;

	}

	remote function deleteReactionViaJsGrid(
		required any csrfToken="" hint="Pass in the csrfToken",
		required any postRatingId hint="Pass in the Post Rating Id"
	) returnformat="json" output="false" hint="Deletes a reaction via the jsGrid." {

		// Verify the csrftoken.
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			// Set the response
			response = "Invalid token";
			// Return it
			if (application.serverProduct eq 'Lucee') {
				// Do not serialize the response
				return response;
			} else {
				// Serialize the response
				serializedResponse = serializeJSON( response );
				// Send the response back to the client.
				return serializedResponse;
			}
			// Abort further processing
			abort;
		}

		// Secure this function. This will abort the page and set a 403 status code if the user is not logged in
		secureFunction('EditComment,EditPost,ReleasePost');

		transaction {

			// Update the database.
			// Load the post rating entity.
			PostRatingDbObj = entityLoad("PostRating", { PostRatingId = arguments.postRatingId }, "true" );
			// Remove the postRef so that we don't get a constraint errors
			PostRatingDbObj.setPostRef(javaCast("null",""));
			// And the anonymous user ref
			PostRatingDbObj.setAnonymousUserRef(javaCast("null",""));
			// Delete it
			EntityDelete(PostRatingDbObj);

		}

		// Set the response
		response = arguments.postRatingId;
		// Return it
		if (application.serverProduct eq 'Lucee') {
			// Do not serialize the response
			return response;
		} else {
			// Serialize the response
			serializedResponse = serializeJSON( response );
			// Send the response back to the client.
			return serializedResponse;
		}
	}

	private string function getReactionVisitorId() output="false" hint="Returns the anonymous user id of the current visitor, or an empty string if the visitor is not known. The visitor is identified by the gauid cookie that the visitor tracking sets. The id must come from the cookie and not from the page: the post html is cached and shared by all visitors, so anything that is embedded in it belongs to whoever viewed the post first." {

		if (structKeyExists(cookie, "gauid") and isNumeric(cookie.gauid) and not isNull(entityLoadByPK("AnonymousUser", cookie.gauid))) {
			return int(cookie.gauid);
		}

		return "";
	}

	remote function getPostReactionState(
		// Not required (2026-11-19): a bot calling this with no post got an error each time (33 on GA in a day); now it gets zeros.
		any postId=""
	) returnformat="json" output="false" hint="Returns the total likes and dislikes of a post and how the current visitor voted. This is requested by the post page after it loads, as the post html is cached and can't contain anything that is specific to the visitor." {

		var response = { "likes": 0, "dislikes": 0, "myVote": "" };
		var visitorId = "";
		var myVotes = "";

		if (isNumeric(arguments.postId)) {
			response["likes"] = application.blog.comments.getPostLikeCount(arguments.postId);
			response["dislikes"] = application.blog.comments.getPostDislikeCount(arguments.postId);
			// How did this visitor vote? myVotes returns a list separated by an underscore (likes_dislikes)
			visitorId = getReactionVisitorId();
			if (len(visitorId)) {
				myVotes = application.blog.comments.myVotes(arguments.postId, visitorId);
				if (listGetAt(myVotes, 1, "_") gt 0) {
					response["myVote"] = "like";
				} else if (listGetAt(myVotes, 2, "_") gt 0) {
					response["myVote"] = "dislike";
				}
			}
		}

		if (application.serverProduct eq 'Lucee') {
			// Do not serialize the response
			return response;
		} else {
			// Serialize the response and send it back to the client.
			return serializeJSON( response );
		}

	}

	remote function saveReaction(
		// Not required (2026-11-19), as getPostReactionState: a call with no post saves nothing.
		any postId="",
		any anonymousUserId="" hint="Ignored. The visitor comes from the gauid cookie.",
		any selectedId=""
	) returnformat="json" output="false" hint="Saves a user reaction (like/dislike). The visitor is identified by the gauid cookie and not by the anonymousUserId argument, which is only accepted for the pages that were cached before this change (the post html is cached, and the id in it belongs to whoever viewed the post first)." {

		var success = 0;
		var visitorId = getReactionVisitorId();

		// Set the default response object.
		response = {};

		// Save the vote if we know who is voting.
		if (len(visitorId) and isNumeric(arguments.postId) and listFindNoCase("like,dislike", arguments.selectedId)) {
			success = application.blog.comments.saveReaction(
				postId = arguments.postId,
				anonymousUserId = visitorId,
				selectedId = arguments.selectedId
			);
		}

		// Create a JSON response to send back to the client
		if (success eq 1) {
			// Note: using cfset response["data"] = x will create a handle. We don't want this here
			if (arguments.selectedId eq 'like') {
				response = [{ "like": 1, "dislike": 0 }];
			} else {
				response = [{ "like": 0, "dislike": 1 }];
			}
		} else {
			response = [{ "like": 0, "dislike": 0 }];
		}

		// Return it
		if (application.serverProduct eq 'Lucee') {
			// Do not serialize the response
			return response;
		} else {
			// Serialize the response
			serializedResponse = serializeJSON( response );
			// Send the response back to the client.
			return serializedResponse;
		}

	}

	// Comment reactions (2026-11-16, owner): thumbs up and down on comments. See models/CommentReactions.cfc.
remote function getCommentReactions(any postId="0") returnformat="json" output="false" hint="Every comment of a post that has reactions: { commentId: { up, down, mine, names, namedUp } }, and me: { signedIn, member, named } - whether a like from this visitor shows their name (for the notice by the buttons). Asked once per post after the page loads (the comment html is cached)." {
		var response = {};
		var reactions = "";
		var member = {};
		try {
			if (isNumeric(arguments.postId)) {
				reactions = createObject("component", application.modelsComponentPath & ".CommentReactions").init();
				response = reactions.getForPost(val(arguments.postId), getReactionVisitorId());
				member = reactionMember();
				// member (2026-12-07): a signed-in member, who has My account; the blog's author signed in to the admin site is signedIn but not a member.
				response["me"] = { "signedIn": not structIsEmpty(member) or val(reactionAdminUserId()) gt 0, "member": not structIsEmpty(member), "named": false, "namesOn": reactions.namesOn() };
				if (reactions.namesOn()) {
					if (not structIsEmpty(member)) {
						response["me"]["named"] = len(trim(member.name ?: "")) gt 0 and reactions.getShowName(member.memberId);
					} else if (reactionAdminUserId() gt 0) {
						response["me"]["named"] = true;
					}
				}
			}
		} catch (any cfcatch) {
			cflog(file="galaxieBlogErrors", type="warning", text=(request.galaxieLogSite ?: "") & "Comments.getCommentReactions: #cfcatch.message#");
			response = {};
		}
		cfheader(name="Cache-Control", value="no-store");
		return reactionAnswer(response);
	}

	remote function saveCommentReaction(any commentId="0", any vote="0", any postId="0") returnformat="json" output="false" hint="A visitor's thumbs up (vote=1) or down (vote=-1) on a comment; the same again takes it back. POST only; the visitor comes from the gauid cookie, and the signed-in member (or the blog's author) is kept with it for Liked by. { success, up, down, mine, names, namedUp }." {
		var response = { "success": false, "up": 0, "down": 0, "mine": 0 };
		var visitor = getReactionVisitorId();
		var member = {};
		var reactions = "";
		var all = {};
		try {
			if (cgi.request_method eq "POST" and len(visitor) and isNumeric(arguments.commentId) and listFind("1,-1", arguments.vote)) {
				member = reactionMember();
				reactions = createObject("component", application.modelsComponentPath & ".CommentReactions").init();
				response = reactions.vote(val(arguments.commentId), val(visitor), val(arguments.vote),
					structIsEmpty(member) ? 0 : val(member.memberId), structIsEmpty(member) ? reactionAdminUserId() : 0);
				// The names again, so the line under the comment changes at once.
				if (response.success and isNumeric(arguments.postId) and val(arguments.postId) gt 0) {
					all = reactions.getForPost(val(arguments.postId), visitor);
					if (structKeyExists(all, toString(int(arguments.commentId)))) {
						response["names"] = all[toString(int(arguments.commentId))].names;
						response["namedUp"] = all[toString(int(arguments.commentId))].namedUp;
					} else {
						response["names"] = [];
						response["namedUp"] = 0;
					}
				}
			}
		} catch (any cfcatch) {
			cflog(file="galaxieBlogErrors", type="warning", text=(request.galaxieLogSite ?: "") & "Comments.saveCommentReaction: #cfcatch.message#");
		}
		return reactionAnswer(response);
	}

	remote function memberReactions(any csrf="") returnformat="json" output="false" hint="My account > My reactions: { success, comments, posts, showName, namesOn } for the signed-in member. POST with the member's csrf." {
		var response = { "success": false };
		var member = {};
		try {
			if (cgi.request_method eq "POST" and structKeyExists(application, "members") and application.members.checkCsrfToken(arguments.csrf)) {
				member = application.members.getCurrentMember();
				if (not structIsEmpty(member)) {
					response = createObject("component", application.modelsComponentPath & ".CommentReactions").init().getForMember(val(member.memberId), getReactionVisitorId());
					response["success"] = true;
				}
			}
		} catch (any cfcatch) {
			cflog(file="galaxieBlogErrors", type="warning", text=(request.galaxieLogSite ?: "") & "Comments.memberReactions: #cfcatch.message#");
			response = { "success": false };
		}
		cfheader(name="Cache-Control", value="no-store");
		return reactionAnswer(response);
	}

	remote function memberRemoveReaction(any csrf="", any kind="", any id="0") returnformat="json" output="false" hint="My reactions: the signed-in member takes back a like. kind = comment or post. { success }." {
		var response = { "success": false };
		var member = {};
		try {
			if (cgi.request_method eq "POST" and structKeyExists(application, "members") and application.members.checkCsrfToken(arguments.csrf)
				and listFind("comment,post", arguments.kind) and isNumeric(arguments.id)) {
				member = application.members.getCurrentMember();
				if (not structIsEmpty(member)) {
					response["success"] = createObject("component", application.modelsComponentPath & ".CommentReactions").init().removeForMember(val(member.memberId), getReactionVisitorId(), arguments.kind, val(arguments.id));
				}
			}
		} catch (any cfcatch) {
			cflog(file="galaxieBlogErrors", type="warning", text=(request.galaxieLogSite ?: "") & "Comments.memberRemoveReaction: #cfcatch.message#");
		}
		return reactionAnswer(response);
	}

	remote function memberSetLikeName(any csrf="", any show="") returnformat="json" output="false" hint="My reactions: whether the signed-in member's name shows on the comments they like (show = 1 or 0). Changes their past likes too. { success, showName }." {
		var response = { "success": false };
		var member = {};
		var reactions = "";
		try {
			if (cgi.request_method eq "POST" and structKeyExists(application, "members") and application.members.checkCsrfToken(arguments.csrf) and listFind("0,1", arguments.show)) {
				member = application.members.getCurrentMember();
				if (not structIsEmpty(member)) {
					reactions = createObject("component", application.modelsComponentPath & ".CommentReactions").init();
					reactions.setShowName(val(member.memberId), arguments.show eq "1");
					response = { "success": true, "showName": reactions.getShowName(val(member.memberId)) };
				}
			}
		} catch (any cfcatch) {
			cflog(file="galaxieBlogErrors", type="warning", text=(request.galaxieLogSite ?: "") & "Comments.memberSetLikeName: #cfcatch.message#");
		}
		return reactionAnswer(response);
	}

	remote function saveCommentLikeNames(any csrfToken="", any on="") returnformat="json" output="false" hint="Blog Options > Member Accounts: show names on comment likes (on = 1 or 0). Saved when Blog Options is saved; an administrator who can edit the blog options only. { success }." {
		var response = { "success": false };
		try {
			if (cgi.request_method eq "POST" and listFind("0,1", arguments.on) and len(trim(arguments.csrfToken)) and CSRFVerifyToken(trim(arguments.csrfToken), "admin")
				and application.Udf.isLoggedIn() and structKeyExists(session, "capabilityList") and listFindNoCase(session.capabilityList, "EditServerSetting")) {
				createObject("component", application.modelsComponentPath & ".CommentReactions").init().setNamesOn(arguments.on eq "1");
				response["success"] = true;
			}
		} catch (any cfcatch) {
			cflog(file="galaxieBlogErrors", type="warning", text=(request.galaxieLogSite ?: "") & "Comments.saveCommentLikeNames: #cfcatch.message#");
		}
		return reactionAnswer(response);
	}

	/****************************************************************************************************
		Comment editing (2026-12-12, owner): see models/CommentEdits.cfc.
	******************************************************************************************************/

	remote function getCommentEditState(any postId="0") returnformat="json" output="false" hint="Who may edit which comments of a post, for the post page after it loads (the comment html is cached): { admin, minutes, comments: { commentId: seconds left } }." {
		var response = { "admin": false, "minutes": 0, "comments": {} };
		try {
			if (isNumeric(arguments.postId) and val(arguments.postId) gt 0) {
				response = commentEdits().getStateForPost(val(arguments.postId));
			}
		} catch (any cfcatch) {
			cflog(file="galaxieBlogErrors", type="warning", text=(request.galaxieLogSite ?: "") & "Comments.getCommentEditState: #cfcatch.message#");
			response = { "admin": false, "minutes": 0, "comments": {} };
		}
		cfheader(name="Cache-Control", value="no-store");
		return reactionAnswer(response);
	}

	remote function memberEditComment(any csrf="", any commentId="0", any comment="") returnformat="json" output="false" hint="A signed-in member changes their own comment, within the time Blog Options allows. POST with the member's csrf; the text comes past Global Script Protection like a new comment's (bypassScriptProtection). { success, message, moderated, html, edited, editedDate, editedTime, unchanged }. The messages are in the page's language (the X-Galaxie-Language header)." {
		var response = { "success": false, "message": application.blog.t("comments.notSaved") };
		var edits = "";
		var newText = "";
		var saved = {};
		try {
			if (cgi.request_method neq "POST" or not structKeyExists(application, "members") or not application.members.checkCsrfToken(arguments.csrf)) {
				response.message = application.blog.t("editComment.error.sessionEnded");
			} else if (not isNumeric(arguments.commentId)) {
				response.message = application.blog.t("editComment.notFound");
			} else {
				newText = application.Udf.unpackFromBrowser(arguments.comment);
				edits = commentEdits();
				saved = edits.saveMemberEdit(val(arguments.commentId), newText);
				response = { "success": saved.success, "message": saved.message, "moderated": saved.moderated, "html": saved.html, "edited": saved.edited ?: "", "editedDate": saved.editedDate ?: "", "editedTime": saved.editedTime ?: "", "unchanged": saved.unchanged ?: false };
				// The owner hears about an edit that has to be approved again, like a new comment.
				if (saved.success and saved.moderated) {
					try {
						emailOwnerAboutEdit(val(arguments.commentId), saved);
					} catch (any mailError) {
						cflog(file="galaxieBlogErrors", type="warning", text=(request.galaxieLogSite ?: "") & "Comments.memberEditComment: the owner's email about comment #val(arguments.commentId)#: #mailError.message#");
					}
				}
			}
		} catch (any cfcatch) {
			cflog(file="galaxieBlogErrors", type="error", text=(request.galaxieLogSite ?: "") & "Comments.memberEditComment: #cfcatch.message# #cfcatch.detail#");
			response = { "success": false, "message": application.blog.t("comments.notSaved") };
		}
		cfheader(name="Cache-Control", value="no-store");
		return reactionAnswer(response);
	}

	remote function adminEditComment(any csrfToken="", any commentId="0", any comment="", any approve="false" hint="Save and Approve: approve the comment too, if it is waiting.") returnformat="json" output="false" hint="An admin changes a comment's text in the Edit Comment window (the post page's Edit button, or Edit in the Comments grid). The text comes past Global Script Protection (bypassScriptProtection) and is kept as Markdown, like a new comment. { success, message, html, approved }." {
		var response = { "success": false, "message": "Your change couldn't be saved. Please try again." };
		var saved = {};
		secureFunction('EditComment,EditPost');
		try {
			if (cgi.request_method neq "POST" or not verifyCsrfToken(arguments.csrfToken)) {
				response.message = "Your session has ended. Reload the page and try again.";
			} else if (not isNumeric(arguments.commentId)) {
				response.message = "That comment wasn't found.";
			} else {
				saved = commentEdits().saveAdminEdit(val(arguments.commentId), application.Udf.unpackFromBrowser(arguments.comment));
				response = { "success": saved.success, "message": saved.message, "moderated": false, "html": saved.html, "edited": "", "approved": false };
				// Save and Approve (2026-12-21, owner): the same way the grid's Save does it, with its emails and the post's cached list.
				if (saved.success and isBoolean(arguments.approve) and arguments.approve and commentEdits().isWaiting(val(arguments.commentId))) {
					updateCommentViaKendoGrid(csrfToken = arguments.csrfToken, models = serializeJSON([ { "CommentId": val(arguments.commentId), "Approved": true } ]));
					response["approved"] = entityLoadByPK("Comment", javacast("int", val(arguments.commentId))).getApproved() eq true;
					response["success"] = response["approved"];
					response["message"] = response["approved"] ? "The comment is approved." : "Your text is saved, but the comment couldn't be approved. Try Approved in the Comments grid.";
				}
			}
		} catch (any cfcatch) {
			cflog(file="galaxieBlogErrors", type="error", text=(request.galaxieLogSite ?: "") & "Comments.adminEditComment: #cfcatch.message# #cfcatch.detail#");
			response = { "success": false, "message": "Your change couldn't be saved. Please try again." };
		}
		cfheader(name="Cache-Control", value="no-store");
		return reactionAnswer(response);
	}

	remote function saveCommentEditMinutes(any csrfToken="", any minutes="") returnformat="json" output="false" hint="Blog Options > Member Accounts > Edit comments: how many minutes members can change their comment (0 = they can't). Saved when Blog Options is saved; an administrator who can edit the blog options only. { success, minutes }." {
		var response = { "success": false };
		try {
			if (cgi.request_method eq "POST" and isNumeric(arguments.minutes) and arguments.minutes gte 0 and len(trim(arguments.csrfToken)) and CSRFVerifyToken(trim(arguments.csrfToken), "admin")
				and application.Udf.isLoggedIn() and structKeyExists(session, "capabilityList") and listFindNoCase(session.capabilityList, "EditServerSetting")) {
				commentEdits().setWindowMinutes(int(arguments.minutes));
				response = { "success": true, "minutes": commentEdits().getWindowMinutes() };
			}
		} catch (any cfcatch) {
			cflog(file="galaxieBlogErrors", type="warning", text=(request.galaxieLogSite ?: "") & "Comments.saveCommentEditMinutes: #cfcatch.message#");
		}
		return reactionAnswer(response);
	}

	private any function commentEdits() output="false" {
		return createObject("component", application.modelsComponentPath & ".CommentEdits").init();
	}

	private void function emailOwnerAboutEdit(required numeric commentId, required struct saved) output="false" hint="Tells the owner that a member changed their comment and it is waiting for approval again." {
		var postTitle = "";
		var contentBody = "";
		var emailBody = "";
		var post = entityLoadByPK("Comment", arguments.commentId).getPostRef();
		postTitle = post.getTitle();
		savecontent variable="contentBody" {
			writeOutput('
			<table cellpadding="5" cellspacing="5" border="0" align="left">
				<tr>
					<td>' & encodeForHtml(arguments.saved.name ?: "") & ' (' & encodeForHtml(arguments.saved.email ?: "") & ') changed their comment. It is hidden until you approve it again.</td>
				</tr>
				<tr>
					<td>' & arguments.saved.html & '</td>
				</tr>
			</table>
			');
		}
		emailBody = RendererObj.renderEmail(
			email = application.BlogDbObj.getBlogEmail(),
			emailTitle = "Comment changed on " & postTitle,
			emailTitleLink = "#application.blog.makeLink(post.getPostId())###c#arguments.commentId#",
			emailDesc = encodeForHtml(arguments.saved.name ?: "") & " changed their comment",
			emailBody = contentBody,
			callToActionText = "Approve Comment",
			callToActionLink = "#application.blogHostUrl#/admin/"
		);
		UtilsObj.mail(
			to = application.BlogDbObj.getBlogEmail(),
			subject = "Comment changed by #arguments.saved.name ?: ''#",
			body = emailBody);
	}

	// The signed-in member, or an empty struct (comment reactions, 2026-12-07).
	private struct function reactionMember() output="false" {
		try {
			if (structKeyExists(application, "members")) {
				return application.members.getCurrentMember();
			}
		} catch (any cfcatch) {
		}
		return {};
	}

	// The blog's author or administrator, when signed in to the admin site in this browser: 0 otherwise.
	private numeric function reactionAdminUserId() output="false" {
		try {
			if (application.Udf.isLoggedIn() and structKeyExists(session, "userId") and isNumeric(session.userId)) {
				return int(session.userId);
			}
		} catch (any cfcatch) {
		}
		return 0;
	}

	private any function reactionAnswer(required struct response) output="false" {
		if (application.serverProduct eq 'Lucee') {
			return arguments.response;
		} else {
			return serializeJSON(arguments.response);
		}
	}

	/****************************************************************************************************
		Subscriber Grid
	******************************************************************************************************/

	remote function getSubscribersForGrid(
		required any csrfToken="",
		any gridType="kendo",
		any ipAddressId="",
		any subscriberName="",
		any subscriberEmail="",
		any subscriberToken="",
		any subscribeAll="true",
		any verifiedOnly="",
		// This is a duplicate of verified only and used by the grid which requires the actual db column name
		any subscriberVerified="",
		// Unused argument needed after CF update in June of 2025
		any date=""
	) returnformat="json" output="false" hint="Returns a json array to populate the subscribers grid." {

		// If the SubscriberVerified column is filled out, change the value of the verifiedOnly local variable
		if (len(arguments.subscriberVerified)) {
			arguments.verifiedOnly = arguments.subscriberVerified;
		}

		// Verify the token
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			if (application.serverProduct eq 'Lucee') {
				// Do not serialize the response
				return false;
			} else {
				// Serialize the response
				serializedResponse = serializeJSON( false );
				// Send the response back to the client.
				return serializedResponse;
			}
			// Abort the process if the token is not validated.
			abort;
		}

		// Secure this function. This will abort the page and set a 403 status code if the user is not logged in
		secureFunction('EditSubscriber');

		// Get the categories, don't  use the cached values.
		Data = application.blog.comments.getSubscriber(
			ipAddressId = arguments.ipAddressId,
			subscriberName = arguments.subscriberName,
			subscriberEmail = arguments.SubscriberEmail,
			subscriberToken = arguments.subscriberToken,
			verifiedOnly = arguments.verifiedOnly,
			subscribeAll = arguments.subscribeAll
		);

		// Return the data as a json object.
		// Return the data as a json object.
		local.jsonArgs = {
			hqlQueryObj = Data,
			includeTotal = "false",
			// When we use server side paging, we need to override the total and specify a new total which is the sum of the entire query.
			overRideTotal = "false",
			newTotal = ""
		};
		// The Kendo grid is not using the data handle, the jsGrid does.
		if (gridType eq 'jsGrid') {
			// The includeDataHandle is used when the format is json (or jsonp), however, the data handle is not included when you want to make a javascript object embedded in the page.
			local.jsonArgs.includeDataHandle = "true";
			// If the data handle is not used, this can be left blank. If you are going to use a service on the cfc, typically, the value would be 'data'.
			local.jsonArgs.dataHandleName = "data";
		} else {
			local.jsonArgs.includeDataHandle = "false";
			local.jsonArgs.dataHandleName = "";
		}
		// Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee.
		if (application.serverProduct eq 'Lucee') {
			local.jsonArgs.serializeData = "false";
		}
		jsonString = jsonArray.convertHqlQuery2JsonStruct(argumentCollection = local.jsonArgs);

		// Return the json string.
		return jsonString;

	}

	remote function updateSubscriberViaJsGrid(
		required any csrfToken="" hint="Pass in the csrfToken",
		numeric subscriberId,
		string subscriberEmail,
		string subscriberToken,
		boolean subscriberVerified,
		boolean subscribeAll,
		string date="" // Sent by the jsGrid. Adobe ColdFusion refuses an argument that isn't declared (2026-12-02).
	) returnformat="json" output="false" hint="Updates the subscriber via the jsGrid." {

		param name="error" type="boolean" default="false";
		param name="errorMessage" type="string" default="";

		// See if the subscriber email and token exists before proceeding.
		getSubscriberEmail = application.blog.comments.getSubscriber(
			subscriberEmail = arguments.subscriberEmail
		);
		getSubscriberToken = application.blog.comments.getSubscriber(
			subscriberToken = arguments.subscriberToken
		);

		// Validate the data
		// Verify the csrftoken.
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			error = true;
			errorMessage = errorMessage & "<li>Invalid token</li>";
		}
		if (arrayLen(getSubscriberToken) and getSubscriberToken[1]["SubscriberToken"] neq arguments.subscriberToken) {
			error = true;
			errorMessage = errorMessage & "<li>Subscriber token does not match</li>";
		}

		if (not error) {

			// Secure this function. This will abort the page and set a 403 status code if the user is not logged in
			secureFunction('EditSubscriber');

			transaction {

				// Update the database.
				// Load the entity.
				SubscriberDbObj = entityLoad("Subscriber", { SubscriberId = arguments.subscriberId }, "true" );
				// Set the values
				SubscriberDbObj.setSubscriberEmail( arguments.subscriberEmail );
				SubscriberDbObj.setSubscriberToken( arguments.subscriberToken );
				SubscriberDbObj.setSubscriberVerified( arguments.subscriberVerified );
				// Save it
				EntitySave(SubscriberDbObj);

			}

			//For the jsGrid, we need to return: updatedItem: 1 (ie the primary key)
			response[ "success" ] = true;
			response[ "subscriberId" ] = arguments.subscriberId;

		} else { // cfif application.Udf.isLoggedIn()
			response[ "success" ] = false;
			response[ "errorMessage" ] = errorMessage;
		}

		// Return it
		if (application.serverProduct eq 'Lucee') {
			// Do not serialize the response
			return response;
		} else {
			// Serialize the response
			serializedResponse = serializeJSON( response );
			// Send the response back to the client.
			return serializedResponse;
		}

	}

	remote function deleteSubscriberViaKendoGrid(
		required any csrfToken="" hint="Pass in the csrfToken",
		/* Note: when using the Kendo grid, the incoming string arguments will be like so:
		models: [{"Hide":false,"PostUuid":"23B17AD3-B14A-1408-C282B3B6C49B0AC0","Comment":"test 3","UserName":null,"Approved":true,"Promote":false,"Subscribe":false,"Remove":false,"CommenterWebsite":"http://www.gregoryalexander.com","PostTitle":"test","PostId":13,"DatePosted":"August, 25 2020 23:44:00","Spam":false,"CommentId":32,"CommentUuid":"9F051589-CF87-E1AF-D2505B6B468293C4","CommenterFullName":"Gregory Alexander","CommenterEmail":"pat@example.com","Moderated":false,"PostAlias":"test"}]  */
		required string models="" hint="This argument is bound to the model of the kendo grid. The models is a json string that is sent to this function via ajax whenever a change has been made to the grid. Query kendo grid model or look at the comments in this function for clarification."
	) returnformat="json" output="false" hint="Deletes subscribers from the Kendo grid, one row at a time through deleteSubscriberViaJsGrid." {

		// Verify the csrftoken.
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') {
				// Do not serialize the response
				return response;
			} else {
				// Serialize the response
				serializedResponse = serializeJSON( response );
				// Send the response back to the client.
				return serializedResponse;
			}
			// Abort further processing
			abort;
		}

		// Secure this function. This will abort the page and set a 403 status code if the user is not logged in
		secureFunction('EditSubscriber');

		// Remove the models in the string
		thisStr = replaceNoCase(models, 'models=', '', 'one');
		// Decode the string and make it into an array
		thisStr = urlDecode(thisStr);
		// Use the deserialize function to get at the underlying data.
		thisStruct = deserializeJson(thisStr, false);

		/* 2026-10-24: this used to be a copy of the comments grid's version (it loaded a Comment by CommentId, or flagged a
		column nothing reads), so deleting a subscriber from the Kendo grid never worked. Each row now goes through deleteSubscriberViaJsGrid,
		which the jsGrid has always used. */
		for (i in thisStruct) {
			if (structKeyExists(i, "SubscriberId") and isNumeric(i["SubscriberId"])) {
				deleteSubscriberViaJsGrid(csrfToken=arguments.csrfToken, subscriberId=i["SubscriberId"]);
			}
		}

    	jsonString = []; // '{"data":null}',

		return jsonString;
	}

	remote function deleteSubscriberViaJsGrid(
		required any csrfToken="" hint="Pass in the csrfToken",
		required any subscriberId hint="Pass in the subscriberId"
	) returnformat="json" output="false" hint="Deletes a subscriber via the jsGrid." {

		// Verify the csrftoken.
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {

			// Set the response
			response = "Invalid token";
			// Return it
			if (application.serverProduct eq 'Lucee') {
				// Do not serialize the response
				return response;
			} else {
				// Serialize the response
				serializedResponse = serializeJSON( response );
				// Send the response back to the client.
				return serializedResponse;
			}
			// Abort processing
			abort;
		}

		// Secure this function. This will abort the page and set a 403 status code if the user is not logged in
		secureFunction('EditSubscriber');

			/* The subscriber and the posts they follow (2026-12-10). It called setPostRef, which Subscriber doesn't have, so Delete stopped
			with an error; and entityDelete would cascade to the posts they follow. */
			if (isValid("integer", arguments.subscriberId)) {
				transaction {
					application.blog.comments.deleteSubscriberById(arguments.subscriberId);
				}
			}
			// Set the response
			response = arguments.subscriberId;
			// Return it
			if (application.serverProduct eq 'Lucee') {
				// Do not serialize the response
				return response;
			} else {
				// Serialize the response
				serializedResponse = serializeJSON( response );
				// Send the response back to the client.
				return serializedResponse;
			}

	}

	/*****************************************************************************************************
		Comment grid functions
	******************************************************************************************************/

	remote function getCommentsForGrid(
		required any csrfToken="",
		required any gridType="kendo" hint="Either Kendo or jsGrid",
		required any commentType="all" hint="Either recent or all",
		// Arguments that may be supplied by the client jsGrid when filters are in place. These arguments are passed through the URL.
		any commenterFullName="",
		any commenterFullNameLike="",
		any postTitle="",
		any datePosted="",
		any comment="",
		any approved=""
	) returnformat="json" output="false" hint="Returns a json array to populate the recent comments grid." {

		// Verify the token
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			// Set the response
			response = false;
			// Return it
			if (application.serverProduct eq 'Lucee') {
				// Do not serialize the response
				return response;
			} else {
				// Serialize the response
				serializedResponse = serializeJSON( response );
				// Send the response back to the client.
				return serializedResponse;
			}
			// Abort the process if the token is not validated.
			abort;
		}

		// Secure this function. This will set a 403 status code and abort the page if the user is not logged in
		secureFunction('AssetEditor,EditComment,EditPost,ReleasePost');

		// The arguments for getComments (each one only when it applies, as the cfinvoke had it).
		local.getCommentsArgs = {};
		// Get either the new comments (where approved is either 0 or null) or all comments depending upon the comment type URL arg.
		if (arguments.commentType eq 'recentComments') {
			// Get recent comments
			local.getCommentsArgs.new = "1";
		}
		// Note: the following options are used on the open source jsGrid. The Kendo commercial grid has client side filtering and these are not used.
		if (arguments.CommenterFullNameLike neq '') {
			local.getCommentsArgs.commenterFullNameLike = arguments.commenterFullNameLike; // 2026-11-22: passed commenterFullName
		}
		if (arguments.PostTitle neq '') {
			local.getCommentsArgs.postTitle = arguments.postTitle;
		}
		if (arguments.DatePosted neq '') {
			local.getCommentsArgs.datePosted = arguments.datePosted;
		}
		if (arguments.Comment neq '') {
			local.getCommentsArgs.commentLike = arguments.comment;
		}
		if (arguments.approved neq '') {
			local.getCommentsArgs.approved = arguments.approved;
		}
		Data = application.blog.comments.getComments(argumentCollection = local.getCommentsArgs);
		// Where each comment is on the blog, for the grids' Open button (2026-12-21). Empty when visitors can't see it.
		for (local.commentRow in Data) {
			// An old comment with no Approved value is on the post, so it shows as approved.
			local.commentRow["Approved"] = application.blog.comments.countsAsApproved(local.commentRow);
			local.commentRow["CommentLink"] = application.blog.comments.getShownLink(local.commentRow);
		}

		// Return the data as a json object.
		local.jsonArgs = {
			hqlQueryObj = Data,
			includeTotal = "false",
			// When we use server side paging, we need to override the total and specify a new total which is the sum of the entire query.
			overRideTotal = "false",
			newTotal = ""
		};
		// The Kendo grid is not using the data handle, the jsGrid does.
		if (gridType eq 'jsGrid') {
			// The includeDataHandle is used when the format is json (or jsonp), however, the data handle is not included when you want to make a javascript object embedded in the page.
			local.jsonArgs.includeDataHandle = "true";
			// If the data handle is not used, this can be left blank. If you are going to use a service on the cfc, typically, the value would be 'data'.
			local.jsonArgs.dataHandleName = "data";
		} else {
			local.jsonArgs.includeDataHandle = "false";
			local.jsonArgs.dataHandleName = "";
		}
		// Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee.
		if (application.serverProduct eq 'Lucee') {
			local.jsonArgs.serializeData = "false";
		}
		jsonString = jsonArray.convertHqlQuery2JsonStruct(argumentCollection = local.jsonArgs);

		// Return the json string.
		return jsonString;

	}

	remote function updateCommentViaJsGrid(
		required any csrfToken="" hint="Pass in the csrfToken",
		required numeric commentId hint="Pass in the commentId",
		required boolean approved hint="Is this comment approved?"
	) returnformat="json" output="false" hint="Updates the comments via the jsGrid." {

		// Verify the csrftoken.
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			// Set the response
			response = "Invalid token";
			// Return it
			if (application.serverProduct eq 'Lucee') {
				// Do not serialize the response
				return response;
			} else {
				// Serialize the response
				serializedResponse = serializeJSON( response );
				// Send the response back to the client.
				return serializedResponse;
			}
			// Abort further processing
			abort;
		}

		// Secure this function. This will abort the page and set a 403 status code if the user is not logged in
		secureFunction('EditComment,EditPost');

		transaction {

			// Update the database.
			// Load the comment entity.
			// An old comment with no Approved value was on the page already (2026-12-21).
			local.wasApproved = application.blog.comments.hasNoApprovedValue(arguments.commentId);
			CommentDbObj = entityLoad("Comment", { CommentId = arguments.commentId }, "true" );
			local.wasApproved = local.wasApproved or CommentDbObj.getApproved() eq true;
			// Set the approved column
			CommentDbObj.setApproved( "#arguments.approved#" );
			// Save it
			EntitySave(CommentDbObj);

		}
		// The post's cached comment list (2026-10-29): an approved comment was counted but not listed until the cache was cleared.
		try { application.blog.flushGalaxieCache(type = "comment", postId = CommentDbObj.getPostRef().getPostId()); } catch (any cfcatch) {}
		// A reply just approved tells the person it answers (2026-10-22).
		if (isBoolean(arguments.approved) and arguments.approved and not local.wasApproved) {
			// The events (2026-11-22).
			try { application.blog.hooks.announce("comment.approved", { "commentId": val(arguments.commentId), "postId": val(CommentDbObj.getPostRef().getPostId())}); } catch (any hookError) {}
			try { application.blog.comments.sendCommentReplyEmail(val(arguments.commentId)); } catch (any cfcatch) {}
			// Member notifications (2026-11-16): its writer (approved), the person it replies to, and the post's followers.
			application.blog.comments.tellMembersAboutComment(val(arguments.commentId), true);
		}

		// Email the post subscribers if the comment was approved
		if (isBoolean(arguments.approved) and arguments.approved and not local.wasApproved) { // Only when it was just approved (2026-10-22).

			// Once each, never the comment's writer (emailPostSubscribers, 2026-12-10). One address or mail problem doesn't stop the
			// others, or the approval (2026-12-04). The Email Log has it.
			application.blog.comments.emailPostSubscribers(val(arguments.commentId));

		}

		// For the jsGrid, we need to return: updatedItem: 1 (ie the commentId)

		// Set the response
		response = arguments.commentId;
		// Return it
		if (application.serverProduct eq 'Lucee') {
			// Do not serialize the response
			return response;
		} else {
			// Serialize the response
			serializedResponse = serializeJSON( response );
			// Send the response back to the client.
			return serializedResponse;
		}

	}

	remote function deleteCommentViaKendoGrid(
		required any csrfToken="" hint="Pass in the csrfToken",
		/* Note: when using the Kendo grid, the incoming string arguments will be like so:
		models: [{"Hide":false,"PostUuid":"23B17AD3-B14A-1408-C282B3B6C49B0AC0","Comment":"test 3","UserName":null,"Approved":true,"Promote":false,"Subscribe":false,"Remove":false,"CommenterWebsite":"http://www.gregoryalexander.com","PostTitle":"test","PostId":13,"DatePosted":"August, 25 2020 23:44:00","Spam":false,"CommentId":32,"CommentUuid":"9F051589-CF87-E1AF-D2505B6B468293C4","CommenterFullName":"Gregory Alexander","CommenterEmail":"pat@example.com","Moderated":false,"PostAlias":"test"}]  */
		required string models="" hint="This argument is bound to the model of the kendo grid. The models is a json string that is sent to this function via ajax whenever a change has been made to the grid. Query kendo grid model or look at the comments in this function for clarification."
	) returnformat="json" output="false" hint="Returns a json array to populate the comments grid." {

		// Verify the csrftoken.
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			// Set the response
			response = "Invalid token";
			// Return it
			if (application.serverProduct eq 'Lucee') {
				// Do not serialize the response
				return response;
			} else {
				// Serialize the response
				serializedResponse = serializeJSON( response );
				// Send the response back to the client.
				return serializedResponse;
			}
			// Abort further processing
			abort;
		}

		// Secure this function. This will abort the page and set a 403 status code if the user is not logged in
		secureFunction('EditComment,EditPost,ReleasePost');

		// Remove the models in the string
		thisStr = replaceNoCase(models, 'models=', '', 'one');
		// Decode the string and make it into an array
		thisStr = urlDecode(thisStr);
		// Use the deserialize function to get at the underlying data.
		thisStruct = deserializeJson(thisStr, false);

		local.removedFromPostIds = [];
		transaction {
			// Now that we have a clean array of structures, loop thru the array and get to the underlying values that were sent in the grid.
			// Loop thru the struct.
			for (i in thisStruct) {
				// Extract the needed fields. Note: some of the variables may not come thru if they are empty. Use error catching here to catch and continue processing if there is an error.
				param name="commentId" default="" type="any";
				try {
					// Get the selected values of the fields
					commentId = i['CommentId'];
				} catch (any cfcatch) {
					error = "one of the variables was not defined.";
				}

				// Update the database.
				// Load the comment entity.
				// An old comment with no Approved value counts as approved. Saving it would write false (2026-12-21), so it stayed off the post when it was brought back.
				local.noApprovedValue = application.blog.comments.hasNoApprovedValue(val(commentId));
				CommentDbObj = entityLoad("Comment", { CommentId = commentId }, "true" );
				if (local.noApprovedValue) { CommentDbObj.setApproved(true); }
				// Set the remove column to true
				CommentDbObj.setRemove(1);
				// Save it
				EntitySave(CommentDbObj);
				// The post whose cached comments must be cleared (2026-10-14).
				if (not isNull(CommentDbObj.getPostRef())) {
					arrayAppend(local.removedFromPostIds, CommentDbObj.getPostRef().getPostId());
				}

			}

		}

		// Clear the cached comments of those posts (2026-10-14), or visitors kept seeing a deleted comment until the cache expired.
		for (local.removedFromPostId in local.removedFromPostIds) {
			try {
				application.blog.flushGalaxieCache(type = "comment", postId = local.removedFromPostId);
			} catch (any cfcatch) {}
		}

    	jsonString = []; // '{"data":null}',

		return jsonString;
	}

	remote function deleteCommentViaJsGrid(
		required any csrfToken="" hint="Pass in the csrfToken",
		required any commentId hint="Pass in the commentId"
	) returnformat="json" output="false" hint="Deletes a comment via the jsGrid." {

		// Verify the csrftoken.
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			// Set the response
			response = "Invalid token";
			// Return it
			if (application.serverProduct eq 'Lucee') {
				// Do not serialize the response
				return response;
			} else {
				// Serialize the response
				serializedResponse = serializeJSON( response );
				// Send the response back to the client.
				return serializedResponse;
			}
			// Abort further processing
			abort;
		}

		// Secure this function. This will abort the page and set a 403 status code if the user is not logged in
		secureFunction('EditComment,EditPost,ReleasePost');

		transaction {

			// Update the database.
			// Load the comment entity.
			// An old comment with no Approved value counts as approved. Saving it would write false (2026-12-21), so it stayed off the post when it was brought back.
			local.noApprovedValue = application.blog.comments.hasNoApprovedValue(val(arguments.commentId));
			CommentDbObj = entityLoad("Comment", { CommentId = arguments.commentId }, "true" );
			if (local.noApprovedValue) { CommentDbObj.setApproved(true); }
			// Set the remove column to true
			CommentDbObj.setRemove(1);
			// Save it
			EntitySave(CommentDbObj);

		}

		// Clear the post's cached comments (2026-10-14), or visitors kept seeing the deleted comment until the cache expired.
		try {
			if (not isNull(CommentDbObj.getPostRef())) {
				application.blog.flushGalaxieCache(type = "comment", postId = CommentDbObj.getPostRef().getPostId());
			}
		} catch (any cfcatch) {}

		// Set the response
		response = arguments.commentId;
		// Return it
		if (application.serverProduct eq 'Lucee') {
			// Do not serialize the response
			return response;
		} else {
			// Serialize the response
			serializedResponse = serializeJSON( response );
			// Send the response back to the client.
			return serializedResponse;
		}
	}

	remote function saveComment(
		required any csrfToken="",
		any action="" hint="Either insert or update",
		required numeric commentId,
		required string commenter,
		required string commenterEmail,
		required string commenterWebsite,
		required string commenterIp,
		required string commenterHttpUserAgent,
		required string comment,
		boolean approved,
		boolean remove,
		boolean spam,
		boolean subscribe,
		boolean moderated
	) returnformat="json" output="false" hint="Saves data from the comment detail page." {

		param name="error" type="boolean" default="false";
		param name="errorMessage" type="string" default="";

		//Set the default response objects.
  		response[ "success" ] = false;
    	response[ "errorMessage" ] = "";

		// Verify the token
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			// Set the response
			response = false;
			// Return it
			if (application.serverProduct eq 'Lucee') {
				// Do not serialize the response
				return response;
			} else {
				// Serialize the response
				serializedResponse = serializeJSON( response );
				// Send the response back to the client.
				return serializedResponse;
			}
			// Abort the process if the token is not validated.
			abort;
		}

		// Secure this function. This will abort the page and set a 403 status code if the user is not logged in
		secureFunction('EditComment,EditPost');

		if (arguments.action eq 'update') {
			// Only admins can update this.
			if (application.Udf.isLoggedIn()) {

				// Validate the data
				if (not isValid("email", arguments.commenterEmail)) {
					error = true;
					errorMessage = "<li>Email is not valid</li>";
				}
				if (len(commenterWebsite) and not isValid("url", arguments.commenterWebsite)) {
					error = true;
					errorMessage = errorMessage & "<li>Website is not valid</li>";
				}
				if (not len(comment)) {
					error = true;
					errorMessage = errorMessage & "<li>Comment is required</li>";
				}

				if (not error) {
					// Update the comment
					application.blog.comments.saveComment(
						commentId = arguments.commentId,
						name = arguments.commenter,
						email = arguments.commenterEmail,
						website = arguments.commenterWebsite,
						ipAddress = arguments.commenterIp,
						userAgent = arguments.commenterHttpUserAgent,
						comments = arguments.comment,
						approved = arguments.approved,
						remove = arguments.remove,
						spam = arguments.spam,
						subscribe = arguments.subscribe,
						moderated = arguments.moderated
					);
					// Set the success resopnse
					response[ "success" ] = true;
				} // cfif not error
			} else { // cfif application.Udf.isLoggedIn()
				error = true;
				errorMessage = errorMessage & "<li>Not logged on</li>";
			} // cfif application.Udf.isLoggedIn()
		} // cfif arguments.action eq 'update'

		// Prepare the default response objects
		if (error) {
			response[ "errorMessage" ] = "<ul>" & errorMessage & "</ul>";
		}

		// Return it
		if (application.serverProduct eq 'Lucee') {
			// Do not serialize the response
			return response;
		} else {
			// Serialize the response
			serializedResponse = serializeJSON( response );
			// Send the response back to the client.
			return serializedResponse;
		}

	}

	/*//*****************************************************************************************
		Email functions
	//*****************************************************************************************/

	remote function sendPostEmailToSubscribers(
		required any csrfToken="",
		required any postId
	) returnformat="json" output="false" hint="Allows new posts to be emailed to the subscribers via ajax functions. Used when an admin approves a post using the grids." {


		// Verify the token
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			// Set the response
			response = false;
			// Return it
			if (application.serverProduct eq 'Lucee') {
				// Do not serialize the response
				return response;
			} else {
				// Serialize the response
				serializedResponse = serializeJSON( response );
				// Send the response back to the client.
				return serializedResponse;
			}
			// Abort the process if the token is not validated.
			abort;
		}

		securePost(arguments.postId, 'ReleasePost');

		emailSent = application.blog.posts.sendPostEmailToSubscribers(
			postId = arguments.postId,
			markTestCopy = false
		);

		response[ "emailSent" ] = emailSent;

		// Set the response
		response = "sucess";
		// Return it
		if (application.serverProduct eq 'Lucee') {
			// Do not serialize the response
			return response;
		} else {
			// Serialize the response
			serializedResponse = serializeJSON( response );
			// Send the response back to the client.
			return serializedResponse;
		}

	}

	remote function updateCommentViaKendoGrid(
		required any csrfToken="" hint="Pass in the csrfToken",
		/* Note: when using the Kendo grid, the incoming string arguments will be like so:
		models: [{"Hide":false,"PostUuid":"23B17AD3-B14A-1408-C282B3B6C49B0AC0","Comment":"test 3","UserName":null,"Approved":true,"Promote":false,"Subscribe":false,"Remove":false,"CommenterWebsite":"http://www.gregoryalexander.com","PostTitle":"test","PostId":13,"DatePosted":"August, 25 2020 23:44:00","Spam":false,"CommentId":32,"CommentUuid":"9F051589-CF87-E1AF-D2505B6B468293C4","CommenterFullName":"Gregory Alexander","CommenterEmail":"pat@example.com","Moderated":false,"PostAlias":"test"}]  */
		string models="" hint="This argument is bound to the model of the kendo grid. The models is a json string that is sent to this function via ajax whenever a change has been made to the grid. Query kendo grid model or look at the comments in this function for clarification."
	) returnformat="json" output="false" hint="Returns a json array to populate the comments grid." {

		// Secure this function. This will abort the page and set a 403 status code if the user is not logged in
		secureFunction('EditComment,EditPost');

		// The token check (2026-11-22): it took the token but never checked it. The grid and the comment window send it.
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') {
				return response;
			} else {
				return serializeJSON(response);
			}
		}

		// Remove the models in the string
		thisStr = replaceNoCase(models, 'models=', '', 'one');
		// Decode the string and make it into an array
		thisStr = urlDecode(thisStr);
		// Use the deserialize function to get at the underlying data.
		thisStruct = deserializeJson(thisStr, false);
		// Now that we have a clean array of structures, loop thru the array and get to the underlying values that were sent in the grid.

		/* Rewritten 2026-10-22 (owner: approvals "came undone"). The subscriber email below read arguments.approved, which this
		function never receives, so every Save threw an error after setting the first comment, the transaction was rolled back, and
		the grid still showed the comments as approved - until it was opened again. Its loop also reused this loop's index, and sent
		to the first subscriber only. Now the approvals are saved first, and the emails go out afterwards, only for comments that
		were just approved, so a mail problem can't undo the save. */
		local.justApproved = [];
		local.changedPostIds = {};
		transaction {
			for (local.row in thisStruct) {
				if (isStruct(local.row) and structKeyExists(local.row, "CommentId") and isNumeric(local.row["CommentId"]) and structKeyExists(local.row, "Approved") and isBoolean(local.row["Approved"])) {
					// An old comment with no Approved value was on the page already (2026-12-21).
					local.wasApproved = application.blog.comments.hasNoApprovedValue(val(local.row["CommentId"]));
					local.commentEntity = entityLoad("Comment", { CommentId = local.row["CommentId"] }, true);
					if (not isNull(local.commentEntity)) {
						local.wasApproved = local.wasApproved or local.commentEntity.getApproved() eq true;
						local.commentEntity.setApproved(local.row["Approved"] ? true : false);
						entitySave(local.commentEntity);
						if (local.row["Approved"] and not local.wasApproved) { arrayAppend(local.justApproved, val(local.row["CommentId"])); }
						local.changedPostIds[local.commentEntity.getPostRef().getPostId()] = true;
					}
				}
			}
		}
		ormFlush();
		// The post's cached comment list (2026-10-29): an approved comment was counted but not listed until the cache was cleared.
		for (local.changedPostId in local.changedPostIds) {
			try { application.blog.flushGalaxieCache(type = "comment", postId = local.changedPostId); } catch (any cfcatch) {}
		}

		// Comments just approved: tell the person a reply answers, and email the post's subscribers.
		for (local.approvedId in local.justApproved) {
			try { application.blog.hooks.announce("comment.approved", { "commentId": val(local.approvedId), "postId": val(entityLoadByPK("Comment", local.approvedId).getPostRef().getPostId()) }); } catch (any hookError) {}
			try { application.blog.comments.sendCommentReplyEmail(local.approvedId); } catch (any cfcatch) {}
			application.blog.comments.tellMembersAboutComment(local.approvedId, true);
			// Once each, never the comment's writer (emailPostSubscribers, 2026-12-10).
			application.blog.comments.emailPostSubscribers(local.approvedId);
		}

    	jsonString = []; // '{"data":null}',

    	return jsonString;

	}

	remote function exportSubscribers(
		required any csrfToken="",
		any ipAddressId=""
	) returnformat="plain" output="false" hint="The subscribers as an Excel file (2026-10-31, owner): the same rows as the Subscribers grid (one IP's with ipAddressId). The unsubscribe token is left out: it works like a password for that subscriber. ExcelExport.cfc." {
		var rows = [];
		var exporter = "";
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			cfheader(statuscode="403");
			return "Invalid token";
		}
		secureFunction('EditSubscriber');
		rows = application.blog.comments.getSubscriber(
			ipAddressId = arguments.ipAddressId,
			verifiedOnly = "false",
			subscribeAll = "true"
		);
		exporter = createObject("component", application.modelsComponentPath & ".ExcelExport");
		exporter.send(exporter.build(rows, [
			{ field: "SubscriberId", title: "Subscriber Id", type: "number" },
			{ field: "SubscriberEmail", title: "Email", width: 36 },
			{ field: "SubscriberVerified", title: "Verified", type: "boolean" },
			{ field: "SubscribeAll", title: "All posts", type: "boolean" },
			{ field: "Date", title: "Subscribed", type: "date" },
			{ field: "IpAddress", title: "IP address", width: 18 }
		], "Subscribers"), "subscribers-" & dateFormat(now(), "yyyy-mm-dd") & ".xlsx");
	}

	remote function exportComments(
		required any csrfToken="",
		any commentType="all"
	) returnformat="plain" output="false" hint="The comments as an Excel file (2026-10-31, owner): the same rows as the Comments grid (commentType recentComments for the new ones only). ExcelExport.cfc." {
		var rows = [];
		var exporter = "";
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			cfheader(statuscode="403");
			return "Invalid token";
		}
		secureFunction('AssetEditor,EditComment,EditPost,ReleasePost');
		if (arguments.commentType eq 'recentComments') {
			rows = application.blog.comments.getComments(new = "1");
		} else {
			rows = application.blog.comments.getComments();
		}
		for (local.exportRow in rows) {
			local.exportRow["Approved"] = application.blog.comments.countsAsApproved(local.exportRow);
		}
		exporter = createObject("component", application.modelsComponentPath & ".ExcelExport");
		exporter.send(exporter.build(rows, [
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
		], "Comments"), "comments-" & dateFormat(now(), "yyyy-mm-dd") & ".xlsx");
	}

	/* ************************************************************************************************************
		Reply to a comment from the admin site (window 126, 2026-11-07, owner: a Reply button in the Comments grid that opens its own
		window, closed when the reply is sent). The reply is posted as the signed-in admin through the same path as a reply from the
		post page (postCommentSubscribe), so it shows straight away and the person it answers gets the reply email. The name and
		email come from the admin's own account, never from the browser.
	************************************************************************************************************* */
	remote function adminReplyToComment(
		required string csrfToken="",
		any commentId="0",
		string comments="" hint="The reply, packed in the browser (bypassScriptProtection) as the comment window sends it.",
		any approveComment="false" hint="Approve the comment being answered first, if it is waiting."
	) returnformat="json" output="false" hint="Posts the signed-in admin's reply to a comment, approving the comment first when asked." {
		var response = { "success": false, "message": "" };
		var parent = [];
		var admin = "";
		var name = "";
		var email = "";
		var website = "";
		var posted = "";
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		secureFunction('EditComment');
		if (not (application.Udf.isLoggedIn() and isValid("integer", arguments.commentId) and arguments.commentId gt 0)) {
			response[ "message" ] = "Please sign in again.";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		if (not len(trim(application.Udf.unpackFromBrowser(arguments.comments)))) {
			response[ "message" ] = "Write your reply first.";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		parent = application.blog.comments.getComment(val(arguments.commentId));
		if (not arrayLen(parent)) {
			response[ "message" ] = "That comment no longer exists.";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		// The admin's own name, email and website (as the comment window fills them in for a signed-in admin).
		if (structKeyExists(session, "userName") and len(session.userName)) {
			admin = entityLoad("Users", { UserName = session.userName }, true);
			if (not isNull(admin)) {
				name = len(trim(admin.getDisplayName() ?: "")) ? trim(admin.getDisplayName()) : trim(admin.getFullName() ?: "");
				email = trim(admin.getEmail() ?: "");
				website = trim(admin.getWebsite() ?: "");
			}
		}
		if (not len(name) or not isValid("email", email)) {
			response[ "message" ] = "Your account needs a name and an email address to reply. Add them in Users.";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		if (len(website) and not isValid("URL", website)) { website = ""; }
		// Approve the comment first, the same way the grid's Save does (the reply email and the post's subscribers included).
		if (isBoolean(arguments.approveComment) and arguments.approveComment and not (parent[1]["Approved"] eq true)) {
			updateCommentViaKendoGrid(csrfToken = arguments.csrfToken, models = serializeJSON([ { "CommentId": val(arguments.commentId), "Approved": true } ]));
		}
		posted = postCommentSubscribe(csrfToken = arguments.csrfToken, postId = parent[1]["PostId"], uiInterface = "addComment",
			postTitle = parent[1]["PostTitle"], commenterName = name, commenterEmail = email, commenterWebSite = website,
			comments = arguments.comments, subscribe = false, rememberMe = false, parentCommentId = val(arguments.commentId));
		if (isSimpleValue(posted) and isJSON(posted)) { posted = deserializeJSON(posted); }
		// postCommentSubscribe leaves success true when a check fails (it reports each check, and errorMessage, instead).
		if (isStruct(posted) and (posted.success ?: false) and not len(trim(posted.errorMessage ?: ""))
			and (posted.validComment ?: true) and (posted.validName ?: true) and (posted.validEmail ?: true) and (posted.validCaptcha ?: true) and (posted.dbSuccess ?: true)) {
			response[ "success" ] = true;
		} else {
			response[ "message" ] = isStruct(posted) and len(trim(posted.errorMessage ?: "")) ? posted.errorMessage : "The reply could not be posted.";
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	/* ************************************************************************************************************
		Trusted Commenters (window 125, 2026-11-07): members whose comments are approved straight away while they're signed in.
	************************************************************************************************************* */

	remote function getTrustedCommenters(
		required string csrfToken=""
	) returnformat="json" output="false" hint="The Trusted Commenters list (admin)." {
		var response = { "success": false, "data": [] };
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		secureFunction('EditComment');
		if (application.Udf.isLoggedIn()) {
			response[ "data" ] = application.members.getTrustedCommenters();
			response[ "success" ] = true;
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function findMembersToTrust(
		required string csrfToken="",
		string term=""
	) returnformat="json" output="false" hint="Members who can be added to the Trusted Commenters list (admin)." {
		var response = { "success": false, "data": [] };
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		secureFunction('EditComment');
		if (application.Udf.isLoggedIn()) {
			response[ "data" ] = application.members.findMembersToTrust(left(arguments.term, 100));
			response[ "success" ] = true;
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function addTrustedCommenter(
		required string csrfToken="",
		any memberId="0"
	) returnformat="json" output="false" hint="Adds a member to the Trusted Commenters list (admin)." {
		var response = { "success": false, "message": "" };
		var result = "";
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		secureFunction('EditComment');
		if (application.Udf.isLoggedIn() and isValid("integer", arguments.memberId)) {
			result = application.members.addTrustedCommenter(val(arguments.memberId));
			response[ "success" ] = result.success;
			response[ "message" ] = result.message;
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function removeTrustedCommenter(
		required string csrfToken="",
		any memberId="0"
	) returnformat="json" output="false" hint="Takes a member off the Trusted Commenters list (admin)." {
		var response = { "success": false };
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		secureFunction('EditComment');
		if (application.Udf.isLoggedIn() and isValid("integer", arguments.memberId)) {
			response[ "success" ] = application.members.removeTrustedCommenter(val(arguments.memberId));
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

}
