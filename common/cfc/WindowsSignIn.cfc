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

	Settings (SignIn.cfc getSetting, provider windows):
	windowsEnabled, windowsDomain, windowsAllowGuest, ldapServer, ldapPort, ldapSecure, ldapBaseDn, ldapGroupBaseDn,
	ldapUserAttribute, ldapBindUser, and the secret ldapBindPassword (SignIn.cfc getSecret).
--->

	<cfset variables.provider = "windows">

	<cffunction name="init" access="public" returntype="WindowsSignIn" output="false">
		<cfargument name="signIn" type="any" required="true" hint="application.signIn (SignIn.cfc)">
		<cfset variables.signIn = arguments.signIn>
		<cfreturn this>
	</cffunction>

	<cffunction name="isEnabled" access="public" returntype="boolean" output="false">
		<cfreturn variables.signIn.getSetting("windowsEnabled", "0") eq "1" and len(variables.signIn.getSetting("ldapServer"))>
	</cffunction>

	<cffunction name="getSettings" access="public" returntype="struct" output="false" hint="The settings for the admin's Sign-in window. The directory password is never sent back: only whether one is saved.">
		<cfreturn {
			"windowsEnabled": variables.signIn.getSetting("windowsEnabled", "0") eq "1",
			"windowsDomain": variables.signIn.getSetting("windowsDomain"),
			"windowsAllowGuest": variables.signIn.getSetting("windowsAllowGuest", "0") eq "1",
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
		<cfloop list="windowsEnabled,windowsAllowGuest,ldapSecure" index="name">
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
		<cfset var result = { "found": false, "message": "", "dn": "", "fullName": "", "firstName": "", "lastName": "", "email": "", "groups": [] }>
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
			<cfset entry = runQuery(variables.signIn.getSetting("ldapBaseDn"), "(" & attribute & "=" & escapeFilterValue(trim(arguments.userName)) & ")", "dn,cn,displayName,givenName,sn,mail,memberOf")>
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
		<cfset person = lookupUser(name.user)>
		<cfif not person.found>
			<cfset result.message = person.message>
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
		<cfset subject = lCase(trim(variables.signIn.getSetting("windowsDomain")) & "\" & name.user)>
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

	<cffunction name="testLookup" access="public" returntype="struct" output="false" hint="For the admin's Test connection button: looks up one user name and shows what Windows sign-in would do with it, without signing anyone in.">
		<cfargument name="userName" type="string" required="true">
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
