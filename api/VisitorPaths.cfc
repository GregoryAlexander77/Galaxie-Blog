component displayName="VisitorPaths" extends="ApiBase" output="false" hint="Visitor paths (2026-12-20, owner): one visitor's visits, or everyone's on an IP address, as sessions. For someone who may open the Visitor Log, and only while Visitor paths are on. See models/services/VisitorPaths.cfc." {

	remote function getPaths(
		required csrfToken="",
		anonymousUserId="0",
		ipAddress="",
		wholeIp="false" hint="true: every visitor on this visitor's IP address",
		showIp="false" hint="true: the full IP addresses (they are masked otherwise)",
		days="90"
	) returnformat="json" output="false" hint="Sessions, newest first, and the visitors they belong to." {
		var response = {};
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		secureFunction('EditUser');
		try {
			if (not application.blog.getVisitorPaths().isOn()) {
				response = { "error": "Visitor paths are off. Turn them on in Blog Options, Logging." };
			} else {
				response = application.blog.getVisitorPaths().getPaths(
					anonymousUserId = isNumeric(arguments.anonymousUserId) ? max(0, int(arguments.anonymousUserId)) : 0,
					ipAddress = left(trim(toString(arguments.ipAddress)), 45),
					wholeIp = isBoolean(arguments.wholeIp) and arguments.wholeIp,
					showIp = isBoolean(arguments.showIp) and arguments.showIp,
					days = isNumeric(arguments.days) ? int(arguments.days) : 90);
				if (isBoolean(arguments.showIp) and arguments.showIp) {
					cflog(file="galaxieBlogAdmin", type="information", text=(request.galaxieLogSite ?: "") & "Visitor paths: full IP addresses shown to user #application.blog.users.getUsersId()# (visitor #val(arguments.anonymousUserId)#, address #left(trim(toString(arguments.ipAddress)), 45)#).");
				}
			}
		} catch (any cfcatch) {
			cflog(file="galaxieBlogErrors", type="error", text=(request.galaxieLogSite ?: "") & "Visitor paths could not be worked out: #cfcatch.message# #cfcatch.detail#");
			response = { "error": "The paths could not be worked out. The error is in the galaxieBlogErrors log." };
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}
}
