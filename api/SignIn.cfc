<cfcomponent displayName="SignIn" extends="ApiBase" output="false" hint="Signing in to the admin site: the sign-in form, two-step sign-in, passkeys and the sign-in options. Called by the browser (2026-11-22, split out of ProxyController.cfc).">

				
	<cffunction name="ajaxLogin" output="false" access="remote" returnformat="json"
		hint="Allows the user to log in via a HTML Kendo window.">
		
		<cfargument name="csrfToken" required="yes" default="" hint="Pass in the csrfToken">
		<cfargument name="userName" required="yes" default="" hint="Pass in the userName">
		<cfargument name="password" required="yes" default="" hint="Pass in the password">
		<!--- Not used here (2026-11-17): the two-step code is checked by ajaxTwoStepCode. A sign-in window opened before the fix sent its
		code box with the password, and Adobe ColdFusion refuses an argument a remote function doesn't declare ("Function ajaxLogin
		does not support twostepcode as an argument"), so every sign-in from that window failed on Adobe ColdFusion. --->
		<cfargument name="twoStepCode" required="no" default="" hint="Ignored.">

		<!--- Verify the csrf token before attempting to authenticate. This was previously declared as a
			required argument but never actually checked, which meant a forged cross-site request could
			reach application.blog.users.authenticate() without ever having loaded the login form and obtained a
			valid, session-bound token. The adminInterface.cfm window already generates this token via
			csrfGenerateToken("admin", false) before the login form is rendered, so a legitimate login
			always has one to send. --->
		<cfif (not isDefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset session.loggedin = false>
			<cfreturn serializeJSON(false)>
		</cfif>

		<!--- The IP address and browser go to the Admin Log, as they do from the sign-in page (2026-11-13). --->
		<cfif application.blog.users.authenticate(left(trim(form.username),50),left(trim(form.password),50), cgi.remote_addr, cgi.http_user_agent)>
			<!--- The session values, a new session id and the isAdmin cookie (2026-11-13): SignIn.cfc, the same code the
				sign-in page in Application.cfc uses, so the two can't drift apart again. The page that opened this window asks
				for its new security token afterwards (getAdminCsrfToken, galaxieSignedBackIn in blogJsContent.cfm). --->
			<cfif not structKeyExists(application, "signIn")>
				<!--- Files uploaded without a reinit: the application started before SignIn.cfc existed. --->
				<cfset application.signIn = createObject("component", application.modelsComponentPath & ".SignIn").init()>
			</cfif>
			<!--- Two-step sign-in (2026-11-15): with it on, the right password only leads to the code step. The window
			asks for the code and sends it to ajaxTwoStepCode. --->
			<cfif twoStepObj().needsCode(username)>
				<cfset twoStepObj().startPending(username, "password")>
				<cfreturn serializeJSON("code")>
			</cfif>
			<!--- Required (Sign-in Options) but not set up yet: that's done on the sign-in page, which has room for the QR code. --->
			<cfif twoStepObj().needsSetup(username)>
				<cfset session.loggedin = false>
				<cfreturn serializeJSON("setup")>
			</cfif>
			<cfset application.signIn.startSession(username, "password")>
			<!--- The session's Cross-Site Request Forgery (CSRF) token, made now so the new session has one. forceNew=false:
			CF2021 needs it or the token changes every time. --->
			<cfset csrfToken = csrfGenerateToken("admin", false)>
		<cfelse>
			<cfset session.loggedin = false>
			<!--- Suggested by Shlomy Gantz to slow down brute force attacks (orginal BlogCfc code)--->
			<cfset createObject("java", "java.lang.Thread").sleep(500)>
		</cfif>
			 
		<cfreturn serializeJSON(session.loggedin)>	
	</cffunction>
	
	<!--- ****************************************************************************************************************
		Two-step sign-in (2026-11-15): models/TwoStep.cfc
	***************************************************************************************************************** --->

	<cffunction name="twoStepObj" access="private" returntype="any" output="false" hint="TwoStep.cfc, with an application.signIn that has encryptText (made again when the files were uploaded without a reinit).">
		<cfif not structKeyExists(application, "signIn") or not structKeyExists(application.signIn, "encryptText") or not structKeyExists(application.signIn, "keyedHash")>
			<cfset application.signIn = createObject("component", application.modelsComponentPath & ".SignIn").init()>
		</cfif>
		<cfreturn createObject("component", application.modelsComponentPath & ".TwoStep").init(application.signIn)>
	</cffunction>

	<cffunction name="ajaxTwoStepCode" access="remote" returnformat="json" output="false" hint="The sign-in window's code step: the right code signs them in. { success, message, signInAgain }.">
		<cfargument name="csrfToken" required="false" default="">
		<cfargument name="code" required="false" default="">
		<cfargument name="remember" required="false" default="false" hint="Don't ask again on this device">
		<cfset var result = {}>
		<cfif not verifyCsrfToken(arguments.csrfToken)>
			<cfset result = { "success": false, "message": "Please sign in again.", "signInAgain": true }>
		<cfelse>
			<cfset result = twoStepObj().finishPending(left(trim(arguments.code), 20), isBoolean(arguments.remember) and arguments.remember)>
			<cfif result.success>
				<!--- The new session's token, as after a password sign-in. --->
				<cfset csrfGenerateToken("admin", false)>
			<cfelse>
				<cfset createObject("java", "java.lang.Thread").sleep(500)>
			</cfif>
			<!--- Ran out of time or paused: the window goes back to the user name and password. --->
			<cfset result["signInAgain"] = not result.success and not twoStepObj().isPending()>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn result><cfelse><cfreturn serializeJSON(result)></cfif>
	</cffunction>

	<cffunction name="twoStepStatus" access="remote" returnformat="json" output="false" hint="The user window: whether the signed-in user has two-step sign-in on. { success, on, since }.">
		<cfargument name="csrfToken" required="false" default="">
		<cfset var result = { "success": false }>
		<cfif application.Udf.isLoggedIn() and verifyCsrfToken(arguments.csrfToken)>
			<cfset result = twoStepObj().getStatus(val(application.blog.users.getUserIdByUserName(session.userName)), session.userName)>
			<cfset result["success"] = true>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn result><cfelse><cfreturn serializeJSON(result)></cfif>
	</cffunction>

	<cffunction name="twoStepBegin" access="remote" returnformat="json" output="false" hint="The user window: a new secret for the signed-in user's app (QR code and key). { success, key, uri, message }.">
		<cfargument name="csrfToken" required="false" default="">
		<cfset var result = { "success": false, "message": "Please sign in again." }>
		<cfif cgi.request_method eq "POST" and application.Udf.isLoggedIn() and verifyCsrfToken(arguments.csrfToken)>
			<cfset result = twoStepObj().beginSetup()>
		</cfif>
		<cfheader name="Cache-Control" value="no-store">
		<cfif application.serverProduct eq 'Lucee'><cfreturn result><cfelse><cfreturn serializeJSON(result)></cfif>
	</cffunction>

	<cffunction name="twoStepConfirm" access="remote" returnformat="json" output="false" hint="The user window: the first code from the app turns it on. { success, message }.">
		<cfargument name="csrfToken" required="false" default="">
		<cfargument name="code" required="false" default="">
		<cfset var result = { "success": false, "message": "Please sign in again." }>
		<cfif cgi.request_method eq "POST" and application.Udf.isLoggedIn() and verifyCsrfToken(arguments.csrfToken)>
			<cfset result = twoStepObj().confirmSetup(left(trim(arguments.code), 20))>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn result><cfelse><cfreturn serializeJSON(result)></cfif>
	</cffunction>

	<cffunction name="twoStepTurnOff" access="remote" returnformat="json" output="false" hint="The user window: turns it off, with a code from the app. { success, message }.">
		<cfargument name="csrfToken" required="false" default="">
		<cfargument name="code" required="false" default="">
		<cfset var result = { "success": false, "message": "Please sign in again." }>
		<cfif cgi.request_method eq "POST" and application.Udf.isLoggedIn() and verifyCsrfToken(arguments.csrfToken)>
			<cfset result = twoStepObj().turnOff(left(trim(arguments.code), 20))>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn result><cfelse><cfreturn serializeJSON(result)></cfif>
	</cffunction>

	<cffunction name="twoStepNewRecoveryCodes" access="remote" returnformat="json" output="false" hint="The user window: new recovery codes, with a code from the app. { success, message, recoveryCodes }.">
		<cfargument name="csrfToken" required="false" default="">
		<cfargument name="code" required="false" default="">
		<cfset var result = { "success": false, "message": "Please sign in again." }>
		<cfif cgi.request_method eq "POST" and application.Udf.isLoggedIn() and verifyCsrfToken(arguments.csrfToken)>
			<cfset result = twoStepObj().newRecoveryCodes(left(trim(arguments.code), 20))>
		</cfif>
		<cfheader name="Cache-Control" value="no-store">
		<cfif application.serverProduct eq 'Lucee'><cfreturn result><cfelse><cfreturn serializeJSON(result)></cfif>
	</cffunction>

	<cffunction name="twoStepForgetDevices" access="remote" returnformat="json" output="false" hint="The user window: every remembered device asks for a code again. { success, message }.">
		<cfargument name="csrfToken" required="false" default="">
		<cfset var result = { "success": false, "message": "Please sign in again." }>
		<cfif cgi.request_method eq "POST" and application.Udf.isLoggedIn() and verifyCsrfToken(arguments.csrfToken)>
			<cfset result = twoStepObj().forgetDevices()>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn result><cfelse><cfreturn serializeJSON(result)></cfif>
	</cffunction>

	<!--- Admin passkeys (2026-11-19, owner, members-only step 9): a second step instead of a code (TwoStep.cfc, Passkeys.cfc). --->
	<cffunction name="adminPasskeyPendingOptions" access="remote" returnformat="json" output="false" hint="The sign-in code step: what the browser needs to use this person's passkey.">
		<cfset var result = { "success": false, "message": "That took too long. Please sign in again." }>
		<cfif cgi.request_method eq "POST">
			<cftry>
				<cfset local.options = twoStepObj().pendingPasskeyOptions()>
				<cfif not structIsEmpty(local.options)><cfset result = { "success": true, "options": local.options }></cfif>
				<cfcatch type="any"><cfset result = { "success": false, "message": cfcatch.message }></cfcatch>
			</cftry>
		</cfif>
		<cfheader name="Cache-Control" value="no-store">
		<cfif application.serverProduct eq 'Lucee'><cfreturn result><cfelse><cfreturn serializeJSON(result)></cfif>
	</cffunction>

	<cffunction name="adminPasskeyPendingFinish" access="remote" returnformat="json" output="false" hint="The sign-in code step with a passkey: signs the admin in.">
		<cfargument name="credential" type="string" required="false" default="{}">
		<cfargument name="remember" required="false" default="false">
		<cfset var result = { "success": false, "message": "That passkey couldn't sign you in." }>
		<cfif cgi.request_method eq "POST" and isJSON(arguments.credential) and isStruct(deserializeJSON(arguments.credential))>
			<cfset local.done = twoStepObj().finishPendingWithPasskey(deserializeJSON(arguments.credential), isBoolean(arguments.remember) and arguments.remember)>
			<cfset result = { "success": local.done.success, "message": local.done.message }>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn result><cfelse><cfreturn serializeJSON(result)></cfif>
	</cffunction>

	<cffunction name="adminPasskeyOptions" access="remote" returnformat="json" output="false" hint="The user window: what the browser needs to add a passkey for the signed-in user.">
		<cfargument name="csrfToken" required="false" default="">
		<cfset var result = { "success": false, "message": "Please sign in again." }>
		<cfif cgi.request_method eq "POST" and application.Udf.isLoggedIn() and verifyCsrfToken(arguments.csrfToken)>
			<cfset local.userId = val(application.blog.users.getUserIdByUserName(session.userName))>
			<cfif local.userId gt 0>
				<cftry>
					<cfset result = { "success": true, "options": twoStepObj().passkeyService().registrationOptions("user", local.userId, session.userName, session.userName) }>
					<cfcatch type="any"><cfset result = { "success": false, "message": cfcatch.message }></cfcatch>
				</cftry>
			</cfif>
		</cfif>
		<cfheader name="Cache-Control" value="no-store">
		<cfif application.serverProduct eq 'Lucee'><cfreturn result><cfelse><cfreturn serializeJSON(result)></cfif>
	</cffunction>

	<cffunction name="adminPasskeyRegister" access="remote" returnformat="json" output="false" hint="The user window: keeps the passkey the signed-in user just made.">
		<cfargument name="csrfToken" required="false" default="">
		<cfargument name="credential" type="string" required="false" default="{}">
		<cfset var result = { "success": false, "message": "Please sign in again." }>
		<cfif cgi.request_method eq "POST" and application.Udf.isLoggedIn() and verifyCsrfToken(arguments.csrfToken) and isJSON(arguments.credential) and isStruct(deserializeJSON(arguments.credential))>
			<cfset local.userId = val(application.blog.users.getUserIdByUserName(session.userName))>
			<cfif local.userId gt 0>
				<cfset local.saved = twoStepObj().passkeyService().register("user", local.userId, deserializeJSON(arguments.credential), twoStepObj().passkeyService().nameFromUserAgent(cgi.http_user_agent))>
				<cfset result = { "success": local.saved.success, "message": local.saved.message }>
				<cfif local.saved.success><cflog file="galaxieSignIn" type="information" text="#session.userName# added a passkey."></cfif>
			</cfif>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn result><cfelse><cfreturn serializeJSON(result)></cfif>
	</cffunction>

	<cffunction name="adminPasskeyRemove" access="remote" returnformat="json" output="false" hint="The user window: removes one of the signed-in user's passkeys.">
		<cfargument name="csrfToken" required="false" default="">
		<cfargument name="passkeyId" required="false" default="0">
		<cfset var result = { "success": false, "message": "Please sign in again." }>
		<cfif cgi.request_method eq "POST" and application.Udf.isLoggedIn() and verifyCsrfToken(arguments.csrfToken) and isNumeric(arguments.passkeyId)>
			<cfset local.userId = val(application.blog.users.getUserIdByUserName(session.userName))>
			<cfif local.userId gt 0>
				<cfset result = { "success": twoStepObj().passkeyService().remove("user", local.userId, val(arguments.passkeyId)), "message": "" }>
				<cflog file="galaxieSignIn" type="information" text="#session.userName# removed a passkey.">
			</cfif>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn result><cfelse><cfreturn serializeJSON(result)></cfif>
	</cffunction>

	<cffunction name="twoStepAdminTurnOff" access="remote" returnformat="json" output="false" hint="Another user's window: an Administrator turns off that user's two-step sign-in (a lost phone). { success, message }.">
		<cfargument name="csrfToken" required="false" default="">
		<cfargument name="userId" required="false" default="0">
		<cfset var result = { "success": false, "message": "Please sign in again." }>
		<cfif cgi.request_method eq "POST" and application.Udf.isLoggedIn() and verifyCsrfToken(arguments.csrfToken)>
			<cfif isSignInAdministrator()>
				<cfset result = twoStepObj().adminTurnOff(val(arguments.userId))>
			<cfelse>
				<cfset result.message = "Only an Administrator can turn off someone else's two-step sign-in.">
			</cfif>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn result><cfelse><cfreturn serializeJSON(result)></cfif>
	</cffunction>

	<cffunction name="getSignInOptions" access="remote" returnformat="json" output="false" hint="The Sign-in Options window's settings, without the directory password.">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfset var response = { "success": false, "message": "" }>
		<cfif not verifyCsrfToken(arguments.csrfToken)>
			<cfset response = "Invalid token">
		<cfelseif not application.Udf.isLoggedIn()>
			<!--- Signed out: a 403, so the window opens the sign-in box. --->
			<cfheader statuscode="403">
			<cfset response.message = "You've been signed out. Please sign in again.">
		<cfelseif not isSignInAdministrator()>
			<!--- Signed in without the Administrator role (eg. with Windows as an Editor): say why, rather than a 403 that
			only opened the sign-in box and looked like nothing happened (2026-11-14). --->
			<cfset response.message = "Only an Administrator can change how people sign in. Sign in with an Administrator's user name and password, then try again.">
		<cfelse>
			<cftry>
				<cfset response["data"] = getWindowsSignIn().getSettings()>
				<!--- Members: sign in with Google and the like (2026-11-15). Secrets are never sent, only whether one is saved. --->
				<cfset response["data"]["members"] = createObject("component", application.modelsComponentPath & ".MemberSignIn").init().getSettings()>
				<!--- Two-step sign-in for the admin site (2026-11-16): who has to use it, and how long a device is remembered. --->
				<cfset response["data"]["twoStep"] = twoStepObj().getSettings()>
				<!--- The roles a group can map to, for the window's dropdowns. --->
				<cfset response["data"]["roles"] = []>
				<cfloop array="#ormExecuteQuery('FROM Role ORDER BY RoleName')#" index="local.role">
					<cfset arrayAppend(response["data"]["roles"], { "id": local.role.getRoleId(), "name": local.role.getRoleName(), "description": local.role.getDescription() ?: "" })>
				</cfloop>
				<cfset response.success = true>
				<cfcatch type="any">
					<cfset response.message = "The sign-in settings couldn't be read: " & cfcatch.message>
				</cfcatch>
			</cftry>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="saveSignInOptions" access="remote" returnformat="json" output="false" hint="Saves the Sign-in Options window. settings is JSON: the fields of WindowsSignIn.cfc saveSettings.">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="settings" type="string" default="{}" required="true">
		<cfset var response = { "success": false, "message": "" }>
		<cfset var s = "">
		<cfif not verifyCsrfToken(arguments.csrfToken)>
			<cfset response = "Invalid token">
		<cfelseif not application.Udf.isLoggedIn()>
			<!--- Signed out: a 403, so the window opens the sign-in box. --->
			<cfheader statuscode="403">
			<cfset response.message = "You've been signed out. Please sign in again.">
		<cfelseif not isSignInAdministrator()>
			<!--- Signed in without the Administrator role (eg. with Windows as an Editor): say why, rather than a 403 that
			only opened the sign-in box and looked like nothing happened (2026-11-14). --->
			<cfset response.message = "Only an Administrator can change how people sign in. Sign in with an Administrator's user name and password, then try again.">
		<cfelseif not isJSON(arguments.settings) or not isStruct(deserializeJSON(arguments.settings))>
			<cfset response.message = "The settings didn't arrive in the right form.">
		<cfelse>
			<cftry>
				<cfset s = deserializeJSON(arguments.settings)>
				<!--- The members' services are checked first: when one is wrong, nothing is saved and the window says why. --->
				<cfset local.membersProblem = "">
				<!--- Two-step sign-in's settings (2026-11-16): checked, and saved only when right. --->
				<cfif structKeyExists(s, "twoStep") and isStruct(s.twoStep)>
					<cfset local.membersProblem = twoStepObj().saveSettings(s.twoStep)>
				</cfif>
				<cfif not len(local.membersProblem) and structKeyExists(s, "members") and isStruct(s.members)>
					<cfset local.membersProblem = createObject("component", application.modelsComponentPath & ".MemberSignIn").init().saveSettings(s.members)>
				</cfif>
				<cfif len(local.membersProblem)>
					<cfset response.message = local.membersProblem>
				<cfelse>
					<cfset getWindowsSignIn().saveSettings(s)>
					<cfset response.success = true>
				</cfif>
				<cfcatch type="any">
					<cfset response.message = "The sign-in settings couldn't be saved: " & cfcatch.message>
				</cfcatch>
			</cftry>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="testWindowsSignIn" access="remote" returnformat="json" output="false" hint="Looks up one user name with the saved settings and says what Windows sign-in would do. Signs nobody in.">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="userName" type="string" default="" required="true">
		<cfset var response = { "success": false, "message": "" }>
		<cfif not verifyCsrfToken(arguments.csrfToken)>
			<cfset response = "Invalid token">
		<cfelseif not application.Udf.isLoggedIn()>
			<!--- Signed out: a 403, so the window opens the sign-in box. --->
			<cfheader statuscode="403">
			<cfset response.message = "You've been signed out. Please sign in again.">
		<cfelseif not isSignInAdministrator()>
			<!--- Signed in without the Administrator role (eg. with Windows as an Editor): say why, rather than a 403 that
			only opened the sign-in box and looked like nothing happened (2026-11-14). --->
			<cfset response.message = "Only an Administrator can change how people sign in. Sign in with an Administrator's user name and password, then try again.">
		<cfelse>
			<cftry>
				<cfset response["data"] = getWindowsSignIn().testLookup(left(trim(arguments.userName), 255))>
				<cfset response.success = true>
				<cfcatch type="any">
					<cfset response.message = "The test couldn't run: " & cfcatch.message>
				</cfcatch>
			</cftry>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

</cfcomponent>
	
