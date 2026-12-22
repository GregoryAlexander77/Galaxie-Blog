component displayName="Visitors" extends="ApiBase" output="false" hint="The visitor log, error log, admin log, banned visitors, search queries, traffic and the error summary email. Called by the browser (2026-11-22, split out of ProxyController.cfc)." {


	remote function recordFirstVisit(
		postId="0",
		home="false",
		referrer="" hint="document.referrer: where the visitor came from.",
		screenWidth="",
		screenHeight="",
		page="" hint="location.pathname + location.search: the page's address, kept while Visitor paths are on (2026-12-20)."
	) returnformat="json" output="false"
			hint="A first visit, sent by the visitor's browser once the page has loaded (2026-11-19, includes/templates/core/visitorTracking.cfm and tailEndScripts.cfm): saves the visitor, sets the gauid cookie and logs the visit. A request without the cookie writes nothing on the server any more, so bots that don't run JavaScript leave no rows. Returns { recorded }." {
		var response = { "recorded": false };
		var ip = application.blog.getIpAddress();
		var AnonymousUserDbObj = "";
		var anonymousUserId = "";
		var referrerId = 0;
		var referrerUrl = left(trim(arguments.referrer), 500);
		// The same checks a page view makes (visitorTracking.cfm): logging on, not timed out or banned, and only once (no cookie yet).
		if (not application.logVisitors or application.blog.isOff("visitorTracking") or structKeyExists(cookie, "gauid") or not len(ip)) {
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		if (not application.blog.isOff("banCheck")) {
			if (application.blog.visitors.isTemporarilyTimedOut(ip) or application.blog.visitors.isVisitorBanned(ipAddress=ip, httpUserAgent=CGI.Http_User_Agent)
				or (not application.blog.isOff("autoBan") and application.blog.visitors.autoBanBadBot(CGI.Http_User_Agent))) {
				if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
			}
		}
		try {
			AnonymousUserDbObj = application.blog.visitors.saveAnonymousUser(
				ipAddress = ip,
				httpUserAgent = CGI.Http_User_Agent,
				screenWidth = isNumeric(arguments.screenWidth) ? int(arguments.screenWidth) : 9999,
				screenHeight = isNumeric(arguments.screenHeight) ? int(arguments.screenHeight) : 9999
			);
			if (isObject(AnonymousUserDbObj) and len(AnonymousUserDbObj.getAnonymousUserId() ?: "")) {
				anonymousUserId = AnonymousUserDbObj.getAnonymousUserId();
				cfcookie(expires="NEVER", name="gauid", value=anonymousUserId);
			}
			// Where the visitor came from: the page's own referrer, sent by the browser (this request's referrer is the page itself).
			if (len(referrerUrl) and reFindNoCase("^https?://", referrerUrl)) {
				referrerId = application.blog.visitors.saveHttpReferrer(HttpReferrer = referrerUrl);
			}
			// knownReferrerId is always passed, so saveVisitorLog never falls back to this request's referrer (the page).
			local.visitorLogArgs = {};
			if (len(anonymousUserId)) { local.visitorLogArgs.anonymousUserId = anonymousUserId; }
			if (application.blog.users.getUsersId()) { local.visitorLogArgs.userId = application.blog.users.getUsersId(); }
			local.visitorLogArgs.knownReferrerId = val(referrerId);
			if (val(referrerId)) { local.visitorLogArgs.httpReferrer = referrerUrl; }
			local.visitorLogArgs.visitingHomePage = isBoolean(arguments.home) and arguments.home;
			if (isNumeric(arguments.postId) and arguments.postId gt 0) { local.visitorLogArgs.postId = int(arguments.postId); }
			local.visitorLogId = application.blog.visitors.saveVisitorLog(argumentCollection = local.visitorLogArgs);
			if (len(arguments.page) and left(arguments.page, 1) eq "/") {
				application.blog.getVisitorPaths().recordPage(val(local.visitorLogId), left(arguments.page, 500));
			}
			response[ "recorded" ] = len(anonymousUserId) gt 0;
		} catch (any cfcatch) {
			cflog(file="galaxieBlogErrors", type="warning", text=(request.galaxieLogSite ?: "") & "recordFirstVisit: #cfcatch.message#");
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	/* ****************************************************************************************************
		User login grid (read only)
	***************************************************************************************************** */

	remote function getUserHistoryForGrid(
		required csrfToken="",
		required gridType="kendo" hint="Either Kendo or jsGrid",
		required userName="" hint="Pass in the username",
		// Arguments that may be supplied by the client jsGrid when filters are in place. These arguments are passed through the URL.
		ipAddress="",
		userAgent="",
		loginDate="",
		httpUserAgent="" hint="The jsGrid sends the filter of the user agent column with this name"
	) returnformat="json" output="false"
			hint="Returns a json array to populate the user login history grid." {
		if (len(arguments.httpUserAgent)) { arguments.userAgent = arguments.httpUserAgent; }

		// Verify the token
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			// Set the response
			response = "Invalid token";
			// Return it
			if (application.serverProduct eq 'Lucee') {
				// Do not serialize the response
				return response;
			} else {
				// Serialize the response
				serializedResponse = serializeJSON( response );
				// Send the response back to the client.
				return serializedResponse;
			}
			// Abort the process if the token is not validated.
			abort;
		}

		// Secure this function. This will abort the page and set a 403 status code if the user is not logged in
		secureFunction('EditUser');

		local.historyArgs = {};
		local.historyArgs.userName = arguments.userName;
		// Note: the following options are used on the open source jsGrid. The Kendo commercial grid has client side filtering and these are not used.
		if (arguments.ipAddress neq '') {
			local.historyArgs.ipAddress = arguments.ipAddress;
		}
		if (arguments.userAgent neq '') {
			local.historyArgs.userAgent = arguments.userAgent;
		}
		if (arguments.loginDate neq '') {
			local.historyArgs.loginDate = arguments.loginDate;
		}
		Data = application.blog.users.getUserLoginHistory(argumentCollection = local.historyArgs);

		// Return the data as a json object.
		local.jsonArgs = {};
		local.jsonArgs.hqlQueryObj = Data;
		local.jsonArgs.includeTotal = "false";
		// When we use server side paging, we need to override the total and specify a new total which is the sum of the entire query.
		local.jsonArgs.overRideTotal = "false";
		local.jsonArgs.newTotal = "";
		// The Kendo grid is not using the data handle, the jsGrid does.
		if (gridType eq 'jsGrid') {
			// The includeDataHandle is used when the format is json (or jsonp), however, the data handle is not included when you want to make a javascript object embedded in the page.
			local.jsonArgs.includeDataHandle = "true";
			// If the data handle is not used, this can be left blank. If you are going to use a service on the cfc, typically, the value would be 'data'.
			local.jsonArgs.dataHandleName = "data";
		} else {
			local.jsonArgs.includeDataHandle = "false";
			local.jsonArgs.dataHandleName = "";
		}
		// Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee.
		if (application.serverProduct eq 'Lucee') {
			local.jsonArgs.serializeData = "false";
		}
		jsonString = jsonArray.convertHqlQuery2JsonStruct(argumentCollection = local.jsonArgs);

		// Return the json string.
		return jsonString;

	}

	/* ****************************************************************************************************
		Admin Log grid (read only)
	***************************************************************************************************** */

	remote function getAdminLogForGrid(
		required csrfToken="",
		required gridType="kendo" hint="Either Kendo or jsGrid",

		// Arguments that may be supplied by the client jsGrid when filters are in place. These arguments are passed through the URL.
		anonymousUserId="",
		fullName="",
		hitCount="",
		ipAddress="",
		// These two args are not used as logical arguments, however, with strict argument matching after CF 2023 update 14, the grid will send extra variables to the cfc and cause an error.
		httpUserAgent="" hint="Changed from userAgent to httpUserAgent to fix a new CF related bug in June 2025",
		dateVisited="" hint="Changed from date to dateVisited to fix a new CF related bug in June 2025"
	) returnformat="json" output="false"
			hint="Returns a json array to populate the visitor log grid." {

		// Verify the token
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			// Set the response
			response = "Invalid token";
			// Return it
			if (application.serverProduct eq 'Lucee') {
				// Do not serialize the response
				return response;
			} else {
				// Serialize the response
				serializedResponse = serializeJSON( response );
				// Send the response back to the client.
				return serializedResponse;
			}
			// Abort the process if the token is not validated.
			abort;
		}

		// Secure this function. This will abort the page and set a 403 status code if the user is not logged in
		secureFunction('EditUser');

		local.logArgs = {};
		// Note: the following options are used on the open source jsGrid. The Kendo commercial grid has client side filtering and these are not used.
		if (arguments.fullName neq '') {
			local.logArgs.fullName = arguments.fullName;
		}
		if (arguments.ipAddress neq '') {
			local.logArgs.ipAddress = arguments.ipAddress;
		}
		if (arguments.httpUserAgent neq '') {
			local.logArgs.httpUserAgent = arguments.httpUserAgent;
		}
		if (arguments.dateVisited neq '') {
			local.logArgs.date = arguments.dateVisited;
		}
		Data = application.blog.visitors.getAdminLog(argumentCollection = local.logArgs);

		// Return the data as a json object.
		local.jsonArgs = {};
		local.jsonArgs.hqlQueryObj = Data;
		local.jsonArgs.includeTotal = "false";
		// When we use server side paging, we need to override the total and specify a new total which is the sum of the entire query.
		local.jsonArgs.overRideTotal = "false";
		local.jsonArgs.newTotal = "";
		// The Kendo grid is not using the data handle, the jsGrid does.
		if (gridType eq 'jsGrid') {
			// The includeDataHandle is used when the format is json (or jsonp), however, the data handle is not included when you want to make a javascript object embedded in the page.
			local.jsonArgs.includeDataHandle = "true";
			// If the data handle is not used, this can be left blank. If you are going to use a service on the cfc, typically, the value would be 'data'.
			local.jsonArgs.dataHandleName = "data";
		} else {
			local.jsonArgs.includeDataHandle = "false";
			local.jsonArgs.dataHandleName = "";
		}
		// Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee.
		if (application.serverProduct eq 'Lucee') {
			local.jsonArgs.serializeData = "false";
		}
		jsonString = jsonArray.convertHqlQuery2JsonStruct(argumentCollection = local.jsonArgs);

		// Return the json string.
		return jsonString;

	}

	/* ****************************************************************************************************
		Visitor Log grid (read only)
	***************************************************************************************************** */

	remote function getVisitorLogForVirtualGrid(
		required csrfToken="",
		anonymousUserId="",
		ipAddressId="",
		postId="",
		peopleOnly="",
		sinceDays="",
		sinceMinutes="" hint="11-07: the admin home's Reading now card (whole minutes, at most a day).",
		referrerHost="",
		countryCode="" hint="2026-12-16: visits from one country (Visitor locations)."
	) returnformat="json" output="false"
			hint="One page of the visitor log for the Kendo virtual grid (2026-10-23, owner; the approach of 'Implementing a Kendo Virtualized Grid with ColdFusion'). The grid posts { take, skip, sort, filter } as JSON in the request body; the window's own limits come in the URL. Returns { data, total }." {
		var response = { "data": [], "total": 0 };
		var body = {};
		var page = {};
		var requestBody = "";
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		secureFunction('EditUser');
		// The JSON packet arrives as bytes: toString() before reading it (see Ben Nadel's "Posting JSON Data To The ColdFusion Server Using jQuery").
		requestBody = toString(getHttpRequestData().content);
		if (isJSON(requestBody)) { body = deserializeJSON(requestBody); }
		if (not isStruct(body)) { body = {}; }
		page = application.blog.visitors.getVisitorLogPage(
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
			referrerHost = lCase(trim(arguments.referrerHost)),
			countryCode = uCase(trim(arguments.countryCode))
		);
		response[ "data" ] = visitorLogGridRows(page.rows);
		response[ "total" ] = page.total;
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	private array function visitorLogGridRows(required array rows) output="false"
			hint="The rows of a getVisitorLogPage page as both Visitors grids (Kendo and jsGrid) read them: member details added, the date as yyyy-mm-ddTHH:nn:ss." {
		var result = [];
		var visitorRow = "";
		var visitorMemberIds = "";
		var visitorMembers = {};
		var visitorMember = {};
		var row = {};
		// Signed-in members: their name, email and picture for the "Signed in as" column, as getVisitorLogForGrid does.
		if (structKeyExists(application, "members") and arrayLen(arguments.rows)) {
			for (visitorRow in arguments.rows) {
				if (structKeyExists(visitorRow, "AnonymousUserId") and not isNull(visitorRow["AnonymousUserId"])) { visitorMemberIds = listAppend(visitorMemberIds, visitorRow["AnonymousUserId"]); }
			}
			visitorMembers = application.members.getVisitorMembers(visitorMemberIds);
		}
		// Quoted keys keep their case on Adobe ColdFusion. The date goes as yyyy-mm-ddTHH:nn:ss (no zone), which the grid reads as local time.
		for (visitorRow in arguments.rows) {
			visitorMember = (structKeyExists(visitorRow, "AnonymousUserId") and not isNull(visitorRow["AnonymousUserId"]) and structKeyExists(visitorMembers, visitorRow["AnonymousUserId"])) ? visitorMembers[visitorRow["AnonymousUserId"]] : {};
			row = {
				"VisitorLogId": visitorRow["VisitorLogId"] ?: "",
				"AnonymousUserId": visitorRow["AnonymousUserId"] ?: "",
				"IpAddressId": visitorRow["IpAddressId"] ?: "",
				"IpAddress": visitorRow["IpAddress"] ?: "",
				// Where the address is (2026-12-16, the Visitor locations plugin); empty when it's off or wasn't found.
				"CountryCode": visitorRow["CountryCode"] ?: "",
				"Country": visitorRow["Country"] ?: "",
				"Region": visitorRow["Region"] ?: "",
				"City": visitorRow["City"] ?: "",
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
			};
			arrayAppend(result, row);
		}
		return result;
	}

	remote function getVisitorLogForJsGrid(
		required csrfToken="",
		pageIndex="1",
		pageSize="15",
		sortField="",
		sortOrder="",
		// The column filters.
		anonymousUserId="",
		ipAddress="",
		fullName="",
		postTitle="",
		isBot="",
		dateVisited="",
		httpReferrer="",
		city="" hint="2026-12-16: the City column's filter (Visitor locations).",
		country="" hint="2026-12-16: the Country column's filter (Visitor locations).",
		// The window's limits (a visitor, an IP address, a post, or the admin home's people-this-week).
		fixedAnonymousUserId="",
		fixedIpAddressId="",
		fixedPostId="",
		peopleOnly="",
		sinceMinutes="" hint="11-07: the admin home's Reading now card.",
		sinceDays="",
		referrerHost="",
		countryCode=""
	) returnformat="json" output="false"
			hint="One page of the visitor log for the jsGrid (2026-10-24, owner: like the Kendo grid, it loaded up to 5000 rows at once). With pageLoading on, jsGrid sends pageIndex, pageSize, sortField, sortOrder and each column's filter value; they become getVisitorLogPage's skip, take, sort and filter, so both grids share one query. The window's own limits come in the URL as fixed* names, since the filters use the plain column names. Returns { data, itemsCount }." {
		var response = { "data": [], "itemsCount": 0 };
		var page = {};
		var size = isNumeric(arguments.pageSize) ? min(max(1, int(arguments.pageSize)), 100) : 15;
		var pageNumber = isNumeric(arguments.pageIndex) ? max(1, int(arguments.pageIndex)) : 1;
		var filters = [];
		// The Date column is named dateVisited in the grid (see getVisitorLogForGrid's note on the June 2025 CF update).
		var sortName = arguments.sortField eq "dateVisited" ? "Date" : arguments.sortField;
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		secureFunction('EditUser');
		// jsGrid's filter row, in the shape getVisitorLogPage takes (the Kendo grid sends that shape as it is).
		if (isNumeric(arguments.anonymousUserId)) { arrayAppend(filters, { field: "AnonymousUserId", operator: "eq", value: arguments.anonymousUserId }); }
		if (len(trim(arguments.ipAddress))) { arrayAppend(filters, { field: "IpAddress", operator: "contains", value: trim(arguments.ipAddress) }); }
		if (len(trim(arguments.fullName))) { arrayAppend(filters, { field: "FullName", operator: "contains", value: trim(arguments.fullName) }); }
		if (len(trim(arguments.postTitle))) { arrayAppend(filters, { field: "PostTitle", operator: "contains", value: trim(arguments.postTitle) }); }
		if (isBoolean(arguments.isBot)) { arrayAppend(filters, { field: "IsBot", operator: "eq", value: arguments.isBot }); }
		if (isDate(arguments.dateVisited)) { arrayAppend(filters, { field: "Date", operator: "eq", value: arguments.dateVisited }); }
		if (len(trim(arguments.httpReferrer))) { arrayAppend(filters, { field: "HttpReferrer", operator: "contains", value: trim(arguments.httpReferrer) }); }
		if (len(trim(arguments.city))) { arrayAppend(filters, { field: "City", operator: "contains", value: trim(arguments.city) }); }
		if (len(trim(arguments.country))) { arrayAppend(filters, { field: "Country", operator: "contains", value: trim(arguments.country) }); }
		page = application.blog.visitors.getVisitorLogPage(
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
			referrerHost = lCase(trim(arguments.referrerHost)),
			countryCode = uCase(trim(arguments.countryCode))
		);
		response[ "data" ] = visitorLogGridRows(page.rows);
		response[ "itemsCount" ] = page.total;
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function getTrafficSources(
		required csrfToken="",
		days="30",
		anonymousUserId="0"
	) returnformat="json" output="false"
			hint="The Traffic Sources window and the visitor detail window's Traffic Sources list (2026-10-25, owner): AdminHome.cfc getTrafficSources, for someone who may open the Visitor Log. days is 7, 30, 90 or 0 (everything in the log); anonymousUserId gives one visitor's sites." {
		var response = {};
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		secureFunction('EditUser');
		response = application.blog.getAdminHome().getTrafficSources(
			days = listFind("7,30,90,0", arguments.days) ? arguments.days : 30,
			anonymousUserId = isNumeric(arguments.anonymousUserId) ? max(0, int(arguments.anonymousUserId)) : 0
		);
		// The countries people came from (2026-12-16), while the Visitor locations plugin is on, with the credit its data needs.
		if (not (isNumeric(arguments.anonymousUserId) and arguments.anonymousUserId gt 0) and application.blog.plugins.hasGeo()) {
			response = duplicate(response);
			try {
				response["countries"] = application.blog.visitors.getTopCountries(sinceDays = (listFind("7,30,90", arguments.days) ? arguments.days : 3650), max = 15);
			} catch (any countryError) {
				response["countries"] = [];
			}
			response["geoCredit"] = application.blog.plugins.geoCredit();
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function getVisitorLogForGrid(
		required csrfToken="",
		required gridType="kendo" hint="Either Kendo or jsGrid",
		// 2026-11-22: read below but never declared, so a call without it stopped with an error.
		sinceMinutes="" hint="Only visits in the last this many minutes (whole minutes); empty for all.",

		// Arguments that may be supplied by the client jsGrid when filters are in place. These arguments are passed through the URL.
		anonymousUserId="",
		fullName="",
		postId="",
		postTitle="",
		hitCount="",
		ipAddressId="",
		ipAddress="",
		// These two args are not used as logical arguments, however, with strict argument matching after CF 2023 update 14, the grid will send extra variables to the cfc and cause an error.
		httpUserAgent="",
		isBot="",
		dateVisited="" hint="Changed from date to dateVisited to fix a new CF related bug in June 2025",
		// The admin home's Visitors card (2026-10-20): people only, the last few days. Names the grid's own filters never send.
		peopleOnly="",
		sinceDays=""
	) returnformat="json" output="false"
			hint="Returns a json array to populate the visitor log grid." {
		// The window passes an id in the URL (ie anonymousUserId=1) and the jsGrid filter of the same column sends an empty value with the same name (AnonymousUserId=). ColdFusion combines URL variables that have the same name into a list ('1,') and the query fails to convert this to a number. Use the first value.
		for (idArgument in listToArray("anonymousUserId,postId,ipAddressId")) {
			if (find(",", arguments[idArgument])) { arguments[idArgument] = listFirst(arguments[idArgument]); }
		}

		// Verify the token
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			// Set the response
			response = "Invalid token";
			// Return it
			if (application.serverProduct eq 'Lucee') {
				// Do not serialize the response
				return response;
			} else {
				// Serialize the response
				serializedResponse = serializeJSON( response );
				// Send the response back to the client.
				return serializedResponse;
			}
			// Abort the process if the token is not validated.
			abort;
		}

		// Secure this function. This will abort the page and set a 403 status code if the user is not logged in
		secureFunction('EditUser');

		local.logArgs = {};
		// Note: the following options are used on the open source jsGrid. The Kendo commercial grid has client side filtering and these are not used.
		if (arguments.anonymousUserId neq '') {
			local.logArgs.anonymousUserId = arguments.anonymousUserId;
		}
		if (arguments.fullName neq '') {
			local.logArgs.fullName = arguments.fullName;
		}
		if (arguments.postId neq '') {
			local.logArgs.postId = arguments.postId;
		}
		if (arguments.postTitle neq '') {
			local.logArgs.postTitle = arguments.postTitle;
		}
		if (arguments.hitCount neq '') {
			local.logArgs.hitCount = arguments.hitCount;
		}
		if (arguments.ipAddressId neq '') {
			local.logArgs.ipAddressId = arguments.ipAddressId;
		}
		if (arguments.ipAddress neq '') {
			local.logArgs.ipAddress = arguments.ipAddress;
		}
		if (arguments.httpUserAgent neq '') {
			local.logArgs.httpUserAgent = arguments.httpUserAgent;
		}
		if (arguments.isBot neq '') {
			local.logArgs.isBot = arguments.isBot;
		}
		if (arguments.dateVisited neq '') {
			local.logArgs.date = arguments.dateVisited;
		}
		if (isBoolean(arguments.peopleOnly) and arguments.peopleOnly) {
			local.logArgs.peopleOnly = "true";
		}
		if (isNumeric(arguments.sinceDays) and arguments.sinceDays gt 0) {
			local.logArgs.sinceDays = min(int(arguments.sinceDays), 366);
		}
		if (isNumeric(arguments.sinceMinutes) and arguments.sinceMinutes gt 0) {
			local.logArgs.sinceMinutes = min(int(arguments.sinceMinutes), 1440);
		}
		Data = application.blog.visitors.getVisitorLog(argumentCollection = local.logArgs);

		// Signed-in members (2026-10-17): their name, email and picture, for the "Signed in as" column (Members.cfc getVisitorMembers).
		var visitorMemberIds = "";
		var visitorRow = "";
		var visitorMembers = {};
		var visitorMember = {};
		if (structKeyExists(application, "members") and isArray(Data) and arrayLen(Data)) {
			visitorMemberIds = "";
			for (visitorRow in Data) {
				if (structKeyExists(visitorRow, "AnonymousUserId") and not isNull(visitorRow["AnonymousUserId"])) { visitorMemberIds = listAppend(visitorMemberIds, visitorRow["AnonymousUserId"]); }
			}
			visitorMembers = application.members.getVisitorMembers(visitorMemberIds);
			for (visitorRow in Data) {
				visitorMember = (structKeyExists(visitorRow, "AnonymousUserId") and not isNull(visitorRow["AnonymousUserId"]) and structKeyExists(visitorMembers, visitorRow["AnonymousUserId"])) ? visitorMembers[visitorRow["AnonymousUserId"]] : {};
				visitorRow["MemberName"] = structIsEmpty(visitorMember) ? "" : visitorMember.name;
				visitorRow["MemberEmail"] = structIsEmpty(visitorMember) ? "" : visitorMember.email;
				visitorRow["MemberPicture"] = structIsEmpty(visitorMember) ? "" : visitorMember.picture;
			}
		}

		// Return the data as a json object.
		local.jsonArgs = {};
		local.jsonArgs.hqlQueryObj = Data;
		local.jsonArgs.includeTotal = "false";
		// When we use server side paging, we need to override the total and specify a new total which is the sum of the entire query.
		local.jsonArgs.overRideTotal = "false";
		local.jsonArgs.newTotal = "";
		// The Kendo grid is not using the data handle, the jsGrid does.
		if (gridType eq 'jsGrid') {
			// The includeDataHandle is used when the format is json (or jsonp), however, the data handle is not included when you want to make a javascript object embedded in the page.
			local.jsonArgs.includeDataHandle = "true";
			// If the data handle is not used, this can be left blank. If you are going to use a service on the cfc, typically, the value would be 'data'.
			local.jsonArgs.dataHandleName = "data";
		} else {
			local.jsonArgs.includeDataHandle = "false";
			local.jsonArgs.dataHandleName = "";
		}
		// Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee.
		if (application.serverProduct eq 'Lucee') {
			local.jsonArgs.serializeData = "false";
		}
		jsonString = jsonArray.convertHqlQuery2JsonStruct(argumentCollection = local.jsonArgs);

		// Return the json string.
		return jsonString;

	}

	/* ****************************************************************************************************
		Error Log grid (read only)
	***************************************************************************************************** */

	remote function getErrorLogForGrid(
		required csrfToken="",
		required gridType="kendo" hint="Either Kendo or jsGrid",

		// Arguments that may be supplied by the client jsGrid when filters are in place. These arguments are passed through the URL.
		errorLogId="",
		errorURL="",
		errorEvent="",
		errorType="",
		errorMessage="",
		errorDetail="",
		errorTemplate="",
		numErrors="",
		resolved="",
		ipAddressId="",
		ipAddress="",
		httpUserAgent="",
		isBot="",
		date=""
	) returnformat="json" output="false"
			hint="Returns a json array to populate the visitor log grid." {

		// Verify the token
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			// Set the response
			response = "Invalid token";
			// Return it
			if (application.serverProduct eq 'Lucee') {
				// Do not serialize the response
				return response;
			} else {
				// Serialize the response
				serializedResponse = serializeJSON( response );
				// Send the response back to the client.
				return serializedResponse;
			}
			// Abort the process if the token is not validated.
			abort;
		}

		// Secure this function. This will abort the page and set a 403 status code if the user is not logged in
		secureFunction('EditUser');

		local.logArgs = {};
		// Note: the following options are used on the open source jsGrid. The Kendo commercial grid has client side filtering and these are not used.
		if (arguments.errorLogId neq '') {
			local.logArgs.errorLogId = arguments.errorLogId;
		}
		if (arguments.errorURL neq '') {
			local.logArgs.errorURL = arguments.errorURL;
		}
		if (arguments.errorEvent neq '') {
			local.logArgs.errorEvent = arguments.errorEvent;
		}
		if (arguments.errorType neq '') {
			local.logArgs.errorType = arguments.errorType;
		}
		if (arguments.errorMessage neq '') {
			local.logArgs.errorMessage = arguments.errorMessage;
		}
		if (arguments.errorDetail neq '') {
			local.logArgs.errorDetail = arguments.errorDetail;
		}
		if (arguments.errorTemplate neq '') {
			local.logArgs.errorTemplate = arguments.errorTemplate;
		}
		if (arguments.numErrors neq '') {
			local.logArgs.numErrors = arguments.numErrors;
		}
		if (arguments.resolved neq '') {
			local.logArgs.resolved = arguments.resolved;
		}
		if (arguments.ipAddressId neq '') {
			local.logArgs.ipAddressId = arguments.ipAddressId;
		}
		if (arguments.ipAddress neq '') {
			local.logArgs.ipAddress = arguments.ipAddress;
		}
		if (arguments.httpUserAgent neq '') {
			local.logArgs.httpUserAgent = arguments.httpUserAgent;
		}
		if (arguments.isBot neq '') {
			local.logArgs.isBot = arguments.isBot;
		}
		if (arguments.date neq '') {
			local.logArgs.date = arguments.date;
		}
		Data = application.blog.visitors.getErrorLog(argumentCollection = local.logArgs);

		// Return the data as a json object.
		local.jsonArgs = {};
		local.jsonArgs.hqlQueryObj = Data;
		local.jsonArgs.includeTotal = "false";
		// When we use server side paging, we need to override the total and specify a new total which is the sum of the entire query.
		local.jsonArgs.overRideTotal = "false";
		local.jsonArgs.newTotal = "";
		// The Kendo grid is not using the data handle, the jsGrid does.
		if (gridType eq 'jsGrid') {
			// The includeDataHandle is used when the format is json (or jsonp), however, the data handle is not included when you want to make a javascript object embedded in the page.
			local.jsonArgs.includeDataHandle = "true";
			// If the data handle is not used, this can be left blank. If you are going to use a service on the cfc, typically, the value would be 'data'.
			local.jsonArgs.dataHandleName = "data";
		} else {
			local.jsonArgs.includeDataHandle = "false";
			local.jsonArgs.dataHandleName = "";
		}
		// Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee.
		if (application.serverProduct eq 'Lucee') {
			local.jsonArgs.serializeData = "false";
		}
		jsonString = jsonArray.convertHqlQuery2JsonStruct(argumentCollection = local.jsonArgs);

		// Return the json string.
		return jsonString;

	}

	remote function exportErrorLog(
		required csrfToken="",
		ipAddressId=""
	) returnformat="plain" output="false"
			hint="The Error Log as an Excel file (5.0.x, 2026-10-31, owner): the same rows the grid shows (the newest 10,000, or one IP's with ipAddressId) with more columns, written by ExcelExport.cfc. A download, so it is opened as a link, not by Ajax." {
		var rows = [];
		var columns = [];
		var exporter = "";
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			cfheader(statuscode="403");
			return "Invalid token";
		}
		// The same rights as the Error Log grid.
		secureFunction('EditUser');
		if (len(arguments.ipAddressId) and isNumeric(arguments.ipAddressId)) {
			rows = application.blog.visitors.getErrorLog(ipAddressId = arguments.ipAddressId);
		} else {
			rows = application.blog.visitors.getErrorLog();
		}
		// The stack trace is left out: it is long, and in the error's own window.
		columns = [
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
			{ field: "City", title: "City", width: 18 },
			{ field: "Region", title: "Region", width: 18 },
			{ field: "Country", title: "Country", width: 18 },
			{ field: "IsBot", title: "Bot", type: "boolean" },
			{ field: "FullName", title: "Signed-in user", width: 20 },
			{ field: "HttpUserAgent", title: "Browser (user agent)", width: 50 }
		];
		exporter = createObject("component", application.modelsComponentPath & ".ExcelExport");
		exporter.send(exporter.build(rows, columns, "Error Log"), "error-log-" & dateFormat(now(), "yyyy-mm-dd") & ".xlsx");
	}

	remote function exportVisitorLog(
		required csrfToken="",
		anonymousUserId="",
		ipAddressId="",
		postId="",
		fixedAnonymousUserId="",
		fixedIpAddressId="",
		fixedPostId="",
		peopleOnly="",
		sinceDays="",
		referrerHost="",
		countryCode=""
	) returnformat="plain" output="false"
			hint="The Visitor Log as an Excel file (2026-10-31, owner): the newest 10,000 visits, within the same limits as the grid it is opened from (a visitor, an IP address, a post, people this week, or visits from one site). Takes either grid's names for them. ExcelExport.cfc." {
		var page = {};
		var exporter = "";
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			cfheader(statuscode="403");
			return "Invalid token";
		}
		secureFunction('EditUser');
		page = application.blog.visitors.getVisitorLogPage(
			skip = 0,
			take = 10000,
			maxTake = 10000,
			anonymousUserId = listFirst(len(arguments.fixedAnonymousUserId) ? arguments.fixedAnonymousUserId : arguments.anonymousUserId),
			ipAddressId = listFirst(len(arguments.fixedIpAddressId) ? arguments.fixedIpAddressId : arguments.ipAddressId),
			postId = listFirst(len(arguments.fixedPostId) ? arguments.fixedPostId : arguments.postId),
			peopleOnly = isBoolean(arguments.peopleOnly) and arguments.peopleOnly,
			sinceDays = isNumeric(arguments.sinceDays) ? min(int(arguments.sinceDays), 366) : 0,
			referrerHost = lCase(trim(arguments.referrerHost)),
			countryCode = uCase(trim(arguments.countryCode))
		);
		// A visit with no post is the home page (or another page that is not a post).
		for (local.row in page.rows) {
			if (not len(local.row["PostTitle"] ?: "")) { local.row["PostTitle"] = (local.row["VisitingHomePage"] ?: false) eq true ? "The home page" : ""; }
		}
		exporter = createObject("component", application.modelsComponentPath & ".ExcelExport");
		exporter.send(exporter.build(page.rows, [
			{ field: "Date", title: "Date", type: "date" },
			{ field: "PostTitle", title: "Page", width: 50 },
			{ field: "IpAddress", title: "IP address", width: 18 },
			{ field: "City", title: "City", width: 18 },
			{ field: "Region", title: "Region", width: 18 },
			{ field: "Country", title: "Country", width: 18 },
			{ field: "FullName", title: "Signed-in user", width: 20 },
			{ field: "IsBot", title: "Bot", type: "boolean" },
			{ field: "HitCount", title: "Visitor's hits", type: "number" },
			{ field: "HttpReferrer", title: "Came from", width: 45 },
			{ field: "HttpUserAgent", title: "Browser (user agent)", width: 50 },
			{ field: "AnonymousUserId", title: "Visitor Id", type: "number" }
		], "Visitor Log"), "visitor-log-" & dateFormat(now(), "yyyy-mm-dd") & ".xlsx");
	}

	remote function saveErrorLog(
		required csrfToken="" hint="Pass in the csrfToken",
		required any errorLogId hint="Pass in the errorLogId",
		resolved="false" hint="Was this resolved?",
		notes="" hint="Resolution notes"
	) returnformat="json" output="false"
			hint="Saves the resolved and notes fields to the database. Used by the errorDetail form." {

		// Verify the csrftoken.
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			// Set the response
			response = "Invalid token";
			// Return it
			if (application.serverProduct eq 'Lucee') {
				// Do not serialize the response
				return response;
			} else {
				// Serialize the response
				serializedResponse = serializeJSON( response );
				// Send the response back to the client.
				return serializedResponse;
			}
			// Abort the process if the token is not validated.
			abort;
		}

		// Secure this function. This will abort the page and set a 403 status code if the user is not logged in
		secureFunction('ReleasePost');

		transaction {

			// Update the database.
			// Load the entity.
			ErrorLogDbObj = entityLoad("ErrorLog", { ErrorLogId = arguments.errorLogId }, "true" );
			// Save the resolved and notes field
			ErrorLogDbObj.setResolved(arguments.resolved);
			ErrorLogDbObj.setResolutionNotes(arguments.notes);
			// Save it
			EntitySave(ErrorLogDbObj);

		}

		// Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee.
		if (application.serverProduct eq 'Lucee') {
			thisResponse = arguments.errorLogId;
		} else {
			thisResponse = serializeJSON( arguments.errorLogId );
		}

		return thisResponse;
	}

	remote function deleteErrorLogViaJsGrid(
		required csrfToken="" hint="Pass in the csrfToken",
		required any errorLogId hint="Pass in the errorLogId"
	) returnformat="json" output="false"
			hint="Deletes an error log entry via the jsGrid or the Delete button on errorDetail.cfm." {

		// Verify the csrftoken.
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			// Set the response
			response = "Invalid token";
			// Return it
			if (application.serverProduct eq 'Lucee') {
				// Do not serialize the response
				return response;
			} else {
				// Serialize the response
				serializedResponse = serializeJSON( response );
				// Send the response back to the client.
				return serializedResponse;
			}
			// Abort the process if the token is not validated.
			abort;
		}

		// Secure this function. This will abort the page and set a 403 status code if the user is not logged in
		secureFunction('ReleasePost');

		// Delete the row with a bulk HQL DELETE rather than loading the entity and calling EntityDelete() - ErrorLog.AnonymousUserRef is cascade="all", and EntityDelete() on this side risks Hibernate cascading the delete onto the shared AnonymousUser row, which may still be referenced by other ErrorLog/VisitorLog rows for that same visitor. cleanUpLogs() (blog.cfc) uses this same bulk-DELETE approach on ErrorLog for the same reason, and notes it may error on Lucee - hence the cftry here too.
		try {
			deleteErrorLogQuery = ormExecuteQuery("
				DELETE FROM ErrorLog
				WHERE ErrorLogId = :errorLogId
			", { errorLogId = javaCast("int", arguments.errorLogId) });
		} catch (any cfcatch) {
			// Say so (2026-11-20): it used to do nothing, so the row vanished from the grid even when it was still in the log.
			cfheader(statuscode="500");
			return "The error log entry could not be deleted: " & cfcatch.message;
		}

		// Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee.
		if (application.serverProduct eq 'Lucee') {
			thisResponse = arguments.errorLogId;
		} else {
			thisResponse = serializeJSON( arguments.errorLogId );
		}

		return thisResponse;
	}

	remote function deleteErrorLogViaKendoGrid(
		required csrfToken="" hint="Pass in the csrfToken",
		/* Note: when using the Kendo grid, the incoming string argument will be like so:
		models: [{"ErrorLogId":42,"ErrorMessage":"...", ...}] */
		required string models="" hint="This argument is bound to the model of the kendo grid. The models is a json string that is sent to this function via ajax whenever a row is destroyed."
	) returnformat="json" output="false"
			hint="Deletes one or more error log entries via the Kendo grid's destroy command." {

		// Verify the csrftoken.
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			// Set the response
			response = "Invalid token";
			// Return it
			if (application.serverProduct eq 'Lucee') {
				// Do not serialize the response
				return response;
			} else {
				// Serialize the response
				serializedResponse = serializeJSON( response );
				// Send the response back to the client.
				return serializedResponse;
			}
			// Abort the process if the token is not validated.
			abort;
		}

		// Secure this function. This will abort the page and set a 403 status code if the user is not logged in
		secureFunction('ReleasePost');

		// Remove the models in the string
		thisStr = replaceNoCase(models, 'models=', '', 'one');
		// Decode the string and make it into an array
		thisStr = urlDecode(thisStr);
		// Use the deserialize function to get at the underlying data.
		thisStruct = deserializeJson(thisStr, false);

		// Loop thru the struct. There is normally just one row (this grid does not use batch editing), but the Kendo grid always sends an array.
		for (i in thisStruct) {
			param name="thisErrorLogId" default="" type="any";
			try {
				// Get the selected value of the field
				thisErrorLogId = i['ErrorLogId'];
			} catch (any cfcatch) {
				error = "one of the variables was not defined.";
			}

			// See deleteErrorLogViaJsGrid above for why this uses a bulk HQL DELETE instead of EntityDelete().
			try {
				deleteErrorLogQuery = ormExecuteQuery("
					DELETE FROM ErrorLog
					WHERE ErrorLogId = :errorLogId
				", { errorLogId = javaCast("int", thisErrorLogId) });
			} catch (any cfcatch) {
				// Say so (2026-11-20): it used to do nothing, so the row vanished from the grid even when it was still in the log.
				cfheader(statuscode="500");
				return "The error log entry could not be deleted: " & cfcatch.message;
			}
		}

		jsonString = [];

		return jsonString;
	}

	/* ****************************************************************************************************
		Ban Visitors (createAdminInterfaceWindow(66)). Bans/unbans anonymous visitors by IP address or by
		HTTP User-Agent string using a Kendo MultiSelect. See blog.cfc's getDistinctIpAddresses,
		getDistinctHttpUserAgents, setIpAddressBan, setHttpUserAgentBan, and isVisitorBanned.
	***************************************************************************************************** */

	remote function getIpAddressesForMultiSelect(
		required csrfToken=""
	) returnformat="json" output="false"
			hint="Returns every unique IP address logged for this blog (and its ban status) to populate the Kendo MultiSelect on the Ban Visitors admin interface." {

		// Verify the token
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			// Set the response
			response = "Invalid token";
			// Return it
			if (application.serverProduct eq 'Lucee') {
				// Do not serialize the response
				return response;
			} else {
				// Serialize the response
				serializedResponse = serializeJSON( response );
				// Send the response back to the client.
				return serializedResponse;
			}
			// Abort the process if the token is not validated.
			abort;
		}

		// Secure this function. This will abort the page and set a 403 status code if the user is not logged in
		secureFunction('EditUser');

		Data = application.blog.visitors.getDistinctIpAddresses();

		if (application.serverProduct eq 'Lucee') {
			return Data;
		} else {
			return serializeJSON(Data);
		}
	}

	remote function getHttpUserAgentsForMultiSelect(
		required csrfToken=""
	) returnformat="json" output="false"
			hint="Returns every unique HTTP User-Agent string logged for this blog (and its ban status) to populate the Kendo MultiSelect on the Ban Visitors admin interface." {

		// Verify the token
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			// Set the response
			response = "Invalid token";
			// Return it
			if (application.serverProduct eq 'Lucee') {
				// Do not serialize the response
				return response;
			} else {
				// Serialize the response
				serializedResponse = serializeJSON( response );
				// Send the response back to the client.
				return serializedResponse;
			}
			// Abort the process if the token is not validated.
			abort;
		}

		// Secure this function. This will abort the page and set a 403 status code if the user is not logged in
		secureFunction('EditUser');

		Data = application.blog.visitors.getDistinctHttpUserAgents();

		if (application.serverProduct eq 'Lucee') {
			return Data;
		} else {
			return serializeJSON(Data);
		}
	}

	remote function saveAnonymousUserBan(
		required csrfToken="" hint="Pass in the csrfToken",
		required banType="" hint="Either 'ip' or 'userAgent'.",
		banValues="[]" hint="JSON-encoded array of values to ban.",
		unbanValues="[]" hint="JSON-encoded array of values to unban.",
		note="" hint="Optional reason/notes for the ban."
	) returnformat="json" output="false"
			hint="Bans and/or unbans IP addresses or User-Agent strings selected via the Kendo MultiSelect on the Ban Visitors admin interface. banValues/unbanValues are each a JSON-encoded array of strings." {

		// Verify the csrftoken.
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			// Set the response
			response = "Invalid token";
			// Return it
			if (application.serverProduct eq 'Lucee') {
				// Do not serialize the response
				return response;
			} else {
				// Serialize the response
				serializedResponse = serializeJSON( response );
				// Send the response back to the client.
				return serializedResponse;
			}
			// Abort the process if the token is not validated.
			abort;
		}

		// Secure this function. This will abort the page and set a 403 status code if the user is not logged in
		secureFunction('EditUser');

		// Parse the JSON arrays sent from the Kendo MultiSelect. We can't rely on a delimited list here since User-Agent strings routinely contain commas (eg. "KHTML, like Gecko").
		try {
			banArray = deserializeJSON(arguments.banValues);
		} catch (any cfcatch) {
			banArray = [];
		}
		try {
			unbanArray = deserializeJSON(arguments.unbanValues);
		} catch (any cfcatch) {
			unbanArray = [];
		}

		success = true;

		if (arguments.banType eq 'userAgent') {
			if (arrayLen(banArray)) {
				banSuccess = application.blog.visitors.setHttpUserAgentBan(
					httpUserAgents = banArray,
					banned = "true",
					note = arguments.note
				);
				success = success and banSuccess;
			}
			if (arrayLen(unbanArray)) {
				unbanSuccess = application.blog.visitors.setHttpUserAgentBan(
					httpUserAgents = unbanArray,
					banned = "false",
					note = ""
				);
				success = success and unbanSuccess;
			}
		} else {
			if (arrayLen(banArray)) {
				banSuccess = application.blog.visitors.setIpAddressBan(
					ipAddresses = banArray,
					banned = "true",
					note = arguments.note
				);
				success = success and banSuccess;
			}
			if (arrayLen(unbanArray)) {
				unbanSuccess = application.blog.visitors.setIpAddressBan(
					ipAddresses = unbanArray,
					banned = "false",
					note = ""
				);
				success = success and unbanSuccess;
			}
		}

		if (application.serverProduct eq 'Lucee') {
			return success;
		} else {
			return serializeJSON(success);
		}
	}

	/* ****************************************************************************************************
		Banned Users grid (read only, jsGrid - createAdminInterfaceWindow(67)). Shows every anonymous visitor
		whose IP address or HTTP User-Agent is currently banned via the Ban Visitors admin interface
		(createAdminInterfaceWindow(66)). See blog.cfc's getBannedAnonymousUsers.
	***************************************************************************************************** */

	remote function getBannedUsersForGrid(
		required csrfToken="",
		required gridType="jsGrid" hint="Either Kendo or jsGrid",
		AnonymousUserId="",
		IpAddress="",
		HttpUserAgent="",
		FullName="",
		BannedBy="",
		BanReason="",
		BannedDate="",
		// jsGrid sends these two automatically (not typed by the admin) whenever a sortable column header is clicked - see bannedUsers.cfm (sorting: true).
		sortField="",
		sortOrder=""
	) returnformat="json" output="false"
			hint="Returns a json array to populate the Banned Users grid." {

		// Verify the token
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			// Set the response
			response = "Invalid token";
			// Return it
			if (application.serverProduct eq 'Lucee') {
				// Do not serialize the response
				return response;
			} else {
				// Serialize the response
				serializedResponse = serializeJSON( response );
				// Send the response back to the client.
				return serializedResponse;
			}
			// Abort the process if the token is not validated.
			abort;
		}

		// Secure this function. This will abort the page and set a 403 status code if the user is not logged in
		secureFunction('EditUser');

		local.bannedArgs = {};
		// Note: the following options are used on the open source jsGrid. The Kendo commercial grid has client side filtering and these are not used.
		if (arguments.AnonymousUserId neq '') {
			local.bannedArgs.anonymousUserId = arguments.AnonymousUserId;
		}
		if (arguments.IpAddress neq '') {
			local.bannedArgs.ipAddress = arguments.IpAddress;
		}
		if (arguments.HttpUserAgent neq '') {
			local.bannedArgs.httpUserAgent = arguments.HttpUserAgent;
		}
		if (arguments.FullName neq '') {
			local.bannedArgs.fullName = arguments.FullName;
		}
		if (arguments.BannedBy neq '') {
			local.bannedArgs.bannedBy = arguments.BannedBy;
		}
		if (arguments.BanReason neq '') {
			local.bannedArgs.banReason = arguments.BanReason;
		}
		if (arguments.BannedDate neq '') {
			local.bannedArgs.bannedDate = arguments.BannedDate;
		}
		if (arguments.sortField neq '') {
			local.bannedArgs.sortField = arguments.sortField;
		}
		if (arguments.sortOrder neq '') {
			local.bannedArgs.sortOrder = arguments.sortOrder;
		}
		Data = application.blog.visitors.getBannedAnonymousUsers(argumentCollection = local.bannedArgs);

		// Return the data as a json object.
		local.jsonArgs = {};
		local.jsonArgs.hqlQueryObj = Data;
		local.jsonArgs.includeTotal = "false";
		// When we use server side paging, we need to override the total and specify a new total which is the sum of the entire query.
		local.jsonArgs.overRideTotal = "false";
		local.jsonArgs.newTotal = "";
		// The Kendo grid is not using the data handle, the jsGrid does.
		if (gridType eq 'jsGrid') {
			// The includeDataHandle is used when the format is json (or jsonp), however, the data handle is not included when you want to make a javascript object embedded in the page.
			local.jsonArgs.includeDataHandle = "true";
			// If the data handle is not used, this can be left blank. If you are going to use a service on the cfc, typically, the value would be 'data'.
			local.jsonArgs.dataHandleName = "data";
		} else {
			local.jsonArgs.includeDataHandle = "false";
			local.jsonArgs.dataHandleName = "";
		}
		// Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee.
		if (application.serverProduct eq 'Lucee') {
			local.jsonArgs.serializeData = "false";
		}
		jsonString = jsonArray.convertHqlQuery2JsonStruct(argumentCollection = local.jsonArgs);

		// Return the json string.
		return jsonString;

	}

	/* ****************************************************************************************************
		Search Query grid (read only)
	***************************************************************************************************** */

	remote function getSearchQueryForGrid(
		required csrfToken="",
		required gridType="kendo" hint="Either Kendo or jsGrid",

		// Arguments that may be supplied by the client jsGrid when filters are in place. These arguments are passed through the URL.
		searchQueryId="",
		searchQuery="",
		anonymousUserId="",
		fullName="",
		ipAddress="",
		httpUserAgent="",
		date=""
	) returnformat="json" output="false"
			hint="Returns a json array to populate the search log grid." {

		// Verify the token
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			// Set the response
			response = "Invalid token";
			// Return it
			if (application.serverProduct eq 'Lucee') {
				// Do not serialize the response
				return response;
			} else {
				// Serialize the response
				serializedResponse = serializeJSON( response );
				// Send the response back to the client.
				return serializedResponse;
			}
			// Abort the process if the token is not validated.
			abort;
		}

		// Secure this function. This will abort the page and set a 403 status code if the user is not logged in
		secureFunction('EditUser');

		local.searchArgs = {};
		// Note: the following options are used on the open source jsGrid. The Kendo commercial grid has client side filtering and these are not used.
		if (arguments.searchQueryId neq '') {
			local.searchArgs.searchQueryId = arguments.searchQueryId;
		}
		if (arguments.anonymousUserId neq '') {
			local.searchArgs.anonymousUserId = arguments.anonymousUserId;
		}
		if (arguments.searchQuery neq '') {
			local.searchArgs.searchQuery = arguments.searchQuery;
		}
		if (arguments.fullName neq '') {
			local.searchArgs.fullName = arguments.fullName;
		}
		if (arguments.ipAddress neq '') {
			local.searchArgs.ipAddress = arguments.ipAddress;
		}
		if (arguments.httpUserAgent neq '') {
			local.searchArgs.httpUserAgent = arguments.httpUserAgent;
		}
		if (arguments.date neq '') {
			local.searchArgs.date = arguments.date;
		}
		Data = application.blog.visitors.getSearchQuery(argumentCollection = local.searchArgs);

		// Return the data as a json object.
		local.jsonArgs = {};
		local.jsonArgs.hqlQueryObj = Data;
		local.jsonArgs.includeTotal = "false";
		// When we use server side paging, we need to override the total and specify a new total which is the sum of the entire query.
		local.jsonArgs.overRideTotal = "false";
		local.jsonArgs.newTotal = "";
		// The Kendo grid is not using the data handle, the jsGrid does.
		if (gridType eq 'jsGrid') {
			// The includeDataHandle is used when the format is json (or jsonp), however, the data handle is not included when you want to make a javascript object embedded in the page.
			local.jsonArgs.includeDataHandle = "true";
			// If the data handle is not used, this can be left blank. If you are going to use a service on the cfc, typically, the value would be 'data'.
			local.jsonArgs.dataHandleName = "data";
		} else {
			local.jsonArgs.includeDataHandle = "false";
			local.jsonArgs.dataHandleName = "";
		}
		// Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee.
		if (application.serverProduct eq 'Lucee') {
			local.jsonArgs.serializeData = "false";
		}
		jsonString = jsonArray.convertHqlQuery2JsonStruct(argumentCollection = local.jsonArgs);

		// Return the json string.
		return jsonString;

	}

	remote function getAdminTraffic(
		required string csrfToken=""
	) returnformat="json" output="false"
			hint="The admin home's traffic cards (5.0): AdminHome.cfc getTraffic, for someone signed in who may open the Visitor Log." {
		var response = { "success": false, "traffic": {} };
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		// Who may open the Visitor Log (2026-12-16): it was anyone signed in, and it has the top countries now.
		if (application.Udf.isLoggedIn() and application.blog.users.windowOpens(48)) {
			try {
				response[ "traffic" ] = application.blog.getAdminHome().getTraffic();
				response[ "success" ] = true;
			} catch (any cfcatch) { response[ "message" ] = cfcatch.message; }
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function sendErrorSummaryNow(
		required string csrfToken=""
	) returnformat="json" output="false"
			hint="Blog Options (2026-10-18): sends the error summary for the last 24 hours right away (ErrorDigest.cfc send), without changing when tonight's is due. Returns { errors, distinct, sent }." {
		var response = { "errors": 0, "distinct": 0, "sent": false };
		var result = {};
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		secureFunction('EditServerSetting');
		if (application.Udf.isLoggedIn()) {
			result = application.blog.getErrorDigest().send(dateTimeFormat(dateAdd("h", -24, application.blog.blogNow()), "yyyy-mm-dd HH:nn:ss"));
			response = { "errors": result.errors, "distinct": result.distinct, "sent": result.sent };
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

}
