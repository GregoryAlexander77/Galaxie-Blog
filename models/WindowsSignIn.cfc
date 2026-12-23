component displayName="WindowsSignIn" output="false" hint="Windows sign-in (2026-11-13, Sign-in options step 2): someone IIS has already signed in with their Windows account is looked up in the directory (LDAP or Active Directory), given the Galaxie roles their groups map to, and signed in. Created when needed by /signin/windows/ and the admin's Sign-in window." {

	/*
		How it fits together:
		- IIS does the Windows part. Windows Authentication is turned on for the /signin/windows/ folder only, so the browser
		  signs in there with the person's Windows account and the rest of the site stays public. That page passes the user
		  name IIS gives (DOMAIN\user) to signIn() below. Galaxie never asks for a Windows password.
		- The directory gives the person's name, email and groups. Groups become roles through the mappings the administrator
		  sets up (SignIn.cfc getGroupRoles). By default only someone in a mapped group gets in; Administrator only ever comes
		  from a mapping an administrator made.
		- The person's roles are replaced by the mapped ones at every sign-in, so a group change takes effect next time.
		- A person is matched to their Galaxie user only through UserIdentity (provider "windows", subject domain\user),
		  never by user name or email: a Windows "gregory" is not the local "gregory" until someone links them.
		- Password sign-in is untouched, so a broken directory or IIS setting can't lock everyone out.

		Two ways to decide who gets in (windowsMode, 2026-11-14):
		- simple (the default for a new setup): Galaxie decides. An Administrator gives a user their Windows account in Users
		  (a UserIdentity row), and that user signs in with the roles they have in Galaxie. Nothing but the domain to set up.
		  Optionally (windowsAllowRequests) someone who isn't set up yet can ask for access: they type their name and email,
		  get a user with NO roles, and the blog's email is told. A user with no roles is never signed in.
		- directory: the person's directory groups decide their roles (everything below about LDAP).
		A setup saved before the mode existed has a directory server, so it stays in directory mode.

		Settings (SignIn.cfc getSetting, provider windows):
		windowsEnabled, windowsDomain, windowsMode, windowsAllowRequests, windowsAllowGuest, ldapServer, ldapPort, ldapSecure,
		ldapBaseDn, ldapGroupBaseDn, ldapUserAttribute, ldapBindUser, and the secret ldapBindPassword (SignIn.cfc getSecret).
		2026-11-21: converted from tags to script (no change in what it does).
	*/

	variables.provider = "windows";

	public WindowsSignIn function init(required any signIn hint="application.signIn (SignIn.cfc)") output="false" {
		variables.signIn = arguments.signIn;
		return this;
	}

	public string function getMode() output="false" hint="simple (Galaxie decides) or directory (directory groups decide). A setup saved before the choice existed has a directory server, so it stays directory." {
		var mode = variables.signIn.getSetting("windowsMode");
		if (mode eq "simple" or mode eq "directory") {
			return mode;
		}
		return len(variables.signIn.getSetting("ldapServer")) ? "directory" : "simple";
	}

	public boolean function isEnabled() output="false" {
		if (variables.signIn.getSetting("windowsEnabled", "0") neq "1" or not len(trim(variables.signIn.getSetting("windowsDomain")))) {
			return false;
		}
		return getMode() eq "simple" or len(variables.signIn.getSetting("ldapServer")) gt 0;
	}

	public boolean function allowsRequests() output="false" hint="Simple mode only: whether someone who isn't set up yet may ask for access." {
		return getMode() eq "simple" and variables.signIn.getSetting("windowsAllowRequests", "0") eq "1";
	}

	public struct function getSettings() output="false" hint="The settings for the admin's Sign-in window. The directory password is never sent back: only whether one is saved." {
		return {
			"windowsEnabled": variables.signIn.getSetting("windowsEnabled", "0") eq "1",
			"windowsDomain": variables.signIn.getSetting("windowsDomain"),
			"windowsMode": getMode(),
			"windowsAllowRequests": variables.signIn.getSetting("windowsAllowRequests", "0") eq "1",
			"windowsAllowGuest": variables.signIn.getSetting("windowsAllowGuest", "0") eq "1",
			"windowsMembers": variables.signIn.getSetting("windowsMembers", "0") eq "1",
			"windowsIntranet": variables.signIn.getSetting("windowsIntranet", "0") eq "1",
			"ldapServer": variables.signIn.getSetting("ldapServer"),
			"ldapPort": variables.signIn.getSetting("ldapPort", "636"),
			"ldapSecure": variables.signIn.getSetting("ldapSecure", "1") eq "1",
			"ldapBaseDn": variables.signIn.getSetting("ldapBaseDn"),
			"ldapGroupBaseDn": variables.signIn.getSetting("ldapGroupBaseDn"),
			"ldapUserAttribute": variables.signIn.getSetting("ldapUserAttribute", "sAMAccountName"),
			"ldapBindUser": variables.signIn.getSetting("ldapBindUser"),
			"ldapBindPasswordSaved": len(variables.signIn.getSecret("ldapBindPassword")) gt 0,
			"groupRoles": variables.signIn.getGroupRoles(variables.provider)
		};
	}

	public void function saveSettings(required struct settings) output="false" hint="Saves the settings from the admin's Sign-in window. An empty ldapBindPassword keeps the saved one; clearBindPassword removes it." {
		var s = arguments.settings;
		var name = "";
		for (name in listToArray("windowsDomain,ldapServer,ldapBaseDn,ldapGroupBaseDn,ldapUserAttribute,ldapBindUser")) {
			if (structKeyExists(s, name)) {
				variables.signIn.setSetting(name, left(trim(s[name]), 500));
			}
		}
		if (structKeyExists(s, "windowsMode") and (s.windowsMode eq "simple" or s.windowsMode eq "directory")) {
			variables.signIn.setSetting("windowsMode", s.windowsMode);
		}
		for (name in listToArray("windowsEnabled,windowsAllowRequests,windowsAllowGuest,windowsMembers,windowsIntranet,ldapSecure")) {
			if (structKeyExists(s, name)) {
				variables.signIn.setSetting(name, (isBoolean(s[name]) and s[name]) ? "1" : "0");
			}
		}
		if (structKeyExists(s, "ldapPort")) {
			variables.signIn.setSetting("ldapPort", (isValid("integer", s.ldapPort) and s.ldapPort gt 0 and s.ldapPort lt 65536) ? s.ldapPort : "636");
		}
		if (structKeyExists(s, "clearBindPassword") and isBoolean(s.clearBindPassword) and s.clearBindPassword) {
			variables.signIn.setSecret("ldapBindPassword", "");
		} else if (len(s.ldapBindPassword ?: "")) {
			variables.signIn.setSecret("ldapBindPassword", s.ldapBindPassword);
		}
		if (structKeyExists(s, "groupRoles") and isArray(s.groupRoles)) {
			variables.signIn.saveGroupRoles(variables.provider, s.groupRoles);
		}
	}

	public struct function parseWindowsName(required string rawName) output="false" hint="Splits the name IIS passes in: DOMAIN\user, or user@domain.example. Returns { domain, user }; both empty when it isn't a name." {
		var raw = trim(arguments.rawName);
		if (reFind("^[^\\/@]+\\[^\\/@]+$", raw)) {
			return { "domain": uCase(listFirst(raw, "\")), "user": listLast(raw, "\") };
		} else if (reFind("^[^\\/@]+@[^\\/@]+$", raw)) {
			return { "domain": uCase(listLast(raw, "@")), "user": listFirst(raw, "@") };
		}
		return { "domain": "", "user": "" };
	}

	public boolean function domainMatches(required string domain) output="false" hint="Whether the Windows domain is the one set up for this blog. user@test.local matches TEST.LOCAL or TEST." {
		var wanted = uCase(trim(variables.signIn.getSetting("windowsDomain")));
		if (not len(wanted) or not len(arguments.domain)) {
			return false;
		}
		return arguments.domain eq wanted or listFirst(arguments.domain, ".") eq wanted or arguments.domain eq listFirst(wanted, ".");
	}

	public struct function accountSubject(required string account) output="false" hint="Turns a Windows account typed by an administrator (DOMAIN\user or user@domain) into the form it is stored in, the same one a sign-in finds: { ok, subject, message }. Only accounts in the blog's domain are accepted." {
		var name = parseWindowsName(arguments.account);
		if (not len(name.user)) {
			return { "ok": false, "subject": "", "message": "Type the Windows account as DOMAIN\name, eg. " & uCase(variables.signIn.getSetting("windowsDomain", "NETID")) & "\jsmith." };
		}
		if (not domainMatches(name.domain)) {
			return { "ok": false, "subject": "", "message": "The Windows account must be in the domain set in Sign-in Options (" & variables.signIn.getSetting("windowsDomain") & ")." };
		}
		return { "ok": true, "subject": subjectFor(name.user), "message": "" };
	}

	private string function subjectFor(required string user) output="false" hint="How a Windows account is stored in UserIdentity: the configured domain, a backslash and the user name, in lower case. Both modes use it, so they find the same link." {
		return lCase(trim(variables.signIn.getSetting("windowsDomain")) & "\" & trim(arguments.user));
	}

	public string function escapeFilterValue(required string value) output="false" hint="A value made safe to put inside an LDAP search filter (RFC 4515), so a name like *)(uid=* can't change the search." {
		var result = replace(arguments.value, "\", "\5c", "all");
		result = replace(result, "*", "\2a", "all");
		result = replace(result, "(", "\28", "all");
		result = replace(result, ")", "\29", "all");
		result = replace(result, chr(0), "\00", "all");
		return result;
	}

	public struct function lookupUser(required string userName) output="false" hint="Finds a user name in the directory. Returns { found, message, dn, fullName, firstName, lastName, email, groups (DNs) }." {
		var result = { "found": false, "message": "", "reason": "", "dn": "", "fullName": "", "firstName": "", "lastName": "", "email": "", "groups": [], "department": "", "title": "", "office": "" };
		var attribute = variables.signIn.getSetting("ldapUserAttribute", "sAMAccountName");
		var entry = "";
		if (not len(trim(arguments.userName))) {
			result.message = "No user name was given.";
			return result;
		}
		// The attribute name comes from the settings, but it goes into the filter as it is, so only a plain name is allowed.
		if (not reFind("^[A-Za-z][A-Za-z0-9-]*$", attribute)) {
			result.message = "The user name attribute in the Sign-in settings isn't a valid attribute name.";
			result.reason = "setup";
			return result;
		}
		try {
			entry = runQuery(variables.signIn.getSetting("ldapBaseDn"), "(" & attribute & "=" & escapeFilterValue(trim(arguments.userName)) & ")", "dn,cn,displayName,givenName,sn,mail,memberOf,department,title,physicalDeliveryOfficeName");
		} catch (any cfcatch) {
			result.message = "The directory couldn't be reached or refused the search: " & cfcatch.message;
			return result;
		}
		if (entry.recordCount neq 1) {
			result.message = entry.recordCount ? "More than one directory entry has this user name." : "This user name isn't in the directory.";
			result.reason = entry.recordCount ? "ambiguous" : "unknown";
			return result;
		}
		result.found = true;
		result.dn = entry.dn;
		result.firstName = listFirst(entry.givenName ?: "", "|");
		result.lastName = listFirst(entry.sn ?: "", "|");
		result.fullName = len(entry.displayName ?: "") ? listFirst(entry.displayName, "|") : listFirst(entry.cn ?: "", "|");
		result.email = listFirst(entry.mail ?: "", "|");
		// Member details for group rules (2026-11-19, members-only step 5).
		result.department = listFirst(entry.department ?: "", "|");
		result.title = listFirst(entry.title ?: "", "|");
		result.office = listFirst(entry.physicalDeliveryOfficeName ?: "", "|");
		/* Both ways, combined: memberOf where the directory fills it in (Active Directory always does; OpenLDAP only with
		its overlay, and then only for some group types), plus a search of the groups that list the person. */
		result.groups = len(entry.memberOf ?: "") ? listToArray(entry.memberOf, "|") : [];
		try {
			for (local.group in findGroups(result.dn, trim(arguments.userName))) {
				if (not arrayFindNoCase(result.groups, local.group)) {
					arrayAppend(result.groups, local.group);
				}
			}
		} catch (any cfcatch) {
			// A directory that refuses the group search still has memberOf.
		}
		return result;
	}

	public array function rolesForGroups(required array groups) output="false" hint="The role ids that a list of group DNs map to. A mapping can name a group by its full DN or just its name (CN), in any case." {
		var roleIds = [];
		var mapping = "";
		var group = "";
		var names = [];
		for (group in arguments.groups) {
			arrayAppend(names, lCase(trim(group)));
			arrayAppend(names, lCase(trim(reReplaceNoCase(listFirst(group, ","), "^\s*cn\s*=\s*", ""))));
		}
		for (mapping in variables.signIn.getGroupRoles(variables.provider)) {
			if (arrayFind(names, lCase(trim(mapping.groupName))) and not arrayFind(roleIds, mapping.roleId)) {
				arrayAppend(roleIds, mapping.roleId);
			}
		}
		return roleIds;
	}

	public struct function signIn(
		required string rawName,
		string ipAddress="",
		string httpUserAgent=""
	) output="false" hint="Signs in someone IIS signed in with their Windows account. rawName is the name IIS passed in (DOMAIN\user). Returns { success, message }." {
		var result = { "success": false, "message": "" };
		var name = parseWindowsName(arguments.rawName);
		var person = "";
		var roleIds = [];
		var userId = 0;
		var user = "";
		var subject = "";
		if (not isEnabled()) {
			result.message = "Windows sign-in isn't turned on for this blog.";
			return result;
		}
		if (not len(name.user)) {
			result.message = "The web server didn't pass on a Windows account. Windows Authentication may not be turned on for this folder.";
			return result;
		}
		if (not domainMatches(name.domain)) {
			result.message = "Your Windows account (" & name.domain & ") isn't in the domain this blog is set up for.";
			return result;
		}
		if (getMode() eq "simple") {
			return signInSimple(name.user, arguments.ipAddress, arguments.httpUserAgent);
		}
		person = lookupUser(name.user);
		if (not person.found) {
			// The person signing in gets the plain reason, without the server's address or error (2026-11-14). The admin's Test shows the detail.
			result.message = find("The directory couldn't be reached", person.message) eq 1 ? "The directory couldn't be reached. Please try again later, or ask the blog's administrator." : person.message;
			return result;
		}
		roleIds = rolesForGroups(person.groups);
		if (not arrayLen(roleIds)) {
			if (variables.signIn.getSetting("windowsAllowGuest", "0") eq "1") {
				local.guest = ormExecuteQuery("FROM Role WHERE RoleName = 'Guest'", true);
				if (not isNull(local.guest)) {
					arrayAppend(roleIds, local.guest.getRoleId());
				}
			}
			if (not arrayLen(roleIds)) {
				result.message = "Your account doesn't have access to this blog's administrative site. Please ask the blog's administrator.";
				return result;
			}
		}
		/* The identity is the domain and user name, so the same user name in another domain is a different person. The
		domain is always the one in the settings (domainMatches checked it above), so TEST\jsmith and jsmith@test.local, the same
		person written two ways, are one identity. */
		subject = subjectFor(name.user);
		userId = variables.signIn.findUserIdByIdentity(variables.provider, subject);
		if (userId) {
			user = entityLoadByPK("Users", userId);
			if (isNull(user) or not user.getActive()) {
				result.message = "Your Galaxie account has been turned off. Please ask the blog's administrator.";
				return result;
			}
		} else {
			userId = variables.signIn.createOutsideUser(name.user, person.fullName, person.firstName, person.lastName, person.email);
			user = entityLoadByPK("Users", userId);
		}
		variables.signIn.linkIdentity(userId, variables.provider, subject, person.email);
		variables.signIn.setUserRoles(userId, roleIds);
		// Recorded like a password sign-in: Last Login and the Admin Log.
		transaction {
			user.setLastLogin(application.blog.blogNow());
			entitySave(user);
		}
		application.blog.visitors.saveAdminLog(userId, arguments.ipAddress, arguments.httpUserAgent);
		variables.signIn.startSession(user.getUserName(), variables.provider);
		result.success = true;
		return result;
	}

	/* ****************************************************************************************************************
		Domain users as members (2026-11-19, owner, members-only step 5): readers on the site, never admin users. Their directory
		groups (by name), department, job title and office become member details, so group rules can use them. Needs the
		directory settings (LDAP or Active Directory) for their email address and groups, and member accounts turned on.
	***************************************************************************************************************** */
	public boolean function isMembersOn() output="false" hint="Whether people in the domain can sign in to the site as members." {
		return isEnabled() and getMode() eq "directory" and variables.signIn.getSetting("windowsMembers", "0") eq "1";
	}

	public boolean function isIntranet() output="false" hint="Whether the whole site is only for signed-in people (Application.cfc intranetGate)." {
		return isMembersOn() and variables.signIn.getSetting("windowsIntranet", "0") eq "1";
	}

	public string function groupNames(required array groups) output="false" hint="Directory groups by name: CN=HR-Staff,OU=Groups,... becomes HR-Staff. A comma list." {
		var names = [];
		var dn = "";
		var cn = "";
		for (dn in arguments.groups) {
			// A comma in the name is written \, (Active Directory) or \2C (OpenLDAP) in a DN. It becomes a semicolon, as in MemberSignIn.cfc listOf (2026-12-17).
			cn = reReplaceNoCase(listFirst(reReplaceNoCase(dn, "\\(,|2C)", ";", "all"), ","), "^\s*cn=", "");
			if (len(trim(cn)) and not arrayFindNoCase(names, trim(cn))) {
				arrayAppend(names, trim(cn));
			}
		}
		return arrayToList(names, ", ");
	}

	public struct function signInMember(
		required string rawName,
		string ipAddress="",
		string httpUserAgent=""
	) output="false"
			hint="Signs in someone IIS signed in with their Windows account as a member of the site (a reader). Returns { success, message }." {
		var result = { "success": false, "message": "" };
		var name = parseWindowsName(arguments.rawName);
		var person = "";
		var email = "";
		var signedIn = "";
		if (not isMembersOn()) {
			result.message = application.blog.t("signin.error.windowsOff");
			return result;
		}
		if (not structKeyExists(application, "members") or not application.members.isEnabled()) {
			result.message = application.blog.t("signin.error.windowsMembersOff");
			return result;
		}
		if (not len(name.user)) {
			result.message = application.blog.t("signin.error.windowsNone");
			return result;
		}
		if (not domainMatches(name.domain)) {
			result.message = application.blog.t("signin.error.windowsDomain", { domain: name.domain });
			return result;
		}
		person = lookupUser(name.user);
		if (not person.found) {
			// The member's words (5.35): lookupUser's messages are English, for the admin sign-in.
			switch (person.reason ?: "") {
				case "ambiguous": result.message = application.blog.t("signin.error.windowsAmbiguous"); break;
				case "unknown": result.message = application.blog.t("signin.error.windowsUnknown"); break;
				case "setup": result.message = application.blog.t("signin.error.windowsSetup"); break;
				default: result.message = find("The directory couldn't be reached", person.message) eq 1 ? application.blog.t("signin.error.windowsDirectory") : person.message;
			}
			return result;
		}
		/* The directory's email address, which the domain vouches for. Without one, the account's own address when the domain is a
		DNS name (jsmith@corp.example.com); a member can't be made without an address. */
		email = trim(person.email);
		if (not isValid("email", email) and find(".", variables.signIn.getSetting("windowsDomain")) and isValid("email", name.user & "@" & lCase(variables.signIn.getSetting("windowsDomain")))) {
			email = name.user & "@" & lCase(variables.signIn.getSetting("windowsDomain"));
		}
		if (not isValid("email", email)) {
			result.message = application.blog.t("signin.error.windowsNoEmail");
			return result;
		}
		signedIn = application.members.signInWithAccount(
			provider = "windows",
			providerLabel = "Windows",
			subject = subjectFor(name.user),
			email = email,
			emailVerified = true,
			name = person.fullName,
			remember = false,
			userAgent = arguments.httpUserAgent,
			ipAddress = arguments.ipAddress,
			details = {
				"firstName": person.firstName, "lastName": person.lastName, "username": name.user,
				"organization": variables.signIn.getSetting("windowsDomain"), "groups": groupNames(person.groups),
				"department": person.department, "jobTitle": person.title, "office": person.office
			});
		result.success = signedIn.success;
		result.message = signedIn.message;
		return result;
	}

	private struct function signInSimple(
		required string user,
		string ipAddress="",
		string httpUserAgent=""
	) output="false" hint="Simple mode: the user an Administrator gave this Windows account signs in with their own Galaxie roles. Returns { success, message, canRequest }: canRequest when nobody has the account and new people may ask for access." {
		var result = { "success": false, "message": "", "canRequest": false };
		var subject = subjectFor(arguments.user);
		var userId = variables.signIn.findUserIdByIdentity(variables.provider, subject);
		var account = "";
		if (not userId) {
			if (allowsRequests()) {
				result.canRequest = true;
				result.message = "This is the first time you've signed in here.";
			} else {
				result.message = "Your Windows account isn't set up on this blog. Please ask the blog's administrator.";
			}
			return result;
		}
		account = entityLoadByPK("Users", userId);
		if (isNull(account) or not account.getActive()) {
			result.message = "Your Galaxie account has been turned off. Please ask the blog's administrator.";
			return result;
		}
		// No roles: someone who asked for access and is still waiting, or an account nobody finished setting up.
		if (not len(application.blog.users.getUserBlogRoles(account.getUserName(), "roleList"))) {
			result.message = "Your access is waiting for the blog's administrator. You'll be able to sign in once they've given you a role.";
			return result;
		}
		variables.signIn.linkIdentity(userId, variables.provider, subject, account.getEmail() ?: "");
		transaction {
			account.setLastLogin(application.blog.blogNow());
			entitySave(account);
		}
		application.blog.visitors.saveAdminLog(userId, arguments.ipAddress, arguments.httpUserAgent);
		variables.signIn.startSession(account.getUserName(), variables.provider);
		result.success = true;
		return result;
	}

	public struct function requestAccess(
		required string rawName hint="The name IIS passed in (DOMAIN\user), never anything the visitor typed.",
		required string firstName,
		required string lastName,
		required string email
	) output="false" hint="Simple mode, when new people may ask: makes a user with NO roles for this Windows account, with the name and email they typed, and tells the blog's email. They can't sign in until an Administrator gives them a role. Returns { success, message }." {
		var result = { "success": false, "message": "" };
		var name = parseWindowsName(arguments.rawName);
		var subject = "";
		var userId = 0;
		var givenFirst = left(trim(arguments.firstName), 125);
		var givenLast = left(trim(arguments.lastName), 125);
		var givenEmail = left(trim(arguments.email), 255);
		if (not isEnabled() or not allowsRequests() or not len(name.user) or not domainMatches(name.domain)) {
			result.message = "Asking for access isn't turned on for this blog.";
			return result;
		}
		if (not len(givenFirst) or not len(givenLast) or not isValid("email", givenEmail)) {
			result.message = "Please fill in your first name, last name and a valid email address.";
			return result;
		}
		subject = subjectFor(name.user);
		lock name="galaxieWindowsRequest_#application.applicationName#" type="exclusive" timeout="30" {
			// One request per Windows account: asking again doesn't make another user.
			if (variables.signIn.findUserIdByIdentity(variables.provider, subject)) {
				result.success = true;
				result.message = "You've already asked. Your access is waiting for the blog's administrator.";
				return result;
			}
			userId = variables.signIn.createOutsideUser(name.user, givenFirst & " " & givenLast, givenFirst, givenLast, givenEmail);
			variables.signIn.setUserRoles(userId, []);
			variables.signIn.linkIdentity(userId, variables.provider, subject, givenEmail);
		}
		try {
			emailAccessRequest(subject, givenFirst & " " & givenLast, givenEmail);
		} catch (any cfcatch) {
			// The request is saved either way; the administrator also sees the new user, with no role, in Users.
		}
		result.success = true;
		result.message = "Thanks. The blog's administrator has been told. You'll be able to sign in once they've given you access.";
		return result;
	}

	private void function emailAccessRequest(required string subject, required string fullName, required string email) output="false" hint="Tells the blog's own email address that someone asked for access. Nothing in it grants access: the administrator gives a role in Users." {
		var to = trim(application.BlogDbObj.getBlogEmail() ?: "");
		var body = "";
		var emailBody = "";
		if (not isValid("email", to)) {
			return;
		}
		savecontent variable="body" {
			writeOutput(chr(10) & chr(9) & chr(9) & chr(9) & '<p>Someone signed in with their Windows account and asked for access to the administrative site.</p>' & chr(10)
				& chr(9) & chr(9) & chr(9) & '<table cellpadding="5" cellspacing="5" border="0" align="left">' & chr(10)
				& chr(9) & chr(9) & chr(9) & chr(9) & '<tr><td align="right" valign="top">Windows account:</td><td align="left">' & encodeForHtml(uCase(listFirst(arguments.subject, "\")) & "\" & listLast(arguments.subject, "\")) & '</td></tr>' & chr(10)
				& chr(9) & chr(9) & chr(9) & chr(9) & '<tr><td align="right" valign="top">Name they gave:</td><td align="left">' & encodeForHtml(arguments.fullName) & '</td></tr>' & chr(10)
				& chr(9) & chr(9) & chr(9) & chr(9) & '<tr><td align="right" valign="top">Email they gave:</td><td align="left">' & encodeForHtml(arguments.email) & '</td></tr>' & chr(10)
				& chr(9) & chr(9) & chr(9) & '</table>' & chr(10)
				& chr(9) & chr(9) & chr(9) & '<p style="clear: both;">To let them in, sign in to the administrative site, open Users, find them and give them a role. They have no role until you do, so they can''t get in. To turn them away, delete the user.</p>' & chr(10)
				& chr(9) & chr(9));
		}
		emailBody = createObject('component', application.rendererComponentPath).renderEmail(
			email = to,
			emailTitle = "Access requested",
			emailDesc = arguments.fullName & " asked for access to " & application.BlogDbObj.getBlogTitle(),
			emailBody = body,
			callToActionText = "",
			callToActionLink = ""
		);
		createObject("component", application.utilsComponentPath).mail(to = to, subject = "Access requested - #application.BlogDbObj.getBlogTitle()#", body = emailBody);
	}

	public struct function testLookup(required string userName) output="false" hint="For the admin's Test connection button: looks up one user name and shows what Windows sign-in would do with it, without signing anyone in." {
		var person = "";
		var roleIds = "";
		var roleNames = [];
		var roleId = "";
		// Nothing to test against yet: say so, rather than Adobe ColdFusion's "Attribute validation error for CFLDAP" (2026-11-14).
		if (not len(trim(variables.signIn.getSetting("ldapServer"))) or not len(trim(variables.signIn.getSetting("ldapBaseDn")))) {
			return { "found": false, "message": "The directory server and where people are haven't been saved yet. Fill them in, click Save, then test again. The test uses the saved settings.",
				"fullName": "", "email": "", "groups": [], "roles": [], "allowedIn": false, "notSetUp": true };
		}
		person = lookupUser(arguments.userName);
		roleIds = person.found ? rolesForGroups(person.groups) : [];
		for (roleId in roleIds) {
			arrayAppend(roleNames, entityLoadByPK("Role", roleId).getRoleName());
		}
		return { "found": person.found, "message": person.message, "fullName": person.fullName, "email": person.email, "groups": person.groups, "roles": roleNames,
			"allowedIn": arrayLen(roleNames) gt 0 or variables.signIn.getSetting("windowsAllowGuest", "0") eq "1" };
	}

	private array function findGroups(required string userDn, required string userName) output="false" hint="The groups a user is in, for a directory that doesn't fill in memberOf (OpenLDAP without the memberOf overlay): groups that list them as member, uniqueMember or memberUid." {
		var base = len(variables.signIn.getSetting("ldapGroupBaseDn")) ? variables.signIn.getSetting("ldapGroupBaseDn") : variables.signIn.getSetting("ldapBaseDn");
		var dn = escapeFilterValue(arguments.userDn);
		var rows = runQuery(base, "(|(member=" & dn & ")(uniqueMember=" & dn & ")(memberUid=" & escapeFilterValue(arguments.userName) & "))", "dn");
		var groups = [];
		cfloop(query="rows") {
			arrayAppend(groups, rows.dn);
		}
		return groups;
	}

	private query function runQuery(required string start, required string filter, required string attributes) output="false" hint="One directory search with the saved settings. Multi-valued attributes come back separated by |, since DNs contain commas." {
		var rows = "";
		var ldapArgs = {
			action: "query", name: "rows", server: variables.signIn.getSetting("ldapServer"), port: val(variables.signIn.getSetting("ldapPort", "636")),
			start: arguments.start, filter: arguments.filter, attributes: arguments.attributes, scope: "subtree", delimiter: "|", timeout: 15, maxRows: 50
		};
		if (len(variables.signIn.getSetting("ldapBindUser"))) {
			ldapArgs.username = variables.signIn.getSetting("ldapBindUser");
			ldapArgs.password = variables.signIn.getSecret("ldapBindPassword");
		}
		if (variables.signIn.getSetting("ldapSecure", "1") eq "1") {
			ldapArgs.secure = "CFSSL_BASIC";
		}
		cfldap(attributeCollection = ldapArgs);
		return rows;
	}

}
