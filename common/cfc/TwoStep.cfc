<cfcomponent displayName="TwoStep" output="false" hint="Two-step sign-in for the admin site (2026-11-15): after the password, a 6-digit code from an authenticator app (Google Authenticator, Microsoft Authenticator, 1Password...). The standard time-based codes (TOTP, RFC 6238): any authenticator app works and nothing outside the blog is used. For people who sign in with a user name and password only: members and Windows sign-in don't use it. Plan: Claude/docs/sign-in-options/two-step-sign-in-plan.md.">

	<!--- The app shows a new code every 30 seconds; the one before and after are accepted too, for a phone clock a little off. --->
	<cfset variables.stepSeconds = 30>
	<cfset variables.digits = 6>
	<!--- Wrong codes in a row before a pause, and how long the pause is. --->
	<cfset variables.maxWrong = 5>
	<cfset variables.pauseMinutes = 15>
	<!--- How long the code step waits after the password. --->
	<cfset variables.pendingMinutes = 5>
	<cfset variables.base32Alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZ234567">
	<!--- Recovery codes (step 2): how many, made when it's turned on. Each is 10 digits and works once. --->
	<cfset variables.recoveryCount = 10>
	<!--- "Don't ask again on this device": the cookie. How long is a setting (step 3, Sign-in Options), 30 days unless changed. --->
	<cfset variables.deviceCookie = "galaxieTwoStepDevice">
	<cfset variables.deviceDayChoices = "0,7,30,90">
	<cfset variables.requireChoices = "nobody,administrators,everyone">

	<cffunction name="init" access="public" returntype="TwoStep" output="false">
		<cfargument name="signIn" type="any" required="true" hint="SignIn.cfc: its key encrypts the secrets, keeps the settings, and starts the session.">
		<cfset variables.signIn = arguments.signIn>
		<cfreturn this>
	</cffunction>

	<!--- ****************************************************************************************************************
		Settings (step 3: Sign-in Options, Two-step Sign-in for the Admin Site). Kept in SignInSetting with the other sign-in settings.
	***************************************************************************************************************** --->

	<cffunction name="getSettings" access="public" returntype="struct" output="false" hint="{ require: nobody|administrators|everyone, deviceDays: 0|7|30|90 }">
		<cfset var require = variables.signIn.getSetting("twoStepRequire", "nobody")>
		<cfreturn { "require": listFind(variables.requireChoices, require) ? require : "nobody", "deviceDays": deviceDays() }>
	</cffunction>

	<cffunction name="saveSettings" access="public" returntype="string" output="false" hint="Saves { require, deviceDays }. Returns an empty string when saved, or why not.">
		<cfargument name="settings" type="struct" required="true">
		<cfset var require = lCase(trim(arguments.settings.require ?: "nobody"))>
		<cfset var days = trim(arguments.settings.deviceDays ?: "30")>
		<cfif not listFind(variables.requireChoices, require)>
			<cfreturn "Choose who has to use two-step sign-in.">
		</cfif>
		<cfif not listFind(variables.deviceDayChoices, days)>
			<cfreturn "Choose how long a device is remembered.">
		</cfif>
		<cfif require neq getSettings().require>
			<cflog file="galaxieSignIn" type="information" text="Two-step sign-in required for: #require# (was #getSettings().require#), set by #session.userName ?: ''#.">
		</cfif>
		<cfset variables.signIn.setSetting("twoStepRequire", require)>
		<cfset variables.signIn.setSetting("twoStepDeviceDays", days)>
		<cfreturn "">
	</cffunction>

	<cffunction name="deviceDays" access="public" returntype="numeric" output="false" hint="How long Don't ask again on this device lasts; 0 means it isn't offered.">
		<cfset var days = variables.signIn.getSetting("twoStepDeviceDays", "30")>
		<cfreturn listFind(variables.deviceDayChoices, days) ? val(days) : 30>
	</cffunction>

	<cffunction name="isRequired" access="public" returntype="boolean" output="false" hint="Whether the blog requires two-step sign-in for this user (Sign-in Options).">
		<cfargument name="userName" type="string" required="true">
		<cfset var require = getSettings().require>
		<cfif require eq "everyone">
			<cfreturn true>
		</cfif>
		<cfif require eq "administrators">
			<cfreturn listFindNoCase(application.blog.getUserBlogRoles(trim(arguments.userName), 'roleList'), "Administrator") gt 0>
		</cfif>
		<cfreturn false>
	</cffunction>

	<cffunction name="needsSetup" access="public" returntype="boolean" output="false" hint="After a right password: required but not set up yet, so they're walked through it before the admin site opens. Never stops a sign-in if the check itself fails.">
		<cfargument name="userName" type="string" required="true">
		<cftry>
			<!--- A passkey counts as two-step sign-in (2026-11-19, step 9): no app needed as well. --->
			<cfset local.setupUserId = val(application.blog.getUserIdByUserName(trim(arguments.userName)))>
			<cfreturn isRequired(arguments.userName) and not (isOn(local.setupUserId) or hasPasskeys(local.setupUserId))>
			<cfcatch type="any">
				<cflog file="galaxieSignIn" type="error" text="Two-step required check failed: #cfcatch.message#">
				<cfreturn false>
			</cfcatch>
		</cftry>
	</cffunction>

	<!--- ****************************************************************************************************************
		Is it on?
	***************************************************************************************************************** --->

	<cffunction name="isOn" access="public" returntype="boolean" output="false" hint="Whether this user has two-step sign-in turned on.">
		<cfargument name="userId" type="numeric" required="true">
		<cfreturn getRow(arguments.userId).recordCount gt 0>
	</cffunction>

	<cffunction name="getStatus" access="public" returntype="struct" output="false" hint="{ on, since, recoveryLeft, devices, required, deviceDays } for the user window.">
		<cfargument name="userId" type="numeric" required="true">
		<cfargument name="userName" type="string" required="false" default="" hint="For required: the blog may require it for this user">
		<cfset var row = getRow(arguments.userId)>
		<cfset var status = { "on": row.recordCount gt 0, "since": row.recordCount and isDate(row.Created) ? dateFormat(row.Created, "mmmm d, yyyy") : "", "recoveryLeft": 0, "devices": 0,
			"required": len(arguments.userName) ? isRequired(arguments.userName) : false, "deviceDays": deviceDays() }>
		<cfif status.on>
			<cfset status.recoveryLeft = val(queryExecute("SELECT COUNT(*) AS Total FROM UserRecoveryCode WHERE BlogRef = :blogId AND UserRef = :userId AND Used IS NULL", keys(arguments.userId)).Total)>
			<cfset status.devices = deviceDays() eq 0 ? 0 : val(queryExecute("SELECT COUNT(*) AS Total FROM UserTrustedDevice WHERE BlogRef = :blogId AND UserRef = :userId AND Expires > :now AND Created > :since",
				withKeys(arguments.userId, { now = { value = now(), cfsqltype = "cf_sql_timestamp" }, since = { value = dateAdd("d", -deviceDays(), now()), cfsqltype = "cf_sql_timestamp" } })).Total)>
		</cfif>
		<!--- Their passkeys (2026-11-19, step 9): a second step instead of a code. --->
		<cftry><cfset status[ "passkeys" ] = passkeyService().listFor("user", arguments.userId)><cfcatch type="any"><cfset status[ "passkeys" ] = []></cfcatch></cftry>
		<cfreturn status>
	</cffunction>

	<!--- ****************************************************************************************************************
		Passkeys as the second step (2026-11-19, owner, members-only step 9). After the right password, the code step offers
		"Use a passkey instead": only a passkey of the person whose password was right is accepted (Passkeys.cfc does the checks),
		and wrong tries count with wrong codes. The password is always still asked for. An admin can have passkeys, an
		authenticator app, or both; recovery codes and remembered devices work as before.
	***************************************************************************************************************** --->
	<cffunction name="passkeyService" access="public" returntype="any" output="false">
		<cfif not structKeyExists(variables, "passkeyObj")>
			<cfset variables.passkeyObj = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".common.cfc.Passkeys" : "common.cfc.Passkeys").init()>
		</cfif>
		<cfreturn variables.passkeyObj>
	</cffunction>

	<cffunction name="hasPasskeys" access="public" returntype="boolean" output="false">
		<cfargument name="userId" type="numeric" required="true">
		<cftry>
			<cfreturn arguments.userId gt 0 and arrayLen(passkeyService().listFor("user", arguments.userId)) gt 0>
			<cfcatch type="any"><cfreturn false></cfcatch>
		</cftry>
	</cffunction>

	<cffunction name="pendingHasCode" access="public" returntype="boolean" output="false" hint="At the code step: whether this person has an authenticator app (so the code box is shown).">
		<cfreturn pendingStage() eq "code" and isOn(session.twoStepPending.userId)>
	</cffunction>

	<cffunction name="pendingHasPasskey" access="public" returntype="boolean" output="false" hint="At the code step: whether this person has a passkey.">
		<cfreturn pendingStage() eq "code" and hasPasskeys(session.twoStepPending.userId)>
	</cffunction>

	<cffunction name="pendingPasskeyOptions" access="public" returntype="struct" output="false" hint="At the code step: what the browser needs, limited to this person's passkeys. Empty when there's none.">
		<cfset var ids = []>
		<cfset var k = "">
		<cfif not pendingHasPasskey()><cfreturn {}></cfif>
		<cfloop array="#passkeyService().listFor('user', session.twoStepPending.userId)#" index="k"><cfset arrayAppend(ids, k.credentialId)></cfloop>
		<cfreturn passkeyService().signInOptions("user", ids)>
	</cffunction>

	<cffunction name="finishPendingWithPasskey" access="public" returntype="struct" output="false" hint="The code step with a passkey instead of a code. { success, message }">
		<cfargument name="data" type="struct" required="true">
		<cfargument name="remember" type="boolean" required="false" default="false">
		<cfset var pending = {}>
		<cfset var checked = {}>
		<cfif pendingStage() neq "code">
			<cfreturn { "success": false, "message": "That took too long. Please sign in again." }>
		</cfif>
		<cfset pending = session.twoStepPending>
		<cfset checked = passkeyService().verifySignIn("user", arguments.data)>
		<!--- Only a passkey of the person whose password was right. --->
		<cfif not checked.success or checked.ownerId neq pending.userId>
			<cfset session.twoStepPending.wrong = val(pending.wrong) + 1>
			<cfif session.twoStepPending.wrong gte 5>
				<cfset cancelPending()>
				<cflog file="galaxieSignIn" type="warning" text="#pending.userName#: 5 wrong second steps (passkey); sign-in started over.">
				<cfreturn { "success": false, "message": "Too many tries. Please sign in again." }>
			</cfif>
			<cfreturn { "success": false, "message": checked.success ? "That passkey isn't one of yours." : checked.message }>
		</cfif>
		<cfset cancelPending()>
		<cfset variables.signIn.startSession(pending.userName, pending.method)>
		<cfset session.twoStepPassed = true>
		<cfset arguments.remember = arguments.remember and deviceDays() gt 0>
		<cfif arguments.remember><cfset rememberDevice(pending.userId)></cfif>
		<cflog file="galaxieSignIn" type="information" text="#pending.userName# signed in with a passkey#arguments.remember ? ', this browser remembered' : ''#.">
		<cfreturn { "success": true, "message": "" }>
	</cffunction>

	<!--- ****************************************************************************************************************
		Setting it up (the user window, for the signed-in user only)
	***************************************************************************************************************** --->

	<cffunction name="beginSetup" access="public" returntype="struct" output="false" hint="A new secret for the signed-in user, kept in their session until a code proves their app has it. { success, key, uri, message }.">
		<cfset var userId = currentUserId()>
		<cfset var secret = "">
		<cfif userId lte 0>
			<cfreturn { "success": false, "message": "Please sign in again." }>
		</cfif>
		<cfif isOn(userId)>
			<cfreturn { "success": false, "message": "Two-step sign-in is already on." }>
		</cfif>
		<cfset secret = newSecret()>
		<cfset session.twoStepSetup = { userId: userId, secret: secret, expires: dateAdd("n", 30, now()) }>
		<cfreturn { "success": true, "key": groupedKey(secret), "uri": setupUri(secret, session.userName), "message": "" }>
	</cffunction>

	<cffunction name="newSecret" access="private" returntype="string" output="false" hint="160 random bits in base32, as the standard suggests: from the server's secure random source.">
		<cfreturn base32Encode(left(binaryEncode(binaryDecode(generateSecretKey("AES"), "base64"), "hex") & binaryEncode(binaryDecode(generateSecretKey("AES"), "base64"), "hex"), 40))>
	</cffunction>

	<cffunction name="groupedKey" access="private" returntype="string" output="false" hint="Groups of four, easier to type into an app by hand.">
		<cfargument name="secret" type="string" required="true">
		<cfreturn trim(reReplace(arguments.secret, "(.{4})", "\1 ", "all"))>
	</cffunction>

	<cffunction name="setupUri" access="private" returntype="string" output="false" hint="What the QR code holds: the otpauth:// address authenticator apps read.">
		<cfargument name="secret" type="string" required="true">
		<cfargument name="userName" type="string" required="true">
		<cfreturn "otpauth://totp/" & encodeForUrl(application.BlogDbObj.getBlogTitle() & ":" & arguments.userName) & "?secret=" & arguments.secret & "&issuer=" & encodeForUrl(application.BlogDbObj.getBlogTitle()) & "&digits=" & variables.digits & "&period=" & variables.stepSeconds>
	</cffunction>

	<cffunction name="saveSecret" access="private" returntype="void" output="false" hint="Turns it on for a user: the secret (encrypted), with the step that proved it so that code can't be used again.">
		<cfargument name="userId" type="numeric" required="true">
		<cfargument name="secret" type="string" required="true">
		<cfargument name="step" type="numeric" required="true">
		<cfset ensureTables()>
		<cfset queryExecute("DELETE FROM UserTwoStep WHERE BlogRef = :blogId AND UserRef = :userId", keys(arguments.userId))>
		<cfset queryExecute("INSERT INTO UserTwoStep (BlogRef, UserRef, Secret, Created, LastUsedStep, WrongCount) VALUES (:blogId, :userId, :secret, :now, :step, 0)",
			withKeys(arguments.userId, {
				secret = { value = variables.signIn.encryptText(arguments.secret), cfsqltype = "cf_sql_varchar" },
				now = { value = now(), cfsqltype = "cf_sql_timestamp" },
				step = { value = arguments.step, cfsqltype = "cf_sql_bigint" } }))>
		<cfset forgetDevicesFor(arguments.userId)>
	</cffunction>

	<cffunction name="confirmSetup" access="public" returntype="struct" output="false" hint="The first code from their app: turns two-step sign-in on. { success, message }.">
		<cfargument name="code" type="string" required="true">
		<cfset var userId = currentUserId()>
		<cfset var setup = session.twoStepSetup ?: {}>
		<cfset var step = 0>
		<cfif userId lte 0>
			<cfreturn { "success": false, "message": "Please sign in again." }>
		</cfif>
		<cfif structIsEmpty(setup) or setup.userId neq userId or dateCompare(now(), setup.expires) gt 0>
			<cfreturn { "success": false, "message": "The setup ran out of time. Please start again." }>
		</cfif>
		<cfset step = matchingStep(setup.secret, arguments.code, 0)>
		<cfif step eq 0>
			<cfreturn { "success": false, "message": "That code doesn't match. Check your authenticator app shows this blog, and type the code it shows now." }>
		</cfif>
		<cfset saveSecret(userId, setup.secret, step)>
		<cfset structDelete(session, "twoStepSetup")>
		<cflog file="galaxieSignIn" type="information" text="Two-step sign-in turned on by #session.userName#.">
		<cfreturn { "success": true, "message": "", "recoveryCodes": makeRecoveryCodes(userId) }>
	</cffunction>

	<cffunction name="turnOff" access="public" returntype="struct" output="false" hint="The signed-in user turns it off, with a code from their app. { success, message }.">
		<cfargument name="code" type="string" required="true">
		<cfset var userId = currentUserId()>
		<cfset var checked = {}>
		<cfif userId lte 0>
			<cfreturn { "success": false, "message": "Please sign in again." }>
		</cfif>
		<cfif isRequired(session.userName)>
			<cfreturn { "success": false, "message": "The blog requires two-step sign-in for you, so it can't be turned off. An Administrator can change that in Sign-in Options." }>
		</cfif>
		<cfset checked = checkCode(userId, arguments.code)>
		<cfif not checked.success>
			<cfreturn checked>
		</cfif>
		<cfset removeAll(userId)>
		<cflog file="galaxieSignIn" type="information" text="Two-step sign-in turned off by #session.userName#.">
		<cfreturn { "success": true, "message": "" }>
	</cffunction>

	<cffunction name="adminTurnOff" access="public" returntype="struct" output="false" hint="An Administrator turns it off for someone else (a lost phone and no recovery codes). The caller checks the Administrator role. Not for their own user: that takes a code. { success, message }.">
		<cfargument name="userId" type="numeric" required="true">
		<cfset var own = currentUserId()>
		<cfif own lte 0>
			<cfreturn { "success": false, "message": "Please sign in again." }>
		</cfif>
		<cfif arguments.userId eq own>
			<cfreturn { "success": false, "message": "To turn off your own two-step sign-in, use your User Profile: it asks for a code." }>
		</cfif>
		<cfif not isOn(arguments.userId) and not hasPasskeys(arguments.userId)>
			<cfreturn { "success": false, "message": "Two-step sign-in is already off for this user." }>
		</cfif>
		<cfset removeAll(arguments.userId)>
		<!--- A lost phone or laptop: their passkeys go too (step 9). --->
		<cfset passkeyService().removeAllFor("user", arguments.userId)>
		<cflog file="galaxieSignIn" type="warning" text="Two-step sign-in turned off for user #arguments.userId# by #session.userName# (Administrator).">
		<cfreturn { "success": true, "message": "" }>
	</cffunction>

	<cffunction name="newRecoveryCodes" access="public" returntype="struct" output="false" hint="The signed-in user replaces their recovery codes, with a code from their app (or a recovery code). The old ones stop working. { success, message, recoveryCodes }.">
		<cfargument name="code" type="string" required="true">
		<cfset var userId = currentUserId()>
		<cfset var checked = {}>
		<cfif userId lte 0>
			<cfreturn { "success": false, "message": "Please sign in again." }>
		</cfif>
		<cfset checked = checkCode(userId, arguments.code)>
		<cfif not checked.success>
			<cfreturn checked>
		</cfif>
		<cflog file="galaxieSignIn" type="information" text="New two-step recovery codes made by #session.userName#.">
		<cfreturn { "success": true, "message": "", "recoveryCodes": makeRecoveryCodes(userId) }>
	</cffunction>

	<cffunction name="forgetDevices" access="public" returntype="struct" output="false" hint="The signed-in user: every remembered device asks for a code again. { success, message }.">
		<cfset var userId = currentUserId()>
		<cfif userId lte 0>
			<cfreturn { "success": false, "message": "Please sign in again." }>
		</cfif>
		<cfset forgetDevicesFor(userId)>
		<cflog file="galaxieSignIn" type="information" text="Remembered devices forgotten by #session.userName#.">
		<cfreturn { "success": true, "message": "" }>
	</cffunction>

	<!--- ****************************************************************************************************************
		Signing in: the password was right, now the code
	***************************************************************************************************************** --->

	<cffunction name="needsCode" access="public" returntype="boolean" output="false" hint="After a right password: whether this user also needs a code. Never stops a sign-in if the check itself fails.">
		<cfargument name="userName" type="string" required="true">
		<cftry>
			<cfset local.userId = val(application.blog.getUserIdByUserName(trim(arguments.userName)))>
			<!--- A browser they asked to remember skips the code (the password was still right). --->
			<cfreturn (isOn(local.userId) or hasPasskeys(local.userId)) and not isRememberedDevice(local.userId)>
			<cfcatch type="any">
				<cflog file="galaxieSignIn" type="error" text="Two-step check failed: #cfcatch.message#">
				<cfreturn false>
			</cfcatch>
		</cftry>
	</cffunction>

	<cffunction name="startPending" access="public" returntype="void" output="false" hint="The password was right: hold the person at the code step. Nothing in the admin site opens until the code is right.">
		<cfargument name="userName" type="string" required="true">
		<cfargument name="method" type="string" required="false" default="password">
		<cfargument name="setup" type="boolean" required="false" default="false" hint="Required but not set up yet: they set it up now (stage setup, then codes) instead of typing a code (stage code).">
		<!--- Not signed in, whatever the session held before. --->
		<cfset session.loggedin = false>
		<cfset session.twoStepPending = {
			userName: trim(arguments.userName),
			userId: val(application.blog.getUserIdByUserName(trim(arguments.userName))),
			method: arguments.method,
			stage: arguments.setup ? "setup" : "code",
			secret: arguments.setup ? newSecret() : "",
			wrong: 0,
			recoveryCodes: [],
			<!--- Setting it up takes longer than typing a code: finding the app, scanning, saving the codes. --->
			expires: dateAdd("n", arguments.setup ? 20 : variables.pendingMinutes, now())
		}>
	</cffunction>

	<cffunction name="pendingStage" access="public" returntype="string" output="false" hint="code, setup or codes; empty when nothing is pending.">
		<cfif not isPending()>
			<cfreturn "">
		</cfif>
		<cfreturn session.twoStepPending.stage ?: "code">
	</cffunction>

	<cffunction name="getPendingSetup" access="public" returntype="struct" output="false" hint="For the sign-in page's setup stage: { key, uri }, or empty values when not at that stage.">
		<cfif pendingStage() neq "setup">
			<cfreturn { "key": "", "uri": "" }>
		</cfif>
		<cfreturn { "key": groupedKey(session.twoStepPending.secret), "uri": setupUri(session.twoStepPending.secret, session.twoStepPending.userName) }>
	</cffunction>

	<cffunction name="getPendingRecoveryCodes" access="public" returntype="array" output="false" hint="For the sign-in page's codes stage: the new recovery codes, shown once.">
		<cfreturn pendingStage() eq "codes" ? session.twoStepPending.recoveryCodes : []>
	</cffunction>

	<cffunction name="finishPendingSetup" access="public" returntype="struct" output="false" hint="The required setup at sign-in: the first code from their app turns it on and makes their recovery codes (stage codes). Not signed in yet. { success, message }.">
		<cfargument name="code" type="string" required="true">
		<cfset var pending = {}>
		<cfset var step = 0>
		<cfif pendingStage() neq "setup">
			<cfreturn { "success": false, "message": "That took too long. Please sign in again." }>
		</cfif>
		<cfset pending = session.twoStepPending>
		<cfset step = matchingStep(pending.secret, arguments.code, 0)>
		<cfif step eq 0>
			<!--- No row yet to count wrong codes in: the session counts them, and 5 start the sign-in over. --->
			<cfset pending.wrong = val(pending.wrong) + 1>
			<cfif pending.wrong gte variables.maxWrong>
				<cfset cancelPending()>
				<cfreturn { "success": false, "message": "Too many wrong codes. Please sign in again." }>
			</cfif>
			<cfreturn { "success": false, "message": "That code doesn't match. Check your authenticator app shows this blog, and type the code it shows now." }>
		</cfif>
		<cfset saveSecret(pending.userId, pending.secret, step)>
		<cfset pending.secret = "">
		<cfset pending.recoveryCodes = makeRecoveryCodes(pending.userId)>
		<cfset pending.stage = "codes">
		<cfset pending.expires = dateAdd("n", 20, now())>
		<cflog file="galaxieSignIn" type="information" text="Two-step sign-in set up at sign-in by #pending.userName# (required by the blog).">
		<cfreturn { "success": true, "message": "" }>
	</cffunction>

	<cffunction name="finishPendingCodes" access="public" returntype="struct" output="false" hint="The required setup's last step: they've seen their recovery codes, so sign them in. { success, message }.">
		<cfset var pending = {}>
		<cfif pendingStage() neq "codes">
			<cfreturn { "success": false, "message": "That took too long. Please sign in again." }>
		</cfif>
		<cfset pending = session.twoStepPending>
		<cfset cancelPending()>
		<cfset variables.signIn.startSession(pending.userName, pending.method)>
		<cfset session.twoStepPassed = true>
		<cflog file="galaxieSignIn" type="information" text="#pending.userName# signed in after setting up two-step sign-in.">
		<cfreturn { "success": true, "message": "" }>
	</cffunction>

	<cffunction name="isPending" access="public" returntype="boolean" output="false" hint="Whether this session is at the code step (and it hasn't run out).">
		<cfif not structKeyExists(session, "twoStepPending") or not isStruct(session.twoStepPending)>
			<cfreturn false>
		</cfif>
		<cfif dateCompare(now(), session.twoStepPending.expires) gt 0>
			<cfset structDelete(session, "twoStepPending")>
			<cfreturn false>
		</cfif>
		<cfreturn true>
	</cffunction>

	<cffunction name="cancelPending" access="public" returntype="void" output="false">
		<cfset structDelete(session, "twoStepPending")>
	</cffunction>

	<cffunction name="finishPending" access="public" returntype="struct" output="false" hint="The code step: the right code signs them in (SignIn.cfc startSession). { success, message }.">
		<cfargument name="code" type="string" required="true">
		<cfargument name="remember" type="boolean" required="false" default="false" hint="Don't ask again on this device">
		<cfset var pending = {}>
		<cfset var checked = {}>
		<cfif pendingStage() neq "code">
			<cfreturn { "success": false, "message": "That took too long. Please sign in again." }>
		</cfif>
		<cfset pending = session.twoStepPending>
		<cfset checked = checkCode(pending.userId, arguments.code)>
		<cfif not checked.success>
			<cfif checked.paused ?: false><cfset cancelPending()></cfif>
			<cfreturn checked>
		</cfif>
		<cfset cancelPending()>
		<cfset variables.signIn.startSession(pending.userName, pending.method)>
		<cfset session.twoStepPassed = true>
		<!--- Days 0 (Sign-in Options): the box isn't shown, and a remember sent anyway is ignored. --->
		<cfset arguments.remember = arguments.remember and deviceDays() gt 0>
		<cfif arguments.remember>
			<cfset rememberDevice(pending.userId)>
		</cfif>
		<cflog file="galaxieSignIn" type="information" text="#pending.userName# signed in with a two-step code#structKeyExists(checked, 'recovery') ? ' (a recovery code)' : ''##arguments.remember ? ', this device remembered for ' & deviceDays() & ' days' : ''#.">
		<cfreturn { "success": true, "message": "" }>
	</cffunction>

	<!--- ****************************************************************************************************************
		Checking a code
	***************************************************************************************************************** --->

	<cffunction name="checkCode" access="private" returntype="struct" output="false" hint="A code for a user who has it on: each code works once; 5 wrong in a row pause it for 15 minutes. { success, paused, message }.">
		<cfargument name="userId" type="numeric" required="true">
		<cfargument name="code" type="string" required="true">
		<cfset var row = getRow(arguments.userId)>
		<cfset var secret = "">
		<cfset var step = 0>
		<cfset var wrong = 0>
		<cfif not row.recordCount>
			<cfreturn { "success": false, "paused": false, "message": "Two-step sign-in isn't on for this user." }>
		</cfif>
		<cfif isDate(row.PausedUntil) and dateCompare(now(), row.PausedUntil) lt 0>
			<cfreturn { "success": false, "paused": true, "message": "Too many wrong codes. Please wait 15 minutes, then sign in again." }>
		</cfif>
		<cfset secret = variables.signIn.decryptText(row.Secret)>
		<cfif not len(secret)>
			<cflog file="galaxieSignIn" type="error" text="Two-step secret for user #arguments.userId# can't be read (was blog.ini.cfm replaced?).">
			<cfreturn { "success": false, "paused": false, "message": "The code can't be checked on this server. Ask an administrator for help." }>
		</cfif>
		<!--- 10 digits: a recovery code, which works once. Otherwise a code from the app. --->
		<cfif len(reReplace(arguments.code, "[^0-9]", "", "all")) eq 10>
			<cfif useRecoveryCode(arguments.userId, reReplace(arguments.code, "[^0-9]", "", "all"))>
				<cfset queryExecute("UPDATE UserTwoStep SET WrongCount = 0, PausedUntil = NULL WHERE BlogRef = :blogId AND UserRef = :userId", keys(arguments.userId))>
				<cfreturn { "success": true, "paused": false, "recovery": true, "message": "" }>
			</cfif>
		<cfelse>
			<cfset step = matchingStep(secret, arguments.code, val(row.LastUsedStep))>
			<cfif step gt 0>
				<cfset queryExecute("UPDATE UserTwoStep SET LastUsedStep = :step, WrongCount = 0, PausedUntil = NULL WHERE BlogRef = :blogId AND UserRef = :userId",
					withKeys(arguments.userId, { step = { value = step, cfsqltype = "cf_sql_bigint" } }))>
				<cfreturn { "success": true, "paused": false, "message": "" }>
			</cfif>
		</cfif>
		<cfset wrong = val(row.WrongCount) + 1>
		<cfif wrong gte variables.maxWrong>
			<cfset queryExecute("UPDATE UserTwoStep SET WrongCount = 0, PausedUntil = :until WHERE BlogRef = :blogId AND UserRef = :userId",
				withKeys(arguments.userId, { until = { value = dateAdd("n", variables.pauseMinutes, now()), cfsqltype = "cf_sql_timestamp" } }))>
			<cflog file="galaxieSignIn" type="warning" text="Two-step sign-in paused for 15 minutes after #variables.maxWrong# wrong codes: user #arguments.userId#, #cgi.remote_addr#.">
			<cfreturn { "success": false, "paused": true, "message": "Too many wrong codes. Please wait 15 minutes, then sign in again." }>
		</cfif>
		<cfset queryExecute("UPDATE UserTwoStep SET WrongCount = :wrong WHERE BlogRef = :blogId AND UserRef = :userId",
			withKeys(arguments.userId, { wrong = { value = wrong, cfsqltype = "cf_sql_integer" } }))>
		<cfreturn { "success": false, "paused": false, "message": "That code doesn't match. Type the code your authenticator app shows now." }>
	</cffunction>

	<cffunction name="matchingStep" access="private" returntype="numeric" output="false" hint="The 30-second step the code belongs to (now, or one either side), or 0. A step at or before lastUsedStep doesn't count: each code works once.">
		<cfargument name="secret" type="string" required="true" hint="Base32">
		<cfargument name="code" type="string" required="true">
		<cfargument name="lastUsedStep" type="numeric" required="true">
		<cfset var typed = reReplace(arguments.code, "[^0-9]", "", "all")>
		<cfset var key = base32Decode(arguments.secret)>
		<cfset var nowStep = int(createObject("java", "java.lang.System").currentTimeMillis() / 1000 / variables.stepSeconds)>
		<cfset var offset = 0>
		<cfset var match = 0>
		<cfif len(typed) neq variables.digits>
			<cfreturn 0>
		</cfif>
		<!--- Every step is checked, so the time taken doesn't tell which one matched. --->
		<cfloop from="-1" to="1" index="offset">
			<cfif nowStep + offset gt arguments.lastUsedStep and codeAt(key, nowStep + offset, variables.digits) eq typed>
				<cfset match = nowStep + offset>
			</cfif>
		</cfloop>
		<cfreturn match>
	</cffunction>

	<cffunction name="codeAt" access="public" returntype="string" output="false" hint="The code for one step (RFC 4226 HOTP with HMAC-SHA1, the counter being the 30-second step). Public for the self-test.">
		<cfargument name="key" type="any" required="true" hint="The secret's bytes">
		<cfargument name="counter" type="numeric" required="true">
		<cfargument name="digits" type="numeric" required="false" default="6">
		<cfset var mac = createObject("java", "javax.crypto.Mac").getInstance("HmacSHA1")>
		<cfset var hex = "">
		<cfset var offset = 0>
		<cfset var value = 0>
		<cfset mac.init(createObject("java", "javax.crypto.spec.SecretKeySpec").init(arguments.key, "HmacSHA1"))>
		<cfset hex = binaryEncode(mac.doFinal(createObject("java", "java.nio.ByteBuffer").allocate(8).putLong(javacast("long", arguments.counter)).array()), "hex")>
		<!--- Dynamic truncation: the last byte's low 4 bits pick where to read 4 bytes, top bit dropped. --->
		<cfset offset = bitAnd(inputBaseN(right(hex, 1), 16), 15)>
		<cfset value = bitAnd(inputBaseN(mid(hex, offset * 2 + 1, 2), 16), 127) * 16777216
			+ inputBaseN(mid(hex, offset * 2 + 3, 2), 16) * 65536
			+ inputBaseN(mid(hex, offset * 2 + 5, 2), 16) * 256
			+ inputBaseN(mid(hex, offset * 2 + 7, 2), 16)>
		<cfreturn right(repeatString("0", arguments.digits) & (value mod (10 ^ arguments.digits)), arguments.digits)>
	</cffunction>

	<cffunction name="selfTest" access="public" returntype="struct" output="false" hint="The RFC 6238 test codes (SHA-1, 8 digits): proves the math on this engine. { success, results }.">
		<cfset var key = charsetDecode("12345678901234567890", "us-ascii")>
		<cfset var tests = [ [59, "94287082"], [1111111109, "07081804"], [1111111111, "14050471"], [1234567890, "89005924"], [2000000000, "69279037"], [20000000000, "65353130"] ]>
		<cfset var t = []>
		<cfset var results = []>
		<cfset var ok = true>
		<cfset var got = "">
		<cfloop array="#tests#" index="t">
			<cfset got = codeAt(key, int(t[1] / 30), 8)>
			<cfset arrayAppend(results, t[1] & ": " & got & (got eq t[2] ? " OK" : " WRONG, expected " & t[2]))>
			<cfif got neq t[2]><cfset ok = false></cfif>
		</cfloop>
		<!--- And base32 both ways. --->
		<cfset got = base32Encode(binaryEncode(key, "hex"))>
		<cfset arrayAppend(results, "base32: " & got & (got eq "GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ" ? " OK" : " WRONG"))>
		<cfif got neq "GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ" or binaryEncode(base32Decode(got), "hex") neq binaryEncode(key, "hex")><cfset ok = false></cfif>
		<cfreturn { "success": ok, "results": results }>
	</cffunction>

	<!--- ****************************************************************************************************************
		Recovery codes and remembered devices (step 2). Both are kept only as keyed hashes (SignIn.cfc keyedHash).
	***************************************************************************************************************** --->

	<cffunction name="makeRecoveryCodes" access="private" returntype="array" output="false" hint="Replaces the user's recovery codes with new ones and returns them as shown to the user (12345-67890). They're never shown again.">
		<cfargument name="userId" type="numeric" required="true">
		<cfset var random = createObject("java", "java.security.SecureRandom").init()>
		<cfset var codes = []>
		<cfset var digits = "">
		<cfset var i = 0>
		<cfset queryExecute("DELETE FROM UserRecoveryCode WHERE BlogRef = :blogId AND UserRef = :userId", keys(arguments.userId))>
		<cfloop from="1" to="#variables.recoveryCount#" index="i">
			<cfset digits = numberFormat(random.nextInt(javacast("int", 100000)), "00000") & numberFormat(random.nextInt(javacast("int", 100000)), "00000")>
			<cfset queryExecute("INSERT INTO UserRecoveryCode (BlogRef, UserRef, CodeHash, Created) VALUES (:blogId, :userId, :codeHash, :now)",
				withKeys(arguments.userId, {
					codeHash = { value = recoveryHash(arguments.userId, digits), cfsqltype = "cf_sql_varchar" },
					now = { value = now(), cfsqltype = "cf_sql_timestamp" } }))>
			<cfset arrayAppend(codes, left(digits, 5) & "-" & right(digits, 5))>
		</cfloop>
		<cfreturn codes>
	</cffunction>

	<cffunction name="useRecoveryCode" access="private" returntype="boolean" output="false" hint="Uses up one recovery code, if it's one of theirs and not used yet.">
		<cfargument name="userId" type="numeric" required="true">
		<cfargument name="digits" type="string" required="true">
		<cfset var found = queryExecute("SELECT UserRecoveryCodeId FROM UserRecoveryCode WHERE BlogRef = :blogId AND UserRef = :userId AND CodeHash = :codeHash AND Used IS NULL",
			withKeys(arguments.userId, { codeHash = { value = recoveryHash(arguments.userId, arguments.digits), cfsqltype = "cf_sql_varchar" } }))>
		<cfset var remaining = 0>
		<cfif not found.recordCount>
			<cfreturn false>
		</cfif>
		<cfset queryExecute("UPDATE UserRecoveryCode SET Used = :now WHERE UserRecoveryCodeId = :id",
			{ now = { value = now(), cfsqltype = "cf_sql_timestamp" }, id = { value = found.UserRecoveryCodeId, cfsqltype = "cf_sql_integer" } })>
		<cfset remaining = val(queryExecute("SELECT COUNT(*) AS Total FROM UserRecoveryCode WHERE BlogRef = :blogId AND UserRef = :userId AND Used IS NULL", keys(arguments.userId)).Total)>
		<cflog file="galaxieSignIn" type="warning" text="Two-step recovery code used: user #arguments.userId#, #remaining# left, #cgi.remote_addr#.">
		<cfreturn true>
	</cffunction>

	<cffunction name="recoveryHash" access="private" returntype="string" output="false">
		<cfargument name="userId" type="numeric" required="true">
		<cfargument name="digits" type="string" required="true">
		<cfreturn variables.signIn.keyedHash("recovery:" & application.BlogDbObj.getBlogId() & ":" & arguments.userId & ":" & arguments.digits)>
	</cffunction>

	<cffunction name="rememberDevice" access="private" returntype="void" output="false" hint="Don't ask again on this device: a random token in a cookie, its hash in UserTrustedDevice. The path ends in a slash: baseUrl is empty for a blog at the root, and a cookie with no path only goes back to the folder that set it.">
		<cfargument name="userId" type="numeric" required="true">
		<!--- 256 random bits as 64 hex characters (an AES key is 128 bits on Adobe and 256 on Lucee, so two, cut to 64). --->
		<cfset var token = left(lCase(binaryEncode(binaryDecode(generateSecretKey("AES"), "base64"), "hex") & binaryEncode(binaryDecode(generateSecretKey("AES"), "base64"), "hex")), 64)>
		<cfset queryExecute("INSERT INTO UserTrustedDevice (BlogRef, UserRef, TokenHash, Browser, Created, LastUsed, Expires) VALUES (:blogId, :userId, :tokenHash, :browser, :now, :now, :expires)",
			withKeys(arguments.userId, {
				tokenHash = { value = deviceHash(token), cfsqltype = "cf_sql_varchar" },
				browser = { value = left(cgi.http_user_agent, 255), cfsqltype = "cf_sql_varchar" },
				now = { value = now(), cfsqltype = "cf_sql_timestamp" },
				expires = { value = dateAdd("d", deviceDays(), now()), cfsqltype = "cf_sql_timestamp" } }))>
		<cfset cookie[variables.deviceCookie] = { value = token, path = application.baseUrl & "/", expires = deviceDays(), httpOnly = true, secure = isHttps() }>
	</cffunction>

	<cffunction name="isRememberedDevice" access="private" returntype="boolean" output="false" hint="Whether this browser's cookie is one of this user's remembered devices and hasn't run out.">
		<cfargument name="userId" type="numeric" required="true">
		<cfset var token = structKeyExists(cookie, variables.deviceCookie) ? cookie[variables.deviceCookie] : "">
		<cfset var found = "">
		<cfif not reFind("^[0-9a-f]{64}$", token) or deviceDays() eq 0>
			<cfreturn false>
		</cfif>
		<!--- Remembered since no longer than the setting's days, too: shortening it in Sign-in Options takes effect at once. --->
		<cfset found = queryExecute("SELECT UserTrustedDeviceId FROM UserTrustedDevice WHERE BlogRef = :blogId AND UserRef = :userId AND TokenHash = :tokenHash AND Expires > :now AND Created > :since",
			withKeys(arguments.userId, {
				tokenHash = { value = deviceHash(token), cfsqltype = "cf_sql_varchar" },
				now = { value = now(), cfsqltype = "cf_sql_timestamp" },
				since = { value = dateAdd("d", -deviceDays(), now()), cfsqltype = "cf_sql_timestamp" } }))>
		<cfif not found.recordCount>
			<cfreturn false>
		</cfif>
		<cfset queryExecute("UPDATE UserTrustedDevice SET LastUsed = :now WHERE UserTrustedDeviceId = :id",
			{ now = { value = now(), cfsqltype = "cf_sql_timestamp" }, id = { value = found.UserTrustedDeviceId, cfsqltype = "cf_sql_integer" } })>
		<cfreturn true>
	</cffunction>

	<cffunction name="deviceHash" access="private" returntype="string" output="false">
		<cfargument name="token" type="string" required="true">
		<cfreturn variables.signIn.keyedHash("device:" & application.BlogDbObj.getBlogId() & ":" & arguments.token)>
	</cffunction>

	<cffunction name="forgetDevicesFor" access="private" returntype="void" output="false" hint="Every remembered device of this user asks for a code again, and this browser's cookie goes.">
		<cfargument name="userId" type="numeric" required="true">
		<cfset queryExecute("DELETE FROM UserTrustedDevice WHERE BlogRef = :blogId AND UserRef = :userId", keys(arguments.userId))>
		<cfif structKeyExists(cookie, variables.deviceCookie)>
			<cfset cookie[variables.deviceCookie] = { value = "", path = application.baseUrl & "/", expires = "now" }>
		</cfif>
	</cffunction>

	<cffunction name="removeAll" access="private" returntype="void" output="false" hint="Turns it off: the secret, the recovery codes and the remembered devices.">
		<cfargument name="userId" type="numeric" required="true">
		<cfset queryExecute("DELETE FROM UserTwoStep WHERE BlogRef = :blogId AND UserRef = :userId", keys(arguments.userId))>
		<cfset queryExecute("DELETE FROM UserRecoveryCode WHERE BlogRef = :blogId AND UserRef = :userId", keys(arguments.userId))>
		<cfset queryExecute("DELETE FROM UserTrustedDevice WHERE BlogRef = :blogId AND UserRef = :userId", keys(arguments.userId))>
	</cffunction>

	<cffunction name="isHttps" access="private" returntype="boolean" output="false">
		<cfreturn cgi.https eq "on" or cgi.server_port_secure eq 1 or (structKeyExists(cgi, "http_x_forwarded_proto") and cgi.http_x_forwarded_proto eq "https")>
	</cffunction>

	<!--- ****************************************************************************************************************
		The pieces
	***************************************************************************************************************** --->

	<cffunction name="base32Encode" access="private" returntype="string" output="false" hint="Hex in, base32 out (no padding: the secret is a whole number of 5-bit groups).">
		<cfargument name="hex" type="string" required="true">
		<cfset var bits = "">
		<cfset var i = 0>
		<cfset var out = "">
		<cfloop from="1" to="#len(arguments.hex)#" index="i">
			<cfset bits &= right("0000" & formatBaseN(inputBaseN(mid(arguments.hex, i, 1), 16), 2), 4)>
		</cfloop>
		<cfloop from="1" to="#len(bits)#" index="i" step="5">
			<cfset out &= mid(variables.base32Alphabet, inputBaseN(left(mid(bits, i, 5) & "00000", 5), 2) + 1, 1)>
		</cfloop>
		<cfreturn out>
	</cffunction>

	<cffunction name="base32Decode" access="private" returntype="any" output="false" hint="Base32 in (spaces and case ignored), bytes out.">
		<cfargument name="text" type="string" required="true">
		<cfset var clean = uCase(reReplace(arguments.text, "[\s=-]", "", "all"))>
		<cfset var bits = "">
		<cfset var hex = "">
		<cfset var i = 0>
		<cfset var position = 0>
		<cfloop from="1" to="#len(clean)#" index="i">
			<cfset position = find(mid(clean, i, 1), variables.base32Alphabet)>
			<cfif position eq 0><cfthrow message="Not a base32 key."></cfif>
			<cfset bits &= right("00000" & formatBaseN(position - 1, 2), 5)>
		</cfloop>
		<cfloop from="1" to="#len(bits) - 7#" index="i" step="8">
			<cfset hex &= right("0" & formatBaseN(inputBaseN(mid(bits, i, 8), 2), 16), 2)>
		</cfloop>
		<cfreturn binaryDecode(hex, "hex")>
	</cffunction>

	<cffunction name="currentUserId" access="private" returntype="numeric" output="false" hint="The signed-in admin user, or 0.">
		<cfif not application.Udf.isLoggedIn() or not len(session.userName ?: "")>
			<cfreturn 0>
		</cfif>
		<cfreturn val(application.blog.getUserIdByUserName(session.userName))>
	</cffunction>

	<cffunction name="getRow" access="private" returntype="query" output="false">
		<cfargument name="userId" type="numeric" required="true">
		<cfset ensureTables()>
		<cfreturn queryExecute("SELECT Secret, Created, LastUsedStep, WrongCount, PausedUntil FROM UserTwoStep WHERE BlogRef = :blogId AND UserRef = :userId", keys(arguments.userId))>
	</cffunction>

	<cffunction name="keys" access="private" returntype="struct" output="false">
		<cfargument name="userId" type="numeric" required="true">
		<cfreturn { blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" }, userId = { value = arguments.userId, cfsqltype = "cf_sql_integer" } }>
	</cffunction>

	<cffunction name="withKeys" access="private" returntype="struct" output="false" hint="keys() plus more query parameters.">
		<cfargument name="userId" type="numeric" required="true">
		<cfargument name="more" type="struct" required="true">
		<cfset var params = keys(arguments.userId)>
		<cfset structAppend(params, arguments.more)>
		<cfreturn params>
	</cffunction>

	<cffunction name="ensureTables" access="private" returntype="void" output="false" hint="Creates UserTwoStep the first time it's needed, once per application start.">
		<cfset var updater = "">
		<!--- _2: step 2's tables, so a blog that already made UserTwoStep makes them too without a restart. --->
		<cfif structKeyExists(application, "twoStepTablesReady_2")>
			<cfreturn>
		</cfif>
		<cflock name="galaxieTwoStepTables_#application.applicationName#" type="exclusive" timeout="30">
			<cfif not structKeyExists(application, "twoStepTablesReady_2")>
				<cfset updater = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".common.cfc.DatabaseUpdater" : "common.cfc.DatabaseUpdater").init(application.rootDirectoryPath, application.blogIniPath)>
				<cfif not len(application.databaseType ?: "")>
					<cfset application.databaseType = getProfileString(application.blogIniPath, "default", "databaseType")>
				</cfif>
				<cfset updater.createTableIfMissing("UserTwoStep", {
					sqlServer: "CREATE TABLE UserTwoStep (UserTwoStepId INT IDENTITY(1,1) NOT NULL PRIMARY KEY, BlogRef INT NOT NULL, UserRef INT NOT NULL, Secret NVARCHAR(500) NOT NULL, Created DATETIME NOT NULL, LastUsedStep BIGINT NULL, WrongCount INT NULL, PausedUntil DATETIME NULL)",
					mySql: "CREATE TABLE UserTwoStep (UserTwoStepId INT NOT NULL AUTO_INCREMENT PRIMARY KEY, BlogRef INT NOT NULL, UserRef INT NOT NULL, Secret VARCHAR(500) NOT NULL, Created DATETIME NOT NULL, LastUsedStep BIGINT NULL, WrongCount INT NULL, PausedUntil DATETIME NULL) DEFAULT CHARSET=utf8mb4",
					postgre: "CREATE TABLE UserTwoStep (UserTwoStepId SERIAL PRIMARY KEY, BlogRef INT NOT NULL, UserRef INT NOT NULL, Secret VARCHAR(500) NOT NULL, Created TIMESTAMP NOT NULL, LastUsedStep BIGINT NULL, WrongCount INT NULL, PausedUntil TIMESTAMP NULL)"
				})>
				<cfset updater.createTableIfMissing("UserRecoveryCode", {
					sqlServer: "CREATE TABLE UserRecoveryCode (UserRecoveryCodeId INT IDENTITY(1,1) NOT NULL PRIMARY KEY, BlogRef INT NOT NULL, UserRef INT NOT NULL, CodeHash NVARCHAR(128) NOT NULL, Created DATETIME NOT NULL, Used DATETIME NULL)",
					mySql: "CREATE TABLE UserRecoveryCode (UserRecoveryCodeId INT NOT NULL AUTO_INCREMENT PRIMARY KEY, BlogRef INT NOT NULL, UserRef INT NOT NULL, CodeHash VARCHAR(128) NOT NULL, Created DATETIME NOT NULL, Used DATETIME NULL) DEFAULT CHARSET=utf8mb4",
					postgre: "CREATE TABLE UserRecoveryCode (UserRecoveryCodeId SERIAL PRIMARY KEY, BlogRef INT NOT NULL, UserRef INT NOT NULL, CodeHash VARCHAR(128) NOT NULL, Created TIMESTAMP NOT NULL, Used TIMESTAMP NULL)"
				})>
				<cfset updater.createTableIfMissing("UserTrustedDevice", {
					sqlServer: "CREATE TABLE UserTrustedDevice (UserTrustedDeviceId INT IDENTITY(1,1) NOT NULL PRIMARY KEY, BlogRef INT NOT NULL, UserRef INT NOT NULL, TokenHash NVARCHAR(128) NOT NULL, Browser NVARCHAR(255) NULL, Created DATETIME NOT NULL, LastUsed DATETIME NULL, Expires DATETIME NOT NULL)",
					mySql: "CREATE TABLE UserTrustedDevice (UserTrustedDeviceId INT NOT NULL AUTO_INCREMENT PRIMARY KEY, BlogRef INT NOT NULL, UserRef INT NOT NULL, TokenHash VARCHAR(128) NOT NULL, Browser VARCHAR(255) NULL, Created DATETIME NOT NULL, LastUsed DATETIME NULL, Expires DATETIME NOT NULL) DEFAULT CHARSET=utf8mb4",
					postgre: "CREATE TABLE UserTrustedDevice (UserTrustedDeviceId SERIAL PRIMARY KEY, BlogRef INT NOT NULL, UserRef INT NOT NULL, TokenHash VARCHAR(128) NOT NULL, Browser VARCHAR(255) NULL, Created TIMESTAMP NOT NULL, LastUsed TIMESTAMP NULL, Expires TIMESTAMP NOT NULL)"
				})>
				<cfset application.twoStepTablesReady_2 = true>
			</cfif>
		</cflock>
	</cffunction>

</cfcomponent>
