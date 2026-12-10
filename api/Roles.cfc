/*
	Roles (2026-12-10): what the Roles window (window 136) calls. Every call needs a signed-in user with the Administrator role and
	the window's token: a role decides what people may do, so only administrators change them. The work is in models/services/Users.cfc.
*/
component displayName="Roles" extends="ApiBase" output="false" hint="Roles (2026-12-10): what the Roles window calls. Called by the browser." {

	private boolean function allowed(required string csrfToken) output="false" {
		secureFunction("EditUser");
		return len(arguments.csrfToken) and verifyCsrfToken(arguments.csrfToken) and listFindNoCase(session.roles ?: "", "Administrator") gt 0;
	}

	private string function answer(required struct response) output="false" {
		return serializeJSON(arguments.response);
	}

	private string function refused() output="false" {
		return answer({ "success": false, "message": "Only administrators can change roles. If you are one, your session ran out: sign in again and try once more." });
	}

	remote string function getRoles(string csrfToken = "") returnformat="plain" output="false" hint="Every role, with its capabilities and users, and every capability." {
		if (not allowed(arguments.csrfToken)) {
			return refused();
		}
		return answer({
			"success": true,
			"roles": application.blog.users.getRolesForWindow(),
			"capabilities": application.blog.users.getCapabilityChoices(),
			"isOwner": javaCast("boolean", application.blog.plugins.isOwner())
		});
	}

	remote string function saveRole(string csrfToken = "", numeric roleId = 0, string roleName = "", string description = "", string capabilityIds = "") returnformat="plain" output="false" hint="Adds a role (roleId 0) or changes one." {
		if (not allowed(arguments.csrfToken)) {
			return refused();
		}
		return answer(application.blog.users.saveRoleFromWindow(arguments.roleId, arguments.roleName, arguments.description, arguments.capabilityIds));
	}

	remote string function deleteRole(string csrfToken = "", numeric roleId = 0) returnformat="plain" output="false" hint="Deletes a role that isn't built in and that nobody has." {
		if (not allowed(arguments.csrfToken)) {
			return refused();
		}
		return answer(application.blog.users.deleteRoleFromWindow(arguments.roleId));
	}

}
