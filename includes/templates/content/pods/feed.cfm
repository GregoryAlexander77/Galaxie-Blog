<cfsilent>
<cfprocessingdirective pageencoding="utf-8">
<!--- 
********* Content template common logic *********
Other than setting the thisTemplate var, this logic is identical for most of the content output templates --->
<cfscript>
	thisTemplate = "cfblogFeedsPod";
	// The following logic does not need to be modified and will work with most of the content output templates
	// Reset our display content output var
	displayContentOutputData = false;
	// This template drives the navigation menu and is a unordered HTML list. This template uses the getContentOutputData function to determine the content. It will display custom content that is in the database or use the default code below if no custom code exists
	cfinvoke(component=application.blog.themes, method="getContentOutputData", returnvariable="contentOutputData") {
		cfinvokeargument(name="contentTemplate", value=thisTemplate);
		cfinvokeargument(name="isMobile", value=session.isMobile);
		if (isDefined("URL.optArgs") and len(URL.optArgs)) {
			cfinvokeargument(name="themeRef", value=URL.optArgs);
		}
	}
	// Determine if we should display the data or use the default HTML
	if (len(contentOutputData)) {
		displayContentOutputData = true;
	}
</cfscript>
<!--- ********* End content template logic *********--->
</cfsilent>
	<cfif displayContentOutputData>
		<!--- Include the custom user defined content from the database, without a second box and title (podCustomContent.cfm) --->
		<cfinclude template="podCustomContent.cfm">
		<cfoutput>#contentOutputData#</cfoutput>
	<cfelse>
		<cfsilent>
		<!--- The feed is read in the background and kept in memory (2026-10-27). It used to be read with a cfhttp while the page was
		being drawn, twice per page (the sidebar and the side panel each include this pod), and whenever cfblogs.org didn't answer
		each read waited out its 5 second timeout: every page of galaxieblog.org took 10.8 seconds. Now a page never waits on
		cfblogs.org: it shows the last copy that was read (or nothing yet), and a stale copy is refreshed by one background thread,
		at most every 30 minutes, or 10 minutes after a failure. --->
		<cfscript>
			if (not structKeyExists(application, "cfblogsFeed")) {
				application.cfblogsFeed = { items: [], nextRead: now(), reading: false, failed: false };
			}
		</cfscript>
		<cfif dateCompare(now(), application.cfblogsFeed.nextRead) gte 0 and not application.cfblogsFeed.reading>
			<cflock name="cfblogsFeedRead_#application.applicationName#" type="exclusive" timeout="1" throwontimeout="false">
				<cfif not application.cfblogsFeed.reading>
					<cfscript>
						application.cfblogsFeed.reading = true;
						// Try again in 10 minutes whatever happens; a good read pushes it to 30.
						application.cfblogsFeed.nextRead = dateAdd("n", 10, now());
					</cfscript>
					<cfthread action="run" name="cfblogsFeedRead_#createUUID()#">
						<cfscript>
							try {
								// ?galaxie= tells cfblogs.org which Galaxie version is reading the feed (5.0, 2026-10-28): a rough count of installs
								// and versions from its web log. Only the version; nothing about the site.
								cfhttp(url="https://www.cfblogs.org/rss.cfm?galaxie=#urlEncodedFormat(application.blog.getVersion())#", timeout="10", result="feedHttp", throwonerror="true");
								feedXml = xmlParse(feedHttp.fileContent);
								feedNodes = xmlSearch(feedXml, "//*[local-name() = 'item']");
								feedItems = [];
								cfloop(index="x", from="1", to=min(arrayLen(feedNodes), 5)) {
									feedNode = feedNodes[x];
									// Note: comments holds the author, as cffeed does not generate the author
									arrayAppend(feedItems, {
									author: structKeyExists(feedNode, "comments") ? feedNode.comments.xmlText : "",
									link: structKeyExists(feedNode, "link") ? feedNode.link.xmlText : "",
									title: structKeyExists(feedNode, "title") ? feedNode.title.xmlText : ""
								});
								}
								application.cfblogsFeed.items = feedItems;
								application.cfblogsFeed.failed = false;
								// Admin notifications (2026-11-16, owner): one of this blog's own posts is new on cfblogs. The same read, deeper
								// than the 5 the pod shows (25), so a post isn't missed on a busy day. The first read after a restart only notes what's
								// there, so old posts don't all announce themselves. Matched on the host, with or without www.
								try {
									ownHost = reReplaceNoCase(listFirst(reReplaceNoCase(application.blogHostUrl, "^https?://", ""), "/:"), "^www\.", "");
									ownNow = {};
									cfloop(index="x", from="1", to=min(arrayLen(feedNodes), 25)) {
										feedLink = structKeyExists(feedNodes[x], "link") ? trim(feedNodes[x].link.xmlText) : "";
										feedHost = reReplaceNoCase(listFirst(reReplaceNoCase(feedLink, "^https?://", ""), "/:"), "^www\.", "");
										if (len(ownHost) and len(feedLink) and feedHost eq ownHost) {
											ownNow[lCase(feedLink)] = structKeyExists(feedNodes[x], "title") ? feedNodes[x].title.xmlText : "";
										}
									}
									if (structKeyExists(application.cfblogsFeed, "ownSeen")) {
										for (feedLink in ownNow) {
											if (not structKeyExists(application.cfblogsFeed.ownSeen, feedLink)) {
												application.blog.visitors.adminActivity({ "kind": "cfblogs", "postTitle": left(ownNow[feedLink], 200) }, true);
											}
										}
										structAppend(application.cfblogsFeed.ownSeen, ownNow, true);
									} else {
										application.cfblogsFeed.ownSeen = ownNow;
									}
								} catch (any cfcatch) {
								}
								application.cfblogsFeed.nextRead = dateAdd("n", 30, now());
							} catch (any cfcatch) {
								application.cfblogsFeed.failed = true;
								cflog(file="galaxieBlogErrors", type="warning", text=(request.galaxieLogSite ?: "") & "CfBlogs feed pod: cfblogs.org could not be read (tried again in 10 minutes): #cfcatch.message#");
							}
							application.cfblogsFeed.reading = false;
						</cfscript>
					</cfthread>
				</cfif>
			</cflock>
		</cfif>
		<cfset feedItems = application.cfblogsFeed.items>
		</cfsilent>
		<table align="center" class="k-content fixedPodTableWithWrap" width="100%" cellpadding="7" cellspacing="0">
		<cfif arrayLen(feedItems)>
			<cfloop index="x" from="1" to="#arrayLen(feedItems)#">
				<cfsilent>
				<!-- Create alternating rows in the table. The Kendo classes which we will use are k-alt and k-content.
				We will create a border between the rows if the current row is not the first row. -->
				<cfscript>
					if (x mod 2) {
						thisClass = 'k-content';
					} else {
						thisClass = 'k-alt';
					}
				</cfscript>
				</cfsilent>
				<tr class="<cfoutput>#thisClass#</cfoutput>" height="35px;">
					<!--Create the nice borders after the first row.-->
					<cfif x eq 1>
					<td valign="top">
					<cfelse>
					<td align="left" valign="top" class="border">
					</cfif>
						<!--Display the content.-->
						<cfoutput>
						#encodeForHtml(feedItems[x].author)#<br/>
						<a href="#encodeForHtmlAttribute(feedItems[x].link)#" <cfif darkTheme>style="color:whitesmoke"</cfif>>#encodeForHtml(feedItems[x].title)#</a><br />
						</cfoutput>
					</td>
				</tr>
			</cfloop>
		<cfelse>
			<tr>
				<td>
				<cfif application.cfblogsFeed.failed><cfoutput>#application.blog.t("pods.cfblogsDown")#</cfoutput><cfelse><cfoutput>#application.blog.t("pods.cfblogsSoon")#</cfoutput></cfif>
				</td>
			</tr>
		</cfif>
		</table>
		<br/>
	</cfif>
