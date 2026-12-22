<!--- //**************************************************************************************************************
		Visitor / view logging
//****************************************************************************************************************--->
<!--- Split out of coreLogic.cfm (item 7 of the index.cfm/coreLogic.cfm rewrite proposal) so each concern is easier to find. Assumes it is included from coreLogic.cfm, which is itself included from within a <cfsilent> block on index.cfm. --->

	<!--- The nightly error summary (2026-10-18, models/ErrorDigest.cfc): the first page view after the summary time sends it,
	in its own thread. Almost always just one date compare in memory. Not a scheduled task - ColdFusion's outbound network policy can silently block those. --->
	<cfscript>
		try {
			if (not application.blog.isOff("errorDigest")) {
				application.blog.getErrorDigest().maybeSend();
			}
		} catch (any cfcatch) {
		}
	</cfscript>

	<!--- //**************************************************************************************************************
			Visitor Logging (in blog mode)
	//****************************************************************************************************************--->
	<!--- Are we looking at the blog? Also runs for pageTypeId 9/20/21/22/23/24 (a Page, Page Collection, a multi-page
	selection, a multi-collection selection set as the homepage, the fixed "browse all Collections" page, or the
	additive/curated homepage) - blogContentHtml.cfm unconditionally references AnonymousUserDbObj whenever
	isHomePage is true, regardless of which of these pageTypeIds got it there, so this must set it up for all of
	them or that reference throws. pageTypeId 22/23/24 don't reference it directly, but are included here anyway so
	bot-blocking/visitor-logging apply consistently everywhere. --->
	<!--- The timeout and ban checks no longer depend on Visitor Logging (2026-10-28): with logging off, banned visitors and bad bots
	got in. Both checks are in memory (isVisitorBanned keeps the banned lists in the application). --->
	<!--- Off switches (2026-10-27, blog.cfc isOff): banCheck skips the timeout and ban checks, autoBan the bad-bot list. --->
	<cfif (pageTypeId eq 1 or pageTypeId eq 9 or pageTypeId eq 20 or pageTypeId eq 21 or pageTypeId eq 22 or pageTypeId eq 23 or pageTypeId eq 24 or pageTypeId eq 25) and not application.blog.isOff("banCheck")>

		<!--- Block a visitor under a temporary timeout first. Temporary timeouts are applied automatically by blog.cfc's recordDatabaseLockError (called from Application.cfc's onError) when the same IP causes a burst of org.hibernate.exception.LockAcquisitionException database lock errors - typically a bot hammering the site. isTemporarilyTimedOut() is a pure in-memory struct lookup (see Application.cfc's OnRequestStart), so checking it here, ahead of the DB-backed isVisitorBanned() check below, blocks that IP's subsequent requests without spending a single extra query on a database that may already be under strain. --->
		<cfif application.blog.visitors.isTemporarilyTimedOut(application.blog.getIpAddress())>
			<cfscript>
				cfheader(statuscode="429");
				cfcontent(type="text/html", reset="true");
			</cfscript><cfoutput>#application.blog.t("visitor.tooMany")#</cfoutput><cfabort>
		</cfif>

		<!--- Block banned visitors before doing any further tracking or rendering. Banning is managed via the Ban Visitors admin interface (createAdminInterfaceWindow(66)), which can ban by IP address or by HTTP User-Agent string. This check is done directly against the IpAddress/HttpUserAgent tables (not the AnonymousUser combination), so it also catches a banned IP or User-Agent the very first time it is seen. autoBanBadBot() (blog.cfc, alongside the other ban functions) runs second - via short-circuit evaluation it is skipped entirely once isVisitorBanned() is already true - and checks the User-Agent against getBadBots()'s known bad bot/scraper list, automatically banning (and blocking) it with no admin action required. --->
		<cfif application.blog.visitors.isVisitorBanned(ipAddress=application.blog.getIpAddress(), httpUserAgent=CGI.Http_User_Agent) or (not application.blog.isOff("autoBan") and application.blog.visitors.autoBanBadBot(CGI.Http_User_Agent))>
			<cfscript>
				cfheader(statuscode="403");
				cfcontent(type="text/html", reset="true");
			</cfscript><cfoutput>#application.blog.t("visitor.blocked")#</cfoutput><cfabort>
		</cfif>
	</cfif>

	<!--- Visitor Logging off (Blog Options) = nothing about the visit is saved: no visitor, referrer or visit rows (owner, 2026-10-28). --->
	<cfif (pageTypeId eq 1 or pageTypeId eq 9 or pageTypeId eq 20 or pageTypeId eq 21 or pageTypeId eq 22 or pageTypeId eq 23 or pageTypeId eq 24 or pageTypeId eq 25) and application.logVisitors and not application.blog.isOff("visitorTracking")>

		<!--- A first visit (no gauid cookie yet) is recorded by the visitor's browser, not here (2026-11-19, owner). Bots don't keep
		cookies, so every bot request used to create a new visitor, a referrer and a visit row; on galaxieblog.org a burst of them left
		the database unable to answer. Now a request without the cookie writes nothing: tailEndScripts.cfm adds a small script that, once
		the page has loaded, asks ProxyController.cfc recordFirstVisit to save the visitor, set the cookie and log this visit. Scanners,
		curl and most scrapers don't run JavaScript, so they leave nothing behind. Visitors who have the cookie are logged here as before. --->
		<cfif not structKeyExists(cookie, "gauid")>
			<cfset request.galaxieFirstVisit = {
				"home": (application.siteUrl contains application.blog.currentRequestUri()),
				"postId": (postFound and getPageMode() eq "post") ? getPost[1]["PostId"] : 0 }>
		<cfelse>
				<cfscript>
					anonymousUserId = cookie.gauid;
					// A signed-in member (2026-10-17): the admin's visitor screens show them by picture and name (Members.cfc linkVisitor).
					if (structKeyExists(session, "galaxieMember") and structKeyExists(application, "members") and not application.blog.isOff("memberLink")) {
						application.members.linkVisitor(anonymousUserId);
					}
					// Load the anonymousUser entity
					AnonymousUserDbObj = entityLoadByPk("AnonymousUser", anonymousUserId);
					// Save the HTTP Referrer if passed.
					if (len(application.blog.getIpAddress()) and len(CGI.Http_Referer)) {
						cfinvoke(component=application.blog.visitors, method="saveHttpReferrer", returnVariable="httpReferrerId") {
							cfinvokeargument(name="HttpReferrer", value=CGI.Http_Referer);
						}
					}
					// cfif len(CGI.Http_Referer)
					// Determine if the visitor is on the home page
					if (application.siteUrl contains application.blog.currentRequestUri()) {
						isHomePage = true;
					} else {
						isHomePage = false;
					}
					// If the user is looking at a post, pass in the post object
					if (postFound and getPageMode() eq 'post') {
						postId = getPost[1]["PostId"];
					}
				</cfscript>

			<!--- Finally, log the visitor. On rare occasions, this causes an error with Lucee so put it in a try block --->			
			<cftry>
				<cfscript>
					cfinvoke(component=application.blog.visitors, method="saveVisitorLog", returnVariable="visitorLog") {
						if (isDefined("AnonymousUserDbObj") and len(AnonymousUserDbObj.getAnonymousUserId() ?: '')) {
							cfinvokeargument(name="anonymousUserId", value=AnonymousUserDbObj.getAnonymousUserId());
						}
						if (application.blog.users.getUsersId()) {
							cfinvokeargument(name="userId", value=application.blog.users.getUsersId());
						}
						// Pass in the HTTP Referrer Object if it exists
						// Already saved above: not looked up a second time (2026-10-27). A direct visit has none: 0.
						cfinvokeargument(name="knownReferrerId", value=isDefined('httpReferrerId') ? val(httpReferrerId) : 0);
						if (len(application.blog.getIpAddress()) and isDefined("httpReferrerId") and httpReferrerId gt 0) {
							cfinvokeargument(name="httpReferrer", value=CGI.Http_Referer);
						}
						cfinvokeargument(name="visitingHomePage", value=isHomePage);
						if (postFound and getPageMode() eq 'post') {
							cfinvokeargument(name="postId", value=postId);
						}
					}
					// Visitor paths (2026-12-20): while they are on, the page's address too (a category, a tag, a search, a page).
					if (isNumeric(visitorLog ?: "") and visitorLog gt 0) {
						application.blog.getVisitorPaths().recordPage(visitorLog, application.blog.currentRequestUri() & (len(cgi.query_string) ? "?" & cgi.query_string : ""));
					}
				</cfscript>
				<cfcatch type="any">
					Error saving visitor log
				</cfcatch>
			</cftry>
		</cfif><!---<cfif not structKeyExists(cookie, "gauid")>--->
	</cfif><!---<cfif pageTypeId eq 1>--->