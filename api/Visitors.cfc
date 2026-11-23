<cfcomponent displayName="Visitors" extends="ApiBase" output="false" hint="The visitor log, error log, admin log, banned visitors, search queries, traffic and the error summary email. Called by the browser (2026-11-22, split out of ProxyController.cfc).">


	<cffunction name="recordFirstVisit" access="remote" returnformat="json" output="false"
			hint="A first visit, sent by the visitor's browser once the page has loaded (2026-11-19, includes/templates/core/visitorTracking.cfm and tailEndScripts.cfm): saves the visitor, sets the gauid cookie and logs the visit. A request without the cookie writes nothing on the server any more, so bots that don't run JavaScript leave no rows. Returns { recorded }.">
		<cfargument name="postId" required="false" default="0">
		<cfargument name="home" required="false" default="false">
		<cfargument name="referrer" required="false" default="" hint="document.referrer: where the visitor came from.">
		<cfargument name="screenWidth" required="false" default="">
		<cfargument name="screenHeight" required="false" default="">
		<cfset var response = { "recorded": false }>
		<cfset var ip = application.blog.getIpAddress()>
		<cfset var AnonymousUserDbObj = "">
		<cfset var anonymousUserId = "">
		<cfset var referrerId = 0>
		<cfset var referrerUrl = left(trim(arguments.referrer), 500)>
		<!--- The same checks a page view makes (visitorTracking.cfm): logging on, not timed out or banned, and only once (no cookie yet). --->
		<cfif not application.logVisitors or application.blog.isOff("visitorTracking") or structKeyExists(cookie, "gauid") or not len(ip)>
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<cfif not application.blog.isOff("banCheck")>
			<cfif application.blog.visitors.isTemporarilyTimedOut(ip) or application.blog.visitors.isVisitorBanned(ipAddress=ip, httpUserAgent=CGI.Http_User_Agent)
				or (not application.blog.isOff("autoBan") and application.blog.visitors.autoBanBadBot(CGI.Http_User_Agent))>
				<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
			</cfif>
		</cfif>
		<cftry>
			<cfinvoke component="#application.blog.visitors#" method="saveAnonymousUser" returnVariable="AnonymousUserDbObj">
				<cfinvokeargument name="ipAddress" value="#ip#">
				<cfinvokeargument name="httpUserAgent" value="#CGI.Http_User_Agent#">
				<cfinvokeargument name="screenWidth" value="#isNumeric(arguments.screenWidth) ? int(arguments.screenWidth) : 9999#">
				<cfinvokeargument name="screenHeight" value="#isNumeric(arguments.screenHeight) ? int(arguments.screenHeight) : 9999#">
			</cfinvoke>
			<cfif isObject(AnonymousUserDbObj) and len(AnonymousUserDbObj.getAnonymousUserId() ?: "")>
				<cfset anonymousUserId = AnonymousUserDbObj.getAnonymousUserId()>
				<cfcookie expires="NEVER" name="gauid" value="#anonymousUserId#">
			</cfif>
			<!--- Where the visitor came from: the page's own referrer, sent by the browser (this request's referrer is the page itself). --->
			<cfif len(referrerUrl) and reFindNoCase("^https?://", referrerUrl)>
				<cfinvoke component="#application.blog.visitors#" method="saveHttpReferrer" returnVariable="referrerId">
					<cfinvokeargument name="HttpReferrer" value="#referrerUrl#">
				</cfinvoke>
			</cfif>
			<!--- knownReferrerId is always passed, so saveVisitorLog never falls back to this request's referrer (the page). --->
			<cfinvoke component="#application.blog.visitors#" method="saveVisitorLog" returnVariable="local.visitorLogId">
				<cfif len(anonymousUserId)><cfinvokeargument name="anonymousUserId" value="#anonymousUserId#"></cfif>
				<cfif application.blog.users.getUsersId()><cfinvokeargument name="userId" value="#application.blog.users.getUsersId()#"></cfif>
				<cfinvokeargument name="knownReferrerId" value="#val(referrerId)#">
				<cfif val(referrerId)><cfinvokeargument name="httpReferrer" value="#referrerUrl#"></cfif>
				<cfinvokeargument name="visitingHomePage" value="#isBoolean(arguments.home) and arguments.home#">
				<cfif isNumeric(arguments.postId) and arguments.postId gt 0><cfinvokeargument name="postId" value="#int(arguments.postId)#"></cfif>
			</cfinvoke>
			<cfset response[ "recorded" ] = len(anonymousUserId) gt 0>
			<cfcatch type="any">
				<cflog file="galaxieBlogErrors" type="warning" text="recordFirstVisit: #cfcatch.message#">
			</cfcatch>
		</cftry>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>
				
	<!---****************************************************************************************************
		User login grid (read only)
	******************************************************************************************************--->
		
	<cffunction name="getUserHistoryForGrid" access="remote" returnformat="json" output="false" 
			hint="Returns a json array to populate the user login history grid.">
		<cfargument name="csrfToken" default="" required="true">
		<cfargument name="gridType" required="yes" default="kendo" hint="Either Kendo or jsGrid">
		<cfargument name="userName" required="yes" default="" hint="Pass in the username">
		<!--- Arguments that may be supplied by the client jsGrid when filters are in place. These arguments are passed through the URL. --->
		<cfargument name="ipAddress" required="no" default="">
		<cfargument name="userAgent" required="no" default="">
		<cfargument name="loginDate" required="no" default="">
		<cfargument name="httpUserAgent" required="no" default="" hint="The jsGrid sends the filter of the user agent column with this name">
		<cfif len(arguments.httpUserAgent)><cfset arguments.userAgent = arguments.httpUserAgent></cfif>
			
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
		<cfset secureFunction('EditUser')>			
			
		<cfinvoke component="#application.blog.users#" method="getUserLoginHistory" returnvariable="Data">
			<cfinvokeargument name="userName" value="#arguments.userName#"/>
			<!--- Note: the following options are used on the open source jsGrid. The Kendo commercial grid has client side filtering and these are not used. --->			
			<cfif arguments.ipAddress neq ''>
				<cfinvokeargument name="ipAddress" value="#arguments.ipAddress#"/>
			</cfif>
			<cfif arguments.userAgent neq ''>
				<cfinvokeargument name="userAgent" value="#arguments.userAgent#"/>
			</cfif>
			<cfif arguments.loginDate neq ''>
				<cfinvokeargument name="loginDate" value="#arguments.loginDate#"/>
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
					
	<!--- ****************************************************************************************************
		Admin Log grid (read only)
	******************************************************************************************************--->
		
	<cffunction name="getAdminLogForGrid" access="remote" returnformat="json" output="false" 
			hint="Returns a json array to populate the visitor log grid.">
		<cfargument name="csrfToken" default="" required="true">
		<cfargument name="gridType" required="yes" default="kendo" hint="Either Kendo or jsGrid">
		
		<!--- Arguments that may be supplied by the client jsGrid when filters are in place. These arguments are passed through the URL. --->
		<cfargument name="anonymousUserId" required="no" default="">
		<cfargument name="fullName" required="no" default="">
		<cfargument name="hitCount" required="no" default="">
		<cfargument name="ipAddress" required="no" default=""> 
		<!--- These two args are not used as logical arguments, however, with strict argument matching after CF 2023 update 14, the grid will send extra variables to the cfc and cause an error.  --->
		<cfargument name="httpUserAgent" required="no" default="" hint="Changed from userAgent to httpUserAgent to fix a new CF related bug in June 2025">
		<cfargument name="dateVisited" required="no" default="" hint="Changed from date to dateVisited to fix a new CF related bug in June 2025">
			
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
		<cfset secureFunction('EditUser')>			
			
		<cfinvoke component="#application.blog.visitors#" method="getAdminLog" returnvariable="Data">			
			<!--- Note: the following options are used on the open source jsGrid. The Kendo commercial grid has client side filtering and these are not used. --->	
			<cfif arguments.fullName neq ''>
				<cfinvokeargument name="fullName" value="#arguments.fullName#"/>
			</cfif>
			<cfif arguments.ipAddress neq ''>
				<cfinvokeargument name="ipAddress" value="#arguments.ipAddress#"/>
			</cfif>
			<cfif arguments.httpUserAgent neq ''>
				<cfinvokeargument name="httpUserAgent" value="#arguments.httpUserAgent#"/>
			</cfif>
			<cfif arguments.dateVisited neq ''>
				<cfinvokeargument name="date" value="#arguments.dateVisited#"/>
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
				
	<!---****************************************************************************************************
		Visitor Log grid (read only)
	******************************************************************************************************--->
		
	<cffunction name="getVisitorLogForVirtualGrid" access="remote" returnformat="json" output="false"
			hint="One page of the visitor log for the Kendo virtual grid (2026-10-23, owner; the approach of 'Implementing a Kendo Virtualized Grid with ColdFusion'). The grid posts { take, skip, sort, filter } as JSON in the request body; the window's own limits come in the URL. Returns { data, total }.">
		<cfargument name="csrfToken" default="" required="true">
		<cfargument name="anonymousUserId" required="no" default="">
		<cfargument name="ipAddressId" required="no" default="">
		<cfargument name="postId" required="no" default="">
		<cfargument name="peopleOnly" required="no" default="">
		<cfargument name="sinceDays" required="no" default="">
		<cfargument name="sinceMinutes" required="no" default="" hint="11-07: the admin home's Reading now card (whole minutes, at most a day).">
		<cfargument name="referrerHost" required="no" default="">
		<cfset var response = { "data": [], "total": 0 }>
		<cfset var body = {}>
		<cfset var page = {}>
		<cfset var requestBody = "">
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<cfset secureFunction('EditUser')>
		<!--- The JSON packet arrives as bytes: toString() before reading it (see Ben Nadel's "Posting JSON Data To The ColdFusion Server Using jQuery"). --->
		<cfset requestBody = toString(getHttpRequestData().content)>
		<cfif isJSON(requestBody)><cfset body = deserializeJSON(requestBody)></cfif>
		<cfif not isStruct(body)><cfset body = {}></cfif>
		<cfset page = application.blog.visitors.getVisitorLogPage(
			skip = isNumeric(body.skip ?: "") ? body.skip : 0,
			take = isNumeric(body.take ?: "") ? body.take : 100,
			sort = isArray(body.sort ?: "") ? body.sort : [],
			filter = isStruct(body.filter ?: "") ? body.filter : "",
			anonymousUserId = listFirst(arguments.anonymousUserId),
			ipAddressId = listFirst(arguments.ipAddressId),
			postId = listFirst(arguments.postId),
			peopleOnly = isBoolean(arguments.peopleOnly) and arguments.peopleOnly,
			sinceDays = isNumeric(arguments.sinceDays) ? min(int(arguments.sinceDays), 366) : 0,
			sinceMinutes = isNumeric(arguments.sinceMinutes) ? max(0, min(int(arguments.sinceMinutes), 1440)) : 0,
			referrerHost = lCase(trim(arguments.referrerHost))
		)>
		<cfset response[ "data" ] = visitorLogGridRows(page.rows)>
		<cfset response[ "total" ] = page.total>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="visitorLogGridRows" access="private" returntype="array" output="false"
			hint="The rows of a getVisitorLogPage page as both Visitors grids (Kendo and jsGrid) read them: member details added, the date as yyyy-mm-ddTHH:nn:ss.">
		<cfargument name="rows" type="array" required="true">
		<cfset var result = []>
		<cfset var visitorRow = "">
		<cfset var visitorMemberIds = "">
		<cfset var visitorMembers = {}>
		<cfset var visitorMember = {}>
		<cfset var row = {}>
		<!--- Signed-in members: their name, email and picture for the "Signed in as" column, as getVisitorLogForGrid does. --->
		<cfif structKeyExists(application, "members") and arrayLen(arguments.rows)>
			<cfloop array="#arguments.rows#" index="visitorRow">
				<cfif structKeyExists(visitorRow, "AnonymousUserId") and not isNull(visitorRow["AnonymousUserId"])><cfset visitorMemberIds = listAppend(visitorMemberIds, visitorRow["AnonymousUserId"])></cfif>
			</cfloop>
			<cfset visitorMembers = application.members.getVisitorMembers(visitorMemberIds)>
		</cfif>
		<!--- Quoted keys keep their case on Adobe ColdFusion. The date goes as yyyy-mm-ddTHH:nn:ss (no zone), which the grid reads as local time. --->
		<cfloop array="#arguments.rows#" index="visitorRow">
			<cfset visitorMember = (structKeyExists(visitorRow, "AnonymousUserId") and not isNull(visitorRow["AnonymousUserId"]) and structKeyExists(visitorMembers, visitorRow["AnonymousUserId"])) ? visitorMembers[visitorRow["AnonymousUserId"]] : {}>
			<cfset row = {
				"VisitorLogId": visitorRow["VisitorLogId"] ?: "",
				"AnonymousUserId": visitorRow["AnonymousUserId"] ?: "",
				"IpAddressId": visitorRow["IpAddressId"] ?: "",
				"IpAddress": visitorRow["IpAddress"] ?: "",
				"HttpUserAgent": visitorRow["HttpUserAgent"] ?: "",
				"HttpReferrer": visitorRow["HttpReferrer"] ?: "",
				"HitCount": visitorRow["HitCount"] ?: "",
				"FullName": visitorRow["FullName"] ?: "",
				"PostId": visitorRow["PostId"] ?: "",
				"PostTitle": visitorRow["PostTitle"] ?: "",
				"VisitingHomePage": isBoolean(visitorRow["VisitingHomePage"] ?: "") and visitorRow["VisitingHomePage"],
				"IsBot": isBoolean(visitorRow["IsBot"] ?: "") and visitorRow["IsBot"],
				"Date": isDate(visitorRow["Date"] ?: "") ? dateFormat(visitorRow["Date"], "yyyy-mm-dd") & "T" & timeFormat(visitorRow["Date"], "HH:nn:ss") : "",
				"MemberName": structIsEmpty(visitorMember) ? "" : visitorMember.name,
				"MemberEmail": structIsEmpty(visitorMember) ? "" : visitorMember.email,
				"MemberPicture": structIsEmpty(visitorMember) ? "" : visitorMember.picture
			}>
			<cfset arrayAppend(result, row)>
		</cfloop>
		<cfreturn result>
	</cffunction>

	<cffunction name="getVisitorLogForJsGrid" access="remote" returnformat="json" output="false"
			hint="One page of the visitor log for the jsGrid (2026-10-24, owner: like the Kendo grid, it loaded up to 5000 rows at once). With pageLoading on, jsGrid sends pageIndex, pageSize, sortField, sortOrder and each column's filter value; they become getVisitorLogPage's skip, take, sort and filter, so both grids share one query. The window's own limits come in the URL as fixed* names, since the filters use the plain column names. Returns { data, itemsCount }.">
		<cfargument name="csrfToken" default="" required="true">
		<cfargument name="pageIndex" required="no" default="1">
		<cfargument name="pageSize" required="no" default="15">
		<cfargument name="sortField" required="no" default="">
		<cfargument name="sortOrder" required="no" default="">
		<!--- The column filters. --->
		<cfargument name="anonymousUserId" required="no" default="">
		<cfargument name="ipAddress" required="no" default="">
		<cfargument name="fullName" required="no" default="">
		<cfargument name="postTitle" required="no" default="">
		<cfargument name="isBot" required="no" default="">
		<cfargument name="dateVisited" required="no" default="">
		<cfargument name="httpReferrer" required="no" default="">
		<!--- The window's limits (a visitor, an IP address, a post, or the admin home's people-this-week). --->
		<cfargument name="fixedAnonymousUserId" required="no" default="">
		<cfargument name="fixedIpAddressId" required="no" default="">
		<cfargument name="fixedPostId" required="no" default="">
		<cfargument name="peopleOnly" required="no" default="">
		<cfargument name="sinceMinutes" required="no" default="" hint="11-07: the admin home's Reading now card.">
		<cfargument name="sinceDays" required="no" default="">
		<cfargument name="referrerHost" required="no" default="">
		<cfset var response = { "data": [], "itemsCount": 0 }>
		<cfset var page = {}>
		<cfset var size = isNumeric(arguments.pageSize) ? min(max(1, int(arguments.pageSize)), 100) : 15>
		<cfset var pageNumber = isNumeric(arguments.pageIndex) ? max(1, int(arguments.pageIndex)) : 1>
		<cfset var filters = []>
		<!--- The Date column is named dateVisited in the grid (see getVisitorLogForGrid's note on the June 2025 CF update). --->
		<cfset var sortName = arguments.sortField eq "dateVisited" ? "Date" : arguments.sortField>
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<cfset secureFunction('EditUser')>
		<!--- jsGrid's filter row, in the shape getVisitorLogPage takes (the Kendo grid sends that shape as it is). --->
		<cfif isNumeric(arguments.anonymousUserId)><cfset arrayAppend(filters, { field: "AnonymousUserId", operator: "eq", value: arguments.anonymousUserId })></cfif>
		<cfif len(trim(arguments.ipAddress))><cfset arrayAppend(filters, { field: "IpAddress", operator: "contains", value: trim(arguments.ipAddress) })></cfif>
		<cfif len(trim(arguments.fullName))><cfset arrayAppend(filters, { field: "FullName", operator: "contains", value: trim(arguments.fullName) })></cfif>
		<cfif len(trim(arguments.postTitle))><cfset arrayAppend(filters, { field: "PostTitle", operator: "contains", value: trim(arguments.postTitle) })></cfif>
		<cfif isBoolean(arguments.isBot)><cfset arrayAppend(filters, { field: "IsBot", operator: "eq", value: arguments.isBot })></cfif>
		<cfif isDate(arguments.dateVisited)><cfset arrayAppend(filters, { field: "Date", operator: "eq", value: arguments.dateVisited })></cfif>
		<cfif len(trim(arguments.httpReferrer))><cfset arrayAppend(filters, { field: "HttpReferrer", operator: "contains", value: trim(arguments.httpReferrer) })></cfif>
		<cfset page = application.blog.visitors.getVisitorLogPage(
			skip = (pageNumber - 1) * size,
			take = size,
			sort = len(sortName) ? [ { field: sortName, dir: arguments.sortOrder eq "desc" ? "desc" : "asc" } ] : [],
			filter = { logic: "and", filters: filters },
			anonymousUserId = listFirst(arguments.fixedAnonymousUserId),
			ipAddressId = listFirst(arguments.fixedIpAddressId),
			postId = listFirst(arguments.fixedPostId),
			peopleOnly = isBoolean(arguments.peopleOnly) and arguments.peopleOnly,
			sinceDays = isNumeric(arguments.sinceDays) ? min(int(arguments.sinceDays), 366) : 0,
			sinceMinutes = isNumeric(arguments.sinceMinutes) ? max(0, min(int(arguments.sinceMinutes), 1440)) : 0,
			referrerHost = lCase(trim(arguments.referrerHost))
		)>
		<cfset response[ "data" ] = visitorLogGridRows(page.rows)>
		<cfset response[ "itemsCount" ] = page.total>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="getTrafficSources" access="remote" returnformat="json" output="false"
			hint="The Traffic Sources window and the visitor detail window's Traffic Sources list (2026-10-25, owner): AdminHome.cfc getTrafficSources, for someone who may open the Visitor Log. days is 7, 30, 90 or 0 (everything in the log); anonymousUserId gives one visitor's sites.">
		<cfargument name="csrfToken" default="" required="true">
		<cfargument name="days" required="no" default="30">
		<cfargument name="anonymousUserId" required="no" default="0">
		<cfset var response = {}>
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<cfset secureFunction('EditUser')>
		<cfset response = application.blog.getAdminHome().getTrafficSources(
			days = listFind("7,30,90,0", arguments.days) ? arguments.days : 30,
			anonymousUserId = isNumeric(arguments.anonymousUserId) ? max(0, int(arguments.anonymousUserId)) : 0
		)>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="getVisitorLogForGrid" access="remote" returnformat="json" output="false"
			hint="Returns a json array to populate the visitor log grid.">
		<cfargument name="csrfToken" default="" required="true">
		<cfargument name="gridType" required="yes" default="kendo" hint="Either Kendo or jsGrid">
		
		<!--- Arguments that may be supplied by the client jsGrid when filters are in place. These arguments are passed through the URL. --->
		<cfargument name="anonymousUserId" required="no" default="">
		<cfargument name="fullName" required="no" default="">
		<cfargument name="postId" required="no" default="">
		<cfargument name="postTitle" required="no" default="">
		<cfargument name="hitCount" required="no" default="">
		<cfargument name="ipAddressId" required="no" default=""> 
		<cfargument name="ipAddress" required="no" default=""> 
		<!--- These two args are not used as logical arguments, however, with strict argument matching after CF 2023 update 14, the grid will send extra variables to the cfc and cause an error.  --->
		<cfargument name="httpUserAgent" required="no" default="">
		<cfargument name="isBot" required="no" default="">
		<cfargument name="dateVisited" required="no" default="" hint="Changed from date to dateVisited to fix a new CF related bug in June 2025">
		<!--- The admin home's Visitors card (2026-10-20): people only, the last few days. Names the grid's own filters never send. --->
		<cfargument name="peopleOnly" required="no" default="">
		<cfargument name="sinceDays" required="no" default="">
		<!--- The window passes an id in the URL (ie anonymousUserId=1) and the jsGrid filter of the same column sends an empty value with the same name (AnonymousUserId=). ColdFusion combines URL variables that have the same name into a list ('1,') and the query fails to convert this to a number. Use the first value. --->
		<cfloop list="anonymousUserId,postId,ipAddressId" index="idArgument">
			<cfif find(",", arguments[idArgument])><cfset arguments[idArgument] = listFirst(arguments[idArgument])></cfif>
		</cfloop>
			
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
		<cfset secureFunction('EditUser')>			
			
		<cfinvoke component="#application.blog.visitors#" method="getVisitorLog" returnvariable="Data">			
			<!--- Note: the following options are used on the open source jsGrid. The Kendo commercial grid has client side filtering and these are not used. --->	
			<cfif arguments.anonymousUserId neq ''>
				<cfinvokeargument name="anonymousUserId" value="#arguments.anonymousUserId#"/>
			</cfif>
			<cfif arguments.fullName neq ''>
				<cfinvokeargument name="fullName" value="#arguments.fullName#"/>
			</cfif>
			<cfif arguments.postId neq ''> 
				<cfinvokeargument name="postId" value="#arguments.postId#"/>
			</cfif>
			<cfif arguments.postTitle neq ''> 
				<cfinvokeargument name="postTitle" value="#arguments.postTitle#"/>
			</cfif>
			<cfif arguments.hitCount neq ''> 
				<cfinvokeargument name="hitCount" value="#arguments.hitCount#"/>
			</cfif>
			<cfif arguments.ipAddressId neq ''>
				<cfinvokeargument name="ipAddressId" value="#arguments.ipAddressId#"/>
			</cfif>
			<cfif arguments.ipAddress neq ''>
				<cfinvokeargument name="ipAddress" value="#arguments.ipAddress#"/>
			</cfif>
			<cfif arguments.httpUserAgent neq ''>
				<cfinvokeargument name="httpUserAgent" value="#arguments.httpUserAgent#"/>
			</cfif>
			<cfif arguments.isBot neq ''>
				<cfinvokeargument name="isBot" value="#arguments.isBot#"/>
			</cfif>
			<cfif arguments.dateVisited neq ''>
				<cfinvokeargument name="date" value="#arguments.dateVisited#"/>
			</cfif>
			<cfif isBoolean(arguments.peopleOnly) and arguments.peopleOnly>
				<cfinvokeargument name="peopleOnly" value="true"/>
			</cfif>
			<cfif isNumeric(arguments.sinceDays) and arguments.sinceDays gt 0>
				<cfinvokeargument name="sinceDays" value="#min(int(arguments.sinceDays), 366)#"/>
			</cfif>
			<cfif isNumeric(arguments.sinceMinutes) and arguments.sinceMinutes gt 0>
				<cfinvokeargument name="sinceMinutes" value="#min(int(arguments.sinceMinutes), 1440)#"/>
			</cfif>
		</cfinvoke>

		<!--- Signed-in members (2026-10-17): their name, email and picture, for the "Signed in as" column (Members.cfc getVisitorMembers). --->
		<cfset var visitorMemberIds = "">
		<cfset var visitorRow = "">
		<cfset var visitorMembers = {}>
		<cfset var visitorMember = {}>
		<cfif structKeyExists(application, "members") and isArray(Data) and arrayLen(Data)>
			<cfset visitorMemberIds = "">
			<cfloop array="#Data#" index="visitorRow">
				<cfif structKeyExists(visitorRow, "AnonymousUserId") and not isNull(visitorRow["AnonymousUserId"])><cfset visitorMemberIds = listAppend(visitorMemberIds, visitorRow["AnonymousUserId"])></cfif>
			</cfloop>
			<cfset visitorMembers = application.members.getVisitorMembers(visitorMemberIds)>
			<cfloop array="#Data#" index="visitorRow">
				<cfset visitorMember = (structKeyExists(visitorRow, "AnonymousUserId") and not isNull(visitorRow["AnonymousUserId"]) and structKeyExists(visitorMembers, visitorRow["AnonymousUserId"])) ? visitorMembers[visitorRow["AnonymousUserId"]] : {}>
				<cfset visitorRow["MemberName"] = structIsEmpty(visitorMember) ? "" : visitorMember.name>
				<cfset visitorRow["MemberEmail"] = structIsEmpty(visitorMember) ? "" : visitorMember.email>
				<cfset visitorRow["MemberPicture"] = structIsEmpty(visitorMember) ? "" : visitorMember.picture>
			</cfloop>
		</cfif>
		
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
					
	<!---*****************************************************************************************************
		Error Log grid (read only)
	******************************************************************************************************--->
		
	<cffunction name="getErrorLogForGrid" access="remote" returnformat="json" output="false" 
			hint="Returns a json array to populate the visitor log grid.">
		<cfargument name="csrfToken" default="" required="true">
		<cfargument name="gridType" required="yes" default="kendo" hint="Either Kendo or jsGrid">
		
		<!--- Arguments that may be supplied by the client jsGrid when filters are in place. These arguments are passed through the URL. --->
		<cfargument name="errorLogId" required="no" default="">
		<cfargument name="errorURL" required="no" default="">
		<cfargument name="errorEvent" required="no" default="">
		<cfargument name="errorType" required="no" default="">
		<cfargument name="errorMessage" required="no" default=""> 
		<cfargument name="errorDetail" required="no" default=""> 
		<cfargument name="errorTemplate" required="no" default=""> 
		<cfargument name="numErrors" required="no" default=""> 
		<cfargument name="resolved" required="no" default=""> 
		<cfargument name="ipAddressId" required="no" default=""> 
		<cfargument name="ipAddress" required="no" default=""> 
		<cfargument name="httpUserAgent" required="no" default=""> 
		<cfargument name="isBot" required="no" default=""> 
		<cfargument name="date" required="no" default=""> 
			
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
		<cfset secureFunction('EditUser')>		
			
		<cfinvoke component="#application.blog.visitors#" method="getErrorLog" returnvariable="Data">			
			<!--- Note: the following options are used on the open source jsGrid. The Kendo commercial grid has client side filtering and these are not used. --->	
			<cfif arguments.errorLogId neq ''>
				<cfinvokeargument name="errorLogId" value="#arguments.errorLogId#"/>
			</cfif>
			<cfif arguments.errorURL neq ''>
				<cfinvokeargument name="errorURL" value="#arguments.errorURL#"/>
			</cfif>
			<cfif arguments.errorEvent neq ''> 
				<cfinvokeargument name="errorEvent" value="#arguments.errorEvent#"/>
			</cfif>
			<cfif arguments.errorType neq ''>
				<cfinvokeargument name="errorType" value="#arguments.errorType#"/>
			</cfif>
			<cfif arguments.errorMessage neq ''>
				<cfinvokeargument name="errorMessage" value="#arguments.errorMessage#"/>
			</cfif>
			<cfif arguments.errorDetail neq ''>
				<cfinvokeargument name="errorDetail" value="#arguments.errorDetail#"/>
			</cfif>
			<cfif arguments.errorTemplate neq ''>
				<cfinvokeargument name="errorTemplate" value="#arguments.errorTemplate#"/>
			</cfif>
			<cfif arguments.numErrors neq ''>
				<cfinvokeargument name="numErrors" value="#arguments.numErrors#"/>
			</cfif>
			<cfif arguments.resolved neq ''>
				<cfinvokeargument name="resolved" value="#arguments.resolved#"/>
			</cfif>
			<cfif arguments.ipAddressId neq ''>
				<cfinvokeargument name="ipAddressId" value="#arguments.ipAddressId#"/>
			</cfif>
			<cfif arguments.ipAddress neq ''>
				<cfinvokeargument name="ipAddress" value="#arguments.ipAddress#"/>
			</cfif>
			<cfif arguments.httpUserAgent neq ''>
				<cfinvokeargument name="httpUserAgent" value="#arguments.httpUserAgent#"/>
			</cfif>
			<cfif arguments.isBot neq ''>
				<cfinvokeargument name="isBot" value="#arguments.isBot#"/>
			</cfif>
			<cfif arguments.date neq ''>
				<cfinvokeargument name="date" value="#arguments.date#"/>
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
					
	<cffunction name="exportErrorLog" access="remote" returnformat="plain" output="false"
			hint="The Error Log as an Excel file (5.0.x, 2026-10-31, owner): the same rows the grid shows (the newest 10,000, or one IP's with ipAddressId) with more columns, written by ExcelExport.cfc. A download, so it is opened as a link, not by Ajax.">
		<cfargument name="csrfToken" default="" required="true">
		<cfargument name="ipAddressId" required="no" default="">
		<cfset var rows = []>
		<cfset var columns = []>
		<cfset var exporter = "">
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfheader statuscode="403">
			<cfreturn "Invalid token">
		</cfif>
		<!--- The same rights as the Error Log grid. --->
		<cfset secureFunction('EditUser')>
		<cfif len(arguments.ipAddressId) and isNumeric(arguments.ipAddressId)>
			<cfset rows = application.blog.visitors.getErrorLog(ipAddressId = arguments.ipAddressId)>
		<cfelse>
			<cfset rows = application.blog.visitors.getErrorLog()>
		</cfif>
		<!--- The stack trace is left out: it is long, and in the error's own window. --->
		<cfset columns = [
			{ field: "ErrorLogId", title: "Error Id", type: "number", width: 10 },
			{ field: "Date", title: "Date", type: "date" },
			{ field: "ErrorMessage", title: "Error message", width: 60 },
			{ field: "ErrorDetail", title: "Detail", width: 60 },
			{ field: "ErrorURL", title: "Address", width: 45 },
			{ field: "ErrorTemplate", title: "Template", width: 45 },
			{ field: "ErrorLine", title: "Line", type: "number" },
			{ field: "ErrorType", title: "Type" },
			{ field: "ErrorEvent", title: "Event" },
			{ field: "NumErrors", title: "Hits", type: "number" },
			{ field: "Resolved", title: "Resolved", type: "boolean" },
			{ field: "ResolutionNotes", title: "Resolution notes", width: 40 },
			{ field: "IpAddress", title: "IP address", width: 18 },
			{ field: "IsBot", title: "Bot", type: "boolean" },
			{ field: "FullName", title: "Signed-in user", width: 20 },
			{ field: "HttpUserAgent", title: "Browser (user agent)", width: 50 }
		]>
		<cfset exporter = createObject("component", application.modelsComponentPath & ".ExcelExport")>
		<cfset exporter.send(exporter.build(rows, columns, "Error Log"), "error-log-" & dateFormat(now(), "yyyy-mm-dd") & ".xlsx")>
	</cffunction>

	<cffunction name="exportVisitorLog" access="remote" returnformat="plain" output="false"
			hint="The Visitor Log as an Excel file (2026-10-31, owner): the newest 10,000 visits, within the same limits as the grid it is opened from (a visitor, an IP address, a post, people this week, or visits from one site). Takes either grid's names for them. ExcelExport.cfc.">
		<cfargument name="csrfToken" default="" required="true">
		<cfargument name="anonymousUserId" required="no" default="">
		<cfargument name="ipAddressId" required="no" default="">
		<cfargument name="postId" required="no" default="">
		<cfargument name="fixedAnonymousUserId" required="no" default="">
		<cfargument name="fixedIpAddressId" required="no" default="">
		<cfargument name="fixedPostId" required="no" default="">
		<cfargument name="peopleOnly" required="no" default="">
		<cfargument name="sinceDays" required="no" default="">
		<cfargument name="referrerHost" required="no" default="">
		<cfset var page = {}>
		<cfset var exporter = "">
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfheader statuscode="403">
			<cfreturn "Invalid token">
		</cfif>
		<cfset secureFunction('EditUser')>
		<cfset page = application.blog.visitors.getVisitorLogPage(
			skip = 0,
			take = 10000,
			maxTake = 10000,
			anonymousUserId = listFirst(len(arguments.fixedAnonymousUserId) ? arguments.fixedAnonymousUserId : arguments.anonymousUserId),
			ipAddressId = listFirst(len(arguments.fixedIpAddressId) ? arguments.fixedIpAddressId : arguments.ipAddressId),
			postId = listFirst(len(arguments.fixedPostId) ? arguments.fixedPostId : arguments.postId),
			peopleOnly = isBoolean(arguments.peopleOnly) and arguments.peopleOnly,
			sinceDays = isNumeric(arguments.sinceDays) ? min(int(arguments.sinceDays), 366) : 0,
			referrerHost = lCase(trim(arguments.referrerHost))
		)>
		<!--- A visit with no post is the home page (or another page that is not a post). --->
		<cfloop array="#page.rows#" index="local.row">
			<cfif not len(local.row["PostTitle"] ?: "")><cfset local.row["PostTitle"] = (local.row["VisitingHomePage"] ?: false) eq true ? "The home page" : ""></cfif>
		</cfloop>
		<cfset exporter = createObject("component", application.modelsComponentPath & ".ExcelExport")>
		<cfset exporter.send(exporter.build(page.rows, [
			{ field: "Date", title: "Date", type: "date" },
			{ field: "PostTitle", title: "Page", width: 50 },
			{ field: "IpAddress", title: "IP address", width: 18 },
			{ field: "FullName", title: "Signed-in user", width: 20 },
			{ field: "IsBot", title: "Bot", type: "boolean" },
			{ field: "HitCount", title: "Visitor's hits", type: "number" },
			{ field: "HttpReferrer", title: "Came from", width: 45 },
			{ field: "HttpUserAgent", title: "Browser (user agent)", width: 50 },
			{ field: "AnonymousUserId", title: "Visitor Id", type: "number" }
		], "Visitor Log"), "visitor-log-" & dateFormat(now(), "yyyy-mm-dd") & ".xlsx")>
	</cffunction>

	<cffunction name="saveErrorLog" access="remote" returnformat="json" output="false" 
			hint="Saves the resolved and notes fields to the database. Used by the errorDetail form.">
		<cfargument name="csrfToken" required="yes" default="" hint="Pass in the csrfToken">
		<cfargument name="errorLogId" hint="Pass in the errorLogId" required="yes">
		<cfargument name="resolved" hint="Was this resolved?" required="no" default="false">
		<cfargument name="notes" hint="Resolution notes" required="no" default="">
			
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
			<!--- Abort the process if the token is not validated. --->
			<cfabort>
		</cfif>
			
		<!--- Secure this function. This will abort the page and set a 403 status code if the user is not logged in --->
		<cfset secureFunction('ReleasePost')>
			
		<cftransaction>

			<!--- Update the database. --->
			<!--- Load the entity. --->
			<cfset ErrorLogDbObj = entityLoad("ErrorLog", { ErrorLogId = arguments.errorLogId }, "true" )>
			<!--- Save the resolved and notes field --->
			<cfset ErrorLogDbObj.setResolved(arguments.resolved)>
			<cfset ErrorLogDbObj.setResolutionNotes(arguments.notes)>
			<!--- Save it --->
			<cfset EntitySave(ErrorLogDbObj)>

		</cftransaction>
					
		<!--- Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee. --->
		<cfif application.serverProduct eq 'Lucee'>
			<cfset thisResponse = arguments.errorLogId />
		<cfelse>
			<cfset thisResponse = serializeJSON( arguments.errorLogId ) />
		</cfif>

		<cfreturn thisResponse>
	</cffunction>

	<cffunction name="deleteErrorLogViaJsGrid" access="remote" returnformat="json" output="false"
			hint="Deletes an error log entry via the jsGrid or the Delete button on errorDetail.cfm.">
		<cfargument name="csrfToken" required="yes" default="" hint="Pass in the csrfToken">
		<cfargument name="errorLogId" hint="Pass in the errorLogId" required="yes">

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
			<!--- Abort the process if the token is not validated. --->
			<cfabort>
		</cfif>

		<!--- Secure this function. This will abort the page and set a 403 status code if the user is not logged in --->
		<cfset secureFunction('ReleasePost')>

		<!--- Delete the row with a bulk HQL DELETE rather than loading the entity and calling EntityDelete() - ErrorLog.AnonymousUserRef is cascade="all", and EntityDelete() on this side risks Hibernate cascading the delete onto the shared AnonymousUser row, which may still be referenced by other ErrorLog/VisitorLog rows for that same visitor. cleanUpLogs() (blog.cfc) uses this same bulk-DELETE approach on ErrorLog for the same reason, and notes it may error on Lucee - hence the cftry here too. --->
		<cftry>
			<cfquery name="deleteErrorLogQuery" dbtype="hql">
				DELETE FROM ErrorLog
				WHERE ErrorLogId = <cfqueryparam value="#arguments.errorLogId#" cfsqltype="cf_sql_integer">
			</cfquery>
			<cfcatch type="any">
				<!--- Say so (2026-11-20): it used to do nothing, so the row vanished from the grid even when it was still in the log. --->
				<cfheader statuscode="500">
				<cfreturn "The error log entry could not be deleted: " & cfcatch.message>
			</cfcatch>
		</cftry>

		<!--- Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee. --->
		<cfif application.serverProduct eq 'Lucee'>
			<cfset thisResponse = arguments.errorLogId />
		<cfelse>
			<cfset thisResponse = serializeJSON( arguments.errorLogId ) />
		</cfif>

		<cfreturn thisResponse>
	</cffunction>

	<cffunction name="deleteErrorLogViaKendoGrid" access="remote" returnformat="json" output="false"
			hint="Deletes one or more error log entries via the Kendo grid's destroy command.">
		<cfargument name="csrfToken" required="yes" default="" hint="Pass in the csrfToken">
		<!--- Note: when using the Kendo grid, the incoming string argument will be like so:
		models: [{"ErrorLogId":42,"ErrorMessage":"...", ...}] --->
		<cfargument name="models" type="string" required="yes" default="" hint="This argument is bound to the model of the kendo grid. The models is a json string that is sent to this function via ajax whenever a row is destroyed.">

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
			<!--- Abort the process if the token is not validated. --->
			<cfabort>
		</cfif>

		<!--- Secure this function. This will abort the page and set a 403 status code if the user is not logged in --->
		<cfset secureFunction('ReleasePost')>

		<!--- Remove the models in the string --->
		<cfset thisStr = replaceNoCase(models, 'models=', '', 'one')>
		<!--- Decode the string and make it into an array --->
		<cfset thisStr = urlDecode(thisStr)>
		<!--- Use the deserialize function to get at the underlying data. --->
		<cfset thisStruct = deserializeJson(thisStr, false)>

		<!--- Loop thru the struct. There is normally just one row (this grid does not use batch editing), but the Kendo grid always sends an array. --->
		<cfloop array="#thisStruct#" index="i">
			<cfparam name="thisErrorLogId" default="" type="any">
			<cftry>
				<!--- Get the selected value of the field --->
				<cfset thisErrorLogId = i['ErrorLogId']>
				<cfcatch type="any">
					<cfset error = "one of the variables was not defined.">
				</cfcatch>
			</cftry>

			<!--- See deleteErrorLogViaJsGrid above for why this uses a bulk HQL DELETE instead of EntityDelete(). --->
			<cftry>
				<cfquery name="deleteErrorLogQuery" dbtype="hql">
					DELETE FROM ErrorLog
					WHERE ErrorLogId = <cfqueryparam value="#thisErrorLogId#" cfsqltype="cf_sql_integer">
				</cfquery>
				<cfcatch type="any">
					<!--- Say so (2026-11-20): it used to do nothing, so the row vanished from the grid even when it was still in the log. --->
					<cfheader statuscode="500">
					<cfreturn "The error log entry could not be deleted: " & cfcatch.message>
				</cfcatch>
			</cftry>
		</cfloop>

		<cfset jsonString = []>

		<cfreturn jsonString>
	</cffunction>

	<!---*****************************************************************************************************
		Ban Visitors (createAdminInterfaceWindow(66)). Bans/unbans anonymous visitors by IP address or by
		HTTP User-Agent string using a Kendo MultiSelect. See blog.cfc's getDistinctIpAddresses,
		getDistinctHttpUserAgents, setIpAddressBan, setHttpUserAgentBan, and isVisitorBanned.
	******************************************************************************************************--->

	<cffunction name="getIpAddressesForMultiSelect" access="remote" returnformat="json" output="false"
			hint="Returns every unique IP address logged for this blog (and its ban status) to populate the Kendo MultiSelect on the Ban Visitors admin interface.">
		<cfargument name="csrfToken" default="" required="true">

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
		<cfset secureFunction('EditUser')>

		<cfinvoke component="#application.blog.visitors#" method="getDistinctIpAddresses" returnvariable="Data">
		</cfinvoke>

		<cfif application.serverProduct eq 'Lucee'>
			<cfreturn Data>
		<cfelse>
			<cfreturn serializeJSON(Data)>
		</cfif>
	</cffunction>

	<cffunction name="getHttpUserAgentsForMultiSelect" access="remote" returnformat="json" output="false"
			hint="Returns every unique HTTP User-Agent string logged for this blog (and its ban status) to populate the Kendo MultiSelect on the Ban Visitors admin interface.">
		<cfargument name="csrfToken" default="" required="true">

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
		<cfset secureFunction('EditUser')>

		<cfinvoke component="#application.blog.visitors#" method="getDistinctHttpUserAgents" returnvariable="Data">
		</cfinvoke>

		<cfif application.serverProduct eq 'Lucee'>
			<cfreturn Data>
		<cfelse>
			<cfreturn serializeJSON(Data)>
		</cfif>
	</cffunction>

	<cffunction name="saveAnonymousUserBan" access="remote" returnformat="json" output="false"
			hint="Bans and/or unbans IP addresses or User-Agent strings selected via the Kendo MultiSelect on the Ban Visitors admin interface. banValues/unbanValues are each a JSON-encoded array of strings.">
		<cfargument name="csrfToken" required="yes" default="" hint="Pass in the csrfToken">
		<cfargument name="banType" required="yes" default="" hint="Either 'ip' or 'userAgent'.">
		<cfargument name="banValues" required="no" default="[]" hint="JSON-encoded array of values to ban.">
		<cfargument name="unbanValues" required="no" default="[]" hint="JSON-encoded array of values to unban.">
		<cfargument name="note" required="no" default="" hint="Optional reason/notes for the ban.">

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
			<!--- Abort the process if the token is not validated. --->
			<cfabort>
		</cfif>

		<!--- Secure this function. This will abort the page and set a 403 status code if the user is not logged in --->
		<cfset secureFunction('EditUser')>

		<!--- Parse the JSON arrays sent from the Kendo MultiSelect. We can't rely on a delimited list here since User-Agent strings routinely contain commas (eg. "KHTML, like Gecko"). --->
		<cftry>
			<cfset banArray = deserializeJSON(arguments.banValues)>
		<cfcatch type="any">
			<cfset banArray = []>
		</cfcatch>
		</cftry>
		<cftry>
			<cfset unbanArray = deserializeJSON(arguments.unbanValues)>
		<cfcatch type="any">
			<cfset unbanArray = []>
		</cfcatch>
		</cftry>

		<cfset success = true>

		<cfif arguments.banType eq 'userAgent'>
			<cfif arrayLen(banArray)>
				<cfinvoke component="#application.blog.visitors#" method="setHttpUserAgentBan" returnvariable="banSuccess">
					<cfinvokeargument name="httpUserAgents" value="#banArray#">
					<cfinvokeargument name="banned" value="true">
					<cfinvokeargument name="note" value="#arguments.note#">
				</cfinvoke>
				<cfset success = success and banSuccess>
			</cfif>
			<cfif arrayLen(unbanArray)>
				<cfinvoke component="#application.blog.visitors#" method="setHttpUserAgentBan" returnvariable="unbanSuccess">
					<cfinvokeargument name="httpUserAgents" value="#unbanArray#">
					<cfinvokeargument name="banned" value="false">
					<cfinvokeargument name="note" value="">
				</cfinvoke>
				<cfset success = success and unbanSuccess>
			</cfif>
		<cfelse>
			<cfif arrayLen(banArray)>
				<cfinvoke component="#application.blog.visitors#" method="setIpAddressBan" returnvariable="banSuccess">
					<cfinvokeargument name="ipAddresses" value="#banArray#">
					<cfinvokeargument name="banned" value="true">
					<cfinvokeargument name="note" value="#arguments.note#">
				</cfinvoke>
				<cfset success = success and banSuccess>
			</cfif>
			<cfif arrayLen(unbanArray)>
				<cfinvoke component="#application.blog.visitors#" method="setIpAddressBan" returnvariable="unbanSuccess">
					<cfinvokeargument name="ipAddresses" value="#unbanArray#">
					<cfinvokeargument name="banned" value="false">
					<cfinvokeargument name="note" value="">
				</cfinvoke>
				<cfset success = success and unbanSuccess>
			</cfif>
		</cfif>

		<cfif application.serverProduct eq 'Lucee'>
			<cfreturn success>
		<cfelse>
			<cfreturn serializeJSON(success)>
		</cfif>
	</cffunction>

	<!---*****************************************************************************************************
		Banned Users grid (read only, jsGrid - createAdminInterfaceWindow(67)). Shows every anonymous visitor
		whose IP address or HTTP User-Agent is currently banned via the Ban Visitors admin interface
		(createAdminInterfaceWindow(66)). See blog.cfc's getBannedAnonymousUsers.
	******************************************************************************************************--->

	<cffunction name="getBannedUsersForGrid" access="remote" returnformat="json" output="false"
			hint="Returns a json array to populate the Banned Users grid.">
		<cfargument name="csrfToken" default="" required="true">
		<cfargument name="gridType" required="yes" default="jsGrid" hint="Either Kendo or jsGrid">
		<cfargument name="AnonymousUserId" required="no" default="">
		<cfargument name="IpAddress" required="no" default="">
		<cfargument name="HttpUserAgent" required="no" default="">
		<cfargument name="FullName" required="no" default="">
		<cfargument name="BannedBy" required="no" default="">
		<cfargument name="BanReason" required="no" default="">
		<cfargument name="BannedDate" required="no" default="">
		<!--- jsGrid sends these two automatically (not typed by the admin) whenever a sortable column header is clicked - see bannedUsers.cfm (sorting: true). --->
		<cfargument name="sortField" required="no" default="">
		<cfargument name="sortOrder" required="no" default="">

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
		<cfset secureFunction('EditUser')>

		<cfinvoke component="#application.blog.visitors#" method="getBannedAnonymousUsers" returnvariable="Data">
			<!--- Note: the following options are used on the open source jsGrid. The Kendo commercial grid has client side filtering and these are not used. --->
			<cfif arguments.AnonymousUserId neq ''>
				<cfinvokeargument name="anonymousUserId" value="#arguments.AnonymousUserId#"/>
			</cfif>
			<cfif arguments.IpAddress neq ''>
				<cfinvokeargument name="ipAddress" value="#arguments.IpAddress#"/>
			</cfif>
			<cfif arguments.HttpUserAgent neq ''>
				<cfinvokeargument name="httpUserAgent" value="#arguments.HttpUserAgent#"/>
			</cfif>
			<cfif arguments.FullName neq ''>
				<cfinvokeargument name="fullName" value="#arguments.FullName#"/>
			</cfif>
			<cfif arguments.BannedBy neq ''>
				<cfinvokeargument name="bannedBy" value="#arguments.BannedBy#"/>
			</cfif>
			<cfif arguments.BanReason neq ''>
				<cfinvokeargument name="banReason" value="#arguments.BanReason#"/>
			</cfif>
			<cfif arguments.BannedDate neq ''>
				<cfinvokeargument name="bannedDate" value="#arguments.BannedDate#"/>
			</cfif>
			<cfif arguments.sortField neq ''>
				<cfinvokeargument name="sortField" value="#arguments.sortField#"/>
			</cfif>
			<cfif arguments.sortOrder neq ''>
				<cfinvokeargument name="sortOrder" value="#arguments.sortOrder#"/>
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

	<!---*****************************************************************************************************
		Search Query grid (read only)
	******************************************************************************************************--->
		
	<cffunction name="getSearchQueryForGrid" access="remote" returnformat="json" output="false" 
			hint="Returns a json array to populate the search log grid.">
		<cfargument name="csrfToken" default="" required="true">
		<cfargument name="gridType" required="yes" default="kendo" hint="Either Kendo or jsGrid">
		
		<!--- Arguments that may be supplied by the client jsGrid when filters are in place. These arguments are passed through the URL. --->
		<cfargument name="searchQueryId" required="no" default="">
		<cfargument name="searchQuery" required="no" default="">
		<cfargument name="anonymousUserId" required="no" default="">
		<cfargument name="fullName" required="no" default="">
		<cfargument name="ipAddress" required="no" default="">
		<cfargument name="httpUserAgent" required="no" default="">
		<cfargument name="date" required="no" default=""> 
			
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
		<cfset secureFunction('EditUser')>		
			
		<cfinvoke component="#application.blog.visitors#" method="getSearchQuery" returnvariable="Data">			
			<!--- Note: the following options are used on the open source jsGrid. The Kendo commercial grid has client side filtering and these are not used. --->	
			<cfif arguments.searchQueryId neq ''>
				<cfinvokeargument name="searchQueryId" value="#arguments.searchQueryId#"/>
			</cfif>
			<cfif arguments.anonymousUserId neq ''>
				<cfinvokeargument name="anonymousUserId" value="#arguments.anonymousUserId#"/>
			</cfif>
			<cfif arguments.searchQuery neq ''>
				<cfinvokeargument name="searchQuery" value="#arguments.searchQuery#"/>
			</cfif>
			<cfif arguments.fullName neq ''>
				<cfinvokeargument name="fullName" value="#arguments.fullName#"/>
			</cfif>
			<cfif arguments.ipAddress neq ''>
				<cfinvokeargument name="ipAddress" value="#arguments.ipAddress#"/>
			</cfif>
			<cfif arguments.httpUserAgent neq ''>
				<cfinvokeargument name="httpUserAgent" value="#arguments.httpUserAgent#"/>
			</cfif>
			<cfif arguments.date neq ''>
				<cfinvokeargument name="date" value="#arguments.date#"/>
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

	<cffunction name="getAdminTraffic" access="remote" returnformat="json" output="false"
			hint="The admin home's traffic cards (5.0): AdminHome.cfc getTraffic, for someone signed in who may open the Visitor Log.">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfset var response = { "success": false, "traffic": {} }>
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<cfif application.Udf.isLoggedIn()>
			<cftry>
				<cfset response[ "traffic" ] = application.blog.getAdminHome().getTraffic()>
				<cfset response[ "success" ] = true>
				<cfcatch type="any"><cfset response[ "message" ] = cfcatch.message></cfcatch>
			</cftry>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="sendErrorSummaryNow" access="remote" returnformat="json" output="false"
			hint="Blog Options (2026-10-18): sends the error summary for the last 24 hours right away (ErrorDigest.cfc send), without changing when tonight's is due. Returns { errors, distinct, sent }.">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfset var response = { "errors": 0, "distinct": 0, "sent": false }>
		<cfset var result = {}>
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<cfset secureFunction('EditServerSetting')>
		<cfif application.Udf.isLoggedIn()>
			<cfset result = application.blog.getErrorDigest().send(dateTimeFormat(dateAdd("h", -24, application.blog.blogNow()), "yyyy-mm-dd HH:nn:ss"))>
			<cfset response = { "errors": result.errors, "distinct": result.distinct, "sent": result.sent }>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

</cfcomponent>
	
