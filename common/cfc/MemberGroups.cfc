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
	<cfset ensureRuleTable()>
	<cfset queryExecute("DELETE FROM MemberGroupRule WHERE BlogRef = :blogId AND GroupRef = :groupId", params)>
	<cfset structDelete(request, "galaxieGroupRules")>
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
	Group rules (2026-11-19, owner, members-only step 4). A rule belongs to a group: one or more conditions on member details, all of
	which must hold ("Organization is example.com" and "Roles includes Readers"). At every sign-in (Members.cfc, after the details
	are saved) applyRules puts the member in each group one of its rules matches, as a "rule" row, and takes them out of the groups
	whose rules no longer match. Rows added by hand, bookings or purchases are never touched by rules.

	Operators: is (the whole value, any case), includes (one item of a comma list, eg. Roles or Groups), endsWith, contains.
	An email is only trusted once confirmed: a condition on Email never matches while Email confirmed isn't yes, because anyone can
	make a personal Microsoft account with any address.
********************************************************************************************************************* --->
<cffunction name="ensureRuleTable" access="private" returntype="void" output="false">
	<cfset var updater = "">
	<cfif structKeyExists(variables, "ruleTableReady")>
		<cfreturn>
	</cfif>
	<cfset ensureTables()>
	<cfset updater = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".common.cfc.DatabaseUpdater" : "common.cfc.DatabaseUpdater").init(application.rootDirectoryPath, application.blogIniPath)>
	<cfset updater.createTableIfMissing("MemberGroupRule", {
		sqlServer: "CREATE TABLE MemberGroupRule (MemberGroupRuleId INT IDENTITY(1,1) NOT NULL PRIMARY KEY, BlogRef INT NOT NULL, GroupRef INT NOT NULL, Conditions NVARCHAR(4000) NOT NULL, Created DATETIME NULL)",
		mySql: "CREATE TABLE MemberGroupRule (MemberGroupRuleId INT NOT NULL AUTO_INCREMENT PRIMARY KEY, BlogRef INT NOT NULL, GroupRef INT NOT NULL, Conditions VARCHAR(4000) NOT NULL, Created DATETIME NULL, INDEX (GroupRef)) DEFAULT CHARSET=utf8mb4",
		postgre: "CREATE TABLE MemberGroupRule (MemberGroupRuleId SERIAL PRIMARY KEY, BlogRef INT NOT NULL, GroupRef INT NOT NULL, Conditions VARCHAR(4000) NOT NULL, Created TIMESTAMP NULL)"
	})>
	<cfset variables.ruleTableReady = true>
</cffunction>

<cffunction name="ruleOperators" access="public" returntype="struct" output="false" hint="The comparisons a condition can use, in order, with their words.">
	<cfreturn [ "is": "is", "includes": "includes", "endsWith": "ends with", "contains": "contains" ]>
</cffunction>

<cffunction name="getRules" access="public" returntype="array" output="false" hint="Every rule, or one group's: [{ ruleId, groupId, conditions: [{ detail, operator, value }], text }]. Cached for the request.">
	<cfargument name="groupId" type="numeric" required="false" default="0">
	<cfset var rows = "">
	<cfset var rules = []>
	<cfset var conditions = "">
	<cfif not structKeyExists(request, "galaxieGroupRules")>
		<cfset ensureRuleTable()>
		<cfset request.galaxieGroupRules = []>
		<cfset rows = queryExecute("SELECT MemberGroupRuleId, GroupRef, Conditions FROM MemberGroupRule WHERE BlogRef = :blogId ORDER BY MemberGroupRuleId", { blogId: blogParam() })>
		<cfloop query="rows">
			<cftry>
				<cfset conditions = deserializeJSON(rows.Conditions)>
				<cfif isArray(conditions) and arrayLen(conditions)>
					<cfset arrayAppend(request.galaxieGroupRules, { ruleId: rows.MemberGroupRuleId, groupId: rows.GroupRef, conditions: conditions, text: ruleText(conditions) })>
				</cfif>
				<cfcatch type="any"></cfcatch>
			</cftry>
		</cfloop>
	</cfif>
	<cfif arguments.groupId eq 0><cfreturn request.galaxieGroupRules></cfif>
	<cfloop array="#request.galaxieGroupRules#" index="local.oneRule">
		<cfif local.oneRule.groupId eq arguments.groupId><cfset arrayAppend(rules, local.oneRule)></cfif>
	</cfloop>
	<cfreturn rules>
</cffunction>

<cffunction name="ruleText" access="public" returntype="string" output="false" hint="A rule in words: Organization is example.com and Roles includes Readers.">
	<cfargument name="conditions" type="array" required="true">
	<cfset var labels = application.members.detailLabels()>
	<cfset var operators = ruleOperators()>
	<cfset var parts = []>
	<cfset var c = "">
	<cfloop array="#arguments.conditions#" index="c">
		<cfset arrayAppend(parts, (labels[c.detail] ?: c.detail) & " " & (operators[c.operator] ?: c.operator) & " " & c.value)>
	</cfloop>
	<cfreturn arrayToList(parts, " and ")>
</cffunction>

<cffunction name="cleanConditions" access="public" returntype="array" output="false" hint="Only conditions on known details with known operators and a value; the rest are dropped.">
	<cfargument name="conditions" type="any" required="true">
	<cfset var labels = application.members.detailLabels()>
	<cfset var operators = ruleOperators()>
	<cfset var clean = []>
	<cfset var c = "">
	<cfif not isArray(arguments.conditions)><cfreturn clean></cfif>
	<cfloop array="#arguments.conditions#" index="c">
		<cfif isStruct(c) and structKeyExists(labels, c.detail ?: "") and structKeyExists(operators, c.operator ?: "") and isSimpleValue(c.value ?: "") and len(trim(c.value ?: ""))>
			<cfset arrayAppend(clean, { detail: c.detail, operator: c.operator, value: left(trim(c.value), 255) })>
		</cfif>
	</cfloop>
	<cfreturn clean>
</cffunction>

<cffunction name="saveRule" access="public" returntype="struct" output="false" hint="Adds a rule to a group, then checks every member against the rules. { success, message }">
	<cfargument name="groupId" type="numeric" required="true">
	<cfargument name="conditions" type="any" required="true">
	<cfset var clean = cleanConditions(arguments.conditions)>
	<cfset ensureRuleTable()>
	<cfif not arrayLen(clean)>
		<cfreturn { success: false, message: "Fill in at least one condition: a detail, how to compare it, and a value." }>
	</cfif>
	<cfif not queryExecute("SELECT MemberGroupId FROM MemberGroup WHERE BlogRef = :blogId AND MemberGroupId = :groupId", { blogId: blogParam(), groupId: { value: arguments.groupId, cfsqltype: "cf_sql_integer" } }).recordCount>
		<cfreturn { success: false, message: "That group isn't there any more." }>
	</cfif>
	<cfset queryExecute("INSERT INTO MemberGroupRule (BlogRef, GroupRef, Conditions, Created) VALUES (:blogId, :groupId, :conditions, :now)",
		{ blogId: blogParam(), groupId: { value: arguments.groupId, cfsqltype: "cf_sql_integer" }, conditions: { value: serializeJSON(clean), cfsqltype: "cf_sql_varchar" }, now: { value: now(), cfsqltype: "cf_sql_timestamp" } })>
	<cfset structDelete(request, "galaxieGroupRules")>
	<cfset applyRulesToAll()>
	<cfreturn { success: true, message: "" }>
</cffunction>

<cffunction name="deleteRule" access="public" returntype="boolean" output="false" hint="Deletes a rule, then checks every member again: people it alone put in the group come out.">
	<cfargument name="ruleId" type="numeric" required="true">
	<cfset ensureRuleTable()>
	<cfset queryExecute("DELETE FROM MemberGroupRule WHERE BlogRef = :blogId AND MemberGroupRuleId = :ruleId", { blogId: blogParam(), ruleId: { value: arguments.ruleId, cfsqltype: "cf_sql_integer" } })>
	<cfset structDelete(request, "galaxieGroupRules")>
	<cfset applyRulesToAll()>
	<cfreturn true>
</cffunction>

<cffunction name="rulesUse" access="public" returntype="boolean" output="false" hint="Whether any rule looks at one of these details: the sign-in asks the service for them only then (eg. GitHub organizations).">
	<cfargument name="detailList" type="string" required="true">
	<cfset var thisRule = "">
	<cfset var c = "">
	<cftry>
		<cfloop array="#getRules()#" index="thisRule">
			<cfloop array="#thisRule.conditions#" index="c">
				<cfif listFindNoCase(arguments.detailList, c.detail)><cfreturn true></cfif>
			</cfloop>
		</cfloop>
		<cfcatch type="any"></cfcatch>
	</cftry>
	<cfreturn false>
</cffunction>

<cffunction name="conditionMatches" access="public" returntype="boolean" output="false">
	<cfargument name="condition" type="struct" required="true">
	<cfargument name="details" type="struct" required="true" hint="name -> value">
	<cfset var have = trim(arguments.details[arguments.condition.detail] ?: "")>
	<cfset var want = trim(arguments.condition.value)>
	<cfset var item = "">
	<cfif not len(have)><cfreturn false></cfif>
	<!--- An email counts only once it's confirmed. --->
	<cfif arguments.condition.detail eq "email" and (arguments.details.emailConfirmed ?: "") neq "yes"><cfreturn false></cfif>
	<cfswitch expression="#arguments.condition.operator#">
		<cfcase value="is"><cfreturn compareNoCase(have, want) eq 0></cfcase>
		<cfcase value="endsWith"><cfreturn len(have) gte len(want) and compareNoCase(right(have, len(want)), want) eq 0></cfcase>
		<cfcase value="contains"><cfreturn findNoCase(want, have) gt 0></cfcase>
		<cfcase value="includes">
			<cfloop list="#have#" index="item">
				<cfif compareNoCase(trim(item), want) eq 0><cfreturn true></cfif>
			</cfloop>
			<cfreturn false>
		</cfcase>
	</cfswitch>
	<cfreturn false>
</cffunction>

<cffunction name="applyRules" access="public" returntype="void" output="false"
		hint="Puts a member in, or takes them out of, each group that has rules, from their member details now. Only rule rows change.">
	<cfargument name="memberId" type="numeric" required="true">
	<cfset var rules = getRules()>
	<cfset var details = {}>
	<cfset var d = "">
	<cfset var matched = {}>
	<cfset var groupsWithRules = {}>
	<cfset var thisRule = "">
	<cfset var c = "">
	<cfset var all = true>
	<cfset var groupId = "">
	<cfif not arrayLen(rules)>
		<!--- No rules: nobody should be in a group by a rule any more. --->
		<cfset queryExecute("DELETE FROM MemberGroupMember WHERE BlogRef = :blogId AND MemberRef = :memberId AND Source = 'rule'", { blogId: blogParam(), memberId: { value: arguments.memberId, cfsqltype: "cf_sql_integer" } })>
		<cfreturn>
	</cfif>
	<cfloop array="#application.members.getDetails(arguments.memberId)#" index="d">
		<cfset details[d.name] = d.value>
	</cfloop>
	<cfloop array="#rules#" index="thisRule">
		<cfset groupsWithRules[thisRule.groupId] = true>
		<cfset all = true>
		<cfloop array="#thisRule.conditions#" index="c">
			<cfif not conditionMatches(c, details)><cfset all = false><cfbreak></cfif>
		</cfloop>
		<cfif all and not structKeyExists(matched, thisRule.groupId)><cfset matched[thisRule.groupId] = thisRule.text></cfif>
	</cfloop>
	<cfloop collection="#groupsWithRules#" item="groupId">
		<cfif structKeyExists(matched, groupId)>
			<cfset addMember(groupId = groupId, memberId = arguments.memberId, source = "rule", sourceDetail = left(matched[groupId], 255))>
		<cfelse>
			<cfset queryExecute("DELETE FROM MemberGroupMember WHERE BlogRef = :blogId AND GroupRef = :groupId AND MemberRef = :memberId AND Source = 'rule'",
				{ blogId: blogParam(), groupId: { value: groupId, cfsqltype: "cf_sql_integer" }, memberId: { value: arguments.memberId, cfsqltype: "cf_sql_integer" } })>
		</cfif>
	</cfloop>
	<!--- A group whose rules were all deleted: its rule rows go too. --->
	<cfset queryExecute("DELETE FROM MemberGroupMember WHERE BlogRef = :blogId AND MemberRef = :memberId AND Source = 'rule'" & (structCount(groupsWithRules) ? " AND GroupRef NOT IN (" & structKeyList(groupsWithRules) & ")" : ""),
		{ blogId: blogParam(), memberId: { value: arguments.memberId, cfsqltype: "cf_sql_integer" } })>
	<cfset structDelete(request, "galaxieMemberGroupIds" & arguments.memberId)>
</cffunction>

<cffunction name="applyRulesToAll" access="public" returntype="numeric" output="false" hint="applyRules for every member, after a rule changes. Returns how many members were checked.">
	<cfset var members = application.members.getMembersForAdmin()>
	<cfset var m = "">
	<cfloop array="#members#" index="m">
		<cftry><cfset applyRules(m.memberId)><cfcatch type="any"></cfcatch></cftry>
	</cfloop>
	<cfreturn arrayLen(members)>
</cffunction>

<!--- ********************************************************************************************************************
	Bookings and event sign-ups (2026-11-19, owner, members-only step 7). A booking type or an event can give a member group, for no
	end, until it ends, or for some days after it ends ("4|always", "4|end", "4|days:30"; BookingType.MemberGroupAccess and the event's
	memberGroupAccess setting). syncBookingGroups works out, for one email address, every group that person's bookings and sign-ups
	give now, and makes their "booking" rows match: added, updated (the latest end wins) or taken out. Called whenever a booking or
	sign-up is made, paid, approved, cancelled or moved, at every sign-in, and when a booking type's or event's group changes.

	Nobody gets an account for it (the owner's rule, 2026-10-17: invite, don't create accounts behind people's backs): the
	booking and sign-up emails already invite them, and the first time they sign in, the sync gives them the group.
********************************************************************************************************************* --->
<cffunction name="parseGroupAccess" access="public" returntype="struct" output="false" hint="{ groupId, until (always, end or days:N) } from 4|end. groupId 0 when there's none.">
	<cfargument name="value" type="string" required="true">
	<cfset var groupId = val(listFirst(arguments.value & "|", "|"))>
	<cfset var until = listLen(arguments.value, "|") gt 1 ? listGetAt(arguments.value, 2, "|") : "always">
	<cfif not reFind("^(always|end|days:[0-9]{1,4})$", until)><cfset until = "always"></cfif>
	<cfreturn { groupId: groupId, until: until }>
</cffunction>

<cffunction name="groupAccessValue" access="public" returntype="string" output="false" hint="The stored value for a group and how long: 4|end. Empty for no group, or a group that isn't there.">
	<cfargument name="groupId" type="any" required="true">
	<cfargument name="until" type="string" required="false" default="always">
	<cfset var thisGroup = "">
	<cfif not isNumeric(arguments.groupId) or val(arguments.groupId) lte 0><cfreturn ""></cfif>
	<cfloop array="#getGroups()#" index="thisGroup">
		<cfif thisGroup.groupId eq val(arguments.groupId)>
			<cfreturn val(arguments.groupId) & "|" & parseGroupAccess("0|" & arguments.until).until>
		</cfif>
	</cfloop>
	<cfreturn "">
</cffunction>

<cffunction name="accessUntil" access="private" returntype="any" output="false" hint="When access from something that ends at endLocal (yyyy-mm-dd HH:mm) runs out: a date, or empty for no end.">
	<cfargument name="until" type="string" required="true">
	<cfargument name="endLocal" type="string" required="true">
	<cfset var ends = "">
	<cfif arguments.until eq "always"><cfreturn ""></cfif>
	<cftry>
		<cfset ends = parseDateTime(left(trim(arguments.endLocal), 10) & " " & (len(trim(arguments.endLocal)) gt 10 ? mid(trim(arguments.endLocal), 12, 5) : "23:59"))>
		<cfcatch type="any"><cfreturn ""></cfcatch>
	</cftry>
	<cfif arguments.until eq "end"><cfreturn ends></cfif>
	<cfreturn dateAdd("d", val(listLast(arguments.until, ":")), ends)>
</cffunction>

<cffunction name="syncBookingGroups" access="public" returntype="void" output="false"
		hint="Makes one person's 'booking' and 'purchase' group rows match what their bookings, event sign-ups and shop orders give now (see above). Nothing happens when the email isn't a member's.">
	<cfargument name="email" type="string" required="true">
	<cfset var address = lCase(trim(arguments.email))>
	<cfset var member = "">
	<cfset var want = {}>
	<cfset var rows = "">
	<cfset var access = "">
	<cfset var until = "">
	<cfset var groupId = "">
	<cfset var have = "">
	<cfif not isValid("email", address)><cfreturn></cfif>
	<cftry>
		<cfset ensureTables()>
		<cfset member = queryExecute("SELECT MemberId FROM BlogMember WHERE BlogRef = :blogId AND LOWER(Email) = :email", { blogId: blogParam(), email: { value: address, cfsqltype: "cf_sql_varchar" } })>
		<cfif not member.recordCount><cfreturn></cfif>
		<cfset member = member.MemberId>

		<!--- Bookings that count: confirmed, and the ones that have happened (completed, no-show). Not held, pending, expired or cancelled. --->
		<cftry>
			<cfset rows = queryExecute("SELECT b.EndLocal, bt.Name, bt.MemberGroupAccess FROM Booking b JOIN BookingType bt ON bt.BookingTypeId = b.BookingTypeRef
				WHERE b.BlogRef = :blogId AND LOWER(b.Email) = :email AND b.Status IN ('confirmed', 'completed', 'noShow') AND bt.MemberGroupAccess IS NOT NULL AND bt.MemberGroupAccess <> ''",
				{ blogId: blogParam(), email: { value: address, cfsqltype: "cf_sql_varchar" } })>
			<cfloop query="rows">
				<cfset access = parseGroupAccess(rows.MemberGroupAccess)>
				<cfif access.groupId><cfset noteWant(want, access.groupId, accessUntil(access.until, rows.EndLocal ?: ""), "booked: " & rows.Name)></cfif>
			</cfloop>
			<cfcatch type="database"><!--- No booking tables yet, or the column isn't there yet. ---></cfcatch>
		</cftry>

		<!--- Event sign-ups that count: confirmed. --->
		<cftry>
			<cfset rows = queryExecute("SELECT e.PostRef, e.StartLocal, e.EndLocal, p.Title FROM WebFormSubmission s JOIN BlogEvent e ON e.EventId = s.EventRef JOIN Post p ON p.PostId = e.PostRef
				WHERE s.EventRef > 0 AND LOWER(s.Email) = :email AND s.Status = 'confirmed' AND e.BlogRef = :blogId",
				{ blogId: blogParam(), email: { value: address, cfsqltype: "cf_sql_varchar" } })>
			<cfloop query="rows">
				<cfif structKeyExists(application, "events")>
					<cfset access = parseGroupAccess(application.events.getSetting(rows.PostRef, "memberGroupAccess"))>
					<cfif access.groupId><cfset noteWant(want, access.groupId, accessUntil(access.until, len(rows.EndLocal ?: "") ? rows.EndLocal : (rows.StartLocal ?: "")), "signed up: " & rows.Title)></cfif>
				</cfif>
			</cfloop>
			<cfcatch type="database"></cfcatch>
		</cftry>

		<!--- Purchases (step 8) that count: paid, shipped, and partly refunded (often only the shipping). Not pending, cancelled,
		expired or refunded. Their own "purchase" rows, so a refund never touches what a booking gives. The time runs from the purchase. --->
		<cfset local.wantPurchase = {}>
		<cftry>
			<cfset rows = queryExecute("SELECT o.PaidAt, o.Created, p.Name, p.MemberGroupAccess FROM ShopOrder o JOIN ShopOrderItem i ON i.ShopOrderRef = o.ShopOrderId JOIN Product p ON p.ProductId = i.ProductRef
				WHERE o.BlogRef = :blogId AND LOWER(o.Email) = :email AND o.Status IN ('paid', 'shipped', 'partlyRefunded') AND p.MemberGroupAccess IS NOT NULL AND p.MemberGroupAccess <> ''",
				{ blogId: blogParam(), email: { value: address, cfsqltype: "cf_sql_varchar" } })>
			<cfloop query="rows">
				<cfset access = parseGroupAccess(rows.MemberGroupAccess)>
				<cfif access.groupId>
					<cfset local.bought = isDate(rows.PaidAt) ? rows.PaidAt : (isDate(rows.Created) ? rows.Created : now())>
					<cfset noteWant(local.wantPurchase, access.groupId, left(access.until, 5) eq "days:" ? dateAdd("d", val(listLast(access.until, ":")), local.bought) : "", "bought: " & rows.Name)>
				</cfif>
			</cfloop>
			<cfcatch type="database"><!--- No shop tables yet, or the column isn't there yet. ---></cfcatch>
		</cftry>
		<cfloop collection="#local.wantPurchase#" item="groupId">
			<cfset addMember(groupId = groupId, memberId = member, source = "purchase", sourceDetail = left(local.wantPurchase[groupId].detail, 255), until = local.wantPurchase[groupId].until)>
		</cfloop>
		<cfset have = queryExecute("SELECT MemberGroupMemberId, GroupRef FROM MemberGroupMember WHERE BlogRef = :blogId AND MemberRef = :memberId AND Source = 'purchase'",
			{ blogId: blogParam(), memberId: { value: member, cfsqltype: "cf_sql_integer" } })>
		<cfloop query="have">
			<cfif not structKeyExists(local.wantPurchase, have.GroupRef)><cfset removeMembership(have.MemberGroupMemberId)></cfif>
		</cfloop>

		<!--- Make the booking rows match. --->
		<cfloop collection="#want#" item="groupId">
			<cfset addMember(groupId = groupId, memberId = member, source = "booking", sourceDetail = left(want[groupId].detail, 255), until = want[groupId].until)>
		</cfloop>
		<cfset have = queryExecute("SELECT MemberGroupMemberId, GroupRef FROM MemberGroupMember WHERE BlogRef = :blogId AND MemberRef = :memberId AND Source = 'booking'",
			{ blogId: blogParam(), memberId: { value: member, cfsqltype: "cf_sql_integer" } })>
		<cfloop query="have">
			<cfif not structKeyExists(want, have.GroupRef)><cfset removeMembership(have.MemberGroupMemberId)></cfif>
		</cfloop>
		<cfset structDelete(request, "galaxieMemberGroupIds" & member)>
		<cfcatch type="any"><cflog file="galaxieMembers" type="warning" text="Groups from bookings weren't updated: #cfcatch.message#"></cfcatch>
	</cftry>
</cffunction>

<cffunction name="noteWant" access="private" returntype="void" output="false" hint="Keeps the longest access per group: no end beats any date, a later date beats an earlier one.">
	<cfargument name="want" type="struct" required="true">
	<cfargument name="groupId" type="numeric" required="true">
	<cfargument name="until" type="any" required="true">
	<cfargument name="detail" type="string" required="true">
	<cfset var current = "">
	<cfif not structKeyExists(arguments.want, arguments.groupId)>
		<cfset arguments.want[arguments.groupId] = { until: arguments.until, detail: arguments.detail }>
		<cfreturn>
	</cfif>
	<cfset current = arguments.want[arguments.groupId]>
	<cfif not isDate(current.until)><cfreturn></cfif>
	<cfif not isDate(arguments.until) or dateCompare(arguments.until, current.until) gt 0>
		<cfset arguments.want[arguments.groupId] = { until: arguments.until, detail: arguments.detail }>
	</cfif>
</cffunction>

<cffunction name="syncEmails" access="public" returntype="void" output="false" hint="syncBookingGroups for each address in a query column or array, once each.">
	<cfargument name="emails" type="array" required="true">
	<cfset var seen = {}>
	<cfset var e = "">
	<cfloop array="#arguments.emails#" index="e">
		<cfif isSimpleValue(e) and len(trim(e)) and not structKeyExists(seen, lCase(trim(e)))>
			<cfset seen[lCase(trim(e))] = true>
			<cfset syncBookingGroups(e)>
		</cfif>
	</cfloop>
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
