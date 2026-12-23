component displayName="Passkeys" output="false" hint="Passkeys (WebAuthn, 2026-11-19, owner, members-only step 9): signing in with a fingerprint, face or phone unlock, no password." {
	/*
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
		2026-11-21: converted from tags to script (no change in what it does).
	*/

	public any function init() output="false" {
		return this;
	}

	private void function ensureTable() output="false" {
		var updater = "";
		if (structKeyExists(variables, "tableReady")) {
			return;
		}
		updater = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".models.DatabaseUpdater" : "models.DatabaseUpdater").init(application.rootDirectoryPath, application.blogIniPath);
		if (not len(application.databaseType ?: "")) {
			application.databaseType = getProfileString(application.blogIniPath, "default", "databaseType");
		}
		updater.createTableIfMissing("Passkey", {
			sqlServer: "CREATE TABLE Passkey (PasskeyId INT IDENTITY(1,1) NOT NULL PRIMARY KEY, BlogRef INT NOT NULL, OwnerKind NVARCHAR(10) NOT NULL, OwnerRef INT NOT NULL, CredentialId NVARCHAR(512) NOT NULL, PublicKey NVARCHAR(2000) NOT NULL, Algorithm INT NOT NULL, SignCount BIGINT NULL, Name NVARCHAR(100) NULL, Created DATETIME NULL, LastUsed DATETIME NULL)",
			mySql: "CREATE TABLE Passkey (PasskeyId INT NOT NULL AUTO_INCREMENT PRIMARY KEY, BlogRef INT NOT NULL, OwnerKind VARCHAR(10) NOT NULL, OwnerRef INT NOT NULL, CredentialId VARCHAR(512) NOT NULL, PublicKey VARCHAR(2000) NOT NULL, Algorithm INT NOT NULL, SignCount BIGINT NULL, Name VARCHAR(100) NULL, Created DATETIME NULL, LastUsed DATETIME NULL, INDEX (OwnerRef)) DEFAULT CHARSET=utf8mb4",
			postgre: "CREATE TABLE Passkey (PasskeyId SERIAL PRIMARY KEY, BlogRef INT NOT NULL, OwnerKind VARCHAR(10) NOT NULL, OwnerRef INT NOT NULL, CredentialId VARCHAR(512) NOT NULL, PublicKey VARCHAR(2000) NOT NULL, Algorithm INT NOT NULL, SignCount BIGINT NULL, Name VARCHAR(100) NULL, Created TIMESTAMP NULL, LastUsed TIMESTAMP NULL)"
		});
		variables.tableReady = true;
	}

	private struct function blogParam() output="false" {
		return { value: application.BlogDbObj.getBlogId(), cfsqltype: "cf_sql_integer" };
	}

	/* ********************************************************************************************************************
		The site: its id (the host name) and its origin, both from the blog's own address, never from the request.
	********************************************************************************************************************* */
	private struct function siteParts() output="false" hint="{ origin, rpId } from application.blogHostUrl, eg. { https://www.example.com, www.example.com }." {
		var u = trim(application.blogHostUrl ?: "");
		var m = reFindNoCase("^(https?)://([^/:]+)(:[0-9]+)?", u, 1, true);
		if (not m.pos[1]) {
			throw(type="Galaxie.passkey", message=application.blog.t("signin.error.passkeyNoAddress"));
		}
		local.scheme = lCase(mid(u, m.pos[2], m.len[2]));
		local.host = lCase(mid(u, m.pos[3], m.len[3]));
		local.port = m.pos[4] ? mid(u, m.pos[4], m.len[4]) : "";
		return { origin: local.scheme & "://" & local.host & local.port, rpId: local.host };
	}

	/* ********************************************************************************************************************
		Bytes: base64url both ways, SHA-256, and equal-bytes.
	********************************************************************************************************************* */
	public binary function fromB64url(required string value) output="false" {
		var s = replace(replace(trim(arguments.value), "-", "+", "all"), "_", "/", "all");
		if (not reFind("^[A-Za-z0-9+/]*=*$", s)) {
			throw(message="Not base64url.");
		}
		s = reReplace(s, "=+$", "");
		while (len(s) mod 4 neq 0) {
			s &= "=";
		}
		return binaryDecode(s, "base64");
	}

	public string function toB64url(required binary bytes) output="false" {
		return reReplace(replace(replace(binaryEncode(arguments.bytes, "base64"), "+", "-", "all"), "/", "_", "all"), "=+$", "");
	}

	private binary function sha256(required binary bytes) output="false" {
		return createObject("java", "java.security.MessageDigest").getInstance("SHA-256").digest(arguments.bytes);
	}

	private binary function firstBytes(required binary bytes, required numeric count) output="false" hint="The first count bytes. Not java.util.Arrays.copyOfRange: Lucee 7 can't match it to a CFML binary (argument type mismatch, 2026-12-10), so passkeys failed there." {
		var out = createObject("java", "java.io.ByteArrayOutputStream").init();
		out.write(arguments.bytes, javacast("int", 0), javacast("int", min(arguments.count, arrayLen(arguments.bytes))));
		return out.toByteArray();
	}

	private binary function utf8(required string text) output="false" {
		return charsetDecode(arguments.text, "utf-8");
	}

	/* ********************************************************************************************************************
		Challenges: one at a time per session, once, for 5 minutes.
	********************************************************************************************************************* */
	private string function newChallenge(
		required string purpose hint="register or signin",
		required string kind hint="member or user",
		numeric ownerId=0
	) output="false" {
		// 32 random bytes from a secure source (generateSecretKey uses SecureRandom), as base64url.
		var bytes = binaryDecode(generateSecretKey("AES", 256), "base64");
		var value = toB64url(bytes);
		session.galaxiePasskeyChallenge = { value: value, purpose: arguments.purpose, kind: arguments.kind, ownerId: arguments.ownerId, created: now() };
		return value;
	}

	private struct function takeChallenge(required string purpose, required string kind) output="false" hint="The session's challenge, removed so it can't be used twice. Empty when there's none or it's over 5 minutes old." {
		var c = session.galaxiePasskeyChallenge ?: {};
		structDelete(session, "galaxiePasskeyChallenge");
		if (structIsEmpty(c) or c.purpose neq arguments.purpose or c.kind neq arguments.kind or dateDiff("s", c.created, now()) gt 300) {
			return {};
		}
		return c;
	}

	/* ********************************************************************************************************************
		The common checks of clientDataJSON and authenticatorData. Returns "" when good, or the reason.
	********************************************************************************************************************* */
	private string function say(required string kind hint="member or user", required string key, struct values={}) output="false" hint="A message in the page's language for a member, and in the admin's for someone signing in to the admin site." {
		return application.blog.t(arguments.key, arguments.values, arguments.kind eq "member" ? "" : application.blog.getAdminLanguage());
	}

	private string function checkCommon(
		required string kind hint="member or user",
		required binary clientDataBytes,
		required binary authData,
		required string type hint="webauthn.create or webauthn.get",
		required string challenge
	) output="false" {
		var site = siteParts();
		var clientData = "";
		var buffer = "";
		var rpIdHash = "";
		try {
			clientData = deserializeJSON(charsetEncode(arguments.clientDataBytes, "utf-8"));
		} catch (any cfcatch) {
			return say(arguments.kind, "signin.error.passkeyUnreadable");
		}
		if (not isStruct(clientData) or (clientData.type ?: "") neq arguments.type) {
			return say(arguments.kind, "signin.error.passkeyOther");
		}
		if (not len(arguments.challenge) or compare(clientData.challenge ?: "", arguments.challenge) neq 0) {
			return say(arguments.kind, "signin.error.passkeyExpired");
		}
		if (compare(lCase(clientData.origin ?: ""), site.origin) neq 0) {
			return say(arguments.kind, "signin.error.passkeyAddress", { address: left(clientData.origin ?: "", 80) });
		}
		if (len(arguments.authData) lt 37) {
			return say(arguments.kind, "signin.error.passkeyShort");
		}
		buffer = createObject("java", "java.nio.ByteBuffer").wrap(arguments.authData);
		rpIdHash = firstBytes(arguments.authData, 32);
		if (not createObject("java", "java.security.MessageDigest").isEqual(rpIdHash, sha256(utf8(site.rpId)))) {
			return say(arguments.kind, "signin.error.passkeyOtherSite");
		}
		// Flags byte: bit 0 = the person was present (touched or unlocked the device).
		if (bitAnd(buffer.get(javacast("int", 32)), 1) eq 0) {
			return say(arguments.kind, "signin.error.passkeyNotThere");
		}
		return "";
	}

	private numeric function signCountOf(required binary authData) output="false" {
		// Bytes 33-36, big-endian, unsigned.
		return bitAnd(createObject("java", "java.nio.ByteBuffer").wrap(arguments.authData).getInt(javacast("int", 33)), 2147483647);
	}

	private any function publicKeyFrom(required binary spki, required numeric algorithm) output="false" hint="A java.security.PublicKey from SubjectPublicKeyInfo (DER) bytes, for algorithm -7 (EC P-256) or -257 (RSA)." {
		var spec = createObject("java", "java.security.spec.X509EncodedKeySpec").init(arguments.spki);
		return createObject("java", "java.security.KeyFactory").getInstance(arguments.algorithm eq -7 ? "EC" : "RSA").generatePublic(spec);
	}

	/* ********************************************************************************************************************
		Registering a passkey (the owner is signed in).
	********************************************************************************************************************* */
	public struct function registrationOptions(
		required string kind,
		required numeric ownerId,
		required string userName,
		required string displayName
	) output="false" hint="What navigator.credentials.create needs (the browser turns the base64url strings into bytes)." {
		var site = siteParts();
		var exclude = [];
		var k = "";
		for (k in listFor(arguments.kind, arguments.ownerId)) {
			arrayAppend(exclude, k.credentialId);
		}
		return {
			"challenge": newChallenge("register", arguments.kind, arguments.ownerId),
			"rp": { "name": left(application.BlogDbObj.getBlogTitle(), 60), "id": site.rpId },
			/* A stable id for the person that says nothing about them. */
			"user": { "id": toB64url(sha256(utf8(arguments.kind & ":" & arguments.ownerId & ":" & application.BlogDbObj.getBlogId()))), "name": left(arguments.userName, 64), "displayName": left(arguments.displayName, 64) },
			"excludeCredentials": exclude,
			"timeout": 120000
		};
	}

	public struct function register(
		required string kind,
		required numeric ownerId,
		required struct data,
		string name="Passkey"
	) output="false" hint="Checks and keeps a new passkey. data: { id, clientDataJSON, authenticatorData, publicKey, publicKeyAlgorithm } (base64url). { success, message }" {
		var c = takeChallenge("register", arguments.kind);
		var problem = "";
		var algorithm = val(arguments.data.publicKeyAlgorithm ?: 0);
		var spki = "";
		var authData = "";
		if (structIsEmpty(c) or c.ownerId neq arguments.ownerId) {
			return { success: false, message: say(arguments.kind, "signin.error.passkeyTooLong") };
		}
		if (algorithm neq -7 and algorithm neq -257) {
			return { success: false, message: say(arguments.kind, "signin.error.passkeyKind") };
		}
		if (not reFind("^[A-Za-z0-9_-]{16,512}$", arguments.data.id ?: "")) {
			return { success: false, message: say(arguments.kind, "signin.error.passkeyId") };
		}
		try {
			authData = fromB64url(arguments.data.authenticatorData ?: "");
			problem = checkCommon(arguments.kind, fromB64url(arguments.data.clientDataJSON ?: ""), authData, "webauthn.create", c.value);
			if (len(problem)) {
				return { success: false, message: problem };
			}
			spki = fromB64url(arguments.data.publicKey ?: "");
			publicKeyFrom(spki, algorithm);
		} catch (any cfcatch) {
			return { success: false, message: say(arguments.kind, "signin.error.passkeyNotRead") };
		}
		ensureTable();
		if (queryExecute("SELECT PasskeyId FROM Passkey WHERE BlogRef = :blogId AND CredentialId = :id", { blogId: blogParam(), id: { value: arguments.data.id, cfsqltype: "cf_sql_varchar" } }).recordCount) {
			return { success: false, message: say(arguments.kind, "signin.error.passkeyThere") };
		}
		queryExecute("INSERT INTO Passkey (BlogRef, OwnerKind, OwnerRef, CredentialId, PublicKey, Algorithm, SignCount, Name, Created) VALUES (:blogId, :kind, :ownerId, :id, :key, :alg, :count, :name, :now)", {
			blogId: blogParam(), kind: { value: arguments.kind, cfsqltype: "cf_sql_varchar" }, ownerId: { value: arguments.ownerId, cfsqltype: "cf_sql_integer" },
			id: { value: arguments.data.id, cfsqltype: "cf_sql_varchar" }, key: { value: binaryEncode(spki, "base64"), cfsqltype: "cf_sql_varchar" },
			alg: { value: algorithm, cfsqltype: "cf_sql_integer" }, count: { value: signCountOf(authData), cfsqltype: "cf_sql_bigint" },
			name: { value: left(trim(arguments.name), 100), cfsqltype: "cf_sql_varchar" }, now: { value: now(), cfsqltype: "cf_sql_timestamp" } });
		return { success: true, message: "" };
	}

	/* ********************************************************************************************************************
		Signing in with a passkey (nobody is signed in yet; the device says which passkey).
	********************************************************************************************************************* */
	public struct function signInOptions(
		required string kind,
		array allowIds=[] hint="Only these passkeys (the admin code step: the person whose password was right)."
	) output="false" hint="What navigator.credentials.get needs. No list of passkeys: the device offers the ones it has for this site." {
		return { "challenge": newChallenge("signin", arguments.kind), "rpId": siteParts().rpId, "timeout": 120000, "allowCredentials": arguments.allowIds };
	}

	public struct function verifySignIn(required string kind, required struct data) output="false"
			hint="Checks a passkey sign-in. data: { id, clientDataJSON, authenticatorData, signature } (base64url). { success, ownerId, message }. The caller signs the owner in." {
		var result = { success: false, ownerId: 0, message: say(arguments.kind, "signin.passkeyNotAccepted") };
		var c = takeChallenge("signin", arguments.kind);
		var row = "";
		var clientDataBytes = "";
		var authData = "";
		var problem = "";
		var verifier = "";
		var count = 0;
		if (structIsEmpty(c)) {
			result.message = say(arguments.kind, "signin.error.passkeyTooLong");
			return result;
		}
		if (not reFind("^[A-Za-z0-9_-]{16,512}$", arguments.data.id ?: "")) {
			return result;
		}
		ensureTable();
		row = queryExecute("SELECT PasskeyId, OwnerRef, PublicKey, Algorithm, SignCount FROM Passkey WHERE BlogRef = :blogId AND OwnerKind = :kind AND CredentialId = :id",
			{ blogId: blogParam(), kind: { value: arguments.kind, cfsqltype: "cf_sql_varchar" }, id: { value: arguments.data.id, cfsqltype: "cf_sql_varchar" } });
		if (not row.recordCount) {
			result.message = say(arguments.kind, "signin.error.passkeyGone");
			return result;
		}
		try {
			clientDataBytes = fromB64url(arguments.data.clientDataJSON ?: "");
			authData = fromB64url(arguments.data.authenticatorData ?: "");
			problem = checkCommon(arguments.kind, clientDataBytes, authData, "webauthn.get", c.value);
			if (len(problem)) {
				result.message = problem;
				return result;
			}
			// The signature covers the authenticator data followed by the SHA-256 of clientDataJSON.
			verifier = createObject("java", "java.security.Signature").getInstance(row.Algorithm eq -7 ? "SHA256withECDSA" : "SHA256withRSA");
			verifier.initVerify(publicKeyFrom(binaryDecode(row.PublicKey, "base64"), row.Algorithm));
			verifier.update(authData);
			verifier.update(sha256(clientDataBytes));
			if (not verifier.verify(fromB64url(arguments.data.signature ?: ""))) {
				return result;
			}
		} catch (any cfcatch) {
			return result;
		}
		// The counter: a device that keeps one must give a higher number each time.
		count = signCountOf(authData);
		if ((count gt 0 or val(row.SignCount) gt 0) and count lte val(row.SignCount)) {
			cflog(file="galaxieMembers", type="warning", text=(request.galaxieLogSite ?: "") & "A passkey's counter didn't go up (#count# after #val(row.SignCount)#): it may have been copied. Sign-in refused.");
			result.message = say(arguments.kind, "signin.error.passkeyRefused");
			return result;
		}
		queryExecute("UPDATE Passkey SET SignCount = :count, LastUsed = :now WHERE PasskeyId = :pid",
			{ count: { value: count, cfsqltype: "cf_sql_bigint" }, now: { value: now(), cfsqltype: "cf_sql_timestamp" }, pid: { value: row.PasskeyId, cfsqltype: "cf_sql_integer" } });
		result = { success: true, ownerId: row.OwnerRef, message: "" };
		return result;
	}

	/* ********************************************************************************************************************
		Listing and removing.
	********************************************************************************************************************* */
	public array function listFor(required string kind, required numeric ownerId) output="false" hint="[{ passkeyId, credentialId, name, created, lastUsed }] for one owner, newest first." {
		var rows = "";
		var keys = [];
		ensureTable();
		rows = queryExecute("SELECT PasskeyId, CredentialId, Name, Created, LastUsed FROM Passkey WHERE BlogRef = :blogId AND OwnerKind = :kind AND OwnerRef = :ownerId ORDER BY PasskeyId DESC",
			{ blogId: blogParam(), kind: { value: arguments.kind, cfsqltype: "cf_sql_varchar" }, ownerId: { value: arguments.ownerId, cfsqltype: "cf_sql_integer" } });
		cfloop(query="rows") {
			arrayAppend(keys, { "passkeyId": rows.PasskeyId, "credentialId": rows.CredentialId, "name": rows.Name ?: "Passkey",
				"created": isDate(rows.Created) ? dateFormat(rows.Created, "yyyy-mm-dd") : "", "lastUsed": isDate(rows.LastUsed) ? dateFormat(rows.LastUsed, "yyyy-mm-dd") : "" });
		}
		return keys;
	}

	public boolean function remove(required string kind, required numeric ownerId, required numeric passkeyId) output="false" hint="Removes one of an owner's passkeys (only their own)." {
		ensureTable();
		queryExecute("DELETE FROM Passkey WHERE BlogRef = :blogId AND OwnerKind = :kind AND OwnerRef = :ownerId AND PasskeyId = :pid",
			{ blogId: blogParam(), kind: { value: arguments.kind, cfsqltype: "cf_sql_varchar" }, ownerId: { value: arguments.ownerId, cfsqltype: "cf_sql_integer" }, pid: { value: arguments.passkeyId, cfsqltype: "cf_sql_integer" } });
		return true;
	}

	public void function removeAllFor(required string kind, required numeric ownerId) output="false" hint="When an account is deleted." {
		try {
			queryExecute("DELETE FROM Passkey WHERE BlogRef = :blogId AND OwnerKind = :kind AND OwnerRef = :ownerId",
				{ blogId: blogParam(), kind: { value: arguments.kind, cfsqltype: "cf_sql_varchar" }, ownerId: { value: arguments.ownerId, cfsqltype: "cf_sql_integer" } });
		} catch (database cfcatch) {
		}
	}

	public string function nameFromUserAgent(required string userAgent) output="false" hint="A name for a new passkey from the browser: eg. Windows, Chrome." {
		var ua = arguments.userAgent;
		var device = reFindNoCase("iPhone|iPad", ua) ? application.blog.t("account.passkeyApple") : (findNoCase("Android", ua) ? "Android" : (findNoCase("Windows", ua) ? "Windows" : (findNoCase("Mac OS", ua) ? "Mac" : (findNoCase("Linux", ua) ? "Linux" : application.blog.t("account.passkeyThisDevice")))));
		var browser = findNoCase("Edg/", ua) ? "Edge" : (findNoCase("Firefox/", ua) ? "Firefox" : (findNoCase("Chrome/", ua) ? "Chrome" : (findNoCase("Safari/", ua) ? "Safari" : "")));
		return device & (len(browser) ? ", " & browser : "");
	}

}
