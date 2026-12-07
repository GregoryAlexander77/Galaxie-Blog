<cfcomponent displayName="WindowsSignIn" output="false" hint="Windows sign-in (2026-11-13, Sign-in options step 2): someone IIS has already signed in with their Windows account is looked up in the directory (LDAP or Active Directory), given the Galaxie roles their groups map to, and signed in. Created when needed by /signin/windows/ and the admin's Sign-in window.">

<!---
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
--->

	<cfset variables.provider = "windows">

	<cffunction name="init" access="public" returntype="WindowsSignIn" output="false">
		<cfargument name="signIn" type="any" required="true" hint="application.signIn (SignIn.cfc)">
		<cfset variables.signIn = arguments.signIn>
		<cfreturn this>
	</cffunction>

	<cffunction name="getMode" access="public" returntype="string" output="false" hint="simple (Galaxie decides) or directory (directory groups decide). A setup saved before the choice existed has a directory server, so it stays directory.">
		<cfset var mode = variables.signIn.getSetting("windowsMode")>
		<cfif mode eq "simple" or mode eq "directory">
			<cfreturn mode>
		</cfif>
		<cfreturn len(variables.signIn.getSetting("ldapServer")) ? "directory" : "simple">
	</cffunction>

	<cffunction name="isEnabled" access="public" returntype="boolean" output="false">
		<cfif variables.signIn.getSetting("windowsEnabled", "0") neq "1" or not len(trim(variables.signIn.getSetting("windowsDomain")))>
			<cfreturn false>
		</cfif>
		<cfreturn getMode() eq "simple" or len(variables.signIn.getSetting("ldapServer")) gt 0>
	</cffunction>

	<cffunction name="allowsRequests" access="public" returntype="boolean" output="false" hint="Simple mode only: whether someone who isn't set up yet may ask for access.">
		<cfreturn getMode() eq "simple" and variables.signIn.getSetting("windowsAllowRequests", "0") eq "1">
	</cffunction>

	<cffunction name="getSettings" access="public" returntype="struct" output="false" hint="The settings for the admin's Sign-in window. The directory password is never sent back: only whether one is saved.">
		<cfreturn {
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
		}>
	</cffunction>

	<cffunction name="saveSettings" access="public" returntype="void" output="false" hint="Saves the settings from the admin's Sign-in window. An empty ldapBindPassword keeps the saved one; clearBindPassword removes it.">
		<cfargument name="settings" type="struct" required="true">
		<cfset var s = arguments.settings>
		<cfset var name = "">
		<cfloop list="windowsDomain,ldapServer,ldapBaseDn,ldapGroupBaseDn,ldapUserAttribute,ldapBindUser" index="name">
			<cfif structKeyExists(s, name)>
				<cfset variables.signIn.setSetting(name, left(trim(s[name]), 500))>
			</cfif>
		</cfloop>
		<cfif structKeyExists(s, "windowsMode") and (s.windowsMode eq "simple" or s.windowsMode eq "directory")>
			<cfset variables.signIn.setSetting("windowsMode", s.windowsMode)>
		</cfif>
		<cfloop list="windowsEnabled,windowsAllowRequests,windowsAllowGuest,windowsMembers,windowsIntranet,ldapSecure" index="name">
			<cfif structKeyExists(s, name)>
				<cfset variables.signIn.setSetting(name, (isBoolean(s[name]) and s[name]) ? "1" : "0")>
			</cfif>
		</cfloop>
		<cfif structKeyExists(s, "ldapPort")>
			<cfset variables.signIn.setSetting("ldapPort", (isValid("integer", s.ldapPort) and s.ldapPort gt 0 and s.ldapPort lt 65536) ? s.ldapPort : "636")>
		</cfif>
		<cfif structKeyExists(s, "clearBindPassword") and isBoolean(s.clearBindPassword) and s.clearBindPassword>
			<cfset variables.signIn.setSecret("ldapBindPassword", "")>
		<cfelseif len(s.ldapBindPassword ?: "")>
			<cfset variables.signIn.setSecret("ldapBindPassword", s.ldapBindPassword)>
		</cfif>
		<cfif structKeyExists(s, "groupRoles") and isArray(s.groupRoles)>
			<cfset variables.signIn.saveGroupRoles(variables.provider, s.groupRoles)>
		</cfif>
	</cffunction>

	<cffunction name="parseWindowsName" access="public" returntype="struct" output="false" hint="Splits the name IIS passes in: DOMAIN\user, or user@domain.example. Returns { domain, user }; both empty when it isn't a name.">
		<cfargument name="rawName" type="string" required="true">
		<cfset var raw = trim(arguments.rawName)>
		<cfif reFind("^[^\\/@]+\\[^\\/@]+$", raw)>
			<cfreturn { "domain": uCase(listFirst(raw, "\")), "user": listLast(raw, "\") }>
		<cfelseif reFind("^[^\\/@]+@[^\\/@]+$", raw)>
			<cfreturn { "domain": uCase(listLast(raw, "@")), "user": listFirst(raw, "@") }>
		</cfif>
		<cfreturn { "domain": "", "user": "" }>
	</cffunction>

	<cffunction name="domainMatches" access="public" returntype="boolean" output="false" hint="Whether the Windows domain is the one set up for this blog. user@test.local matches TEST.LOCAL or TEST.">
		<cfargument name="domain" type="string" required="true">
		<cfset var wanted = uCase(trim(variables.signIn.getSetting("windowsDomain")))>
		<cfif not len(wanted) or not len(arguments.domain)>
			<cfreturn false>
		</cfif>
		<cfreturn arguments.domain eq wanted or listFirst(arguments.domain, ".") eq wanted or arguments.domain eq listFirst(wanted, ".")>
	</cffunction>

	<cffunction name="accountSubject" access="public" returntype="struct" output="false" hint="Turns a Windows account typed by an administrator (DOMAIN\user or user@domain) into the form it is stored in, the same one a sign-in finds: { ok, subject, message }. Only accounts in the blog's domain are accepted.">
		<cfargument name="account" type="string" required="true">
		<cfset var name = parseWindowsName(arguments.account)>
		<cfif not len(name.user)>
			<cfreturn { "ok": false, "subject": "", "message": "Type the Windows account as DOMAIN\name, eg. " & uCase(variables.signIn.getSetting("windowsDomain", "NETID")) & "\jsmith." }>
		</cfif>
		<cfif not domainMatches(name.domain)>
			<cfreturn { "ok": false, "subject": "", "message": "The Windows account must be in the domain set in Sign-in Options (" & variables.signIn.getSetting("windowsDomain") & ")." }>
		</cfif>
		<cfreturn { "ok": true, "subject": subjectFor(name.user), "message": "" }>
	</cffunction>

	<cffunction name="subjectFor" access="private" returntype="string" output="false" hint="How a Windows account is stored in UserIdentity: the configured domain, a backslash and the user name, in lower case. Both modes use it, so they find the same link.">
		<cfargument name="user" type="string" required="true">
		<cfreturn lCase(trim(variables.signIn.getSetting("windowsDomain")) & "\" & trim(arguments.user))>
	</cffunction>

	<cffunction name="escapeFilterValue" access="public" returntype="string" output="false" hint="A value made safe to put inside an LDAP search filter (RFC 4515), so a name like *)(uid=* can't change the search.">
		<cfargument name="value" type="string" required="true">
		<cfset var result = replace(arguments.value, "\", "\5c", "all")>
		<cfset result = replace(result, "*", "\2a", "all")>
		<cfset result = replace(result, "(", "\28", "all")>
		<cfset result = replace(result, ")", "\29", "all")>
		<cfset result = replace(result, chr(0), "\00", "all")>
		<cfreturn result>
	</cffunction>

	<cffunction name="lookupUser" access="public" returntype="struct" output="false" hint="Finds a user name in the directory. Returns { found, message, dn, fullName, firstName, lastName, email, groups (DNs) }.">
		<cfargument name="userName" type="string" required="true">
		<cfset var result = { "found": false, "message": "", "dn": "", "fullName": "", "firstName": "", "lastName": "", "email": "", "groups": [], "department": "", "title": "", "office": "" }>
		<cfset var attribute = variables.signIn.getSetting("ldapUserAttribute", "sAMAccountName")>
		<cfset var entry = "">
		<cfif not len(trim(arguments.userName))>
			<cfset result.message = "No user name was given.">
			<cfreturn result>
		</cfif>
		<!--- The attribute name comes from the settings, but it goes into the filter as it is, so only a plain name is allowed. --->
		<cfif not reFind("^[A-Za-z][A-Za-z0-9-]*$", attribute)>
			<cfset result.message = "The user name attribute in the Sign-in settings isn't a valid attribute name.">
			<cfreturn result>
		</cfif>
		<cftry>
			<cfset entry = runQuery(variables.signIn.getSetting("ldapBaseDn"), "(" & attribute & "=" & escapeFilterValue(trim(arguments.userName)) & ")", "dn,cn,displayName,givenName,sn,mail,memberOf,department,title,physicalDeliveryOfficeName")>
			<cfcatch type="any">
				<cfset result.message = "The directory couldn't be reached or refused the search: " & cfcatch.message>
				<cfreturn result>
			</cfcatch>
		</cftry>
		<cfif entry.recordCount neq 1>
			<cfset result.message = entry.recordCount ? "More than one directory entry has this user name." : "This user name isn't in the directory.">
			<cfreturn result>
		</cfif>
		<cfset result.found = true>
		<cfset result.dn = entry.dn>
		<cfset result.firstName = listFirst(entry.givenName ?: "", "|")>
		<cfset result.lastName = listFirst(entry.sn ?: "", "|")>
		<cfset result.fullName = len(entry.displayName ?: "") ? listFirst(entry.displayName, "|") : listFirst(entry.cn ?: "", "|")>
		<cfset result.email = listFirst(entry.mail ?: "", "|")>
		<!--- Member details for group rules (2026-11-19, members-only step 5). --->
		<cfset result.department = listFirst(entry.department ?: "", "|")>
		<cfset result.title = listFirst(entry.title ?: "", "|")>
		<cfset result.office = listFirst(entry.physicalDeliveryOfficeName ?: "", "|")>
		<!--- Both ways, combined: memberOf where the directory fills it in (Active Directory always does; OpenLDAP only with
		its overlay, and then only for some group types), plus a search of the groups that list the person. --->
		<cfset result.groups = len(entry.memberOf ?: "") ? listToArray(entry.memberOf, "|") : []>
		<cftry>
			<cfloop array="#findGroups(result.dn, trim(arguments.userName))#" index="local.group">
				<cfif not arrayFindNoCase(result.groups, local.group)>
					<cfset arrayAppend(result.groups, local.group)>
				</cfif>
			</cfloop>
			<cfcatch type="any">
				<!--- A directory that refuses the group search still has memberOf. --->
			</cfcatch>
		</cftry>
		<cfreturn result>
	</cffunction>

	<cffunction name="rolesForGroups" access="public" returntype="array" output="false" hint="The role ids that a list of group DNs map to. A mapping can name a group by its full DN or just its name (CN), in any case.">
		<cfargument name="groups" type="array" required="true">
		<cfset var roleIds = []>
		<cfset var mapping = "">
		<cfset var group = "">
		<cfset var names = []>
		<cfloop array="#arguments.groups#" index="group">
			<cfset arrayAppend(names, lCase(trim(group)))>
			<cfset arrayAppend(names, lCase(trim(reReplaceNoCase(listFirst(group, ","), "^\s*cn\s*=\s*", ""))))>
		</cfloop>
		<cfloop array="#variables.signIn.getGroupRoles(variables.provider)#" index="mapping">
			<cfif arrayFind(names, lCase(trim(mapping.groupName))) and not arrayFind(roleIds, mapping.roleId)>
				<cfset arrayAppend(roleIds, mapping.roleId)>
			</cfif>
		</cfloop>
		<cfreturn roleIds>
	</cffunction>

	<cffunction name="signIn" access="public" returntype="struct" output="false" hint="Signs in someone IIS signed in with their Windows account. rawName is the name IIS passed in (DOMAIN\user). Returns { success, message }.">
		<cfargument name="rawName" type="string" required="true">
		<cfargument name="ipAddress" type="string" required="false" default="">
		<cfargument name="httpUserAgent" type="string" required="false" default="">
		<cfset var result = { "success": false, "message": "" }>
		<cfset var name = parseWindowsName(arguments.rawName)>
		<cfset var person = "">
		<cfset var roleIds = []>
		<cfset var userId = 0>
		<cfset var user = "">
		<cfset var subject = "">
		<cfif not isEnabled()>
			<cfset result.message = "Windows sign-in isn't turned on for this blog.">
			<cfreturn result>
		</cfif>
		<cfif not len(name.user)>
			<cfset result.message = "The web server didn't pass on a Windows account. Windows Authentication may not be turned on for this folder.">
			<cfreturn result>
		</cfif>
		<cfif not domainMatches(name.domain)>
			<cfset result.message = "Your Windows account (" & name.domain & ") isn't in the domain this blog is set up for.">
			<cfreturn result>
		</cfif>
		<cfif getMode() eq "simple">
			<cfreturn signInSimple(name.user, arguments.ipAddress, arguments.httpUserAgent)>
		</cfif>
		<cfset person = lookupUser(name.user)>
		<cfif not person.found>
			<!--- The person signing in gets the plain reason, without the server's address or error (2026-11-14). The admin's Test shows the detail. --->
			<cfset result.message = find("The directory couldn't be reached", person.message) eq 1 ? "The directory couldn't be reached. Please try again later, or ask the blog's administrator." : person.message>
			<cfreturn result>
		</cfif>
		<cfset roleIds = rolesForGroups(person.groups)>
		<cfif not arrayLen(roleIds)>
			<cfif variables.signIn.getSetting("windowsAllowGuest", "0") eq "1">
				<cfset local.guest = ormExecuteQuery("FROM Role WHERE RoleName = 'Guest'", true)>
				<cfif not isNull(local.guest)>
					<cfset arrayAppend(roleIds, local.guest.getRoleId())>
				</cfif>
			</cfif>
			<cfif not arrayLen(roleIds)>
				<cfset result.message = "Your account doesn't have access to this blog's administrative site. Please ask the blog's administrator.">
				<cfreturn result>
			</cfif>
		</cfif>
		<!--- The identity is the domain and user name, so the same user name in another domain is a different person. The
		domain is always the one in the settings (domainMatches checked it above), so TEST\jsmith and jsmith@test.local, the same
		person written two ways, are one identity. --->
		<cfset subject = subjectFor(name.user)>
		<cfset userId = variables.signIn.findUserIdByIdentity(variables.provider, subject)>
		<cfif userId>
			<cfset user = entityLoadByPK("Users", userId)>
			<cfif isNull(user) or not user.getActive()>
				<cfset result.message = "Your Galaxie account has been turned off. Please ask the blog's administrator.">
				<cfreturn result>
			</cfif>
		<cfelse>
			<cfset userId = variables.signIn.createOutsideUser(name.user, person.fullName, person.firstName, person.lastName, person.email)>
			<cfset user = entityLoadByPK("Users", userId)>
		</cfif>
		<cfset variables.signIn.linkIdentity(userId, variables.provider, subject, person.email)>
		<cfset variables.signIn.setUserRoles(userId, roleIds)>
		<!--- Recorded like a password sign-in: Last Login and the Admin Log. --->
		<cftransaction>
			<cfset user.setLastLogin(application.blog.blogNow())>
			<cfset entitySave(user)>
		</cftransaction>
		<cfset application.blog.saveAdminLog(userId, arguments.ipAddress, arguments.httpUserAgent)>
		<cfset variables.signIn.startSession(user.getUserName(), variables.provider)>
		<cfset result.success = true>
		<cfreturn result>
	</cffunction>

	<!--- ****************************************************************************************************************
		Domain users as members (2026-11-19, owner, members-only step 5): readers on the site, never admin users. Their directory
		groups (by name), department, job title and office become member details, so group rules can use them. Needs the
		directory settings (LDAP or Active Directory) for their email address and groups, and member accounts turned on.
	***************************************************************************************************************** --->
	<cffunction name="isMembersOn" access="public" returntype="boolean" output="false" hint="Whether people in the domain can sign in to the site as members.">
		<cfreturn isEnabled() and getMode() eq "directory" and variables.signIn.getSetting("windowsMembers", "0") eq "1">
	</cffunction>

	<cffunction name="isIntranet" access="public" returntype="boolean" output="false" hint="Whether the whole site is only for signed-in people (Application.cfc intranetGate).">
		<cfreturn isMembersOn() and variables.signIn.getSetting("windowsIntranet", "0") eq "1">
	</cffunction>

	<cffunction name="groupNames" access="public" returntype="string" output="false" hint="Directory groups by name: CN=HR-Staff,OU=Groups,... becomes HR-Staff. A comma list.">
		<cfargument name="groups" type="array" required="true">
		<cfset var names = []>
		<cfset var dn = "">
		<cfset var cn = "">
		<cfloop array="#arguments.groups#" index="dn">
			<cfset cn = reReplaceNoCase(listFirst(dn, ","), "^\s*cn=", "")>
			<cfif len(trim(cn)) and not arrayFindNoCase(names, trim(cn))><cfset arrayAppend(names, trim(cn))></cfif>
		</cfloop>
		<cfreturn arrayToList(names, ", ")>
	</cffunction>

	<cffunction name="signInMember" access="public" returntype="struct" output="false"
			hint="Signs in someone IIS signed in with their Windows account as a member of the site (a reader). Returns { success, message }.">
		<cfargument name="rawName" type="string" required="true">
		<cfargument name="ipAddress" type="string" required="false" default="">
		<cfargument name="httpUserAgent" type="string" required="false" default="">
		<cfset var result = { "success": false, "message": "" }>
		<cfset var name = parseWindowsName(arguments.rawName)>
		<cfset var person = "">
		<cfset var email = "">
		<cfset var signedIn = "">
		<cfif not isMembersOn()>
			<cfset result.message = "Signing in to the site with Windows isn't turned on.">
			<cfreturn result>
		</cfif>
		<cfif not structKeyExists(application, "members") or not application.members.isEnabled()>
			<cfset result.message = "Member accounts aren't turned on for this site.">
			<cfreturn result>
		</cfif>
		<cfif not len(name.user)>
			<cfset result.message = "The web server didn't pass on a Windows account. Windows Authentication may not be turned on for this folder.">
			<cfreturn result>
		</cfif>
		<cfif not domainMatches(name.domain)>
			<cfset result.message = "Your Windows account (" & name.domain & ") isn't in the domain this site is set up for.">
			<cfreturn result>
		</cfif>
		<cfset person = lookupUser(name.user)>
		<cfif not person.found>
			<cfset result.message = find("The directory couldn't be reached", person.message) eq 1 ? "The directory couldn't be reached. Please try again later, or ask the site's administrator." : person.message>
			<cfreturn result>
		</cfif>
		<!--- The directory's email address, which the domain vouches for. Without one, the account's own address when the domain is a
		DNS name (jsmith@corp.example.com); a member can't be made without an address. --->
		<cfset email = trim(person.email)>
		<cfif not isValid("email", email) and find(".", variables.signIn.getSetting("windowsDomain")) and isValid("email", name.user & "@" & lCase(variables.signIn.getSetting("windowsDomain")))>
			<cfset email = name.user & "@" & lCase(variables.signIn.getSetting("windowsDomain"))>
		</cfif>
		<cfif not isValid("email", email)>
			<cfset result.message = "Your directory entry has no email address, so you can't be signed in to the site. Please ask the site's administrator.">
			<cfreturn result>
		</cfif>
		<cfset signedIn = application.members.signInWithAccount(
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
			})>
		<cfset result.success = signedIn.success>
		<cfset result.message = signedIn.message>
		<cfreturn result>
	</cffunction>

	<cffunction name="signInSimple" access="private" returntype="struct" output="false" hint="Simple mode: the user an Administrator gave this Windows account signs in with their own Galaxie roles. Returns { success, message, canRequest }: canRequest when nobody has the account and new people may ask for access.">
		<cfargument name="user" type="string" required="true">
		<cfargument name="ipAddress" type="string" required="false" default="">
		<cfargument name="httpUserAgent" type="string" required="false" default="">
		<cfset var result = { "success": false, "message": "", "canRequest": false }>
		<cfset var subject = subjectFor(arguments.user)>
		<cfset var userId = variables.signIn.findUserIdByIdentity(variables.provider, subject)>
		<cfset var account = "">
		<cfif not userId>
			<cfif allowsRequests()>
				<cfset result.canRequest = true>
				<cfset result.message = "This is the first time you've signed in here.">
			<cfelse>
				<cfset result.message = "Your Windows account isn't set up on this blog. Please ask the blog's administrator.">
			</cfif>
			<cfreturn result>
		</cfif>
		<cfset account = entityLoadByPK("Users", userId)>
		<cfif isNull(account) or not account.getActive()>
			<cfset result.message = "Your Galaxie account has been turned off. Please ask the blog's administrator.">
			<cfreturn result>
		</cfif>
		<!--- No roles: someone who asked for access and is still waiting, or an account nobody finished setting up. --->
		<cfif not len(application.blog.getUserBlogRoles(account.getUserName(), "roleList"))>
			<cfset result.message = "Your access is waiting for the blog's administrator. You'll be able to sign in once they've given you a role.">
			<cfreturn result>
		</cfif>
		<cfset variables.signIn.linkIdentity(userId, variables.provider, subject, account.getEmail() ?: "")>
		<cftransaction>
			<cfset account.setLastLogin(application.blog.blogNow())>
			<cfset entitySave(account)>
		</cftransaction>
		<cfset application.blog.saveAdminLog(userId, arguments.ipAddress, arguments.httpUserAgent)>
		<cfset variables.signIn.startSession(account.getUserName(), variables.provider)>
		<cfset result.success = true>
		<cfreturn result>
	</cffunction>

	<cffunction name="requestAccess" access="public" returntype="struct" output="false" hint="Simple mode, when new people may ask: makes a user with NO roles for this Windows account, with the name and email they typed, and tells the blog's email. They can't sign in until an Administrator gives them a role. Returns { success, message }.">
		<cfargument name="rawName" type="string" required="true" hint="The name IIS passed in (DOMAIN\user), never anything the visitor typed.">
		<cfargument name="firstName" type="string" required="true">
		<cfargument name="lastName" type="string" required="true">
		<cfargument name="email" type="string" required="true">
		<cfset var result = { "success": false, "message": "" }>
		<cfset var name = parseWindowsName(arguments.rawName)>
		<cfset var subject = "">
		<cfset var userId = 0>
		<cfset var givenFirst = left(trim(arguments.firstName), 125)>
		<cfset var givenLast = left(trim(arguments.lastName), 125)>
		<cfset var givenEmail = left(trim(arguments.email), 255)>
		<cfif not isEnabled() or not allowsRequests() or not len(name.user) or not domainMatches(name.domain)>
			<cfset result.message = "Asking for access isn't turned on for this blog.">
			<cfreturn result>
		</cfif>
		<cfif not len(givenFirst) or not len(givenLast) or not isValid("email", givenEmail)>
			<cfset result.message = "Please fill in your first name, last name and a valid email address.">
			<cfreturn result>
		</cfif>
		<cfset subject = subjectFor(name.user)>
		<cflock name="galaxieWindowsRequest_#application.applicationName#" type="exclusive" timeout="30">
			<!--- One request per Windows account: asking again doesn't make another user. --->
			<cfif variables.signIn.findUserIdByIdentity(variables.provider, subject)>
				<cfset result.success = true>
				<cfset result.message = "You've already asked. Your access is waiting for the blog's administrator.">
				<cfreturn result>
			</cfif>
			<cfset userId = variables.signIn.createOutsideUser(name.user, givenFirst & " " & givenLast, givenFirst, givenLast, givenEmail)>
			<cfset variables.signIn.setUserRoles(userId, [])>
			<cfset variables.signIn.linkIdentity(userId, variables.provider, subject, givenEmail)>
		</cflock>
		<cftry>
			<cfset emailAccessRequest(subject, givenFirst & " " & givenLast, givenEmail)>
			<cfcatch type="any">
				<!--- The request is saved either way; the administrator also sees the new user, with no role, in Users. --->
			</cfcatch>
		</cftry>
		<cfset result.success = true>
		<cfset result.message = "Thanks. The blog's administrator has been told. You'll be able to sign in once they've given you access.">
		<cfreturn result>
	</cffunction>

	<cffunction name="emailAccessRequest" access="private" returntype="void" output="false" hint="Tells the blog's own email address that someone asked for access. Nothing in it grants access: the administrator gives a role in Users.">
		<cfargument name="subject" type="string" required="true">
		<cfargument name="fullName" type="string" required="true">
		<cfargument name="email" type="string" required="true">
		<cfset var to = trim(application.BlogDbObj.getBlogEmail() ?: "")>
		<cfset var body = "">
		<cfset var emailBody = "">
		<cfif not isValid("email", to)>
			<cfreturn>
		</cfif>
		<cfsavecontent variable="body"><cfoutput>
			<p>Someone signed in with their Windows account and asked for access to the administrative site.</p>
			<table cellpadding="5" cellspacing="5" border="0" align="left">
				<tr><td align="right" valign="top">Windows account:</td><td align="left">#encodeForHtml(uCase(listFirst(arguments.subject, "\")) & "\" & listLast(arguments.subject, "\"))#</td></tr>
				<tr><td align="right" valign="top">Name they gave:</td><td align="left">#encodeForHtml(arguments.fullName)#</td></tr>
				<tr><td align="right" valign="top">Email they gave:</td><td align="left">#encodeForHtml(arguments.email)#</td></tr>
			</table>
			<p style="clear: both;">To let them in, sign in to the administrative site, open Users, find them and give them a role. They have no role until you do, so they can't get in. To turn them away, delete the user.</p>
		</cfoutput></cfsavecontent>
		<cfinvoke component="#createObject('component', application.rendererComponentPath)#" method="renderEmail" returnvariable="emailBody">
			<cfinvokeargument name="email" value="#to#">
			<cfinvokeargument name="emailTitle" value="Access requested">
			<cfinvokeargument name="emailDesc" value="#arguments.fullName# asked for access to #application.BlogDbObj.getBlogTitle()#">
			<cfinvokeargument name="emailBody" value="#body#">
			<cfinvokeargument name="callToActionText" value="">
			<cfinvokeargument name="callToActionLink" value="">
		</cfinvoke>
		<cfset createObject("component", application.utilsComponentPath).mail(to = to, subject = "Access requested - #application.BlogDbObj.getBlogTitle()#", body = emailBody)>
	</cffunction>

	<cffunction name="testLookup" access="public" returntype="struct" output="false" hint="For the admin's Test connection button: looks up one user name and shows what Windows sign-in would do with it, without signing anyone in.">
		<cfargument name="userName" type="string" required="true">
		<!--- Nothing to test against yet: say so, rather than Adobe ColdFusion's "Attribute validation error for CFLDAP" (2026-11-14). --->
		<cfif not len(trim(variables.signIn.getSetting("ldapServer"))) or not len(trim(variables.signIn.getSetting("ldapBaseDn")))>
			<cfreturn { "found": false, "message": "The directory server and where people are haven't been saved yet. Fill them in, click Save, then test again. The test uses the saved settings.",
				"fullName": "", "email": "", "groups": [], "roles": [], "allowedIn": false, "notSetUp": true }>
		</cfif>
		<cfset var person = lookupUser(arguments.userName)>
		<cfset var roleIds = person.found ? rolesForGroups(person.groups) : []>
		<cfset var roleNames = []>
		<cfset var roleId = "">
		<cfloop array="#roleIds#" index="roleId">
			<cfset arrayAppend(roleNames, entityLoadByPK("Role", roleId).getRoleName())>
		</cfloop>
		<cfreturn { "found": person.found, "message": person.message, "fullName": person.fullName, "email": person.email, "groups": person.groups, "roles": roleNames,
			"allowedIn": arrayLen(roleNames) gt 0 or variables.signIn.getSetting("windowsAllowGuest", "0") eq "1" }>
	</cffunction>

	<cffunction name="findGroups" access="private" returntype="array" output="false" hint="The groups a user is in, for a directory that doesn't fill in memberOf (OpenLDAP without the memberOf overlay): groups that list them as member, uniqueMember or memberUid.">
		<cfargument name="userDn" type="string" required="true">
		<cfargument name="userName" type="string" required="true">
		<cfset var base = len(variables.signIn.getSetting("ldapGroupBaseDn")) ? variables.signIn.getSetting("ldapGroupBaseDn") : variables.signIn.getSetting("ldapBaseDn")>
		<cfset var dn = escapeFilterValue(arguments.userDn)>
		<cfset var rows = runQuery(base, "(|(member=" & dn & ")(uniqueMember=" & dn & ")(memberUid=" & escapeFilterValue(arguments.userName) & "))", "dn")>
		<cfset var groups = []>
		<cfloop query="rows">
			<cfset arrayAppend(groups, rows.dn)>
		</cfloop>
		<cfreturn groups>
	</cffunction>

	<cffunction name="runQuery" access="private" returntype="query" output="false" hint="One directory search with the saved settings. Multi-valued attributes come back separated by |, since DNs contain commas.">
		<cfargument name="start" type="string" required="true">
		<cfargument name="filter" type="string" required="true">
		<cfargument name="attributes" type="string" required="true">
		<cfset var rows = "">
		<cfset var ldapArgs = {
			action: "query", name: "rows", server: variables.signIn.getSetting("ldapServer"), port: val(variables.signIn.getSetting("ldapPort", "636")),
			start: arguments.start, filter: arguments.filter, attributes: arguments.attributes, scope: "subtree", delimiter: "|", timeout: 15, maxRows: 50
		}>
		<cfif len(variables.signIn.getSetting("ldapBindUser"))>
			<cfset ldapArgs.username = variables.signIn.getSetting("ldapBindUser")>
			<cfset ldapArgs.password = variables.signIn.getSecret("ldapBindPassword")>
		</cfif>
		<cfif variables.signIn.getSetting("ldapSecure", "1") eq "1">
			<cfset ldapArgs.secure = "CFSSL_BASIC">
		</cfif>
		<cfldap attributeCollection="#ldapArgs#">
		<cfreturn rows>
	</cffunction>

</cfcomponent>
