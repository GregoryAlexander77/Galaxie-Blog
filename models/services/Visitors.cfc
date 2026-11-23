<cfcomponent displayName="Visitors" extends="GalaxieService" output="true" hint="Visitors: the visitor, admin and error logs, IP addresses and user agents, bans and bad bots, search queries and the log clean-up. Split out of Galaxie.cfc (2026-11-22); reached as application.blog.visitors.">

							
	<!---//*****************************************************************************************
		Logging Functions
	//******************************************************************************************--->
						
	<!--- ************************** Admin Logs ************************** 
	Note: there is no get function as we are always inserting a new record.
	--->
							
	<cffunction name="saveAdminLog" access="public" returnType="numeric" output="false" hint="Gets an anonymous web user and returns the new id.">
		<cfargument name="userId" type="string" required="false" default="">
		<cfargument name="ipAddress" type="string" required="false" default="">
		<cfargument name="httpUserAgent" type="string" required="false" default="">
			
		<!--- Save the admin log. This will always create a new record --->
		<!--- Load the blog entity. --->
		<cfset BlogDbObj = entityLoadByPk("Blog", 1)>
		<!--- Load the user entity when the userId is passed in --->
		<cfif len(arguments.userId)>
			<cfset UserDbObj = entityLoadByPk("Users", arguments.userId)>
		</cfif>
			
		<!--- Save the annonymous user. This will return an anonymous user object. The anonymous user table stores the userId, ipAddress and user agent --->
		<cfinvoke component="#application.blog.visitors#" method="saveAnonymousUser" returnVariable="AnonymousUserDbObj">
			<cfinvokeargument name="ipAddress" value="#application.blog.getIpAddress()#">
			<cfinvokeargument name="httpUserAgent" value="#CGI.Http_User_Agent#">
		</cfinvoke>
			
		<cftransaction>
			<!--- Create a new entity --->
			<cfset AdminLogDbObj = entityNew("AdminLog")>
			<!--- Save it --->
			<cfset AdminLogDbObj.setBlogRef(BlogDbObj)>
			<cfif len(arguments.userId)>
				<cfset AdminLogDbObj.setUserRef(UserDbObj)>
			</cfif>
			<cfif isDefined("AnonymousUserDbObj")>
				<cfset AdminLogDbObj.setAnonymousUserRef(AnonymousUserDbObj)>
			</cfif>
			<cfset AdminLogDbObj.setDate(variables.blog.blogNow())>
			<cfset EntitySave(AdminLogDbObj)>

			<!--- Get the new ID --->
			<cfset AdminLogId = AdminLogDbObj.getAdminLogId()>
		</cftransaction>
			
		<!--- Return the new id --->
		<cfreturn AdminLogId>
			
	</cffunction>
				
	<cffunction name="associateAnonymousUserWithUserId" access="public" returnType="numeric" output="false" hint="Function used to associate the visitor logs with a user Id">
		<cfargument name="userId" type="string" required="true" default="">
		<cfargument name="ipAddress" type="string" required="true" default="">
		<cfargument name="httpUserAgent" type="string" required="true" default="">
			
		<!--- Save the anonymousUser with the userId --->
		<!--- Save the annonymous user. This will return an anonymous user object. The anonymous user table stores the userId, ipAddress and user agent --->
		<cfinvoke component="#application.blog.visitors#" method="saveAnonymousUser" returnVariable="AnonymousUserDbObj">
			<cfinvokeargument name="userId" value="#arguments.userId#">
			<cfinvokeargument name="ipAddress" value="#application.blog.getIpAddress()#">
			<cfinvokeargument name="httpUserAgent" value="#CGI.Http_User_Agent#">
		</cfinvoke>

		<cfreturn 1>	
	</cffunction>
	
	<!--- ************************** Admin Log ************************** --->
			
	<cffunction name="getAdminLog" access="public" returnType="array" output="false" hint="Gets the visitor log by a variety of args. This returns a ColdFusion HQL object.">
		<cfargument name="userId" type="string" required="false" default="">
		<cfargument name="fullName" type="string" required="false" default="">
		<cfargument name="ipAddress" type="string" required="false" default="">
		<cfargument name="httpUserAgent" type="string" required="false" default="">
			
		<!--- This needs to be limited to the first 10000 rows --->			
		<cfquery name="Data" dbtype="hql" ormoptions="#{maxresults=10000}#">		
			SELECT new Map (
				AdminLog.AdminLogId as AdminLogId,
				IpAddress.IpAddressId as IpAddressId,
				IpAddress.IpAddress as IpAddress,
				HttpUserAgent.HttpUserAgentId as HttpUserAgentId,
				HttpUserAgent.HttpUserAgent as HttpUserAgent,
				AnonymousUser.AnonymousUserId as AnonymousUserId,
				AnonymousUser.HitCount as HitCount,
				AnonymousUser.ScreenHeight as ScreenHeight,
				AnonymousUser.ScreenWidth as ScreenWidth,
				Users.UserId as UserId,
				Users.FullName as FullName,
				AdminLog.Date as Date
			)
			FROM
			AdminLog as AdminLog
			LEFT OUTER JOIN AdminLog.AnonymousUserRef as AnonymousUser
			LEFT OUTER JOIN AdminLog.AnonymousUserRef.HttpUserAgentRef as HttpUserAgent
			LEFT OUTER JOIN AdminLog.AnonymousUserRef.IpAddressRef as IpAddress
			<!--- Bug fix: this used to join Users via AdminLog.AnonymousUserRef.UserRef, but saveAdminLog
				(above) never passes a userId into the saveAnonymousUser call it makes, so that
				AnonymousUser row's own UserRef is essentially never populated at login time -- even
				though AdminLog.UserRef itself IS set correctly by saveAdminLog. Join Users directly off
				AdminLog.UserRef instead, which is the field that's actually populated on a successful
				login, so the grid's "User" column is populated again. --->
			LEFT OUTER JOIN AdminLog.UserRef as Users
			WHERE 0=0
			<cfif len(arguments.userId)>
				AND Users.UserId = <cfqueryparam value="#arguments.userId#" cfsqltype="integer"> 
			</cfif>
			<cfif len(arguments.fullName)>
				AND Users.FullName = <cfqueryparam value="#arguments.fullName#" cfsqltype="varchar"> 
			</cfif>
			<cfif len(arguments.ipAddress)>
				AND IpAddress.IpAddress = <cfqueryparam value="#arguments.ipAddress#" cfsqltype="varchar">
			</cfif>
			<cfif len(arguments.httpUserAgent)>
				AND HttpUserAgent.HttpUserAgent LIKE <cfqueryparam value="%#arguments.httpUserAgent#%" cfsqltype="varchar">
			</cfif>
				ORDER BY AdminLog.Date DESC
		</cfquery>
			
		<cfreturn Data>
			
	</cffunction>
							
	<!--- ************************** Visitor Logs ************************** --->
			
	<cffunction name="getVisitorLog" access="public" returnType="array" output="false" hint="Gets the visitor log by a variety of args. This returns a ColdFusion HQL object.">
		<cfargument name="anonymousUserId" type="string" required="false" default="">
		<cfargument name="userId" type="string" required="false" default="">
		<cfargument name="fullName" type="string" required="false" default="">
		<cfargument name="hitCount" type="string" required="false" default="">
		<cfargument name="ipAddressId" type="string" required="false" default="">
		<cfargument name="ipAddress" type="string" required="false" default="">
		<cfargument name="httpUserAgent" type="string" required="false" default="">
		<cfargument name="isBot" type="string" required="false" default="">
		<cfargument name="visitingHome" type="string" required="false" default="">
		<cfargument name="postId" type="string" required="false" default="">
		<cfargument name="PostTitle" type="string" required="false" default="">
		<cfargument name="onlyShowCurrentVisitors" type="boolean" required="false" default="false">
		<!--- The admin home's Visitors card (2026-10-20): people only (not bots) in the last few days, as the card counts them. --->
		<cfargument name="peopleOnly" type="boolean" required="false" default="false">
		<cfargument name="sinceDays" type="numeric" required="false" default="0">
		<!--- The admin home's Reading now card (11-07): the last few minutes. --->
		<cfargument name="sinceMinutes" type="numeric" required="false" default="0">
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var Data = "">
		<cfset var fiveMinutesAgo = "">
			
		<cfif arguments.onlyShowCurrentVisitors>
			<cfset fiveMinutesAgo = dateAdd("n", -5, now())>
		</cfif>
			
		<!--- This needs to be limited to the first 10000 rows --->			
		<cfquery name="Data" dbtype="hql" ormoptions="#{maxresults=5000}#">		
			SELECT new Map (
				VisitorLog.VisitorLogId as VisitorLogId,
				IpAddress.IpAddressId as IpAddressId,
				IpAddress.IpAddress as IpAddress,
			 	HttpUserAgent.HttpUserAgentId as HttpUserAgentId,
			 	HttpUserAgent.HttpUserAgent as HttpUserAgent,
				AnonymousUser.IsBot as IsBot,
				HttpReferrer.HttpReferrer as HttpReferrer,
				AnonymousUser.AnonymousUserId as AnonymousUserId,
				AnonymousUser.HitCount as HitCount,
				AnonymousUser.ScreenHeight as ScreenHeight,
				AnonymousUser.ScreenWidth as ScreenWidth,
				Users.UserId as UserId,
				Users.FullName as FullName,
				Post.PostId as PostId,
				Post.Title as PostTitle,
				VisitorLog.VisitingHomePage as VisitingHomePage,
				VisitorLog.Date as Date
			)
			FROM 
				VisitorLog as VisitorLog
				LEFT OUTER JOIN VisitorLog.AnonymousUserRef as AnonymousUser
				LEFT OUTER JOIN VisitorLog.AnonymousUserRef.HttpUserAgentRef as HttpUserAgent
				LEFT OUTER JOIN VisitorLog.HttpReferrerRef as HttpReferrer
				LEFT OUTER JOIN VisitorLog.AnonymousUserRef.IpAddressRef as IpAddress
				LEFT OUTER JOIN VisitorLog.PostRef as Post
				<!--- Bug fix: this used to join Users via VisitorLog.AnonymousUserRef.UserRef, but that
					indirect path depends on the linked AnonymousUser row having its own UserRef set,
					which isn't reliable. saveVisitorLog (below) sets VisitorLog.UserRef directly
					whenever a userId is passed in, so join Users straight off that field instead
					(same fix as getAdminLog above). --->
				LEFT OUTER JOIN VisitorLog.UserRef as Users
				WHERE 0=0
			<cfif len(arguments.anonymousUserId)>
				AND AnonymousUser.AnonymousUserId = <cfqueryparam value="#arguments.anonymousUserId#" cfsqltype="integer">
			</cfif>
			<cfif len(arguments.userId)>
				AND Users.UserId = <cfqueryparam value="#arguments.userId#" cfsqltype="integer">
			</cfif>
			<cfif len(arguments.fullName)>
				AND Users.FullName = <cfqueryparam value="#arguments.fullName#" cfsqltype="varchar">
			</cfif>
			<cfif len(arguments.hitCount)>
				AND AnonymousUser.HitCount = <cfqueryparam value="#arguments.hitCount#" cfsqltype="integer"> 
			</cfif>
			<cfif len(arguments.ipAddressId)>
				AND IpAddress.IpAddressId = <cfqueryparam value="#arguments.ipAddressId#" cfsqltype="integer">
			</cfif>
			<cfif len(arguments.ipAddress)>
				AND IpAddress.IpAddress = <cfqueryparam value="#arguments.ipAddress#" cfsqltype="varchar">
			</cfif>
			<cfif len(arguments.httpUserAgent)>
				AND AnonymousUser.HttpUserAgentRef.HttpUserAgent LIKE <cfqueryparam value="%#arguments.httpUserAgent#%" cfsqltype="varchar">
			</cfif>
			<cfif len(arguments.isBot)>
				AND AnonymousUser.IsBot = <cfqueryparam value="#arguments.isBot#" cfsqltype="bit"> 
			</cfif>
			<cfif len(arguments.visitingHome)>
				AND VisitorLog.VisitingHomePage = <cfqueryparam value="#arguments.visitingHome#" cfsqltype="bit">
			</cfif>
			<cfif len(arguments.postId) and isNumeric(postId)>
				AND Post.PostId = <cfqueryparam value="#arguments.postId#" cfsqltype="integer">
			</cfif>
			<cfif len(arguments.postTitle)>
				AND Post.Title = <cfqueryparam value="#arguments.postTitle#" cfsqltype="varchar">
			</cfif>
			<cfif arguments.onlyShowCurrentVisitors>
				AND VisitorLog.Date >= <cfqueryparam value="#fiveMinutesAgo#" cfsqltype="timestamp">
			</cfif>
			<cfif arguments.peopleOnly>
				AND (AnonymousUser.IsBot = <cfqueryparam value="0" cfsqltype="bit"> OR AnonymousUser.IsBot IS NULL)
			</cfif>
			<cfif arguments.sinceDays gt 0>
				AND VisitorLog.Date >= <cfqueryparam value="#dateAdd('d', -int(arguments.sinceDays), variables.blog.blogNow())#" cfsqltype="timestamp">
			</cfif>
			<cfif arguments.sinceMinutes gt 0>
				AND VisitorLog.Date >= <cfqueryparam value="#dateAdd('n', -int(arguments.sinceMinutes), variables.blog.blogNow())#" cfsqltype="timestamp">
			</cfif>
				ORDER BY VisitorLog.Date DESC
		</cfquery>
			
		<cfreturn Data>
			
	</cffunction>
							
	<cffunction name="getVisitorLogPage" access="public" returnType="struct" output="false"
			hint="One page of the visitor log for the virtual grid (2026-10-23, owner: the Visitors grid was slow because it loaded up to 5000 rows at once). The grid asks for rows skip+1..skip+take, sorted and filtered on the server; returns { rows, total }. Filters and sorting only use the columns listed below, and every value is a bound parameter. Works on every database ORM supports (HQL paging).">
		<cfargument name="skip" type="numeric" required="false" default="0">
		<cfargument name="take" type="numeric" required="false" default="100">
		<cfargument name="sort" type="array" required="false" default="#[]#" hint="Kendo's sort: [{ field, dir }].">
		<cfargument name="filter" type="any" required="false" default="" hint="Kendo's filter: { logic, filters: [{ field, operator, value } or a nested filter] }.">
		<!--- The window's own limits (a visitor, an IP address, a post, or the admin home's people-this-week). --->
		<cfargument name="anonymousUserId" type="string" required="false" default="">
		<cfargument name="ipAddressId" type="string" required="false" default="">
		<cfargument name="postId" type="string" required="false" default="">
		<cfargument name="peopleOnly" type="boolean" required="false" default="false">
		<cfargument name="sinceDays" type="numeric" required="false" default="0">
		<cfargument name="sinceMinutes" type="numeric" required="false" default="0" hint="11-07: the admin home's Reading now card.">
		<!--- Visits from one site (2026-10-25, the Traffic Sources window): google.com matches https://google.com/... and https://www.google.com/... --->
		<cfargument name="referrerHost" type="string" required="false" default="">
		<!--- The most rows one call returns: 500 for the grid's pages, up to 10,000 for the Excel export (2026-10-31). --->
		<cfargument name="maxTake" type="numeric" required="false" default="500">
		<cfset var columns = {
			AnonymousUserId: { path: "AnonymousUser.AnonymousUserId", type: "int" },
			IpAddress: { path: "IpAddress.IpAddress", type: "string" },
			FullName: { path: "Users.FullName", type: "string" },
			PostTitle: { path: "Post.Title", type: "string" },
			VisitingHomePage: { path: "VisitorLog.VisitingHomePage", type: "boolean" },
			IsBot: { path: "AnonymousUser.IsBot", type: "boolean" },
			HitCount: { path: "AnonymousUser.HitCount", type: "int" },
			HttpUserAgent: { path: "HttpUserAgent.HttpUserAgent", type: "string" },
			HttpReferrer: { path: "HttpReferrer.HttpReferrer", type: "string" },
			Date: { path: "VisitorLog.Date", type: "date" }
		}>
		<cfset var params = {}>
		<cfset var where = ["0=0"]>
		<cfset var orderBy = []>
		<cfset var sortItem = "">
		<cfset var fromClause = " FROM VisitorLog as VisitorLog
			LEFT OUTER JOIN VisitorLog.AnonymousUserRef as AnonymousUser
			LEFT OUTER JOIN AnonymousUser.HttpUserAgentRef as HttpUserAgent
			LEFT OUTER JOIN VisitorLog.HttpReferrerRef as HttpReferrer
			LEFT OUTER JOIN AnonymousUser.IpAddressRef as IpAddress
			LEFT OUTER JOIN VisitorLog.PostRef as Post
			LEFT OUTER JOIN VisitorLog.UserRef as Users ">
		<cfset var whereSql = "">
		<cfset var filterSql = "">
		<cfset var rows = []>
		<cfset var total = 0>
		<cfif len(arguments.anonymousUserId) and isNumeric(arguments.anonymousUserId)>
			<cfset arrayAppend(where, "AnonymousUser.AnonymousUserId = :fixedAnonymousUserId")><cfset params.fixedAnonymousUserId = javacast("int", arguments.anonymousUserId)>
		</cfif>
		<cfif len(arguments.ipAddressId) and isNumeric(arguments.ipAddressId)>
			<cfset arrayAppend(where, "IpAddress.IpAddressId = :fixedIpAddressId")><cfset params.fixedIpAddressId = javacast("int", arguments.ipAddressId)>
		</cfif>
		<cfif len(arguments.postId) and isNumeric(arguments.postId)>
			<cfset arrayAppend(where, "Post.PostId = :fixedPostId")><cfset params.fixedPostId = javacast("int", arguments.postId)>
		</cfif>
		<cfif arguments.peopleOnly>
			<cfset arrayAppend(where, "(AnonymousUser.IsBot = :notBot OR AnonymousUser.IsBot IS NULL)")><cfset params.notBot = false>
		</cfif>
		<cfif reFind("^[a-z0-9][a-z0-9.-]*$", arguments.referrerHost)>
			<cfset arrayAppend(where, "(lower(HttpReferrer.HttpReferrer) LIKE :fromHostA OR lower(HttpReferrer.HttpReferrer) LIKE :fromHostB)")>
			<cfset params.fromHostA = "%://" & arguments.referrerHost & "%"><cfset params.fromHostB = "%://www." & arguments.referrerHost & "%">
		</cfif>
		<cfif arguments.sinceDays gt 0>
			<cfset arrayAppend(where, "VisitorLog.Date >= :sinceDate")><cfset params.sinceDate = dateAdd("d", -int(arguments.sinceDays), variables.blog.blogNow())>
		</cfif>
		<cfif arguments.sinceMinutes gt 0>
			<cfset arrayAppend(where, "VisitorLog.Date >= :sinceTime")><cfset params.sinceTime = dateAdd("n", -int(arguments.sinceMinutes), variables.blog.blogNow())>
		</cfif>
		<!--- The grid's own filters. --->
		<cfif isStruct(arguments.filter)>
			<cfset filterSql = visitorLogFilterSql(arguments.filter, columns, params)>
			<cfif len(filterSql)><cfset arrayAppend(where, filterSql)></cfif>
		</cfif>
		<cfset whereSql = " WHERE " & arrayToList(where, " AND ")>
		<!--- Sorting: only known columns, asc or desc; the newest visit first by default. --->
		<cfloop array="#arguments.sort#" index="sortItem">
			<cfif isStruct(sortItem) and structKeyExists(sortItem, "field") and structKeyExists(columns, sortItem.field)>
				<cfset arrayAppend(orderBy, columns[sortItem.field].path & ((sortItem.dir ?: "asc") eq "desc" ? " DESC" : " ASC"))>
			</cfif>
		</cfloop>
		<cfif not arrayLen(orderBy)><cfset arrayAppend(orderBy, "VisitorLog.Date DESC")></cfif>
		<cfset arrayAppend(orderBy, "VisitorLog.VisitorLogId DESC")>
		<cfset total = ormExecuteQuery("SELECT count(VisitorLog.VisitorLogId)" & fromClause & whereSql, params, true)>
		<cfset rows = ormExecuteQuery("SELECT new Map (
				VisitorLog.VisitorLogId as VisitorLogId, IpAddress.IpAddressId as IpAddressId, IpAddress.IpAddress as IpAddress,
				HttpUserAgent.HttpUserAgentId as HttpUserAgentId, HttpUserAgent.HttpUserAgent as HttpUserAgent, AnonymousUser.IsBot as IsBot,
				HttpReferrer.HttpReferrer as HttpReferrer, AnonymousUser.AnonymousUserId as AnonymousUserId, AnonymousUser.HitCount as HitCount,
				Users.UserId as UserId, Users.FullName as FullName, Post.PostId as PostId, Post.Title as PostTitle,
				VisitorLog.VisitingHomePage as VisitingHomePage, VisitorLog.Date as Date
			)" & fromClause & whereSql & " ORDER BY " & arrayToList(orderBy, ", "), params, false,
			{ offset = max(0, int(arguments.skip)), maxresults = min(max(1, int(arguments.take)), min(max(1, int(arguments.maxTake)), 10000)) })>
		<cfreturn { rows: rows, total: val(total) }>
	</cffunction>

	<cffunction name="visitorLogFilterSql" access="private" returnType="string" output="false"
			hint="Kendo's filter object as an HQL condition for getVisitorLogPage, with bound parameters added to params. Unknown columns and operators are left out.">
		<cfargument name="filter" type="struct" required="true">
		<cfargument name="columns" type="struct" required="true">
		<cfargument name="params" type="struct" required="true">
		<cfset var parts = []>
		<cfset var item = "">
		<cfset var column = "">
		<cfset var name = "">
		<cfset var value = "">
		<cfset var op = "">
		<cfset var logic = (arguments.filter.logic ?: "and") eq "or" ? " OR " : " AND ">
		<cfset var nested = "">
		<cfset var numberOps = { eq: "=", neq: "<>", gt: ">", gte: ">=", lt: "<", lte: "<=" }>
		<cfset var dayStart = "">
		<cfif not structKeyExists(arguments.filter, "filters") or not isArray(arguments.filter.filters)>
			<cfreturn "">
		</cfif>
		<cfloop array="#arguments.filter.filters#" index="item">
			<cfif not isStruct(item)><cfcontinue></cfif>
			<cfif structKeyExists(item, "filters")>
				<cfset nested = visitorLogFilterSql(item, arguments.columns, arguments.params)>
				<cfif len(nested)><cfset arrayAppend(parts, nested)></cfif>
				<cfcontinue>
			</cfif>
			<cfif not structKeyExists(item, "field") or not structKeyExists(arguments.columns, item.field)><cfcontinue></cfif>
			<cfset column = arguments.columns[item.field]>
			<cfset op = lCase(item.operator ?: "eq")>
			<cfset name = "f" & (structCount(arguments.params) + 1)>
			<!--- Not item.value ?: "" (2026-10-28): Adobe ColdFusion's ?: treats false as missing, so a Yes/No column's "No" became "" and
			the filter was dropped - "Bot? is No" showed every visit. --->
			<cfset value = structKeyExists(item, "value") and not isNull(item.value) ? item.value : "">
			<cfif op eq "isnull"><cfset arrayAppend(parts, column.path & " IS NULL")><cfcontinue></cfif>
			<cfif op eq "isnotnull"><cfset arrayAppend(parts, column.path & " IS NOT NULL")><cfcontinue></cfif>
			<cfswitch expression="#column.type#">
				<cfcase value="string">
					<cfset value = lCase(toString(value))>
					<cfswitch expression="#op#">
						<cfcase value="eq"><cfset arrayAppend(parts, "lower(" & column.path & ") = :" & name)><cfset arguments.params[name] = value></cfcase>
						<cfcase value="neq"><cfset arrayAppend(parts, "(lower(" & column.path & ") <> :" & name & " OR " & column.path & " IS NULL)")><cfset arguments.params[name] = value></cfcase>
						<cfcase value="contains"><cfset arrayAppend(parts, "lower(" & column.path & ") LIKE :" & name)><cfset arguments.params[name] = "%" & value & "%"></cfcase>
						<cfcase value="doesnotcontain"><cfset arrayAppend(parts, "(lower(" & column.path & ") NOT LIKE :" & name & " OR " & column.path & " IS NULL)")><cfset arguments.params[name] = "%" & value & "%"></cfcase>
						<cfcase value="startswith"><cfset arrayAppend(parts, "lower(" & column.path & ") LIKE :" & name)><cfset arguments.params[name] = value & "%"></cfcase>
						<cfcase value="endswith"><cfset arrayAppend(parts, "lower(" & column.path & ") LIKE :" & name)><cfset arguments.params[name] = "%" & value></cfcase>
						<cfcase value="isempty"><cfset arrayAppend(parts, "(" & column.path & " = '' OR " & column.path & " IS NULL)")></cfcase>
						<cfcase value="isnotempty"><cfset arrayAppend(parts, "(" & column.path & " <> '' AND " & column.path & " IS NOT NULL)")></cfcase>
					</cfswitch>
				</cfcase>
				<cfcase value="int">
					<cfif isNumeric(value) and structKeyExists(numberOps, op)>
						<cfset arrayAppend(parts, column.path & " " & numberOps[op] & " :" & name)><cfset arguments.params[name] = javacast("int", value)>
					</cfif>
				</cfcase>
				<cfcase value="boolean">
					<cfif isBoolean(value)>
						<cfif (op eq "eq" and value) or (op eq "neq" and not value)>
							<cfset arrayAppend(parts, column.path & " = :" & name)><cfset arguments.params[name] = true>
						<cfelse>
							<!--- "No" includes the rows where it was never set. --->
							<cfset arrayAppend(parts, "(" & column.path & " = :" & name & " OR " & column.path & " IS NULL)")><cfset arguments.params[name] = false>
						</cfif>
					</cfif>
				</cfcase>
				<cfcase value="date">
					<!--- The grid sends the visitor's own time, "yyyy-MM-dd HH:mm:ss" (visitorLog.cfm's parameterMap). "Is equal to" means that day. --->
					<cfif isDate(value)>
						<cfset value = parseDateTime(value)>
						<cfset dayStart = createDate(year(value), month(value), day(value))>
						<cfswitch expression="#op#">
							<cfcase value="eq"><cfset arrayAppend(parts, "(" & column.path & " >= :" & name & "a AND " & column.path & " < :" & name & "b)")><cfset arguments.params[name & "a"] = dayStart><cfset arguments.params[name & "b"] = dateAdd("d", 1, dayStart)></cfcase>
							<cfcase value="neq"><cfset arrayAppend(parts, "(" & column.path & " < :" & name & "a OR " & column.path & " >= :" & name & "b)")><cfset arguments.params[name & "a"] = dayStart><cfset arguments.params[name & "b"] = dateAdd("d", 1, dayStart)></cfcase>
							<cfcase value="gt"><cfset arrayAppend(parts, column.path & " > :" & name)><cfset arguments.params[name] = value></cfcase>
							<cfcase value="gte"><cfset arrayAppend(parts, column.path & " >= :" & name)><cfset arguments.params[name] = value></cfcase>
							<cfcase value="lt"><cfset arrayAppend(parts, column.path & " < :" & name)><cfset arguments.params[name] = value></cfcase>
							<cfcase value="lte"><cfset arrayAppend(parts, column.path & " <= :" & name)><cfset arguments.params[name] = value></cfcase>
						</cfswitch>
					</cfif>
				</cfcase>
			</cfswitch>
		</cfloop>
		<cfreturn arrayLen(parts) ? "(" & arrayToList(parts, logic) & ")" : "">
	</cffunction>

	<cffunction name="saveVisitorLog" access="public" returnType="numeric" output="false" hint="Gets an anonymous web user and returns the new id.">
		<cfargument name="anonymousUserId" type="string" required="true" default="">
		<cfargument name="userId" type="string" required="false" default="">
		<cfargument name="httReferrer" type="string" required="false" default="">
		<cfargument name="knownReferrerId" type="string" required="false" default="" hint="The referrer's id when the caller already saved it (visitorTracking.cfm, 2026-10-27), so it isn't looked up again.">
		<cfargument name="visitingHomePage" type="string" required="false" default="false">
		<cfargument name="postId" type="string" required="false" default="">
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var AnonymousUserDbObj = "">
		<cfset var BlogDbObj = "">
		<cfset var HttpReferrerDbObj = "">
		<cfset var PostDbObj = "">
		<cfset var UserDbObj = "">
		<cfset var VisitorLogDbObj = "">
		<cfset var httpReferrerId = "">
		<cfset var visitorLogId = "">
			
		<cfparam name="visitorLogId" default="0">
				
		<!--- Save the visitor log. This will always create a new record --->
		<!--- Load the blog entity. --->
		<cfset BlogDbObj = entityLoadByPk("Blog", 1)>
		<!--- Load the anonymous user entity --->
		<cfif len(arguments.anonymousUserId)>
			<cfset AnonymousUserDbObj = entityLoadByPk("AnonymousUser", arguments.anonymousUserId)>
		</cfif>
		<!--- Load the user entity when the userId is passed in --->
		<cfif len(arguments.userId)>
			<cfset UserDbObj = entityLoadByPk("Users", arguments.userId)>
		</cfif>
		<!--- Save the http referrer. This will pass back the id. --->
		<cfif isNumeric(arguments.knownReferrerId)>
			<cfset httpReferrerId = arguments.knownReferrerId>
		<cfelse>
			<cfinvoke component="#application.blog.visitors#" method="saveHttpReferrer" returnVariable="httpReferrerId">
				<cfinvokeargument name="HttpReferrer" value="#CGI.Http_Referer#"><!--- This is mispelled and adopted as a standard --->
			</cfinvoke>
		</cfif>
		<!--- Load the referrer entity if it was passed in. val(): an empty id is no referrer, never an error. --->
		<cfset httpReferrerId = val(httpReferrerId)>
		<cfif httpReferrerId>
			<cfset HttpReferrerDbObj = entityLoadByPk("HttpReferrer", httpReferrerId)>
		</cfif>
		<!--- Load the post --->
		<cfif len(postId)>
			<cfset PostDbObj = entityLoadByPk("Post", arguments.postId)>
		</cfif>
			
		<cftry>
			<cftransaction>
				<!--- Create a new entity --->
				<cfset VisitorLogDbObj = entityNew("VisitorLog")>
				<!--- Save it --->
				<cfset VisitorLogDbObj.setBlogRef(BlogDbObj)>
				<cfif len(arguments.userId)>
					<cfset VisitorLogDbObj.setUserRef(UserDbObj)>
				</cfif>
				<cfset VisitorLogDbObj.setAnonymousUserRef(AnonymousUserDbObj)>
				<cfif httpReferrerId>
					<cfset VisitorLogDbObj.setHttpReferrerRef(HttpReferrerDbObj)>
				</cfif>
				<cfset VisitorLogDbObj.setVisitingHomePage(arguments.visitingHomePage)>
				<cfif len(postId)>
					<cfset VisitorLogDbObj.setPostRef(PostDbObj)>
				</cfif>
				<cfset VisitorLogDbObj.setDate(variables.blog.blogNow())>
				<cfset EntitySave(VisitorLogDbObj)>

				<!--- Get the new ID --->
				<cfset visitorLogId = VisitorLogDbObj.getVisitorLogId()>
			</cftransaction>
			<cfcatch type="any">
				<!--- TODO Occasionally, I am having a 'A different object with the same identier value was already associated with the sesion [blog#1]' error here that I am escaping. --->
				<cfset visitorLogId = 0>
			</cfcatch>
		</cftry>
			
		<!--- Return the new id --->
		<cfreturn visitorLogId>
			
	</cffunction>
		
	<!--- ************************** Error Logs ************************** --->
					
	<cffunction name="getErrorLog" access="public" returnType="array" output="false" hint="Gets the error log by a variety of args. This returns a ColdFusion HQL object.">
		<cfargument name="errorLogId" type="string" required="false" default="">
		<cfargument name="errorUrl" type="string" required="false" default="">
		<cfargument name="errorType" type="string" required="false" default="">
		<cfargument name="errorEvent" type="string" required="false" default="">
		<cfargument name="errorMessage" type="string" required="false" default="">
		<cfargument name="errorDetail" type="string" required="false" default="">
		<cfargument name="errorLine" type="string" required="false" default="">
		<cfargument name="errorTemplate" type="string" required="false" default="">
		<cfargument name="diagnosticsSent" type="string" required="false" default="">
		<cfargument name="errorStacktrace" type="string" required="false" default="">
		<cfargument name="errorResolved" type="string" required="false" default="">
		<cfargument name="ipAddressId" type="string" required="false" default="">
		<cfargument name="ipAddress" type="string" required="false" default="">
		<cfargument name="isBot" type="string" required="false" default="">
		<cfargument name="httpUserAgent" type="string" required="false" default="">		
		<cfargument name="errorDate" type="string" required="false" default="">
		<cfargument name="errorDateLte" type="string" required="false" default="" hint="Allows you to get records less than a certain date/time">
		<cfargument name="errorDateGte" type="string" required="false" default="" hint="Allows you to get records greater than a certain date/time">
			
		<!--- This needs to be limited to the first 10000 rows --->			
		<cfquery name="Data" dbtype="hql" ormoptions="#{maxresults=10000}#">		
			SELECT  
				new Map (
					ErrorLog.ErrorLogId as ErrorLogId,
					AnonymousUser.AnonymousUserId as AnonymousUserId,
					Users.FullName as FullName,
					HttpUserAgent.HttpUserAgent as HttpUserAgent, 
					IpAddress.IpAddress as IpAddress, 
					AnonymousUser.HitCount as HitCount,
					AnonymousUser.IsBot as IsBot,
					ErrorLog.ErrorURL as ErrorURL,
					ErrorLog.ErrorEvent as ErrorEvent, 
					ErrorLog.ErrorType as ErrorType,
					ErrorLog.ErrorMessage as ErrorMessage,
					ErrorLog.ErrorDetail as ErrorDetail,
					ErrorLog.ErrorTemplate as ErrorTemplate,
					ErrorLog.ErrorLine as ErrorLine, 
					ErrorLog.Stacktrace as Stacktrace, 
					ErrorLog.DiagnosticsSent as DiagnosticsSent,
					ErrorLog.Resolved as Resolved,
					ErrorLog.NumErrors as NumErrors,
					ErrorLog.ResolutionNotes as ResolutionNotes,
					ErrorLog.Date as Date 
				)
				FROM
				AnonymousUser as AnonymousUser LEFT OUTER JOIN
				Users as Users ON AnonymousUser.UserRef = Users.UserId LEFT OUTER JOIN
				IpAddress as IpAddress ON AnonymousUser.IpAddressRef = IpAddress.IpAddressId LEFT OUTER JOIN
				HttpUserAgent as HttpUserAgent ON AnonymousUser.HttpUserAgentRef = HttpUserAgent.HttpUserAgentId RIGHT OUTER JOIN
				ErrorLog as ErrorLog ON AnonymousUser.AnonymousUserId = ErrorLog.AnonymousUserRef
				WHERE 0=0
			<!------>
			<cfif len(arguments.errorLogId)>
				AND ErrorLog.ErrorLogId = <cfqueryparam value="#arguments.errorLogId#" cfsqltype="integer"> 
			</cfif>
			<cfif len(arguments.errorUrl)>
				AND ErrorLog.ErrorURL = <cfqueryparam value="#arguments.errorUrl#" cfsqltype="varchar"> 
			</cfif>
			<cfif len(arguments.errorEvent)>
				AND ErrorLog.ErrorEvent = <cfqueryparam value="#arguments.errorEvent#" cfsqltype="varchar"> 
			</cfif>
			<cfif len(arguments.errorType)>
				AND ErrorLog.ErrorType = <cfqueryparam value="#arguments.errorType#" cfsqltype="varchar"> 
			</cfif>
			
			<cfif len(arguments.errorMessage)>
				AND ErrorLog.ErrorMessage LIKE <cfqueryparam value="%#arguments.errorMessage#%" cfsqltype="varchar"> 
			</cfif>
			<cfif len(arguments.errorDetail)>
				AND ErrorLog.ErrorDetail LIKE <cfqueryparam value="%#arguments.errorDetail#%" cfsqltype="varchar"> 
			</cfif>
			<cfif len(arguments.errorTemplate)>
				AND ErrorLog.ErrorTemplate LIKE <cfqueryparam value="%#arguments.errorTemplate#%" cfsqltype="varchar"> 
			</cfif>
			<cfif len(arguments.errorLine)>
				AND ErrorLog.ErrorLine = <cfqueryparam value="#arguments.errorLine#" cfsqltype="varchar"> 
			</cfif>
			<cfif len(arguments.diagnosticsSent)>
				AND ErrorLog.DiagnosticsSent = <cfqueryparam value="#arguments.diagnosticsSent#" cfsqltype="bit"> 
			</cfif>
			<cfif len(arguments.errorResolved)>
				AND ErrorLog.Resolved = <cfqueryparam value="#arguments.errorResolved#" cfsqltype="bit"> 
			</cfif>
			<cfif len(arguments.ipAddressId) and isNumeric(arguments.ipAddressId)>
				AND IpAddress.IpAddressId = <cfqueryparam value="#arguments.ipAddressId#" cfsqltype="integer"> 
			</cfif>
			<cfif len(arguments.ipAddress)>
				AND IpAddress.IpAddress = <cfqueryparam value="#arguments.ipAddress#" cfsqltype="varchar"> 
			</cfif>
			<cfif len(arguments.httpUserAgent)>
				AND HttpUserAgent.HttpUserAgent = <cfqueryparam value="#arguments.httpUserAgent#" cfsqltype="varchar"> 
			</cfif>
			<cfif len(arguments.isBot)>
				AND AnonymousUser.IsBot = <cfqueryparam value="#arguments.isBot#" cfsqltype="bit"> 
			</cfif>
			<cfif len(arguments.errorDateLte)>
				AND ErrorLog.Date <= <cfqueryparam value="#arguments.errorDateLte#" cfsqltype="timestamp"> 
			</cfif>
			<cfif len(arguments.errorDateGte)>
				AND ErrorLog.Date >= <cfqueryparam value="#arguments.errorDateGte#" cfsqltype="timestamp"> 
			</cfif>
				ORDER BY ErrorLog.Date DESC
		</cfquery>
			
		<cfreturn Data>
			
	</cffunction>
					
	<cffunction name="saveErrorLog" access="public" returnType="numeric" output="false" hint="Saves global site errors. Used in the onError method in the application component">
		<cfargument name="errorLogId" type="string" required="false" default="">
		<cfargument name="errorUrl" type="string" required="true" default="">
		<cfargument name="errorEvent" type="string" required="false" default="">
		<cfargument name="errorType" type="string" required="false" default="">
		<cfargument name="errorMessage" type="string" required="false" default="">
		<cfargument name="errorDetail" type="string" required="false" default="">
		<cfargument name="errorLine" type="string" required="false" default="">
		<cfargument name="errorTemplate" type="string" required="false" default="">
		<cfargument name="errorStacktrace" type="string" required="false" default="">
		<cfargument name="autoTimeoutApplied" type="boolean" required="false" default="false" hint="Passed in by Application.cfc's onError when this specific error is the one that just tripped recordDatabaseLockError()'s threshold for this visitor's IP - i.e. this error's IP has just been placed into a temporary timeout. Noted in the email body below so a human doesn't have to go digging to find out the bot was already dealt with automatically.">
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var AnonymousUserDbObj = "">
		<cfset var ErrorLogDbObj = "">
		<cfset var emailBody = "">
		<cfset var errorDate = "">
		<cfset var errorMessageRecipients = "">
		<cfset var errorSignature = "">
		<cfset var isNewError = "">
		<cfset var knownError = "">
		<cfset var matchingError = "">
		<cfset var matchingErrors = "">
		<cfset var matchingMessage = "">
		<cfset var normalizedMessage = "">
		<cfset var saveCountNow = "">
		<cfset var savedErrorLogId = "">
		<cfset var suppressedEmailCount = "">
		<cfset var updateErrorCount = "">

		<!--- Set the date --->
		<cfset errorDate = "#dateFormat(variables.blog.blogNow(), 'short')# #timeFormat(now(), 'short')#">

		<!--- The columns of the ErrorLog table have a limited length. A longer value (a long address from a bot, for example) makes the insert fail, and the error handler must never fail. --->
		<cfset arguments.errorUrl = left(arguments.errorUrl, 250)>
		<cfset arguments.errorEvent = left(arguments.errorEvent, 125)>
		<cfset arguments.errorType = left(arguments.errorType, 125)>
		<cfset arguments.errorMessage = left(arguments.errorMessage, 500)>
		<cfset arguments.errorDetail = left(arguments.errorDetail, 1500)>
		<cfset arguments.errorTemplate = left(arguments.errorTemplate, 500)>
		<cfset arguments.errorLine = left(arguments.errorLine, 7)>

		<!---********************************************************************************************************
			Is this error already known? An error is identified by what went wrong and where (its type, its message and the template and line),
			NOT by the address that was requested and not by the numbers and ids in the message, which are different every time. A known error only
			has its counter raised: no new record is written, no visitor record is saved and no email is sent. This keeps the table and the inbox
			small when a bot, or one broken page, causes the same error thousands of times.
		*********************************************************************************************************--->
		<cfset normalizedMessage = reReplace(arguments.errorMessage, "[0-9a-fA-F]{8}(-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}", "<id>", "all")>
		<cfset normalizedMessage = reReplace(normalizedMessage, "[0-9]+", "<n>", "all")>
		<cfset errorSignature = hash(lCase(arguments.errorType & "|" & normalizedMessage & "|" & arguments.errorTemplate & "|" & arguments.errorLine), "MD5")>
		<cfset isNewError = true>
		<cfset knownError = "">
		<cfset savedErrorLogId = "">
		<cfset saveCountNow = false>

		<cfif not len(arguments.errorLogId)>
			<!--- 1. Is it in the memory of the application? --->
			<cflock name="galaxieBlog.errorSignatures" type="exclusive" timeout="10">
				<cfif not structKeyExists(application, "errorSignatures") or structCount(application.errorSignatures) gt 1000>
					<cfset application.errorSignatures = structNew()>
				</cfif>
				<cfif structKeyExists(application.errorSignatures, errorSignature)>
					<cfset knownError = application.errorSignatures[errorSignature]>
					<cfset knownError.count = knownError.count + 1>
					<cfset isNewError = false>
					<!--- The counter is written to the table at most once a minute for each error. --->
					<cfif dateDiff("n", knownError.lastSaved, now()) gte 1>
						<cfset knownError.lastSaved = now()>
						<cfset saveCountNow = true>
					</cfif>
				</cfif>
			</cflock>

			<!--- 2. Not in memory (the application was restarted, for example). Is it in the table? Only errors that have not been marked as resolved count. --->
			<cfif isNewError>
				<cftry>
					<cfquery name="matchingErrors" dbtype="hql" ormoptions="#{maxresults=50}#">
						SELECT new Map (
							ErrorLog.ErrorLogId as ErrorLogId,
							ErrorLog.ErrorMessage as ErrorMessage,
							ErrorLog.NumErrors as NumErrors
						)
						FROM ErrorLog as ErrorLog
						WHERE ErrorLog.ErrorType = <cfqueryparam value="#arguments.errorType#" cfsqltype="varchar">
						AND ErrorLog.ErrorTemplate = <cfqueryparam value="#arguments.errorTemplate#" cfsqltype="varchar">
						AND ErrorLog.ErrorLine = <cfqueryparam value="#arguments.errorLine#" cfsqltype="varchar">
						AND (ErrorLog.Resolved = <cfqueryparam value="0" cfsqltype="bit"> OR ErrorLog.Resolved IS NULL)
						ORDER BY ErrorLog.Date DESC
					</cfquery>
					<cfloop array="#matchingErrors#" index="matchingError">
						<cfset matchingMessage = reReplace(matchingError["ErrorMessage"], "[0-9a-fA-F]{8}(-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}", "<id>", "all")>
						<cfset matchingMessage = reReplace(matchingMessage, "[0-9]+", "<n>", "all")>
						<cfif matchingMessage eq normalizedMessage>
							<cfset knownError = { errorLogId: matchingError["ErrorLogId"], count: matchingError["NumErrors"] + 1, lastSaved: now() }>
							<cflock name="galaxieBlog.errorSignatures" type="exclusive" timeout="10">
								<cfset application.errorSignatures[errorSignature] = knownError>
							</cflock>
							<cfset isNewError = false>
							<cfset saveCountNow = true>
							<cfbreak>
						</cfif>
					</cfloop>
					<cfcatch type="any"></cfcatch>
				</cftry>
			</cfif>

			<!--- Write the counter of a known error. This is one small update, it does not load the record. --->
			<cfif not isNewError and saveCountNow and isStruct(knownError) and len(knownError.errorLogId)>
				<cftry>
					<cfquery name="updateErrorCount" dbtype="hql">
						UPDATE ErrorLog
						SET NumErrors = <cfqueryparam value="#knownError.count#" cfsqltype="integer">,
						Date = <cfqueryparam value="#blogNow()#" cfsqltype="cf_sql_timestamp">
						WHERE ErrorLogId = <cfqueryparam value="#knownError.errorLogId#" cfsqltype="integer">
					</cfquery>
					<cfcatch type="any"></cfcatch>
				</cftry>
			</cfif>
		</cfif>

		<!--- With the nightly summary (2026-10-18), a burst of errors - the site may be down - still sends one email right away. --->
		<cftry>
			<cfif application.sendDiagnostics and variables.blog.errorEmailMode() eq "daily" and variables.blog.getErrorDigest().isBurst()>
				<cfset variables.blog.getErrorDigest().sendBurstAlert(arguments.errorMessage, arguments.errorUrl)>
			</cfif>
			<cfcatch type="any"></cfcatch>
		</cftry>

		<!--- Admin notifications (2026-11-16, owner): counted here, every time, so repeats are counted too; bot probes are left out. --->
		<cftry>
			<cfif not isBotErrorSafe(arguments.errorMessage, arguments.errorType)>
				<cfset noteErrorForAdmins(errorSignature, arguments.errorMessage)>
			</cfif>
			<cfcatch type="any"></cfcatch>
		</cftry>

		<!--- A known error is done here. The email is only for new errors. --->
		<cfif not isNewError>
			<cfreturn 1>
		</cfif>

		<!---********************************************************************************************************
			Save the new error to the db. This must never raise an error of its own.
		*********************************************************************************************************--->
		<cftry>
			<!--- Save the annonymous user. This will return an anonymous user object --->
			<cfinvoke component="#application.blog.visitors#" method="saveAnonymousUser" returnVariable="AnonymousUserDbObj">
				<cfinvokeargument name="ipAddress" value="#application.blog.getIpAddress()#">
				<cfinvokeargument name="httpUserAgent" value="#CGI.Http_User_Agent#">
			</cfinvoke>
			<cfcatch type="any"></cfcatch>
		</cftry>

		<cftry>
			<cftransaction>
				<!--- Load the error object when a record was passed in, otherwise this is a new record --->
				<cfif len(arguments.errorLogId)>
					<cfset ErrorLogDbObj = entityLoadByPK("ErrorLog", arguments.errorLogId)>
				<cfelse>
					<cfset ErrorLogDbObj = entityNew("ErrorLog")>
				</cfif>
				<cfif isObject(AnonymousUserDbObj)>
					<cfset ErrorLogDbObj.setAnonymousUserRef(AnonymousUserDbObj)>
				</cfif>
				<cfset ErrorLogDbObj.setErrorURL(arguments.errorUrl)>
				<cfset ErrorLogDbObj.setErrorEvent(arguments.errorEvent)>
				<cfset ErrorLogDbObj.setErrorType(arguments.errorType)>
				<cfset ErrorLogDbObj.setErrorMessage(arguments.errorMessage)>
				<cfset ErrorLogDbObj.setErrorDetail(arguments.errorDetail)>
				<cfset ErrorLogDbObj.setErrorLine(arguments.errorLine)>
				<cfset ErrorLogDbObj.setErrorTemplate(arguments.errorTemplate)>
				<cfset ErrorLogDbObj.setDiagnosticsSent(application.sendDiagnostics)>
				<cfset ErrorLogDbObj.setStacktrace(arguments.errorStacktrace)>
				<cfset ErrorLogDbObj.setDate(errorDate)>
				<cfset ErrorLogDbObj.setNumErrors(1)>
				<cfset EntitySave(ErrorLogDbObj)>
			</cftransaction>
			<cfset savedErrorLogId = ErrorLogDbObj.getErrorLogId()>
			<cfcatch type="any"></cfcatch>
		</cftry>

		<!--- Remember this error, also when it could not be saved, so that a database problem does not turn into a storm of retries and emails. --->
		<cfif not len(arguments.errorLogId)>
			<cflock name="galaxieBlog.errorSignatures" type="exclusive" timeout="10">
				<cfset application.errorSignatures[errorSignature] = { errorLogId: savedErrorLogId, count: 1, lastSaved: now() }>
			</cflock>
		</cfif>

		<!---******************************************************************************************************** 
			Send email to the blog owner and developer. 
			I will only send email if this is a new error. I don't want to spam everyone
			Do not send any form values via email as they may contain sensitive login information
		*********************************************************************************************************--->
		<!--- A new kind of error: the admin home's Up next notices it at its next check (AdminHome.cfc changed, 2026-10-28). --->
		<cfif isNewError>
			<cftry><cfset variables.blog.getAdminHome().changed()><cfcatch type="any"></cfcatch></cftry>
		</cfif>
		<!--- Only in 'Right away' mode (2026-10-18). With the nightly summary (the default), new errors are in tonight's email - see models/ErrorDigest.cfc. --->
		<cfif isNewError and application.sendDiagnostics and variables.blog.errorEmailMode() eq "immediate" and application.blog.visitors.shouldSendErrorEmail()>
		<!---<cfif !arrayLen(getErrorLog) and !arrayLen(previousRecordsWithinPreviousMinute) and application.sendDiagnostics>--->

			<!--- How many emails the rate limiter above has silently dropped since the last one we actually sent. Fetching (and resetting) this here, right before building the email, means it gets reported exactly once per email rather than lost or repeated. --->
			<cfset suppressedEmailCount = application.blog.visitors.getAndClearSuppressedErrorEmailCount()>

			<cfsavecontent variable="errorString">
				<cfoutput>
				An error occurred: #errorUrl#<br/>
				<hr>
				Blog Owners Email: #application.BlogDbObj.getBlogEmail()#<br/>
				Time: #errorDate#<br/>
				Error Event: #errorEvent#<br/>
				Type: #errorType#<br/>
				Message: #errorMessage#<br/>
				Detail: #errorDetail#<br/>
				Template: #errorTemplate#<br/>
				Line: #errorLine#<br/>
				<cfif arguments.autoTimeoutApplied>
				<hr>
				<strong>This visitor's IP (#application.blog.getIpAddress()#) has just been automatically placed into a #application.dbLockTimeoutDurationMinutes#-minute timeout</strong> after causing #application.dbLockTimeoutThreshold# or more database lock errors within #application.dbLockTimeoutWindowSeconds# seconds. No action is required - further requests from this IP will be blocked for the duration of the timeout, and it won't generate more emails or ErrorLog rows while timed out.
				</cfif>
				<cfif suppressedEmailCount gt 0>
				<hr>
				#suppressedEmailCount# additional error email(s) were suppressed by the rate limiter (max #application.errorEmailMaxPerWindow# per #application.errorEmailWindowSeconds# seconds) since the last one sent. Check the Error Log admin grid for the full list.
				</cfif>
				<cfif len(arguments.errorStacktrace)>
				<hr>
				Stacktrace:<br/>
				#errorStacktrace#
				</cfif>
				</cfoutput>
			</cfsavecontent>

			<!--- The recipients: the blog owner, and the developer address (galaxie.ini.cfm developerEmail) only when the owner has ticked
			"Send a copy to Galaxie Blog's developer" in Blog Options (2026-11-04, off unless ticked), and never for a request that looks
			like a bot probing for files that don't exist (ErrorDigest.cfc isBotError). Empty addresses are left out. --->
			<cfset errorMessageRecipients = "">
			<cfif len(trim(application.BlogDbObj.getBlogEmail()))>
				<cfset errorMessageRecipients = listAppend(errorMessageRecipients, trim(application.BlogDbObj.getBlogEmail()))>
			</cfif>
			<cfif variables.blog.developerCopyOn() and not isBotErrorSafe(arguments.errorMessage, arguments.errorType)
				and len(trim(application.developerEmailAddress)) and not listFindNoCase(errorMessageRecipients, trim(application.developerEmailAddress))>
				<cfset errorMessageRecipients = listAppend(errorMessageRecipients, trim(application.developerEmailAddress))>
			</cfif>

			<!--- An error in the error email must never become a new error --->
			<cftry>
			<!--- mail() stops the request when the blog email address has not been set up yet --->
			<cfif len(errorMessageRecipients) and len(trim(application.BlogDbObj.getBlogEmail()))>
			<!--- Render the email body --->
			<cfinvoke component="#RendererObj#" method="renderEmail" returnvariable="emailBody">
				<cfinvokeargument name="email" value="#errorMessageRecipients#">
				<cfinvokeargument name="emailTitle" value="Galaxie Blog Error - #errorMessage#">
				<cfinvokeargument name="emailTitleLink" value="#errorUrl#">
				<cfinvokeargument name="emailBody" value="#errorString#">
			</cfinvoke>

			<!--- Send it --->
			<cfset UtilsObj.mail(
				to=errorMessageRecipients,
				subject="New Galaxie Blog Error",
				body=emailBody)>
			</cfif>
				<cfcatch type="any"></cfcatch>
			</cftry>

		</cfif>
				
		<cfreturn 1>
			
	</cffunction>

	<!--- Error notifications for admins (2026-11-16, owner): errors come in floods (bots crawling every theme...), so they're counted in
	memory and told at most once every 5 minutes: how many, how many different ones, and the newest. The first one is told at once;
	ones that come during the 5 minutes are told when they're up (flushErrorNotice, from the Live Updates check), so none is left
	waiting for a next error. --->
	<cffunction name="noteErrorForAdmins" access="private" returnType="void" output="false">
		<cfargument name="signature" type="string" required="true">
		<cfargument name="message" type="string" required="true">
		<cflock name="galaxieBlog.errorNotice" type="exclusive" timeout="2" throwontimeout="false">
			<cfif not structKeyExists(application, "galaxieErrorNotice")>
				<cfset application.galaxieErrorNotice = { count: 0, kinds: {}, latest: "", lastTold: dateAdd("n", -10, now()) }>
			</cfif>
			<cfset application.galaxieErrorNotice.count = application.galaxieErrorNotice.count + 1>
			<cfset application.galaxieErrorNotice.kinds[arguments.signature] = true>
			<cfset application.galaxieErrorNotice.latest = left(reReplace(arguments.message, "\s+", " ", "all"), 200)>
		</cflock>
		<cfset flushErrorNotice()>
	</cffunction>

	<cffunction name="flushErrorNotice" access="public" returnType="void" output="false"
			hint="Tells admins about the errors counted since the last notice, when there are any and 5 minutes have passed (noteErrorForAdmins). Called on each error and by the Live Updates check (api/pulse.cfm). Cheap when there's nothing to tell.">
		<cfset var notice = {}>
		<cfif not structKeyExists(application, "galaxieErrorNotice") or application.galaxieErrorNotice.count eq 0
			or dateDiff("s", application.galaxieErrorNotice.lastTold, now()) lt 300>
			<cfreturn>
		</cfif>
		<cflock name="galaxieBlog.errorNotice" type="exclusive" timeout="2" throwontimeout="false">
			<cfif application.galaxieErrorNotice.count gt 0 and dateDiff("s", application.galaxieErrorNotice.lastTold, now()) ge 300>
				<cfset notice = { "kind": "errors", "count": application.galaxieErrorNotice.count,
					"kinds": structCount(application.galaxieErrorNotice.kinds), "latest": application.galaxieErrorNotice.latest }>
				<cfset application.galaxieErrorNotice = { count: 0, kinds: {}, latest: "", lastTold: now() }>
			</cfif>
		</cflock>
		<cfif not structIsEmpty(notice)>
			<cfset adminActivity(notice, true)>
		</cfif>
	</cffunction>

	<cffunction name="isBotErrorSafe" access="private" returnType="boolean" output="false" hint="ErrorDigest.cfc isBotError, and true (treat it as a bot: no copy to the developer) if the error summary kept in memory is an older copy without it.">
		<cfargument name="message" type="string" required="true">
		<cfargument name="type" type="string" required="false" default="">
		<cftry>
			<cfreturn variables.blog.getErrorDigest().isBotError(arguments.message, arguments.type)>
			<cfcatch type="any"><cfreturn true></cfcatch>
		</cftry>
	</cffunction>

	<cffunction name="adminActivity" access="public" returnType="void" output="false"
			hint="Tells signed-in admins about something a visitor just did (2026-11-16, owner: new comments and subscribers): a change on the admin:activity live-update channel, which their open pages show as a notification (includes/templates/tailEndScripts.cfm). Not for what an admin does themselves. Never stops the caller.">
		<cfargument name="data" type="struct" required="true">
		<cfargument name="evenForAdmins" type="boolean" required="false" default="false" hint="Also when an admin did it (a post's email: they want to know it went out).">
		<cftry>
			<cfif arguments.evenForAdmins or not application.Udf.isLoggedIn()>
				<cfset variables.blog.getPulse().touch("admin:activity", arguments.data)>
				<!--- The Notification Log (window 128, 2026-11-16, owner). --->
				<cfset variables.blog.getNotificationLog().addForAdmins(arguments.data)>
			</cfif>
			<cfcatch type="any"></cfcatch>
		</cftry>
		<!--- Webhooks (2026-11-23, owner): the same notification as an event, whoever caused it (noticeEvent). --->
		<cfset announceNotice(arguments.data)>
	</cffunction>

	<!--- The event each admin notification kind becomes (2026-11-23). Kinds not here send no event: "comment" (Comments.cfc already
	announces comment.added), "cfblogs", and "webhookFailing" (a webhook about webhooks failing would only fail too). Errors come
	at most once every 5 minutes, as a count and the newest message (flushErrorNotice); never a stack trace. --->
	<cffunction name="noticeEvent" access="public" returnType="string" output="false" hint="The event name for an admin notification kind, or an empty string.">
		<cfargument name="kind" type="string" required="true">
		<cfset var events = { "follow": "post.followed", "subscriber": "subscriber.added", "postEmail": "post.emailed",
			"accessRequest": "access.requested", "booking": "booking.made", "signup": "rsvp.made", "order": "order.paid",
			"form": "form.submitted", "errors": "error.summary" }>
		<cfreturn structKeyExists(events, arguments.kind) ? events[arguments.kind] : "">
	</cffunction>

	<cffunction name="announceNotice" access="private" returnType="void" output="false" hint="Announces an admin notification as an event: its fields, plus the title and message the admin sees. Never stops the caller.">
		<cfargument name="data" type="struct" required="true">
		<cfset var eventName = "">
		<cfset var eventData = {}>
		<cfset var key = "">
		<cfset var words = {}>
		<cftry>
			<cfset eventName = noticeEvent(toString(arguments.data.kind ?: ""))>
			<cfif not len(eventName)>
				<cfreturn>
			</cfif>
			<cfloop collection="#arguments.data#" item="key">
				<cfif key neq "kind">
					<cfset eventData[key] = arguments.data[key]>
				</cfif>
			</cfloop>
			<cfset words = variables.blog.getNotificationLog().adminWordsFor(arguments.data)>
			<cfset eventData["title"] = words.title>
			<cfset eventData["message"] = words.message>
			<cfset announce(eventName, eventData)>
			<cfcatch type="any"></cfcatch>
		</cftry>
	</cffunction>

	<cffunction name="getLiveUpdates" access="public" returnType="struct" output="false" hint="The Live Updates settings in Blog Options (2026-11-07): { on, seconds } - whether pages check for changes (new comments now, notifications later), and how often. On, every 30 seconds, unless changed. Read once and kept in application.galaxieLiveUpdates; Blog Options clears it when saved.">
		<cfset var settings = "">
		<cfif structKeyExists(application, "galaxieLiveUpdates")>
			<cfreturn application.galaxieLiveUpdates>
		</cfif>
		<cfset settings = { on: true, seconds: 30 }>
		<cftry>
			<cfset settings.on = application.events.getSetting(0, "liveUpdates", "1") neq "0">
			<cfset settings.seconds = val(application.events.getSetting(0, "liveUpdatesSeconds", "30"))>
			<cfcatch type="any"></cfcatch>
		</cftry>
		<cfset settings.seconds = max(10, min(600, settings.seconds gt 0 ? settings.seconds : 30))>
		<cfset application.galaxieLiveUpdates = settings>
		<cfreturn settings>
	</cffunction>

	<!--- ************************** Search Query ************************** --->
					
	<cffunction name="getSearchQuery" access="public" returnType="array" output="false" hint="Gets the search queries by a variety of args. This returns a ColdFusion HQL object.">
		<cfargument name="anonymousUserId" type="string" required="false" default="">
		<cfargument name="searchQueryId" type="string" required="false" default="">
		<cfargument name="searchQuery" type="string" required="false" default="">
		<cfargument name="fullName" type="string" required="false" default="">
		<cfargument name="ipAddress" type="string" required="false" default="">
		<cfargument name="httpUserAgent" type="string" required="false" default="">			
		<cfargument name="date" type="string" required="false" default="">
			
		<!--- This needs to be limited to the first 10000 rows --->			
		<cfquery name="Data" dbtype="hql" ormoptions="#{maxresults=10000}#">		
			SELECT  
				new Map (
					AnonymousUser.AnonymousUserId as AnonymousUserId,
					SearchQuery.SearchQueryId as SearchQueryId,
					Users.FullName as FullName,
					SearchQuery.SearchQuery as SearchQuery,
					HttpUserAgent.HttpUserAgent as HttpUserAgent, 
					IpAddress.IpAddress as IpAddress, 					
					SearchQuery.Date as Date 
				)
			FROM
				AnonymousUser as AnonymousUser LEFT OUTER JOIN
				HttpUserAgent as HttpUserAgent ON AnonymousUser.HttpUserAgentRef = HttpUserAgent.HttpUserAgentId LEFT OUTER JOIN
				IpAddress as IpAddress ON AnonymousUser.IpAddressRef = IpAddress.IpAddressId LEFT OUTER JOIN
				Users as Users ON AnonymousUser.UserRef = Users.UserId RIGHT OUTER JOIN
				SearchQuery as SearchQuery ON AnonymousUser.AnonymousUserId = SearchQuery.AnonymousUserRef
				WHERE 0=0
			<!------>
			<cfif len(arguments.anonymousUserId)>
				AND AnonymousUser.AnonymousUserId = <cfqueryparam value="#arguments.searchQueryId#" cfsqltype="integer"> 
			</cfif>
			<cfif len(arguments.searchQueryId)>
				AND SearchQuery.SearchQueryId = <cfqueryparam value="#arguments.searchQueryId#" cfsqltype="integer"> 
			</cfif>
			<cfif len(arguments.searchQuery)>
				AND SearchQuery.SearchQuery = <cfqueryparam value="#arguments.searchQuery#" cfsqltype="varchar"> 
			</cfif>
			<cfif len(arguments.fullName)>
				AND Users.FullName = <cfqueryparam value="#arguments.fullName#" cfsqltype="varchar"> 
			</cfif>
			<cfif len(arguments.ipAddress)>
				AND IpAddress.IpAddress = <cfqueryparam value="#arguments.ipAddress#" cfsqltype="varchar"> 
			</cfif>
			<cfif len(arguments.httpUserAgent)>
				AND HttpUserAgent.HttpUserAgent = <cfqueryparam value="#arguments.httpUserAgent#" cfsqltype="varchar"> 
			</cfif>
				ORDER BY SearchQuery.Date DESC
		</cfquery>
			
		<cfreturn Data>
			
	</cffunction>
					
	<cffunction name="cleanUpLogs" access="public" returnType="numeric" output="false" hint="Deletes log records that fall outside of the log retention periods (Blog Options). 2026-10-23 rewrite: it deletes in small batches, each its own short statement, oldest-dependent first, and stops after a time budget, so it never holds the database for long (the old version deleted everything in one statement each, and on a large log every page of every blog on the server waited behind it). What is left over is deleted on the next run. Returns the number of rows deleted.">
		<cfargument name="secondsBudget" type="numeric" required="false" default="20" hint="Stop starting new batches after this many seconds.">
		<cfargument name="batchSize" type="numeric" required="false" default="500">
		<cfset var deadline = dateAdd("s", arguments.secondsBudget, now())>
		<cfset var deleted = 0>
		<!--- The first of the month, as before: the visitor log keeps whole months. --->
		<cfset var visitorLogRetentionDate = dateAdd("m", -application.monthsToRetainVisitorLog, now())>
		<cfset var adminLogRetentionDate = dateAdd("m", -application.monthsToRetainAdminLog, now())>
		<cfset visitorLogRetentionDate = createDateTime(year(visitorLogRetentionDate), month(visitorLogRetentionDate), 1, 0, 0, 0)>
		<cfset adminLogRetentionDate = createDateTime(year(adminLogRetentionDate), month(adminLogRetentionDate), 1, 0, 0, 0)>

		<!--- 1. Old visits. Nothing points at a visit, so these can go first; then the referrers, visitors, addresses and browsers
		they pointed at may be free. --->
		<cfset deleted += deleteLogBatches("VisitorLog", "VisitorLogId", "e.Date <= :before", { before = visitorLogRetentionDate }, arguments.batchSize, deadline)>
		<!--- 2. The admin and error logs. --->
		<cfset deleted += deleteLogBatches("AdminLog", "AdminLogId", "e.Date <= :before", { before = adminLogRetentionDate }, arguments.batchSize, deadline)>
		<cfset deleted += deleteLogBatches("ErrorLog", "ErrorLogId", "e.Date <= :before", { before = adminLogRetentionDate }, arguments.batchSize, deadline)>
		<!--- 3. Referring addresses no visit uses any more. --->
		<cfset deleted += deleteLogBatches("HttpReferrer", "HttpReferrerId",
			"e.Date < :before AND NOT EXISTS (SELECT 1 FROM VisitorLog v WHERE v.HttpReferrerRef = e)", { before = visitorLogRetentionDate }, arguments.batchSize, deadline)>
		<!--- 4. Old anonymous visitors that nothing refers to: no visit, admin log entry, reaction, error, subscriber, search or read
		marker uses them. (The old version kept the admin log and reaction ones in lists; these checks do the same without the lists.) --->
		<cfset deleted += deleteLogBatches("AnonymousUser", "AnonymousUserId",
			"e.Date <= :before
			 AND NOT EXISTS (SELECT 1 FROM VisitorLog v WHERE v.AnonymousUserRef = e)
			 AND NOT EXISTS (SELECT 1 FROM AdminLog a WHERE a.AnonymousUserRef = e)
			 AND NOT EXISTS (SELECT 1 FROM PostRating r WHERE r.AnonymousUserRef = e)
			 AND NOT EXISTS (SELECT 1 FROM ErrorLog x WHERE x.AnonymousUserRef = e)
			 AND NOT EXISTS (SELECT 1 FROM Subscriber s WHERE s.AnonymousUserRef = e)
			 AND NOT EXISTS (SELECT 1 FROM SearchQuery q WHERE q.AnonymousUserRef = e)
			 AND NOT EXISTS (SELECT 1 FROM PostRead pr WHERE pr.AnonymousUserRef = e)
			 AND NOT EXISTS (SELECT 1 FROM CommentRead cr WHERE cr.AnonymousUserRef = e)", { before = visitorLogRetentionDate }, arguments.batchSize, deadline)>
		<!--- 5. Addresses and browsers no remaining visitor uses. --->
		<cfset deleted += deleteLogBatches("IpAddress", "IpAddressId",
			"e.Date <= :before AND NOT EXISTS (SELECT 1 FROM AnonymousUser u WHERE u.IpAddressRef = e)", { before = visitorLogRetentionDate }, arguments.batchSize, deadline)>
		<cfset deleted += deleteLogBatches("HttpUserAgent", "HttpUserAgentId",
			"e.Date <= :before AND NOT EXISTS (SELECT 1 FROM AnonymousUser u WHERE u.HttpUserAgentRef = e)", { before = visitorLogRetentionDate }, arguments.batchSize, deadline)>
		<cfreturn deleted>
	</cffunction>

	<cffunction name="deleteLogBatches" access="private" returnType="numeric" output="false"
			hint="Deletes the rows of one log table that match a condition, a batch at a time (find up to batchSize ids, then delete just those), until none are left or the deadline passes. Each statement is short, so other requests are never kept waiting for long. A batch that fails (eg. a row something else still refers to) stops this table for this run and is logged; tidying the logs must never break anything.">
		<cfargument name="entityName" type="string" required="true">
		<cfargument name="idName" type="string" required="true">
		<cfargument name="whereHql" type="string" required="true" hint="Uses the alias e.">
		<cfargument name="params" type="struct" required="true">
		<cfargument name="batchSize" type="numeric" required="true">
		<cfargument name="deadline" type="date" required="true">
		<cfset var ids = []>
		<cfset var total = 0>
		<cftry>
			<cfloop condition="dateCompare(now(), arguments.deadline) lt 0">
				<cfset ids = ormExecuteQuery("SELECT e.#arguments.idName# FROM #arguments.entityName# e WHERE #arguments.whereHql#", arguments.params, false, { maxresults = arguments.batchSize })>
				<cfif not arrayLen(ids)><cfbreak></cfif>
				<cfset ormExecuteQuery("DELETE FROM #arguments.entityName# WHERE #arguments.idName# IN (:ids)", { ids = ids })>
				<cfset total += arrayLen(ids)>
				<cfif arrayLen(ids) lt arguments.batchSize><cfbreak></cfif>
			</cfloop>
			<cfcatch type="any">
				<cflog file="galaxieBlogErrors" type="warning" text="cleanUpLogs: #arguments.entityName# stopped after #total# rows: #cfcatch.message#">
			</cfcatch>
		</cftry>
		<cfreturn total>
	</cffunction>

	<!--- ************************** Anonymous Users ************************** 
	Note: this table can store a bunch of other data, such as the time-zone, language, etc, however, I am only trying to get the IP and user agent to see who views certain posts and made comments. You can easilly use google analytics or another software if you want better user tracking here.
	--->
	<cffunction name="getAnonymousUser" access="public" returnType="array" output="false" hint="Gets an anonymous web user and returns a HQL array.">
		<cfargument name="anonymousUserId" type="string" required="false" default="">
		<cfargument name="ipAddressId" type="string" required="false" default="">
		<cfargument name="ipAddress" type="string" required="false" default="">
		<cfargument name="httpUserAgentId" type="string" required="false" default="">
		<cfargument name="httpUserAgent" type="string" required="false" default="">
		<cfargument name="isBot" type="string" required="false" default="">

		<cfset var Data = "[]">

		<!--- Looking a visitor up by IP address and browser (2026-10-27): every page view of a visitor without the gauid cookie - almost
		every bot - does this. The query below starts FROM VisitorLog and joins six tables, so it read through the visit log each time
		and got slower as the log grew (galaxieblog.org: visitor tracking went from 0.4 to 2.2 seconds a page in one day). The visitor is
		an AnonymousUser row, so look there directly. Same columns back; the newest matching visitor. --->
		<cfif len(arguments.ipAddress) and len(arguments.httpUserAgent) and not len(arguments.anonymousUserId) and not len(arguments.ipAddressId) and not len(arguments.httpUserAgentId) and not len(arguments.isBot)>
			<cfquery name="Data" dbtype="hql" ormoptions="#{maxresults=1}#">
				SELECT new Map (
					AnonymousUser.AnonymousUserId as AnonymousUserId,
					Users.UserId as UserId,
					Users.FullName as FullName,
					IpAddress.IpAddressId as IpAddressId,
					IpAddress.IpAddress as IpAddress,
					IpAddress.Ban as IpBanned,
					HttpUserAgent.HttpUserAgentId as HttpUserAgentId,
					HttpUserAgent.HttpUserAgent as HttpUserAgent,
					HttpUserAgent.Ban as UserAgentBanned,
					AnonymousUser.IsBot as IsBot,
					AnonymousUser.HitCount as HitCount,
					AnonymousUser.ScreenHeight as ScreenHeight,
					AnonymousUser.ScreenWidth as ScreenWidth
				)
				FROM AnonymousUser as AnonymousUser
					JOIN AnonymousUser.IpAddressRef as IpAddress
					JOIN AnonymousUser.HttpUserAgentRef as HttpUserAgent
					LEFT OUTER JOIN AnonymousUser.UserRef as Users
				WHERE IpAddress.IpAddress = <cfqueryparam value="#arguments.ipAddress#" cfsqltype="varchar">
				AND HttpUserAgent.HttpUserAgent = <cfqueryparam value="#left(arguments.httpUserAgent, 500)#" cfsqltype="varchar">
				ORDER BY AnonymousUser.AnonymousUserId DESC
			</cfquery>
			<cfreturn Data>
		</cfif>

		<!--- Note: the following query does not work with cfqueryparam. I get an invalid integer message no matter what I do (and this is typical of some ORM queries). It is not a security issue here as I am checking to see if it is a siple numeric value --->			
		<cfquery name="Data" dbtype="hql" ormoptions="#{maxresults=1}#">
			SELECT new Map (
				AnonymousUser.AnonymousUserId as AnonymousUserId,
				Users.UserId as UserId,
				Users.FullName as FullName,
				IpAddress.IpAddressId as IpAddressId,
				IpAddress.IpAddress as IpAddress,
				IpAddress.Ban as IpBanned,
				HttpUserAgent.HttpUserAgentId as HttpUserAgentId,
				HttpUserAgent.HttpUserAgent as HttpUserAgent,
				HttpUserAgent.Ban as UserAgentBanned,
				AnonymousUser.IsBot as IsBot,
				Users.UserId as UserId,
				Users.FullName as FullName,
				AnonymousUser.HitCount as HitCount,
				AnonymousUser.ScreenHeight as ScreenHeight,
				AnonymousUser.ScreenWidth as ScreenWidth
			)
			FROM 
				VisitorLog as VisitorLog
				LEFT OUTER JOIN VisitorLog.AnonymousUserRef as AnonymousUser
				LEFT OUTER JOIN VisitorLog.AnonymousUserRef.HttpUserAgentRef as HttpUserAgent
				LEFT OUTER JOIN VisitorLog.HttpReferrerRef as HttpReferrer
				LEFT OUTER JOIN VisitorLog.AnonymousUserRef.IpAddressRef as IpAddress
				LEFT OUTER JOIN VisitorLog.PostRef as Post
				<!--- Bug fix: join Users straight off VisitorLog.UserRef instead of the indirect
					VisitorLog.AnonymousUserRef.UserRef path (see getAdminLog above for the full
					explanation). --->
				LEFT OUTER JOIN VisitorLog.UserRef as Users
			WHERE
				0=0
			<cfif len(arguments.anonymousUserId) and isNumeric(arguments.anonymousUserId)>
				AND AnonymousUser.AnonymousUserId = #arguments.anonymousUserId#
			</cfif>
			<cfif len(arguments.ipAddressId) and isNumeric(arguments.ipAddressId)>
				AND IpAddress.IpAddressId = #arguments.ipAddressId#
			</cfif>
			<cfif len(arguments.ipAddress)>
				AND IpAddress.IpAddress = <cfqueryparam value="#arguments.ipAddress#" cfsqltype="varchar">
			</cfif>
			<cfif len(arguments.httpUserAgentId) and isNumeric(arguments.httpUserAgentId)>
				AND HttpUserAgent.HttpUserAgentId = #arguments.httpUserAgentId#
			</cfif>
			<cfif len(arguments.httpUserAgent)>
				AND HttpUserAgent.HttpUserAgent = <cfqueryparam value="#arguments.HttpUserAgent#" cfsqltype="varchar">
			</cfif>
			<cfif len(arguments.isBot)>
				AND AnonymousUser.IsBot = <cfqueryparam value="#arguments.isBot#" cfsqltype="bit">
			</cfif>
		</cfquery>
			
		<cfreturn Data>
			
	</cffunction>
				
	<cffunction name="getVisitedPosts" access="public" returnType="array" output="false" hint="Gets an anonymous web user and returns a HQL array.">
		<cfargument name="userId" type="string" required="false" default="">
		<cfargument name="anonymousUserId" type="string" required="false" default="">
		<cfargument name="ipAddressId" type="string" required="false" default="">
		<cfargument name="ipAddress" type="string" required="false" default="">
		<cfargument name="httpUserAgentId" type="string" required="false" default="">
		<cfargument name="httpUserAgent" type="string" required="false" default="">
		
		<cfset var Data = "[]">
					
		<!--- This is nearly identical to the getVisitorLog query, however, it limits records to users visiting the home or a blog post.  --->			
		<cfquery name="Data" dbtype="hql" ormoptions="#{maxresults=10000}#">		
			SELECT DISTINCT new Map (
				Post.PostId as PostId,
				Post.Title as Title,
				VisitorLog.VisitingHomePage as VisitingHomePage,
				VisitorLog.Date as Date
			)
			FROM 
				VisitorLog as VisitorLog
				LEFT OUTER JOIN VisitorLog.AnonymousUserRef as AnonymousUser
				LEFT OUTER JOIN VisitorLog.AnonymousUserRef.HttpUserAgentRef as HttpUserAgent
				LEFT OUTER JOIN VisitorLog.HttpReferrerRef as HttpReferrer
				LEFT OUTER JOIN VisitorLog.AnonymousUserRef.IpAddressRef as IpAddress
				LEFT OUTER JOIN VisitorLog.PostRef as Post
				<!--- Bug fix: join Users straight off VisitorLog.UserRef instead of the indirect
					VisitorLog.AnonymousUserRef.UserRef path (see getAdminLog above for the full
					explanation). --->
				LEFT OUTER JOIN VisitorLog.UserRef as Users
				WHERE 0=0
			<cfif len(arguments.anonymousUserId) and isNumeric(arguments.anonymousUserId)>
				AND AnonymousUser.AnonymousUserId = #arguments.anonymousUserId#
			</cfif>
			<cfif len(arguments.ipAddressId) and isNumeric(arguments.ipAddressId)>
				AND VisitorLog.AnonymousUserRef = #arguments.ipAddressId#
			</cfif>
			<cfif len(arguments.httpUserAgentId) and isNumeric(arguments.httpUserAgentId)>
				AND VisitorLog.AnonymousUserRef.HttpUserAgentRef = #arguments.httpUserAgentId#
			</cfif>
			<cfif len(arguments.ipAddress)>
				AND AnonymousUser.IpAddressRef.IpAddress = <cfqueryparam value="#arguments.ipAddress#" cfsqltype="varchar">
			</cfif>
			<cfif len(arguments.httpUserAgent)>
				AND AnonymousUser.HttpUserAgentRef.HttpUserAgent LIKE <cfqueryparam value="%#arguments.httpUserAgent#%" cfsqltype="varchar">
			</cfif>
				AND (VisitorLog.PostRef is not null or VisitorLog.VisitingHomePage IS NOT NULL)
				ORDER BY VisitorLog.Date DESC
		</cfquery>
			
		<cfreturn Data>
			
	</cffunction>
				
	<!--- Save the anonymous user --->
	<cffunction name="saveAnonymousUser" access="public" returnType="any" output="false" hint="Saves an anonymous web user and returns the anonymous user entity back to the client.">
		<cfargument name="anonymousUserId" type="string" required="false" default="">
		<cfargument name="userId" type="string" required="false" default="">
		<cfargument name="ipAddress" type="string" required="false" default="">
		<cfargument name="httpUserAgent" type="string" required="false" default="">
		<cfargument name="httpReferrer" type="string" required="false" default="">
		<cfargument name="ScreenWidth" type="string" required="false" default="9999">
		<cfargument name="ScreenHeight" type="string" required="false" default="9999">
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var AnonymousUserDbObj = "">
		<cfset var BlogDbObj = "">
		<cfset var HttpReferrerDbObj = "">
		<cfset var HttpUserAgentDbObj = "">
		<cfset var IpAddressDbObj = "">
		<cfset var UserDbObj = "">
		<cfset var anonymousUser = "">
		<!--- The columns are 500 long (the ip address is checked in getIpAddress). A longer value, from a scanner for example, made saving the visitor fail. --->
		<cfset arguments.httpUserAgent = left(arguments.httpUserAgent, 500)>
		<cfset arguments.httpReferrer = left(arguments.httpReferrer, 500)>

		<cfset var hitCount = "">
		<cfset var httpReferrerId = "">
		<cfset var httpUserAgentId = "">
		<cfset var ipAddressId = "">
			
		<cfparam name="httpUserAgentId" default="0">
			
		<!--- Get the user. This will return a query object. --->
		<cfinvoke component="#application.blog.visitors#" method="getAnonymousUser" returnVariable="anonymousUser">
			<cfif len(arguments.anonymousUserId)>
				<cfinvokeargument name="anonymousUserId" value="#arguments.anonymousUserId#">
			</cfif>
			<cfif len(arguments.ipAddress)>
				<cfinvokeargument name="ipAddress" value="#arguments.ipAddress#">
			</cfif>
			<cfif len(arguments.httpUserAgent)>
				<cfinvokeargument name="httpUserAgent" value="#arguments.httpUserAgent#">
			</cfif>
		</cfinvoke>
				
		<!--- Load the userDbObj if there is a userId --->
		<cfif len(arguments.userId)>
			<cfset UserDbObj = entityLoadByPk("Users", arguments.userId)>
		</cfif>
					
		<cfif not arrayLen(anonymousUser)>
			
			<!--- Get or save the IP Address Id --->
			<cfinvoke component="#application.blog.visitors#" method="saveIpAddress" returnVariable="ipAddressId">
				<cfinvokeargument name="ipAddress" value="#arguments.ipAddress#">
			</cfinvoke>
			<!--- saveIpAddress returns the text IP Error when it could not save the address. There is no visitor to save then, and loading it as an id raised an error on every page. --->
			<cfif not isNumeric(ipAddressId)>
				<cfreturn "">
			</cfif>
			<!--- Load the Ip Address entity --->
			<cfset IpAddressDbObj = entityLoadByPK("IpAddress", ipAddressId)>
				
			<!--- Get or save the http remote agent --->
			<cfinvoke component="#application.blog.visitors#" method="saveHttpUserAgent" returnVariable="httpUserAgentId">
				<cfinvokeargument name="httpUserAgent" value="#arguments.httpUserAgent#">
			</cfinvoke>
			<!--- Load the http referrer entity --->
			<cfset HttpUserAgentDbObj = entityLoadByPK("HttpUserAgent", httpUserAgentId)>
				
			<!--- Get or save the http referrer --->
			<cfinvoke component="#application.blog.visitors#" method="saveHttpReferrer" returnVariable="httpReferrerId">
				<cfinvokeargument name="httpReferrer" value="#arguments.httpReferrer#">
			</cfinvoke>
			<!--- Load the http referrer entity --->
			<!--- A visitor without a referrer (a direct visit) has no referrer id --->
			<cfif isNumeric(httpReferrerId) and httpReferrerId gt 0>
				<cfset HttpReferrerDbObj = entityLoadByPK("HttpReferrer", httpReferrerId)>
			</cfif>
				
			<!--- Load the blog entity. --->
			<cfset BlogDbObj = entityLoadByPk("Blog", 1)>
			
			<!--- Note: this occassionally fails with a 'Error: A different object with the same identifier value was already associated with the session : [AnonymousUser#xxx]' message so it is important to keep this in a try block --->
			<cftry>
				<cftransaction>
					<!--- Create a new entity --->
					<cfset AnonymousUserDbObj = entityNew("AnonymousUser")>
					<!--- Save it --->
					<cfset AnonymousUserDbObj.setBlogRef(BlogDbObj)>
					<!--- Save the userId if it exists --->
					<cfif len(arguments.userId) and isDefined("UserDbObj")>
						<cfset AnonymousUserDbObj.setUserRef(UserDbObj)>
					</cfif>
					<cfset AnonymousUserDbObj.setIpAddressRef(IpAddressDbObj)>
					<cfset AnonymousUserDbObj.setHttpUserAgentRef(HttpUserAgentDbObj)>
					<cfset AnonymousUserDbObj.setIsBot(variables.blog.isBot())>
					<cfset AnonymousUserDbObj.setScreenWidth(arguments.screenWidth)>
					<cfset AnonymousUserDbObj.setScreenHeight(arguments.screenHeight)>
					<cfset AnonymousUserDbObj.setHitCount(1)>
					<cfset AnonymousUserDbObj.setDate(variables.blog.blogNow())>
					<cfset EntitySave(AnonymousUserDbObj)>

					<!--- Get the new Ip Address ID --->
					<cfset anonymousUserId = AnonymousUserDbObj.getAnonymousUserId()>
				</cftransaction>
			<cfcatch type="any">
				<!--- Do nothing --->	
			</cfcatch>
			</cftry>
		<cfelse>
			<!--- Set the hit count --->
			<cftry>
				<cfset hitCount = round(anonymousUser[1]["HitCount"] + 1)>
				<cfcatch type="any">
					<cfset hitCount = 1>
				</cfcatch>
			</cftry>
			<!--- Set the Id --->
			<cfset anonymousUserId = anonymousUser[1]["AnonymousUserId"]>
			<!--- Note: this occassionally fails with a 'Error: A different object with the same identifier value was already associated with the session : [AnonymousUser#xxx]' message so it is important to keep this in a try block --->
			<cftry>
				<cftransaction>
					<!--- Load the entity --->
					<cfset AnonymousUserDbObj = entityLoadByPk("AnonymousUser", anonymousUserId)>
					<!--- Save data --->
					<!--- Save the userId if it exists --->
					<cfif len(arguments.userId) and isDefined("UserDbObj")>
						<cfset AnonymousUserDbObj.setUserRef(UserDbObj)>
					</cfif>
					<cfset AnonymousUserDbObj.setScreenWidth(arguments.screenWidth)>
					<cfset AnonymousUserDbObj.setScreenHeight(arguments.screenHeight)>
					<cfset AnonymousUserDbObj.setHitCount(hitCount)>
					<cfset AnonymousUserDbObj.setDate(variables.blog.blogNow())>
					<cfset EntitySave(AnonymousUserDbObj)>
				</cftransaction>
			<cfcatch type="any">
				<!--- Do nothing --->	
			</cfcatch>
			</cftry>
		</cfif>
			
		<!--- Return the entire ORM object --->
		<cfreturn AnonymousUserDbObj>
			
	</cffunction>
				
	<!--- ************************** Ip Address for logging (visits, comments, and admin logins) ************************** --->
	<cffunction name="getIpAddressId" access="public" returnType="string" output="false" hint="Gets an IP address.">
		<cfargument name="ipAddress" type="string" required="true">
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var getIpAddressId = "">
		<cfset var ipAddressId = "">
			
		<!--- Get the IP. ---> 	
		<cfquery name="getIpAddressId" dbtype="hql" ormoptions="#{maxresults=1}#">		
			SELECT new Map (
				IpAddressId as IpAddressId)
			<!--- Prefix the IP address table name as it will conflict with the identical column name. --->
			FROM IpAddress as tblIpAddress 
			WHERE IpAddress = <cfqueryparam value="#arguments.ipAddress#" cfsqltype="varchar">
		</cfquery>
		<!--- Return the first item in the query array --->
		<cfif arrayLen(getIpAddressId)>
			<cfset ipAddressId = getIpAddressId[1]["IpAddressId"]>
		<cfelse>
			<cfset ipAddressId = 0>
		</cfif>
		<cfreturn ipAddressId>
	</cffunction>
			
	<cffunction name="saveIpAddress" access="public" returnType="string" output="false" hint="Saves a unique IP to the db.">
		<cfargument name="ipAddress" type="string" required="true" default="">
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var BlogDbObj = "">
		<cfset var IpAddressDbObj = "">
		<cfset var ipAddressId = "">
		<!--- Get the IP. ---> 
		<cfset ipAddressId = this.getIpAddressId(arguments.ipAddress)>
		<cftry>
			<cfif ipAddressId eq 0>
				<!--- Load the blog entity. This is not functional at the moment to have several blogs on a site, but the logic is in the database. --->
				<cfset BlogDbObj = entityLoadByPk("Blog", 1)>

				<!--- Create a new entity --->
				<cfset IpAddressDbObj = entityNew("IpAddress")>
				<!--- Save it --->
				<cfset IpAddressDbObj.setBlogRef(BlogDbObj)>
				<cfset IpAddressDbObj.setIpAddress(arguments.ipAddress)>
				<cfset IpAddressDbObj.setDate(variables.blog.blogNow())>
				<cfset EntitySave(IpAddressDbObj)>
				<!--- Get the new Ip Address ID --->
				<cfset ipAddressId = IpAddressDbObj.getIpAddressId()>
			</cfif>
			<!--- Return the ipAddressId --->
			<cfreturn ipAddressId>
		<cfcatch type="any">
			<cfreturn "IP Error">
		</cfcatch>
		</cftry>
	</cffunction>
			
	<!--- ************************** Http User Agent strings for logging (visits, comments, and admin logins) ************************** --->
	<cffunction name="getHttpUserAgentId" access="public" returnType="string" output="false" hint="Gets a HTTP Remote Agent Id.">
		<cfargument name="httpUserAgent" type="string" required="true">
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var getHttpUserAgent = "">
		<cfset var httpUserAgentId = "">
			
		<!--- Get the remote agent from the db. ---> 
		<cfquery name="getHttpUserAgent" dbtype="hql" ormoptions="#{maxresults=1}#">		
			SELECT new Map (
				HttpUserAgentId as HttpUserAgentId)
			<!--- Prefix the HttpUserAgent table name as it will conflict with the identical column name. --->
			FROM HttpUserAgent as tblHttpUserAgent 
			WHERE HttpUserAgent = <cfqueryparam value="#arguments.httpUserAgent#" cfsqltype="varchar">
		</cfquery>
		<!--- Return the first item in the query array --->
		<cfif arrayLen(getHttpUserAgent)>
			<cfset httpUserAgentId = getHttpUserAgent[1]["HttpUserAgentId"]>
		<cfelse>
			<cfset httpUserAgentId = 0>
		</cfif>
		<cfreturn httpUserAgentId>
	</cffunction>
			
	<cffunction name="saveHttpUserAgent" access="public" returnType="string" output="false" hint="Saves a remote agent and passes back the HttpUserAgentId.">
		<cfargument name="httpUserAgent" type="string" required="true">
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var BlogDbObj = "">
		<cfset var HttpUserAgentObj = "">
		<cfset var httpUserAgentId = "">
			
		<!--- Preset the httpUserAgentId --->
		<cfparam name="httpUserAgentId" default="">
		
		<!--- Try to get the user agent. ---> 
		<cfset httpUserAgentId = this.getHttpUserAgentId(arguments.httpUserAgent)>
		<cfif httpUserAgentId eq 0>
			<!--- Load the blog entity. This is not functional at the moment to have several blogs on a site, but the logic is in the database. --->
			<cfset BlogDbObj = entityLoadByPk("Blog", 1)>
				
			<!--- Create a new entity --->
			<cfset HttpUserAgentObj = entityNew("HttpUserAgent")>
			<!--- Save it --->
			<cfset HttpUserAgentObj.setBlogRef(BlogDbObj)>
			<cfset HttpUserAgentObj.setHttpUserAgent(arguments.httpUserAgent)>
			<cfset HttpUserAgentObj.setDate(variables.blog.blogNow())>
			<cfset EntitySave(HttpUserAgentObj)>
			<!--- Get the new ID --->
			<cfset httpUserAgentId = HttpUserAgentObj.getHttpUserAgentId()>
		</cfif>
		<!--- Return the userAgentId --->
		<cfreturn httpUserAgentId>
	</cffunction>

	<!--- ************************** Ban Visitors admin interface (createAdminInterfaceWindow(66)) **************************
		Anonymous visitors can be banned by IP address or by HTTP User-Agent string. The ban flag lives directly on the
		IpAddress and HttpUserAgent tables (rather than on the AnonymousUser table) so that a ban takes effect for every
		past and future AnonymousUser record that shares that IP or User-Agent, including combinations that have not been
		seen yet. isVisitorBanned() is called from visitorTracking.cfm on every blog page view to enforce the ban.
	*************************************************************************************************************--->

	<cffunction name="getDistinctIpAddresses" access="public" returnType="array" output="false" hint="Returns every unique IP address logged for this blog along with its current ban status. Used to populate the Kendo MultiSelect on the Ban Visitors admin interface.">
		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				IpAddressId as IpAddressId,
				IpAddress as IpAddress,
				Ban as Ban,
				Note as Note
			)
			FROM IpAddress
			WHERE BlogRef = #application.BlogDbObj.getBlogId()#
			ORDER BY IpAddress ASC
		</cfquery>
		<cfreturn Data>
	</cffunction>

	<cffunction name="getDistinctHttpUserAgents" access="public" returnType="array" output="false" hint="Returns every unique HTTP User-Agent string logged for this blog along with its current ban status. Used to populate the Kendo MultiSelect on the Ban Visitors admin interface.">
		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				HttpUserAgentId as HttpUserAgentId,
				HttpUserAgent as HttpUserAgent,
				Ban as Ban,
				Note as Note
			)
			FROM HttpUserAgent
			WHERE BlogRef = #application.BlogDbObj.getBlogId()#
			ORDER BY HttpUserAgent ASC
		</cfquery>
		<cfreturn Data>
	</cffunction>

	<cffunction name="setIpAddressBan" access="public" returnType="boolean" output="false" hint="Bans or unbans one or more IP addresses. Called from the Ban Visitors admin interface (createAdminInterfaceWindow(66)) via ProxyController.saveAnonymousUserBan.">
		<cfargument name="ipAddresses" type="array" required="true" hint="Array of IP address strings to ban/unban.">
		<cfargument name="banned" type="boolean" required="false" default="true">
		<cfargument name="note" type="string" required="false" default="">

		<cfset var success = false>
		<cfset var thisIp = "">

		<cfif arrayLen(arguments.ipAddresses)>
			<cftry>
				<cftransaction>
					<cfloop array="#arguments.ipAddresses#" index="thisIp">
						<cfif len(trim(thisIp))>
							<cfquery name="updateIpAddressBan" dbtype="hql">
								UPDATE IpAddress
								SET		Ban = <cfqueryparam value="#arguments.banned#" cfsqltype="cf_sql_bit">,
										Note = <cfqueryparam value="#arguments.note#" cfsqltype="cf_sql_varchar" maxlength="255">,
										<!--- Stamp the BanDate when banning, and clear it again when unbanning, so the Banned Users grid (createAdminInterfaceWindow(67)) shows an accurate date. --->
										<cfif arguments.banned>
											BanDate = <cfqueryparam value="#blogNow()#" cfsqltype="cf_sql_timestamp">
										<cfelse>
											BanDate = NULL
										</cfif>
								WHERE	BlogRef = #application.BlogDbObj.getBlogId()#
								AND		IpAddress = <cfqueryparam value="#thisIp#" cfsqltype="cf_sql_varchar" maxlength="25">
							</cfquery>
						</cfif>
					</cfloop>
				</cftransaction>
				<cfset success = true>
			<cfcatch type="any">
				<cfset success = false>
			</cfcatch>
			</cftry>
			<!--- isVisitorBanned reads the banned lists from memory: reload them. --->
			<cfset structDelete(application, "galaxieBannedLists")>
		<cfelse>
			<!--- Nothing to do, but not an error. --->
			<cfset success = true>
		</cfif>
		<cfreturn success>
	</cffunction>

	<cffunction name="setHttpUserAgentBan"access="public" returnType="boolean" output="false" hint="Bans or unbans one or more HTTP User-Agent strings. Called from the Ban Visitors admin interface (createAdminInterfaceWindow(66)) via ProxyController.saveAnonymousUserBan.">
		<cfargument name="httpUserAgents" type="array" required="true" hint="Array of User-Agent strings to ban/unban.">
		<cfargument name="banned" type="boolean" required="false" default="true">
		<cfargument name="note" type="string" required="false" default="">
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var updateHttpUserAgentBan = "">

		<cfset var success = false>
		<cfset var thisUserAgent = "">

		<cfif arrayLen(arguments.httpUserAgents)>
			<cftry>
				<cftransaction>
					<cfloop array="#arguments.httpUserAgents#" index="thisUserAgent">
						<cfif len(trim(thisUserAgent))>
							<cfquery name="updateHttpUserAgentBan" dbtype="hql">
								UPDATE HttpUserAgent
								SET		Ban = <cfqueryparam value="#arguments.banned#" cfsqltype="cf_sql_bit">,
										Note = <cfqueryparam value="#arguments.note#" cfsqltype="cf_sql_varchar" maxlength="255">,
										<!--- Stamp the BanDate when banning, and clear it again when unbanning, so the Banned Users grid (createAdminInterfaceWindow(67)) shows an accurate date. --->
										<cfif arguments.banned>
											BanDate = <cfqueryparam value="#blogNow()#" cfsqltype="cf_sql_timestamp">
										<cfelse>
											BanDate = NULL
										</cfif>
								WHERE	BlogRef = #application.BlogDbObj.getBlogId()#
								AND		HttpUserAgent = <cfqueryparam value="#thisUserAgent#" cfsqltype="cf_sql_varchar" maxlength="500">
							</cfquery>
						</cfif>
					</cfloop>
				</cftransaction>
				<cfset success = true>
			<cfcatch type="any">
				<cfset success = false>
			</cfcatch>
			</cftry>
			<!--- isVisitorBanned reads the banned lists from memory: reload them. --->
			<cfset structDelete(application, "galaxieBannedLists")>
		<cfelse>
			<!--- Nothing to do, but not an error. --->
			<cfset success = true>
		</cfif>
		<cfreturn success>
	</cffunction>

	<cffunction name="isVisitorBanned"access="public" returnType="boolean" output="false" hint="Checks whether the given IP address or HTTP User-Agent string has been banned via the Ban Visitors admin interface. Called from visitorTracking.cfm on every blog page view, before any content is served, so brand new IP/User-Agent combinations are blocked even if this exact AnonymousUser pairing has never been seen before.">
		<cfargument name="ipAddress" type="string" required="false" default="">
		<cfargument name="httpUserAgent" type="string" required="false" default="">

		<!--- From memory (2026-10-27): this runs on every page view, and the two queries it made read the whole IpAddress (30,000+
		rows on gregoryalexander.com) and HttpUserAgent tables each time, with no index - from disk when the server was short of
		memory. Only a handful of rows are ever banned, so the banned lists are kept in the application and reloaded after
		setIpAddressBan / setHttpUserAgentBan change them. Compared without case, as SQL Server did. --->
		<cfset var lists = getBannedLists()>
		<cfif len(arguments.ipAddress) and structKeyExists(lists.ips, lCase(trim(arguments.ipAddress)))>
			<cfreturn true>
		</cfif>
		<cfif len(arguments.httpUserAgent) and structKeyExists(lists.userAgents, lCase(trim(arguments.httpUserAgent)))>
			<cfreturn true>
		</cfif>
		<cfreturn false>
	</cffunction>

	<cffunction name="getBannedLists" access="public"returnType="struct" output="false" hint="The banned IP addresses and User-Agents, as { ips, userAgents } (lower-case keys), loaded once and kept in the application until a ban changes (isVisitorBanned, 2026-10-27).">
		<cfset var lists = "">
		<cfset var row = "">
		<cfif structKeyExists(application, "galaxieBannedLists")>
			<cfreturn application.galaxieBannedLists>
		</cfif>
		<cfset lists = { ips = {}, userAgents = {} }>
		<cfloop array="#ormExecuteQuery('SELECT IpAddress FROM IpAddress WHERE Ban = :yes', { yes = true })#" index="row">
			<cfif not isNull(row) and len(trim(row))><cfset lists.ips[lCase(trim(row))] = true></cfif>
		</cfloop>
		<cfloop array="#ormExecuteQuery('SELECT HttpUserAgent FROM HttpUserAgent WHERE Ban = :yes', { yes = true })#" index="row">
			<cfif not isNull(row) and len(trim(row))><cfset lists.userAgents[lCase(trim(row))] = true></cfif>
		</cfloop>
		<cfset application.galaxieBannedLists = lists>
		<cfreturn lists>
	</cffunction>

	<cffunction name="getBannedAnonymousUsers" access="public" returnType="array" output="false" hint="Returns every anonymous visitor (AnonymousUser) whose IP address or HTTP User-Agent is currently banned, along with the IP, User-Agent, ban reason and ban date. Used to populate the Banned Users grid (createAdminInterfaceWindow(67)). Note: an IP or User-Agent can be banned pre-emptively (see setIpAddressBan/setHttpUserAgentBan) before any AnonymousUser record exists for it - such entries will not appear here until a visitor is actually logged with that IP or User-Agent.">
		<!--- Arguments that may be supplied by the client jsGrid when filters are in place. These arguments are passed through the URL by ProxyController.getBannedUsersForGrid. --->
		<cfargument name="anonymousUserId" type="string" required="false" default="">
		<cfargument name="ipAddress" type="string" required="false" default="">
		<cfargument name="httpUserAgent" type="string" required="false" default="">
		<cfargument name="fullName" type="string" required="false" default="">
		<cfargument name="bannedBy" type="string" required="false" default="" hint="Free text typed into the grid's Banned By filter cell - matched against whether the IP, the User-Agent, or both are banned (the same values the BannedBy column itself displays).">
		<cfargument name="banReason" type="string" required="false" default="" hint="Matched against either the IP's or the User-Agent's ban note (whichever the grid's BanReason column would show for that row).">
		<cfargument name="bannedDate" type="string" required="false" default="" hint="Matched against whichever ban date the grid's BannedDate column displays for that row (the IP's ban date when the IP is banned, otherwise the User-Agent's).">
		<!--- sortField/sortOrder are sent automatically by jsGrid whenever the admin clicks a sortable column header (sorting: true in bannedUsers.cfm). --->
		<cfargument name="sortField" type="string" required="false" default="" hint="The jsGrid column name that was clicked to sort. Whitelisted below before being used in the ORDER BY clause.">
		<cfargument name="sortOrder" type="string" required="false" default="" hint="'asc' or 'desc' as sent by jsGrid. Whitelisted below before use.">

		<cfset var local = {}>

		<!--- Only ever allow 'ASC' or 'DESC' into the HQL - default to the original DESC behavior. --->
		<cfset local.sortDirection = (arguments.sortOrder eq "asc") ? "ASC" : "DESC">

		<!--- Whitelist the sortField against a known HQL expression so arbitrary text can never reach the ORDER BY clause. BannedBy/BanReason/BannedDate aren't real columns (they're computed client side from the Ip/UserAgent pair), so they're approximated here with a CASE/coalesce expression that mirrors what the grid displays. --->
		<cfswitch expression="#arguments.sortField#">
			<cfcase value="AnonymousUserId"><cfset local.sortColumn = "AnonymousUser.AnonymousUserId"></cfcase>
			<cfcase value="IpAddress"><cfset local.sortColumn = "IpAddress.IpAddress"></cfcase>
			<cfcase value="HttpUserAgent"><cfset local.sortColumn = "HttpUserAgent.HttpUserAgent"></cfcase>
			<cfcase value="FullName"><cfset local.sortColumn = "Users.FullName"></cfcase>
			<cfcase value="BannedBy"><cfset local.sortColumn = "CASE WHEN IpAddress.Ban = true AND HttpUserAgent.Ban = true THEN 2 WHEN IpAddress.Ban = true THEN 1 WHEN HttpUserAgent.Ban = true THEN 0 ELSE -1 END"></cfcase>
			<cfcase value="BanReason"><cfset local.sortColumn = "coalesce(IpAddress.Note, HttpUserAgent.Note)"></cfcase>
			<cfcase value="BannedDate"><cfset local.sortColumn = "coalesce(IpAddress.BanDate, HttpUserAgent.BanDate)"></cfcase>
			<!--- The newest ban first (owner 11-02); it was the newest visitor. --->
			<cfdefaultcase><cfset local.sortColumn = "coalesce(IpAddress.BanDate, HttpUserAgent.BanDate)"></cfdefaultcase>
		</cfswitch>

		<cfquery name="Data" dbtype="hql" ormoptions="#{maxresults=5000}#">
			SELECT new Map (
				AnonymousUser.AnonymousUserId as AnonymousUserId,
				IpAddress.IpAddressId as IpAddressId,
				IpAddress.IpAddress as IpAddress,
				IpAddress.Ban as IpBanned,
				IpAddress.BanDate as IpBanDate,
				IpAddress.Note as IpNote,
				HttpUserAgent.HttpUserAgentId as HttpUserAgentId,
				HttpUserAgent.HttpUserAgent as HttpUserAgent,
				HttpUserAgent.Ban as UserAgentBanned,
				HttpUserAgent.BanDate as UserAgentBanDate,
				HttpUserAgent.Note as UserAgentNote,
				Users.UserId as UserId,
				Users.FullName as FullName,
				AnonymousUser.IsBot as IsBot,
				AnonymousUser.HitCount as HitCount
			)
			FROM
				AnonymousUser as AnonymousUser
				LEFT OUTER JOIN AnonymousUser.IpAddressRef as IpAddress
				LEFT OUTER JOIN AnonymousUser.HttpUserAgentRef as HttpUserAgent
				LEFT OUTER JOIN AnonymousUser.UserRef as Users
			WHERE
				(
					IpAddress.Ban = <cfqueryparam value="true" cfsqltype="cf_sql_bit">
					OR HttpUserAgent.Ban = <cfqueryparam value="true" cfsqltype="cf_sql_bit">
				)
			<!--- Optional filters supplied by the jsGrid filter row. --->
			<cfif len(arguments.anonymousUserId) and isNumeric(arguments.anonymousUserId)>
				AND AnonymousUser.AnonymousUserId = <cfqueryparam value="#arguments.anonymousUserId#" cfsqltype="cf_sql_integer">
			</cfif>
			<cfif len(arguments.ipAddress)>
				AND IpAddress.IpAddress LIKE <cfqueryparam value="%#arguments.ipAddress#%" cfsqltype="cf_sql_varchar">
			</cfif>
			<cfif len(arguments.httpUserAgent)>
				AND HttpUserAgent.HttpUserAgent LIKE <cfqueryparam value="%#arguments.httpUserAgent#%" cfsqltype="cf_sql_varchar">
			</cfif>
			<cfif len(arguments.fullName)>
				AND Users.FullName LIKE <cfqueryparam value="%#arguments.fullName#%" cfsqltype="cf_sql_varchar">
			</cfif>
			<cfif len(arguments.bannedBy) and not findNoCase("agent", arguments.bannedBy)>
				AND IpAddress.Ban = <cfqueryparam value="true" cfsqltype="cf_sql_bit">
			</cfif>
			<cfif len(arguments.bannedBy) and findNoCase("agent", arguments.bannedBy)>
				AND HttpUserAgent.Ban = <cfqueryparam value="true" cfsqltype="cf_sql_bit">
			</cfif>
			<cfif len(arguments.banReason)>
				AND (
					IpAddress.Note LIKE <cfqueryparam value="%#arguments.banReason#%" cfsqltype="cf_sql_varchar">
					OR HttpUserAgent.Note LIKE <cfqueryparam value="%#arguments.banReason#%" cfsqltype="cf_sql_varchar">
				)
			</cfif>
			<cfif len(arguments.bannedDate) and isDate(arguments.bannedDate)>
				AND (
					(
						IpAddress.BanDate >= <cfqueryparam value="#dateFormat(arguments.bannedDate,'yyyy-mm-dd')# 00:00:00" cfsqltype="cf_sql_timestamp">
						AND IpAddress.BanDate < <cfqueryparam value="#dateFormat(dateAdd('d',1,arguments.bannedDate),'yyyy-mm-dd')# 00:00:00" cfsqltype="cf_sql_timestamp">
					)
					OR
					(
						HttpUserAgent.BanDate >= <cfqueryparam value="#dateFormat(arguments.bannedDate,'yyyy-mm-dd')# 00:00:00" cfsqltype="cf_sql_timestamp">
						AND HttpUserAgent.BanDate < <cfqueryparam value="#dateFormat(dateAdd('d',1,arguments.bannedDate),'yyyy-mm-dd')# 00:00:00" cfsqltype="cf_sql_timestamp">
					)
				)
			</cfif>
			ORDER BY #local.sortColumn# #local.sortDirection#, AnonymousUser.AnonymousUserId DESC
		</cfquery>
		<cfreturn Data>
	</cffunction>

	<!---
    Function: getBadBots
    Description: Checks a User-Agent string against a known blacklist of scrapers and malicious tools.
    Returns: Boolean (True if it's a bad bot, False if it is clean/unknown)
	--->
	<cffunction name="getBadBots" returnType="boolean" output="false" hint="Identifies if a User-Agent belongs to a bad bot or crawler.">
		<cfargument name="userAgent" type="string" required="false" default="#cgi.http_user_agent#" hint="The user agent string to evaluate. Defaults to the current request user agent.">

		<cfset var local = {}>
		<cfset local.isBadBot = false>

		<!--- Trim and check if user agent is provided --->
		<cfset local.cleanUA = trim(arguments.userAgent)>

		<cfif len(local.cleanUA) gt 0>
			<!--- List of known bad bots, AI scrapers, and malicious scanners --->
			<cfset local.badBots = [
				<!--- AI Scrapers & LLM Crawlers --->
				"GPTBot", "ClaudeBot", "Bytespider", "CCBot", "Google-Extended", "Applebot-Extended",
				"Meta-ExternalAgent", "FacebookBot", "Cohere-AI", "PerplexityBot", "YouBot",

				<!--- Aggressive SEO & Content Scrapers --->
				"AhrefsBot", "Semalt", "MJ12bot", "DotBot", "Rogerbot", "80legs", "MegaIndex",
				"BlexBot", "PetalBot", "Sogou", "Scrapy", "Python-urllib", "http-client", "jscrawler",

				<!--- Malicious Tools & Vulnerability Scanners --->
				"Zmeu", "Morfeus", "Nikto", "sqlmap", "masscan", "WPScan", "dirbuster",
				"Hydra", "Nmap", "Acunetix", "Netsparker", "Havij"
			]>

			<!--- Convert the array to a pipe-delimited regex string --->
			<cfset local.botRegex = arrayToList(local.badBots, "|")>

			<!--- Perform a case-insensitive regular expression match --->
			<cfif reFindNoCase(local.botRegex, local.cleanUA)>
				<cfset local.isBadBot = true>
			</cfif>
		</cfif>

		<cfreturn local.isBadBot>
	</cffunction>

	<cffunction name="autoBanBadBot" access="public" returnType="boolean" output="false" hint="Checks the given User-Agent (defaults to the current request's) against getBadBots()'s known-bad-bot list, and if it matches, automatically bans that User-Agent the same way an admin would from the Ban Visitors admin interface (createAdminInterfaceWindow(66)) - no admin action required. Called from visitorTracking.cfm on every blog page view, alongside isVisitorBanned(), so a bad bot is banned (and blocked) the very first time it is seen. Returns true if the User-Agent matches the bad bot list, whether or not it was already banned.">
		<cfargument name="userAgent" type="string" required="false" default="#cgi.http_user_agent#" hint="The user agent string to evaluate. Defaults to the current request user agent.">

		<cfset var isBadBot = this.getBadBots(arguments.userAgent)>

		<cfif isBadBot and len(trim(arguments.userAgent))>
			<!--- Only issue the ban write if this User-Agent isn't already banned, so a repeat-offender bot doesn't re-stamp BanDate/Note on every single request it makes. --->
			<cfif not this.isVisitorBanned(httpUserAgent=arguments.userAgent)>
				<cfset this.setHttpUserAgentBan(
					httpUserAgents = [arguments.userAgent],
					banned = true,
					note = "Auto-banned: matched the known bad bot / scraper list (getBadBots())."
				)>
			</cfif>
		</cfif>

		<cfreturn isBadBot>
	</cffunction>

	<!--- ************************** Error/lock storm throttling ************************** --->
	<!--- These four functions back Application.cfc's onError and visitorTracking.cfm's per-request ban check. They exist to stop a bot that is hammering the site - and causing org.hibernate.exception.LockAcquisitionException database lock errors in the process - from also flooding the ErrorLog table and the developer/blog owner's inbox. Unlike setIpAddressBan/setHttpUserAgentBan (permanent, admin-managed, persisted to the IpAddress/HttpUserAgent tables), the timeout here is temporary, automatic, and kept entirely in the application scope - never written to the database - specifically because the situation that triggers it means the database is already under strain. The tunable settings (dbLockTimeoutThreshold, dbLockTimeoutWindowSeconds, dbLockTimeoutDurationMinutes, errorEmailMaxPerWindow, errorEmailWindowSeconds) and the trackers themselves (dbLockTracker, temporaryTimeouts, errorEmailThrottle) are initialized once in Application.cfc's OnRequestStart. --->

	<cffunction name="isTemporarilyTimedOut" access="public" returnType="boolean" output="false" hint="Checks whether the given IP address is currently under a temporary, auto-expiring timeout applied by recordDatabaseLockError. Called first thing in Application.cfc's onError (so a flagged IP's errors stop being logged/emailed at all) and again in visitorTracking.cfm, ahead of the DB-backed isVisitorBanned() check, so a timed-out IP is actually blocked from loading pages - both checks are pure in-memory struct lookups, so neither adds any load to a database that may already be struggling.">
		<cfargument name="ipAddress" type="string" required="true">

		<cfset var isTimedOut = false>

		<cfif len(arguments.ipAddress) and structKeyExists(application, "temporaryTimeouts") and structKeyExists(application.temporaryTimeouts, arguments.ipAddress)>
			<cfif now() lt application.temporaryTimeouts[arguments.ipAddress]>
				<cfset isTimedOut = true>
			<cfelse>
				<!--- The timeout has expired - clean it up so the struct doesn't grow forever. --->
				<cflock name="galaxieBlog.temporaryTimeouts" type="exclusive" timeout="5">
					<cfif structKeyExists(application.temporaryTimeouts, arguments.ipAddress)>
						<cfset structDelete(application.temporaryTimeouts, arguments.ipAddress)>
					</cfif>
				</cflock>
			</cfif>
		</cfif>

		<cfreturn isTimedOut>
	</cffunction>

	<cffunction name="recordDatabaseLockError" access="public" returnType="boolean" output="false" hint="Tracks org.hibernate.exception.LockAcquisitionException errors per IP address, in memory only. Once the same IP causes more than application.dbLockTimeoutThreshold of these within application.dbLockTimeoutWindowSeconds seconds, that IP is placed into a temporary timeout for application.dbLockTimeoutDurationMinutes minutes (see isTemporarilyTimedOut). Called from Application.cfc's onError whenever the error being handled looks like a lock-acquisition error. Returns true only on the call that actually triggers a new timeout - not on every subsequent request from that IP - so the caller can log/email that fact once instead of repeating it for as long as the IP keeps trying.">
		<cfargument name="ipAddress" type="string" required="true">

		<cfset var justTimedOut = false>
		<cfset var nowTime = now()>

		<cfif len(arguments.ipAddress)>
			<cflock name="galaxieBlog.dbLockTracker" type="exclusive" timeout="5">
				<cfif not structKeyExists(application.dbLockTracker, arguments.ipAddress)
						or dateDiff("s", application.dbLockTracker[arguments.ipAddress].windowStart, nowTime) gt application.dbLockTimeoutWindowSeconds>
					<!--- First lock error we've seen from this IP, or its previous tracking window has expired - start a fresh window. --->
					<cfset application.dbLockTracker[arguments.ipAddress] = { windowStart: nowTime, count: 1 }>
				<cfelse>
					<cfset application.dbLockTracker[arguments.ipAddress].count = application.dbLockTracker[arguments.ipAddress].count + 1>
				</cfif>

				<cfif application.dbLockTracker[arguments.ipAddress].count gte application.dbLockTimeoutThreshold>
					<cfset application.temporaryTimeouts[arguments.ipAddress] = dateAdd("n", application.dbLockTimeoutDurationMinutes, nowTime)>
					<!--- Reset the counter so we don't keep re-triggering (and re-extending the timeout) on every single request for the rest of the window - isTemporarilyTimedOut() is what actually blocks this IP from here on. --->
					<cfset structDelete(application.dbLockTracker, arguments.ipAddress)>
					<cfset justTimedOut = true>
				</cfif>
			</cflock>
		</cfif>

		<cfreturn justTimedOut>
	</cffunction>

	<cffunction name="shouldSendErrorEmail" access="public" returnType="boolean" output="false" hint="Global rate limiter for error emails, independent of the per-error dedup already in saveErrorLog (which only dedupes an identical errorUrl+errorMessage pair, so a bot causing distinct-looking errors across many different URLs would sail right through it). Allows at most application.errorEmailMaxPerWindow emails within a rolling application.errorEmailWindowSeconds window; anything beyond that is counted (see getAndClearSuppressedErrorEmailCount) but not sent - the error is still written to the ErrorLog table either way, only the email is throttled.">

		<cfset var allowed = false>
		<cfset var nowTime = now()>

		<cfset var maxPerDay = application.errorEmailMaxPerDay ?: 15>

		<cflock name="galaxieBlog.errorEmailThrottle" type="exclusive" timeout="5">
			<!--- There is also a limit for a whole day, so that a blog that has many different errors can not fill the inbox. The day counter starts again every day. --->
			<cfif not structKeyExists(application, "errorEmailDay") or application.errorEmailDay neq dateFormat(nowTime, "yyyymmdd")>
				<cfset application.errorEmailDay = dateFormat(nowTime, "yyyymmdd")>
				<cfset application.errorEmailDayCount = 0>
			</cfif>
			<cfif dateDiff("s", application.errorEmailThrottle.windowStart, nowTime) gt application.errorEmailWindowSeconds>
				<!--- The window has expired - start a new one, but keep any suppressed count that hasn't been reported yet. --->
				<cfset application.errorEmailThrottle = { windowStart: nowTime, count: 0, suppressedCount: application.errorEmailThrottle.suppressedCount }>
			</cfif>

			<cfif application.errorEmailThrottle.count lt application.errorEmailMaxPerWindow and application.errorEmailDayCount lt maxPerDay>
				<cfset application.errorEmailThrottle.count = application.errorEmailThrottle.count + 1>
				<cfset application.errorEmailDayCount = application.errorEmailDayCount + 1>
				<cfset allowed = true>
			<cfelse>
				<cfset application.errorEmailThrottle.suppressedCount = application.errorEmailThrottle.suppressedCount + 1>
			</cfif>
		</cflock>

		<cfreturn allowed>
	</cffunction>

	<cffunction name="getAndClearSuppressedErrorEmailCount" access="public" returnType="numeric" output="false" hint="Returns how many error emails have been suppressed by shouldSendErrorEmail() since the last time this was called, then resets that counter to zero. saveErrorLog calls this right before sending an allowed email, so it can mention '(N further errors were suppressed)' in the body - otherwise a burst that keeps going past the rate limit would suppress emails with no record anywhere except the individual ErrorLog rows.">

		<cfset var count = 0>

		<cflock name="galaxieBlog.errorEmailThrottle" type="exclusive" timeout="5">
			<cfset count = application.errorEmailThrottle.suppressedCount>
			<cfset application.errorEmailThrottle.suppressedCount = 0>
		</cflock>

		<cfreturn count>
	</cffunction>

	<!--- ************************** Http Referrer strings ************************** --->
	<cffunction name="getHttpReferrerId" access="public" returnType="string" output="false" hint="Gets a HTTP Referrer Id.">
		<cfargument name="httpReferrer" type="string" required="true">
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var getHttpReferrer = "">
		<cfset var httpReferrerId = "">
			
		<!--- Get the remote agent from the db. ---> 
		<cfquery name="getHttpReferrer" dbtype="hql" ormoptions="#{maxresults=1}#">		
			SELECT new Map (
				HttpReferrerId as HttpReferrerId)
			<!--- Prefix the HttpReferrer table name as it will conflict with the identical column name. --->
			FROM HttpReferrer as tblHttpReferrer
			WHERE HttpReferrer = <cfqueryparam value="#arguments.httpReferrer#">
		</cfquery>
		<!--- Return the first item in the query array --->
		<cfif arrayLen(getHttpReferrer)>
			<cfset httpReferrerId = getHttpReferrer[1]["HttpReferrerId"]>
		<cfelse>
			<cfset httpReferrerId = 0>
		</cfif>
		<cfreturn httpReferrerId>
	</cffunction>
			
	<cffunction name="saveHttpReferrer" access="public" returnType="string" output="false" hint="Saves a HttpReferrer and passes back the HttpReferrerId.">
		<cfargument name="httpReferrer" type="string" required="true">
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var BlogDbObj = "">
		<cfset var HttpReferrerObj = "">
		<!--- 0, not "" (2026-10-25, found in the 5.0 install test): the cfparam that used to follow never applied to a var that already
		existed, so a visit with no referrer got "", saveVisitorLog's cfif failed on it, and no direct visit was saved from 10-20. --->
		<cfset var httpReferrerId = 0>
			
		<!--- 2026-10-20: this saved a referrer only when it was already saved, and dropped every new one, so no referrer was ever
		recorded (the admin home's "Where they came from" showed everyone as Straight in). Now a known referrer returns its id and a new
		one is saved. Kept to the column's 500 characters. --->
		<cfset arguments.httpReferrer = left(trim(arguments.httpReferrer), 500)>
		<cfif len(arguments.httpReferrer)>
			<!--- Get the referrer. ---> 
			<cfset httpReferrerId = this.getHttpReferrerId(arguments.httpReferrer)>
			<cfif httpReferrerId eq 0>
				<!--- Load the blog entity. This is not functional at the moment to have several blogs on a site, but the logic is in the database. --->
				<cfset BlogDbObj = entityLoadByPk("Blog", 1)>

				<!--- Create a new entity, in a transaction: ORM does not flush at the end of the request (Application.cfc). --->
				<cftransaction>
					<cfset HttpReferrerObj = entityNew("HttpReferrer")>
					<cfset HttpReferrerObj.setBlogRef(BlogDbObj)>
					<cfset HttpReferrerObj.setHttpReferrer(arguments.httpReferrer)>
					<cfset HttpReferrerObj.setDate(variables.blog.blogNow())>
					<cfset EntitySave(HttpReferrerObj)>
				</cftransaction>
				<!--- Return the new id --->
				<cfset httpReferrerId = HttpReferrerObj.getHttpReferrerId()>
			</cfif>
		</cfif>
		<cfreturn httpReferrerId>
		
	</cffunction>
				
	<!---******************************************************************************************************** 
		Post Logging and Statistics
	*********************************************************************************************************--->

	<cffunction name="logSearch" access="public" returnType="void" output="false"
			hint="Logs the search.">
		<cfargument name="searchterm" type="string" required="true">
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var AnonymousUserDbObj = "">
		<cfset var BlogDbObj = "">
		<cfset var SearchQueryObj = "">
		<cfset var getAnonymousUser = "">
		<cfset var sanitizedSearchTerm = "">
			
		<!--- Visitor Logging off (Blog Options): searches aren't saved either (2026-10-28). --->
		<cfif not application.logVisitors>
			<cfreturn>
		</cfif>

		<!--- Sanitize the search term --->
		<cfset sanitizedSearchTerm = variables.blog.sanitizeString(arguments.searchTerm)>
			
		<!--- Load the blog table and get the first record (there only should be one record at this time). This will pass back an object with the value of the blogId. This is needed as the setBlogRef is a foreign key and for some odd reason ColdFusion or Hybernate must have an object passed as a reference instead of a hardcoded value. --->
		<cfset BlogDbObj = entityLoadByPK("Blog", application.BlogDbObj.getBlogId())>
			
		<!--- Get the user information if possible. This should include the users IP and the client user agent string --->
		<cfset getAnonymousUser = application.blog.visitors.getAnonymousUser(ipAddress=application.blog.getIpAddress(),httpUserAgent=CGI.Http_User_Agent)>
		<cfif arrayLen(getAnonymousUser)>
			<!--- Load the  anonymous user db object --->
			<cfset AnonymousUserDbObj = entityLoadByPK("AnonymousUser", getAnonymousUser[1]["AnonymousUserId"])>
		</cfif>

		<!--- Load the entity. --->
		<cfset SearchQueryObj = entityNew("SearchQuery")>
		<!--- Use the entity objects to set the data. --->
		<cfset SearchQueryObj.setBlogRef(BlogDbObj)>
		<cfif arrayLen(getAnonymousUser) and isDefined("AnonymousUserDbObj")>
			<cfset SearchQueryObj.setAnonymousUserRef(AnonymousUserDbObj)>
		</cfif>
		<cfset SearchQueryObj.setSearchQuery(sanitizedSearchTerm)>
		<cfset SearchQueryObj.setDate(variables.blog.blogNow())>

		<!--- Save it. --->
		<cfset EntitySave(SearchQueryObj)>

	</cffunction>

	<cffunction name="logView" access="public" returnType="void" output="false"
				hint="Handles adding a view to an entry.">
		<cfargument name="postId" type="numeric" required="true">
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var Data = "">
		<!--- Off switch (2026-10-27). --->
		<cfif variables.blog.isOff("postViews")>
			<cfreturn>
		</cfif>
			
		<cfquery name="Data" dbtype="hql">
			UPDATE Post
			SET NumViews = NumViews + 1
			WHERE PostId = <cfqueryparam value="#arguments.postId#" cfsqltype="integer" maxlength="35">
		</cfquery>

	</cffunction>
</cfcomponent>
