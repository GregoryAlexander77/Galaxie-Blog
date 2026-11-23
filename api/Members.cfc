<cfcomponent displayName="Members" extends="ApiBase" output="false" hint="Member accounts: signing in and out, profiles, passkeys, member groups and their rules, people cards, and the admin windows for members. Called by the browser (2026-11-22, split out of ProxyController.cfc).">


	<!--- ****************************************************************************************************************
		Member accounts (2026-10-15): visitors sign in with a one-time emailed link. See models/Members.cfc and
		assets/js/members.js. A member is never an admin user: none of these calls touch the admin login.
	***************************************************************************************************************** --->

	<cffunction name="memberStatus" access="remote" returnformat="json" output="false"
			hint="Whether member accounts are on, and who is signed in. Called by members.js on each page (pages are cached, so nothing member-specific is in the page itself).">
		<cfset var response = { "enabled": application.members.isEnabled(), "signedIn": false, "member": {}, "csrf": "" }>
		<cfset var member = {}>
		<cfif response.enabled>
			<cfset member = application.members.getCurrentMember()>
			<cfif not structIsEmpty(member)>
				<cfset response[ "signedIn" ] = true>
				<cfset response[ "member" ] = memberForBrowser(member)>
				<!--- Their own details for "Insert member detail" (step 6): members.js puts them in the page as text. Only these. --->
				<cfset response[ "details" ] = { "name": member.name ?: "", "email": member.email ?: "" }>
				<cftry>
					<cfloop array="#application.members.getDetails(member.memberId)#" index="local.oneDetail">
						<cfif listFindNoCase("firstName,lastName,organization,department,jobTitle,office", local.oneDetail.name)>
							<cfset response.details[local.oneDetail.name] = local.oneDetail.value>
						</cfif>
					</cfloop>
					<cfcatch type="any"></cfcatch>
				</cftry>
				<!--- A first name from the profile when no sign-in gave one. --->
				<cfif not len(response.details.firstName ?: "") and len(trim(member.name ?: ""))>
					<cfset response.details[ "firstName" ] = listFirst(trim(member.name), " ")>
				</cfif>
				<cfset response[ "csrf" ] = application.members.getCsrfToken()>
				<!--- Their own notifications channel (2026-11-16): members.js listens on it while Live Updates is on. Only they can read it (Pulse.cfc). --->
				<cfset response[ "channel" ] = "member:" & member.memberId>
				<!--- Once, right after a sign-in with Google, Microsoft... (Members.cfc signInWithAccount, 2026-11-16): members.js shows it. --->
				<cfif structKeyExists(session, "galaxieMemberWelcome")>
					<cfset structDelete(session, "galaxieMemberWelcome")>
					<cfset response[ "welcome" ] = true>
				</cfif>
			<cfelse>
				<!--- The Continue with Google (etc.) buttons for the sign-in box: only the services that are on (2026-11-15). --->
				<cftry>
					<cfset response[ "accounts" ] = createObject("component", application.modelsComponentPath & ".MemberSignIn").init().getButtons()>
					<cfcatch type="any">
						<cfset response[ "accounts" ] = []>
					</cfcatch>
				</cftry>
			</cfif>
		</cfif>
		<cfheader name="Cache-Control" value="no-store">
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="memberRequestSignIn" access="remote" returnformat="json" output="false"
			hint="Emails a one-time sign-in link to the address given.">
		<cfargument name="email" type="string" required="false" default="">
		<cfargument name="returnUrl" type="string" required="false" default="">
		<cfargument name="website" type="string" required="false" default="" hint="The hidden field only bots fill in.">
		<cfset var result = {}>
		<cfset var response = { "success": false, "message": "" }>
		<cfif len(arguments.website)>
			<!--- A bot: the same reply a person gets, and nothing sent. --->
			<cfset response = { "success": true, "message": "If that address can be used here, a sign-in link is on its way." }>
		<cfelse>
			<cfset result = application.members.requestSignIn(email = arguments.email, returnUrl = arguments.returnUrl, ipAddress = cgi.remote_addr)>
			<cfset response = { "success": result.success, "message": result.message }>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="memberCompleteSignIn" access="remote" returnformat="json" output="false"
			hint="Uses the token from an emailed sign-in link. Only by POST, from the page the link opens (after the visitor clicks Sign in), so a mail scanner opening the link can't use it up.">
		<cfargument name="token" type="string" required="false" default="">
		<cfargument name="remember" required="false" default="false">
		<cfset var result = {}>
		<cfset var response = { "success": false, "message": "This sign-in link has expired or was already used. Please ask for a new one.", "member": {}, "csrf": "" }>
		<cfif cgi.request_method eq "POST">
			<cfset result = application.members.completeSignIn(token = trim(arguments.token), remember = isBoolean(arguments.remember) and arguments.remember, userAgent = cgi.http_user_agent)>
			<cfset response[ "success" ] = result.success>
			<cfset response[ "message" ] = result.message>
			<cfif result.success>
				<cfset response[ "member" ] = memberForBrowser(result.member)>
				<cfset response[ "csrf" ] = application.members.getCsrfToken()>
			</cfif>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="memberSaveProfile" access="remote" returnformat="json" output="false" hint="The signed-in member's name, phone and time zone.">
		<cfargument name="csrf" type="string" required="false" default="">
		<cfargument name="name" type="string" required="false" default="">
		<cfargument name="phone" type="string" required="false" default="">
		<cfargument name="timeZone" type="string" required="false" default="">
		<cfset var result = {}>
		<cfset var response = { "success": false, "errors": [ "Please sign in again." ], "member": {} }>
		<cfif cgi.request_method eq "POST" and application.members.checkCsrfToken(arguments.csrf)>
			<cfset result = application.members.saveProfile(name = arguments.name, phone = arguments.phone, timeZone = arguments.timeZone)>
			<cfset response = { "success": result.success, "errors": result.errors, "member": result.success ? memberForBrowser(result.member) : {} }>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="memberSignOut" access="remote" returnformat="json" output="false" hint="Signs the member out of this browser, or everywhere.">
		<cfargument name="csrf" type="string" required="false" default="">
		<cfargument name="everywhere" required="false" default="false">
		<cfset var response = { "success": false }>
		<cfif cgi.request_method eq "POST" and application.members.checkCsrfToken(arguments.csrf)>
			<cfset application.members.signOut(everywhere = isBoolean(arguments.everywhere) and arguments.everywhere)>
			<cfset response[ "success" ] = true>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="memberAccount" access="remote" returnformat="json" output="false"
			hint="What the My account window lists: the member's bookings, form sign-ups and email subscriptions.">
		<cfargument name="csrf" type="string" required="false" default="">
		<cfset var member = {}>
		<cfset var response = { "success": false, "bookings": [], "signups": [], "subscriptions": {} }>
		<cfif cgi.request_method eq "POST" and application.members.checkCsrfToken(arguments.csrf)>
			<cfset member = application.members.getCurrentMember()>
			<cfif not structIsEmpty(member)>
				<cfset response = {
					"success": true,
					"bookings": application.members.getAccountBookings(member),
					"signups": application.members.getAccountSignups(member),
					"subscriptions": application.members.getAccountSubscriptions(member),
					<!--- Shop orders (2026-10-21): paid orders and the download links that still work. --->
					"orders": structKeyExists(application, "shop") ? application.shop.getMemberOrders(member) : [],
					<!--- Signed in with (2026-11-15): the Google, Microsoft... accounts they can unlink. --->
					"linkedAccounts": application.members.getLinkedAccounts(member.memberId),
					<!--- Passkeys (2026-11-19, members-only step 9): the ones they added, each with Remove. --->
					"passkeys": application.members.passkeys().listFor("member", member.memberId)
				}>
			</cfif>
		</cfif>
		<cfheader name="Cache-Control" value="no-store">
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="memberUnlinkAccount" access="remote" returnformat="json" output="false" hint="My account (2026-11-15): the signed-in member unlinks one of the accounts they sign in with (google, microsoft, github, oidc).">
		<cfargument name="csrf" type="string" required="false" default="">
		<cfargument name="provider" type="string" required="false" default="">
		<cfset var response = { "success": false }>
		<cfif cgi.request_method eq "POST" and application.members.checkCsrfToken(arguments.csrf)>
			<cfset response[ "success" ] = application.members.unlinkAccount(lCase(trim(arguments.provider)))>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="memberSetNewPostEmails" access="remote" returnformat="json" output="false" hint="Turns the signed-in member's new-post emails on or off.">
		<cfargument name="csrf" type="string" required="false" default="">
		<cfargument name="on" required="false" default="false">
		<cfset var response = { "success": false }>
		<cfif cgi.request_method eq "POST" and application.members.checkCsrfToken(arguments.csrf)>
			<cfset response[ "success" ] = application.members.setNewPostEmails(isBoolean(arguments.on) and arguments.on)>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="memberStopFollowingPost" access="remote" returnformat="json" output="false" hint="Stops the signed-in member's new-comment emails for one post.">
		<cfargument name="csrf" type="string" required="false" default="">
		<cfargument name="postId" required="false" default="0">
		<cfset var response = { "success": false }>
		<cfif cgi.request_method eq "POST" and application.members.checkCsrfToken(arguments.csrf) and isValid("integer", arguments.postId)>
			<cfset response[ "success" ] = application.members.stopFollowingPost(arguments.postId)>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="memberExportData" access="remote" returnformat="plain" output="false"
			hint="Download my data: everything the blog keeps about the signed-in member, as a JSON file.">
		<cfargument name="csrf" type="string" required="false" default="">
		<cfset var member = {}>
		<cfset var fileName = "">
		<cfif cgi.request_method neq "POST" or not application.members.checkCsrfToken(arguments.csrf)>
			<cfheader statuscode="403">
			<cfreturn "">
		</cfif>
		<cfset member = application.members.getCurrentMember()>
		<cfif structIsEmpty(member)>
			<cfheader statuscode="403">
			<cfreturn "">
		</cfif>
		<cfset fileName = "my-data-" & reReplace(lCase(application.BlogDbObj.getBlogTitle()), "[^a-z0-9]+", "-", "all") & "-" & dateFormat(now(), "yyyy-mm-dd") & ".json">
		<cfheader name="Content-Disposition" value='attachment; filename="#fileName#"'>
		<cfheader name="Cache-Control" value="no-store">
		<cfcontent type="application/json; charset=utf-8">
		<cfreturn serializeJSON(application.members.exportData(member))>
	</cffunction>

	<cffunction name="adminDeletePerson" access="remote" returnformat="json" output="false"
			hint="Delete everything about one person in Members (admin, window 98, 2026-10-17) - Members.cfc adminDeletePerson. Returns { success, blockers[] }: when something stops it (an upcoming booking or event place, or an event they host), nothing is deleted and blockers says what to do first.">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="email" type="string" required="false" default="">
		<cfset var response = { "success": false, "blockers": [] }>
		<cfset var outcome = {}>
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<cfset secureFunction('EditUser')>
		<cfif application.Udf.isLoggedIn()>
			<cfset outcome = application.members.adminDeletePerson(arguments.email)>
			<cfset response[ "success" ] = outcome.success>
			<cfset response[ "blockers" ] = outcome.blockers>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="getMemberSignInsForGrid" access="remote" returnformat="json" output="false"
			hint="The Member sign-ins grid (window 105, 2026-10-17), Kendo or jsGrid: every time a member signed in (Members.cfc getSignInsForAdmin).">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="gridType" required="no" default="kendo" hint="Either kendo or jsGrid">
		<cfargument name="memberId" required="no" default="0" hint="One member's sign-ins, or 0 for everyone's.">
		<!--- Not used for filtering (the grid filters client-side) - declared so jsGrid's field-based filter query params don't trip strict argument matching. --->
		<cfargument name="memberName" required="no" default="">
		<cfargument name="ipAddress" required="no" default="">
		<cfargument name="httpUserAgent" required="no" default="">
		<cfargument name="method" required="no" default="">
		<cfargument name="signedIn" required="no" default="">
		<cfset var jsonString = "">
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfif application.serverProduct eq 'Lucee'><cfreturn "Invalid token"><cfelse><cfreturn serializeJSON("Invalid token")></cfif>
		</cfif>
		<cfset secureFunction('EditUser')>
		<cfinvoke component="#jsonArray#" method="convertHqlQuery2JsonStruct" returnvariable="jsonString">
			<cfinvokeargument name="hqlQueryObj" value="#application.members.getSignInsForAdmin(isValid('integer', arguments.memberId) ? val(arguments.memberId) : 0)#">
			<cfinvokeargument name="includeTotal" value="false">
			<cfinvokeargument name="overRideTotal" value="false">
			<cfinvokeargument name="newTotal" value="">
			<cfif arguments.gridType eq 'jsGrid'>
				<cfinvokeargument name="includeDataHandle" value="true">
				<cfinvokeargument name="dataHandleName" value="data">
			<cfelse>
				<cfinvokeargument name="includeDataHandle" value="false">
				<cfinvokeargument name="dataHandleName" value="">
			</cfif>
			<cfif application.serverProduct eq 'Lucee'>
				<cfinvokeargument name="serializeData" value="false">
			</cfif>
		</cfinvoke>
		<cfreturn jsonString>
	</cffunction>

	<cffunction name="adminExportPersonData" access="remote" returnformat="plain" output="false"
			hint="Download their data (admin, window 98, 2026-10-17): everything the blog keeps about one person in the Members list, found by email address, as a JSON file - the same file a member gets from Download my data, and it works for people without an account.">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="email" type="string" required="false" default="">
		<cfset var person = {}>
		<cfset var fileName = "">
		<cfif cgi.request_method neq "POST" or not verifyCsrfToken(arguments.csrfToken)>
			<cfheader statuscode="403">
			<cfreturn "">
		</cfif>
		<cfset secureFunction('EditUser')>
		<cfif not application.Udf.isLoggedIn()>
			<cfheader statuscode="403">
			<cfreturn "">
		</cfif>
		<cfset person = application.members.getPersonForAdmin(arguments.email)>
		<cfif structIsEmpty(person)>
			<cfheader statuscode="404">
			<cfreturn "">
		</cfif>
		<cfset fileName = "data-" & reReplace(lCase(person.email), "[^a-z0-9]+", "-", "all") & "-" & dateFormat(now(), "yyyy-mm-dd") & ".json">
		<cfheader name="Content-Disposition" value='attachment; filename="#fileName#"'>
		<cfheader name="Cache-Control" value="no-store">
		<cfcontent type="application/json; charset=utf-8">
		<cfreturn serializeJSON(application.members.exportData(person.member))>
	</cffunction>

	<cffunction name="memberAccountDeleteInfo" access="remote" returnformat="json" output="false" hint="What the delete-account window needs to say: how many upcoming bookings are still on.">
		<cfargument name="csrf" type="string" required="false" default="">
		<cfset var member = {}>
		<cfset var response = { "success": false, "upcomingBookings": 0 }>
		<cfif cgi.request_method eq "POST" and application.members.checkCsrfToken(arguments.csrf)>
			<cfset member = application.members.getCurrentMember()>
			<cfif not structIsEmpty(member)>
				<cfset response = { "success": true, "upcomingBookings": application.members.countUpcomingBookings(member) }>
			</cfif>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="memberDeleteAccount" access="remote" returnformat="json" output="false" hint="Deletes the signed-in member's account (they type their email address to confirm).">
		<cfargument name="csrf" type="string" required="false" default="">
		<cfargument name="confirmEmail" type="string" required="false" default="">
		<cfargument name="stopEmails" required="false" default="true">
		<cfset var result = {}>
		<cfset var response = { "success": false, "message": "Please sign in again." }>
		<cfif cgi.request_method eq "POST" and application.members.checkCsrfToken(arguments.csrf)>
			<cfset result = application.members.deleteAccount(confirmEmail = arguments.confirmEmail, stopEmails = isBoolean(arguments.stopEmails) and arguments.stopEmails)>
			<cfset response = { "success": result.success, "message": result.message }>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="getMembersForGrid" access="remote" returnformat="json" output="false" hint="Every member, for the admin Members window.">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfset var response = { "members": [] }>
		<cfset var member = "">
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<cfset secureFunction('EditUser')>
		<cfif application.Udf.isLoggedIn()>
			<cfloop array="#application.members.getMembersForAdmin()#" index="member">
				<cfset arrayAppend(response.members, {
					"memberId": member.memberId, "email": member.email, "name": member.name, "phone": member.phone, "status": member.status,
					"created": isDate(member.created) ? dateTimeFormat(member.created, "yyyy-mm-dd HH:nn") : "",
					"lastSeen": isDate(member.lastSeen) ? dateTimeFormat(member.lastSeen, "yyyy-mm-dd HH:nn") : ""
				})>
			</cfloop>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<!--- Member Groups (window 132, 2026-11-19, members-only step 3): admin actions. EditUser, as for blocking a member. --->
	<cffunction name="memberGroupsAdminCheck" access="private" returntype="boolean" output="false">
		<cfargument name="csrfToken" type="string" required="true">
		<cfif not verifyCsrfToken(arguments.csrfToken)><cfreturn false></cfif>
		<cfset secureFunction('EditUser')>
		<cfreturn application.Udf.isLoggedIn() and structKeyExists(application, "memberGroups")>
	</cffunction>

	<cffunction name="flushGroupPosts" access="private" returntype="void" output="false" hint="The cached pages of the posts limited to a group: their members card names it.">
		<cfargument name="posts" type="array" required="true">
		<cfset var thisPost = "">
		<cfloop array="#arguments.posts#" index="thisPost">
			<cftry><cfset application.blog.flushGalaxieCache(type = "post", postId = thisPost.postId)><cfcatch type="any"></cfcatch></cftry>
		</cfloop>
	</cffunction>

	<cffunction name="saveMemberGroup" access="remote" returnformat="json" output="false" hint="Adds a member group (groupId 0) or renames one.">
		<cfargument name="csrfToken" type="string" required="false" default="">
		<cfargument name="groupId" required="false" default="0">
		<cfargument name="name" type="string" required="false" default="">
		<cfargument name="description" type="string" required="false" default="">
		<cfset var response = { "success": false, "message": "" }>
		<cfif memberGroupsAdminCheck(arguments.csrfToken) and isNumeric(arguments.groupId)>
			<cfset local.saved = application.memberGroups.saveGroup(val(arguments.groupId), arguments.name, arguments.description)>
			<cfset response = { "success": local.saved.success, "message": local.saved.message, "groupId": local.saved.groupId }>
			<cfif local.saved.success and val(arguments.groupId) gt 0>
				<cfset flushGroupPosts(application.memberGroups.getPostsForGroup(val(arguments.groupId)))>
			</cfif>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="deleteMemberGroup" access="remote" returnformat="json" output="false" hint="Deletes a member group and who was in it.">
		<cfargument name="csrfToken" type="string" required="false" default="">
		<cfargument name="groupId" required="false" default="0">
		<cfset var response = { "success": false, "message": "" }>
		<cfif memberGroupsAdminCheck(arguments.csrfToken) and isNumeric(arguments.groupId)>
			<cfset local.deleted = application.memberGroups.deleteGroup(val(arguments.groupId))>
			<cfset flushGroupPosts(local.deleted.posts)>
			<cfset response.success = true>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="addMemberToGroup" access="remote" returnformat="json" output="false" hint="Puts a member in a group by hand, with an optional end date.">
		<cfargument name="csrfToken" type="string" required="false" default="">
		<cfargument name="groupId" required="false" default="0">
		<cfargument name="memberId" required="false" default="0">
		<cfargument name="until" type="string" required="false" default="">
		<cfset var response = { "success": false, "message": "" }>
		<cfif memberGroupsAdminCheck(arguments.csrfToken) and isNumeric(arguments.groupId) and isNumeric(arguments.memberId)>
			<cfset local.until = reFind("^\d{4}-\d{2}-\d{2}$", arguments.until) ? parseDateTime(arguments.until & " 23:59:59") : "">
			<cfset local.added = application.memberGroups.addMember(groupId = val(arguments.groupId), memberId = val(arguments.memberId), source = "hand",
				sourceDetail = "by " & (session.userName ?: "an admin"), until = local.until)>
			<cfset response = { "success": local.added.success, "message": local.added.message }>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="saveGroupRule" access="remote" returnformat="json" output="false" hint="Adds a rule to a member group (step 4), then checks every member against the rules.">
		<cfargument name="csrfToken" type="string" required="false" default="">
		<cfargument name="groupId" required="false" default="0">
		<cfargument name="conditions" type="string" required="false" default="[]" hint="JSON: [{ detail, operator, value }].">
		<cfset var response = { "success": false, "message": "" }>
		<cfif memberGroupsAdminCheck(arguments.csrfToken) and isNumeric(arguments.groupId)>
			<cfset local.saved = application.memberGroups.saveRule(val(arguments.groupId), isJSON(arguments.conditions) ? deserializeJSON(arguments.conditions) : [])>
			<cfset response = { "success": local.saved.success, "message": local.saved.message }>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="deleteGroupRule" access="remote" returnformat="json" output="false" hint="Deletes a group rule (step 4); people it alone put in the group come out.">
		<cfargument name="csrfToken" type="string" required="false" default="">
		<cfargument name="ruleId" required="false" default="0">
		<cfset var response = { "success": false, "message": "" }>
		<cfif memberGroupsAdminCheck(arguments.csrfToken) and isNumeric(arguments.ruleId)>
			<cfset response.success = application.memberGroups.deleteRule(val(arguments.ruleId))>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="removeGroupMembership" access="remote" returnformat="json" output="false" hint="Takes out one way a member is in a group.">
		<cfargument name="csrfToken" type="string" required="false" default="">
		<cfargument name="rowId" required="false" default="0">
		<cfset var response = { "success": false, "message": "" }>
		<cfif memberGroupsAdminCheck(arguments.csrfToken) and isNumeric(arguments.rowId)>
			<cfset response.success = application.memberGroups.removeMembership(val(arguments.rowId))>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<!--- Passkeys for members (2026-11-19, owner, members-only step 9): Passkeys.cfc does the checks. --->
	<cffunction name="memberPasskeyOptions" access="remote" returnformat="json" output="false" hint="What the browser needs to add a passkey (register: signed in) or to sign in with one (signin).">
		<cfargument name="purpose" type="string" required="false" default="signin">
		<cfargument name="csrf" type="string" required="false" default="">
		<cfset var response = { "success": false, "message": "" }>
		<cfset var member = {}>
		<cftry>
			<cfif cgi.request_method eq "POST" and structKeyExists(application, "members") and application.members.isEnabled()>
				<cfif arguments.purpose eq "register">
					<cfset member = application.members.getCurrentMember()>
					<cfif not structIsEmpty(member) and application.members.checkCsrfToken(arguments.csrf)>
						<cfset response = { "success": true, "options": application.members.passkeys().registrationOptions("member", member.memberId, member.email, len(member.name) ? member.name : member.email) }>
					</cfif>
				<cfelse>
					<cfset response = { "success": true, "options": application.members.passkeys().signInOptions("member") }>
				</cfif>
			</cfif>
			<cfcatch type="any"><cfset response = { "success": false, "message": cfcatch.message }></cfcatch>
		</cftry>
		<cfheader name="Cache-Control" value="no-store">
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="memberPasskeyRegister" access="remote" returnformat="json" output="false" hint="Keeps a passkey the signed-in member just made.">
		<cfargument name="csrf" type="string" required="false" default="">
		<cfargument name="credential" type="string" required="false" default="{}" hint="JSON: id, clientDataJSON, authenticatorData, publicKey, publicKeyAlgorithm (base64url).">
		<cfset var response = { "success": false, "message": "Please sign in again." }>
		<cfset var member = {}>
		<cfif cgi.request_method eq "POST" and structKeyExists(application, "members") and application.members.checkCsrfToken(arguments.csrf)>
			<cfset member = application.members.getCurrentMember()>
			<cfif not structIsEmpty(member) and isJSON(arguments.credential) and isStruct(deserializeJSON(arguments.credential))>
				<cfset local.registered = application.members.passkeys().register("member", member.memberId, deserializeJSON(arguments.credential), application.members.passkeys().nameFromUserAgent(cgi.http_user_agent))>
				<!--- Quoted keys, so the browser gets success and message in lower case. --->
				<cfset response = { "success": local.registered.success, "message": local.registered.message }>
			</cfif>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="memberPasskeySignIn" access="remote" returnformat="json" output="false" hint="Signs a member in with a passkey.">
		<cfargument name="credential" type="string" required="false" default="{}" hint="JSON: id, clientDataJSON, authenticatorData, signature (base64url).">
		<cfargument name="remember" required="false" default="false">
		<cfset var response = { "success": false, "message": "That passkey couldn't sign you in." }>
		<cfif cgi.request_method eq "POST" and structKeyExists(application, "members") and isJSON(arguments.credential) and isStruct(deserializeJSON(arguments.credential))>
			<cfset local.signedIn = application.members.signInWithPasskey(deserializeJSON(arguments.credential), isBoolean(arguments.remember) and arguments.remember, cgi.http_user_agent)>
			<cfset response = { "success": local.signedIn.success, "message": local.signedIn.message }>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="memberPasskeyRemove" access="remote" returnformat="json" output="false" hint="Removes one of the signed-in member's passkeys.">
		<cfargument name="csrf" type="string" required="false" default="">
		<cfargument name="passkeyId" required="false" default="0">
		<cfset var response = { "success": false }>
		<cfset var member = {}>
		<cfif cgi.request_method eq "POST" and structKeyExists(application, "members") and application.members.checkCsrfToken(arguments.csrf) and isNumeric(arguments.passkeyId)>
			<cfset member = application.members.getCurrentMember()>
			<cfif not structIsEmpty(member)>
				<cfset response.success = application.members.passkeys().remove("member", member.memberId, val(arguments.passkeyId))>
			</cfif>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="requestPostAccess" access="remote" returnformat="json" output="false"
			hint="Ask for access (2026-11-19, members-only step 3): a signed-in member who can't read a group's post tells the admins (Notification Log, kind accessRequest). Once per post per visit.">
		<cfargument name="postId" required="false" default="0">
		<cfargument name="csrf" type="string" required="false" default="">
		<cfset var response = { "success": false, "message": "" }>
		<cfset var member = {}>
		<cfset var post = []>
		<cfif cgi.request_method eq "POST" and isNumeric(arguments.postId) and structKeyExists(application, "members") and application.members.checkCsrfToken(arguments.csrf)>
			<cfset member = application.members.getCurrentMember()>
			<cfif structIsEmpty(member)>
				<cfset response.message = "Please sign in first.">
			<cfelse>
				<cfset post = application.blog.posts.getPostByPostId(val(arguments.postId), false, false)>
				<cfif arrayLen(post) and len(trim(post[1]["ReadAccess"] ?: "")) and not application.members.canReadPost(post[1]["ReadAccess"])>
					<cfparam name="session.galaxieAccessRequests" default="#{}#">
					<cfif not structKeyExists(session.galaxieAccessRequests, val(arguments.postId))>
						<cfset session.galaxieAccessRequests[val(arguments.postId)] = now()>
						<cfset application.blog.visitors.adminActivity({ "kind": "accessRequest", "postTitle": post[1]["Title"], "name": member.name ?: "", "email": member.email ?: "" })>
					</cfif>
					<cfset response.success = true>
				<cfelse>
					<cfset response.message = "There's nothing to ask for here.">
				</cfif>
			</cfif>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="setMemberStatus" access="remote" returnformat="json" output="false" hint="Blocks or unblocks a member (admin).">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="memberId" required="false" default="0">
		<cfargument name="status" type="string" required="false" default="">
		<cfset var response = { "success": false }>
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<cfset secureFunction('EditUser')>
		<cfif application.Udf.isLoggedIn() and isNumeric(arguments.memberId)>
			<cfset response[ "success" ] = application.members.setMemberStatus(val(arguments.memberId), arguments.status)>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="adminDeleteMember" access="remote" returnformat="json" output="false" hint="Deletes a member (admin, Members window).">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="memberId" required="false" default="0">
		<cfargument name="stopEmails" required="false" default="false">
		<cfset var response = { "success": false }>
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<cfset secureFunction('EditUser')>
		<cfif application.Udf.isLoggedIn() and isValid("integer", arguments.memberId)>
			<cfset response[ "success" ] = application.members.adminDeleteMember(val(arguments.memberId), isBoolean(arguments.stopEmails) and arguments.stopEmails)>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<!--- ***************************************************************************************************************
		People cards (2026-10-16) - see models/People.cfc. Guest cards are managed with the EditUser capability, like
		users; the author card window on the site (includes/windows/personCard.cfm) sends messages with sendPersonMessage.
	***************************************************************************************************************** --->

	<cffunction name="savePersonCard" access="remote" returnformat="json" output="false" hint="Adds or updates a guest card (window 103).">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="personJson" type="string" default="{}" required="false" hint="JSON: personCardId, displayName, email, website, profilePicture, biography, facebookUrl, linkedInUrl, instagramUrl, twitterUrl, active.">
		<cfset var response = { "success": false, "errorMessage": "", "ref": "", "name": "" }>
		<cfset var data = {}>
		<cfset var result = {}>
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<cfset secureFunction('EditUser')>
		<cfif application.Udf.isLoggedIn()>
			<cftry>
				<cfset data = deserializeJson(arguments.personJson)>
				<cfif not isStruct(data)><cfset data = {}></cfif>
				<cfset result = application.events.getPeople().saveGuest(data)>
				<cfset response[ "success" ] = result.success>
				<cfset response[ "errorMessage" ] = arrayToList(result.errors, "<br/>")>
				<cfset response[ "ref" ] = result.ref>
				<cfset response[ "name" ] = structKeyExists(data, "displayName") ? trim(data.displayName) : "">
				<!--- A card's name shows on cached event pages: the posts it hosts, and the listings. --->
				<cfif result.success><cfset application.events.flushEventPosts(len(result.ref) ? application.events.getPostIdsForPerson(result.ref) : [])></cfif>
				<cfcatch type="any">
					<cfset response[ "errorMessage" ] = "The card could not be saved: " & cfcatch.message>
				</cfcatch>
			</cftry>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="uploadGuestPicture" access="remote" returnformat="json" output="false"
			hint="A guest card's picture (window 103, 2026-10-16): saved to /images/photo/guest/ under a random name, so uploads never replace each other. JPG, PNG, GIF or WebP up to 5 MB, and it has to be a real image. Returns { success, url, errorMessage }; the editor puts the url in its Picture field.">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="guestPicture" required="false" default="" hint="The uploaded file's form field (read with cffile upload).">
		<cfset var response = { "success": false, "url": "", "errorMessage": "" }>
		<cfset var folder = expandPath(application.baseUrl & "/images/photo/guest/")>
		<cfset var uploaded = {}>
		<cfset var tempFile = "">
		<cfset var extension = "">
		<cfset var fileName = "">
		<cfset var onWindows = findNoCase("windows", server.os.name) gt 0>
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<cfset secureFunction('EditUser')>
		<cfif application.Udf.isLoggedIn()>
			<cftry>
				<cfif not directoryExists(folder)>
					<cfset directoryCreate(folder)>
					<!--- On Linux the web server has to be able to read it (galaxieblog.org answered 403 for files Lucee made). --->
					<cfif not onWindows><cfset fileSetAccessMode(folder, "755")></cfif>
				</cfif>
				<cffile action="upload" fileField="guestPicture" destination="#getTempDirectory()#" nameConflict="makeUnique" result="uploaded">
				<cfset tempFile = uploaded.serverDirectory & "/" & uploaded.serverFile>
				<cfset extension = lCase(uploaded.serverFileExt)>
				<cfif not listFind("jpg,jpeg,png,gif,webp", extension)>
					<cfset response[ "errorMessage" ] = "Choose a JPG, PNG, GIF or WebP picture.">
				<cfelseif val(uploaded.fileSize) gt 5 * 1024 * 1024>
					<cfset response[ "errorMessage" ] = "The picture is too big; 5 MB at most.">
				<cfelseif extension neq "webp" and not isImageFile(tempFile)>
					<cfset response[ "errorMessage" ] = "That file isn't a picture.">
				<cfelse>
					<cfset fileName = "guest-" & lCase(left(hash(createUUID() & rand("SHA1PRNG"), "SHA-256"), 16)) & "." & extension>
					<cffile action="move" source="#tempFile#" destination="#folder##fileName#">
					<cfif not onWindows><cfset fileSetAccessMode(folder & fileName, "644")></cfif>
					<cfset response[ "success" ] = true>
					<cfset response[ "url" ] = application.baseUrl & "/images/photo/guest/" & fileName>
				</cfif>
				<cfif fileExists(tempFile)><cfset fileDelete(tempFile)></cfif>
				<cfcatch type="any">
					<cfset response[ "errorMessage" ] = "The picture could not be uploaded: " & cfcatch.message>
				</cfcatch>
			</cftry>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="deletePersonCard" access="remote" returnformat="json" output="false" hint="Deletes a guest card, unless an event names it as its organizer.">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="personCardId" required="false" default="0">
		<cfset var response = { "success": false, "errorMessage": "" }>
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<cfset secureFunction('EditUser')>
		<cfif application.Udf.isLoggedIn() and isValid("integer", arguments.personCardId)>
			<!--- Copied into quoted keys: Adobe ColdFusion upper-cases unquoted keys in JSON. --->
			<!--- The event posts this card hosts, found before it goes, so their cached pages stop showing it. --->
			<cfset local.hostedPosts = application.events.getPostIdsForPerson("guest:" & val(arguments.personCardId))>
			<cfset local.deleted = application.events.getPeople().deleteGuest(val(arguments.personCardId))>
			<cfif local.deleted.success><cfset application.events.flushEventPosts(local.hostedPosts)></cfif>
			<cfset response[ "success" ] = local.deleted.success>
			<cfset response[ "errorMessage" ] = local.deleted.errorMessage>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="sendPersonMessage" access="remote" returnformat="json" output="false"
			hint="A visitor's message from an author card on the site, emailed straight to that person (People.sendMessage). The captcha is checked here, as for the contact form, and one visitor can send a few messages an hour.">
		<cfargument name="person" type="string" required="false" default="">
		<cfargument name="fromName" type="string" required="false" default="">
		<cfargument name="fromEmail" type="string" required="false" default="">
		<cfargument name="message" type="string" required="false" default="">
		<cfargument name="captchaText" type="string" required="false" default="">
		<cfset var response = { "success": false, "errors": [], "validCaptcha": true }>
		<cfset var result = {}>
		<cfset var recent = []>
		<cfif captchaRequired()>
			<cfif not structKeyExists(session, "captchaText") or not len(session.captchaText) or not len(trim(arguments.captchaText)) or trim(arguments.captchaText) neq session.captchaText>
				<cfset response[ "validCaptcha" ] = false>
				<cfset arrayAppend(response.errors, "The letters in the picture didn't match. Please try again.")>
				<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
			</cfif>
		</cfif>
		<!--- At most 5 messages an hour from one visitor's session. --->
		<cfif not structKeyExists(session, "personMessagesSent")><cfset session.personMessagesSent = []></cfif>
		<cfset recent = arrayFilter(session.personMessagesSent, function(sentAt) { return dateDiff("n", sentAt, now()) lt 60; })>
		<cfif arrayLen(recent) gte 5>
			<cfset arrayAppend(response.errors, "You've sent several messages already. Please try again later.")>
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<cfset result = application.events.getPeople().sendMessage(arguments.person, arguments.fromName, arguments.fromEmail, arguments.message)>
		<cfset response[ "success" ] = result.success>
		<cfset response[ "errors" ] = result.errors>
		<cfif result.success>
			<cfset arrayAppend(recent, now())>
			<cfset session.personMessagesSent = recent>
			<cfif captchaRequired()><cfset structDelete(session, "captchaText")></cfif>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="memberForBrowser" access="private" returntype="struct" output="false" hint="The member fields the visitor's own browser may see, with lower-case keys.">
		<cfargument name="member" type="struct" required="true">
		<!--- profilePicture (2026-10-25, owner): an author's or administrator's own profile picture (Users), shown when they haven't
		uploaded a member picture. --->
		<cfreturn { "name": arguments.member.name, "email": arguments.member.email, "phone": arguments.member.phone, "timeZone": arguments.member.timeZone,
			"picture": structKeyExists(arguments.member, "memberId") ? application.members.getPicture(arguments.member.memberId) : "",
			"profilePicture": structKeyExists(arguments.member, "memberId") ? application.members.getProfilePicture(arguments.member.memberId) : "" }>
	</cffunction>

	<cffunction name="memberUploadPicture" access="remote" returnformat="json" output="false"
			hint="My account (2026-10-17): the signed-in member's own picture, saved to /images/photo/member/ under a random name. JPG, PNG, GIF or WebP up to 5 MB, and it has to be a real image. Replaces their old one. Returns { success, url, errorMessage }.">
		<cfargument name="csrf" type="string" required="false" default="">
		<cfargument name="memberPicture" required="false" default="" hint="The uploaded file's form field (read with cffile upload).">
		<cfset var response = { "success": false, "url": "", "errorMessage": "Please sign in again." }>
		<cfset var member = {}>
		<cfset var folder = expandPath(application.baseUrl & "/images/photo/member/")>
		<cfset var uploaded = {}>
		<cfset var tempFile = "">
		<cfset var extension = "">
		<cfset var fileName = "">
		<cfset var onWindows = findNoCase("windows", server.os.name) gt 0>
		<cfif cgi.request_method eq "POST" and application.members.checkCsrfToken(arguments.csrf)>
			<cfset member = application.members.getCurrentMember()>
		</cfif>
		<cfif not structIsEmpty(member)>
			<cfset response[ "errorMessage" ] = "">
			<cftry>
				<cfif not directoryExists(folder)>
					<cfset directoryCreate(folder)>
					<!--- On Linux the web server has to be able to read it (galaxieblog.org answered 403 for files Lucee made). --->
					<cfif not onWindows><cfset fileSetAccessMode(folder, "755")></cfif>
				</cfif>
				<cffile action="upload" fileField="memberPicture" destination="#getTempDirectory()#" nameConflict="makeUnique" result="uploaded">
				<cfset tempFile = uploaded.serverDirectory & "/" & uploaded.serverFile>
				<cfset extension = lCase(uploaded.serverFileExt)>
				<cfif not listFind("jpg,jpeg,png,gif,webp", extension)>
					<cfset response[ "errorMessage" ] = "Choose a JPG, PNG, GIF or WebP picture.">
				<cfelseif val(uploaded.fileSize) gt 5 * 1024 * 1024>
					<cfset response[ "errorMessage" ] = "The picture is too big; 5 MB at most.">
				<cfelseif extension neq "webp" and not isImageFile(tempFile)>
					<cfset response[ "errorMessage" ] = "That file isn't a picture.">
				<cfelse>
					<cfset fileName = "member-" & lCase(left(hash(createUUID() & rand("SHA1PRNG"), "SHA-256"), 16)) & "." & extension>
					<cffile action="move" source="#tempFile#" destination="#folder##fileName#">
					<cfif not onWindows><cfset fileSetAccessMode(folder & fileName, "644")></cfif>
					<cfset application.members.setPicture(member.memberId, application.baseUrl & "/images/photo/member/" & fileName)>
					<cfset response[ "success" ] = true>
					<cfset response[ "url" ] = application.baseUrl & "/images/photo/member/" & fileName>
				</cfif>
				<cfif fileExists(tempFile)><cfset fileDelete(tempFile)></cfif>
				<cfcatch type="any">
					<cflog file="galaxieMembers" type="error" text="A member's picture could not be uploaded: #cfcatch.message#">
					<cfset response[ "errorMessage" ] = "The picture could not be uploaded. Please try another one.">
				</cfcatch>
			</cftry>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="memberRemovePicture" access="remote" returnformat="json" output="false" hint="My account (2026-10-17): removes the signed-in member's picture; their initials show again.">
		<cfargument name="csrf" type="string" required="false" default="">
		<cfset var response = { "success": false }>
		<cfset var member = {}>
		<cfif cgi.request_method eq "POST" and application.members.checkCsrfToken(arguments.csrf)>
			<cfset member = application.members.getCurrentMember()>
			<cfif not structIsEmpty(member)>
				<cfset application.members.removePicture(member.memberId)>
				<cfset response[ "success" ] = true>
			</cfif>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="adminRemoveMemberPicture" access="remote" returnformat="json" output="false" hint="The site owner removes a member's picture (window 98, 2026-10-17), eg. one that isn't suitable.">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="memberId" required="false" default="0">
		<cfset var response = { "success": false }>
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<cfset secureFunction('EditUser')>
		<cfif application.Udf.isLoggedIn() and isValid("integer", arguments.memberId) and val(arguments.memberId) gt 0>
			<cfset application.members.removePicture(val(arguments.memberId))>
			<cflog file="galaxieMembers" type="information" text="Member #val(arguments.memberId)#'s picture was removed by #session.userName ?: "?"#.">
			<cfset response[ "success" ] = true>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="getPeopleForGrid" access="remote" returnformat="json" output="false"
			hint="The Members grid (window 97, 2026-10-17), Kendo or jsGrid: everyone in the combined list (Members.cfc getPeopleForAdmin), one row per email address. Shown when there are more than 10 people.">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="gridType" required="no" default="kendo" hint="Either kendo or jsGrid">
		<!--- Not used for filtering (the grid filters client-side) - declared so jsGrid's field-based filter query params don't trip strict argument matching. --->
		<cfargument name="name" required="no" default="">
		<cfargument name="email" required="no" default="">
		<cfargument name="labels" required="no" default="">
		<cfargument name="lastActivity" required="no" default="">
		<cfargument name="since" required="no" default="">
		<cfargument name="filters" required="no" default="">

		<cfset var data = []>
		<cfset var thisPerson = "">
		<cfset var filterKeys = "">
		<cfset var jsonString = "">

		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfif application.serverProduct eq 'Lucee'><cfreturn "Invalid token"><cfelse><cfreturn serializeJSON("Invalid token")></cfif>
		</cfif>
		<cfset secureFunction('EditUser')>

		<cfloop array="#application.members.getPeopleForAdmin()#" index="thisPerson">
			<!--- The keys the filter buttons above the grid match on (members.cfm). --->
			<cfset filterKeys = "all">
			<cfif thisPerson.isMember><cfset filterKeys = filterKeys & " member"></cfif>
			<cfif thisPerson.onSite><cfset filterKeys = filterKeys & " onsite"></cfif>
			<cfif thisPerson.isSubscriber><cfset filterKeys = filterKeys & " subscriber"></cfif>
			<cfif thisPerson.bookings><cfset filterKeys = filterKeys & " booked"></cfif>
			<cfif thisPerson.signUps><cfset filterKeys = filterKeys & " signedup"></cfif>
			<cfif thisPerson.forms><cfset filterKeys = filterKeys & " forms"></cfif>
			<cfset arrayAppend(data, [
				"Email": thisPerson.email,
				"MemberId": thisPerson.memberId,
				"Name": len(thisPerson.name) ? thisPerson.name : "(no name)",
				"Labels": arrayToList(thisPerson.labels, ", ") & (thisPerson.isUser ? (arrayLen(thisPerson.labels) ? ". " : "") & "Also a user" : ""),
				"LastActivity": len(thisPerson.lastActivityText) ? thisPerson.lastActivityText & (isDate(thisPerson.lastActivity) ? ", " & dateFormat(thisPerson.lastActivity, "mmm d, yyyy") : "") : "",
				"LastActivityDate": isDate(thisPerson.lastActivity) ? dateTimeFormat(thisPerson.lastActivity, "yyyy-mm-dd HH:nn") : "",
				"Since": isDate(thisPerson.since) ? dateFormat(thisPerson.since, "yyyy-mm") : "",
				"Filters": filterKeys
			])>
		</cfloop>

		<cfinvoke component="#jsonArray#" method="convertHqlQuery2JsonStruct" returnvariable="jsonString">
			<cfinvokeargument name="hqlQueryObj" value="#data#">
			<cfinvokeargument name="includeTotal" value="false">
			<cfinvokeargument name="overRideTotal" value="false">
			<cfinvokeargument name="newTotal" value="">
			<cfif arguments.gridType eq 'jsGrid'>
				<cfinvokeargument name="includeDataHandle" value="true">
				<cfinvokeargument name="dataHandleName" value="data">
			<cfelse>
				<cfinvokeargument name="includeDataHandle" value="false">
				<cfinvokeargument name="dataHandleName" value="">
			</cfif>
			<cfif application.serverProduct eq 'Lucee'>
				<cfinvokeargument name="serializeData" value="false">
			</cfif>
		</cfinvoke>
		<cfreturn jsonString>
	</cffunction>

</cfcomponent>
	
