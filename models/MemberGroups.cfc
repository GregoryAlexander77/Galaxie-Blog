component displayName="MemberGroups" output="false" hint="Member groups (2026-11-19, owner, members-only step 3): who may read a post or page limited to groups." {
/*
	2026-11-21: converted from tags to script (no change in what it does).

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
*/

public any function init() output="false" {
	return this;
}

private void function ensureTables() output="false" {
	var updater = "";
	if (structKeyExists(variables, "tablesReady")) {
		return;
	}
	updater = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".models.DatabaseUpdater" : "models.DatabaseUpdater").init(application.rootDirectoryPath, application.blogIniPath);
	if (not len(application.databaseType ?: "")) {
		application.databaseType = getProfileString(application.blogIniPath, "default", "databaseType");
	}
	updater.createTableIfMissing("MemberGroup", {
		sqlServer: "CREATE TABLE MemberGroup (MemberGroupId INT IDENTITY(1,1) NOT NULL PRIMARY KEY, BlogRef INT NOT NULL, Name NVARCHAR(100) NOT NULL, Description NVARCHAR(500) NULL, Created DATETIME NULL)",
		mySql: "CREATE TABLE MemberGroup (MemberGroupId INT NOT NULL AUTO_INCREMENT PRIMARY KEY, BlogRef INT NOT NULL, Name VARCHAR(100) NOT NULL, Description VARCHAR(500) NULL, Created DATETIME NULL) DEFAULT CHARSET=utf8mb4",
		postgre: "CREATE TABLE MemberGroup (MemberGroupId SERIAL PRIMARY KEY, BlogRef INT NOT NULL, Name VARCHAR(100) NOT NULL, Description VARCHAR(500) NULL, Created TIMESTAMP NULL)"
	});
	updater.createTableIfMissing("MemberGroupMember", {
		sqlServer: "CREATE TABLE MemberGroupMember (MemberGroupMemberId INT IDENTITY(1,1) NOT NULL PRIMARY KEY, BlogRef INT NOT NULL, GroupRef INT NOT NULL, MemberRef INT NOT NULL, Source NVARCHAR(30) NOT NULL, SourceDetail NVARCHAR(255) NULL, Until DATETIME NULL, Created DATETIME NULL)",
		mySql: "CREATE TABLE MemberGroupMember (MemberGroupMemberId INT NOT NULL AUTO_INCREMENT PRIMARY KEY, BlogRef INT NOT NULL, GroupRef INT NOT NULL, MemberRef INT NOT NULL, Source VARCHAR(30) NOT NULL, SourceDetail VARCHAR(255) NULL, Until DATETIME NULL, Created DATETIME NULL, INDEX (GroupRef), INDEX (MemberRef)) DEFAULT CHARSET=utf8mb4",
		postgre: "CREATE TABLE MemberGroupMember (MemberGroupMemberId SERIAL PRIMARY KEY, BlogRef INT NOT NULL, GroupRef INT NOT NULL, MemberRef INT NOT NULL, Source VARCHAR(30) NOT NULL, SourceDetail VARCHAR(255) NULL, Until TIMESTAMP NULL, Created TIMESTAMP NULL)"
	});
	variables.tablesReady = true;
}

private struct function blogParam() output="false" {
	return { value: application.BlogDbObj.getBlogId(), cfsqltype: "cf_sql_integer" };
}

/* ********************************************************************************************************************
	Groups
********************************************************************************************************************* */
public array function getGroups() output="false" hint="Every group, by name: [{ groupId, name, description, members }] (members = how many are in it now)." {
	var rows = "";
	var groups = [];
	ensureTables();
	rows = queryExecute("SELECT g.MemberGroupId, g.Name, g.Description,
			(SELECT COUNT(DISTINCT m.MemberRef) FROM MemberGroupMember m WHERE m.GroupRef = g.MemberGroupId AND m.BlogRef = g.BlogRef AND (m.Until IS NULL OR m.Until > :now)) AS Members
		FROM MemberGroup g WHERE g.BlogRef = :blogId ORDER BY g.Name",
		{ blogId: blogParam(), now: { value: now(), cfsqltype: "cf_sql_timestamp" } });
	cfloop(query="rows") {
		arrayAppend(groups, { groupId: rows.MemberGroupId, name: rows.Name, description: rows.Description ?: "", members: val(rows.Members) });
	}
	return groups;
}

public string function getGroupNames(
	required string groupIdList
) output="false" hint="The names of these groups, joined with commas, in name order. Ids that aren't groups are left out." {
	var names = [];
	var thisGroup = "";
	for (thisGroup in getGroups()) {
		if (listFind(arguments.groupIdList, thisGroup.groupId)) { arrayAppend(names, thisGroup.name); }
	}
	return arrayToList(names, ", ");
}

public struct function saveGroup(
	required numeric groupId,
	required string name,
	string description=""
) output="false" hint="Adds a group (groupId 0) or renames one. { success, groupId, message }" {
	var result = { success: false, groupId: arguments.groupId, message: "" };
	var groupName = left(trim(reReplace(arguments.name, "[[:cntrl:]]", " ", "all")), 100);
	var params = "";
	var same = "";
	var added = "";
	ensureTables();
	if (not len(groupName)) {
		result.message = "Give the group a name.";
		return result;
	}
	params = { blogId: blogParam(), name: { value: groupName, cfsqltype: "cf_sql_varchar" }, description: { value: left(trim(arguments.description), 500), cfsqltype: "cf_sql_varchar" },
		groupId: { value: arguments.groupId, cfsqltype: "cf_sql_integer" }, now: { value: now(), cfsqltype: "cf_sql_timestamp" } };
	same = queryExecute("SELECT MemberGroupId FROM MemberGroup WHERE BlogRef = :blogId AND LOWER(Name) = LOWER(:name) AND MemberGroupId <> :groupId", params);
	if (same.recordCount) {
		result.message = "There's already a group called " & groupName & ".";
		return result;
	}
	if (arguments.groupId gt 0) {
		queryExecute("UPDATE MemberGroup SET Name = :name, Description = :description WHERE BlogRef = :blogId AND MemberGroupId = :groupId", params);
	} else {
		queryExecute("INSERT INTO MemberGroup (BlogRef, Name, Description, Created) VALUES (:blogId, :name, :description, :now)", params, { result: "added" });
		result.groupId = val(added.generatedKey ?: (added.GENERATED_KEY ?: (added.IDENTITYCOL ?: 0)));
		if (not result.groupId) {
			result.groupId = queryExecute("SELECT MAX(MemberGroupId) AS Id FROM MemberGroup WHERE BlogRef = :blogId AND Name = :name", params).Id;
		}
	}
	result.success = true;
	return result;
}

public struct function deleteGroup(
	required numeric groupId
) output="false" hint="Deletes a group and who was in it. A post or page still limited to it stays closed to everyone but admins (canReadPost finds no one in it), and is listed in the result so the owner can open it up." {
	var params = { blogId: blogParam(), groupId: { value: arguments.groupId, cfsqltype: "cf_sql_integer" } };
	ensureTables();
	queryExecute("DELETE FROM MemberGroupMember WHERE BlogRef = :blogId AND GroupRef = :groupId", params);
	ensureRuleTable();
	queryExecute("DELETE FROM MemberGroupRule WHERE BlogRef = :blogId AND GroupRef = :groupId", params);
	structDelete(request, "galaxieGroupRules");
	queryExecute("DELETE FROM MemberGroup WHERE BlogRef = :blogId AND MemberGroupId = :groupId", params);
	return { success: true, posts: getPostsForGroup(arguments.groupId) };
}

public array function getPostsForGroup(
	required numeric groupId
) output="false" hint="The posts and pages limited to this group: [{ postId, title }]." {
	var rows = ormExecuteQuery("SELECT PostId, Title FROM Post WHERE ReadAccess LIKE :pattern ORDER BY Title", { pattern: "groups:%," & int(arguments.groupId) & ",%" });
	var posts = [];
	var row = "";
	for (row in rows) {
		arrayAppend(posts, { postId: row[1], title: row[2] });
	}
	return posts;
}

/* ********************************************************************************************************************
	Who is in a group
********************************************************************************************************************* */
public array function getGroupMembers(
	required numeric groupId
) output="false" hint="Who is in a group, current and run out, newest first: [{ rowId, memberId, name, email, status, source, sourceDetail, until, current, added }]." {
	var rows = "";
	var people = [];
	ensureTables();
	rows = queryExecute("SELECT gm.MemberGroupMemberId, gm.MemberRef, gm.Source, gm.SourceDetail, gm.Until, gm.Created, bm.Name, bm.Email, bm.Status
		FROM MemberGroupMember gm JOIN BlogMember bm ON bm.MemberId = gm.MemberRef
		WHERE gm.BlogRef = :blogId AND gm.GroupRef = :groupId ORDER BY gm.Created DESC",
		{ blogId: blogParam(), groupId: { value: arguments.groupId, cfsqltype: "cf_sql_integer" } });
	cfloop(query="rows") {
		arrayAppend(people, { rowId: rows.MemberGroupMemberId, memberId: rows.MemberRef, name: rows.Name ?: "", email: rows.Email ?: "", status: rows.Status ?: "active",
			source: rows.Source, sourceDetail: rows.SourceDetail ?: "", until: rows.Until, current: not isDate(rows.Until) or dateCompare(rows.Until, now()) gt 0, added: rows.Created });
	}
	return people;
}

public array function getMemberGroups(
	required numeric memberId
) output="false" hint="A member's group memberships, current and run out: [{ rowId, groupId, groupName, source, sourceDetail, until, current }]." {
	var rows = "";
	var memberships = [];
	ensureTables();
	rows = queryExecute("SELECT gm.MemberGroupMemberId, gm.GroupRef, g.Name, gm.Source, gm.SourceDetail, gm.Until
		FROM MemberGroupMember gm JOIN MemberGroup g ON g.MemberGroupId = gm.GroupRef
		WHERE gm.BlogRef = :blogId AND gm.MemberRef = :memberId ORDER BY g.Name",
		{ blogId: blogParam(), memberId: { value: arguments.memberId, cfsqltype: "cf_sql_integer" } });
	cfloop(query="rows") {
		arrayAppend(memberships, { rowId: rows.MemberGroupMemberId, groupId: rows.GroupRef, groupName: rows.Name, source: rows.Source, sourceDetail: rows.SourceDetail ?: "",
			until: rows.Until, current: not isDate(rows.Until) or dateCompare(rows.Until, now()) gt 0 });
	}
	return memberships;
}

public string function getCurrentGroupIds(
	required numeric memberId
) output="false" hint="The groups a member is in now, as a list of ids. A group given by a rule on their work account (groups, roles, department...) doesn't count once their service last confirmed it longer ago than the limit (Members.cfc accessHours). Cached for the request." {
	var key = "galaxieMemberGroupIds" & arguments.memberId;
	var rows = "";
	if (structKeyExists(request, key)) { return request[key]; }
	ensureTables();
	rows = queryExecute("SELECT DISTINCT GroupRef, Source FROM MemberGroupMember WHERE BlogRef = :blogId AND MemberRef = :memberId AND (Until IS NULL OR Until > :now)",
		{ blogId: blogParam(), memberId: { value: arguments.memberId, cfsqltype: "cf_sql_integer" }, now: { value: now(), cfsqltype: "cf_sql_timestamp" } });
	// A group someone is in by a rule counts only while a rule still matches what their sign-in service said lately (2026-12-17).
	local.ids = "";
	local.byRule = "";
	cfloop(query="rows") {
		if (rows.Source neq "rule") {
			if (not listFind(local.ids, rows.GroupRef)) { local.ids = listAppend(local.ids, rows.GroupRef); }
		} else {
			local.byRule = listAppend(local.byRule, rows.GroupRef);
		}
	}
	if (len(local.byRule)) {
		local.matches = matchedGroups(application.members.currentDetails(arguments.memberId));
		for (local.groupId in listToArray(local.byRule)) {
			if (structKeyExists(local.matches, local.groupId) and not listFind(local.ids, local.groupId)) { local.ids = listAppend(local.ids, local.groupId); }
		}
	}
	request[key] = local.ids;
	return request[key];
}

public struct function addMember(
	required numeric groupId,
	required numeric memberId,
	string source="hand" hint="hand, rule, booking, purchase or subscription.",
	string sourceDetail="" hint="Eg. 'added by Gregory', 'booked: Lucee Workshop'.",
	any until="" hint="When it runs out, or empty for no end."
) output="false" hint="Puts a member in a group. One row per group, member and source: adding again by the same way in updates its detail and until. { success, message }" {
	var params = "";
	var exists = "";
	ensureTables();
	if (not listFindNoCase("hand,rule,booking,purchase,subscription", arguments.source)) {
		return { success: false, message: "That isn't a way into a group." };
	}
	if (not queryExecute("SELECT MemberGroupId FROM MemberGroup WHERE BlogRef = :blogId AND MemberGroupId = :groupId", { blogId: blogParam(), groupId: { value: arguments.groupId, cfsqltype: "cf_sql_integer" } }).recordCount) {
		return { success: false, message: "That group isn't there any more." };
	}
	if (not queryExecute("SELECT MemberId FROM BlogMember WHERE BlogRef = :blogId AND MemberId = :memberId", { blogId: blogParam(), memberId: { value: arguments.memberId, cfsqltype: "cf_sql_integer" } }).recordCount) {
		return { success: false, message: "That member isn't there any more." };
	}
	params = { blogId: blogParam(), groupId: { value: arguments.groupId, cfsqltype: "cf_sql_integer" }, memberId: { value: arguments.memberId, cfsqltype: "cf_sql_integer" },
		source: { value: lCase(arguments.source), cfsqltype: "cf_sql_varchar" }, detail: { value: left(trim(arguments.sourceDetail), 255), cfsqltype: "cf_sql_varchar" },
		until: { value: isDate(arguments.until) ? arguments.until : "", cfsqltype: "cf_sql_timestamp", null: not isDate(arguments.until) },
		now: { value: now(), cfsqltype: "cf_sql_timestamp" } };
	exists = queryExecute("SELECT MemberGroupMemberId FROM MemberGroupMember WHERE BlogRef = :blogId AND GroupRef = :groupId AND MemberRef = :memberId AND Source = :source", params);
	if (exists.recordCount) {
		queryExecute("UPDATE MemberGroupMember SET SourceDetail = :detail, Until = :until WHERE BlogRef = :blogId AND GroupRef = :groupId AND MemberRef = :memberId AND Source = :source", params);
	} else {
		queryExecute("INSERT INTO MemberGroupMember (BlogRef, GroupRef, MemberRef, Source, SourceDetail, Until, Created) VALUES (:blogId, :groupId, :memberId, :source, :detail, :until, :now)", params);
	}
	structDelete(request, "galaxieMemberGroupIds" & arguments.memberId);
	return { success: true, message: "" };
}

public boolean function removeMembership(
	required numeric rowId
) output="false" hint="Takes out one way someone is in a group (a row). Other ways in stay." {
	ensureTables();
	queryExecute("DELETE FROM MemberGroupMember WHERE BlogRef = :blogId AND MemberGroupMemberId = :rowId", { blogId: blogParam(), rowId: { value: arguments.rowId, cfsqltype: "cf_sql_integer" } });
	return true;
}

public void function removeMemberEverywhere(
	required numeric memberId
) output="false" hint="When a member's account is deleted: out of every group." {
	try {
		queryExecute("DELETE FROM MemberGroupMember WHERE BlogRef = :blogId AND MemberRef = :memberId", { blogId: blogParam(), memberId: { value: arguments.memberId, cfsqltype: "cf_sql_integer" } });
	} catch (database cfcatch) {}
}

public struct function getMemberEmailsInGroups(
	required string groupIdList
) output="false" hint="The email addresses of active members who are in any of these groups now, lowercase, as struct keys: who gets a group-only post by email." {
	var ids = listToArray(reReplace(arguments.groupIdList, "[^0-9,]", "", "all"));
	var rows = "";
	var emails = {};
	ensureTables();
	if (not arrayLen(ids)) { return emails; }
	rows = queryExecute("SELECT DISTINCT bm.Email FROM MemberGroupMember gm JOIN BlogMember bm ON bm.MemberId = gm.MemberRef
		WHERE gm.BlogRef = :blogId AND gm.GroupRef IN (:ids) AND (gm.Until IS NULL OR gm.Until > :now) AND bm.Status = 'active'",
		{ blogId: blogParam(), ids: { value: arrayToList(ids), cfsqltype: "cf_sql_integer", list: true }, now: { value: now(), cfsqltype: "cf_sql_timestamp" } });
	cfloop(query="rows") {
		if (len(trim(rows.Email ?: ""))) { emails[lCase(trim(rows.Email))] = true; }
	}
	return emails;
}

/* ********************************************************************************************************************
	Group rules (2026-11-19, owner, members-only step 4). A rule belongs to a group: one or more conditions on member details, all of
	which must hold ("Organization is example.com" and "Roles includes Readers"). At every sign-in (Members.cfc, after the details
	are saved) applyRules puts the member in each group one of its rules matches, as a "rule" row, and takes them out of the groups
	whose rules no longer match. Rows added by hand, bookings or purchases are never touched by rules.

	Operators: is (the whole value, any case), includes (one item of a comma list, eg. Roles or Groups), endsWith, contains.
	An email is only trusted once confirmed: a condition on Email never matches while Email confirmed isn't yes, because anyone can
	make a personal Microsoft account with any address.
********************************************************************************************************************* */
private void function ensureRuleTable() output="false" {
	var updater = "";
	if (structKeyExists(variables, "ruleTableReady")) {
		return;
	}
	ensureTables();
	updater = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".models.DatabaseUpdater" : "models.DatabaseUpdater").init(application.rootDirectoryPath, application.blogIniPath);
	updater.createTableIfMissing("MemberGroupRule", {
		sqlServer: "CREATE TABLE MemberGroupRule (MemberGroupRuleId INT IDENTITY(1,1) NOT NULL PRIMARY KEY, BlogRef INT NOT NULL, GroupRef INT NOT NULL, Conditions NVARCHAR(4000) NOT NULL, Created DATETIME NULL)",
		mySql: "CREATE TABLE MemberGroupRule (MemberGroupRuleId INT NOT NULL AUTO_INCREMENT PRIMARY KEY, BlogRef INT NOT NULL, GroupRef INT NOT NULL, Conditions VARCHAR(4000) NOT NULL, Created DATETIME NULL, INDEX (GroupRef)) DEFAULT CHARSET=utf8mb4",
		postgre: "CREATE TABLE MemberGroupRule (MemberGroupRuleId SERIAL PRIMARY KEY, BlogRef INT NOT NULL, GroupRef INT NOT NULL, Conditions VARCHAR(4000) NOT NULL, Created TIMESTAMP NULL)"
	});
	variables.ruleTableReady = true;
}

public struct function ruleOperators() output="false" hint="The comparisons a condition can use, in order, with their words." {
	return [ "is": "is", "includes": "includes", "endsWith": "ends with", "contains": "contains" ];
}

public array function getRules(
	numeric groupId="0"
) output="false" hint="Every rule, or one group's: [{ ruleId, groupId, conditions: [{ detail, operator, value }], text }]. Cached for the request." {
	var rows = "";
	var rules = [];
	var conditions = "";
	if (not structKeyExists(request, "galaxieGroupRules")) {
		ensureRuleTable();
		request.galaxieGroupRules = [];
		rows = queryExecute("SELECT MemberGroupRuleId, GroupRef, Conditions FROM MemberGroupRule WHERE BlogRef = :blogId ORDER BY MemberGroupRuleId", { blogId: blogParam() });
		cfloop(query="rows") {
			try {
				conditions = deserializeJSON(rows.Conditions);
				if (isArray(conditions) and arrayLen(conditions)) {
					arrayAppend(request.galaxieGroupRules, { ruleId: rows.MemberGroupRuleId, groupId: rows.GroupRef, conditions: conditions, text: ruleText(conditions) });
				}
			} catch (any cfcatch) {}
		}
	}
	if (arguments.groupId eq 0) { return request.galaxieGroupRules; }
	for (local.oneRule in request.galaxieGroupRules) {
		if (local.oneRule.groupId eq arguments.groupId) { arrayAppend(rules, local.oneRule); }
	}
	return rules;
}

public string function ruleText(
	required array conditions
) output="false" hint="A rule in words: Organization is example.com and Roles includes Readers." {
	var labels = application.members.detailLabels();
	var operators = ruleOperators();
	var parts = [];
	var c = "";
	for (c in arguments.conditions) {
		arrayAppend(parts, (labels[c.detail] ?: c.detail) & " " & (operators[c.operator] ?: c.operator) & " " & c.value);
	}
	return arrayToList(parts, " and ");
}

public array function cleanConditions(
	required any conditions
) output="false" hint="Only conditions on known details with known operators and a value; the rest are dropped." {
	var labels = application.members.detailLabels();
	var operators = ruleOperators();
	var clean = [];
	var c = "";
	if (not isArray(arguments.conditions)) { return clean; }
	for (c in arguments.conditions) {
		if (isStruct(c) and structKeyExists(labels, c.detail ?: "") and structKeyExists(operators, c.operator ?: "") and isSimpleValue(c.value ?: "") and len(trim(c.value ?: ""))) {
			arrayAppend(clean, { detail: c.detail, operator: c.operator, value: left(trim(c.value), 255) });
		}
	}
	return clean;
}

public struct function saveRule(
	required numeric groupId,
	required any conditions
) output="false" hint="Adds a rule to a group, then checks every member against the rules. { success, message }" {
	var clean = cleanConditions(arguments.conditions);
	ensureRuleTable();
	if (not arrayLen(clean)) {
		return { success: false, message: "Fill in at least one condition: a detail, how to compare it, and a value." };
	}
	if (not queryExecute("SELECT MemberGroupId FROM MemberGroup WHERE BlogRef = :blogId AND MemberGroupId = :groupId", { blogId: blogParam(), groupId: { value: arguments.groupId, cfsqltype: "cf_sql_integer" } }).recordCount) {
		return { success: false, message: "That group isn't there any more." };
	}
	queryExecute("INSERT INTO MemberGroupRule (BlogRef, GroupRef, Conditions, Created) VALUES (:blogId, :groupId, :conditions, :now)",
		{ blogId: blogParam(), groupId: { value: arguments.groupId, cfsqltype: "cf_sql_integer" }, conditions: { value: serializeJSON(clean), cfsqltype: "cf_sql_varchar" }, now: { value: now(), cfsqltype: "cf_sql_timestamp" } });
	structDelete(request, "galaxieGroupRules");
	applyRulesToAll();
	return { success: true, message: "" };
}

public boolean function deleteRule(
	required numeric ruleId
) output="false" hint="Deletes a rule, then checks every member again: people it alone put in the group come out." {
	ensureRuleTable();
	queryExecute("DELETE FROM MemberGroupRule WHERE BlogRef = :blogId AND MemberGroupRuleId = :ruleId", { blogId: blogParam(), ruleId: { value: arguments.ruleId, cfsqltype: "cf_sql_integer" } });
	structDelete(request, "galaxieGroupRules");
	applyRulesToAll();
	return true;
}

public boolean function rulesUse(
	required string detailList
) output="false" hint="Whether any rule looks at one of these details: the sign-in asks the service for them only then (eg. GitHub organizations)." {
	var thisRule = "";
	var c = "";
	try {
		for (thisRule in getRules()) {
			for (c in thisRule.conditions) {
				if (listFindNoCase(arguments.detailList, c.detail)) { return true; }
			}
		}
	} catch (any cfcatch) {}
	return false;
}

public boolean function conditionMatches(
	required struct condition,
	required struct details hint="name -> value"
) output="false" {
	var have = trim(arguments.details[arguments.condition.detail] ?: "");
	var want = trim(arguments.condition.value);
	var item = "";
	if (not len(have)) { return false; }
	// An email counts only once it's confirmed.
	if (arguments.condition.detail eq "email" and (arguments.details.emailConfirmed ?: "") neq "yes") { return false; }
	switch (arguments.condition.operator) {
		case "is": return compareNoCase(have, want) eq 0;
		case "endsWith": return len(have) gte len(want) and compareNoCase(right(have, len(want)), want) eq 0;
		case "contains": return findNoCase(want, have) gt 0;
		case "includes":
			// A comma in one name is kept as a semicolon (MemberSignIn.cfc listOf).
			want = replace(want, ",", ";", "all");
			for (item in listToArray(have)) {
				if (compareNoCase(trim(item), want) eq 0) { return true; }
			}
			return false;
	}
	return false;
}

public struct function matchedGroups(
	required struct details hint="name -> value"
) output="false" hint="The groups whose rules match these member details: { groupId: the rule in words }." {
	var matched = {};
	var thisRule = "";
	var c = "";
	var all = true;
	for (thisRule in getRules()) {
		all = true;
		for (c in thisRule.conditions) {
			if (not conditionMatches(c, arguments.details)) { all = false; break; }
		}
		if (all and not structKeyExists(matched, thisRule.groupId)) { matched[thisRule.groupId] = thisRule.text; }
	}
	return matched;
}

public void function applyRules(
	required numeric memberId
) output="false" hint="Puts a member in, or takes them out of, each group that has rules, from their member details now. Only rule rows change." {
	var rules = getRules();
	var details = {};
	var d = "";
	var matched = {};
	var groupsWithRules = {};
	var thisRule = "";
	var groupId = "";
	if (not arrayLen(rules)) {
		// No rules: nobody should be in a group by a rule any more.
		queryExecute("DELETE FROM MemberGroupMember WHERE BlogRef = :blogId AND MemberRef = :memberId AND Source = 'rule'", { blogId: blogParam(), memberId: { value: arguments.memberId, cfsqltype: "cf_sql_integer" } });
		return;
	}
	for (d in application.members.getDetails(arguments.memberId)) {
		details[d.name] = d.value;
	}
	for (thisRule in rules) {
		groupsWithRules[thisRule.groupId] = true;
	}
	matched = matchedGroups(details);
	for (groupId in groupsWithRules) {
		if (structKeyExists(matched, groupId)) {
			addMember(groupId = groupId, memberId = arguments.memberId, source = "rule", sourceDetail = left(matched[groupId], 255));
		} else {
			queryExecute("DELETE FROM MemberGroupMember WHERE BlogRef = :blogId AND GroupRef = :groupId AND MemberRef = :memberId AND Source = 'rule'",
				{ blogId: blogParam(), groupId: { value: groupId, cfsqltype: "cf_sql_integer" }, memberId: { value: arguments.memberId, cfsqltype: "cf_sql_integer" } });
		}
	}
	// A group whose rules were all deleted: its rule rows go too.
	queryExecute("DELETE FROM MemberGroupMember WHERE BlogRef = :blogId AND MemberRef = :memberId AND Source = 'rule'" & (structCount(groupsWithRules) ? " AND GroupRef NOT IN (" & structKeyList(groupsWithRules) & ")" : ""),
		{ blogId: blogParam(), memberId: { value: arguments.memberId, cfsqltype: "cf_sql_integer" } });
	structDelete(request, "galaxieMemberGroupIds" & arguments.memberId);
}

public numeric function applyRulesToAll() output="false" hint="applyRules for every member, after a rule changes. Returns how many members were checked." {
	var members = application.members.getMembersForAdmin();
	var m = "";
	for (m in members) {
		try { applyRules(m.memberId); } catch (any cfcatch) {}
	}
	return arrayLen(members);
}

/* ********************************************************************************************************************
	Bookings and event sign-ups (2026-11-19, owner, members-only step 7). A booking type or an event can give a member group, for no
	end, until it ends, or for some days after it ends ("4|always", "4|end", "4|days:30"; BookingType.MemberGroupAccess and the event's
	memberGroupAccess setting). syncBookingGroups works out, for one email address, every group that person's bookings and sign-ups
	give now, and makes their "booking" rows match: added, updated (the latest end wins) or taken out. Called whenever a booking or
	sign-up is made, paid, approved, cancelled or moved, at every sign-in, and when a booking type's or event's group changes.

	Nobody gets an account for it (the owner's rule, 2026-10-17: invite, don't create accounts behind people's backs): the
	booking and sign-up emails already invite them, and the first time they sign in, the sync gives them the group.
********************************************************************************************************************* */
public struct function parseGroupAccess(
	required string value
) output="false" hint="{ groupId, until (always, end or days:N) } from 4|end. groupId 0 when there's none." {
	var groupId = val(listFirst(arguments.value & "|", "|"));
	var until = listLen(arguments.value, "|") gt 1 ? listGetAt(arguments.value, 2, "|") : "always";
	if (not reFind("^(always|end|days:[0-9]{1,4})$", until)) { until = "always"; }
	return { groupId: groupId, until: until };
}

public string function groupAccessValue(
	required any groupId,
	string until="always"
) output="false" hint="The stored value for a group and how long: 4|end. Empty for no group, or a group that isn't there." {
	var thisGroup = "";
	if (not isNumeric(arguments.groupId) or val(arguments.groupId) lte 0) { return ""; }
	for (thisGroup in getGroups()) {
		if (thisGroup.groupId eq val(arguments.groupId)) {
			return val(arguments.groupId) & "|" & parseGroupAccess("0|" & arguments.until).until;
		}
	}
	return "";
}

private any function accessUntil(
	required string until,
	required string endLocal
) output="false" hint="When access from something that ends at endLocal (yyyy-mm-dd HH:mm) runs out: a date, or empty for no end." {
	var ends = "";
	if (arguments.until eq "always") { return ""; }
	try {
		ends = parseDateTime(left(trim(arguments.endLocal), 10) & " " & (len(trim(arguments.endLocal)) gt 10 ? mid(trim(arguments.endLocal), 12, 5) : "23:59"));
	} catch (any cfcatch) { return ""; }
	if (arguments.until eq "end") { return ends; }
	return dateAdd("d", val(listLast(arguments.until, ":")), ends);
}

public void function syncBookingGroups(
	required string email
) output="false" hint="Makes one person's 'booking' and 'purchase' group rows match what their bookings, event sign-ups and shop orders give now (see above). Nothing happens when the email isn't a member's." {
	var address = lCase(trim(arguments.email));
	var member = "";
	var want = {};
	var rows = "";
	var access = "";
	var until = "";
	var groupId = "";
	var have = "";
	if (not isValid("email", address)) { return; }
	try {
		ensureTables();
		member = queryExecute("SELECT MemberId FROM BlogMember WHERE BlogRef = :blogId AND LOWER(Email) = :email", { blogId: blogParam(), email: { value: address, cfsqltype: "cf_sql_varchar" } });
		if (not member.recordCount) { return; }
		member = member.MemberId;

		// Bookings that count: confirmed, and the ones that have happened (completed, no-show). Not held, pending, expired or cancelled.
		try {
			rows = queryExecute("SELECT b.EndLocal, bt.Name, bt.MemberGroupAccess FROM Booking b JOIN BookingType bt ON bt.BookingTypeId = b.BookingTypeRef
				WHERE b.BlogRef = :blogId AND LOWER(b.Email) = :email AND b.Status IN ('confirmed', 'completed', 'noShow') AND bt.MemberGroupAccess IS NOT NULL AND bt.MemberGroupAccess #application.sqlNotBlank#",
				{ blogId: blogParam(), email: { value: address, cfsqltype: "cf_sql_varchar" } });
			cfloop(query="rows") {
				access = parseGroupAccess(rows.MemberGroupAccess);
				if (access.groupId) { noteWant(want, access.groupId, accessUntil(access.until, rows.EndLocal ?: ""), "booked: " & rows.Name); }
			}
		} catch (database cfcatch) { /* No booking tables yet, or the column isn't there yet. */ }

		// Event sign-ups that count: confirmed.
		try {
			rows = queryExecute("SELECT e.PostRef, e.StartLocal, e.EndLocal, p.Title FROM WebFormSubmission s JOIN BlogEvent e ON e.EventId = s.EventRef JOIN Post p ON p.PostId = e.PostRef
				WHERE s.EventRef > 0 AND LOWER(s.Email) = :email AND s.Status = 'confirmed' AND e.BlogRef = :blogId",
				{ blogId: blogParam(), email: { value: address, cfsqltype: "cf_sql_varchar" } });
			cfloop(query="rows") {
				if (structKeyExists(application, "events")) {
					access = parseGroupAccess(application.events.getSetting(rows.PostRef, "memberGroupAccess"));
					if (access.groupId) { noteWant(want, access.groupId, accessUntil(access.until, len(rows.EndLocal ?: "") ? rows.EndLocal : (rows.StartLocal ?: "")), "signed up: " & rows.Title); }
				}
			}
		} catch (database cfcatch) {}

		/* Purchases (step 8) that count: paid, shipped, and partly refunded (often only the shipping). Not pending, cancelled,
		expired or refunded. Their own "purchase" rows, so a refund never touches what a booking gives. The time runs from the purchase. */
		local.wantPurchase = {};
		try {
			rows = queryExecute("SELECT o.PaidAt, o.Created, p.Name, p.MemberGroupAccess FROM ShopOrder o JOIN ShopOrderItem i ON i.ShopOrderRef = o.ShopOrderId JOIN Product p ON p.ProductId = i.ProductRef
				WHERE o.BlogRef = :blogId AND LOWER(o.Email) = :email AND o.Status IN ('paid', 'shipped', 'partlyRefunded') AND p.MemberGroupAccess IS NOT NULL AND p.MemberGroupAccess #application.sqlNotBlank#",
				{ blogId: blogParam(), email: { value: address, cfsqltype: "cf_sql_varchar" } });
			cfloop(query="rows") {
				access = parseGroupAccess(rows.MemberGroupAccess);
				if (access.groupId) {
					local.bought = isDate(rows.PaidAt) ? rows.PaidAt : (isDate(rows.Created) ? rows.Created : now());
					noteWant(local.wantPurchase, access.groupId, left(access.until, 5) eq "days:" ? dateAdd("d", val(listLast(access.until, ":")), local.bought) : "", "bought: " & rows.Name);
				}
			}
		} catch (database cfcatch) { /* No shop tables yet, or the column isn't there yet. */ }
		for (groupId in local.wantPurchase) {
			addMember(groupId = groupId, memberId = member, source = "purchase", sourceDetail = left(local.wantPurchase[groupId].detail, 255), until = local.wantPurchase[groupId].until);
		}
		have = queryExecute("SELECT MemberGroupMemberId, GroupRef FROM MemberGroupMember WHERE BlogRef = :blogId AND MemberRef = :memberId AND Source = 'purchase'",
			{ blogId: blogParam(), memberId: { value: member, cfsqltype: "cf_sql_integer" } });
		cfloop(query="have") {
			if (not structKeyExists(local.wantPurchase, have.GroupRef)) { removeMembership(have.MemberGroupMemberId); }
		}

		// Make the booking rows match.
		for (groupId in want) {
			addMember(groupId = groupId, memberId = member, source = "booking", sourceDetail = left(want[groupId].detail, 255), until = want[groupId].until);
		}
		have = queryExecute("SELECT MemberGroupMemberId, GroupRef FROM MemberGroupMember WHERE BlogRef = :blogId AND MemberRef = :memberId AND Source = 'booking'",
			{ blogId: blogParam(), memberId: { value: member, cfsqltype: "cf_sql_integer" } });
		cfloop(query="have") {
			if (not structKeyExists(want, have.GroupRef)) { removeMembership(have.MemberGroupMemberId); }
		}
		structDelete(request, "galaxieMemberGroupIds" & member);
	} catch (any cfcatch) { cflog(file="galaxieMembers", type="warning", text=(request.galaxieLogSite ?: "") & "Groups from bookings weren't updated: #cfcatch.message#"); }
}

private void function noteWant(
	required struct want,
	required numeric groupId,
	required any until,
	required string detail
) output="false" hint="Keeps the longest access per group: no end beats any date, a later date beats an earlier one." {
	var current = "";
	if (not structKeyExists(arguments.want, arguments.groupId)) {
		arguments.want[arguments.groupId] = { until: arguments.until, detail: arguments.detail };
		return;
	}
	current = arguments.want[arguments.groupId];
	if (not isDate(current.until)) { return; }
	if (not isDate(arguments.until) or dateCompare(arguments.until, current.until) gt 0) {
		arguments.want[arguments.groupId] = { until: arguments.until, detail: arguments.detail };
	}
}

public void function syncEmails(
	required array emails
) output="false" hint="syncBookingGroups for each address in a query column or array, once each." {
	var seen = {};
	var e = "";
	for (e in arguments.emails) {
		if (isSimpleValue(e) and len(trim(e)) and not structKeyExists(seen, lCase(trim(e)))) {
			seen[lCase(trim(e))] = true;
			syncBookingGroups(e);
		}
	}
}

/* ********************************************************************************************************************
	ReadAccess values
********************************************************************************************************************* */
public string function groupIdsFromAccess(
	required string readAccess
) output="false" hint="The group ids in a ReadAccess of groups:,1,4, as a list (1,4). Empty for anything else." {
	if (left(trim(arguments.readAccess), 7) neq "groups:") { return ""; }
	return arrayToList(listToArray(reReplace(mid(trim(arguments.readAccess), 8, 300), "[^0-9,]", "", "all")));
}

public string function accessForGroups(
	required string groupIdList
) output="false" hint="The ReadAccess for these groups: groups:,1,4, with only ids that are groups. Empty when none are." {
	var valid = [];
	var thisGroup = "";
	for (thisGroup in getGroups()) {
		if (listFind(reReplace(arguments.groupIdList, "[^0-9,]", "", "all"), thisGroup.groupId)) { arrayAppend(valid, thisGroup.groupId); }
	}
	return arrayLen(valid) ? "groups:," & arrayToList(valid) & "," : "";
}

}
