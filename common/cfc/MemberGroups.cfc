<cfcomponent displayName="MemberGroups" output="false" hint="Member groups (2026-11-19, owner, members-only step 3): who may read a post or page limited to groups.">
<!---
	A page is always limited to Galaxie groups, never straight to a Microsoft or Google group, so a group can mix people who got in
	different ways and a page's setting never changes when the source does.

	- MemberGroup: the groups (name, description).
	- MemberGroupMember: who is in them. Each row says how the person got in (Source: hand, rule, booking, purchase, subscription)
	  and, when it runs out, until when (Until). A member is in a group while any of their rows is current. Step 3 adds people by
	  hand only; rules (step 4), bookings and purchases (steps 7 and 8) add rows of their own kind.
	- A post or page limited to groups has Post.ReadAccess = "groups:,1,4," (the ids between commas, so a search can match one
	  with LIKE '%,4,%'). Members.cfc canReadPost reads it.

	Both tables are made the first time they're needed (DatabaseUpdater createTableIfMissing). Blocked members lose access at once
	because Members.cfc getCurrentMember signs them out; their rows stay, so unblocking gives it back.
--->

<cffunction name="init" access="public" returntype="any" output="false">
	<cfreturn this>
</cffunction>

<cffunction name="ensureTables" access="private" returntype="void" output="false">
	<cfset var updater = "">
	<cfif structKeyExists(variables, "tablesReady")>
		<cfreturn>
	</cfif>
	<cfset updater = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".common.cfc.DatabaseUpdater" : "common.cfc.DatabaseUpdater").init(application.rootDirectoryPath, application.blogIniPath)>
	<cfif not len(application.databaseType ?: "")>
		<cfset application.databaseType = getProfileString(application.blogIniPath, "default", "databaseType")>
	</cfif>
	<cfset updater.createTableIfMissing("MemberGroup", {
		sqlServer: "CREATE TABLE MemberGroup (MemberGroupId INT IDENTITY(1,1) NOT NULL PRIMARY KEY, BlogRef INT NOT NULL, Name NVARCHAR(100) NOT NULL, Description NVARCHAR(500) NULL, Created DATETIME NULL)",
		mySql: "CREATE TABLE MemberGroup (MemberGroupId INT NOT NULL AUTO_INCREMENT PRIMARY KEY, BlogRef INT NOT NULL, Name VARCHAR(100) NOT NULL, Description VARCHAR(500) NULL, Created DATETIME NULL) DEFAULT CHARSET=utf8mb4",
		postgre: "CREATE TABLE MemberGroup (MemberGroupId SERIAL PRIMARY KEY, BlogRef INT NOT NULL, Name VARCHAR(100) NOT NULL, Description VARCHAR(500) NULL, Created TIMESTAMP NULL)"
	})>
	<cfset updater.createTableIfMissing("MemberGroupMember", {
		sqlServer: "CREATE TABLE MemberGroupMember (MemberGroupMemberId INT IDENTITY(1,1) NOT NULL PRIMARY KEY, BlogRef INT NOT NULL, GroupRef INT NOT NULL, MemberRef INT NOT NULL, Source NVARCHAR(30) NOT NULL, SourceDetail NVARCHAR(255) NULL, Until DATETIME NULL, Created DATETIME NULL)",
		mySql: "CREATE TABLE MemberGroupMember (MemberGroupMemberId INT NOT NULL AUTO_INCREMENT PRIMARY KEY, BlogRef INT NOT NULL, GroupRef INT NOT NULL, MemberRef INT NOT NULL, Source VARCHAR(30) NOT NULL, SourceDetail VARCHAR(255) NULL, Until DATETIME NULL, Created DATETIME NULL, INDEX (GroupRef), INDEX (MemberRef)) DEFAULT CHARSET=utf8mb4",
		postgre: "CREATE TABLE MemberGroupMember (MemberGroupMemberId SERIAL PRIMARY KEY, BlogRef INT NOT NULL, GroupRef INT NOT NULL, MemberRef INT NOT NULL, Source VARCHAR(30) NOT NULL, SourceDetail VARCHAR(255) NULL, Until TIMESTAMP NULL, Created TIMESTAMP NULL)"
	})>
	<cfset variables.tablesReady = true>
</cffunction>

<cffunction name="blogParam" access="private" returntype="struct" output="false">
	<cfreturn { value: application.BlogDbObj.getBlogId(), cfsqltype: "cf_sql_integer" }>
</cffunction>

<!--- ********************************************************************************************************************
	Groups
********************************************************************************************************************* --->
<cffunction name="getGroups" access="public" returntype="array" output="false" hint="Every group, by name: [{ groupId, name, description, members }] (members = how many are in it now).">
	<cfset var rows = "">
	<cfset var groups = []>
	<cfset ensureTables()>
	<cfset rows = queryExecute("SELECT g.MemberGroupId, g.Name, g.Description,
			(SELECT COUNT(DISTINCT m.MemberRef) FROM MemberGroupMember m WHERE m.GroupRef = g.MemberGroupId AND m.BlogRef = g.BlogRef AND (m.Until IS NULL OR m.Until > :now)) AS Members
		FROM MemberGroup g WHERE g.BlogRef = :blogId ORDER BY g.Name",
		{ blogId: blogParam(), now: { value: now(), cfsqltype: "cf_sql_timestamp" } })>
	<cfloop query="rows">
		<cfset arrayAppend(groups, { groupId: rows.MemberGroupId, name: rows.Name, description: rows.Description ?: "", members: val(rows.Members) })>
	</cfloop>
	<cfreturn groups>
</cffunction>

<cffunction name="getGroupNames" access="public" returntype="string" output="false" hint="The names of these groups, joined with commas, in name order. Ids that aren't groups are left out.">
	<cfargument name="groupIdList" type="string" required="true">
	<cfset var names = []>
	<cfset var thisGroup = "">
	<cfloop array="#getGroups()#" index="thisGroup">
		<cfif listFind(arguments.groupIdList, thisGroup.groupId)><cfset arrayAppend(names, thisGroup.name)></cfif>
	</cfloop>
	<cfreturn arrayToList(names, ", ")>
</cffunction>

<cffunction name="saveGroup" access="public" returntype="struct" output="false" hint="Adds a group (groupId 0) or renames one. { success, groupId, message }">
	<cfargument name="groupId" type="numeric" required="true">
	<cfargument name="name" type="string" required="true">
	<cfargument name="description" type="string" required="false" default="">
	<cfset var result = { success: false, groupId: arguments.groupId, message: "" }>
	<cfset var groupName = left(trim(reReplace(arguments.name, "[[:cntrl:]]", " ", "all")), 100)>
	<cfset var params = "">
	<cfset var same = "">
	<cfset var added = "">
	<cfset ensureTables()>
	<cfif not len(groupName)>
		<cfset result.message = "Give the group a name.">
		<cfreturn result>
	</cfif>
	<cfset params = { blogId: blogParam(), name: { value: groupName, cfsqltype: "cf_sql_varchar" }, description: { value: left(trim(arguments.description), 500), cfsqltype: "cf_sql_varchar" },
		groupId: { value: arguments.groupId, cfsqltype: "cf_sql_integer" }, now: { value: now(), cfsqltype: "cf_sql_timestamp" } }>
	<cfset same = queryExecute("SELECT MemberGroupId FROM MemberGroup WHERE BlogRef = :blogId AND LOWER(Name) = LOWER(:name) AND MemberGroupId <> :groupId", params)>
	<cfif same.recordCount>
		<cfset result.message = "There's already a group called " & groupName & ".">
		<cfreturn result>
	</cfif>
	<cfif arguments.groupId gt 0>
		<cfset queryExecute("UPDATE MemberGroup SET Name = :name, Description = :description WHERE BlogRef = :blogId AND MemberGroupId = :groupId", params)>
	<cfelse>
		<cfset queryExecute("INSERT INTO MemberGroup (BlogRef, Name, Description, Created) VALUES (:blogId, :name, :description, :now)", params, { result: "added" })>
		<cfset result.groupId = val(added.generatedKey ?: (added.GENERATED_KEY ?: (added.IDENTITYCOL ?: 0)))>
		<cfif not result.groupId>
			<cfset result.groupId = queryExecute("SELECT MAX(MemberGroupId) AS Id FROM MemberGroup WHERE BlogRef = :blogId AND Name = :name", params).Id>
		</cfif>
	</cfif>
	<cfset result.success = true>
	<cfreturn result>
</cffunction>

<cffunction name="deleteGroup" access="public" returntype="struct" output="false"
		hint="Deletes a group and who was in it. A post or page still limited to it stays closed to everyone but admins (canReadPost finds no one in it), and is listed in the result so the owner can open it up.">
	<cfargument name="groupId" type="numeric" required="true">
	<cfset var params = { blogId: blogParam(), groupId: { value: arguments.groupId, cfsqltype: "cf_sql_integer" } }>
	<cfset ensureTables()>
	<cfset queryExecute("DELETE FROM MemberGroupMember WHERE BlogRef = :blogId AND GroupRef = :groupId", params)>
	<cfset queryExecute("DELETE FROM MemberGroup WHERE BlogRef = :blogId AND MemberGroupId = :groupId", params)>
	<cfreturn { success: true, posts: getPostsForGroup(arguments.groupId) }>
</cffunction>

<cffunction name="getPostsForGroup" access="public" returntype="array" output="false" hint="The posts and pages limited to this group: [{ postId, title }].">
	<cfargument name="groupId" type="numeric" required="true">
	<cfset var rows = ormExecuteQuery("SELECT PostId, Title FROM Post WHERE ReadAccess LIKE :pattern ORDER BY Title", { pattern: "groups:%," & int(arguments.groupId) & ",%" })>
	<cfset var posts = []>
	<cfset var row = "">
	<cfloop array="#rows#" index="row">
		<cfset arrayAppend(posts, { postId: row[1], title: row[2] })>
	</cfloop>
	<cfreturn posts>
</cffunction>

<!--- ********************************************************************************************************************
	Who is in a group
********************************************************************************************************************* --->
<cffunction name="getGroupMembers" access="public" returntype="array" output="false"
		hint="Who is in a group, current and run out, newest first: [{ rowId, memberId, name, email, status, source, sourceDetail, until, current, added }].">
	<cfargument name="groupId" type="numeric" required="true">
	<cfset var rows = "">
	<cfset var people = []>
	<cfset ensureTables()>
	<cfset rows = queryExecute("SELECT gm.MemberGroupMemberId, gm.MemberRef, gm.Source, gm.SourceDetail, gm.Until, gm.Created, bm.Name, bm.Email, bm.Status
		FROM MemberGroupMember gm JOIN BlogMember bm ON bm.MemberId = gm.MemberRef
		WHERE gm.BlogRef = :blogId AND gm.GroupRef = :groupId ORDER BY gm.Created DESC",
		{ blogId: blogParam(), groupId: { value: arguments.groupId, cfsqltype: "cf_sql_integer" } })>
	<cfloop query="rows">
		<cfset arrayAppend(people, { rowId: rows.MemberGroupMemberId, memberId: rows.MemberRef, name: rows.Name ?: "", email: rows.Email ?: "", status: rows.Status ?: "active",
			source: rows.Source, sourceDetail: rows.SourceDetail ?: "", until: rows.Until, current: not isDate(rows.Until) or dateCompare(rows.Until, now()) gt 0, added: rows.Created })>
	</cfloop>
	<cfreturn people>
</cffunction>

<cffunction name="getMemberGroups" access="public" returntype="array" output="false"
		hint="A member's group memberships, current and run out: [{ rowId, groupId, groupName, source, sourceDetail, until, current }].">
	<cfargument name="memberId" type="numeric" required="true">
	<cfset var rows = "">
	<cfset var memberships = []>
	<cfset ensureTables()>
	<cfset rows = queryExecute("SELECT gm.MemberGroupMemberId, gm.GroupRef, g.Name, gm.Source, gm.SourceDetail, gm.Until
		FROM MemberGroupMember gm JOIN MemberGroup g ON g.MemberGroupId = gm.GroupRef
		WHERE gm.BlogRef = :blogId AND gm.MemberRef = :memberId ORDER BY g.Name",
		{ blogId: blogParam(), memberId: { value: arguments.memberId, cfsqltype: "cf_sql_integer" } })>
	<cfloop query="rows">
		<cfset arrayAppend(memberships, { rowId: rows.MemberGroupMemberId, groupId: rows.GroupRef, groupName: rows.Name, source: rows.Source, sourceDetail: rows.SourceDetail ?: "",
			until: rows.Until, current: not isDate(rows.Until) or dateCompare(rows.Until, now()) gt 0 })>
	</cfloop>
	<cfreturn memberships>
</cffunction>

<cffunction name="getCurrentGroupIds" access="public" returntype="string" output="false" hint="The groups a member is in now, as a list of ids. Cached for the request.">
	<cfargument name="memberId" type="numeric" required="true">
	<cfset var key = "galaxieMemberGroupIds" & arguments.memberId>
	<cfset var rows = "">
	<cfif structKeyExists(request, key)><cfreturn request[key]></cfif>
	<cfset ensureTables()>
	<cfset rows = queryExecute("SELECT DISTINCT GroupRef FROM MemberGroupMember WHERE BlogRef = :blogId AND MemberRef = :memberId AND (Until IS NULL OR Until > :now)",
		{ blogId: blogParam(), memberId: { value: arguments.memberId, cfsqltype: "cf_sql_integer" }, now: { value: now(), cfsqltype: "cf_sql_timestamp" } })>
	<cfset request[key] = valueList(rows.GroupRef)>
	<cfreturn request[key]>
</cffunction>

<cffunction name="addMember" access="public" returntype="struct" output="false"
		hint="Puts a member in a group. One row per group, member and source: adding again by the same way in updates its detail and until. { success, message }">
	<cfargument name="groupId" type="numeric" required="true">
	<cfargument name="memberId" type="numeric" required="true">
	<cfargument name="source" type="string" required="false" default="hand" hint="hand, rule, booking, purchase or subscription.">
	<cfargument name="sourceDetail" type="string" required="false" default="" hint="Eg. 'added by Gregory', 'booked: Lucee Workshop'.">
	<cfargument name="until" type="any" required="false" default="" hint="When it runs out, or empty for no end.">
	<cfset var params = "">
	<cfset var exists = "">
	<cfset ensureTables()>
	<cfif not listFindNoCase("hand,rule,booking,purchase,subscription", arguments.source)>
		<cfreturn { success: false, message: "That isn't a way into a group." }>
	</cfif>
	<cfif not queryExecute("SELECT MemberGroupId FROM MemberGroup WHERE BlogRef = :blogId AND MemberGroupId = :groupId", { blogId: blogParam(), groupId: { value: arguments.groupId, cfsqltype: "cf_sql_integer" } }).recordCount>
		<cfreturn { success: false, message: "That group isn't there any more." }>
	</cfif>
	<cfif not queryExecute("SELECT MemberId FROM BlogMember WHERE BlogRef = :blogId AND MemberId = :memberId", { blogId: blogParam(), memberId: { value: arguments.memberId, cfsqltype: "cf_sql_integer" } }).recordCount>
		<cfreturn { success: false, message: "That member isn't there any more." }>
	</cfif>
	<cfset params = { blogId: blogParam(), groupId: { value: arguments.groupId, cfsqltype: "cf_sql_integer" }, memberId: { value: arguments.memberId, cfsqltype: "cf_sql_integer" },
		source: { value: lCase(arguments.source), cfsqltype: "cf_sql_varchar" }, detail: { value: left(trim(arguments.sourceDetail), 255), cfsqltype: "cf_sql_varchar" },
		until: { value: isDate(arguments.until) ? arguments.until : "", cfsqltype: "cf_sql_timestamp", null: not isDate(arguments.until) },
		now: { value: now(), cfsqltype: "cf_sql_timestamp" } }>
	<cfset exists = queryExecute("SELECT MemberGroupMemberId FROM MemberGroupMember WHERE BlogRef = :blogId AND GroupRef = :groupId AND MemberRef = :memberId AND Source = :source", params)>
	<cfif exists.recordCount>
		<cfset queryExecute("UPDATE MemberGroupMember SET SourceDetail = :detail, Until = :until WHERE BlogRef = :blogId AND GroupRef = :groupId AND MemberRef = :memberId AND Source = :source", params)>
	<cfelse>
		<cfset queryExecute("INSERT INTO MemberGroupMember (BlogRef, GroupRef, MemberRef, Source, SourceDetail, Until, Created) VALUES (:blogId, :groupId, :memberId, :source, :detail, :until, :now)", params)>
	</cfif>
	<cfset structDelete(request, "galaxieMemberGroupIds" & arguments.memberId)>
	<cfreturn { success: true, message: "" }>
</cffunction>

<cffunction name="removeMembership" access="public" returntype="boolean" output="false" hint="Takes out one way someone is in a group (a row). Other ways in stay.">
	<cfargument name="rowId" type="numeric" required="true">
	<cfset ensureTables()>
	<cfset queryExecute("DELETE FROM MemberGroupMember WHERE BlogRef = :blogId AND MemberGroupMemberId = :rowId", { blogId: blogParam(), rowId: { value: arguments.rowId, cfsqltype: "cf_sql_integer" } })>
	<cfreturn true>
</cffunction>

<cffunction name="removeMemberEverywhere" access="public" returntype="void" output="false" hint="When a member's account is deleted: out of every group.">
	<cfargument name="memberId" type="numeric" required="true">
	<cftry>
		<cfset queryExecute("DELETE FROM MemberGroupMember WHERE BlogRef = :blogId AND MemberRef = :memberId", { blogId: blogParam(), memberId: { value: arguments.memberId, cfsqltype: "cf_sql_integer" } })>
		<cfcatch type="database"></cfcatch>
	</cftry>
</cffunction>

<cffunction name="getMemberEmailsInGroups" access="public" returntype="struct" output="false"
		hint="The email addresses of active members who are in any of these groups now, lowercase, as struct keys: who gets a group-only post by email.">
	<cfargument name="groupIdList" type="string" required="true">
	<cfset var ids = listToArray(reReplace(arguments.groupIdList, "[^0-9,]", "", "all"))>
	<cfset var rows = "">
	<cfset var emails = {}>
	<cfset ensureTables()>
	<cfif not arrayLen(ids)><cfreturn emails></cfif>
	<cfset rows = queryExecute("SELECT DISTINCT bm.Email FROM MemberGroupMember gm JOIN BlogMember bm ON bm.MemberId = gm.MemberRef
		WHERE gm.BlogRef = :blogId AND gm.GroupRef IN (:ids) AND (gm.Until IS NULL OR gm.Until > :now) AND bm.Status = 'active'",
		{ blogId: blogParam(), ids: { value: arrayToList(ids), cfsqltype: "cf_sql_integer", list: true }, now: { value: now(), cfsqltype: "cf_sql_timestamp" } })>
	<cfloop query="rows">
		<cfif len(trim(rows.Email ?: ""))><cfset emails[lCase(trim(rows.Email))] = true></cfif>
	</cfloop>
	<cfreturn emails>
</cffunction>

<!--- ********************************************************************************************************************
	ReadAccess values
********************************************************************************************************************* --->
<cffunction name="groupIdsFromAccess" access="public" returntype="string" output="false" hint="The group ids in a ReadAccess of groups:,1,4, as a list (1,4). Empty for anything else.">
	<cfargument name="readAccess" type="string" required="true">
	<cfif left(trim(arguments.readAccess), 7) neq "groups:"><cfreturn ""></cfif>
	<cfreturn arrayToList(listToArray(reReplace(mid(trim(arguments.readAccess), 8, 300), "[^0-9,]", "", "all")))>
</cffunction>

<cffunction name="accessForGroups" access="public" returntype="string" output="false" hint="The ReadAccess for these groups: groups:,1,4, with only ids that are groups. Empty when none are.">
	<cfargument name="groupIdList" type="string" required="true">
	<cfset var valid = []>
	<cfset var thisGroup = "">
	<cfloop array="#getGroups()#" index="thisGroup">
		<cfif listFind(reReplace(arguments.groupIdList, "[^0-9,]", "", "all"), thisGroup.groupId)><cfset arrayAppend(valid, thisGroup.groupId)></cfif>
	</cfloop>
	<cfreturn arrayLen(valid) ? "groups:," & arrayToList(valid) & "," : "">
</cffunction>

</cfcomponent>
