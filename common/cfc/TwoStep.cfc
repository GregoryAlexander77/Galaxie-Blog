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

	<cffunction name="init" access="public" returntype="TwoStep" output="false">
		<cfargument name="signIn" type="any" required="true" hint="SignIn.cfc: its key encrypts the secrets, and it starts the session.">
		<cfset variables.signIn = arguments.signIn>
		<cfreturn this>
	</cffunction>

	<!--- ****************************************************************************************************************
		Is it on?
	***************************************************************************************************************** --->

	<cffunction name="isOn" access="public" returntype="boolean" output="false" hint="Whether this user has two-step sign-in turned on.">
		<cfargument name="userId" type="numeric" required="true">
		<cfreturn getRow(arguments.userId).recordCount gt 0>
	</cffunction>

	<cffunction name="getStatus" access="public" returntype="struct" output="false" hint="{ on, since } for the user window.">
		<cfargument name="userId" type="numeric" required="true">
		<cfset var row = getRow(arguments.userId)>
		<cfreturn { "on": row.recordCount gt 0, "since": row.recordCount and isDate(row.Created) ? dateFormat(row.Created, "mmmm d, yyyy") : "" }>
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
		<!--- 160 random bits, as the standard suggests: two AES keys from the server's secure random source. --->
		<cfset secret = base32Encode(left(binaryEncode(binaryDecode(generateSecretKey("AES"), "base64"), "hex") & binaryEncode(binaryDecode(generateSecretKey("AES"), "base64"), "hex"), 40))>
		<cfset session.twoStepSetup = { userId: userId, secret: secret, expires: dateAdd("n", 30, now()) }>
		<cfreturn {
			"success": true,
			<!--- Groups of four, easier to type into an app by hand. --->
			"key": trim(reReplace(secret, "(.{4})", "\1 ", "all")),
			"uri": "otpauth://totp/" & encodeForUrl(application.BlogDbObj.getBlogTitle() & ":" & session.userName) & "?secret=" & secret & "&issuer=" & encodeForUrl(application.BlogDbObj.getBlogTitle()) & "&digits=" & variables.digits & "&period=" & variables.stepSeconds,
			"message": ""
		}>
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
		<cfset ensureTables()>
		<cfset queryExecute("DELETE FROM UserTwoStep WHERE BlogRef = :blogId AND UserRef = :userId", keys(userId))>
		<cfset queryExecute("INSERT INTO UserTwoStep (BlogRef, UserRef, Secret, Created, LastUsedStep, WrongCount) VALUES (:blogId, :userId, :secret, :now, :step, 0)",
			withKeys(userId, {
				secret = { value = variables.signIn.encryptText(setup.secret), cfsqltype = "cf_sql_varchar" },
				now = { value = now(), cfsqltype = "cf_sql_timestamp" },
				step = { value = step, cfsqltype = "cf_sql_bigint" } }))>
		<cfset structDelete(session, "twoStepSetup")>
		<cflog file="galaxieSignIn" type="information" text="Two-step sign-in turned on by #session.userName#.">
		<cfreturn { "success": true, "message": "" }>
	</cffunction>

	<cffunction name="turnOff" access="public" returntype="struct" output="false" hint="The signed-in user turns it off, with a code from their app. { success, message }.">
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
		<cfset queryExecute("DELETE FROM UserTwoStep WHERE BlogRef = :blogId AND UserRef = :userId", keys(userId))>
		<cflog file="galaxieSignIn" type="information" text="Two-step sign-in turned off by #session.userName#.">
		<cfreturn { "success": true, "message": "" }>
	</cffunction>

	<!--- ****************************************************************************************************************
		Signing in: the password was right, now the code
	***************************************************************************************************************** --->

	<cffunction name="needsCode" access="public" returntype="boolean" output="false" hint="After a right password: whether this user also needs a code. Never stops a sign-in if the check itself fails.">
		<cfargument name="userName" type="string" required="true">
		<cftry>
			<cfreturn isOn(val(application.blog.getUserIdByUserName(trim(arguments.userName))))>
			<cfcatch type="any">
				<cflog file="galaxieSignIn" type="error" text="Two-step check failed: #cfcatch.message#">
				<cfreturn false>
			</cfcatch>
		</cftry>
	</cffunction>

	<cffunction name="startPending" access="public" returntype="void" output="false" hint="The password was right: hold the person at the code step. Nothing in the admin site opens until the code is right.">
		<cfargument name="userName" type="string" required="true">
		<cfargument name="method" type="string" required="false" default="password">
		<!--- Not signed in, whatever the session held before. --->
		<cfset session.loggedin = false>
		<cfset session.twoStepPending = {
			userName: trim(arguments.userName),
			userId: val(application.blog.getUserIdByUserName(trim(arguments.userName))),
			method: arguments.method,
			expires: dateAdd("n", variables.pendingMinutes, now())
		}>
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
		<cfset var pending = {}>
		<cfset var checked = {}>
		<cfif not isPending()>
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
		<cfset step = matchingStep(secret, arguments.code, val(row.LastUsedStep))>
		<cfif step gt 0>
			<cfset queryExecute("UPDATE UserTwoStep SET LastUsedStep = :step, WrongCount = 0, PausedUntil = NULL WHERE BlogRef = :blogId AND UserRef = :userId",
				withKeys(arguments.userId, { step = { value = step, cfsqltype = "cf_sql_bigint" } }))>
			<cfreturn { "success": true, "paused": false, "message": "" }>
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
		<cfif structKeyExists(application, "twoStepTablesReady")>
			<cfreturn>
		</cfif>
		<cflock name="galaxieTwoStepTables_#application.applicationName#" type="exclusive" timeout="30">
			<cfif not structKeyExists(application, "twoStepTablesReady")>
				<cfset updater = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".common.cfc.DatabaseUpdater" : "common.cfc.DatabaseUpdater").init(application.rootDirectoryPath, application.blogIniPath)>
				<cfif not len(application.databaseType ?: "")>
					<cfset application.databaseType = getProfileString(application.blogIniPath, "default", "databaseType")>
				</cfif>
				<cfset updater.createTableIfMissing("UserTwoStep", {
					sqlServer: "CREATE TABLE UserTwoStep (UserTwoStepId INT IDENTITY(1,1) NOT NULL PRIMARY KEY, BlogRef INT NOT NULL, UserRef INT NOT NULL, Secret NVARCHAR(500) NOT NULL, Created DATETIME NOT NULL, LastUsedStep BIGINT NULL, WrongCount INT NULL, PausedUntil DATETIME NULL)",
					mySql: "CREATE TABLE UserTwoStep (UserTwoStepId INT NOT NULL AUTO_INCREMENT PRIMARY KEY, BlogRef INT NOT NULL, UserRef INT NOT NULL, Secret VARCHAR(500) NOT NULL, Created DATETIME NOT NULL, LastUsedStep BIGINT NULL, WrongCount INT NULL, PausedUntil DATETIME NULL) DEFAULT CHARSET=utf8mb4",
					postgre: "CREATE TABLE UserTwoStep (UserTwoStepId SERIAL PRIMARY KEY, BlogRef INT NOT NULL, UserRef INT NOT NULL, Secret VARCHAR(500) NOT NULL, Created TIMESTAMP NOT NULL, LastUsedStep BIGINT NULL, WrongCount INT NULL, PausedUntil TIMESTAMP NULL)"
				})>
				<cfset application.twoStepTablesReady = true>
			</cfif>
		</cflock>
	</cffunction>

</cfcomponent>
