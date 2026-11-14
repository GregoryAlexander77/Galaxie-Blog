<cfcomponent displayName="SignIn" output="false" hint="Starts a signed-in administrative session (2026-11-13, Sign-in options step 1). Every way of signing in to the administrative site ends here once the person is known: the sign-in page (Application.cfc), the sign-in window (ProxyController.cfc ajaxLogin) and, later, Windows, OpenID Connect and two-factor sign-in. Created once as application.signIn.">

<!---
	Before this, the sign-in page and the sign-in window each had their own copy of this code. Two things changed when it moved here:
	- The session gets a new id at sign-in (sessionRotate), so a session id someone planted before the sign-in is worthless after it
	  (session fixation). The session's contents are copied to the new session, so nothing else changes.
	- The typed password is no longer kept in the session (session.key). Nothing read it.
	Checking the password stays in blog.cfc authenticate(), which also records the sign-in (Last Login, Admin Log).
	Members (visitors who sign in with an emailed link) are separate: see Members.cfc.
--->

	<cffunction name="init" access="public" returntype="SignIn" output="false">
		<cfreturn this>
	</cffunction>

	<cffunction name="startSession" access="public" returntype="void" output="false"
			hint="Sign in the administrative user with this user name, once they have been checked (password, Windows...). Fills the session the way the rest of the site reads it: session.loggedin (application.Udf.isLoggedIn()), userName, userId, roles and capabilities, plus the isAdmin cookie that lets an administrator preview unreleased posts.">
		<cfargument name="userName" type="string" required="true">
		<cfargument name="method" type="string" required="false" default="password" hint="How the person signed in: password, or later windows, google... Kept in session.signInMethod.">

		<!--- A new session id first: everything below lands in the new session. --->
		<cftry>
			<cfset sessionRotate()>
			<cfcatch type="any">
				<!--- A server that can't rotate (for example, sessions turned off) keeps the old id rather than refusing the sign-in. --->
			</cfcatch>
		</cftry>
		<!--- An old copy of the password from before this change. --->
		<cfset structDelete(session, "key")>

		<cfset session.userName = trim(arguments.userName)>
		<cfset session.userId = application.blog.getUserIdByUserName(session.userName)>
		<!--- Galaxie's own flag: getAuthUser() can't be used, because it also returns a name when the web server signed the person in (cgi.remote_user). --->
		<cfset session.loggedin = true>
		<cfset session.signInMethod = arguments.method>
		<!--- The user's roles (role names), and the capabilities that come with them. --->
		<cfset session.roles = application.blog.getUserBlogRoles(session.userName, 'roleList')>
		<cfset session.capabilityList = application.blog.getCapabilitiesByRole(session.roles, 'capabilityList')>
		<cfset session.capabilityIdList = application.blog.getCapabilitiesByRole(session.roles, 'capabilityIdList')>
		<!--- Lets an administrator preview posts that are not released yet. The cfcookie tag doesn't take a dynamic path. --->
		<cfset cookie.isAdmin = { value="true", path="#application.baseUrl#", expires=30 }>
	</cffunction>

	<cffunction name="endSession" access="public" returntype="void" output="false"
			hint="Sign the administrative user out (?logout=1). Before 2026-11-13 only session.loggedin was removed, so the user name, roles and capabilities stayed in the session until it timed out. Now every administrative value goes, the isAdmin cookie is expired and the session gets a new id. A member's own sign-in (session.galaxieMember, Members.cfc) is left alone: it's a separate account.">
		<cfloop list="loggedin,userName,userId,roles,capabilityList,capabilityIdList,signInMethod,key" index="local.name">
			<cfset structDelete(session, local.name)>
		</cfloop>
		<cfset cookie.isAdmin = { value="", path="#application.baseUrl#", expires="now" }>
		<cftry>
			<cfset sessionRotate()>
			<cfcatch type="any"></cfcatch>
		</cftry>
	</cffunction>

</cfcomponent>
