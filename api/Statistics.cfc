component displayName="Statistics" extends="ApiBase" output="false" hint="The Statistics window's numbers (2026-12-17, owner): the visitor log's daily summary and engagement, for someone who may open the Visitor Log. See models/services/Statistics.cfc." {

	remote function getStatistics(
		required csrfToken="",
		fromDay="" hint="yyyy-mm-dd; 30 days before toDay when empty",
		toDay="" hint="yyyy-mm-dd; today when empty",
		grain="" hint="day, week or month; empty picks one for the period's length"
	) returnformat="json" output="false" hint="Everything the Statistics window draws for the period." {
		var response = {};
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		secureFunction('EditUser');
		try {
			response = application.blog.getStatistics().getStatistics(fromDay = toString(arguments.fromDay), toDay = toString(arguments.toDay), grain = toString(arguments.grain));
			if (application.blog.plugins.hasGeo()) {
				response["geoCredit"] = application.blog.plugins.geoCredit();
			}
		} catch (any cfcatch) {
			cflog(file="galaxieBlogErrors", type="error", text=(request.galaxieLogSite ?: "") & "Statistics could not be worked out: #cfcatch.message# #cfcatch.detail#");
			response = { "error": "The statistics could not be worked out. The error is in the galaxieBlogErrors log." };
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function getPostSeries(
		required csrfToken="",
		postId="0",
		fromDay="",
		toDay="",
		grain=""
	) returnformat="json" output="false" hint="One post's people and reads over the period (the Statistics window, when a post is clicked)." {
		var response = {};
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		secureFunction('EditUser');
		try {
			response = application.blog.getStatistics().getPostSeries(postId = isNumeric(arguments.postId) ? max(0, int(arguments.postId)) : 0, fromDay = toString(arguments.fromDay), toDay = toString(arguments.toDay), grain = toString(arguments.grain));
		} catch (any cfcatch) {
			cflog(file="galaxieBlogErrors", type="error", text=(request.galaxieLogSite ?: "") & "Statistics: a post's reads could not be worked out: #cfcatch.message# #cfcatch.detail#");
			response = { "error": "The post's reads could not be worked out." };
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function getDrill(
		required csrfToken="",
		kind="" hint="country, region, city, site, engine, type, engagement, hour or post",
		key="",
		fromDay="",
		toDay="",
		grain=""
	) returnformat="json" output="false" hint="What's behind something clicked on a Statistics chart (2026-12-20): see models/services/Statistics.cfc getDrill." {
		var response = {};
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		secureFunction('EditUser');
		try {
			response = application.blog.getStatistics().getDrill(kind = left(toString(arguments.kind), 20), key = left(toString(arguments.key), 255), fromDay = toString(arguments.fromDay), toDay = toString(arguments.toDay), grain = toString(arguments.grain));
		} catch (any cfcatch) {
			cflog(file="galaxieBlogErrors", type="error", text=(request.galaxieLogSite ?: "") & "Statistics: a drill-down could not be worked out: #cfcatch.message# #cfcatch.detail#");
			response = { "error": "This could not be worked out. The error is in the galaxieBlogErrors log." };
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function getVisitors(
		required csrfToken="",
		kind="" hint="country, region, city, site, engine, type, post, hour or visits",
		key="",
		fromDay="",
		toDay="",
		showIp="false" hint="true: the whole IP addresses (masked otherwise); noted in the admin log"
	) returnformat="json" output="false" hint="The visitors behind a Statistics drill-down (2026-12-26): see models/services/Statistics.cfc visitorList. Only for someone who may open the Visitor Log." {
		var response = {};
		var show = isBoolean(arguments.showIp) and arguments.showIp;
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		secureFunction('EditUser');
		try {
			response = application.blog.getStatistics().getVisitors(kind = left(toString(arguments.kind), 20), key = left(toString(arguments.key), 255), fromDay = toString(arguments.fromDay), toDay = toString(arguments.toDay), showIp = show);
			if (show) {
				// As Visitor Paths does: who saw the whole addresses, and of what.
				cflog(file="galaxieBlogAdmin", type="information", text=(request.galaxieLogSite ?: "") & "Statistics: full IP addresses shown to user #application.blog.users.getUsersId()# (#left(toString(arguments.kind), 20)# #left(toString(arguments.key), 100)#, #left(toString(arguments.fromDay), 10)# to #left(toString(arguments.toDay), 10)#).");
			}
		} catch (any cfcatch) {
			cflog(file="galaxieBlogErrors", type="error", text=(request.galaxieLogSite ?: "") & "Statistics: the visitors could not be listed: #cfcatch.message# #cfcatch.detail#");
			response = { "error": "The visitors could not be listed. The error is in the galaxieBlogErrors log." };
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}
}
