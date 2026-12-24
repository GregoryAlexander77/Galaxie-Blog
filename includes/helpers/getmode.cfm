<!---
	Name         : blog\client\tags\getmode.cfm
	Author       : Raymond Camden/Gregory Alexander
	Created      : 02/09/06
	History      : Check GitHub
This tag sets the params that are sent to the getPost query. Most (but not all) params are set by URL.
--->
<cfscript>
	param name="url.mode" default="";
	param name="attributes.r_params" type="variableName";
	params = structNew();
	// //******************************************************************************************************************
	// 			Set the start row for pagination
	// //********************************************************************************************************************
	param name="url.startrow" default="1";
	if (not isNumeric(url.startrow) or url.startrow lte 0 or round(url.startrow) neq url.startrow) {
		url.startrow = 1;
	}
	// Set the start row
	if (not isValid("integer", url.startrow)) {
		url.startrow = 1;
	}
	params.startrow = url.startrow;
	// Preset the maxEntries var. This will be reset to a higher value when looking at categories or reset to 1 when in alias or entry mode.
	params.maxEntries = application.maxEntries;
	// //******************************************************************************************************************
	// 			Delete previously set vars for day, month, year
	// //********************************************************************************************************************
	if (isDefined("url.day") and (not isNumeric(url.day) or val(url.day) is not url.day)) {
		structDelete(url,"day");
	}
	if (isDefined("url.month") and (not isNumeric(url.month) or val(url.month) is not url.month)) {
		structDelete(url,"month");
	}
	if (isDefined("url.year") and (not isNumeric(url.year) or val(url.year) is not url.year)) {
		structDelete(url,"year");
	}
	// //******************************************************************************************************************
	// 			Determine the params based upon the page mode.
	// //********************************************************************************************************************
	if (url.mode eq 'page') {
		params.byAlias = url.alias;
	} else if (url.mode is "alias" and isDefined("url.alias") and len(trim(url.alias))) {
		params.byAlias = url.alias;
	} else if (url.mode is "entry" and isDefined("url.entry")) {
		params.byEntry = url.entry;
		// Not a post in a language that isn't shown to readers yet; an editor's preview (?showPendingPosts) does show it.
		if (not (structKeyExists(url, "showPendingPosts") and application.Udf.isLoggedIn())) {
			params.shownLanguagesOnly = true;
		}
	} else if (url.mode is "day" and isDefined("url.day") and isDefined("url.month") and url.month gte 1 and url.month lte 12 and isDefined("url.year")) {
		params.byDay = val(url.day);
		params.byMonth = val(url.month);
		params.byYear = val(url.year);
		month = val(url.month);
		year = val(url.year);
	} else if (url.mode is "month" and isDefined("url.month") and url.month gte 1 and url.month lte 12 and isDefined("url.year")) {
		params.byMonth = val(url.month);
		params.byYear = val(url.year);
		month = val(url.month);
		year = val(url.year);
	} else if (url.mode is "category" and isDefined("url.categoryId")) {
		params.byCat = url.categoryId;
		// Since version 3.5ish, the blog now shows the posts as a card when in category or tag mode. Since the posts are condensed, we can show more of the posts.
	} else if (url.mode is "tag" and isDefined("url.tagId")) {
		params.byTag = url.tagId;
	} else if (url.mode is "postedby" and isDefined("url.postedby")) {
		params.byPosted = url.postedby;
	} else if (url.mode is "search" and (isDefined("form.search") or isDefined("url.search"))) {
		if (isDefined("url.search")) {
			form.search = url.search;
		}
		params.searchTerms = encodeForHTML(form.search);
		// Dont log pages
		if (url.startrow neq 1) {
			params.dontlogsearch = true;
		}
	} else {
		url.mode = "full";
	}
	// If user is logged in an has an admin role, then show all entries
	if (application.Udf.isLoggedIn() and structKeyExists(url, "adminview") and url.adminview) {
		params.releasedonly = false;
		// // Ensures admins wont see unreleased on main page. //
	} else {
		params.releasedonly = true;
	}
	caller[attributes.r_params] = params;
</cfscript>

<cfexit method="exitTag">
