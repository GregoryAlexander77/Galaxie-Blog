<cfsetting enablecfoutputonly="true" showdebugoutput="false">
<cfprocessingdirective pageencoding="utf-8">
<!---
	The public API, version 1 (2026-11-23). Every address after this page is a route: index.cfm/posts, index.cfm/posts/my-post...
	The work is in models/services/PublicApi.cfc (application.blog.publicApi); this page only passes the request on and writes the
	answer as JSON. The list of routes is at index.cfm/ and the docs at docs.cfm.
	index.cfm?route=/posts works too, for servers that don't pass on what comes after a page in a folder (Lucee's own Tomcat only
	does for the root index.cfm). The docs show the form that works here (PublicApi.cfc routeUrl).
--->
<cfset apiPath = reReplaceNoCase(trim(cgi.path_info), "^.*\.cfm", "")>
<cfif not len(apiPath) and structKeyExists(url, "route") and isSimpleValue(url.route)>
	<cfset apiPath = left(trim(url.route), 300)>
</cfif>
<cfset apiQuery = duplicate(url)>
<cfset structDelete(apiQuery, "route")>
<cftry>
	<cfset apiAnswer = application.blog.publicApi.handle(
		method = uCase(cgi.request_method),
		path = apiPath,
		query = apiQuery,
		requestHeaders = getHttpRequestData(false).headers)>
	<cfcatch type="any">
		<cfset apiAnswer = { "status": 503, "headers": { "Cache-Control": "no-store", "Retry-After": "60" }, "body": { "error": { "code": "unavailable", "message": "The API isn't available right now. Try again in a minute." } } }>
	</cfcatch>
</cftry>
<cfheader statuscode="#apiAnswer.status#">
<cfloop collection="#apiAnswer.headers#" item="apiHeader">
	<cfheader name="#apiHeader#" value="#apiAnswer.headers[apiHeader]#">
</cfloop>
<!--- A route that answers a file (GET /backup, 2026-11-23): sent as it is, then deleted. --->
<cfif structKeyExists(apiAnswer, "file") and fileExists(apiAnswer.file)>
	<cfheader name="Content-Disposition" value='attachment; filename="#apiAnswer.fileName#"'>
	<cfcontent reset="true" type="application/zip" file="#apiAnswer.file#" deletefile="true"><cfabort>
</cfif>
<cfif apiAnswer.status eq 204>
	<cfcontent reset="true"><cfabort>
</cfif>
<cfcontent reset="true" type="application/json; charset=utf-8">
<cfif cgi.request_method neq "HEAD"><cfoutput>#serializeJSON(apiAnswer.body)#</cfoutput></cfif>
