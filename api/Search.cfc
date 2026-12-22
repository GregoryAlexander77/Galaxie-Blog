component displayName="Search" extends="ApiBase" output="false" hint="The admin home's search box (owner, 2026-12-11): models/AdminSearch.cfc search(), for someone signed in. What it finds depends on what that person may open." {

	remote function adminSearch(
		required string csrfToken = "",
		string term = ""
	) returnformat="json" output="false"
			hint="Posts, pages, page collections, comments, categories, tags, pictures, admin users, members, IP addresses, products, orders, bookings, form entries and settings that match the words. Returns { success, results: [{ group, name, detail, icon, win, a1, a2, url, img }] }." {
		var response = { "success": false, "results": [] };
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		if (application.Udf.isLoggedIn()) {
			try {
				var searchObj = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".models.AdminSearch" : "models.AdminSearch");
				response[ "results" ] = searchObj.search(arguments.term, session.capabilityList ?: "", session.roles ?: "");
				response[ "success" ] = true;
			} catch (any cfcatch) {
				response[ "message" ] = "The search didn't work.";
				try { cflog(file="galaxieBlogErrors", type="warning", text=(request.galaxieLogSite ?: "") & "adminSearch: #cfcatch.message# #cfcatch.detail#"); } catch (any e) {}
			}
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

}
