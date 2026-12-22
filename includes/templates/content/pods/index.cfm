				<cfsilent>
				<!--- We need a sideBarType argument supplied prior to the include of this template. --->
				<!--- Get the attributes that were sent in the cfmodule tag from the index.cfm page. --->
				<cfscript>
					sideBarType = attributes.sideBarType;
					scriptTypeString = attributes.scriptTypeString;
					materialTheme = attributes.materialTheme;
					modernTheme = attributes.modernTheme;
					darkTheme = attributes.darktheme;
					// Is there a URL rewrite rule in place? If so, we need to eliminate the 'index.cfm' string from all of our links. A rewrite rule on the server allows the blog owners to to obsfucate the 'index.cfm' string from the URL. This setting is in the application.cfc template.
					if (application.serverRewriteRuleInPlace) {
						thisUrl = replaceNoCase(application.baseUrl, '/index.cfm', '');
					} else {
						thisUrl = application.baseUrl;
					}
					// Set the button styles for the pods.
					if (materialTheme) {
						if (session.isMobile) {
							kendoButtonStyle = "width:90px; font-size:0.55em;";
						} else {
							kendoButtonStyle = "width:125px; font-size:0.70em;";
						}
					} else {
						// cfif materialTheme
						if (session.isMobile) {
							kendoButtonStyle = "width:90px; font-size:0.75em;";
						} else {
							kendoButtonStyle = "width:125px; font-size:0.875em;";
						}
					}
				</cfscript><!---<cfif materialTheme>--->
							
				</cfsilent>
				<aside>
				<cfsilent>
					<!--- *******************************************************************************************************
						Download 
					**********************************************************************************************************--->
					<!--- Is the template active? --->
					<cfscript>
						cfinvoke(component=application.blog.themes, method="isContentTemplateActive", returnvariable="isActive") {
							cfinvokeargument(name="contentTemplate", value="downloadPod");
						}
						// Cache notes: We're saving this to the file system. We need to save the dark theme. The timeout is set indefinately and will be updated if the user changes the content
						if (darkTheme) {
							cacheName = "blogDownloadDark";
						} else {
							cacheName = "blogDownload";
						}
					</cfscript>
				</cfsilent>
				<cfif isActive>
					<cfmodule template="#application.baseUrl#/includes/helpers/galaxieCache.cfm" cachename="#cachename#" scope="html" file="#application.baseUrl#/cache/pods/#cacheName#.cfm" disabled="#application.disableCache#">
					<div class="widget k-content flexItem">
						<span class="innerContentContainer">
							<h3 class="topContent"><i class="fas fa-file-download"></i> <cfoutput>#application.blog.t("pods.download")#</cfoutput></h3>
							<cfinclude template="download.cfm">
						</span>
					</div>
					</cfmodule>
				</cfif>
				<cfsilent>
					<!--- *******************************************************************************************************
						Subscribe 
					**********************************************************************************************************--->
					<!--- Is the template active? --->
					<cfscript>
						cfinvoke(component=application.blog.themes, method="isContentTemplateActive", returnvariable="isActive") {
							cfinvokeargument(name="contentTemplate", value="subscribePod");
						}
					</cfscript>
				</cfsilent>
				<cfif isActive>
					<div class="widget k-content flexItem">
						<span class="innerContentContainer">
							<h3 class="topContent"><i class="fas fa-envelope-open-text"></i> <cfoutput>#application.blog.t("pods.subscribe")#</cfoutput></h3>
							<div class="calendar">
								<cfinclude template="subscribe.cfm">
							</div>
							<br/>
						</span>
				   </div>
				</cfif>
				<cfsilent>
					<!--- *******************************************************************************************************
						Follow (2026-12-13, owner): the blog's profiles on other sites, from Integrations > Your profiles
						(models/services/SocialProfiles.cfc), in the owner's order. Shown or hidden there or in Themes > Content
						(content template followPod, added by ensurePodTemplate, off until the owner turns it on). Only with a profile
						to show, and at most five. Not cached: the profiles are kept in memory, and this is a short list of links.
					**********************************************************************************************************--->
					<cfscript>
						isActive = false;
						followProfiles = [];
						followNames = false;
						try {
							if (structKeyExists(application.blog, "socialProfiles")) {
								application.blog.socialProfiles.ensurePodTemplate();
								cfinvoke(component=application.blog.themes, method="isContentTemplateActive", returnvariable="isActive") {
									cfinvokeargument(name="contentTemplate", value="followPod");
								}
								// The first five (owner, 2026-12-13: "only put 5 in the sidebar"); About > Follow us on has them all.
								followProfiles = application.blog.socialProfiles.getPodProfiles();
								followNames = application.blog.socialProfiles.getSettings().followNames;
							}
						} catch (any cfcatch) {
							isActive = false;
						}
					</cfscript>
				</cfsilent>
				<cfif isActive and arrayLen(followProfiles)>
					<div class="widget k-content flexItem">
						<span class="innerContentContainer">
							<h3 class="topContent"><i class="fas fa-user-plus"></i> <cfoutput>#application.blog.t("pods.follow")#</cfoutput></h3>
							<cfinclude template="follow.cfm">
						</span>
					</div>
				</cfif>
				<cfsilent>
					<!--- *******************************************************************************************************
						Upcoming Events (2026-10-15): the next few events (models/Events.cfc renderPodHtml). Shown only when there
						are upcoming events; Themes can switch it off (content template upcomingEventsPod, added by ensurePodTemplate).
						Cached for an hour, so finished events drop off, and cleared when an event changes (Events.cfc flushListings).
					**********************************************************************************************************--->
					<cfscript>
						isActive = false;
						if (structKeyExists(application, "events") and not application.blog.isOff("eventsPod")) {
							application.events.ensurePodTemplate();
							cfinvoke(component=application.blog.themes, method="isContentTemplateActive", returnvariable="isActive") {
								cfinvokeargument(name="contentTemplate", value="upcomingEventsPod");
							}
						}
						cacheName = "upcomingEventsPod" & (session.isMobile ? "Mobile" : "");
					</cfscript>
				</cfsilent>
				<cfif isActive>
					<cfmodule template="#application.baseUrl#/includes/helpers/galaxieCache.cfm" cachename="#cacheName#" scope="html" file="#application.baseUrl#/cache/events/#cacheName#.cfm" timeout="#(60*60)#" disabled="#application.disableCache#">
					<cfscript>
						upcomingEventsPodHtml = "";
						try {
							upcomingEventsPodHtml = application.events.renderPodHtml();
						} catch (any cfcatch) {
						}
					</cfscript>
					<cfif len(upcomingEventsPodHtml)>
					<div class="widget k-content flexItem">
						<span class="innerContentContainer">
							<h3 class="topContent"><i class="fas fa-calendar-alt"></i> <cfoutput>#application.blog.t("pods.events")#</cfoutput></h3>
							<cfinclude template="upcomingEvents.cfm">
						</span>
					</div>
					</cfif>
					</cfmodule>
				</cfif>
				<cfsilent>
					<!--- *******************************************************************************************************
						CFBlogs.org Feed 
					**********************************************************************************************************--->
					<!--- Is the template active? --->
					<cfscript>
						cfinvoke(component=application.blog.themes, method="isContentTemplateActive", returnvariable="isActive") {
							cfinvokeargument(name="contentTemplate", value="cfBlogsFeedPod");
						}
						// Set up cache. We are going to store this in application scope and timeout after 30 minutes
						if (session.isMobile) {
							cacheName = "podRssFeedMobile";
						} else {
							cacheName = "podRssFeed";
						}
					</cfscript>
				</cfsilent>
				<cfif isActive and not application.blog.isOff("feedPod")>
					<!--- Not cached as html (2026-10-27): feed.cfm keeps the feed in memory and refreshes it in the background, so the newest copy shows as soon as it has been read. --->
					<div class="widget k-content flexItem">
						<span class="innerContentContainer">
							<h3 class="topContent"><i class="fas fa-rss-square"></i> <cfoutput>#application.blog.t("pods.cfblogs")#</cfoutput></h3>
							<cfinclude template="feed.cfm">
						</span>
					</div>
				</cfif>
				<cfsilent>
					<!--- *******************************************************************************************************
						Pages. This pod is a bit different and requires the queries to occur upfront to determine if it should be shown. 
						We will not display this pod if it there is no custom content or if there are no pages.
					**********************************************************************************************************--->
					<!--- Is the template active? --->
					<cfscript>
						cfinvoke(component=application.blog.themes, method="isContentTemplateActive", returnvariable="isActive") {
							cfinvokeargument(name="contentTemplate", value="pagePod");
						}
						// ********* Content template common logic *********
						// Other than setting the thisTemplate var, this logic is identical for most of the content output templates
						thisTemplate = "pagePod";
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
						// ********* End content template logic *********
						// Pages are organized into Page Collections now, not Categories (see [[front-page-page-groups-design-rethink]]) - this pod lists every visible (2+ member) Collection, same as Configure Homepage's own picker and the /collections page.
						getPages = application.blog.pageCollections.getEligiblePageCollectionsForHomepage();
						// Cache notes: We're saving this indefinately to the file system and will be updated if the blog owner changes the content. We need to differentiate between the dark theme and light themes in the key.
						if (session.isMobile) {
							cacheName = "pagePodMobile";
						} else {
							cacheName = "pagePod";
						}
						// Dark theme
						if (darkTheme) {
							cacheName = "pagePodDark";
						}
					</cfscript>
				</cfsilent>
				<!--- Only with something to list, or the owner's own content for it (2026-10-22: gregoryalexander.com, with no collections, showed an empty Page Collections box). --->
				<cfif displayContentOutputData or arrayLen(getPages)>
					<cfmodule template="#application.baseUrl#/includes/helpers/galaxieCache.cfm" cachename="#cachename#" displayContentOutputData="#displayContentOutputData#" getPages="#getPages#" scope="html" file="#application.baseUrl#/cache/pods/#cacheName#.cfm" disabled="#application.disableCache#">
					<div class="widget k-content flexItem">
						<span class="innerContentContainer">
							<h3 class="topContent"><i class="fas fa-book-open"></i> <cfif session.isMobile><cfoutput>#application.blog.t("pods.collectionsShort")#</cfoutput><cfelse><cfoutput>#application.blog.t("pods.collections")#</cfoutput></cfif></h3>
							<cfinclude template="pages.cfm">
						</span>
				   	</div>
					</cfmodule>
				</cfif>
				<cfsilent>
					<!--- *******************************************************************************************************
						Homepage Pages. Only shows when Configure Homepage's "A specific page" mode currently has 1+ pages
						selected - not every Page on the site, just whichever one(s) are live on the homepage right now.
						Listed in the SAME order they were selected (matching the homepage's own card order), not
						alphabetically - this list is always short (only ever what's on the homepage), so echoing the
						admin's own chosen order is more useful than re-sorting a handful of items by name.
					**********************************************************************************************************--->
					<cfscript>
						cfinvoke(component=application.blog.themes, method="isContentTemplateActive", returnvariable="isActive") {
							cfinvokeargument(name="contentTemplate", value="homepagePagesPod");
						}
						homepageSettingsForPod = application.blog.pageCollections.getHomepageSettings();
						homepagePagesForPod = [];
						// Only the 2+-pages case - exactly 1 page is the single-page-takeover override (pageTypeId=9), which IS the homepage itself, not a pod pointing at it.
						if (homepageSettingsForPod.showPages and listLen(homepageSettingsForPod.pageIdList) gt 1) {
							cfloop(list=homepageSettingsForPod.pageIdList, index="oneHomepagePageId") {
								onePageForPod = entityLoadByPK("Post", oneHomepagePageId);
								if (isObject(onePageForPod)) {
									arrayAppend(homepagePagesForPod, { title: onePageForPod.getTitle(), link: application.blog.makeLink(postId=oneHomepagePageId) });
								}
							}
						}
						if (session.isMobile) {
							cacheName = "homepagePagesPodMobile";
						} else {
							cacheName = "homepagePagesPod";
						}
						if (darkTheme) {
							cacheName = "homepagePagesPodDark";
						}
					</cfscript>
				</cfsilent>
				<!--- Only with pages to list (2026-10-22), not an empty box. --->
				<cfif arrayLen(homepagePagesForPod)>
					<cfmodule template="#application.baseUrl#/includes/helpers/galaxieCache.cfm" cachename="#cachename#" scope="html" file="#application.baseUrl#/cache/pods/#cacheName#.cfm" disabled="#application.disableCache#">
					<div class="widget k-content flexItem">
						<span class="innerContentContainer">
							<h3 class="topContent"><i class="fa-regular fa-file-lines"></i> <cfoutput>#application.blog.t("pods.featuredPages")#</cfoutput></h3>
							<cfinclude template="homepagePages.cfm">
						</span>
				   	</div>
					</cfmodule>
				</cfif>
				<cfsilent>

					<!--- *******************************************************************************************************
						Recent posts
					**********************************************************************************************************--->
					<!--- Is the template active? --->
					<cfscript>
						cfinvoke(component=application.blog.themes, method="isContentTemplateActive", returnvariable="isActive") {
							cfinvokeargument(name="contentTemplate", value="recentPostsPod");
						}
						// Cache notes: We're saving this indefinately to the file system and will be updated if the blog owner changes the content. We need to differentiate between the dark theme and light themes in the key.
						if (session.isMobile) {
							cacheName = "recentPostsMobile";
						} else {
							cacheName = "recentPosts";
						}
						// Dark theme
						if (darkTheme) {
							cacheName = "recentPostsDark";
						}
					</cfscript>
				</cfsilent>
				<cfif isActive>
					<cfmodule template="#application.baseUrl#/includes/helpers/galaxieCache.cfm" cachename="#cachename#" scope="html" file="#application.baseUrl#/cache/pods/#cacheName#.cfm" disabled="#application.disableCache#">
					<div class="widget k-content flexItem">
						<span class="innerContentContainer">
							<h3 class="topContent"><i class="far fa-newspaper"></i> <cfoutput>#application.blog.t("pods.recentPosts")#</cfoutput></h3>
							<cfinclude template="recent.cfm">
						</span>
				   	</div>
					</cfmodule>
				</cfif>
				<cfsilent>
					<!--- *******************************************************************************************************
						Recent comments
					**********************************************************************************************************--->
					<!--- Is the template active? --->
					<cfscript>
						cfinvoke(component=application.blog.themes, method="isContentTemplateActive", returnvariable="isActive") {
							cfinvokeargument(name="contentTemplate", value="recentCommentsPod");
						}
						// Cache notes: We're saving this to the file system and will update if a new comment has been made scope. We need to differentiate between the side bar tpe in the key.
						if (sideBarType eq "div") {
							cacheName = "recentCommentsDiv";
						} else {
							cacheName = "recentCommentsPanel";
						}
						// Dark theme
						if (darkTheme) {
							cacheName = cacheName & "Dark";
						}
						// Moblile cache key.
						if (session.isMobile) {
							cacheName = cacheName & "Moblile";
						}
					</cfscript>
				</cfsilent>
				<cfif isActive>
					<cfmodule template="#application.baseUrl#/includes/helpers/galaxieCache.cfm" cachename="#cachename#" scope="html" file="#application.baseUrl#/cache/pods/#cacheName#.cfm" disabled="#application.disableCache#">
					<div class="widget k-content flexItem">
						<span class="innerContentContainer">
							<h3 class="topContent"><i class="fas fa-comments"></i> <cfoutput>#application.blog.t("pods.recentComments")#</cfoutput></h3>
							<!---Problems with the recent comments code.--->
							<!--- galaxieRecentComments (2026-11-07): refilled by live updates when a comment comes in. --->
							<div class="galaxieRecentComments" data-side-bar="<cfoutput>#encodeForHtmlAttribute(sideBarType)#</cfoutput>" data-modern="<cfoutput>#modernTheme ? 1 : 0#</cfoutput>" data-dark="<cfoutput>#darkTheme ? 1 : 0#</cfoutput>"><cfinclude template="recentcomments.cfm"></div>
						</span>	
					</div>
					</cfmodule>
				</cfif>
				<cfsilent>
					<!--- *******************************************************************************************************
						Categories
					**********************************************************************************************************--->
					<!--- Is the template active? --->
					<cfscript>
						cfinvoke(component=application.blog.themes, method="isContentTemplateActive", returnvariable="isActive") {
							cfinvokeargument(name="contentTemplate", value="categoriesPod");
						}
						// Cache notes: We're saving this to the file sytem and will refresh it once a new post has been made. We need to save the dark theme.
						if (darkTheme) {
							cacheName = "archivesDark";
						} else {
							cacheName = "archives";
						}
					</cfscript>
				</cfsilent>
				<cfif isActive>
					<cfmodule template="#application.baseUrl#/includes/helpers/galaxieCache.cfm" cachename="#cachename#" scope="html" file="#application.baseUrl#/cache/pods/#cacheName#.cfm" disabled="#application.disableCache#">
					<div class="widget k-content flexItem">
						<span class="innerContentContainer">
							<h3 class="topContent"><i class="fas fa-tags"></i> <cfoutput>#application.blog.t("pods.categoryArchives")#</cfoutput></h3>
							<cfinclude template="archives.cfm">
						</span>
					</div>
					</cfmodule>
				</cfif>
				<cfsilent>
					<!--- *******************************************************************************************************
						Monthly archives
					**********************************************************************************************************--->
					<!--- Is the template active? --->
					<cfscript>
						cfinvoke(component=application.blog.themes, method="isContentTemplateActive", returnvariable="isActive") {
							cfinvokeargument(name="contentTemplate", value="monthlyArchivesPod");
						}
						// Cache notes: We're saving this to the application scope. We need to differentiate between the dark theme and light themes in the key. The timeout is set to 24 hours
						cacheName = "monthyArchives";
						// Dark theme
						if (darkTheme) {
							cacheName = cacheName & "Dark";
						}
					</cfscript>
				</cfsilent>
				<cfif isActive>
					<cfmodule template="#application.baseUrl#/includes/helpers/galaxieCache.cfm" cachename="#cachename#" scope="html" file="#application.baseUrl#/cache/pods/#cacheName#.cfm" disabled="#application.disableCache#">
					<div class="widget k-content flexItem">
						<span class="innerContentContainer">
							<h3 class="topContent"><i class="fas fa-archive"></i> <cfoutput>#application.blog.t("pods.monthlyArchives")#</cfoutput></h3>
							<cfinclude template="monthlyarchives.cfm">
						</span>
					</div>
					</cfmodule>
				</cfif>
				<cfsilent>
					<!--- *******************************************************************************************************
						Calendar
					**********************************************************************************************************--->
					<!--- Notes: 
					1: this widget is always active in this version as it does not have custom output. I need to change this in a later version
					2: the calendar widget is the last item on this page as when using touch devices, it is hard to find space to touch scroll.--->

					<!--- Cache notes: We're saving this to the application scope. We need to save the sideBarPanelType. The timeout is set to 1 hour --->
					<cfscript>
						if (sideBarType eq 'div') {
							cacheName = "calendarDiv";
						} else if (sideBarType eq 'panel') {
							cacheName = "calendarPanel";
						}
					</cfscript>
				</cfsilent>
					<cfmodule template="#application.baseUrl#/includes/helpers/galaxieCache.cfm" cachename="#cachename#" scope="application" file="#application.baseUrl#/cache/pods/#cacheName#.cfm" timeout="#(60*60)#" debug="false" disabled="#application.disableCache#">
					<div class="widget k-content flexItem">
						<span class="innerContentContainer">
							<h3 class="topContent"><i class="far fa-calendar-alt"></i> <cfoutput>#application.blog.t("pods.calendar")#</cfoutput></h3>
							<div class="calendar">
								<cfinclude template="calendar.cfm">
							</div>
						</span>
					</div>
					</cfmodule>					

					<!---Put some white space underneath the calendar.--->
					&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;<br/>

					&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;<br/>
					&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;<br/>
					&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;<br/>
					&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;<br/>
					&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;<br/>
					&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;<br/>
					&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;<br/>
					&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;<br/>
					&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;<br/>
					&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;<br/>
					&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;<br/>
					&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;<br/>
					&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;<br/>
					&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;<br/>
					&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;<br/>

				</aside>