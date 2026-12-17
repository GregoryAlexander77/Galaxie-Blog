component displayName="SignIn" output="false" hint="Starts a signed-in administrative session (2026-11-13, Sign-in options step 1). Every way of signing in to the administrative site ends here once the person is known: the sign-in page (Application.cfc), the sign-in window (ProxyController.cfc ajaxLogin) and, later, Windows, OpenID Connect and two-factor sign-in. Created once as application.signIn." {

	/*
		Before this, the sign-in page and the sign-in window each had their own copy of this code. Two things changed when it moved here:
		- The session gets a new id at sign-in (sessionRotate), so a session id someone planted before the sign-in is worthless after it
		  (session fixation). The session's contents are copied to the new session, so nothing else changes.
		- The typed password is no longer kept in the session (session.key). Nothing read it.
		Checking the password stays in blog.cfc authenticate(), which also records the sign-in (Last Login, Admin Log).
		Members (visitors who sign in with an emailed link) are separate: see Members.cfc.
		2026-11-21: converted from tags to script (no change in what it does).
	*/

	public SignIn function init() output="false" {
		return this;
	}

	public void function startSession(
		required string userName,
		string method="password" hint="How the person signed in: password, or later windows, google... Kept in session.signInMethod."
	) output="false"
			hint="Sign in the administrative user with this user name, once they have been checked (password, Windows...). Fills the session the way the rest of the site reads it: session.loggedin (application.Udf.isLoggedIn()), userName, userId, roles and capabilities, plus the isAdmin cookie that lets an administrator preview unreleased posts." {

		// A new session id first: everything below lands in the new session.
		try {
			sessionRotate();
		} catch (any cfcatch) {
			// A server that can't rotate (for example, sessions turned off) keeps the old id rather than refusing the sign-in.
		}
		// An old copy of the password from before this change.
		structDelete(session, "key");

		session.userName = trim(arguments.userName);
		session.userId = application.blog.users.getUserIdByUserName(session.userName);
		// Galaxie's own flag: getAuthUser() can't be used, because it also returns a name when the web server signed the person in (cgi.remote_user).
		session.loggedin = true;
		session.signInMethod = arguments.method;
		// The user's roles (role names), and the capabilities that come with them.
		session.roles = application.blog.users.getUserBlogRoles(session.userName, 'roleList');
		session.capabilityList = application.blog.users.getCapabilitiesByRole(session.roles, 'capabilityList');
		session.capabilityIdList = application.blog.users.getCapabilitiesByRole(session.roles, 'capabilityIdList');
		// Lets an administrator preview posts that are not released yet. The cfcookie tag doesn't take a dynamic path.
		cookie.isAdmin = { value="true", path="#application.baseUrl#", expires=30 };
	}

	public void function endSession() output="false"
			hint="Sign the administrative user out (?logout=1). Before 2026-11-13 only session.loggedin was removed, so the user name, roles and capabilities stayed in the session until it timed out. Now every administrative value goes, the isAdmin cookie is expired and the session gets a new id. A member's own sign-in (session.galaxieMember, Members.cfc) is left alone: it's a separate account." {
		// twoStep*: two-step sign-in's code step, setup and "passed" flag (TwoStep.cfc, 2026-11-15).
		for (local.name in listToArray("loggedin,userName,userId,roles,capabilityList,capabilityIdList,signInMethod,key,twoStepPending,twoStepSetup,twoStepPassed")) {
			structDelete(session, local.name);
		}
		cookie.isAdmin = { value="", path="#application.baseUrl#", expires="now" };
		try {
			sessionRotate();
		} catch (any cfcatch) {
		}
	}

	/* //*****************************************************************************************************
			Sign-in options storage (2026-11-13, step 2): settings, identities and group-to-role mappings
			Three small tables made the first time they're needed (like Scenes.cfc), so no database update is needed:
			- SignInSetting: name/value settings, such as Windows sign-in's directory server. Secrets are encrypted.
			- UserIdentity: links a Galaxie user to an outside account (provider "windows", subject DOMAIN\user). A
			  person is only ever signed in to the user their identity is linked to: never matched by user name or email.
			- SignInGroupRole: which directory group gives which Galaxie role.
	//****************************************************************************************************** */

	/**
	 * Adobe ColdFusion reads "string default" in a script argument list as an argument named "string", so the type of the
	 * argument named default is given here instead (same on Lucee).
	 * @default.type string
	 */
	public string function getSetting(required string name, default="") output="false" hint="A sign-in setting, or the default when it isn't set." {
		var rows = "";
		if (not structKeyExists(variables, "settings")) {
			ensureTables();
			local.loaded = {};
			rows = queryExecute("SELECT SettingName, SettingValue FROM SignInSetting WHERE BlogRef = :blogId", { blogId = { value = blogId(), cfsqltype = "cf_sql_integer" } });
			cfloop(query="rows") {
				// Not ?: here: on Adobe ColdFusion "0" ?: "" is "", so a setting of 0 came back as not set (2026-12-17).
				local.loaded[rows.SettingName] = isNull(rows.SettingValue) ? "" : rows.SettingValue;
			}
			variables.settings = local.loaded;
		}
		return structKeyExists(variables.settings, arguments.name) ? variables.settings[arguments.name] : arguments.default;
	}

	public void function setSetting(required string name, required string value) output="false" {
		var params = { blogId = { value = blogId(), cfsqltype = "cf_sql_integer" }, name = { value = arguments.name, cfsqltype = "cf_sql_varchar" }, value = { value = arguments.value, cfsqltype = "cf_sql_varchar" } };
		ensureTables();
		if (queryExecute("SELECT SignInSettingId FROM SignInSetting WHERE BlogRef = :blogId AND SettingName = :name", params).recordCount) {
			queryExecute("UPDATE SignInSetting SET SettingValue = :value WHERE BlogRef = :blogId AND SettingName = :name", params);
		} else {
			queryExecute("INSERT INTO SignInSetting (BlogRef, SettingName, SettingValue) VALUES (:blogId, :name, :value)", params);
		}
		structDelete(variables, "settings");
	}

	public string function getSecret(required string name) output="false" hint="A secret setting (such as the directory password) in plain text, or an empty string when there is none or it can't be read (galaxie.ini.cfm was replaced)." {
		var stored = getSetting(arguments.name);
		if (left(stored, 5) neq "enc1:") {
			return "";
		}
		try {
			return decrypt(mid(stored, 6, len(stored)), getEncryptionKey(), "AES/CBC/PKCS5Padding", "Base64");
		} catch (any cfcatch) {
			return "";
		}
	}

	public void function setSecret(required string name, required string value) output="false" hint="Saves a secret setting encrypted, with a key kept in galaxie.ini.cfm (not the database), so a copy of the database alone can't read it." {
		setSetting(arguments.name, len(arguments.value) ? "enc1:" & encrypt(arguments.value, getEncryptionKey(), "AES/CBC/PKCS5Padding", "Base64") : "");
	}

	public numeric function findUserIdByIdentity(required string provider, required string subject) output="false" hint="The Galaxie user linked to this outside account, or 0." {
		var row = "";
		ensureTables();
		row = queryExecute("SELECT UserRef FROM UserIdentity WHERE BlogRef = :blogId AND Provider = :provider AND Subject = :subject",
			{ blogId = { value = blogId(), cfsqltype = "cf_sql_integer" }, provider = { value = arguments.provider, cfsqltype = "cf_sql_varchar" }, subject = { value = lCase(arguments.subject), cfsqltype = "cf_sql_varchar" } });
		return row.recordCount ? val(row.UserRef) : 0;
	}

	public void function linkIdentity(
		required numeric userId,
		required string provider,
		required string subject,
		string email=""
	) output="false" hint="Links an outside account to a Galaxie user, or notes that it was used again." {
		var params = { blogId = { value = blogId(), cfsqltype = "cf_sql_integer" }, userId = { value = arguments.userId, cfsqltype = "cf_sql_integer" },
			provider = { value = arguments.provider, cfsqltype = "cf_sql_varchar" }, subject = { value = lCase(arguments.subject), cfsqltype = "cf_sql_varchar" },
			email = { value = left(arguments.email, 255), cfsqltype = "cf_sql_varchar" }, now = { value = now(), cfsqltype = "cf_sql_timestamp" } };
		ensureTables();
		if (findUserIdByIdentity(arguments.provider, arguments.subject)) {
			queryExecute("UPDATE UserIdentity SET Email = :email, LastUsed = :now WHERE BlogRef = :blogId AND Provider = :provider AND Subject = :subject", params);
		} else {
			queryExecute("INSERT INTO UserIdentity (BlogRef, UserRef, Provider, Subject, Email, Created, LastUsed) VALUES (:blogId, :userId, :provider, :subject, :email, :now, :now)", params);
		}
	}

	public string function getUserIdentity(required numeric userId, required string provider) output="false" hint="The outside account (subject) linked to this user for one provider, eg. orion\gregory for windows, or an empty string." {
		var row = "";
		ensureTables();
		row = queryExecute("SELECT Subject FROM UserIdentity WHERE BlogRef = :blogId AND Provider = :provider AND UserRef = :userId ORDER BY UserIdentityId",
			{ blogId = { value = blogId(), cfsqltype = "cf_sql_integer" }, provider = { value = arguments.provider, cfsqltype = "cf_sql_varchar" }, userId = { value = arguments.userId, cfsqltype = "cf_sql_integer" } });
		return row.recordCount ? row.Subject[1] : "";
	}

	public string function setUserIdentity(
		required numeric userId,
		required string provider,
		required string subject hint="Already in its stored form (WindowsSignIn.cfc accountSubject)."
	) output="false" hint="Gives a user this outside account (an Administrator typing a Windows account in Users), replacing the one they had; an empty subject removes it. An account already linked to someone else is refused. Returns an empty string when done, or why not." {
		var params = { blogId = { value = blogId(), cfsqltype = "cf_sql_integer" }, provider = { value = arguments.provider, cfsqltype = "cf_sql_varchar" }, userId = { value = arguments.userId, cfsqltype = "cf_sql_integer" } };
		var otherId = 0;
		var other = "";
		ensureTables();
		if (len(arguments.subject)) {
			otherId = findUserIdByIdentity(arguments.provider, arguments.subject);
			if (otherId eq arguments.userId) {
				return "";
			}
			if (otherId) {
				other = entityLoadByPK("Users", otherId);
				return "That Windows account already belongs to " & (isNull(other) ? "another user" : other.getFullName() & " (" & other.getUserName() & ")") & ". Remove it there first.";
			}
		}
		transaction {
			queryExecute("DELETE FROM UserIdentity WHERE BlogRef = :blogId AND Provider = :provider AND UserRef = :userId", params);
			if (len(arguments.subject)) {
				linkIdentity(arguments.userId, arguments.provider, arguments.subject);
			}
		}
		return "";
	}

	public array function getGroupRoles(required string provider) output="false" hint="The group-to-role mappings for one provider: [{ groupName, roleId, roleName }], in the order they were saved." {
		var rows = "";
		var result = [];
		var role = "";
		ensureTables();
		rows = queryExecute("SELECT GroupName, RoleRef FROM SignInGroupRole WHERE BlogRef = :blogId AND Provider = :provider ORDER BY SignInGroupRoleId",
			{ blogId = { value = blogId(), cfsqltype = "cf_sql_integer" }, provider = { value = arguments.provider, cfsqltype = "cf_sql_varchar" } });
		cfloop(query="rows") {
			role = entityLoadByPK("Role", val(rows.RoleRef));
			if (not isNull(role)) {
				arrayAppend(result, { "groupName": rows.GroupName, "roleId": val(rows.RoleRef), "roleName": role.getRoleName() });
			}
		}
		return result;
	}

	public void function saveGroupRoles(required string provider, required array mappings) output="false" hint="Replaces one provider's group-to-role mappings. mappings is [{ groupName, roleId }]." {
		var mapping = "";
		var params = { blogId = { value = blogId(), cfsqltype = "cf_sql_integer" }, provider = { value = arguments.provider, cfsqltype = "cf_sql_varchar" } };
		ensureTables();
		transaction {
			queryExecute("DELETE FROM SignInGroupRole WHERE BlogRef = :blogId AND Provider = :provider", params);
			for (mapping in arguments.mappings) {
				if (len(trim(mapping.groupName ?: "")) and val(mapping.roleId ?: 0) and not isNull(entityLoadByPK("Role", val(mapping.roleId)))) {
					queryExecute("INSERT INTO SignInGroupRole (BlogRef, Provider, GroupName, RoleRef) VALUES (:blogId, :provider, :groupName, :roleId)",
						{ blogId = params.blogId, provider = params.provider, groupName = { value = left(trim(mapping.groupName), 500), cfsqltype = "cf_sql_varchar" }, roleId = { value = val(mapping.roleId), cfsqltype = "cf_sql_integer" } });
				}
			}
		}
	}

	public void function setUserRoles(required numeric userId, required array roleIds) output="false" hint="Gives a user exactly these roles (the ones their directory groups map to), removing any others. Used at every outside sign-in, so a group change takes effect at the next sign-in." {
		var user = entityLoadByPK("Users", arguments.userId);
		var roleId = "";
		var userRole = "";
		var role = "";
		if (isNull(user)) {
			return;
		}
		transaction {
			ormExecuteQuery("DELETE FROM UserRole WHERE UserRef = :user", { user = user });
			for (roleId in arguments.roleIds) {
				role = entityLoadByPK("Role", val(roleId));
				if (not isNull(role)) {
					userRole = entityNew("UserRole");
					userRole.setBlogRef(entityLoadByPK("Blog", blogId()));
					userRole.setUserRef(user);
					userRole.setRoleRef(role);
					userRole.setDate(application.blog.blogNow());
					entitySave(userRole);
				}
			}
		}
	}

	public numeric function createOutsideUser(
		required string preferredUserName,
		string fullName="",
		string firstName="",
		string lastName="",
		string email=""
	) output="false" hint="Makes a Galaxie user for someone who signs in with an outside account. It has no usable password: the stored value is never a hash, so password sign-in can't match it. Returns the new user id." {
		var userName = "";
		var n = 1;
		var user = "";
		lock name="galaxieCreateOutsideUser_#application.applicationName#" type="exclusive" timeout="30" {
			// A user name nobody has yet: an existing user with the same name is a different person until someone links them.
			userName = left(reReplace(lCase(trim(arguments.preferredUserName)), "[^a-z0-9._@-]", "", "all"), 240);
			if (not len(userName)) {
				userName = "user";
			}
			local.base = userName;
			/* The lookup is done outside the loop's condition: Adobe ColdFusion evaluates a condition as a string and fails on a
			query with a struct inside it (NullPointerException, found on ORION 2026-11-14); Lucee doesn't mind. */
			local.taken = arrayLen(ormExecuteQuery("FROM Users WHERE UserName = :name", { name = userName })) gt 0;
			while (local.taken) {
				n++;
				userName = local.base & n;
				local.taken = arrayLen(ormExecuteQuery("FROM Users WHERE UserName = :name", { name = userName })) gt 0;
			}
			transaction {
				user = entityNew("Users");
				user.setBlogRef(entityLoadByPK("Blog", blogId()));
				user.setUserToken(createUUID());
				user.setUserName(userName);
				user.setFirstName(left(arguments.firstName, 125));
				user.setLastName(left(arguments.lastName, 125));
				user.setFullName(left(len(arguments.fullName) ? arguments.fullName : userName, 255));
				user.setDisplayName(left(len(arguments.fullName) ? arguments.fullName : userName, 225));
				user.setEmail(left(arguments.email, 255));
				user.setDisplayEmailOnBio(false);
				user.setProfilePicture("");
				user.setBiography("");
				user.setWebsite("");
				user.setFacebookUrl("");
				user.setLinkedInUrl("");
				user.setInstagramUrl("");
				user.setPassword("!outside:" & createUUID());
				user.setSalt("");
				user.setActive(true);
				user.setDate(application.blog.blogNow());
				entitySave(user);
			}
		}
		return user.getUserId();
	}

	public string function encryptText(required string value) output="false" hint="Encrypts a value with the same key as the secret settings (2026-11-15: two-step sign-in secrets). An empty string stays empty." {
		return len(arguments.value) ? "enc1:" & encrypt(arguments.value, getEncryptionKey(), "AES/CBC/PKCS5Padding", "Base64") : "";
	}

	public string function decryptText(required string stored) output="false" hint="The plain value from encryptText, or an empty string when it can't be read (galaxie.ini.cfm was replaced)." {
		if (left(arguments.stored, 5) neq "enc1:") {
			return "";
		}
		try {
			return decrypt(mid(arguments.stored, 6, len(arguments.stored)), getEncryptionKey(), "AES/CBC/PKCS5Padding", "Base64");
		} catch (any cfcatch) {
			return "";
		}
	}

	public string function keyedHash(required string value) output="false" hint="A one-way keyed hash (HMAC-SHA256) with the same key (2026-11-15: two-step recovery codes and remembered devices). A copy of the database alone can't test guesses against it." {
		return lCase(hmac(arguments.value, getEncryptionKey(), "HmacSHA256", "utf-8"));
	}

	private numeric function blogId() output="false" {
		return application.BlogDbObj.getBlogId();
	}

	private string function storedEncryptionKey() output="false" hint="The key in galaxie.ini.cfm, or an empty string. BoxLang throws when the file has no [signIn] section yet; the other engines return an empty string." {
		try {
			return getProfileString(application.blogIniPath, "signIn", "encryptionKey");
		} catch (any cfcatch) {
			if (findNoCase("does not exist", cfcatch.message)) {
				return "";
			}
			rethrow;
		}
	}

	private string function getEncryptionKey() output="false" hint="The key for secret settings, kept in galaxie.ini.cfm ([signIn] encryptionKey). Made the first time it's needed." {
		var key = "";
		if (structKeyExists(variables, "encryptionKey") and len(variables.encryptionKey)) {
			return variables.encryptionKey;
		}
		key = storedEncryptionKey();
		if (not len(key)) {
			key = generateSecretKey("AES");
			setProfileString(application.blogIniPath, "signIn", "encryptionKey", key);
			// Read back: never encrypt with a key that didn't reach the file.
			if (storedEncryptionKey() neq key) {
				throw(message="The sign-in settings couldn't be saved: galaxie.ini.cfm can't be written.");
			}
		}
		variables.encryptionKey = key;
		return key;
	}

	private void function ensureTables() output="false" hint="Creates the three sign-in tables the first time they're needed, once per application start." {
		var updater = "";
		if (structKeyExists(variables, "tablesReady")) {
			return;
		}
		lock name="galaxieSignInTables_#application.applicationName#" type="exclusive" timeout="30" {
			if (not structKeyExists(variables, "tablesReady")) {
				updater = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".models.DatabaseUpdater" : "models.DatabaseUpdater").init(application.rootDirectoryPath, application.blogIniPath);
				// createTableIfMissing picks the SQL by application.databaseType, which only the updater sets (see Scenes.cfc ensureTables).
				if (not len(application.databaseType ?: "")) {
					application.databaseType = getProfileString(application.blogIniPath, "default", "databaseType");
				}
				updater.createTableIfMissing("SignInSetting", {
					sqlServer: "CREATE TABLE SignInSetting (SignInSettingId INT IDENTITY(1,1) NOT NULL PRIMARY KEY, BlogRef INT NOT NULL, SettingName NVARCHAR(80) NOT NULL, SettingValue NVARCHAR(2000) NULL)",
					mySql: "CREATE TABLE SignInSetting (SignInSettingId INT NOT NULL AUTO_INCREMENT PRIMARY KEY, BlogRef INT NOT NULL, SettingName VARCHAR(80) NOT NULL, SettingValue VARCHAR(2000) NULL) DEFAULT CHARSET=utf8mb4",
					postgre: "CREATE TABLE SignInSetting (SignInSettingId SERIAL PRIMARY KEY, BlogRef INT NOT NULL, SettingName VARCHAR(80) NOT NULL, SettingValue VARCHAR(2000) NULL)"
				});
				updater.createTableIfMissing("UserIdentity", {
					sqlServer: "CREATE TABLE UserIdentity (UserIdentityId INT IDENTITY(1,1) NOT NULL PRIMARY KEY, BlogRef INT NOT NULL, UserRef INT NOT NULL, Provider NVARCHAR(40) NOT NULL, Subject NVARCHAR(500) NOT NULL, Email NVARCHAR(255) NULL, Created DATETIME NOT NULL, LastUsed DATETIME NULL)",
					mySql: "CREATE TABLE UserIdentity (UserIdentityId INT NOT NULL AUTO_INCREMENT PRIMARY KEY, BlogRef INT NOT NULL, UserRef INT NOT NULL, Provider VARCHAR(40) NOT NULL, Subject VARCHAR(500) NOT NULL, Email VARCHAR(255) NULL, Created DATETIME NOT NULL, LastUsed DATETIME NULL) DEFAULT CHARSET=utf8mb4",
					postgre: "CREATE TABLE UserIdentity (UserIdentityId SERIAL PRIMARY KEY, BlogRef INT NOT NULL, UserRef INT NOT NULL, Provider VARCHAR(40) NOT NULL, Subject VARCHAR(500) NOT NULL, Email VARCHAR(255) NULL, Created TIMESTAMP NOT NULL, LastUsed TIMESTAMP NULL)"
				});
				updater.createTableIfMissing("SignInGroupRole", {
					sqlServer: "CREATE TABLE SignInGroupRole (SignInGroupRoleId INT IDENTITY(1,1) NOT NULL PRIMARY KEY, BlogRef INT NOT NULL, Provider NVARCHAR(40) NOT NULL, GroupName NVARCHAR(500) NOT NULL, RoleRef INT NOT NULL)",
					mySql: "CREATE TABLE SignInGroupRole (SignInGroupRoleId INT NOT NULL AUTO_INCREMENT PRIMARY KEY, BlogRef INT NOT NULL, Provider VARCHAR(40) NOT NULL, GroupName VARCHAR(500) NOT NULL, RoleRef INT NOT NULL) DEFAULT CHARSET=utf8mb4",
					postgre: "CREATE TABLE SignInGroupRole (SignInGroupRoleId SERIAL PRIMARY KEY, BlogRef INT NOT NULL, Provider VARCHAR(40) NOT NULL, GroupName VARCHAR(500) NOT NULL, RoleRef INT NOT NULL)"
				});
				variables.tablesReady = true;
			}
		}
	}

}
