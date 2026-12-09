<cfcomponent displayName="Galaxie" output="true" hint="Galaxie Blog's main cfc. Handles database and other system functions. Originally written by Raymond Camden">

	<!--- Load utils imediately. --->
	<cfset variables.utils = createObject("component", application.utilsComponentPath)>
	<!--- Roles --->
	<cfset variables.roles = structNew()>
	<!--- Instantiate the Render.cfc to render stuff. This may fail when initally installing the blog with Lucee --->
	<cftry>
		<cfobject component="#application.rendererComponentPath#" name="RendererObj">
		<!--- Object to send mail --->
		<cfobject component="#application.utilsComponentPath#" name="UtilsObj">
	<cfcatch type="any"></cfcatch>
	</cftry>
		
	<!---//*****************************************************************************************
		Version
	//******************************************************************************************--->
		
	<!--- Current blog version (This is hardcoded, for now...) --->
	<cfset version = "5.2" />
	<cfset versionName = "5.2 (Watch Dog)" />
	<cfset versionDate =  "December 7th 2026">

	<!--- Require version 9 or higher as we are using ORM --->
	<cfset majorVersion = listFirst(server.coldfusion.productversion)>
	<cfset minorVersion = listGetAt(server.coldfusion.productversion,2,".,")>
	<cfset cfversion = majorVersion & "." & minorVersion>
	<cfif (server.coldfusion.productname is "ColdFusion Server" and cfversion lte 9)>
		<cfset variables.utils.throw("Blog must be run under ColdFusion 9 or higher.")>
	</cfif>
	<cfset variables.isColdFusionMX8 = server.coldfusion.productname is "ColdFusion Server" and cfversion gte 8>

	<!--- cfg file --->
	<!--- 2026-11-22: config/galaxie.ini.cfm (it was blog.ini.cfm, next to this file in org/camden/blog). --->
	<cfset variables.cfgFile = application.blogIniPath>

	<!--- used for rendering --->
	<cfset variables.renderMethods = structNew()>

	<!--- used for settings --->
	<cfset variables.instance = "">

	<!--- Note: when adding a new element in the settings page, you must put it here if it is usign Raymond's logic in blog.cfc. If you don't , you will get a 'xx is not a valid property.' error thrown from the utils.cfc, the new property has not been added to this list. --->
	<cffunction name="init" access="public" returnType="Galaxie" output="false"
		hint="Initialize the blog engine">

		<cfargument name="name" type="string" required="false" default="default" hint="Blog name, defaults to default in galaxie.ini.cfm">
		<cfargument name="instanceData" type="struct" required="false" hint="Allows you to specify BlogCFC info at runtime.">

		<cfset var renderDir = "">
		<cfset var renderCFCs = "">
		<cfset var cfcName = "">
		<cfset var md = "">

		<cfif isDefined("arguments.instanceData")>
			<cfset instance = duplicate(arguments.instanceData)>
		<cfelse>
			<cfif not listFindNoCase(structKeyList(getProfileSections(variables.cfgFile)),name)>
				<cfset variables.utils.throw("#arguments.name# isn't registered as a valid blog.")>
			</cfif>
			<cfset instance = structNew()>
			<cfset instance.dsn = variables.utils.configParam(variables.cfgFile,arguments.name,"dsn")>
			<cfset instance.username = variables.utils.configParam(variables.cfgFile,arguments.name,"username")>
			<cfset instance.password = variables.utils.configParam(variables.cfgFile,arguments.name,"password")>
			<!--- The values from the Blog and BlogOption rows (2026-11-23): their own function, so each request can refresh them without making a new Galaxie.cfc. --->
			<cfset refreshInstanceData()>
		</cfif>

		<!--- Name the blog --->
		<cfset instance.name = arguments.name>

		<!--- If FailTo is blank, use Admin email --->
		<cfif instance.failTo is "">
			<cfset instance.failTo = instance.ownerEmail>
		</cfif>

		<!--- The services split out of this component (2026-11-22). Made last, so they see the settings above. Pages reach them as
		application.blog.posts, application.blog.comments and so on. --->
		<!--- The events (2026-11-22, Hooks.cfc): first, so every service can announce. --->
		<cfset this.hooks = createObject("component", application.modelsComponentPath & ".services.Hooks").init(this)>
		<!--- Outgoing webhooks (2026-11-22): listen to every event, once per start of the blog. --->
		<cfset this.webhooks = createObject("component", application.modelsComponentPath & ".services.Webhooks").init()>
		<cftry><cfset this.webhooks.ensureListening(this.hooks)><cfcatch type="any"></cfcatch></cftry>
		<!--- The public API, v1 (2026-11-23): api/v1/index.cfm; its change log listens to the post events. --->
		<cfset this.publicApi = createObject("component", application.modelsComponentPath & ".services.PublicApi").init()>
		<cftry><cfset this.publicApi.ensureListening(this.hooks)><cfcatch type="any"></cfcatch></cftry>
		<!--- Plugins (2026-11-23): loaded by ensureListeners, which Application.cfc calls once application.blog is in place. --->
		<cfset this.plugins = createObject("component", application.modelsComponentPath & ".services.Plugins").init()>
		<!--- Share buttons under posts (2026-11-23): models/services/Sharing.cfc. --->
		<cfset this.sharing = createObject("component", application.modelsComponentPath & ".services.Sharing").init()>
		<cfset this.posts = createObject("component", application.modelsComponentPath & ".services.Posts").init(this)>
		<cfset this.comments = createObject("component", application.modelsComponentPath & ".services.Comments").init(this)>
		<cfset this.categories = createObject("component", application.modelsComponentPath & ".services.Categories").init(this)>
		<cfset this.tags = createObject("component", application.modelsComponentPath & ".services.Tags").init(this)>
		<cfset this.pageCollections = createObject("component", application.modelsComponentPath & ".services.PageCollections").init(this)>
		<cfset this.media = createObject("component", application.modelsComponentPath & ".services.Media").init(this)>
		<cfset this.themes = createObject("component", application.modelsComponentPath & ".services.Themes").init(this)>
		<cfset this.users = createObject("component", application.modelsComponentPath & ".services.Users").init(this)>
		<cfset this.visitors = createObject("component", application.modelsComponentPath & ".services.Visitors").init(this)>
		<cfset this.feeds = createObject("component", application.modelsComponentPath & ".services.Feeds").init(this)>
		<cfreturn this>

	</cffunction>
			
	<!---//*****************************************************************************************
		Check to see if ORM is loaded TODO
	//******************************************************************************************--->
			
	<cffunction name="doOrmReload" access="public" output="false" returntype="boolean" 
		hint="Since CF2021, there is an ORM related error that says 'org.hibernate.QueryException: could not resolve property: DisplayBlogName'. This error occurs daily for some odd reason, but is resolved when ORM is reloaded. Check the query to see if it throws an exception and reload ORM if the error occurs">
		
		<cfset reloadOrm = false>
			
		<cftry>
			<cfquery name="Data" dbtype="hql">
				SELECT new Map (
					ThemeSettingRef.DisplayBlogName as DisplayBlogName
				)
				FROM 
					Theme as Theme
			</cfquery>
			<cfcatch type="any">
				<cfset reloadOrm = true>
			</cfcatch>
		</cftry>
				
		<cfreturn reloadOrm>
		
	</cffunction>
					
	<!---//*****************************************************************************************
		Helper functions
	//******************************************************************************************--->
			
	<cffunction name="currentRequestUri" access="public" returntype="string" output="false"
			hint="The path of the page being viewed, ie /blog/index.cfm/privacy (2026-10-31). Adobe ColdFusion and Lucee give it through getPageContext().getRequest().getRequestURI(); BoxLang's page context has no getRequestURI, so there it is made from the CGI scope.">
		<cftry>
			<cfreturn getPageContext().getRequest().getRequestURI()>
			<cfcatch type="any">
				<cfreturn cgi.script_name & cgi.path_info>
			</cfcatch>
		</cftry>
	</cffunction>

	<cffunction name="getWebPath" access="public" output="false" returntype="string" 
		hint="Gets the absolute path to the current web folder. If your blog is at https://www.gregoryalexander.com/blog/ for example, this should return '/blog/'. There is another script that Dan wrote (see  https://blog.pengoworks.com/index.cfm/2008/5/8/Getting-the-URLweb-folder-path-in-ColdFusion) with the same name, however, that particular function does not provide a path if you just provide a simple URL (ie http://www.google.com). I need to return a blank string if the URL does not contain a forward slash.">

		<cfargument name="url" required="false" default="#currentRequestUri()#" hint="Defaults to the current path_info. When viewing pages outside of the main site, we can pass in the root URL, for example from the database." />

		<!--- Replace the index.cfm, index2.cfm, etc (I often develop a new page by appending a 2 after 'index'). Note: we also want to remove the forward slash in the URL. --->
		<cfset cleanedUrl = replaceNoCase(arguments.url, "/index.cfm", "")>
		<cfset cleanedUrl = replaceNoCase(cleanedUrl, "/index2.cfm", "")>

		<!--- Get the parts of the URL --->
		<cfset urlParts = reMatch(
			"^\w+://|[^\/:]+|[\w\W]*$",
			 cleanedUrl
			) />

		<!--- If the blog is installed in the root directory, the urlParts[3] will not be defined and it will raise an error. --->
		<cftry>
			<cfset webPath = urlParts[3]>
			<cfcatch type="any">
				<!--- Return a blank string --->
				<cfset webPath = "">
			</cfcatch>
		</cftry>

		<!--- Return it --->
		<cfreturn webPath>
	</cffunction>
			
	<!--- Determine the base path from the page that is being viewed. --->
	<cffunction name="getBaseUrlFromDatabase" access="public" returntype="string" output="no" hint="This returns the path of the blog from the database. This value was set into the Blog URL field by the blog owner during installation.">
		
		<!--- Get the blog URL from the database and remove the index.cfm extension. --->
		<cfset baseUrl = reReplace(application.BlogDbObj.getBlogUrl(), "(.*)/.cfm", "\1") />
		
		<cfreturn baseUrl>
	</cffunction>
		
	<cffunction name="getBaseUrlFromPage" access="public" returntype="string" output="no" hint="This returns the path of the blog by inspecting the page that the blog resides in.">
		
		<cfset baseUrl = reReplace(currentRequestUri(), "(.*)/.cfm", "\1") />
		
		<cfreturn baseUrl>
	</cffunction>
		
	<cffunction name="getVersion" access="public" returnType="string" output="false"
				hint="Returns the version of the blog.">
		<cfreturn variables.version>
	</cffunction>

	<cffunction name="getVersionName" access="public" returnType="string" output="false"
				hint="Returns the version of the blog.">
		<cfreturn variables.versionName>
	</cffunction>
		
	<cffunction name="getVersionDate" access="public" returnType="string" output="false"
				hint="Returns the version of the blog.">
		<cfreturn variables.versionDate>
	</cffunction>
		
	<!--- Get the server offset value. This is used when the server is not in the same time zone as the user. --->
	<cffunction name="getOffsetTime" access="public" output="false">
		<cfargument name="serverTimeZoneOffset" type="numeric" required="true">
		<cfargument name="date" type="date" required="true">

		<!---Add or subtract the date with the server time zone offset value.--->
		<cfset dateWithServerTimeOffset = dateAdd( "h", arguments.serverTimeZoneOffset, arguments.date )>

		<!--- Return it. --->
		<cfreturn dateWithServerTimeOffset>

	</cffunction>
	
	<cffunction name="getScriptTypeString" access="public" output="false">
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var scriptTypeString = "">
		<!--- Set the type string --->
		<cfif application.deferScriptsAndCss>
			<!--- Defers the loading of the script and css using the deferjs library. --->
			<cfset scriptTypeString = "deferjs">
		<cfelse>
			<cfset scriptTypeString = "text/javascript">
		</cfif>
		
		<cfreturn scriptTypeString>
			
	</cffunction>
					
	<cffunction name="developerCopyOn" access="public" returnType="boolean" output="false" hint="Whether error emails also go to Galaxie Blog's developer (2026-11-04): the owner's choice in Blog Options, off unless ticked. Read once and kept in application.galaxieDeveloperCopy; Blog Options clears it when saved.">
		<cfif not structKeyExists(application, "galaxieDeveloperCopy")>
			<cftry>
				<cfset application.galaxieDeveloperCopy = application.events.getSetting(0, "developerCopy", "0") eq "1">
				<cfcatch type="any"><cfreturn false></cfcatch>
			</cftry>
		</cfif>
		<cfreturn application.galaxieDeveloperCopy>
	</cffunction>

	<cffunction name="getErrorDigest" access="public" returnType="any" output="false" hint="The nightly error summary (models/ErrorDigest.cfc, 2026-10-18), created on first use and kept in application.errorDigest.">
		<cfif not structKeyExists(application, "errorDigest")>
			<cflock name="galaxieErrorDigestCreate_#application.applicationName#" type="exclusive" timeout="10">
				<cfif not structKeyExists(application, "errorDigest")>
					<cfset application.errorDigest = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".models.ErrorDigest" : "models.ErrorDigest")>
				</cfif>
			</cflock>
		</cfif>
		<cfreturn application.errorDigest>
	</cffunction>

	<cffunction name="getSetup" access="public" returnType="any" output="false" hint="The Site Wizard's saves (models/Setup.cfc, 5.0), created on first use - kept here like getScenes, so a reinit picks up a changed Setup.cfc.">
		<cfif not structKeyExists(variables, "setupObj")>
			<cflock name="galaxieSetupCreate_#application.applicationName#" type="exclusive" timeout="10">
				<cfif not structKeyExists(variables, "setupObj")>
					<cfset variables.setupObj = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".models.Setup" : "models.Setup")>
				</cfif>
			</cflock>
		</cfif>
		<cfreturn variables.setupObj>
	</cffunction>

	<cffunction name="getAdminHome" access="public" returnType="any" output="false" hint="The admin home's Up next suggestions (models/AdminHome.cfc, 5.0), created on first use - kept here like getSetup.">
		<cfif not structKeyExists(variables, "adminHomeObj")>
			<cflock name="galaxieAdminHomeCreate_#application.applicationName#" type="exclusive" timeout="10">
				<cfif not structKeyExists(variables, "adminHomeObj")>
					<cfset variables.adminHomeObj = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".models.AdminHome" : "models.AdminHome")>
				</cfif>
			</cflock>
		</cfif>
		<cfreturn variables.adminHomeObj>
	</cffunction>

	<cffunction name="isProductionSite" access="public" returnType="boolean" output="false"
			hint="Blog Settings, Is Production (2026-11-18). Unchecked means a development site: no IndexNow, empty feeds and sitemap, no Google Analytics, no hello to galaxieblog.org, and a post's email goes only to the blog's own address.">
		<cfset var isProd = application.BlogDbObj.getIsProd()>
		<cfreturn isNull(isProd) or not isBoolean(isProd) or isProd>
	</cffunction>

	<cffunction name="getFeedPostCount" access="public" returnType="numeric" output="false" hint="How many posts the RSS and Atom feeds send (Blog Options, Search Engines, 2026-11-19): 15 unless changed, at most 50.">
		<cfset var n = val(application.events.getSetting(0, "feedPostCount", "15"))>
		<cfreturn n lt 1 ? 15 : min(n, 50)>
	</cffunction>

	<cffunction name="setFeedPostCount" access="public" returnType="void" output="false">
		<cfargument name="count" type="any" required="true">
		<cfset var n = val(arguments.count)>
		<cfset application.events.setSetting(0, "feedPostCount", n lt 1 ? "15" : toString(min(n, 50)))>
	</cffunction>

	<cffunction name="getPostRevisions" access="public" returnType="any" output="false" hint="Revision history for posts and pages (models/PostRevisions.cfc, 2026-11-18).">
		<cfif not structKeyExists(variables, "postRevisionsObj")>
			<cflock name="galaxiePostRevisionsCreate_#application.applicationName#" type="exclusive" timeout="10">
				<cfif not structKeyExists(variables, "postRevisionsObj")>
					<cfset variables.postRevisionsObj = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".models.PostRevisions" : "models.PostRevisions")>
				</cfif>
			</cflock>
		</cfif>
		<cfreturn variables.postRevisionsObj>
	</cffunction>

	<cffunction name="getPostAutosave" access="public" returnType="any" output="false" hint="Edit Post's autosave, a crash copy that is never a revision (models/PostAutosave.cfc, 2026-11-18).">
		<cfif not structKeyExists(variables, "postAutosaveObj")>
			<cflock name="galaxiePostAutosaveCreate_#application.applicationName#" type="exclusive" timeout="10">
				<cfif not structKeyExists(variables, "postAutosaveObj")>
					<cfset variables.postAutosaveObj = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".models.PostAutosave" : "models.PostAutosave")>
				</cfif>
			</cflock>
		</cfif>
		<cfreturn variables.postAutosaveObj>
	</cffunction>

	<cffunction name="getIndexNow" access="public" returnType="any" output="false" hint="Tells search engines about new and changed posts (models/IndexNow.cfc, 2026-11-11).">
		<cfif not structKeyExists(variables, "indexNowObj")>
			<cflock name="galaxieIndexNowCreate_#application.applicationName#" type="exclusive" timeout="10">
				<cfif not structKeyExists(variables, "indexNowObj")>
					<cfset variables.indexNowObj = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".models.IndexNow" : "models.IndexNow")>
				</cfif>
			</cflock>
		</cfif>
		<cfreturn variables.indexNowObj>
	</cffunction>

	<!--- IndexNow around a change to a post (2026-11-11): the state before, then the send after. Neither ever stops a save. --->
	<cffunction name="indexNowBefore" access="public" returnType="struct" output="false">
		<cfargument name="postId" type="any" required="true">
		<cftry>
			<cfif isNumeric(arguments.postId) and getIndexNow().isOn()><cfreturn getIndexNow().snapshot(arguments.postId)></cfif>
			<cfcatch type="any"></cfcatch>
		</cftry>
		<cfreturn { live: false, url: "" }>
	</cffunction>

	<cffunction name="indexNowAfter" access="public" returnType="void" output="false">
		<cfargument name="postId" type="any" required="true">
		<cfargument name="before" type="struct" required="false" default="#{ live: false, url: '' }#">
		<cfargument name="gone" type="boolean" required="false" default="false">
		<cftry>
			<cfif isNumeric(arguments.postId)><cfset getIndexNow().changed(arguments.postId, arguments.before, arguments.gone)></cfif>
			<cfcatch type="any"></cfcatch>
		</cftry>
	</cffunction>

	<cffunction name="getThemeEditor" access="public" returnType="any" output="false" hint="The Themes window's saves and the preview draft (models/ThemeEditor.cfc, 5.0), created on first use - kept here like getSetup, so a reinit picks up a changed ThemeEditor.cfc.">
		<cfif not structKeyExists(variables, "themeEditorObj")>
			<cflock name="galaxieThemeEditorCreate_#application.applicationName#" type="exclusive" timeout="10">
				<cfif not structKeyExists(variables, "themeEditorObj")>
					<cfset variables.themeEditorObj = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".models.ThemeEditor" : "models.ThemeEditor")>
				</cfif>
			</cflock>
		</cfif>
		<cfreturn variables.themeEditorObj>
	</cffunction>

	<cffunction name="getScenes" access="public" returnType="any" output="false" hint="Galaxie 5 scenes in the database (models/Scenes.cfc, 2026-10-19), created on first use. Kept in this component rather than the application scope, so a reinit (which makes a new application.blog) picks up a changed Scenes.cfc.">
		<cfif not structKeyExists(variables, "scenesObj")>
			<cflock name="galaxieScenesCreate_#application.applicationName#" type="exclusive" timeout="10">
				<cfif not structKeyExists(variables, "scenesObj")>
					<cfset variables.scenesObj = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".models.Scenes" : "models.Scenes")>
				</cfif>
			</cflock>
		</cfif>
		<cfreturn variables.scenesObj>
	</cffunction>

	<cffunction name="getHeroes" access="public" returnType="any" output="false" hint="What a post's hero is and which picture its cards and sharing use (models/Hero.cfc, 2026-11-05): getHeroes().getHero(postRow). Created on first use, like getScenes.">
		<cfif not structKeyExists(variables, "heroObj")>
			<cflock name="galaxieHeroCreate_#application.applicationName#" type="exclusive" timeout="10">
				<cfif not structKeyExists(variables, "heroObj")>
					<cfset variables.heroObj = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".models.Hero" : "models.Hero")>
				</cfif>
			</cflock>
		</cfif>
		<cfreturn variables.heroObj>
	</cffunction>

	<cffunction name="getPrivacy" access="public" returnType="any" output="false" hint="The privacy page and the analytics consent banner (models/Privacy.cfc, 2026-10-31). Created on first use, like getAdminNotes.">
		<cfif not structKeyExists(variables, "privacyObj")>
			<cflock name="galaxiePrivacyCreate_#application.applicationName#" type="exclusive" timeout="10">
				<cfif not structKeyExists(variables, "privacyObj")>
					<cfset variables.privacyObj = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".models.Privacy" : "models.Privacy")>
				</cfif>
			</cflock>
		</cfif>
		<cfreturn variables.privacyObj>
	</cffunction>

	<cffunction name="getPulse" access="public" returnType="any" output="false" hint="Live updates (models/Pulse.cfc, 2026-11-07): the in-memory change log that api/pulse.cfm answers from. Kept in the application scope itself (application.galaxiePulse), not in this component like getEmailLog: application.blog is made again on every request (Application.cfc OnRequestStart), and the log has to last between requests.">
		<cfif not structKeyExists(application, "galaxiePulse")>
			<cflock name="galaxiePulseCreate_#application.applicationName#" type="exclusive" timeout="10">
				<cfif not structKeyExists(application, "galaxiePulse")>
					<cfset application.galaxiePulse = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".models.Pulse" : "models.Pulse")>
				</cfif>
			</cflock>
		</cfif>
		<cfreturn application.galaxiePulse>
	</cffunction>

	<cffunction name="getEmailLog" access="public" returnType="any" output="false" hint="The email sent log (models/EmailLog.cfc, 2026-10-31): what the blog sent, written by utils.cfc mail(). Created on first use, like getAdminNotes.">
		<cfif not structKeyExists(variables, "emailLogObj")>
			<cflock name="galaxieEmailLogCreate_#application.applicationName#" type="exclusive" timeout="10">
				<cfif not structKeyExists(variables, "emailLogObj")>
					<cfset variables.emailLogObj = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".models.EmailLog" : "models.EmailLog")>
				</cfif>
			</cflock>
		</cfif>
		<cfreturn variables.emailLogObj>
	</cffunction>

	<cffunction name="getNotificationLog" access="public" returnType="any" output="false" hint="The notification log (models/NotificationLog.cfc, 2026-11-16): every notification sent, written by adminActivity and Members.cfc. Created on first use and kept for the life of the application.">
		<cfif not structKeyExists(variables, "notificationLogObj")>
			<cflock name="galaxieNotificationLogCreate_#application.applicationName#" type="exclusive" timeout="10">
				<cfif not structKeyExists(variables, "notificationLogObj")>
					<cfset variables.notificationLogObj = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".models.NotificationLog" : "models.NotificationLog")>
				</cfif>
			</cflock>
		</cfif>
		<cfreturn variables.notificationLogObj>
	</cffunction>

	<cffunction name="getAdminNotes" access="public" returnType="any" output="false" hint="Private admin notes on posts, products, orders and the like (models/AdminNotes.cfc, 2026-10-22), created on first use, like getScenes.">
		<cfif not structKeyExists(variables, "adminNotesObj")>
			<cflock name="galaxieAdminNotesCreate_#application.applicationName#" type="exclusive" timeout="10">
				<cfif not structKeyExists(variables, "adminNotesObj")>
					<cfset variables.adminNotesObj = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".models.AdminNotes" : "models.AdminNotes")>
				</cfif>
			</cflock>
		</cfif>
		<cfreturn variables.adminNotesObj>
	</cffunction>

	<cffunction name="errorEmailMode" access="public" returnType="string" output="false" hint="'daily' (one summary a night, the default) or 'immediate' (an email for each new error). Falls back to 'immediate' if the summary can't be read, so errors are never silently dropped.">
		<cftry>
			<cfreturn getErrorDigest().mode()>
			<cfcatch type="any"><cfreturn "immediate"></cfcatch>
		</cftry>
	</cffunction>

	<cffunction name="mailIsSetUp" access="public" returnType="boolean" output="false" hint="Whether this blog can be expected to send email (2026-10-27, for the menu's Contact): a mail server in Blog Settings, a test email that went through (Blog Settings), or a blog that was upgraded (it sent email before 5.0). A brand-new install shows Contact once mail is set up.">
		<cfif structKeyExists(application, "galaxieMailIsSetUp")>
			<cfreturn application.galaxieMailIsSetUp>
		</cfif>
		<cftry>
			<cfset application.galaxieMailIsSetUp = len(trim(application.BlogDbObj.getBlogMailServer() ?: "")) gt 0
				or application.events.getSetting(0, "mailTestPassed", "") eq "1"
				or getSetup().isUpgradedBlog()>
			<cfcatch type="any">
				<!--- When in doubt, keep the menu as it was. --->
				<cfreturn true>
			</cfcatch>
		</cftry>
		<cfreturn application.galaxieMailIsSetUp>
	</cffunction>

	<cffunction name="isOff" access="public" returnType="boolean" output="false" hint="Off switches for the newer page features, to find a slow one by turning them off one at a time (owner, 2026-10-27). galaxie.ini.cfm, [default] section: switchesOff=feedPod,popularPosts (any of: feedPod, eventsPod, visitorTracking, banCheck, autoBan, errorDigest, memberLink, popularPosts, recentReads, postViews, cardEvents). Read once; ?reinit=1 reads it again. Everything is on when the line is missing.">
		<cfargument name="feature" type="string" required="true">
		<cfset var off = {}>
		<cfset var item = "">
		<cfif not structKeyExists(application, "galaxieSwitchesOff")>
			<cftry>
				<cfloop list="#getProfileString(application.blogIniPath, 'default', 'switchesOff')#" index="item">
					<cfif len(trim(item))><cfset off[lCase(trim(item))] = true></cfif>
				</cfloop>
				<cfcatch type="any"></cfcatch>
			</cftry>
			<cfset application.galaxieSwitchesOff = off>
		</cfif>
		<cfreturn structKeyExists(application.galaxieSwitchesOff, lCase(arguments.feature))>
	</cffunction>

	<cffunction name="flushGalaxieCache" access="public" returntype="boolean" output="true"
			hint="Clears the scope cache. Returns a boolean value to indicate if the cache was cleared">
		<cfargument name="type" type="string" required="true" hint="Either all, post, comment, bio, font, topMenu, sideBar, pod, comment, or pageCollection" />
		<cfargument name="postId" type="string" required="false" default="" hint="Required for a post or a comment" />
		<cfargument name="themeId" type="string" required="false" default="" hint="Required for a font, or theme" />
		<cfargument name="contentTemplate" type="string" required="false" default="" hint="Required when saving a content template" />
		<cfargument name="relatedPostIdList" type="string" required="false" default="" hint="Optional. For a post: the id's of other posts whose cached pages should be cleared too, in addition to the posts that are related to this post right now. Pass in the posts that were related to the post before its related posts were changed or deleted." />
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var cacheFolder = "">
		<cfset var postIdToFlush = "">
		<cfset var postIdsToFlush = "">
		<cfset var thisDirectory = "">
		<cfset var thisFileNameOrFilter = "">

		<!--- The lookups kept in memory (2026-11-23): addresses of categories, tags and page collections, the time zone, and which posts
		exist. Galaxie.cfc is made once per start of the blog now, so these last until something changes; every save that changes them
		clears the page cache through here, and so a reinit. --->
		<cfset clearMemoryCaches()>

		<!--- Flush all of the html cache files. This is used by the Refresh Site button (?reinit=1). These are all of the folders that galaxieCache saves html files to. Each file is rebuilt the next time it is needed. --->
		<cfif arguments.type eq 'all'>

			<!--- Each folder on its own: a folder that can't be read doesn't stop the others (2026-10-31). --->
			<cfloop list="posts,comments,bio,cards,pods,header,footer,fonts,rss,pageCollections,events" index="cacheFolder">
				<cftry>
					<cfset flushGalaxieCacheFiles(application.baseUrl & '/cache/' & cacheFolder, '.cfm')>
					<cfcatch type="any">
						<cflog file="galaxieBlogErrors" type="warning" text="Cache folder not flushed: #cacheFolder# - #cfcatch.message#">
					</cfcatch>
				</cftry>
			</cfloop>
			<!--- Map thumbnails are saved as files, not in the cache folders above, so clear them here too. Only Azure Maps thumbnails are cleared, because they are rebuilt on the next view. Bing Maps thumbnails are left alone, since Bing no longer serves them. --->
			<cftry>
				<cfquery name="azureMapIds" dbtype="hql">
					SELECT new Map (Map.MapId as MapId)
					FROM Map as Map
					WHERE Map.MapProviderRef.MapProvider = <cfqueryparam value="Azure Maps" cfsqltype="cf_sql_varchar">
				</cfquery>
				<cfloop from="1" to="#arrayLen(azureMapIds)#" index="azureIndex">
					<cfset thumbFolder = expandPath(application.baseUrl & "/enclosures/thumbnails/maps")>
					<cfset thumbMapId = azureMapIds[azureIndex]['MapId']>
					<cfif directoryExists(thumbFolder)><cfdirectory action="list" directory="#thumbFolder#" filter="map-#thumbMapId#*.png" name="azureThumbs"><cfloop query="azureThumbs"><cffile action="delete" file="#thumbFolder#/#azureThumbs.name#"></cfloop></cfif>
				</cfloop>
				<cfcatch type="any"></cfcatch>
			</cftry>

		<!--- Flush our cache when a post is made. This clears the files that show this post: the post itself, its comments, the rss feeds and the pods and cards that list posts. --->
		<cfelseif arguments.type eq 'post'>

			<!--- Clear the posts that use this postId. The cached page of a post has a list of its related posts (with their titles and links), so the cached pages of the related posts have to be cleared too. The posts are related in both directions, and the relation may have just been removed (see the relatedPostIdList argument). --->
			<cfset postIdsToFlush = arguments.postId>
			<cfif isNumeric(arguments.postId)>
				<cfset postIdsToFlush = listAppend(postIdsToFlush, this.posts.getRelatedPostIdList(arguments.postId))>
			</cfif>
			<cfset postIdsToFlush = listAppend(postIdsToFlush, arguments.relatedPostIdList)>
			<cfloop list="#postIdsToFlush#" index="postIdToFlush">
				<cfset thisDirectory = application.baseUrl & '/cache/posts'>
				<!--- The cached files are named postId=1+themeId=0 (and +mobile). The plus sign keeps postId=1 from matching postId=10 --->
				<cfset thisFileNameOrFilter = 'postId=' & trim(postIdToFlush) & '+'>
				<!--- Delete the files --->
				<cfset flushGalaxieCacheFiles(thisDirectory,thisFileNameOrFilter)>
			</cfloop>

			<!--- Delete the comment files associated with this post --->
			<cfset thisDirectory = application.baseUrl & '/cache/comments'>
			<cfset thisFileNameOrFilter = 'commentPostId=#arguments.postId#'>
			<!--- Delete the files --->
			<cfset flushGalaxieCacheFiles(thisDirectory,thisFileNameOrFilter)>
				
			<!--- Delete the popular post html files in the cache folder. This will clear all of the popularPost files (the desktop and mobile files of every theme). --->
			<cfset thisDirectory = application.baseUrl & '/cache/cards'>
			<cfset thisFileNameOrFilter = 'popularPosts'>
			<!--- Delete the files --->
			<cfset flushGalaxieCacheFiles(thisDirectory,thisFileNameOrFilter)>

			<!--- Delete the curated homepage's "All Blogs" cache too - a new/edited/deleted post changes which
			posts (and how many total exist, which drives its pager) should show there. Missed when that cache was
			first added - it was only ever flushed by the 'pageCollection' case above, so a plain post save/create
			never invalidated it, leaving the homepage's "All Blogs" section and its pagination stale until the
			24-hour timeout or an unrelated Page Collection change happened to flush it. --->
			<cfset thisDirectory = application.baseUrl & '/cache/cards'>
			<cfset thisFileNameOrFilter = 'curatedBlogPosts'>
			<cfset flushGalaxieCacheFiles(thisDirectory,thisFileNameOrFilter)>

			<!--- Delete the Page Collection pages too (2026-10-09). A collection page lists its pages' titles, pictures
			and descriptions, and only shows released ones - so releasing, editing or removing a page changes it. This
			was only flushed by the 'pageCollection' case above, so on galaxieblog.org four docs pages released after
			their collection page was cached never appeared on it. Whole folder, same as the 'pageCollection' case:
			cheap to rebuild, and not worth tracking which collections this post belongs to. --->
			<cfset flushGalaxieCacheFiles(application.baseUrl & '/cache/pageCollections','')>

			<!--- The Events page and the Upcoming Events pod too (2026-10-19, for 5.0): they list event posts by title and link,
			so editing, releasing, unreleasing or deleting a post (or a scheduled release) changes them. They were only cleared
			when an event itself was saved, so they could be up to an hour out of date. --->
			<cfset flushGalaxieCacheFiles(application.baseUrl & '/cache/events', '.cfm')>

			<!--- Delete the post related html files in the cache folder --->
			<cfset thisDirectory = application.baseUrl & '/cache/rss'>
			<cfset thisFileNameOrFilter = 'postId=#arguments.postId#'>
			<!--- Delete the files --->
			<cfset flushGalaxieCacheFiles(thisDirectory,thisFileNameOrFilter)>

			<!--- Delete the archives pod when a new post is made. This will delete the archives, archivesDark, monthlyArchives and monthlyArchivesDark files if they exist --->
			<cfset thisDirectory = application.baseUrl & '/cache/pods'>
			<cfset thisFileNameOrFilter = 'archives'>
			<!--- Delete the files --->
			<cfset flushGalaxieCacheFiles(thisDirectory,thisFileNameOrFilter)>

			<!--- Delete the cfblogs rss feed pods when a new post is made. This will delete both the podRssFeed and podRssFeedMobile files if they exist --->
			<cfset thisDirectory = application.baseUrl & '/cache/pods'>
			<cfset thisFileNameOrFilter = 'podRssFeed'>
			<!--- Delete the files --->
			<cfset flushGalaxieCacheFiles(thisDirectory,thisFileNameOrFilter)>

			<!--- Delete the recent posts pod when a new post is made. This will delete both the recentPosts and recentPostsDark files if they exist --->
			<cfset thisDirectory = application.baseUrl & '/cache/pods'>
			<cfset thisFileNameOrFilter = 'recentPosts'>
			<!--- Delete the files --->
			<cfset flushGalaxieCacheFiles(thisDirectory,thisFileNameOrFilter)>

			<!--- Delete the categories (tagCloud) pod when a new post is made. This will delete the tagCloud files if they exist --->
			<cfset thisDirectory = application.baseUrl & '/cache/pods'>
			<cfset thisFileNameOrFilter = 'tagCloud'>
			<!--- Delete the files --->
			<cfset flushGalaxieCacheFiles(thisDirectory,thisFileNameOrFilter)>

			<!--- Delete the monthly archives pod. The file is named monthyArchives, and the archives filter above will not match it when the file system is case sensitive. --->
			<cfset thisDirectory = application.baseUrl & '/cache/pods'>
			<cfset thisFileNameOrFilter = 'monthyArchives'>
			<!--- Delete the files --->
			<cfset flushGalaxieCacheFiles(thisDirectory,thisFileNameOrFilter)>

			<!--- Delete the pages pod. A page is saved with this function too and the pod lists all of the pages. --->
			<cfset thisDirectory = application.baseUrl & '/cache/pods'>
			<cfset thisFileNameOrFilter = 'pagePod'>
			<!--- Delete the files --->
			<cfset flushGalaxieCacheFiles(thisDirectory,thisFileNameOrFilter)>

			<!--- Delete the recent comments pods. They link to the posts using the title and the alias of the post. This will delete the recentCommentsDiv and recentCommentsPanel files. --->
			<cfset thisDirectory = application.baseUrl & '/cache/pods'>
			<cfset thisFileNameOrFilter = 'recentComments'>
			<!--- Delete the files --->
			<cfset flushGalaxieCacheFiles(thisDirectory,thisFileNameOrFilter)>

			<!--- Delete all of the RSS html files --->
			<cfset thisDirectory = application.baseUrl & '/cache/rss'>
			<cfset thisFileNameOrFilter = ''>
			<!--- Delete the files --->
			<cfset flushGalaxieCacheFiles(thisDirectory,thisFileNameOrFilter)>

		<cfelseif arguments.type eq 'bio'>
			<!--- Delete all of the bio related html files in the cache folder. --->
			<cfset thisDirectory = application.baseUrl & '/cache/bio'>
			<!--- The filter is an empty string to delete everything within the bio folder --->
			<cfset thisFileNameOrFilter = ''>
			<!--- Delete the files --->
			<cfset flushGalaxieCacheFiles(thisDirectory,thisFileNameOrFilter)>

		<cfelseif arguments.type eq 'category'>
			<!--- Delete the archives pod. This will delete all of the archives related files. --->
			<cfset thisDirectory = application.baseUrl & '/cache/pods'>
			<cfset thisFileNameOrFilter = 'archives'>
			<!--- Delete the files --->
			<cfset flushGalaxieCacheFiles(thisDirectory,thisFileNameOrFilter)>

		<cfelseif arguments.type eq 'comment'>
			<!--- Live updates (2026-11-07): pages showing this post's comments, or the Recent Comments pod, fetch them again. Every
			change to a post's comments comes through here (a new comment, approving, editing, deleting). --->
			<cftry>
				<cfset getPulse().touch("comments", { "postId": val(arguments.postId) })>
				<cfcatch type="any"></cfcatch>
			</cftry>
			<!--- Delete the recent comments pod related html files in the cache folder. Note: the recent comments pod is not dependent on a postId --->
			<cfset thisDirectory = application.baseUrl & '/cache/pods'>
			<cfset thisFileNameOrFilter = 'recentComments'>
			<!--- Delete the files --->
			<cfset flushGalaxieCacheFiles(thisDirectory,thisFileNameOrFilter)>

			<!--- Delete the recent post comments related html files in the cache folder. This should delete both the mobile and desktop comment --->
			<cfset thisDirectory = application.baseUrl & '/cache/comments'>
			<cfset thisFileNameOrFilter = 'commentPostId=' & arguments.postId>
			<!--- Delete the files --->
			<cfset flushGalaxieCacheFiles(thisDirectory,thisFileNameOrFilter)>

		<cfelseif arguments.type eq 'content'>
			
			<cfswitch expression="#arguments.contentTemplate#">
				<cfcase value="compositeFooter">
					<!--- Delete the footer html files in the cache folder. The filter should catch both mobile and desktop cache files if they exist --->
					<cfset thisDirectory = application.baseUrl & '/cache/footer'>
					<!--- The footer cache files are named by buildCacheKey (includes/helpers/page.cfm): footerThemeId={themeId}[Mobile].cfm. This filter was 'footerHtml=' from before the key became theme-aware, so saving the Composite Footer never cleared the cached footer (found 2026-10-11 on gregoryalexander.com). A footer saved for all themes (no ThemeRef) shows on every theme, so clear every theme's footer. --->
					<cfset thisFileNameOrFilter = 'footerThemeId='>
					<!--- Delete the files --->
					<cfset flushGalaxieCacheFiles(thisDirectory,thisFileNameOrFilter)>
				</cfcase>
				<cfcase value="navigationMenu">
					<!--- Refresh the topMenu --->
					<cfset flushGalaxieCache('topMenu', arguments.themeId)>
				</cfcase>
				<cfcase value="categoriesPod">
					<cfset thisDirectory = application.baseUrl & '/cache/pods'>
					<cfset thisFileNameOrFilter = 'archives'>
					<!--- Delete the files --->
					<cfset flushGalaxieCacheFiles(thisDirectory,thisFileNameOrFilter)>
				</cfcase>
				<cfcase value="monthlyArchivesPod">
					<cfset thisDirectory = application.baseUrl & '/cache/pods'>
					<cfset thisFileNameOrFilter = 'archives'>
					<!--- Delete the files --->
					<cfset flushGalaxieCacheFiles(thisDirectory,thisFileNameOrFilter)>
				</cfcase>
				<cfcase value="recentCommentsPod">
					<cfset thisDirectory = application.baseUrl & '/cache/pods'>
					<cfset thisFileNameOrFilter = 'recentComments'>
					<!--- Delete the files --->
					<cfset flushGalaxieCacheFiles(thisDirectory,thisFileNameOrFilter)>
				</cfcase>
				<cfcase value="recentPostsPod">
					<cfset thisDirectory = application.baseUrl & '/cache/pods'>			
					<cfset thisFileNameOrFilter = 'recentPosts'>
					<!--- Delete the files --->
					<cfset flushGalaxieCacheFiles(thisDirectory,thisFileNameOrFilter)>
				</cfcase>
				<!--- 5.0 (2026-10-19): the About and Bio windows' own text. --->
				<cfcase value="aboutWindow,bioWindow">
					<cfset flushGalaxieCache('bio')>
				</cfcase>
			</cfswitch>
				
		<cfelseif arguments.type eq 'font'>
			<!--- Delete the font related html files in the cache folder. Every font template should have an associated themeId. The filter should catch both mobile and desktop cache files if they exist --->
			<cfset thisDirectory = application.baseUrl & '/cache/fonts'>
			<cfset thisFileNameOrFilter = 'fontThemeId=' & arguments.themeId>
			<!--- Delete the files --->
			<cfset flushGalaxieCacheFiles(thisDirectory,thisFileNameOrFilter)>

		<cfelseif arguments.type eq 'footer'>
			<!--- Delete the footer html files in the cache folder. The filter should catch both mobile and desktop cache files if they exist --->
			<cfset thisDirectory = application.baseUrl & '/cache/footer'>
			<!--- See buildCacheKey: the files are footerThemeId={themeId}[Mobile].cfm (this was 'footerHtml=', which never matched). --->
			<cfset thisFileNameOrFilter = 'footerThemeId=' & arguments.themeId>
			<!--- Delete the files --->
			<cfset flushGalaxieCacheFiles(thisDirectory,thisFileNameOrFilter)>

		<cfelseif arguments.type eq 'theme'>
			<!--- Delete theme related bio related html files in the cache folder. --->
			<cfset thisDirectory = application.baseUrl & '/cache/bio'>
			<!--- The filter will match all themeId's within the bio folder --->
			<cfset thisFileNameOrFilter = 'themeId=' & arguments.themeId>
			<!--- Delete the files --->
			<cfset flushGalaxieCacheFiles(thisDirectory,thisFileNameOrFilter)>

			<!--- Clear the posts that use this themeId --->
			<cfset thisDirectory = application.baseUrl & '/cache/posts'>
			<!--- This filter will match all posts that use this theme --->
			<cfset thisFileNameOrFilter = 'themeId=' & arguments.themeId>
			<!--- Delete the files --->
			<cfset flushGalaxieCacheFiles(thisDirectory,thisFileNameOrFilter)>
				
			<!--- Recursively call this method to clear everything else that requires a themeId --->
			<!--- Refresh the font --->
			<cfset flushGalaxieCache('font', arguments.themeId)>
			<!--- Refresh the footer --->
			<cfset flushGalaxieCache('footer', arguments.themeId)>
			<!--- Refresh the topMenu --->
			<cfset flushGalaxieCache('topMenu', arguments.themeId)>

		<cfelseif arguments.type eq 'topMenu'>
			<!--- Delete the topMenu related html files in the cache folder. Every topMendu template should have an associated themeId. The filter should catch both mobile and desktop cache files if they exist --->
			<cfset thisDirectory = application.baseUrl & '/cache/header'>
			<cfset thisFileNameOrFilter = 'topMenuThemeId=' & arguments.themeId>
			<!--- Delete the files --->
			<cfset flushGalaxieCacheFiles(thisDirectory,thisFileNameOrFilter)>

		<cfelseif arguments.type eq 'pageCollection'>
			<!--- Delete every Page Collection detail/listing cache file - curatedHomepageContentHtml.cfm's own
			"pageCollectionDetail{id}" and "pageCollectionListCurated/BrowseAll" caches (pageCollectionContentHtml.cfm,
			pageCollectionListContentHtml.cfm). Coarse on purpose (no filter, deletes the whole folder), same as
			every other type here - Page Collection edits are rare admin actions, not worth tracking which single
			collection changed. Called from every Page Collection mutator (save/delete/add pages/member order/hero
			image) and from saveHomepageSettings, since Configure Homepage's own picks and toggles change which
			Collections are featured and how many rows Blog Posts gets. --->
			<cfset thisDirectory = application.baseUrl & '/cache/pageCollections'>
			<cfset flushGalaxieCacheFiles(thisDirectory,'')>

			<!--- The curated homepage's "All Blogs" cache (curatedHomepageContentHtml.cfm) bakes in the Blog Posts
			row budget, which shrinks/grows based on how many Featured Pages/Collections rows are showing - so a
			Page Collection change (or a Configure Homepage save) can change it too, not just a new post. --->
			<cfset thisDirectory = application.baseUrl & '/cache/cards'>
			<cfset thisFileNameOrFilter = 'curatedBlogPosts'>
			<cfset flushGalaxieCacheFiles(thisDirectory,thisFileNameOrFilter)>

			<!--- 2026-10-10: the top menu lists the collections marked Show in Menu, by title and in Menu Order, so a
			collection change can change the menu too - every theme's cached menu (desktop and mobile). --->
			<cfset flushGalaxieCacheFiles(application.baseUrl & '/cache/header', 'topMenu')>

		<cfelseif arguments.type eq 'menu'>
			<!--- 2026-10-10: Configure Menu saved (links or labels) - every theme's cached top menu, desktop and mobile. --->
			<cfset flushGalaxieCacheFiles(application.baseUrl & '/cache/header', 'topMenu')>

		</cfif>

		<cfreturn 1>

	</cffunction>
				
	<cffunction name="flushGalaxieCacheFiles" access="public" returntype="boolean" output="false"
			hint="Loops through files and deletes the cache files in a directory using the file name or a filter. When using GalaxieCache, the file name will be the name of the cache. Returns a boolean value to indicate if the function was run. Important note- for safety, you should only store the cache files in their own dedicated directory.">
		<cfargument name="directory" type="string" required="true" />
		<!--- Files that match a fileName or filter will be deleted. To delete all of the cache files in a directory, don't supply a string. --->
		<cfargument name="fileFilter" type="string" default="" required="false" />
		<!--- Set to true if you want to recursively delete files --->
		<cfargument name="recursive" type="boolean" default="false" required="false" />

		<!--- There is nothing to delete if the cache folder does not exist yet. Don't throw an error, as this is used when saving a post and the post has already been saved. --->
		<cfif not directoryExists(expandPath(arguments.directory))>
			<cfreturn 1>
		</cfif>

		<!--- Note: be careful if you don't specify a fileFilter as you may delete all of the files in a directory. If they are cache files, it is not a huge deal as they will be recreated again when someone visits a page when using Galaxie Cache. --->
		<cfif len(arguments.fileFilter)>
			<!--- Get the files that match the supplied file name or filter. --->
			<cfdirectory action="list" directory="#expandPath(arguments.directory)#" recurse="#arguments.recursive#" filter="*#arguments.fileFilter#*" name="cacheFiles"/>
		<cfelse>
			<!--- Get all of the files within the directory --->
			<cfdirectory action="list" directory="#expandPath(arguments.directory)#" recurse="#arguments.recursive#" name="cacheFiles"/>
		</cfif>
		<!--- Loop through the files found in the directory. One file that can't be deleted (held open on Windows, owned by another
		user on Linux) is logged and skipped (2026-10-31): it used to stop the whole flush, so a reinit left every folder after it -
		the card lists among them - showing old pages. --->
		<cfloop query="cacheFiles">
			<cftry>
				<cflock name="#arguments.directory#" type="exclusive" timeout="30">
					<cffile action="delete" file="#expandPath(arguments.directory)#/#name#" />
				</cflock>
				<cfcatch type="any">
					<cflog file="galaxieBlogErrors" type="warning" text="Cache file not deleted: #arguments.directory#/#name# - #cfcatch.message#">
				</cfcatch>
			</cftry>
		</cfloop>

		<cfreturn 1>
	</cffunction>	
			
	<cffunction name="getDisableCache" access="public" output="yes" returntype="boolean" 
			hint="Determines whether the cache should be disabled. This is used to refresh the contents of the site when needed. I expect this function to become more complex to allow for granular caching in the future">
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var disableCache = "">
		
		<cfparam name="disableCache" default="false">

		<!--- Disable the cache when the URL argument is found --->
		<cfif structKeyExists(URL, "disableCache")>
			<cfset disableCache = true>
		<cfelse>
			<cfset disableCache = application.disableCache>
		</cfif>

		<cfreturn disableCache>

	</cffunction> 
							
	<!---//*****************************************************************************************
		Generic blog functions
	//******************************************************************************************--->

	<!--- Date and time functions.
	2026-10-12: the blog's clock follows a real time zone, so daylight saving time is automatic. Before this, Blog Settings
	stored the time zone as a bare number of hours (eg. -8), and blogNow() added a fixed offset between the blog and the
	server that never changed, so the clock was an hour off for half of the year. A post released by hand then looked
	scheduled for the future: the editor didn't offer to email the subscribers, and savePost scheduled a release for it.
	Now Blog Settings saves a Java time zone id (eg. America/Los_Angeles); a blog that still has one of the old numbers is
	mapped to the usual zone for it (see getBlogTimeZoneId). The difference from the server is worked out for each moment
	from the server's own time zone (the JVM's), so the saved server time zone and offset are only used by a blog that has
	no time zone set at all. --->
	<cffunction name="getBlogTimeZoneId" access="public" returntype="string" output="false"
			hint="The blog's Java time zone id (eg. America/Los_Angeles), from Blog Settings. An old numeric setting (eg. -8) is mapped to the usual daylight-saving zone for that offset - the same id the Blog Settings dropdown uses, so it shows as selected there - or else the first zone the JVM has with that offset. Returns an empty string when no time zone is set.">
		<cfset var setting = application.BlogDbObj.getBlogTimeZone()>
		<cfset var javaTimeZone = createObject("java", "java.util.TimeZone")>
		<cfset var usualZoneByOffset = {
			"-10": "Pacific/Honolulu", "-9": "US/Alaska", "-8": "America/Los_Angeles", "-7": "US/Mountain",
			"-6": "US/Central", "-5": "US/Eastern", "-4": "Canada/Atlantic", "-3.5": "Canada/Newfoundland",
			"-3": "America/Sao_Paulo", "0": "Europe/London", "1": "Europe/Amsterdam", "2": "Europe/Athens", "3": "Europe/Moscow",
			"5.5": "Asia/Calcutta", "8": "Asia/Hong_Kong", "9": "Asia/Tokyo", "9.5": "Australia/Adelaide", "10": "Australia/Canberra",
			"12": "Pacific/Auckland"
		}>
		<cfset var offsetKey = "">
		<cfset var zonesWithOffset = "">
		<cfset var zoneId = "">
		<cfif isNull(setting) or not len(trim(setting))>
			<cfreturn "">
		</cfif>
		<cfset setting = trim(setting)>
		<!--- blogNow() calls this many times on every page, so remember the answer for each setting (it never changes). --->
		<cfif not structKeyExists(variables, "blogTimeZoneIdCache")>
			<cfset variables.blogTimeZoneIdCache = {}>
		</cfif>
		<cfif structKeyExists(variables.blogTimeZoneIdCache, setting)>
			<cfreturn variables.blogTimeZoneIdCache[setting]>
		</cfif>
		<cfif not isNumeric(setting)>
			<!--- A time zone id. getTimeZone() returns GMT for an id it doesn't know, so check that it really exists. --->
			<cfif arrayFindNoCase(javaTimeZone.getAvailableIDs(), setting)>
				<cfset zoneId = setting>
			</cfif>
		<cfelse>
			<!--- An old numeric setting --->
			<cfset offsetKey = toString(val(setting))>
			<cfif structKeyExists(usualZoneByOffset, offsetKey)>
				<cfset zoneId = usualZoneByOffset[offsetKey]>
			<cfelse>
				<cfset zonesWithOffset = javaTimeZone.getAvailableIDs(javacast("int", val(setting) * 3600000))>
				<cfif arrayLen(zonesWithOffset)>
					<cfset zoneId = zonesWithOffset[1]>
				</cfif>
			</cfif>
		</cfif>
		<cfset variables.blogTimeZoneIdCache[setting] = zoneId>
		<cfreturn zoneId>
	</cffunction>

	<cffunction name="getServerJavaTimeZone" access="public" returntype="any" output="false"
			hint="The java.util.TimeZone that now() and the date functions use on this server. Lucee has its own time zone setting, which can differ from the JVM's; Adobe ColdFusion uses the JVM's.">
		<!--- BoxLang's CFML compatibility module says it is Lucee too, but its page context has no getTimeZone; BoxLang uses the JVM's, like Adobe ColdFusion. --->
		<cfif structKeyExists(server, "lucee") and not structKeyExists(server, "boxlang")>
			<cfreturn getPageContext().getTimeZone()>
		</cfif>
		<cfreturn createObject("java", "java.util.TimeZone").getDefault()>
	</cffunction>

	<cffunction name="getBlogServerOffsetSeconds" access="private" returntype="numeric" output="false"
			hint="Seconds to add to a server date/time to get the blog's date/time at that moment, daylight saving time included. Falls back to the fixed offset saved in Blog Settings when no blog time zone is set.">
		<cfargument name="dateTime" type="date" required="false" default="#now()#" hint="A server date/time.">
		<cfset var blogTimeZoneId = getBlogTimeZoneId()>
		<cfset var javaTimeZone = createObject("java", "java.util.TimeZone")>
		<cfset var instant = 0>
		<cfset var savedOffset = "">
		<cfif not len(blogTimeZoneId)>
			<cfset savedOffset = application.BlogDbObj.getBlogServerTimeZoneOffset()>
			<cfreturn (isNull(savedOffset) or not isNumeric(savedOffset)) ? 0 : savedOffset * 3600>
		</cfif>
		<cfset instant = parseDateTime(arguments.dateTime).getTime()>
		<cfreturn (javaTimeZone.getTimeZone(blogTimeZoneId).getOffset(javacast("long", instant)) - getServerJavaTimeZone().getOffset(javacast("long", instant))) / 1000>
	</cffunction>

	<cffunction name="blogNow" access="public" returntype="date" output="false"
			hint="The current date and time in the blog's time zone (Blog Settings), daylight saving time included.">
		<cfset var serverNow = now()>
		<cfreturn dateAdd("s", getBlogServerOffsetSeconds(serverNow), serverNow)>
	</cffunction>

	<cffunction name="getBlogDateTime" access="public" returntype="date" output="false"
			hint="Takes a server date/time and returns what time it is for the blog at that moment.">
		<cfargument name="dateTime" type="date" required="true" />
		<cfreturn dateAdd("s", getBlogServerOffsetSeconds(arguments.dateTime), arguments.dateTime)>
	</cffunction>

	<cffunction name="getServerDateTime" access="public" returntype="date" output="false"
			hint="Takes a date/time in the blog's time zone (eg. a post's release time) and returns the server's date/time for that moment. Used to schedule tasks on the server (cfschedule runs on server time).">
		<cfargument name="dateTime" type="date" required="true" />
		<!--- The offset at the blog time itself is close enough: it can only be wrong within the hour a clock change happens. --->
		<cfreturn dateAdd("s", -getBlogServerOffsetSeconds(arguments.dateTime), arguments.dateTime)>
	</cffunction>
			
	<!--- File and paths --->
	<cffunction name="getRootUrl" access="public" returnType="string" output="false"
			hint="Simple helper function to get root url.">

		<cfset var theURL = replace(instance.blogUrl, "index.cfm", "")>
		
		<!--- Return it --->
		<cfreturn theURL>

	</cffunction>
			
	<!---******************************************************************************************************** 
		Links 
	*********************************************************************************************************--->

	<cffunction name="makeCategoryLink" access="public" returnType="string" output="false"
			hint="Generates links for a category.">
		<cfargument name="categoryId" type="numeric" required="true">
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var categoryLink = "">
		
		<cfset var Data = []>

		<!---// make sure the cache exists //--->
		<cfif not structKeyExists(variables, "catAliasCache")>
			<cfset variables.catAliasCache = structNew() />
		</cfif>

		<cfif structKeyExists(variables.catAliasCache, arguments.categoryId)>
			<cfreturn variables.catAliasCache[arguments.categoryId]>
		</cfif>
			
		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				CategoryAlias as CategoryAlias
			)
			FROM  
				Category
			WHERE 0=0
				AND CategoryId = <cfqueryparam cfsqltype="cf_sql_integer" value="#arguments.categoryId#" maxlength="35">
				AND BlogRef = #application.BlogDbObj.getBlogId()#			
		</cfquery>

		<cfif arrayLen(Data)>
			<cfset categoryLink = instance.blogUrl & '/' & Data[1]["CategoryAlias"]>
		<cfelse>
			<cfset categoryLink = instance.blogUrl & '?mode=cat&amp;categoryId=' & arguments.categoryId>
		</cfif>
		<!--- Make the link safe for server side rewrite rules --->
		<cfset variables.catAliasCache[arguments.categoryId] = makeRewriteRuleSafeLink(categoryLink)>
		
		<!--- Return it --->
		<cfreturn variables.catAliasCache[arguments.categoryId]>
			
	</cffunction>
			
	<cffunction name="makeTagLink" access="public" returnType="string" output="false"
			hint="Generates links for a tag.">
		<cfargument name="tagId" type="numeric" required="true">
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var tagLink = "">
		
		<cfset var Data = []>

		<!---// make sure the cache exists //--->
		<cfif not structKeyExists(variables, "tagAliasCache")>
			<cfset variables.tagAliasCache = structNew() />
		</cfif>

		<cfif structKeyExists(variables.tagAliasCache, arguments.tagId)>
			<cfreturn variables.tagAliasCache[arguments.tagId]>
		</cfif>
			
		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				TagAlias as TagAlias
			)
			FROM  
				Tag
			WHERE 0=0
				AND TagId = <cfqueryparam cfsqltype="cf_sql_integer" value="#arguments.tagId#" maxlength="35">
				AND BlogRef = #application.BlogDbObj.getBlogId()#			
		</cfquery>

		<cfif arrayLen(Data)>
			<cfset tagLink = instance.blogUrl & '/tag/' & Data[1]["TagAlias"]>
		<cfelse>
			<cfset tagLink = instance.blogUrl & '?mode=cat&amp;tagId=' & arguments.tagId>
		</cfif>
		<!--- Make the link safe for server side rewrite rules --->
		<cfset variables.tagAliasCache[arguments.tagId] = makeRewriteRuleSafeLink(tagLink)>
		
		<!--- Return it --->
		<cfreturn variables.tagAliasCache[arguments.tagId]>
			
	</cffunction>

	<cffunction name="makeUserLink" access="public" returnType="string" output="false"
				hint="Generates links for viewing blog posts by user/blog poster.">
		<cfargument name="name" type="string" required="true">
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var link = "">
			
		<cfset link = instance.blogUrl & '/postedby/' & replace(arguments.name," ","_", "all")>

		<cfreturn makeRewriteRuleSafeLink(link)>

	</cffunction>

	<cffunction name="makeLink" access="public" returnType="string" output="false"
			hint="Generates links for a post. This requires either a postId or the postAlias and isPage arguments.">
		<cfargument name="postId" type="string" required="false" default="" hint="A postId is required if the postAlias and page arguments are not sent it. This creates a query to the db" />
		<cfargument name="isPage" type="string" required="false" default="" hint="This is optional, however, you can skip requiring a query to the database if you pass in the postAlias, isPage and datePosted arguments" />
		<cfargument name="postAlias" type="string" default="" required="false" hint="This is optional, however, you can skip requiring a query to the database if you pass in the postAlias, isPage and datePosted arguments" />
		<cfargument name="datePosted" type="string" default="" required="false" hint="This is optional, however, you can skip requiring a query to the database if you pass in the postAlias, isPage and datePosted arguments" />
		<cfargument name="commentId" type="string" default="" required="false" hint="This is optional and is used when creating comment links" />
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var Data = "">
		<cfset var returnStr = "">
		
		<!--- Include the string utilities. --->
		<cfobject component="#application.stringUtilsComponentPath#" name="StringUtilsObj">
		
		<!--- Preset vars --->
		<cfparam name="isPage" default="">
		<cfparam name="postAlias" default="">
		<cfparam name="datePosted" default="">
		<cfparam name="returnStr" default="">
			
		<cfif len(arguments.postId) and isNumeric(arguments.postId)>

			<!--- Get everything from the db --->
			<cfquery name="Data" dbtype="hql">
				SELECT new Map (
					Post.PostId as PostId,
					Post.IsPage as IsPage,
					PostUuid as PostUuid,
					PostAlias as PostAlias,
					DatePosted as DatePosted)
				FROM Post as Post 
				WHERE 0=0
					AND DatePosted IS NOT NULL
					AND PostId = <cfqueryparam cfsqltype="cf_sql_integer" value="#arguments.postId#" maxlength="35">
					AND Post.BlogRef = #application.BlogDbObj.getBlogId()#
			</cfquery>
			<!---<cfdump var="#Data#">--->
				
			<!--- Set required vars --->
			<cfif arrayLen(Data)>
				<cfset isPage = Data[1]["IsPage"]>
				<cfset postAlias = Data[1]["PostAlias"]>
				<cfset datePosted = Data[1]["DatePosted"]>
			</cfif><!---<cfif arrayLen(Data)>--->
				
		<cfelseif len(arguments.isPage) and len(arguments.postAlias) and len(arguments.datePosted)>
			<cfset isPage = arguments.isPage>
			<cfset postAlias = arguments.postAlias>
			<cfset datePosted = arguments.datePosted>
		</cfif>

		<!--- Set the return string --->
		<cfif len(isPage) and len(postAlias) and len(postAlias)>
			<!--- Pages don't have a date in the URL whereas blog posts do --->
			<cfif isPage>
				<cfset returnStr = instance.blogUrl & "/" & postAlias>
			<cfelse>
				<cfset returnStr = instance.blogUrl & "/" & year(datePosted) & "/" & month(datePosted) & "/" & day(datePosted) & "/" & postAlias>
			</cfif>
		</cfif>
					
		<!--- Create comments if necessary --->
		<cfif len(arguments.commentId)>
			<!--- #c and the id, matching the comment's row (id="c60") and every other comment link (2026-10-31; it was #60). --->
			<cfset returnStr = returnStr & "#chr(35)#c" & arguments.commentId>
		</cfif>
					
		<!--- Remove the index.cfm if there is a rewrite rule in place --->
		<cfif application.serverRewriteRuleInPlace>
			<cfset returnStr = replaceNoCase(returnStr, '/index.cfm', '')>
		</cfif>
					
		<!--- Return it --->
		<cfreturn StringUtilsObj.trimStr(makeRewriteRuleSafeLink(returnStr))>
			
	</cffunction>
				
	<cffunction name="makeCommentLink" access="public" returnType="string" output="false"
		hint="Generates links for a comment. We don't  need to cache this as we already have all of the date in the recent comments query object.">
		
		<cfargument name="postId" type="string" required="false" />
		<cfargument name="datePosted" type="date" required="true" />
		<cfargument name="postAlias" type="string" required="true" />
		<cfargument name="commentId" type="numeric" required="true" />
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var commentLink = "">
		
		<cfset commentLink = instance.blogUrl & "/" 
			   & year(arguments.datePosted) & "/" 
			   & month(arguments.datePosted) & "/" 
			   & day(arguments.datePosted) & "/" 
			   & arguments.postAlias & "#chr(35)#" 
			   & "c" & commentId>
		
		<cfreturn commentLink>
		
	</cffunction>
			
	<cffunction name="makeRewriteRuleSafeLink" access="public" returnType="string" output="false"
			hint="Removes the index.cfm from links. This is necessary for the server side rewrite rule.">
		<cfargument name="link" required="yes" hint="Pass in the link">
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var newLink = "">
			
		<cfif application.serverRewriteRuleInPlace>
			<cfset newLink = replaceNoCase(arguments.link, '/index.cfm', '')>
		<cfelse>
			<cfset newLink = arguments.link>
		</cfif>
		
		<cfreturn newLink>

	</cffunction>

	<cffunction name="makeAlias" access="public" returnType="string" output="false"
			hint="Formats the title for SES (search engine safe).">
		<cfargument name="title" type="string" required="true">

		<!--- Remove non alphanumeric but keep spaces. --->
		<!---// replace the & symbol with the word "and" //--->
		<cfset arguments.title = replace(arguments.title, "&amp;", "and", "all") />
		<!---// remove html entities //--->
		<cfset arguments.title = reReplace(arguments.title, "&[^;]+;", "", "all") />
		<cfset arguments.title = reReplace(arguments.title,"[^0-9a-zA-Z ]","","all")>
		<!--- change spaces to - --->
		<cfset arguments.title = replace(arguments.title," ","-","all")>

		<cfreturn fitAlias(lCase(arguments.title))>
	</cffunction>

	<cffunction name="fitAlias" access="public" returnType="string" output="false"
			hint="An address (alias) cut to fit its column (2026-11-20): a long title made a post address longer than PostAlias's 100 characters, and the save failed with an error page. Cuts at the last dash that fits, so no word is broken.">
		<cfargument name="alias" type="string" required="true">
		<cfargument name="maxLength" type="numeric" required="false" default="100">
		<cfset var cut = arguments.alias>
		<cfif len(cut) gt arguments.maxLength>
			<cfset cut = left(cut, arguments.maxLength)>
			<cfif mid(arguments.alias, arguments.maxLength + 1, 1) neq "-" and find("-", cut)>
				<cfset cut = reReplace(cut, "-[^-]*$", "")>
			</cfif>
		</cfif>
		<cfreturn reReplace(cut, "-+$", "")>
	</cffunction>

	<!---//************************************************************************************************
			Page and Page Collection addresses (2026-12-08). A page and a collection both live at /blog/<alias>, and a
			live page wins (index.cfm), so a collection with the same alias as a page could not be reached: its menu
			link opened the page. A new collection gets "-collection" added when its alias is taken, a page whose
			address is made from its title gets "-page" when a collection already has it, Change Link refuses one,
			and fixPageCollectionAliasClashes moves the collection off any address that is already shared.
	//**************************************************************************************************--->

	<cffunction name="isAliasUsedByPage" access="public" returnType="boolean" output="false"
			hint="True when a page that isn't removed (draft or released) has this alias.">
		<cfargument name="alias" type="string" required="true">
		<cfargument name="excludePostId" type="numeric" required="false" default="0">
		<cfreturn arrayLen(ormExecuteQuery(
			"SELECT PostId FROM Post WHERE BlogRef = #application.BlogDbObj.getBlogId()# AND IsPage = 1 AND Remove = 0 AND PostAlias = :alias AND PostId != :excludeId",
			{ alias = arguments.alias, excludeId = javaCast("int", arguments.excludePostId) }
		)) gt 0>
	</cffunction>

	<cffunction name="isAliasUsedByPageCollection" access="public" returnType="boolean" output="false"
			hint="True when a Page Collection has this alias.">
		<cfargument name="alias" type="string" required="true">
		<cfargument name="excludePageCollectionId" type="numeric" required="false" default="0">
		<cfreturn arrayLen(ormExecuteQuery(
			"SELECT PageCollectionId FROM PageCollection WHERE BlogRef = #application.BlogDbObj.getBlogId()# AND CollectionAlias = :alias AND PageCollectionId != :excludeId",
			{ alias = arguments.alias, excludeId = javaCast("int", arguments.excludePageCollectionId) }
		)) gt 0>
	</cffunction>

	<cffunction name="makeUniqueAlias" access="public" returnType="string" output="false"
			hint="An alias no page or collection has: the alias itself when it is free, otherwise alias-<suffix>, then alias-<suffix>-2 and so on. kind is collection or page. For a page, the alias itself only has to be free of collections, so two pages keep working as they always have.">
		<cfargument name="alias" type="string" required="true">
		<cfargument name="kind" type="string" required="true" hint="collection or page">
		<cfargument name="excludeId" type="numeric" required="false" default="0" hint="The PageCollectionId or PostId being saved, so it doesn't clash with itself.">
		<cfset var excludePostId = arguments.kind eq "page" ? arguments.excludeId : 0>
		<cfset var excludePageCollectionId = arguments.kind eq "collection" ? arguments.excludeId : 0>
		<cfset var ending = "">
		<cfset var candidate = arguments.alias>
		<cfset var n = 1>
		<cfif not len(arguments.alias)>
			<cfreturn arguments.alias>
		</cfif>
		<cfif not isAliasUsedByPageCollection(candidate, excludePageCollectionId) and (arguments.kind eq "page" or not isAliasUsedByPage(candidate, excludePostId))>
			<cfreturn candidate>
		</cfif>
		<cfloop condition="n lt 100">
			<cfset ending = "-" & arguments.kind & (n gt 1 ? "-" & n : "")>
			<cfset candidate = fitAlias(arguments.alias, 100 - len(ending)) & ending>
			<cfif not isAliasUsedByPageCollection(candidate, excludePageCollectionId) and not isAliasUsedByPage(candidate, excludePostId)>
				<cfreturn candidate>
			</cfif>
			<cfset n = n + 1>
		</cfloop>
		<cfreturn fitAlias(arguments.alias, 60) & "-" & arguments.kind & "-" & left(lCase(replace(createUUID(), "-", "", "all")), 8)>
	</cffunction>
			
	<!---//*****************************************************************************************
		CMS Content functions
	//******************************************************************************************--->
			
	<!---//*****************************************************************************************
		Custom Windows
	//******************************************************************************************--->
			
	<cffunction name="getCustomWindowContent" access="public" returnType="any" output="false"
			hint="Gets the custom windows for a post">
		<cfargument name="postId" type="string" required="false" default="">
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var Data = "">

			
		<!--- Get the custom windows from the db --->
		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				CustomWindowContentId as CustomWindowContentId, 
				PostRef as PostRef,
				CfincludePath as CfincludePath,
				CustomWindowShortDesc as CustomWindowShortDesc,
				Content as Content,
				ButtonName as ButtonName,
				ButtonLabel as ButtonLabel,
				ButtonOptArgs as ButtonOptArgs,
				WindowName as WindowName,
				WindowTitle as WindowTitle,
				WindowHeight as WindowHeight,
				WindowWidth as WindowWidth
			)
			FROM CustomWindowContent
			WHERE Active = <cfqueryparam value="1" cfsqltype="bit">
			<cfif len(arguments.postId)>AND PostRef = <cfqueryparam value="#arguments.postId#" cfsqltype="integer"></cfif>
		</cfquery>
			
		<cfreturn Data>

	</cffunction>
			
	<cffunction name="getCustomWindowContentById" access="public" returnType="any" output="false"
				hint="Handles adding a view to an entry.">
		<cfargument name="customWindowId" type="numeric" required="true">
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var Data = "">
			
			<!--- Get the custom windows from the db --->
		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				CustomWindowContentId as CustomWindowContentId, 
				PostRef as PostRef,
				CfincludePath as CfincludePath,
				CustomWindowShortDesc as CustomWindowShortDesc,
				Content as Content,
				ButtonName as ButtonName,
				ButtonLabel as ButtonLabel,
				ButtonOptArgs as ButtonOptArgs,
				WindowName as WindowName,
				WindowTitle as WindowTitle,
				WindowHeight as WindowHeight,
				WindowWidth as WindowWidth
			)
			FROM CustomWindowContent
			WHERE CustomWindowContentId = <cfqueryparam value="#arguments.customWindowId#" cfsqltype="numeric">
			AND Active = <cfqueryparam value="1" cfsqltype="bit">
		</cfquery>
			
		<cfreturn Data>

	</cffunction>
			
	<!---//*****************************************************************************************
		Email functions
	//******************************************************************************************--->
			
	<cffunction name="getReleasedPostEmailMode" access="public" returnType="string" output="false"
			hint="Blog Options, Subscriber Email (2026-10-12): 'prompt' asks whether to email the subscribers each time a released blog post is saved; 'auto' emails them the first time the post is saved as released. Anything else, including an empty or NULL column on a blog that has not saved its Blog Options since this was added, is 'prompt'. A post scheduled for a later date is always emailed when it goes live (releaseFuturePosts), whatever this returns.">
		<cfset var mode = application.BlogOptionDbObj.getReleasedPostEmailMode()>
		<cfif not isNull(mode) and trim(mode) eq "auto">
			<cfreturn "auto">
		</cfif>
		<cfreturn "prompt">
	</cffunction>
				
	<!--- //************************************************************************************************************
			Generic Blog Table functions
	//**************************************************************************************************************--->	
				
	<cffunction name="getDbBlogVersion" access="public" returnType="string" output="false" 
			hint="Retrieves the value in the blog.BlogVesion column">
		
		<!--- Get the current blogId --->
		<cfquery name="getData" dbtype="hql" ormoptions="#{maxresults=1}#">
			SELECT BlogId FROM Blog
		</cfquery>
		
		<!--- Save the record into the table. --->
		<cftransaction>
			
			<cfquery name="getBlogVersion" dbtype="hql">
				SELECT BlogVersion
				FROM Blog
				WHERE BlogId = <cfqueryparam value="1" cfsqltype="integer">
			</cfquery>

		</cftransaction>

		<cfset blogVersion = getBlogVersion[1]>
			
		<cfreturn blogVersion>
			
	</cffunction>
		
	<cffunction name="updateBlogVersion" access="public" returnType="numeric" output="false" 
			hint="Updates the blog version in the Blog table. This is used when updating the database to a new version">
		<cfargument name="blogVersion" type="string" required="true">
		<cfargument name="blogVersionName" type="string" required="true" default="false">
		
		<!--- Get the current blogId --->
		<cfquery name="getData" dbtype="hql" ormoptions="#{maxresults=1}#">
			SELECT BlogId FROM Blog
		</cfquery>
		
		<!--- Save the record into the table. --->
		<cftransaction>
			
			<cfquery name="updateBlogVersion" dbtype="hql">
				UPDATE Blog
				SET BlogVersion = <cfqueryparam value="#arguments.blogVersion#" cfsqltype="varchar">,
				BlogVersionName = <cfqueryparam value="#left(arguments.blogVersionName, 30)#" cfsqltype="varchar"><!--- The column holds 30 characters (Blog.cfc); 5.01 (Howl at the Moon Edition) was 31 and stopped the install and the update (2026-10-31). --->
				WHERE BlogId = <cfqueryparam value="1" cfsqltype="integer">
			</cfquery>

		</cftransaction>

		<cfset blogId = getData[1]>
			
		<cfreturn blogId>
			
	</cffunction>
					
	<!--- //************************************************************************************************************
			Templates
	//**************************************************************************************************************--->
			
	<cffunction name="getCoreOutputTemplatePath" dbtype="hql">
		<cfargument name="templateName" default="">
		<cfif templateName neq "">
			<cfquery name="Data" dbtype="hql">
				SELECT new Map (
					CoreOutputTemplatePath as CoreOutputTemplatePath
				)
				FROM 
					CoreOutputTemplate as CoreOutputTemplate
				WHERE 
					CoreOutputTemplateName = <cfqueryparam cfsqltype="cf_sql_varchar" value="#arguments.templateName#">
			</cfquery>
			<cfreturn Data>
		<cfelse>
			<cfreturn "Error: template not passed in.">	
		</cfif>
	</cffunction>

	<cffunction name="makeCollectionLink" access="public" returnType="string" output="false"
			hint="Generates the link for a Page Collection's own URL - or, for a cross-link Collection (ExternalUrl set), that external URL directly, unmodified. Otherwise same shape as makeCategoryLink/makeTagLink - builds from instance.blogUrl (which already includes /index.cfm), only stripped via makeRewriteRuleSafeLink() when a rewrite rule is actually in place, rather than a naive baseUrl concatenation that breaks whenever no rewrite rule exists.">
		<cfargument name="pageCollectionId" type="numeric" required="true">
		<cfset var collectionLink = "">
		<cfset var Data = []>
		<cfif not structKeyExists(variables, "collectionAliasCache")>
			<cfset variables.collectionAliasCache = structNew() />
		</cfif>
		<cfif structKeyExists(variables.collectionAliasCache, arguments.pageCollectionId)>
			<cfreturn variables.collectionAliasCache[arguments.pageCollectionId]>
		</cfif>
		<cfquery name="Data" dbtype="hql">
			SELECT new Map ( CollectionAlias as CollectionAlias, ExternalUrl as ExternalUrl )
			FROM PageCollection
			WHERE 0=0
				AND PageCollectionId = <cfqueryparam cfsqltype="cf_sql_integer" value="#arguments.pageCollectionId#" maxlength="35">
				AND BlogRef = #application.BlogDbObj.getBlogId()#
		</cfquery>
		<cfif arrayLen(Data) and len(Data[1]["ExternalUrl"])>
			<!--- A cross-link Collection's link IS the external URL, unmodified - not run through makeRewriteRuleSafeLink, which only makes sense for this site's own internal links. --->
			<cfset variables.collectionAliasCache[arguments.pageCollectionId] = Data[1]["ExternalUrl"]>
			<cfreturn variables.collectionAliasCache[arguments.pageCollectionId]>
		</cfif>
		<cfif arrayLen(Data)>
			<cfset collectionLink = instance.blogUrl & '/' & Data[1]["CollectionAlias"]>
		<cfelse>
			<cfset collectionLink = instance.blogUrl>
		</cfif>
		<cfset variables.collectionAliasCache[arguments.pageCollectionId] = makeRewriteRuleSafeLink(collectionLink)>
		<cfreturn variables.collectionAliasCache[arguments.pageCollectionId]>
	</cffunction>

	<cffunction name="getProperties" access="public" returnType="struct" output="false">
		<cfreturn duplicate(instance)>
	</cffunction>

	<cffunction name="getProperty" access="public" returnType="any" output="false">
		<cfargument name="property" type="string" required="true">

		<cfif not structKeyExists(instance,arguments.property)>
			<cfset variables.utils.throw("#arguments.property# is not a valid property.")>
		</cfif>

		<cfreturn instance[arguments.property]>

	</cffunction>
			
	<!---******************************************************************************************************** 
		Directives
	*********************************************************************************************************--->
			
	<cffunction name="getGalaxieBlogDirectives" access="public" returnType="string" output="false"
			hint="Get a list of the Galaxie Blog Directives">
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var directiveList = "">
		
		<!--- Galaxie Blog Directives. ---> 
		<cfset directiveList = "postData,attachScript,cfincludeTemplate,galaxieScene,titleMetaTagValue,descriptionMetaTagValue,socialMediaDescMetaTagValue,facebookImageMetaTagValue,twitterImageMetaTagValue,videoPosterImageUrl,smallVideoSourceUrl,mediumVideoSourceUrl,largeVideoSourceUrl,videoCaptionsUrl,videoWidthMetaData,videoHeightMetaData,youTubeUrl,vimeoVideoId">
		
		<!--- Return it --->
		<cfreturn directiveList>
			
	</cffunction>
					
	<!---******************************************************************************************************** 
		Ini Settings
	*********************************************************************************************************--->

	<cffunction name="setProperty" access="public" returnType="void" output="false"><!--- roles="admin"--->
		<cfargument name="property" type="string" required="true">
		<cfargument name="value" type="string" required="true">

		<cfset instance[arguments.property] = arguments.value>
		<cfset setProfileString(variables.cfgFile, instance.name, arguments.property, arguments.value)>

	</cffunction>
			
	<!---******************************************************************************************************** 
		Version Database Upgrades
	*********************************************************************************************************--->
			
	<cffunction name="updateDb" access="public" returnType="void" output="false"><!--- roles="admin"--->
		<cfargument name="tablesToPopulate" type="string" required="true">
		<cfargument name="updateRecords" type="boolean" required="true">
		<cfargument name="resetTables" type="boolean" required="false" default="false" hint="Setting this to true will delete data from the tables and reseed the index. Only use in development. This only works with SQL Server. I may use ORM's truncate statement if this causes any issues.">
		<cfargument name="debug" type="boolean" required="false" default="false">
			
		<!--- This is consumed when updating the blog version. --->
			
		<cfif isDefined("debug") and debug>invoking the updateDatabaseAfterVersionUpgrade function.<br/></cfif>

		<cfset dir = application.rootDirectoryPath & "/installer/dataFiles/">

		<!--- Let's insert the data. First we need to populate the database. --->

		<!--- ******************************************************************************************
		Populate the blog table.
		********************************************************************************************--->
		<cfif tablesToPopulate eq 'Blog' or tablesToPopulate eq 'all'>	
			<cfif resetTables>
				<cfquery name="reset">
					DELETE FROM Blog;
					DBCC CHECKIDENT ('[Blog]', RESEED, 0);
				</cfquery>
			</cfif>

			<!--- Get the data stored in the ini file. --->
			<cfset fileName = "getBlog.txt">
			<cffile action="read" file="#dir##fileName#" variable="QueryObj">

			<!--- Convert the wddx to a ColdFusion query object --->
			<cfwddx action = "wddx2cfml" input = #QueryObj# output = "Data">
			<!---<cfdump var="#Data#">--->

			<cfquery name="getData" dbtype="hql" ormoptions="#{maxresults=1}#">
				SELECT BlogId FROM Blog
			</cfquery>
			<!---<cfdump var="#getData#">--->

			<!--- Get the blog url from the ini file --->
			<cfset thisBlogUrl = getProfileString(application.blogIniPath, "default", "blogUrl")>
			<!--- Get the blog title from the ini file --->
			<cfset thisBlogTitle = getProfileString(application.blogIniPath, "default", "blogTitle")>

			<!--- Save the records into the table. --->
			<cftransaction>
				<cfif arrayLen(getData) eq 0>
					<cfset BlogDbObj = EntityNew("Blog")>
				<cfelse>
					<cfset BlogDbObj = EntityLoadByPk("Blog", getData[1])>
				</cfif>

				<!--- Only update records when the updateRecords flag is set or there are no existing records --->
				<cfif not arrayLen(getData) or updateRecords>
					<!--- Set blog meta data --->
					<cfoutput query="Data" maxrows="1">
						<!--- Make the name unique. --->
						<cfset BlogDbObj.setBlogName('GalaxieBlog4_' & BlogDbObj.getBlogId())>
						<cfset BlogDbObj.setBlogTitle(thisBlogTitle)>
						<cfset BlogDbObj.setBlogDescription(blogDescription)>
						<cfset BlogDbObj.setBlogUrl(thisBlogUrl)>
						<!--- This is an optional field. --->
						<cfset BlogDbObj.setBlogMetaKeywords('')>
						<!--- Parent site (optional) --->
						<cfset BlogDbObj.setBlogParentSiteName('')>
						<cfset BlogDbObj.setBlogParentSiteUrl('')>
						<!--- Time zone --->
						<cfset BlogDbObj.setBlogTimeZone('')>
						<cfset BlogDbObj.setBlogServerTimeZoneOffset(0)>
						<!--- DSN (this is also saved in the ini file) --->
						<cfset BlogDbObj.setBlogDsn(dsn)>
						<!--- Mail server settings --->
						<cfset BlogDbObj.setBlogMailServer('')>
						<cfset BlogDbObj.setBlogMailServerUserName('')>
						<cfset BlogDbObj.setBlogMailServerPassword('')>
						<cfset BlogDbObj.setBlogEmailFailToAddress('')>	
						<cfset BlogDbObj.setBlogEmail('')>
						<!--- Encryption --->
						<cfset BlogDbObj.setSaltAlgorithm('AES')>
						<cfset BlogDbObj.setSaltAlgorithmSize('256')>
						<cfset BlogDbObj.setHashAlgorithm('SHA-512')>
						<cfset BlogDbObj.setServiceKeyEncryptionPhrase(generateRandomPhrase())>
						<cfset BlogDbObj.setBlogVersionName(version)>
						<cfset BlogDbObj.setBlogVersionName(versionName)>
						<!--- Installed --->
						<cfset BlogDbObj.setBlogInstalled(true)>
						<!--- Date --->
						<cfset BlogDbObj.setDate(now())>
						<!--- Save it --->
						<cfset EntitySave(BlogDbObj)>
					</cfoutput>
				</cfif>
			</cftransaction>

			<!--- 2026-09-26: same stale-app-scope-singleton bug already found and fixed in
			ProxyController.cfc's saveBlogSettings()/saveBlogOptions() - this function (used at install time and
			on a version update, per the updateRecords flag above) loads and saves its own separate Blog entity
			instance too, distinct from application.BlogDbObj. On a version update specifically, this matters:
			without this refresh, any code checking application.BlogDbObj right after an update runs (in the same
			request, or the same long-lived admin session before the next app reinit) would see pre-update values,
			as if the update had silently done nothing. Only refresh when this block actually ran a save, matching
			the same updateRecords/arrayLen(getData) gate used above. --->
			<cfset blogId = BlogDbObj.getBlogId()>
			<cfif not arrayLen(getData) or updateRecords>
				<cfset application.BlogDbObj = EntityLoadByPk("Blog", blogId)>
			</cfif>
		</cfif>
		<cfif isDefined("debug") and debug>Blog Table succesfully populated.<br/></cfif>

		<!--- ******************************************************************************************
		Populate the blog option table.
		********************************************************************************************--->
		<cfif tablesToPopulate eq 'BlogOption' or tablesToPopulate eq 'all'>		
			<cfif resetTables>
				<cfquery name="reset">
					DELETE FROM BlogOption;
					DBCC CHECKIDENT ('[BlogOption]', RESEED, 0);
				</cfquery>
			</cfif>

			<!--- Get the data stored in the ini file. --->
			<cfset fileName = "getBlogOption.txt">
			<cffile action="read" file="#dir##fileName#" variable="QueryObj">

			<!--- Convert the wddx to a ColdFusion query object --->
			<cfwddx action = "wddx2cfml" input = #QueryObj# output = "Data">
			<!---<cfdump var="#Data#">--->

			<!--- Get the useSsl var from the ini file --->
			<cfset thisUseSsl = getProfileString(application.blogIniPath, "default", "useSsl")>

			<cfquery name="getData" dbtype="hql" ormoptions="#{maxresults=1}#">
				SELECT BlogOptionId FROM BlogOption
			</cfquery>

			<!--- Save the records into the table. --->
			<cftransaction>
				<cfif arrayLen(getData) eq 0>
					<cfset OptionDbObj = EntityNew("BlogOption")>
				<cfelse>
					<cfset OptionDbObj = EntityLoadByPk("BlogOption", getData[1])>
				</cfif>

				<!--- Only update records when the updateRecords flag is set or there are no existing records --->
				<cfif not arrayLen(getData) or updateRecords>
					<!--- Set blog meta data --->
					<cfoutput query="Data" maxrows="1">

						<cfset OptionDbObj.setUseSsl(thisUseSsl)>
						<cfset OptionDbObj.setDeferScriptsAndCss(deferScriptsAndCss)>
						<cfset OptionDbObj.setMinimizeCode(minimizeCode)>
						<!--- Set disable cache to be true when installing --->
						<cfset OptionDbObj.setDisableCache(true)>
						<cfset OptionDbObj.setKendoCommercial(kendoCommercial)>
						<cfset OptionDbObj.setIncludeDisqus(includeDisqus)>
						<cfset OptionDbObj.setIncludeGsap(includeGsap)>
						<!--- These are strings coming from textboxes. --->
						<cfset OptionDbObj.setJQueryCDNPath(jQueryCDNPath)>
						<cfset OptionDbObj.setKendoFolderPath(kendoFolderPath)>
						<cfset OptionDbObj.setAddThisApiKey(addThisApiKey)>
						<cfset OptionDbObj.setAddThisToolboxString(addThisToolboxString)>
						<cfset OptionDbObj.setAddThisApiKey(addThisApiKey)>
						<cfset OptionDbObj.setDisqusBlogIdentifier(disqusBlogIdentifier)>
						<cfset OptionDbObj.setDisqusApiKey(disqusApiKey)>
						<cfset OptionDbObj.setDisqusApiSecret(disqusApiSecret)>
						<cfset OptionDbObj.setDisqusAuthTokenKey(disqusAuthTokenKey)>
						<cfset OptionDbObj.setDisqusAuthUrl(disqusAuthUrl)>
						<cfset OptionDbObj.setDisqusAuthTokenUrl(disqusAuthTokenUrl)>
						<cfset OptionDbObj.setDate(now())>
						<!--- Save it --->
						<cfset EntitySave(OptionDbObj)>
					</cfoutput>	
				</cfif>

			</cftransaction>

			<!--- 2026-09-26: same stale-app-scope-singleton bug fixed just above for the Blog block (see that
			comment) - refresh application.BlogOptionDbObj too, only when this block actually ran a save. --->
			<cfset blogOptionId = OptionDbObj.getBlogOptionId()>
			<cfif not arrayLen(getData) or updateRecords>
				<cfset application.BlogOptionDbObj = EntityLoadByPk("BlogOption", blogOptionId)>
			</cfif>
		</cfif>
		<cfif isDefined("debug") and debug>Blog Option Table succesfully populated.<br/></cfif>

		<!--- ******************************************************************************************
		Populate the capability table.
		********************************************************************************************--->
		<cfif tablesToPopulate eq 'Capability' or tablesToPopulate eq 'all'>	
			<cfif resetTables>
				<cfquery name="reset">
					DELETE FROM Capability;
					DBCC CHECKIDENT ('[Capability]', RESEED, 0);
				</cfquery>
			</cfif>

			<!--- Get the data stored in the ini file. --->
			<cfset fileName = "getCapability.txt">
			<cffile action="read" file="#dir##fileName#" variable="QueryObj">

			<!--- Convert the wddx to a ColdFusion query object --->
			<cfwddx action = "wddx2cfml" input = #QueryObj# output = "Data">
			<!---<cfdump var="#Data#">--->

			<cfoutput query="Data">

				<cftransaction>

					<cfquery name="getData" dbtype="hql">
						SELECT CapabilityId FROM Capability WHERE CapabilityName = <cfqueryparam value="#capabilityName#" cfsqltype="varchar">
					</cfquery>

					<!--- Save the records into the table. --->
					<cfif arrayLen(getData) eq 0>
						<cfset CapabilityDbObj = EntityNew("Capability")>
					<cfelse>
						<cfset CapabilityDbObj = EntityLoadByPk("Capability", getData[1])>
					</cfif>

					<!--- Only update records when the updateRecords flag is set or there are no existing records --->
					<cfif not arrayLen(getData) or updateRecords>
						<!--- Set the values. --->
						<!--- Remove this when using multiple blogs: 
						<cfset CapabilityDbObj.setBlogRef(BlogDbObj)> --->
						<cfset CapabilityDbObj.setCapabilityUuid(capabilityUuid)>
						<cfset CapabilityDbObj.setCapabilityName(capabilityName)>
						<cfset CapabilityDbObj.setCapabilityUiLabel(capabilityUiLabel)>
						<cfset CapabilityDbObj.setCapabilityDescription(capabilityDescription)>
						<cfset CapabilityDbObj.setDate(now())>
						<!--- Save it --->
						<cfset EntitySave(CapabilityDbObj)>
					</cfif>
				</cftransaction>

			</cfoutput>

			<cfset CapabilityId = CapabilityDbObj.getCapabilityId()>
		</cfif>
		<cfif isDefined("debug") and debug>Capability Table succesfully populated.<br/></cfif>	

		<!--- ******************************************************************************************
		Populate the Font table.
		********************************************************************************************--->
		<cfif tablesToPopulate eq 'Font' or tablesToPopulate eq 'all'>	
			<cfif resetTables>
				<cfquery name="reset">
					DELETE FROM Font;
					DBCC CHECKIDENT ('[Font]', RESEED, 0);
				</cfquery>
			</cfif>

			<!--- Get the data stored in the ini file. --->
			<cfset fileName = "getFont.txt">
			<cffile action="read" file="#dir##fileName#" variable="QueryObj">

			<!--- Convert the wddx to a ColdFusion query object --->
			<cfwddx action = "wddx2cfml" input = #QueryObj# output = "Data">
			<!---<cfdump var="#Data#">--->

			<!--- Save the records into the table. --->
			<cftransaction>
				<cfoutput query="Data">

					<cfquery name="getData" dbtype="hql">
						SELECT FontId FROM Font WHERE Font = <cfqueryparam value="#font#" cfsqltype="varchar">
					</cfquery>

					<cfif arrayLen(getData) eq 0>
						<cfset FontDbObj = EntityNew("Font")>
					<cfelse>
						<cfset FontDbObj = EntityLoadByPk("Font", getData[1])>
					</cfif>

					<!--- Only update records when the updateRecords flag is set or there are no existing records --->
					<cfif not arrayLen(getData) or updateRecords>

						<!--- Set the values. --->
						<cfset FontDbObj.setFont(Font)>
						<cfset FontDbObj.setFontWeight(fontWeight)>
						<cfset FontDbObj.setItalic(italic)>
						<cfset FontDbObj.setFontType(fontType)>
						<cfset FontDbObj.setFileName(fileName)>
						<cfset FontDbObj.setWebSafeFont(webSafeFont)>
						<cfset FontDbObj.setWebSafeFallback(webSafeFallback)>
						<cfset FontDbObj.setGoogleFont(googleFont)>
						<cfset FontDbObj.setSelfHosted(selfHosted)>
						<cfset FontDbObj.setWoff(woff)>
						<cfset FontDbObj.setWoff2(woff2)>
						<cfset FontDbObj.setUseFont(useFont)>
						<cfset FontDbObj.setDate(now())>
						<!--- Save it --->
						<cfset EntitySave(FontDbObj)>
					</cfif>
				</cfoutput>

			</cftransaction>

			<cfset FontId = FontDbObj.getFontId()>
		</cfif>	
		<cfif isDefined("debug") and debug>Font Table succesfully populated.<br/></cfif>

		<!--- ******************************************************************************************
		Populate the Kendo Theme table.
		********************************************************************************************--->
		<cfif tablesToPopulate eq 'KendoTheme' or tablesToPopulate eq 'all'>
			<cfif resetTables>
				<cfquery name="reset">
					DELETE FROM KendoTheme;
					DBCC CHECKIDENT ('[KendoTheme]', RESEED, 0);
				</cfquery>
			</cfif>

			<!--- Get the data stored in the ini file. --->
			<cfset fileName = "getKendoTheme.txt">
			<cffile action="read" file="#dir##fileName#" variable="QueryObj">

			<!--- Convert the wddx to a ColdFusion query object --->
			<cfwddx action = "wddx2cfml" input = #QueryObj# output = "Data">
			<!---<cfdump var="#Data#">--->

			<cfoutput query="Data">

				<!--- Save the records into the table. --->
				<cftransaction>

					<cfquery name="getData" dbtype="hql">
						SELECT KendoThemeId FROM KendoTheme WHERE KendoTheme = <cfqueryparam value="#kendoTheme#" cfsqltype="varchar">
					</cfquery>

					<cfif arrayLen(getData) eq 0>
						<cfset KendoThemeDbObj = EntityNew("KendoTheme")>
					<cfelse>
						<cfset KendoThemeDbObj = EntityLoadByPk("KendoTheme", getData[1])>
					</cfif>

					<!--- Only update records when the updateRecords flag is set or there are no existing records --->
					<cfif not arrayLen(getData) or updateRecords>

						<!--- Set the values. --->
						<cfset KendoThemeDbObj.setKendoTheme(kendoTheme)>
						<cfset KendoThemeDbObj.setKendoCommonCssFileLocation(kendoCommonCssFileLocation)>
						<cfset KendoThemeDbObj.setKendoThemeCssFileLocation(kendoThemeCssFileLocation)>
						<cfset KendoThemeDbObj.setKendoThemeMobileCssFileLocation(kendoThemeMobileCssFileLocation)>
						<cfset KendoThemeDbObj.setDarkTheme(darkTheme)>
						<cfset KendoThemeDbObj.setDate(now())>
						<!--- Save it --->
						<cfset EntitySave(KendoThemeDbObj)>

					</cfif>

				</cftransaction>

			</cfoutput>

			<cfset KendoThemeId = KendoThemeDbObj.getKendoThemeId()>
		</cfif>	
		<cfif isDefined("debug") and debug>Kendo Theme Table succesfully populated.<br/></cfif>

		<!--- ******************************************************************************************
		Populate the Map Provider table.
		********************************************************************************************--->
		<cfif tablesToPopulate eq 'MapProvider' or tablesToPopulate eq 'all'>
			<cfif resetTables>
				<cfquery name="reset">
					DELETE FROM MapProvider;
					DBCC CHECKIDENT ('[MapProvider]', RESEED, 0);
				</cfquery>
			</cfif>

			<!--- Get the data stored in the ini file. --->
			<cfset fileName = "getMapProvider.txt">
			<cffile action="read" file="#dir##fileName#" variable="QueryObj">

			<!--- Convert the wddx to a ColdFusion query object --->
			<cfwddx action = "wddx2cfml" input = #QueryObj# output = "Data">
			<!---<cfdump var="#Data#">--->

			<cfoutput query="Data">

				<!--- Save the records into the table. --->
				<cftransaction>

					<cfquery name="getData" dbtype="hql">
						SELECT MapProviderId FROM MapProvider WHERE MapProvider= <cfqueryparam value="#mapProvider#" cfsqltype="varchar">
					</cfquery>

					<cfif arrayLen(getData) eq 0>
						<cfset MapProviderDbObj = EntityNew("MapProvider")>
					<cfelse>
						<cfset MapProviderDbObj = EntityLoadByPk("MapProvider", getData[1])>
					</cfif>

					<!--- Set the values. We don't need to worry about updating existing records here --->
					<cfset MapProviderDbObj.setMapProvider(mapProvider)>
					<cfset MapProviderDbObj.setDate(now())>
					<!--- Save it --->
					<cfset EntitySave(MapProviderDbObj)>

				</cftransaction>

			</cfoutput>

			<cfset mapProviderId = MapProviderDbObj.getMapProviderId()>
		</cfif>
		<cfif isDefined("debug") and debug>Map Provider Table succesfully populated.<br/></cfif>

		<!--- ******************************************************************************************
		Populate the Map Type table.
		********************************************************************************************--->
		<cfif tablesToPopulate eq 'MapType' or tablesToPopulate eq 'all'>	
			<cfif resetTables>
				<cfquery name="reset">
					DELETE FROM MapType;
					DBCC CHECKIDENT ('[MapType]', RESEED, 0);
				</cfquery>
			</cfif>

			<!--- Get the data stored in the ini file. --->
			<cfset fileName = "getMapType.txt">
			<cffile action="read" file="#dir##fileName#" variable="QueryObj">

			<!--- Convert the wddx to a ColdFusion query object --->
			<cfwddx action = "wddx2cfml" input = #QueryObj# output = "Data">
			<!---<cfdump var="#Data#">--->

			<cfoutput query="Data">

				<!--- Save the records into the table. --->
				<cftransaction>

					<cfquery name="getData" dbtype="hql">
						SELECT MapTypeId FROM MapType WHERE MapType = <cfqueryparam value="#mapType#" cfsqltype="varchar">
					</cfquery>

					<cfif arrayLen(getData) eq 0>
						<cfset MapTypeDbObj = EntityNew("MapType")>
					<cfelse>
						<cfset MapTypeDbObj = EntityLoadByPk("MapType", getData[1])>
					</cfif>

					<!--- Load the MapProvider object --->
					<cfset MapProviderObj = entityLoad("MapProvider", { MapProvider = mapProvider }, "true" )>
					<!--- Set the values. --->
					<cfset MapTypeDbObj.setMapType(mapType)>
					<!--- MapProviderRef is a plain int column, not a many-to-one relation - pass the id, not the object (same as installer/insertData.cfm) --->
					<cfset MapTypeDbObj.setMapProviderRef(MapProviderObj.getMapProviderId())>
					<cfset MapTypeDbObj.setDate(now())>
					<!--- Save it --->
					<cfset EntitySave(MapTypeDbObj)>

				</cftransaction>

			</cfoutput>

			<cfset mapTypeId = MapTypeDbObj.getMapTypeId()>
		</cfif>
		<cfif isDefined("debug") and debug>Map Type Table succesfully populated.<br/></cfif>

		<!--- ******************************************************************************************
		Populate the Media Type table.
		********************************************************************************************--->
		<cfif tablesToPopulate eq 'MediaType' or tablesToPopulate eq 'all'>
			<cfif resetTables>
				<cfquery name="reset">
					DELETE FROM MediaType;
					DBCC CHECKIDENT ('[MediaType]', RESEED, 0);
				</cfquery>
			</cfif>

			<!--- Get the data stored in the ini file. --->
			<cfset fileName = "getMediaType.txt">
			<cffile action="read" file="#dir##fileName#" variable="QueryObj">

			<!--- Convert the wddx to a ColdFusion query object --->
			<cfwddx action = "wddx2cfml" input = #QueryObj# output = "Data">
			<!---<cfdump var="#Data#">--->

			<cfoutput query="Data">

				<!--- Save the records into the table. --->
				<cftransaction>

					<cfquery name="getData" dbtype="hql">
						SELECT MediaTypeId FROM MediaType WHERE MediaType = <cfqueryparam value="#mediaType#" cfsqltype="varchar">
					</cfquery>

					<cfif arrayLen(getData) eq 0>
						<cfset MediaTypeDbObj = EntityNew("MediaType")>
					<cfelse>
						<cfset MediaTypeDbObj = EntityLoadByPk("MediaType", getData[1])>
					</cfif>

					<!--- Set the values. --->
					<cfset MediaTypeDbObj.setMediaTypeStrId(mediaTypeStrId)>
					<cfset MediaTypeDbObj.setMediaType(mediaType)>
					<cfset MediaTypeDbObj.setDescription(description)>
					<cfset MediaTypeDbObj.setDate(now())>
					<!--- Save it --->
					<cfset EntitySave(MediaTypeDbObj)>

				</cftransaction>

			</cfoutput>

			<cfset mediaTypeId = MediaTypeDbObj.getMediaTypeId()>
		</cfif>
		<cfif isDefined("debug") and debug>Media Type Table succesfully populated.<br/></cfif>

		<!--- ******************************************************************************************
		Populate the Mime Type table.
		********************************************************************************************--->
		<cfif tablesToPopulate eq 'MimeType' or tablesToPopulate eq 'all'>	
			<cfif resetTables>
				<cfquery name="reset">
					DELETE FROM MimeType;
					DBCC CHECKIDENT ('[MimeType]', RESEED, 0);
				</cfquery>
			</cfif>

			<!--- Get the data stored in the ini file. --->
			<cfset fileName = "getMimeType.txt">
			<cffile action="read" file="#dir##fileName#" variable="QueryObj">

			<!--- Convert the wddx to a ColdFusion query object --->
			<cfwddx action = "wddx2cfml" input = #QueryObj# output = "Data">
			<!---<cfdump var="#Data#">--->

			<cfoutput query="Data">

				<!--- Save the records into the table. --->
				<cftransaction>

					<cfquery name="getData" dbtype="hql">
						SELECT MimeTypeId FROM MimeType WHERE MimeType = <cfqueryparam value="#mimeType#" cfsqltype="varchar">
					</cfquery>

					<cfif arrayLen(getData) eq 0>
						<cfset MimeTypeDbObj = EntityNew("MimeType")>
					<cfelse>
						<cfset MimeTypeDbObj = EntityLoadByPk("MimeType", getData[1])>
					</cfif>

					<!--- Set the values. --->
					<cfset MimeTypeDbObj.setMimeType(mimeType)>
					<cfset MimeTypeDbObj.setExtension(extension)>
					<cfset MimeTypeDbObj.setDescription(description)>
					<cfset MimeTypeDbObj.setDate(now())>
					<!--- Save it --->
					<cfset EntitySave(MimeTypeDbObj)>

				</cftransaction>

			</cfoutput>

			<cfset mimeTypeId = MimeTypeDbObj.getMimeTypeId()>
		</cfif>	
		<cfif isDefined("debug") and debug>Mime Type Table succesfully populated.<br/></cfif>

		<!--- ******************************************************************************************
		Populate the Role table.
		********************************************************************************************--->
		<cfif tablesToPopulate eq 'Role' or tablesToPopulate eq 'all'>
			<cfif resetTables>
				<cfquery name="reset">
					DELETE FROM Role;
					DBCC CHECKIDENT ('[Role]', RESEED, 0);
				</cfquery>
			</cfif>

			<!--- Get the data stored in the ini file. --->
			<cfset fileName = "getRole.txt">
			<cffile action="read" file="#dir##fileName#" variable="QueryObj">

			<!--- Convert the wddx to a ColdFusion query object --->
			<cfwddx action = "wddx2cfml" input = #QueryObj# output = "Data">
			<!---<cfdump var="#Data#">--->

			<cfoutput query="Data">

				<!--- Save the records into the table. --->
				<cftransaction>

				<cfquery name="getData" dbtype="hql">
					SELECT RoleId FROM Role WHERE RoleName = <cfqueryparam value="#roleName#" cfsqltype="varchar">
				</cfquery>

				<cfif arrayLen(getData) eq 0>
					<cfset RoleDbObj = EntityNew("Role")>
				<cfelse>
					<cfset RoleDbObj = EntityLoadByPk("Role", getData[1])>
				</cfif>

				<!--- Only update records when the updateRecords flag is set or there are no existing records --->
				<cfif not arrayLen(getData) or updateRecords>

					<!--- Set the values. --->
					<cfset RoleDbObj.setBlogRef(BlogDbObj)>
					<cfset RoleDbObj.setRoleUuid(roleUuid)>
					<cfset RoleDbObj.setRoleName(roleName)>
					<cfset RoleDbObj.setDescription(description)>
					<cfset RoleDbObj.setDate(now())>
					<!--- Save it --->
					<cfset EntitySave(RoleDbObj)>

				</cfif>
						
				</cftransaction>

			</cfoutput>

			<cfset roleId = RoleDbObj.getRoleId()>
		</cfif>	
		<cfif isDefined("debug") and debug>Role Table succesfully populated.<br/></cfif>

		<!--- ******************************************************************************************
		Populate the Role Capability table.
		********************************************************************************************--->
		<cfif tablesToPopulate eq 'RoleCapability' or tablesToPopulate eq 'all'>	
			<cfif resetTables>
				<cfquery name="reset">
					DELETE FROM RoleCapability;
					DBCC CHECKIDENT ('[RoleCapability]', RESEED, 0);
				</cfquery>
			</cfif>

			<!--- Get the data stored in the ini file. --->
			<cfset fileName = "getRoleCapability.txt">
			<cffile action="read" file="#dir##fileName#" variable="QueryObj">

			<!--- Convert the wddx to a ColdFusion query object --->
			<cfwddx action = "wddx2cfml" input = #QueryObj# output = "Data">
			<!---<cfdump var="#Data#">--->

			<cfoutput query="Data">

				<!--- Save the records into the table. --->
				<cftransaction>

					<cfquery name="getRole" dbtype="hql">
						SELECT RoleId FROM Role 
						WHERE RoleName = <cfqueryparam value="#roleName#" cfsqltype="varchar">
					</cfquery>
					<!---<cfdump var="#getRole#">--->

					<cfquery name="getCapability" dbtype="hql">
						SELECT CapabilityId FROM Capability 
						WHERE CapabilityName = <cfqueryparam value="#capabilityName#" cfsqltype="varchar">
					</cfquery>
					<!---<cfdump var="#getCapability#">--->


					<!--- Note: using cfqueryparam will not work here due to an ORM expecting an object. --->
					<cfquery name="getData" dbtype="hql">
						SELECT RoleCapabilityId FROM RoleCapability 
						WHERE CapabilityRef = #getCapability[1]#
						AND RoleRef = #getRole[1]#
					</cfquery>

					<!---Load the RoleCapability object--->
					<cfif arrayLen(getData) eq 0>
						<cfset RoleCapabilityDbObj = EntityNew("RoleCapability")>
					<cfelse>
						<cfset RoleCapabilityDbObj = EntityLoadByPk("RoleCapability", getData[1])>
					</cfif>

					<!--- Load the RoleDb Object --->
					<cfset RoleDbObj = entityLoad("Role", { RoleName = trim(roleName) }, "true" )>
					<!---<cfdump var="#RoleDbObj#">--->

					<!--- And load the Capability object --->
					<cfset CapabilityDbObj = entityLoad("Capability", { CapabilityName = capabilityName }, "true" )>
					<!---<cfdump var="#CapabilityDbObj#">--->

					<!--- Only update records when the updateRecords flag is set or there are no existing records --->
					<cfif not arrayLen(getData) or updateRecords>

						<!--- Set the values. --->
						<cfset RoleCapabilityDbObj.setBlogRef(BlogDbObj)>
						<cfset RoleCapabilityDbObj.setRoleRef(RoleDbObj)>
						<cfset RoleCapabilityDbObj.setCapabilityRef(CapabilityDbObj)>
						<cfset RoleCapabilityDbObj.setDate(now())>
						<!--- Save it --->
						<cfset EntitySave(RoleCapabilityDbObj)>

					</cfif>

				</cftransaction>

			</cfoutput>

			<cfset roleCapabilityId = RoleCapabilityDbObj.getRoleCapabilityId()>
		</cfif>	
		<cfif isDefined("debug") and debug>Role Capability Table succesfully populated.<br/></cfif>

		<!--- ******************************************************************************************
		Populate the Theme and Theme Setting tables at the same time. This one is tricky...
		********************************************************************************************--->
		<cfif tablesToPopulate eq 'Theme' or tablesToPopulate eq 'all'>	
			<cfif resetTables>
				<cfquery name="reset">
					DELETE FROM Theme;
					DBCC CHECKIDENT ('[Theme]', RESEED, 0);
					DELETE FROM ThemeSetting;
					DBCC CHECKIDENT ('[ThemeSetting]', RESEED, 0);
				</cfquery>
			</cfif>

			<!--- Get the theme data stored in the ini file. --->
			<cfset themeFileName = "getTheme.txt">
			<cffile action="read" file="#dir##themeFileName#" variable="ThemeQueryObj">

			<!--- Convert the wddx to a ColdFusion query object --->
			<cfwddx action = "wddx2cfml" input = #ThemeQueryObj# output = "ThemeData">
			<!---<cfdump var="#ThemeData#">--->

			<!--- Now get the theme setting data stored in the ini file. --->
			<cfset themeSettingFileName = "getThemeSetting.txt">
			<cffile action="read" file="#dir##themeSettingFileName#" variable="ThemeSettingQueryObj">

			<!--- Convert the wddx to a ColdFusion query object --->
			<cfwddx action = "wddx2cfml" input = #ThemeSettingQueryObj# output = "ThemeSettingData">
			<!---<cfdump var="#ThemeSettingData#">--->

			<!--- The Theme and ThemeSetting must have the same number of records. We can use the Theme query object to drive the query. --->
			<cfoutput query="ThemeData">

				<!--- Save the records into the table. --->
				<cftransaction>

					<!--- We are querying the query here in order to get the right theme setting by the theme.--->
					<cfquery name="getThemeSettingByTheme" dbtype="query">
						SELECT * FROM ThemeSettingData WHERE ThemeName = <cfqueryparam value="#themeName#" cfsqltype="varchar">
					</cfquery>
					<!---<cfdump var="#getThemeSettingByTheme#" label="getThemeSettingByTheme">--->

					<!--- Get the new fontId's from the current database. We used an ORDER on the data files and the orignal ID is not going to be the new Id.--->
					<!--- Get the new menu FontId from the current database --->
					<cfquery name="getMenuFontId" dbtype="hql">
						SELECT FontId FROM Font
						WHERE Font = <cfqueryparam value="#getThemeSettingByTheme.MenuFont#" cfsqltype="varchar">
					</cfquery>

					<!--- Get the new blog name FontId from the current database --->
					<cfquery name="getBlogNameFontId" dbtype="hql">
						SELECT FontId FROM Font
						WHERE Font = <cfqueryparam value="#getThemeSettingByTheme.BlogNameFont#" cfsqltype="varchar">
					</cfquery>

					<!--- Try to get the themeId.  --->
					<cfquery name="getThemeId" dbtype="hql">
						SELECT ThemeId FROM Theme
						WHERE ThemeName = <cfqueryparam value="#themeName#" cfsqltype="varchar">
					</cfquery>

					<!--- Instantiate the ThemeObj --->
					<cfif arrayLen(getThemeId) eq 0>
						<!--- Load the Theme obj --->
						<cfset ThemeDbObj = EntityNew("Theme")>
						<!--- Load the theme setting entity --->
						<cfset ThemeSettingDbObj = EntityNew("ThemeSetting")>
					<cfelse>
						<cfset ThemeDbObj = EntityLoadByPk("Theme", getThemeId[1])>
						<!--- The indexes should be the same between both tables --->
						<cfset ThemeSettingDbObj = EntityLoadByPk("ThemeSetting", getThemeId[1])>
					</cfif>

					<!--- Load the blog object if we are only populating the theme oriented tables --->
					<cfif tablesToPopulate eq 'Theme'>
						<cfset BlogDbObj = entityLoadByPk("Blog", 1)>
					</cfif>

					<!--- Populate the Theme table --->
					<!--- Load the Kendo Theme object --->
					<cfset KendoThemeDbObj = entityLoad("KendoTheme", { KendoTheme = kendoTheme }, "true" )>


					<!--- Only update records when the updateRecords flag is set or there are no existing records. Note: the query name here is getThemeId. --->
					<cfif not arrayLen(getThemeId) or updateRecords>
						<!--- Set the values. --->
						<cfset ThemeDbObj.setBlogRef(BlogDbObj)>
						<cfset ThemeDbObj.setKendoThemeRef(KendoThemeDbObj)>
						<!---Save the theme setting. --->
						<cfset ThemeDbObj.setThemeSettingRef(ThemeSettingDbObj)>
						<cfset ThemeDbObj.setThemeAlias(themeAlias)>
						<cfset ThemeDbObj.setThemeGenre(themeGenre)>
						<!--- Always set the selected theme to false. --->
						<cfset ThemeDbObj.setSelectedTheme(0)>
						<!--- And set UseTheme to true --->
						<cfset ThemeDbObj.setUseTheme(1)>
						<cfset ThemeDbObj.setThemeName(themeName)>
						<cfset ThemeDbObj.setDarkTheme(darkTheme)>
						<cfset ThemeDbObj.setDate(now())>

						<!--- Now set the values for the Theme Setting table. --->
						<!--- Load the Font object --->
						<cfset FontDbObj = entityLoad("Font", { Font = getThemeSettingByTheme.BodyFont }, "true" )>

						<!--- Set the values. --->
						<cfset ThemeSettingDbObj.setFontRef(FontDbObj)>
						<cfset ThemeSettingDbObj.setFontSize(getThemeSettingByTheme.FontSize)>
						<cfset ThemeSettingDbObj.setFontSizeMobile(getThemeSettingByTheme.FontSizeMobile)>
						<cfset ThemeSettingDbObj.setBreakpoint(getThemeSettingByTheme.Breakpoint)>
						<cfset ThemeSettingDbObj.setContentWidth(getThemeSettingByTheme.ContentWidth)>
						<cfset ThemeSettingDbObj.setMainContainerWidth(getThemeSettingByTheme.MainContainerWidth)>
						<cfset ThemeSettingDbObj.setSideBarContainerWidth(getThemeSettingByTheme.SideBarContainerWidth)>
						<cfset ThemeSettingDbObj.setBlogBackgroundImage(getThemeSettingByTheme.BlogBackgroundImage)>
						<cfset ThemeSettingDbObj.setBlogBackgroundImageMobile(getThemeSettingByTheme.BlogBackgroundImageMobile)>
						<cfset ThemeSettingDbObj.setIncludeBackgroundImages(getThemeSettingByTheme.IncludeBackgroundImages)>
						<cfset ThemeSettingDbObj.setBlogBackgroundImageRepeat(getThemeSettingByTheme.BlogBackgroundImageRepeat)>
						<cfset ThemeSettingDbObj.setBlogBackgroundImagePosition(getThemeSettingByTheme.BlogBackgroundImagePosition)>
						<cfset ThemeSettingDbObj.setBlogBackgroundColor(getThemeSettingByTheme.BlogBackgroundColor)>
						<cfset ThemeSettingDbObj.setStretchHeaderAcrossPage(getThemeSettingByTheme.StretchHeaderAcrossPage)>
						<cfset ThemeSettingDbObj.setHeaderBackgroundImage(getThemeSettingByTheme.HeaderBackgroundImage)>
						<cfif arraylen(getMenuFontId)>
							<cfset ThemeSettingDbObj.setMenuFontRef(getMenuFontId[1])>
						</cfif>
						<cfset ThemeSettingDbObj.setCoverKendoMenuWithMenuBackgroundImage(getThemeSettingByTheme.CoverKendoMenuWithMenuBackgroundImage)>
						<cfset ThemeSettingDbObj.setLogoImageMobile(getThemeSettingByTheme.LogoImageMobile)>
						<cfset ThemeSettingDbObj.setLogoMobileWidth(getThemeSettingByTheme.LogoMobileWidth)>
						<cfset ThemeSettingDbObj.setLogoImage(getThemeSettingByTheme.LogoImage)>
						<cfset ThemeSettingDbObj.setLogoPaddingTop(getThemeSettingByTheme.LogoPaddingTop)>
						<cfset ThemeSettingDbObj.setLogoPaddingRight(getThemeSettingByTheme.LogoPaddingRight)>
						<cfset ThemeSettingDbObj.setLogoPaddingLeft(getThemeSettingByTheme.LogoPaddingLeft)>
						<cfset ThemeSettingDbObj.setLogoPaddingBottom(getThemeSettingByTheme.LogoPaddingBottom)>
						<cfset ThemeSettingDbObj.setDefaultLogoImageForSocialMediaShare(getThemeSettingByTheme.DefaultLogoImageForSocialMediaShare)>
						<cfset ThemeSettingDbObj.setBlogNameTextColor(getThemeSettingByTheme.BlogNameTextColor)>
						<cfif arrayLen(getBlogNameFontId)>
							<cfset ThemeSettingDbObj.setBlogNameFontRef(getBlogNameFontId[1])><!--- This field does not require an object --->
						</cfif>
						<cfset ThemeSettingDbObj.setBlogNameFontSize(getThemeSettingByTheme.BlogNameFontSize)>
						<cfset ThemeSettingDbObj.setBlogNameFontSizeMobile(getThemeSettingByTheme.BlogNameFontSizeMobile)>
						<cfset ThemeSettingDbObj.setHeaderBackgroundColor(getThemeSettingByTheme.HeaderBackgroundColor)>
						<cfset ThemeSettingDbObj.setMenuBackgroundImage(getThemeSettingByTheme.MenuBackgroundImage)>
						<cfset ThemeSettingDbObj.setAlignBlogMenuWithBlogContent(getThemeSettingByTheme.AlignBlogMenuWithBlogContent)>
						<cfset ThemeSettingDbObj.setTopMenuAlign(getThemeSettingByTheme.TopMenuAlign)>
						<cfset ThemeSettingDbObj.setFooterImage(getThemeSettingByTheme.FooterImage)>
						<!--- For distribution, set the WebPImagesIncluded to false otherwise they will have to upload webp versions of any new background images. I'll add a better interface to handle this in the next version. --->
						<cfset ThemeSettingDbObj.setWebPImagesIncluded(false)>
						<cfset ThemeSettingDbObj.setDate(now())>
						<!--- Save the theme setting --->
						<cfset EntitySave(ThemeSettingDbObj)>
						<!--- Save the theme --->
						<cfset EntitySave(ThemeDbObj)>

					</cfif>
				</cftransaction>

			</cfoutput>
			<cfset themeId = ThemeDbObj.getThemeId()>
			<cfset themeSettingId = ThemeSettingDbObj.getThemeSettingId()> 
		</cfif>
		<cfif isDefined("debug") and debug>Theme Setting Table succesfully populated.<br/></cfif>

		<!--- ******************************************************************************************
		Populate the User table using the form values sent in
		********************************************************************************************--->
		<cfif tablesToPopulate eq 'User' or tablesToPopulate eq 'all'>
			<cfif resetTables>
				<cfquery name="reset">
					DELETE FROM UserRole;
					DBCC CHECKIDENT ('[UserRole]', RESEED, 0);
					DELETE FROM Users;
					DBCC CHECKIDENT ('[Users]', RESEED, 0);
				</cfquery>
			</cfif>

			<!--- Get the data from the .ini file --->
			<cfset firstName = getProfileString(application.blogIniPath, "default", "firstName")>
			<cfset lastName = getProfileString(application.blogIniPath, "default", "lastName")>
			<cfset profileDisplayName = getProfileString(application.blogIniPath, "default", "profileDisplayName")>
			<cfset email = getProfileString(application.blogIniPath, "default", "email")>
			<cfset website = getProfileString(application.blogIniPath, "default", "website")>
			<cfset userName = getProfileString(application.blogIniPath, "default", "userName")>
			<cfset password = getProfileString(application.blogIniPath, "default", "password")>
			<cfset securityAnswer1 = getProfileString(application.blogIniPath, "default", "securityAnswer1")>
			<cfset securityAnswer2 = getProfileString(application.blogIniPath, "default", "securityAnswer2")>
			<cfset securityAnswer3 = getProfileString(application.blogIniPath, "default", "securityAnswer3")>

			<!--- This is a local function --->
			<cfset salt = this.users.generateSalt()>
			<cfset uuid = createUUID()>

			<cfif isDefined("debug") and debug>Captured profile information.<br/></cfif>

			<!--- Use a transaction --->
			<cftransaction>
				<!--- ******************** Save the user ******************** --->
				<!--- Load the blog table and get the first record (there only should be one record at this time). This will pass back an object with the value of the blogId. This is needed as the setBlogRef is a foreign key and for some odd reason ColdFusion or Hybernate must have an object passed as a reference instead of a hardcoded value. --->
				<cfset BlogDbObj = entityLoadByPk("Blog", 1)>

				<cfquery name="getUserId" dbtype="hql">
					SELECT new Map ( 
						UserId as UserId 
					)
					FROM Users 
					WHERE UserName = <cfqueryparam value="#userName#">
					AND Active = <cfqueryparam cfsqltype="cf_sql_bit" value="1">
				</cfquery>
				<!---<cfdump var="#getUserId#" label="getUserId">--->

				<!--- Load the entity. --->
				<cfif arrayLen(getUserId)>
					<cfset userId = getUserId[1]["UserId"]>
					<!--- Load the entity by the username --->
					<cfset UserDbObj = entityLoadByPk("Users", userId)>
				<cfelse>
					<!--- Create a new entity --->
					<cfset UserDbObj = entityNew("Users")>
				</cfif>

				<!--- Only update records when the updateRecords flag is set or there are no existing records --->
				<cfif not arrayLen(getUserId) or updateRecords>
					<!--- Use the entity objects to set the data. --->
					<cfset UserDbObj.setBlogRef(BlogDbObj)>
					<!--- Create the UUID for new records. --->
					<cfif not arrayLen(getUserId)>
						<cfset UserDbObj.setUserToken(uuid)>
					</cfif>
					<cfset UserDbObj.setFirstName(firstName)>
					<cfset UserDbObj.setLastName(lastName)>
					<cfset UserDbObj.setDisplayName(profileDisplayName)>
					<cfset UserDbObj.setFullName("#firstName# #lastName#")>	
					<cfset UserDbObj.setEmail(email)>
					<cfset UserDbObj.setWebsite(website)>
					<cfset UserDbObj.setUserName(userName)>
					<cfset UserDbObj.setPassword(#hash(salt & password, "SHA-512")#)>
					<cfset UserDbObj.setSalt(salt)>
					<cfif len(securityAnswer1) and len(securityAnswer2) and len(securityAnswer3)>
						<cfset UserDbObj.setSecurityAnswer1(securityAnswer1)>
						<cfset UserDbObj.setSecurityAnswer2(securityAnswer2)>
						<cfset UserDbObj.setSecurityAnswer3(securityAnswer3)>
					</cfif>
					<cfset UserDbObj.setChangePasswordOnLogin(false)>
					<cfset UserDbObj.setLastLogin(javaCast("null", ""))><!--- No date yet: null. BoxLang's ORM can't store "" in a date column (2026-11-01). --->
					<cfset UserDbObj.setActive(true)>
					<cfset UserDbObj.setDate(now())>

				</cfif>

				<cfif isDefined("debug") and debug>User Table succesfully populated.<br/></cfif>

				<!--- ******************** Save the user role ******************** --->

				<!--- When inserting the original data, always load the administrator role --->

				<cfset RoleDbObj = entityLoad("Role", { RoleName = 'Administrator' }, "true" )>
				<cfif arrayLen(getUserId)>
					<cfset UserRoleDbObj = entityLoadByPK("UserRole", 1)>
				<cfelse><!---<cfif arrayLen(getUserId)>--->
					<!--- Create a new entity --->
					<cfset UserRoleDbObj = entityNew("UserRole")>
				</cfif><!---<cfif arrayLen(getUserId)>--->
				<cfset UserRoleDbObj.setBlogRef(BlogDbObj)>
				<cfset UserRoleDbObj.setRoleRef(RoleDbObj)>
				<cfset UserRoleDbObj.setUserRef(UserDbObj)>
				<cfset UserRoleDbObj.setDate(now())>

				<!--- Save the entities in reverse order that they were instantiated --->
				<cfset EntitySave(UserRoleDbObj)>
				<cfset EntitySave(RoleDbObj)>
				<cfset EntitySave(UserDbObj)>

			</cftransaction>

			<!--- Mark the blog as installed in the ini file--->
			<cfset setProfileString(application.blogIniPath, "default", "installed", true)>

		</cfif>

		<cfif isDefined("debug") and debug>Completed installation.<br/></cfif>
				
	</cffunction>
			
	<!---******************************************************************************************************** 
		Formatting
	*********************************************************************************************************--->

	<cffunction name="XHTMLParagraphFormat" returntype="string" output="false">
		<cfargument name="strTextBlock" required="true" type="string" />
		<cfreturn REReplace("<p>" & arguments.strTextBlock & "</p>", "\r+\n\r+\n", "</p><p>", "ALL") />
	</cffunction>
	
	<!--- ****************************************************************************************************** 
	Helper functions
	********************************************************************************************************--->
					
	<!--- Gets the client IP address. See https://www.gregoryalexander.com/blog/2025/4/5/getting-the-clients-ip-address-using-lucee-and-coldfusion for more information --->
	<cffunction name="getIpAddress" returntype="string" output="false">
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var httpHeaders = "">
		<cfset var ipAddress = "">
		
		<!--- Get the HTTP Headers --->
		<cfset httpHeaders = getHTTPRequestData()["headers"]>
		<!---
		If you already know what key you want, and that your server supports the the key, you can skip this step and use:
		<cfset ipAddress = getHTTPRequestData()["headers"]["x-forwarded-for"]> replace x-forwarded-for with your own desired key.
		--->

		<!--- Determine if the x-forwarded-for key exists. --->
		<cfif structKeyExists(httpHeaders,"x-forwarded-for")>
			<!--- The x-forwarded-for is by far the most common header to get the IP. However, it still may not exist, espcially on Windows based servers! --->
			<cfset ipAddress = httpHeaders["x-forwarded-for"]>
		<cfelseif structKeyExists(httpHeaders,"x-real-ip")>
			<!--- The x-real-ip is used when load balancing or on nginx servers --->
			<cfset ipAddress = httpHeaders["x-real-ip"]>
		<!--- This is a proprietary cloudfare header. From what I read, CloudFlare will still configure the x-forwarded-for along with this key and some have complained that the cf-connecting key is only available with a upgraded premium plan --->
		<cfelseif structKeyExists(httpHeaders,"cf-connecting-ip")>
			<cfset ipAddress = httpHeaders["cf-connecting-ip"]>
		<!--- This is a proprietary fastly header --->
		<cfelseif structKeyExists(httpHeaders,"fastly-client-ip")>
			<cfset ipAddress = httpHeaders["fastly-client-ip"]>
		<cfelse>
			<cfset ipAddress = CGI.Remote_Addr>
		</cfif> 
			
		<!--- The headers are sent by the client, so they can hold anything: a list of addresses (x-forwarded-for has one address for each proxy, the visitor is the first), or text that a scanner made up. The ip address column is short, and a value that does not fit made saving the visitor fail. Use the first address, and only when it looks like an ip address, otherwise use the address of the connection. --->
		<cfset ipAddress = trim(listFirst(ipAddress, ","))>
		<cfif not reFind("^[0-9a-fA-F:.]{2,45}$", ipAddress) or not (find(".", ipAddress) or find(":", ipAddress))>
			<cfset ipAddress = trim(CGI.Remote_Addr)>
		</cfif>

		<cfreturn ipAddress>
			
	</cffunction>
			
	<cffunction name="getPageUrl" returntype="string" output="true">
		<cfargument name="includePort" required="false" default="false" type="boolean" />

		<!--- Get request object from the jsp pageContext object. BoxLang's page context has getRequestURL but not getQueryString or
		getServerPort (2026-10-31); those come from the CGI scope there. --->
		<cfset PageRequestObj = getPageContext().getRequest()>
		<!--- Get the URL. This does not include the port or the query string --->
		<cfset pageUrl = PageRequestObj.getRequestURL().toString()>
		<cftry>
			<cfset pageQueryString = PageRequestObj.getQueryString()>
			<cfcatch type="any"><cfset pageQueryString = cgi.query_string></cfcatch>
		</cftry>

		<!--- Build the URL string --->
		<cfif arguments.includePort>
			<cftry>
				<cfset pagePort = PageRequestObj.getServerPort()>
				<cfcatch type="any"><cfset pagePort = cgi.server_port></cfcatch>
			</cftry>
			<cfset pageUrl = pageUrl & ':' & pagePort>
		</cfif>
		<!--- Note: the pageQueryString may be undefined when there is an index.cfm. This may throw an error if I don't use an isDefined --->
		<cfif isDefined("pageQueryString") and len(pageQueryString)>
			<cfset pageUrl = pageUrl & '?' & pageQueryString>
		</cfif>

		<!--- Return it --->
		<cfreturn pageUrl>

	</cffunction>
			
	<!--- Identifies the visitor's browser from the User-Agent string. This replaced the ua-parser.js library. The blog only needs to know the browser (see anonymousUserDetail.cfm). --->
	<cffunction name="parseBrowser" access="public" returntype="struct" output="false"
			hint="Identifies the browser in a User-Agent string. Returns a struct with the browser family (ie Chrome, Firefox, Safari, Edge), and the major, minor and patch version numbers. The family is 'Unknown' when the browser is not recognized.">
		<cfargument name="userAgent" type="string" required="true" />

		<cfset var result = { "family": "Unknown", "major": "", "minor": "", "patch": "" }>
		<cfset var parser = "">
		<cfset var match = "">
		<cfset var versionParts = []>

		<!--- The parsers are checked in order and the first match wins. Browsers that are built on top of Chrome or Safari (Edge, Opera, Vivaldi, Samsung Internet...) also have Chrome and Safari in their User-Agent, so they must be checked before Chrome and Safari. The first group in the expression is the version. --->
		<cfset var parsers = [
			{ "regex": "Edg(?:e|A|iOS)?/([0-9.]+)", "family": "Edge" },
			{ "regex": "OPR/([0-9.]+)", "family": "Opera" },
			{ "regex": "OPiOS/([0-9.]+)", "family": "Opera" },
			{ "regex": "Opera.*Version/([0-9.]+)", "family": "Opera" },
			{ "regex": "Vivaldi/([0-9.]+)", "family": "Vivaldi" },
			{ "regex": "SamsungBrowser/([0-9.]+)", "family": "Samsung Internet" },
			{ "regex": "UCBrowser/([0-9.]+)", "family": "UC Browser" },
			{ "regex": "DuckDuckGo/([0-9.]+)", "family": "DuckDuckGo Browser" },
			{ "regex": "MiuiBrowser/([0-9.]+)", "family": "MIUI Browser" },
			{ "regex": "YaBrowser/([0-9.]+)", "family": "Yandex Browser" },
			{ "regex": "Brave/([0-9.]+)", "family": "Brave" },
			{ "regex": "Chromium/([0-9.]+)", "family": "Chromium" },
			{ "regex": "CriOS/([0-9.]+)", "family": "Chrome for iOS" },
			{ "regex": "Chrome/([0-9.]+)", "family": "Chrome" },
			{ "regex": "FxiOS/([0-9.]+)", "family": "Firefox for iOS" },
			{ "regex": "Firefox/([0-9.]+)", "family": "Firefox" },
			{ "regex": "Version/([0-9.]+).*Safari/", "family": "Safari" },
			{ "regex": "MSIE ([0-9.]+);", "family": "Internet Explorer" },
			{ "regex": "Trident/.*rv:([0-9.]+)", "family": "Internet Explorer" }
		]>

		<cfloop array="#parsers#" index="parser">

			<cfset match = reFindNoCase(parser.regex, arguments.userAgent, 1, true)>

			<cfif match.pos[1] gt 0>
				<cfset result.family = parser.family>

				<!--- Split the version into the major, minor and patch numbers --->
				<cfif arrayLen(match.pos) gt 1 and match.len[2] gt 0>
					<cfset versionParts = listToArray(mid(arguments.userAgent, match.pos[2], match.len[2]), ".")>
					<cfif arrayLen(versionParts) gte 1><cfset result.major = versionParts[1]></cfif>
					<cfif arrayLen(versionParts) gte 2><cfset result.minor = versionParts[2]></cfif>
					<cfif arrayLen(versionParts) gte 3><cfset result.patch = versionParts[3]></cfif>
				</cfif>

				<cfbreak>
			</cfif>

		</cfloop>

		<cfreturn result>

	</cffunction>

	<!---
	Detects if a request is coming from a known bot, spider, crawler or automated tool. This replaced the isbot.js library. Works in both Adobe ColdFusion and Lucee. This is used to set the IsBot column when visitors are logged.
	--->
	<cffunction name="isBot" access="public" returntype="boolean" output="false">
		<!--- Fetch the user agent and safely default to an empty string if missing --->
		<cfargument name="userAgent" required="false" type="string" default="#trim(CGI.HTTP_USER_AGENT)#" />

		<cfset var testAgent = arguments.userAgent>
		<cfset var botPattern = "">

		<cfif len(testAgent) EQ 0>
			<cfreturn true><!--- Frequently, requests with entirely empty user agents are malicious bots --->
		</cfif>

		<!--- The Cubot phone brand has 'bot' in its name and is not a bot --->
		<cfset testAgent = reReplaceNoCase(testAgent, "cubot", "", "all")>

		<!--- A regular expression of the common search engines, social media and SEO crawlers, and the tools that scripts and automated tests use to fetch pages. The generic crawl, spider and bot at the end catch most of the rest. --->
		<cfset botPattern = "(?i)(googlebot|bingbot|yandexbot|baidu|slurp|duckduckgo|ia_archiver|facebot|facebookexternalhit|twitterbot|linkedinbot|pinterestbot|ahrefsbot|semrushbot|dotbot|rogerbot|mj12bot|screaming frog|whatsapp|telegram|lighthouse|pagespeed|gtmetrix|pingdom|headless|selenium|puppeteer|playwright|phantomjs|curl|wget|python|php|libwww|go-http-client|okhttp|axios|node-fetch|java/|httpclient|postman|insomnia|scrapy|aiohttp|urllib|mechanize|feedfetcher|crawl|spider|bot)">

		<!--- Perform a regular expression match --->
		<cfif reFind(botPattern, testAgent) GT 0>
			<cfreturn true>
		</cfif>

		<cfreturn false>
	</cffunction>
			
	<!--- Gregory's adaption of Raymond's getActiveDays function. This returns a query object of all of the days with a blog post and it is used for the Kendo calendar.--->
	<cffunction name="getAllActiveDates" returnType="array" output="false" 
		hint="Returns query object of all of the posted dates. This will be used for the new Kendo calendar control.">
		
		<cfset var Data = "[]" />
		
		<cfquery name="Data" dbtype="hql">
			SELECT DISTINCT new Map (
				Post.DatePosted as DatePosted
			)
			FROM Post as Post
			WHERE 0=0
				AND Released = <cfqueryparam value="1">
				AND Post.Remove <> <cfqueryparam value="1" cfsqltype="cf_sql_bit">
				<!--- Posts only, not pages (2026-11-17, owner): the calendar marked the days docs pages were made. See getArchives. --->
				AND (Post.IsPage = <cfqueryparam value="0" cfsqltype="cf_sql_bit"> OR Post.IsPage IS NULL)
				AND BlogRef = #application.BlogDbObj.getBlogId()#
		</cfquery>

		<!---Return the query object.--->
		<cfreturn data>

	</cffunction>
			
	<!--- From https://cflib.org/udf/listCompare
	Compares one list against another to find the elements in the first list that don't exist in the second list.
	v2 mod by Scott Coldwell

	@param List1:      	Full list of delimited values. (Required)
	@param List2:      	Delimited list of values you want to compare to List1. (Required)
	@param Delim1:      Delimiter used for List1.  Default is the comma. (Optional)
	@param Delim2:      Delimiter used for List2.  Default is the comma. (Optional)
	@param Delim3:      Delimiter to use for the list returned by the function.  Default is the comma. (Optional)
	@return Returns a delimited list of values. 
	@author Rob Brooks-Bilson (rbils@amkor.com) 
	@version 2, June 25, 2009 
	--->
	<cffunction name="listCompare" output="false" returnType="string">
		<cfargument name="list1" type="string" required="true" />
		<cfargument name="list2" type="string" required="true" />
		<cfargument name="delim1" type="string" required="false" default="," />
		<cfargument name="delim2" type="string" required="false" default="," />
		<cfargument name="delim3" type="string" required="false" default="," />

		<cfset var list1Array = ListToArray(arguments.List1,Delim1) />
		<cfset var list2Array = ListToArray(arguments.List2,Delim2) />

		<!--- Remove the subset List2 from List1 to get the diff --->
		<cfset list1Array.removeAll(list2Array) />

		<!--- Return in list format --->
		<cfreturn arrayToList(list1Array, Delim3) />
	</cffunction>
			
	<cffunction name="sanitizeString" access="public" returnType="string" output="false" 
			hint="Sanitizes the HTML from a string. This function uses Jsoup and should be used prior to inserting data into the database to sanitize a string. Note: this is a slower function so don't use it when looping through tons of strings.">
		<cfargument name="str" type="string" required="true" default="">
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var sanitizedStr = "">
			
		<!--- We need to clean up the html and other special characters from the json ---> 
		<!--- Remove non breaking spaces --->
		<cfset str = replaceNoCase(str, '&nbsp;', '', "all")>
		<!--- And remove other HTML... --->
		<cfinvoke component="#application.jsoupComponentPath#" method="jsoupSanitize" returnvariable="sanitizedStr">
			<cfinvokeargument name="str" value="#str#">
		</cfinvoke>
			
		<cfreturn sanitizedStr>
			
	</cffunction>
			
	<!--- Modified function taken from http://adampresley.github.io/2009/03/19/coldfusion-random-id-generation.html --->
	<cffunction name="generateRandomString" returntype="string" access="public" output="false">
		<cfargument name="numCharacters" type="numeric" required="false" default="8" />

		<cfset var chars = "abcdefghijklmnopqrstuvwxyz1234567890" />
		<cfset var random = createObject("java", "java.util.Random").init() />
		<cfset var result = createObject("java", "java.lang.StringBuffer").init(javaCast("int", arguments.numCharacters)) />
		<cfset var index = 0 />

		<cfloop from="1" to="#arguments.numCharacters#" index="index">
			<cfset result.append(chars.charAt(random.nextInt(chars.length()))) />
		</cfloop>

		<cfreturn result.toString() />
	</cffunction>
			
	<!--- This is used for Captcha and is a Raymon Camden function --->
	<cffunction name="makeRandomString" returnType="string" output="false">
		<cfset var chars = "23456789ABCDEFGHJKMNPQRS">
		<cfset var length = randRange(4,7)>
		<cfset var result = "">
		<cfset var i = "">
		<cfset var char = "">

		<cfscript>
		for(i=1; i <= length; i++) {
			char = mid(chars, randRange(1, len(chars)),1);
			result&=char;
		}
		</cfscript>

		<cfreturn result>
	</cffunction>
	<cffunction name="ensureListeners" access="public" returnType="void" output="false" hint="Adds back whatever listens to the blog's events after they were cleared (turning a plugin on or off, tests): the webhooks, the API's change log and the plugins that are on (2026-11-23). Application.cfc calls it on every request; each part checks one flag in the application scope and stops, so it costs next to nothing.">
		<cftry><cfset this.webhooks.ensureListening(this.hooks)><cfcatch type="any"></cfcatch></cftry>
		<cftry><cfset this.publicApi.ensureListening(this.hooks)><cfcatch type="any"></cfcatch></cftry>
		<cftry><cfset this.plugins.ensureLoaded(this.hooks)><cfcatch type="any"></cfcatch></cftry>
	</cffunction>

	<cffunction name="refreshInstanceData" access="public" returnType="void" output="false" hint="Reads the blog's settings from application.BlogDbObj and application.BlogOptionDbObj into the instance struct, in place, so the services that hold it see the change (2026-11-23). Application.cfc calls it on every public request; Galaxie.cfc and its services are made once per start of the blog.">
		<cfif not structKeyExists(variables, "instance") or not isStruct(variables.instance)><cfset variables.instance = structNew()></cfif>
		<cfset variables.instance.ownerEmail = application.BlogDbObj.getBlogEmail()>
		<cfset variables.instance.ccEmail = application.BlogDbObj.getCcEmailAddress()>
		<cfset variables.instance.blogUrl = application.BlogDbObj.getblogUrl()>
		<!--- Settings. --->
		<cfset variables.instance.parentSiteName = application.BlogDbObj.getBlogParentSiteName()>
		<cfset variables.instance.parentSiteLink = application.BlogDbObj.getBlogParentSiteUrl()>	
		<cfset variables.instance.blogTitle = application.BlogDbObj.getBlogTitle()>
		<cfset variables.instance.blogDescription = application.BlogDbObj.getBlogDescription()>
		<cfset variables.instance.blogDBType = application.BlogDbObj.getBlogDatabaseType()>
		<cfset variables.instance.locale = application.BlogDbObj.getBlogLocale()>
		<!--- I am depracating this. --->
		<cfset variables.instance.commentsFrom = "">
		<cfset variables.instance.failTo = application.BlogDbObj.getBlogEmailFailToAddress()>
		<cfset variables.instance.mailServer = application.BlogDbObj.getBlogMailServer()>
		<cfset variables.instance.mailusername = application.BlogDbObj.getBlogMailServerUserName()>
		<cfset variables.instance.mailpassword = application.BlogDbObj.getBlogMailServerPassword()>
		<!--- Depracated. --->
		<cfset variables.instance.pingurls = "">
		<cfset variables.instance.blogTimeZone = application.BlogDbObj.getBlogTimeZone()>
		<cfset variables.instance.offset = application.BlogDbObj.getBlogServerTimeZoneOffset()>
		<!--- Depracated. --->
		<cfset variables.instance.trackbackspamlist = "">
		<cfset variables.instance.blogkeywords = application.BlogDbObj.getBlogMetaKeywords()>
		<!--- Blog option settings --->
		<cfset variables.instance.maxentries = application.BlogOptionDbObj.getEntriesPerBlogPage()>
		<cfset variables.instance.moderate = application.BlogOptionDbObj.getBlogModerated()>
		<cfset variables.instance.usecaptcha = application.BlogOptionDbObj.getUseCaptcha()>
		<cfset variables.instance.allowgravatars = application.BlogOptionDbObj.getAllowGravatar()>
		<!--- Static settings --->	
		<cfset variables.instance.usecfp = false>
		<cfset variables.instance.filebrowse = true>
		<cfset variables.instance.settings = true>
		<!--- The following settings are depracated. --->
		<cfset variables.instance.imageroot = "">
		<cfset variables.instance.itunesSubtitle = "">
		<cfset variables.instance.itunesSummary = "">
		<cfset variables.instance.itunesKeywords = "">
		<cfset variables.instance.itunesAuthor = "">
		<cfset variables.instance.itunesImage = "">
		<cfset variables.instance.itunesExplicit = "">
		<cfset variables.instance.usetweetbacks = false>
		<!--- Authentication --->
		<cfset variables.instance.installed = application.BlogDbObj.getBlogInstalled()>
		<cfset variables.instance.saltalgorithm = application.BlogDbObj.getSaltAlgorithm()>
		<cfset variables.instance.saltkeysize = application.BlogDbObj.getSaltAlgorithmSize()>
		<cfset variables.instance.hashalgorithm = application.BlogDbObj.getHashAlgorithm()>
		<cfset variables.instance.encryptionPhrase = application.BlogDbObj.getServiceKeyEncryptionPhrase()>
		<!--- AddThis is now depracated  --->
		<cfset variables.instance.addThisApiKey = application.BlogOptionDbObj.getAddThisApiKey()>	
		<cfif not len(variables.instance.failTo ?: "")><cfset variables.instance.failTo = variables.instance.ownerEmail></cfif>
	</cffunction>

	<cffunction name="clearMemoryCaches" access="public" returnType="void" output="false" hint="Forgets the lookups kept in memory (2026-11-23): category, tag and collection addresses, the time zone and which posts exist.">
		<cfset structDelete(variables, "catAliasCache")>
		<cfset structDelete(variables, "tagAliasCache")>
		<cfset structDelete(variables, "collectionAliasCache")>
		<cfset structDelete(variables, "blogTimeZoneIdCache")>
		<cftry><cfif structKeyExists(this, "posts")><cfset this.posts.clearMemoryCaches()></cfif><cfcatch type="any"></cfcatch></cftry>
	</cffunction>

	<cffunction name="getInstanceData" access="public" returntype="struct" output="false" hint="The blog's settings read in init (the same struct, not a copy), for the services in models/services (2026-11-22).">
		<cfreturn variables.instance>
	</cffunction>

			
</cfcomponent>
