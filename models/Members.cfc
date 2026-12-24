component displayName="Members" output="false" hint="Member accounts (2026-10-15): visitors sign in with a one-time link emailed to them - no passwords - and get their own account. Created once as application.members in Application.cfc. Entities: MemberSetting, BlogMember, MemberLoginToken, MemberRememberToken (models/entities). Remote calls: ProxyController.cfc's member* methods; the visitor side is assets/js/members.js. See doc/aiDraftArticles/memberAccountsDesign.cfm." {

// 2026-11-21: converted from tags to script (no change in what it does).
//
// Members are NOT admin users. Nothing here touches the admin login (cflogin, session roles, the Users table): a member
// session lives only in session.galaxieMember, and the admin site never reads it. A member can't reach an admin window.
//
// Every write is inside a cftransaction: the application sets ormsettings.flushAtRequestEnd = false, so an entity change
// made outside a transaction (without ormFlush) would never reach the database.
//
// Tokens (the emailed sign-in link and the 'Keep me signed in' cookie) are long random values; only their SHA-256 hash
// is stored, so a copy of the database can't be used to sign in.

public any function init() output="false" {
	// How long an emailed sign-in link works.
	variables.linkMinutes = 15;
	// Sign-in emails allowed in 15 minutes, per address and per visitor IP address, so the form can't flood an inbox.
	variables.perEmailLimit = 3;
	variables.perIpLimit = 10;
	variables.settingsCache = {};
	return this;
}

//  ********************************************************************************************************************
// 	Settings (Blog Options > Member Accounts)
// *********************************************************************************************************************

public struct function getSettings() output="false" hint="{ enabled, rememberDays }" {
	var entity = loadSettingsEntity();
	var settings = { enabled: false, rememberDays: 30 };
	if (not isNull(entity)) {
		settings.enabled = isTrue(entity.getEnabled(), false);
		settings.rememberDays = val(valueOrEmpty(entity.getRememberDays())) gt 0 ? val(entity.getRememberDays()) : 30;
	}
	return settings;
}

public boolean function isEnabled() output="false" hint="Whether visitors can use member accounts: switched on in Blog Options AND the blog's email address filled in (2026-10-17). Sign-in links are emailed, and without the blog's email address utils.cfc mail() stops the whole request, so until it's filled in there's no Sign in link and no invitation in confirmation emails. Blog Options and Members say so (canSendEmail)." {
	return cachedSettings().enabled and canSendEmail();
}

public boolean function canSendEmail() output="false" hint="Whether the blog's email address (Blog Settings) is filled in, which every email the blog sends needs." {
	return len(trim(application.BlogDbObj.getBlogEmail())) gt 0;
}

public struct function saveSettings(required boolean enabled, required rememberDays) output="false" hint="Returns { success, errors[] }." {
	var result = { success: false, errors: [] };
	var entity = "";
	if (not isNumeric(arguments.rememberDays) or int(arguments.rememberDays) lt 1 or int(arguments.rememberDays) gt 365) {
		arrayAppend(result.errors, "Keep members signed in for 1 to 365 days.");
		return result;
	}
	transaction {
		entity = loadSettingsEntity();
		if (isNull(entity)) {
			entity = entityNew("MemberSetting");
			entity.setBlogRef(javacast("int", application.BlogDbObj.getBlogId()));
			entity.setCreated(now());
		}
		entity.setEnabled(arguments.enabled);
		entity.setRememberDays(javacast("int", int(arguments.rememberDays)));
		entity.setUpdated(now());
		entitySave(entity);
	}
	variables.settingsCache = {};
	result.success = true;
	return result;
}

//  ********************************************************************************************************************
// 	Signing in with an emailed link
// *********************************************************************************************************************

public struct function requestSignIn(required string email, string returnUrl="" hint="The page the visitor asked from; the link brings them back to it.", string ipAddress="") output="false" hint="Emails a one-time sign-in link. Returns { success, message }. The message is the same whether or not the address has an account, so the form can't be used to find out who does." {
	var result = { success: false, message: "" };
	var address = lCase(trim(arguments.email));
	var token = "";
	var link = "";
	var entity = "";
	var member = "";
	if (not isEnabled()) {
		result.message = application.blog.t("signin.error.unavailable");
		return result;
	}
	if (not len(address) or len(address) gt 255 or not isValid("email", address)) {
		result.message = application.blog.t("signin.error.email");
		return result;
	}
	if (not allowRequest(address, arguments.ipAddress)) {
		result.message = application.blog.t("signin.error.tooMany");
		return result;
	}
	result.success = true;
	result.message = application.blog.t("signin.error.sentMinutes", { minutes: variables.linkMinutes });
	// A blocked member gets the same reply but no email.
	member = findMemberByEmail(address);
	if (isStruct(member) and member.status eq "blocked") {
		return result;
	}
	token = newToken();
	transaction {
		removeOldLoginTokens();
		entity = entityNew("MemberLoginToken");
		entity.setBlogRef(javacast("int", application.BlogDbObj.getBlogId()));
		entity.setTokenHash(hashToken(token));
		entity.setEmail(address);
		entity.setPurpose("signIn");
		entity.setExpires(dateAdd("n", variables.linkMinutes, now()));
		entity.setUsed(false);
		entity.setRequestIp(left(arguments.ipAddress, 64));
		entity.setCreated(now());
		entitySave(entity);
	}
	link = signInLink(token, arguments.returnUrl);
	try {
		sendSignInEmail(address, link);
	} catch (any cfcatch) {
		cflog(file="galaxieMembers", type="error", text=(request.galaxieLogSite ?: "") & "The sign-in email couldn't be sent: #cfcatch.message#");
		result.success = false;
		result.message = application.blog.t("signin.error.notSent");
	}
	return result;
}

public struct function completeSignIn(required string token, boolean remember="false", string userAgent="") output="false" hint="Uses an emailed sign-in token: signs the visitor in (making their account on the first sign-in). Returns { success, message, member }." {
	var result = { success: false, message: application.blog.t("signin.error.expired"), member: {} };
	var found = [];
	var loginToken = "";
	var address = "";
	var entity = "";
	if (not isEnabled() or not reFind("^[a-f0-9]{64}$", arguments.token)) {
		return result;
	}
	transaction {
		found = ormExecuteQuery("FROM MemberLoginToken WHERE BlogRef = :blogId AND TokenHash = :tokenHash AND Purpose = 'signIn'", { blogId = javacast("int", application.BlogDbObj.getBlogId()), tokenHash = hashToken(arguments.token) });
		if (not arrayLen(found)) {
			transactionRollback();
			return result;
		}
		loginToken = found[1];
		if (isTrue(loginToken.getUsed(), true) or dateCompare(loginToken.getExpires(), now()) lt 0) {
			transactionRollback();
			return result;
		}
		// Used once, even if what follows fails.
		loginToken.setUsed(true);
		entitySave(loginToken);
		address = loginToken.getEmail();
		found = ormExecuteQuery("FROM BlogMember WHERE BlogRef = :blogId AND Email = :email", { blogId = javacast("int", application.BlogDbObj.getBlogId()), email = address });
		if (arrayLen(found)) {
			entity = found[1];
		} else {
			entity = entityNew("BlogMember");
			entity.setBlogRef(javacast("int", application.BlogDbObj.getBlogId()));
			entity.setEmail(address);
			entity.setName("");
			entity.setPhone("");
			entity.setTimeZone("");
			entity.setStatus("active");
			entity.setCreated(now());
		}
		if (valueOrEmpty(entity.getStatus()) eq "blocked") {
			entitySave(entity);
			result.message = application.blog.t("signin.error.blocked");
			return result;
		}
		// Clicking the link proves the address is theirs.
		entity.setEmailVerified(true);
		entity.setLastSeen(now());
		entitySave(entity);
	}
	startSession(entity);
	// Member details (2026-11-19): the emailed link proves the address.
	try {
		saveDetails(entity.getMemberId(), "Emailed link", { "email": valueOrEmpty(entity.getEmail()), "emailConfirmed": "yes", "signInMethod": "Emailed link" });
		if (structKeyExists(application, "memberGroups")) {application.memberGroups.applyRules(entity.getMemberId());}
		if (structKeyExists(application, "memberGroups")) {application.memberGroups.syncBookingGroups(valueOrEmpty(entity.getEmail()));}
	} catch (any cfcatch) {cflog(file="galaxieMembers", type="warning", text=(request.galaxieLogSite ?: "") & "Member details weren't saved: #cfcatch.message#");}
	// members.js says "You're signed in" on the page the emailed link opens: the Notification Log (2026-11-16).
	try {application.blog.getNotificationLog().addForMember(valueOrEmpty(entity.getName()), valueOrEmpty(entity.getEmail()), { "kind": "signedIn" });} catch (any cfcatch) {}
	if (arguments.remember) {
		setRememberCookie(entity.getMemberId(), arguments.userAgent);
	}
	// A Microsoft (etc.) account waiting for this link: clicking it proved the address, so link the account now (2026-11-15).
	linkWaitingAccount(hashToken(arguments.token), entity.getMemberId(), address);
	// The sign-in log (2026-10-17, owner), like the admin log for admin users.
	logSignIn(entity.getMemberId(), "Email link");
	result.success = true;
	result.message = "";
	result.member = getCurrentMember();
	return result;
}

public struct function signInWithAccount(required string provider hint="google, microsoft, oidc", required string providerLabel hint="For the sign-in log and messages, eg. Google.", required string subject hint="The service's own id for the person (sub).", string email="", boolean emailVerified="false" hint="Only true when the service is trusted to have checked the email.", string name="", boolean remember="false", string userAgent="", string pictureUrl="" hint="The person's picture at the service, copied once when the account is first linked and they have no picture (2026-11-15).", boolean confirmByEmail="false" hint="For a service whose email isn't trusted (Microsoft): the first time, email a one-time link to the address instead of refusing (2026-11-15).", string returnUrl="" hint="Where the emailed link brings them back to.", string ipAddress="" hint="For the limit on emailed links.", struct details={} hint="What the service said about the person (2026-11-19, member details): firstName, lastName, organization, roles, groups, username. saveDetails keeps only the details it knows.") output="false" hint="Signs a member in with an account they already have (Google, Microsoft...), after MemberSignIn.cfc has checked the service's answer. Finds them by that account, or links it to the member with the same verified email, or makes a new member. Returns { success, message }." {
	// Members only: nothing here reads or writes the admin users, roles or sessions.
	var result = { success: false, pending: false, message: "" };
	var alreadyLinked = false;
	var address = lCase(trim(arguments.email));
	var params = { blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" }, provider = { value = lCase(arguments.provider), cfsqltype = "cf_sql_varchar" }, subject = { value = arguments.subject, cfsqltype = "cf_sql_varchar" } };
	var linked = "";
	var found = [];
	var entity = "";
	var isNewLink = false;
	if (not isEnabled()) {
		result.message = application.blog.t("signin.error.unavailable");
		return result;
	}
	if (not len(arguments.subject) or len(arguments.subject) gt 255) {
		result.message = application.blog.t("signin.error.provider", { provider: arguments.providerLabel });
		return result;
	}
	ensureIdentityTable();
	// A service whose email isn't trusted (Microsoft), signing in for the first time: the address is proved with an emailed
	// link before anything is linked or made (requestAccountLink). Once linked, it signs straight in.
	if (arguments.confirmByEmail and not arguments.emailVerified) {
		linked = queryExecute("SELECT MemberRef FROM MemberIdentity WHERE BlogRef = :blogId AND Provider = :provider AND Subject = :subject", params);
		alreadyLinked = linked.recordCount and not isNull(entityLoadByPK("BlogMember", javacast("int", linked.MemberRef)));
		if (not alreadyLinked and len(address) and len(address) lte 255 and isValid("email", address)) {
			return requestAccountLink(arguments.provider, arguments.providerLabel, arguments.subject, address, arguments.returnUrl, arguments.ipAddress, arguments.name, arguments.details);
		}
	}
	transaction {
		linked = queryExecute("SELECT MemberRef FROM MemberIdentity WHERE BlogRef = :blogId AND Provider = :provider AND Subject = :subject", params);
		if (linked.recordCount) {
			// Signed in with this account before: it's theirs, whatever its email is now.
			entity = entityLoadByPK("BlogMember", javacast("int", linked.MemberRef));
			if (isNull(entity)) {
				// The member was deleted some other way: forget the link and treat this as a first sign-in.
				queryExecute("DELETE FROM MemberIdentity WHERE BlogRef = :blogId AND Provider = :provider AND Subject = :subject", params);
				entity = "";
			}
		}
		if (not isObject(entity)) {
			if (not len(address) or len(address) gt 255 or not isValid("email", address)) {
				transactionRollback();
				result.message = application.blog.t("signin.error.noEmail", { provider: arguments.providerLabel });
				return result;
			}
			// An email nobody checked could be anyone's: it neither makes a member nor links to one.
			if (not arguments.emailVerified) {
				transactionRollback();
				result.message = application.blog.t("signin.error.unconfirmedEmail", { provider: arguments.providerLabel, email: address });
				return result;
			}
			found = ormExecuteQuery("FROM BlogMember WHERE BlogRef = :blogId AND Email = :email", { blogId = javacast("int", application.BlogDbObj.getBlogId()), email = address });
			if (arrayLen(found)) {
				entity = found[1];
			} else {
				entity = entityNew("BlogMember");
				entity.setBlogRef(javacast("int", application.BlogDbObj.getBlogId()));
				entity.setEmail(address);
				entity.setName(left(arguments.name, 125));
				entity.setPhone("");
				entity.setTimeZone("");
				entity.setStatus("active");
				entity.setCreated(now());
			}
			isNewLink = true;
		}
		if (valueOrEmpty(entity.getStatus()) eq "blocked") {
			transactionRollback();
			result.message = application.blog.t("signin.error.blocked");
			return result;
		}
		if (isNewLink) {
			// The service checked the email, as clicking the emailed link would.
			entity.setEmailVerified(true);
		}
		if (not len(valueOrEmpty(entity.getName())) and len(arguments.name)) {
			entity.setName(left(arguments.name, 125));
		}
		entity.setLastSeen(now());
		entitySave(entity);
		ormFlush();
		params.memberId = { value = entity.getMemberId(), cfsqltype = "cf_sql_integer" };
		params.email = { value = left(address, 255), cfsqltype = "cf_sql_varchar" };
		params.now = { value = now(), cfsqltype = "cf_sql_timestamp" };
		if (isNewLink) {
			queryExecute("INSERT INTO MemberIdentity (BlogRef, MemberRef, Provider, Subject, Email, Created, LastUsed) VALUES (:blogId, :memberId, :provider, :subject, :email, :now, :now)", params);
		} else {
			queryExecute("UPDATE MemberIdentity SET LastUsed = :now WHERE BlogRef = :blogId AND Provider = :provider AND Subject = :subject", params);
		}
	}
	// Their picture at the service becomes their picture here, once: only when the account is first linked and they have none.
	// One they uploaded is never replaced, and one they removed doesn't come back at the next sign-in (owner 11-15).
	if (isNewLink and len(arguments.pictureUrl) and not len(getPicture(entity.getMemberId()))) {
		copyAccountPicture(entity.getMemberId(), arguments.pictureUrl, arguments.providerLabel);
	}
	startSession(entity);
	// Member details (2026-11-19): what the service said this time, so they're never older than the last sign-in.
	try {
		local.signInDetails = duplicate(arguments.details);
		local.signInDetails["email"] = valueOrEmpty(entity.getEmail());
		local.signInDetails["emailConfirmed"] = entity.getEmailVerified() eq true ? "yes" : "no";
		local.signInDetails["signInMethod"] = arguments.providerLabel;
		saveDetails(entity.getMemberId(), arguments.providerLabel, local.signInDetails);
		// Group rules (step 4): in or out of each group by what they just said.
		if (structKeyExists(application, "memberGroups")) {application.memberGroups.applyRules(entity.getMemberId());}
		// And the groups their bookings and event sign-ups give (step 7): someone who booked before they had an account gets them now.
		if (structKeyExists(application, "memberGroups")) {application.memberGroups.syncBookingGroups(valueOrEmpty(entity.getEmail()));}
	} catch (any cfcatch) {cflog(file="galaxieMembers", type="warning", text=(request.galaxieLogSite ?: "") & "Member details weren't saved: #cfcatch.message#");}
	// "You're signed in" on the page they come back to (2026-11-16, owner): memberStatus says it once. Not for a device that was
	// kept signed in (readRememberCookie): only when they've just signed in. The emailed link's page says it itself (members.js).
	session.galaxieMemberWelcome = true;
	try {application.blog.getNotificationLog().addForMember(valueOrEmpty(entity.getName()), valueOrEmpty(entity.getEmail()), { "kind": "signedIn" });} catch (any cfcatch) {}
	if (arguments.remember) {
		setRememberCookie(entity.getMemberId(), arguments.userAgent);
	}
	logSignIn(entity.getMemberId(), arguments.providerLabel);
	result.success = true;
	return result;
}

//  ********************************************************************************************************************
// 	Confirm by email (2026-11-15): Microsoft doesn't promise that an account's email belongs to the person, so the first time a
// 	Microsoft account signs in, the blog emails a normal one-time sign-in link to that address. The account waits in
// 	MemberIdentityWaiting, keyed by that link. Using the link (completeSignIn) proves the address and links the account; an
// 	unused link links nothing and is forgotten after a day.
// *********************************************************************************************************************

private void function ensureWaitingTable() output="false" hint="Creates the MemberIdentityWaiting table if it isn't there yet, once per application start." {
	var updaterPath = "";
	var updater = "";
	if (structKeyExists(variables, "waitingTableReady")) {
		return;
	}
	updaterPath = len(application.baseProxyUrl) ? application.baseComponentPath & ".models.DatabaseUpdater" : "models.DatabaseUpdater";
	updater = createObject("component", updaterPath).init(application.rootDirectoryPath, application.blogIniPath);
	if (not len(application.databaseType ?: "")) {
		application.databaseType = getProfileString(application.blogIniPath, "default", "databaseType");
	}
	updater.createTableIfMissing("MemberIdentityWaiting", {
		sqlServer: "CREATE TABLE MemberIdentityWaiting (MemberIdentityWaitingId INT IDENTITY(1,1) NOT NULL PRIMARY KEY, BlogRef INT NOT NULL, TokenHash NVARCHAR(64) NOT NULL, Provider NVARCHAR(30) NOT NULL, Subject NVARCHAR(255) NOT NULL, Email NVARCHAR(255) NOT NULL, Name NVARCHAR(125) NULL, Created DATETIME NOT NULL)",
		mySql: "CREATE TABLE MemberIdentityWaiting (MemberIdentityWaitingId INT NOT NULL AUTO_INCREMENT PRIMARY KEY, BlogRef INT NOT NULL, TokenHash VARCHAR(64) NOT NULL, Provider VARCHAR(30) NOT NULL, Subject VARCHAR(255) NOT NULL, Email VARCHAR(255) NOT NULL, Name VARCHAR(125) NULL, Created DATETIME NOT NULL) DEFAULT CHARSET=utf8mb4",
		postgre: "CREATE TABLE MemberIdentityWaiting (MemberIdentityWaitingId SERIAL PRIMARY KEY, BlogRef INT NOT NULL, TokenHash VARCHAR(64) NOT NULL, Provider VARCHAR(30) NOT NULL, Subject VARCHAR(255) NOT NULL, Email VARCHAR(255) NOT NULL, Name VARCHAR(125) NULL, Created TIMESTAMP NOT NULL)"
	});
	// What the service said about them, so a work account's groups count from the first time (2026-12-17). Forgotten with the row.
	updater.ensureColumns("MemberIdentityWaiting", [ { name: "Details", length: 4000 } ]);
	variables.waitingDetails = updater.unlimitColumn("MemberIdentityWaiting", "Details");
	variables.waitingTableReady = true;
}

private struct function requestAccountLink(required string provider, required string providerLabel, required string subject, required string email hint="Lower case, already checked to look like an address.", string returnUrl="", string ipAddress="", string name="" hint="Their name at the service, for a new member.", struct details={} hint="What the service said about them, for when the link is used.") output="false" hint="Emails a one-time link to the address a service gave, to prove it before the account is linked. Returns { success: false, pending: true, message }: nobody is signed in yet." {
	var result = { success: false, pending: true, message: application.blog.t("signin.error.finishByEmail", { provider: arguments.providerLabel, email: arguments.email, minutes: variables.linkMinutes }) };
	var member = findMemberByEmail(arguments.email);
	var token = "";
	var entity = "";
	// A blocked member gets the same reply and no email, as with the emailed sign-in link.
	if (isStruct(member) and member.status eq "blocked") {
		return result;
	}
	if (not allowRequest(arguments.email, arguments.ipAddress)) {
		return { success: false, pending: false, message: application.blog.t("signin.error.tooMany") };
	}
	ensureWaitingTable();
	token = newToken();
	transaction {
		removeOldLoginTokens();
		queryExecute("DELETE FROM MemberIdentityWaiting WHERE BlogRef = :blogId AND Created < :cutoff",
			{ blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" }, cutoff = { value = dateAdd("d", -1, now()), cfsqltype = "cf_sql_timestamp" } });
		entity = entityNew("MemberLoginToken");
		entity.setBlogRef(javacast("int", application.BlogDbObj.getBlogId()));
		entity.setTokenHash(hashToken(token));
		entity.setEmail(arguments.email);
		entity.setPurpose("signIn");
		entity.setExpires(dateAdd("n", variables.linkMinutes, now()));
		entity.setUsed(false);
		entity.setRequestIp(left(arguments.ipAddress, 64));
		entity.setCreated(now());
		entitySave(entity);
		queryExecute("INSERT INTO MemberIdentityWaiting (BlogRef, TokenHash, Provider, Subject, Email, Name, Details, Created) VALUES (:blogId, :tokenHash, :provider, :subject, :email, :name, :details, :now)",
			{ blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" }, tokenHash = { value = hashToken(token), cfsqltype = "cf_sql_varchar" },
			  provider = { value = lCase(arguments.provider), cfsqltype = "cf_sql_varchar" }, subject = { value = arguments.subject, cfsqltype = "cf_sql_varchar" },
			  email = { value = arguments.email, cfsqltype = "cf_sql_varchar" }, name = { value = left(arguments.name, 125), cfsqltype = "cf_sql_varchar" },
			  details = { value = variables.waitingDetails ? serializeJSON({ "label": arguments.providerLabel, "details": arguments.details }) : "", cfsqltype = "cf_sql_longvarchar" },
			  now = { value = now(), cfsqltype = "cf_sql_timestamp" } });
	}
	try {
		sendAccountLinkEmail(arguments.email, signInLink(token, arguments.returnUrl), arguments.providerLabel);
	} catch (any cfcatch) {
		cflog(file="galaxieMembers", type="error", text=(request.galaxieLogSite ?: "") & "The #arguments.providerLabel# confirm email couldn't be sent: #cfcatch.message#");
		return { success: false, pending: false, message: application.blog.t("signin.error.emailNotSent") };
	}
	return result;
}

private void function sendAccountLinkEmail(required string to, required string link, required string providerLabel) output="false" {
	var renderer = createObject("component", application.rendererComponentPath);
	var utils = createObject("component", application.utilsComponentPath);
	var blogTitle = application.BlogDbObj.getBlogTitle();
	var emailBody = renderer.renderEmail(
		email = arguments.to,
		emailTitle = application.blog.t("email.finishSignInTitle", {blog: blogTitle}),
		emailDesc = application.blog.t("email.finishSignInDesc", {provider: arguments.providerLabel, minutes: variables.linkMinutes}),
		emailBody = "<p>" & encodeForHtml(application.blog.t("email.finishSignInIgnore", {provider: arguments.providerLabel})) & "</p>",
		callToActionText = application.blog.t("email.finishSignInButton"),
		callToActionLink = arguments.link,
		language = application.blog.getPageLanguage()
	);
	utils.mail(to = arguments.to, subject = application.blog.t("email.finishSignInTitle", {blog: blogTitle}), body = emailBody, cc = "");
}

private void function linkWaitingAccount(required string tokenHash, required numeric memberId, required string email hint="The address the link was sent to.") output="false" hint="After an emailed link is used: links the account that was waiting for it, if any. Never stops the sign-in." {
	var waiting = "";
	var params = {};
	try {
		ensureWaitingTable();
		ensureIdentityTable();
		params = { blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" }, tokenHash = { value = arguments.tokenHash, cfsqltype = "cf_sql_varchar" } };
		waiting = queryExecute("SELECT Provider, Subject, Email, Name, Details FROM MemberIdentityWaiting WHERE BlogRef = :blogId AND TokenHash = :tokenHash", params);
		if (not waiting.recordCount) {
			return;
		}
		queryExecute("DELETE FROM MemberIdentityWaiting WHERE BlogRef = :blogId AND TokenHash = :tokenHash", params);
		if (lCase(waiting.Email) neq lCase(arguments.email)) {
			return;
		}
		params.provider = { value = waiting.Provider, cfsqltype = "cf_sql_varchar" };
		params.subject = { value = waiting.Subject, cfsqltype = "cf_sql_varchar" };
		params.memberId = { value = arguments.memberId, cfsqltype = "cf_sql_integer" };
		params.email = { value = waiting.Email, cfsqltype = "cf_sql_varchar" };
		params.now = { value = now(), cfsqltype = "cf_sql_timestamp" };
		// Already linked (eg. the link was asked for twice): the first one stands.
		if (not queryExecute("SELECT MemberIdentityId FROM MemberIdentity WHERE BlogRef = :blogId AND Provider = :provider AND Subject = :subject", params).recordCount) {
			queryExecute("INSERT INTO MemberIdentity (BlogRef, MemberRef, Provider, Subject, Email, Created, LastUsed) VALUES (:blogId, :memberId, :provider, :subject, :email, :now, :now)", params);
		}
		// Their groups and the rest, and the group rules, as at any other sign-in with the account.
		if (isJSON(waiting.Details ?: "")) {
			local.said = deserializeJSON(waiting.Details);
			if (isStruct(local.said) and isStruct(local.said.details ?: "") and len(local.said.label ?: "")) {
				saveDetails(arguments.memberId, local.said.label, local.said.details);
				if (structKeyExists(application, "memberGroups")) {application.memberGroups.applyRules(arguments.memberId);}
			}
		}
		// A new member gets their name from the service, as a sign-in that didn't need the email does.
		if (len(trim(waiting.Name ?: ""))) {
			local.member = entityLoadByPK("BlogMember", javacast("int", arguments.memberId));
			if (not isNull(local.member) and not len(valueOrEmpty(local.member.getName()))) {
				local.member.setName(left(trim(waiting.Name), 125));
				entitySave(local.member);
				ormFlush();
			}
		}
	} catch (any cfcatch) {cflog(file="galaxieMembers", type="warning", text=(request.galaxieLogSite ?: "") & "A waiting account couldn't be linked: #cfcatch.message#");}
}

private void function copyAccountPicture(required numeric memberId, required string pictureUrl, required string providerLabel) output="false" hint="Copies a member's picture from Google or GitHub into /images/photo/member/, as if they had uploaded it, so pages never load it from them. Only their picture servers, 2 MB at most, and it has to be a picture. A failure is logged and never stops the sign-in." {
	var source = trim(arguments.pictureUrl);
	var answer = {};
	var mime = "";
	var extension = "";
	var types = { "image/jpeg": "jpg", "image/png": "png", "image/webp": "webp", "image/gif": "gif" };
	var folder = expandPath(application.baseUrl & "/images/photo/member/");
	var tempFile = "";
	var fileName = "";
	var onWindows = findNoCase("windows", server.os.name) gt 0;
	// Only Google's and GitHub's own picture servers: the address comes from the service, but the blog never fetches anywhere else.
	if (not reFindNoCase("^https://([a-z0-9-]+\.googleusercontent\.com|avatars\.githubusercontent\.com)/[^\s""'<>]{1,1000}$", source)) {
		return;
	}
	// Ask for the same picture at 256 pixels: Google sends a small one (=s96-c), GitHub takes s=256.
	if (findNoCase("githubusercontent", source)) {
		source = reReplace(source, "([?&])s=[0-9]+", "\1", "all");
		source = reReplace(source, "[?&]$", "");
		source = source & (find("?", source) ? "&" : "?") & "s=256";
	} else {
		source = reReplace(source, "=s[0-9]+-c$", "=s256-c");
	}
	try {
		cfhttp(url=source, method="get", getAsBinary="yes", timeout="5", redirect="false", result="answer");
		mime = lCase(trim(listFirst(answer.mimeType ?: "", ";")));
		extension = structKeyExists(types, mime) ? types[mime] : "";
		if (left(answer.statusCode ?: "", 3) neq "200" or not len(extension) or not isBinary(answer.fileContent) or len(answer.fileContent) gt 2 * 1024 * 1024) {
			cflog(file="galaxieMembers", type="warning", text=(request.galaxieLogSite ?: "") & "#arguments.providerLabel# picture not copied: #answer.statusCode ?: ''# #mime#");
			return;
		}
		tempFile = getTempDirectory() & "member-picture-" & createUUID() & "." & extension;
		fileWrite(tempFile, answer.fileContent);
		if (extension neq "webp" and not isImageFile(tempFile)) {
			fileDelete(tempFile);
			cflog(file="galaxieMembers", type="warning", text=(request.galaxieLogSite ?: "") & "#arguments.providerLabel# picture not copied: not a picture");
			return;
		}
		// The same folder, name and file permissions as a picture the member uploads in My account (ProxyController.cfc memberUploadPicture).
		if (not directoryExists(folder)) {
			directoryCreate(folder);
			if (not onWindows) {fileSetAccessMode(folder, "755");}
		}
		fileName = "member-" & lCase(left(hash(createUUID() & rand("SHA1PRNG"), "SHA-256"), 16)) & "." & extension;
		cffile(action="move", source=tempFile, destination="#folder##fileName#");
		if (not onWindows) {fileSetAccessMode(folder & fileName, "644");}
		setPicture(arguments.memberId, application.baseUrl & "/images/photo/member/" & fileName);
	} catch (any cfcatch) {
		// Its own name, not cfcatch: on Lucee a nested script catch named cfcatch leaves no cfcatch for the line after it.
		if (len(tempFile) and fileExists(tempFile)) {try {fileDelete(tempFile);} catch (any deleteError) {}}
		cflog(file="galaxieMembers", type="warning", text=(request.galaxieLogSite ?: "") & "#arguments.providerLabel# picture not copied: #cfcatch.message#");
	}
}

//  ********************************************************************************************************************
// 	The signed-in member
// *********************************************************************************************************************

public struct function getCurrentMember() output="false" hint="The signed-in member { memberId, email, name, phone, timeZone } or an empty struct. Signs the visitor back in from a 'Keep me signed in' cookie when their session has ended." {
	var member = "";
	if (not isEnabled()) {
		return {};
	}
	if (not (structKeyExists(session, "galaxieMember") and isStruct(session.galaxieMember) and structKeyExists(session.galaxieMember, "memberId"))) {
		restoreFromCookie();
	}
	if (not (structKeyExists(session, "galaxieMember") and isStruct(session.galaxieMember) and structKeyExists(session.galaxieMember, "memberId"))) {
		return {};
	}
	// Read the member each time, so a blocked or deleted account stops working at once.
	member = getMember(session.galaxieMember.memberId);
	if (structIsEmpty(member) or member.status neq "active") {
		endSession();
		return {};
	}
	return member;
}

//  ********************************************************************************************************************
// 	Member details (2026-11-19, owner, members-only step 2): one list per member that every sign-in fills in, each detail with where
// 	it came from and when. Group rules (step 4) and personal pages (step 6) read from it. Only the details named in detailLabels() are
// 	kept; sign-in tokens never are. "Download my data" includes them and deleting the account removes them.
// *********************************************************************************************************************
public struct function detailLabels() output="false" hint="The details Galaxie keeps, in order, with their names for people." {
	return [
		"firstName": "First name",
		"lastName": "Last name",
		"email": "Email",
		"emailConfirmed": "Email confirmed",
		"signInMethod": "Signed in with",
		"username": "User name",
		"organization": "Organization",
		"roles": "Roles",
		"groups": "Groups",
		"department": "Department",
		"jobTitle": "Job title",
		"office": "Office",
		"githubOrgs": "GitHub organizations",
		"githubTeams": "GitHub teams"
	];
}

private void function ensureDetailTable() output="false" hint="Creates the MemberDetail table the first time it's needed." {
	var updater = "";
	if (structKeyExists(variables, "detailTableReady")) {
		return;
	}
	updater = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".models.DatabaseUpdater" : "models.DatabaseUpdater").init(application.rootDirectoryPath, application.blogIniPath);
	if (not len(application.databaseType ?: "")) {
		application.databaseType = getProfileString(application.blogIniPath, "default", "databaseType");
	}
	updater.createTableIfMissing("MemberDetail", {
		sqlServer: "CREATE TABLE MemberDetail (MemberDetailId INT IDENTITY(1,1) NOT NULL PRIMARY KEY, BlogRef INT NOT NULL, MemberRef INT NOT NULL, DetailName NVARCHAR(64) NOT NULL, DetailValue NVARCHAR(2000) NULL, Source NVARCHAR(60) NULL, Updated DATETIME NULL)",
		mySql: "CREATE TABLE MemberDetail (MemberDetailId INT NOT NULL AUTO_INCREMENT PRIMARY KEY, BlogRef INT NOT NULL, MemberRef INT NOT NULL, DetailName VARCHAR(64) NOT NULL, DetailValue VARCHAR(2000) NULL, Source VARCHAR(60) NULL, Updated DATETIME NULL, INDEX (MemberRef)) DEFAULT CHARSET=utf8mb4",
		postgre: "CREATE TABLE MemberDetail (MemberDetailId SERIAL PRIMARY KEY, BlogRef INT NOT NULL, MemberRef INT NOT NULL, DetailName VARCHAR(64) NOT NULL, DetailValue VARCHAR(2000) NULL, Source VARCHAR(60) NULL, Updated TIMESTAMP NULL)"
	});
	// A long list of groups was cut off at 2,000 characters (2026-12-17). Where the column can't be changed, whole names are kept up to there.
	variables.detailLimit = updater.unlimitColumn("MemberDetail", "DetailValue") ? 1000000 : 2000;
	variables.detailTableReady = true;
}

public void function saveDetails(required numeric memberId, required string source hint="Where it came from, eg. Google, Microsoft, Emailed link.", required struct details) output="false" hint="Keeps what a sign-in said about a member: each known, non-empty detail replaces the one before, with its source and the time. A detail that isn't named stays as it was. One that decides access (accessDetails) and is named but empty is removed when the same service gave it before (2026-12-17): someone taken out of their last group has no groups any more." {
	var labels = detailLabels();
	var name = "";
	var value = "";
	var params = "";
	ensureDetailTable();
	cfloop(collection=labels, item="name") {
		if (structKeyExists(arguments.details, name) and isSimpleValue(arguments.details[name])) {
			value = trim(reReplace(toString(arguments.details[name]), "[[:cntrl:]]", " ", "all"));
			if (len(value)) {
				params = {
					blogId: { value: application.BlogDbObj.getBlogId(), cfsqltype: "cf_sql_integer" },
					memberId: { value: arguments.memberId, cfsqltype: "cf_sql_integer" },
					name: { value: name, cfsqltype: "cf_sql_varchar" },
					value: { value: len(value) gt variables.detailLimit ? reReplace(left(value, variables.detailLimit), ",[^,]*$", "") : value, cfsqltype: "cf_sql_longvarchar" },
					source: { value: left(arguments.source, 60), cfsqltype: "cf_sql_varchar" },
					now: { value: now(), cfsqltype: "cf_sql_timestamp" }
				};
				transaction {
					queryExecute("DELETE FROM MemberDetail WHERE BlogRef = :blogId AND MemberRef = :memberId AND DetailName = :name", params);
					queryExecute("INSERT INTO MemberDetail (BlogRef, MemberRef, DetailName, DetailValue, Source, Updated) VALUES (:blogId, :memberId, :name, :value, :source, :now)", params);
				}
			} else if (listFind(accessDetails(), name)) {
				queryExecute("DELETE FROM MemberDetail WHERE BlogRef = :blogId AND MemberRef = :memberId AND DetailName = :name AND Source = :source", {
					blogId: { value: application.BlogDbObj.getBlogId(), cfsqltype: "cf_sql_integer" },
					memberId: { value: arguments.memberId, cfsqltype: "cf_sql_integer" },
					name: { value: name, cfsqltype: "cf_sql_varchar" },
					source: { value: left(arguments.source, 60), cfsqltype: "cf_sql_varchar" }
				});
			}
		}
	}
	structDelete(request, "galaxieMemberGroupIds" & arguments.memberId);
}

//  ********************************************************************************************************************
// 	How long a work account's word counts (2026-12-17, owner: Documents, also for use at work). Groups, roles, department and the like
// 	come from Windows, Microsoft and the others only when someone signs in, so a change there would wait until the next time, up to the
// 	weeks of Keep me signed in. A group that a rule gives on one of these details therefore counts for accessHours() after the service
// 	last said it (8 by default, Sign-in Options); then the member signs in with that service again, which it usually answers without a
// 	question. Groups by hand, bookings and purchases aren't affected, nor is being signed in.
// *********************************************************************************************************************

public string function accessDetails() output="false" hint="The details that only the sign-in service knows and that group rules give access by." {
	return "organization,roles,groups,department,jobTitle,office,githubOrgs,githubTeams";
}

public numeric function accessHours() output="false" hint="For how many hours what a service said about someone counts. 0 = until they sign in again, however long that is." {
	var hours = structKeyExists(application, "signIn") ? application.signIn.getSetting("memberAccessHours", "8") : 8;
	return isNumeric(hours) and hours gte 0 ? int(hours) : 8;
}

public struct function currentDetails(required numeric memberId) output="false" hint="A member's details (name -> value), without the access details their service said longer ago than accessHours()." {
	var details = {};
	var hours = accessHours();
	for (var d in getDetails(arguments.memberId)) {
		if (hours gt 0 and listFind(accessDetails(), d.name) and (not isDate(d.updated) or dateDiff("n", d.updated, now()) gte hours * 60)) {
			continue;
		}
		details[d.name] = d.value;
	}
	return details;
}

public struct function signInAgain(string returnUrl="", boolean auto="false" hint="Only an address to send them to by itself: at most once every two minutes, so a service that can't help never sends someone round in circles.") output="false"
		hint="Where a signed-in member goes to have their work account checked again: { needed, url, label }. Needed when a group rule looks at access details, and the account that gave them theirs (or the one they last used) was checked longer ago than accessHours()." {
	var result = { "needed": false, "url": "", "label": "" };
	var member = getCurrentMember();
	var hours = accessHours();
	var used = "";
	var gave = "";
	var first = true;
	var memberSignIn = "";
	if (structIsEmpty(member) or not hours or not structKeyExists(application, "memberGroups") or not application.memberGroups.rulesUse(accessDetails())) {
		return result;
	}
	ensureIdentityTable();
	used = queryExecute("SELECT Provider, LastUsed FROM MemberIdentity WHERE BlogRef = :blogId AND MemberRef = :memberId ORDER BY LastUsed DESC",
		{ blogId: { value: application.BlogDbObj.getBlogId(), cfsqltype: "cf_sql_integer" }, memberId: { value: member.memberId, cfsqltype: "cf_sql_integer" } });
	// The services that gave the details rules go by.
	for (var d in getDetails(member.memberId)) {
		if (listFind(accessDetails(), d.name) and not listFindNoCase(gave, d.source ?: "", "|")) { gave = listAppend(gave, d.source ?: "", "|"); }
	}
	memberSignIn = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".models.MemberSignIn" : "models.MemberSignIn").init();
	cfloop(query="used") {
		local.label = used.Provider eq "windows" ? "Windows" : (memberSignIn.getProvider(used.Provider).label ?: "");
		if (not result.needed and (first or listFindNoCase(gave, local.label, "|")) and not (isDate(used.LastUsed) and dateDiff("n", used.LastUsed, now()) lt hours * 60)) {
			if (used.Provider eq "windows") {
				if (createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".models.WindowsSignIn" : "models.WindowsSignIn").init(application.signIn).isMembersOn()) {
					// A path on this site: member.cfm takes nothing else.
					result.url = application.baseUrl & "/signin/windows/member.cfm?returnUrl=" & encodeForURL(reReplace(arguments.returnUrl, "^https?://[^/]+", ""));
				}
			} else if (memberSignIn.isOn(used.Provider)) {
				result.url = application.baseUrl & "/signin/" & used.Provider & "/?start=1&again=1&returnUrl=" & encodeForURL(arguments.returnUrl);
			}
			result.label = local.label;
			result.needed = len(result.url) gt 0;
		}
		first = false;
	}
	if (arguments.auto and result.needed) {
		if (structKeyExists(session, "galaxieSignInAgainAt") and dateDiff("s", session.galaxieSignInAgainAt, now()) lt 120) {
			result.needed = false;
		} else {
			session.galaxieSignInAgainAt = now();
		}
	}
	return result;
}

public array function getDetails(required numeric memberId) output="false" hint="A member's details in the order of detailLabels(): [{ name, label, value, source, updated }]. Empty when there are none yet." {
	var labels = detailLabels();
	var rows = "";
	var byName = {};
	var name = "";
	var details = [];
	ensureDetailTable();
	rows = queryExecute("SELECT DetailName, DetailValue, Source, Updated FROM MemberDetail WHERE BlogRef = :blogId AND MemberRef = :memberId",
		{ blogId: { value: application.BlogDbObj.getBlogId(), cfsqltype: "cf_sql_integer" }, memberId: { value: arguments.memberId, cfsqltype: "cf_sql_integer" } });
	cfloop(query="rows") {
		byName[rows.DetailName] = { value: rows.DetailValue ?: "", source: rows.Source ?: "", updated: rows.Updated };
	}
	cfloop(collection=labels, item="name") {
		if (structKeyExists(byName, name)) {
			arrayAppend(details, { name: name, label: labels[name], value: byName[name].value, source: byName[name].source, updated: byName[name].updated });
		}
	}
	return details;
}

//  ********************************************************************************************************************
// 	Passkeys (2026-11-19, owner, members-only step 9): fingerprint, face or phone unlock instead of the emailed link. The checks are
// 	in Passkeys.cfc; this signs the member in the same way the other ways do. The emailed link always still works.
// *********************************************************************************************************************
public any function passkeys() output="false" {
	if (not structKeyExists(variables, "passkeyService")) {
		variables.passkeyService = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".models.Passkeys" : "models.Passkeys").init();
	}
	return variables.passkeyService;
}

public struct function signInWithPasskey(required struct data, boolean remember="false", string userAgent="") output="false" hint="Signs a member in with a passkey. data: what members.js sends (Passkeys.cfc verifySignIn). { success, message }" {
	var result = { success: false, message: "" };
	var checked = "";
	var entity = "";
	if (not isEnabled()) {
		result.message = application.blog.t("signin.error.notOn");
		return result;
	}
	checked = passkeys().verifySignIn("member", arguments.data);
	if (not checked.success) {
		result.message = checked.message;
		return result;
	}
	transaction {
		entity = ormExecuteQuery("FROM BlogMember WHERE MemberId = :id AND BlogRef = :blogId", { id = javacast("int", checked.ownerId), blogId = javacast("int", application.BlogDbObj.getBlogId()) }, true);
		if (isNull(entity) or valueOrEmpty(entity.getStatus()) eq "blocked") {
			transactionRollback();
			result.message = application.blog.t("signin.error.blocked");
			return result;
		}
		entity.setLastSeen(now());
		entitySave(entity);
	}
	startSession(entity);
	if (arguments.remember) {setRememberCookie(entity.getMemberId(), arguments.userAgent);}
	logSignIn(entity.getMemberId(), "Passkey");
	try {
		saveDetails(entity.getMemberId(), "Passkey", { "signInMethod": "Passkey" });
		if (structKeyExists(application, "memberGroups")) {
			application.memberGroups.applyRules(entity.getMemberId());
			application.memberGroups.syncBookingGroups(valueOrEmpty(entity.getEmail()));
		}
	} catch (any cfcatch) {}
	session.galaxieMemberWelcome = true;
	try {application.blog.getNotificationLog().addForMember(valueOrEmpty(entity.getName()), valueOrEmpty(entity.getEmail()), { "kind": "signedIn" });} catch (any cfcatch) {}
	result.success = true;
	return result;
}

public struct function getActiveMemberEmails() output="false" hint="The email addresses of this blog's active members, lowercase, as the keys of a struct (2026-11-19): who may get a members-only post by email. Blocked members are left out." {
	var rows = ormExecuteQuery("SELECT Email FROM BlogMember WHERE BlogRef = :blogId AND Status = 'active'", { blogId = javacast("int", application.BlogDbObj.getBlogId()) });
	var emails = {};
	var thisEmail = "";
	for (thisEmail in rows) {
		if (len(trim(thisEmail ?: ""))) {emails[lCase(trim(thisEmail))] = true;}
	}
	return emails;
}

	public boolean function canReadPostId(required any postId) output="false" hint="canReadPost for a post by its id (2026-11-19): reads its ReadAccess. A post that isn't there counts as readable, so callers keep their own not-found handling." {
		var rows = "";
		if (not isNumeric(arguments.postId)) {
			return true;
		}
		rows = ormExecuteQuery("SELECT coalesce(ReadAccess, '') FROM Post WHERE PostId = :postId", { postId = javacast("int", arguments.postId) });
		// 2026-12-07: a post whose ReadAccess is empty in the database (NULL) came back as a null element, and on Adobe ColdFusion
		// isNull(rows[1]) throws "Element 1 is undefined" instead of answering, so every comment on such a post failed before it was saved
		// (Lucee answers true, which is why Docker and galaxieblog.org never showed it). coalesce keeps the null out; arrayIsDefined is the
		// check that works on both engines.
		if (not arrayLen(rows) or not arrayIsDefined(rows, 1)) {
			return true;
		}
		return canReadPost(rows[1]);
	}

public boolean function canReadPost(required string readAccess) output="false" hint="Whether this visitor can read a post with this ReadAccess (2026-11-19, owner, members-only step 1): empty = everyone; 'members' = a signed-in member. Signed-in admin users can read everything. Anything this doesn't know is closed, so a value from a newer version never opens a post." {
	var access = trim(arguments.readAccess);
	if (not len(access)) {
		return true;
	}
	if (structKeyExists(session, "loggedIn") and isBoolean(session.loggedIn) and session.loggedIn) {
		return true;
	}
	if (access eq "members") {
		return not structIsEmpty(getCurrentMember());
	}
	// Members in a group (2026-11-19, step 3): groups:,1,4, - a signed-in member who is in any of them now.
	if (left(access, 7) eq "groups:" and structKeyExists(application, "memberGroups")) {
		local.member = getCurrentMember();
		if (structIsEmpty(local.member)) {return false;}
		local.postGroups = application.memberGroups.groupIdsFromAccess(access);
		for (local.thisGroup in listToArray(application.memberGroups.getCurrentGroupIds(local.member.memberId))) {
			if (listFind(local.postGroups, local.thisGroup)) {return true;}
		}
	}
	return false;
}

public string function normalizeReadAccess(required string value) output="false" hint="The ReadAccess to save for what Edit Post sent (2026-11-19): empty (everyone), members, or groups:,1,4, with only real groups. Anything else, or groups with none left, is saved as members, so a mistake never opens a post." {
	var v = trim(arguments.value);
	if (not len(v)) {return "";}
	if (left(v, 7) eq "groups:" and structKeyExists(application, "memberGroups")) {
		local.access = application.memberGroups.accessForGroups(application.memberGroups.groupIdsFromAccess(v));
		return len(local.access) ? local.access : "members";
	}
	return "members";
}

public struct function publicAccess() output="false" hint="The access of someone who isn't signed in (feeds, subscriber emails): no members-only blocks." {
	return { all: false, members: false, groupIds: "" };
}

public boolean function canSeeShowTo(required string show, required struct access) output="false" hint="Whether a 'Show only to' block (2026-11-19, members-only step 6) is for this visitor. show: members, guests (not signed in) or groups:,1,4,. access: searchAccess() or publicAccess(). Admin users see every block, so they can check them; anything unknown is hidden." {
	var s = trim(arguments.show);
	if (arguments.access.all) {return true;}
	if (s eq "members") {return arguments.access.members;}
	if (s eq "guests") {return not arguments.access.members;}
	if (left(s, 7) eq "groups:" and arguments.access.members and structKeyExists(application, "memberGroups")) {
		for (local.g in listToArray(application.memberGroups.groupIdsFromAccess(s))) {
			if (listFind(arguments.access.groupIds, local.g)) {return true;}
		}
	}
	return false;
}

public struct function searchAccess() output="false" hint="Which members-only posts this visitor may find by the words of their text (2026-11-19): { all (admin), members (signed in), groupIds }. getPostFromWhere.cfm builds its search condition from it." {
	var access = { all: false, members: false, groupIds: "" };
	if (structKeyExists(session, "loggedIn") and isBoolean(session.loggedIn) and session.loggedIn) {
		access.all = true;
		return access;
	}
	local.member = getCurrentMember();
	if (not structIsEmpty(local.member)) {
		access.members = true;
		if (structKeyExists(application, "memberGroups")) {
			access.groupIds = application.memberGroups.getCurrentGroupIds(local.member.memberId);
		}
	}
	return access;
}

public struct function getMember(required numeric memberId) output="false" hint="{ memberId, email, name, phone, timeZone, status, created, lastSeen } or an empty struct." {
	var found = ormExecuteQuery("FROM BlogMember WHERE BlogRef = :blogId AND MemberId = :id", { blogId = javacast("int", application.BlogDbObj.getBlogId()), id = javacast("int", arguments.memberId) });
	if (not arrayLen(found)) {
		return {};
	}
	return memberStruct(found[1]);
}

public string function getCsrfToken() output="false" hint="The token a member's own changes must carry (one per session)." {
	if (not structKeyExists(session, "galaxieMemberCsrf") or not len(session.galaxieMemberCsrf)) {
		session.galaxieMemberCsrf = newToken();
	}
	return session.galaxieMemberCsrf;
}

public boolean function checkCsrfToken(required string token) output="false" {
	return structKeyExists(session, "galaxieMemberCsrf") and len(session.galaxieMemberCsrf) and compare(arguments.token, session.galaxieMemberCsrf) eq 0;
}

public struct function saveProfile(required string name, required string phone, required string timeZone) output="false" hint="The signed-in member's own name, phone and time zone. Returns { success, errors[], member }." {
	var result = { success: false, errors: [], member: {} };
	var member = getCurrentMember();
	var entity = "";
	var zone = trim(arguments.timeZone);
	if (structIsEmpty(member)) {
		arrayAppend(result.errors, application.blog.t("signin.again"));
		return result;
	}
	if (len(trim(arguments.name)) gt 125) {arrayAppend(result.errors, application.blog.t("account.error.nameLong"));}
	if (len(trim(arguments.phone)) gt 50 or (len(trim(arguments.phone)) and not reFind("^[0-9+()\-. ]+$", trim(arguments.phone)))) {
		arrayAppend(result.errors, application.blog.t("account.error.phone"));
	}
	if (len(zone) and not isValidTimeZone(zone)) {arrayAppend(result.errors, application.blog.t("account.error.timeZone"));}
	if (arrayLen(result.errors)) {
		return result;
	}
	transaction {
		entity = entityLoadByPK("BlogMember", javacast("int", member.memberId));
		entity.setName(trim(arguments.name));
		entity.setPhone(trim(arguments.phone));
		entity.setTimeZone(zone);
		entitySave(entity);
	}
	result.success = true;
	result.member = getMember(member.memberId);
	return result;
}

public void function signOut(boolean everywhere="false") output="false" hint="Signs out this browser, or every browser the member is signed in on." {
	var member = getCurrentMember();
	var cookieToken = readRememberCookie();
	transaction {
		if (arguments.everywhere and not structIsEmpty(member)) {
			ormExecuteQuery("DELETE FROM MemberRememberToken WHERE BlogRef = :blogId AND MemberRef = :memberId", { blogId = javacast("int", application.BlogDbObj.getBlogId()), memberId = javacast("int", member.memberId) });
		} else if (len(cookieToken)) {
			ormExecuteQuery("DELETE FROM MemberRememberToken WHERE BlogRef = :blogId AND TokenHash = :tokenHash", { blogId = javacast("int", application.BlogDbObj.getBlogId()), tokenHash = hashToken(cookieToken) });
		}
	}
	clearRememberCookie();
	endSession();
}

//  ********************************************************************************************************************
// 	My account (2026-10-15): the member's bookings, form sign-ups and email subscriptions, found by their email address (the
// 	address they proved is theirs by signing in), so things done before the account existed show up too.
// *********************************************************************************************************************

public array function getAccountBookings(required struct member, string language="" hint="Empty is the page's; the admin passes its own.") output="false" hint="The member's bookings, newest first: [{ typeName, when, upcoming, status, statusText, location, paid, stillToPay, refunded, manageToken (when it can still be changed), payToken (when the rest can be paid online) }]." {
	var rows = queryExecute("SELECT BookingId FROM Booking WHERE BlogRef = :blogId AND LOWER(Email) = :email AND Status NOT IN ('held', 'expired') ORDER BY StartUtc DESC",
		{ blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" }, email = { value = lCase(arguments.member.email), cfsqltype = "cf_sql_varchar" } });
	var list = [];
	var b = {};
	var zone = "";
	var said = len(arguments.language) ? arguments.language : application.blog.getPageLanguage();
	var statusText = { "pending": application.blog.t("booking.statusPending", {}, said), "confirmed": application.blog.t("booking.statusConfirmed", {}, said), "cancelled": application.blog.t("booking.statusCancelled", {}, said), "completed": application.blog.t("booking.statusCompleted", {}, said), "noShow": application.blog.t("booking.statusMissed", {}, said) };
	var nowInstant = createObject("java", "java.time.Instant").now();
	var upcoming = false;
	cfloop(query="rows") {
		b = application.bookings.getBooking(bookingId = rows.BookingId);
		if (structIsEmpty(b)) {continue;}
		// Their own time zone first, then the one they booked in, then the blog's.
		zone = len(arguments.member.timeZone) ? arguments.member.timeZone : (len(b.visitorTimeZone) ? b.visitorTimeZone : b.timeZone);
		try {
			upcoming = createObject("java", "java.time.Instant").parse(b.startUtc).isAfter(nowInstant);
		} catch (any cfcatch) {upcoming = false;}
		arrayAppend(list, {
			"bookingId": b.bookingId,
			"typeName": structIsEmpty(b.bookingType) ? application.blog.t("booking.booking", {}, said) : b.bookingType.name,
			"when": application.bookings.formatInZone(b.startUtc, zone, said),
			"upcoming": upcoming,
			"status": b.status,
			"statusText": structKeyExists(statusText, b.status) ? statusText[b.status] : b.status,
			"location": structIsEmpty(b.location) ? "" : b.location.label,
			"paid": b.amountPaid gt 0 ? application.payments.formatMoney(b.amountPaid, b.currency) : "",
			"refunded": b.amountRefunded gt 0 ? application.payments.formatMoney(b.amountRefunded, b.currency) : "",
			"stillToPay": b.balanceDue gt 0 and listFind("confirmed,pending", b.status) ? application.payments.formatMoney(b.balanceDue, b.currency) : "",
			"manageToken": upcoming and application.bookings.canChange(b) ? b.manageToken : "",
			"payToken": upcoming and application.bookings.canPayBalanceOnline(b) ? b.manageToken : ""
		});
	}
	return list;
}

public array function getAccountSignups(required struct member, string language="" hint="Empty is the page's; the admin passes its own.") output="false" hint="The member's form sign-ups, newest first (not the questions answered when booking, which belong to the booking): [{ formTitle, postTitle, postUrl, date, event }]. For an event RSVP, event is { when, people, status, canCancel, token } - the token is their own cancel link's, so My account can cancel through cancelManagedRsvp." {
	var rows = queryExecute("
		SELECT s.WebFormSubmissionId, s.Created, s.PostRef, s.EventRef, w.Title AS FormTitle, p.Title AS PostTitle
		FROM WebFormSubmission s
			INNER JOIN WebForm w ON w.WebFormId = s.WebFormRef
			LEFT JOIN Post p ON p.PostId = s.PostRef
		WHERE w.BlogRef = :blogId AND LOWER(s.Email) = :email
			AND s.WebFormSubmissionId NOT IN (SELECT b.WebFormSubmissionRef FROM Booking b WHERE b.WebFormSubmissionRef > 0)
			AND (s.Status IS NULL OR s.Status NOT IN ('held', 'expired'))
		ORDER BY s.Created DESC",
		{ blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" }, email = { value = lCase(arguments.member.email), cfsqltype = "cf_sql_varchar" } });
	var list = [];
	var rsvp = {};
	var eventInfo = {};
	cfloop(query="rows") {
		eventInfo = {};
		if (val(rows.EventRef) gt 0 and structKeyExists(application, "events")) {
			rsvp = application.events.getRsvp(submissionId = rows.WebFormSubmissionId);
			if (not structIsEmpty(rsvp) and not structIsEmpty(rsvp.ev)) {
				eventInfo = { "when": application.events.whenText(rsvp.ev, arguments.language), "people": rsvp.partySize, "how": structIsEmpty(rsvp.location) ? "" : rsvp.location.label, "status": rsvp.status, "canCancel": rsvp.canCancel, "token": rsvp.canCancel ? rsvp.manageToken : "", "paid": rsvp.amountPaid gt 0 ? application.payments.formatMoney(rsvp.amountPaid) : "" };
			}
		}
		arrayAppend(list, {
			"event": eventInfo,
			"formTitle": rows.FormTitle,
			"postTitle": isNull(rows.PostTitle) ? "" : rows.PostTitle,
			"postUrl": val(rows.PostRef) gt 0 and len(rows.PostTitle) ? application.blog.posts.getPostUrlByPostId(rows.PostRef) : "",
			"date": isDate(rows.Created) ? application.blog.formatPageDate(rows.Created, "long", arguments.language) : ""
		});
	}
	return list;
}

public struct function getAccountSubscriptions(required struct member) output="false" hint="{ newPosts: on|off|unconfirmed, posts: [{ postId, title, url }] } - new-post emails, and the posts whose new comments they're emailed about (from following a post, or ticking 'notify me' on their own comment)." {
	var params = { blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" }, email = { value = lCase(arguments.member.email), cfsqltype = "cf_sql_varchar" } };
	var all = queryExecute("SELECT SubscriberVerified, Active FROM Subscriber WHERE BlogRef = :blogId AND LOWER(SubscriberEmail) = :email AND SubscribeAll = #application.sqlTrue#", params);
	var followed = queryExecute("
		SELECT DISTINCT p.PostId, p.Title
		FROM PostSubscriber ps
			INNER JOIN Subscriber s ON s.SubscriberId = ps.SubscriberRef
			INNER JOIN Post p ON p.PostId = ps.PostRef
		WHERE s.BlogRef = :blogId AND LOWER(s.SubscriberEmail) = :email AND (s.Active = #application.sqlTrue# OR s.Active IS NULL)
		UNION
		SELECT DISTINCT p.PostId, p.Title
		FROM #application.sqlComment# c
			INNER JOIN Commenter m ON m.CommenterId = c.CommenterRef
			INNER JOIN Post p ON p.PostId = c.PostRef
		WHERE c.BlogRef = :blogId AND LOWER(m.Email) = :email AND c.Subscribe = #application.sqlTrue#", params);
	var result = { "newPosts": "off", "posts": [] };
	cfloop(query="all") {
		if (isTrue(all.Active, true)) {
			result[ "newPosts" ] = isTrue(all.SubscriberVerified, false) ? "on" : "unconfirmed";
		}
	}
	cfloop(query="followed") {
		arrayAppend(result.posts, { "postId": followed.PostId, "title": followed.Title, "url": application.blog.posts.getPostUrlByPostId(followed.PostId) });
	}
	return result;
}

public boolean function setNewPostEmails(required boolean on) output="false" hint="Turns new-post emails on or off for the signed-in member. On needs no confirmation email: signing in already proved the address is theirs." {
	var member = getCurrentMember();
	var params = {};
	var rows = "";
	var entity = "";
	if (structIsEmpty(member)) {
		return false;
	}
	params = { blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" }, email = { value = lCase(member.email), cfsqltype = "cf_sql_varchar" } };
	transaction {
		rows = queryExecute("SELECT SubscriberId FROM Subscriber WHERE BlogRef = :blogId AND LOWER(SubscriberEmail) = :email ORDER BY SubscribeAll DESC, SubscriberId", params);
		if (arguments.on) {
			if (rows.recordCount) {
				queryExecute("UPDATE Subscriber SET SubscribeAll = #application.sqlTrue#, SubscriberVerified = #application.sqlTrue#, Active = #application.sqlTrue# WHERE SubscriberId = :id", { id = { value = rows.SubscriberId[1], cfsqltype = "cf_sql_integer" } });
			} else {
				entity = entityNew("Subscriber");
				// The row from this request, not the copy Application.cfc keeps between requests (2026-12-09).
				entity.setBlogRef(entityLoadByPK("Blog", application.BlogDbObj.getBlogId()));
				entity.setSubscriberEmail(lCase(member.email));
				entity.setSubscriberToken(createUUID());
				entity.setSubscriberVerified(true);
				entity.setSubscribeAll(true);
				entity.setActive(true);
				entity.setDate(application.blog.blogNow());
				entitySave(entity);
			}
		} else {
			// Off: posts they follow keep coming (they're stopped one by one below).
			queryExecute("UPDATE Subscriber SET SubscribeAll = #application.sqlFalse# WHERE BlogRef = :blogId AND LOWER(SubscriberEmail) = :email", params);
		}
	}
	return true;
}

public boolean function stopFollowingPost(required numeric postId) output="false" hint="Stops the new-comment emails for one post, however the member started them." {
	var member = getCurrentMember();
	var params = {};
	if (structIsEmpty(member)) {
		return false;
	}
	params = { blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" }, email = { value = lCase(member.email), cfsqltype = "cf_sql_varchar" }, postId = { value = arguments.postId, cfsqltype = "cf_sql_integer" } };
	transaction {
		queryExecute("DELETE FROM PostSubscriber WHERE PostRef = :postId AND SubscriberRef IN (SELECT SubscriberId FROM Subscriber WHERE BlogRef = :blogId AND LOWER(SubscriberEmail) = :email)", params);
		queryExecute("UPDATE #application.sqlComment# SET Subscribe = #application.sqlFalse# WHERE BlogRef = :blogId AND PostRef = :postId AND CommenterRef IN (SELECT CommenterId FROM Commenter WHERE LOWER(Email) = :email)", params);
	}
	return true;
}

//  ********************************************************************************************************************
// 	Signed in with (2026-11-15): the Google, Microsoft, GitHub... accounts linked to a member, shown on My account (where the
// 	member can unlink one), in the Members window and in Download my data.
// *********************************************************************************************************************

public array function getLinkedAccounts(required numeric memberId) output="false" hint="[{ provider, label, email, linked, lastUsed }], oldest first. An empty array when there are none, or the table isn't there yet." {
	var result = [];
	var rows = "";
	var signIn = "";
	var p = {};
	try {
		ensureIdentityTable();
		rows = queryExecute("SELECT Provider, Email, Created, LastUsed FROM MemberIdentity WHERE BlogRef = :blogId AND MemberRef = :memberId ORDER BY Created",
			{ blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" }, memberId = { value = arguments.memberId, cfsqltype = "cf_sql_integer" } });
		if (rows.recordCount) {
			signIn = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".models.MemberSignIn" : "models.MemberSignIn").init();
		}
		cfloop(query="rows") {
			p = signIn.getProvider(rows.Provider);
			arrayAppend(result, {
				"provider": rows.Provider,
				"label": structIsEmpty(p) ? rows.Provider : p.label,
				"email": rows.Email,
				"linked": isDate(rows.Created) ? dateTimeFormat(rows.Created, "yyyy-mm-dd HH:nn") : "",
				"lastUsed": isDate(rows.LastUsed) ? dateTimeFormat(rows.LastUsed, "yyyy-mm-dd HH:nn") : ""
			});
		}
	} catch (any cfcatch) {cflog(file="galaxieMembers", type="warning", text=(request.galaxieLogSite ?: "") & "Linked accounts couldn't be read: #cfcatch.message#");}
	return result;
}

public boolean function unlinkAccount(required string provider) output="false" hint="The signed-in member unlinks one of their accounts (eg. microsoft). They can still sign in with the emailed link, or link it again by signing in with it." {
	var member = getCurrentMember();
	if (structIsEmpty(member) or not reFind("^[a-z]{1,20}$", arguments.provider)) {
		return false;
	}
	ensureIdentityTable();
	queryExecute("DELETE FROM MemberIdentity WHERE BlogRef = :blogId AND MemberRef = :memberId AND Provider = :provider", {
		blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" },
		memberId = { value = member.memberId, cfsqltype = "cf_sql_integer" },
		provider = { value = arguments.provider, cfsqltype = "cf_sql_varchar" } });
	cflog(file="galaxieMembers", type="information", text=(request.galaxieLogSite ?: "") & "Member #member.memberId# unlinked their #arguments.provider# account.");
	return true;
}

//  ********************************************************************************************************************
// 	Download my data and Delete my account (2026-10-15)
// *********************************************************************************************************************

public struct function exportData(required struct member) output="false" hint="Everything the blog keeps about the signed-in member, for 'Download my data': profile, bookings (with their answers, not the owner's private notes), form sign-ups (with their answers), subscriptions, comments and the devices kept signed in. Keys are quoted so they keep their case in the JSON on every engine." {
	var params = { blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" }, email = { value = lCase(arguments.member.email), cfsqltype = "cf_sql_varchar" } };
	var data = {
		"exported": dateTimeFormat(now(), "yyyy-mm-dd HH:nn:ss"),
		"site": application.BlogDbObj.getBlogTitle(),
		"siteAddress": application.blogHostUrl,
		"profile": {
			"email": arguments.member.email, "name": arguments.member.name, "phone": arguments.member.phone, "timeZone": arguments.member.timeZone,
			"picture": structKeyExists(arguments.member, "memberId") ? getPicture(arguments.member.memberId) : "",
			"joined": isDate(arguments.member.created) ? dateTimeFormat(arguments.member.created, "yyyy-mm-dd HH:nn") : "",
			"lastSeen": isDate(arguments.member.lastSeen) ? dateTimeFormat(arguments.member.lastSeen, "yyyy-mm-dd HH:nn") : ""
		},
		"bookings": [], "signUps": [], "subscriptions": getAccountSubscriptions(arguments.member), "comments": [], "signedInDevices": [], "signIns": [],
		// The Google, Microsoft... accounts they sign in with (2026-11-15).
		"signsInWith": structKeyExists(arguments.member, "memberId") ? getLinkedAccounts(arguments.member.memberId) : [],
		// Member details (2026-11-19): what their sign-ins said about them, with where each came from.
		"details": []
	};
	if (structKeyExists(arguments.member, "memberId")) {
		try {
			for (local.oneDetail in getDetails(arguments.member.memberId)) {
				arrayAppend(data.details, { "detail": local.oneDetail.label, "value": local.oneDetail.value, "from": local.oneDetail.source, "updated": isDate(local.oneDetail.updated) ? dateTimeFormat(local.oneDetail.updated, "yyyy-mm-dd HH:nn") : "" });
			}
		} catch (any cfcatch) {}
	}
	var rows = "";
	var b = {};
	var answers = [];
	var answer = "";
	var forms = {};
	var values = {};
	var field = "";
	var labelled = [];

	// Bookings
	rows = queryExecute("SELECT BookingId FROM Booking WHERE BlogRef = :blogId AND LOWER(Email) = :email ORDER BY StartUtc DESC", params);
	cfloop(query="rows") {
		b = application.bookings.getBooking(bookingId = rows.BookingId);
		if (structIsEmpty(b)) {continue;}
		answers = [];
		for (answer in b.answers) {
			arrayAppend(answers, { "question": answer.label, "answer": answer.value });
		}
		arrayAppend(data.bookings, {
			"what": structIsEmpty(b.bookingType) ? "Booking" : b.bookingType.name,
			"startsUtc": b.startUtc, "startsLocal": b.startLocal, "timeZone": b.timeZone,
			"where": structIsEmpty(b.location) ? "" : b.location.label,
			"people": b.partySize, "status": b.status,
			"name": b.name, "email": b.email, "phone": b.phone,
			"total": b.amountTotal, "paid": b.amountPaid, "refunded": b.amountRefunded, "stillToPay": b.balanceDue, "currency": b.currency,
			"answers": answers,
			"made": isDate(b.created) ? dateTimeFormat(b.created, "yyyy-mm-dd HH:nn") : ""
		});
	}

	// Form sign-ups, answers under their questions
	rows = queryExecute("
		SELECT s.WebFormSubmissionId, s.WebFormRef, s.Created, s.Name, s.Email, s.ValuesJson, w.Title AS FormTitle, p.Title AS PostTitle
		FROM WebFormSubmission s
			INNER JOIN WebForm w ON w.WebFormId = s.WebFormRef
			LEFT JOIN Post p ON p.PostId = s.PostRef
		WHERE w.BlogRef = :blogId AND LOWER(s.Email) = :email
			AND s.WebFormSubmissionId NOT IN (SELECT b.WebFormSubmissionRef FROM Booking b WHERE b.WebFormSubmissionRef > 0)
		ORDER BY s.Created DESC", params);
	cfloop(query="rows") {
		values = len(rows.ValuesJson) and isJSON(rows.ValuesJson) ? deserializeJSON(rows.ValuesJson) : {};
		if (not structKeyExists(forms, rows.WebFormRef)) {
			forms[rows.WebFormRef] = application.webForms.getForm(webFormId = rows.WebFormRef);
		}
		labelled = [];
		if (structKeyExists(forms[rows.WebFormRef], "fields")) {
			for (field in forms[rows.WebFormRef].fields) {
				if (structKeyExists(values, field.fieldName)) {
					arrayAppend(labelled, { "question": field.label, "answer": isArray(values[field.fieldName]) ? arrayToList(values[field.fieldName], ", ") : values[field.fieldName] });
				}
			}
		}
		arrayAppend(data.signUps, {
			"form": rows.FormTitle, "page": rows.PostTitle, "name": rows.Name, "email": rows.Email,
			"sent": isDate(rows.Created) ? dateTimeFormat(rows.Created, "yyyy-mm-dd HH:nn") : "",
			"answers": labelled
		});
	}

	// Comments
	rows = queryExecute("
		SELECT c.#application.sqlComment#, c.DatePosted, p.Title AS PostTitle
		FROM #application.sqlComment# c
			INNER JOIN Commenter m ON m.CommenterId = c.CommenterRef
			LEFT JOIN Post p ON p.PostId = c.PostRef
		WHERE c.BlogRef = :blogId AND LOWER(m.Email) = :email
		ORDER BY c.DatePosted DESC", params);
	cfloop(query="rows") {
		arrayAppend(data.comments, { "post": rows.PostTitle, "posted": isDate(rows.DatePosted) ? dateTimeFormat(rows.DatePosted, "yyyy-mm-dd HH:nn") : "", "comment": rows.Comment });
	}

	// Sign-ins (2026-10-17)
	if (structKeyExists(arguments.member, "memberId") and val(arguments.member.memberId) gt 0) {
		for (b in getSignInsForAdmin(arguments.member.memberId)) {
			arrayAppend(data.signIns, { "signedIn": b.SignedIn, "ipAddress": b.IpAddress, "browser": b.HttpUserAgent, "how": b.Method });
		}
	}

	// Devices kept signed in
	rows = queryExecute("SELECT UserAgent, Created, LastUsed, Expires FROM MemberRememberToken WHERE BlogRef = :blogId AND MemberRef = :memberId ORDER BY LastUsed DESC",
		{ blogId = params.blogId, memberId = { value = arguments.member.memberId, cfsqltype = "cf_sql_integer" } });
	cfloop(query="rows") {
		arrayAppend(data.signedInDevices, {
			"browser": rows.UserAgent,
			"signedIn": isDate(rows.Created) ? dateTimeFormat(rows.Created, "yyyy-mm-dd HH:nn") : "",
			"lastUsed": isDate(rows.LastUsed) ? dateTimeFormat(rows.LastUsed, "yyyy-mm-dd HH:nn") : "",
			"until": isDate(rows.Expires) ? dateTimeFormat(rows.Expires, "yyyy-mm-dd") : ""
		});
	}
	return data;
}

public numeric function countUpcomingBookings(required struct member) output="false" hint="Upcoming bookings still on (shown before deleting the account)." {
	var count = 0;
	var b = "";
	for (b in getAccountBookings(arguments.member)) {
		if (b.upcoming and listFind("confirmed,pending", b.status)) {count++;}
	}
	return count;
}

public struct function deleteAccount(required string confirmEmail hint="The member types their address, so it can't happen by accident.", required boolean stopEmails) output="false" hint="Deletes the signed-in member's account: the member, their sign-in links and the devices kept signed in, and (when asked) every email subscription. Bookings, payments, form sign-ups and comments are the site owner's records and are kept. Returns { success, message }." {
	var member = getCurrentMember();
	var params = {};
	if (structIsEmpty(member)) {
		return { success: false, message: application.blog.t("signin.again") };
	}
	if (lCase(trim(arguments.confirmEmail)) neq lCase(member.email)) {
		return { success: false, message: application.blog.t("account.error.confirmEmail") };
	}
	removeMember(member.memberId, member.email, arguments.stopEmails);
	cflog(file="galaxieMembers", type="information", text=(request.galaxieLogSite ?: "") & "Member #member.memberId# deleted their account.");
	clearRememberCookie();
	endSession();
	return { success: true, message: "" };
}

public boolean function adminDeleteMember(required numeric memberId, required boolean stopEmails) output="false" hint="The site owner deletes a member (Members window): the same as the member deleting their own account. They're signed out everywhere at once, because every page checks the account still exists." {
	var member = getMember(arguments.memberId);
	if (structIsEmpty(member)) {
		return false;
	}
	removeMember(member.memberId, member.email, arguments.stopEmails);
	cflog(file="galaxieMembers", type="information", text=(request.galaxieLogSite ?: "") & "Member #member.memberId# was deleted by #session.userName ?: '?'#.");
	return true;
}

private void function removeMember(required numeric memberId, required string email, required boolean stopEmails) output="false" hint="Deletes a member, their sign-in links and remembered devices, and (when asked) their email subscriptions. Bookings, payments, form sign-ups and comments are the site owner's records and are kept." {
	var params = { blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" }, email = { value = lCase(arguments.email), cfsqltype = "cf_sql_varchar" }, memberId = { value = arguments.memberId, cfsqltype = "cf_sql_integer" } };
	// Their picture and its file, and the links from the visitor log (2026-10-17).
	try {
		removePicture(arguments.memberId);
		ensureVisitorTable();
		queryExecute("DELETE FROM MemberVisitor WHERE BlogRef = :blogId AND MemberRef = :memberId", params);
		ensureLoginLogTable();
		queryExecute("DELETE FROM MemberLoginLog WHERE BlogRef = :blogId AND MemberRef = :memberId", params);
		// Off the Trusted Commenters list (2026-11-07).
		ensureTrustedTable();
		queryExecute("DELETE FROM TrustedCommenter WHERE BlogRef = :blogId AND MemberRef = :memberId", params);
		// Their Google, Microsoft... sign-ins (2026-11-14).
		ensureIdentityTable();
		queryExecute("DELETE FROM MemberIdentity WHERE BlogRef = :blogId AND MemberRef = :memberId", params);
		// Member details (2026-11-19). The table may not be there yet on a blog where nobody has signed in since.
		try {queryExecute("DELETE FROM MemberDetail WHERE BlogRef = :blogId AND MemberRef = :memberId", params);} catch (database cfcatch) {}
		// Their passkeys (2026-11-19, step 9).
		passkeys().removeAllFor("member", arguments.memberId);
		// Out of every group (2026-11-19, step 3).
		if (structKeyExists(application, "memberGroups")) {application.memberGroups.removeMemberEverywhere(arguments.memberId);}
		// Their comments stay, but no longer show their picture (2026-11-15).
		ensureCommentMemberTable();
		queryExecute("DELETE FROM CommentMember WHERE BlogRef = :blogId AND MemberRef = :memberId", params);
	} catch (any cfcatch) {}
	transaction {
		queryExecute("DELETE FROM MemberRememberToken WHERE BlogRef = :blogId AND MemberRef = :memberId", params);
		queryExecute("DELETE FROM MemberLoginToken WHERE BlogRef = :blogId AND LOWER(Email) = :email", params);
		if (arguments.stopEmails) {
			queryExecute("DELETE FROM PostSubscriber WHERE SubscriberRef IN (SELECT SubscriberId FROM Subscriber WHERE BlogRef = :blogId AND LOWER(SubscriberEmail) = :email)", params);
			queryExecute("DELETE FROM Subscriber WHERE BlogRef = :blogId AND LOWER(SubscriberEmail) = :email", params);
			queryExecute("UPDATE #application.sqlComment# SET Subscribe = #application.sqlFalse# WHERE BlogRef = :blogId AND CommenterRef IN (SELECT CommenterId FROM Commenter WHERE LOWER(Email) = :email)", params);
		}
		queryExecute("DELETE FROM BlogMember WHERE BlogRef = :blogId AND MemberId = :memberId", params);
	}
}

public numeric function countRememberedDevices(required numeric memberId) output="false" hint="Devices the member is kept signed in on (Members window)." {
	return queryExecute("SELECT COUNT(*) AS n FROM MemberRememberToken WHERE BlogRef = :blogId AND MemberRef = :memberId AND Expires > :now",
		{ blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" }, memberId = { value = arguments.memberId, cfsqltype = "cf_sql_integer" }, now = { value = now(), cfsqltype = "cf_sql_timestamp" } }).n;
}

	public struct function addMember(required string email, string name="") output="false" hint="A member the site owner adds by email (2026-12-03), before they've signed in. Nothing is emailed. Their first sign-in with that address proves it's theirs. Someone who is a member already is found, not added again. { success, memberId, message }" {
		var address = lCase(trim(arguments.email));
		var found = [];
		var entity = "";
		if (not len(address) or len(address) gt 255 or not isValid("email", address)) {
			return { success: false, memberId: 0, message: "That doesn't look like an email address." };
		}
		transaction {
			found = ormExecuteQuery("FROM BlogMember WHERE BlogRef = :blogId AND Email = :email", { blogId = javacast("int", application.BlogDbObj.getBlogId()), email = address });
			if (arrayLen(found)) {
				entity = found[1];
			} else {
				entity = entityNew("BlogMember");
				entity.setBlogRef(javacast("int", application.BlogDbObj.getBlogId()));
				entity.setEmail(address);
				entity.setEmailVerified(false);
				entity.setName(left(trim(reReplace(arguments.name, "[[:cntrl:]]", " ", "all")), 125));
				entity.setPhone("");
				entity.setTimeZone("");
				entity.setStatus("active");
				entity.setCreated(now());
				entitySave(entity);
				ormFlush();
			}
		}
		return { success: true, memberId: entity.getMemberId(), message: "" };
	}

//  ********************************************************************************************************************
// 	Admin: the Members window
// *********************************************************************************************************************

public array function getMembersForAdmin() output="false" hint="Every member, newest first: [{ memberId, email, name, phone, status, created, lastSeen }]." {
	var rows = ormExecuteQuery("FROM BlogMember WHERE BlogRef = :blogId ORDER BY MemberId DESC", { blogId = javacast("int", application.BlogDbObj.getBlogId()) });
	var members = [];
	var row = "";
	for (row in rows) {
		arrayAppend(members, memberStruct(row));
	}
	return members;
}

public array function getPeopleForAdmin() output="false" hint="The combined Members list (2026-10-17, owner): everyone who isn't running the blog, one entry per email address, matched across member accounts, subscribers, bookings, event sign-ups, form sends and the profiles shown on the site. Built from the existing tables when the window opens; nothing is copied. Commenters are left out (owner). Newest activity first: [{ email, name, phone, memberId, memberStatus, isMember, onSite, personCardId, isSubscriber, subscriberConfirmed, bookings, signUps, forms, isUser, labels[], lastActivity, lastActivityText, since }]." {
	var params = { blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" }, yes = { value = true, cfsqltype = "cf_sql_bit" } };
	var people = {};
	var rows = "";
	var key = "";
	var person = {};
	var list = [];

	// One entry per lower-cased email; the name and phone come from the newest record that has one.
	var touch = function(required string email, string name = "", string phone = "", any when = "", string what = "") {
		var k = lCase(trim(arguments.email));
		if (!len(k) || !isValid("email", k)) { return {}; }
		if (!structKeyExists(people, k)) {
			people[k] = { email: k, name: "", phone: "", nameDate: "", memberId: 0, memberStatus: "", isMember: false, onSite: false, personCardId: 0,
				isSubscriber: false, subscriberConfirmed: false, bookings: 0, signUps: 0, forms: 0, isUser: false,
				labels: [], lastActivity: "", lastActivityText: "", since: "" };
		}
		var p = people[k];
		if (isDate(arguments.when)) {
			if (len(trim(arguments.name)) && (!isDate(p.nameDate) || dateCompare(arguments.when, p.nameDate) gt 0)) { p.name = trim(arguments.name); p.nameDate = arguments.when; }
			if (!isDate(p.lastActivity) || dateCompare(arguments.when, p.lastActivity) gt 0) { p.lastActivity = arguments.when; p.lastActivityText = arguments.what; }
			if (!isDate(p.since) || dateCompare(arguments.when, p.since) lt 0) { p.since = arguments.when; }
		} else if (len(trim(arguments.name)) && !len(p.name)) {
			p.name = trim(arguments.name);
		}
		if (len(trim(arguments.phone)) && !len(p.phone)) { p.phone = trim(arguments.phone); }
		return p;
	};

	// Member accounts
	rows = queryExecute("SELECT MemberId, Email, Name, Phone, Status, Created, LastSeen FROM BlogMember WHERE BlogRef = :blogId", params);
	cfloop(query="rows") {
		person = touch(rows.Email, rows.Name, rows.Phone, rows.Created, "Created an account");
		if (not structIsEmpty(person)) {
			person.isMember = true;
			person.memberId = rows.MemberId;
			person.memberStatus = len(rows.Status) ? rows.Status : "active";
			if (isDate(rows.LastSeen)) {touch(rows.Email, "", "", rows.LastSeen, "Signed in");}
		}
	}

	// Subscribers: unsubscribed ones are left out; ones who never confirmed are shown, marked.
	rows = queryExecute("SELECT SubscriberEmail, SubscriberVerified, #application.sqlDate# FROM Subscriber WHERE BlogRef = :blogId AND Active = :yes", params);
	cfloop(query="rows") {
		person = touch(rows.SubscriberEmail, "", "", rows.Date, "Subscribed");
		if (not structIsEmpty(person)) {
			person.isSubscriber = true;
			if (isBoolean(rows.SubscriberVerified) and rows.SubscriberVerified) {person.subscriberConfirmed = true;}
		}
	}

	// Bookings (not the ones held for a payment that never came)
	rows = queryExecute("
		SELECT b.Email, b.Name, b.Phone, b.Created, t.Name AS TypeName
		FROM Booking b
			LEFT JOIN BookingType t ON t.BookingTypeId = b.BookingTypeRef
		WHERE b.BlogRef = :blogId AND (b.Status IS NULL OR b.Status NOT IN ('held', 'expired'))", params);
	cfloop(query="rows") {
		person = touch(rows.Email, rows.Name, rows.Phone, rows.Created, "Booked " & (len(rows.TypeName) ? rows.TypeName : "a session"));
		if (not structIsEmpty(person)) {person.bookings++;}
	}

	// Event sign-ups and form sends (the answers given when booking belong to the booking)
	rows = queryExecute("
		SELECT s.Email, s.Name, s.Created, s.EventRef, w.Title AS FormTitle, p.Title AS PostTitle
		FROM WebFormSubmission s
			INNER JOIN WebForm w ON w.WebFormId = s.WebFormRef
			LEFT JOIN Post p ON p.PostId = s.PostRef
		WHERE w.BlogRef = :blogId
			AND s.WebFormSubmissionId NOT IN (SELECT bk.WebFormSubmissionRef FROM Booking bk WHERE bk.WebFormSubmissionRef > 0)
			AND (s.Status IS NULL OR s.Status NOT IN ('held', 'expired'))", params);
	cfloop(query="rows") {
		if (val(rows.EventRef) gt 0) {
			person = touch(rows.Email, rows.Name, "", rows.Created, "Signed up for " & (len(rows.PostTitle) ? rows.PostTitle : "an event"));
			if (not structIsEmpty(person)) {person.signUps++;}
		} else {
			person = touch(rows.Email, rows.Name, "", rows.Created, "Sent " & (len(rows.FormTitle) ? rows.FormTitle : "a form"));
			if (not structIsEmpty(person)) {person.forms++;}
		}
	}

	// Profiles shown on the site (People.cfc's cards for people who don't run the blog)
	try {
		rows = queryExecute("SELECT PersonCardId, DisplayName, Email, Active, Created FROM PersonCard WHERE BlogRef = :blogId", params);
		cfloop(query="rows") {
			person = touch(rows.Email, rows.DisplayName, "", rows.Created, "Added to the site");
			if (not structIsEmpty(person)) {
				person.personCardId = rows.PersonCardId;
				if (isBoolean(rows.Active) and rows.Active) {person.onSite = true;}
			}
		}
		// No PersonCard table yet: it's made the first time People is used.
	} catch (database cfcatch) {}

	// Also a user: only noted, users are never added to the list.
	rows = queryExecute("SELECT Email FROM Users WHERE BlogRef = :blogId", params);
	cfloop(query="rows") {
		key = lCase(trim(rows.Email));
		if (len(key) and structKeyExists(people, key)) {people[key].isUser = true;}
	}

	cfloop(collection=people, item="key") {
		person = people[key];
		if (person.isMember) {arrayAppend(person.labels, person.memberStatus eq "blocked" ? "Member (blocked)" : "Member");}
		if (person.onSite) {arrayAppend(person.labels, "On the site");}
		if (person.isSubscriber) {arrayAppend(person.labels, person.subscriberConfirmed ? "Subscriber" : "Subscriber (not confirmed)");}
		if (person.bookings) {arrayAppend(person.labels, "Booked " & person.bookings);}
		if (person.signUps) {arrayAppend(person.labels, "Signed up " & person.signUps);}
		if (person.forms) {arrayAppend(person.labels, "Forms " & person.forms);}
		structDelete(person, "nameDate");
		arrayAppend(list, person);
	}
	arraySort(list, function(a, b) {
		if (!isDate(a.lastActivity)) { return 1; }
		if (!isDate(b.lastActivity)) { return -1; }
		return dateCompare(b.lastActivity, a.lastActivity);
	});
	return list;
}

public struct function getPersonForAdmin(required string email) output="false" hint="One person from the combined Members list, by email address (window 98, 2026-10-17), or an empty struct. Also gives 'member': their account (getMember) when they have one, otherwise the same shape built from what they've sent, so the account functions below (bookings, sign-ups, emails, exportData) work for everyone." {
	var key = lCase(trim(arguments.email));
	var person = {};
	var found = {};
	for (person in getPeopleForAdmin()) {
		if (person.email eq key) {found = person;break;}
	}
	if (structIsEmpty(found)) {
		return {};
	}
	if (found.isMember) {
		found.member = getMember(found.memberId);
	}
	found.picture = found.memberId gt 0 ? getPicture(found.memberId) : "";
	if (not structKeyExists(found, "member") or structIsEmpty(found.member)) {
		found.member = { memberId: 0, email: found.email, name: found.name, phone: found.phone, timeZone: "", status: "", created: "", lastSeen: "" };
	}
	return found;
}

public string function invitationHtml(required string email, string language="" hint="The email's; empty is the page's.") output="false" hint="The 'create your account' line for a booking or event sign-up confirmation email (2026-10-17, owner: invite, don't create accounts behind people's backs). Empty when member accounts are off or the address already has an account. The link opens the site's sign-in window with the address filled in (assets/js/members.js reads memberJoin from the part of the link after the hash sign); that part isn't sent to the server, kept in its logs or seen by analytics." {
	var key = lCase(trim(arguments.email));
	if (not len(key) or not isValid("email", key) or not isEnabled() or isStruct(findMemberByEmail(key))) {
		return "";
	}
	return invitationLine(key, arguments.language);
}

public string function invitationLine(required string email, string language="" hint="The email's; empty is the page's.") output="false" hint="The line itself, whoever it is for: also in the Wording editor's preview (EmailPreview.cfc)." {
	var key = lCase(trim(arguments.email));
	var home = application.blog.languagesOn() and len(arguments.language) and len(application.blog.getTranslations().prefixFor(arguments.language)) ? application.blog.getHomeLink(arguments.language) : application.blogHostUrl & "/";
	return '<p style="clear: both;">' & replace(encodeForHtml(application.blog.t("email.createAccount", {}, arguments.language)), encodeForHtml("{link}"), '<a href="' & encodeForHtmlAttribute(home & "##memberJoin=" & urlEncodedFormat(key)) & '">' & encodeForHtml(application.blog.t("email.createAccountLink", {}, arguments.language)) & '</a>') & '</p>';
}

public array function getDeleteBlockers(required string email) output="false" hint="What stops a person being deleted from Members (2026-10-17, owner): an upcoming booking, a place at an upcoming event, or an event they host. Each is a sentence saying what to do first; an empty array means they can be deleted." {
	var key = lCase(trim(arguments.email));
	var blockers = [];
	var b = {};
	var rows = "";
	var nowInstant = createObject("java", "java.time.Instant").now();
	var person = getPersonForAdmin(key);
	var hosted = [];
	var title = "";
	// Upcoming bookings still on
	for (b in getAccountBookings({ email: key, timeZone: application.blog.getBlogTimeZoneId() }, application.blog.getAdminLanguage())) {
		if (b.upcoming and listFind("confirmed,pending", b.status)) {
			arrayAppend(blockers, "They have a booking on " & b.when & ". Cancel it first (open it under Bookings on their page).");
		}
	}
	// Places at upcoming events
	rows = queryExecute("
		SELECT e.EndUtc, e.Status AS EventStatus, p.Title AS PostTitle
		FROM WebFormSubmission s
			INNER JOIN BlogEvent e ON e.EventId = s.EventRef
			LEFT JOIN Post p ON p.PostId = e.PostRef
		WHERE e.BlogRef = :blogId AND s.EventRef > 0 AND LOWER(s.Email) = :email AND s.Status = 'confirmed'",
		{ blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" }, email = { value = key, cfsqltype = "cf_sql_varchar" } });
	cfloop(query="rows") {
		try {
			if (rows.EventStatus neq "cancelled" and len(rows.EndUtc) and nowInstant.isBefore(createObject("java", "java.time.Instant").parse(rows.EndUtc))) {
				arrayAppend(blockers, "They have a place at " & (len(rows.PostTitle) ? rows.PostTitle : "an upcoming event") & ". Cancel their place first, under the event's Sign-ups.");
			}
		} catch (any cfcatch) {}
	}
	// Events they host
	if (not structIsEmpty(person) and person.personCardId gt 0 and structKeyExists(application, "events")) {
		hosted = application.events.getPeople().getEventsUsing("guest:" & person.personCardId);
		for (title in hosted) {
			arrayAppend(blockers, "They host " & title & ". Choose another host for it first.");
		}
	}
	return blockers;
}

public struct function adminDeletePerson(required string email) output="false" hint="Delete everything (Members, 2026-10-17, owner's choice b): their account (signed out everywhere), sign-in links, email subscriptions and profile on the site are deleted; on past bookings, sign-ups and form sends the name, email, phone and answers are replaced with 'Deleted person', keeping the dates and amounts for the owner's records. Payments hold no personal details. Comments are left as they are. Refused while getDeleteBlockers finds anything. Returns { success, blockers[] }." {
	var key = lCase(trim(arguments.email));
	var result = { success: false, blockers: [] };
	var person = {};
	var params = {};
	if (not len(key) or not isValid("email", key)) {
		return result;
	}
	person = getPersonForAdmin(key);
	if (structIsEmpty(person)) {
		return result;
	}
	result.blockers = getDeleteBlockers(key);
	if (arrayLen(result.blockers)) {
		return result;
	}
	params = {
		blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" },
		email = { value = key, cfsqltype = "cf_sql_varchar" },
		deleted = { value = "Deleted person", cfsqltype = "cf_sql_varchar" },
		empty = { value = "", cfsqltype = "cf_sql_varchar" },
		emptyJson = { value = "{}", cfsqltype = "cf_sql_longvarchar" }
	};
	// The account first: removeMember has its own transaction, and deletes the subscriptions too.
	if (person.member.memberId gt 0) {
		removeMember(person.member.memberId, key, true);
	}
	transaction {
		queryExecute("UPDATE Booking SET Name = :deleted, Email = :empty, Phone = :empty, ManageToken = :empty WHERE BlogRef = :blogId AND LOWER(Email) = :email", params);
		queryExecute("
			UPDATE WebFormSubmission SET Name = :deleted, Email = :empty, ValuesJson = :emptyJson, ManageToken = :empty
			WHERE LOWER(Email) = :email AND WebFormRef IN (SELECT WebFormId FROM WebForm WHERE BlogRef = :blogId)", params);
		queryExecute("DELETE FROM PostSubscriber WHERE SubscriberRef IN (SELECT SubscriberId FROM Subscriber WHERE BlogRef = :blogId AND LOWER(SubscriberEmail) = :email)", params);
		queryExecute("DELETE FROM Subscriber WHERE BlogRef = :blogId AND LOWER(SubscriberEmail) = :email", params);
		queryExecute("UPDATE #application.sqlComment# SET Subscribe = #application.sqlFalse# WHERE BlogRef = :blogId AND CommenterRef IN (SELECT CommenterId FROM Commenter WHERE LOWER(Email) = :email)", params);
		queryExecute("DELETE FROM MemberLoginToken WHERE BlogRef = :blogId AND LOWER(Email) = :email", params);
		try {
			queryExecute("DELETE FROM PersonCard WHERE BlogRef = :blogId AND LOWER(Email) = :email", params);
			// No PersonCard table yet: nothing to delete.
		} catch (database cfcatch) {}
	}
	cflog(file="galaxieMembers", type="information", text=(request.galaxieLogSite ?: "") & "A person was deleted from Members by #session.userName ?: '?'#.");
	result.success = true;
	return result;
}

//  ********************************************************************************************************************
// 	The member's picture (2026-10-17, owner): the round picture in the menu instead of their initials, in My account and in the
// 	admin. Kept in its own small table (MemberPicture, made the first time it's needed) rather than a new BlogMember column:
// 	ORM only adds columns when the whole application restarts, and BlogMember is read on every page.
// *********************************************************************************************************************

private void function ensureIdentityTable() output="false" hint="Creates the MemberIdentity table if it isn't there yet: the Google, Microsoft... accounts members sign in with (2026-11-14). Separate from UserIdentity, which is for admin users." {
	var updaterPath = "";
	var updater = "";
	if (structKeyExists(variables, "identityTableReady")) {
		return;
	}
	updaterPath = len(application.baseProxyUrl) ? application.baseComponentPath & ".models.DatabaseUpdater" : "models.DatabaseUpdater";
	updater = createObject("component", updaterPath).init(application.rootDirectoryPath, application.blogIniPath);
	if (not len(application.databaseType ?: "")) {
		application.databaseType = getProfileString(application.blogIniPath, "default", "databaseType");
	}
	updater.createTableIfMissing("MemberIdentity", {
		sqlServer: "CREATE TABLE MemberIdentity (MemberIdentityId INT IDENTITY(1,1) NOT NULL PRIMARY KEY, BlogRef INT NOT NULL, MemberRef INT NOT NULL, Provider NVARCHAR(30) NOT NULL, Subject NVARCHAR(255) NOT NULL, Email NVARCHAR(255) NULL, Created DATETIME NOT NULL, LastUsed DATETIME NULL, CONSTRAINT UQ_MemberIdentity UNIQUE (BlogRef, Provider, Subject))",
		mySql: "CREATE TABLE MemberIdentity (MemberIdentityId INT NOT NULL AUTO_INCREMENT PRIMARY KEY, BlogRef INT NOT NULL, MemberRef INT NOT NULL, Provider VARCHAR(30) NOT NULL, Subject VARCHAR(255) NOT NULL, Email VARCHAR(255) NULL, Created DATETIME NOT NULL, LastUsed DATETIME NULL, UNIQUE KEY UQ_MemberIdentity (BlogRef, Provider, Subject)) DEFAULT CHARSET=utf8mb4",
		postgre: "CREATE TABLE MemberIdentity (MemberIdentityId SERIAL PRIMARY KEY, BlogRef INT NOT NULL, MemberRef INT NOT NULL, Provider VARCHAR(30) NOT NULL, Subject VARCHAR(255) NOT NULL, Email VARCHAR(255) NULL, Created TIMESTAMP NOT NULL, LastUsed TIMESTAMP NULL, CONSTRAINT UQ_MemberIdentity UNIQUE (BlogRef, Provider, Subject))"
	});
	variables.identityTableReady = true;
}

private void function ensurePictureTable() output="false" hint="Creates the MemberPicture table if it isn't there yet (DatabaseUpdater.createTableIfMissing), once per application start." {
	var updaterPath = "";
	var updater = "";
	if (structKeyExists(variables, "pictureTableReady")) {
		return;
	}
	updaterPath = len(application.baseProxyUrl) ? application.baseComponentPath & ".models.DatabaseUpdater" : "models.DatabaseUpdater";
	updater = createObject("component", updaterPath).init(application.rootDirectoryPath, application.blogIniPath);
	// createTableIfMissing picks the SQL by application.databaseType, which only the updater sets (see People.cfc ensureTable).
	if (not len(application.databaseType ?: "")) {
		application.databaseType = getProfileString(application.blogIniPath, "default", "databaseType");
	}
	updater.createTableIfMissing("MemberPicture", {
		sqlServer: "CREATE TABLE MemberPicture (MemberPictureId INT IDENTITY(1,1) NOT NULL PRIMARY KEY, BlogRef INT NOT NULL, MemberRef INT NOT NULL, Picture NVARCHAR(500) NOT NULL, Updated DATETIME NOT NULL)",
		mySql: "CREATE TABLE MemberPicture (MemberPictureId INT NOT NULL AUTO_INCREMENT PRIMARY KEY, BlogRef INT NOT NULL, MemberRef INT NOT NULL, Picture VARCHAR(500) NOT NULL, Updated DATETIME NOT NULL) DEFAULT CHARSET=utf8mb4",
		postgre: "CREATE TABLE MemberPicture (MemberPictureId SERIAL PRIMARY KEY, BlogRef INT NOT NULL, MemberRef INT NOT NULL, Picture VARCHAR(500) NOT NULL, Updated TIMESTAMP NOT NULL)"
	});
	variables.pictureTableReady = true;
}

//  ********************************************************************************************************************
// 	The member's picture on their comments (2026-11-15, owner). A comment shows a member's picture only when that member was
// 	signed in when they posted it, with their own email: never matched by the email typed in the form, which anyone can type.
// 	The link is its own small table (CommentMember), for the same reason as MemberPicture. Everyone else keeps Gravatar.
// *********************************************************************************************************************

private void function ensureCommentMemberTable() output="false" hint="Creates the CommentMember table if it isn't there yet, once per application start." {
	var updaterPath = "";
	var updater = "";
	if (structKeyExists(variables, "commentMemberTableReady")) {
		return;
	}
	updaterPath = len(application.baseProxyUrl) ? application.baseComponentPath & ".models.DatabaseUpdater" : "models.DatabaseUpdater";
	updater = createObject("component", updaterPath).init(application.rootDirectoryPath, application.blogIniPath);
	if (not len(application.databaseType ?: "")) {
		application.databaseType = getProfileString(application.blogIniPath, "default", "databaseType");
	}
	updater.createTableIfMissing("CommentMember", {
		sqlServer: "CREATE TABLE CommentMember (CommentMemberId INT IDENTITY(1,1) NOT NULL PRIMARY KEY, BlogRef INT NOT NULL, CommentRef INT NOT NULL, MemberRef INT NOT NULL, Created DATETIME NOT NULL)",
		mySql: "CREATE TABLE CommentMember (CommentMemberId INT NOT NULL AUTO_INCREMENT PRIMARY KEY, BlogRef INT NOT NULL, CommentRef INT NOT NULL, MemberRef INT NOT NULL, Created DATETIME NOT NULL) DEFAULT CHARSET=utf8mb4",
		postgre: "CREATE TABLE CommentMember (CommentMemberId SERIAL PRIMARY KEY, BlogRef INT NOT NULL, CommentRef INT NOT NULL, MemberRef INT NOT NULL, Created TIMESTAMP NOT NULL)"
	});
	variables.commentMemberTableReady = true;
}

public void function linkComment(required numeric commentId, required string commenterEmail hint="The email saved on the comment.") output="false" hint="Notes that the signed-in member posted this comment, when the email on it is theirs, so it shows their picture. Never breaks posting a comment." {
	var member = {};
	try {
		member = getCurrentMember();
		if (structIsEmpty(member) or arguments.commentId lte 0 or lCase(trim(arguments.commenterEmail)) neq lCase(trim(member.email))) {
			return;
		}
		ensureCommentMemberTable();
		queryExecute("INSERT INTO CommentMember (BlogRef, CommentRef, MemberRef, Created) VALUES (:blogId, :commentId, :memberId, :now)",
			{ blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" }, commentId = { value = arguments.commentId, cfsqltype = "cf_sql_integer" },
			  memberId = { value = member.memberId, cfsqltype = "cf_sql_integer" }, now = { value = now(), cfsqltype = "cf_sql_timestamp" } });
	} catch (any cfcatch) {cflog(file="galaxieMembers", type="warning", text=(request.galaxieLogSite ?: "") & "A comment couldn't be linked to its member: #cfcatch.message#");}
}

public struct function getCommentPictures(required array commentIds) output="false" hint="{ commentId: picture address } for the comments posted by a signed-in member who has a picture (and isn't blocked). One query for a whole post. An empty struct when there are none or anything goes wrong." {
	var pictures = {};
	var rows = "";
	if (not arrayLen(arguments.commentIds) or not isEnabled()) {
		return pictures;
	}
	try {
		ensureCommentMemberTable();
		ensurePictureTable();
		rows = queryExecute("
			SELECT cm.CommentRef, p.Picture
			FROM CommentMember cm
				INNER JOIN MemberPicture p ON p.MemberRef = cm.MemberRef AND p.BlogRef = cm.BlogRef
				INNER JOIN BlogMember m ON m.MemberId = cm.MemberRef AND m.BlogRef = cm.BlogRef
			WHERE cm.BlogRef = :blogId AND cm.CommentRef IN (:ids) AND (m.Status IS NULL OR m.Status <> 'blocked')
			ORDER BY p.MemberPictureId",
			{ blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" }, ids = { value = arrayToList(arguments.commentIds), cfsqltype = "cf_sql_integer", list = true } });
		cfloop(query="rows") {
			pictures[rows.CommentRef] = rows.Picture;
		}
		// A picture must never break a page.
	} catch (any cfcatch) {pictures = {};}
	return pictures;
}

public string function getCommentEmailPicture(required numeric commentId, required string email) output="false" hint="For the new-comment emails (2026-11-15): the full address of the picture shown next to this comment on the site. The member's own picture when a signed-in member posted it, else their Gravatar." {
	var pictures = {};
	try {
		pictures = getCommentPictures([arguments.commentId]);
	} catch (any cfcatch) {pictures = {};}
	if (structKeyExists(pictures, arguments.commentId) and len(pictures[arguments.commentId])) {
		// Saved as /images/photo/member/...: an email needs the whole address.
		return left(pictures[arguments.commentId], 1) eq "/" ? application.blogHostUrl & pictures[arguments.commentId] : pictures[arguments.commentId];
	}
	return application.Udf.gravatarUrl(arguments.email);
}

public string function getPicture(required numeric memberId) output="false" hint="The web address of a member's picture, or '' when they haven't uploaded one." {
	var rows = "";
	if (arguments.memberId lte 0) {
		return "";
	}
	try {
		ensurePictureTable();
		rows = queryExecute("SELECT Picture FROM MemberPicture WHERE BlogRef = :blogId AND MemberRef = :memberId ORDER BY MemberPictureId DESC",
			{ blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" }, memberId = { value = arguments.memberId, cfsqltype = "cf_sql_integer" } });
		return rows.recordCount ? rows.Picture : "";
		// A picture must never break a page.
	} catch (any cfcatch) {return "";}
}

public string function getProfilePicture(required numeric memberId) output="false" hint="The profile picture of the blog user (an author or administrator, Users.ProfilePicture) with the member's email, or ''. Used in the menu circle and My account when the member hasn't uploaded their own picture (owner, 2026-10-25)." {
	var rows = "";
	if (arguments.memberId lte 0) {
		return "";
	}
	try {
		rows = queryExecute("
			SELECT u.ProfilePicture
			FROM BlogMember m INNER JOIN Users u ON LOWER(u.Email) = LOWER(m.Email) AND u.BlogRef = m.BlogRef
			WHERE m.MemberId = :memberId AND m.BlogRef = :blogId AND u.ProfilePicture IS NOT NULL AND u.ProfilePicture #application.sqlNotBlank#",
			{ blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" }, memberId = { value = arguments.memberId, cfsqltype = "cf_sql_integer" } });
		return rows.recordCount ? trim(rows.ProfilePicture) : "";
		// A picture must never break a page.
	} catch (any cfcatch) {return "";}
}

public void function setPicture(required numeric memberId, required string url) output="false" hint="Saves a member's new picture, removing the old one and its file." {
	removePicture(arguments.memberId);
	queryExecute("INSERT INTO MemberPicture (BlogRef, MemberRef, Picture, Updated) VALUES (:blogId, :memberId, :picture, :now)",
		{ blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" }, memberId = { value = arguments.memberId, cfsqltype = "cf_sql_integer" },
		  picture = { value = arguments.url, cfsqltype = "cf_sql_varchar" }, now = { value = now(), cfsqltype = "cf_sql_timestamp" } });
}

public void function removePicture(required numeric memberId) output="false" hint="Removes a member's picture and its file (the member, or the site owner from their page in Members)." {
	var old = getPicture(arguments.memberId);
	var path = "";
	ensurePictureTable();
	// Only files this feature made are deleted: /images/photo/member/
	if (len(old) and findNoCase(application.baseUrl & "/images/photo/member/", old) eq 1) {
		path = expandPath(old);
		try {
			if (fileExists(path)) {fileDelete(path);}
		} catch (any cfcatch) {cflog(file="galaxieMembers", type="warning", text=(request.galaxieLogSite ?: "") & "A member's old picture file could not be deleted: #cfcatch.message#");}
	}
	queryExecute("DELETE FROM MemberPicture WHERE BlogRef = :blogId AND MemberRef = :memberId",
		{ blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" }, memberId = { value = arguments.memberId, cfsqltype = "cf_sql_integer" } });
}

//  ********************************************************************************************************************
// 	Members in the visitor log (2026-10-17, owner): while a member is signed in, their visitor record (the AnonymousUser the
// 	gauid cookie points to) is linked to them, so the admin's visitor screens show their picture and name instead of only a
// 	browser. Its own small table (MemberVisitor), made the first time it's needed, like MemberPicture.
// *********************************************************************************************************************

private void function ensureVisitorTable() output="false" hint="Creates the MemberVisitor table if it isn't there yet, once per application start." {
	var updaterPath = "";
	var updater = "";
	if (structKeyExists(variables, "visitorTableReady")) {
		return;
	}
	updaterPath = len(application.baseProxyUrl) ? application.baseComponentPath & ".models.DatabaseUpdater" : "models.DatabaseUpdater";
	updater = createObject("component", updaterPath).init(application.rootDirectoryPath, application.blogIniPath);
	if (not len(application.databaseType ?: "")) {
		application.databaseType = getProfileString(application.blogIniPath, "default", "databaseType");
	}
	updater.createTableIfMissing("MemberVisitor", {
		sqlServer: "CREATE TABLE MemberVisitor (MemberVisitorId INT IDENTITY(1,1) NOT NULL PRIMARY KEY, BlogRef INT NOT NULL, MemberRef INT NOT NULL, AnonymousUserRef INT NOT NULL, Updated DATETIME NOT NULL)",
		mySql: "CREATE TABLE MemberVisitor (MemberVisitorId INT NOT NULL AUTO_INCREMENT PRIMARY KEY, BlogRef INT NOT NULL, MemberRef INT NOT NULL, AnonymousUserRef INT NOT NULL, Updated DATETIME NOT NULL) DEFAULT CHARSET=utf8mb4",
		postgre: "CREATE TABLE MemberVisitor (MemberVisitorId SERIAL PRIMARY KEY, BlogRef INT NOT NULL, MemberRef INT NOT NULL, AnonymousUserRef INT NOT NULL, Updated TIMESTAMP NOT NULL)"
	});
	variables.visitorTableReady = true;
}

public void function linkVisitor(required anonymousUserId) output="false" hint="Notes that a visitor record belongs to the signed-in member (includes/templates/core/visitorTracking.cfm). Once per session per visitor record; never breaks a page." {
	var memberId = 0;
	var key = "";
	var params = {};
	try {
		if (not structKeyExists(session, "galaxieMember") or not val(arguments.anonymousUserId)) {
			return;
		}
		memberId = val(session.galaxieMember.memberId);
		key = memberId & "-" & val(arguments.anonymousUserId);
		if (memberId lte 0 or (structKeyExists(session, "galaxieMemberVisitorLinked") and session.galaxieMemberVisitorLinked eq key)) {
			return;
		}
		ensureVisitorTable();
		params = { blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" }, memberId = { value = memberId, cfsqltype = "cf_sql_integer" },
			anonymousUserId = { value = val(arguments.anonymousUserId), cfsqltype = "cf_sql_integer" }, now = { value = now(), cfsqltype = "cf_sql_timestamp" } };
		// A shared computer: the record now belongs to whoever signed in last.
		queryExecute("DELETE FROM MemberVisitor WHERE BlogRef = :blogId AND AnonymousUserRef = :anonymousUserId AND MemberRef <> :memberId", params);
		if (not queryExecute("SELECT COUNT(*) AS n FROM MemberVisitor WHERE BlogRef = :blogId AND AnonymousUserRef = :anonymousUserId", params).n) {
			queryExecute("INSERT INTO MemberVisitor (BlogRef, MemberRef, AnonymousUserRef, Updated) VALUES (:blogId, :memberId, :anonymousUserId, :now)", params);
		}
		session.galaxieMemberVisitorLinked = key;
	} catch (any cfcatch) {}
}

public struct function getVisitorMembers(required string anonymousUserIds hint="A list of AnonymousUserIds.") output="false" hint="The members behind visitor records, for the admin's visitor screens: { anonymousUserId: { memberId, name, email, picture } }." {
	var found = {};
	var ids = "";
	var rows = "";
	var pictures = {};
	for (ids in listToArray(arguments.anonymousUserIds)) {
		if (val(ids)) {found[val(ids)] = "";}
	}
	if (structIsEmpty(found)) {
		return {};
	}
	try {
		ensureVisitorTable();
		ensurePictureTable();
		rows = queryExecute("
			SELECT v.AnonymousUserRef, m.MemberId, m.Name, m.Email, p.Picture, u.ProfilePicture
			FROM MemberVisitor v
				INNER JOIN BlogMember m ON m.MemberId = v.MemberRef
				LEFT JOIN MemberPicture p ON p.MemberRef = m.MemberId AND p.BlogRef = v.BlogRef
				LEFT JOIN Users u ON LOWER(u.Email) = LOWER(m.Email) AND u.BlogRef = v.BlogRef
			WHERE v.BlogRef = :blogId AND v.AnonymousUserRef IN (:ids)",
			{ blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" }, ids = { value = structKeyList(found), cfsqltype = "cf_sql_integer", list = true } });
		found = {};
		cfloop(query="rows") {
			// Their own picture, else the profile picture of a blog user with their email (2026-10-25).
			found[rows.AnonymousUserRef] = { memberId: rows.MemberId, name: len(trim(rows.Name)) ? trim(rows.Name) : rows.Email, email: rows.Email, picture: len(trim(rows.Picture ?: "")) ? rows.Picture : trim(rows.ProfilePicture ?: "") };
		}
		return found;
	} catch (any cfcatch) {return {};}
}

//  ********************************************************************************************************************
// 	Member sign-ins (2026-10-17, owner): every time a member signs in, like the admin log does for admin users - the IP address,
// 	the browser and how they signed in. Shown in the Member sign-ins grid (window 105). Its own small table (MemberLoginLog),
// 	made the first time it's needed. Deleted with the member; part of their Download my data.
// *********************************************************************************************************************

private void function ensureLoginLogTable() output="false" hint="Creates the MemberLoginLog table if it isn't there yet, once per application start." {
	var updaterPath = "";
	var updater = "";
	if (structKeyExists(variables, "loginLogTableReady")) {
		return;
	}
	updaterPath = len(application.baseProxyUrl) ? application.baseComponentPath & ".models.DatabaseUpdater" : "models.DatabaseUpdater";
	updater = createObject("component", updaterPath).init(application.rootDirectoryPath, application.blogIniPath);
	if (not len(application.databaseType ?: "")) {
		application.databaseType = getProfileString(application.blogIniPath, "default", "databaseType");
	}
	updater.createTableIfMissing("MemberLoginLog", {
		sqlServer: "CREATE TABLE MemberLoginLog (MemberLoginLogId INT IDENTITY(1,1) NOT NULL PRIMARY KEY, BlogRef INT NOT NULL, MemberRef INT NOT NULL, IpAddress NVARCHAR(64) NULL, HttpUserAgent NVARCHAR(500) NULL, Method NVARCHAR(30) NULL, Created DATETIME NOT NULL)",
		mySql: "CREATE TABLE MemberLoginLog (MemberLoginLogId INT NOT NULL AUTO_INCREMENT PRIMARY KEY, BlogRef INT NOT NULL, MemberRef INT NOT NULL, IpAddress VARCHAR(64) NULL, HttpUserAgent VARCHAR(500) NULL, Method VARCHAR(30) NULL, Created DATETIME NOT NULL) DEFAULT CHARSET=utf8mb4",
		postgre: "CREATE TABLE MemberLoginLog (MemberLoginLogId SERIAL PRIMARY KEY, BlogRef INT NOT NULL, MemberRef INT NOT NULL, IpAddress VARCHAR(64) NULL, HttpUserAgent VARCHAR(500) NULL, Method VARCHAR(30) NULL, Created TIMESTAMP NOT NULL)"
	});
	variables.loginLogTableReady = true;
}

public void function logSignIn(required numeric memberId, string method="Email link" hint="How they signed in: Email link (and later Google, Facebook).") output="false" hint="Writes one sign-in to the log. Never stops a sign-in." {
	try {
		ensureLoginLogTable();
		queryExecute("INSERT INTO MemberLoginLog (BlogRef, MemberRef, IpAddress, HttpUserAgent, Method, Created) VALUES (:blogId, :memberId, :ip, :agent, :method, :now)",
			{ blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" }, memberId = { value = arguments.memberId, cfsqltype = "cf_sql_integer" },
			  ip = { value = left(application.blog.getIpAddress(), 64), cfsqltype = "cf_sql_varchar" }, agent = { value = left(CGI.HTTP_USER_AGENT, 500), cfsqltype = "cf_sql_varchar" },
			  method = { value = left(arguments.method, 30), cfsqltype = "cf_sql_varchar" }, now = { value = now(), cfsqltype = "cf_sql_timestamp" } });
	} catch (any cfcatch) {cflog(file="galaxieMembers", type="warning", text=(request.galaxieLogSite ?: "") & "A member sign-in could not be logged: #cfcatch.message#");}
}

public array function getSignInsForAdmin(numeric memberId="0" hint="One member's sign-ins, or 0 for everyone's.") output="false" hint="Member sign-ins for the grid (window 105), newest first, the last 10000: [{ MemberId, MemberName, MemberEmail, MemberPicture, IpAddress, HttpUserAgent, Method, SignedIn (yyyy-mm-dd HH:nn) }]. Keys are quoted so they keep their case in the JSON." {
	var rows = "";
	var list = [];
	try {
		ensureLoginLogTable();
		ensurePictureTable();
		rows = queryExecute("
			SELECT l.MemberRef, l.IpAddress, l.HttpUserAgent, l.Method, l.Created, m.Name, m.Email, p.Picture
			FROM MemberLoginLog l
				INNER JOIN BlogMember m ON m.MemberId = l.MemberRef
				LEFT JOIN MemberPicture p ON p.MemberRef = l.MemberRef AND p.BlogRef = l.BlogRef
			WHERE l.BlogRef = :blogId" & (arguments.memberId gt 0 ? " AND l.MemberRef = :memberId" : "") & "
			ORDER BY l.Created DESC",
			{ blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" }, memberId = { value = arguments.memberId, cfsqltype = "cf_sql_integer" } },
			{ maxrows = 10000 });
		cfloop(query="rows") {
			arrayAppend(list, {
				"MemberId": rows.MemberRef,
				"MemberName": len(trim(rows.Name)) ? trim(rows.Name) : rows.Email,
				"MemberEmail": rows.Email,
				"MemberPicture": isNull(rows.Picture) ? "" : rows.Picture,
				"IpAddress": rows.IpAddress,
				"HttpUserAgent": rows.HttpUserAgent,
				"Method": rows.Method,
				"SignedIn": isDate(rows.Created) ? dateTimeFormat(rows.Created, "yyyy-mm-dd HH:nn") : ""
			});
		}
	} catch (any cfcatch) {cflog(file="galaxieMembers", type="error", text=(request.galaxieLogSite ?: "") & "Member sign-ins could not be read: #cfcatch.message#");}
	return list;
}

public boolean function setMemberStatus(required numeric memberId, required string status) output="false" hint="Blocks (signed out everywhere at once) or unblocks a member." {
	var entity = "";
	if (not listFind("active,blocked", arguments.status)) {
		return false;
	}
	transaction {
		entity = entityLoadByPK("BlogMember", javacast("int", arguments.memberId));
		if (isNull(entity) or entity.getBlogRef() neq application.BlogDbObj.getBlogId()) {
			return false;
		}
		entity.setStatus(arguments.status);
		entitySave(entity);
		if (arguments.status eq "blocked") {
			ormExecuteQuery("DELETE FROM MemberRememberToken WHERE BlogRef = :blogId AND MemberRef = :memberId", { blogId = javacast("int", application.BlogDbObj.getBlogId()), memberId = javacast("int", arguments.memberId) });
		}
	}
	return true;
}

//  ********************************************************************************************************************
// 	Trusted commenters (2026-11-07, owner: "auto approve posts from certain members ... we need another interface to select
// 	certain users"). The site owner picks members in the Trusted Commenters window (window 125); a comment from one of them is
// 	approved straight away, but only while they are signed in as that member - the comment form's name and email can be typed by
// 	anyone, the member sign-in can't (it takes the one-time link sent to their inbox). Nobody is on the list until the owner adds
// 	them. The list is its own table (TrustedCommenter), so a member's record is unchanged; it makes itself on first use.
// *********************************************************************************************************************

public struct function getTrustedCommenter() output="false" hint="The signed-in member when they are on the Trusted Commenters list, otherwise an empty struct. Used when a comment is posted." {
	var member = getCurrentMember();
	if (structIsEmpty(member) or not isTrustedCommenter(member.memberId)) {
		return {};
	}
	return member;
}

public boolean function isTrustedCommenter(required numeric memberId) output="false" {
	var found = "";
	try {
		ensureTrustedTable();
		found = queryExecute("SELECT TrustedCommenterId FROM TrustedCommenter WHERE BlogRef = :blogId AND MemberRef = :memberId",
			{ blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" }, memberId = { value = arguments.memberId, cfsqltype = "cf_sql_integer" } });
		return found.recordCount gt 0;
	} catch (any cfcatch) {
		cflog(file="galaxieMembers", type="error", text=(request.galaxieLogSite ?: "") & "The Trusted Commenters list could not be read: #cfcatch.message#");
		return false;
	}
}

public array function getTrustedCommenters() output="false" hint="The Trusted Commenters window's list, newest first: [{ memberId, name, email, status, added (yyyy-mm-dd), addedBy, comments }]. comments = their comments showing (approved) since they were added; a comment that only typed their email waits, so it is not counted." {
	var rows = "";
	var list = [];
	var params = { blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" } };
	try {
		ensureTrustedTable();
		rows = queryExecute("
			SELECT t.MemberRef, t.Added, t.AddedBy, m.Name, m.Email, m.Status,
				(SELECT COUNT(*) FROM #application.sqlComment# c INNER JOIN Commenter r ON r.CommenterId = c.CommenterRef
				 WHERE c.BlogRef = t.BlogRef AND LOWER(r.Email) = LOWER(m.Email) AND c.DatePosted >= t.Added AND c.Approved = #application.sqlTrue#) AS CommentCount
			FROM TrustedCommenter t INNER JOIN BlogMember m ON m.MemberId = t.MemberRef
			WHERE t.BlogRef = :blogId
			ORDER BY t.Added DESC", params);
		cfloop(query="rows") {
			arrayAppend(list, {
				"memberId": rows.MemberRef,
				"name": len(trim(rows.Name)) ? trim(rows.Name) : rows.Email,
				"email": rows.Email,
				"status": len(trim(rows.Status)) ? rows.Status : "active",
				"added": isDate(rows.Added) ? dateFormat(rows.Added, "yyyy-mm-dd") : "",
				"addedBy": rows.AddedBy ?: "",
				"comments": val(rows.CommentCount)
			});
		}
	} catch (any cfcatch) {cflog(file="galaxieMembers", type="error", text=(request.galaxieLogSite ?: "") & "The Trusted Commenters list could not be read: #cfcatch.message#");}
	return list;
}

public array function findMembersToTrust(string term="") output="false" hint="The Trusted Commenters window's Add a person search: members who aren't on the list, matching a name or email. Those who can be added (active, and signed in at least once, so the emailed link has confirmed their address) come first; the others are shown too, with why they can't be added yet (2026-12-12, owner: Ben, a real member, wasn't found and nothing said why). [{ memberId, name, email, canAdd, reason }], at most 20." {
	var rows = "";
	var list = [];
	// Not "term": Adobe ColdFusion won't compile a local variable with the same name as an argument.
	var searchTerm = lCase(trim(arguments.term));
	try {
		ensureTrustedTable();
		/* Verified and IsActive are worked out in SQL, so a BIT column reads the same on MariaDB (Lucee) and SQL Server (Adobe CF).
		A member with no name still matches by email (LOWER(NULL) LIKE ... is just not true). */
		rows = queryExecute("
			SELECT m.MemberId, m.Name, m.Email,
				CASE WHEN m.EmailVerified = :yes THEN 1 ELSE 0 END AS Verified,
				CASE WHEN m.Status IS NULL OR m.Status = 'active' THEN 1 ELSE 0 END AS IsActive
			FROM BlogMember m
			WHERE m.BlogRef = :blogId
				AND m.MemberId NOT IN (SELECT t.MemberRef FROM TrustedCommenter t WHERE t.BlogRef = :blogId)" &
				(len(searchTerm) ? " AND (LOWER(m.Name) LIKE :term OR LOWER(m.Email) LIKE :term)" : "") & "
			ORDER BY CASE WHEN (m.Status IS NULL OR m.Status = 'active') AND m.EmailVerified = :yes THEN 0 ELSE 1 END, m.Name, m.Email",
			{ blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" }, yes = { value = 1, cfsqltype = "cf_sql_bit" },
			  term = { value = "%" & left(searchTerm, 100) & "%", cfsqltype = "cf_sql_varchar" } },
			{ maxrows = 20 });
		cfloop(query="rows") {
			arrayAppend(list, {
				"memberId": rows.MemberId,
				"name": len(trim(rows.Name)) ? trim(rows.Name) : rows.Email,
				"email": rows.Email,
				"canAdd": val(rows.IsActive) eq 1 and val(rows.Verified) eq 1,
				"reason": val(rows.IsActive) neq 1 ? "blocked" : (val(rows.Verified) neq 1 ? "hasn't signed in yet" : "")
			});
		}
	} catch (any cfcatch) {cflog(file="galaxieMembers", type="error", text=(request.galaxieLogSite ?: "") & "Members could not be searched for the Trusted Commenters list: #cfcatch.message#");}
	return list;
}

public struct function addTrustedCommenter(required numeric memberId) output="false" hint="Adds a member to the Trusted Commenters list. { success, message }" {
	var member = getMember(arguments.memberId);
	var entity = "";
	if (structIsEmpty(member)) {
		return { success: false, message: "That member no longer exists." };
	}
	if (member.status neq "active") {
		return { success: false, message: "That member is blocked. Unblock them in the Members window first." };
	}
	// Only someone whose address the sign-in link has confirmed.
	entity = entityLoadByPK("BlogMember", javacast("int", arguments.memberId));
	if (isNull(entity) or not (isBoolean(entity.getEmailVerified() ?: false) and entity.getEmailVerified())) {
		return { success: false, message: "That member hasn't signed in yet, so their email address isn't confirmed." };
	}
	if (isTrustedCommenter(arguments.memberId)) {
		return { success: true, message: "" };
	}
	queryExecute("INSERT INTO TrustedCommenter (BlogRef, MemberRef, Added, AddedBy) VALUES (:blogId, :memberId, :now, :addedBy)",
		{ blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" }, memberId = { value = arguments.memberId, cfsqltype = "cf_sql_integer" },
		  now = { value = now(), cfsqltype = "cf_sql_timestamp" }, addedBy = { value = left(session.userName ?: "", 125), cfsqltype = "cf_sql_varchar" } });
	cflog(file="galaxieMembers", type="information", text=(request.galaxieLogSite ?: "") & "Member #arguments.memberId# was added to the Trusted Commenters list by #session.userName ?: '?'#.");
	return { success: true, message: "" };
}

public boolean function removeTrustedCommenter(required numeric memberId) output="false" hint="Takes a member off the Trusted Commenters list: their next comment waits for approval again." {
	ensureTrustedTable();
	queryExecute("DELETE FROM TrustedCommenter WHERE BlogRef = :blogId AND MemberRef = :memberId",
		{ blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" }, memberId = { value = arguments.memberId, cfsqltype = "cf_sql_integer" } });
	cflog(file="galaxieMembers", type="information", text=(request.galaxieLogSite ?: "") & "Member #arguments.memberId# was taken off the Trusted Commenters list by #session.userName ?: '?'#.");
	return true;
}

private void function ensureTrustedTable() output="false" hint="Creates the TrustedCommenter table if it isn't there yet, once per application start." {
	var updaterPath = "";
	var updater = "";
	if (structKeyExists(variables, "trustedTableReady")) {
		return;
	}
	updaterPath = len(application.baseProxyUrl) ? application.baseComponentPath & ".models.DatabaseUpdater" : "models.DatabaseUpdater";
	updater = createObject("component", updaterPath).init(application.rootDirectoryPath, application.blogIniPath);
	if (not len(application.databaseType ?: "")) {
		application.databaseType = getProfileString(application.blogIniPath, "default", "databaseType");
	}
	updater.createTableIfMissing("TrustedCommenter", {
		sqlServer: "CREATE TABLE TrustedCommenter (TrustedCommenterId INT IDENTITY(1,1) NOT NULL PRIMARY KEY, BlogRef INT NOT NULL, MemberRef INT NOT NULL, Added DATETIME NOT NULL, AddedBy NVARCHAR(125) NULL)",
		mySql: "CREATE TABLE TrustedCommenter (TrustedCommenterId INT NOT NULL AUTO_INCREMENT PRIMARY KEY, BlogRef INT NOT NULL, MemberRef INT NOT NULL, Added DATETIME NOT NULL, AddedBy VARCHAR(125) NULL) DEFAULT CHARSET=utf8mb4",
		postgre: "CREATE TABLE TrustedCommenter (TrustedCommenterId SERIAL PRIMARY KEY, BlogRef INT NOT NULL, MemberRef INT NOT NULL, Added TIMESTAMP NOT NULL, AddedBy VARCHAR(125) NULL)"
	});
	variables.trustedTableReady = true;
}

//  ********************************************************************************************************************
// 	Private
// *********************************************************************************************************************

private void function startSession(required any entity) output="false" {
	// A new session id on sign-in would be ideal; ColdFusion's own session rotation isn't the same on ACF and Lucee, so the
	// member key is replaced instead and a fresh CSRF token issued.
	session.galaxieMember = { memberId: arguments.entity.getMemberId(), signedIn: now() };
	session.galaxieMemberCsrf = newToken();
}

private void function endSession() output="false" {
	structDelete(session, "galaxieMember");
	structDelete(session, "galaxieMemberWelcome");
	structDelete(session, "galaxieMemberCsrf");
}

private struct function memberStruct(required any entity) output="false" {
	return {
		memberId: arguments.entity.getMemberId(),
		email: valueOrEmpty(arguments.entity.getEmail()),
		name: valueOrEmpty(arguments.entity.getName()),
		phone: valueOrEmpty(arguments.entity.getPhone()),
		timeZone: valueOrEmpty(arguments.entity.getTimeZone()),
		status: len(valueOrEmpty(arguments.entity.getStatus())) ? arguments.entity.getStatus() : "active",
		created: isNull(arguments.entity.getCreated()) ? "" : arguments.entity.getCreated(),
		lastSeen: isNull(arguments.entity.getLastSeen()) ? "" : arguments.entity.getLastSeen()
	};
}

public void function tellMember(required string email, required struct data) output="false" hint="A notification for the member with this email, if there is one (2026-11-16, owner): a change on their own live-update channel, member:<id>, which only they can read (Pulse.cfc canRead) and which their open pages show (members.js). Never for a blocked member; never stops the caller." {
	var member = "";
	try {
		if (not isEnabled() or not isValid("email", trim(arguments.email))) {return;}
		member = findMemberByEmail(arguments.email);
		if (isStruct(member) and (member.status ?: "active") neq "blocked") {
			application.blog.getPulse().touch("member:" & member.memberId, arguments.data);
			// The Notification Log (window 128, 2026-11-16, owner).
			application.blog.getNotificationLog().addForMember(member.name ?: "", member.email ?: "", arguments.data);
		}
	} catch (any cfcatch) {}
}

private any function findMemberByEmail(required string email) output="false" hint="The member struct for an address, or an empty string." {
	var found = ormExecuteQuery("FROM BlogMember WHERE BlogRef = :blogId AND Email = :email", { blogId = javacast("int", application.BlogDbObj.getBlogId()), email = lCase(trim(arguments.email)) });
	return arrayLen(found) ? memberStruct(found[1]) : "";
}

private string function signInLink(required string token, required string returnUrl) output="false" hint="The emailed link: the page the visitor asked from (only on this blog) with ?memberSignIn=<token>." {
	var base = application.blogHostUrl & "/";
	var target = trim(arguments.returnUrl);
	// Only a page on this blog; anything else (or nothing) goes to the home page.
	// Not the admin site either (owner 11-16): members can't use it.
	if (not len(target) or left(target, len(application.blogHostUrl)) neq application.blogHostUrl or reFind("[\r\n<>""]", target)
		or reFindNoCase("^/admin([/?##]|$)", mid(target, len(application.blogHostUrl) + 1, len(target)))) {
		target = base;
	}
	// Drop an old sign-in or booking-return parameter, and anything after a ##.
	target = listFirst(target, "##");
	target = reReplace(target, "([?&])(memberSignIn|bookingCheckout|bookingCancelled|manageBooking|payBalance)=[^&]*&?", "\1", "all");
	target = reReplace(target, "[?&]$", "");
	return target & (find("?", target) ? "&" : "?") & "memberSignIn=" & arguments.token;
}

private void function sendSignInEmail(required string to, required string link) output="false" {
	var renderer = createObject("component", application.rendererComponentPath);
	var utils = createObject("component", application.utilsComponentPath);
	var blogTitle = application.BlogDbObj.getBlogTitle();
	var emailBody = renderer.renderEmail(
		email = arguments.to,
		emailTitle = application.blog.t("email.signInTitle", {blog: blogTitle}),
		emailDesc = application.blog.t("email.signInDesc", {minutes: variables.linkMinutes}),
		emailBody = "<p>" & encodeForHtml(application.blog.t("email.signInIgnore")) & "</p>",
		callToActionText = application.blog.t("email.signInButton"),
		callToActionLink = arguments.link,
		language = application.blog.getPageLanguage()
	);
	utils.mail(to = arguments.to, subject = application.blog.t("email.signInSubject", {blog: blogTitle}), body = emailBody, cc = "");
}

private boolean function allowRequest(required string email, required string ipAddress) output="false" hint="False when an address or IP asked for too many sign-in emails in the last 15 minutes." {
	var cutoff = dateAdd("n", -15, now());
	var key = "";
	var kept = [];
	var stamp = "";
	var allowed = true;
	lock name="galaxieMemberRateLimit_#application.BlogDbObj.getBlogId()#" type="exclusive" timeout="10" {
		if (not structKeyExists(application, "memberSignInRateLimit") or not isStruct(application.memberSignInRateLimit)) {
			application.memberSignInRateLimit = {};
		}
		// Forget old requests.
		cfloop(collection=application.memberSignInRateLimit, item="key") {
			kept = [];
			for (stamp in application.memberSignInRateLimit[key]) {
				if (dateCompare(stamp, cutoff) gt 0) {arrayAppend(kept, stamp);}
			}
			if (arrayLen(kept)) {application.memberSignInRateLimit[key] = kept;} else {structDelete(application.memberSignInRateLimit, key);}
		}
		if (structKeyExists(application.memberSignInRateLimit, "e:" & arguments.email) and arrayLen(application.memberSignInRateLimit["e:" & arguments.email]) gte variables.perEmailLimit) {
			allowed = false;
		}
		if (len(arguments.ipAddress) and structKeyExists(application.memberSignInRateLimit, "i:" & arguments.ipAddress) and arrayLen(application.memberSignInRateLimit["i:" & arguments.ipAddress]) gte variables.perIpLimit) {
			allowed = false;
		}
		if (allowed) {
			for (key in listToArray("#'e:' & arguments.email#,#len(arguments.ipAddress) ? 'i:' & arguments.ipAddress : ''#")) {
				if (not structKeyExists(application.memberSignInRateLimit, key)) {application.memberSignInRateLimit[key] = [];}
				arrayAppend(application.memberSignInRateLimit[key], now());
			}
		}
	}
	return allowed;
}

private void function removeOldLoginTokens() output="false" hint="Deletes sign-in links that expired more than a day ago. Called inside a transaction." {
	ormExecuteQuery("DELETE FROM MemberLoginToken WHERE BlogRef = :blogId AND Expires < :cutoff", { blogId = javacast("int", application.BlogDbObj.getBlogId()), cutoff = dateAdd("d", -1, now()) });
}

// 'Keep me signed in'

private string function rememberCookieName() output="false" {
	return "galaxieMember" & application.BlogDbObj.getBlogId();
}

private void function setRememberCookie(required numeric memberId, required string userAgent) output="false" {
	var token = newToken();
	var days = cachedSettings().rememberDays;
	var entity = "";
	transaction {
		ormExecuteQuery("DELETE FROM MemberRememberToken WHERE BlogRef = :blogId AND Expires < :now", { blogId = javacast("int", application.BlogDbObj.getBlogId()), now = now() });
		entity = entityNew("MemberRememberToken");
		entity.setBlogRef(javacast("int", application.BlogDbObj.getBlogId()));
		entity.setMemberRef(javacast("int", arguments.memberId));
		entity.setTokenHash(hashToken(token));
		entity.setExpires(dateAdd("d", days, now()));
		entity.setUserAgent(left(arguments.userAgent, 255));
		entity.setCreated(now());
		entity.setLastUsed(now());
		entitySave(entity);
	}
	writeCookie(token, days);
}

private void function restoreFromCookie() output="false" {
	var token = readRememberCookie();
	var found = [];
	var member = "";
	if (not len(token)) {
		return;
	}
	transaction {
		found = ormExecuteQuery("FROM MemberRememberToken WHERE BlogRef = :blogId AND TokenHash = :tokenHash", { blogId = javacast("int", application.BlogDbObj.getBlogId()), tokenHash = hashToken(token) });
		if (not arrayLen(found) or dateCompare(found[1].getExpires(), now()) lt 0) {
			transactionRollback();
			clearRememberCookie();
			return;
		}
		found[1].setLastUsed(now());
		entitySave(found[1]);
		member = entityLoadByPK("BlogMember", javacast("int", found[1].getMemberRef()));
		if (isNull(member) or valueOrEmpty(member.getStatus()) eq "blocked") {
			transactionRollback();
			clearRememberCookie();
			return;
		}
		member.setLastSeen(now());
		entitySave(member);
	}
	startSession(member);
}

private string function readRememberCookie() output="false" {
	var value = structKeyExists(cookie, rememberCookieName()) ? cookie[rememberCookieName()] : "";
	return reFind("^[a-f0-9]{64}$", value) ? value : "";
}

private void function writeCookie(required string value, required numeric days) output="false" hint="Written as a raw Set-Cookie header so HttpOnly, Secure and SameSite are the same on ACF and Lucee." {
	var path = len(application.baseUrl) ? application.baseUrl & "/" : "/";
	var expires = dateAdd("d", arguments.days, dateConvert("local2utc", now()));
	var secure = left(application.blogHostUrl, 8) eq "https://" ? "; Secure" : "";
	cfheader(name="Set-Cookie", value="#rememberCookieName()#=#arguments.value#; Path=#path#; Expires=#dateFormat(expires, 'ddd, dd mmm yyyy')# #timeFormat(expires, 'HH:mm:ss')# GMT; Max-Age=#arguments.days * 86400#; HttpOnly; SameSite=Lax#secure#");
}

private void function clearRememberCookie() output="false" {
	var path = len(application.baseUrl) ? application.baseUrl & "/" : "/";
	if (structKeyExists(cookie, rememberCookieName())) {
		cfheader(name="Set-Cookie", value="#rememberCookieName()#=; Path=#path#; Expires=Thu, 01 Jan 1970 00:00:00 GMT; Max-Age=0; HttpOnly; SameSite=Lax");
	}
}

// Helpers

private string function newToken() output="false" hint="64 hex characters (256 bits) from the platform's secure random generator." {
	var bytes = createObject("java", "java.security.SecureRandom").init();
	var raw = javacast("byte[]", listToArray(repeatString("0,", 32)));
	bytes.nextBytes(raw);
	return lCase(binaryEncode(raw, "hex"));
}

private string function hashToken(required string token) output="false" {
	return lCase(hash(arguments.token, "SHA-256", "UTF-8"));
}

private boolean function isValidTimeZone(required string zone) output="false" {
	try {
		createObject("java", "java.time.ZoneId").of(arguments.zone);
		return reFind("^[A-Za-z]+(/[A-Za-z0-9_+\-]+)+$", arguments.zone) gt 0 or arguments.zone eq "UTC";
	} catch (any cfcatch) {return false;}
}

private struct function cachedSettings() output="false" hint="getSettings(), kept until the next save - read on every page view by the members script." {
	if (not structKeyExists(variables.settingsCache, "enabled")) {
		// Every page asks whether member accounts are on, so this must never break a page: until the member tables exist
		// 	(files uploaded before the database update has run, or before an ORM reload), member accounts are simply off. Not
		// 	cached in that case, so they work as soon as the tables are there.
		try {
			variables.settingsCache = getSettings();
		} catch (any cfcatch) {
			return { enabled: false, rememberDays: 30 };
		}
	}
	return variables.settingsCache;
}

private any function loadSettingsEntity() output="false" hint="This blog's MemberSetting row, or null." {
	var found = ormExecuteQuery("FROM MemberSetting WHERE BlogRef = :blogId ORDER BY MemberSettingId", { blogId = javacast("int", application.BlogDbObj.getBlogId()) });
	if (arrayLen(found)) {
		return found[1];
	}
}

private string function valueOrEmpty(value) output="false" hint="A property value, or an empty string when it is NULL (rows from before a column existed)." {
	if (isNull(arguments.value)) {
		return "";
	}
	return arguments.value;
}

private boolean function isTrue(value, boolean defaultValue="false") output="false" hint="A boolean property, with a default for NULL." {
	if (isNull(arguments.value) or not isBoolean(arguments.value)) {
		return arguments.defaultValue;
	}
	return arguments.value;
}

}
