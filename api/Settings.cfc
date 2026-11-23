<cfcomponent displayName="Settings" extends="ApiBase" output="false" hint="Blog options and settings, JSON-LD, custom windows, the email and notification logs, import and export, maintenance, the database update and the setup wizard. Called by the browser (2026-11-22, split out of ProxyController.cfc).">


	<cffunction name="getEmailLogForGrid" access="remote" returnformat="json" output="false"
			hint="The Email Log window (118, 2026-10-31): what the blog sent in the last 90 days, newest first (EmailLog.cfc). The grids filter and sort it in the browser. jsGrid gets { data: [...] }, Kendo the array.">
		<cfargument name="csrfToken" default="" required="true">
		<cfargument name="gridType" required="false" default="kendo">
		<cfset var rows = []>
		<cfset var row = "">
		<cfset var response = "">
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<!--- The same rights as the Error Log: the addresses are the blog's subscribers, commenters and members. --->
		<cfset secureFunction('EditUser')>
		<cfset rows = application.blog.getEmailLog().getRows()>
		<cfloop array="#rows#" index="row">
			<cfset row["Sent"] = dateTimeFormat(row["Sent"], "yyyy-mm-dd'T'HH:nn:ss")>
		</cfloop>
		<cfset response = arguments.gridType eq "jsGrid" ? { "data": rows } : rows>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="exportEmailLog" access="remote" returnformat="plain" output="false"
			hint="The Email Log as an Excel file (2026-10-31): the same rows as the window. ExcelExport.cfc.">
		<cfargument name="csrfToken" default="" required="true">
		<cfset var exporter = "">
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfheader statuscode="403">
			<cfreturn "Invalid token">
		</cfif>
		<cfset secureFunction('EditUser')>
		<cfset exporter = createObject("component", application.modelsComponentPath & ".ExcelExport")>
		<cfset exporter.send(exporter.build(application.blog.getEmailLog().getRows(), [
			{ field: "Sent", title: "Sent", type: "date" },
			{ field: "ToAddress", title: "To", width: 36 },
			{ field: "Kind", title: "Kind", width: 20 },
			{ field: "Subject", title: "Subject", width: 60 },
			{ field: "Status", title: "Status", width: 10 },
			{ field: "ErrorMessage", title: "Error", width: 50 }
		], "Email Log"), "email-log-" & dateFormat(now(), "yyyy-mm-dd") & ".xlsx")>
	</cffunction>

	<cffunction name="getNotificationLogForGrid" access="remote" returnformat="json" output="false"
			hint="The Notification Log window (128, 2026-11-16, owner): every notification sent in the last 90 days, newest first (NotificationLog.cfc). The grids filter and sort it in the browser. jsGrid gets { data: [...] }, Kendo the array.">
		<cfargument name="csrfToken" default="" required="true">
		<cfargument name="gridType" required="false" default="kendo">
		<cfset var rows = []>
		<cfset var row = "">
		<cfset var response = "">
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<!--- The same rights as the Email Log: the rows hold subscribers', commenters' and members' names and addresses. --->
		<cfset secureFunction('EditUser')>
		<cfset rows = application.blog.getNotificationLog().getRows()>
		<cfloop array="#rows#" index="row">
			<cfset row["Sent"] = dateTimeFormat(row["Sent"], "yyyy-mm-dd'T'HH:nn:ss")>
		</cfloop>
		<cfset response = arguments.gridType eq "jsGrid" ? { "data": rows } : rows>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="exportNotificationLog" access="remote" returnformat="plain" output="false"
			hint="The Notification Log as an Excel file (2026-11-16, owner): the same rows as the window. ExcelExport.cfc.">
		<cfargument name="csrfToken" default="" required="true">
		<cfset var exporter = "">
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfheader statuscode="403">
			<cfreturn "Invalid token">
		</cfif>
		<cfset secureFunction('EditUser')>
		<cfset exporter = createObject("component", application.modelsComponentPath & ".ExcelExport")>
		<cfset exporter.send(exporter.build(application.blog.getNotificationLog().getRows(), [
			{ field: "Sent", title: "Sent", type: "date" },
			{ field: "Audience", title: "For", width: 10 },
			{ field: "SentTo", title: "Sent to", width: 36 },
			{ field: "Kind", title: "Kind", width: 18 },
			{ field: "Title", title: "Title", width: 26 },
			{ field: "Message", title: "Message", width: 70 },
			{ field: "Cause", title: "Caused by", width: 24 },
			{ field: "Status", title: "Status", width: 40 },
			{ field: "Page", title: "Page", width: 40 }
		], "Notification Log"), "notification-log-" & dateFormat(now(), "yyyy-mm-dd") & ".xlsx")>
	</cffunction>

	<!--- //***********************************************************************************************
		Import and Export (window 41, 2026-11-17, owner): Galaxie Blog packages for backups, moving a blog, and importing
		from other blog software. See models/BlogPackage.cfc. Only for people who can change server settings.
	//************************************************************************************************--->

	<cffunction name="exportBlogPackage" access="remote" returnformat="plain" output="false"
			hint="Downloads this blog's content as a Galaxie Blog package (a zip).">
		<cfargument name="csrfToken" default="" required="true">
		<cfset var made = "">
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfheader statuscode="403">
			<cfreturn "Invalid token">
		</cfif>
		<cfset secureFunction('EditServerSetting')>
		<cfsetting requesttimeout="900">
		<cfset made = createObject("component", application.modelsComponentPath & ".BlogPackage").init().exportPackage()>
		<cfheader name="Content-Disposition" value='attachment; filename="#made.fileName#"'>
		<cfcontent type="application/zip" file="#made.path#" deletefile="true">
	</cffunction>

	<cffunction name="openBlogPackage" access="remote" returnformat="json" output="false"
			hint="Takes an uploaded package and shows what's in it: { success, jobId, preview, errorMessage }. Nothing is imported yet.">
		<cfargument name="csrfToken" default="" required="true">
		<!--- The uploaded file's form field. Declared so strict argument checking accepts it; cffile reads it from the form. --->
		<cfargument name="package" required="false" default="">
		<cfset var response = { "success": false, "errorMessage": "", "jobId": "", "preview": {} }>
		<cfset var uploaded = "">
		<cfset var opened = "">
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<cfset secureFunction('EditServerSetting')>
		<cfsetting requesttimeout="600">
		<cftry>
			<cffile action="upload" fileField="package" destination="#getTempDirectory()#" nameConflict="makeUnique" result="uploaded">
			<cfif lCase(uploaded.serverFileExt) neq "zip">
				<cfset response[ "errorMessage" ] = "Please choose the .zip file of a Galaxie Blog package.">
			<cfelse>
				<cfset opened = createObject("component", application.modelsComponentPath & ".BlogPackage").init().openPackage(uploaded.serverDirectory & "/" & uploaded.serverFile)>
				<cfset response[ "success" ] = true>
				<cfset response[ "jobId" ] = opened.jobId>
				<cfset response[ "preview" ] = opened.preview>
			</cfif>
			<cfcatch type="GalaxiePackage"><cfset response[ "errorMessage" ] = cfcatch.message></cfcatch>
			<cfcatch type="any"><cfset response[ "errorMessage" ] = "The package could not be read: " & cfcatch.message></cfcatch>
		</cftry>
		<cfif isStruct(uploaded) and fileExists(uploaded.serverDirectory & "/" & uploaded.serverFile)>
			<cftry><cffile action="delete" file="#uploaded.serverDirectory#/#uploaded.serverFile#"><cfcatch type="any"></cfcatch></cftry>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="readBlogCfc" access="remote" returnformat="json" output="false"
			hint="Reads a BlogCFC blog from its datasource into an import (importers/BlogCfcImporter.cfc) and shows what's in it: { success, jobId, preview, errorMessage }. Nothing is imported yet.">
		<cfargument name="csrfToken" default="" required="true">
		<cfargument name="dsn" type="string" required="true">
		<cfargument name="blogName" type="string" required="false" default="">
		<cfargument name="enclosureFolder" type="string" required="false" default="">
		<cfset var response = { "success": false, "errorMessage": "", "jobId": "", "preview": {} }>
		<cfset var opened = "">
		<cfset var folder = trim(arguments.enclosureFolder)>
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<cfset secureFunction('EditServerSetting')>
		<cfsetting requesttimeout="600">
		<cfif not reFind("^[A-Za-z0-9_.\- ]{1,100}$", trim(arguments.dsn))>
			<cfset response[ "errorMessage" ] = "Type the datasource's name as it is in the ColdFusion or Lucee Administrator.">
		<cfelseif len(folder) and not directoryExists(folder)>
			<cfset response[ "errorMessage" ] = "There's no folder at " & folder & " on this server.">
		<cfelse>
			<cftry>
				<cfset opened = createObject("component", application.modelsComponentPath & ".importers.BlogCfcImporter").init().build(trim(arguments.dsn), left(trim(arguments.blogName), 50), reReplace(replace(folder, "\", "/", "all"), "/$", ""))>
				<cfset response[ "success" ] = true>
				<cfset response[ "jobId" ] = opened.jobId>
				<cfset response[ "preview" ] = opened.preview>
				<cfcatch type="GalaxiePackage"><cfset response[ "errorMessage" ] = cfcatch.message></cfcatch>
				<cfcatch type="any"><cfset response[ "errorMessage" ] = "BlogCFC could not be read: " & cfcatch.message></cfcatch>
			</cftry>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="readWordPress" access="remote" returnformat="json" output="false"
			hint="Reads an uploaded WordPress export file (importers/WordPressImporter.cfc) into an import and shows what's in it: { success, jobId, preview, errorMessage }. Nothing is imported yet.">
		<cfargument name="csrfToken" default="" required="true">
		<!--- The uploaded file's form field. Declared so strict argument checking accepts it; cffile reads it from the form. --->
		<cfargument name="wordpress" required="false" default="">
		<cfargument name="downloadPictures" required="false" default="true">
		<cfset var response = { "success": false, "errorMessage": "", "jobId": "", "preview": {} }>
		<cfset var uploaded = "">
		<cfset var opened = "">
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<cfset secureFunction('EditServerSetting')>
		<cfsetting requesttimeout="600">
		<cftry>
			<cffile action="upload" fileField="wordpress" destination="#getTempDirectory()#" nameConflict="makeUnique" result="uploaded">
			<cfif lCase(uploaded.serverFileExt) neq "xml">
				<cfset response[ "errorMessage" ] = "Please choose the .xml file WordPress made (Tools > Export > All content).">
			<cfelse>
				<cfset opened = createObject("component", application.modelsComponentPath & ".importers.WordPressImporter").init().build(uploaded.serverDirectory & "/" & uploaded.serverFile, isBoolean(arguments.downloadPictures) and arguments.downloadPictures)>
				<cfset response[ "success" ] = true>
				<cfset response[ "jobId" ] = opened.jobId>
				<cfset response[ "preview" ] = opened.preview>
			</cfif>
			<cfcatch type="GalaxiePackage"><cfset response[ "errorMessage" ] = cfcatch.message></cfcatch>
			<cfcatch type="any"><cfset response[ "errorMessage" ] = "The WordPress file could not be read: " & cfcatch.message></cfcatch>
		</cftry>
		<cfif isStruct(uploaded) and fileExists(uploaded.serverDirectory & "/" & uploaded.serverFile)>
			<cftry><cffile action="delete" file="#uploaded.serverDirectory#/#uploaded.serverFile#"><cfcatch type="any"></cfcatch></cftry>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="readWix" access="remote" returnformat="json" output="false"
			hint="Reads a Wix blog through Wix's API (importers/WixImporter.cfc) into an import and shows what's in it: { success, jobId, preview, errorMessage }. The API key is used for this call only and never saved or logged.">
		<cfargument name="csrfToken" default="" required="true">
		<cfargument name="apiKey" type="string" required="true">
		<cfargument name="siteId" type="string" required="true">
		<cfargument name="downloadPictures" required="false" default="true">
		<cfset var response = { "success": false, "errorMessage": "", "jobId": "", "preview": {} }>
		<cfset var opened = "">
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<cfset secureFunction('EditServerSetting')>
		<cfsetting requesttimeout="600">
		<cfif not len(trim(arguments.apiKey)) or len(arguments.apiKey) gt 5000>
			<cfset response[ "errorMessage" ] = "Paste the API key you made in Wix's API Keys Manager.">
		<cfelse>
			<cftry>
				<cfset opened = createObject("component", application.modelsComponentPath & ".importers.WixImporter").init().build(trim(arguments.apiKey), trim(arguments.siteId), isBoolean(arguments.downloadPictures) and arguments.downloadPictures)>
				<cfset response[ "success" ] = true>
				<cfset response[ "jobId" ] = opened.jobId>
				<cfset response[ "preview" ] = opened.preview>
				<cfcatch type="GalaxiePackage"><cfset response[ "errorMessage" ] = cfcatch.message></cfcatch>
				<cfcatch type="any"><cfset response[ "errorMessage" ] = "Wix could not be read: " & cfcatch.message></cfcatch>
			</cftry>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="readFeed" access="remote" returnformat="json" output="false"
			hint="Import from a feed (2026-11-19): reads a blog's RSS or Atom feed, and its older pages where the feed allows it (importers/FeedImporter.cfc), into an import and shows what's in it: { success, jobId, preview, errorMessage }.">
		<cfargument name="csrfToken" default="" required="true">
		<cfargument name="feedUrl" type="string" required="true">
		<cfargument name="downloadPictures" required="false" default="true">
		<cfargument name="allPages" required="false" default="true">
		<cfset var response = { "success": false, "errorMessage": "", "jobId": "", "preview": {} }>
		<cfset var opened = "">
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<cfset secureFunction('EditServerSetting')>
		<cfsetting requesttimeout="600">
		<cfif not len(trim(arguments.feedUrl)) or len(arguments.feedUrl) gt 2000>
			<cfset response[ "errorMessage" ] = "Paste the address of the blog's feed.">
		<cfelse>
			<cftry>
				<cfset opened = createObject("component", application.modelsComponentPath & ".importers.FeedImporter").init().build(trim(arguments.feedUrl),
					isBoolean(arguments.downloadPictures) and arguments.downloadPictures, isBoolean(arguments.allPages) and arguments.allPages)>
				<cfset response[ "success" ] = true>
				<cfset response[ "jobId" ] = opened.jobId>
				<cfset response[ "preview" ] = opened.preview>
				<cfcatch type="GalaxiePackage"><cfset response[ "errorMessage" ] = cfcatch.message></cfcatch>
				<cfcatch type="any"><cfset response[ "errorMessage" ] = "The feed could not be read: " & cfcatch.message></cfcatch>
			</cftry>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="importBlogPackageStep" access="remote" returnformat="json" output="false"
			hint="Imports the next part of an opened package. The window calls it until finished is true: { success, finished, stepLabel, percent, counts, notes, errorMessage }.">
		<cfargument name="csrfToken" default="" required="true">
		<cfargument name="jobId" type="string" required="true">
		<cfset var response = { "success": false, "errorMessage": "" }>
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<cfset secureFunction('EditServerSetting')>
		<cftry>
			<cfset response = createObject("component", application.modelsComponentPath & ".BlogPackage").init().importStep(arguments.jobId)>
			<cfset response[ "success" ] = true>
			<cfset response[ "errorMessage" ] = "">
			<cfcatch type="GalaxiePackage"><cfset response[ "errorMessage" ] = cfcatch.message></cfcatch>
			<cfcatch type="any">
				<cfset response[ "errorMessage" ] = "The import stopped: " & cfcatch.message & (len(cfcatch.detail) ? " " & cfcatch.detail : "") & " Press Import again to carry on from here.">
			</cfcatch>
		</cftry>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="discardBlogPackage" access="remote" returnformat="json" output="false" hint="Throws away an opened package that wasn't imported.">
		<cfargument name="csrfToken" default="" required="true">
		<cfargument name="jobId" type="string" required="true">
		<cfset var response = { "success": false }>
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<cfset secureFunction('EditServerSetting')>
		<cftry>
			<cfset createObject("component", application.modelsComponentPath & ".BlogPackage").init().discard(arguments.jobId)>
			<cfset response[ "success" ] = true>
			<cfcatch type="any"></cfcatch>
		</cftry>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<!---****************************************************************************************************
		Site maintenance functions

		Note: the actual side effects for both of these (flushing caches / reinitializing app vars, and
		reloading the ORM metadata) are NOT performed here. They already run in Application.cfc's
		onRequestStart, gated on the URL.reinit / URL.reloadOrm params, which every request into the
		application passes through -- including this one, since the calling JS appends the same param to
		this very AJAX request's URL (e.g. "...&method=refreshSite&reinit=1"). By the time either function
		body below executes, onRequestStart has already run for this request and already done the work.
		These two functions exist purely to give the client a CSRF-checked, capability-checked, definitive
		success/failure response it can use to show a confirmation window -- a plain page navigation (the
		original approach for Refresh Site) has no way to report back to a Kendo window on the admin page
		it just navigated away from.
	******************************************************************************************************--->

	<cffunction name="refreshSite" access="remote" returnformat="json" output="false"
			hint="Confirms that the site was reinitialized after the calling request also carried URL.reinit=1.">
		<cfargument name="csrfToken" required="yes" default="" hint="Pass in the csrfToken">
		<!--- Not read in the function body -- Application.cfc's onRequestStart already consumed
			URL.reinit before this function ran. It just needs to be declared here so that ColdFusion's
			strict remote-method argument binding doesn't reject "reinit" as an unrecognized param when
			the calling JS includes it on this same request's URL. --->
		<cfargument name="reinit" type="string" required="no" default="" hint="Unused -- see above.">

		<cfset response = {} />
		<cfset response[ "success" ] = false />
		<cfset response[ "errorMessage" ] = "" />

		<!--- Verify the csrftoken. --->
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response[ "errorMessage" ] = "Invalid token" />
			<cfif application.serverProduct eq 'Lucee'>
				<cfreturn response>
			<cfelse>
				<cfreturn serializeJSON( response )>
			</cfif>
		</cfif>

		<!--- Secure this function. Any logged in user may refresh the site -- this matches the Refresh
			Site icon's existing visibility, which (unlike most other admin icons) has never been
			restricted to a specific capability. --->
		<cfset secureFunction('EditServerSetting')>

		<cfset response[ "success" ] = true />

		<cfif application.serverProduct eq 'Lucee'>
			<cfset thisResponse = response />
		<cfelse>
			<cfset thisResponse = serializeJSON( response ) />
		</cfif>

		<cfreturn thisResponse>
	</cffunction>

	<cffunction name="reloadOrmObjects" access="remote" returnformat="json" output="false"
			hint="Confirms that the ORM metadata was reloaded after the calling request also carried URL.reloadOrm=1.">
		<cfargument name="csrfToken" required="yes" default="" hint="Pass in the csrfToken">
		<!--- Not read in the function body -- Application.cfc's onRequestStart already consumed
			URL.reloadOrm before this function ran. It just needs to be declared here so that ColdFusion's
			strict remote-method argument binding doesn't reject "reloadOrm" as an unrecognized param when
			the calling JS includes it on this same request's URL. --->
		<cfargument name="reloadOrm" type="string" required="no" default="" hint="Unused -- see above.">

		<cfset response = {} />
		<cfset response[ "success" ] = false />
		<cfset response[ "errorMessage" ] = "" />

		<!--- Verify the csrftoken. --->
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response[ "errorMessage" ] = "Invalid token" />
			<cfif application.serverProduct eq 'Lucee'>
				<cfreturn response>
			<cfelse>
				<cfreturn serializeJSON( response )>
			</cfif>
		</cfif>

		<!--- Secure this function. Any logged in user may reload the ORM objects, matching the same
			(deliberately unrestricted) visibility as Refresh Site. --->
		<cfset secureFunction('EditServerSetting')>

		<cfset response[ "success" ] = true />

		<cfif application.serverProduct eq 'Lucee'>
			<cfset thisResponse = response />
		<cfelse>
			<cfset thisResponse = serializeJSON( response ) />
		</cfif>

		<cfreturn thisResponse>
	</cffunction>

	<!---****************************************************************************************************
		Custom Window functions
	******************************************************************************************************--->
				
	<cffunction name="saveCustomWindow" access="remote" output="false" returnformat="json" 
			hint="Saves data from the create custom window interface.">
		<cfargument name="csrfToken" default="" required="true">
		<cfargument name="postId" type="string" default="">
		<cfargument name="customWindowId" type="string" default="">
		<cfargument name="buttonLabel" type="string" required="true">
		<cfargument name="windowTitle" type="string" required="true">
		<cfargument name="unitMeasure" type="string" required="false" default="px">
		<cfargument name="windowHeight" type="string" required="true">
		<cfargument name="windowWidth" type="string" required="true">
		<cfargument name="cfincludePath" type="string" default="">
		<cfargument name="windowContent" type="string" default="">
		<cfargument name="active" type="boolean" default="true">
		<!--- These arguments are needed after CF2023 update. This is not used other than to prevent an error --->
		<cfargument name="selectorid" type="string" default="">
		<cfargument name="unitmeasurement" type="string" default="">	 

		<cfparam name="error" type="boolean" default="false">
		<cfparam name="errorMessage" type="string" default="">
			
		<!--- Verify the token --->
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
			<!--- Abort the process if the token is not validated. --->
			<cfabort>
		</cfif>
			
		<!--- Secure this function. This will abort the page and set a 403 status code if the user is not logged in --->
		<cfset secureFunction('AddPost,AssetEditor,EditComment,ReleasePost')>
		
		<!---Set the default response objects.--->
  		<cfset response[ "success" ] = false />
    	<cfset response[ "errorMessage" ] = "" />

		<!--- Only admins can update this. --->
		<cfif application.Udf.isLoggedIn()>

			<!--- Validate the data --->
			<cfif not len(arguments.buttonLabel)>
				<cfset error = true>
				<cfset errorMessage = "<li>Button label is required but was not filled in</li>">
			</cfif>
			<cfif not len(arguments.windowTitle)>
				<cfset error = true>
				<cfset errorMessage = "<li>Title is required but was not filled in</li>">
			</cfif>
			<cfif not len(arguments.windowHeight)>
				<cfset error = true>
				<cfset errorMessage = "<li>Height is required but was not filled in</li>">
			</cfif>
			<cfif not len(arguments.windowWidth)>
				<cfset error = true>
				<cfset errorMessage = "<li>Width is required but was not filled in</li>">
			</cfif>
			<cfif not len(arguments.cfincludePath) and not len(arguments.windowContent)>
				<cfset error = true>
				<cfset errorMessage = "<li>Either a cfinclude or content must be filled out</li>">
			</cfif>
			<!---<cfif len(arguments.cfincludePath) and not fileExists(expandPath(arguments.cfincludePath))>
				<cfset error = true>
				<cfset errorMessage = "<li>Cfinclude not found. Please check your path or upload the ColdFusion template to the server in the proper directory.</li>">
			</cfif>--->
			
			<cfif not error>
				
				<!--- Remove special tags that we changed to bypass Global Script Protection- this removes any <attachScript tags and replaces them with <script as well as handling css and meta tags the same way.  --->
				<cfset windowContent = StringUtilsObj.sanitizeStrForDb(arguments.windowContent)>
				
				<!--- Set the windowHeight and width along with the unit of measurement --->
				<cfset thisWindowHeight = arguments.windowHeight & arguments.unitMeasurement>
				<cfset thisWindowWidth = arguments.windowWidth & arguments.unitMeasurement>

				<cftransaction>
					<!--- Load the media ORM database object. --->
					<cfif len(arguments.customWindowId) and arguments.customWindowId gt 0>
						<cfset CustomWindowObj = EntityLoadByPk("CustomWindowContent", arguments.customWindowId)>
					<cfelse>
						<cfset CustomWindowObj = entityNew("CustomWindowContent")>
					</cfif>
					<!--- Save the data --->
					<cfif len(arguments.postId)>
						<cfset CustomWindowObj.setPostRef(arguments.postId)>
					</cfif>
					<cfset CustomWindowObj.setButtonName(application.blog.makeAlias(windowTitle))>
					<cfset CustomWindowObj.setButtonLabel(buttonLabel)>
					<cfset CustomWindowObj.setWindowName(application.blog.makeAlias(windowTitle))>
					<cfset CustomWindowObj.setWindowTitle(windowTitle)>
					<cfset CustomWindowObj.setWindowHeight(thisWindowHeight)>
					<cfset CustomWindowObj.setWindowWidth(thisWindowWidth)>
					<cfset CustomWindowObj.setCfincludePath(arguments.cfincludePath)>
					<!--- The windowContent variable strips out any special tags that we are using to bypass Global Script Protection. In this case, we are stripping out the attachIframe tag that the bypassScriptProtection javascript function places to allow iframes to be sent over using Ajax --->
					<cfset CustomWindowObj.setContent(windowContent)>
					<cfset CustomWindowObj.setActive(arguments.active)>
					<cfset CustomWindowObj.setDate(application.blog.blogNow())>
					<!--- And finally, load the blog entity. This is not functional at the moment to have several blogs on a site, but the logic is in the database. --->
					<cfset BlogDbObj = entityLoadByPk("Blog", 1)>
					<!--- Set the blog ref the Theme table --->
					<cfset CustomWindowObj.setBlogRef(BlogDbObj)>
					<!--- Save it. --->
					<cfset EntitySave(CustomWindowObj)>
				</cftransaction>

				<!--- Return the HTML for the button to the client.--->
				<cfsavecontent variable="customWindowButton">
					<cfoutput>
					<button id="customWindow#CustomWindowObj.getCustomWindowContentId()#" name="customWindow#CustomWindowObj.getCustomWindowContentId()#" class="k-button k-primary" onclick="javascript:createCustomInterfaceWindow(#CustomWindowObj.getCustomWindowContentId()#,#postId#);"><span class="fa-solid fa-up-right-from-square fa-2xs"></span> &nbsp;#buttonLabel#</button>
					</cfoutput>
				</cfsavecontent>
			<cfelse>
				<cfset error = true>
				<cfset response[ "errorMessage" ] = "<ul>" & errorMessage & "</ul>" />
			</cfif><!---<cfif not error>--->
		<cfelse><!---<cfif application.Udf.isLoggedIn()>--->	
			<cfset error = true>
			<cfset errorMessage = errorMessage & "<li>Not logged on</li>">	
		</cfif><!---<cfif application.Udf.isLoggedIn()>--->

		<!--- Prepare the default response objects --->
		<cfif error>
			<cfset response[ "success" ] = false />		
			<!--- Set the error response --->
			<cfset response[ "errorMessage" ] = "<ul>" & errorMessage & "</ul>" />
		<cfelse>
			<!--- Return a success --->
			<cfset response[ "success" ] = true />
			<!--- Send back the windowId --->
			<cfset response[ "customWindowId" ] = CustomWindowObj.getCustomWindowContentId() />
			<!--- Send back the postId --->
			<cfset response[ "postId" ] = arguments.postId />	
			<!--- Send the title alias, this will be the link --->
			<cfset response[ "titleAlias" ] = application.blog.makeAlias(windowTitle) />
			<!--- Send back our html --->
			<cfset response[ "buttonHtml" ] = customWindowButton />
		</cfif>
    
    	<!--- Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee. --->
		<cfif application.serverProduct eq 'Lucee'>
			<cfset thisResponse = response />
		<cfelse>
			<cfset thisResponse = serializeJSON( response ) />
		</cfif>
			
		<cfreturn thisResponse>
			
	</cffunction>
					
	<!---******************************************************************************************************
		JSON Ld 
	*******************************************************************************************************--->
					
	<cffunction name="saveJsonLd" access="remote" output="false" returnformat="json"
			hint="Updates the Post.JsonLd column in the database with a Json Ld string">
		<cfargument name="csrfToken" default="" required="true">
		<cfargument name="postId" default="" required="true">
		<cfargument name="jsonLd" default="string" required="true" hint="Pass in the Json LD string">
			
		<!--- Verify the token --->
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
			<!--- Abort the process if the token is not validated. --->
			<cfabort>
		</cfif>
			
		<!--- Secure this function. This will abort the page and set a 403 status code if the user is not logged in --->
		<cfset secureFunction('EditPost,ReleasePost')>
			
		<cfif application.Udf.isLoggedIn()>
			
			<!--- Update the Json Ld --->
			<cfinvoke component="#application.blog.posts#" method="saveJsonLd" returnvariable="success">
				<cfinvokeargument name="postId" value="#arguments.postId#">
				<cfinvokeargument name="jsonLd" value="#arguments.jsonLd#">
			</cfinvoke>
			
			<cfreturn success>
			
		</cfif><!---<cfif application.Udf.isLoggedIn()>--->
				
	</cffunction>
				
	<!---******************************************************************************************************
		Blog Options
	*******************************************************************************************************--->
					
	<cffunction name="saveBlogOptions" access="remote" output="false" returnformat="json"
			hint="Updates the BlogOption table">
		<cfargument name="csrfToken" required="yes" default="" hint="Pass in the csrfToken">
		<cfargument name="blogOptionId" default="" required="true">
		<!--- The following args are checkboxes --->
		<cfargument name="useSsl" default="" required="false">
		<cfargument name="serverRewriteRuleInPlace" default="" required="false">
		<cfargument name="deferScriptsAndCss" default="" required="false">
		<cfargument name="minimizeCode" default="" required="false">
		<cfargument name="disableCache" default="" required="false">
		<cfargument name="entriesPerBlogPage" default="10" required="false">
		<cfargument name="kendoCommercial" default="" required="false">
		<cfargument name="deferKendoCommercialOnPublicSite" default="" required="false">
		<cfargument name="sendDiagnostics" default="" required="false">
		<cfargument name="enableVisitorLog" default="" required="false">
		<cfargument name="includeDisqus" default="" required="false">
		<cfargument name="includeGsap" default="" required="false">
		<!--- The GreenSock library source radios sit inside this form but save themselves (saveSceneSettings), so this is accepted and not used (2026-10-21). --->
		<cfargument name="gsapLibrarySource" default="" required="false">
		<!--- Dropdowns --->
		<cfargument name="visitorLogMonths" default="" required="false">
		<cfargument name="adminLogMonths" default="" required="false">
		<!--- Text boxes --->
		<cfargument name="jQueryCDNPath" default="" required="false">
		<cfargument name="kendoFolderPath" default="" required="false">
		<cfargument name="googleAnalyticsString" default="" required="false">
		<cfargument name="analyticsConsentBanner" default="" required="false" hint="Ask visitors before Google Analytics runs (2026-10-31); a checked box sends 1.">
		<cfargument name="analyticsConsentBannerOnForm" default="" required="false" hint="1 when the box was on the form, so an unchecked box means off.">
		<cfargument name="addThisApiKey" default="" required="false">
		<cfargument name="addThisToolboxString" default="" required="false">
		<cfargument name="bingMapsApiKey" default="" required="false">
		<cfargument name="azureMapsApiKey" default="" required="false">
		<cfargument name="disqusBlogIdentifier" default="" required="false">
		<cfargument name="disqusApiKey" default="" required="false">
		<cfargument name="disqusApiSecret" default="" required="false">
		<cfargument name="disqusAuthTokenKey" default="" required="false">
		<cfargument name="disqusAuthUrl" default="" required="false">
		<cfargument name="disqusAuthTokenUrl" default="" required="false">
		<cfargument name="defaultImageQuality" default="0.8" required="false" hint="Site-wide default for the image-upload compression slider, 0.1-1.0.">
		<cfargument name="popularPostsMinPosts" default="" required="false" hint="Blog posts needed before the home page shows Popular Blogs (2026-10-31); 0 shows it always. Saved as a setting, not a BlogOption column.">
		<cfargument name="videoMaxFileSizeMB" default="100" required="false" hint="Rejects an enclosure video upload over this size (see uploadVideo).">
		<cfargument name="fallbackArtPosted" default="" required="false" hint="11-03: the generated pictures' Shapes and Motion were on the form (blogOptions.cfm).">
		<cfargument name="fallbackArtShapes" default="straight" required="false" hint="straight, or mixed (straight, round and two glows) - Image.cfc generateHeroArt.">
		<cfargument name="fallbackArtMotion" default="" required="false" hint="Empty, drift, shift or breathe - Renderer.cfc getHeroFallbackHtml.">
		<cfargument name="fallbackArtSpeed" default="" required="false" hint="Empty (normal), slow or fast.">
		<cfargument name="postHeroStyle" default="classic" required="false" hint="5.0: classic, held, band or magazine - how a post's image, gradient or animated hero is shown on its own page.">
		<cfargument name="noImageFallbackMode" default="generic" required="false" hint="What shows in place of noImage.jpg for a post with no enclosure - 'generic', 'generated', 'pool', or 'none'. See Renderer.cfc's getHeroFallbackHtml().">
		<cfargument name="heroCarouselImageCount" default="1" required="false" hint="How many pool images the carousel shows per post when noImageFallbackMode='pool' and heroPoolDisplayMode='carousel'.">
		<cfargument name="heroPoolDisplayMode" default="carousel" required="false" hint="'carousel' or 'single' - see BlogOption.cfc's HeroPoolDisplayMode.">
		<cfargument name="releasedPostEmailMode" default="prompt" required="false" hint="'prompt' or 'auto' - see BlogOption.cfc's ReleasedPostEmailMode (Blog Options, Subscriber Email, 2026-10-12).">
		<!--- Payments (2026-10-14), see Payments.cfc. Only saved when the Payments panel was posted (paymentSettingsPosted). A
		blank secret keeps the saved one. --->
		<cfargument name="paymentSettingsPosted" default="" required="false">
		<cfargument name="paymentCurrency" default="" required="false">
		<cfargument name="paymentTaxMode" default="" required="false">
		<cfargument name="paymentTaxName" default="" required="false">
		<cfargument name="paymentTaxRate" default="" required="false">
		<cfargument name="paymentTestMode" default="" required="false">
		<cfargument name="stripeTestPublishableKey" default="" required="false">
		<cfargument name="stripeTestSecretKey" default="" required="false">
		<cfargument name="stripeTestWebhookSecret" default="" required="false">
		<cfargument name="stripeLivePublishableKey" default="" required="false">
		<cfargument name="stripeLiveSecretKey" default="" required="false">
		<cfargument name="stripeLiveWebhookSecret" default="" required="false">
		<cfargument name="clearTestKeys" default="" required="false">
		<cfargument name="clearLiveKeys" default="" required="false">
		<!--- Member accounts (2026-10-15), see Members.cfc. Only saved when the Member Accounts panel was posted. --->
		<cfargument name="errorEmailMode" default="" required="false" hint="daily or immediate (2026-10-18, ErrorDigest.cfc)">
		<cfargument name="developerCopy" default="" required="false" hint="1 when Send a copy to Galaxie Blog's developer is checked (2026-11-04); a checkbox that isn't checked isn't sent.">
		<cfargument name="errorDigestHour" default="2" required="false">
		<cfargument name="memberSettingsPosted" default="" required="false">
		<!--- Live Updates (2026-11-07): only saved when its panel was posted; an unchecked box isn't sent. --->
		<!--- Admin Home (2026-11-11): the three Up next spots, only saved when its panel was posted. --->
		<!--- Search Engines (2026-11-11): IndexNow on or off; an unchecked box isn't sent. --->
		<cfargument name="indexNowPosted" default="" required="false">
		<cfargument name="indexNow" default="" required="false">
		<cfargument name="feedPostCount" default="" required="false">
		<cfargument name="upNextPosted" default="" required="false">
		<cfargument name="upNextCard1" default="" required="false">
		<cfargument name="upNextCard2" default="" required="false">
		<cfargument name="upNextCard3" default="" required="false">
		<cfargument name="liveUpdatesPosted" default="" required="false">
		<cfargument name="liveUpdates" default="" required="false">
		<cfargument name="liveUpdatesSeconds" default="30" required="false">
		<cfargument name="memberAccountsEnabled" default="" required="false">
		<cfargument name="memberRememberDays" default="30" required="false">

		<!--- Verify the token --->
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
			<!--- Abort the process if the token is not validated. --->
			<cfabort>
		</cfif>
			
		<!--- Secure this function. This will abort the page and set a 403 status code if the user is not logged in --->
		<cfset secureFunction('EditServerSetting')>
			
		<cfif application.Udf.isLoggedIn()>

			<!--- Payments (2026-10-14): checked first, so a wrong key (eg. pasted into the wrong box) saves nothing at all. --->
			<cfif len(arguments.paymentSettingsPosted)>
				<cfset local.paymentData = {
					currency: arguments.paymentCurrency, taxMode: arguments.paymentTaxMode, taxName: arguments.paymentTaxName, taxRate: arguments.paymentTaxRate,
					testMode: len(arguments.paymentTestMode) gt 0,
					stripeTestPublishableKey: arguments.stripeTestPublishableKey, stripeTestSecretKey: arguments.stripeTestSecretKey, stripeTestWebhookSecret: arguments.stripeTestWebhookSecret,
					stripeLivePublishableKey: arguments.stripeLivePublishableKey, stripeLiveSecretKey: arguments.stripeLiveSecretKey, stripeLiveWebhookSecret: arguments.stripeLiveWebhookSecret,
					clearTestKeys: len(arguments.clearTestKeys) gt 0, clearLiveKeys: len(arguments.clearLiveKeys) gt 0
				}>
				<cfset local.paymentErrors = application.payments.validateSettings(local.paymentData)>
				<cfif arrayLen(local.paymentErrors)>
					<cfreturn { "paymentErrors": local.paymentErrors }>
				</cfif>
			</cfif>
			
			<!--- Member accounts (2026-10-15): checked first too. --->
			<cfif len(arguments.memberSettingsPosted) and (not isNumeric(arguments.memberRememberDays) or int(arguments.memberRememberDays) lt 1 or int(arguments.memberRememberDays) gt 365)>
				<cfreturn { "paymentErrors": [ "Keep members signed in for 1 to 365 days." ] }>
			</cfif>

			<!--- Set the value of the checkboxes --->
			<cfif len(arguments.useSsl)>
				<cfset useSsl = true>
			<cfelse>
				<cfset useSsl = false>
			</cfif>
				
			<cfif len(arguments.serverRewriteRuleInPlace)>
				<cfset serverRewriteRuleInPlace = true>
			<cfelse>
				<cfset serverRewriteRuleInPlace = false>
			</cfif>
				
			<cfif len(arguments.deferScriptsAndCss)>
				<cfset deferScriptsAndCss = true>
			<cfelse>
				<cfset deferScriptsAndCss = false>
			</cfif>
				
			<cfif len(arguments.minimizeCode)>
				<cfset minimizeCode = true>
			<cfelse>
				<cfset minimizeCode = false>
			</cfif>
				
			<cfif len(arguments.disableCache)>
				<cfset disableCache = true>
			<cfelse>
				<cfset disableCache = false>
			</cfif>
				
			<cfif len(arguments.kendoCommercial)>
				<cfset kendoCommercial = true>
			<cfelse>
				<cfset kendoCommercial = false>
			</cfif>

			<cfif len(arguments.deferKendoCommercialOnPublicSite)>
				<cfset deferKendoCommercialOnPublicSite = true>
			<cfelse>
				<cfset deferKendoCommercialOnPublicSite = false>
			</cfif>

			<cfif len(arguments.sendDiagnostics)>
				<cfset sendDiagnostics = true>
			<cfelse>
				<cfset sendDiagnostics = false>
			</cfif>
				
			<cfif len(arguments.enableVisitorLog)>
				<cfset enableVisitorLog = true>
			<cfelse>
				<cfset enableVisitorLog = false>
			</cfif>
				
			<cfif len(arguments.includeDisqus)>
				<cfset includeDisqus = true>
			<cfelse>
				<cfset includeDisqus = false>
			</cfif>
				
			<cfif len(arguments.includeGsap)>
				<cfset includeGsap = true>
			<cfelse>
				<cfset includeGsap = false>
			</cfif>
				
			<cftransaction>
			
				<!--- Update the options --->
				<cfset OptionDbObj = EntityLoadByPk("BlogOption", arguments.blogOptionId)>
				<!--- Set the checkbox values. --->
				<cfset OptionDbObj.setUseSsl(useSsl)>
				<cfset OptionDbObj.setServerRewriteRuleInPlace(serverRewriteRuleInPlace)>
				<cfset OptionDbObj.setDeferScriptsAndCss(deferScriptsAndCss)>
				<cfset OptionDbObj.setMinimizeCode(minimizeCode)>
				<cfset OptionDbObj.setDisableCache(disableCache)>
				<cfset OptionDbObj.setEntriesPerBlogPage(arguments.entriesPerBlogPage)>	
				<cfset OptionDbObj.setKendoCommercial(kendoCommercial)>
				<cfset OptionDbObj.setDeferKendoCommercialOnPublicSite(deferKendoCommercialOnPublicSite)>
				<cfset OptionDbObj.setSendDiagnostics(sendDiagnostics)>
				<cfset OptionDbObj.setLogVisitors(enableVisitorLog)>
				<cfset OptionDbObj.setIncludeDisqus(includeDisqus)>
				<cfset OptionDbObj.setIncludeGsap(includeGsap)>
				<cfset OptionDbObj.setUseSsl(useSsl)>
				<!--- These are strings coming from textboxes. --->
				<cfset OptionDbObj.setJQueryCDNPath(arguments.jQueryCDNPath)>
				<cfset OptionDbObj.setKendoFolderPath(arguments.kendoFolderPath)>
				<cfset OptionDbObj.setMonthsToRetainVisitorLog(arguments.visitorLogMonths)>
				<cfset OptionDbObj.setMonthsToRetainAdminLog(arguments.adminLogMonths)>
				<cfset OptionDbObj.setGoogleAnalyticsString(arguments.googleAnalyticsString)>
				<cfif arguments.analyticsConsentBannerOnForm eq "1">
					<cfset application.events.setSetting(0, "analyticsConsentBanner", arguments.analyticsConsentBanner eq "1" ? "1" : "0")>
				</cfif>
				<cfset OptionDbObj.setAddThisApiKey(arguments.addThisApiKey)>
				<cfset OptionDbObj.setAddThisToolboxString(arguments.addThisToolboxString)>
				<cfset OptionDbObj.setAddThisApiKey(arguments.addThisApiKey)>
				<cfset OptionDbObj.setAzureMapsApiKey(arguments.azureMapsApiKey)>
				<cfset OptionDbObj.setBingMapsApiKey(arguments.bingMapsApiKey)>
				<cfset OptionDbObj.setDisqusBlogIdentifier(arguments.disqusBlogIdentifier)>
				<cfset OptionDbObj.setDisqusApiKey(arguments.disqusApiKey)>
				<cfset OptionDbObj.setDisqusApiSecret(arguments.disqusApiSecret)>
				<cfset OptionDbObj.setDisqusAuthTokenKey(arguments.disqusAuthTokenKey)>
				<cfset OptionDbObj.setDisqusAuthUrl(arguments.disqusAuthUrl)>
				<cfset OptionDbObj.setDisqusAuthTokenUrl(arguments.disqusAuthTokenUrl)>
				<cfset OptionDbObj.setDefaultImageQuality(val(arguments.defaultImageQuality))>
				<!--- Popular Blogs threshold (2026-10-31): a setting (Events.cfc), and the kept post count is dropped so it applies at once. --->
				<cfif isNumeric(arguments.popularPostsMinPosts)>
					<cfset application.events.setSetting(0, "popularPostsMinPosts", max(0, min(1000, int(arguments.popularPostsMinPosts))))>
					<cfset structDelete(application, "galaxieBlogPostCount")>
				</cfif>
				<!--- The generated pictures' shapes and motion (11-03): settings, like the Popular Blogs threshold. The page caches are flushed
				below; changed shapes are new picture files, so the old ones are simply no longer used. --->
				<cfif len(arguments.fallbackArtPosted)>
					<cfset application.events.setSetting(0, "fallbackArtShapes", arguments.fallbackArtShapes eq "mixed" ? "mixed" : "straight")>
					<cfset application.events.setSetting(0, "fallbackArtMotion", listFind("drift,shift,breathe", arguments.fallbackArtMotion) ? arguments.fallbackArtMotion : "")>
					<cfset application.events.setSetting(0, "fallbackArtSpeed", listFind("slow,fast", arguments.fallbackArtSpeed) ? arguments.fallbackArtSpeed : "")>
				</cfif>
				<cfset OptionDbObj.setVideoMaxFileSizeMB(val(arguments.videoMaxFileSizeMB))>
				<cfset OptionDbObj.setNoImageFallbackMode(arguments.noImageFallbackMode)>
				<!--- 5.0: how post heroes are shown (Renderer.cfc getPostHeroStyle). The post pages are cleared below. --->
				<cfset OptionDbObj.setPostHeroStyle(listFind("classic,held,band,magazine,parallax", arguments.postHeroStyle) ? arguments.postHeroStyle : "classic")>
				<cfset OptionDbObj.setHeroCarouselImageCount(val(arguments.heroCarouselImageCount))>
				<cfset OptionDbObj.setHeroPoolDisplayMode(arguments.heroPoolDisplayMode)>
				<cfset OptionDbObj.setReleasedPostEmailMode(arguments.releasedPostEmailMode eq "auto" ? "auto" : "prompt")>
				<cfset OptionDbObj.setDate(application.blog.blogNow())>
				<!--- Save it --->
				<cfset EntitySave(OptionDbObj)>

			</cftransaction>
			<!--- The running site's copies (2026-10-20): GreenSock decides whether scenes move, and the Azure Maps key whether the map windows
			open, without waiting for the blog to restart. --->
			<cfset application.includeGsap = includeGsap>
			<cfset application.azureMapsApiKey = arguments.azureMapsApiKey>
			<!--- Visitor Logging takes effect now, not after a reinit (2026-10-28). --->
			<cfset application.logVisitors = enableVisitorLog>

			<!--- 2026-09-26: same class of bug as saveBlogSettings() (see its own comment on this exact fix) - this
			function loads and saves its own separate BlogOption entity instance (OptionDbObj, local-scoped),
			distinct from application.BlogOptionDbObj, the app-scoped singleton nearly every other part of the app
			actually reads from (eg. getDefaultImageQuality(), getVideoMaxFileSizeMB() - both used directly by
			uploadImage()/uploadVideo()). Without this, saving Blog Options here would write correctly to the
			database but leave every one of these ~30 settings looking unchanged anywhere else in the app until
			something unrelated happened to reload the cache. Re-point the cached singleton at a fresh copy
			immediately after a successful save, same as saveBlogSettings() now does. --->
			<cfset application.BlogOptionDbObj = EntityLoadByPk("BlogOption", arguments.blogOptionId)>

			<!--- Clear the header files as the parent site name may have been updated --->
			<cfset thisDirectory = application.baseUrl & '/cache/header'>
			<!--- This filter will match all posts that use the postId --->
			<cfset thisFileNameOrFilter = 'topMenu'>
			<!--- Delete the files --->
			<cfset application.blog.flushGalaxieCacheFiles(thisDirectory,thisFileNameOrFilter)>

			<!--- Flush every card-level cache (curatedBlogPosts, popularPosts) and every individual post page -
			this form saves ~30 unrelated settings at once (including NoImageFallbackMode/HeroCarouselImageCount/
			HeroImagePoolCarouselRef), and switching, say, 'pool' to 'generated' left every previously-cached page
			still showing the old carousel until its own 24-hour timeout, since nothing here invalidated them. A
			broad flush of both folders is simpler and safer than detecting exactly which setting changed, and
			cheap in practice since Blog Options is saved rarely. --->
			<cfset thisDirectory = application.baseUrl & '/cache/cards'>
			<cfset application.blog.flushGalaxieCacheFiles(thisDirectory,'')>
			<cfset thisDirectory = application.baseUrl & '/cache/posts'>
			<cfset application.blog.flushGalaxieCacheFiles(thisDirectory,'')>

			<!--- Payments (2026-10-14): validated above. --->
			<cfif len(arguments.paymentSettingsPosted)>
				<cfset application.payments.saveSettings(local.paymentData)>
			</cfif>
			<!--- Search Engines (2026-11-11): IndexNow (turning it on makes the key file). --->
			<cfif len(arguments.indexNowPosted)>
				<cfset application.blog.getIndexNow().setOn(arguments.indexNow eq "1")>
				<!--- Posts in the feed (2026-11-19), in the same section. --->
				<cfif isNumeric(arguments.feedPostCount)><cfset application.blog.setFeedPostCount(arguments.feedPostCount)></cfif>
			</cfif>
			<!--- Admin Home (2026-11-11): what goes in each Up next spot (AdminHome.cfc checks each choice). --->
			<cfif len(arguments.upNextPosted)>
				<cfset application.blog.getAdminHome().saveUpNextOrder(arguments.upNextCard1, arguments.upNextCard2, arguments.upNextCard3)>
			</cfif>
			<!--- Live Updates (2026-11-07): on or off, and how often pages check (10 seconds to 10 minutes). --->
			<cfif len(arguments.liveUpdatesPosted)>
				<cfset application.events.setSetting(0, "liveUpdates", arguments.liveUpdates eq "1" ? "1" : "0")>
				<cfset application.events.setSetting(0, "liveUpdatesSeconds", isNumeric(arguments.liveUpdatesSeconds) ? max(10, min(600, int(arguments.liveUpdatesSeconds))) : 30)>
				<cfset structDelete(application, "galaxieLiveUpdates")>
			</cfif>
			<!--- Member accounts (2026-10-15): validated above. --->
			<cfif len(arguments.memberSettingsPosted)>
				<cfset application.members.saveSettings(len(arguments.memberAccountsEnabled) gt 0, int(arguments.memberRememberDays))>
			</cfif>
			<!--- Error emails (2026-10-18): a nightly summary or an email for each new error. --->
			<cfif len(arguments.errorEmailMode)>
				<cfset application.blog.getErrorDigest().saveSettings(arguments.errorEmailMode, isNumeric(arguments.errorDigestHour) ? arguments.errorDigestHour : 2)>
				<!--- The developer copy is saved with the error email settings: they are always sent, so an unchecked box (not sent) means off. --->
				<cfset application.events.setSetting(0, "developerCopy", arguments.developerCopy eq "1" ? "1" : "0")>
				<cfset structDelete(application, "galaxieDeveloperCopy")>
			</cfif>

			<!--- Return the Id --->
			<cfreturn OptionDbObj.getBlogOptionId()>
			
		</cfif><!---<cfif application.Udf.isLoggedIn()>--->
				
	</cffunction>
					
	<!---******************************************************************************************************
		Blog Settings
	*******************************************************************************************************--->
					
	<!--- Test buttons in Blog Settings (2026-10-23, owner: "there is no validation if you put in a wrong credential"). Both try the
	values typed in the window, before they are saved; a blank password means the saved one, as saveBlogSettings does. --->
	<cffunction name="testStripeKeys" access="remote" returnformat="json" output="false"
			hint="The Test button in Blog Options > Payments (2026-10-23): Payments.cfc testKeys with the keys typed for one mode (a blank secret key means the saved one). Returns { success, lines: [{ ok, text }] }.">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="mode" type="string" default="test" required="false">
		<cfargument name="publishableKey" type="string" default="" required="false">
		<cfargument name="secretKey" type="string" default="" required="false">
		<cfset var response = { "success": false, "lines": [] }>
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<cfset secureFunction('EditServerSetting')>
		<cfif application.Udf.isLoggedIn()>
			<cfset response = application.payments.testKeys(mode = arguments.mode, publishableKey = left(arguments.publishableKey, 300), secretKey = left(arguments.secretKey, 300))>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="testMailSettings" access="remote" returnformat="json" output="false"
			hint="Sends a short test email with the mail settings typed in Blog Settings, straight away (not through the mail spool), so a wrong server, user name or password shows its real error. Returns { success, message }.">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="mailServer" type="string" default="" required="false">
		<cfargument name="mailUserName" type="string" default="" required="false">
		<cfargument name="mailPassword" type="string" default="" required="false">
		<cfargument name="blogEmail" type="string" default="" required="false" hint="The test goes to, and comes from, this address.">
		<cfset var response = { "success": false, "message": "" }>
		<cfset var address = trim(arguments.blogEmail)>
		<cfset var password = arguments.mailPassword>
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<cfset secureFunction('EditServerSetting')>
		<cfif application.Udf.isLoggedIn()>
			<cfif not isValid("email", address)>
				<cfset response[ "message" ] = "Enter the Blog Email Address first: the test email is sent to it.">
			<cfelse>
				<cfif not len(password)>
					<cfset password = isNull(application.BlogDbObj.getBlogMailServerPassword()) ? "" : application.BlogDbObj.getBlogMailServerPassword()>
				</cfif>
				<cftry>
					<cfif len(trim(arguments.mailServer))>
						<cfmail to="#address#" from="#address#" subject="Test email from #application.BlogDbObj.getBlogTitle()#" type="text"
							server="#trim(arguments.mailServer)#" username="#trim(arguments.mailUserName)#" password="#password#"
							spoolenable="false" timeout="20">This is a test email from your blog's Blog Settings window. Your mail settings work.</cfmail>
					<cfelse>
						<!--- No mail server: the server's own mail settings (ColdFusion or Lucee Administrator) are used, as for every email. --->
						<cfmail to="#address#" from="#address#" subject="Test email from #application.BlogDbObj.getBlogTitle()#" type="text"
							spoolenable="false" timeout="20">This is a test email from your blog's Blog Settings window. Your mail settings work.</cfmail>
					</cfif>
					<cftry><cfset application.blog.getEmailLog().add(to = address, subject = "Test email from #application.BlogDbObj.getBlogTitle()#", status = "Sent", kind = "Test")><cfcatch type="any"></cfcatch></cftry>
					<cfset response[ "success" ] = true>
					<cfset response[ "message" ] = "Success! The mail server accepted a test email to #address#. Check that inbox (and the spam folder) in a minute.">
					<!--- Mail works (2026-10-27): the menu shows Contact from now on (blog.cfc mailIsSetUp). --->
					<cftry>
						<cfset application.events.setSetting(0, "mailTestPassed", "1")>
						<cfset structDelete(application, "galaxieMailIsSetUp")>
						<cfset application.blog.flushGalaxieCache(type = "all")>
						<cfcatch type="any"></cfcatch>
					</cftry>
					<cfcatch type="any">
						<cfset response[ "message" ] = "The mail server didn't accept it: " & left(trim(reReplace(cfcatch.message & " " & (cfcatch.detail ?: ""), "<[^>]*>", "", "all")), 500)>
						<cftry><cfset application.blog.getEmailLog().add(to = address, subject = "Test email from #application.BlogDbObj.getBlogTitle()#", status = "Failed", kind = "Test", errorMessage = cfcatch.message)><cfcatch type="any"></cfcatch></cftry>
					</cfcatch>
				</cftry>
			</cfif>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="testDatabaseSettings" access="remote" returnformat="json" output="false"
			hint="Connects to the database with the datasource name, user name and password typed in Blog Settings. Returns { success, message }.">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="dsn" type="string" default="" required="false">
		<cfargument name="dsnUserName" type="string" default="" required="false">
		<cfargument name="dsnPassword" type="string" default="" required="false">
		<cfset var response = { "success": false, "message": "" }>
		<cfset var options = {}>
		<cfset var password = arguments.dsnPassword>
		<cfset var product = "">
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<cfset secureFunction('EditServerSetting')>
		<cfif application.Udf.isLoggedIn()>
			<cfif not len(trim(arguments.dsn))>
				<cfset response[ "message" ] = "Enter the datasource name (DSN) first.">
			<cfelse>
				<cfif not len(password)>
					<cfset password = isNull(application.BlogDbObj.getBlogDsnPassword()) ? "" : application.BlogDbObj.getBlogDsnPassword()>
				</cfif>
				<cfset options.datasource = trim(arguments.dsn)>
				<cfif len(trim(arguments.dsnUserName))>
					<cfset options.username = trim(arguments.dsnUserName)>
					<cfset options.password = password>
				</cfif>
				<cftry>
					<cfset queryExecute("SELECT 1 AS ok", {}, options)>
					<!--- Which database it reached, when the driver says (cfdbinfo). --->
					<cftry>
						<cfif structKeyExists(options, "username")>
							<cfdbinfo type="version" datasource="#options.datasource#" username="#options.username#" password="#options.password#" name="local.version">
						<cfelse>
							<cfdbinfo type="version" datasource="#options.datasource#" name="local.version">
						</cfif>
						<!--- SQL Server's version already starts with its name. --->
						<cfset product = findNoCase(local.version.DATABASE_PRODUCTNAME, local.version.DATABASE_VERSION) ? trim(local.version.DATABASE_VERSION) : trim(local.version.DATABASE_PRODUCTNAME & " " & local.version.DATABASE_VERSION)>
						<cfset product = trim(listFirst(product, chr(10)))>
						<cfcatch type="any"></cfcatch>
					</cftry>
					<cfset response[ "success" ] = true>
					<cfset response[ "message" ] = "Success! Connected through the '#options.datasource#' datasource" & (len(product) ? " (" & product & ")." : ".")>
					<cfcatch type="any">
						<cfset response[ "message" ] = "Could not connect: " & left(trim(reReplace(cfcatch.message & " " & (cfcatch.detail ?: ""), "<[^>]*>", "", "all")), 500)>
					</cfcatch>
				</cftry>
			</cfif>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="saveBlogSettings" access="remote" output="false" returnformat="json"
			hint="Updates the BlogSetting table">
		<cfargument name="csrfToken" required="yes" default="" hint="Pass in the csrfToken">
		<cfargument name="blogId" default="1" required="false">
		<!--- Blog meta data --->
		<cfargument name="blogName" default="" required="true">
		<cfargument name="blogTitle" default="" required="true">
		<cfargument name="blogDescription" default="" required="true">
		<cfargument name="blogUrl" default="" required="true">
		<cfargument name="isProd" default="" required="false">
		<cfargument name="blogMetaKeywords" default="" required="false">
		<!--- Parent site --->
		<cfargument name="parentSiteName" default="" required="false">
		<cfargument name="parentSiteLink" default="" required="false">
		<!--- Time zone --->
		<cfargument name="blogTimeZone" default="" required="true">
		<cfargument name="serverTimeZone" default="" required="true">
		<cfargument name="serverTimeZoneOffset" default="" required="true">
		<!--- Database --->
		<cfargument name="dsn" default="" required="true">
		<cfargument name="dsnUserName" default="" required="true">
		<cfargument name="dsnPassword" default="" required="true">
		<!--- Mail server --->
		<cfargument name="mailServer" default="" required="true">
		<cfargument name="mailusername" default="" required="true">
		<cfargument name="mailpassword" default="" required="true">
		<cfargument name="failTo" default="" required="true">
		<cfargument name="blogEmail" default="" required="true">
		<cfargument name="ccEmailAddress" default="" required="false">
		<!--- Unused arguments needed to prevent a new CF related bug introduced with CF2023 update 14. --->
		<cfargument name="blogTimeZoneValue" default="" required="false">
		<cfargument name="serverTimeZoneValue" default="" required="false">
			
		<!--- Verify the token --->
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
			<!--- Abort the process if the token is not validated. --->
			<cfabort>
		</cfif>
			
		<!--- Secure this function. This will abort the page and set a 403 status code if the user is not logged in --->
		<cfset secureFunction('EditServerSetting')>
			
		<cfif application.Udf.isLoggedIn()>
			
			<!--- The password fields in Blog Settings start empty (2026-10-14): a blank field keeps the saved password. --->
			<cfset local.keepIniDsnPassword = not len(arguments.dsnPassword)>
			<cfif not len(arguments.dsnPassword)>
				<cfset arguments.dsnPassword = isNull(application.BlogDbObj.getBlogDsnPassword()) ? "" : application.BlogDbObj.getBlogDsnPassword()>
			</cfif>
			<cfif not len(arguments.mailPassword)>
				<cfset arguments.mailPassword = isNull(application.BlogDbObj.getBlogMailServerPassword()) ? "" : application.BlogDbObj.getBlogMailServerPassword()>
			</cfif>

			<!--- Note: we need to store the database connection credentials in the blog.ini file as well. This is needed as the database will not immediately be up and running when the blog is installed and we are using the ini file to store the credentials when we can't get them from the database --->
			<cfset setProfileString(application.iniFile, "default", "dsn", arguments.dsn)>
			<cfset setProfileString(application.iniFile, "default", "username", arguments.dsnUserName)>
			<cfif not local.keepIniDsnPassword>
				<cfset setProfileString(application.iniFile, "default", "password", arguments.dsnPassword)>
			</cfif>
			<!--- Allow users to change the URL in the ini file as well --->
			<cfset setProfileString(application.iniFile, "default", "blogUrl", arguments.blogUrl)>
				
			<!--- Handle checkboxes --->
			<cfif len(arguments.isProd)>
				<cfset isProd = true>
			<cfelse>
				<cfset isProd = false>
			</cfif>
				
			<cftransaction>
			
				<!--- Update the options --->
				<cfset BlogDbObj = EntityLoadByPk("Blog", arguments.blogId)>
				<!--- Set blog meta data --->
				<!--- For now, the blog name is an alias. It is not used yet. Eventually we will allow multiple blogs. --->
				<cfset BlogDbObj.setBlogName(application.blog.makeAlias(arguments.blogName))>
				<cfset BlogDbObj.setBlogTitle(arguments.blogTitle)>
				<cfset BlogDbObj.setBlogDescription(arguments.blogDescription)>
				<cfset BlogDbObj.setBlogUrl(arguments.blogUrl)>
				<cfset BlogDbObj.setIsProd(isProd)>
				<!--- This is an optional field. --->
				<cfset BlogDbObj.setBlogMetaKeywords(arguments.blogMetaKeywords)>
				<!--- Parent site (optional) --->
				<cfset BlogDbObj.setBlogParentSiteName(arguments.parentSiteName)>
				<cfset BlogDbObj.setBlogParentSiteUrl(arguments.parentSiteLink)>
				<!--- Time zone --->
				<cfset BlogDbObj.setBlogTimeZone(arguments.blogTimeZone)>
				<cfset BlogDbObj.setBlogServerTimeZone(arguments.serverTimeZone)>
				<cfset BlogDbObj.setBlogServerTimeZoneOffset(arguments.serverTimeZoneOffset)>
				<!--- DSN (this is also saved in the ini file. See logic above) --->
				<cfset BlogDbObj.setBlogDsn(arguments.dsn)>
				<cfset BlogDbObj.setBlogDsnUserName(arguments.dsnUserName)>
				<cfset BlogDbObj.setBlogDsnPassword(arguments.dsnPassword)>
				<!--- Mail server settings --->
				<cfset BlogDbObj.setBlogMailServer(arguments.mailServer)>
				<!--- The menu's Contact depends on it (blog.cfc mailIsSetUp, 2026-10-27). --->
				<cfset structDelete(application, "galaxieMailIsSetUp")>
				<cfset BlogDbObj.setBlogMailServerUserName(arguments.mailUserName)>
				<cfset BlogDbObj.setBlogMailServerPassword(arguments.mailPassword)>
				<cfset BlogDbObj.setBlogEmailFailToAddress(arguments.failTo)>	
				<cfset BlogDbObj.setBlogEmail(arguments.blogEmail)>
				<cfset BlogDbObj.setCCEmailAddress(arguments.ccEmailAddress)>
				<!--- Date --->
				<cfset BlogDbObj.setDate(application.blog.blogNow())>
				<!--- Save it --->
				<cfset EntitySave(BlogDbObj)>

			</cftransaction>

			<!--- 2026-09-26: this function loads and saves its own separate Blog entity instance (BlogDbObj,
			local-scoped) - completely distinct from application.BlogDbObj, the app-scoped singleton created once
			at startup (Application.cfc) that every other check in the app actually reads from (eg.
			utils.cfc's "is the blog email set up" guard before sending mail). Without this, a fresh install's
			first save here would correctly write the new email/mail server settings to the database, but
			application.BlogDbObj would keep returning blank/stale values for them - as if the save had silently
			failed - until something else happened to reload it (an ordinary page load appeared to, in testing,
			but that's incidental ORM behavior, not something this function should rely on). Re-point the cached
			singleton at a fresh copy immediately after a successful save so it's never stale for any other
			request. --->
			<cfset application.BlogDbObj = entityLoadByPK("Blog", arguments.blogId)>
			<!--- A development site doesn't tell the search engines anything (2026-11-18): IndexNow goes off with Is Production. --->
			<cfif not isProd>
				<cfset application.blog.getIndexNow().setOn(false)>
			</cfif>

			<cfreturn BlogDbObj.getBlogId()>

		</cfif><!---<cfif application.Udf.isLoggedIn()>--->

	</cffunction>
						
	<!---******************************************************************************************************
		Update DB
	*******************************************************************************************************--->
				
	<cffunction name="getDatabaseUpdater" access="private" returnType="any" output="false"
			hint="Returns the DatabaseUpdater. Application.cfc creates it when the application starts, but the application may have been running when new files were uploaded, so create it here if it is not there yet.">

		<cfset var updaterComponentPath = "">

		<cfif not isDefined("application.databaseUpdater")>
			<cfif len(application.baseProxyUrl) gt 0>
				<cfset updaterComponentPath = application.baseComponentPath & ".models.DatabaseUpdater">
			<cfelse>
				<cfset updaterComponentPath = "models.DatabaseUpdater">
			</cfif>
			<cfset application.databaseUpdater = createObject("component", updaterComponentPath).init(application.rootDirectoryPath, application.blogIniPath)>
		</cfif>

		<cfreturn application.databaseUpdater>

	</cffunction>

	<cffunction name="runDatabaseUpdate" access="remote" output="false" returnFormat="json"
			hint="Brings the database up to the version of the code that was uploaded. See DatabaseUpdater.cfc and the scripts in /installer/updates/. This is run from the Blog Updates window on the administrative site.">
		<cfargument name="csrfToken" required="true">

		<!--- Set the default response object.--->
		<cfset response = {} />

		<!--- Verify the token --->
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
			<!--- Abort the process if the token is not validated. --->
			<cfabort>
		</cfif>

		<!--- Secure this function. This will abort the page and set a 403 status code if the user is not logged in --->
		<cfset secureFunction('EditServerSetting')>

		<cfif application.Udf.isLoggedIn()>
			<cfset response = getDatabaseUpdater().run()>
			<!--- The cached html was made by the old files and data, so clear it after a successful update (the same as the Refresh Site button). --->
			<cfif response.success>
				<cftry>
					<cfset application.blog.flushGalaxieCache(type='all')>
					<cfcatch type="any"></cfcatch>
				</cftry>
			</cfif>
		<cfelse>
			<cfset response = { "success": false, "message": "You must be logged in to update the database.", "log": [] }>
		</cfif>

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

	<cffunction name="saveBlogOptionAnimation" access="remote" returnformat="json" output="false"
			hint="Saves the site-wide default animation effect (+ its JSON options) picked in
			heroAnimationEditor.cfm's Choose Animation popup, opened from Blog Options' 'Configure Animation
			Defaults' button. Deliberately its own small endpoint rather than a call to saveBlogOptions() - see
			blog.cfc's saveBlogOptionAnimation() for why reusing that ~30-argument form save here would be
			unsafe. 2026-10-03: renamed from saveBlogOptionVanta/vantaEffect/vantaOptions while still
			dev-only/unmigrated.">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="blogOptionId" type="string" default="0" required="true">
		<cfargument name="animationEffect" type="string" required="true">
		<cfargument name="animationOptions" type="string" default="" required="false">

		<cfset response = {} />
		<cfset response[ "success" ] = false />
		<cfset response[ "errorMessage" ] = "" />

		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'>
				<cfreturn response>
			<cfelse>
				<cfreturn serializeJSON(response)>
			</cfif>
			<cfabort>
		</cfif>

		<cfset secureFunction('EditServerSetting')>

		<cfif application.Udf.isLoggedIn()>
			<cftry>
				<cfset application.blog.posts.saveBlogOptionAnimation(blogOptionId=val(arguments.blogOptionId), animationEffect=arguments.animationEffect, animationOptions=arguments.animationOptions)>
				<cfset response[ "success" ] = true />
				<cfcatch type="any">
					<cfset response[ "errorMessage" ] = cfcatch.message>
				</cfcatch>
			</cftry>
		</cfif>

		<cfif application.serverProduct eq 'Lucee'>
			<cfreturn response>
		<cfelse>
			<cfreturn serializeJSON(response)>
		</cfif>
	</cffunction>

	<cffunction name="sendHelloNow" access="remote" returnformat="json" output="false"
			hint="Blog Options' Say hello (2026-11-04, owner): the Site Wizard's two opt-ins for a blog that is already running - a blog that was updated never saw the wizard's last screen. Sends the note with Setup.cfc sendHello. Returns { success, message, sentOn }.">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="sayHello" type="string" default="false" required="false">
		<cfargument name="addToCfblogs" type="string" default="false" required="false">
		<cfset var response = { "success": false, "message": "", "sentOn": "" }>
		<cfset var hello = isBoolean(arguments.sayHello) and arguments.sayHello>
		<cfset var cfblogs = isBoolean(arguments.addToCfblogs) and arguments.addToCfblogs>
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<cfset secureFunction('EditServerSetting')>
		<cfif application.Udf.isLoggedIn()>
			<cfif not hello and not cfblogs>
				<cfset response[ "message" ] = "Check Say hello, Add my blog to cfblogs.org, or both, then press Send.">
			<cfelseif not application.blog.isProductionSite()>
				<cfset response[ "message" ] = "This is set up as a development site, so nothing was sent. Check Is Production in Blog Settings first, when this is the blog people will read.">
			<cfelseif cfblogs and not isValid("email", application.BlogDbObj.getBlogEmail() ?: "")>
				<cfset response[ "message" ] = "To be added to cfblogs.org, enter the Blog Email Address in Blog Settings first: it is how you will hear back.">
			<cfelseif application.blog.getSetup().sendHello(addToCfblogs = cfblogs)>
				<cfset response[ "success" ] = true>
				<cfset response[ "sentOn" ] = dateFormat(application.blog.blogNow(), "mmmm d, yyyy")>
				<cfset response[ "message" ] = "Sent. Thank you!" & (cfblogs ? " You will get an email at " & application.BlogDbObj.getBlogEmail() & " when your blog is on cfblogs.org." : "")>
			<cfelse>
				<cfset response[ "message" ] = "It could not be sent: galaxieblog.org did not answer. Please try again later.">
			</cfif>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="saveSetup" access="remote" returnformat="json" output="false"
			hint="The Site Wizard (admin/setup.cfm, 5.0): saves one screen - step = site, testEmail, look, logo, about, home, starter or finish - through models/Setup.cfc. Only for someone who may change the blog's settings (EditServerSetting).">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="step" type="string" default="" required="true">
		<cfargument name="title" type="string" default="" required="false">
		<cfargument name="description" type="string" default="" required="false">
		<cfargument name="email" type="string" default="" required="false">
		<cfargument name="timeZone" type="string" default="" required="false">
		<cfargument name="themeAlias" type="string" default="" required="false">
		<cfargument name="logo" type="string" default="" required="false">
		<cfargument name="social" type="string" default="" required="false">
		<cfargument name="hasName" type="string" default="true" required="false">
		<cfargument name="themeName" type="string" default="false" required="false" hint="The logo leaves the site name to the theme (2026-10-26; Setup.cfc saveLogo).">
		<cfargument name="sayHello" type="string" default="false" required="false" hint="finish: tell Galaxie Blog's author this blog is running (2026-10-31; Setup.cfc sendHello). Only when the owner checks it.">
		<cfargument name="addToCfblogs" type="string" default="false" required="false" hint="finish: also ask to be added to cfblogs.org (sends the feed and the owner's email).">
		<cfargument name="firstName" type="string" default="" required="false">
		<cfargument name="lastName" type="string" default="" required="false">
		<cfargument name="biography" type="string" default="" required="false">
		<cfargument name="aboutSite" type="string" default="" required="false">
		<cfargument name="facebookUrl" type="string" default="" required="false">
		<cfargument name="linkedInUrl" type="string" default="" required="false">
		<cfargument name="instagramUrl" type="string" default="" required="false">
		<cfargument name="twitterUrl" type="string" default="" required="false">
		<cfargument name="layout" type="string" default="" required="false">
		<cfargument name="heroStyle" type="string" default="classic" required="false">
		<cfargument name="welcomePost" type="string" default="false" required="false">
		<cfargument name="aboutPage" type="string" default="false" required="false">
		<cfargument name="contactForm" type="string" default="false" required="false">
		<cfargument name="footer" type="string" default="" required="false" hint="Site Wizard's footer: simple, blurb or none (2026-10-20).">
		<cfargument name="photo" type="string" default="" required="false" hint="A new profile photo as a data URL.">
		<cfargument name="footerMode" type="string" default="same" required="false" hint="The footer logo: same, upload or none (2026-10-21).">
		<cfargument name="footerLogo" type="string" default="" required="false" hint="An uploaded footer logo as a data URL.">

		<cfset var response = { "success": false, "errorMessage": "" }>
		<cfset var setup = "">
		<cfset var result = "">

		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<cfset secureFunction('EditServerSetting')>

		<cfif application.Udf.isLoggedIn()>
			<cfset setup = application.blog.getSetup()>
			<cftry>
				<cfswitch expression="#arguments.step#">
					<cfcase value="site"><cfset setup.saveSite(arguments.title, arguments.description, arguments.email, arguments.timeZone)></cfcase>
					<cfcase value="testEmail"><cfset setup.sendTestEmail(arguments.email)></cfcase>
					<cfcase value="look"><cfset setup.saveLook(arguments.themeAlias)></cfcase>
					<cfcase value="logo">
						<cfset result = setup.saveLogo(arguments.logo, arguments.social, isBoolean(arguments.hasName) and arguments.hasName, arguments.footerMode, arguments.footerLogo,
							isBoolean(arguments.themeName) and arguments.themeName)>
						<cfset response[ "logo" ] = result.logo>
					</cfcase>
					<cfcase value="about">
						<cfset setup.saveAbout(arguments.firstName, arguments.lastName, arguments.biography, arguments.aboutSite,
							arguments.facebookUrl, arguments.linkedInUrl, arguments.instagramUrl, arguments.twitterUrl, arguments.photo)>
					</cfcase>
					<cfcase value="home"><cfset setup.saveHome(arguments.layout, arguments.heroStyle, arguments.footer)></cfcase>
					<cfcase value="starter">
						<cfset setup.saveStarter(isBoolean(arguments.welcomePost) and arguments.welcomePost, isBoolean(arguments.aboutPage) and arguments.aboutPage, isBoolean(arguments.contactForm) and arguments.contactForm)>
						<!--- Their ids and addresses, for the next screen's previews and the Done screen's Edit links (2026-10-20). --->
						<cfset local.starterLinks = setup.starterLinks()>
						<cfset response[ "welcomePostId" ] = local.starterLinks.welcomePostId><cfset response[ "welcomeUrl" ] = local.starterLinks.welcomeUrl>
						<cfset response[ "aboutPageId" ] = local.starterLinks.aboutPageId><cfset response[ "aboutUrl" ] = local.starterLinks.aboutUrl>
					</cfcase>
					<cfcase value="finish">
						<cfset setup.finish()>
						<!--- Say hello / cfblogs (2026-10-31): only when checked, and never a reason for Done to fail. --->
						<cfif (isBoolean(arguments.sayHello) and arguments.sayHello) or (isBoolean(arguments.addToCfblogs) and arguments.addToCfblogs)>
							<cftry><cfset setup.sendHello(addToCfblogs = isBoolean(arguments.addToCfblogs) and arguments.addToCfblogs)><cfcatch type="any"></cfcatch></cftry>
						</cfif>
					</cfcase>
					<cfdefaultcase><cfthrow type="GalaxieBlog.Setup" message="Unknown setup step."></cfdefaultcase>
				</cfswitch>
				<cfset response[ "success" ] = true>
				<cfset response[ "stepsDone" ] = application.BlogOptionDbObj.getSetupStepsDone() ?: "">
				<cfcatch type="any">
					<cfset response[ "errorMessage" ] = cfcatch.type eq "GalaxieBlog.Setup" ? cfcatch.message : "This step could not be saved: " & cfcatch.message>
				</cfcatch>
			</cftry>
		</cfif>

		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="updateDb" access="remote" output="false" returnFormat="json"
			hint="Kept for the update instructions that come from the update site. The database is now updated by the scripts in /installer/updates/, in order, using the version that is saved in the database, so the arguments are not used.">
		<cfargument name="blogVersion" required="false" default="">
		<cfargument name="csrfToken" required="true">

		<cfreturn runDatabaseUpdate(csrfToken=arguments.csrfToken)>

	</cffunction>

</cfcomponent>
	
