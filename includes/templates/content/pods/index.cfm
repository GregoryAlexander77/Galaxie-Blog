				<cfsilent>
				<!--- We need a sideBarType argument supplied prior to the include of this template. --->
				<!--- Get the attributes that were sent in the cfmodule tag from the index.cfm page. --->
				<cfset sideBarType = attributes.sideBarType>
				<cfset scriptTypeString = attributes.scriptTypeString>
				<cfset materialTheme = attributes.materialTheme>
				<cfset modernTheme = attributes.modernTheme>
				<cfset darkTheme = attributes.darktheme>
					
				<!--- Is there a URL rewrite rule in place? If so, we need to eliminate the 'index.cfm' string from all of our links. A rewrite rule on the server allows the blog owners to to obsfucate the 'index.cfm' string from the URL. This setting is in the application.cfc template. --->
				<cfif application.serverRewriteRuleInPlace>
					<cfset thisUrl = replaceNoCase(application.baseUrl, '/index.cfm', '')>
				<cfelse>
					<cfset thisUrl = application.baseUrl>
				</cfif>
				
				<!--- Set the button styles for the pods. --->
				<cfif materialTheme>
					<cfif session.isMobile>
						<cfset kendoButtonStyle = "width:90px; font-size:0.55em;">
					<cfelse>	
						<cfset kendoButtonStyle = "width:125px; font-size:0.70em;">
					</cfif>
				<cfelse><!---<cfif materialTheme>--->
					<cfif session.isMobile>
						<cfset kendoButtonStyle = "width:90px; font-size:0.75em;">
					<cfelse>	
						<cfset kendoButtonStyle = "width:125px; font-size:0.875em;">
					</cfif>
				</cfif><!---<cfif materialTheme>--->
							
				</cfsilent>
				<aside>
				<cfsilent>
					<!--- *******************************************************************************************************
						Download 
					**********************************************************************************************************--->
					<!--- Is the template active? --->
					<cfinvoke component="#application.blog.themes#" method="isContentTemplateActive" returnvariable="isActive">
						<cfinvokeargument name="contentTemplate" value="downloadPod">
					</cfinvoke>

					<!--- Cache notes: We're saving this to the file system. We need to save the dark theme. The timeout is set indefinately and will be updated if the user changes the content --->
					<cfif darkTheme>
						<cfset cacheName = "blogDownloadDark">
					<cfelse>
						<cfset cacheName = "blogDownload">
					</cfif>
				</cfsilent>
				<cfif isActive>
					<cfmodule template="#application.baseUrl#/includes/helpers/galaxieCache.cfm" cachename="#cachename#" scope="html" file="#application.baseUrl#/cache/pods/#cacheName#.cfm" disabled="#application.disableCache#">
					<div class="widget k-content flexItem">
						<span class="innerContentContainer">
							<h3 class="topContent"><i class="fas fa-file-download"></i> Download Galaxie Blog</h3>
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
					<cfinvoke component="#application.blog.themes#" method="isContentTemplateActive" returnvariable="isActive">
						<cfinvokeargument name="contentTemplate" value="subscribePod">
					</cfinvoke>
				</cfsilent>
				<cfif isActive>
					<div class="widget k-content flexItem">
						<span class="innerContentContainer">
							<h3 class="topContent"><i class="fas fa-envelope-open-text"></i> Subscribe</h3>
							<div class="calendar">
								<cfinclude template="subscribe.cfm">
							</div>
							<br/>
						</span>
				   </div>
				</cfif>
				<cfsilent>
					<!--- *******************************************************************************************************
						Upcoming Events (2026-10-15): the next few events (models/Events.cfc renderPodHtml). Shown only when there
						are upcoming events; Themes can switch it off (content template upcomingEventsPod, added by ensurePodTemplate).
						Cached for an hour, so finished events drop off, and cleared when an event changes (Events.cfc flushListings).
					**********************************************************************************************************--->
					<cfset isActive = false>
					<cfif structKeyExists(application, "events") and not application.blog.isOff("eventsPod")>
						<cfset application.events.ensurePodTemplate()>
						<cfinvoke component="#application.blog.themes#" method="isContentTemplateActive" returnvariable="isActive">
							<cfinvokeargument name="contentTemplate" value="upcomingEventsPod">
						</cfinvoke>
					</cfif>
					<cfset cacheName = "upcomingEventsPod" & (session.isMobile ? "Mobile" : "")>
				</cfsilent>
				<cfif isActive>
					<cfmodule template="#application.baseUrl#/includes/helpers/galaxieCache.cfm" cachename="#cacheName#" scope="html" file="#application.baseUrl#/cache/events/#cacheName#.cfm" timeout="#(60*60)#" disabled="#application.disableCache#">
					<cfset upcomingEventsPodHtml = "">
					<cftry>
						<cfset upcomingEventsPodHtml = application.events.renderPodHtml()>
						<cfcatch type="any"></cfcatch>
					</cftry>
					<cfif len(upcomingEventsPodHtml)>
					<div class="widget k-content flexItem">
						<span class="innerContentContainer">
							<h3 class="topContent"><i class="fas fa-calendar-alt"></i> Upcoming Events</h3>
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
					<cfinvoke component="#application.blog.themes#" method="isContentTemplateActive" returnvariable="isActive">
						<cfinvokeargument name="contentTemplate" value="cfBlogsFeedPod">
					</cfinvoke>

					<!--- Set up cache. We are going to store this in application scope and timeout after 30 minutes --->
					<cfif session.isMobile>
						<cfset cacheName = "podRssFeedMobile">
					<cfelse>
						<cfset cacheName = "podRssFeed">
					</cfif>
				</cfsilent>
				<cfif isActive and not application.blog.isOff("feedPod")>
					<!--- Not cached as html (2026-10-27): feed.cfm keeps the feed in memory and refreshes it in the background, so the newest copy shows as soon as it has been read. --->
					<div class="widget k-content flexItem">
						<span class="innerContentContainer">
							<h3 class="topContent"><i class="fas fa-rss-square"></i> CfBlogs.org Feed</h3>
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
					<cfinvoke component="#application.blog.themes#" method="isContentTemplateActive" returnvariable="isActive">
						<cfinvokeargument name="contentTemplate" value="pagePod">
					</cfinvoke>
						
					<!--- 
					********* Content template common logic *********
					Other than setting the thisTemplate var, this logic is identical for most of the content output templates --->
					<cfset thisTemplate = "pagePod">
					<!--- The following logic does not need to be modified and will work with most of the content output templates --->
					<!--- Reset our display content output var --->
					<cfset displayContentOutputData = false>
					<!--- This template drives the navigation menu and is a unordered HTML list. This template uses the getContentOutputData function to determine the content. It will display custom content that is in the database or use the default code below if no custom code exists  --->
					<cfinvoke component="#application.blog.themes#" method="getContentOutputData" returnvariable="contentOutputData">
						<cfinvokeargument name="contentTemplate" value="#thisTemplate#">
						<cfinvokeargument name="isMobile" value="#session.isMobile#">
						<cfif isDefined("URL.optArgs") and len(URL.optArgs)>
							<cfinvokeargument name="themeRef" value="#URL.optArgs#">
						</cfif>
					</cfinvoke>		
					<!--- Determine if we should display the data or use the default HTML --->
					<cfif len(contentOutputData)>
						<cfset displayContentOutputData = true>		
					</cfif>
					<!--- ********* End content template logic *********--->

					<!--- Pages are organized into Page Collections now, not Categories (see [[front-page-page-groups-design-rethink]]) - this pod lists every visible (2+ member) Collection, same as Configure Homepage's own picker and the /collections page. --->
					<cfset getPages = application.blog.pageCollections.getEligiblePageCollectionsForHomepage()>

					<!--- Cache notes: We're saving this indefinately to the file system and will be updated if the blog owner changes the content. We need to differentiate between the dark theme and light themes in the key. --->
					<cfif session.isMobile>
						<cfset cacheName = "pagePodMobile">
					<cfelse>
						<cfset cacheName = "pagePod">
					</cfif>
					<!--- Dark theme --->
					<cfif darkTheme>
						<cfset cacheName = "pagePodDark">
					</cfif>
				</cfsilent>
				<!--- Only with something to list, or the owner's own content for it (2026-10-22: gregoryalexander.com, with no collections, showed an empty Page Collections box). --->
				<cfif displayContentOutputData or arrayLen(getPages)>
					<cfmodule template="#application.baseUrl#/includes/helpers/galaxieCache.cfm" cachename="#cachename#" displayContentOutputData="#displayContentOutputData#" getPages="#getPages#" scope="html" file="#application.baseUrl#/cache/pods/#cacheName#.cfm" disabled="#application.disableCache#">
					<div class="widget k-content flexItem">
						<span class="innerContentContainer">
							<h3 class="topContent"><i class="fas fa-book-open"></i> <cfif session.isMobile>Collections<cfelse>Page Collections</cfif></h3>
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
					<cfinvoke component="#application.blog.themes#" method="isContentTemplateActive" returnvariable="isActive">
						<cfinvokeargument name="contentTemplate" value="homepagePagesPod">
					</cfinvoke>
					<cfset homepageSettingsForPod = application.blog.pageCollections.getHomepageSettings()>
					<cfset homepagePagesForPod = []>
					<!--- Only the 2+-pages case - exactly 1 page is the single-page-takeover override (pageTypeId=9), which IS the homepage itself, not a pod pointing at it. --->
					<cfif homepageSettingsForPod.showPages and listLen(homepageSettingsForPod.pageIdList) gt 1>
						<cfloop list="#homepageSettingsForPod.pageIdList#" index="oneHomepagePageId">
							<cfset onePageForPod = entityLoadByPK("Post", oneHomepagePageId)>
							<cfif isObject(onePageForPod)>
								<cfset arrayAppend(homepagePagesForPod, { title: onePageForPod.getTitle(), link: application.blog.makeLink(postId=oneHomepagePageId) })>
							</cfif>
						</cfloop>
					</cfif>
					<cfif session.isMobile>
						<cfset cacheName = "homepagePagesPodMobile">
					<cfelse>
						<cfset cacheName = "homepagePagesPod">
					</cfif>
					<cfif darkTheme>
						<cfset cacheName = "homepagePagesPodDark">
					</cfif>
				</cfsilent>
				<!--- Only with pages to list (2026-10-22), not an empty box. --->
				<cfif arrayLen(homepagePagesForPod)>
					<cfmodule template="#application.baseUrl#/includes/helpers/galaxieCache.cfm" cachename="#cachename#" scope="html" file="#application.baseUrl#/cache/pods/#cacheName#.cfm" disabled="#application.disableCache#">
					<div class="widget k-content flexItem">
						<span class="innerContentContainer">
							<h3 class="topContent"><i class="fa-regular fa-file-lines"></i> Featured Pages</h3>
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
					<cfinvoke component="#application.blog.themes#" method="isContentTemplateActive" returnvariable="isActive">
						<cfinvokeargument name="contentTemplate" value="recentPostsPod">
					</cfinvoke>

					<!--- Cache notes: We're saving this indefinately to the file system and will be updated if the blog owner changes the content. We need to differentiate between the dark theme and light themes in the key. --->
					<cfif session.isMobile>
						<cfset cacheName = "recentPostsMobile">
					<cfelse>
						<cfset cacheName = "recentPosts">
					</cfif>
					<!--- Dark theme --->
					<cfif darkTheme>
						<cfset cacheName = "recentPostsDark">
					</cfif>
				</cfsilent>
				<cfif isActive>
					<cfmodule template="#application.baseUrl#/includes/helpers/galaxieCache.cfm" cachename="#cachename#" scope="html" file="#application.baseUrl#/cache/pods/#cacheName#.cfm" disabled="#application.disableCache#">
					<div class="widget k-content flexItem">
						<span class="innerContentContainer">
							<h3 class="topContent"><i class="far fa-newspaper"></i> Recent Posts</h3>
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
					<cfinvoke component="#application.blog.themes#" method="isContentTemplateActive" returnvariable="isActive">
						<cfinvokeargument name="contentTemplate" value="recentCommentsPod">
					</cfinvoke>
						
					<!--- Cache notes: We're saving this to the file system and will update if a new comment has been made scope. We need to differentiate between the side bar tpe in the key. --->
					<cfif sideBarType eq "div">
						<cfset cacheName = "recentCommentsDiv">
					<cfelse>
						<cfset cacheName = "recentCommentsPanel">
					</cfif>
					<!--- Dark theme --->
					<cfif darkTheme>
						<cfset cacheName = cacheName & "Dark">
					</cfif>
					<!--- Moblile cache key.--->	
					<cfif session.isMobile>
						<cfset cacheName = cacheName & "Moblile">
					</cfif>
				</cfsilent>
				<cfif isActive>
					<cfmodule template="#application.baseUrl#/includes/helpers/galaxieCache.cfm" cachename="#cachename#" scope="html" file="#application.baseUrl#/cache/pods/#cacheName#.cfm" disabled="#application.disableCache#">
					<div class="widget k-content flexItem">
						<span class="innerContentContainer">
							<h3 class="topContent"><i class="fas fa-comments"></i> Recent Comments</h3>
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
					<cfinvoke component="#application.blog.themes#" method="isContentTemplateActive" returnvariable="isActive">
						<cfinvokeargument name="contentTemplate" value="categoriesPod">
					</cfinvoke>

					<!--- Cache notes: We're saving this to the file sytem and will refresh it once a new post has been made. We need to save the dark theme. --->
					<cfif darkTheme>
						<cfset cacheName = "archivesDark">
					<cfelse>
						<cfset cacheName = "archives">
					</cfif>
				</cfsilent>
				<cfif isActive>
					<cfmodule template="#application.baseUrl#/includes/helpers/galaxieCache.cfm" cachename="#cachename#" scope="html" file="#application.baseUrl#/cache/pods/#cacheName#.cfm" disabled="#application.disableCache#">
					<div class="widget k-content flexItem">
						<span class="innerContentContainer">
							<h3 class="topContent"><i class="fas fa-tags"></i> Category Archives</h3>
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
					<cfinvoke component="#application.blog.themes#" method="isContentTemplateActive" returnvariable="isActive">
						<cfinvokeargument name="contentTemplate" value="monthlyArchivesPod">
					</cfinvoke>

					<!--- Cache notes: We're saving this to the application scope. We need to differentiate between the dark theme and light themes in the key. The timeout is set to 24 hours --->
					<cfset cacheName = "monthyArchives">
					<!--- Dark theme --->
					<cfif darkTheme>
						<cfset cacheName = cacheName & "Dark">
					</cfif>
				</cfsilent>
				<cfif isActive>
					<cfmodule template="#application.baseUrl#/includes/helpers/galaxieCache.cfm" cachename="#cachename#" scope="html" file="#application.baseUrl#/cache/pods/#cacheName#.cfm" disabled="#application.disableCache#">
					<div class="widget k-content flexItem">
						<span class="innerContentContainer">
							<h3 class="topContent"><i class="fas fa-archive"></i> Monthly Archives</h3>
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
					<cfif sideBarType eq 'div'>
						<cfset cacheName = "calendarDiv">
					<cfelseif sideBarType eq 'panel'>
						<cfset cacheName = "calendarPanel">
					</cfif>
				</cfsilent>
					<cfmodule template="#application.baseUrl#/includes/helpers/galaxieCache.cfm" cachename="#cachename#" scope="application" file="#application.baseUrl#/cache/pods/#cacheName#.cfm" timeout="#(60*60)#" debug="false" disabled="#application.disableCache#">
					<div class="widget k-content flexItem">
						<span class="innerContentContainer">
							<h3 class="topContent"><i class="far fa-calendar-alt"></i> Blog Calendar</h3>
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