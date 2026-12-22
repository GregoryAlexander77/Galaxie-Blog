component displayName="TwoStep" output="false" hint="Two-step sign-in for the admin site (2026-11-15): after the password, a 6-digit code from an authenticator app (Google Authenticator, Microsoft Authenticator, 1Password...). The standard time-based codes (TOTP, RFC 6238): any authenticator app works and nothing outside the blog is used. For people who sign in with a user name and password only: members and Windows sign-in don't use it. Plan: Claude/docs/sign-in-options/two-step-sign-in-plan.md." {

	/*
		2026-11-21: converted from tags to script (no change in what it does).
	*/

	// The app shows a new code every 30 seconds; the one before and after are accepted too, for a phone clock a little off.
	variables.stepSeconds = 30;
	variables.digits = 6;
	// Wrong codes in a row before a pause, and how long the pause is.
	variables.maxWrong = 5;
	variables.pauseMinutes = 15;
	// A fresh second step (the file manager, 2026-12-16) lasts this long.
	variables.freshMinutes = 15;
	// How long the code step waits after the password.
	variables.pendingMinutes = 5;
	variables.base32Alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZ234567";
	// Recovery codes (step 2): how many, made when it's turned on. Each is 10 digits and works once.
	variables.recoveryCount = 10;
	// "Don't ask again on this device": the cookie. How long is a setting (step 3, Sign-in Options), 30 days unless changed.
	variables.deviceCookie = "galaxieTwoStepDevice";
	variables.deviceDayChoices = "0,7,30,90";
	variables.requireChoices = "nobody,administrators,everyone";

	public TwoStep function init(required any signIn hint="SignIn.cfc: its key encrypts the secrets, keeps the settings, and starts the session.") output="false" {
		variables.signIn = arguments.signIn;
		return this;
	}

	/* ****************************************************************************************************************
		Settings (step 3: Sign-in Options, Two-step Sign-in for the Admin Site). Kept in SignInSetting with the other sign-in settings.
	***************************************************************************************************************** */

	public struct function getSettings() output="false" hint="{ require: nobody|administrators|everyone, deviceDays: 0|7|30|90 }" {
		var require = variables.signIn.getSetting("twoStepRequire", "nobody");
		return { "require": listFind(variables.requireChoices, require) ? require : "nobody", "deviceDays": deviceDays() };
	}

	public string function saveSettings(required struct settings) output="false" hint="Saves { require, deviceDays }. Returns an empty string when saved, or why not." {
		var require = lCase(trim(arguments.settings.require ?: "nobody"));
		var days = trim(arguments.settings.deviceDays ?: "30");
		if (not listFind(variables.requireChoices, require)) {
			return "Choose who has to use two-step sign-in.";
		}
		if (not listFind(variables.deviceDayChoices, days)) {
			return "Choose how long a device is remembered.";
		}
		if (require neq getSettings().require) {
			cflog(file="galaxieSignIn", type="information", text=(request.galaxieLogSite ?: "") & "Two-step sign-in required for: #require# (was #getSettings().require#), set by #session.userName ?: ''#.");
		}
		variables.signIn.setSetting("twoStepRequire", require);
		variables.signIn.setSetting("twoStepDeviceDays", days);
		return "";
	}

	public numeric function deviceDays() output="false" hint="How long Don't ask again on this device lasts; 0 means it isn't offered." {
		var days = variables.signIn.getSetting("twoStepDeviceDays", "30");
		return listFind(variables.deviceDayChoices, days) ? val(days) : 30;
	}

	public boolean function isRequired(required string userName) output="false" hint="Whether the blog requires two-step sign-in for this user (Sign-in Options)." {
		var require = getSettings().require;
		if (require eq "everyone") {
			return true;
		}
		if (require eq "administrators") {
			return listFindNoCase(application.blog.users.getUserBlogRoles(trim(arguments.userName), 'roleList'), "Administrator") gt 0;
		}
		return false;
	}

	public boolean function needsSetup(required string userName) output="false" hint="After a right password: required but not set up yet, so they're walked through it before the admin site opens. Never stops a sign-in if the check itself fails." {
		try {
			// A passkey counts as two-step sign-in (2026-11-19, step 9): no app needed as well.
			local.setupUserId = val(application.blog.users.getUserIdByUserName(trim(arguments.userName)));
			return isRequired(arguments.userName) and not (isOn(local.setupUserId) or hasPasskeys(local.setupUserId));
		} catch (any cfcatch) {
			cflog(file="galaxieSignIn", type="error", text=(request.galaxieLogSite ?: "") & "Two-step required check failed: #cfcatch.message#");
			return false;
		}
	}

	/* ****************************************************************************************************************
		Is it on?
	***************************************************************************************************************** */

	public boolean function isOn(required numeric userId) output="false" hint="Whether this user has two-step sign-in turned on." {
		return getRow(arguments.userId).recordCount gt 0;
	}

	public struct function getStatus(required numeric userId, string userName="" hint="For required: the blog may require it for this user") output="false" hint="{ on, since, recoveryLeft, devices, required, deviceDays } for the user window." {
		var row = getRow(arguments.userId);
		var status = { "on": row.recordCount gt 0, "since": row.recordCount and isDate(row.Created) ? dateFormat(row.Created, "mmmm d, yyyy") : "", "recoveryLeft": 0, "devices": 0,
			"required": len(arguments.userName) ? isRequired(arguments.userName) : false, "deviceDays": deviceDays() };
		if (status.on) {
			status.recoveryLeft = val(queryExecute("SELECT COUNT(*) AS Total FROM UserRecoveryCode WHERE BlogRef = :blogId AND UserRef = :userId AND Used IS NULL", keys(arguments.userId)).Total);
			status.devices = deviceDays() eq 0 ? 0 : val(queryExecute("SELECT COUNT(*) AS Total FROM UserTrustedDevice WHERE BlogRef = :blogId AND UserRef = :userId AND Expires > :now AND Created > :since",
				withKeys(arguments.userId, { now = { value = now(), cfsqltype = "cf_sql_timestamp" }, since = { value = dateAdd("d", -deviceDays(), now()), cfsqltype = "cf_sql_timestamp" } })).Total);
		}
		// Their passkeys (2026-11-19, step 9): a second step instead of a code.
		try { status[ "passkeys" ] = passkeyService().listFor("user", arguments.userId); } catch (any cfcatch) { status[ "passkeys" ] = []; }
		return status;
	}

	/* ****************************************************************************************************************
		Passkeys as the second step (2026-11-19, owner, members-only step 9). After the right password, the code step offers
		"Use a passkey instead": only a passkey of the person whose password was right is accepted (Passkeys.cfc does the checks),
		and wrong tries count with wrong codes. The password is always still asked for. An admin can have passkeys, an
		authenticator app, or both; recovery codes and remembered devices work as before.
	***************************************************************************************************************** */
	public any function passkeyService() output="false" {
		if (not structKeyExists(variables, "passkeyObj")) {
			variables.passkeyObj = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".models.Passkeys" : "models.Passkeys").init();
		}
		return variables.passkeyObj;
	}

	public boolean function hasPasskeys(required numeric userId) output="false" {
		try {
			return arguments.userId gt 0 and arrayLen(passkeyService().listFor("user", arguments.userId)) gt 0;
		} catch (any cfcatch) { return false; }
	}

	/* ****************************************************************************************************************
		The passkey prompt (2026-12-10, roadmap: "Offer a passkey after two-step sign-in"). Someone who types a code and ticks
		"remember this device" and has no passkey yet gets asked, when the admin home opens, whether they'd like to add one:
		Add a passkey, Not now (asked again after the next such sign-in) or Don't ask again (kept per user in SignInSetting).
		The user window's Add a passkey works either way.
	***************************************************************************************************************** */
	public boolean function shouldOfferPasskey(required numeric userId) output="false" hint="Whether to ask this user to add a passkey: none yet, and they didn't say Don't ask again. Never stops a sign-in." {
		try {
			return arguments.userId gt 0 and not hasPasskeys(arguments.userId) and variables.signIn.getSetting(passkeyPromptSettingName(arguments.userId), "0") neq "1";
		} catch (any cfcatch) {
			return false;
		}
	}

	public void function answerPasskeyPrompt(required string answer hint="later, never or added") output="false" hint="The signed-in user answered the prompt: it isn't shown again in this session, and never again after never." {
		var userId = currentUserId();
		structDelete(session, "offerPasskey");
		if (arguments.answer eq "never" and userId gt 0) {
			variables.signIn.setSetting(passkeyPromptSettingName(userId), "1");
			cflog(file="galaxieSignIn", type="information", text=(request.galaxieLogSite ?: "") & "#session.userName#: don't offer a passkey again.");
		}
	}

	public boolean function passkeyPromptDue() output="false" hint="For the admin home: whether to ask the signed-in user now (checked again, in case they added one in another tab)." {
		if (not (session.offerPasskey ?: false)) {
			return false;
		}
		if (not shouldOfferPasskey(currentUserId())) {
			structDelete(session, "offerPasskey");
			return false;
		}
		return true;
	}

	private string function passkeyPromptSettingName(required numeric userId) output="false" {
		return "passkeyPromptOff_" & int(arguments.userId);
	}

	public boolean function pendingHasCode() output="false" hint="At the code step: whether this person has an authenticator app (so the code box is shown)." {
		return pendingStage() eq "code" and isOn(session.twoStepPending.userId);
	}

	public boolean function pendingHasPasskey() output="false" hint="At the code step: whether this person has a passkey." {
		return pendingStage() eq "code" and hasPasskeys(session.twoStepPending.userId);
	}

	public struct function pendingPasskeyOptions() output="false" hint="At the code step: what the browser needs, limited to this person's passkeys. Empty when there's none." {
		var ids = [];
		var k = "";
		if (not pendingHasPasskey()) { return {}; }
		for (k in passkeyService().listFor('user', session.twoStepPending.userId)) { arrayAppend(ids, k.credentialId); }
		return passkeyService().signInOptions("user", ids);
	}

	public struct function finishPendingWithPasskey(required struct data, boolean remember="false") output="false" hint="The code step with a passkey instead of a code. { success, message }" {
		var pending = {};
		var checked = {};
		if (pendingStage() neq "code") {
			return { "success": false, "message": "That took too long. Please sign in again." };
		}
		pending = session.twoStepPending;
		checked = passkeyService().verifySignIn("user", arguments.data);
		// Only a passkey of the person whose password was right.
		if (not checked.success or checked.ownerId neq pending.userId) {
			session.twoStepPending.wrong = val(pending.wrong) + 1;
			if (session.twoStepPending.wrong gte 5) {
				cancelPending();
				cflog(file="galaxieSignIn", type="warning", text=(request.galaxieLogSite ?: "") & "#pending.userName#: 5 wrong second steps (passkey); sign-in started over.");
				return { "success": false, "message": "Too many tries. Please sign in again." };
			}
			return { "success": false, "message": checked.success ? "That passkey isn't one of yours." : checked.message };
		}
		cancelPending();
		variables.signIn.startSession(pending.userName, pending.method);
		session.twoStepPassed = true;
		arguments.remember = arguments.remember and deviceDays() gt 0;
		if (arguments.remember) { rememberDevice(pending.userId); }
		cflog(file="galaxieSignIn", type="information", text=(request.galaxieLogSite ?: "") & "#pending.userName# signed in with a passkey#arguments.remember ? ', this browser remembered' : ''#.");
		return { "success": true, "message": "" };
	}

	/* ****************************************************************************************************************
		A fresh second step (2026-12-16, the file manager): the signed-in user proves again, with a code from their app or one
		of their passkeys, that it is them, before something risky (code uploads, Whole site). A remembered device doesn't
		count. The proof lasts freshMinutes, for this session only.
	***************************************************************************************************************** */


	public boolean function hasSecondStep() output="false" hint="Whether the signed-in user has an authenticator app or a passkey." {
		var userId = currentUserId();
		return userId gt 0 and (isOn(userId) or hasPasskeys(userId));
	}

	public boolean function isFresh(string purpose = "files") output="false" hint="Whether the signed-in user passed a fresh second step for this purpose in the last freshMinutes." {
		var key = "twoStepFresh_" & arguments.purpose;
		return structKeyExists(session, key) and isDate(session[key]) and dateCompare(now(), session[key]) lt 0
			and (session.twoStepFreshUser ?: "") eq (session.userName ?: "-");
	}

	public struct function freshWithCode(required string code, string purpose = "files") output="false" hint="A code from the signed-in user's app (or a recovery code). { success, message, until }" {
		var userId = currentUserId();
		var checked = {};
		if (not userId or not isOn(userId)) {
			return { "success": false, "message": "You don't have an authenticator app set up. Use a passkey, or set up two-step sign-in in your profile." };
		}
		checked = checkCode(userId, left(trim(arguments.code), 20));
		if (not checked.success) {
			return { "success": false, "message": checked.message };
		}
		return markFresh(arguments.purpose, "code");
	}

	public struct function freshPasskeyOptions() output="false" hint="What the browser needs to use one of the signed-in user's passkeys. Empty when they have none." {
		var userId = currentUserId();
		var ids = [];
		var k = "";
		if (not userId or not hasPasskeys(userId)) { return {}; }
		for (k in passkeyService().listFor('user', userId)) { arrayAppend(ids, k.credentialId); }
		return passkeyService().signInOptions("user", ids);
	}

	public struct function freshWithPasskey(required struct data, string purpose = "files") output="false" hint="One of the signed-in user's passkeys. { success, message, until }" {
		var userId = currentUserId();
		var checked = {};
		if (not userId) {
			return { "success": false, "message": "Please sign in again." };
		}
		checked = passkeyService().verifySignIn("user", arguments.data);
		if (not checked.success or checked.ownerId neq userId) {
			return { "success": false, "message": checked.success ? "That passkey isn't one of yours." : checked.message };
		}
		return markFresh(arguments.purpose, "passkey");
	}

	public void function forgetFresh(string purpose = "files") output="false" {
		structDelete(session, "twoStepFresh_" & arguments.purpose);
	}

	private struct function markFresh(required string purpose, required string how) output="false" {
		var until = dateAdd("n", variables.freshMinutes, now());
		session["twoStepFresh_" & arguments.purpose] = until;
		session.twoStepFreshUser = session.userName ?: "";
		cflog(file="galaxieSignIn", type="information", text=(request.galaxieLogSite ?: "") & "#session.userName ?: '?'# passed a fresh second step (#arguments.how#) for #arguments.purpose#, #cgi.remote_addr#.");
		return { "success": true, "message": "", "until": dateFormat(until, "yyyy-mm-dd") & "T" & timeFormat(until, "HH:mm:ss") };
	}

	/* ****************************************************************************************************************
		Setting it up (the user window, for the signed-in user only)
	***************************************************************************************************************** */

	public struct function beginSetup() output="false" hint="A new secret for the signed-in user, kept in their session until a code proves their app has it. { success, key, uri, message }." {
		var userId = currentUserId();
		var secret = "";
		if (userId lte 0) {
			return { "success": false, "message": "Please sign in again." };
		}
		if (isOn(userId)) {
			return { "success": false, "message": "Two-step sign-in is already on." };
		}
		secret = newSecret();
		session.twoStepSetup = { userId: userId, secret: secret, expires: dateAdd("n", 30, now()) };
		return { "success": true, "key": groupedKey(secret), "uri": setupUri(secret, session.userName), "message": "" };
	}

	private string function newSecret() output="false" hint="160 random bits in base32, as the standard suggests: from the server's secure random source." {
		return base32Encode(left(binaryEncode(binaryDecode(generateSecretKey("AES"), "base64"), "hex") & binaryEncode(binaryDecode(generateSecretKey("AES"), "base64"), "hex"), 40));
	}

	private string function groupedKey(required string secret) output="false" hint="Groups of four, easier to type into an app by hand." {
		return trim(reReplace(arguments.secret, "(.{4})", "\1 ", "all"));
	}

	private string function setupUri(required string secret, required string userName) output="false" hint="What the QR code holds: the otpauth:// address authenticator apps read." {
		return "otpauth://totp/" & encodeForUrl(application.BlogDbObj.getBlogTitle() & ":" & arguments.userName) & "?secret=" & arguments.secret & "&issuer=" & encodeForUrl(application.BlogDbObj.getBlogTitle()) & "&digits=" & variables.digits & "&period=" & variables.stepSeconds;
	}

	private void function saveSecret(required numeric userId, required string secret, required numeric step) output="false" hint="Turns it on for a user: the secret (encrypted), with the step that proved it so that code can't be used again." {
		ensureTables();
		queryExecute("DELETE FROM UserTwoStep WHERE BlogRef = :blogId AND UserRef = :userId", keys(arguments.userId));
		queryExecute("INSERT INTO UserTwoStep (BlogRef, UserRef, Secret, Created, LastUsedStep, WrongCount) VALUES (:blogId, :userId, :secret, :now, :step, 0)",
			withKeys(arguments.userId, {
				secret = { value = variables.signIn.encryptText(arguments.secret), cfsqltype = "cf_sql_varchar" },
				now = { value = now(), cfsqltype = "cf_sql_timestamp" },
				step = { value = arguments.step, cfsqltype = "cf_sql_bigint" } }));
		forgetDevicesFor(arguments.userId);
	}

	public struct function confirmSetup(required string code) output="false" hint="The first code from their app: turns two-step sign-in on. { success, message }." {
		var userId = currentUserId();
		var setup = session.twoStepSetup ?: {};
		var step = 0;
		if (userId lte 0) {
			return { "success": false, "message": "Please sign in again." };
		}
		if (structIsEmpty(setup) or setup.userId neq userId or dateCompare(now(), setup.expires) gt 0) {
			return { "success": false, "message": "The setup ran out of time. Please start again." };
		}
		step = matchingStep(setup.secret, arguments.code, 0);
		if (step eq 0) {
			return { "success": false, "message": "That code doesn't match. Check your authenticator app shows this blog, and type the code it shows now." };
		}
		saveSecret(userId, setup.secret, step);
		structDelete(session, "twoStepSetup");
		cflog(file="galaxieSignIn", type="information", text=(request.galaxieLogSite ?: "") & "Two-step sign-in turned on by #session.userName#.");
		return { "success": true, "message": "", "recoveryCodes": makeRecoveryCodes(userId) };
	}

	public struct function turnOff(required string code) output="false" hint="The signed-in user turns it off, with a code from their app. { success, message }." {
		var userId = currentUserId();
		var checked = {};
		if (userId lte 0) {
			return { "success": false, "message": "Please sign in again." };
		}
		if (isRequired(session.userName)) {
			return { "success": false, "message": "The blog requires two-step sign-in for you, so it can't be turned off. An Administrator can change that in Sign-in Options." };
		}
		checked = checkCode(userId, arguments.code);
		if (not checked.success) {
			return checked;
		}
		removeAll(userId);
		cflog(file="galaxieSignIn", type="information", text=(request.galaxieLogSite ?: "") & "Two-step sign-in turned off by #session.userName#.");
		return { "success": true, "message": "" };
	}

	public struct function adminTurnOff(required numeric userId) output="false" hint="An Administrator turns it off for someone else (a lost phone and no recovery codes). The caller checks the Administrator role. Not for their own user: that takes a code. { success, message }." {
		var own = currentUserId();
		if (own lte 0) {
			return { "success": false, "message": "Please sign in again." };
		}
		if (arguments.userId eq own) {
			return { "success": false, "message": "To turn off your own two-step sign-in, use your User Profile: it asks for a code." };
		}
		if (not isOn(arguments.userId) and not hasPasskeys(arguments.userId)) {
			return { "success": false, "message": "Two-step sign-in is already off for this user." };
		}
		removeAll(arguments.userId);
		// A lost phone or laptop: their passkeys go too (step 9).
		passkeyService().removeAllFor("user", arguments.userId);
		cflog(file="galaxieSignIn", type="warning", text=(request.galaxieLogSite ?: "") & "Two-step sign-in turned off for user #arguments.userId# by #session.userName# (Administrator).");
		return { "success": true, "message": "" };
	}

	public struct function newRecoveryCodes(required string code) output="false" hint="The signed-in user replaces their recovery codes, with a code from their app (or a recovery code). The old ones stop working. { success, message, recoveryCodes }." {
		var userId = currentUserId();
		var checked = {};
		if (userId lte 0) {
			return { "success": false, "message": "Please sign in again." };
		}
		checked = checkCode(userId, arguments.code);
		if (not checked.success) {
			return checked;
		}
		cflog(file="galaxieSignIn", type="information", text=(request.galaxieLogSite ?: "") & "New two-step recovery codes made by #session.userName#.");
		return { "success": true, "message": "", "recoveryCodes": makeRecoveryCodes(userId) };
	}

	public struct function forgetDevices() output="false" hint="The signed-in user: every remembered device asks for a code again. { success, message }." {
		var userId = currentUserId();
		if (userId lte 0) {
			return { "success": false, "message": "Please sign in again." };
		}
		forgetDevicesFor(userId);
		cflog(file="galaxieSignIn", type="information", text=(request.galaxieLogSite ?: "") & "Remembered devices forgotten by #session.userName#.");
		return { "success": true, "message": "" };
	}

	/* ****************************************************************************************************************
		Signing in: the password was right, now the code
	***************************************************************************************************************** */

	public boolean function needsCode(required string userName) output="false" hint="After a right password: whether this user also needs a code. Never stops a sign-in if the check itself fails." {
		try {
			local.userId = val(application.blog.users.getUserIdByUserName(trim(arguments.userName)));
			// A browser they asked to remember skips the code (the password was still right).
			return (isOn(local.userId) or hasPasskeys(local.userId)) and not isRememberedDevice(local.userId);
		} catch (any cfcatch) {
			cflog(file="galaxieSignIn", type="error", text=(request.galaxieLogSite ?: "") & "Two-step check failed: #cfcatch.message#");
			return false;
		}
	}

	public void function startPending(required string userName, string method="password", boolean setup="false" hint="Required but not set up yet: they set it up now (stage setup, then codes) instead of typing a code (stage code).") output="false" hint="The password was right: hold the person at the code step. Nothing in the admin site opens until the code is right." {
		// Not signed in, whatever the session held before.
		session.loggedin = false;
		session.twoStepPending = {
			userName: trim(arguments.userName),
			userId: val(application.blog.users.getUserIdByUserName(trim(arguments.userName))),
			method: arguments.method,
			stage: arguments.setup ? "setup" : "code",
			secret: arguments.setup ? newSecret() : "",
			wrong: 0,
			recoveryCodes: [],
			// Setting it up takes longer than typing a code: finding the app, scanning, saving the codes.
			expires: dateAdd("n", arguments.setup ? 20 : variables.pendingMinutes, now())
		};
	}

	public string function pendingStage() output="false" hint="code, setup or codes; empty when nothing is pending." {
		if (not isPending()) {
			return "";
		}
		return session.twoStepPending.stage ?: "code";
	}

	public struct function getPendingSetup() output="false" hint="For the sign-in page's setup stage: { key, uri }, or empty values when not at that stage." {
		if (pendingStage() neq "setup") {
			return { "key": "", "uri": "" };
		}
		return { "key": groupedKey(session.twoStepPending.secret), "uri": setupUri(session.twoStepPending.secret, session.twoStepPending.userName) };
	}

	public array function getPendingRecoveryCodes() output="false" hint="For the sign-in page's codes stage: the new recovery codes, shown once." {
		return pendingStage() eq "codes" ? session.twoStepPending.recoveryCodes : [];
	}

	public struct function finishPendingSetup(required string code) output="false" hint="The required setup at sign-in: the first code from their app turns it on and makes their recovery codes (stage codes). Not signed in yet. { success, message }." {
		var pending = {};
		var step = 0;
		if (pendingStage() neq "setup") {
			return { "success": false, "message": "That took too long. Please sign in again." };
		}
		pending = session.twoStepPending;
		step = matchingStep(pending.secret, arguments.code, 0);
		if (step eq 0) {
			// No row yet to count wrong codes in: the session counts them, and 5 start the sign-in over.
			pending.wrong = val(pending.wrong) + 1;
			if (pending.wrong gte variables.maxWrong) {
				cancelPending();
				return { "success": false, "message": "Too many wrong codes. Please sign in again." };
			}
			return { "success": false, "message": "That code doesn't match. Check your authenticator app shows this blog, and type the code it shows now." };
		}
		saveSecret(pending.userId, pending.secret, step);
		pending.secret = "";
		pending.recoveryCodes = makeRecoveryCodes(pending.userId);
		pending.stage = "codes";
		pending.expires = dateAdd("n", 20, now());
		cflog(file="galaxieSignIn", type="information", text=(request.galaxieLogSite ?: "") & "Two-step sign-in set up at sign-in by #pending.userName# (required by the blog).");
		return { "success": true, "message": "" };
	}

	public struct function finishPendingCodes() output="false" hint="The required setup's last step: they've seen their recovery codes, so sign them in. { success, message }." {
		var pending = {};
		if (pendingStage() neq "codes") {
			return { "success": false, "message": "That took too long. Please sign in again." };
		}
		pending = session.twoStepPending;
		cancelPending();
		variables.signIn.startSession(pending.userName, pending.method);
		session.twoStepPassed = true;
		cflog(file="galaxieSignIn", type="information", text=(request.galaxieLogSite ?: "") & "#pending.userName# signed in after setting up two-step sign-in.");
		return { "success": true, "message": "" };
	}

	public boolean function isPending() output="false" hint="Whether this session is at the code step (and it hasn't run out)." {
		if (not structKeyExists(session, "twoStepPending") or not isStruct(session.twoStepPending)) {
			return false;
		}
		if (dateCompare(now(), session.twoStepPending.expires) gt 0) {
			structDelete(session, "twoStepPending");
			return false;
		}
		return true;
	}

	public void function cancelPending() output="false" {
		structDelete(session, "twoStepPending");
	}

	public struct function finishPending(required string code, boolean remember="false" hint="Don't ask again on this device") output="false" hint="The code step: the right code signs them in (SignIn.cfc startSession). { success, message }." {
		var pending = {};
		var checked = {};
		if (pendingStage() neq "code") {
			return { "success": false, "message": "That took too long. Please sign in again." };
		}
		pending = session.twoStepPending;
		checked = checkCode(pending.userId, arguments.code);
		if (not checked.success) {
			if (checked.paused ?: false) { cancelPending(); }
			return checked;
		}
		cancelPending();
		variables.signIn.startSession(pending.userName, pending.method);
		session.twoStepPassed = true;
		// Days 0 (Sign-in Options): the box isn't shown, and a remember sent anyway is ignored.
		arguments.remember = arguments.remember and deviceDays() gt 0;
		if (arguments.remember) {
			rememberDevice(pending.userId);
			// The passkey prompt (2026-12-10, roadmap: "Offer a passkey after two-step sign-in"): the admin home asks once.
			if (shouldOfferPasskey(pending.userId)) {
				session.offerPasskey = true;
			}
		}
		cflog(file="galaxieSignIn", type="information", text=(request.galaxieLogSite ?: "") & "#pending.userName# signed in with a two-step code#structKeyExists(checked, 'recovery') ? ' (a recovery code)' : ''##arguments.remember ? ', this device remembered for ' & deviceDays() & ' days' : ''#.");
		return { "success": true, "message": "" };
	}

	/* ****************************************************************************************************************
		Checking a code
	***************************************************************************************************************** */

	private struct function checkCode(required numeric userId, required string code) output="false" hint="A code for a user who has it on: each code works once; 5 wrong in a row pause it for 15 minutes. { success, paused, message }." {
		var row = getRow(arguments.userId);
		var secret = "";
		var step = 0;
		var wrong = 0;
		if (not row.recordCount) {
			return { "success": false, "paused": false, "message": "Two-step sign-in isn't on for this user." };
		}
		if (isDate(row.PausedUntil) and dateCompare(now(), row.PausedUntil) lt 0) {
			return { "success": false, "paused": true, "message": "Too many wrong codes. Please wait 15 minutes, then sign in again." };
		}
		secret = variables.signIn.decryptText(row.Secret);
		if (not len(secret)) {
			cflog(file="galaxieSignIn", type="error", text=(request.galaxieLogSite ?: "") & "Two-step secret for user #arguments.userId# can't be read (was galaxie.ini.cfm replaced?).");
			return { "success": false, "paused": false, "message": "The code can't be checked on this server. Ask an administrator for help." };
		}
		// 10 digits: a recovery code, which works once. Otherwise a code from the app.
		if (len(reReplace(arguments.code, "[^0-9]", "", "all")) eq 10) {
			if (useRecoveryCode(arguments.userId, reReplace(arguments.code, "[^0-9]", "", "all"))) {
				queryExecute("UPDATE UserTwoStep SET WrongCount = 0, PausedUntil = NULL WHERE BlogRef = :blogId AND UserRef = :userId", keys(arguments.userId));
				return { "success": true, "paused": false, "recovery": true, "message": "" };
			}
		} else {
			step = matchingStep(secret, arguments.code, val(row.LastUsedStep));
			if (step gt 0) {
				queryExecute("UPDATE UserTwoStep SET LastUsedStep = :step, WrongCount = 0, PausedUntil = NULL WHERE BlogRef = :blogId AND UserRef = :userId",
					withKeys(arguments.userId, { step = { value = step, cfsqltype = "cf_sql_bigint" } }));
				return { "success": true, "paused": false, "message": "" };
			}
		}
		wrong = val(row.WrongCount) + 1;
		if (wrong gte variables.maxWrong) {
			queryExecute("UPDATE UserTwoStep SET WrongCount = 0, PausedUntil = :until WHERE BlogRef = :blogId AND UserRef = :userId",
				withKeys(arguments.userId, { until = { value = dateAdd("n", variables.pauseMinutes, now()), cfsqltype = "cf_sql_timestamp" } }));
			cflog(file="galaxieSignIn", type="warning", text=(request.galaxieLogSite ?: "") & "Two-step sign-in paused for 15 minutes after #variables.maxWrong# wrong codes: user #arguments.userId#, #cgi.remote_addr#.");
			return { "success": false, "paused": true, "message": "Too many wrong codes. Please wait 15 minutes, then sign in again." };
		}
		queryExecute("UPDATE UserTwoStep SET WrongCount = :wrong WHERE BlogRef = :blogId AND UserRef = :userId",
			withKeys(arguments.userId, { wrong = { value = wrong, cfsqltype = "cf_sql_integer" } }));
		return { "success": false, "paused": false, "message": "That code doesn't match. Type the code your authenticator app shows now." };
	}

	private numeric function matchingStep(required string secret hint="Base32", required string code, required numeric lastUsedStep) output="false" hint="The 30-second step the code belongs to (now, or one either side), or 0. A step at or before lastUsedStep doesn't count: each code works once." {
		var typed = reReplace(arguments.code, "[^0-9]", "", "all");
		var key = base32Decode(arguments.secret);
		var nowStep = int(createObject("java", "java.lang.System").currentTimeMillis() / 1000 / variables.stepSeconds);
		var offset = 0;
		var match = 0;
		if (len(typed) neq variables.digits) {
			return 0;
		}
		// Every step is checked, so the time taken doesn't tell which one matched.
		for (offset = -1; offset <= 1; offset++) {
			if (nowStep + offset gt arguments.lastUsedStep and codeAt(key, nowStep + offset, variables.digits) eq typed) {
				match = nowStep + offset;
			}
		}
		return match;
	}

	public string function codeAt(required any key hint="The secret's bytes", required numeric counter, numeric digits="6") output="false" hint="The code for one step (RFC 4226 HOTP with HMAC-SHA1, the counter being the 30-second step). Public for the self-test." {
		var mac = createObject("java", "javax.crypto.Mac").getInstance("HmacSHA1");
		var hex = "";
		var offset = 0;
		var value = 0;
		mac.init(createObject("java", "javax.crypto.spec.SecretKeySpec").init(arguments.key, "HmacSHA1"));
		hex = binaryEncode(mac.doFinal(createObject("java", "java.nio.ByteBuffer").allocate(8).putLong(javacast("long", arguments.counter)).array()), "hex");
		// Dynamic truncation: the last byte's low 4 bits pick where to read 4 bytes, top bit dropped.
		offset = bitAnd(inputBaseN(right(hex, 1), 16), 15);
		value = bitAnd(inputBaseN(mid(hex, offset * 2 + 1, 2), 16), 127) * 16777216
			+ inputBaseN(mid(hex, offset * 2 + 3, 2), 16) * 65536
			+ inputBaseN(mid(hex, offset * 2 + 5, 2), 16) * 256
			+ inputBaseN(mid(hex, offset * 2 + 7, 2), 16);
		return right(repeatString("0", arguments.digits) & (value mod (10 ^ arguments.digits)), arguments.digits);
	}

	public struct function selfTest() output="false" hint="The RFC 6238 test codes (SHA-1, 8 digits): proves the math on this engine. { success, results }." {
		var key = charsetDecode("12345678901234567890", "us-ascii");
		var tests = [ [59, "94287082"], [1111111109, "07081804"], [1111111111, "14050471"], [1234567890, "89005924"], [2000000000, "69279037"], [20000000000, "65353130"] ];
		var t = [];
		var results = [];
		var ok = true;
		var got = "";
		for (t in tests) {
			got = codeAt(key, int(t[1] / 30), 8);
			arrayAppend(results, t[1] & ": " & got & (got eq t[2] ? " OK" : " WRONG, expected " & t[2]));
			if (got neq t[2]) { ok = false; }
		}
		// And base32 both ways.
		got = base32Encode(binaryEncode(key, "hex"));
		arrayAppend(results, "base32: " & got & (got eq "GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ" ? " OK" : " WRONG"));
		if (got neq "GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ" or binaryEncode(base32Decode(got), "hex") neq binaryEncode(key, "hex")) { ok = false; }
		return { "success": ok, "results": results };
	}

	/* ****************************************************************************************************************
		Recovery codes and remembered devices (step 2). Both are kept only as keyed hashes (SignIn.cfc keyedHash).
	***************************************************************************************************************** */

	private array function makeRecoveryCodes(required numeric userId) output="false" hint="Replaces the user's recovery codes with new ones and returns them as shown to the user (12345-67890). They're never shown again." {
		var random = createObject("java", "java.security.SecureRandom").init();
		var codes = [];
		var digits = "";
		var i = 0;
		queryExecute("DELETE FROM UserRecoveryCode WHERE BlogRef = :blogId AND UserRef = :userId", keys(arguments.userId));
		for (i = 1; i <= variables.recoveryCount; i++) {
			digits = numberFormat(random.nextInt(javacast("int", 100000)), "00000") & numberFormat(random.nextInt(javacast("int", 100000)), "00000");
			queryExecute("INSERT INTO UserRecoveryCode (BlogRef, UserRef, CodeHash, Created) VALUES (:blogId, :userId, :codeHash, :now)",
				withKeys(arguments.userId, {
					codeHash = { value = recoveryHash(arguments.userId, digits), cfsqltype = "cf_sql_varchar" },
					now = { value = now(), cfsqltype = "cf_sql_timestamp" } }));
			arrayAppend(codes, left(digits, 5) & "-" & right(digits, 5));
		}
		return codes;
	}

	private boolean function useRecoveryCode(required numeric userId, required string digits) output="false" hint="Uses up one recovery code, if it's one of theirs and not used yet." {
		var found = queryExecute("SELECT UserRecoveryCodeId FROM UserRecoveryCode WHERE BlogRef = :blogId AND UserRef = :userId AND CodeHash = :codeHash AND Used IS NULL",
			withKeys(arguments.userId, { codeHash = { value = recoveryHash(arguments.userId, arguments.digits), cfsqltype = "cf_sql_varchar" } }));
		var remaining = 0;
		if (not found.recordCount) {
			return false;
		}
		queryExecute("UPDATE UserRecoveryCode SET Used = :now WHERE UserRecoveryCodeId = :id",
			{ now = { value = now(), cfsqltype = "cf_sql_timestamp" }, id = { value = found.UserRecoveryCodeId, cfsqltype = "cf_sql_integer" } });
		remaining = val(queryExecute("SELECT COUNT(*) AS Total FROM UserRecoveryCode WHERE BlogRef = :blogId AND UserRef = :userId AND Used IS NULL", keys(arguments.userId)).Total);
		cflog(file="galaxieSignIn", type="warning", text=(request.galaxieLogSite ?: "") & "Two-step recovery code used: user #arguments.userId#, #remaining# left, #cgi.remote_addr#.");
		return true;
	}

	private string function recoveryHash(required numeric userId, required string digits) output="false" {
		return variables.signIn.keyedHash("recovery:" & application.BlogDbObj.getBlogId() & ":" & arguments.userId & ":" & arguments.digits);
	}

	private void function rememberDevice(required numeric userId) output="false" hint="Don't ask again on this device: a random token in a cookie, its hash in UserTrustedDevice. The path ends in a slash: baseUrl is empty for a blog at the root, and a cookie with no path only goes back to the folder that set it." {
		// 256 random bits as 64 hex characters (an AES key is 128 bits on Adobe and 256 on Lucee, so two, cut to 64).
		var token = left(lCase(binaryEncode(binaryDecode(generateSecretKey("AES"), "base64"), "hex") & binaryEncode(binaryDecode(generateSecretKey("AES"), "base64"), "hex")), 64);
		queryExecute("INSERT INTO UserTrustedDevice (BlogRef, UserRef, TokenHash, Browser, Created, LastUsed, Expires) VALUES (:blogId, :userId, :tokenHash, :browser, :now, :now, :expires)",
			withKeys(arguments.userId, {
				tokenHash = { value = deviceHash(token), cfsqltype = "cf_sql_varchar" },
				browser = { value = left(cgi.http_user_agent, 255), cfsqltype = "cf_sql_varchar" },
				now = { value = now(), cfsqltype = "cf_sql_timestamp" },
				expires = { value = dateAdd("d", deviceDays(), now()), cfsqltype = "cf_sql_timestamp" } }));
		cookie[variables.deviceCookie] = { value = token, path = application.baseUrl & "/", expires = deviceDays(), httpOnly = true, secure = isHttps() };
	}

	private boolean function isRememberedDevice(required numeric userId) output="false" hint="Whether this browser's cookie is one of this user's remembered devices and hasn't run out." {
		var token = structKeyExists(cookie, variables.deviceCookie) ? cookie[variables.deviceCookie] : "";
		var found = "";
		if (not reFind("^[0-9a-f]{64}$", token) or deviceDays() eq 0) {
			return false;
		}
		// Remembered since no longer than the setting's days, too: shortening it in Sign-in Options takes effect at once.
		found = queryExecute("SELECT UserTrustedDeviceId FROM UserTrustedDevice WHERE BlogRef = :blogId AND UserRef = :userId AND TokenHash = :tokenHash AND Expires > :now AND Created > :since",
			withKeys(arguments.userId, {
				tokenHash = { value = deviceHash(token), cfsqltype = "cf_sql_varchar" },
				now = { value = now(), cfsqltype = "cf_sql_timestamp" },
				since = { value = dateAdd("d", -deviceDays(), now()), cfsqltype = "cf_sql_timestamp" } }));
		if (not found.recordCount) {
			return false;
		}
		queryExecute("UPDATE UserTrustedDevice SET LastUsed = :now WHERE UserTrustedDeviceId = :id",
			{ now = { value = now(), cfsqltype = "cf_sql_timestamp" }, id = { value = found.UserTrustedDeviceId, cfsqltype = "cf_sql_integer" } });
		return true;
	}

	private string function deviceHash(required string token) output="false" {
		return variables.signIn.keyedHash("device:" & application.BlogDbObj.getBlogId() & ":" & arguments.token);
	}

	private void function forgetDevicesFor(required numeric userId) output="false" hint="Every remembered device of this user asks for a code again, and this browser's cookie goes." {
		queryExecute("DELETE FROM UserTrustedDevice WHERE BlogRef = :blogId AND UserRef = :userId", keys(arguments.userId));
		if (structKeyExists(cookie, variables.deviceCookie)) {
			cookie[variables.deviceCookie] = { value = "", path = application.baseUrl & "/", expires = "now" };
		}
	}

	private void function removeAll(required numeric userId) output="false" hint="Turns it off: the secret, the recovery codes and the remembered devices." {
		queryExecute("DELETE FROM UserTwoStep WHERE BlogRef = :blogId AND UserRef = :userId", keys(arguments.userId));
		queryExecute("DELETE FROM UserRecoveryCode WHERE BlogRef = :blogId AND UserRef = :userId", keys(arguments.userId));
		queryExecute("DELETE FROM UserTrustedDevice WHERE BlogRef = :blogId AND UserRef = :userId", keys(arguments.userId));
	}

	private boolean function isHttps() output="false" {
		return cgi.https eq "on" or cgi.server_port_secure eq 1 or (structKeyExists(cgi, "http_x_forwarded_proto") and cgi.http_x_forwarded_proto eq "https");
	}

	/* ****************************************************************************************************************
		The pieces
	***************************************************************************************************************** */

	private string function base32Encode(required string hex) output="false" hint="Hex in, base32 out (no padding: the secret is a whole number of 5-bit groups)." {
		var bits = "";
		var i = 0;
		var out = "";
		for (i = 1; i <= len(arguments.hex); i++) {
			bits &= right("0000" & formatBaseN(inputBaseN(mid(arguments.hex, i, 1), 16), 2), 4);
		}
		for (i = 1; i <= len(bits); i += 5) {
			out &= mid(variables.base32Alphabet, inputBaseN(left(mid(bits, i, 5) & "00000", 5), 2) + 1, 1);
		}
		return out;
	}

	private any function base32Decode(required string text) output="false" hint="Base32 in (spaces and case ignored), bytes out." {
		var clean = uCase(reReplace(arguments.text, "[\s=-]", "", "all"));
		var bits = "";
		var hex = "";
		var i = 0;
		var position = 0;
		for (i = 1; i <= len(clean); i++) {
			position = find(mid(clean, i, 1), variables.base32Alphabet);
			if (position eq 0) { throw(message="Not a base32 key."); }
			bits &= right("00000" & formatBaseN(position - 1, 2), 5);
		}
		for (i = 1; i <= len(bits) - 7; i += 8) {
			hex &= right("0" & formatBaseN(inputBaseN(mid(bits, i, 8), 2), 16), 2);
		}
		return binaryDecode(hex, "hex");
	}

	private numeric function currentUserId() output="false" hint="The signed-in admin user, or 0." {
		if (not application.Udf.isLoggedIn() or not len(session.userName ?: "")) {
			return 0;
		}
		return val(application.blog.users.getUserIdByUserName(session.userName));
	}

	private query function getRow(required numeric userId) output="false" {
		ensureTables();
		return queryExecute("SELECT Secret, Created, LastUsedStep, WrongCount, PausedUntil FROM UserTwoStep WHERE BlogRef = :blogId AND UserRef = :userId", keys(arguments.userId));
	}

	private struct function keys(required numeric userId) output="false" {
		return { blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" }, userId = { value = arguments.userId, cfsqltype = "cf_sql_integer" } };
	}

	private struct function withKeys(required numeric userId, required struct more) output="false" hint="keys() plus more query parameters." {
		var params = keys(arguments.userId);
		structAppend(params, arguments.more);
		return params;
	}

	private void function ensureTables() output="false" hint="Creates UserTwoStep the first time it's needed, once per application start." {
		var updater = "";
		// _2: step 2's tables, so a blog that already made UserTwoStep makes them too without a restart.
		if (structKeyExists(application, "twoStepTablesReady_2")) {
			return;
		}
		lock name="galaxieTwoStepTables_#application.applicationName#" type="exclusive" timeout="30" {
			if (not structKeyExists(application, "twoStepTablesReady_2")) {
				updater = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".models.DatabaseUpdater" : "models.DatabaseUpdater").init(application.rootDirectoryPath, application.blogIniPath);
				if (not len(application.databaseType ?: "")) {
					application.databaseType = getProfileString(application.blogIniPath, "default", "databaseType");
				}
				updater.createTableIfMissing("UserTwoStep", {
					sqlServer: "CREATE TABLE UserTwoStep (UserTwoStepId INT IDENTITY(1,1) NOT NULL PRIMARY KEY, BlogRef INT NOT NULL, UserRef INT NOT NULL, Secret NVARCHAR(500) NOT NULL, Created DATETIME NOT NULL, LastUsedStep BIGINT NULL, WrongCount INT NULL, PausedUntil DATETIME NULL)",
					mySql: "CREATE TABLE UserTwoStep (UserTwoStepId INT NOT NULL AUTO_INCREMENT PRIMARY KEY, BlogRef INT NOT NULL, UserRef INT NOT NULL, Secret VARCHAR(500) NOT NULL, Created DATETIME NOT NULL, LastUsedStep BIGINT NULL, WrongCount INT NULL, PausedUntil DATETIME NULL) DEFAULT CHARSET=utf8mb4",
					postgre: "CREATE TABLE UserTwoStep (UserTwoStepId SERIAL PRIMARY KEY, BlogRef INT NOT NULL, UserRef INT NOT NULL, Secret VARCHAR(500) NOT NULL, Created TIMESTAMP NOT NULL, LastUsedStep BIGINT NULL, WrongCount INT NULL, PausedUntil TIMESTAMP NULL)"
				});
				updater.createTableIfMissing("UserRecoveryCode", {
					sqlServer: "CREATE TABLE UserRecoveryCode (UserRecoveryCodeId INT IDENTITY(1,1) NOT NULL PRIMARY KEY, BlogRef INT NOT NULL, UserRef INT NOT NULL, CodeHash NVARCHAR(128) NOT NULL, Created DATETIME NOT NULL, Used DATETIME NULL)",
					mySql: "CREATE TABLE UserRecoveryCode (UserRecoveryCodeId INT NOT NULL AUTO_INCREMENT PRIMARY KEY, BlogRef INT NOT NULL, UserRef INT NOT NULL, CodeHash VARCHAR(128) NOT NULL, Created DATETIME NOT NULL, Used DATETIME NULL) DEFAULT CHARSET=utf8mb4",
					postgre: "CREATE TABLE UserRecoveryCode (UserRecoveryCodeId SERIAL PRIMARY KEY, BlogRef INT NOT NULL, UserRef INT NOT NULL, CodeHash VARCHAR(128) NOT NULL, Created TIMESTAMP NOT NULL, Used TIMESTAMP NULL)"
				});
				updater.createTableIfMissing("UserTrustedDevice", {
					sqlServer: "CREATE TABLE UserTrustedDevice (UserTrustedDeviceId INT IDENTITY(1,1) NOT NULL PRIMARY KEY, BlogRef INT NOT NULL, UserRef INT NOT NULL, TokenHash NVARCHAR(128) NOT NULL, Browser NVARCHAR(255) NULL, Created DATETIME NOT NULL, LastUsed DATETIME NULL, Expires DATETIME NOT NULL)",
					mySql: "CREATE TABLE UserTrustedDevice (UserTrustedDeviceId INT NOT NULL AUTO_INCREMENT PRIMARY KEY, BlogRef INT NOT NULL, UserRef INT NOT NULL, TokenHash VARCHAR(128) NOT NULL, Browser VARCHAR(255) NULL, Created DATETIME NOT NULL, LastUsed DATETIME NULL, Expires DATETIME NOT NULL) DEFAULT CHARSET=utf8mb4",
					postgre: "CREATE TABLE UserTrustedDevice (UserTrustedDeviceId SERIAL PRIMARY KEY, BlogRef INT NOT NULL, UserRef INT NOT NULL, TokenHash VARCHAR(128) NOT NULL, Browser VARCHAR(255) NULL, Created TIMESTAMP NOT NULL, LastUsed TIMESTAMP NULL, Expires TIMESTAMP NOT NULL)"
				});
				application.twoStepTablesReady_2 = true;
			}
		}
	}

}
