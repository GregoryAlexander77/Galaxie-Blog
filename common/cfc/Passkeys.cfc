<cfcomponent displayName="Passkeys" output="false" hint="Passkeys (WebAuthn, 2026-11-19, owner, members-only step 9): signing in with a fingerprint, face or phone unlock, no password.">
<!---
	A passkey is a key pair the person's device makes for this site. The device keeps the private key (it never leaves it); the
	site keeps the public key. To sign in, the site sends a one-time challenge, the device signs it after the person unlocks it,
	and the site checks the signature with the public key. Nothing a breach of the site's database could leak would let anyone
	sign in, and a look-alike site can't use a passkey: the browser only offers it on this site's own address.

	No outside library: the browser hands over the new key's public key (getPublicKey(), in every current browser), so nothing
	here decodes the authenticator's binary format, and the signature is checked with Java's own crypto (java.security), which
	both Adobe ColdFusion and Lucee run on. ES256 (most devices) and RS256 (some Windows Hello) keys.

	What is checked, every time: the challenge is the one this session was just given (once, within 5 minutes); the page's
	address (origin) is this site's; the site id hash in the authenticator data is this site's; the person was present (the
	user-present flag); the signature is good; and the device's counter went up, when it keeps one (a copied key would repeat
	or go back).

	One table for members and, later, admin users (OwnerKind member or user). Made the first time it's needed.
--->

<cffunction name="init" access="public" returntype="any" output="false">
	<cfreturn this>
</cffunction>

<cffunction name="ensureTable" access="private" returntype="void" output="false">
	<cfset var updater = "">
	<cfif structKeyExists(variables, "tableReady")><cfreturn></cfif>
	<cfset updater = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".common.cfc.DatabaseUpdater" : "common.cfc.DatabaseUpdater").init(application.rootDirectoryPath, application.blogIniPath)>
	<cfif not len(application.databaseType ?: "")>
		<cfset application.databaseType = getProfileString(application.blogIniPath, "default", "databaseType")>
	</cfif>
	<cfset updater.createTableIfMissing("Passkey", {
		sqlServer: "CREATE TABLE Passkey (PasskeyId INT IDENTITY(1,1) NOT NULL PRIMARY KEY, BlogRef INT NOT NULL, OwnerKind NVARCHAR(10) NOT NULL, OwnerRef INT NOT NULL, CredentialId NVARCHAR(512) NOT NULL, PublicKey NVARCHAR(2000) NOT NULL, Algorithm INT NOT NULL, SignCount BIGINT NULL, Name NVARCHAR(100) NULL, Created DATETIME NULL, LastUsed DATETIME NULL)",
		mySql: "CREATE TABLE Passkey (PasskeyId INT NOT NULL AUTO_INCREMENT PRIMARY KEY, BlogRef INT NOT NULL, OwnerKind VARCHAR(10) NOT NULL, OwnerRef INT NOT NULL, CredentialId VARCHAR(512) NOT NULL, PublicKey VARCHAR(2000) NOT NULL, Algorithm INT NOT NULL, SignCount BIGINT NULL, Name VARCHAR(100) NULL, Created DATETIME NULL, LastUsed DATETIME NULL, INDEX (OwnerRef)) DEFAULT CHARSET=utf8mb4",
		postgre: "CREATE TABLE Passkey (PasskeyId SERIAL PRIMARY KEY, BlogRef INT NOT NULL, OwnerKind VARCHAR(10) NOT NULL, OwnerRef INT NOT NULL, CredentialId VARCHAR(512) NOT NULL, PublicKey VARCHAR(2000) NOT NULL, Algorithm INT NOT NULL, SignCount BIGINT NULL, Name VARCHAR(100) NULL, Created TIMESTAMP NULL, LastUsed TIMESTAMP NULL)"
	})>
	<cfset variables.tableReady = true>
</cffunction>

<cffunction name="blogParam" access="private" returntype="struct" output="false">
	<cfreturn { value: application.BlogDbObj.getBlogId(), cfsqltype: "cf_sql_integer" }>
</cffunction>

<!--- ********************************************************************************************************************
	The site: its id (the host name) and its origin, both from the blog's own address, never from the request.
********************************************************************************************************************* --->
<cffunction name="siteParts" access="private" returntype="struct" output="false" hint="{ origin, rpId } from application.blogHostUrl, eg. { https://www.example.com, www.example.com }.">
	<cfset var u = trim(application.blogHostUrl ?: "")>
	<cfset var m = reFindNoCase("^(https?)://([^/:]+)(:[0-9]+)?", u, 1, true)>
	<cfif not m.pos[1]>
		<cfthrow message="The blog's address isn't set, so passkeys can't be used.">
	</cfif>
	<cfset local.scheme = lCase(mid(u, m.pos[2], m.len[2]))>
	<cfset local.host = lCase(mid(u, m.pos[3], m.len[3]))>
	<cfset local.port = m.pos[4] ? mid(u, m.pos[4], m.len[4]) : "">
	<cfreturn { origin: local.scheme & "://" & local.host & local.port, rpId: local.host }>
</cffunction>

<!--- ********************************************************************************************************************
	Bytes: base64url both ways, SHA-256, and equal-bytes.
********************************************************************************************************************* --->
<cffunction name="fromB64url" access="public" returntype="binary" output="false">
	<cfargument name="value" type="string" required="true">
	<cfset var s = replace(replace(trim(arguments.value), "-", "+", "all"), "_", "/", "all")>
	<cfif not reFind("^[A-Za-z0-9+/]*=*$", s)><cfthrow message="Not base64url."></cfif>
	<cfset s = reReplace(s, "=+$", "")>
	<cfloop condition="len(s) mod 4 neq 0"><cfset s &= "="></cfloop>
	<cfreturn binaryDecode(s, "base64")>
</cffunction>

<cffunction name="toB64url" access="public" returntype="string" output="false">
	<cfargument name="bytes" type="binary" required="true">
	<cfreturn reReplace(replace(replace(binaryEncode(arguments.bytes, "base64"), "+", "-", "all"), "/", "_", "all"), "=+$", "")>
</cffunction>

<cffunction name="sha256" access="private" returntype="binary" output="false">
	<cfargument name="bytes" type="binary" required="true">
	<cfreturn createObject("java", "java.security.MessageDigest").getInstance("SHA-256").digest(arguments.bytes)>
</cffunction>

<cffunction name="utf8" access="private" returntype="binary" output="false">
	<cfargument name="text" type="string" required="true">
	<cfreturn charsetDecode(arguments.text, "utf-8")>
</cffunction>

<!--- ********************************************************************************************************************
	Challenges: one at a time per session, once, for 5 minutes.
********************************************************************************************************************* --->
<cffunction name="newChallenge" access="private" returntype="string" output="false">
	<cfargument name="purpose" type="string" required="true" hint="register or signin">
	<cfargument name="kind" type="string" required="true" hint="member or user">
	<cfargument name="ownerId" type="numeric" required="false" default="0">
	<!--- 32 random bytes from a secure source (generateSecretKey uses SecureRandom), as base64url. --->
	<cfset var bytes = binaryDecode(generateSecretKey("AES", 256), "base64")>
	<cfset var value = toB64url(bytes)>
	<cfset session.galaxiePasskeyChallenge = { value: value, purpose: arguments.purpose, kind: arguments.kind, ownerId: arguments.ownerId, created: now() }>
	<cfreturn value>
</cffunction>

<cffunction name="takeChallenge" access="private" returntype="struct" output="false" hint="The session's challenge, removed so it can't be used twice. Empty when there's none or it's over 5 minutes old.">
	<cfargument name="purpose" type="string" required="true">
	<cfargument name="kind" type="string" required="true">
	<cfset var c = session.galaxiePasskeyChallenge ?: {}>
	<cfset structDelete(session, "galaxiePasskeyChallenge")>
	<cfif structIsEmpty(c) or c.purpose neq arguments.purpose or c.kind neq arguments.kind or dateDiff("s", c.created, now()) gt 300>
		<cfreturn {}>
	</cfif>
	<cfreturn c>
</cffunction>

<!--- ********************************************************************************************************************
	The common checks of clientDataJSON and authenticatorData. Returns "" when good, or the reason.
********************************************************************************************************************* --->
<cffunction name="checkCommon" access="private" returntype="string" output="false">
	<cfargument name="clientDataBytes" type="binary" required="true">
	<cfargument name="authData" type="binary" required="true">
	<cfargument name="type" type="string" required="true" hint="webauthn.create or webauthn.get">
	<cfargument name="challenge" type="string" required="true">
	<cfset var site = siteParts()>
	<cfset var clientData = "">
	<cfset var buffer = "">
	<cfset var rpIdHash = "">
	<cftry>
		<cfset clientData = deserializeJSON(charsetEncode(arguments.clientDataBytes, "utf-8"))>
		<cfcatch type="any"><cfreturn "The browser's answer couldn't be read."></cfcatch>
	</cftry>
	<cfif not isStruct(clientData) or (clientData.type ?: "") neq arguments.type><cfreturn "The browser's answer was for something else."></cfif>
	<cfif not len(arguments.challenge) or compare(clientData.challenge ?: "", arguments.challenge) neq 0><cfreturn "The sign-in had expired. Please try again."></cfif>
	<cfif compare(lCase(clientData.origin ?: ""), site.origin) neq 0><cfreturn "The passkey was used on another address (" & left(clientData.origin ?: "", 80) & ")."></cfif>
	<cfif len(arguments.authData) lt 37><cfreturn "The device's answer was too short."></cfif>
	<cfset buffer = createObject("java", "java.nio.ByteBuffer").wrap(arguments.authData)>
	<cfset rpIdHash = createObject("java", "java.util.Arrays").copyOfRange(arguments.authData, javacast("int", 0), javacast("int", 32))>
	<cfif not createObject("java", "java.security.MessageDigest").isEqual(rpIdHash, sha256(utf8(site.rpId)))><cfreturn "The passkey belongs to another site."></cfif>
	<!--- Flags byte: bit 0 = the person was present (touched or unlocked the device). --->
	<cfif bitAnd(buffer.get(javacast("int", 32)), 1) eq 0><cfreturn "The device didn't confirm you were there."></cfif>
	<cfreturn "">
</cffunction>

<cffunction name="signCountOf" access="private" returntype="numeric" output="false">
	<cfargument name="authData" type="binary" required="true">
	<!--- Bytes 33-36, big-endian, unsigned. --->
	<cfreturn bitAnd(createObject("java", "java.nio.ByteBuffer").wrap(arguments.authData).getInt(javacast("int", 33)), 2147483647)>
</cffunction>

<cffunction name="publicKeyFrom" access="private" returntype="any" output="false" hint="A java.security.PublicKey from SubjectPublicKeyInfo (DER) bytes, for algorithm -7 (EC P-256) or -257 (RSA).">
	<cfargument name="spki" type="binary" required="true">
	<cfargument name="algorithm" type="numeric" required="true">
	<cfset var spec = createObject("java", "java.security.spec.X509EncodedKeySpec").init(arguments.spki)>
	<cfreturn createObject("java", "java.security.KeyFactory").getInstance(arguments.algorithm eq -7 ? "EC" : "RSA").generatePublic(spec)>
</cffunction>

<!--- ********************************************************************************************************************
	Registering a passkey (the owner is signed in).
********************************************************************************************************************* --->
<cffunction name="registrationOptions" access="public" returntype="struct" output="false" hint="What navigator.credentials.create needs (the browser turns the base64url strings into bytes).">
	<cfargument name="kind" type="string" required="true">
	<cfargument name="ownerId" type="numeric" required="true">
	<cfargument name="userName" type="string" required="true">
	<cfargument name="displayName" type="string" required="true">
	<cfset var site = siteParts()>
	<cfset var exclude = []>
	<cfset var k = "">
	<cfloop array="#listFor(arguments.kind, arguments.ownerId)#" index="k"><cfset arrayAppend(exclude, k.credentialId)></cfloop>
	<cfreturn {
		"challenge": newChallenge("register", arguments.kind, arguments.ownerId),
		"rp": { "name": left(application.BlogDbObj.getBlogTitle(), 60), "id": site.rpId },
		<!--- A stable id for the person that says nothing about them. --->
		"user": { "id": toB64url(sha256(utf8(arguments.kind & ":" & arguments.ownerId & ":" & application.BlogDbObj.getBlogId()))), "name": left(arguments.userName, 64), "displayName": left(arguments.displayName, 64) },
		"excludeCredentials": exclude,
		"timeout": 120000
	}>
</cffunction>

<cffunction name="register" access="public" returntype="struct" output="false" hint="Checks and keeps a new passkey. data: { id, clientDataJSON, authenticatorData, publicKey, publicKeyAlgorithm } (base64url). { success, message }">
	<cfargument name="kind" type="string" required="true">
	<cfargument name="ownerId" type="numeric" required="true">
	<cfargument name="data" type="struct" required="true">
	<cfargument name="name" type="string" required="false" default="Passkey">
	<cfset var c = takeChallenge("register", arguments.kind)>
	<cfset var problem = "">
	<cfset var algorithm = val(arguments.data.publicKeyAlgorithm ?: 0)>
	<cfset var spki = "">
	<cfset var authData = "">
	<cfif structIsEmpty(c) or c.ownerId neq arguments.ownerId><cfreturn { success: false, message: "That took too long. Please try again." }></cfif>
	<cfif algorithm neq -7 and algorithm neq -257><cfreturn { success: false, message: "This device's kind of passkey isn't supported here. Please try another device." }></cfif>
	<cfif not reFind("^[A-Za-z0-9_-]{16,512}$", arguments.data.id ?: "")><cfreturn { success: false, message: "The passkey's id couldn't be read." }></cfif>
	<cftry>
		<cfset authData = fromB64url(arguments.data.authenticatorData ?: "")>
		<cfset problem = checkCommon(fromB64url(arguments.data.clientDataJSON ?: ""), authData, "webauthn.create", c.value)>
		<cfif len(problem)><cfreturn { success: false, message: problem }></cfif>
		<cfset spki = fromB64url(arguments.data.publicKey ?: "")>
		<cfset publicKeyFrom(spki, algorithm)>
		<cfcatch type="any"><cfreturn { success: false, message: "The passkey couldn't be read. Please try again." }></cfcatch>
	</cftry>
	<cfset ensureTable()>
	<cfif queryExecute("SELECT PasskeyId FROM Passkey WHERE BlogRef = :blogId AND CredentialId = :id", { blogId: blogParam(), id: { value: arguments.data.id, cfsqltype: "cf_sql_varchar" } }).recordCount>
		<cfreturn { success: false, message: "That passkey is already added." }>
	</cfif>
	<cfset queryExecute("INSERT INTO Passkey (BlogRef, OwnerKind, OwnerRef, CredentialId, PublicKey, Algorithm, SignCount, Name, Created) VALUES (:blogId, :kind, :ownerId, :id, :key, :alg, :count, :name, :now)", {
		blogId: blogParam(), kind: { value: arguments.kind, cfsqltype: "cf_sql_varchar" }, ownerId: { value: arguments.ownerId, cfsqltype: "cf_sql_integer" },
		id: { value: arguments.data.id, cfsqltype: "cf_sql_varchar" }, key: { value: binaryEncode(spki, "base64"), cfsqltype: "cf_sql_varchar" },
		alg: { value: algorithm, cfsqltype: "cf_sql_integer" }, count: { value: signCountOf(authData), cfsqltype: "cf_sql_bigint" },
		name: { value: left(trim(arguments.name), 100), cfsqltype: "cf_sql_varchar" }, now: { value: now(), cfsqltype: "cf_sql_timestamp" } })>
	<cfreturn { success: true, message: "" }>
</cffunction>

<!--- ********************************************************************************************************************
	Signing in with a passkey (nobody is signed in yet; the device says which passkey).
********************************************************************************************************************* --->
<cffunction name="signInOptions" access="public" returntype="struct" output="false" hint="What navigator.credentials.get needs. No list of passkeys: the device offers the ones it has for this site.">
	<cfargument name="kind" type="string" required="true">
	<cfargument name="allowIds" type="array" required="false" default="#[]#" hint="Only these passkeys (the admin code step: the person whose password was right).">
	<cfreturn { "challenge": newChallenge("signin", arguments.kind), "rpId": siteParts().rpId, "timeout": 120000, "allowCredentials": arguments.allowIds }>
</cffunction>

<cffunction name="verifySignIn" access="public" returntype="struct" output="false"
		hint="Checks a passkey sign-in. data: { id, clientDataJSON, authenticatorData, signature } (base64url). { success, ownerId, message }. The caller signs the owner in.">
	<cfargument name="kind" type="string" required="true">
	<cfargument name="data" type="struct" required="true">
	<cfset var result = { success: false, ownerId: 0, message: "That passkey couldn't sign you in." }>
	<cfset var c = takeChallenge("signin", arguments.kind)>
	<cfset var row = "">
	<cfset var clientDataBytes = "">
	<cfset var authData = "">
	<cfset var problem = "">
	<cfset var verifier = "">
	<cfset var count = 0>
	<cfif structIsEmpty(c)><cfset result.message = "That took too long. Please try again."><cfreturn result></cfif>
	<cfif not reFind("^[A-Za-z0-9_-]{16,512}$", arguments.data.id ?: "")><cfreturn result></cfif>
	<cfset ensureTable()>
	<cfset row = queryExecute("SELECT PasskeyId, OwnerRef, PublicKey, Algorithm, SignCount FROM Passkey WHERE BlogRef = :blogId AND OwnerKind = :kind AND CredentialId = :id",
		{ blogId: blogParam(), kind: { value: arguments.kind, cfsqltype: "cf_sql_varchar" }, id: { value: arguments.data.id, cfsqltype: "cf_sql_varchar" } })>
	<cfif not row.recordCount><cfset result.message = "This passkey isn't on this site any more. Please sign in another way."><cfreturn result></cfif>
	<cftry>
		<cfset clientDataBytes = fromB64url(arguments.data.clientDataJSON ?: "")>
		<cfset authData = fromB64url(arguments.data.authenticatorData ?: "")>
		<cfset problem = checkCommon(clientDataBytes, authData, "webauthn.get", c.value)>
		<cfif len(problem)><cfset result.message = problem><cfreturn result></cfif>
		<!--- The signature covers the authenticator data followed by the SHA-256 of clientDataJSON. --->
		<cfset verifier = createObject("java", "java.security.Signature").getInstance(row.Algorithm eq -7 ? "SHA256withECDSA" : "SHA256withRSA")>
		<cfset verifier.initVerify(publicKeyFrom(binaryDecode(row.PublicKey, "base64"), row.Algorithm))>
		<cfset verifier.update(authData)>
		<cfset verifier.update(sha256(clientDataBytes))>
		<cfif not verifier.verify(fromB64url(arguments.data.signature ?: ""))><cfreturn result></cfif>
		<cfcatch type="any"><cfreturn result></cfcatch>
	</cftry>
	<!--- The counter: a device that keeps one must give a higher number each time. --->
	<cfset count = signCountOf(authData)>
	<cfif (count gt 0 or val(row.SignCount) gt 0) and count lte val(row.SignCount)>
		<cflog file="galaxieMembers" type="warning" text="A passkey's counter didn't go up (#count# after #val(row.SignCount)#): it may have been copied. Sign-in refused.">
		<cfset result.message = "This passkey can't be used. Please sign in another way and add it again.">
		<cfreturn result>
	</cfif>
	<cfset queryExecute("UPDATE Passkey SET SignCount = :count, LastUsed = :now WHERE PasskeyId = :pid",
		{ count: { value: count, cfsqltype: "cf_sql_bigint" }, now: { value: now(), cfsqltype: "cf_sql_timestamp" }, pid: { value: row.PasskeyId, cfsqltype: "cf_sql_integer" } })>
	<cfset result = { success: true, ownerId: row.OwnerRef, message: "" }>
	<cfreturn result>
</cffunction>

<!--- ********************************************************************************************************************
	Listing and removing.
********************************************************************************************************************* --->
<cffunction name="listFor" access="public" returntype="array" output="false" hint="[{ passkeyId, credentialId, name, created, lastUsed }] for one owner, newest first.">
	<cfargument name="kind" type="string" required="true">
	<cfargument name="ownerId" type="numeric" required="true">
	<cfset var rows = "">
	<cfset var keys = []>
	<cfset ensureTable()>
	<cfset rows = queryExecute("SELECT PasskeyId, CredentialId, Name, Created, LastUsed FROM Passkey WHERE BlogRef = :blogId AND OwnerKind = :kind AND OwnerRef = :ownerId ORDER BY PasskeyId DESC",
		{ blogId: blogParam(), kind: { value: arguments.kind, cfsqltype: "cf_sql_varchar" }, ownerId: { value: arguments.ownerId, cfsqltype: "cf_sql_integer" } })>
	<cfloop query="rows">
		<cfset arrayAppend(keys, { "passkeyId": rows.PasskeyId, "credentialId": rows.CredentialId, "name": rows.Name ?: "Passkey",
			"created": isDate(rows.Created) ? dateFormat(rows.Created, "yyyy-mm-dd") : "", "lastUsed": isDate(rows.LastUsed) ? dateFormat(rows.LastUsed, "yyyy-mm-dd") : "" })>
	</cfloop>
	<cfreturn keys>
</cffunction>

<cffunction name="remove" access="public" returntype="boolean" output="false" hint="Removes one of an owner's passkeys (only their own).">
	<cfargument name="kind" type="string" required="true">
	<cfargument name="ownerId" type="numeric" required="true">
	<cfargument name="passkeyId" type="numeric" required="true">
	<cfset ensureTable()>
	<cfset queryExecute("DELETE FROM Passkey WHERE BlogRef = :blogId AND OwnerKind = :kind AND OwnerRef = :ownerId AND PasskeyId = :pid",
		{ blogId: blogParam(), kind: { value: arguments.kind, cfsqltype: "cf_sql_varchar" }, ownerId: { value: arguments.ownerId, cfsqltype: "cf_sql_integer" }, pid: { value: arguments.passkeyId, cfsqltype: "cf_sql_integer" } })>
	<cfreturn true>
</cffunction>

<cffunction name="removeAllFor" access="public" returntype="void" output="false" hint="When an account is deleted.">
	<cfargument name="kind" type="string" required="true">
	<cfargument name="ownerId" type="numeric" required="true">
	<cftry>
		<cfset queryExecute("DELETE FROM Passkey WHERE BlogRef = :blogId AND OwnerKind = :kind AND OwnerRef = :ownerId",
			{ blogId: blogParam(), kind: { value: arguments.kind, cfsqltype: "cf_sql_varchar" }, ownerId: { value: arguments.ownerId, cfsqltype: "cf_sql_integer" } })>
		<cfcatch type="database"></cfcatch>
	</cftry>
</cffunction>

<cffunction name="nameFromUserAgent" access="public" returntype="string" output="false" hint="A name for a new passkey from the browser: eg. Windows, Chrome.">
	<cfargument name="userAgent" type="string" required="true">
	<cfset var ua = arguments.userAgent>
	<cfset var device = reFindNoCase("iPhone|iPad", ua) ? "iPhone or iPad" : (findNoCase("Android", ua) ? "Android" : (findNoCase("Windows", ua) ? "Windows" : (findNoCase("Mac OS", ua) ? "Mac" : (findNoCase("Linux", ua) ? "Linux" : "This device"))))>
	<cfset var browser = findNoCase("Edg/", ua) ? "Edge" : (findNoCase("Firefox/", ua) ? "Firefox" : (findNoCase("Chrome/", ua) ? "Chrome" : (findNoCase("Safari/", ua) ? "Safari" : "")))>
	<cfreturn device & (len(browser) ? ", " & browser : "")>
</cffunction>

</cfcomponent>
