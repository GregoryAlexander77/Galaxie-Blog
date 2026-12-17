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
			cflog(file="galaxieBlogErrors", type="error", text="Statistics could not be worked out: #cfcatch.message# #cfcatch.detail#");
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
			cflog(file="galaxieBlogErrors", type="error", text="Statistics: a post's reads could not be worked out: #cfcatch.message# #cfcatch.detail#");
			response = { "error": "The post's reads could not be worked out." };
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}
}
