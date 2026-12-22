component displayName="Visitors" output="true" hint="Visitors: the visitor, admin and error logs, IP addresses and user agents, bans and bad bots, search queries and the log clean-up. Split out of Galaxie.cfc (2026-11-22); reached as application.blog.visitors." {
	// What every service shares (galaxieServiceShared.cfm, 2026-12-09: included instead of extending a base component, which made
	// every call with named arguments slow on Adobe ColdFusion).
	include "galaxieServiceShared.cfm";

	// //*****************************************************************************************
	// 	Logging Functions
	// //******************************************************************************************

	// ************************** Admin Logs **************************
	// Note: there is no get function as we are always inserting a new record.

	public numeric function saveAdminLog(string userId="", string ipAddress="", string httpUserAgent="") output="false" hint="Gets an anonymous web user and returns the new id." {
		// Save the admin log. This will always create a new record
		// Load the blog entity.
		BlogDbObj = entityLoadByPk("Blog", 1);
		// Load the user entity when the userId is passed in
		if (len(arguments.userId)) {
			UserDbObj = entityLoadByPk("Users", arguments.userId);
		}
		// Save the annonymous user. This will return an anonymous user object. The anonymous user table stores the userId, ipAddress and user agent
		cfinvoke(component=application.blog.visitors, method="saveAnonymousUser", returnVariable="AnonymousUserDbObj") {
			cfinvokeargument(name="ipAddress", value=application.blog.getIpAddress());
			cfinvokeargument(name="httpUserAgent", value=CGI.Http_User_Agent);
		}
		transaction {
			// Create a new entity
			AdminLogDbObj = entityNew("AdminLog");
			// Save it
			AdminLogDbObj.setBlogRef(BlogDbObj);
			if (len(arguments.userId)) {
				AdminLogDbObj.setUserRef(UserDbObj);
			}
			if (isDefined("AnonymousUserDbObj")) {
				AdminLogDbObj.setAnonymousUserRef(AnonymousUserDbObj);
			}
			AdminLogDbObj.setDate(variables.blog.blogNow());
			EntitySave(AdminLogDbObj);
			// Get the new ID
			AdminLogId = AdminLogDbObj.getAdminLogId();
		}
		// Return the new id
		return AdminLogId;
	}

	public numeric function associateAnonymousUserWithUserId(required string userId="", required string ipAddress="", required string httpUserAgent="") output="false" hint="Function used to associate the visitor logs with a user Id" {
		// Save the anonymousUser with the userId
		// Save the annonymous user. This will return an anonymous user object. The anonymous user table stores the userId, ipAddress and user agent
		cfinvoke(component=application.blog.visitors, method="saveAnonymousUser", returnVariable="AnonymousUserDbObj") {
			cfinvokeargument(name="userId", value=arguments.userId);
			cfinvokeargument(name="ipAddress", value=application.blog.getIpAddress());
			cfinvokeargument(name="httpUserAgent", value=CGI.Http_User_Agent);
		}
		return 1;
	}

	// ************************** Admin Log **************************

	public array function getAdminLog(string userId="", string fullName="", string ipAddress="", string httpUserAgent="") output="false" hint="Gets the visitor log by a variety of args. This returns a ColdFusion HQL object." {
		// This needs to be limited to the first 10000 rows
		cfquery(name="Data", dbtype="hql", ormoptions={maxresults=10000}) {
			writeOutput(" SELECT new Map (
				AdminLog.AdminLogId as AdminLogId,
				IpAddress.IpAddressId as IpAddressId,
				IpAddress.IpAddressString as IpAddress,
				HttpUserAgent.HttpUserAgentId as HttpUserAgentId,
				HttpUserAgent.HttpUserAgentString as HttpUserAgent,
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
				LEFT OUTER JOIN AdminLog.AnonymousUserRef.IpAddressRef as IpAddress ");
			writeOutput(" LEFT OUTER JOIN AdminLog.UserRef as Users
				WHERE 0=0 ");
			if (len(arguments.userId)) {
				writeOutput(" AND Users.UserId = ");
				cfqueryparam(value=arguments.userId, cfsqltype="integer");
			}
			if (len(arguments.fullName)) {
				writeOutput(" AND Users.FullName = ");
				cfqueryparam(value=arguments.fullName, cfsqltype="varchar");
			}
			if (len(arguments.ipAddress)) {
				writeOutput(" AND IpAddress.IpAddressString = ");
				cfqueryparam(value=arguments.ipAddress, cfsqltype="varchar");
			}
			if (len(arguments.httpUserAgent)) {
				writeOutput(" AND HttpUserAgent.HttpUserAgentString LIKE ");
				cfqueryparam(value="%#arguments.httpUserAgent#%", cfsqltype="varchar");
			}
			writeOutput(" ORDER BY AdminLog.Date DESC ");
		}
		if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
		return Data;
	}

	// ************************** Visitor Logs **************************

	public array function getVisitorLog(string anonymousUserId="", string userId="", string fullName="", string hitCount="", string ipAddressId="", string ipAddress="", string httpUserAgent="", string isBot="", string visitingHome="", string postId="", string PostTitle="", boolean onlyShowCurrentVisitors="false", boolean peopleOnly="false", numeric sinceDays="0", numeric sinceMinutes="0") output="false" hint="Gets the visitor log by a variety of args. This returns a ColdFusion HQL object." {
		// The admin home's Visitors card (2026-10-20): people only (not bots) in the last few days, as the card counts them.
		// The admin home's Reading now card (11-07): the last few minutes.
		// Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values.
		var Data = "";
		var fiveMinutesAgo = "";
		if (arguments.onlyShowCurrentVisitors) {
			fiveMinutesAgo = dateAdd("n", -5, now());
		}
		// This needs to be limited to the first 10000 rows
		cfquery(name="Data", dbtype="hql", ormoptions={maxresults=5000}) {
			writeOutput(" SELECT new Map (
				VisitorLog.VisitorLogId as VisitorLogId,
				IpAddress.IpAddressId as IpAddressId,
				IpAddress.IpAddressString as IpAddress,
				HttpUserAgent.HttpUserAgentId as HttpUserAgentId,
				HttpUserAgent.HttpUserAgentString as HttpUserAgent,
				AnonymousUser.IsBot as IsBot,
				HttpReferrer.HttpReferrerUrl as HttpReferrer,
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
				LEFT OUTER JOIN VisitorLog.PostRef as Post ");
			writeOutput(" LEFT OUTER JOIN VisitorLog.UserRef as Users
				WHERE 0=0 ");
			if (len(arguments.anonymousUserId)) {
				writeOutput(" AND AnonymousUser.AnonymousUserId = ");
				cfqueryparam(value=arguments.anonymousUserId, cfsqltype="integer");
			}
			if (len(arguments.userId)) {
				writeOutput(" AND Users.UserId = ");
				cfqueryparam(value=arguments.userId, cfsqltype="integer");
			}
			if (len(arguments.fullName)) {
				writeOutput(" AND Users.FullName = ");
				cfqueryparam(value=arguments.fullName, cfsqltype="varchar");
			}
			if (len(arguments.hitCount)) {
				writeOutput(" AND AnonymousUser.HitCount = ");
				cfqueryparam(value=arguments.hitCount, cfsqltype="integer");
			}
			if (len(arguments.ipAddressId)) {
				writeOutput(" AND IpAddress.IpAddressId = ");
				cfqueryparam(value=arguments.ipAddressId, cfsqltype="integer");
			}
			if (len(arguments.ipAddress)) {
				writeOutput(" AND IpAddress.IpAddressString = ");
				cfqueryparam(value=arguments.ipAddress, cfsqltype="varchar");
			}
			if (len(arguments.httpUserAgent)) {
				writeOutput(" AND AnonymousUser.HttpUserAgentRef.HttpUserAgentString LIKE ");
				cfqueryparam(value="%#arguments.httpUserAgent#%", cfsqltype="varchar");
			}
			if (len(arguments.isBot)) {
				writeOutput(" AND AnonymousUser.IsBot = ");
				cfqueryparam(value=arguments.isBot, cfsqltype="bit");
			}
			if (len(arguments.visitingHome)) {
				writeOutput(" AND VisitorLog.VisitingHomePage = ");
				cfqueryparam(value=arguments.visitingHome, cfsqltype="bit");
			}
			if (len(arguments.postId) and isNumeric(postId)) {
				writeOutput(" AND Post.PostId = ");
				cfqueryparam(value=arguments.postId, cfsqltype="integer");
			}
			if (len(arguments.postTitle)) {
				writeOutput(" AND Post.Title = ");
				cfqueryparam(value=arguments.postTitle, cfsqltype="varchar");
			}
			if (arguments.onlyShowCurrentVisitors) {
				writeOutput(" AND VisitorLog.Date >= ");
				cfqueryparam(value=fiveMinutesAgo, cfsqltype="timestamp");
			}
			if (arguments.peopleOnly) {
				writeOutput(" AND (AnonymousUser.IsBot = ");
				cfqueryparam(value="0", cfsqltype="bit");
				writeOutput(" OR AnonymousUser.IsBot IS NULL) ");
			}
			if (arguments.sinceDays gt 0) {
				writeOutput(" AND VisitorLog.Date >= ");
				cfqueryparam(value=dateAdd('d', -int(arguments.sinceDays), variables.blog.blogNow()), cfsqltype="timestamp");
			}
			if (arguments.sinceMinutes gt 0) {
				writeOutput(" AND VisitorLog.Date >= ");
				cfqueryparam(value=dateAdd('n', -int(arguments.sinceMinutes), variables.blog.blogNow()), cfsqltype="timestamp");
			}
			writeOutput(" ORDER BY VisitorLog.Date DESC ");
		}
		if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
		return Data;
	}

	public struct function getVisitorLogPage(numeric skip="0", numeric take="100", array sort=[] hint="Kendo's sort: [{ field, dir }].", any filter="" hint="Kendo's filter: { logic, filters: [{ field, operator, value } or a nested filter] }.", string anonymousUserId="", string ipAddressId="", string postId="", boolean peopleOnly="false", numeric sinceDays="0", numeric sinceMinutes="0" hint="11-07: the admin home's Reading now card.", string referrerHost="", numeric maxTake="500", string countryCode="" hint="2026-12-16: the visits from one country (Visitor locations).") output="false" hint="One page of the visitor log for the virtual grid (2026-10-23, owner: the Visitors grid was slow because it loaded up to 5000 rows at once). The grid asks for rows skip+1..skip+take, sorted and filtered on the server; returns { rows, total }. Filters and sorting only use the columns listed below, and every value is a bound parameter. Works on every database ORM supports (HQL paging)." {
		// The window's own limits (a visitor, an IP address, a post, or the admin home's people-this-week).
		// Visits from one site (2026-10-25, the Traffic Sources window): google.com matches https://google.com/... and https://www.google.com/...
		// The most rows one call returns: 500 for the grid's pages, up to 10,000 for the Excel export (2026-10-31).
		var columns = {
			AnonymousUserId: { path: "AnonymousUser.AnonymousUserId", type: "int" },
			IpAddress: { path: "IpAddress.IpAddressString", type: "string" },
			// Where the address is (2026-12-16, the Visitor locations plugin).
			Country: { path: "IpAddress.Country", type: "string" },
			City: { path: "IpAddress.City", type: "string" },
			FullName: { path: "Users.FullName", type: "string" },
			PostTitle: { path: "Post.Title", type: "string" },
			VisitingHomePage: { path: "VisitorLog.VisitingHomePage", type: "boolean" },
			IsBot: { path: "AnonymousUser.IsBot", type: "boolean" },
			HitCount: { path: "AnonymousUser.HitCount", type: "int" },
			HttpUserAgent: { path: "HttpUserAgent.HttpUserAgentString", type: "string" },
			HttpReferrer: { path: "HttpReferrer.HttpReferrerUrl", type: "string" },
			Date: { path: "VisitorLog.Date", type: "date" }
		};
		var params = {};
		var where = ["0=0"];
		var orderBy = [];
		var sortItem = "";
		var fromClause = " FROM VisitorLog as VisitorLog
			LEFT OUTER JOIN VisitorLog.AnonymousUserRef as AnonymousUser
			LEFT OUTER JOIN AnonymousUser.HttpUserAgentRef as HttpUserAgent
			LEFT OUTER JOIN VisitorLog.HttpReferrerRef as HttpReferrer
			LEFT OUTER JOIN AnonymousUser.IpAddressRef as IpAddress
			LEFT OUTER JOIN VisitorLog.PostRef as Post
			LEFT OUTER JOIN VisitorLog.UserRef as Users ";
		var whereSql = "";
		var filterSql = "";
		var rows = [];
		var total = 0;
		if (len(arguments.anonymousUserId) and isNumeric(arguments.anonymousUserId)) {
			arrayAppend(where, "AnonymousUser.AnonymousUserId = :fixedAnonymousUserId");
			params.fixedAnonymousUserId = javacast("int", arguments.anonymousUserId);
		}
		if (len(arguments.ipAddressId) and isNumeric(arguments.ipAddressId)) {
			arrayAppend(where, "IpAddress.IpAddressId = :fixedIpAddressId");
			params.fixedIpAddressId = javacast("int", arguments.ipAddressId);
		}
		if (len(arguments.postId) and isNumeric(arguments.postId)) {
			arrayAppend(where, "Post.PostId = :fixedPostId");
			params.fixedPostId = javacast("int", arguments.postId);
		}
		if (arguments.peopleOnly) {
			arrayAppend(where, "(AnonymousUser.IsBot = :notBot OR AnonymousUser.IsBot IS NULL)");
			params.notBot = false;
		}
		if (reFind("^[a-z0-9][a-z0-9.-]*$", arguments.referrerHost)) {
			arrayAppend(where, "(lower(HttpReferrer.HttpReferrerUrl) LIKE :fromHostA OR lower(HttpReferrer.HttpReferrerUrl) LIKE :fromHostB)");
			params.fromHostA = "%://" & arguments.referrerHost & "%";
			params.fromHostB = "%://www." & arguments.referrerHost & "%";
		}
		if (reFind("^[A-Z]{2}$", arguments.countryCode)) {
			arrayAppend(where, "IpAddress.CountryCode = :fixedCountryCode");
			params.fixedCountryCode = arguments.countryCode;
		}
		if (arguments.sinceDays gt 0) {
			arrayAppend(where, "VisitorLog.Date >= :sinceDate");
			params.sinceDate = dateAdd("d", -int(arguments.sinceDays), variables.blog.blogNow());
		}
		if (arguments.sinceMinutes gt 0) {
			arrayAppend(where, "VisitorLog.Date >= :sinceTime");
			params.sinceTime = dateAdd("n", -int(arguments.sinceMinutes), variables.blog.blogNow());
		}
		// The grid's own filters.
		if (isStruct(arguments.filter)) {
			filterSql = visitorLogFilterSql(arguments.filter, columns, params);
			if (len(filterSql)) {
				arrayAppend(where, filterSql);
			}
		}
		whereSql = " WHERE " & arrayToList(where, " AND ");
		// Sorting: only known columns, asc or desc; the newest visit first by default.
		for (sortItem in arguments.sort) {
			if (isStruct(sortItem) and structKeyExists(sortItem, "field") and structKeyExists(columns, sortItem.field)) {
				arrayAppend(orderBy, columns[sortItem.field].path & ((sortItem.dir ?: "asc") eq "desc" ? " DESC" : " ASC"));
			}
		}
		if (not arrayLen(orderBy)) {
			arrayAppend(orderBy, "VisitorLog.Date DESC");
		}
		arrayAppend(orderBy, "VisitorLog.VisitorLogId DESC");
		total = ormExecuteQuery("SELECT count(VisitorLog.VisitorLogId)" & fromClause & whereSql, params, true);
		rows = ormExecuteQuery("SELECT new Map (
				VisitorLog.VisitorLogId as VisitorLogId, IpAddress.IpAddressId as IpAddressId, IpAddress.IpAddressString as IpAddress,
				HttpUserAgent.HttpUserAgentId as HttpUserAgentId, HttpUserAgent.HttpUserAgentString as HttpUserAgent, AnonymousUser.IsBot as IsBot,
				HttpReferrer.HttpReferrerUrl as HttpReferrer, AnonymousUser.AnonymousUserId as AnonymousUserId, AnonymousUser.HitCount as HitCount,
				Users.UserId as UserId, Users.FullName as FullName, Post.PostId as PostId, Post.Title as PostTitle,
				VisitorLog.VisitingHomePage as VisitingHomePage, VisitorLog.Date as Date,
				IpAddress.CountryCode as CountryCode, IpAddress.Country as Country, IpAddress.Region as Region, IpAddress.City as City
			)" & fromClause & whereSql & " ORDER BY " & arrayToList(orderBy, ", "), params, false,
			{ offset = max(0, int(arguments.skip)), maxresults = min(max(1, int(arguments.take)), min(max(1, int(arguments.maxTake)), 10000)) });
		return { rows: rows, total: val(total) };
	}

	private string function visitorLogFilterSql(required struct filter, required struct columns, required struct params) output="false" hint="Kendo's filter object as an HQL condition for getVisitorLogPage, with bound parameters added to params. Unknown columns and operators are left out." {
		var parts = [];
		var item = "";
		var column = "";
		var name = "";
		var value = "";
		var op = "";
		var logic = (arguments.filter.logic ?: "and") eq "or" ? " OR " : " AND ";
		var nested = "";
		var numberOps = { eq: "=", neq: "<>", gt: ">", gte: ">=", lt: "<", lte: "<=" };
		var dayStart = "";
		if (not structKeyExists(arguments.filter, "filters") or not isArray(arguments.filter.filters)) {
			return "";
		}
		for (item in arguments.filter.filters) {
			if (not isStruct(item)) {
				continue;
			}
			if (structKeyExists(item, "filters")) {
				nested = visitorLogFilterSql(item, arguments.columns, arguments.params);
				if (len(nested)) {
					arrayAppend(parts, nested);
				}
				continue;
			}
			if (not structKeyExists(item, "field") or not structKeyExists(arguments.columns, item.field)) {
				continue;
			}
			column = arguments.columns[item.field];
			op = lCase(item.operator ?: "eq");
			name = "f" & (structCount(arguments.params) + 1);
			// Not item.value ?: "" (2026-10-28): Adobe ColdFusion's ?: treats false as missing, so a Yes/No column's "No" became "" and
			// the filter was dropped - "Bot? is No" showed every visit.
			value = structKeyExists(item, "value") and not isNull(item.value) ? item.value : "";
			if (op eq "isnull") {
				arrayAppend(parts, column.path & " IS NULL");
				continue;
			}
			if (op eq "isnotnull") {
				arrayAppend(parts, column.path & " IS NOT NULL");
				continue;
			}
			switch (column.type) {
				case "string":
					value = lCase(toString(value));
					switch (op) {
						case "eq":
							arrayAppend(parts, "lower(" & column.path & ") = :" & name);
							arguments.params[name] = value;
							break;
						case "neq":
							arrayAppend(parts, "(lower(" & column.path & ") <> :" & name & " OR " & column.path & " IS NULL)");
							arguments.params[name] = value;
							break;
						case "contains":
							arrayAppend(parts, "lower(" & column.path & ") LIKE :" & name);
							arguments.params[name] = "%" & value & "%";
							break;
						case "doesnotcontain":
							arrayAppend(parts, "(lower(" & column.path & ") NOT LIKE :" & name & " OR " & column.path & " IS NULL)");
							arguments.params[name] = "%" & value & "%";
							break;
						case "startswith":
							arrayAppend(parts, "lower(" & column.path & ") LIKE :" & name);
							arguments.params[name] = value & "%";
							break;
						case "endswith":
							arrayAppend(parts, "lower(" & column.path & ") LIKE :" & name);
							arguments.params[name] = "%" & value;
							break;
						case "isempty":
							arrayAppend(parts, "(" & column.path & " = '' OR " & column.path & " IS NULL)");
							break;
						case "isnotempty":
							arrayAppend(parts, "(" & column.path & " #application.sqlNotBlank# AND " & column.path & " IS NOT NULL)");
							break;
					}
					break;
				case "int":
					if (isNumeric(value) and structKeyExists(numberOps, op)) {
						arrayAppend(parts, column.path & " " & numberOps[op] & " :" & name);
						arguments.params[name] = javacast("int", value);
					}
					break;
				case "boolean":
					if (isBoolean(value)) {
						if ((op eq "eq" and value) or (op eq "neq" and not value)) {
							arrayAppend(parts, column.path & " = :" & name);
							arguments.params[name] = true;
						} else {
							// "No" includes the rows where it was never set.
							arrayAppend(parts, "(" & column.path & " = :" & name & " OR " & column.path & " IS NULL)");
							arguments.params[name] = false;
						}
					}
					break;
				case "date":
					// The grid sends the visitor's own time, "yyyy-MM-dd HH:mm:ss" (visitorLog.cfm's parameterMap). "Is equal to" means that day.
					if (isDate(value)) {
						value = parseDateTime(value);
						dayStart = createDate(year(value), month(value), day(value));
						switch (op) {
							case "eq":
								arrayAppend(parts, "(" & column.path & " >= :" & name & "a AND " & column.path & " < :" & name & "b)");
								arguments.params[name & "a"] = dayStart;
								arguments.params[name & "b"] = dateAdd("d", 1, dayStart);
								break;
							case "neq":
								arrayAppend(parts, "(" & column.path & " < :" & name & "a OR " & column.path & " >= :" & name & "b)");
								arguments.params[name & "a"] = dayStart;
								arguments.params[name & "b"] = dateAdd("d", 1, dayStart);
								break;
							case "gt":
								arrayAppend(parts, column.path & " > :" & name);
								arguments.params[name] = value;
								break;
							case "gte":
								arrayAppend(parts, column.path & " >= :" & name);
								arguments.params[name] = value;
								break;
							case "lt":
								arrayAppend(parts, column.path & " < :" & name);
								arguments.params[name] = value;
								break;
							case "lte":
								arrayAppend(parts, column.path & " <= :" & name);
								arguments.params[name] = value;
								break;
						}
					}
					break;
			}
		}
		return arrayLen(parts) ? "(" & arrayToList(parts, logic) & ")" : "";
	}

	public numeric function saveVisitorLog(required string anonymousUserId="", string userId="", string httReferrer="", string knownReferrerId="" hint="The referrer's id when the caller already saved it (visitorTracking.cfm, 2026-10-27), so it isn't looked up again.", string visitingHomePage="false", string postId="") output="false" hint="Gets an anonymous web user and returns the new id." {
		// Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values.
		var AnonymousUserDbObj = "";
		var BlogDbObj = "";
		var HttpReferrerDbObj = "";
		var PostDbObj = "";
		var UserDbObj = "";
		var VisitorLogDbObj = "";
		var httpReferrerId = "";
		var visitorLogId = "";
		param name="visitorLogId" default="0";
		// Save the visitor log. This will always create a new record
		// Load the blog entity.
		BlogDbObj = entityLoadByPk("Blog", 1);
		// Load the anonymous user entity
		if (len(arguments.anonymousUserId)) {
			AnonymousUserDbObj = entityLoadByPk("AnonymousUser", arguments.anonymousUserId);
		}
		// Load the user entity when the userId is passed in
		if (len(arguments.userId)) {
			UserDbObj = entityLoadByPk("Users", arguments.userId);
		}
		// Save the http referrer. This will pass back the id.
		if (isNumeric(arguments.knownReferrerId)) {
			httpReferrerId = arguments.knownReferrerId;
		} else {
			cfinvoke(component=application.blog.visitors, method="saveHttpReferrer", returnVariable="httpReferrerId") {
				cfinvokeargument(name="HttpReferrer", value=CGI.Http_Referer);
				// This is mispelled and adopted as a standard
			}
		}
		// Load the referrer entity if it was passed in. val(): an empty id is no referrer, never an error.
		httpReferrerId = val(httpReferrerId);
		if (httpReferrerId) {
			HttpReferrerDbObj = entityLoadByPk("HttpReferrer", httpReferrerId);
		}
		// Load the post
		if (len(postId)) {
			PostDbObj = entityLoadByPk("Post", arguments.postId);
		}
		try {
			transaction {
				// Create a new entity
				VisitorLogDbObj = entityNew("VisitorLog");
				// Save it
				VisitorLogDbObj.setBlogRef(BlogDbObj);
				if (len(arguments.userId)) {
					VisitorLogDbObj.setUserRef(UserDbObj);
				}
				VisitorLogDbObj.setAnonymousUserRef(AnonymousUserDbObj);
				if (httpReferrerId) {
					VisitorLogDbObj.setHttpReferrerRef(HttpReferrerDbObj);
				}
				VisitorLogDbObj.setVisitingHomePage(arguments.visitingHomePage);
				if (len(postId)) {
					VisitorLogDbObj.setPostRef(PostDbObj);
				}
				VisitorLogDbObj.setDate(variables.blog.blogNow());
				EntitySave(VisitorLogDbObj);
				// Get the new ID
				visitorLogId = VisitorLogDbObj.getVisitorLogId();
			}
		} catch (any cfcatch) {
			// TODO Occasionally, I am having a 'A different object with the same identier value was already associated with the sesion [blog#1]' error here that I am escaping.
			visitorLogId = 0;
		}
		// Return the new id
		return visitorLogId;
	}

	// ************************** Error Logs **************************

	public array function getErrorLog(string errorLogId="", string errorUrl="", string errorType="", string errorEvent="", string errorMessage="", string errorDetail="", string errorLine="", string errorTemplate="", string diagnosticsSent="", string errorStacktrace="", string errorResolved="", string ipAddressId="", string ipAddress="", string isBot="", string httpUserAgent="", string errorDate="", string errorDateLte="" hint="Allows you to get records less than a certain date/time", string errorDateGte="" hint="Allows you to get records greater than a certain date/time") output="false" hint="Gets the error log by a variety of args. This returns a ColdFusion HQL object." {
		// IpAddressId (2026-12-17, owner: clicking an IP address in the Error Log "just refreshes the grid"): the grids link each IP to the
		// Error Log of that IP alone, createAdminInterfaceWindow(59, IpAddressId); without it in the rows they passed undefined.
		// This needs to be limited to the first 10000 rows
		cfquery(name="Data", dbtype="hql", ormoptions={maxresults=10000}) {
			writeOutput(" SELECT
				new Map (
				ErrorLog.ErrorLogId as ErrorLogId,
				AnonymousUser.AnonymousUserId as AnonymousUserId,
				Users.FullName as FullName,
				HttpUserAgent.HttpUserAgentString as HttpUserAgent,
				IpAddress.IpAddressString as IpAddress,
				IpAddress.IpAddressId as IpAddressId,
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
				Users as Users ON AnonymousUser.UserRef.UserId = Users.UserId LEFT OUTER JOIN
				IpAddress as IpAddress ON AnonymousUser.IpAddressRef.IpAddressId = IpAddress.IpAddressId LEFT OUTER JOIN
				HttpUserAgent as HttpUserAgent ON AnonymousUser.HttpUserAgentRef.HttpUserAgentId = HttpUserAgent.HttpUserAgentId RIGHT OUTER JOIN
				ErrorLog as ErrorLog ON AnonymousUser.AnonymousUserId = ErrorLog.AnonymousUserRef.AnonymousUserId
				WHERE 0=0 ");
			if (len(arguments.errorLogId)) {
				writeOutput(" AND ErrorLog.ErrorLogId = ");
				cfqueryparam(value=arguments.errorLogId, cfsqltype="integer");
			}
			if (len(arguments.errorUrl)) {
				writeOutput(" AND ErrorLog.ErrorURL = ");
				cfqueryparam(value=arguments.errorUrl, cfsqltype="varchar");
			}
			if (len(arguments.errorEvent)) {
				writeOutput(" AND ErrorLog.ErrorEvent = ");
				cfqueryparam(value=arguments.errorEvent, cfsqltype="varchar");
			}
			if (len(arguments.errorType)) {
				writeOutput(" AND ErrorLog.ErrorType = ");
				cfqueryparam(value=arguments.errorType, cfsqltype="varchar");
			}
			if (len(arguments.errorMessage)) {
				writeOutput(" AND ErrorLog.ErrorMessage LIKE ");
				cfqueryparam(value="%#arguments.errorMessage#%", cfsqltype="varchar");
			}
			if (len(arguments.errorDetail)) {
				writeOutput(" AND ErrorLog.ErrorDetail LIKE ");
				cfqueryparam(value="%#arguments.errorDetail#%", cfsqltype="varchar");
			}
			if (len(arguments.errorTemplate)) {
				writeOutput(" AND ErrorLog.ErrorTemplate LIKE ");
				cfqueryparam(value="%#arguments.errorTemplate#%", cfsqltype="varchar");
			}
			if (len(arguments.errorLine)) {
				writeOutput(" AND ErrorLog.ErrorLine = ");
				cfqueryparam(value=arguments.errorLine, cfsqltype="varchar");
			}
			if (len(arguments.diagnosticsSent)) {
				writeOutput(" AND ErrorLog.DiagnosticsSent = ");
				cfqueryparam(value=arguments.diagnosticsSent, cfsqltype="bit");
			}
			if (len(arguments.errorResolved)) {
				writeOutput(" AND ErrorLog.Resolved = ");
				cfqueryparam(value=arguments.errorResolved, cfsqltype="bit");
			}
			if (len(arguments.ipAddressId) and isNumeric(arguments.ipAddressId)) {
				writeOutput(" AND IpAddress.IpAddressId = ");
				cfqueryparam(value=arguments.ipAddressId, cfsqltype="integer");
			}
			if (len(arguments.ipAddress)) {
				writeOutput(" AND IpAddress.IpAddressString = ");
				cfqueryparam(value=arguments.ipAddress, cfsqltype="varchar");
			}
			if (len(arguments.httpUserAgent)) {
				writeOutput(" AND HttpUserAgent.HttpUserAgentString = ");
				cfqueryparam(value=arguments.httpUserAgent, cfsqltype="varchar");
			}
			if (len(arguments.isBot)) {
				writeOutput(" AND AnonymousUser.IsBot = ");
				cfqueryparam(value=arguments.isBot, cfsqltype="bit");
			}
			if (len(arguments.errorDateLte)) {
				writeOutput(" AND ErrorLog.Date <= ");
				cfqueryparam(value=arguments.errorDateLte, cfsqltype="timestamp");
			}
			if (len(arguments.errorDateGte)) {
				writeOutput(" AND ErrorLog.Date >= ");
				cfqueryparam(value=arguments.errorDateGte, cfsqltype="timestamp");
			}
			writeOutput(" ORDER BY ErrorLog.Date DESC ");
		}
		if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
		return Data;
	}

	public numeric function saveErrorLog(string errorLogId="", required string errorUrl="", string errorEvent="", string errorType="", string errorMessage="", string errorDetail="", string errorLine="", string errorTemplate="", string errorStacktrace="", boolean autoTimeoutApplied="false" hint="Passed in by Application.cfc's onError when this specific error is the one that just tripped recordDatabaseLockError()'s threshold for this visitor's IP - i.e. this error's IP has just been placed into a temporary timeout. Noted in the email body below so a human doesn't have to go digging to find out the bot was already dealt with automatically.") output="false" hint="Saves global site errors. Used in the onError method in the application component" {
		// Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values.
		var AnonymousUserDbObj = "";
		var ErrorLogDbObj = "";
		var emailBody = "";
		var errorDate = "";
		var errorMessageRecipients = "";
		var errorSignature = "";
		var isNewError = "";
		var knownError = "";
		var matchingError = "";
		var matchingErrors = "";
		var matchingMessage = "";
		var normalizedMessage = "";
		var saveCountNow = "";
		var savedErrorLogId = "";
		var suppressedEmailCount = "";
		var updateErrorCount = "";
		// Set the date
		errorDate = "#dateFormat(variables.blog.blogNow(), 'short')# #timeFormat(now(), 'short')#";
		// The columns of the ErrorLog table have a limited length. A longer value (a long address from a bot, for example) makes the insert fail, and the error handler must never fail.
		arguments.errorUrl = left(arguments.errorUrl, 250);
		arguments.errorEvent = left(arguments.errorEvent, 125);
		arguments.errorType = left(arguments.errorType, 125);
		arguments.errorMessage = left(arguments.errorMessage, 500);
		arguments.errorDetail = left(arguments.errorDetail, 1500);
		arguments.errorTemplate = left(arguments.errorTemplate, 500);
		arguments.errorLine = left(arguments.errorLine, 7);
		// ********************************************************************************************************
		// 	Is this error already known? An error is identified by what went wrong and where (its type, its message and the template and line),
		// 	NOT by the address that was requested and not by the numbers and ids in the message, which are different every time. A known error only
		// 	has its counter raised: no new record is written, no visitor record is saved and no email is sent. This keeps the table and the inbox
		// 	small when a bot, or one broken page, causes the same error thousands of times.
		// *********************************************************************************************************
		normalizedMessage = reReplace(arguments.errorMessage, "[0-9a-fA-F]{8}(-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}", "<id>", "all");
		normalizedMessage = reReplace(normalizedMessage, "[0-9]+", "<n>", "all");
		errorSignature = hash(lCase(arguments.errorType & "|" & normalizedMessage & "|" & arguments.errorTemplate & "|" & arguments.errorLine), "MD5");
		isNewError = true;
		knownError = "";
		savedErrorLogId = "";
		saveCountNow = false;
		if (not len(arguments.errorLogId)) {
			// 1. Is it in the memory of the application?
			lock name="galaxieBlog.errorSignatures" type="exclusive" timeout="10" {
				if (not structKeyExists(application, "errorSignatures") or structCount(application.errorSignatures) gt 1000) {
					application.errorSignatures = structNew();
				}
				if (structKeyExists(application.errorSignatures, errorSignature)) {
					knownError = application.errorSignatures[errorSignature];
					knownError.count = knownError.count + 1;
					isNewError = false;
					// The counter is written to the table at most once a minute for each error.
					if (dateDiff("n", knownError.lastSaved, now()) gte 1) {
						knownError.lastSaved = now();
						saveCountNow = true;
					}
				}
			}
			// 2. Not in memory (the application was restarted, for example). Is it in the table? Only errors that have not been marked as resolved count.
			if (isNewError) {
				try {
					cfquery(name="matchingErrors", dbtype="hql", ormoptions={maxresults=50}) {
						writeOutput(" SELECT new Map (
							ErrorLog.ErrorLogId as ErrorLogId,
							ErrorLog.ErrorMessage as ErrorMessage,
							ErrorLog.NumErrors as NumErrors
							)
							FROM ErrorLog as ErrorLog
							WHERE ErrorLog.ErrorType = ");
						cfqueryparam(value=arguments.errorType, cfsqltype="varchar");
						writeOutput(" AND ErrorLog.ErrorTemplate = ");
						cfqueryparam(value=arguments.errorTemplate, cfsqltype="varchar");
						writeOutput(" AND ErrorLog.ErrorLine = ");
						cfqueryparam(value=arguments.errorLine, cfsqltype="varchar");
						writeOutput(" AND (ErrorLog.Resolved = ");
						cfqueryparam(value="0", cfsqltype="bit");
						writeOutput(" OR ErrorLog.Resolved IS NULL)
							ORDER BY ErrorLog.Date DESC ");
					}
					if (application.oracleEmptyText ?: false) { matchingErrors = application.emptyTextObj.fix(matchingErrors); }
					for (matchingError in matchingErrors) {
						matchingMessage = reReplace(matchingError["ErrorMessage"], "[0-9a-fA-F]{8}(-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}", "<id>", "all");
						matchingMessage = reReplace(matchingMessage, "[0-9]+", "<n>", "all");
						if (matchingMessage eq normalizedMessage) {
							knownError = { errorLogId: matchingError["ErrorLogId"], count: matchingError["NumErrors"] + 1, lastSaved: now() };
							lock name="galaxieBlog.errorSignatures" type="exclusive" timeout="10" {
								application.errorSignatures[errorSignature] = knownError;
							}
							isNewError = false;
							saveCountNow = true;
							break;
						}
					}
				} catch (any cfcatch) {
				}
			}
			// Write the counter of a known error. This is one small update, it does not load the record.
			if (not isNewError and saveCountNow and isStruct(knownError) and len(knownError.errorLogId)) {
				try {
					cfquery(name="updateErrorCount", dbtype="hql") {
						writeOutput(" UPDATE ErrorLog as ErrorLog
							SET ErrorLog.NumErrors = ");
						cfqueryparam(value=knownError.count, cfsqltype="integer");
						writeOutput(" ,
							ErrorLog.Date = ");
						cfqueryparam(value=blogNow(), cfsqltype="cf_sql_timestamp");
						writeOutput(" WHERE ErrorLog.ErrorLogId = ");
						cfqueryparam(value=knownError.errorLogId, cfsqltype="integer");
					}
				} catch (any cfcatch) {
				}
			}
		}
		// With the nightly summary (2026-10-18), a burst of errors - the site may be down - still sends one email right away.
		try {
			if (application.sendDiagnostics and variables.blog.errorEmailMode() eq "daily" and variables.blog.getErrorDigest().isBurst()) {
				variables.blog.getErrorDigest().sendBurstAlert(arguments.errorMessage, arguments.errorUrl);
			}
		} catch (any cfcatch) {
		}
		// Admin notifications (2026-11-16, owner): counted here, every time, so repeats are counted too; bot probes are left out.
		try {
			if (not isBotErrorSafe(arguments.errorMessage, arguments.errorType)) {
				noteErrorForAdmins(errorSignature, arguments.errorMessage);
			}
		} catch (any cfcatch) {
		}
		// A known error is done here. The email is only for new errors.
		if (not isNewError) {
			return 1;
		}
		// ********************************************************************************************************
		// 	Save the new error to the db. This must never raise an error of its own.
		// *********************************************************************************************************
		try {
			// Save the annonymous user. This will return an anonymous user object
			cfinvoke(component=application.blog.visitors, method="saveAnonymousUser", returnVariable="AnonymousUserDbObj") {
				cfinvokeargument(name="ipAddress", value=application.blog.getIpAddress());
				cfinvokeargument(name="httpUserAgent", value=CGI.Http_User_Agent);
			}
		} catch (any cfcatch) {
		}
		try {
			transaction {
				// Load the error object when a record was passed in, otherwise this is a new record
				if (len(arguments.errorLogId)) {
					ErrorLogDbObj = entityLoadByPK("ErrorLog", arguments.errorLogId);
				} else {
					ErrorLogDbObj = entityNew("ErrorLog");
				}
				if (isObject(AnonymousUserDbObj)) {
					ErrorLogDbObj.setAnonymousUserRef(AnonymousUserDbObj);
				}
				ErrorLogDbObj.setErrorURL(arguments.errorUrl);
				ErrorLogDbObj.setErrorEvent(arguments.errorEvent);
				ErrorLogDbObj.setErrorType(arguments.errorType);
				ErrorLogDbObj.setErrorMessage(arguments.errorMessage);
				ErrorLogDbObj.setErrorDetail(arguments.errorDetail);
				ErrorLogDbObj.setErrorLine(arguments.errorLine);
				ErrorLogDbObj.setErrorTemplate(arguments.errorTemplate);
				ErrorLogDbObj.setDiagnosticsSent(application.sendDiagnostics);
				ErrorLogDbObj.setStacktrace(arguments.errorStacktrace);
				ErrorLogDbObj.setDate(errorDate);
				ErrorLogDbObj.setNumErrors(1);
				EntitySave(ErrorLogDbObj);
			}
			savedErrorLogId = ErrorLogDbObj.getErrorLogId();
		} catch (any cfcatch) {
		}
		// Remember this error, also when it could not be saved, so that a database problem does not turn into a storm of retries and emails.
		if (not len(arguments.errorLogId)) {
			lock name="galaxieBlog.errorSignatures" type="exclusive" timeout="10" {
				application.errorSignatures[errorSignature] = { errorLogId: savedErrorLogId, count: 1, lastSaved: now() };
			}
		}
		// ********************************************************************************************************
		// 	Send email to the blog owner and developer.
		// 	I will only send email if this is a new error. I don't want to spam everyone
		// 	Do not send any form values via email as they may contain sensitive login information
		// *********************************************************************************************************
		// A new kind of error: the admin home's Up next notices it at its next check (AdminHome.cfc changed, 2026-10-28).
		if (isNewError) {
			try {
				variables.blog.getAdminHome().changed();
			} catch (any cfcatch) {
			}
		}
		// Only in 'Right away' mode (2026-10-18). With the nightly summary (the default), new errors are in tonight's email - see models/ErrorDigest.cfc.
		if (isNewError and application.sendDiagnostics and variables.blog.errorEmailMode() eq "immediate" and application.blog.visitors.shouldSendErrorEmail()) {
			// cfif !arrayLen(getErrorLog) and !arrayLen(previousRecordsWithinPreviousMinute) and application.sendDiagnostics
			// How many emails the rate limiter above has silently dropped since the last one we actually sent. Fetching (and resetting) this here, right before building the email, means it gets reported exactly once per email rather than lost or repeated.
			suppressedEmailCount = application.blog.visitors.getAndClearSuppressedErrorEmailCount();
			savecontent variable="errorString" {
				writeOutput("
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
				");
				if (arguments.autoTimeoutApplied) {
					writeOutput("
				<hr>
				<strong>This visitor's IP (#application.blog.getIpAddress()#) has just been automatically placed into a #application.dbLockTimeoutDurationMinutes#-minute timeout</strong> after causing #application.dbLockTimeoutThreshold# or more database lock errors within #application.dbLockTimeoutWindowSeconds# seconds. No action is required - further requests from this IP will be blocked for the duration of the timeout, and it won't generate more emails or ErrorLog rows while timed out.
				");
				}
				if (suppressedEmailCount gt 0) {
					writeOutput("
				<hr>
				#suppressedEmailCount# additional error email(s) were suppressed by the rate limiter (max #application.errorEmailMaxPerWindow# per #application.errorEmailWindowSeconds# seconds) since the last one sent. Check the Error Log admin grid for the full list.
				");
				}
				if (len(arguments.errorStacktrace)) {
					writeOutput("
				<hr>
				Stacktrace:<br/>
				#errorStacktrace#
				");
				}
			}
			// The recipients: the blog owner, and the developer address (galaxie.ini.cfm developerEmail) only when the owner has ticked
			// "Send a copy to Galaxie Blog's developer" in Blog Options (2026-11-04, off unless ticked), and never for a request that looks
			// like a bot probing for files that don't exist (ErrorDigest.cfc isBotError). Empty addresses are left out.
			errorMessageRecipients = "";
			if (len(trim(application.BlogDbObj.getBlogEmail()))) {
				errorMessageRecipients = listAppend(errorMessageRecipients, trim(application.BlogDbObj.getBlogEmail()));
			}
			if (variables.blog.developerCopyOn() and not isBotErrorSafe(arguments.errorMessage, arguments.errorType)
				and len(trim(application.developerEmailAddress)) and not listFindNoCase(errorMessageRecipients, trim(application.developerEmailAddress))) {
				errorMessageRecipients = listAppend(errorMessageRecipients, trim(application.developerEmailAddress));
			}
			// An error in the error email must never become a new error
			try {
				// mail() stops the request when the blog email address has not been set up yet
				if (len(errorMessageRecipients) and len(trim(application.BlogDbObj.getBlogEmail()))) {
					// Render the email body
					cfinvoke(component=RendererObj, method="renderEmail", returnvariable="emailBody") {
						cfinvokeargument(name="email", value=errorMessageRecipients);
						cfinvokeargument(name="emailTitle", value="Galaxie Blog Error - #errorMessage#");
						cfinvokeargument(name="emailTitleLink", value=errorUrl);
						cfinvokeargument(name="emailBody", value=errorString);
					}
					// Send it
					UtilsObj.mail(
				to=errorMessageRecipients,
				subject="New Galaxie Blog Error",
				body=emailBody);
				}
			} catch (any cfcatch) {
			}
		}
		return 1;
	}

	// Error notifications for admins (2026-11-16, owner): errors come in floods (bots crawling every theme...), so they're counted in
	// memory and told at most once every 5 minutes: how many, how many different ones, and the newest. The first one is told at once;
	// ones that come during the 5 minutes are told when they're up (flushErrorNotice, from the Live Updates check), so none is left
	// waiting for a next error.
	private void function noteErrorForAdmins(required string signature, required string message) output="false" {
		lock name="galaxieBlog.errorNotice" type="exclusive" timeout="2" throwontimeout="false" {
			if (not structKeyExists(application, "galaxieErrorNotice")) {
				application.galaxieErrorNotice = { count: 0, kinds: {}, latest: "", lastTold: dateAdd("n", -10, now()) };
			}
			application.galaxieErrorNotice.count = application.galaxieErrorNotice.count + 1;
			application.galaxieErrorNotice.kinds[arguments.signature] = true;
			application.galaxieErrorNotice.latest = left(reReplace(arguments.message, "\s+", " ", "all"), 200);
		}
		flushErrorNotice();
	}

	public void function flushErrorNotice() output="false" hint="Tells admins about the errors counted since the last notice, when there are any and 5 minutes have passed (noteErrorForAdmins). Called on each error and by the Live Updates check (api/pulse.cfm). Cheap when there's nothing to tell." {
		var notice = {};
		if (not structKeyExists(application, "galaxieErrorNotice") or application.galaxieErrorNotice.count eq 0
			or dateDiff("s", application.galaxieErrorNotice.lastTold, now()) lt 300) {
			return;
		}
		lock name="galaxieBlog.errorNotice" type="exclusive" timeout="2" throwontimeout="false" {
			if (application.galaxieErrorNotice.count gt 0 and dateDiff("s", application.galaxieErrorNotice.lastTold, now()) ge 300) {
				notice = { "kind": "errors", "count": application.galaxieErrorNotice.count,
					"kinds": structCount(application.galaxieErrorNotice.kinds), "latest": application.galaxieErrorNotice.latest };
				application.galaxieErrorNotice = { count: 0, kinds: {}, latest: "", lastTold: now() };
			}
		}
		if (not structIsEmpty(notice)) {
			adminActivity(notice, true);
		}
	}

	private boolean function isBotErrorSafe(required string message, string type="") output="false" hint="ErrorDigest.cfc isBotError, and true (treat it as a bot: no copy to the developer) if the error summary kept in memory is an older copy without it." {
		try {
			return variables.blog.getErrorDigest().isBotError(arguments.message, arguments.type);
		} catch (any cfcatch) {
			return true;
		}
	}

	public void function adminActivity(required struct data, boolean evenForAdmins="false" hint="Also when an admin did it (a post's email: they want to know it went out).") output="false" hint="Tells signed-in admins about something a visitor just did (2026-11-16, owner: new comments and subscribers): a change on the admin:activity live-update channel, which their open pages show as a notification (includes/templates/tailEndScripts.cfm). Not for what an admin does themselves. Never stops the caller." {
		try {
			if (arguments.evenForAdmins or not application.Udf.isLoggedIn()) {
				variables.blog.getPulse().touch("admin:activity", arguments.data);
				// The Notification Log (window 128, 2026-11-16, owner).
				variables.blog.getNotificationLog().addForAdmins(arguments.data);
			}
		} catch (any cfcatch) {
		}
		// Webhooks (2026-11-23, owner): the same notification as an event, whoever caused it (noticeEvent).
		announceNotice(arguments.data);
	}

	// The event each admin notification kind becomes (2026-11-23). Kinds not here send no event: "comment" (Comments.cfc already
	// announces comment.added), "cfblogs", and "webhookFailing" (a webhook about webhooks failing would only fail too). Errors come
	// at most once every 5 minutes, as a count and the newest message (flushErrorNotice); never a stack trace.
	public string function noticeEvent(required string kind) output="false" hint="The event name for an admin notification kind, or an empty string." {
		var events = { "follow": "post.followed", "subscriber": "subscriber.added", "postEmail": "post.emailed",
			"accessRequest": "access.requested", "booking": "booking.made", "signup": "rsvp.made", "order": "order.paid",
			"form": "form.submitted", "errors": "error.summary" };
		return structKeyExists(events, arguments.kind) ? events[arguments.kind] : "";
	}

	private void function announceNotice(required struct data) output="false" hint="Announces an admin notification as an event: its fields, plus the title and message the admin sees. Never stops the caller." {
		var eventName = "";
		var eventData = {};
		var key = "";
		var words = {};
		try {
			eventName = noticeEvent(toString(arguments.data.kind ?: ""));
			if (not len(eventName)) {
				return;
			}
			for (key in arguments.data) {
				if (key neq "kind") {
					eventData[key] = arguments.data[key];
				}
			}
			words = variables.blog.getNotificationLog().adminWordsFor(arguments.data);
			eventData["title"] = words.title;
			eventData["message"] = words.message;
			announce(eventName, eventData);
		} catch (any cfcatch) {
		}
	}

	public struct function getLiveUpdates() output="false" hint="The Live Updates settings in Blog Options (2026-11-07): { on, seconds } - whether pages check for changes (new comments now, notifications later), and how often. On, every 30 seconds, unless changed. Read once and kept in application.galaxieLiveUpdates; Blog Options clears it when saved." {
		var settings = "";
		if (structKeyExists(application, "galaxieLiveUpdates")) {
			return application.galaxieLiveUpdates;
		}
		settings = { on: true, seconds: 30 };
		try {
			settings.on = application.events.getSetting(0, "liveUpdates", "1") neq "0";
			settings.seconds = val(application.events.getSetting(0, "liveUpdatesSeconds", "30"));
		} catch (any cfcatch) {
		}
		settings.seconds = max(10, min(600, settings.seconds gt 0 ? settings.seconds : 30));
		application.galaxieLiveUpdates = settings;
		return settings;
	}

	// ************************** Search Query **************************

	public array function getSearchQuery(string anonymousUserId="", string searchQueryId="", string searchQuery="", string fullName="", string ipAddress="", string httpUserAgent="", string date="") output="false" hint="Gets the search queries by a variety of args. This returns a ColdFusion HQL object." {
		// This needs to be limited to the first 10000 rows
		cfquery(name="Data", dbtype="hql", ormoptions={maxresults=10000}) {
			writeOutput(" SELECT
				new Map (
				AnonymousUser.AnonymousUserId as AnonymousUserId,
				SearchQuery.SearchQueryId as SearchQueryId,
				Users.FullName as FullName,
				SearchQuery.SearchQueryString as SearchQuery,
				HttpUserAgent.HttpUserAgentString as HttpUserAgent,
				IpAddress.IpAddressString as IpAddress,
				SearchQuery.Date as Date
				)
				FROM
				AnonymousUser as AnonymousUser LEFT OUTER JOIN
				HttpUserAgent as HttpUserAgent ON AnonymousUser.HttpUserAgentRef.HttpUserAgentId = HttpUserAgent.HttpUserAgentId LEFT OUTER JOIN
				IpAddress as IpAddress ON AnonymousUser.IpAddressRef.IpAddressId = IpAddress.IpAddressId LEFT OUTER JOIN
				Users as Users ON AnonymousUser.UserRef.UserId = Users.UserId RIGHT OUTER JOIN
				SearchQuery as SearchQuery ON AnonymousUser.AnonymousUserId = SearchQuery.AnonymousUserRef.AnonymousUserId
				WHERE 0=0 ");
			if (len(arguments.anonymousUserId)) {
				writeOutput(" AND AnonymousUser.AnonymousUserId = ");
				cfqueryparam(value=arguments.searchQueryId, cfsqltype="integer");
			}
			if (len(arguments.searchQueryId)) {
				writeOutput(" AND SearchQuery.SearchQueryId = ");
				cfqueryparam(value=arguments.searchQueryId, cfsqltype="integer");
			}
			if (len(arguments.searchQuery)) {
				writeOutput(" AND SearchQuery.SearchQueryString = ");
				cfqueryparam(value=arguments.searchQuery, cfsqltype="varchar");
			}
			if (len(arguments.fullName)) {
				writeOutput(" AND Users.FullName = ");
				cfqueryparam(value=arguments.fullName, cfsqltype="varchar");
			}
			if (len(arguments.ipAddress)) {
				writeOutput(" AND IpAddress.IpAddressString = ");
				cfqueryparam(value=arguments.ipAddress, cfsqltype="varchar");
			}
			if (len(arguments.httpUserAgent)) {
				writeOutput(" AND HttpUserAgent.HttpUserAgentString = ");
				cfqueryparam(value=arguments.httpUserAgent, cfsqltype="varchar");
			}
			writeOutput(" ORDER BY SearchQuery.Date DESC ");
		}
		if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
		return Data;
	}

	public numeric function cleanUpLogs(numeric secondsBudget="20" hint="Stop starting new batches after this many seconds.", numeric batchSize="500") output="false" hint="Deletes log records that fall outside of the log retention periods (Blog Options). 2026-10-23 rewrite: it deletes in small batches, each its own short statement, oldest-dependent first, and stops after a time budget, so it never holds the database for long (the old version deleted everything in one statement each, and on a large log every page of every blog on the server waited behind it). What is left over is deleted on the next run. Returns the number of rows deleted." {
		var deadline = dateAdd("s", arguments.secondsBudget, now());
		var deleted = 0;
		var summarizedBefore = "";
		// The first of the month, as before: the visitor log keeps whole months.
		var visitorLogRetentionDate = dateAdd("m", -application.monthsToRetainVisitorLog, now());
		var adminLogRetentionDate = dateAdd("m", -application.monthsToRetainAdminLog, now());
		visitorLogRetentionDate = createDateTime(year(visitorLogRetentionDate), month(visitorLogRetentionDate), 1, 0, 0, 0);
		/* Statistics (2026-12-17): the days about to go are added up into the daily summary first (StatDaily, models/services/Statistics.cfc),
		so the charts keep them. A day that isn't added up yet (the first run has the whole log to do) is kept until it is. */
		try {
			application.blog.getStatistics().rollUp(min(30, arguments.secondsBudget));
			summarizedBefore = application.blog.getStatistics().summarizedBefore();
			if (isDate(summarizedBefore) and dateCompare(summarizedBefore, visitorLogRetentionDate) lte 0) {
				visitorLogRetentionDate = dateAdd("s", -1, summarizedBefore);
			}
		} catch (any statisticsError) {
			// The log tidy goes on as before: a visitor log that grows without end slowed every page (2026-10-27).
			cflog(file="galaxieBlogErrors", type="warning", text=(request.galaxieLogSite ?: "") & "Statistics: the daily summary could not be added up before the log tidy: #statisticsError.message#");
		}
		adminLogRetentionDate = createDateTime(year(adminLogRetentionDate), month(adminLogRetentionDate), 1, 0, 0, 0);
		// 1. Old visits. Nothing points at a visit, so these can go first; then the referrers, visitors, addresses and browsers
		// they pointed at may be free.
		deleted += deleteLogBatches("VisitorLog", "VisitorLogId", "e.Date <= :before", { before = visitorLogRetentionDate }, arguments.batchSize, deadline);
		// Visitor paths (2026-12-20): the page addresses of those visits, and the masking of old IP addresses when it is set.
		try {
			deleted += application.blog.getVisitorPaths().tidy(visitorLogRetentionDate, arguments.batchSize, deadline);
		} catch (any pathsError) {
			cflog(file="galaxieBlogErrors", type="warning", text=(request.galaxieLogSite ?: "") & "Visitor paths: the tidy did not run: #pathsError.message#");
		}
		// 2. The admin and error logs.
		deleted += deleteLogBatches("AdminLog", "AdminLogId", "e.Date <= :before", { before = adminLogRetentionDate }, arguments.batchSize, deadline);
		deleted += deleteLogBatches("ErrorLog", "ErrorLogId", "e.Date <= :before", { before = adminLogRetentionDate }, arguments.batchSize, deadline);
		// 3. Referring addresses no visit uses any more.
		deleted += deleteLogBatches("HttpReferrer", "HttpReferrerId",
			"e.Date < :before AND NOT EXISTS (SELECT 1 FROM VisitorLog v WHERE v.HttpReferrerRef = e)", { before = visitorLogRetentionDate }, arguments.batchSize, deadline);
		// 4. Old anonymous visitors that nothing refers to: no visit, admin log entry, reaction, error, subscriber, search or read
		// marker uses them. (The old version kept the admin log and reaction ones in lists; these checks do the same without the lists.)
		deleted += deleteLogBatches("AnonymousUser", "AnonymousUserId",
			"e.Date <= :before
			 AND NOT EXISTS (SELECT 1 FROM VisitorLog v WHERE v.AnonymousUserRef = e)
			 AND NOT EXISTS (SELECT 1 FROM AdminLog a WHERE a.AnonymousUserRef = e)
			 AND NOT EXISTS (SELECT 1 FROM PostRating r WHERE r.AnonymousUserRef = e)
			 AND NOT EXISTS (SELECT 1 FROM ErrorLog x WHERE x.AnonymousUserRef = e)
			 AND NOT EXISTS (SELECT 1 FROM Subscriber s WHERE s.AnonymousUserRef = e)
			 AND NOT EXISTS (SELECT 1 FROM SearchQuery q WHERE q.AnonymousUserRef = e)
			 AND NOT EXISTS (SELECT 1 FROM PostRead pr WHERE pr.AnonymousUserRef = e)
			 AND NOT EXISTS (SELECT 1 FROM CommentRead cr WHERE cr.AnonymousUserRef = e)", { before = visitorLogRetentionDate }, arguments.batchSize, deadline);
		// 5. Addresses and browsers no remaining visitor uses.
		deleted += deleteLogBatches("IpAddress", "IpAddressId",
			"e.Date <= :before AND NOT EXISTS (SELECT 1 FROM AnonymousUser u WHERE u.IpAddressRef = e)", { before = visitorLogRetentionDate }, arguments.batchSize, deadline);
		deleted += deleteLogBatches("HttpUserAgent", "HttpUserAgentId",
			"e.Date <= :before AND NOT EXISTS (SELECT 1 FROM AnonymousUser u WHERE u.HttpUserAgentRef = e)", { before = visitorLogRetentionDate }, arguments.batchSize, deadline);
		return deleted;
	}

	private numeric function deleteLogBatches(required string entityName, required string idName, required string whereHql hint="Uses the alias e.", required struct params, required numeric batchSize, required date deadline) output="false" hint="Deletes the rows of one log table that match a condition, a batch at a time (find up to batchSize ids, then delete just those), until none are left or the deadline passes. Each statement is short, so other requests are never kept waiting for long. A batch that fails (eg. a row something else still refers to) stops this table for this run and is logged; tidying the logs must never break anything." {
		var ids = [];
		var total = 0;
		try {
			while (dateCompare(now(), arguments.deadline) lt 0) {
				ids = ormExecuteQuery("SELECT e.#arguments.idName# FROM #arguments.entityName# e WHERE #arguments.whereHql#", arguments.params, false, { maxresults = arguments.batchSize });
				if (not arrayLen(ids)) {
					break;
				}
				ormExecuteQuery("DELETE FROM #arguments.entityName# WHERE #arguments.idName# IN (:ids)", { ids = ids });
				total += arrayLen(ids);
				if (arrayLen(ids) lt arguments.batchSize) {
					break;
				}
			}
		} catch (any cfcatch) {
			cflog(file="galaxieBlogErrors", type="warning", text=(request.galaxieLogSite ?: "") & "cleanUpLogs: #arguments.entityName# stopped after #total# rows: #cfcatch.message#");
		}
		return total;
	}

	// ************************** Anonymous Users **************************
	// Note: this table can store a bunch of other data, such as the time-zone, language, etc, however, I am only trying to get the IP and user agent to see who views certain posts and made comments. You can easilly use google analytics or another software if you want better user tracking here.
	public array function getAnonymousUser(string anonymousUserId="", string ipAddressId="", string ipAddress="", string httpUserAgentId="", string httpUserAgent="", string isBot="") output="false" hint="Gets an anonymous web user and returns a HQL array." {
		var Data = "[]";
		// Looking a visitor up by IP address and browser (2026-10-27): every page view of a visitor without the gauid cookie - almost
		// every bot - does this. The query below starts FROM VisitorLog and joins six tables, so it read through the visit log each time
		// and got slower as the log grew (galaxieblog.org: visitor tracking went from 0.4 to 2.2 seconds a page in one day). The visitor is
		// an AnonymousUser row, so look there directly. Same columns back; the newest matching visitor.
		if (len(arguments.ipAddress) and len(arguments.httpUserAgent) and not len(arguments.anonymousUserId) and not len(arguments.ipAddressId) and not len(arguments.httpUserAgentId) and not len(arguments.isBot)) {
			cfquery(name="Data", dbtype="hql", ormoptions={maxresults=1}) {
				writeOutput(" SELECT new Map (
					AnonymousUser.AnonymousUserId as AnonymousUserId,
					Users.UserId as UserId,
					Users.FullName as FullName,
					IpAddress.IpAddressId as IpAddressId,
					IpAddress.IpAddressString as IpAddress,
					IpAddress.Ban as IpBanned,
					HttpUserAgent.HttpUserAgentId as HttpUserAgentId,
					HttpUserAgent.HttpUserAgentString as HttpUserAgent,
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
					WHERE IpAddress.IpAddressString = ");
				cfqueryparam(value=arguments.ipAddress, cfsqltype="varchar");
				writeOutput(" AND HttpUserAgent.HttpUserAgentString = ");
				cfqueryparam(value=left(arguments.httpUserAgent, 500), cfsqltype="varchar");
				writeOutput(" ORDER BY AnonymousUser.AnonymousUserId DESC ");
			}
			if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
			return Data;
		}
		// Note: the following query does not work with cfqueryparam. I get an invalid integer message no matter what I do (and this is typical of some ORM queries). It is not a security issue here as I am checking to see if it is a siple numeric value
		cfquery(name="Data", dbtype="hql", ormoptions={maxresults=1}) {
			writeOutput(" SELECT new Map (
				AnonymousUser.AnonymousUserId as AnonymousUserId,
				Users.UserId as UserId,
				Users.FullName as FullName,
				IpAddress.IpAddressId as IpAddressId,
				IpAddress.IpAddressString as IpAddress,
				IpAddress.Ban as IpBanned,
				HttpUserAgent.HttpUserAgentId as HttpUserAgentId,
				HttpUserAgent.HttpUserAgentString as HttpUserAgent,
				HttpUserAgent.Ban as UserAgentBanned,
				AnonymousUser.IsBot as IsBot,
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
				LEFT OUTER JOIN VisitorLog.PostRef as Post ");
			writeOutput(" LEFT OUTER JOIN VisitorLog.UserRef as Users
				WHERE
				0=0 ");
			if (len(arguments.anonymousUserId) and isNumeric(arguments.anonymousUserId)) {
				writeOutput(" AND AnonymousUser.AnonymousUserId = #arguments.anonymousUserId# ");
			}
			if (len(arguments.ipAddressId) and isNumeric(arguments.ipAddressId)) {
				writeOutput(" AND IpAddress.IpAddressId = #arguments.ipAddressId# ");
			}
			if (len(arguments.ipAddress)) {
				writeOutput(" AND IpAddress.IpAddressString = ");
				cfqueryparam(value=arguments.ipAddress, cfsqltype="varchar");
			}
			if (len(arguments.httpUserAgentId) and isNumeric(arguments.httpUserAgentId)) {
				writeOutput(" AND HttpUserAgent.HttpUserAgentId = #arguments.httpUserAgentId# ");
			}
			if (len(arguments.httpUserAgent)) {
				writeOutput(" AND HttpUserAgent.HttpUserAgentString = ");
				cfqueryparam(value=arguments.HttpUserAgent, cfsqltype="varchar");
			}
			if (len(arguments.isBot)) {
				writeOutput(" AND AnonymousUser.IsBot = ");
				cfqueryparam(value=arguments.isBot, cfsqltype="bit");
			}
		}
		if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
		return Data;
	}

	public array function getVisitedPosts(string userId="", string anonymousUserId="", string ipAddressId="", string ipAddress="", string httpUserAgentId="", string httpUserAgent="") output="false" hint="Gets an anonymous web user and returns a HQL array." {
		var Data = "[]";
		// This is nearly identical to the getVisitorLog query, however, it limits records to users visiting the home or a blog post.
		cfquery(name="Data", dbtype="hql", ormoptions={maxresults=10000}) {
			writeOutput(" SELECT DISTINCT new Map (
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
				LEFT OUTER JOIN VisitorLog.PostRef as Post ");
			writeOutput(" LEFT OUTER JOIN VisitorLog.UserRef as Users
				WHERE 0=0 ");
			if (len(arguments.anonymousUserId) and isNumeric(arguments.anonymousUserId)) {
				writeOutput(" AND AnonymousUser.AnonymousUserId = #arguments.anonymousUserId# ");
			}
			if (len(arguments.ipAddressId) and isNumeric(arguments.ipAddressId)) {
				writeOutput(" AND VisitorLog.AnonymousUserRef.AnonymousUserId = #arguments.ipAddressId# ");
			}
			if (len(arguments.httpUserAgentId) and isNumeric(arguments.httpUserAgentId)) {
				writeOutput(" AND VisitorLog.AnonymousUserRef.HttpUserAgentRef.HttpUserAgentId = #arguments.httpUserAgentId# ");
			}
			if (len(arguments.ipAddress)) {
				writeOutput(" AND AnonymousUser.IpAddressRef.IpAddressString = ");
				cfqueryparam(value=arguments.ipAddress, cfsqltype="varchar");
			}
			if (len(arguments.httpUserAgent)) {
				writeOutput(" AND AnonymousUser.HttpUserAgentRef.HttpUserAgentString LIKE ");
				cfqueryparam(value="%#arguments.httpUserAgent#%", cfsqltype="varchar");
			}
			writeOutput(" AND (VisitorLog.PostRef is not null or VisitorLog.VisitingHomePage IS NOT NULL)
				ORDER BY VisitorLog.Date DESC ");
		}
		if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
		return Data;
	}

	// Save the anonymous user
	public any function saveAnonymousUser(string anonymousUserId="", string userId="", string ipAddress="", string httpUserAgent="", string httpReferrer="", string ScreenWidth="9999", string ScreenHeight="9999") output="false" hint="Saves an anonymous web user and returns the anonymous user entity back to the client." {
		// Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values.
		var AnonymousUserDbObj = "";
		var BlogDbObj = "";
		var HttpReferrerDbObj = "";
		var HttpUserAgentDbObj = "";
		var IpAddressDbObj = "";
		var UserDbObj = "";
		var anonymousUser = "";
		// The columns are 500 long (the ip address is checked in getIpAddress). A longer value, from a scanner for example, made saving the visitor fail.
		arguments.httpUserAgent = left(arguments.httpUserAgent, 500);
		arguments.httpReferrer = left(arguments.httpReferrer, 500);
		var hitCount = "";
		var httpReferrerId = "";
		var httpUserAgentId = "";
		var ipAddressId = "";
		param name="httpUserAgentId" default="0";
		// Get the user. This will return a query object.
		cfinvoke(component=application.blog.visitors, method="getAnonymousUser", returnVariable="anonymousUser") {
			if (len(arguments.anonymousUserId)) {
				cfinvokeargument(name="anonymousUserId", value=arguments.anonymousUserId);
			}
			if (len(arguments.ipAddress)) {
				cfinvokeargument(name="ipAddress", value=arguments.ipAddress);
			}
			if (len(arguments.httpUserAgent)) {
				cfinvokeargument(name="httpUserAgent", value=arguments.httpUserAgent);
			}
		}
		// Load the userDbObj if there is a userId
		if (len(arguments.userId)) {
			UserDbObj = entityLoadByPk("Users", arguments.userId);
		}
		if (not arrayLen(anonymousUser)) {
			// Get or save the IP Address Id
			cfinvoke(component=application.blog.visitors, method="saveIpAddress", returnVariable="ipAddressId") {
				cfinvokeargument(name="ipAddress", value=arguments.ipAddress);
			}
			// saveIpAddress returns the text IP Error when it could not save the address. There is no visitor to save then, and loading it as an id raised an error on every page.
			if (not isNumeric(ipAddressId)) {
				return "";
			}
			// Load the Ip Address entity
			IpAddressDbObj = entityLoadByPK("IpAddress", ipAddressId);
			// Get or save the http remote agent
			cfinvoke(component=application.blog.visitors, method="saveHttpUserAgent", returnVariable="httpUserAgentId") {
				cfinvokeargument(name="httpUserAgent", value=arguments.httpUserAgent);
			}
			// Load the http referrer entity
			HttpUserAgentDbObj = entityLoadByPK("HttpUserAgent", httpUserAgentId);
			// Get or save the http referrer
			cfinvoke(component=application.blog.visitors, method="saveHttpReferrer", returnVariable="httpReferrerId") {
				cfinvokeargument(name="httpReferrer", value=arguments.httpReferrer);
			}
			// Load the http referrer entity
			// A visitor without a referrer (a direct visit) has no referrer id
			if (isNumeric(httpReferrerId) and httpReferrerId gt 0) {
				HttpReferrerDbObj = entityLoadByPK("HttpReferrer", httpReferrerId);
			}
			// Load the blog entity.
			BlogDbObj = entityLoadByPk("Blog", 1);
			// Note: this occassionally fails with a 'Error: A different object with the same identifier value was already associated with the session : [AnonymousUser#xxx]' message so it is important to keep this in a try block
			try {
				transaction {
					// Create a new entity
					AnonymousUserDbObj = entityNew("AnonymousUser");
					// Save it
					AnonymousUserDbObj.setBlogRef(BlogDbObj);
					// Save the userId if it exists
					if (len(arguments.userId) and isDefined("UserDbObj")) {
						AnonymousUserDbObj.setUserRef(UserDbObj);
					}
					AnonymousUserDbObj.setIpAddressRef(IpAddressDbObj);
					AnonymousUserDbObj.setHttpUserAgentRef(HttpUserAgentDbObj);
					AnonymousUserDbObj.setIsBot(variables.blog.isBot());
					AnonymousUserDbObj.setScreenWidth(arguments.screenWidth);
					AnonymousUserDbObj.setScreenHeight(arguments.screenHeight);
					AnonymousUserDbObj.setHitCount(1);
					AnonymousUserDbObj.setDate(variables.blog.blogNow());
					EntitySave(AnonymousUserDbObj);
					// Get the new Ip Address ID
					anonymousUserId = AnonymousUserDbObj.getAnonymousUserId();
				}
			} catch (any cfcatch) {
				// Do nothing
			}
		} else {
			// Set the hit count
			try {
				hitCount = round(anonymousUser[1]["HitCount"] + 1);
			} catch (any cfcatch) {
				hitCount = 1;
			}
			// Set the Id
			anonymousUserId = anonymousUser[1]["AnonymousUserId"];
			// Note: this occassionally fails with a 'Error: A different object with the same identifier value was already associated with the session : [AnonymousUser#xxx]' message so it is important to keep this in a try block
			try {
				transaction {
					// Load the entity
					AnonymousUserDbObj = entityLoadByPk("AnonymousUser", anonymousUserId);
					// Save data
					// Save the userId if it exists
					if (len(arguments.userId) and isDefined("UserDbObj")) {
						AnonymousUserDbObj.setUserRef(UserDbObj);
					}
					AnonymousUserDbObj.setScreenWidth(arguments.screenWidth);
					AnonymousUserDbObj.setScreenHeight(arguments.screenHeight);
					AnonymousUserDbObj.setHitCount(hitCount);
					AnonymousUserDbObj.setDate(variables.blog.blogNow());
					EntitySave(AnonymousUserDbObj);
				}
			} catch (any cfcatch) {
				// Do nothing
			}
		}
		// Return the entire ORM object
		return AnonymousUserDbObj;
	}

	// ************************** Ip Address for logging (visits, comments, and admin logins) **************************
	public string function getIpAddressId(required string ipAddress) output="false" hint="Gets an IP address." {
		// Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values.
		var getIpAddressId = "";
		var ipAddressId = "";
		// Get the IP.
		cfquery(name="getIpAddressId", dbtype="hql", ormoptions={maxresults=1}) {
			writeOutput(" SELECT new Map (
				IpAddressId as IpAddressId) ");
			writeOutput(" FROM IpAddress as tblIpAddress
				WHERE IpAddressString = ");
			cfqueryparam(value=arguments.ipAddress, cfsqltype="varchar");
		}
		if (application.oracleEmptyText ?: false) { getIpAddressId = application.emptyTextObj.fix(getIpAddressId); }
		// Return the first item in the query array
		if (arrayLen(getIpAddressId)) {
			ipAddressId = getIpAddressId[1]["IpAddressId"];
		} else {
			ipAddressId = 0;
		}
		return ipAddressId;
	}

	public string function saveIpAddress(required string ipAddress="") output="false" hint="Saves a unique IP to the db." {
		// Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values.
		var BlogDbObj = "";
		var IpAddressDbObj = "";
		var ipAddressId = "";
		// Get the IP.
		ipAddressId = this.getIpAddressId(arguments.ipAddress);
		try {
			if (ipAddressId eq 0) {
				// Load the blog entity. This is not functional at the moment to have several blogs on a site, but the logic is in the database.
				BlogDbObj = entityLoadByPk("Blog", 1);
				// Create a new entity
				IpAddressDbObj = entityNew("IpAddress");
				// Save it
				IpAddressDbObj.setBlogRef(BlogDbObj);
				IpAddressDbObj.setIpAddressString(arguments.ipAddress);
				IpAddressDbObj.setDate(variables.blog.blogNow());
				// Where it is (2026-12-16): once, now, from the Visitor locations plugin when it's on. Never per page view.
				setLocation(IpAddressDbObj, arguments.ipAddress);
				EntitySave(IpAddressDbObj);
				// Get the new Ip Address ID
				ipAddressId = IpAddressDbObj.getIpAddressId();
			}
			// Return the ipAddressId
			return ipAddressId;
		} catch (any cfcatch) {
			return "IP Error";
		}
	}

	/**
	 * @hint Sets an IpAddress entity's location from the plugin that provides geo (2026-12-16). Does nothing when none is on, and never
	 * throws: a visit is always logged.
	 */
	public void function setLocation(required any ipAddressDbObj, required string ipAddress) output="false" {
		var place = {};
		try {
			place = variables.blog.plugins.geo(arguments.ipAddress);
			if (structIsEmpty(place)) {
				return;
			}
			arguments.ipAddressDbObj.setCountryCode(left(uCase(toString(place.countryCode ?: "")), 2));
			arguments.ipAddressDbObj.setCountry(left(toString(place.country ?: ""), 80));
			arguments.ipAddressDbObj.setRegion(left(toString(place.region ?: ""), 100));
			arguments.ipAddressDbObj.setCity(left(toString(place.city ?: ""), 100));
			arguments.ipAddressDbObj.setLatitude(left(toString(place.latitude ?: ""), 20));
			arguments.ipAddressDbObj.setLongitude(left(toString(place.longitude ?: ""), 20));
			arguments.ipAddressDbObj.setGeoSource(left(toString(place.source ?: "unknown"), 40));
		} catch (any placeError) {}
	}

	/**
	 * @hint Looks up addresses logged before locations were on (2026-12-16, the plugin's "Look up past visitors"): up to max that have
	 * never been looked up, newest first. Returns how many were done. Every one gets a GeoSource, found or not, so none comes back.
	 */
	public numeric function fillLocations(numeric max = 500) output="false" {
		var rows = [];
		var row = "";
		var done = 0;
		if (not variables.blog.plugins.hasGeo()) {
			return 0;
		}
		// A database that can't be read just now knows no address at all. Stop, or they'd all be marked as looked up; the next minute tries again.
		if (structIsEmpty(variables.blog.plugins.geo("8.8.8.8"))) {
			throw(message="The location database can't be read right now. Trying again in a minute.");
		}
		rows = ormExecuteQuery("FROM IpAddress WHERE GeoSource IS NULL ORDER BY IpAddressId DESC", {}, false, { maxresults: int(arguments.max) });
		transaction {
			for (row in rows) {
				setLocation(row, toString(row.getIpAddressString() ?: ""));
				if (not len(row.getGeoSource() ?: "")) {
					row.setGeoSource("none");
				}
				entitySave(row);
				done++;
			}
		}
		return done;
	}

	public numeric function countWithoutLocation() output="false" hint="How many logged addresses have never been looked up." {
		var rows = ormExecuteQuery("SELECT COUNT(*) FROM IpAddress WHERE GeoSource IS NULL");
		return arrayLen(rows) ? val(rows[1]) : 0;
	}

	public numeric function countWithLocation() output="false" hint="How many logged addresses have a country." {
		var rows = ormExecuteQuery("SELECT COUNT(*) FROM IpAddress WHERE CountryCode IS NOT NULL AND CountryCode #application.sqlNotBlank#");
		return arrayLen(rows) ? val(rows[1]) : 0;
	}

	public void function clearLocations() output="false" hint="Removes every location (the plugin's Remove all locations). They're looked up again only by Look up past visitors." {
		transaction {
			ormExecuteQuery("UPDATE IpAddress SET CountryCode = NULL, Country = NULL, Region = NULL, City = NULL, Latitude = NULL, Longitude = NULL, GeoSource = NULL");
		}
	}

	public void function clearCoordinates() output="false" hint="Removes the coordinates only (when Save coordinates too is turned off)." {
		transaction {
			ormExecuteQuery("UPDATE IpAddress SET Latitude = NULL, Longitude = NULL");
		}
	}

	/**
	 * @hint Where the people (not bots) who visited came from (2026-12-16): [{ countryCode, country, people, views }], most people
	 * first, since sinceDays ago. Empty when no locations have been looked up.
	 */
	public array function getTopCountries(numeric sinceDays = 30, numeric max = 10) output="false" {
		var out = [];
		var row = "";
		var rows = ormExecuteQuery("SELECT IpAddress.CountryCode, MAX(IpAddress.Country), COUNT(DISTINCT AnonymousUser.AnonymousUserId), COUNT(VisitorLog.VisitorLogId)
			FROM VisitorLog as VisitorLog JOIN VisitorLog.AnonymousUserRef as AnonymousUser JOIN AnonymousUser.IpAddressRef as IpAddress
			WHERE VisitorLog.Date >= :since AND (AnonymousUser.IsBot = :no OR AnonymousUser.IsBot IS NULL)
				AND IpAddress.CountryCode IS NOT NULL AND IpAddress.CountryCode #application.sqlNotBlank#
			GROUP BY IpAddress.CountryCode
			ORDER BY COUNT(DISTINCT AnonymousUser.AnonymousUserId) DESC",
			{ since: dateAdd("d", -int(arguments.sinceDays), variables.blog.blogNow()), no: false }, false, { maxresults: int(arguments.max) });
		for (row in rows) {
			arrayAppend(out, { "countryCode": toString(row[1] ?: ""), "country": toString(row[2] ?: ""), "people": val(row[3]), "views": val(row[4]) });
		}
		return out;
	}

	// ************************** Http User Agent strings for logging (visits, comments, and admin logins) **************************
	public string function getHttpUserAgentId(required string httpUserAgent) output="false" hint="Gets a HTTP Remote Agent Id." {
		// Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values.
		var getHttpUserAgent = "";
		var httpUserAgentId = "";
		// Get the remote agent from the db.
		cfquery(name="getHttpUserAgent", dbtype="hql", ormoptions={maxresults=1}) {
			writeOutput(" SELECT new Map (
				HttpUserAgentId as HttpUserAgentId) ");
			writeOutput(" FROM HttpUserAgent as tblHttpUserAgent
				WHERE HttpUserAgentString = ");
			cfqueryparam(value=arguments.httpUserAgent, cfsqltype="varchar");
		}
		if (application.oracleEmptyText ?: false) { getHttpUserAgent = application.emptyTextObj.fix(getHttpUserAgent); }
		// Return the first item in the query array
		if (arrayLen(getHttpUserAgent)) {
			httpUserAgentId = getHttpUserAgent[1]["HttpUserAgentId"];
		} else {
			httpUserAgentId = 0;
		}
		return httpUserAgentId;
	}

	public string function saveHttpUserAgent(required string httpUserAgent) output="false" hint="Saves a remote agent and passes back the HttpUserAgentId." {
		// Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values.
		var BlogDbObj = "";
		var HttpUserAgentObj = "";
		var httpUserAgentId = "";
		// Preset the httpUserAgentId
		param name="httpUserAgentId" default="";
		// Try to get the user agent.
		httpUserAgentId = this.getHttpUserAgentId(arguments.httpUserAgent);
		if (httpUserAgentId eq 0) {
			// Load the blog entity. This is not functional at the moment to have several blogs on a site, but the logic is in the database.
			BlogDbObj = entityLoadByPk("Blog", 1);
			// Create a new entity
			HttpUserAgentObj = entityNew("HttpUserAgent");
			// Save it
			HttpUserAgentObj.setBlogRef(BlogDbObj);
			HttpUserAgentObj.setHttpUserAgentString(arguments.httpUserAgent);
			HttpUserAgentObj.setDate(variables.blog.blogNow());
			EntitySave(HttpUserAgentObj);
			// Get the new ID
			httpUserAgentId = HttpUserAgentObj.getHttpUserAgentId();
		}
		// Return the userAgentId
		return httpUserAgentId;
	}

	// ************************** Ban Visitors admin interface (createAdminInterfaceWindow(66)) **************************
	// 	Anonymous visitors can be banned by IP address or by HTTP User-Agent string. The ban flag lives directly on the
	// 	IpAddress and HttpUserAgent tables (rather than on the AnonymousUser table) so that a ban takes effect for every
	// 	past and future AnonymousUser record that shares that IP or User-Agent, including combinations that have not been
	// 	seen yet. isVisitorBanned() is called from visitorTracking.cfm on every blog page view to enforce the ban.
	// *************************************************************************************************************

	public array function getDistinctIpAddresses() output="false" hint="Returns every unique IP address logged for this blog along with its current ban status. Used to populate the Kendo MultiSelect on the Ban Visitors admin interface." {
		// The alias makes Hibernate 6 (BoxLang) read IpAddress as the property, not the entity (2026-12-10).
		cfquery(name="Data", dbtype="hql") {
			writeOutput(" SELECT new Map (
				IpAddressId as IpAddressId,
				ip.IpAddressString as IpAddress,
				Ban as Ban,
				Note as Note
				)
				FROM IpAddress ip
				WHERE ip.BlogRef.BlogId = #application.BlogDbObj.getBlogId()#
				ORDER BY ip.IpAddressString ASC ");
		}
		if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
		return Data;
	}

	public array function getDistinctHttpUserAgents() output="false" hint="Returns every unique HTTP User-Agent string logged for this blog along with its current ban status. Used to populate the Kendo MultiSelect on the Ban Visitors admin interface." {
		// The alias makes Hibernate 6 (BoxLang) read HttpUserAgent as the property, not the entity (2026-12-10).
		cfquery(name="Data", dbtype="hql") {
			writeOutput(" SELECT new Map (
				HttpUserAgentId as HttpUserAgentId,
				ua.HttpUserAgentString as HttpUserAgent,
				Ban as Ban,
				Note as Note
				)
				FROM HttpUserAgent ua
				WHERE ua.BlogRef.BlogId = #application.BlogDbObj.getBlogId()#
				ORDER BY ua.HttpUserAgentString ASC ");
		}
		if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
		return Data;
	}

	public boolean function setIpAddressBan(required array ipAddresses hint="Array of IP address strings to ban/unban.", boolean banned="true", string note="") output="false" hint="Bans or unbans one or more IP addresses. Called from the Ban Visitors admin interface (createAdminInterfaceWindow(66)) via ProxyController.saveAnonymousUserBan." {
		var success = false;
		var thisIp = "";
		if (arrayLen(arguments.ipAddresses)) {
			try {
				transaction {
					for (thisIp in arguments.ipAddresses) {
						if (len(trim(thisIp))) {
							cfquery(name="updateIpAddressBan", dbtype="hql") {
								writeOutput(" UPDATE IpAddress as IpAddress
									SET		Ban = ");
								cfqueryparam(value=arguments.banned, cfsqltype="cf_sql_bit");
								writeOutput(" ,
									Note = ");
								cfqueryparam(value=arguments.note, cfsqltype="cf_sql_varchar", maxlength="255");
								writeOutput(" , ");
								if (arguments.banned) {
									writeOutput(" BanDate = ");
									cfqueryparam(value=blogNow(), cfsqltype="cf_sql_timestamp");
								} else {
									writeOutput(" BanDate = NULL ");
								}
								writeOutput(" WHERE	IpAddress.BlogRef.BlogId = #application.BlogDbObj.getBlogId()#
									AND		IpAddressString = ");
								cfqueryparam(value=thisIp, cfsqltype="cf_sql_varchar", maxlength="25");
							}
						}
					}
				}
				success = true;
			} catch (any cfcatch) {
				success = false;
			}
			// isVisitorBanned reads the banned lists from memory: reload them.
			structDelete(application, "galaxieBannedLists");
		} else {
			// Nothing to do, but not an error.
			success = true;
		}
		return success;
	}

	public boolean function setHttpUserAgentBan(required array httpUserAgents hint="Array of User-Agent strings to ban/unban.", boolean banned="true", string note="") output="false" hint="Bans or unbans one or more HTTP User-Agent strings. Called from the Ban Visitors admin interface (createAdminInterfaceWindow(66)) via ProxyController.saveAnonymousUserBan." {
		// Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values.
		var updateHttpUserAgentBan = "";
		var success = false;
		var thisUserAgent = "";
		if (arrayLen(arguments.httpUserAgents)) {
			try {
				transaction {
					for (thisUserAgent in arguments.httpUserAgents) {
						if (len(trim(thisUserAgent))) {
							cfquery(name="updateHttpUserAgentBan", dbtype="hql") {
								writeOutput(" UPDATE HttpUserAgent as HttpUserAgent
									SET		Ban = ");
								cfqueryparam(value=arguments.banned, cfsqltype="cf_sql_bit");
								writeOutput(" ,
									Note = ");
								cfqueryparam(value=arguments.note, cfsqltype="cf_sql_varchar", maxlength="255");
								writeOutput(" , ");
								if (arguments.banned) {
									writeOutput(" BanDate = ");
									cfqueryparam(value=blogNow(), cfsqltype="cf_sql_timestamp");
								} else {
									writeOutput(" BanDate = NULL ");
								}
								writeOutput(" WHERE	HttpUserAgent.BlogRef.BlogId = #application.BlogDbObj.getBlogId()#
									AND		HttpUserAgentString = ");
								cfqueryparam(value=thisUserAgent, cfsqltype="cf_sql_varchar", maxlength="500");
							}
						}
					}
				}
				success = true;
			} catch (any cfcatch) {
				success = false;
			}
			// isVisitorBanned reads the banned lists from memory: reload them.
			structDelete(application, "galaxieBannedLists");
		} else {
			// Nothing to do, but not an error.
			success = true;
		}
		return success;
	}

	public boolean function isVisitorBanned(string ipAddress="", string httpUserAgent="") output="false" hint="Checks whether the given IP address or HTTP User-Agent string has been banned via the Ban Visitors admin interface. Called from visitorTracking.cfm on every blog page view, before any content is served, so brand new IP/User-Agent combinations are blocked even if this exact AnonymousUser pairing has never been seen before." {
		// From memory (2026-10-27): this runs on every page view, and the two queries it made read the whole IpAddress (30,000+
		// rows on gregoryalexander.com) and HttpUserAgent tables each time, with no index - from disk when the server was short of
		// memory. Only a handful of rows are ever banned, so the banned lists are kept in the application and reloaded after
		// setIpAddressBan / setHttpUserAgentBan change them. Compared without case, as SQL Server did.
		var lists = getBannedLists();
		if (len(arguments.ipAddress) and structKeyExists(lists.ips, lCase(trim(arguments.ipAddress)))) {
			return true;
		}
		if (len(arguments.httpUserAgent) and structKeyExists(lists.userAgents, lCase(trim(arguments.httpUserAgent)))) {
			return true;
		}
		return false;
	}

	public struct function getBannedLists() output="false" hint="The banned IP addresses and User-Agents, as { ips, userAgents } (lower-case keys), loaded once and kept in the application until a ban changes (isVisitorBanned, 2026-10-27)." {
		var lists = "";
		var row = "";
		if (structKeyExists(application, "galaxieBannedLists")) {
			return application.galaxieBannedLists;
		}
		lists = { ips = {}, userAgents = {} };
		// The alias makes Hibernate 6 (BoxLang) read IpAddress as the property, not the entity (2026-12-10).
		for (row in ormExecuteQuery('SELECT ip.IpAddressString FROM IpAddress ip WHERE ip.Ban = :yes', { yes = true })) {
			if (not isNull(row) and len(trim(row))) {
				lists.ips[lCase(trim(row))] = true;
			}
		}
		// The alias makes Hibernate 6 (BoxLang) read HttpUserAgent as the property, not the entity (2026-12-10).
		for (row in ormExecuteQuery('SELECT ua.HttpUserAgentString FROM HttpUserAgent ua WHERE ua.Ban = :yes', { yes = true })) {
			if (not isNull(row) and len(trim(row))) {
				lists.userAgents[lCase(trim(row))] = true;
			}
		}
		application.galaxieBannedLists = lists;
		return lists;
	}

	public array function getBannedAnonymousUsers(string anonymousUserId="", string ipAddress="", string httpUserAgent="", string fullName="", string bannedBy="" hint="Free text typed into the grid's Banned By filter cell - matched against whether the IP, the User-Agent, or both are banned (the same values the BannedBy column itself displays).", string banReason="" hint="Matched against either the IP's or the User-Agent's ban note (whichever the grid's BanReason column would show for that row).", string bannedDate="" hint="Matched against whichever ban date the grid's BannedDate column displays for that row (the IP's ban date when the IP is banned, otherwise the User-Agent's).", string sortField="" hint="The jsGrid column name that was clicked to sort. Whitelisted below before being used in the ORDER BY clause.", string sortOrder="" hint="'asc' or 'desc' as sent by jsGrid. Whitelisted below before use.") output="false" hint="Returns every anonymous visitor (AnonymousUser) whose IP address or HTTP User-Agent is currently banned, along with the IP, User-Agent, ban reason and ban date. Used to populate the Banned Users grid (createAdminInterfaceWindow(67)). Note: an IP or User-Agent can be banned pre-emptively (see setIpAddressBan/setHttpUserAgentBan) before any AnonymousUser record exists for it - such entries will not appear here until a visitor is actually logged with that IP or User-Agent." {
		// Arguments that may be supplied by the client jsGrid when filters are in place. These arguments are passed through the URL by ProxyController.getBannedUsersForGrid.
		// sortField/sortOrder are sent automatically by jsGrid whenever the admin clicks a sortable column header (sorting: true in bannedUsers.cfm).
		var local = {};
		// Only ever allow 'ASC' or 'DESC' into the HQL - default to the original DESC behavior.
		local.sortDirection = (arguments.sortOrder eq "asc") ? "ASC" : "DESC";
		// Whitelist the sortField against a known HQL expression so arbitrary text can never reach the ORDER BY clause. BannedBy/BanReason/BannedDate aren't real columns (they're computed client side from the Ip/UserAgent pair), so they're approximated here with a CASE/coalesce expression that mirrors what the grid displays.
		switch (arguments.sortField) {
			case "AnonymousUserId":
				local.sortColumn = "AnonymousUser.AnonymousUserId";
				break;
			case "IpAddress":
				local.sortColumn = "IpAddress.IpAddressString";
				break;
			case "HttpUserAgent":
				local.sortColumn = "HttpUserAgent.HttpUserAgentString";
				break;
			case "FullName":
				local.sortColumn = "Users.FullName";
				break;
			case "BannedBy":
				local.sortColumn = "CASE WHEN IpAddress.Ban = true AND HttpUserAgent.Ban = true THEN 2 WHEN IpAddress.Ban = true THEN 1 WHEN HttpUserAgent.Ban = true THEN 0 ELSE -1 END";
				break;
			case "BanReason":
				local.sortColumn = "coalesce(IpAddress.Note, HttpUserAgent.Note)";
				break;
			case "BannedDate":
				local.sortColumn = "coalesce(IpAddress.BanDate, HttpUserAgent.BanDate)";
				break;
			// The newest ban first (owner 11-02); it was the newest visitor.
			default:
				local.sortColumn = "coalesce(IpAddress.BanDate, HttpUserAgent.BanDate)";
				break;
		}
		cfquery(name="Data", dbtype="hql", ormoptions={maxresults=5000}) {
			writeOutput(" SELECT new Map (
				AnonymousUser.AnonymousUserId as AnonymousUserId,
				IpAddress.IpAddressId as IpAddressId,
				IpAddress.IpAddressString as IpAddress,
				IpAddress.Ban as IpBanned,
				IpAddress.BanDate as IpBanDate,
				IpAddress.Note as IpNote,
				HttpUserAgent.HttpUserAgentId as HttpUserAgentId,
				HttpUserAgent.HttpUserAgentString as HttpUserAgent,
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
				IpAddress.Ban = ");
			cfqueryparam(value="true", cfsqltype="cf_sql_bit");
			writeOutput(" OR HttpUserAgent.Ban = ");
			cfqueryparam(value="true", cfsqltype="cf_sql_bit");
			writeOutput(" ) ");
			if (len(arguments.anonymousUserId) and isNumeric(arguments.anonymousUserId)) {
				writeOutput(" AND AnonymousUser.AnonymousUserId = ");
				cfqueryparam(value=arguments.anonymousUserId, cfsqltype="cf_sql_integer");
			}
			if (len(arguments.ipAddress)) {
				writeOutput(" AND IpAddress.IpAddressString LIKE ");
				cfqueryparam(value="%#arguments.ipAddress#%", cfsqltype="cf_sql_varchar");
			}
			if (len(arguments.httpUserAgent)) {
				writeOutput(" AND HttpUserAgent.HttpUserAgentString LIKE ");
				cfqueryparam(value="%#arguments.httpUserAgent#%", cfsqltype="cf_sql_varchar");
			}
			if (len(arguments.fullName)) {
				writeOutput(" AND Users.FullName LIKE ");
				cfqueryparam(value="%#arguments.fullName#%", cfsqltype="cf_sql_varchar");
			}
			if (len(arguments.bannedBy) and not findNoCase("agent", arguments.bannedBy)) {
				writeOutput(" AND IpAddress.Ban = ");
				cfqueryparam(value="true", cfsqltype="cf_sql_bit");
			}
			if (len(arguments.bannedBy) and findNoCase("agent", arguments.bannedBy)) {
				writeOutput(" AND HttpUserAgent.Ban = ");
				cfqueryparam(value="true", cfsqltype="cf_sql_bit");
			}
			if (len(arguments.banReason)) {
				writeOutput(" AND (
					IpAddress.Note LIKE ");
				cfqueryparam(value="%#arguments.banReason#%", cfsqltype="cf_sql_varchar");
				writeOutput(" OR HttpUserAgent.Note LIKE ");
				cfqueryparam(value="%#arguments.banReason#%", cfsqltype="cf_sql_varchar");
				writeOutput(" ) ");
			}
			if (len(arguments.bannedDate) and isDate(arguments.bannedDate)) {
				writeOutput(" AND (
					(
					IpAddress.BanDate >= ");
				cfqueryparam(value="#dateFormat(arguments.bannedDate,'yyyy-mm-dd')# 00:00:00", cfsqltype="cf_sql_timestamp");
				writeOutput(" AND IpAddress.BanDate < ");
				cfqueryparam(value="#dateFormat(dateAdd('d',1,arguments.bannedDate),'yyyy-mm-dd')# 00:00:00", cfsqltype="cf_sql_timestamp");
				writeOutput(" )
					OR
					(
					HttpUserAgent.BanDate >= ");
				cfqueryparam(value="#dateFormat(arguments.bannedDate,'yyyy-mm-dd')# 00:00:00", cfsqltype="cf_sql_timestamp");
				writeOutput(" AND HttpUserAgent.BanDate < ");
				cfqueryparam(value="#dateFormat(dateAdd('d',1,arguments.bannedDate),'yyyy-mm-dd')# 00:00:00", cfsqltype="cf_sql_timestamp");
				writeOutput(" )
					) ");
			}
			writeOutput(" ORDER BY #local.sortColumn# #local.sortDirection#, AnonymousUser.AnonymousUserId DESC ");
		}
		if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
		return Data;
	}

	// Function: getBadBots
	// Description: Checks a User-Agent string against a known blacklist of scrapers and malicious tools.
	// Returns: Boolean (True if it's a bad bot, False if it is clean/unknown)
	boolean function getBadBots(string userAgent=cgi.http_user_agent hint="The user agent string to evaluate. Defaults to the current request user agent.") output="false" hint="Identifies if a User-Agent belongs to a bad bot or crawler." {
		var local = {};
		local.isBadBot = false;
		// Trim and check if user agent is provided
		local.cleanUA = trim(arguments.userAgent);
		if (len(local.cleanUA) gt 0) {
			// List of known bad bots, AI scrapers, and malicious scanners
			local.badBots = [
				/* AI Scrapers & LLM Crawlers */
				"GPTBot", "ClaudeBot", "Bytespider", "CCBot", "Google-Extended", "Applebot-Extended",
				"Meta-ExternalAgent", "FacebookBot", "Cohere-AI", "PerplexityBot", "YouBot",

				/* Aggressive SEO & Content Scrapers */
				"AhrefsBot", "Semalt", "MJ12bot", "DotBot", "Rogerbot", "80legs", "MegaIndex",
				"BlexBot", "PetalBot", "Sogou", "Scrapy", "Python-urllib", "http-client", "jscrawler",

				/* Malicious Tools & Vulnerability Scanners */
				"Zmeu", "Morfeus", "Nikto", "sqlmap", "masscan", "WPScan", "dirbuster",
				"Hydra", "Nmap", "Acunetix", "Netsparker", "Havij"
			];
			// Convert the array to a pipe-delimited regex string
			local.botRegex = arrayToList(local.badBots, "|");
			// Perform a case-insensitive regular expression match
			if (reFindNoCase(local.botRegex, local.cleanUA)) {
				local.isBadBot = true;
			}
		}
		return local.isBadBot;
	}

	public boolean function autoBanBadBot(string userAgent=cgi.http_user_agent hint="The user agent string to evaluate. Defaults to the current request user agent.") output="false" hint="Checks the given User-Agent (defaults to the current request's) against getBadBots()'s known-bad-bot list, and if it matches, automatically bans that User-Agent the same way an admin would from the Ban Visitors admin interface (createAdminInterfaceWindow(66)) - no admin action required. Called from visitorTracking.cfm on every blog page view, alongside isVisitorBanned(), so a bad bot is banned (and blocked) the very first time it is seen. Returns true if the User-Agent matches the bad bot list, whether or not it was already banned." {
		var isBadBot = this.getBadBots(arguments.userAgent);
		if (isBadBot and len(trim(arguments.userAgent))) {
			// Only issue the ban write if this User-Agent isn't already banned, so a repeat-offender bot doesn't re-stamp BanDate/Note on every single request it makes.
			if (not this.isVisitorBanned(httpUserAgent=arguments.userAgent)) {
				this.setHttpUserAgentBan(
					httpUserAgents = [arguments.userAgent],
					banned = true,
					note = "Auto-banned: matched the known bad bot / scraper list (getBadBots())."
				);
			}
		}
		return isBadBot;
	}

	// ************************** Error/lock storm throttling **************************
	// These four functions back Application.cfc's onError and visitorTracking.cfm's per-request ban check. They exist to stop a bot that is hammering the site - and causing org.hibernate.exception.LockAcquisitionException database lock errors in the process - from also flooding the ErrorLog table and the developer/blog owner's inbox. Unlike setIpAddressBan/setHttpUserAgentBan (permanent, admin-managed, persisted to the IpAddress/HttpUserAgent tables), the timeout here is temporary, automatic, and kept entirely in the application scope - never written to the database - specifically because the situation that triggers it means the database is already under strain. The tunable settings (dbLockTimeoutThreshold, dbLockTimeoutWindowSeconds, dbLockTimeoutDurationMinutes, errorEmailMaxPerWindow, errorEmailWindowSeconds) and the trackers themselves (dbLockTracker, temporaryTimeouts, errorEmailThrottle) are initialized once in Application.cfc's OnRequestStart.

	public boolean function isTemporarilyTimedOut(required string ipAddress) output="false" hint="Checks whether the given IP address is currently under a temporary, auto-expiring timeout applied by recordDatabaseLockError. Called first thing in Application.cfc's onError (so a flagged IP's errors stop being logged/emailed at all) and again in visitorTracking.cfm, ahead of the DB-backed isVisitorBanned() check, so a timed-out IP is actually blocked from loading pages - both checks are pure in-memory struct lookups, so neither adds any load to a database that may already be struggling." {
		var isTimedOut = false;
		if (len(arguments.ipAddress) and structKeyExists(application, "temporaryTimeouts") and structKeyExists(application.temporaryTimeouts, arguments.ipAddress)) {
			if (now() lt application.temporaryTimeouts[arguments.ipAddress]) {
				isTimedOut = true;
			} else {
				// The timeout has expired - clean it up so the struct doesn't grow forever.
				lock name="galaxieBlog.temporaryTimeouts" type="exclusive" timeout="5" {
					if (structKeyExists(application.temporaryTimeouts, arguments.ipAddress)) {
						structDelete(application.temporaryTimeouts, arguments.ipAddress);
					}
				}
			}
		}
		return isTimedOut;
	}

	public boolean function recordDatabaseLockError(required string ipAddress) output="false" hint="Tracks org.hibernate.exception.LockAcquisitionException errors per IP address, in memory only. Once the same IP causes more than application.dbLockTimeoutThreshold of these within application.dbLockTimeoutWindowSeconds seconds, that IP is placed into a temporary timeout for application.dbLockTimeoutDurationMinutes minutes (see isTemporarilyTimedOut). Called from Application.cfc's onError whenever the error being handled looks like a lock-acquisition error. Returns true only on the call that actually triggers a new timeout - not on every subsequent request from that IP - so the caller can log/email that fact once instead of repeating it for as long as the IP keeps trying." {
		var justTimedOut = false;
		var nowTime = now();
		if (len(arguments.ipAddress)) {
			lock name="galaxieBlog.dbLockTracker" type="exclusive" timeout="5" {
				if (not structKeyExists(application.dbLockTracker, arguments.ipAddress)
						or dateDiff("s", application.dbLockTracker[arguments.ipAddress].windowStart, nowTime) gt application.dbLockTimeoutWindowSeconds) {
					// First lock error we've seen from this IP, or its previous tracking window has expired - start a fresh window.
					application.dbLockTracker[arguments.ipAddress] = { windowStart: nowTime, count: 1 };
				} else {
					application.dbLockTracker[arguments.ipAddress].count = application.dbLockTracker[arguments.ipAddress].count + 1;
				}
				if (application.dbLockTracker[arguments.ipAddress].count gte application.dbLockTimeoutThreshold) {
					application.temporaryTimeouts[arguments.ipAddress] = dateAdd("n", application.dbLockTimeoutDurationMinutes, nowTime);
					// Reset the counter so we don't keep re-triggering (and re-extending the timeout) on every single request for the rest of the window - isTemporarilyTimedOut() is what actually blocks this IP from here on.
					structDelete(application.dbLockTracker, arguments.ipAddress);
					justTimedOut = true;
				}
			}
		}
		return justTimedOut;
	}

	public boolean function shouldSendErrorEmail() output="false" hint="Global rate limiter for error emails, independent of the per-error dedup already in saveErrorLog (which only dedupes an identical errorUrl+errorMessage pair, so a bot causing distinct-looking errors across many different URLs would sail right through it). Allows at most application.errorEmailMaxPerWindow emails within a rolling application.errorEmailWindowSeconds window; anything beyond that is counted (see getAndClearSuppressedErrorEmailCount) but not sent - the error is still written to the ErrorLog table either way, only the email is throttled." {
		var allowed = false;
		var nowTime = now();
		var maxPerDay = application.errorEmailMaxPerDay ?: 15;
		lock name="galaxieBlog.errorEmailThrottle" type="exclusive" timeout="5" {
			// There is also a limit for a whole day, so that a blog that has many different errors can not fill the inbox. The day counter starts again every day.
			if (not structKeyExists(application, "errorEmailDay") or application.errorEmailDay neq dateFormat(nowTime, "yyyymmdd")) {
				application.errorEmailDay = dateFormat(nowTime, "yyyymmdd");
				application.errorEmailDayCount = 0;
			}
			if (dateDiff("s", application.errorEmailThrottle.windowStart, nowTime) gt application.errorEmailWindowSeconds) {
				// The window has expired - start a new one, but keep any suppressed count that hasn't been reported yet.
				application.errorEmailThrottle = { windowStart: nowTime, count: 0, suppressedCount: application.errorEmailThrottle.suppressedCount };
			}
			if (application.errorEmailThrottle.count lt application.errorEmailMaxPerWindow and application.errorEmailDayCount lt maxPerDay) {
				application.errorEmailThrottle.count = application.errorEmailThrottle.count + 1;
				application.errorEmailDayCount = application.errorEmailDayCount + 1;
				allowed = true;
			} else {
				application.errorEmailThrottle.suppressedCount = application.errorEmailThrottle.suppressedCount + 1;
			}
		}
		return allowed;
	}

	public numeric function getAndClearSuppressedErrorEmailCount() output="false" hint="Returns how many error emails have been suppressed by shouldSendErrorEmail() since the last time this was called, then resets that counter to zero. saveErrorLog calls this right before sending an allowed email, so it can mention '(N further errors were suppressed)' in the body - otherwise a burst that keeps going past the rate limit would suppress emails with no record anywhere except the individual ErrorLog rows." {
		var count = 0;
		lock name="galaxieBlog.errorEmailThrottle" type="exclusive" timeout="5" {
			count = application.errorEmailThrottle.suppressedCount;
			application.errorEmailThrottle.suppressedCount = 0;
		}
		return count;
	}

	// ************************** Http Referrer strings **************************
	public string function getHttpReferrerId(required string httpReferrer) output="false" hint="Gets a HTTP Referrer Id." {
		// Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values.
		var getHttpReferrer = "";
		var httpReferrerId = "";
		// Get the remote agent from the db.
		cfquery(name="getHttpReferrer", dbtype="hql", ormoptions={maxresults=1}) {
			writeOutput(" SELECT new Map (
				HttpReferrerId as HttpReferrerId) ");
			writeOutput(" FROM HttpReferrer as tblHttpReferrer
				WHERE HttpReferrerUrl = ");
			cfqueryparam(value=arguments.httpReferrer);
		}
		if (application.oracleEmptyText ?: false) { getHttpReferrer = application.emptyTextObj.fix(getHttpReferrer); }
		// Return the first item in the query array
		if (arrayLen(getHttpReferrer)) {
			httpReferrerId = getHttpReferrer[1]["HttpReferrerId"];
		} else {
			httpReferrerId = 0;
		}
		return httpReferrerId;
	}

	public string function saveHttpReferrer(required string httpReferrer) output="false" hint="Saves a HttpReferrer and passes back the HttpReferrerId." {
		// Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values.
		var BlogDbObj = "";
		var HttpReferrerObj = "";
		// 0, not "" (2026-10-25, found in the 5.0 install test): the cfparam that used to follow never applied to a var that already
		// existed, so a visit with no referrer got "", saveVisitorLog's cfif failed on it, and no direct visit was saved from 10-20.
		var httpReferrerId = 0;
		// 2026-10-20: this saved a referrer only when it was already saved, and dropped every new one, so no referrer was ever
		// recorded (the admin home's "Where they came from" showed everyone as Straight in). Now a known referrer returns its id and a new
		// one is saved. Kept to the column's 500 characters.
		arguments.httpReferrer = left(trim(arguments.httpReferrer), 500);
		if (len(arguments.httpReferrer)) {
			// Get the referrer.
			httpReferrerId = this.getHttpReferrerId(arguments.httpReferrer);
			if (httpReferrerId eq 0) {
				// Load the blog entity. This is not functional at the moment to have several blogs on a site, but the logic is in the database.
				BlogDbObj = entityLoadByPk("Blog", 1);
				// Create a new entity, in a transaction: ORM does not flush at the end of the request (Application.cfc).
				transaction {
					HttpReferrerObj = entityNew("HttpReferrer");
					HttpReferrerObj.setBlogRef(BlogDbObj);
					HttpReferrerObj.setHttpReferrerUrl(arguments.httpReferrer);
					HttpReferrerObj.setDate(variables.blog.blogNow());
					EntitySave(HttpReferrerObj);
				}
				// Return the new id
				httpReferrerId = HttpReferrerObj.getHttpReferrerId();
			}
		}
		return httpReferrerId;
	}

	// ********************************************************************************************************
	// 	Post Logging and Statistics
	// *********************************************************************************************************

	public void function logSearch(required string searchterm) output="false" hint="Logs the search." {
		// Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values.
		var AnonymousUserDbObj = "";
		var BlogDbObj = "";
		var SearchQueryObj = "";
		var getAnonymousUser = "";
		var sanitizedSearchTerm = "";
		// Visitor Logging off (Blog Options): searches aren't saved either (2026-10-28).
		if (not application.logVisitors) {
			return;
		}
		// Sanitize the search term
		sanitizedSearchTerm = variables.blog.sanitizeString(arguments.searchTerm);
		// Load the blog table and get the first record (there only should be one record at this time). This will pass back an object with the value of the blogId. This is needed as the setBlogRef is a foreign key and for some odd reason ColdFusion or Hybernate must have an object passed as a reference instead of a hardcoded value.
		BlogDbObj = entityLoadByPK("Blog", application.BlogDbObj.getBlogId());
		// Get the user information if possible. This should include the users IP and the client user agent string
		getAnonymousUser = application.blog.visitors.getAnonymousUser(ipAddress=application.blog.getIpAddress(),httpUserAgent=CGI.Http_User_Agent);
		if (arrayLen(getAnonymousUser)) {
			// Load the  anonymous user db object
			AnonymousUserDbObj = entityLoadByPK("AnonymousUser", getAnonymousUser[1]["AnonymousUserId"]);
		}
		// Load the entity.
		SearchQueryObj = entityNew("SearchQuery");
		// Use the entity objects to set the data.
		SearchQueryObj.setBlogRef(BlogDbObj);
		if (arrayLen(getAnonymousUser) and isDefined("AnonymousUserDbObj")) {
			SearchQueryObj.setAnonymousUserRef(AnonymousUserDbObj);
		}
		SearchQueryObj.setSearchQueryString(sanitizedSearchTerm);
		SearchQueryObj.setDate(variables.blog.blogNow());
		// Save it.
		EntitySave(SearchQueryObj);
	}

	public void function logView(required numeric postId) output="false" hint="Handles adding a view to an entry." {
		// Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values.
		var Data = "";
		// Off switch (2026-10-27).
		if (variables.blog.isOff("postViews")) {
			return;
		}
		cfquery(name="Data", dbtype="hql") {
			writeOutput(" UPDATE Post
				SET NumViews = NumViews + 1
				WHERE PostId = ");
			cfqueryparam(value=arguments.postId, cfsqltype="integer", maxlength="35");
		}
	}
}
