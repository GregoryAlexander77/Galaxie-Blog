<cfcomponent displayName="Forms" extends="ApiBase" output="false" hint="Forms the blog owner builds, their answers, and the forms visitors fill in. Called by the browser (2026-11-22, split out of ProxyController.cfc).">


	<cffunction name="useReadyMadeForm" access="remote" returnformat="json" output="false"
			hint="Insert Form (window 86, 2026-10-17) and a scene's Form section: a new form made from a ready-made choice - each use its own copy (WebForms.cfc useReadyMade, 2026-10-20). Returns { success, webFormId, alias, title, publicList, errors }.">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="key" type="string" required="false" default="">
		<cfargument name="usedFor" type="string" required="false" default="" hint="The post, page or scene it's for; the new form is named after it.">
		<cfset var response = { "success": false, "webFormId": 0, "alias": "", "title": "", "publicList": false, "errors": [] }>
		<cfset var result = {}>
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<cfset secureFunction('EditServerSetting')>
		<cfif application.Udf.isLoggedIn()>
			<cfset result = application.webForms.useReadyMade(left(trim(arguments.key), 40), left(trim(arguments.usedFor), 80))>
			<cfset response = { "success": result.success, "webFormId": result.webFormId, "alias": result.alias, "title": result.title, "publicList": result.publicList, "errors": result.errors }>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="getWebFormQuickEdit" access="remote" returnformat="json" output="false"
			hint="A scene's Form section (2026-10-20): the form's quick-edit view (WebForms.cfc getQuickEdit). Returns { success, form }.">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="webFormId" required="false" default="0">
		<cfset var response = { "success": false, "form": {} }>
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<cfset secureFunction('EditServerSetting')>
		<cfif application.Udf.isLoggedIn() and isValid("integer", arguments.webFormId)>
			<cfset response[ "form" ] = application.webForms.getQuickEdit(val(arguments.webFormId))>
			<cfset response[ "success" ] = not structIsEmpty(response.form)>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="saveWebFormQuickEdit" access="remote" returnformat="json" output="false"
			hint="A scene's Form section (2026-10-20): saves the quick edit (WebForms.cfc saveQuickEdit). fieldsJson = [{ webFormFieldId, label, required }]. Returns { success, errorMessage }.">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="webFormId" required="false" default="0">
		<cfargument name="description" type="string" required="false" default="">
		<cfargument name="buttonLabel" type="string" required="false" default="">
		<cfargument name="notifyEmails" type="string" required="false" default="">
		<cfargument name="fieldsJson" type="string" required="false" default="[]">
		<cfset var response = { "success": false, "errorMessage": "" }>
		<cfset var fieldList = []>
		<cfset var saveResult = {}>
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<cfset secureFunction('EditServerSetting')>
		<cfif application.Udf.isLoggedIn() and isValid("integer", arguments.webFormId)>
			<cftry>
				<cfset fieldList = isJSON(arguments.fieldsJson) ? deserializeJSON(arguments.fieldsJson) : []>
				<cfif not isArray(fieldList)><cfset fieldList = []></cfif>
				<cfset saveResult = application.webForms.saveQuickEdit(val(arguments.webFormId), arguments.description, arguments.buttonLabel, arguments.notifyEmails, fieldList)>
				<cfif saveResult.success>
					<cfset flushWebFormPosts(saveResult.changedPostIds)>
					<cfset application.events.flushEventPosts(application.events.getPostIdsForForm(val(saveResult.webFormId)))>
				</cfif>
				<cfset response[ "success" ] = saveResult.success>
				<cfset response[ "errorMessage" ] = arrayToList(saveResult.errors, " ")>
				<cfcatch type="any">
					<cfset response[ "errorMessage" ] = "The form could not be saved: " & cfcatch.message>
				</cfcatch>
			</cftry>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<!--- ********************************************************************************************************************
		Forms (2026-10-13) - the admin site's Forms windows (83 the list, 84 the editor, 85 the submissions). The work is done by
		application.webForms (models/WebForms.cfc). Forms collect visitors' personal details, so these need the same
		capability as Blog Settings (EditServerSetting).
	********************************************************************************************************************* --->

	<cffunction name="getWebFormsForGrid" access="remote" returnformat="json" output="false"
			hint="The Forms grid (window 83), Kendo or jsGrid - same shape convention as getPageCollectionsForGrid.">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="gridType" required="no" default="kendo" hint="Either kendo or jsGrid">
		<!--- Not used for filtering (the grid filters client-side) - declared so jsGrid's field-based filter query params don't trip strict argument matching. --->
		<cfargument name="title" required="no" default="">
		<cfargument name="alias" required="no" default="">
		<cfargument name="status" required="no" default="">

		<cfset var data = []>
		<cfset var thisForm = "">
		<cfset var jsonString = "">

		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfif application.serverProduct eq 'Lucee'><cfreturn "Invalid token"><cfelse><cfreturn serializeJSON("Invalid token")></cfif>
		</cfif>
		<cfset secureFunction('EditServerSetting')>

		<cfloop array="#application.webForms.getForms()#" index="thisForm">
			<cfset arrayAppend(data, [
				"WebFormId": thisForm.webFormId,
				"Title": thisForm.title,
				"Alias": thisForm.alias,
				"FieldCount": thisForm.fieldCount,
				"SubmissionCount": thisForm.submissionCount,
				"LastSubmission": isDate(thisForm.lastSubmission) ? dateTimeFormat(thisForm.lastSubmission, "yyyy-mm-dd'T'HH:nn:ss") : "",
				"Status": thisForm.active ? "Active" : "Not active"
			])>
		</cfloop>

		<cfinvoke component="#jsonArray#" method="convertHqlQuery2JsonStruct" returnvariable="jsonString">
			<cfinvokeargument name="hqlQueryObj" value="#data#">
			<cfinvokeargument name="includeTotal" value="false">
			<cfinvokeargument name="overRideTotal" value="false">
			<cfinvokeargument name="newTotal" value="">
			<cfif arguments.gridType eq 'jsGrid'>
				<cfinvokeargument name="includeDataHandle" value="true">
				<cfinvokeargument name="dataHandleName" value="data">
			<cfelse>
				<cfinvokeargument name="includeDataHandle" value="false">
				<cfinvokeargument name="dataHandleName" value="">
			</cfif>
			<cfif application.serverProduct eq 'Lucee'>
				<cfinvokeargument name="serializeData" value="false">
			</cfif>
		</cfinvoke>
		<cfreturn jsonString>
	</cffunction>

	<cffunction name="getWebFormSubmissionsForGrid" access="remote" returnformat="json" output="false"
			hint="The Form Submissions grid (window 85), Kendo or jsGrid. ValuesHtml holds every value under its field label, already HTML-encoded here, in the form's field order.">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="gridType" required="no" default="kendo" hint="Either kendo or jsGrid">
		<cfargument name="webFormId" required="no" default="0">
		<cfargument name="name" required="no" default="">
		<cfargument name="email" required="no" default="">
		<cfargument name="valuesText" required="no" default="">

		<cfset var data = []>
		<cfset var webForm = "">
		<cfset var labels = {}>
		<cfset var thisField = "">
		<cfset var thisSubmission = "">
		<cfset var keys = []>
		<cfset var key = "">
		<cfset var html = "">
		<cfset var text = "">
		<cfset var jsonString = "">

		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfif application.serverProduct eq 'Lucee'><cfreturn "Invalid token"><cfelse><cfreturn serializeJSON("Invalid token")></cfif>
		</cfif>
		<cfset secureFunction('EditServerSetting')>

		<cfset webForm = isNumeric(arguments.webFormId) ? application.webForms.getForm(webFormId = val(arguments.webFormId)) : {}>
		<cfif not structIsEmpty(webForm)>
			<cfloop array="#webForm.fields#" index="thisField">
				<cfset labels[thisField.fieldName] = thisField.label>
			</cfloop>
			<cfloop array="#application.webForms.getSubmissions(val(arguments.webFormId))#" index="thisSubmission">
				<!--- The form's own field order first, then the keys of fields that were removed since. --->
				<cfset keys = []>
				<cfloop array="#webForm.fields#" index="thisField">
					<cfif structKeyExists(thisSubmission.values, thisField.fieldName)><cfset arrayAppend(keys, thisField.fieldName)></cfif>
				</cfloop>
				<cfloop collection="#thisSubmission.values#" item="key">
					<cfif not structKeyExists(labels, key)><cfset arrayAppend(keys, key)></cfif>
				</cfloop>
				<cfset html = "">
				<cfset text = "">
				<cfloop array="#keys#" index="key">
					<cfset html = html & "<div><b>" & encodeForHtml(structKeyExists(labels, key) ? labels[key] : key) & ":</b> " & replaceNoCase(encodeForHtml(thisSubmission.values[key]), "&##xa;", "<br/>", "all") & "</div>">
					<cfset text = text & (structKeyExists(labels, key) ? labels[key] : key) & ": " & thisSubmission.values[key] & " ">
				</cfloop>
				<cfset arrayAppend(data, [
					"WebFormSubmissionId": thisSubmission.webFormSubmissionId,
					"Sent": dateTimeFormat(thisSubmission.created, "yyyy-mm-dd'T'HH:nn:ss"),
					"Name": thisSubmission.name,
					"Email": thisSubmission.email,
					"ValuesHtml": html,
					"ValuesText": text,
					"Hidden": thisSubmission.status eq "hidden"
				])>
			</cfloop>
		</cfif>

		<cfinvoke component="#jsonArray#" method="convertHqlQuery2JsonStruct" returnvariable="jsonString">
			<cfinvokeargument name="hqlQueryObj" value="#data#">
			<cfinvokeargument name="includeTotal" value="false">
			<cfinvokeargument name="overRideTotal" value="false">
			<cfinvokeargument name="newTotal" value="">
			<cfif arguments.gridType eq 'jsGrid'>
				<cfinvokeargument name="includeDataHandle" value="true">
				<cfinvokeargument name="dataHandleName" value="data">
			<cfelse>
				<cfinvokeargument name="includeDataHandle" value="false">
				<cfinvokeargument name="dataHandleName" value="">
			</cfif>
			<cfif application.serverProduct eq 'Lucee'>
				<cfinvokeargument name="serializeData" value="false">
			</cfif>
		</cfinvoke>
		<cfreturn jsonString>
	</cffunction>

	<cffunction name="saveWebForm" access="remote" returnformat="json" output="false"
			hint="Saves a form and its fields from the form editor (window 84).">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="formJson" type="string" default="{}" required="false" hint="JSON: webFormId, title, description, buttonLabel, confirmationMessage, confirmationUrl, notifyEmails, offerSubscribe, requireCaptcha, active, fields[].">

		<cfset var response = { "success": false, "errorMessage": "", "webFormId": 0 }>
		<cfset var formData = "">
		<cfset var saveResult = "">

		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<cfset secureFunction('EditServerSetting')>

		<cfif application.Udf.isLoggedIn()>
			<cftry>
				<cfset formData = deserializeJson(arguments.formJson)>
				<cfif not isStruct(formData)>
					<cfset formData = {}>
				</cfif>
				<cfset saveResult = application.webForms.saveForm(formData)>
				<!--- The posts the form joined or left under "Show on" have cached pages without (or with) it. --->
				<cfif saveResult.success>
					<cfset flushWebFormPosts(saveResult.changedPostIds)>
					<!--- And the event posts that use it for sign-ups: their cached card shows Sign up only while the form is active (2026-10-19). --->
					<cfset application.events.flushEventPosts(application.events.getPostIdsForForm(val(saveResult.webFormId)))>
				</cfif>
				<cfset response[ "success" ] = saveResult.success>
				<cfset response[ "webFormId" ] = saveResult.webFormId>
				<cfset response[ "errorMessage" ] = arrayToList(saveResult.errors, "<br/>")>
				<cfcatch type="any">
					<cfset response[ "errorMessage" ] = "The form could not be saved: " & cfcatch.message>
				</cfcatch>
			</cftry>
		</cfif>

		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="deleteWebForm" access="remote" returnformat="json" output="false"
			hint="Deletes a form, its fields and all of its submissions (Forms window 83).">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="webFormId" default="0" required="true">

		<cfset var response = { "success": false, "errorMessage": "" }>

		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<cfset secureFunction('EditServerSetting')>

		<cfif application.Udf.isLoggedIn() and isNumeric(arguments.webFormId)>
			<cftry>
				<cfset local.shownOn = application.webForms.getShowOnPosts(val(arguments.webFormId))>
				<!--- And the event posts using it for sign-ups (2026-10-19), found before it goes. --->
				<cfset local.eventPosts = application.events.getPostIdsForForm(val(arguments.webFormId))>
				<cfset response[ "success" ] = application.webForms.deleteForm(val(arguments.webFormId))>
				<cfif not response.success>
					<cfset response[ "errorMessage" ] = "That form no longer exists.">
				<cfelse>
					<!--- The posts it was shown on have cached pages with it. --->
					<cfset local.shownOnIds = []>
					<cfloop array="#local.shownOn#" index="local.shownOnPost">
						<cfset arrayAppend(local.shownOnIds, local.shownOnPost.postId)>
					</cfloop>
					<cfset flushWebFormPosts(local.shownOnIds)>
					<cfset application.events.flushEventPosts(local.eventPosts)>
				</cfif>
				<cfcatch type="any">
					<cfset response[ "errorMessage" ] = "The form could not be deleted: " & cfcatch.message>
				</cfcatch>
			</cftry>
		</cfif>

		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="deleteWebFormSubmission" access="remote" returnformat="json" output="false"
			hint="Permanently deletes one submission (Submissions window 85).">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="webFormSubmissionId" default="0" required="true">

		<cfset var response = { "success": false, "errorMessage": "" }>

		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<cfset secureFunction('EditServerSetting')>

		<cfif application.Udf.isLoggedIn() and isNumeric(arguments.webFormSubmissionId)>
			<cftry>
				<cfset response[ "success" ] = application.webForms.deleteSubmission(val(arguments.webFormSubmissionId))>
				<cfif not response.success>
					<cfset response[ "errorMessage" ] = "That submission no longer exists.">
				</cfif>
				<cfcatch type="any">
					<cfset response[ "errorMessage" ] = "The submission could not be deleted: " & cfcatch.message>
				</cfcatch>
			</cftry>
		</cfif>

		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="setWebFormSubmissionHidden" access="remote" returnformat="json" output="false"
			hint="Hides a submission from the form's public sign-up list, or shows it again (Submissions window 85). It keeps its spot under the choice limits.">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="webFormSubmissionId" default="0" required="true">
		<cfargument name="hidden" default="true" required="false">

		<cfset var response = { "success": false, "errorMessage": "" }>

		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<cfset secureFunction('EditServerSetting')>

		<cfif application.Udf.isLoggedIn() and isNumeric(arguments.webFormSubmissionId)>
			<cftry>
				<cfset response[ "success" ] = application.webForms.setSubmissionHidden(val(arguments.webFormSubmissionId), isBoolean(arguments.hidden) and arguments.hidden)>
				<cfif not response.success>
					<cfset response[ "errorMessage" ] = "That submission no longer exists.">
				</cfif>
				<cfcatch type="any">
					<cfset response[ "errorMessage" ] = "The submission could not be changed: " & cfcatch.message>
				</cfcatch>
			</cftry>
		</cfif>

		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="createPageForWebForm" access="remote" returnformat="json" output="false"
			hint="Creates a draft page with the given title from the form editor's 'Show on' list (window 84), when the page the owner wants the form on doesn't exist yet. The owner fills it in and releases it under Pages.">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="title" type="string" default="" required="true">

		<cfset var response = { "success": false, "errorMessage": "", "postId": 0, "title": "" }>
		<cfset var pageTitle = left(trim(arguments.title), 125)>

		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<!--- Building forms needs EditServerSetting; making the page also needs the right to write posts. --->
		<cfset secureFunction('EditServerSetting')>
		<cfset secureFunction('EditPost,ReleasePost')>

		<cfif application.Udf.isLoggedIn()>
			<cfif not len(pageTitle)>
				<cfset response[ "errorMessage" ] = "Type the page's title first.">
			<cfelseif len(application.blog.posts.getPostTitle(pageTitle))>
				<cfset response[ "errorMessage" ] = "A post or page with that title already exists. Choose it from the list instead.">
			<cfelse>
				<cftry>
					<!--- A new post is a draft (not released) until the owner releases it, so nobody sees an empty page. --->
					<cfset response[ "postId" ] = application.blog.posts.insertNewPost(
						postType = "page",
						author = application.blog.users.getUserIdByUserName(session.userName),
						title = pageTitle,
						description = pageTitle)>
					<cfset response[ "title" ] = pageTitle>
					<cfset response[ "success" ] = true>
					<cfcatch type="any">
						<cfset response[ "errorMessage" ] = "The page could not be created: " & cfcatch.message>
					</cfcatch>
				</cftry>
			</cfif>
		</cfif>

		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="exportWebFormSubmissions" access="remote" returntype="void" output="true"
			hint="Downloads a form's submissions as a CSV file (Submissions window 85).">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="webFormId" default="0" required="true">

		<cfset var webForm = "">
		<cfset var fileName = "">

		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfheader statuscode="403">
			<cfcontent type="text/plain" reset="true"><cfoutput>Invalid token</cfoutput><cfabort>
		</cfif>
		<cfset secureFunction('EditServerSetting')>
		<cfif not application.Udf.isLoggedIn() or not isNumeric(arguments.webFormId)>
			<cfheader statuscode="403">
			<cfcontent type="text/plain" reset="true"><cfoutput>Access denied</cfoutput><cfabort>
		</cfif>

		<cfset webForm = application.webForms.getForm(webFormId = val(arguments.webFormId))>
		<cfif structIsEmpty(webForm)>
			<cfheader statuscode="404">
			<cfcontent type="text/plain" reset="true"><cfoutput>That form no longer exists.</cfoutput><cfabort>
		</cfif>
		<cfset fileName = webForm.alias & "-submissions-" & dateFormat(now(), "yyyy-mm-dd") & ".csv">
		<cfheader name="Content-Disposition" value="attachment; filename=#fileName#">
		<!--- The byte order mark makes Excel open the file as UTF-8, so accented characters show correctly. --->
		<cfcontent type="text/csv; charset=utf-8" reset="true"><cfoutput>#chr(65279)##application.webForms.getSubmissionsCsv(val(arguments.webFormId))#</cfoutput><cfabort>
	</cffunction>

	<!--- ********************************************************************************************************************
		Forms on the site (2026-10-13) - used by visitors, so no login and no admin CSRF token. Instead:
		- getWebFormForPage gives each visitor's page a one-time token kept in their session (session.webFormTokens);
		- submitWebForm accepts a token only once, and only when it is at least 3 seconds old (a person takes longer than that to
		  fill in a form, a bot usually doesn't) and at most 6 hours old;
		- a hidden field ("website") that only bots fill in: such a submission is answered as if it worked, and nothing is kept;
		- at most 10 submissions an hour from one IP address (application.webFormRateLimit);
		- the blog's captcha when the form asks for it, checked here against the session's word (same rule as comments).
		Called by assets/js/webForms.js.
	********************************************************************************************************************* --->

	<cffunction name="getWebFormForPage" access="remote" returnformat="json" output="false"
			hint="The HTML of an active form, by alias, with a one-time token for sending it. For an event's RSVP (eventPostId), the form also asks how many people and how they'll attend, with the places left above it - or, when sign-ups aren't open, only says why (closed: true).">
		<cfargument name="alias" type="string" required="false" default="">
		<cfargument name="eventPostId" required="false" default="0">

		<cfset var response = { "success": false, "html": "", "token": "", "captcha": false, "message": "", "closed": false, "placesText": "", "priceText": "", "signIn": false, "signedInAs": "", "prefill": {}, "lockedFields": [] }>
		<cfset var formMember = {}>
		<cfset var memberValues = {}>
		<cfset var rsvpEvent = {}>
		<cfset var rsvpState = {}>
		<cfset var extraHtml = "">
		<cfset var webForm = application.webForms.getForm(alias = left(trim(arguments.alias), 100))>
		<cfset var token = "">
		<cfset var key = "">
		<cfset var showCaptcha = false>

		<!--- An RSVP: the event has to use this form. --->
		<cfif isValid("integer", arguments.eventPostId) and arguments.eventPostId gt 0 and not structIsEmpty(webForm)>
			<cfset rsvpEvent = application.events.getEvent(val(arguments.eventPostId))>
			<cfif structIsEmpty(rsvpEvent) or rsvpEvent.webFormId neq webForm.webFormId>
				<cfset webForm = {}>
			<cfelse>
				<cfset rsvpState = application.events.getRsvpState(rsvpEvent)>
				<cfset response[ "placesText" ] = application.events.placesText(rsvpState)>
				<cfset response[ "priceText" ] = rsvpState.priceText>
			</cfif>
		</cfif>
		<!--- A form that needs a sign-in (2026-11-19): who is signed in. With member accounts off nobody can be, so it isn't shown. --->
		<cfif not structIsEmpty(webForm) and webForm.sendAccess eq "members" and structKeyExists(application, "members") and application.members.isEnabled()>
			<cfset formMember = application.members.getCurrentMember()>
		</cfif>
		<cfif structIsEmpty(webForm) or not webForm.active or (webForm.sendAccess eq "members" and not (structKeyExists(application, "members") and application.members.isEnabled()))>
			<cfset response[ "message" ] = "This form is not available.">
		<cfelseif not structIsEmpty(rsvpState) and not rsvpState.open>
			<cfset response[ "success" ] = true>
			<cfset response[ "closed" ] = true>
			<cfset response[ "message" ] = rsvpState.message>
		<cfelseif webForm.sendAccess eq "members" and structIsEmpty(formMember)>
			<cfset response[ "success" ] = true>
			<cfset response[ "signIn" ] = true>
			<cfset response[ "message" ] = "Please sign in first. No password needed: use your email address or an account you already have, like Google or Microsoft.">
		<cfelseif webForm.sendAccess eq "members" and webForm.publicList and isDate(application.webForms.getMemberSentDate(webForm, formMember.email))>
			<!--- One each: they already sent it. --->
			<cfset response[ "success" ] = true>
			<cfset response[ "closed" ] = true>
			<cfset response[ "message" ] = "You've already sent this with " & formMember.email & ". " & webForm.confirmationMessage>
		<cfelse>
			<cfif not structIsEmpty(rsvpState)>
				<cfset extraHtml = application.events.renderRsvpExtrasHtml(rsvpEvent, rsvpState, "webForm" & webForm.webFormId & "_")>
			</cfif>
			<cfset showCaptcha = webForm.requireCaptcha and captchaRequired()>
			<cfset token = lCase(replace(createUUID(), "-", "", "all"))>
			<cflock scope="session" type="exclusive" timeout="10">
				<cfif not structKeyExists(session, "webFormTokens") or not isStruct(session.webFormTokens)>
					<cfset session.webFormTokens = {}>
				</cfif>
				<!--- Keep the session small: drop tokens older than 6 hours, and never keep more than 20. --->
				<cfloop collection="#session.webFormTokens#" item="key">
					<cfif dateDiff("h", session.webFormTokens[key].issued, now()) gte 6>
						<cfset structDelete(session.webFormTokens, key)>
					</cfif>
				</cfloop>
				<cfif structCount(session.webFormTokens) gte 20>
					<cfset session.webFormTokens = {}>
				</cfif>
				<cfset session.webFormTokens[token] = { webFormId: webForm.webFormId, issued: now() }>
			</cflock>
			<cfset response[ "success" ] = true>
			<cfset response[ "html" ] = application.webForms.renderFormHtml(webForm, showCaptcha, application.webForms.getChoiceCounts(webForm), extraHtml)>
			<cfset response[ "token" ] = token>
			<cfset response[ "captcha" ] = showCaptcha>
			<cfif not structIsEmpty(formMember)>
				<cfset memberValues = application.webForms.getMemberValues(webForm, formMember)>
				<cfset response[ "signedInAs" ] = formMember.email>
				<cfset response[ "prefill" ] = memberValues.prefill>
				<cfset response[ "lockedFields" ] = memberValues.locked>
			</cfif>
		</cfif>

		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="getWebFormListForPage" access="remote" returnformat="json" output="false"
			hint="A form's public sign-up list for a post or page (assets/js/webForms.js). Only for an active form whose list was made public; the form's private fields, such as email, are never in it.">
		<cfargument name="alias" type="string" required="false" default="">

		<cfset var response = { "success": false, "html": "" }>
		<cfset var webForm = application.webForms.getForm(alias = left(trim(arguments.alias), 100))>

		<cfif not structIsEmpty(webForm) and webForm.active and webForm.publicList>
			<cfset response[ "html" ] = application.webForms.renderPublicListHtml(webForm)>
			<cfset response[ "success" ] = true>
		</cfif>

		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="submitWebForm" access="remote" returnformat="json" output="false"
			hint="Checks and stores what a visitor sent with a form, emails the blog owner, and starts the subscription when asked.">
		<cfargument name="alias" type="string" required="false" default="">
		<cfargument name="token" type="string" required="false" default="">
		<cfargument name="valuesJson" type="string" required="false" default="{}" hint="The fields' values, keyed by field name. A checkbox group's choices come comma separated.">
		<cfargument name="captchaText" type="string" required="false" default="">
		<cfargument name="website" type="string" required="false" default="" hint="The hidden field only bots fill in.">
		<cfargument name="subscribeToBlog" type="string" required="false" default="">
		<cfargument name="postId" required="false" default="0">
		<cfargument name="eventPostId" required="false" default="0" hint="An event RSVP (Events.cfc): the event's post.">
		<cfargument name="rsvpPartySize" required="false" default="1">
		<cfargument name="rsvpLocation" required="false" default="0">

		<cfset var response = { "success": false, "errors": {}, "message": "", "confirmationMessage": "", "confirmationUrl": "", "newToken": "", "placesText": "", "checkoutUrl": "" }>
		<cfset var rsvpAmount = 0>
		<cfset var checkout = {}>
		<cfset var backTo = "">
		<cfset var rsvpEvent = {}>
		<cfset var rsvpChecked = {}>
		<cfset var rsvpEmail = "">
		<cfset var rsvp = {}>
		<cfset var extraRows = []>
		<cfset var webForm = application.webForms.getForm(alias = left(trim(arguments.alias), 100))>
		<cfset var issued = "">
		<cfset var ip = cgi.remote_addr>
		<cfset var recent = []>
		<cfset var stamp = "">
		<cfset var sent = {}>
		<cfset var checked = "">
		<cfset var submissionId = 0>
		<cfset var key = "">
		<cfset var formMember = {}>
		<cfset var memberDuplicate = "">

		<cfif structIsEmpty(webForm) or not webForm.active>
			<cfset response[ "message" ] = "This form is not available any more.">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<!--- A form that needs a sign-in (2026-11-19): checked here too, as hiding the form stops no one. --->
		<cfif webForm.sendAccess eq "members">
			<cfif structKeyExists(application, "members") and application.members.isEnabled()>
				<cfset formMember = application.members.getCurrentMember()>
			</cfif>
			<cfif structIsEmpty(formMember)>
				<cfset response[ "message" ] = "Please sign in first, then send the form again.">
				<cfset response[ "signIn" ] = true>
				<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
			</cfif>
		</cfif>
		<!--- An RSVP: the event has to use this form. --->
		<cfif isValid("integer", arguments.eventPostId) and arguments.eventPostId gt 0>
			<cfset rsvpEvent = application.events.getEvent(val(arguments.eventPostId))>
			<cfif structIsEmpty(rsvpEvent) or rsvpEvent.webFormId neq webForm.webFormId>
				<cfset response[ "message" ] = "Sign-ups for this event are not available any more.">
				<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
			</cfif>
		</cfif>

		<!--- The token: issued to this visitor's session for this form, at least 3 seconds ago, used once. --->
		<cflock scope="session" type="exclusive" timeout="10">
			<cfif structKeyExists(session, "webFormTokens") and isStruct(session.webFormTokens) and structKeyExists(session.webFormTokens, arguments.token) and session.webFormTokens[arguments.token].webFormId eq webForm.webFormId>
				<cfset issued = session.webFormTokens[arguments.token].issued>
			</cfif>
		</cflock>
		<cfif not isDate(issued) or dateDiff("h", issued, now()) gte 6>
			<cfset response[ "message" ] = "This page has been open for a long time, or the form was already sent. Please reload the page and try again.">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<cfif dateDiff("s", issued, now()) lt 3>
			<cfset response[ "message" ] = "That was very quick - please check the form and send it again.">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>

		<!--- The honeypot: answer as if it worked, keep nothing. --->
		<cfif len(trim(arguments.website))>
			<cfset forgetWebFormToken(arguments.token)>
			<cfset response[ "success" ] = true>
			<cfset response[ "confirmationMessage" ] = webForm.confirmationMessage>
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>

		<!--- At most 10 submissions an hour from one address. --->
		<cflock name="galaxieWebFormRateLimit" type="exclusive" timeout="10">
			<cfif not structKeyExists(application, "webFormRateLimit") or not isStruct(application.webFormRateLimit)>
				<cfset application.webFormRateLimit = {}>
			</cfif>
			<cfloop collection="#application.webFormRateLimit#" item="key">
				<cfset recent = []>
				<cfloop array="#application.webFormRateLimit[key]#" index="stamp">
					<cfif dateDiff("n", stamp, now()) lt 60><cfset arrayAppend(recent, stamp)></cfif>
				</cfloop>
				<cfif arrayLen(recent)><cfset application.webFormRateLimit[key] = recent><cfelse><cfset structDelete(application.webFormRateLimit, key)></cfif>
			</cfloop>
			<cfset recent = structKeyExists(application.webFormRateLimit, ip) ? application.webFormRateLimit[ip] : []>
			<cfif arrayLen(recent) gte 10>
				<cfset response[ "message" ] = "Too many forms have been sent from your connection in the last hour. Please try again later.">
				<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
			</cfif>
		</cflock>

		<!--- The captcha, when the form asks for it (same rule as the comment form: not for a signed-in user). --->
		<cfif webForm.requireCaptcha and captchaRequired()>
			<cfif not structKeyExists(session, "captchaText") or not len(session.captchaText) or not len(trim(arguments.captchaText)) or trim(arguments.captchaText) neq session.captchaText>
				<cfset response[ "errors" ][ "captchaText" ] = "The text from the image did not match. Please try again.">
				<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
			</cfif>
		</cfif>

		<!--- The values. --->
		<cftry>
			<cfset sent = deserializeJSON(arguments.valuesJson)>
			<cfcatch type="any"><cfset sent = {}></cfcatch>
		</cftry>
		<cfif not isStruct(sent)><cfset sent = {}></cfif>
		<!--- Checked and stored inside one lock per form, so the choice limits (WebForms.cfc) are counted and taken together: two
		people can't both get the last spot. Forms without limits don't read the submissions, so the lock costs them nothing. --->
		<cflock name="galaxieWebForm_#webForm.webFormId#" type="exclusive" timeout="20">
			<!--- Signed in: their account's email address, whatever was typed. --->
			<cfif not structIsEmpty(formMember)>
				<cfloop array="#application.webForms.getMemberValues(webForm, formMember).locked#" index="key">
					<cfset sent[key] = formMember.email>
				</cfloop>
			</cfif>
			<cfset checked = application.webForms.validateSubmission(webForm, sent, application.webForms.getChoiceCounts(webForm))>
			<!--- And with a public list, once each (inside the lock, so two tabs can't both get in). --->
			<cfif checked.valid and not structIsEmpty(formMember) and webForm.publicList and isDate(application.webForms.getMemberSentDate(webForm, formMember.email))>
				<cfset checked.valid = false>
				<cfset memberDuplicate = "You've already sent this with " & formMember.email & ".">
			</cfif>
			<!--- An RSVP: the person's email is needed (confirmation, cancel link, duplicates), then open, party size, how they'll attend and the places left are checked here, inside the lock, right before saving. --->
			<cfif not structIsEmpty(rsvpEvent)>
				<cfloop array="#webForm.fields#" index="key">
					<cfif key.fieldType eq "email">
						<cfset rsvpEmail = structKeyExists(checked.values, key.fieldName) ? checked.values[key.fieldName] : "">
						<cfif not isValid("email", rsvpEmail) and not structKeyExists(checked.errors, key.fieldName)>
							<cfset checked.errors[key.fieldName] = "Please enter your email address, so we can confirm your place.">
						</cfif>
						<cfbreak>
					</cfif>
				</cfloop>
				<cfset rsvpChecked = application.events.checkRsvp(rsvpEvent, rsvpEmail, arguments.rsvpPartySize, arguments.rsvpLocation)>
				<cfset structAppend(checked.errors, rsvpChecked.errors, false)>
				<cfset checked.valid = structIsEmpty(checked.errors) and rsvpChecked.valid>
			</cfif>
			<cfif checked.valid and not structIsEmpty(rsvpEvent)>
				<!--- A paid event (2026-10-15): the places are held while they pay; see Events.cfc. --->
				<cfset rsvpAmount = rsvpEvent.price gt 0 ? round(rsvpEvent.price * rsvpChecked.partySize * 100) / 100 : 0>
				<cfset submissionId = application.webForms.saveSubmission(webForm, checked.values, val(arguments.eventPostId), { eventId: rsvpEvent.eventId, partySize: rsvpChecked.partySize, locationOptionId: rsvpChecked.locationOptionId, amountTotal: rsvpAmount })>
			<cfelseif checked.valid>
				<!--- Accepted: store it, then spend the token and the captcha word, count it, and tell the owner below. --->
				<cfset submissionId = application.webForms.saveSubmission(webForm, checked.values, isNumeric(arguments.postId) ? val(arguments.postId) : 0)>
			</cfif>
		</cflock>
		<cfif not checked.valid>
			<cfset response[ "errors" ] = checked.errors>
			<cfset response[ "message" ] = len(memberDuplicate) ? memberDuplicate : (structIsEmpty(checked.errors) and not structIsEmpty(rsvpChecked) and len(rsvpChecked.message) ? rsvpChecked.message : "Please check the highlighted fields.")>
			<cfif not structIsEmpty(rsvpEvent)><cfset response[ "placesText" ] = application.events.placesText(application.events.getRsvpState(rsvpEvent))></cfif>
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>

		<cfset forgetWebFormToken(arguments.token)>
		<cfif structKeyExists(session, "captchaText")><cfset structDelete(session, "captchaText")></cfif>
		<cflock name="galaxieWebFormRateLimit" type="exclusive" timeout="10">
			<cfif not structKeyExists(application.webFormRateLimit, ip)><cfset application.webFormRateLimit[ip] = []></cfif>
			<cfset arrayAppend(application.webFormRateLimit[ip], now())>
		</cflock>
		<!--- A paid RSVP: off to Stripe's payment page. Nothing is confirmed or emailed until the verified payment webhook
		(api/stripeWebhook.cfm) arrives; the form's own notification waits for it too. --->
		<cfif not structIsEmpty(rsvpEvent) and rsvpAmount gt 0>
			<cfset rsvp = application.events.getRsvp(submissionId = submissionId)>
			<cfset backTo = listFirst(rsvp.postUrl, "?##")>
			<cfset checkout = application.payments.createRsvpCheckout(
				submissionId = submissionId,
				itemName = rsvp.title & (rsvp.partySize gt 1 ? " (" & rsvp.partySize & " people)" : ""),
				itemDescription = application.events.whenText(rsvpEvent),
				amount = rsvpAmount,
				currencyCode = application.payments.getCurrency(),
				email = rsvp.email,
				successUrl = backTo & "?rsvpCheckout={CHECKOUT_SESSION_ID}",
				cancelUrl = backTo & "?rsvpCancelled=" & rsvp.manageToken
			)>
			<cfif not checkout.success>
				<cfset application.events.expireHeldRsvp(submissionId)>
				<cfset response[ "message" ] = checkout.message>
				<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
			</cfif>
			<cfset response[ "success" ] = true>
			<cfset response[ "checkoutUrl" ] = checkout.url>
			<cfset response[ "confirmationMessage" ] = "Taking you to the secure payment page...">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>

		<!--- An RSVP: the person's confirmation, with the event, how they'll attend, the calendar file and the cancel link. --->
		<cfif not structIsEmpty(rsvpEvent)>
			<cfset rsvp = application.events.getRsvp(submissionId = submissionId)>
			<cfif not structIsEmpty(rsvp)>
				<cfset application.events.sendRsvpEmails(rsvp, "confirmed")>
				<cfset extraRows = [ { label: "Event", value: rsvp.title }, { label: "People", value: rsvp.partySize } ]>
				<cfif not structIsEmpty(rsvp.location)><cfset arrayAppend(extraRows, { label: "How", value: rsvp.location.label })></cfif>
				<cfset arrayAppend(extraRows, { label: "Places taken", value: application.events.getPlacesTaken(rsvpEvent.eventId) & (rsvpEvent.capacity gt 0 ? " of " & rsvpEvent.capacity : "") })>
			</cfif>
		</cfif>
		<cftry>
			<cfset emailWebFormSubmission(webForm, checked.values, extraRows)>
			<cfcatch type="any">
				<!--- The submission is saved; a mail problem must not make the visitor think it failed. --->
				<cflog file="galaxieBlogErrors" type="error" text="Form #webForm.alias#: the notification email could not be sent: #cfcatch.message#">
			</cfcatch>
		</cftry>

		<!--- "Email me new posts": the usual double opt-in subscription, with the form's email address. --->
		<cfif webForm.offerSubscribe and len(arguments.subscribeToBlog)>
			<cfloop array="#webForm.fields#" index="key">
				<cfif key.fieldType eq "email" and structKeyExists(checked.values, key.fieldName) and isValid("email", checked.values[key.fieldName])>
					<cftry>
						<cfset subscribe(email = checked.values[key.fieldName])>
						<cfcatch type="any">
							<cflog file="galaxieBlogErrors" type="error" text="Form #webForm.alias#: the subscription could not be started: #cfcatch.message#">
						</cfcatch>
					</cftry>
					<cfbreak>
				</cfif>
			</cfloop>
		</cfif>

		<cfset response[ "success" ] = true>
		<cfset response[ "confirmationMessage" ] = webForm.confirmationMessage>
		<cfset response[ "confirmationUrl" ] = webForm.confirmationUrl>
		<cfif not structIsEmpty(rsvp)>
			<!--- An RSVP stays on the event page and says so plainly. --->
			<cfset response[ "confirmationUrl" ] = "">
			<cfset response[ "confirmationMessage" ] = "You have a place" & (rsvp.partySize gt 1 ? " for " & rsvp.partySize & " people" : "") & ". We've emailed you a confirmation with a calendar file and a link to cancel if your plans change.">
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="forgetWebFormToken" access="private" returntype="void" output="false">
		<cfargument name="token" type="string" required="true">
		<cflock scope="session" type="exclusive" timeout="10">
			<cfif structKeyExists(session, "webFormTokens") and isStruct(session.webFormTokens)>
				<cfset structDelete(session.webFormTokens, arguments.token)>
			</cfif>
		</cflock>
	</cffunction>

	<cffunction name="emailWebFormSubmission" access="private" returntype="void" output="false"
			hint="Emails a new submission to the form's notify addresses (or the blog's own address), using the blog's branded email.">
		<cfargument name="webForm" type="struct" required="true">
		<cfargument name="values" type="struct" required="true">
		<cfargument name="extraRows" type="array" required="false" default="#[]#" hint="More [{ label, value }] rows, eg. an RSVP's event and number of people.">
		<cfset var recipients = len(arguments.webForm.notifyEmails) ? arguments.webForm.notifyEmails : application.BlogDbObj.getBlogEmail()>
		<cfset var body = "">
		<cfset var emailBody = "">
		<cfset var field = "">
		<cfset var recipient = "">
		<cfsavecontent variable="body"><cfoutput>
			<table cellpadding="5" cellspacing="5" border="0" align="left">
				<tr><td align="right" valign="top">Sent:</td><td align="left">#dateFormat(application.blog.blogNow())# #timeFormat(application.blog.blogNow())#</td></tr>
				<cfloop array="#arguments.webForm.fields#" index="field">
					<tr>
						<td align="right" valign="top">#encodeForHtml(field.label)#:</td>
						<td align="left">#replaceNoCase(encodeForHtml(structKeyExists(arguments.values, field.fieldName) ? arguments.values[field.fieldName] : ""), "&##xa;", "<br/>", "all")#</td>
					</tr>
				</cfloop>
				<cfloop array="#arguments.extraRows#" index="field">
					<tr><td align="right" valign="top">#encodeForHtml(field.label)#:</td><td align="left">#encodeForHtml(field.value)#</td></tr>
				</cfloop>
			</table>
		</cfoutput></cfsavecontent>
		<cfinvoke component="#RendererObj#" method="renderEmail" returnvariable="emailBody">
			<cfinvokeargument name="email" value="#listFirst(recipients)#">
			<cfinvokeargument name="emailTitle" value="New: #arguments.webForm.title#">
			<cfinvokeargument name="emailDesc" value="Sent with the form #arguments.webForm.title# on #application.BlogDbObj.getBlogTitle()#">
			<cfinvokeargument name="emailBody" value="#body#">
			<cfinvokeargument name="callToActionText" value="">
			<cfinvokeargument name="callToActionLink" value="">
		</cfinvoke>
		<cfloop list="#recipients#" index="recipient">
			<cfif isValid("email", trim(recipient))>
				<cfset UtilsObj.mail(to = trim(recipient), subject = "#arguments.webForm.title# - #application.BlogDbObj.getBlogTitle()#", body = emailBody)>
			</cfif>
		</cfloop>
	</cffunction>

</cfcomponent>
	
