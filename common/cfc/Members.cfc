<cfcomponent displayName="Members" output="false" hint="Member accounts (2026-10-15): visitors sign in with a one-time link emailed to them - no passwords - and get their own account. Created once as application.members in Application.cfc. Entities: MemberSetting, BlogMember, MemberLoginToken, MemberRememberToken (common/cfc/db/galaxieDb). Remote calls: ProxyController.cfc's member* methods; the visitor side is common/js/members.js. See doc/aiDraftArticles/memberAccountsDesign.cfm.">

<!---
	Members are NOT admin users. Nothing here touches the admin login (cflogin, session roles, the Users table): a member
	session lives only in session.galaxieMember, and the admin site never reads it. A member can't reach an admin window.

	Every write is inside a cftransaction: the application sets ormsettings.flushAtRequestEnd = false, so an entity change
	made outside a transaction (without ormFlush) would never reach the database.

	Tokens (the emailed sign-in link and the 'Keep me signed in' cookie) are long random values; only their SHA-256 hash
	is stored, so a copy of the database can't be used to sign in.
--->

<cffunction name="init" access="public" returntype="any" output="false">
	<!--- How long an emailed sign-in link works. --->
	<cfset variables.linkMinutes = 15>
	<!--- Sign-in emails allowed in 15 minutes, per address and per visitor IP address, so the form can't flood an inbox. --->
	<cfset variables.perEmailLimit = 3>
	<cfset variables.perIpLimit = 10>
	<cfset variables.settingsCache = {}>
	<cfreturn this>
</cffunction>

<!--- ********************************************************************************************************************
	Settings (Blog Options > Member Accounts)
********************************************************************************************************************* --->

<cffunction name="getSettings" access="public" returntype="struct" output="false" hint="{ enabled, rememberDays }">
	<cfset var entity = loadSettingsEntity()>
	<cfset var settings = { enabled: false, rememberDays: 30 }>
	<cfif not isNull(entity)>
		<cfset settings.enabled = isTrue(entity.getEnabled(), false)>
		<cfset settings.rememberDays = val(valueOrEmpty(entity.getRememberDays())) gt 0 ? val(entity.getRememberDays()) : 30>
	</cfif>
	<cfreturn settings>
</cffunction>

<cffunction name="isEnabled" access="public" returntype="boolean" output="false"
		hint="Whether visitors can use member accounts: switched on in Blog Options AND the blog's email address filled in (2026-10-17). Sign-in links are emailed, and without the blog's email address utils.cfc mail() stops the whole request, so until it's filled in there's no Sign in link and no invitation in confirmation emails. Blog Options and Members say so (canSendEmail).">
	<cfreturn cachedSettings().enabled and canSendEmail()>
</cffunction>

<cffunction name="canSendEmail" access="public" returntype="boolean" output="false" hint="Whether the blog's email address (Blog Settings) is filled in, which every email the blog sends needs.">
	<cfreturn len(trim(application.BlogDbObj.getBlogEmail())) gt 0>
</cffunction>

<cffunction name="saveSettings" access="public" returntype="struct" output="false" hint="Returns { success, errors[] }.">
	<cfargument name="enabled" type="boolean" required="true">
	<cfargument name="rememberDays" required="true">
	<cfset var result = { success: false, errors: [] }>
	<cfset var entity = "">
	<cfif not isNumeric(arguments.rememberDays) or int(arguments.rememberDays) lt 1 or int(arguments.rememberDays) gt 365>
		<cfset arrayAppend(result.errors, "Keep members signed in for 1 to 365 days.")>
		<cfreturn result>
	</cfif>
	<cftransaction>
		<cfset entity = loadSettingsEntity()>
		<cfif isNull(entity)>
			<cfset entity = entityNew("MemberSetting")>
			<cfset entity.setBlogRef(javacast("int", application.BlogDbObj.getBlogId()))>
			<cfset entity.setCreated(now())>
		</cfif>
		<cfset entity.setEnabled(arguments.enabled)>
		<cfset entity.setRememberDays(javacast("int", int(arguments.rememberDays)))>
		<cfset entity.setUpdated(now())>
		<cfset entitySave(entity)>
	</cftransaction>
	<cfset variables.settingsCache = {}>
	<cfset result.success = true>
	<cfreturn result>
</cffunction>

<!--- ********************************************************************************************************************
	Signing in with an emailed link
********************************************************************************************************************* --->

<cffunction name="requestSignIn" access="public" returntype="struct" output="false"
		hint="Emails a one-time sign-in link. Returns { success, message }. The message is the same whether or not the address has an account, so the form can't be used to find out who does.">
	<cfargument name="email" type="string" required="true">
	<cfargument name="returnUrl" type="string" required="false" default="" hint="The page the visitor asked from; the link brings them back to it.">
	<cfargument name="ipAddress" type="string" required="false" default="">
	<cfset var result = { success: false, message: "" }>
	<cfset var address = lCase(trim(arguments.email))>
	<cfset var token = "">
	<cfset var link = "">
	<cfset var entity = "">
	<cfset var member = "">
	<cfif not isEnabled()>
		<cfset result.message = "Member accounts aren't available on this site.">
		<cfreturn result>
	</cfif>
	<cfif not len(address) or len(address) gt 255 or not isValid("email", address)>
		<cfset result.message = "Please enter a valid email address.">
		<cfreturn result>
	</cfif>
	<cfif not allowRequest(address, arguments.ipAddress)>
		<cfset result.message = "Too many sign-in emails were asked for. Please wait a few minutes and try again.">
		<cfreturn result>
	</cfif>
	<cfset result.success = true>
	<cfset result.message = "If that address can be used here, a sign-in link is on its way. It works once, for #variables.linkMinutes# minutes.">
	<!--- A blocked member gets the same reply but no email. --->
	<cfset member = findMemberByEmail(address)>
	<cfif isStruct(member) and member.status eq "blocked">
		<cfreturn result>
	</cfif>
	<cfset token = newToken()>
	<cftransaction>
		<cfset removeOldLoginTokens()>
		<cfset entity = entityNew("MemberLoginToken")>
		<cfset entity.setBlogRef(javacast("int", application.BlogDbObj.getBlogId()))>
		<cfset entity.setTokenHash(hashToken(token))>
		<cfset entity.setEmail(address)>
		<cfset entity.setPurpose("signIn")>
		<cfset entity.setExpires(dateAdd("n", variables.linkMinutes, now()))>
		<cfset entity.setUsed(false)>
		<cfset entity.setRequestIp(left(arguments.ipAddress, 64))>
		<cfset entity.setCreated(now())>
		<cfset entitySave(entity)>
	</cftransaction>
	<cfset link = signInLink(token, arguments.returnUrl)>
	<cftry>
		<cfset sendSignInEmail(address, link)>
		<cfcatch type="any">
			<cflog file="galaxieMembers" type="error" text="The sign-in email couldn't be sent: #cfcatch.message#">
			<cfset result.success = false>
			<cfset result.message = "The sign-in email couldn't be sent. Please try again later.">
		</cfcatch>
	</cftry>
	<cfreturn result>
</cffunction>

<cffunction name="completeSignIn" access="public" returntype="struct" output="false"
		hint="Uses an emailed sign-in token: signs the visitor in (making their account on the first sign-in). Returns { success, message, member }.">
	<cfargument name="token" type="string" required="true">
	<cfargument name="remember" type="boolean" required="false" default="false">
	<cfargument name="userAgent" type="string" required="false" default="">
	<cfset var result = { success: false, message: "This sign-in link has expired or was already used. Please ask for a new one.", member: {} }>
	<cfset var found = []>
	<cfset var loginToken = "">
	<cfset var address = "">
	<cfset var entity = "">
	<cfif not isEnabled() or not reFind("^[a-f0-9]{64}$", arguments.token)>
		<cfreturn result>
	</cfif>
	<cftransaction>
		<cfset found = ormExecuteQuery("FROM MemberLoginToken WHERE BlogRef = :blogId AND TokenHash = :tokenHash AND Purpose = 'signIn'", { blogId = javacast("int", application.BlogDbObj.getBlogId()), tokenHash = hashToken(arguments.token) })>
		<cfif not arrayLen(found)>
			<cftransaction action="rollback"/>
			<cfreturn result>
		</cfif>
		<cfset loginToken = found[1]>
		<cfif isTrue(loginToken.getUsed(), true) or dateCompare(loginToken.getExpires(), now()) lt 0>
			<cftransaction action="rollback"/>
			<cfreturn result>
		</cfif>
		<!--- Used once, even if what follows fails. --->
		<cfset loginToken.setUsed(true)>
		<cfset entitySave(loginToken)>
		<cfset address = loginToken.getEmail()>
		<cfset found = ormExecuteQuery("FROM BlogMember WHERE BlogRef = :blogId AND Email = :email", { blogId = javacast("int", application.BlogDbObj.getBlogId()), email = address })>
		<cfif arrayLen(found)>
			<cfset entity = found[1]>
		<cfelse>
			<cfset entity = entityNew("BlogMember")>
			<cfset entity.setBlogRef(javacast("int", application.BlogDbObj.getBlogId()))>
			<cfset entity.setEmail(address)>
			<cfset entity.setName("")>
			<cfset entity.setPhone("")>
			<cfset entity.setTimeZone("")>
			<cfset entity.setStatus("active")>
			<cfset entity.setCreated(now())>
		</cfif>
		<cfif valueOrEmpty(entity.getStatus()) eq "blocked">
			<cfset entitySave(entity)>
			<cfset result.message = "This account can't be used. Please contact the site's owner.">
			<cfreturn result>
		</cfif>
		<!--- Clicking the link proves the address is theirs. --->
		<cfset entity.setEmailVerified(true)>
		<cfset entity.setLastSeen(now())>
		<cfset entitySave(entity)>
	</cftransaction>
	<cfset startSession(entity)>
	<!--- Member details (2026-11-19): the emailed link proves the address. --->
	<cftry>
		<cfset saveDetails(entity.getMemberId(), "Emailed link", { "email": valueOrEmpty(entity.getEmail()), "emailConfirmed": "yes", "signInMethod": "Emailed link" })>
		<cfif structKeyExists(application, "memberGroups")><cfset application.memberGroups.applyRules(entity.getMemberId())></cfif>
		<cfif structKeyExists(application, "memberGroups")><cfset application.memberGroups.syncBookingGroups(valueOrEmpty(entity.getEmail()))></cfif>
		<cfcatch type="any"><cflog file="galaxieMembers" type="warning" text="Member details weren't saved: #cfcatch.message#"></cfcatch>
	</cftry>
	<!--- members.js says "You're signed in" on the page the emailed link opens: the Notification Log (2026-11-16). --->
	<cftry><cfset application.blog.getNotificationLog().addForMember(valueOrEmpty(entity.getName()), valueOrEmpty(entity.getEmail()), { "kind": "signedIn" })><cfcatch type="any"></cfcatch></cftry>
	<cfif arguments.remember>
		<cfset setRememberCookie(entity.getMemberId(), arguments.userAgent)>
	</cfif>
	<!--- A Microsoft (etc.) account waiting for this link: clicking it proved the address, so link the account now (2026-11-15). --->
	<cfset linkWaitingAccount(hashToken(arguments.token), entity.getMemberId(), address)>
	<!--- The sign-in log (2026-10-17, owner), like the admin log for admin users. --->
	<cfset logSignIn(entity.getMemberId(), "Email link")>
	<cfset result.success = true>
	<cfset result.message = "">
	<cfset result.member = getCurrentMember()>
	<cfreturn result>
</cffunction>

<cffunction name="signInWithAccount" access="public" returntype="struct" output="false"
		hint="Signs a member in with an account they already have (Google, Microsoft...), after MemberSignIn.cfc has checked the service's answer. Finds them by that account, or links it to the member with the same verified email, or makes a new member. Returns { success, message }.">
	<cfargument name="provider" type="string" required="true" hint="google, microsoft, oidc">
	<cfargument name="providerLabel" type="string" required="true" hint="For the sign-in log and messages, eg. Google.">
	<cfargument name="subject" type="string" required="true" hint="The service's own id for the person (sub).">
	<cfargument name="email" type="string" required="false" default="">
	<cfargument name="emailVerified" type="boolean" required="false" default="false" hint="Only true when the service is trusted to have checked the email.">
	<cfargument name="name" type="string" required="false" default="">
	<cfargument name="remember" type="boolean" required="false" default="false">
	<cfargument name="userAgent" type="string" required="false" default="">
	<cfargument name="pictureUrl" type="string" required="false" default="" hint="The person's picture at the service, copied once when the account is first linked and they have no picture (2026-11-15).">
	<cfargument name="confirmByEmail" type="boolean" required="false" default="false" hint="For a service whose email isn't trusted (Microsoft): the first time, email a one-time link to the address instead of refusing (2026-11-15).">
	<cfargument name="returnUrl" type="string" required="false" default="" hint="Where the emailed link brings them back to.">
	<cfargument name="ipAddress" type="string" required="false" default="" hint="For the limit on emailed links.">
	<cfargument name="details" type="struct" required="false" default="#{}#" hint="What the service said about the person (2026-11-19, member details): firstName, lastName, organization, roles, groups, username. saveDetails keeps only the details it knows.">
	<!--- Members only: nothing here reads or writes the admin users, roles or sessions. --->
	<cfset var result = { success: false, pending: false, message: "" }>
	<cfset var alreadyLinked = false>
	<cfset var address = lCase(trim(arguments.email))>
	<cfset var params = { blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" }, provider = { value = lCase(arguments.provider), cfsqltype = "cf_sql_varchar" }, subject = { value = arguments.subject, cfsqltype = "cf_sql_varchar" } }>
	<cfset var linked = "">
	<cfset var found = []>
	<cfset var entity = "">
	<cfset var isNewLink = false>
	<cfif not isEnabled()>
		<cfset result.message = "Member accounts aren't available on this site.">
		<cfreturn result>
	</cfif>
	<cfif not len(arguments.subject) or len(arguments.subject) gt 255>
		<cfset result.message = arguments.providerLabel & " didn't sign you in. Please try again, or use the emailed link.">
		<cfreturn result>
	</cfif>
	<cfset ensureIdentityTable()>
	<!--- A service whose email isn't trusted (Microsoft), signing in for the first time: the address is proved with an emailed
	link before anything is linked or made (requestAccountLink). Once linked, it signs straight in. --->
	<cfif arguments.confirmByEmail and not arguments.emailVerified>
		<cfset linked = queryExecute("SELECT MemberRef FROM MemberIdentity WHERE BlogRef = :blogId AND Provider = :provider AND Subject = :subject", params)>
		<cfset alreadyLinked = linked.recordCount and not isNull(entityLoadByPK("BlogMember", javacast("int", linked.MemberRef)))>
		<cfif not alreadyLinked and len(address) and len(address) lte 255 and isValid("email", address)>
			<cfreturn requestAccountLink(arguments.provider, arguments.providerLabel, arguments.subject, address, arguments.returnUrl, arguments.ipAddress, arguments.name)>
		</cfif>
	</cfif>
	<cftransaction>
		<cfset linked = queryExecute("SELECT MemberRef FROM MemberIdentity WHERE BlogRef = :blogId AND Provider = :provider AND Subject = :subject", params)>
		<cfif linked.recordCount>
			<!--- Signed in with this account before: it's theirs, whatever its email is now. --->
			<cfset entity = entityLoadByPK("BlogMember", javacast("int", linked.MemberRef))>
			<cfif isNull(entity)>
				<!--- The member was deleted some other way: forget the link and treat this as a first sign-in. --->
				<cfset queryExecute("DELETE FROM MemberIdentity WHERE BlogRef = :blogId AND Provider = :provider AND Subject = :subject", params)>
				<cfset entity = "">
			</cfif>
		</cfif>
		<cfif not isObject(entity)>
			<cfif not len(address) or len(address) gt 255 or not isValid("email", address)>
				<cftransaction action="rollback"/>
				<cfset result.message = arguments.providerLabel & " didn't share an email address with this site, so it can't be used to sign in here. Please use the emailed link.">
				<cfreturn result>
			</cfif>
			<!--- An email nobody checked could be anyone's: it neither makes a member nor links to one. --->
			<cfif not arguments.emailVerified>
				<cftransaction action="rollback"/>
				<cfset result.message = arguments.providerLabel & " couldn't confirm that " & address & " is your email address, so it can't be used to sign in here yet. Please use the emailed link.">
				<cfreturn result>
			</cfif>
			<cfset found = ormExecuteQuery("FROM BlogMember WHERE BlogRef = :blogId AND Email = :email", { blogId = javacast("int", application.BlogDbObj.getBlogId()), email = address })>
			<cfif arrayLen(found)>
				<cfset entity = found[1]>
			<cfelse>
				<cfset entity = entityNew("BlogMember")>
				<cfset entity.setBlogRef(javacast("int", application.BlogDbObj.getBlogId()))>
				<cfset entity.setEmail(address)>
				<cfset entity.setName(left(arguments.name, 125))>
				<cfset entity.setPhone("")>
				<cfset entity.setTimeZone("")>
				<cfset entity.setStatus("active")>
				<cfset entity.setCreated(now())>
			</cfif>
			<cfset isNewLink = true>
		</cfif>
		<cfif valueOrEmpty(entity.getStatus()) eq "blocked">
			<cftransaction action="rollback"/>
			<cfset result.message = "This account can't be used. Please contact the site's owner.">
			<cfreturn result>
		</cfif>
		<cfif isNewLink>
			<!--- The service checked the email, as clicking the emailed link would. --->
			<cfset entity.setEmailVerified(true)>
		</cfif>
		<cfif not len(valueOrEmpty(entity.getName())) and len(arguments.name)>
			<cfset entity.setName(left(arguments.name, 125))>
		</cfif>
		<cfset entity.setLastSeen(now())>
		<cfset entitySave(entity)>
		<cfset ormFlush()>
		<cfset params.memberId = { value = entity.getMemberId(), cfsqltype = "cf_sql_integer" }>
		<cfset params.email = { value = left(address, 255), cfsqltype = "cf_sql_varchar" }>
		<cfset params.now = { value = now(), cfsqltype = "cf_sql_timestamp" }>
		<cfif isNewLink>
			<cfset queryExecute("INSERT INTO MemberIdentity (BlogRef, MemberRef, Provider, Subject, Email, Created, LastUsed) VALUES (:blogId, :memberId, :provider, :subject, :email, :now, :now)", params)>
		<cfelse>
			<cfset queryExecute("UPDATE MemberIdentity SET LastUsed = :now WHERE BlogRef = :blogId AND Provider = :provider AND Subject = :subject", params)>
		</cfif>
	</cftransaction>
	<!--- Their picture at the service becomes their picture here, once: only when the account is first linked and they have none.
	One they uploaded is never replaced, and one they removed doesn't come back at the next sign-in (owner 11-15). --->
	<cfif isNewLink and len(arguments.pictureUrl) and not len(getPicture(entity.getMemberId()))>
		<cfset copyAccountPicture(entity.getMemberId(), arguments.pictureUrl, arguments.providerLabel)>
	</cfif>
	<cfset startSession(entity)>
	<!--- Member details (2026-11-19): what the service said this time, so they're never older than the last sign-in. --->
	<cftry>
		<cfset local.signInDetails = duplicate(arguments.details)>
		<cfset local.signInDetails["email"] = valueOrEmpty(entity.getEmail())>
		<cfset local.signInDetails["emailConfirmed"] = entity.getEmailVerified() eq true ? "yes" : "no">
		<cfset local.signInDetails["signInMethod"] = arguments.providerLabel>
		<cfset saveDetails(entity.getMemberId(), arguments.providerLabel, local.signInDetails)>
		<!--- Group rules (step 4): in or out of each group by what they just said. --->
		<cfif structKeyExists(application, "memberGroups")><cfset application.memberGroups.applyRules(entity.getMemberId())></cfif>
		<!--- And the groups their bookings and event sign-ups give (step 7): someone who booked before they had an account gets them now. --->
		<cfif structKeyExists(application, "memberGroups")><cfset application.memberGroups.syncBookingGroups(valueOrEmpty(entity.getEmail()))></cfif>
		<cfcatch type="any"><cflog file="galaxieMembers" type="warning" text="Member details weren't saved: #cfcatch.message#"></cfcatch>
	</cftry>
	<!--- "You're signed in" on the page they come back to (2026-11-16, owner): memberStatus says it once. Not for a device that was
	kept signed in (readRememberCookie): only when they've just signed in. The emailed link's page says it itself (members.js). --->
	<cfset session.galaxieMemberWelcome = true>
	<cftry><cfset application.blog.getNotificationLog().addForMember(valueOrEmpty(entity.getName()), valueOrEmpty(entity.getEmail()), { "kind": "signedIn" })><cfcatch type="any"></cfcatch></cftry>
	<cfif arguments.remember>
		<cfset setRememberCookie(entity.getMemberId(), arguments.userAgent)>
	</cfif>
	<cfset logSignIn(entity.getMemberId(), arguments.providerLabel)>
	<cfset result.success = true>
	<cfreturn result>
</cffunction>

<!--- ********************************************************************************************************************
	Confirm by email (2026-11-15): Microsoft doesn't promise that an account's email belongs to the person, so the first time a
	Microsoft account signs in, the blog emails a normal one-time sign-in link to that address. The account waits in
	MemberIdentityWaiting, keyed by that link. Using the link (completeSignIn) proves the address and links the account; an
	unused link links nothing and is forgotten after a day.
********************************************************************************************************************* --->

<cffunction name="ensureWaitingTable" access="private" returntype="void" output="false" hint="Creates the MemberIdentityWaiting table if it isn't there yet, once per application start.">
	<cfset var updaterPath = "">
	<cfset var updater = "">
	<cfif structKeyExists(variables, "waitingTableReady")>
		<cfreturn>
	</cfif>
	<cfset updaterPath = len(application.baseProxyUrl) ? application.baseComponentPath & ".common.cfc.DatabaseUpdater" : "common.cfc.DatabaseUpdater">
	<cfset updater = createObject("component", updaterPath).init(application.rootDirectoryPath, application.blogIniPath)>
	<cfif not len(application.databaseType ?: "")>
		<cfset application.databaseType = getProfileString(application.blogIniPath, "default", "databaseType")>
	</cfif>
	<cfset updater.createTableIfMissing("MemberIdentityWaiting", {
		sqlServer: "CREATE TABLE MemberIdentityWaiting (MemberIdentityWaitingId INT IDENTITY(1,1) NOT NULL PRIMARY KEY, BlogRef INT NOT NULL, TokenHash NVARCHAR(64) NOT NULL, Provider NVARCHAR(30) NOT NULL, Subject NVARCHAR(255) NOT NULL, Email NVARCHAR(255) NOT NULL, Name NVARCHAR(125) NULL, Created DATETIME NOT NULL)",
		mySql: "CREATE TABLE MemberIdentityWaiting (MemberIdentityWaitingId INT NOT NULL AUTO_INCREMENT PRIMARY KEY, BlogRef INT NOT NULL, TokenHash VARCHAR(64) NOT NULL, Provider VARCHAR(30) NOT NULL, Subject VARCHAR(255) NOT NULL, Email VARCHAR(255) NOT NULL, Name VARCHAR(125) NULL, Created DATETIME NOT NULL) DEFAULT CHARSET=utf8mb4",
		postgre: "CREATE TABLE MemberIdentityWaiting (MemberIdentityWaitingId SERIAL PRIMARY KEY, BlogRef INT NOT NULL, TokenHash VARCHAR(64) NOT NULL, Provider VARCHAR(30) NOT NULL, Subject VARCHAR(255) NOT NULL, Email VARCHAR(255) NOT NULL, Name VARCHAR(125) NULL, Created TIMESTAMP NOT NULL)"
	})>
	<cfset variables.waitingTableReady = true>
</cffunction>

<cffunction name="requestAccountLink" access="private" returntype="struct" output="false" hint="Emails a one-time link to the address a service gave, to prove it before the account is linked. Returns { success: false, pending: true, message }: nobody is signed in yet.">
	<cfargument name="provider" type="string" required="true">
	<cfargument name="providerLabel" type="string" required="true">
	<cfargument name="subject" type="string" required="true">
	<cfargument name="email" type="string" required="true" hint="Lower case, already checked to look like an address.">
	<cfargument name="returnUrl" type="string" required="false" default="">
	<cfargument name="ipAddress" type="string" required="false" default="">
	<cfargument name="name" type="string" required="false" default="" hint="Their name at the service, for a new member.">
	<cfset var result = { success: false, pending: true, message: "To finish signing in with #arguments.providerLabel#, click the link we've just emailed to #arguments.email#. You only need to do this once. The link works once, for #variables.linkMinutes# minutes." }>
	<cfset var member = findMemberByEmail(arguments.email)>
	<cfset var token = "">
	<cfset var entity = "">
	<!--- A blocked member gets the same reply and no email, as with the emailed sign-in link. --->
	<cfif isStruct(member) and member.status eq "blocked">
		<cfreturn result>
	</cfif>
	<cfif not allowRequest(arguments.email, arguments.ipAddress)>
		<cfreturn { success: false, pending: false, message: "Too many sign-in emails were asked for. Please wait a few minutes and try again." }>
	</cfif>
	<cfset ensureWaitingTable()>
	<cfset token = newToken()>
	<cftransaction>
		<cfset removeOldLoginTokens()>
		<cfset queryExecute("DELETE FROM MemberIdentityWaiting WHERE BlogRef = :blogId AND Created < :cutoff",
			{ blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" }, cutoff = { value = dateAdd("d", -1, now()), cfsqltype = "cf_sql_timestamp" } })>
		<cfset entity = entityNew("MemberLoginToken")>
		<cfset entity.setBlogRef(javacast("int", application.BlogDbObj.getBlogId()))>
		<cfset entity.setTokenHash(hashToken(token))>
		<cfset entity.setEmail(arguments.email)>
		<cfset entity.setPurpose("signIn")>
		<cfset entity.setExpires(dateAdd("n", variables.linkMinutes, now()))>
		<cfset entity.setUsed(false)>
		<cfset entity.setRequestIp(left(arguments.ipAddress, 64))>
		<cfset entity.setCreated(now())>
		<cfset entitySave(entity)>
		<cfset queryExecute("INSERT INTO MemberIdentityWaiting (BlogRef, TokenHash, Provider, Subject, Email, Name, Created) VALUES (:blogId, :tokenHash, :provider, :subject, :email, :name, :now)",
			{ blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" }, tokenHash = { value = hashToken(token), cfsqltype = "cf_sql_varchar" },
			  provider = { value = lCase(arguments.provider), cfsqltype = "cf_sql_varchar" }, subject = { value = arguments.subject, cfsqltype = "cf_sql_varchar" },
			  email = { value = arguments.email, cfsqltype = "cf_sql_varchar" }, name = { value = left(arguments.name, 125), cfsqltype = "cf_sql_varchar" },
			  now = { value = now(), cfsqltype = "cf_sql_timestamp" } })>
	</cftransaction>
	<cftry>
		<cfset sendAccountLinkEmail(arguments.email, signInLink(token, arguments.returnUrl), arguments.providerLabel)>
		<cfcatch type="any">
			<cflog file="galaxieMembers" type="error" text="The #arguments.providerLabel# confirm email couldn't be sent: #cfcatch.message#">
			<cfreturn { success: false, pending: false, message: "The email couldn't be sent. Please try again later, or use the emailed link." }>
		</cfcatch>
	</cftry>
	<cfreturn result>
</cffunction>

<cffunction name="sendAccountLinkEmail" access="private" returntype="void" output="false">
	<cfargument name="to" type="string" required="true">
	<cfargument name="link" type="string" required="true">
	<cfargument name="providerLabel" type="string" required="true">
	<cfset var renderer = createObject("component", application.rendererComponentPath)>
	<cfset var utils = createObject("component", application.utilsComponentPath)>
	<cfset var blogTitle = application.BlogDbObj.getBlogTitle()>
	<cfset var emailBody = renderer.renderEmail(
		email = arguments.to,
		emailTitle = "Finish signing in to " & blogTitle,
		emailDesc = "Click the button to finish signing in with #arguments.providerLabel#. You only need to do this once. The link works once, for #variables.linkMinutes# minutes.",
		emailBody = "<p>If you didn't try to sign in with #encodeForHtml(arguments.providerLabel)#, you can ignore this email; nothing changes until the link is used.</p>",
		callToActionText = "Finish signing in",
		callToActionLink = arguments.link
	)>
	<cfset utils.mail(to = arguments.to, subject = "Finish signing in to " & blogTitle, body = emailBody, cc = "")>
</cffunction>

<cffunction name="linkWaitingAccount" access="private" returntype="void" output="false" hint="After an emailed link is used: links the account that was waiting for it, if any. Never stops the sign-in.">
	<cfargument name="tokenHash" type="string" required="true">
	<cfargument name="memberId" type="numeric" required="true">
	<cfargument name="email" type="string" required="true" hint="The address the link was sent to.">
	<cfset var waiting = "">
	<cfset var params = {}>
	<cftry>
		<cfset ensureWaitingTable()>
		<cfset ensureIdentityTable()>
		<cfset params = { blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" }, tokenHash = { value = arguments.tokenHash, cfsqltype = "cf_sql_varchar" } }>
		<cfset waiting = queryExecute("SELECT Provider, Subject, Email, Name FROM MemberIdentityWaiting WHERE BlogRef = :blogId AND TokenHash = :tokenHash", params)>
		<cfif not waiting.recordCount>
			<cfreturn>
		</cfif>
		<cfset queryExecute("DELETE FROM MemberIdentityWaiting WHERE BlogRef = :blogId AND TokenHash = :tokenHash", params)>
		<cfif lCase(waiting.Email) neq lCase(arguments.email)>
			<cfreturn>
		</cfif>
		<cfset params.provider = { value = waiting.Provider, cfsqltype = "cf_sql_varchar" }>
		<cfset params.subject = { value = waiting.Subject, cfsqltype = "cf_sql_varchar" }>
		<cfset params.memberId = { value = arguments.memberId, cfsqltype = "cf_sql_integer" }>
		<cfset params.email = { value = waiting.Email, cfsqltype = "cf_sql_varchar" }>
		<cfset params.now = { value = now(), cfsqltype = "cf_sql_timestamp" }>
		<!--- Already linked (eg. the link was asked for twice): the first one stands. --->
		<cfif not queryExecute("SELECT MemberIdentityId FROM MemberIdentity WHERE BlogRef = :blogId AND Provider = :provider AND Subject = :subject", params).recordCount>
			<cfset queryExecute("INSERT INTO MemberIdentity (BlogRef, MemberRef, Provider, Subject, Email, Created, LastUsed) VALUES (:blogId, :memberId, :provider, :subject, :email, :now, :now)", params)>
		</cfif>
		<!--- A new member gets their name from the service, as a sign-in that didn't need the email does. --->
		<cfif len(trim(waiting.Name ?: ""))>
			<cfset local.member = entityLoadByPK("BlogMember", javacast("int", arguments.memberId))>
			<cfif not isNull(local.member) and not len(valueOrEmpty(local.member.getName()))>
				<cfset local.member.setName(left(trim(waiting.Name), 125))>
				<cfset entitySave(local.member)>
				<cfset ormFlush()>
			</cfif>
		</cfif>
		<cfcatch type="any"><cflog file="galaxieMembers" type="warning" text="A waiting account couldn't be linked: #cfcatch.message#"></cfcatch>
	</cftry>
</cffunction>

<cffunction name="copyAccountPicture" access="private" returntype="void" output="false" hint="Copies a member's picture from Google or GitHub into /images/photo/member/, as if they had uploaded it, so pages never load it from them. Only their picture servers, 2 MB at most, and it has to be a picture. A failure is logged and never stops the sign-in.">
	<cfargument name="memberId" type="numeric" required="true">
	<cfargument name="pictureUrl" type="string" required="true">
	<cfargument name="providerLabel" type="string" required="true">
	<cfset var source = trim(arguments.pictureUrl)>
	<cfset var answer = {}>
	<cfset var mime = "">
	<cfset var extension = "">
	<cfset var types = { "image/jpeg": "jpg", "image/png": "png", "image/webp": "webp", "image/gif": "gif" }>
	<cfset var folder = expandPath(application.baseUrl & "/images/photo/member/")>
	<cfset var tempFile = "">
	<cfset var fileName = "">
	<cfset var onWindows = findNoCase("windows", server.os.name) gt 0>
	<!--- Only Google's and GitHub's own picture servers: the address comes from the service, but the blog never fetches anywhere else. --->
	<cfif not reFindNoCase("^https://([a-z0-9-]+\.googleusercontent\.com|avatars\.githubusercontent\.com)/[^\s""'<>]{1,1000}$", source)>
		<cfreturn>
	</cfif>
	<!--- Ask for the same picture at 256 pixels: Google sends a small one (=s96-c), GitHub takes s=256. --->
	<cfif findNoCase("githubusercontent", source)>
		<cfset source = reReplace(source, "([?&])s=[0-9]+", "\1", "all")>
		<cfset source = reReplace(source, "[?&]$", "")>
		<cfset source = source & (find("?", source) ? "&" : "?") & "s=256">
	<cfelse>
		<cfset source = reReplace(source, "=s[0-9]+-c$", "=s256-c")>
	</cfif>
	<cftry>
		<cfhttp url="#source#" method="get" getAsBinary="yes" timeout="5" redirect="false" result="answer"></cfhttp>
		<cfset mime = lCase(trim(listFirst(answer.mimeType ?: "", ";")))>
		<cfset extension = structKeyExists(types, mime) ? types[mime] : "">
		<cfif left(answer.statusCode ?: "", 3) neq "200" or not len(extension) or not isBinary(answer.fileContent) or len(answer.fileContent) gt 2 * 1024 * 1024>
			<cflog file="galaxieMembers" type="warning" text="#arguments.providerLabel# picture not copied: #answer.statusCode ?: ''# #mime#">
			<cfreturn>
		</cfif>
		<cfset tempFile = getTempDirectory() & "member-picture-" & createUUID() & "." & extension>
		<cfset fileWrite(tempFile, answer.fileContent)>
		<cfif extension neq "webp" and not isImageFile(tempFile)>
			<cfset fileDelete(tempFile)>
			<cflog file="galaxieMembers" type="warning" text="#arguments.providerLabel# picture not copied: not a picture">
			<cfreturn>
		</cfif>
		<!--- The same folder, name and file permissions as a picture the member uploads in My account (ProxyController.cfc memberUploadPicture). --->
		<cfif not directoryExists(folder)>
			<cfset directoryCreate(folder)>
			<cfif not onWindows><cfset fileSetAccessMode(folder, "755")></cfif>
		</cfif>
		<cfset fileName = "member-" & lCase(left(hash(createUUID() & rand("SHA1PRNG"), "SHA-256"), 16)) & "." & extension>
		<cffile action="move" source="#tempFile#" destination="#folder##fileName#">
		<cfif not onWindows><cfset fileSetAccessMode(folder & fileName, "644")></cfif>
		<cfset setPicture(arguments.memberId, application.baseUrl & "/images/photo/member/" & fileName)>
		<cfcatch type="any">
			<cfif len(tempFile) and fileExists(tempFile)><cftry><cfset fileDelete(tempFile)><cfcatch type="any"></cfcatch></cftry></cfif>
			<cflog file="galaxieMembers" type="warning" text="#arguments.providerLabel# picture not copied: #cfcatch.message#">
		</cfcatch>
	</cftry>
</cffunction>

<!--- ********************************************************************************************************************
	The signed-in member
********************************************************************************************************************* --->

<cffunction name="getCurrentMember" access="public" returntype="struct" output="false"
		hint="The signed-in member { memberId, email, name, phone, timeZone } or an empty struct. Signs the visitor back in from a 'Keep me signed in' cookie when their session has ended.">
	<cfset var member = "">
	<cfif not isEnabled()>
		<cfreturn {}>
	</cfif>
	<cfif not (structKeyExists(session, "galaxieMember") and isStruct(session.galaxieMember) and structKeyExists(session.galaxieMember, "memberId"))>
		<cfset restoreFromCookie()>
	</cfif>
	<cfif not (structKeyExists(session, "galaxieMember") and isStruct(session.galaxieMember) and structKeyExists(session.galaxieMember, "memberId"))>
		<cfreturn {}>
	</cfif>
	<!--- Read the member each time, so a blocked or deleted account stops working at once. --->
	<cfset member = getMember(session.galaxieMember.memberId)>
	<cfif structIsEmpty(member) or member.status neq "active">
		<cfset endSession()>
		<cfreturn {}>
	</cfif>
	<cfreturn member>
</cffunction>

<!--- ********************************************************************************************************************
	Member details (2026-11-19, owner, members-only step 2): one list per member that every sign-in fills in, each detail with where
	it came from and when. Group rules (step 4) and personal pages (step 6) read from it. Only the details named in detailLabels() are
	kept; sign-in tokens never are. "Download my data" includes them and deleting the account removes them.
********************************************************************************************************************* --->
<cffunction name="detailLabels" access="public" returntype="struct" output="false" hint="The details Galaxie keeps, in order, with their names for people.">
	<cfreturn [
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
	]>
</cffunction>

<cffunction name="ensureDetailTable" access="private" returntype="void" output="false" hint="Creates the MemberDetail table the first time it's needed.">
	<cfset var updater = "">
	<cfif structKeyExists(variables, "detailTableReady")>
		<cfreturn>
	</cfif>
	<cfset updater = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".common.cfc.DatabaseUpdater" : "common.cfc.DatabaseUpdater").init(application.rootDirectoryPath, application.blogIniPath)>
	<cfif not len(application.databaseType ?: "")>
		<cfset application.databaseType = getProfileString(application.blogIniPath, "default", "databaseType")>
	</cfif>
	<cfset updater.createTableIfMissing("MemberDetail", {
		sqlServer: "CREATE TABLE MemberDetail (MemberDetailId INT IDENTITY(1,1) NOT NULL PRIMARY KEY, BlogRef INT NOT NULL, MemberRef INT NOT NULL, DetailName NVARCHAR(64) NOT NULL, DetailValue NVARCHAR(2000) NULL, Source NVARCHAR(60) NULL, Updated DATETIME NULL)",
		mySql: "CREATE TABLE MemberDetail (MemberDetailId INT NOT NULL AUTO_INCREMENT PRIMARY KEY, BlogRef INT NOT NULL, MemberRef INT NOT NULL, DetailName VARCHAR(64) NOT NULL, DetailValue VARCHAR(2000) NULL, Source VARCHAR(60) NULL, Updated DATETIME NULL, INDEX (MemberRef)) DEFAULT CHARSET=utf8mb4",
		postgre: "CREATE TABLE MemberDetail (MemberDetailId SERIAL PRIMARY KEY, BlogRef INT NOT NULL, MemberRef INT NOT NULL, DetailName VARCHAR(64) NOT NULL, DetailValue VARCHAR(2000) NULL, Source VARCHAR(60) NULL, Updated TIMESTAMP NULL)"
	})>
	<cfset variables.detailTableReady = true>
</cffunction>

<cffunction name="saveDetails" access="public" returntype="void" output="false"
		hint="Keeps what a sign-in said about a member: each known, non-empty detail replaces the one before, with its source and the time. A detail the service didn't send this time stays as it was.">
	<cfargument name="memberId" type="numeric" required="true">
	<cfargument name="source" type="string" required="true" hint="Where it came from, eg. Google, Microsoft, Emailed link.">
	<cfargument name="details" type="struct" required="true">
	<cfset var labels = detailLabels()>
	<cfset var name = "">
	<cfset var value = "">
	<cfset var params = "">
	<cfset ensureDetailTable()>
	<cfloop collection="#labels#" item="name">
		<cfif structKeyExists(arguments.details, name) and isSimpleValue(arguments.details[name])>
			<cfset value = trim(reReplace(toString(arguments.details[name]), "[[:cntrl:]]", " ", "all"))>
			<cfif len(value)>
				<cfset params = {
					blogId: { value: application.BlogDbObj.getBlogId(), cfsqltype: "cf_sql_integer" },
					memberId: { value: arguments.memberId, cfsqltype: "cf_sql_integer" },
					name: { value: name, cfsqltype: "cf_sql_varchar" },
					value: { value: left(value, 2000), cfsqltype: "cf_sql_varchar" },
					source: { value: left(arguments.source, 60), cfsqltype: "cf_sql_varchar" },
					now: { value: now(), cfsqltype: "cf_sql_timestamp" }
				}>
				<cftransaction>
					<cfset queryExecute("DELETE FROM MemberDetail WHERE BlogRef = :blogId AND MemberRef = :memberId AND DetailName = :name", params)>
					<cfset queryExecute("INSERT INTO MemberDetail (BlogRef, MemberRef, DetailName, DetailValue, Source, Updated) VALUES (:blogId, :memberId, :name, :value, :source, :now)", params)>
				</cftransaction>
			</cfif>
		</cfif>
	</cfloop>
</cffunction>

<cffunction name="getDetails" access="public" returntype="array" output="false"
		hint="A member's details in the order of detailLabels(): [{ name, label, value, source, updated }]. Empty when there are none yet.">
	<cfargument name="memberId" type="numeric" required="true">
	<cfset var labels = detailLabels()>
	<cfset var rows = "">
	<cfset var byName = {}>
	<cfset var name = "">
	<cfset var details = []>
	<cfset ensureDetailTable()>
	<cfset rows = queryExecute("SELECT DetailName, DetailValue, Source, Updated FROM MemberDetail WHERE BlogRef = :blogId AND MemberRef = :memberId",
		{ blogId: { value: application.BlogDbObj.getBlogId(), cfsqltype: "cf_sql_integer" }, memberId: { value: arguments.memberId, cfsqltype: "cf_sql_integer" } })>
	<cfloop query="rows">
		<cfset byName[rows.DetailName] = { value: rows.DetailValue ?: "", source: rows.Source ?: "", updated: rows.Updated }>
	</cfloop>
	<cfloop collection="#labels#" item="name">
		<cfif structKeyExists(byName, name)>
			<cfset arrayAppend(details, { name: name, label: labels[name], value: byName[name].value, source: byName[name].source, updated: byName[name].updated })>
		</cfif>
	</cfloop>
	<cfreturn details>
</cffunction>

<!--- ********************************************************************************************************************
	Passkeys (2026-11-19, owner, members-only step 9): fingerprint, face or phone unlock instead of the emailed link. The checks are
	in Passkeys.cfc; this signs the member in the same way the other ways do. The emailed link always still works.
********************************************************************************************************************* --->
<cffunction name="passkeys" access="public" returntype="any" output="false">
	<cfif not structKeyExists(variables, "passkeyService")>
		<cfset variables.passkeyService = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".common.cfc.Passkeys" : "common.cfc.Passkeys").init()>
	</cfif>
	<cfreturn variables.passkeyService>
</cffunction>

<cffunction name="signInWithPasskey" access="public" returntype="struct" output="false" hint="Signs a member in with a passkey. data: what members.js sends (Passkeys.cfc verifySignIn). { success, message }">
	<cfargument name="data" type="struct" required="true">
	<cfargument name="remember" type="boolean" required="false" default="false">
	<cfargument name="userAgent" type="string" required="false" default="">
	<cfset var result = { success: false, message: "" }>
	<cfset var checked = "">
	<cfset var entity = "">
	<cfif not isEnabled()>
		<cfset result.message = "Member accounts aren't turned on.">
		<cfreturn result>
	</cfif>
	<cfset checked = passkeys().verifySignIn("member", arguments.data)>
	<cfif not checked.success>
		<cfset result.message = checked.message>
		<cfreturn result>
	</cfif>
	<cftransaction>
		<cfset entity = ormExecuteQuery("FROM BlogMember WHERE MemberId = :id AND BlogRef = :blogId", { id = javacast("int", checked.ownerId), blogId = javacast("int", application.BlogDbObj.getBlogId()) }, true)>
		<cfif isNull(entity) or valueOrEmpty(entity.getStatus()) eq "blocked">
			<cftransaction action="rollback"/>
			<cfset result.message = "This account can't be used. Please contact the site's owner.">
			<cfreturn result>
		</cfif>
		<cfset entity.setLastSeen(now())>
		<cfset entitySave(entity)>
	</cftransaction>
	<cfset startSession(entity)>
	<cfif arguments.remember><cfset setRememberCookie(entity.getMemberId(), arguments.userAgent)></cfif>
	<cfset logSignIn(entity.getMemberId(), "Passkey")>
	<cftry>
		<cfset saveDetails(entity.getMemberId(), "Passkey", { "signInMethod": "Passkey" })>
		<cfif structKeyExists(application, "memberGroups")>
			<cfset application.memberGroups.applyRules(entity.getMemberId())>
			<cfset application.memberGroups.syncBookingGroups(valueOrEmpty(entity.getEmail()))>
		</cfif>
		<cfcatch type="any"></cfcatch>
	</cftry>
	<cfset session.galaxieMemberWelcome = true>
	<cftry><cfset application.blog.getNotificationLog().addForMember(valueOrEmpty(entity.getName()), valueOrEmpty(entity.getEmail()), { "kind": "signedIn" })><cfcatch type="any"></cfcatch></cftry>
	<cfset result.success = true>
	<cfreturn result>
</cffunction>

<cffunction name="getActiveMemberEmails" access="public" returntype="struct" output="false"
		hint="The email addresses of this blog's active members, lowercase, as the keys of a struct (2026-11-19): who may get a members-only post by email. Blocked members are left out.">
	<cfset var rows = ormExecuteQuery("SELECT Email FROM BlogMember WHERE BlogRef = :blogId AND Status = 'active'", { blogId = javacast("int", application.BlogDbObj.getBlogId()) })>
	<cfset var emails = {}>
	<cfset var thisEmail = "">
	<cfloop array="#rows#" index="thisEmail">
		<cfif len(trim(thisEmail ?: ""))><cfset emails[lCase(trim(thisEmail))] = true></cfif>
	</cfloop>
	<cfreturn emails>
</cffunction>

<cffunction name="canReadPostId" access="public" returntype="boolean" output="false"
		hint="canReadPost for a post by its id (2026-11-19): reads its ReadAccess. A post that isn't there counts as readable, so callers keep their own not-found handling.">
	<cfargument name="postId" type="any" required="true">
	<cfset var rows = "">
	<cfif not isNumeric(arguments.postId)><cfreturn true></cfif>
	<cfset rows = ormExecuteQuery("SELECT coalesce(ReadAccess, '') FROM Post WHERE PostId = :postId", { postId = javacast("int", arguments.postId) })>
	<!--- 2026-12-07: a post whose ReadAccess is empty in the database (NULL) came back as a null element, and on Adobe ColdFusion
	isNull(rows[1]) throws "Element 1 is undefined" instead of answering, so every comment on such a post failed before it was saved
	(Lucee answers true, which is why Docker and galaxieblog.org never showed it). coalesce keeps the null out; arrayIsDefined is the
	check that works on both engines. --->
	<cfif not arrayLen(rows) or not arrayIsDefined(rows, 1)><cfreturn true></cfif>
	<cfreturn canReadPost(rows[1])>
</cffunction>

<cffunction name="canReadPost" access="public" returntype="boolean" output="false"
		hint="Whether this visitor can read a post with this ReadAccess (2026-11-19, owner, members-only step 1): empty = everyone; 'members' = a signed-in member. Signed-in admin users can read everything. Anything this doesn't know is closed, so a value from a newer version never opens a post.">
	<cfargument name="readAccess" type="string" required="true">
	<cfset var access = trim(arguments.readAccess)>
	<cfif not len(access)>
		<cfreturn true>
	</cfif>
	<cfif structKeyExists(session, "loggedIn") and isBoolean(session.loggedIn) and session.loggedIn>
		<cfreturn true>
	</cfif>
	<cfif access eq "members">
		<cfreturn not structIsEmpty(getCurrentMember())>
	</cfif>
	<!--- Members in a group (2026-11-19, step 3): groups:,1,4, - a signed-in member who is in any of them now. --->
	<cfif left(access, 7) eq "groups:" and structKeyExists(application, "memberGroups")>
		<cfset local.member = getCurrentMember()>
		<cfif structIsEmpty(local.member)><cfreturn false></cfif>
		<cfset local.postGroups = application.memberGroups.groupIdsFromAccess(access)>
		<cfloop list="#application.memberGroups.getCurrentGroupIds(local.member.memberId)#" index="local.thisGroup">
			<cfif listFind(local.postGroups, local.thisGroup)><cfreturn true></cfif>
		</cfloop>
	</cfif>
	<cfreturn false>
</cffunction>

<cffunction name="normalizeReadAccess" access="public" returntype="string" output="false"
		hint="The ReadAccess to save for what Edit Post sent (2026-11-19): empty (everyone), members, or groups:,1,4, with only real groups. Anything else, or groups with none left, is saved as members, so a mistake never opens a post.">
	<cfargument name="value" type="string" required="true">
	<cfset var v = trim(arguments.value)>
	<cfif not len(v)><cfreturn ""></cfif>
	<cfif left(v, 7) eq "groups:" and structKeyExists(application, "memberGroups")>
		<cfset local.access = application.memberGroups.accessForGroups(application.memberGroups.groupIdsFromAccess(v))>
		<cfreturn len(local.access) ? local.access : "members">
	</cfif>
	<cfreturn "members">
</cffunction>

<cffunction name="publicAccess" access="public" returntype="struct" output="false" hint="The access of someone who isn't signed in (feeds, subscriber emails): no members-only blocks.">
	<cfreturn { all: false, members: false, groupIds: "" }>
</cffunction>

<cffunction name="canSeeShowTo" access="public" returntype="boolean" output="false"
		hint="Whether a 'Show only to' block (2026-11-19, members-only step 6) is for this visitor. show: members, guests (not signed in) or groups:,1,4,. access: searchAccess() or publicAccess(). Admin users see every block, so they can check them; anything unknown is hidden.">
	<cfargument name="show" type="string" required="true">
	<cfargument name="access" type="struct" required="true">
	<cfset var s = trim(arguments.show)>
	<cfif arguments.access.all><cfreturn true></cfif>
	<cfif s eq "members"><cfreturn arguments.access.members></cfif>
	<cfif s eq "guests"><cfreturn not arguments.access.members></cfif>
	<cfif left(s, 7) eq "groups:" and arguments.access.members and structKeyExists(application, "memberGroups")>
		<cfloop list="#application.memberGroups.groupIdsFromAccess(s)#" index="local.g">
			<cfif listFind(arguments.access.groupIds, local.g)><cfreturn true></cfif>
		</cfloop>
	</cfif>
	<cfreturn false>
</cffunction>

<cffunction name="searchAccess" access="public" returntype="struct" output="false"
		hint="Which members-only posts this visitor may find by the words of their text (2026-11-19): { all (admin), members (signed in), groupIds }. getPostFromWhere.cfm builds its search condition from it.">
	<cfset var access = { all: false, members: false, groupIds: "" }>
	<cfif structKeyExists(session, "loggedIn") and isBoolean(session.loggedIn) and session.loggedIn>
		<cfset access.all = true>
		<cfreturn access>
	</cfif>
	<cfset local.member = getCurrentMember()>
	<cfif not structIsEmpty(local.member)>
		<cfset access.members = true>
		<cfif structKeyExists(application, "memberGroups")>
			<cfset access.groupIds = application.memberGroups.getCurrentGroupIds(local.member.memberId)>
		</cfif>
	</cfif>
	<cfreturn access>
</cffunction>

<cffunction name="getMember" access="public" returntype="struct" output="false" hint="{ memberId, email, name, phone, timeZone, status, created, lastSeen } or an empty struct.">
	<cfargument name="memberId" type="numeric" required="true">
	<cfset var found = ormExecuteQuery("FROM BlogMember WHERE BlogRef = :blogId AND MemberId = :id", { blogId = javacast("int", application.BlogDbObj.getBlogId()), id = javacast("int", arguments.memberId) })>
	<cfif not arrayLen(found)>
		<cfreturn {}>
	</cfif>
	<cfreturn memberStruct(found[1])>
</cffunction>

<cffunction name="getCsrfToken" access="public" returntype="string" output="false" hint="The token a member's own changes must carry (one per session).">
	<cfif not structKeyExists(session, "galaxieMemberCsrf") or not len(session.galaxieMemberCsrf)>
		<cfset session.galaxieMemberCsrf = newToken()>
	</cfif>
	<cfreturn session.galaxieMemberCsrf>
</cffunction>

<cffunction name="checkCsrfToken" access="public" returntype="boolean" output="false">
	<cfargument name="token" type="string" required="true">
	<cfreturn structKeyExists(session, "galaxieMemberCsrf") and len(session.galaxieMemberCsrf) and compare(arguments.token, session.galaxieMemberCsrf) eq 0>
</cffunction>

<cffunction name="saveProfile" access="public" returntype="struct" output="false" hint="The signed-in member's own name, phone and time zone. Returns { success, errors[], member }.">
	<cfargument name="name" type="string" required="true">
	<cfargument name="phone" type="string" required="true">
	<cfargument name="timeZone" type="string" required="true">
	<cfset var result = { success: false, errors: [], member: {} }>
	<cfset var member = getCurrentMember()>
	<cfset var entity = "">
	<cfset var zone = trim(arguments.timeZone)>
	<cfif structIsEmpty(member)>
		<cfset arrayAppend(result.errors, "Please sign in again.")>
		<cfreturn result>
	</cfif>
	<cfif len(trim(arguments.name)) gt 125><cfset arrayAppend(result.errors, "The name is too long.")></cfif>
	<cfif len(trim(arguments.phone)) gt 50 or (len(trim(arguments.phone)) and not reFind("^[0-9+()\-. ]+$", trim(arguments.phone)))>
		<cfset arrayAppend(result.errors, "Please enter a phone number with digits, spaces and + ( ) - . only.")>
	</cfif>
	<cfif len(zone) and not isValidTimeZone(zone)><cfset arrayAppend(result.errors, "Please choose a time zone from the list.")></cfif>
	<cfif arrayLen(result.errors)>
		<cfreturn result>
	</cfif>
	<cftransaction>
		<cfset entity = entityLoadByPK("BlogMember", javacast("int", member.memberId))>
		<cfset entity.setName(trim(arguments.name))>
		<cfset entity.setPhone(trim(arguments.phone))>
		<cfset entity.setTimeZone(zone)>
		<cfset entitySave(entity)>
	</cftransaction>
	<cfset result.success = true>
	<cfset result.member = getMember(member.memberId)>
	<cfreturn result>
</cffunction>

<cffunction name="signOut" access="public" returntype="void" output="false" hint="Signs out this browser, or every browser the member is signed in on.">
	<cfargument name="everywhere" type="boolean" required="false" default="false">
	<cfset var member = getCurrentMember()>
	<cfset var cookieToken = readRememberCookie()>
	<cftransaction>
		<cfif arguments.everywhere and not structIsEmpty(member)>
			<cfset ormExecuteQuery("DELETE FROM MemberRememberToken WHERE BlogRef = :blogId AND MemberRef = :memberId", { blogId = javacast("int", application.BlogDbObj.getBlogId()), memberId = javacast("int", member.memberId) })>
		<cfelseif len(cookieToken)>
			<cfset ormExecuteQuery("DELETE FROM MemberRememberToken WHERE BlogRef = :blogId AND TokenHash = :tokenHash", { blogId = javacast("int", application.BlogDbObj.getBlogId()), tokenHash = hashToken(cookieToken) })>
		</cfif>
	</cftransaction>
	<cfset clearRememberCookie()>
	<cfset endSession()>
</cffunction>

<!--- ********************************************************************************************************************
	My account (2026-10-15): the member's bookings, form sign-ups and email subscriptions, found by their email address (the
	address they proved is theirs by signing in), so things done before the account existed show up too.
********************************************************************************************************************* --->

<cffunction name="getAccountBookings" access="public" returntype="array" output="false"
		hint="The member's bookings, newest first: [{ typeName, when, upcoming, status, statusText, location, paid, stillToPay, refunded, manageToken (when it can still be changed), payToken (when the rest can be paid online) }].">
	<cfargument name="member" type="struct" required="true">
	<cfset var rows = queryExecute("SELECT BookingId FROM Booking WHERE BlogRef = :blogId AND LOWER(Email) = :email AND Status NOT IN ('held', 'expired') ORDER BY StartUtc DESC",
		{ blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" }, email = { value = lCase(arguments.member.email), cfsqltype = "cf_sql_varchar" } })>
	<cfset var list = []>
	<cfset var b = {}>
	<cfset var zone = "">
	<cfset var statusText = { "pending": "Waiting for approval", "confirmed": "Confirmed", "cancelled": "Cancelled", "completed": "Completed", "noShow": "Missed" }>
	<cfset var nowInstant = createObject("java", "java.time.Instant").now()>
	<cfset var upcoming = false>
	<cfloop query="rows">
		<cfset b = application.bookings.getBooking(bookingId = rows.BookingId)>
		<cfif structIsEmpty(b)><cfcontinue></cfif>
		<!--- Their own time zone first, then the one they booked in, then the blog's. --->
		<cfset zone = len(arguments.member.timeZone) ? arguments.member.timeZone : (len(b.visitorTimeZone) ? b.visitorTimeZone : b.timeZone)>
		<cftry>
			<cfset upcoming = createObject("java", "java.time.Instant").parse(b.startUtc).isAfter(nowInstant)>
			<cfcatch type="any"><cfset upcoming = false></cfcatch>
		</cftry>
		<cfset arrayAppend(list, {
			"bookingId": b.bookingId,
			"typeName": structIsEmpty(b.bookingType) ? "Booking" : b.bookingType.name,
			"when": application.bookings.formatInZone(b.startUtc, zone),
			"upcoming": upcoming,
			"status": b.status,
			"statusText": structKeyExists(statusText, b.status) ? statusText[b.status] : b.status,
			"location": structIsEmpty(b.location) ? "" : b.location.label,
			"paid": b.amountPaid gt 0 ? application.payments.formatMoney(b.amountPaid, b.currency) : "",
			"refunded": b.amountRefunded gt 0 ? application.payments.formatMoney(b.amountRefunded, b.currency) : "",
			"stillToPay": b.balanceDue gt 0 and listFind("confirmed,pending", b.status) ? application.payments.formatMoney(b.balanceDue, b.currency) : "",
			"manageToken": upcoming and application.bookings.canChange(b) ? b.manageToken : "",
			"payToken": upcoming and application.bookings.canPayBalanceOnline(b) ? b.manageToken : ""
		})>
	</cfloop>
	<cfreturn list>
</cffunction>

<cffunction name="getAccountSignups" access="public" returntype="array" output="false"
		hint="The member's form sign-ups, newest first (not the questions answered when booking, which belong to the booking): [{ formTitle, postTitle, postUrl, date, event }]. For an event RSVP, event is { when, people, status, canCancel, token } - the token is their own cancel link's, so My account can cancel through cancelManagedRsvp.">
	<cfargument name="member" type="struct" required="true">
	<cfset var rows = queryExecute("
		SELECT s.WebFormSubmissionId, s.Created, s.PostRef, s.EventRef, w.Title AS FormTitle, p.Title AS PostTitle
		FROM WebFormSubmission s
			INNER JOIN WebForm w ON w.WebFormId = s.WebFormRef
			LEFT JOIN Post p ON p.PostId = s.PostRef
		WHERE w.BlogRef = :blogId AND LOWER(s.Email) = :email
			AND s.WebFormSubmissionId NOT IN (SELECT b.WebFormSubmissionRef FROM Booking b WHERE b.WebFormSubmissionRef > 0)
			AND (s.Status IS NULL OR s.Status NOT IN ('held', 'expired'))
		ORDER BY s.Created DESC",
		{ blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" }, email = { value = lCase(arguments.member.email), cfsqltype = "cf_sql_varchar" } })>
	<cfset var list = []>
	<cfset var rsvp = {}>
	<cfset var eventInfo = {}>
	<cfloop query="rows">
		<cfset eventInfo = {}>
		<cfif val(rows.EventRef) gt 0 and structKeyExists(application, "events")>
			<cfset rsvp = application.events.getRsvp(submissionId = rows.WebFormSubmissionId)>
			<cfif not structIsEmpty(rsvp) and not structIsEmpty(rsvp.ev)>
				<cfset eventInfo = { "when": application.events.whenText(rsvp.ev), "people": rsvp.partySize, "how": structIsEmpty(rsvp.location) ? "" : rsvp.location.label, "status": rsvp.status, "canCancel": rsvp.canCancel, "token": rsvp.canCancel ? rsvp.manageToken : "", "paid": rsvp.amountPaid gt 0 ? application.payments.formatMoney(rsvp.amountPaid) : "" }>
			</cfif>
		</cfif>
		<cfset arrayAppend(list, {
			"event": eventInfo,
			"formTitle": rows.FormTitle,
			"postTitle": isNull(rows.PostTitle) ? "" : rows.PostTitle,
			"postUrl": val(rows.PostRef) gt 0 and len(rows.PostTitle) ? application.blog.getPostUrlByPostId(rows.PostRef) : "",
			"date": isDate(rows.Created) ? dateFormat(rows.Created, "mmmm d, yyyy") : ""
		})>
	</cfloop>
	<cfreturn list>
</cffunction>

<cffunction name="getAccountSubscriptions" access="public" returntype="struct" output="false"
		hint="{ newPosts: on|off|unconfirmed, posts: [{ postId, title, url }] } - new-post emails, and the posts whose new comments they're emailed about (from following a post, or ticking 'notify me' on their own comment).">
	<cfargument name="member" type="struct" required="true">
	<cfset var params = { blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" }, email = { value = lCase(arguments.member.email), cfsqltype = "cf_sql_varchar" } }>
	<cfset var all = queryExecute("SELECT SubscriberVerified, Active FROM Subscriber WHERE BlogRef = :blogId AND LOWER(SubscriberEmail) = :email AND SubscribeAll = 1", params)>
	<cfset var followed = queryExecute("
		SELECT DISTINCT p.PostId, p.Title
		FROM PostSubscriber ps
			INNER JOIN Subscriber s ON s.SubscriberId = ps.SubscriberRef
			INNER JOIN Post p ON p.PostId = ps.PostRef
		WHERE s.BlogRef = :blogId AND LOWER(s.SubscriberEmail) = :email AND (s.Active = 1 OR s.Active IS NULL)
		UNION
		SELECT DISTINCT p.PostId, p.Title
		FROM Comment c
			INNER JOIN Commenter m ON m.CommenterId = c.CommenterRef
			INNER JOIN Post p ON p.PostId = c.PostRef
		WHERE c.BlogRef = :blogId AND LOWER(m.Email) = :email AND c.Subscribe = 1", params)>
	<cfset var result = { "newPosts": "off", "posts": [] }>
	<cfloop query="all">
		<cfif isTrue(all.Active, true)>
			<cfset result[ "newPosts" ] = isTrue(all.SubscriberVerified, false) ? "on" : "unconfirmed">
		</cfif>
	</cfloop>
	<cfloop query="followed">
		<cfset arrayAppend(result.posts, { "postId": followed.PostId, "title": followed.Title, "url": application.blog.getPostUrlByPostId(followed.PostId) })>
	</cfloop>
	<cfreturn result>
</cffunction>

<cffunction name="setNewPostEmails" access="public" returntype="boolean" output="false"
		hint="Turns new-post emails on or off for the signed-in member. On needs no confirmation email: signing in already proved the address is theirs.">
	<cfargument name="on" type="boolean" required="true">
	<cfset var member = getCurrentMember()>
	<cfset var params = {}>
	<cfset var rows = "">
	<cfset var entity = "">
	<cfif structIsEmpty(member)>
		<cfreturn false>
	</cfif>
	<cfset params = { blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" }, email = { value = lCase(member.email), cfsqltype = "cf_sql_varchar" } }>
	<cftransaction>
		<cfset rows = queryExecute("SELECT SubscriberId FROM Subscriber WHERE BlogRef = :blogId AND LOWER(SubscriberEmail) = :email ORDER BY SubscribeAll DESC, SubscriberId", params)>
		<cfif arguments.on>
			<cfif rows.recordCount>
				<cfset queryExecute("UPDATE Subscriber SET SubscribeAll = 1, SubscriberVerified = 1, Active = 1 WHERE SubscriberId = :id", { id = { value = rows.SubscriberId[1], cfsqltype = "cf_sql_integer" } })>
			<cfelse>
				<cfset entity = entityNew("Subscriber")>
				<cfset entity.setBlogRef(application.BlogDbObj)>
				<cfset entity.setSubscriberEmail(lCase(member.email))>
				<cfset entity.setSubscriberToken(createUUID())>
				<cfset entity.setSubscriberVerified(true)>
				<cfset entity.setSubscribeAll(true)>
				<cfset entity.setActive(true)>
				<cfset entity.setDate(application.blog.blogNow())>
				<cfset entitySave(entity)>
			</cfif>
		<cfelse>
			<!--- Off: posts they follow keep coming (they're stopped one by one below). --->
			<cfset queryExecute("UPDATE Subscriber SET SubscribeAll = 0 WHERE BlogRef = :blogId AND LOWER(SubscriberEmail) = :email", params)>
		</cfif>
	</cftransaction>
	<cfreturn true>
</cffunction>

<cffunction name="stopFollowingPost" access="public" returntype="boolean" output="false"
		hint="Stops the new-comment emails for one post, however the member started them.">
	<cfargument name="postId" type="numeric" required="true">
	<cfset var member = getCurrentMember()>
	<cfset var params = {}>
	<cfif structIsEmpty(member)>
		<cfreturn false>
	</cfif>
	<cfset params = { blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" }, email = { value = lCase(member.email), cfsqltype = "cf_sql_varchar" }, postId = { value = arguments.postId, cfsqltype = "cf_sql_integer" } }>
	<cftransaction>
		<cfset queryExecute("DELETE FROM PostSubscriber WHERE PostRef = :postId AND SubscriberRef IN (SELECT SubscriberId FROM Subscriber WHERE BlogRef = :blogId AND LOWER(SubscriberEmail) = :email)", params)>
		<cfset queryExecute("UPDATE Comment SET Subscribe = 0 WHERE BlogRef = :blogId AND PostRef = :postId AND CommenterRef IN (SELECT CommenterId FROM Commenter WHERE LOWER(Email) = :email)", params)>
	</cftransaction>
	<cfreturn true>
</cffunction>

<!--- ********************************************************************************************************************
	Signed in with (2026-11-15): the Google, Microsoft, GitHub... accounts linked to a member, shown on My account (where the
	member can unlink one), in the Members window and in Download my data.
********************************************************************************************************************* --->

<cffunction name="getLinkedAccounts" access="public" returntype="array" output="false" hint="[{ provider, label, email, linked, lastUsed }], oldest first. An empty array when there are none, or the table isn't there yet.">
	<cfargument name="memberId" type="numeric" required="true">
	<cfset var result = []>
	<cfset var rows = "">
	<cfset var signIn = "">
	<cfset var p = {}>
	<cftry>
		<cfset ensureIdentityTable()>
		<cfset rows = queryExecute("SELECT Provider, Email, Created, LastUsed FROM MemberIdentity WHERE BlogRef = :blogId AND MemberRef = :memberId ORDER BY Created",
			{ blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" }, memberId = { value = arguments.memberId, cfsqltype = "cf_sql_integer" } })>
		<cfif rows.recordCount>
			<cfset signIn = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".common.cfc.MemberSignIn" : "common.cfc.MemberSignIn").init()>
		</cfif>
		<cfloop query="rows">
			<cfset p = signIn.getProvider(rows.Provider)>
			<cfset arrayAppend(result, {
				"provider": rows.Provider,
				"label": structIsEmpty(p) ? rows.Provider : p.label,
				"email": rows.Email,
				"linked": isDate(rows.Created) ? dateTimeFormat(rows.Created, "yyyy-mm-dd HH:nn") : "",
				"lastUsed": isDate(rows.LastUsed) ? dateTimeFormat(rows.LastUsed, "yyyy-mm-dd HH:nn") : ""
			})>
		</cfloop>
		<cfcatch type="any"><cflog file="galaxieMembers" type="warning" text="Linked accounts couldn't be read: #cfcatch.message#"></cfcatch>
	</cftry>
	<cfreturn result>
</cffunction>

<cffunction name="unlinkAccount" access="public" returntype="boolean" output="false" hint="The signed-in member unlinks one of their accounts (eg. microsoft). They can still sign in with the emailed link, or link it again by signing in with it.">
	<cfargument name="provider" type="string" required="true">
	<cfset var member = getCurrentMember()>
	<cfif structIsEmpty(member) or not reFind("^[a-z]{1,20}$", arguments.provider)>
		<cfreturn false>
	</cfif>
	<cfset ensureIdentityTable()>
	<cfset queryExecute("DELETE FROM MemberIdentity WHERE BlogRef = :blogId AND MemberRef = :memberId AND Provider = :provider", {
		blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" },
		memberId = { value = member.memberId, cfsqltype = "cf_sql_integer" },
		provider = { value = arguments.provider, cfsqltype = "cf_sql_varchar" } })>
	<cflog file="galaxieMembers" type="information" text="Member #member.memberId# unlinked their #arguments.provider# account.">
	<cfreturn true>
</cffunction>

<!--- ********************************************************************************************************************
	Download my data and Delete my account (2026-10-15)
********************************************************************************************************************* --->

<cffunction name="exportData" access="public" returntype="struct" output="false"
		hint="Everything the blog keeps about the signed-in member, for 'Download my data': profile, bookings (with their answers, not the owner's private notes), form sign-ups (with their answers), subscriptions, comments and the devices kept signed in. Keys are quoted so they keep their case in the JSON on every engine.">
	<cfargument name="member" type="struct" required="true">
	<cfset var params = { blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" }, email = { value = lCase(arguments.member.email), cfsqltype = "cf_sql_varchar" } }>
	<cfset var data = {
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
		<!--- The Google, Microsoft... accounts they sign in with (2026-11-15). --->
		"signsInWith": structKeyExists(arguments.member, "memberId") ? getLinkedAccounts(arguments.member.memberId) : [],
		<!--- Member details (2026-11-19): what their sign-ins said about them, with where each came from. --->
		"details": []
	}>
	<cfif structKeyExists(arguments.member, "memberId")>
		<cftry>
			<cfloop array="#getDetails(arguments.member.memberId)#" index="local.oneDetail">
				<cfset arrayAppend(data.details, { "detail": local.oneDetail.label, "value": local.oneDetail.value, "from": local.oneDetail.source, "updated": isDate(local.oneDetail.updated) ? dateTimeFormat(local.oneDetail.updated, "yyyy-mm-dd HH:nn") : "" })>
			</cfloop>
			<cfcatch type="any"></cfcatch>
		</cftry>
	</cfif>
	<cfset var rows = "">
	<cfset var b = {}>
	<cfset var answers = []>
	<cfset var answer = "">
	<cfset var forms = {}>
	<cfset var values = {}>
	<cfset var field = "">
	<cfset var labelled = []>

	<!--- Bookings --->
	<cfset rows = queryExecute("SELECT BookingId FROM Booking WHERE BlogRef = :blogId AND LOWER(Email) = :email ORDER BY StartUtc DESC", params)>
	<cfloop query="rows">
		<cfset b = application.bookings.getBooking(bookingId = rows.BookingId)>
		<cfif structIsEmpty(b)><cfcontinue></cfif>
		<cfset answers = []>
		<cfloop array="#b.answers#" index="answer">
			<cfset arrayAppend(answers, { "question": answer.label, "answer": answer.value })>
		</cfloop>
		<cfset arrayAppend(data.bookings, {
			"what": structIsEmpty(b.bookingType) ? "Booking" : b.bookingType.name,
			"startsUtc": b.startUtc, "startsLocal": b.startLocal, "timeZone": b.timeZone,
			"where": structIsEmpty(b.location) ? "" : b.location.label,
			"people": b.partySize, "status": b.status,
			"name": b.name, "email": b.email, "phone": b.phone,
			"total": b.amountTotal, "paid": b.amountPaid, "refunded": b.amountRefunded, "stillToPay": b.balanceDue, "currency": b.currency,
			"answers": answers,
			"made": isDate(b.created) ? dateTimeFormat(b.created, "yyyy-mm-dd HH:nn") : ""
		})>
	</cfloop>

	<!--- Form sign-ups, answers under their questions --->
	<cfset rows = queryExecute("
		SELECT s.WebFormSubmissionId, s.WebFormRef, s.Created, s.Name, s.Email, s.ValuesJson, w.Title AS FormTitle, p.Title AS PostTitle
		FROM WebFormSubmission s
			INNER JOIN WebForm w ON w.WebFormId = s.WebFormRef
			LEFT JOIN Post p ON p.PostId = s.PostRef
		WHERE w.BlogRef = :blogId AND LOWER(s.Email) = :email
			AND s.WebFormSubmissionId NOT IN (SELECT b.WebFormSubmissionRef FROM Booking b WHERE b.WebFormSubmissionRef > 0)
		ORDER BY s.Created DESC", params)>
	<cfloop query="rows">
		<cfset values = len(rows.ValuesJson) and isJSON(rows.ValuesJson) ? deserializeJSON(rows.ValuesJson) : {}>
		<cfif not structKeyExists(forms, rows.WebFormRef)>
			<cfset forms[rows.WebFormRef] = application.webForms.getForm(webFormId = rows.WebFormRef)>
		</cfif>
		<cfset labelled = []>
		<cfif structKeyExists(forms[rows.WebFormRef], "fields")>
			<cfloop array="#forms[rows.WebFormRef].fields#" index="field">
				<cfif structKeyExists(values, field.fieldName)>
					<cfset arrayAppend(labelled, { "question": field.label, "answer": isArray(values[field.fieldName]) ? arrayToList(values[field.fieldName], ", ") : values[field.fieldName] })>
				</cfif>
			</cfloop>
		</cfif>
		<cfset arrayAppend(data.signUps, {
			"form": rows.FormTitle, "page": rows.PostTitle, "name": rows.Name, "email": rows.Email,
			"sent": isDate(rows.Created) ? dateTimeFormat(rows.Created, "yyyy-mm-dd HH:nn") : "",
			"answers": labelled
		})>
	</cfloop>

	<!--- Comments --->
	<cfset rows = queryExecute("
		SELECT c.Comment, c.DatePosted, p.Title AS PostTitle
		FROM Comment c
			INNER JOIN Commenter m ON m.CommenterId = c.CommenterRef
			LEFT JOIN Post p ON p.PostId = c.PostRef
		WHERE c.BlogRef = :blogId AND LOWER(m.Email) = :email
		ORDER BY c.DatePosted DESC", params)>
	<cfloop query="rows">
		<cfset arrayAppend(data.comments, { "post": rows.PostTitle, "posted": isDate(rows.DatePosted) ? dateTimeFormat(rows.DatePosted, "yyyy-mm-dd HH:nn") : "", "comment": rows.Comment })>
	</cfloop>

	<!--- Sign-ins (2026-10-17) --->
	<cfif structKeyExists(arguments.member, "memberId") and val(arguments.member.memberId) gt 0>
		<cfloop array="#getSignInsForAdmin(arguments.member.memberId)#" index="b">
			<cfset arrayAppend(data.signIns, { "signedIn": b.SignedIn, "ipAddress": b.IpAddress, "browser": b.HttpUserAgent, "how": b.Method })>
		</cfloop>
	</cfif>

	<!--- Devices kept signed in --->
	<cfset rows = queryExecute("SELECT UserAgent, Created, LastUsed, Expires FROM MemberRememberToken WHERE BlogRef = :blogId AND MemberRef = :memberId ORDER BY LastUsed DESC",
		{ blogId = params.blogId, memberId = { value = arguments.member.memberId, cfsqltype = "cf_sql_integer" } })>
	<cfloop query="rows">
		<cfset arrayAppend(data.signedInDevices, {
			"browser": rows.UserAgent,
			"signedIn": isDate(rows.Created) ? dateTimeFormat(rows.Created, "yyyy-mm-dd HH:nn") : "",
			"lastUsed": isDate(rows.LastUsed) ? dateTimeFormat(rows.LastUsed, "yyyy-mm-dd HH:nn") : "",
			"until": isDate(rows.Expires) ? dateTimeFormat(rows.Expires, "yyyy-mm-dd") : ""
		})>
	</cfloop>
	<cfreturn data>
</cffunction>

<cffunction name="countUpcomingBookings" access="public" returntype="numeric" output="false" hint="Upcoming bookings still on (shown before deleting the account).">
	<cfargument name="member" type="struct" required="true">
	<cfset var count = 0>
	<cfset var b = "">
	<cfloop array="#getAccountBookings(arguments.member)#" index="b">
		<cfif b.upcoming and listFind("confirmed,pending", b.status)><cfset count++></cfif>
	</cfloop>
	<cfreturn count>
</cffunction>

<cffunction name="deleteAccount" access="public" returntype="struct" output="false"
		hint="Deletes the signed-in member's account: the member, their sign-in links and the devices kept signed in, and (when asked) every email subscription. Bookings, payments, form sign-ups and comments are the site owner's records and are kept. Returns { success, message }.">
	<cfargument name="confirmEmail" type="string" required="true" hint="The member types their address, so it can't happen by accident.">
	<cfargument name="stopEmails" type="boolean" required="true">
	<cfset var member = getCurrentMember()>
	<cfset var params = {}>
	<cfif structIsEmpty(member)>
		<cfreturn { success: false, message: "Please sign in again." }>
	</cfif>
	<cfif lCase(trim(arguments.confirmEmail)) neq lCase(member.email)>
		<cfreturn { success: false, message: "Type your email address exactly as it's shown to confirm." }>
	</cfif>
	<cfset removeMember(member.memberId, member.email, arguments.stopEmails)>
	<cflog file="galaxieMembers" type="information" text="Member #member.memberId# deleted their account.">
	<cfset clearRememberCookie()>
	<cfset endSession()>
	<cfreturn { success: true, message: "" }>
</cffunction>

<cffunction name="adminDeleteMember" access="public" returntype="boolean" output="false"
		hint="The site owner deletes a member (Members window): the same as the member deleting their own account. They're signed out everywhere at once, because every page checks the account still exists.">
	<cfargument name="memberId" type="numeric" required="true">
	<cfargument name="stopEmails" type="boolean" required="true">
	<cfset var member = getMember(arguments.memberId)>
	<cfif structIsEmpty(member)>
		<cfreturn false>
	</cfif>
	<cfset removeMember(member.memberId, member.email, arguments.stopEmails)>
	<cflog file="galaxieMembers" type="information" text="Member #member.memberId# was deleted by #session.userName ?: "?"#.">
	<cfreturn true>
</cffunction>

<cffunction name="removeMember" access="private" returntype="void" output="false"
		hint="Deletes a member, their sign-in links and remembered devices, and (when asked) their email subscriptions. Bookings, payments, form sign-ups and comments are the site owner's records and are kept.">
	<cfargument name="memberId" type="numeric" required="true">
	<cfargument name="email" type="string" required="true">
	<cfargument name="stopEmails" type="boolean" required="true">
	<cfset var params = { blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" }, email = { value = lCase(arguments.email), cfsqltype = "cf_sql_varchar" }, memberId = { value = arguments.memberId, cfsqltype = "cf_sql_integer" } }>
	<!--- Their picture and its file, and the links from the visitor log (2026-10-17). --->
	<cftry>
		<cfset removePicture(arguments.memberId)>
		<cfset ensureVisitorTable()>
		<cfset queryExecute("DELETE FROM MemberVisitor WHERE BlogRef = :blogId AND MemberRef = :memberId", params)>
		<cfset ensureLoginLogTable()>
		<cfset queryExecute("DELETE FROM MemberLoginLog WHERE BlogRef = :blogId AND MemberRef = :memberId", params)>
		<!--- Off the Trusted Commenters list (2026-11-07). --->
		<cfset ensureTrustedTable()>
		<cfset queryExecute("DELETE FROM TrustedCommenter WHERE BlogRef = :blogId AND MemberRef = :memberId", params)>
		<!--- Their Google, Microsoft... sign-ins (2026-11-14). --->
		<cfset ensureIdentityTable()>
		<cfset queryExecute("DELETE FROM MemberIdentity WHERE BlogRef = :blogId AND MemberRef = :memberId", params)>
		<!--- Member details (2026-11-19). The table may not be there yet on a blog where nobody has signed in since. --->
		<cftry><cfset queryExecute("DELETE FROM MemberDetail WHERE BlogRef = :blogId AND MemberRef = :memberId", params)><cfcatch type="database"></cfcatch></cftry>
		<!--- Their passkeys (2026-11-19, step 9). --->
		<cfset passkeys().removeAllFor("member", arguments.memberId)>
		<!--- Out of every group (2026-11-19, step 3). --->
		<cfif structKeyExists(application, "memberGroups")><cfset application.memberGroups.removeMemberEverywhere(arguments.memberId)></cfif>
		<!--- Their comments stay, but no longer show their picture (2026-11-15). --->
		<cfset ensureCommentMemberTable()>
		<cfset queryExecute("DELETE FROM CommentMember WHERE BlogRef = :blogId AND MemberRef = :memberId", params)>
		<cfcatch type="any"></cfcatch>
	</cftry>
	<cftransaction>
		<cfset queryExecute("DELETE FROM MemberRememberToken WHERE BlogRef = :blogId AND MemberRef = :memberId", params)>
		<cfset queryExecute("DELETE FROM MemberLoginToken WHERE BlogRef = :blogId AND LOWER(Email) = :email", params)>
		<cfif arguments.stopEmails>
			<cfset queryExecute("DELETE FROM PostSubscriber WHERE SubscriberRef IN (SELECT SubscriberId FROM Subscriber WHERE BlogRef = :blogId AND LOWER(SubscriberEmail) = :email)", params)>
			<cfset queryExecute("DELETE FROM Subscriber WHERE BlogRef = :blogId AND LOWER(SubscriberEmail) = :email", params)>
			<cfset queryExecute("UPDATE Comment SET Subscribe = 0 WHERE BlogRef = :blogId AND CommenterRef IN (SELECT CommenterId FROM Commenter WHERE LOWER(Email) = :email)", params)>
		</cfif>
		<cfset queryExecute("DELETE FROM BlogMember WHERE BlogRef = :blogId AND MemberId = :memberId", params)>
	</cftransaction>
</cffunction>

<cffunction name="countRememberedDevices" access="public" returntype="numeric" output="false" hint="Devices the member is kept signed in on (Members window).">
	<cfargument name="memberId" type="numeric" required="true">
	<cfreturn queryExecute("SELECT COUNT(*) AS n FROM MemberRememberToken WHERE BlogRef = :blogId AND MemberRef = :memberId AND Expires > :now",
		{ blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" }, memberId = { value = arguments.memberId, cfsqltype = "cf_sql_integer" }, now = { value = now(), cfsqltype = "cf_sql_timestamp" } }).n>
</cffunction>

<!--- ********************************************************************************************************************
	Admin: the Members window
********************************************************************************************************************* --->

<cffunction name="addMember" access="public" returntype="struct" output="false"
		hint="A member the site owner adds by email (2026-12-03), before they've signed in. Nothing is emailed. Their first sign-in with that address proves it's theirs. Someone who is a member already is found, not added again. { success, memberId, message }">
	<cfargument name="email" type="string" required="true">
	<cfargument name="name" type="string" required="false" default="">
	<cfset var address = lCase(trim(arguments.email))>
	<cfset var found = []>
	<cfset var entity = "">
	<cfif not len(address) or len(address) gt 255 or not isValid("email", address)>
		<cfreturn { success: false, memberId: 0, message: "That doesn't look like an email address." }>
	</cfif>
	<cftransaction>
		<cfset found = ormExecuteQuery("FROM BlogMember WHERE BlogRef = :blogId AND Email = :email", { blogId = javacast("int", application.BlogDbObj.getBlogId()), email = address })>
		<cfif arrayLen(found)>
			<cfset entity = found[1]>
		<cfelse>
			<cfset entity = entityNew("BlogMember")>
			<cfset entity.setBlogRef(javacast("int", application.BlogDbObj.getBlogId()))>
			<cfset entity.setEmail(address)>
			<cfset entity.setEmailVerified(false)>
			<cfset entity.setName(left(trim(reReplace(arguments.name, "[[:cntrl:]]", " ", "all")), 125))>
			<cfset entity.setPhone("")>
			<cfset entity.setTimeZone("")>
			<cfset entity.setStatus("active")>
			<cfset entity.setCreated(now())>
			<cfset entitySave(entity)>
			<cfset ormFlush()>
		</cfif>
	</cftransaction>
	<cfreturn { success: true, memberId: entity.getMemberId(), message: "" }>
</cffunction>

<cffunction name="getMembersForAdmin" access="public" returntype="array" output="false" hint="Every member, newest first: [{ memberId, email, name, phone, status, created, lastSeen }].">
	<cfset var rows = ormExecuteQuery("FROM BlogMember WHERE BlogRef = :blogId ORDER BY MemberId DESC", { blogId = javacast("int", application.BlogDbObj.getBlogId()) })>
	<cfset var members = []>
	<cfset var row = "">
	<cfloop array="#rows#" index="row">
		<cfset arrayAppend(members, memberStruct(row))>
	</cfloop>
	<cfreturn members>
</cffunction>

<cffunction name="getPeopleForAdmin" access="public" returntype="array" output="false"
		hint="The combined Members list (2026-10-17, owner): everyone who isn't running the blog, one entry per email address, matched across member accounts, subscribers, bookings, event sign-ups, form sends and the profiles shown on the site. Built from the existing tables when the window opens; nothing is copied. Commenters are left out (owner). Newest activity first: [{ email, name, phone, memberId, memberStatus, isMember, onSite, personCardId, isSubscriber, subscriberConfirmed, bookings, signUps, forms, isUser, labels[], lastActivity, lastActivityText, since }].">
	<cfset var params = { blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" }, yes = { value = true, cfsqltype = "cf_sql_bit" } }>
	<cfset var people = {}>
	<cfset var rows = "">
	<cfset var key = "">
	<cfset var person = {}>
	<cfset var list = []>

	<!--- One entry per lower-cased email; the name and phone come from the newest record that has one. --->
	<cfscript>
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
	</cfscript>

	<!--- Member accounts --->
	<cfset rows = queryExecute("SELECT MemberId, Email, Name, Phone, Status, Created, LastSeen FROM BlogMember WHERE BlogRef = :blogId", params)>
	<cfloop query="rows">
		<cfset person = touch(rows.Email, rows.Name, rows.Phone, rows.Created, "Created an account")>
		<cfif not structIsEmpty(person)>
			<cfset person.isMember = true>
			<cfset person.memberId = rows.MemberId>
			<cfset person.memberStatus = len(rows.Status) ? rows.Status : "active">
			<cfif isDate(rows.LastSeen)><cfset touch(rows.Email, "", "", rows.LastSeen, "Signed in")></cfif>
		</cfif>
	</cfloop>

	<!--- Subscribers: unsubscribed ones are left out; ones who never confirmed are shown, marked. --->
	<cfset rows = queryExecute("SELECT SubscriberEmail, SubscriberVerified, Date FROM Subscriber WHERE BlogRef = :blogId AND Active = :yes", params)>
	<cfloop query="rows">
		<cfset person = touch(rows.SubscriberEmail, "", "", rows.Date, "Subscribed")>
		<cfif not structIsEmpty(person)>
			<cfset person.isSubscriber = true>
			<cfif isBoolean(rows.SubscriberVerified) and rows.SubscriberVerified><cfset person.subscriberConfirmed = true></cfif>
		</cfif>
	</cfloop>

	<!--- Bookings (not the ones held for a payment that never came) --->
	<cfset rows = queryExecute("
		SELECT b.Email, b.Name, b.Phone, b.Created, t.Name AS TypeName
		FROM Booking b
			LEFT JOIN BookingType t ON t.BookingTypeId = b.BookingTypeRef
		WHERE b.BlogRef = :blogId AND (b.Status IS NULL OR b.Status NOT IN ('held', 'expired'))", params)>
	<cfloop query="rows">
		<cfset person = touch(rows.Email, rows.Name, rows.Phone, rows.Created, "Booked " & (len(rows.TypeName) ? rows.TypeName : "a session"))>
		<cfif not structIsEmpty(person)><cfset person.bookings++></cfif>
	</cfloop>

	<!--- Event sign-ups and form sends (the answers given when booking belong to the booking) --->
	<cfset rows = queryExecute("
		SELECT s.Email, s.Name, s.Created, s.EventRef, w.Title AS FormTitle, p.Title AS PostTitle
		FROM WebFormSubmission s
			INNER JOIN WebForm w ON w.WebFormId = s.WebFormRef
			LEFT JOIN Post p ON p.PostId = s.PostRef
		WHERE w.BlogRef = :blogId
			AND s.WebFormSubmissionId NOT IN (SELECT bk.WebFormSubmissionRef FROM Booking bk WHERE bk.WebFormSubmissionRef > 0)
			AND (s.Status IS NULL OR s.Status NOT IN ('held', 'expired'))", params)>
	<cfloop query="rows">
		<cfif val(rows.EventRef) gt 0>
			<cfset person = touch(rows.Email, rows.Name, "", rows.Created, "Signed up for " & (len(rows.PostTitle) ? rows.PostTitle : "an event"))>
			<cfif not structIsEmpty(person)><cfset person.signUps++></cfif>
		<cfelse>
			<cfset person = touch(rows.Email, rows.Name, "", rows.Created, "Sent " & (len(rows.FormTitle) ? rows.FormTitle : "a form"))>
			<cfif not structIsEmpty(person)><cfset person.forms++></cfif>
		</cfif>
	</cfloop>

	<!--- Profiles shown on the site (People.cfc's cards for people who don't run the blog) --->
	<cftry>
		<cfset rows = queryExecute("SELECT PersonCardId, DisplayName, Email, Active, Created FROM PersonCard WHERE BlogRef = :blogId", params)>
		<cfloop query="rows">
			<cfset person = touch(rows.Email, rows.DisplayName, "", rows.Created, "Added to the site")>
			<cfif not structIsEmpty(person)>
				<cfset person.personCardId = rows.PersonCardId>
				<cfif isBoolean(rows.Active) and rows.Active><cfset person.onSite = true></cfif>
			</cfif>
		</cfloop>
		<!--- No PersonCard table yet: it's made the first time People is used. --->
		<cfcatch type="database"></cfcatch>
	</cftry>

	<!--- Also a user: only noted, users are never added to the list. --->
	<cfset rows = queryExecute("SELECT Email FROM Users WHERE BlogRef = :blogId", params)>
	<cfloop query="rows">
		<cfset key = lCase(trim(rows.Email))>
		<cfif len(key) and structKeyExists(people, key)><cfset people[key].isUser = true></cfif>
	</cfloop>

	<cfloop collection="#people#" item="key">
		<cfset person = people[key]>
		<cfif person.isMember><cfset arrayAppend(person.labels, person.memberStatus eq "blocked" ? "Member (blocked)" : "Member")></cfif>
		<cfif person.onSite><cfset arrayAppend(person.labels, "On the site")></cfif>
		<cfif person.isSubscriber><cfset arrayAppend(person.labels, person.subscriberConfirmed ? "Subscriber" : "Subscriber (not confirmed)")></cfif>
		<cfif person.bookings><cfset arrayAppend(person.labels, "Booked " & person.bookings)></cfif>
		<cfif person.signUps><cfset arrayAppend(person.labels, "Signed up " & person.signUps)></cfif>
		<cfif person.forms><cfset arrayAppend(person.labels, "Forms " & person.forms)></cfif>
		<cfset structDelete(person, "nameDate")>
		<cfset arrayAppend(list, person)>
	</cfloop>
	<cfset arraySort(list, function(a, b) {
		if (!isDate(a.lastActivity)) { return 1; }
		if (!isDate(b.lastActivity)) { return -1; }
		return dateCompare(b.lastActivity, a.lastActivity);
	})>
	<cfreturn list>
</cffunction>

<cffunction name="getPersonForAdmin" access="public" returntype="struct" output="false"
		hint="One person from the combined Members list, by email address (window 98, 2026-10-17), or an empty struct. Also gives 'member': their account (getMember) when they have one, otherwise the same shape built from what they've sent, so the account functions below (bookings, sign-ups, emails, exportData) work for everyone.">
	<cfargument name="email" type="string" required="true">
	<cfset var key = lCase(trim(arguments.email))>
	<cfset var person = {}>
	<cfset var found = {}>
	<cfloop array="#getPeopleForAdmin()#" index="person">
		<cfif person.email eq key><cfset found = person><cfbreak></cfif>
	</cfloop>
	<cfif structIsEmpty(found)>
		<cfreturn {}>
	</cfif>
	<cfif found.isMember>
		<cfset found.member = getMember(found.memberId)>
	</cfif>
	<cfset found.picture = found.memberId gt 0 ? getPicture(found.memberId) : "">
	<cfif not structKeyExists(found, "member") or structIsEmpty(found.member)>
		<cfset found.member = { memberId: 0, email: found.email, name: found.name, phone: found.phone, timeZone: "", status: "", created: "", lastSeen: "" }>
	</cfif>
	<cfreturn found>
</cffunction>

<cffunction name="invitationHtml" access="public" returntype="string" output="false"
		hint="The 'create your account' line for a booking or event sign-up confirmation email (2026-10-17, owner: invite, don't create accounts behind people's backs). Empty when member accounts are off or the address already has an account. The link opens the site's sign-in window with the address filled in (common/js/members.js reads memberJoin from the part of the link after the hash sign); that part isn't sent to the server, kept in its logs or seen by analytics.">
	<cfargument name="email" type="string" required="true">
	<cfset var key = lCase(trim(arguments.email))>
	<cfif not len(key) or not isValid("email", key) or not isEnabled() or isStruct(findMemberByEmail(key))>
		<cfreturn "">
	</cfif>
	<cfreturn '<p style="clear: both;">See all your bookings and sign-ups in one place: <a href="' & encodeForHtmlAttribute(application.blogHostUrl & "/##memberJoin=" & urlEncodedFormat(key)) & '">create your account</a>. No password needed.</p>'>
</cffunction>

<cffunction name="getDeleteBlockers" access="public" returntype="array" output="false"
		hint="What stops a person being deleted from Members (2026-10-17, owner): an upcoming booking, a place at an upcoming event, or an event they host. Each is a sentence saying what to do first; an empty array means they can be deleted.">
	<cfargument name="email" type="string" required="true">
	<cfset var key = lCase(trim(arguments.email))>
	<cfset var blockers = []>
	<cfset var b = {}>
	<cfset var rows = "">
	<cfset var nowInstant = createObject("java", "java.time.Instant").now()>
	<cfset var person = getPersonForAdmin(key)>
	<cfset var hosted = []>
	<cfset var title = "">
	<!--- Upcoming bookings still on --->
	<cfloop array="#getAccountBookings({ email: key, timeZone: application.blog.getBlogTimeZoneId() })#" index="b">
		<cfif b.upcoming and listFind("confirmed,pending", b.status)>
			<cfset arrayAppend(blockers, "They have a booking on " & b.when & ". Cancel it first (open it under Bookings on their page).")>
		</cfif>
	</cfloop>
	<!--- Places at upcoming events --->
	<cfset rows = queryExecute("
		SELECT e.EndUtc, e.Status AS EventStatus, p.Title AS PostTitle
		FROM WebFormSubmission s
			INNER JOIN BlogEvent e ON e.EventId = s.EventRef
			LEFT JOIN Post p ON p.PostId = e.PostRef
		WHERE e.BlogRef = :blogId AND s.EventRef > 0 AND LOWER(s.Email) = :email AND s.Status = 'confirmed'",
		{ blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" }, email = { value = key, cfsqltype = "cf_sql_varchar" } })>
	<cfloop query="rows">
		<cftry>
			<cfif rows.EventStatus neq "cancelled" and len(rows.EndUtc) and nowInstant.isBefore(createObject("java", "java.time.Instant").parse(rows.EndUtc))>
				<cfset arrayAppend(blockers, "They have a place at " & (len(rows.PostTitle) ? rows.PostTitle : "an upcoming event") & ". Cancel their place first, under the event's Sign-ups.")>
			</cfif>
			<cfcatch type="any"></cfcatch>
		</cftry>
	</cfloop>
	<!--- Events they host --->
	<cfif not structIsEmpty(person) and person.personCardId gt 0 and structKeyExists(application, "events")>
		<cfset hosted = application.events.getPeople().getEventsUsing("guest:" & person.personCardId)>
		<cfloop array="#hosted#" index="title">
			<cfset arrayAppend(blockers, "They host " & title & ". Choose another host for it first.")>
		</cfloop>
	</cfif>
	<cfreturn blockers>
</cffunction>

<cffunction name="adminDeletePerson" access="public" returntype="struct" output="false"
		hint="Delete everything (Members, 2026-10-17, owner's choice b): their account (signed out everywhere), sign-in links, email subscriptions and profile on the site are deleted; on past bookings, sign-ups and form sends the name, email, phone and answers are replaced with 'Deleted person', keeping the dates and amounts for the owner's records. Payments hold no personal details. Comments are left as they are. Refused while getDeleteBlockers finds anything. Returns { success, blockers[] }.">
	<cfargument name="email" type="string" required="true">
	<cfset var key = lCase(trim(arguments.email))>
	<cfset var result = { success: false, blockers: [] }>
	<cfset var person = {}>
	<cfset var params = {}>
	<cfif not len(key) or not isValid("email", key)>
		<cfreturn result>
	</cfif>
	<cfset person = getPersonForAdmin(key)>
	<cfif structIsEmpty(person)>
		<cfreturn result>
	</cfif>
	<cfset result.blockers = getDeleteBlockers(key)>
	<cfif arrayLen(result.blockers)>
		<cfreturn result>
	</cfif>
	<cfset params = {
		blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" },
		email = { value = key, cfsqltype = "cf_sql_varchar" },
		deleted = { value = "Deleted person", cfsqltype = "cf_sql_varchar" },
		empty = { value = "", cfsqltype = "cf_sql_varchar" },
		emptyJson = { value = "{}", cfsqltype = "cf_sql_longvarchar" }
	}>
	<!--- The account first: removeMember has its own transaction, and deletes the subscriptions too. --->
	<cfif person.member.memberId gt 0>
		<cfset removeMember(person.member.memberId, key, true)>
	</cfif>
	<cftransaction>
		<cfset queryExecute("UPDATE Booking SET Name = :deleted, Email = :empty, Phone = :empty, ManageToken = :empty WHERE BlogRef = :blogId AND LOWER(Email) = :email", params)>
		<cfset queryExecute("
			UPDATE WebFormSubmission SET Name = :deleted, Email = :empty, ValuesJson = :emptyJson, ManageToken = :empty
			WHERE LOWER(Email) = :email AND WebFormRef IN (SELECT WebFormId FROM WebForm WHERE BlogRef = :blogId)", params)>
		<cfset queryExecute("DELETE FROM PostSubscriber WHERE SubscriberRef IN (SELECT SubscriberId FROM Subscriber WHERE BlogRef = :blogId AND LOWER(SubscriberEmail) = :email)", params)>
		<cfset queryExecute("DELETE FROM Subscriber WHERE BlogRef = :blogId AND LOWER(SubscriberEmail) = :email", params)>
		<cfset queryExecute("UPDATE Comment SET Subscribe = 0 WHERE BlogRef = :blogId AND CommenterRef IN (SELECT CommenterId FROM Commenter WHERE LOWER(Email) = :email)", params)>
		<cfset queryExecute("DELETE FROM MemberLoginToken WHERE BlogRef = :blogId AND LOWER(Email) = :email", params)>
		<cftry>
			<cfset queryExecute("DELETE FROM PersonCard WHERE BlogRef = :blogId AND LOWER(Email) = :email", params)>
			<!--- No PersonCard table yet: nothing to delete. --->
			<cfcatch type="database"></cfcatch>
		</cftry>
	</cftransaction>
	<cflog file="galaxieMembers" type="information" text="A person was deleted from Members by #session.userName ?: "?"#.">
	<cfset result.success = true>
	<cfreturn result>
</cffunction>

<!--- ********************************************************************************************************************
	The member's picture (2026-10-17, owner): the round picture in the menu instead of their initials, in My account and in the
	admin. Kept in its own small table (MemberPicture, made the first time it's needed) rather than a new BlogMember column:
	ORM only adds columns when the whole application restarts, and BlogMember is read on every page.
********************************************************************************************************************* --->

<cffunction name="ensureIdentityTable" access="private" returntype="void" output="false" hint="Creates the MemberIdentity table if it isn't there yet: the Google, Microsoft... accounts members sign in with (2026-11-14). Separate from UserIdentity, which is for admin users.">
	<cfset var updaterPath = "">
	<cfset var updater = "">
	<cfif structKeyExists(variables, "identityTableReady")>
		<cfreturn>
	</cfif>
	<cfset updaterPath = len(application.baseProxyUrl) ? application.baseComponentPath & ".common.cfc.DatabaseUpdater" : "common.cfc.DatabaseUpdater">
	<cfset updater = createObject("component", updaterPath).init(application.rootDirectoryPath, application.blogIniPath)>
	<cfif not len(application.databaseType ?: "")>
		<cfset application.databaseType = getProfileString(application.blogIniPath, "default", "databaseType")>
	</cfif>
	<cfset updater.createTableIfMissing("MemberIdentity", {
		sqlServer: "CREATE TABLE MemberIdentity (MemberIdentityId INT IDENTITY(1,1) NOT NULL PRIMARY KEY, BlogRef INT NOT NULL, MemberRef INT NOT NULL, Provider NVARCHAR(30) NOT NULL, Subject NVARCHAR(255) NOT NULL, Email NVARCHAR(255) NULL, Created DATETIME NOT NULL, LastUsed DATETIME NULL, CONSTRAINT UQ_MemberIdentity UNIQUE (BlogRef, Provider, Subject))",
		mySql: "CREATE TABLE MemberIdentity (MemberIdentityId INT NOT NULL AUTO_INCREMENT PRIMARY KEY, BlogRef INT NOT NULL, MemberRef INT NOT NULL, Provider VARCHAR(30) NOT NULL, Subject VARCHAR(255) NOT NULL, Email VARCHAR(255) NULL, Created DATETIME NOT NULL, LastUsed DATETIME NULL, UNIQUE KEY UQ_MemberIdentity (BlogRef, Provider, Subject)) DEFAULT CHARSET=utf8mb4",
		postgre: "CREATE TABLE MemberIdentity (MemberIdentityId SERIAL PRIMARY KEY, BlogRef INT NOT NULL, MemberRef INT NOT NULL, Provider VARCHAR(30) NOT NULL, Subject VARCHAR(255) NOT NULL, Email VARCHAR(255) NULL, Created TIMESTAMP NOT NULL, LastUsed TIMESTAMP NULL, CONSTRAINT UQ_MemberIdentity UNIQUE (BlogRef, Provider, Subject))"
	})>
	<cfset variables.identityTableReady = true>
</cffunction>

<cffunction name="ensurePictureTable" access="private" returntype="void" output="false" hint="Creates the MemberPicture table if it isn't there yet (DatabaseUpdater.createTableIfMissing), once per application start.">
	<cfset var updaterPath = "">
	<cfset var updater = "">
	<cfif structKeyExists(variables, "pictureTableReady")>
		<cfreturn>
	</cfif>
	<cfset updaterPath = len(application.baseProxyUrl) ? application.baseComponentPath & ".common.cfc.DatabaseUpdater" : "common.cfc.DatabaseUpdater">
	<cfset updater = createObject("component", updaterPath).init(application.rootDirectoryPath, application.blogIniPath)>
	<!--- createTableIfMissing picks the SQL by application.databaseType, which only the updater sets (see People.cfc ensureTable). --->
	<cfif not len(application.databaseType ?: "")>
		<cfset application.databaseType = getProfileString(application.blogIniPath, "default", "databaseType")>
	</cfif>
	<cfset updater.createTableIfMissing("MemberPicture", {
		sqlServer: "CREATE TABLE MemberPicture (MemberPictureId INT IDENTITY(1,1) NOT NULL PRIMARY KEY, BlogRef INT NOT NULL, MemberRef INT NOT NULL, Picture NVARCHAR(500) NOT NULL, Updated DATETIME NOT NULL)",
		mySql: "CREATE TABLE MemberPicture (MemberPictureId INT NOT NULL AUTO_INCREMENT PRIMARY KEY, BlogRef INT NOT NULL, MemberRef INT NOT NULL, Picture VARCHAR(500) NOT NULL, Updated DATETIME NOT NULL) DEFAULT CHARSET=utf8mb4",
		postgre: "CREATE TABLE MemberPicture (MemberPictureId SERIAL PRIMARY KEY, BlogRef INT NOT NULL, MemberRef INT NOT NULL, Picture VARCHAR(500) NOT NULL, Updated TIMESTAMP NOT NULL)"
	})>
	<cfset variables.pictureTableReady = true>
</cffunction>

<!--- ********************************************************************************************************************
	The member's picture on their comments (2026-11-15, owner). A comment shows a member's picture only when that member was
	signed in when they posted it, with their own email: never matched by the email typed in the form, which anyone can type.
	The link is its own small table (CommentMember), for the same reason as MemberPicture. Everyone else keeps Gravatar.
********************************************************************************************************************* --->

<cffunction name="ensureCommentMemberTable" access="private" returntype="void" output="false" hint="Creates the CommentMember table if it isn't there yet, once per application start.">
	<cfset var updaterPath = "">
	<cfset var updater = "">
	<cfif structKeyExists(variables, "commentMemberTableReady")>
		<cfreturn>
	</cfif>
	<cfset updaterPath = len(application.baseProxyUrl) ? application.baseComponentPath & ".common.cfc.DatabaseUpdater" : "common.cfc.DatabaseUpdater">
	<cfset updater = createObject("component", updaterPath).init(application.rootDirectoryPath, application.blogIniPath)>
	<cfif not len(application.databaseType ?: "")>
		<cfset application.databaseType = getProfileString(application.blogIniPath, "default", "databaseType")>
	</cfif>
	<cfset updater.createTableIfMissing("CommentMember", {
		sqlServer: "CREATE TABLE CommentMember (CommentMemberId INT IDENTITY(1,1) NOT NULL PRIMARY KEY, BlogRef INT NOT NULL, CommentRef INT NOT NULL, MemberRef INT NOT NULL, Created DATETIME NOT NULL)",
		mySql: "CREATE TABLE CommentMember (CommentMemberId INT NOT NULL AUTO_INCREMENT PRIMARY KEY, BlogRef INT NOT NULL, CommentRef INT NOT NULL, MemberRef INT NOT NULL, Created DATETIME NOT NULL) DEFAULT CHARSET=utf8mb4",
		postgre: "CREATE TABLE CommentMember (CommentMemberId SERIAL PRIMARY KEY, BlogRef INT NOT NULL, CommentRef INT NOT NULL, MemberRef INT NOT NULL, Created TIMESTAMP NOT NULL)"
	})>
	<cfset variables.commentMemberTableReady = true>
</cffunction>

<cffunction name="linkComment" access="public" returntype="void" output="false" hint="Notes that the signed-in member posted this comment, when the email on it is theirs, so it shows their picture. Never breaks posting a comment.">
	<cfargument name="commentId" type="numeric" required="true">
	<cfargument name="commenterEmail" type="string" required="true" hint="The email saved on the comment.">
	<cfset var member = {}>
	<cftry>
		<cfset member = getCurrentMember()>
		<cfif structIsEmpty(member) or arguments.commentId lte 0 or lCase(trim(arguments.commenterEmail)) neq lCase(trim(member.email))>
			<cfreturn>
		</cfif>
		<cfset ensureCommentMemberTable()>
		<cfset queryExecute("INSERT INTO CommentMember (BlogRef, CommentRef, MemberRef, Created) VALUES (:blogId, :commentId, :memberId, :now)",
			{ blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" }, commentId = { value = arguments.commentId, cfsqltype = "cf_sql_integer" },
			  memberId = { value = member.memberId, cfsqltype = "cf_sql_integer" }, now = { value = now(), cfsqltype = "cf_sql_timestamp" } })>
		<cfcatch type="any"><cflog file="galaxieMembers" type="warning" text="A comment couldn't be linked to its member: #cfcatch.message#"></cfcatch>
	</cftry>
</cffunction>

<cffunction name="getCommentPictures" access="public" returntype="struct" output="false" hint="{ commentId: picture address } for the comments posted by a signed-in member who has a picture (and isn't blocked). One query for a whole post. An empty struct when there are none or anything goes wrong.">
	<cfargument name="commentIds" type="array" required="true">
	<cfset var pictures = {}>
	<cfset var rows = "">
	<cfif not arrayLen(arguments.commentIds) or not isEnabled()>
		<cfreturn pictures>
	</cfif>
	<cftry>
		<cfset ensureCommentMemberTable()>
		<cfset ensurePictureTable()>
		<cfset rows = queryExecute("
			SELECT cm.CommentRef, p.Picture
			FROM CommentMember cm
				INNER JOIN MemberPicture p ON p.MemberRef = cm.MemberRef AND p.BlogRef = cm.BlogRef
				INNER JOIN BlogMember m ON m.MemberId = cm.MemberRef AND m.BlogRef = cm.BlogRef
			WHERE cm.BlogRef = :blogId AND cm.CommentRef IN (:ids) AND (m.Status IS NULL OR m.Status <> 'blocked')
			ORDER BY p.MemberPictureId",
			{ blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" }, ids = { value = arrayToList(arguments.commentIds), cfsqltype = "cf_sql_integer", list = true } })>
		<cfloop query="rows">
			<cfset pictures[rows.CommentRef] = rows.Picture>
		</cfloop>
		<!--- A picture must never break a page. --->
		<cfcatch type="any"><cfset pictures = {}></cfcatch>
	</cftry>
	<cfreturn pictures>
</cffunction>

<cffunction name="getCommentEmailPicture" access="public" returntype="string" output="false" hint="For the new-comment emails (2026-11-15): the full address of the picture shown next to this comment on the site. The member's own picture when a signed-in member posted it, else their Gravatar.">
	<cfargument name="commentId" type="numeric" required="true">
	<cfargument name="email" type="string" required="true">
	<cfset var pictures = {}>
	<cftry>
		<cfset pictures = getCommentPictures([arguments.commentId])>
		<cfcatch type="any"><cfset pictures = {}></cfcatch>
	</cftry>
	<cfif structKeyExists(pictures, arguments.commentId) and len(pictures[arguments.commentId])>
		<!--- Saved as /images/photo/member/...: an email needs the whole address. --->
		<cfreturn left(pictures[arguments.commentId], 1) eq "/" ? application.blogHostUrl & pictures[arguments.commentId] : pictures[arguments.commentId]>
	</cfif>
	<cfreturn application.Udf.gravatarUrl(arguments.email)>
</cffunction>

<cffunction name="getPicture" access="public" returntype="string" output="false" hint="The web address of a member's picture, or '' when they haven't uploaded one.">
	<cfargument name="memberId" type="numeric" required="true">
	<cfset var rows = "">
	<cfif arguments.memberId lte 0>
		<cfreturn "">
	</cfif>
	<cftry>
		<cfset ensurePictureTable()>
		<cfset rows = queryExecute("SELECT Picture FROM MemberPicture WHERE BlogRef = :blogId AND MemberRef = :memberId ORDER BY MemberPictureId DESC",
			{ blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" }, memberId = { value = arguments.memberId, cfsqltype = "cf_sql_integer" } })>
		<cfreturn rows.recordCount ? rows.Picture : "">
		<!--- A picture must never break a page. --->
		<cfcatch type="any"><cfreturn ""></cfcatch>
	</cftry>
</cffunction>

<cffunction name="getProfilePicture" access="public" returntype="string" output="false"
		hint="The profile picture of the blog user (an author or administrator, Users.ProfilePicture) with the member's email, or ''. Used in the menu circle and My account when the member hasn't uploaded their own picture (owner, 2026-10-25).">
	<cfargument name="memberId" type="numeric" required="true">
	<cfset var rows = "">
	<cfif arguments.memberId lte 0>
		<cfreturn "">
	</cfif>
	<cftry>
		<cfset rows = queryExecute("
			SELECT u.ProfilePicture
			FROM BlogMember m INNER JOIN Users u ON LOWER(u.Email) = LOWER(m.Email) AND u.BlogRef = m.BlogRef
			WHERE m.MemberId = :memberId AND m.BlogRef = :blogId AND u.ProfilePicture IS NOT NULL AND u.ProfilePicture <> ''",
			{ blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" }, memberId = { value = arguments.memberId, cfsqltype = "cf_sql_integer" } })>
		<cfreturn rows.recordCount ? trim(rows.ProfilePicture) : "">
		<!--- A picture must never break a page. --->
		<cfcatch type="any"><cfreturn ""></cfcatch>
	</cftry>
</cffunction>

<cffunction name="setPicture" access="public" returntype="void" output="false" hint="Saves a member's new picture, removing the old one and its file.">
	<cfargument name="memberId" type="numeric" required="true">
	<cfargument name="url" type="string" required="true">
	<cfset removePicture(arguments.memberId)>
	<cfset queryExecute("INSERT INTO MemberPicture (BlogRef, MemberRef, Picture, Updated) VALUES (:blogId, :memberId, :picture, :now)",
		{ blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" }, memberId = { value = arguments.memberId, cfsqltype = "cf_sql_integer" },
		  picture = { value = arguments.url, cfsqltype = "cf_sql_varchar" }, now = { value = now(), cfsqltype = "cf_sql_timestamp" } })>
</cffunction>

<cffunction name="removePicture" access="public" returntype="void" output="false" hint="Removes a member's picture and its file (the member, or the site owner from their page in Members).">
	<cfargument name="memberId" type="numeric" required="true">
	<cfset var old = getPicture(arguments.memberId)>
	<cfset var path = "">
	<cfset ensurePictureTable()>
	<!--- Only files this feature made are deleted: /images/photo/member/ --->
	<cfif len(old) and findNoCase(application.baseUrl & "/images/photo/member/", old) eq 1>
		<cfset path = expandPath(old)>
		<cftry>
			<cfif fileExists(path)><cfset fileDelete(path)></cfif>
			<cfcatch type="any"><cflog file="galaxieMembers" type="warning" text="A member's old picture file could not be deleted: #cfcatch.message#"></cfcatch>
		</cftry>
	</cfif>
	<cfset queryExecute("DELETE FROM MemberPicture WHERE BlogRef = :blogId AND MemberRef = :memberId",
		{ blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" }, memberId = { value = arguments.memberId, cfsqltype = "cf_sql_integer" } })>
</cffunction>

<!--- ********************************************************************************************************************
	Members in the visitor log (2026-10-17, owner): while a member is signed in, their visitor record (the AnonymousUser the
	gauid cookie points to) is linked to them, so the admin's visitor screens show their picture and name instead of only a
	browser. Its own small table (MemberVisitor), made the first time it's needed, like MemberPicture.
********************************************************************************************************************* --->

<cffunction name="ensureVisitorTable" access="private" returntype="void" output="false" hint="Creates the MemberVisitor table if it isn't there yet, once per application start.">
	<cfset var updaterPath = "">
	<cfset var updater = "">
	<cfif structKeyExists(variables, "visitorTableReady")>
		<cfreturn>
	</cfif>
	<cfset updaterPath = len(application.baseProxyUrl) ? application.baseComponentPath & ".common.cfc.DatabaseUpdater" : "common.cfc.DatabaseUpdater">
	<cfset updater = createObject("component", updaterPath).init(application.rootDirectoryPath, application.blogIniPath)>
	<cfif not len(application.databaseType ?: "")>
		<cfset application.databaseType = getProfileString(application.blogIniPath, "default", "databaseType")>
	</cfif>
	<cfset updater.createTableIfMissing("MemberVisitor", {
		sqlServer: "CREATE TABLE MemberVisitor (MemberVisitorId INT IDENTITY(1,1) NOT NULL PRIMARY KEY, BlogRef INT NOT NULL, MemberRef INT NOT NULL, AnonymousUserRef INT NOT NULL, Updated DATETIME NOT NULL)",
		mySql: "CREATE TABLE MemberVisitor (MemberVisitorId INT NOT NULL AUTO_INCREMENT PRIMARY KEY, BlogRef INT NOT NULL, MemberRef INT NOT NULL, AnonymousUserRef INT NOT NULL, Updated DATETIME NOT NULL) DEFAULT CHARSET=utf8mb4",
		postgre: "CREATE TABLE MemberVisitor (MemberVisitorId SERIAL PRIMARY KEY, BlogRef INT NOT NULL, MemberRef INT NOT NULL, AnonymousUserRef INT NOT NULL, Updated TIMESTAMP NOT NULL)"
	})>
	<cfset variables.visitorTableReady = true>
</cffunction>

<cffunction name="linkVisitor" access="public" returntype="void" output="false"
		hint="Notes that a visitor record belongs to the signed-in member (includes/templates/core/visitorTracking.cfm). Once per session per visitor record; never breaks a page.">
	<cfargument name="anonymousUserId" required="true">
	<cfset var memberId = 0>
	<cfset var key = "">
	<cfset var params = {}>
	<cftry>
		<cfif not structKeyExists(session, "galaxieMember") or not val(arguments.anonymousUserId)>
			<cfreturn>
		</cfif>
		<cfset memberId = val(session.galaxieMember.memberId)>
		<cfset key = memberId & "-" & val(arguments.anonymousUserId)>
		<cfif memberId lte 0 or (structKeyExists(session, "galaxieMemberVisitorLinked") and session.galaxieMemberVisitorLinked eq key)>
			<cfreturn>
		</cfif>
		<cfset ensureVisitorTable()>
		<cfset params = { blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" }, memberId = { value = memberId, cfsqltype = "cf_sql_integer" },
			anonymousUserId = { value = val(arguments.anonymousUserId), cfsqltype = "cf_sql_integer" }, now = { value = now(), cfsqltype = "cf_sql_timestamp" } }>
		<!--- A shared computer: the record now belongs to whoever signed in last. --->
		<cfset queryExecute("DELETE FROM MemberVisitor WHERE BlogRef = :blogId AND AnonymousUserRef = :anonymousUserId AND MemberRef <> :memberId", params)>
		<cfif not queryExecute("SELECT COUNT(*) AS n FROM MemberVisitor WHERE BlogRef = :blogId AND AnonymousUserRef = :anonymousUserId", params).n>
			<cfset queryExecute("INSERT INTO MemberVisitor (BlogRef, MemberRef, AnonymousUserRef, Updated) VALUES (:blogId, :memberId, :anonymousUserId, :now)", params)>
		</cfif>
		<cfset session.galaxieMemberVisitorLinked = key>
		<cfcatch type="any"></cfcatch>
	</cftry>
</cffunction>

<cffunction name="getVisitorMembers" access="public" returntype="struct" output="false"
		hint="The members behind visitor records, for the admin's visitor screens: { anonymousUserId: { memberId, name, email, picture } }.">
	<cfargument name="anonymousUserIds" type="string" required="true" hint="A list of AnonymousUserIds.">
	<cfset var found = {}>
	<cfset var ids = "">
	<cfset var rows = "">
	<cfset var pictures = {}>
	<cfloop list="#arguments.anonymousUserIds#" index="ids">
		<cfif val(ids)><cfset found[val(ids)] = ""></cfif>
	</cfloop>
	<cfif structIsEmpty(found)>
		<cfreturn {}>
	</cfif>
	<cftry>
		<cfset ensureVisitorTable()>
		<cfset ensurePictureTable()>
		<cfset rows = queryExecute("
			SELECT v.AnonymousUserRef, m.MemberId, m.Name, m.Email, p.Picture, u.ProfilePicture
			FROM MemberVisitor v
				INNER JOIN BlogMember m ON m.MemberId = v.MemberRef
				LEFT JOIN MemberPicture p ON p.MemberRef = m.MemberId AND p.BlogRef = v.BlogRef
				LEFT JOIN Users u ON LOWER(u.Email) = LOWER(m.Email) AND u.BlogRef = v.BlogRef
			WHERE v.BlogRef = :blogId AND v.AnonymousUserRef IN (:ids)",
			{ blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" }, ids = { value = structKeyList(found), cfsqltype = "cf_sql_integer", list = true } })>
		<cfset found = {}>
		<cfloop query="rows">
			<!--- Their own picture, else the profile picture of a blog user with their email (2026-10-25). --->
			<cfset found[rows.AnonymousUserRef] = { memberId: rows.MemberId, name: len(trim(rows.Name)) ? trim(rows.Name) : rows.Email, email: rows.Email, picture: len(trim(rows.Picture ?: "")) ? rows.Picture : trim(rows.ProfilePicture ?: "") }>
		</cfloop>
		<cfreturn found>
		<cfcatch type="any"><cfreturn {}></cfcatch>
	</cftry>
</cffunction>

<!--- ********************************************************************************************************************
	Member sign-ins (2026-10-17, owner): every time a member signs in, like the admin log does for admin users - the IP address,
	the browser and how they signed in. Shown in the Member sign-ins grid (window 105). Its own small table (MemberLoginLog),
	made the first time it's needed. Deleted with the member; part of their Download my data.
********************************************************************************************************************* --->

<cffunction name="ensureLoginLogTable" access="private" returntype="void" output="false" hint="Creates the MemberLoginLog table if it isn't there yet, once per application start.">
	<cfset var updaterPath = "">
	<cfset var updater = "">
	<cfif structKeyExists(variables, "loginLogTableReady")>
		<cfreturn>
	</cfif>
	<cfset updaterPath = len(application.baseProxyUrl) ? application.baseComponentPath & ".common.cfc.DatabaseUpdater" : "common.cfc.DatabaseUpdater">
	<cfset updater = createObject("component", updaterPath).init(application.rootDirectoryPath, application.blogIniPath)>
	<cfif not len(application.databaseType ?: "")>
		<cfset application.databaseType = getProfileString(application.blogIniPath, "default", "databaseType")>
	</cfif>
	<cfset updater.createTableIfMissing("MemberLoginLog", {
		sqlServer: "CREATE TABLE MemberLoginLog (MemberLoginLogId INT IDENTITY(1,1) NOT NULL PRIMARY KEY, BlogRef INT NOT NULL, MemberRef INT NOT NULL, IpAddress NVARCHAR(64) NULL, HttpUserAgent NVARCHAR(500) NULL, Method NVARCHAR(30) NULL, Created DATETIME NOT NULL)",
		mySql: "CREATE TABLE MemberLoginLog (MemberLoginLogId INT NOT NULL AUTO_INCREMENT PRIMARY KEY, BlogRef INT NOT NULL, MemberRef INT NOT NULL, IpAddress VARCHAR(64) NULL, HttpUserAgent VARCHAR(500) NULL, Method VARCHAR(30) NULL, Created DATETIME NOT NULL) DEFAULT CHARSET=utf8mb4",
		postgre: "CREATE TABLE MemberLoginLog (MemberLoginLogId SERIAL PRIMARY KEY, BlogRef INT NOT NULL, MemberRef INT NOT NULL, IpAddress VARCHAR(64) NULL, HttpUserAgent VARCHAR(500) NULL, Method VARCHAR(30) NULL, Created TIMESTAMP NOT NULL)"
	})>
	<cfset variables.loginLogTableReady = true>
</cffunction>

<cffunction name="logSignIn" access="public" returntype="void" output="false" hint="Writes one sign-in to the log. Never stops a sign-in.">
	<cfargument name="memberId" type="numeric" required="true">
	<cfargument name="method" type="string" required="false" default="Email link" hint="How they signed in: Email link (and later Google, Facebook).">
	<cftry>
		<cfset ensureLoginLogTable()>
		<cfset queryExecute("INSERT INTO MemberLoginLog (BlogRef, MemberRef, IpAddress, HttpUserAgent, Method, Created) VALUES (:blogId, :memberId, :ip, :agent, :method, :now)",
			{ blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" }, memberId = { value = arguments.memberId, cfsqltype = "cf_sql_integer" },
			  ip = { value = left(application.blog.getIpAddress(), 64), cfsqltype = "cf_sql_varchar" }, agent = { value = left(CGI.HTTP_USER_AGENT, 500), cfsqltype = "cf_sql_varchar" },
			  method = { value = left(arguments.method, 30), cfsqltype = "cf_sql_varchar" }, now = { value = now(), cfsqltype = "cf_sql_timestamp" } })>
		<cfcatch type="any"><cflog file="galaxieMembers" type="warning" text="A member sign-in could not be logged: #cfcatch.message#"></cfcatch>
	</cftry>
</cffunction>

<cffunction name="getSignInsForAdmin" access="public" returntype="array" output="false"
		hint="Member sign-ins for the grid (window 105), newest first, the last 10000: [{ MemberId, MemberName, MemberEmail, MemberPicture, IpAddress, HttpUserAgent, Method, SignedIn (yyyy-mm-dd HH:nn) }]. Keys are quoted so they keep their case in the JSON.">
	<cfargument name="memberId" type="numeric" required="false" default="0" hint="One member's sign-ins, or 0 for everyone's.">
	<cfset var rows = "">
	<cfset var list = []>
	<cftry>
		<cfset ensureLoginLogTable()>
		<cfset ensurePictureTable()>
		<cfset rows = queryExecute("
			SELECT l.MemberRef, l.IpAddress, l.HttpUserAgent, l.Method, l.Created, m.Name, m.Email, p.Picture
			FROM MemberLoginLog l
				INNER JOIN BlogMember m ON m.MemberId = l.MemberRef
				LEFT JOIN MemberPicture p ON p.MemberRef = l.MemberRef AND p.BlogRef = l.BlogRef
			WHERE l.BlogRef = :blogId" & (arguments.memberId gt 0 ? " AND l.MemberRef = :memberId" : "") & "
			ORDER BY l.Created DESC",
			{ blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" }, memberId = { value = arguments.memberId, cfsqltype = "cf_sql_integer" } },
			{ maxrows = 10000 })>
		<cfloop query="rows">
			<cfset arrayAppend(list, {
				"MemberId": rows.MemberRef,
				"MemberName": len(trim(rows.Name)) ? trim(rows.Name) : rows.Email,
				"MemberEmail": rows.Email,
				"MemberPicture": isNull(rows.Picture) ? "" : rows.Picture,
				"IpAddress": rows.IpAddress,
				"HttpUserAgent": rows.HttpUserAgent,
				"Method": rows.Method,
				"SignedIn": isDate(rows.Created) ? dateTimeFormat(rows.Created, "yyyy-mm-dd HH:nn") : ""
			})>
		</cfloop>
		<cfcatch type="any"><cflog file="galaxieMembers" type="error" text="Member sign-ins could not be read: #cfcatch.message#"></cfcatch>
	</cftry>
	<cfreturn list>
</cffunction>

<cffunction name="setMemberStatus" access="public" returntype="boolean" output="false" hint="Blocks (signed out everywhere at once) or unblocks a member.">
	<cfargument name="memberId" type="numeric" required="true">
	<cfargument name="status" type="string" required="true">
	<cfset var entity = "">
	<cfif not listFind("active,blocked", arguments.status)>
		<cfreturn false>
	</cfif>
	<cftransaction>
		<cfset entity = entityLoadByPK("BlogMember", javacast("int", arguments.memberId))>
		<cfif isNull(entity) or entity.getBlogRef() neq application.BlogDbObj.getBlogId()>
			<cfreturn false>
		</cfif>
		<cfset entity.setStatus(arguments.status)>
		<cfset entitySave(entity)>
		<cfif arguments.status eq "blocked">
			<cfset ormExecuteQuery("DELETE FROM MemberRememberToken WHERE BlogRef = :blogId AND MemberRef = :memberId", { blogId = javacast("int", application.BlogDbObj.getBlogId()), memberId = javacast("int", arguments.memberId) })>
		</cfif>
	</cftransaction>
	<cfreturn true>
</cffunction>

<!--- ********************************************************************************************************************
	Trusted commenters (2026-11-07, owner: "auto approve posts from certain members ... we need another interface to select
	certain users"). The site owner picks members in the Trusted Commenters window (window 125); a comment from one of them is
	approved straight away, but only while they are signed in as that member - the comment form's name and email can be typed by
	anyone, the member sign-in can't (it takes the one-time link sent to their inbox). Nobody is on the list until the owner adds
	them. The list is its own table (TrustedCommenter), so a member's record is unchanged; it makes itself on first use.
********************************************************************************************************************* --->

<cffunction name="getTrustedCommenter" access="public" returntype="struct" output="false"
		hint="The signed-in member when they are on the Trusted Commenters list, otherwise an empty struct. Used when a comment is posted.">
	<cfset var member = getCurrentMember()>
	<cfif structIsEmpty(member) or not isTrustedCommenter(member.memberId)>
		<cfreturn {}>
	</cfif>
	<cfreturn member>
</cffunction>

<cffunction name="isTrustedCommenter" access="public" returntype="boolean" output="false">
	<cfargument name="memberId" type="numeric" required="true">
	<cfset var found = "">
	<cftry>
		<cfset ensureTrustedTable()>
		<cfset found = queryExecute("SELECT TrustedCommenterId FROM TrustedCommenter WHERE BlogRef = :blogId AND MemberRef = :memberId",
			{ blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" }, memberId = { value = arguments.memberId, cfsqltype = "cf_sql_integer" } })>
		<cfreturn found.recordCount gt 0>
		<cfcatch type="any">
			<cflog file="galaxieMembers" type="error" text="The Trusted Commenters list could not be read: #cfcatch.message#">
			<cfreturn false>
		</cfcatch>
	</cftry>
</cffunction>

<cffunction name="getTrustedCommenters" access="public" returntype="array" output="false"
		hint="The Trusted Commenters window's list, newest first: [{ memberId, name, email, status, added (yyyy-mm-dd), addedBy, comments }]. comments = their comments showing (approved) since they were added; a comment that only typed their email waits, so it is not counted.">
	<cfset var rows = "">
	<cfset var list = []>
	<cfset var params = { blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" } }>
	<cftry>
		<cfset ensureTrustedTable()>
		<cfset rows = queryExecute("
			SELECT t.MemberRef, t.Added, t.AddedBy, m.Name, m.Email, m.Status,
				(SELECT COUNT(*) FROM Comment c INNER JOIN Commenter r ON r.CommenterId = c.CommenterRef
				 WHERE c.BlogRef = t.BlogRef AND LOWER(r.Email) = LOWER(m.Email) AND c.DatePosted >= t.Added AND c.Approved = 1) AS CommentCount
			FROM TrustedCommenter t INNER JOIN BlogMember m ON m.MemberId = t.MemberRef
			WHERE t.BlogRef = :blogId
			ORDER BY t.Added DESC", params)>
		<cfloop query="rows">
			<cfset arrayAppend(list, {
				"memberId": rows.MemberRef,
				"name": len(trim(rows.Name)) ? trim(rows.Name) : rows.Email,
				"email": rows.Email,
				"status": len(trim(rows.Status)) ? rows.Status : "active",
				"added": isDate(rows.Added) ? dateFormat(rows.Added, "yyyy-mm-dd") : "",
				"addedBy": rows.AddedBy ?: "",
				"comments": val(rows.CommentCount)
			})>
		</cfloop>
		<cfcatch type="any"><cflog file="galaxieMembers" type="error" text="The Trusted Commenters list could not be read: #cfcatch.message#"></cfcatch>
	</cftry>
	<cfreturn list>
</cffunction>

<cffunction name="findMembersToTrust" access="public" returntype="array" output="false"
		hint="The Trusted Commenters window's Add a person search: active members who have signed in at least once (their address is confirmed by the emailed link) and aren't on the list, matching a name or email. [{ memberId, name, email }], at most 20.">
	<cfargument name="term" type="string" required="false" default="">
	<cfset var rows = "">
	<cfset var list = []>
	<!--- Not "term": Adobe ColdFusion won't compile a local variable with the same name as an argument. --->
	<cfset var searchTerm = lCase(trim(arguments.term))>
	<cftry>
		<cfset ensureTrustedTable()>
		<cfset rows = queryExecute("
			SELECT m.MemberId, m.Name, m.Email
			FROM BlogMember m
			WHERE m.BlogRef = :blogId AND m.EmailVerified = :yes AND (m.Status IS NULL OR m.Status = 'active')
				AND m.MemberId NOT IN (SELECT t.MemberRef FROM TrustedCommenter t WHERE t.BlogRef = :blogId)" &
				(len(searchTerm) ? " AND (LOWER(m.Name) LIKE :term OR LOWER(m.Email) LIKE :term)" : "") & "
			ORDER BY m.Name, m.Email",
			{ blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" }, yes = { value = 1, cfsqltype = "cf_sql_bit" },
			  term = { value = "%" & left(searchTerm, 100) & "%", cfsqltype = "cf_sql_varchar" } },
			{ maxrows = 20 })>
		<cfloop query="rows">
			<cfset arrayAppend(list, { "memberId": rows.MemberId, "name": len(trim(rows.Name)) ? trim(rows.Name) : rows.Email, "email": rows.Email })>
		</cfloop>
		<cfcatch type="any"><cflog file="galaxieMembers" type="error" text="Members could not be searched for the Trusted Commenters list: #cfcatch.message#"></cfcatch>
	</cftry>
	<cfreturn list>
</cffunction>

<cffunction name="addTrustedCommenter" access="public" returntype="struct" output="false" hint="Adds a member to the Trusted Commenters list. { success, message }">
	<cfargument name="memberId" type="numeric" required="true">
	<cfset var member = getMember(arguments.memberId)>
	<cfset var entity = "">
	<cfif structIsEmpty(member)>
		<cfreturn { success: false, message: "That member no longer exists." }>
	</cfif>
	<cfif member.status neq "active">
		<cfreturn { success: false, message: "That member is blocked. Unblock them in the Members window first." }>
	</cfif>
	<!--- Only someone whose address the sign-in link has confirmed. --->
	<cfset entity = entityLoadByPK("BlogMember", javacast("int", arguments.memberId))>
	<cfif isNull(entity) or not (isBoolean(entity.getEmailVerified() ?: false) and entity.getEmailVerified())>
		<cfreturn { success: false, message: "That member hasn't signed in yet, so their email address isn't confirmed." }>
	</cfif>
	<cfif isTrustedCommenter(arguments.memberId)>
		<cfreturn { success: true, message: "" }>
	</cfif>
	<cfset queryExecute("INSERT INTO TrustedCommenter (BlogRef, MemberRef, Added, AddedBy) VALUES (:blogId, :memberId, :now, :addedBy)",
		{ blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" }, memberId = { value = arguments.memberId, cfsqltype = "cf_sql_integer" },
		  now = { value = now(), cfsqltype = "cf_sql_timestamp" }, addedBy = { value = left(session.userName ?: "", 125), cfsqltype = "cf_sql_varchar" } })>
	<cflog file="galaxieMembers" type="information" text="Member #arguments.memberId# was added to the Trusted Commenters list by #session.userName ?: "?"#.">
	<cfreturn { success: true, message: "" }>
</cffunction>

<cffunction name="removeTrustedCommenter" access="public" returntype="boolean" output="false" hint="Takes a member off the Trusted Commenters list: their next comment waits for approval again.">
	<cfargument name="memberId" type="numeric" required="true">
	<cfset ensureTrustedTable()>
	<cfset queryExecute("DELETE FROM TrustedCommenter WHERE BlogRef = :blogId AND MemberRef = :memberId",
		{ blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" }, memberId = { value = arguments.memberId, cfsqltype = "cf_sql_integer" } })>
	<cflog file="galaxieMembers" type="information" text="Member #arguments.memberId# was taken off the Trusted Commenters list by #session.userName ?: "?"#.">
	<cfreturn true>
</cffunction>

<cffunction name="ensureTrustedTable" access="private" returntype="void" output="false" hint="Creates the TrustedCommenter table if it isn't there yet, once per application start.">
	<cfset var updaterPath = "">
	<cfset var updater = "">
	<cfif structKeyExists(variables, "trustedTableReady")>
		<cfreturn>
	</cfif>
	<cfset updaterPath = len(application.baseProxyUrl) ? application.baseComponentPath & ".common.cfc.DatabaseUpdater" : "common.cfc.DatabaseUpdater">
	<cfset updater = createObject("component", updaterPath).init(application.rootDirectoryPath, application.blogIniPath)>
	<cfif not len(application.databaseType ?: "")>
		<cfset application.databaseType = getProfileString(application.blogIniPath, "default", "databaseType")>
	</cfif>
	<cfset updater.createTableIfMissing("TrustedCommenter", {
		sqlServer: "CREATE TABLE TrustedCommenter (TrustedCommenterId INT IDENTITY(1,1) NOT NULL PRIMARY KEY, BlogRef INT NOT NULL, MemberRef INT NOT NULL, Added DATETIME NOT NULL, AddedBy NVARCHAR(125) NULL)",
		mySql: "CREATE TABLE TrustedCommenter (TrustedCommenterId INT NOT NULL AUTO_INCREMENT PRIMARY KEY, BlogRef INT NOT NULL, MemberRef INT NOT NULL, Added DATETIME NOT NULL, AddedBy VARCHAR(125) NULL) DEFAULT CHARSET=utf8mb4",
		postgre: "CREATE TABLE TrustedCommenter (TrustedCommenterId SERIAL PRIMARY KEY, BlogRef INT NOT NULL, MemberRef INT NOT NULL, Added TIMESTAMP NOT NULL, AddedBy VARCHAR(125) NULL)"
	})>
	<cfset variables.trustedTableReady = true>
</cffunction>

<!--- ********************************************************************************************************************
	Private
********************************************************************************************************************* --->

<cffunction name="startSession" access="private" returntype="void" output="false">
	<cfargument name="entity" type="any" required="true">
	<!--- A new session id on sign-in would be ideal; ColdFusion's own session rotation isn't the same on ACF and Lucee, so the
	member key is replaced instead and a fresh CSRF token issued. --->
	<cfset session.galaxieMember = { memberId: arguments.entity.getMemberId(), signedIn: now() }>
	<cfset session.galaxieMemberCsrf = newToken()>
</cffunction>

<cffunction name="endSession" access="private" returntype="void" output="false">
	<cfset structDelete(session, "galaxieMember")>
	<cfset structDelete(session, "galaxieMemberWelcome")>
	<cfset structDelete(session, "galaxieMemberCsrf")>
</cffunction>

<cffunction name="memberStruct" access="private" returntype="struct" output="false">
	<cfargument name="entity" type="any" required="true">
	<cfreturn {
		memberId: arguments.entity.getMemberId(),
		email: valueOrEmpty(arguments.entity.getEmail()),
		name: valueOrEmpty(arguments.entity.getName()),
		phone: valueOrEmpty(arguments.entity.getPhone()),
		timeZone: valueOrEmpty(arguments.entity.getTimeZone()),
		status: len(valueOrEmpty(arguments.entity.getStatus())) ? arguments.entity.getStatus() : "active",
		created: isNull(arguments.entity.getCreated()) ? "" : arguments.entity.getCreated(),
		lastSeen: isNull(arguments.entity.getLastSeen()) ? "" : arguments.entity.getLastSeen()
	}>
</cffunction>

<cffunction name="tellMember" access="public" returntype="void" output="false"
		hint="A notification for the member with this email, if there is one (2026-11-16, owner): a change on their own live-update channel, member:<id>, which only they can read (Pulse.cfc canRead) and which their open pages show (members.js). Never for a blocked member; never stops the caller.">
	<cfargument name="email" type="string" required="true">
	<cfargument name="data" type="struct" required="true">
	<cfset var member = "">
	<cftry>
		<cfif not isEnabled() or not isValid("email", trim(arguments.email))><cfreturn></cfif>
		<cfset member = findMemberByEmail(arguments.email)>
		<cfif isStruct(member) and (member.status ?: "active") neq "blocked">
			<cfset application.blog.getPulse().touch("member:" & member.memberId, arguments.data)>
			<!--- The Notification Log (window 128, 2026-11-16, owner). --->
			<cfset application.blog.getNotificationLog().addForMember(member.name ?: "", member.email ?: "", arguments.data)>
		</cfif>
		<cfcatch type="any"></cfcatch>
	</cftry>
</cffunction>

<cffunction name="findMemberByEmail" access="private" returntype="any" output="false" hint="The member struct for an address, or an empty string.">
	<cfargument name="email" type="string" required="true">
	<cfset var found = ormExecuteQuery("FROM BlogMember WHERE BlogRef = :blogId AND Email = :email", { blogId = javacast("int", application.BlogDbObj.getBlogId()), email = lCase(trim(arguments.email)) })>
	<cfreturn arrayLen(found) ? memberStruct(found[1]) : "">
</cffunction>

<cffunction name="signInLink" access="private" returntype="string" output="false"
		hint="The emailed link: the page the visitor asked from (only on this blog) with ?memberSignIn=<token>.">
	<cfargument name="token" type="string" required="true">
	<cfargument name="returnUrl" type="string" required="true">
	<cfset var base = application.blogHostUrl & "/">
	<cfset var target = trim(arguments.returnUrl)>
	<!--- Only a page on this blog; anything else (or nothing) goes to the home page. --->
	<!--- Not the admin site either (owner 11-16): members can't use it. --->
	<cfif not len(target) or left(target, len(application.blogHostUrl)) neq application.blogHostUrl or reFind("[\r\n<>""]", target)
		or reFindNoCase("^/admin([/?##]|$)", mid(target, len(application.blogHostUrl) + 1, len(target)))>
		<cfset target = base>
	</cfif>
	<!--- Drop an old sign-in or booking-return parameter, and anything after a ##. --->
	<cfset target = listFirst(target, "##")>
	<cfset target = reReplace(target, "([?&])(memberSignIn|bookingCheckout|bookingCancelled|manageBooking|payBalance)=[^&]*&?", "\1", "all")>
	<cfset target = reReplace(target, "[?&]$", "")>
	<cfreturn target & (find("?", target) ? "&" : "?") & "memberSignIn=" & arguments.token>
</cffunction>

<cffunction name="sendSignInEmail" access="private" returntype="void" output="false">
	<cfargument name="to" type="string" required="true">
	<cfargument name="link" type="string" required="true">
	<cfset var renderer = createObject("component", application.rendererComponentPath)>
	<cfset var utils = createObject("component", application.utilsComponentPath)>
	<cfset var blogTitle = application.BlogDbObj.getBlogTitle()>
	<cfset var emailBody = renderer.renderEmail(
		email = arguments.to,
		emailTitle = "Sign in to " & blogTitle,
		emailDesc = "Click the button to sign in. The link works once, for #variables.linkMinutes# minutes.",
		emailBody = "<p>If you didn't ask to sign in, you can ignore this email; nothing changes until the link is used.</p>",
		callToActionText = "Sign in",
		callToActionLink = arguments.link
	)>
	<cfset utils.mail(to = arguments.to, subject = "Your sign-in link for " & blogTitle, body = emailBody, cc = "")>
</cffunction>

<cffunction name="allowRequest" access="private" returntype="boolean" output="false" hint="False when an address or IP asked for too many sign-in emails in the last 15 minutes.">
	<cfargument name="email" type="string" required="true">
	<cfargument name="ipAddress" type="string" required="true">
	<cfset var cutoff = dateAdd("n", -15, now())>
	<cfset var key = "">
	<cfset var kept = []>
	<cfset var stamp = "">
	<cfset var allowed = true>
	<cflock name="galaxieMemberRateLimit_#application.BlogDbObj.getBlogId()#" type="exclusive" timeout="10">
		<cfif not structKeyExists(application, "memberSignInRateLimit") or not isStruct(application.memberSignInRateLimit)>
			<cfset application.memberSignInRateLimit = {}>
		</cfif>
		<!--- Forget old requests. --->
		<cfloop collection="#application.memberSignInRateLimit#" item="key">
			<cfset kept = []>
			<cfloop array="#application.memberSignInRateLimit[key]#" index="stamp">
				<cfif dateCompare(stamp, cutoff) gt 0><cfset arrayAppend(kept, stamp)></cfif>
			</cfloop>
			<cfif arrayLen(kept)><cfset application.memberSignInRateLimit[key] = kept><cfelse><cfset structDelete(application.memberSignInRateLimit, key)></cfif>
		</cfloop>
		<cfif structKeyExists(application.memberSignInRateLimit, "e:" & arguments.email) and arrayLen(application.memberSignInRateLimit["e:" & arguments.email]) gte variables.perEmailLimit>
			<cfset allowed = false>
		</cfif>
		<cfif len(arguments.ipAddress) and structKeyExists(application.memberSignInRateLimit, "i:" & arguments.ipAddress) and arrayLen(application.memberSignInRateLimit["i:" & arguments.ipAddress]) gte variables.perIpLimit>
			<cfset allowed = false>
		</cfif>
		<cfif allowed>
			<cfloop list="#'e:' & arguments.email#,#len(arguments.ipAddress) ? 'i:' & arguments.ipAddress : ''#" index="key">
				<cfif not structKeyExists(application.memberSignInRateLimit, key)><cfset application.memberSignInRateLimit[key] = []></cfif>
				<cfset arrayAppend(application.memberSignInRateLimit[key], now())>
			</cfloop>
		</cfif>
	</cflock>
	<cfreturn allowed>
</cffunction>

<cffunction name="removeOldLoginTokens" access="private" returntype="void" output="false" hint="Deletes sign-in links that expired more than a day ago. Called inside a transaction.">
	<cfset ormExecuteQuery("DELETE FROM MemberLoginToken WHERE BlogRef = :blogId AND Expires < :cutoff", { blogId = javacast("int", application.BlogDbObj.getBlogId()), cutoff = dateAdd("d", -1, now()) })>
</cffunction>

<!--- 'Keep me signed in' --->

<cffunction name="rememberCookieName" access="private" returntype="string" output="false">
	<cfreturn "galaxieMember" & application.BlogDbObj.getBlogId()>
</cffunction>

<cffunction name="setRememberCookie" access="private" returntype="void" output="false">
	<cfargument name="memberId" type="numeric" required="true">
	<cfargument name="userAgent" type="string" required="true">
	<cfset var token = newToken()>
	<cfset var days = cachedSettings().rememberDays>
	<cfset var entity = "">
	<cftransaction>
		<cfset ormExecuteQuery("DELETE FROM MemberRememberToken WHERE BlogRef = :blogId AND Expires < :now", { blogId = javacast("int", application.BlogDbObj.getBlogId()), now = now() })>
		<cfset entity = entityNew("MemberRememberToken")>
		<cfset entity.setBlogRef(javacast("int", application.BlogDbObj.getBlogId()))>
		<cfset entity.setMemberRef(javacast("int", arguments.memberId))>
		<cfset entity.setTokenHash(hashToken(token))>
		<cfset entity.setExpires(dateAdd("d", days, now()))>
		<cfset entity.setUserAgent(left(arguments.userAgent, 255))>
		<cfset entity.setCreated(now())>
		<cfset entity.setLastUsed(now())>
		<cfset entitySave(entity)>
	</cftransaction>
	<cfset writeCookie(token, days)>
</cffunction>

<cffunction name="restoreFromCookie" access="private" returntype="void" output="false">
	<cfset var token = readRememberCookie()>
	<cfset var found = []>
	<cfset var member = "">
	<cfif not len(token)>
		<cfreturn>
	</cfif>
	<cftransaction>
		<cfset found = ormExecuteQuery("FROM MemberRememberToken WHERE BlogRef = :blogId AND TokenHash = :tokenHash", { blogId = javacast("int", application.BlogDbObj.getBlogId()), tokenHash = hashToken(token) })>
		<cfif not arrayLen(found) or dateCompare(found[1].getExpires(), now()) lt 0>
			<cftransaction action="rollback"/>
			<cfset clearRememberCookie()>
			<cfreturn>
		</cfif>
		<cfset found[1].setLastUsed(now())>
		<cfset entitySave(found[1])>
		<cfset member = entityLoadByPK("BlogMember", javacast("int", found[1].getMemberRef()))>
		<cfif isNull(member) or valueOrEmpty(member.getStatus()) eq "blocked">
			<cftransaction action="rollback"/>
			<cfset clearRememberCookie()>
			<cfreturn>
		</cfif>
		<cfset member.setLastSeen(now())>
		<cfset entitySave(member)>
	</cftransaction>
	<cfset startSession(member)>
</cffunction>

<cffunction name="readRememberCookie" access="private" returntype="string" output="false">
	<cfset var value = structKeyExists(cookie, rememberCookieName()) ? cookie[rememberCookieName()] : "">
	<cfreturn reFind("^[a-f0-9]{64}$", value) ? value : "">
</cffunction>

<cffunction name="writeCookie" access="private" returntype="void" output="false" hint="Written as a raw Set-Cookie header so HttpOnly, Secure and SameSite are the same on ACF and Lucee.">
	<cfargument name="value" type="string" required="true">
	<cfargument name="days" type="numeric" required="true">
	<cfset var path = len(application.baseUrl) ? application.baseUrl & "/" : "/">
	<cfset var expires = dateAdd("d", arguments.days, dateConvert("local2utc", now()))>
	<cfset var secure = left(application.blogHostUrl, 8) eq "https://" ? "; Secure" : "">
	<cfheader name="Set-Cookie" value="#rememberCookieName()#=#arguments.value#; Path=#path#; Expires=#dateFormat(expires, 'ddd, dd mmm yyyy')# #timeFormat(expires, 'HH:mm:ss')# GMT; Max-Age=#arguments.days * 86400#; HttpOnly; SameSite=Lax#secure#">
</cffunction>

<cffunction name="clearRememberCookie" access="private" returntype="void" output="false">
	<cfset var path = len(application.baseUrl) ? application.baseUrl & "/" : "/">
	<cfif structKeyExists(cookie, rememberCookieName())>
		<cfheader name="Set-Cookie" value="#rememberCookieName()#=; Path=#path#; Expires=Thu, 01 Jan 1970 00:00:00 GMT; Max-Age=0; HttpOnly; SameSite=Lax">
	</cfif>
</cffunction>

<!--- Helpers --->

<cffunction name="newToken" access="private" returntype="string" output="false" hint="64 hex characters (256 bits) from the platform's secure random generator.">
	<cfset var bytes = createObject("java", "java.security.SecureRandom").init()>
	<cfset var raw = javacast("byte[]", listToArray(repeatString("0,", 32)))>
	<cfset bytes.nextBytes(raw)>
	<cfreturn lCase(binaryEncode(raw, "hex"))>
</cffunction>

<cffunction name="hashToken" access="private" returntype="string" output="false">
	<cfargument name="token" type="string" required="true">
	<cfreturn lCase(hash(arguments.token, "SHA-256", "UTF-8"))>
</cffunction>

<cffunction name="isValidTimeZone" access="private" returntype="boolean" output="false">
	<cfargument name="zone" type="string" required="true">
	<cftry>
		<cfset createObject("java", "java.time.ZoneId").of(arguments.zone)>
		<cfreturn reFind("^[A-Za-z]+(/[A-Za-z0-9_+\-]+)+$", arguments.zone) gt 0 or arguments.zone eq "UTC">
		<cfcatch type="any"><cfreturn false></cfcatch>
	</cftry>
</cffunction>

<cffunction name="cachedSettings" access="private" returntype="struct" output="false" hint="getSettings(), kept until the next save - read on every page view by the members script.">
	<cfif not structKeyExists(variables.settingsCache, "enabled")>
		<!--- Every page asks whether member accounts are on, so this must never break a page: until the member tables exist
		(files uploaded before the database update has run, or before an ORM reload), member accounts are simply off. Not
		cached in that case, so they work as soon as the tables are there. --->
		<cftry>
			<cfset variables.settingsCache = getSettings()>
			<cfcatch type="any">
				<cfreturn { enabled: false, rememberDays: 30 }>
			</cfcatch>
		</cftry>
	</cfif>
	<cfreturn variables.settingsCache>
</cffunction>

<cffunction name="loadSettingsEntity" access="private" returntype="any" output="false" hint="This blog's MemberSetting row, or null.">
	<cfset var found = ormExecuteQuery("FROM MemberSetting WHERE BlogRef = :blogId ORDER BY MemberSettingId", { blogId = javacast("int", application.BlogDbObj.getBlogId()) })>
	<cfif arrayLen(found)>
		<cfreturn found[1]>
	</cfif>
</cffunction>

<cffunction name="valueOrEmpty" access="private" returntype="string" output="false"
		hint="A property value, or an empty string when it is NULL (rows from before a column existed).">
	<cfargument name="value" required="false">
	<cfif isNull(arguments.value)>
		<cfreturn "">
	</cfif>
	<cfreturn arguments.value>
</cffunction>

<cffunction name="isTrue" access="private" returntype="boolean" output="false" hint="A boolean property, with a default for NULL.">
	<cfargument name="value" required="false">
	<cfargument name="defaultValue" type="boolean" required="false" default="false">
	<cfif isNull(arguments.value) or not isBoolean(arguments.value)>
		<cfreturn arguments.defaultValue>
	</cfif>
	<cfreturn arguments.value>
</cffunction>

</cfcomponent>
