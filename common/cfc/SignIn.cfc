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
		<!--- twoStep*: two-step sign-in's code step, setup and "passed" flag (TwoStep.cfc, 2026-11-15). --->
		<cfloop list="loggedin,userName,userId,roles,capabilityList,capabilityIdList,signInMethod,key,twoStepPending,twoStepSetup,twoStepPassed" index="local.name">
			<cfset structDelete(session, local.name)>
		</cfloop>
		<cfset cookie.isAdmin = { value="", path="#application.baseUrl#", expires="now" }>
		<cftry>
			<cfset sessionRotate()>
			<cfcatch type="any"></cfcatch>
		</cftry>
	</cffunction>

<!---//*****************************************************************************************************
		Sign-in options storage (2026-11-13, step 2): settings, identities and group-to-role mappings
		Three small tables made the first time they're needed (like Scenes.cfc), so no database update is needed:
		- SignInSetting: name/value settings, such as Windows sign-in's directory server. Secrets are encrypted.
		- UserIdentity: links a Galaxie user to an outside account (provider "windows", subject DOMAIN\user). A
		  person is only ever signed in to the user their identity is linked to: never matched by user name or email.
		- SignInGroupRole: which directory group gives which Galaxie role.
//******************************************************************************************************--->

	<cffunction name="getSetting" access="public" returntype="string" output="false" hint="A sign-in setting, or the default when it isn't set.">
		<cfargument name="name" type="string" required="true">
		<cfargument name="default" type="string" required="false" default="">
		<cfset var rows = "">
		<cfif not structKeyExists(variables, "settings")>
			<cfset ensureTables()>
			<cfset local.loaded = {}>
			<cfset rows = queryExecute("SELECT SettingName, SettingValue FROM SignInSetting WHERE BlogRef = :blogId", { blogId = { value = blogId(), cfsqltype = "cf_sql_integer" } })>
			<cfloop query="rows">
				<cfset local.loaded[rows.SettingName] = rows.SettingValue ?: "">
			</cfloop>
			<cfset variables.settings = local.loaded>
		</cfif>
		<cfreturn structKeyExists(variables.settings, arguments.name) ? variables.settings[arguments.name] : arguments.default>
	</cffunction>

	<cffunction name="setSetting" access="public" returntype="void" output="false">
		<cfargument name="name" type="string" required="true">
		<cfargument name="value" type="string" required="true">
		<cfset var params = { blogId = { value = blogId(), cfsqltype = "cf_sql_integer" }, name = { value = arguments.name, cfsqltype = "cf_sql_varchar" }, value = { value = arguments.value, cfsqltype = "cf_sql_varchar" } }>
		<cfset ensureTables()>
		<cfif queryExecute("SELECT SignInSettingId FROM SignInSetting WHERE BlogRef = :blogId AND SettingName = :name", params).recordCount>
			<cfset queryExecute("UPDATE SignInSetting SET SettingValue = :value WHERE BlogRef = :blogId AND SettingName = :name", params)>
		<cfelse>
			<cfset queryExecute("INSERT INTO SignInSetting (BlogRef, SettingName, SettingValue) VALUES (:blogId, :name, :value)", params)>
		</cfif>
		<cfset structDelete(variables, "settings")>
	</cffunction>

	<cffunction name="getSecret" access="public" returntype="string" output="false" hint="A secret setting (such as the directory password) in plain text, or an empty string when there is none or it can't be read (blog.ini.cfm was replaced).">
		<cfargument name="name" type="string" required="true">
		<cfset var stored = getSetting(arguments.name)>
		<cfif left(stored, 5) neq "enc1:">
			<cfreturn "">
		</cfif>
		<cftry>
			<cfreturn decrypt(mid(stored, 6, len(stored)), getEncryptionKey(), "AES/CBC/PKCS5Padding", "Base64")>
			<cfcatch type="any">
				<cfreturn "">
			</cfcatch>
		</cftry>
	</cffunction>

	<cffunction name="setSecret" access="public" returntype="void" output="false" hint="Saves a secret setting encrypted, with a key kept in blog.ini.cfm (not the database), so a copy of the database alone can't read it.">
		<cfargument name="name" type="string" required="true">
		<cfargument name="value" type="string" required="true">
		<cfset setSetting(arguments.name, len(arguments.value) ? "enc1:" & encrypt(arguments.value, getEncryptionKey(), "AES/CBC/PKCS5Padding", "Base64") : "")>
	</cffunction>

	<cffunction name="findUserIdByIdentity" access="public" returntype="numeric" output="false" hint="The Galaxie user linked to this outside account, or 0.">
		<cfargument name="provider" type="string" required="true">
		<cfargument name="subject" type="string" required="true">
		<cfset var row = "">
		<cfset ensureTables()>
		<cfset row = queryExecute("SELECT UserRef FROM UserIdentity WHERE BlogRef = :blogId AND Provider = :provider AND Subject = :subject",
			{ blogId = { value = blogId(), cfsqltype = "cf_sql_integer" }, provider = { value = arguments.provider, cfsqltype = "cf_sql_varchar" }, subject = { value = lCase(arguments.subject), cfsqltype = "cf_sql_varchar" } })>
		<cfreturn row.recordCount ? val(row.UserRef) : 0>
	</cffunction>

	<cffunction name="linkIdentity" access="public" returntype="void" output="false" hint="Links an outside account to a Galaxie user, or notes that it was used again.">
		<cfargument name="userId" type="numeric" required="true">
		<cfargument name="provider" type="string" required="true">
		<cfargument name="subject" type="string" required="true">
		<cfargument name="email" type="string" required="false" default="">
		<cfset var params = { blogId = { value = blogId(), cfsqltype = "cf_sql_integer" }, userId = { value = arguments.userId, cfsqltype = "cf_sql_integer" },
			provider = { value = arguments.provider, cfsqltype = "cf_sql_varchar" }, subject = { value = lCase(arguments.subject), cfsqltype = "cf_sql_varchar" },
			email = { value = left(arguments.email, 255), cfsqltype = "cf_sql_varchar" }, now = { value = now(), cfsqltype = "cf_sql_timestamp" } }>
		<cfset ensureTables()>
		<cfif findUserIdByIdentity(arguments.provider, arguments.subject)>
			<cfset queryExecute("UPDATE UserIdentity SET Email = :email, LastUsed = :now WHERE BlogRef = :blogId AND Provider = :provider AND Subject = :subject", params)>
		<cfelse>
			<cfset queryExecute("INSERT INTO UserIdentity (BlogRef, UserRef, Provider, Subject, Email, Created, LastUsed) VALUES (:blogId, :userId, :provider, :subject, :email, :now, :now)", params)>
		</cfif>
	</cffunction>

	<cffunction name="getUserIdentity" access="public" returntype="string" output="false" hint="The outside account (subject) linked to this user for one provider, eg. orion\gregory for windows, or an empty string.">
		<cfargument name="userId" type="numeric" required="true">
		<cfargument name="provider" type="string" required="true">
		<cfset var row = "">
		<cfset ensureTables()>
		<cfset row = queryExecute("SELECT Subject FROM UserIdentity WHERE BlogRef = :blogId AND Provider = :provider AND UserRef = :userId ORDER BY UserIdentityId",
			{ blogId = { value = blogId(), cfsqltype = "cf_sql_integer" }, provider = { value = arguments.provider, cfsqltype = "cf_sql_varchar" }, userId = { value = arguments.userId, cfsqltype = "cf_sql_integer" } })>
		<cfreturn row.recordCount ? row.Subject[1] : "">
	</cffunction>

	<cffunction name="setUserIdentity" access="public" returntype="string" output="false" hint="Gives a user this outside account (an Administrator typing a Windows account in Users), replacing the one they had; an empty subject removes it. An account already linked to someone else is refused. Returns an empty string when done, or why not.">
		<cfargument name="userId" type="numeric" required="true">
		<cfargument name="provider" type="string" required="true">
		<cfargument name="subject" type="string" required="true" hint="Already in its stored form (WindowsSignIn.cfc accountSubject).">
		<cfset var params = { blogId = { value = blogId(), cfsqltype = "cf_sql_integer" }, provider = { value = arguments.provider, cfsqltype = "cf_sql_varchar" }, userId = { value = arguments.userId, cfsqltype = "cf_sql_integer" } }>
		<cfset var otherId = 0>
		<cfset var other = "">
		<cfset ensureTables()>
		<cfif len(arguments.subject)>
			<cfset otherId = findUserIdByIdentity(arguments.provider, arguments.subject)>
			<cfif otherId eq arguments.userId>
				<cfreturn "">
			</cfif>
			<cfif otherId>
				<cfset other = entityLoadByPK("Users", otherId)>
				<cfreturn "That Windows account already belongs to " & (isNull(other) ? "another user" : other.getFullName() & " (" & other.getUserName() & ")") & ". Remove it there first.">
			</cfif>
		</cfif>
		<cftransaction>
			<cfset queryExecute("DELETE FROM UserIdentity WHERE BlogRef = :blogId AND Provider = :provider AND UserRef = :userId", params)>
			<cfif len(arguments.subject)>
				<cfset linkIdentity(arguments.userId, arguments.provider, arguments.subject)>
			</cfif>
		</cftransaction>
		<cfreturn "">
	</cffunction>

	<cffunction name="getGroupRoles" access="public" returntype="array" output="false" hint="The group-to-role mappings for one provider: [{ groupName, roleId, roleName }], in the order they were saved.">
		<cfargument name="provider" type="string" required="true">
		<cfset var rows = "">
		<cfset var result = []>
		<cfset var role = "">
		<cfset ensureTables()>
		<cfset rows = queryExecute("SELECT GroupName, RoleRef FROM SignInGroupRole WHERE BlogRef = :blogId AND Provider = :provider ORDER BY SignInGroupRoleId",
			{ blogId = { value = blogId(), cfsqltype = "cf_sql_integer" }, provider = { value = arguments.provider, cfsqltype = "cf_sql_varchar" } })>
		<cfloop query="rows">
			<cfset role = entityLoadByPK("Role", val(rows.RoleRef))>
			<cfif not isNull(role)>
				<cfset arrayAppend(result, { "groupName": rows.GroupName, "roleId": val(rows.RoleRef), "roleName": role.getRoleName() })>
			</cfif>
		</cfloop>
		<cfreturn result>
	</cffunction>

	<cffunction name="saveGroupRoles" access="public" returntype="void" output="false" hint="Replaces one provider's group-to-role mappings. mappings is [{ groupName, roleId }].">
		<cfargument name="provider" type="string" required="true">
		<cfargument name="mappings" type="array" required="true">
		<cfset var mapping = "">
		<cfset var params = { blogId = { value = blogId(), cfsqltype = "cf_sql_integer" }, provider = { value = arguments.provider, cfsqltype = "cf_sql_varchar" } }>
		<cfset ensureTables()>
		<cftransaction>
			<cfset queryExecute("DELETE FROM SignInGroupRole WHERE BlogRef = :blogId AND Provider = :provider", params)>
			<cfloop array="#arguments.mappings#" index="mapping">
				<cfif len(trim(mapping.groupName ?: "")) and val(mapping.roleId ?: 0) and not isNull(entityLoadByPK("Role", val(mapping.roleId)))>
					<cfset queryExecute("INSERT INTO SignInGroupRole (BlogRef, Provider, GroupName, RoleRef) VALUES (:blogId, :provider, :groupName, :roleId)",
						{ blogId = params.blogId, provider = params.provider, groupName = { value = left(trim(mapping.groupName), 500), cfsqltype = "cf_sql_varchar" }, roleId = { value = val(mapping.roleId), cfsqltype = "cf_sql_integer" } })>
				</cfif>
			</cfloop>
		</cftransaction>
	</cffunction>

	<cffunction name="setUserRoles" access="public" returntype="void" output="false" hint="Gives a user exactly these roles (the ones their directory groups map to), removing any others. Used at every outside sign-in, so a group change takes effect at the next sign-in.">
		<cfargument name="userId" type="numeric" required="true">
		<cfargument name="roleIds" type="array" required="true">
		<cfset var user = entityLoadByPK("Users", arguments.userId)>
		<cfset var roleId = "">
		<cfset var userRole = "">
		<cfset var role = "">
		<cfif isNull(user)>
			<cfreturn>
		</cfif>
		<cftransaction>
			<cfset ormExecuteQuery("DELETE FROM UserRole WHERE UserRef = :user", { user = user })>
			<cfloop array="#arguments.roleIds#" index="roleId">
				<cfset role = entityLoadByPK("Role", val(roleId))>
				<cfif not isNull(role)>
					<cfset userRole = entityNew("UserRole")>
					<cfset userRole.setBlogRef(entityLoadByPK("Blog", blogId()))>
					<cfset userRole.setUserRef(user)>
					<cfset userRole.setRoleRef(role)>
					<cfset userRole.setDate(application.blog.blogNow())>
					<cfset entitySave(userRole)>
				</cfif>
			</cfloop>
		</cftransaction>
	</cffunction>

	<cffunction name="createOutsideUser" access="public" returntype="numeric" output="false" hint="Makes a Galaxie user for someone who signs in with an outside account. It has no usable password: the stored value is never a hash, so password sign-in can't match it. Returns the new user id.">
		<cfargument name="preferredUserName" type="string" required="true">
		<cfargument name="fullName" type="string" required="false" default="">
		<cfargument name="firstName" type="string" required="false" default="">
		<cfargument name="lastName" type="string" required="false" default="">
		<cfargument name="email" type="string" required="false" default="">
		<cfset var userName = "">
		<cfset var n = 1>
		<cfset var user = "">
		<cflock name="galaxieCreateOutsideUser_#application.applicationName#" type="exclusive" timeout="30">
			<!--- A user name nobody has yet: an existing user with the same name is a different person until someone links them. --->
			<cfset userName = left(reReplace(lCase(trim(arguments.preferredUserName)), "[^a-z0-9._@-]", "", "all"), 240)>
			<cfif not len(userName)><cfset userName = "user"></cfif>
			<cfset local.base = userName>
			<!--- The lookup is done outside the loop's condition: Adobe ColdFusion evaluates a condition as a string and fails on a
			query with a struct inside it (NullPointerException, found on ORION 2026-11-14); Lucee doesn't mind. --->
			<cfset local.taken = arrayLen(ormExecuteQuery("FROM Users WHERE UserName = :name", { name = userName })) gt 0>
			<cfloop condition="local.taken">
				<cfset n++>
				<cfset userName = local.base & n>
				<cfset local.taken = arrayLen(ormExecuteQuery("FROM Users WHERE UserName = :name", { name = userName })) gt 0>
			</cfloop>
			<cftransaction>
				<cfset user = entityNew("Users")>
				<cfset user.setBlogRef(entityLoadByPK("Blog", blogId()))>
				<cfset user.setUserToken(createUUID())>
				<cfset user.setUserName(userName)>
				<cfset user.setFirstName(left(arguments.firstName, 125))>
				<cfset user.setLastName(left(arguments.lastName, 125))>
				<cfset user.setFullName(left(len(arguments.fullName) ? arguments.fullName : userName, 255))>
				<cfset user.setDisplayName(left(len(arguments.fullName) ? arguments.fullName : userName, 225))>
				<cfset user.setEmail(left(arguments.email, 255))>
				<cfset user.setDisplayEmailOnBio(false)>
				<cfset user.setProfilePicture("")>
				<cfset user.setBiography("")>
				<cfset user.setWebsite("")>
				<cfset user.setFacebookUrl("")>
				<cfset user.setLinkedInUrl("")>
				<cfset user.setInstagramUrl("")>
				<cfset user.setPassword("!outside:" & createUUID())>
				<cfset user.setSalt("")>
				<cfset user.setActive(true)>
				<cfset user.setDate(application.blog.blogNow())>
				<cfset entitySave(user)>
			</cftransaction>
		</cflock>
		<cfreturn user.getUserId()>
	</cffunction>

	<cffunction name="encryptText" access="public" returntype="string" output="false" hint="Encrypts a value with the same key as the secret settings (2026-11-15: two-step sign-in secrets). An empty string stays empty.">
		<cfargument name="value" type="string" required="true">
		<cfreturn len(arguments.value) ? "enc1:" & encrypt(arguments.value, getEncryptionKey(), "AES/CBC/PKCS5Padding", "Base64") : "">
	</cffunction>

	<cffunction name="decryptText" access="public" returntype="string" output="false" hint="The plain value from encryptText, or an empty string when it can't be read (blog.ini.cfm was replaced).">
		<cfargument name="stored" type="string" required="true">
		<cfif left(arguments.stored, 5) neq "enc1:">
			<cfreturn "">
		</cfif>
		<cftry>
			<cfreturn decrypt(mid(arguments.stored, 6, len(arguments.stored)), getEncryptionKey(), "AES/CBC/PKCS5Padding", "Base64")>
			<cfcatch type="any">
				<cfreturn "">
			</cfcatch>
		</cftry>
	</cffunction>

	<cffunction name="keyedHash" access="public" returntype="string" output="false" hint="A one-way keyed hash (HMAC-SHA256) with the same key (2026-11-15: two-step recovery codes and remembered devices). A copy of the database alone can't test guesses against it.">
		<cfargument name="value" type="string" required="true">
		<cfreturn lCase(hmac(arguments.value, getEncryptionKey(), "HmacSHA256", "utf-8"))>
	</cffunction>

	<cffunction name="blogId" access="private" returntype="numeric" output="false">
		<cfreturn application.BlogDbObj.getBlogId()>
	</cffunction>

	<cffunction name="getEncryptionKey" access="private" returntype="string" output="false" hint="The key for secret settings, kept in blog.ini.cfm ([signIn] encryptionKey). Made the first time it's needed.">
		<cfset var key = "">
		<cfif structKeyExists(variables, "encryptionKey") and len(variables.encryptionKey)>
			<cfreturn variables.encryptionKey>
		</cfif>
		<cfset key = getProfileString(application.blogIniPath, "signIn", "encryptionKey")>
		<cfif not len(key)>
			<cfset key = generateSecretKey("AES")>
			<cfset setProfileString(application.blogIniPath, "signIn", "encryptionKey", key)>
			<!--- Read back: never encrypt with a key that didn't reach the file. --->
			<cfif getProfileString(application.blogIniPath, "signIn", "encryptionKey") neq key>
				<cfthrow message="The sign-in settings couldn't be saved: blog.ini.cfm can't be written.">
			</cfif>
		</cfif>
		<cfset variables.encryptionKey = key>
		<cfreturn key>
	</cffunction>

	<cffunction name="ensureTables" access="private" returntype="void" output="false" hint="Creates the three sign-in tables the first time they're needed, once per application start.">
		<cfset var updater = "">
		<cfif structKeyExists(variables, "tablesReady")>
			<cfreturn>
		</cfif>
		<cflock name="galaxieSignInTables_#application.applicationName#" type="exclusive" timeout="30">
			<cfif not structKeyExists(variables, "tablesReady")>
				<cfset updater = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".common.cfc.DatabaseUpdater" : "common.cfc.DatabaseUpdater").init(application.rootDirectoryPath, application.blogIniPath)>
				<!--- createTableIfMissing picks the SQL by application.databaseType, which only the updater sets (see Scenes.cfc ensureTables). --->
				<cfif not len(application.databaseType ?: "")>
					<cfset application.databaseType = getProfileString(application.blogIniPath, "default", "databaseType")>
				</cfif>
				<cfset updater.createTableIfMissing("SignInSetting", {
					sqlServer: "CREATE TABLE SignInSetting (SignInSettingId INT IDENTITY(1,1) NOT NULL PRIMARY KEY, BlogRef INT NOT NULL, SettingName NVARCHAR(80) NOT NULL, SettingValue NVARCHAR(2000) NULL)",
					mySql: "CREATE TABLE SignInSetting (SignInSettingId INT NOT NULL AUTO_INCREMENT PRIMARY KEY, BlogRef INT NOT NULL, SettingName VARCHAR(80) NOT NULL, SettingValue VARCHAR(2000) NULL) DEFAULT CHARSET=utf8mb4",
					postgre: "CREATE TABLE SignInSetting (SignInSettingId SERIAL PRIMARY KEY, BlogRef INT NOT NULL, SettingName VARCHAR(80) NOT NULL, SettingValue VARCHAR(2000) NULL)"
				})>
				<cfset updater.createTableIfMissing("UserIdentity", {
					sqlServer: "CREATE TABLE UserIdentity (UserIdentityId INT IDENTITY(1,1) NOT NULL PRIMARY KEY, BlogRef INT NOT NULL, UserRef INT NOT NULL, Provider NVARCHAR(40) NOT NULL, Subject NVARCHAR(500) NOT NULL, Email NVARCHAR(255) NULL, Created DATETIME NOT NULL, LastUsed DATETIME NULL)",
					mySql: "CREATE TABLE UserIdentity (UserIdentityId INT NOT NULL AUTO_INCREMENT PRIMARY KEY, BlogRef INT NOT NULL, UserRef INT NOT NULL, Provider VARCHAR(40) NOT NULL, Subject VARCHAR(500) NOT NULL, Email VARCHAR(255) NULL, Created DATETIME NOT NULL, LastUsed DATETIME NULL) DEFAULT CHARSET=utf8mb4",
					postgre: "CREATE TABLE UserIdentity (UserIdentityId SERIAL PRIMARY KEY, BlogRef INT NOT NULL, UserRef INT NOT NULL, Provider VARCHAR(40) NOT NULL, Subject VARCHAR(500) NOT NULL, Email VARCHAR(255) NULL, Created TIMESTAMP NOT NULL, LastUsed TIMESTAMP NULL)"
				})>
				<cfset updater.createTableIfMissing("SignInGroupRole", {
					sqlServer: "CREATE TABLE SignInGroupRole (SignInGroupRoleId INT IDENTITY(1,1) NOT NULL PRIMARY KEY, BlogRef INT NOT NULL, Provider NVARCHAR(40) NOT NULL, GroupName NVARCHAR(500) NOT NULL, RoleRef INT NOT NULL)",
					mySql: "CREATE TABLE SignInGroupRole (SignInGroupRoleId INT NOT NULL AUTO_INCREMENT PRIMARY KEY, BlogRef INT NOT NULL, Provider VARCHAR(40) NOT NULL, GroupName VARCHAR(500) NOT NULL, RoleRef INT NOT NULL) DEFAULT CHARSET=utf8mb4",
					postgre: "CREATE TABLE SignInGroupRole (SignInGroupRoleId SERIAL PRIMARY KEY, BlogRef INT NOT NULL, Provider VARCHAR(40) NOT NULL, GroupName VARCHAR(500) NOT NULL, RoleRef INT NOT NULL)"
				})>
				<cfset variables.tablesReady = true>
			</cfif>
		</cflock>
	</cffunction>

</cfcomponent>
