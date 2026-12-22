component displayName="Forms" extends="ApiBase" output="false" hint="Forms the blog owner builds, their answers, and the forms visitors fill in. Called by the browser (2026-11-22, split out of ProxyController.cfc)." {


	remote function useReadyMadeForm(
		required string csrfToken = "",
		string key = "",
		string usedFor = "" hint="The post, page or scene it's for; the new form is named after it."
	) returnformat="json" output="false" hint="Insert Form (window 86, 2026-10-17) and a scene's Form section: a new form made from a ready-made choice - each use its own copy (WebForms.cfc useReadyMade, 2026-10-20). Returns { success, webFormId, alias, title, publicList, errors }." {
		var response = { "success": false, "webFormId": 0, "alias": "", "title": "", "publicList": false, "errors": [] };
		var result = {};
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		secureFunction('EditServerSetting');
		if (application.Udf.isLoggedIn()) {
			result = application.webForms.useReadyMade(left(trim(arguments.key), 40), left(trim(arguments.usedFor), 80));
			response = { "success": result.success, "webFormId": result.webFormId, "alias": result.alias, "title": result.title, "publicList": result.publicList, "errors": result.errors };
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function getWebFormQuickEdit(
		required string csrfToken = "",
		webFormId = "0"
	) returnformat="json" output="false" hint="A scene's Form section (2026-10-20): the form's quick-edit view (WebForms.cfc getQuickEdit). Returns { success, form }." {
		var response = { "success": false, "form": {} };
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		secureFunction('EditServerSetting');
		if (application.Udf.isLoggedIn() and isValid("integer", arguments.webFormId)) {
			response[ "form" ] = application.webForms.getQuickEdit(val(arguments.webFormId));
			response[ "success" ] = not structIsEmpty(response.form);
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function saveWebFormQuickEdit(
		required string csrfToken = "",
		webFormId = "0",
		string description = "",
		string buttonLabel = "",
		string notifyEmails = "",
		string fieldsJson = "[]"
	) returnformat="json" output="false" hint="A scene's Form section (2026-10-20): saves the quick edit (WebForms.cfc saveQuickEdit). fieldsJson = [{ webFormFieldId, label, required }]. Returns { success, errorMessage }." {
		var response = { "success": false, "errorMessage": "" };
		var fieldList = [];
		var saveResult = {};
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		secureFunction('EditServerSetting');
		if (application.Udf.isLoggedIn() and isValid("integer", arguments.webFormId)) {
			try {
				fieldList = isJSON(arguments.fieldsJson) ? deserializeJSON(arguments.fieldsJson) : [];
				if (not isArray(fieldList)) { fieldList = []; }
				saveResult = application.webForms.saveQuickEdit(val(arguments.webFormId), arguments.description, arguments.buttonLabel, arguments.notifyEmails, fieldList);
				if (saveResult.success) {
					flushWebFormPosts(saveResult.changedPostIds);
					application.events.flushEventPosts(application.events.getPostIdsForForm(val(saveResult.webFormId)));
				}
				response[ "success" ] = saveResult.success;
				response[ "errorMessage" ] = arrayToList(saveResult.errors, " ");
			} catch (any cfcatch) {
				response[ "errorMessage" ] = "The form could not be saved: " & errorText(cfcatch.message);
			}
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	/* ********************************************************************************************************************
		Forms (2026-10-13) - the admin site's Forms windows (83 the list, 84 the editor, 85 the submissions). The work is done by
		application.webForms (models/WebForms.cfc). Forms collect visitors' personal details, so these need the same
		capability as Blog Settings (EditServerSetting).
	********************************************************************************************************************* */

	/* title, alias and status: not used for filtering (the grid filters client-side) - declared so jsGrid's field-based filter query params don't trip strict argument matching. */
	remote function getWebFormsForGrid(
		required string csrfToken = "",
		gridType = "kendo" hint="Either kendo or jsGrid",
		title = "",
		alias = "",
		status = ""
	) returnformat="json" output="false" hint="The Forms grid (window 83), Kendo or jsGrid - same shape convention as getPageCollectionsForGrid." {

		var data = [];
		var thisForm = "";
		var jsonString = "";

		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			if (application.serverProduct eq 'Lucee') { return "Invalid token"; } else { return serializeJSON("Invalid token"); }
		}
		secureFunction('EditServerSetting');

		for (thisForm in application.webForms.getForms()) {
			arrayAppend(data, [
				"WebFormId": thisForm.webFormId,
				"Title": thisForm.title,
				"Alias": thisForm.alias,
				"FieldCount": thisForm.fieldCount,
				"SubmissionCount": thisForm.submissionCount,
				"LastSubmission": isDate(thisForm.lastSubmission) ? dateTimeFormat(thisForm.lastSubmission, "yyyy-mm-dd'T'HH:nn:ss") : "",
				"Status": thisForm.active ? "Active" : "Not active"
			]);
		}

		if (arguments.gridType eq 'jsGrid') {
			if (application.serverProduct eq 'Lucee') {
				jsonString = jsonArray.convertHqlQuery2JsonStruct(hqlQueryObj = data, includeTotal = "false", overRideTotal = "false", newTotal = "", includeDataHandle = "true", dataHandleName = "data", serializeData = "false");
			} else {
				jsonString = jsonArray.convertHqlQuery2JsonStruct(hqlQueryObj = data, includeTotal = "false", overRideTotal = "false", newTotal = "", includeDataHandle = "true", dataHandleName = "data");
			}
		} else {
			if (application.serverProduct eq 'Lucee') {
				jsonString = jsonArray.convertHqlQuery2JsonStruct(hqlQueryObj = data, includeTotal = "false", overRideTotal = "false", newTotal = "", includeDataHandle = "false", dataHandleName = "", serializeData = "false");
			} else {
				jsonString = jsonArray.convertHqlQuery2JsonStruct(hqlQueryObj = data, includeTotal = "false", overRideTotal = "false", newTotal = "", includeDataHandle = "false", dataHandleName = "");
			}
		}
		return jsonString;
	}

	remote function getWebFormSubmissionsForGrid(
		required string csrfToken = "",
		gridType = "kendo" hint="Either kendo or jsGrid",
		webFormId = "0",
		name = "",
		email = "",
		valuesText = ""
	) returnformat="json" output="false" hint="The Form Submissions grid (window 85), Kendo or jsGrid. ValuesHtml holds every value under its field label, already HTML-encoded here, in the form's field order." {

		var data = [];
		var webForm = "";
		var labels = {};
		var thisField = "";
		var thisSubmission = "";
		var keys = [];
		var key = "";
		var html = "";
		var text = "";
		var jsonString = "";

		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			if (application.serverProduct eq 'Lucee') { return "Invalid token"; } else { return serializeJSON("Invalid token"); }
		}
		secureFunction('EditServerSetting');

		webForm = isNumeric(arguments.webFormId) ? application.webForms.getForm(webFormId = val(arguments.webFormId)) : {};
		if (not structIsEmpty(webForm)) {
			for (thisField in webForm.fields) {
				labels[thisField.fieldName] = thisField.label;
			}
			for (thisSubmission in application.webForms.getSubmissions(val(arguments.webFormId))) {
				// The form's own field order first, then the keys of fields that were removed since.
				keys = [];
				for (thisField in webForm.fields) {
					if (structKeyExists(thisSubmission.values, thisField.fieldName)) { arrayAppend(keys, thisField.fieldName); }
				}
				cfloop(collection = thisSubmission.values, item = "key") {
					if (not structKeyExists(labels, key)) { arrayAppend(keys, key); }
				}
				html = "";
				text = "";
				for (key in keys) {
					html = html & "<div><b>" & encodeForHtml(structKeyExists(labels, key) ? labels[key] : key) & ":</b> " & replaceNoCase(encodeForHtml(thisSubmission.values[key]), "&##xa;", "<br/>", "all") & "</div>";
					text = text & (structKeyExists(labels, key) ? labels[key] : key) & ": " & thisSubmission.values[key] & " ";
				}
				arrayAppend(data, [
					"WebFormSubmissionId": thisSubmission.webFormSubmissionId,
					"Sent": dateTimeFormat(thisSubmission.created, "yyyy-mm-dd'T'HH:nn:ss"),
					"Name": thisSubmission.name,
					"Email": thisSubmission.email,
					"ValuesHtml": html,
					"ValuesText": text,
					"Hidden": thisSubmission.status eq "hidden"
				]);
			}
		}

		if (arguments.gridType eq 'jsGrid') {
			if (application.serverProduct eq 'Lucee') {
				jsonString = jsonArray.convertHqlQuery2JsonStruct(hqlQueryObj = data, includeTotal = "false", overRideTotal = "false", newTotal = "", includeDataHandle = "true", dataHandleName = "data", serializeData = "false");
			} else {
				jsonString = jsonArray.convertHqlQuery2JsonStruct(hqlQueryObj = data, includeTotal = "false", overRideTotal = "false", newTotal = "", includeDataHandle = "true", dataHandleName = "data");
			}
		} else {
			if (application.serverProduct eq 'Lucee') {
				jsonString = jsonArray.convertHqlQuery2JsonStruct(hqlQueryObj = data, includeTotal = "false", overRideTotal = "false", newTotal = "", includeDataHandle = "false", dataHandleName = "", serializeData = "false");
			} else {
				jsonString = jsonArray.convertHqlQuery2JsonStruct(hqlQueryObj = data, includeTotal = "false", overRideTotal = "false", newTotal = "", includeDataHandle = "false", dataHandleName = "");
			}
		}
		return jsonString;
	}

	remote function saveWebForm(
		required string csrfToken = "",
		string formJson = "{}" hint="JSON: webFormId, title, description, buttonLabel, confirmationMessage, confirmationUrl, notifyEmails, offerSubscribe, requireCaptcha, active, fields[]."
	) returnformat="json" output="false" hint="Saves a form and its fields from the form editor (window 84)." {

		var response = { "success": false, "errorMessage": "", "webFormId": 0 };
		var formData = "";
		var saveResult = "";

		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		secureFunction('EditServerSetting');

		if (application.Udf.isLoggedIn()) {
			try {
				formData = deserializeJson(arguments.formJson);
				if (not isStruct(formData)) {
					formData = {};
				}
				saveResult = application.webForms.saveForm(formData);
				// The posts the form joined or left under "Show on" have cached pages without (or with) it.
				if (saveResult.success) {
					flushWebFormPosts(saveResult.changedPostIds);
					// And the event posts that use it for sign-ups: their cached card shows Sign up only while the form is active (2026-10-19).
					application.events.flushEventPosts(application.events.getPostIdsForForm(val(saveResult.webFormId)));
				}
				response[ "success" ] = saveResult.success;
				response[ "webFormId" ] = saveResult.webFormId;
				response[ "errorMessage" ] = arrayToList(saveResult.errors, "<br/>");
			} catch (any cfcatch) {
				response[ "errorMessage" ] = "The form could not be saved: " & errorText(cfcatch.message);
			}
		}

		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function deleteWebForm(
		required string csrfToken = "",
		required webFormId = "0"
	) returnformat="json" output="false" hint="Deletes a form, its fields and all of its submissions (Forms window 83)." {

		var response = { "success": false, "errorMessage": "" };

		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		secureFunction('EditServerSetting');

		if (application.Udf.isLoggedIn() and isNumeric(arguments.webFormId)) {
			try {
				local.shownOn = application.webForms.getShowOnPosts(val(arguments.webFormId));
				// And the event posts using it for sign-ups (2026-10-19), found before it goes.
				local.eventPosts = application.events.getPostIdsForForm(val(arguments.webFormId));
				response[ "success" ] = application.webForms.deleteForm(val(arguments.webFormId));
				if (not response.success) {
					response[ "errorMessage" ] = "That form no longer exists.";
				} else {
					// The posts it was shown on have cached pages with it.
					local.shownOnIds = [];
					cfloop(array = local.shownOn, index = "local.shownOnPost") {
						arrayAppend(local.shownOnIds, local.shownOnPost.postId);
					}
					flushWebFormPosts(local.shownOnIds);
					application.events.flushEventPosts(local.eventPosts);
				}
			} catch (any cfcatch) {
				response[ "errorMessage" ] = "The form could not be deleted: " & errorText(cfcatch.message);
			}
		}

		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function deleteWebFormSubmission(
		required string csrfToken = "",
		required webFormSubmissionId = "0"
	) returnformat="json" output="false" hint="Permanently deletes one submission (Submissions window 85)." {

		var response = { "success": false, "errorMessage": "" };

		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		secureFunction('EditServerSetting');

		if (application.Udf.isLoggedIn() and isNumeric(arguments.webFormSubmissionId)) {
			try {
				response[ "success" ] = application.webForms.deleteSubmission(val(arguments.webFormSubmissionId));
				if (not response.success) {
					response[ "errorMessage" ] = "That submission no longer exists.";
				}
			} catch (any cfcatch) {
				response[ "errorMessage" ] = "The submission could not be deleted: " & errorText(cfcatch.message);
			}
		}

		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function setWebFormSubmissionHidden(
		required string csrfToken = "",
		required webFormSubmissionId = "0",
		hidden = "true"
	) returnformat="json" output="false" hint="Hides a submission from the form's public sign-up list, or shows it again (Submissions window 85). It keeps its spot under the choice limits." {

		var response = { "success": false, "errorMessage": "" };

		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		secureFunction('EditServerSetting');

		if (application.Udf.isLoggedIn() and isNumeric(arguments.webFormSubmissionId)) {
			try {
				response[ "success" ] = application.webForms.setSubmissionHidden(val(arguments.webFormSubmissionId), isBoolean(arguments.hidden) and arguments.hidden);
				if (not response.success) {
					response[ "errorMessage" ] = "That submission no longer exists.";
				}
			} catch (any cfcatch) {
				response[ "errorMessage" ] = "The submission could not be changed: " & errorText(cfcatch.message);
			}
		}

		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function createPageForWebForm(
		required string csrfToken = "",
		required string title = ""
	) returnformat="json" output="false" hint="Creates a draft page with the given title from the form editor's 'Show on' list (window 84), when the page the owner wants the form on doesn't exist yet. The owner fills it in and releases it under Pages." {

		var response = { "success": false, "errorMessage": "", "postId": 0, "title": "" };
		var pageTitle = left(trim(arguments.title), 125);

		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		// Building forms needs EditServerSetting; making the page also needs the right to write posts.
		secureFunction('EditServerSetting');
		secureFunction('EditPost,ReleasePost');

		if (application.Udf.isLoggedIn()) {
			if (not len(pageTitle)) {
				response[ "errorMessage" ] = "Type the page's title first.";
			} else if (len(application.blog.posts.getPostTitle(pageTitle))) {
				response[ "errorMessage" ] = "A post or page with that title already exists. Choose it from the list instead.";
			} else {
				try {
					// A new post is a draft (not released) until the owner releases it, so nobody sees an empty page.
					response[ "postId" ] = application.blog.posts.insertNewPost(
						postType = "page",
						author = application.blog.users.getUserIdByUserName(session.userName),
						title = pageTitle,
						description = pageTitle);
					response[ "title" ] = pageTitle;
					response[ "success" ] = true;
				} catch (any cfcatch) {
					response[ "errorMessage" ] = "The page could not be created: " & errorText(cfcatch.message);
				}
			}
		}

		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote void function exportWebFormSubmissions(
		required string csrfToken = "",
		required webFormId = "0"
	) output="true" hint="Downloads a form's submissions as a CSV file (Submissions window 85)." {

		var webForm = "";
		var fileName = "";

		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			cfheader(statuscode="403");
			cfcontent(type="text/plain", reset="true"); writeOutput("Invalid token"); abort;
		}
		secureFunction('EditServerSetting');
		if (not application.Udf.isLoggedIn() or not isNumeric(arguments.webFormId)) {
			cfheader(statuscode="403");
			cfcontent(type="text/plain", reset="true"); writeOutput("Access denied"); abort;
		}

		webForm = application.webForms.getForm(webFormId = val(arguments.webFormId));
		if (structIsEmpty(webForm)) {
			cfheader(statuscode="404");
			cfcontent(type="text/plain", reset="true"); writeOutput("That form no longer exists."); abort;
		}
		fileName = webForm.alias & "-submissions-" & dateFormat(now(), "yyyy-mm-dd") & ".csv";
		cfheader(name="Content-Disposition", value="attachment; filename=#fileName#");
		// The byte order mark makes Excel open the file as UTF-8, so accented characters show correctly.
		cfcontent(type="text/csv; charset=utf-8", reset="true"); writeOutput(chr(65279) & application.webForms.getSubmissionsCsv(val(arguments.webFormId))); abort;
	}

	/* ********************************************************************************************************************
		Forms on the site (2026-10-13) - used by visitors, so no login and no admin CSRF token. Instead:
		- getWebFormForPage gives each visitor's page a one-time token kept in their session (session.webFormTokens);
		- submitWebForm accepts a token only once, and only when it is at least 3 seconds old (a person takes longer than that to
		  fill in a form, a bot usually doesn't) and at most 6 hours old;
		- a hidden field ("website") that only bots fill in: such a submission is answered as if it worked, and nothing is kept;
		- at most 10 submissions an hour from one IP address (application.webFormRateLimit);
		- the blog's captcha when the form asks for it, checked here against the session's word (same rule as comments).
		Called by assets/js/webForms.js.
	********************************************************************************************************************* */

	remote function getWebFormForPage(
		string alias = "",
		eventPostId = "0"
	) returnformat="json" output="false" hint="The HTML of an active form, by alias, with a one-time token for sending it. For an event's RSVP (eventPostId), the form also asks how many people and how they'll attend, with the places left above it - or, when sign-ups aren't open, only says why (closed: true)." {

		var response = { "success": false, "html": "", "token": "", "captcha": false, "message": "", "closed": false, "placesText": "", "priceText": "", "signIn": false, "signedInAs": "", "prefill": {}, "lockedFields": [] };
		var formMember = {};
		var memberValues = {};
		var rsvpEvent = {};
		var rsvpState = {};
		var extraHtml = "";
		var webForm = application.webForms.getForm(alias = left(trim(arguments.alias), 100));
		var token = "";
		var key = "";
		var showCaptcha = false;

		// An RSVP: the event has to use this form.
		if (isValid("integer", arguments.eventPostId) and arguments.eventPostId gt 0 and not structIsEmpty(webForm)) {
			rsvpEvent = application.events.getEvent(val(arguments.eventPostId));
			if (structIsEmpty(rsvpEvent) or rsvpEvent.webFormId neq webForm.webFormId) {
				webForm = {};
			} else {
				rsvpState = application.events.getRsvpState(rsvpEvent);
				response[ "placesText" ] = application.events.placesText(rsvpState);
				response[ "priceText" ] = rsvpState.priceText;
			}
		}
		// A form that needs a sign-in (2026-11-19): who is signed in. With member accounts off nobody can be, so it isn't shown.
		if (not structIsEmpty(webForm) and webForm.sendAccess eq "members" and structKeyExists(application, "members") and application.members.isEnabled()) {
			formMember = application.members.getCurrentMember();
		}
		if (structIsEmpty(webForm) or not webForm.active or (webForm.sendAccess eq "members" and not (structKeyExists(application, "members") and application.members.isEnabled()))) {
			response[ "message" ] = "This form is not available.";
		} else if (not structIsEmpty(rsvpState) and not rsvpState.open) {
			response[ "success" ] = true;
			response[ "closed" ] = true;
			response[ "message" ] = rsvpState.message;
		} else if (webForm.sendAccess eq "members" and structIsEmpty(formMember)) {
			response[ "success" ] = true;
			response[ "signIn" ] = true;
			response[ "message" ] = "Please sign in first. No password needed: use your email address or an account you already have, like Google or Microsoft.";
		} else if (webForm.sendAccess eq "members" and webForm.publicList and isDate(application.webForms.getMemberSentDate(webForm, formMember.email))) {
			// One each: they already sent it.
			response[ "success" ] = true;
			response[ "closed" ] = true;
			response[ "message" ] = "You've already sent this with " & formMember.email & ". " & webForm.confirmationMessage;
		} else {
			if (not structIsEmpty(rsvpState)) {
				extraHtml = application.events.renderRsvpExtrasHtml(rsvpEvent, rsvpState, "webForm" & webForm.webFormId & "_");
			}
			showCaptcha = webForm.requireCaptcha and captchaRequired();
			token = lCase(replace(createUUID(), "-", "", "all"));
			lock scope="session" type="exclusive" timeout="10" {
				if (not structKeyExists(session, "webFormTokens") or not isStruct(session.webFormTokens)) {
					session.webFormTokens = {};
				}
				// Keep the session small: drop tokens older than 6 hours, and never keep more than 20.
				cfloop(collection = session.webFormTokens, item = "key") {
					if (dateDiff("h", session.webFormTokens[key].issued, now()) gte 6) {
						structDelete(session.webFormTokens, key);
					}
				}
				if (structCount(session.webFormTokens) gte 20) {
					session.webFormTokens = {};
				}
				session.webFormTokens[token] = { webFormId: webForm.webFormId, issued: now() };
			}
			response[ "success" ] = true;
			response[ "html" ] = application.webForms.renderFormHtml(webForm, showCaptcha, application.webForms.getChoiceCounts(webForm), extraHtml);
			response[ "token" ] = token;
			response[ "captcha" ] = showCaptcha;
			if (not structIsEmpty(formMember)) {
				memberValues = application.webForms.getMemberValues(webForm, formMember);
				response[ "signedInAs" ] = formMember.email;
				response[ "prefill" ] = memberValues.prefill;
				response[ "lockedFields" ] = memberValues.locked;
			}
		}

		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function getWebFormListForPage(
		string alias = ""
	) returnformat="json" output="false" hint="A form's public sign-up list for a post or page (assets/js/webForms.js). Only for an active form whose list was made public; the form's private fields, such as email, are never in it." {

		var response = { "success": false, "html": "" };
		var webForm = application.webForms.getForm(alias = left(trim(arguments.alias), 100));

		if (not structIsEmpty(webForm) and webForm.active and webForm.publicList) {
			response[ "html" ] = application.webForms.renderPublicListHtml(webForm);
			response[ "success" ] = true;
		}

		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function submitWebForm(
		string alias = "",
		string token = "",
		string valuesJson = "{}" hint="The fields' values, keyed by field name. A checkbox group's choices come comma separated.",
		string captchaText = "",
		string website = "" hint="The hidden field only bots fill in.",
		string subscribeToBlog = "",
		postId = "0",
		eventPostId = "0" hint="An event RSVP (Events.cfc): the event's post.",
		rsvpPartySize = "1",
		rsvpLocation = "0"
	) returnformat="json" output="false" hint="Checks and stores what a visitor sent with a form, emails the blog owner, and starts the subscription when asked." {

		var response = { "success": false, "errors": {}, "message": "", "confirmationMessage": "", "confirmationUrl": "", "newToken": "", "placesText": "", "checkoutUrl": "" };
		var rsvpAmount = 0;
		var checkout = {};
		var backTo = "";
		var rsvpEvent = {};
		var rsvpChecked = {};
		var rsvpEmail = "";
		var rsvp = {};
		var extraRows = [];
		var webForm = application.webForms.getForm(alias = left(trim(arguments.alias), 100));
		var issued = "";
		var ip = cgi.remote_addr;
		var recent = [];
		var stamp = "";
		var sent = {};
		var checked = "";
		var submissionId = 0;
		var key = "";
		var formMember = {};
		var memberDuplicate = "";

		if (structIsEmpty(webForm) or not webForm.active) {
			response[ "message" ] = "This form is not available any more.";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		// A form that needs a sign-in (2026-11-19): checked here too, as hiding the form stops no one.
		if (webForm.sendAccess eq "members") {
			if (structKeyExists(application, "members") and application.members.isEnabled()) {
				formMember = application.members.getCurrentMember();
			}
			if (structIsEmpty(formMember)) {
				response[ "message" ] = "Please sign in first, then send the form again.";
				response[ "signIn" ] = true;
				if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
			}
		}
		// An RSVP: the event has to use this form.
		if (isValid("integer", arguments.eventPostId) and arguments.eventPostId gt 0) {
			rsvpEvent = application.events.getEvent(val(arguments.eventPostId));
			if (structIsEmpty(rsvpEvent) or rsvpEvent.webFormId neq webForm.webFormId) {
				response[ "message" ] = "Sign-ups for this event are not available any more.";
				if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
			}
		}

		// The token: issued to this visitor's session for this form, at least 3 seconds ago, used once.
		lock scope="session" type="exclusive" timeout="10" {
			if (structKeyExists(session, "webFormTokens") and isStruct(session.webFormTokens) and structKeyExists(session.webFormTokens, arguments.token) and session.webFormTokens[arguments.token].webFormId eq webForm.webFormId) {
				issued = session.webFormTokens[arguments.token].issued;
			}
		}
		if (not isDate(issued) or dateDiff("h", issued, now()) gte 6) {
			response[ "message" ] = "This page has been open for a long time, or the form was already sent. Please reload the page and try again.";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		if (dateDiff("s", issued, now()) lt 3) {
			response[ "message" ] = "That was very quick - please check the form and send it again.";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}

		// The honeypot: answer as if it worked, keep nothing.
		if (len(trim(arguments.website))) {
			forgetWebFormToken(arguments.token);
			response[ "success" ] = true;
			response[ "confirmationMessage" ] = webForm.confirmationMessage;
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}

		// At most 10 submissions an hour from one address.
		lock name="galaxieWebFormRateLimit" type="exclusive" timeout="10" {
			if (not structKeyExists(application, "webFormRateLimit") or not isStruct(application.webFormRateLimit)) {
				application.webFormRateLimit = {};
			}
			cfloop(collection = application.webFormRateLimit, item = "key") {
				recent = [];
				for (stamp in application.webFormRateLimit[key]) {
					if (dateDiff("n", stamp, now()) lt 60) { arrayAppend(recent, stamp); }
				}
				if (arrayLen(recent)) { application.webFormRateLimit[key] = recent; } else { structDelete(application.webFormRateLimit, key); }
			}
			recent = structKeyExists(application.webFormRateLimit, ip) ? application.webFormRateLimit[ip] : [];
			if (arrayLen(recent) gte 10) {
				response[ "message" ] = "Too many forms have been sent from your connection in the last hour. Please try again later.";
				if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
			}
		}

		// The captcha, when the form asks for it (same rule as the comment form: not for a signed-in user).
		if (webForm.requireCaptcha and captchaRequired()) {
			if (not structKeyExists(session, "captchaText") or not len(session.captchaText) or not len(trim(arguments.captchaText)) or trim(arguments.captchaText) neq session.captchaText) {
				response[ "errors" ][ "captchaText" ] = "The text from the image did not match. Please try again.";
				if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
			}
		}

		// The values.
		try {
			sent = deserializeJSON(arguments.valuesJson);
		} catch (any cfcatch) { sent = {}; }
		if (not isStruct(sent)) { sent = {}; }
		/* Checked and stored inside one lock per form, so the choice limits (WebForms.cfc) are counted and taken together: two
		people can't both get the last spot. Forms without limits don't read the submissions, so the lock costs them nothing. */
		lock name="galaxieWebForm_#webForm.webFormId#" type="exclusive" timeout="20" {
			// Signed in: their account's email address, whatever was typed.
			if (not structIsEmpty(formMember)) {
				for (key in application.webForms.getMemberValues(webForm, formMember).locked) {
					sent[key] = formMember.email;
				}
			}
			checked = application.webForms.validateSubmission(webForm, sent, application.webForms.getChoiceCounts(webForm));
			// And with a public list, once each (inside the lock, so two tabs can't both get in).
			if (checked.valid and not structIsEmpty(formMember) and webForm.publicList and isDate(application.webForms.getMemberSentDate(webForm, formMember.email))) {
				checked.valid = false;
				memberDuplicate = "You've already sent this with " & formMember.email & ".";
			}
			// An RSVP: the person's email is needed (confirmation, cancel link, duplicates), then open, party size, how they'll attend and the places left are checked here, inside the lock, right before saving.
			if (not structIsEmpty(rsvpEvent)) {
				for (key in webForm.fields) {
					if (key.fieldType eq "email") {
						rsvpEmail = structKeyExists(checked.values, key.fieldName) ? checked.values[key.fieldName] : "";
						if (not isValid("email", rsvpEmail) and not structKeyExists(checked.errors, key.fieldName)) {
							checked.errors[key.fieldName] = "Please enter your email address, so we can confirm your place.";
						}
						break;
					}
				}
				rsvpChecked = application.events.checkRsvp(rsvpEvent, rsvpEmail, arguments.rsvpPartySize, arguments.rsvpLocation);
				structAppend(checked.errors, rsvpChecked.errors, false);
				checked.valid = structIsEmpty(checked.errors) and rsvpChecked.valid;
			}
			if (checked.valid and not structIsEmpty(rsvpEvent)) {
				// A paid event (2026-10-15): the places are held while they pay; see Events.cfc.
				rsvpAmount = rsvpEvent.price gt 0 ? round(rsvpEvent.price * rsvpChecked.partySize * 100) / 100 : 0;
				submissionId = application.webForms.saveSubmission(webForm, checked.values, val(arguments.eventPostId), { eventId: rsvpEvent.eventId, partySize: rsvpChecked.partySize, locationOptionId: rsvpChecked.locationOptionId, amountTotal: rsvpAmount });
			} else if (checked.valid) {
				// Accepted: store it, then spend the token and the captcha word, count it, and tell the owner below.
				submissionId = application.webForms.saveSubmission(webForm, checked.values, isNumeric(arguments.postId) ? val(arguments.postId) : 0);
			}
		}
		if (not checked.valid) {
			response[ "errors" ] = checked.errors;
			response[ "message" ] = len(memberDuplicate) ? memberDuplicate : (structIsEmpty(checked.errors) and not structIsEmpty(rsvpChecked) and len(rsvpChecked.message) ? rsvpChecked.message : "Please check the highlighted fields.");
			if (not structIsEmpty(rsvpEvent)) { response[ "placesText" ] = application.events.placesText(application.events.getRsvpState(rsvpEvent)); }
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}

		forgetWebFormToken(arguments.token);
		if (structKeyExists(session, "captchaText")) { structDelete(session, "captchaText"); }
		lock name="galaxieWebFormRateLimit" type="exclusive" timeout="10" {
			if (not structKeyExists(application.webFormRateLimit, ip)) { application.webFormRateLimit[ip] = []; }
			arrayAppend(application.webFormRateLimit[ip], now());
		}
		/* A paid RSVP: off to Stripe's payment page. Nothing is confirmed or emailed until the verified payment webhook
		(api/stripeWebhook.cfm) arrives; the form's own notification waits for it too. */
		if (not structIsEmpty(rsvpEvent) and rsvpAmount gt 0) {
			rsvp = application.events.getRsvp(submissionId = submissionId);
			backTo = listFirst(rsvp.postUrl, "?##");
			checkout = application.payments.createRsvpCheckout(
				submissionId = submissionId,
				itemName = rsvp.title & (rsvp.partySize gt 1 ? " (" & rsvp.partySize & " people)" : ""),
				itemDescription = application.events.whenText(rsvpEvent),
				amount = rsvpAmount,
				currencyCode = application.payments.getCurrency(),
				email = rsvp.email,
				successUrl = backTo & "?rsvpCheckout={CHECKOUT_SESSION_ID}",
				cancelUrl = backTo & "?rsvpCancelled=" & rsvp.manageToken
			);
			if (not checkout.success) {
				application.events.expireHeldRsvp(submissionId);
				response[ "message" ] = checkout.message;
				if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
			}
			response[ "success" ] = true;
			response[ "checkoutUrl" ] = checkout.url;
			response[ "confirmationMessage" ] = "Taking you to the secure payment page...";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}

		// An RSVP: the person's confirmation, with the event, how they'll attend, the calendar file and the cancel link.
		if (not structIsEmpty(rsvpEvent)) {
			rsvp = application.events.getRsvp(submissionId = submissionId);
			if (not structIsEmpty(rsvp)) {
				application.events.sendRsvpEmails(rsvp, "confirmed");
				extraRows = [ { label: "Event", value: rsvp.title }, { label: "People", value: rsvp.partySize } ];
				if (not structIsEmpty(rsvp.location)) { arrayAppend(extraRows, { label: "How", value: rsvp.location.label }); }
				arrayAppend(extraRows, { label: "Places taken", value: application.events.getPlacesTaken(rsvpEvent.eventId) & (rsvpEvent.capacity gt 0 ? " of " & rsvpEvent.capacity : "") });
			}
		}
		try {
			emailWebFormSubmission(webForm, checked.values, extraRows);
		} catch (any cfcatch) {
			// The submission is saved; a mail problem must not make the visitor think it failed.
			cflog(file="galaxieBlogErrors", type="error", text=(request.galaxieLogSite ?: "") & "Form #webForm.alias#: the notification email could not be sent: #cfcatch.message#");
		}

		// "Email me new posts": the usual double opt-in subscription, with the form's email address.
		if (webForm.offerSubscribe and len(arguments.subscribeToBlog)) {
			for (key in webForm.fields) {
				if (key.fieldType eq "email" and structKeyExists(checked.values, key.fieldName) and isValid("email", checked.values[key.fieldName])) {
					try {
						subscribe(email = checked.values[key.fieldName]);
					} catch (any cfcatch) {
						cflog(file="galaxieBlogErrors", type="error", text=(request.galaxieLogSite ?: "") & "Form #webForm.alias#: the subscription could not be started: #cfcatch.message#");
					}
					break;
				}
			}
		}

		response[ "success" ] = true;
		response[ "confirmationMessage" ] = webForm.confirmationMessage;
		response[ "confirmationUrl" ] = webForm.confirmationUrl;
		if (not structIsEmpty(rsvp)) {
			// An RSVP stays on the event page and says so plainly.
			response[ "confirmationUrl" ] = "";
			response[ "confirmationMessage" ] = "You have a place" & (rsvp.partySize gt 1 ? " for " & rsvp.partySize & " people" : "") & ". We've emailed you a confirmation with a calendar file and a link to cancel if your plans change.";
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	private void function forgetWebFormToken(
		required string token
	) output="false" {
		lock scope="session" type="exclusive" timeout="10" {
			if (structKeyExists(session, "webFormTokens") and isStruct(session.webFormTokens)) {
				structDelete(session.webFormTokens, arguments.token);
			}
		}
	}

	private void function emailWebFormSubmission(
		required struct webForm,
		required struct values,
		array extraRows = [] hint="More [{ label, value }] rows, eg. an RSVP's event and number of people."
	) output="false" hint="Emails a new submission to the form's notify addresses (or the blog's own address), using the blog's branded email." {
		var recipients = len(arguments.webForm.notifyEmails) ? arguments.webForm.notifyEmails : application.BlogDbObj.getBlogEmail();
		var body = "";
		var emailBody = "";
		var field = "";
		var recipient = "";
		savecontent variable="body" {
			writeOutput('
			<table cellpadding="5" cellspacing="5" border="0" align="left">
				<tr><td align="right" valign="top">Sent:</td><td align="left">#dateFormat(application.blog.blogNow())# #timeFormat(application.blog.blogNow())#</td></tr>');
			for (field in arguments.webForm.fields) {
				writeOutput('
					<tr>
						<td align="right" valign="top">#encodeForHtml(field.label)#:</td>
						<td align="left">#replaceNoCase(encodeForHtml(structKeyExists(arguments.values, field.fieldName) ? arguments.values[field.fieldName] : ""), "&##xa;", "<br/>", "all")#</td>
					</tr>');
			}
			for (field in arguments.extraRows) {
				writeOutput('
					<tr><td align="right" valign="top">#encodeForHtml(field.label)#:</td><td align="left">#encodeForHtml(field.value)#</td></tr>');
			}
			writeOutput('
			</table>
		');
		}
		emailBody = RendererObj.renderEmail(
			email = listFirst(recipients),
			emailTitle = "New: #arguments.webForm.title#",
			emailDesc = "Sent with the form #arguments.webForm.title# on #application.BlogDbObj.getBlogTitle()#",
			emailBody = body,
			callToActionText = "",
			callToActionLink = ""
		);
		cfloop(list = recipients, index = "recipient") {
			if (isValid("email", trim(recipient))) {
				UtilsObj.mail(to = trim(recipient), subject = "#arguments.webForm.title# - #application.BlogDbObj.getBlogTitle()#", body = emailBody);
			}
		}
	}

}
