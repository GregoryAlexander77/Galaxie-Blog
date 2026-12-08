<cfcomponent displayName="Blog" output="true" hint="Galaxie Blog's main cfc. Handles database and other system functions. Originally written by Raymond Camden">

	<!--- Load utils imediately. --->
	<cfset variables.utils = createObject("component", "utils")>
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
	<cfset variables.cfgFile = "#getDirectoryFromPath(getCurrentTemplatePath())#/blog.ini.cfm">

	<!--- used for rendering --->
	<cfset variables.renderMethods = structNew()>

	<!--- used for settings --->
	<cfset variables.instance = "">

	<!--- Note: when adding a new element in the settings page, you must put it here if it is usign Raymond's logic in blog.cfc. If you don't , you will get a 'xx is not a valid property.' error thrown from the utils.cfc, the new property has not been added to this list. --->
	<cffunction name="init" access="public" returnType="blog" output="false"
		hint="Initialize the blog engine">

		<cfargument name="name" type="string" required="false" default="default" hint="Blog name, defaults to default in blog.ini">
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
			<cfset instance.ownerEmail = application.BlogDbObj.getBlogEmail()>
			<cfset instance.ccEmail = application.BlogDbObj.getCcEmailAddress()>
			<cfset instance.blogUrl = application.BlogDbObj.getblogUrl()>
			<!--- Settings. --->
			<cfset instance.parentSiteName = application.BlogDbObj.getBlogParentSiteName()>
			<cfset instance.parentSiteLink = application.BlogDbObj.getBlogParentSiteUrl()>	
			<cfset instance.blogTitle = application.BlogDbObj.getBlogTitle()>
			<cfset instance.blogDescription = application.BlogDbObj.getBlogDescription()>
			<cfset instance.blogDBType = application.BlogDbObj.getBlogDatabaseType()>
			<cfset instance.locale = application.BlogDbObj.getBlogLocale()>
			<!--- I am depracating this. --->
			<cfset instance.commentsFrom = "">
			<cfset instance.failTo = application.BlogDbObj.getBlogEmailFailToAddress()>
			<cfset instance.mailServer = application.BlogDbObj.getBlogMailServer()>
			<cfset instance.mailusername = application.BlogDbObj.getBlogMailServerUserName()>
			<cfset instance.mailpassword = application.BlogDbObj.getBlogMailServerPassword()>
			<!--- Depracated. --->
			<cfset instance.pingurls = "">
			<cfset instance.blogTimeZone = application.BlogDbObj.getBlogTimeZone()>
			<cfset instance.offset = application.BlogDbObj.getBlogServerTimeZoneOffset()>
			<!--- Depracated. --->
			<cfset instance.trackbackspamlist = "">
			<cfset instance.blogkeywords = application.BlogDbObj.getBlogMetaKeywords()>
			<!--- Blog option settings --->
			<cfset instance.maxentries = application.BlogOptionDbObj.getEntriesPerBlogPage()>
			<cfset instance.moderate = application.BlogOptionDbObj.getBlogModerated()>
			<cfset instance.usecaptcha = application.BlogOptionDbObj.getUseCaptcha()>
			<cfset instance.allowgravatars = application.BlogOptionDbObj.getAllowGravatar()>
			<!--- Static settings --->	
			<cfset instance.usecfp = false>
			<cfset instance.filebrowse = true>
			<cfset instance.settings = true>
			<!--- The following settings are depracated. --->
			<cfset instance.imageroot = "">
			<cfset instance.itunesSubtitle = "">
			<cfset instance.itunesSummary = "">
			<cfset instance.itunesKeywords = "">
			<cfset instance.itunesAuthor = "">
			<cfset instance.itunesImage = "">
			<cfset instance.itunesExplicit = "">
			<cfset instance.usetweetbacks = false>
			<!--- Authentication --->
			<cfset instance.installed = application.BlogDbObj.getBlogInstalled()>
			<cfset instance.saltalgorithm = application.BlogDbObj.getSaltAlgorithm()>
			<cfset instance.saltkeysize = application.BlogDbObj.getSaltAlgorithmSize()>
			<cfset instance.hashalgorithm = application.BlogDbObj.getHashAlgorithm()>
			<cfset instance.encryptionPhrase = application.BlogDbObj.getServiceKeyEncryptionPhrase()>
			<!--- AddThis is now depracated  --->
			<cfset instance.addThisApiKey = application.BlogOptionDbObj.getAddThisApiKey()>	
		</cfif>

		<!--- Name the blog --->
		<cfset instance.name = arguments.name>

		<!--- If FailTo is blank, use Admin email --->
		<cfif instance.failTo is "">
			<cfset instance.failTo = instance.ownerEmail>
		</cfif>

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

	<!--- //************************************************************************************************************
			Page content
	//**************************************************************************************************************--->
			
	<cffunction name="isContentTemplateActive" access="public" returntype="boolean" output="false" 
			hint="Determines if a content template is active">
		<cfargument name="contentTemplateId" type="string" required="false" default="">
		<cfargument name="contentTemplate" type="string" required="false" default="">
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var Data = "">
			
		<!---
			Content template names are stored in the db. Some of these are:
			navigationMenu
			compositeHeader
			aboutWindow
			bioWindow
			contactWindow
			searchWindow
			downloadWindow
			subscribe
			popularPosts
			authorBio
			downloadPod
			subscribePod
			cfBlogsFeedPod
			recentPostsPod
			recentCommentsPod
			categoriesPod
			archivesPod
			monthlyArchivesPod
			blogPostCalendarPod
			compositeFooter
		---> 
			
		<!--- We need the contentTemplateId or the contentTemplate --->
		<cfif len(arguments.contentTemplateId) or len(arguments.contentTemplate)>
		
			<cfquery name="Data" dbtype="hql">
				SELECT new Map (
					ContentTemplate.Active as Active
				)
				FROM ContentTemplate as ContentTemplate
				WHERE 0=0
			<cfif len(arguments.contentTemplateId)>
				AND ContentTemplate.ContentTemplateId = <cfqueryparam value="#arguments.contentTemplateId#">
			</cfif>
			<cfif len(arguments.contentTemplate)>
				AND ContentTemplate.ContentTemplateName = <cfqueryparam value="#arguments.contentTemplate#">
			</cfif>
			</cfquery>
				
			<!--- 2026-10-13: a template is enabled unless it was explicitly turned off. An empty (NULL) Active, or a key the HQL map
			left out because the value was NULL (Lucee), counts as enabled, matching the entity's default and what the installer
			saves. Previously a NULL showed the Enable checkbox unchecked. --->
			<cfif arrayLen(Data)>
				<cfif not structKeyExists(Data[1], "Active") or isNull(Data[1]["Active"]) or not isBoolean(Data[1]["Active"])>
					<cfreturn true>
				</cfif>
				<cfreturn Data[1]["Active"]>
			<cfelse>
				<cfreturn 0>
			</cfif>
			
		</cfif><!---<cfif len(arguments.contentTemplateId) or len(arguments.contentTemplate)>--->
	
	</cffunction>
			
	<cffunction name="getPageContent" access="public" returnType="array" output="false" 
			hint="Gets page data by the pageId and other optional args. The pageId is required, all other arguements are optional">
		<cfargument name="pageId" type="string" required="true" default="">
		<cfargument name="contentZoneId" type="string" required="false" default="">
		<cfargument name="contentZoneName" type="string" required="false" default="">
		<cfargument name="contentTemplateId" type="string" required="false" default="">
		<cfargument name="contentTemplate" type="string" required="false" default="">
		<cfargument name="themeId" type="string" required="false" default="">

		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				Page.PageId as PageId,
				PageType.PageTypeId as PageTypeId,
				ContentZone.ContentZoneId as ContentZoneId,
				ContentZone.ContentZoneName as ContentZoneName,
				ContentTemplate.ContentTemplateId as ContentTemplateId, 
				ContentTemplate.ContentTemplateName as ContentTemplateName,
				ContentTemplate.ContentTemplatePath as ContentTemplatePath,
				ContentTemplate.CustomOutput as CustomOutput,
				ContentOutput.ContentOutputId as ContentOutputId,
				ContentOutput.ContentOutputMobile as ContentOutputMobile,
				ContentOutput.ContentOutput as ContentOutput,
				ContentOutput.ThemeRef as ContentOutputThemeId,
				ContentOutput.Active as ContentOutputActive
			)
			FROM Page as Page
			<!--- The PageTypeRef is a column in the page table that points to the PageType table. --->
			JOIN Page.PageTypeRef as PageType
			<!--- ContentTemplates is the psuedo object based key in Page.cfc that points to the ContentTemplate table. --->
			JOIN Page.ContentTemplates as ContentTemplate
			JOIN ContentTemplate.ContentZones as ContentZone
			LEFT JOIN ContentTemplate.ContentOutput as ContentOutput
			WHERE 0=0
				AND (Page.PageId = <cfqueryparam cfsqltype="cf_sql_integer" value="#arguments.pageId#">)
				AND (Page.Active = <cfqueryparam cfsqltype="cf_sql_bit" value="1">)
			<cfif len(arguments.contentZoneId)>
				AND (ContentZone.ContentZoneId = <cfqueryparam value="#arguments.contentZoneId#" cfsqltype="integer">)
			</cfif>
			<cfif len(arguments.contentZoneName)>
				AND (ContentZone.ContentZoneName = <cfqueryparam value="#arguments.contentZoneName#" cfsqltype="varchar">)
			</cfif>
			<cfif len(arguments.contentTemplateId)>
				AND (ContentTemplate.ContentTemplateId = <cfqueryparam value="#arguments.contentTemplateId#" cfsqltype="integer">)
			</cfif>
			<cfif len(arguments.contentTemplate)>
				AND (ContentTemplate.ContentTemplateName = <cfqueryparam value="#arguments.contentTemplate#" cfsqltype="varchar">)

			</cfif>
			<cfif len(arguments.themeId)>
				AND (ContentOutput.ThemeRef  = <cfqueryparam cfsqltype="cf_sql_integer" value="#arguments.themeId#"> OR ContentOutput.ThemeRef IS NULL) 
			</cfif>
			ORDER BY
				ContentTemplateId
		</cfquery>

		<cfreturn Data>
	
	</cffunction>
				
	<cffunction name="getContentOutputThemeIdList" access="public" returnType="string" output="false" 
			hint="Returns a list of page content theme Id's. This function is used to determine the value of the theme dropdown values when setting content in the admin page. Typically this is either 'all' and the assigned theme, or 'all' and the theme chosen in the theme settings grid.">
		<cfargument name="pageId" type="string" required="true">
		<cfargument name="contentTemplate" type="string" required="true">
		<cfargument name="themeId" type="string" required="false" default="">
		<cfargument name="includeAllLabel" type="string" required="false" default="false">
			
		<cfparam name="local.themeIdList" default="">

		<cfinvoke component="#application.blog#" method="getPageContent" returnvariable="pageContent">
			<cfinvokeargument name="pageId" value="#arguments.pageId#">
			<cfinvokeargument name="contentTemplate" value="#arguments.contentTemplate#">
			<cfif len(arguments.themeId)>
				<cfinvokeargument name="themeId" value="#arguments.themeId#">
			</cfif>
			<cfif len(arguments.themeId)>
				<cfinvokeargument name="themeId" value="#arguments.themeId#">
			</cfif>
		</cfinvoke>
		
		<!--- Loop through the array and get the theme if it exists --->
		<cfloop from="1" to="#arrayLen(pageContent)#" index="i">
			<!--- ACF and Lucee handle null values in hashmaps differently. --->
			<cfif application.serverProduct eq 'Lucee'>
				<cfif isDefined("pageContent[i]['ContentOutputThemeId']")>
					<cfif len(themeIdList)>
						<cfset themeIdList = themeIdList & ',' & pageContent[i]["ContentOutputThemeId"]>
					<cfelse>
						<cfset themeIdList = pageContent[i]["ContentOutputThemeId"]>
					</cfif>
				<cfelse>
					<!--- If there are no assigned themes, send a 0 to create an all themes label --->
					<cfset themeIdList = "0">
				</cfif>
			<cfelse>
				<cfif len(pageContent[i]["ContentOutputThemeId"])>
					<cfif len(themeIdList)>
						<cfset themeIdList = themeIdList & ',' & pageContent[i]["ContentOutputThemeId"]>
					<cfelse>
						<cfset themeIdList = pageContent[i]["ContentOutputThemeId"]>
					</cfif>
				<cfelse>
					<!--- If there are no assigned themes, send a 0 to create an all themes label --->
					<cfset themeIdList = "0">
				</cfif>
			</cfif>
		</cfloop>

		<cfreturn themeIdList>
	
	</cffunction>
				
	<cffunction name="getContentOutputThemes" access="public" returnType="array" output="false" 
			hint="Returns a list of page content theme Id's. This function is used to determine the value of the theme dropdown values when setting content in the admin page. Typically this is either 'all' and the assigned theme, or 'all' and the theme chosen in the theme settings grid.">
		<cfargument name="pageId" type="string" required="true">
		<cfargument name="contentTemplate" type="string" required="true">
		<cfargument name="themeId" type="string" required="false" default="">
		<cfargument name="includeAllThemes" type="string" required="false" default="false">
		<cfargument name="includeAllLabel" type="string" required="false" default="false">
			
		<cfset Data = []>

		<cfinvoke component="#application.blog#" method="getContentOutputThemeIdList" returnvariable="themeIdList">
			<cfinvokeargument name="pageId" value="#arguments.pageId#">
			<cfinvokeargument name="contentTemplate" value="#arguments.contentTemplate#">
			<cfif len(arguments.themeId)>
				<cfinvokeargument name="themeId" value="#arguments.themeId#">
			</cfif>
		</cfinvoke>
					
		<!--- Get both the themeName and themeId as an HQL query --->
		<cfif len(themeIdList)>
			<cfset Data = getThemeNameAndId(themeIdList=themeIdList, includeAllLabel=arguments.includeAllLabel)>
		<cfelse>
			<cfif arguments.includeAllLabel>
				<!--- Put in a ficticious themeId to get a blank query with all as the theme label --->
				<cfset Data = getThemeNameAndId(themeIdList="9999", includeAllLabel=arguments.includeAllLabel)>
			</cfif>
		</cfif>

		<cfreturn Data>
	
	</cffunction>
			
	<cffunction name="getContentOutputThemesAsJson" access="public" returnType="string" output="false" 
			hint="This is indentical to the getContentOutputThemes method, but returns the themes as a Json string. This is used to populate multiselect theme values.">
		<cfargument name="pageId" type="string" required="true">

		<cfargument name="contentTemplate" type="string" required="true">
		<cfargument name="themeId" type="string" required="false" default="">
		<cfargument name="includeAllThemes" type="string" required="false" default="false">
		<cfargument name="includeAllLabel" type="string" required="false" default="false">
			
		<cfset Data = []>
		<cfset themeNameAndIdStr = "">

		<cfinvoke component="#application.blog#" method="getContentOutputThemes" returnvariable="Data">
			<cfinvokeargument name="pageId" value="#arguments.pageId#">
			<cfinvokeargument name="contentTemplate" value="#arguments.contentTemplate#">
			<cfif len(arguments.themeId)>
				<cfinvokeargument name="themeId" value="#arguments.themeId#">
			</cfif>
			<cfif len(arguments.includeAllThemes)>
				<cfinvokeargument name="includeAllThemes" value="#arguments.includeAllThemes#">
			</cfif>
			<cfif len(arguments.includeAllLabel)>
				<cfinvokeargument name="includeAllLabel" value="#arguments.includeAllLabel#">
			</cfif>
		</cfinvoke>
				
		<!--- Loop through the array and get the theme if it exists. We are building a string like so:
		{"ThemeId": 1,"ThemeName": "Abstract Blue"},...
		--->
		<cfloop from="1" to="#arrayLen(Data)#" index="i">
			<!--- Note: the themeId may be blank --->
			<cfif len(Data[i]["ThemeName"])>
				<cfif len(themeNameAndIdStr)>
					<cfset themeNameAndIdStr = themeNameAndIdStr & ',{"ThemeId":' & Data[i]["ThemeId"] & ',"ThemeName":"' & Data[i]["ThemeId"] & '"}'>
				<cfelse>
					<cfset themeNameAndIdStr = '{"ThemeId":' & Data[i]["ThemeId"] & ',"ThemeName":"' & Data[i]["ThemeName"] & '"}'>
				</cfif>
			</cfif>
		</cfloop>

		<cfreturn themeNameAndIdStr>
	
	</cffunction>
					
	<cffunction name="getContentOutputData" access="public" returnType="string" output="false" 
			hint="This function is used by most of the content output templates and returns the content output for the device if available. This should not be cached as it needs to be used for each theme. The content template and isMobile arguments are required.">
		<cfargument name="contentTemplate" required="yes" default="">
		<cfargument name="isMobile" required="yes" default="">
		<cfargument name="themeId" required="no" default="">
		<cfargument name="themeRef" required="no" default="" hint="Another name for themeId: the content templates (pods, windows, header and footer) pass themeRef. 5.0 (2026-10-19): it was not declared, so the theme was ignored.">
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var contentOutputData = "">
		<cfset var getOutputContent = "">
			
		<!--- Note: the following function should not be cached as each theme may return a different content template and it would overwhelm the cache memory. Instead, I am caching the content output which is the same for most themes. --->
		<!--- Reset the contentOutputData var --->
		<cfset contentOutputData = "">
		<cfif not len(arguments.themeId)><cfset arguments.themeId = arguments.themeRef></cfif>
		<!--- This template drives the navigation menu and is a unordered HTML list. This template uses the getPageContent function to determine the content. It will display custom content that is in the database or use the default code below if no custom code exists  --->
		<cfinvoke component="#application.blog#" method="getContentOutputByContentTemplate" returnvariable="getOutputContent">
			<cfinvokeargument name="pageId" value="2"><!--- Note: pageId 1 is the landing blog page, 2 is a blog post --->
			<cfinvokeargument name="contentTemplate" value="#arguments.contentTemplate#">
			<cfif len(arguments.themeId)>
				<cfinvokeargument name="themeId" value="#arguments.themeId#">
			</cfif>
		</cfinvoke>
		<!--- Set a content output var --->
		<cfif arrayLen(getOutputContent)>
			<cfif arguments.isMobile>
				<cfif structKeyExists(getOutputContent[1], "ContentOutputMobile")>
					<cfset contentOutputData = getOutputContent[1]["ContentOutputMobile"]>
				</cfif>
			<cfelse>
				<cfif structKeyExists(getOutputContent[1], "ContentOutput")>
					<cfset contentOutputData = getOutputContent[1]["ContentOutput"]>
				</cfif>
			</cfif>
		</cfif>		
		<!--- Return the string. It may be empty --->
		<cftry>
			<cfreturn contentOutputData>
			<cfcatch type="any">
				<cfreturn ''>
			</cfcatch>
		</cftry>
				
	</cffunction>
			
	<cffunction name="getContentOutputByContentTemplate" access="public" returnType="array" output="false" 
			hint="Gets page output content by the contentTemple and theme Id. This is designed to be used in conjunction with the getPageContent function to obtain output content for mobile and desktop clients. The themeId is not required here.">
		<cfargument name="pageId" type="string" required="true" default="">
		<cfargument name="contentTemplateId" type="string" required="false" default="">
		<cfargument name="contentTemplate" type="string" required="false" default="">
		<cfargument name="device" type="string" required="false" default="">
		<cfargument name="themeId" type="string" required="false" default="">
		<cfargument name="themeRef" type="string" required="false" default="" hint="Another name for themeId (5.0, 2026-10-19).">
		<cfargument name="exactTheme" type="boolean" required="false" default="false" hint="True to find only the rows saved for exactly this theme (or, with no theme, only the rows for all themes) - for saving. False (reading) returns this theme's rows and the all-theme rows, this theme's first.">
		<cfargument name="active" type="string" required="false" default="">
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var Data = "">
			
		<!--- Initialize our data object.--->
		<cfif not len(arguments.themeId)><cfset arguments.themeId = arguments.themeRef></cfif>
		<cfset Data = [] />
			
		<!--- We need the contentTemplateId or the contentTemplate --->
		<cfif len(arguments.contentTemplateId) or len(arguments.contentTemplate)>
		
			<cfquery name="Data" dbtype="hql">
				SELECT new Map (
					Page.PageId as PageId,
					ContentTemplate.ContentTemplateId as ContentTemplateId,
					ContentTemplate.ContentTemplateName as ContentTemplateName,
					ContentTemplate.CustomOutput as CustomOutput,
					ContentOutput.ContentOutputId as ContentOutputId,
					<!--- Limit output by device. This is used to preview data in the admin site --->
					<cfif len(arguments.device)>
						<cfif arguments.device eq 'Mobile'>
							ContentOutput.ContentOutputMobile as ContentOutputMobile,
						<cfelse>
							ContentOutput.ContentOutput as ContentOutput,
						</cfif>
					<!--- Get both mobile and desktop output --->
					<cfelse>
						ContentOutput.ContentOutputMobile as ContentOutputMobile,
						ContentOutput.ContentOutput as ContentOutput,
					</cfif>
					ContentOutput.ThemeRef as ContentOutputThemeId,
					ContentTemplate.Active as Active
				)
				FROM Page as Page
				<!--- ContentTemplates is the psuedo object based key in Page.cfc that points to the ContentTemplate table. --->
				JOIN Page.ContentTemplates as ContentTemplate
				JOIN ContentTemplate.ContentOutput as ContentOutput
				WHERE 0=0
				AND Page.PageId = <cfqueryparam value="#arguments.pageId#">
			<cfif len(arguments.contentTemplateId)>
				AND ContentTemplate.ContentTemplateId = <cfqueryparam value="#arguments.contentTemplateId#">
			</cfif>
			<cfif len(arguments.contentTemplate)>
				AND ContentTemplate.ContentTemplateName = <cfqueryparam value="#arguments.contentTemplate#">
			</cfif>
			<!--- I am using a null to assign content to all themes --->
			<cfif arguments.exactTheme>
				<cfif len(arguments.themeId) and arguments.themeId neq 0>
					AND ContentOutput.ThemeRef = <cfqueryparam value="#arguments.themeId#">
				<cfelse>
					AND ContentOutput.ThemeRef IS NULL
				</cfif>
			<cfelseif len(arguments.themeId)>
				AND ( ContentOutput.ThemeRef = <cfqueryparam value="#arguments.themeId#"> OR ContentOutput.ThemeRef IS NULL )
			</cfif>
			<cfif len(arguments.active)>
				AND ContentOutput.Active = <cfqueryparam value="#arguments.active#">
			</cfif>
				<!--- The theme's own content before the content for all themes (descending puts null last on SQL Server, MySQL and
				PostgreSQL); then the oldest row first, as before. --->
				ORDER BY <cfif len(arguments.themeId) and not arguments.exactTheme>ContentOutput.ThemeRef DESC, </cfif>ContentOutput.ContentOutputId
			</cfquery>
			
		</cfif><!---<cfif len(arguments.contentTemplateId) or len(arguments.contentTemplate)>--->
			
		<cfreturn Data>
	
	</cffunction>
			
	<cffunction name="saveContentOutput" access="public" returnType="string" output="false" 
			hint="Saves content to the database.">
		<cfargument name="pageId" type="string" required="false" default="2">
		<!--- Either the Id or template is required, but not both --->
		<cfargument name="contentTemplateId" type="string" required="false" default="">
		<cfargument name="contentTemplate" type="string" required="false" default="">
		<cfargument name="themeId" type="string" required="false" default="">
		<cfargument name="contentOutputDesktop" type="string" required="false" default="">
		<cfargument name="contentOutputMobile" type="string" required="false" default="">
		<cfargument name="revertDesktop" type="string" required="false" default="false">
		<cfargument name="revertMobile" type="string" required="false" default="false">
		<cfargument name="active" type="string" required="false" default="true">
			
		<cfparam name="local.status" default="Not Processed">
			
		<!--- We are always going to update the template with the active argument. Users have the ability to disable the controls --->
		<cftransaction>
			
			<cfif len(arguments.contentTemplateId)>
				<!--- Load the entity by the id --->
				<cfset ContentTemplateDbObj = entityLoadByPk("ContentTemplate", arguments.contentTemplateId)>
			<cfelseif len(arguments.contentTemplate)>
				<!--- Load the content object by the content template name. 2026-10-13: the first (original) row by id, not
				entityLoad(..., unique), which throws when the name matches more than one row (a database restored from a backup can
				have a duplicate). The entity name in entityLoadByPk above was also missing its quotes. --->
				<cfset ContentTemplateDbObj = ormExecuteQuery("FROM ContentTemplate WHERE ContentTemplateName = :name ORDER BY ContentTemplateId", { name = arguments.contentTemplate }, true, { maxresults = 1 })>
			<cfelse>
				<!--- Either the contentTemplateId or contentTemplate is required here --->
				<cfreturn 0>
				<cfabort>
			</cfif>
				
			<!--- There can be one or more themes. Records with null indicate that the output belongs to all themes. If this is the case, we need to delete the other records that have a theme assigned to it. --->
			<cfif !len(themeId) or arguments.themeId eq 0>
				<cfquery name="deleteAssignedContentOutputThemes" dbtype="hql">
					DELETE FROM ContentOutput
					WHERE ContentTemplateRef = #ContentTemplateDbObj.getContentTemplateId()#
					AND ThemeRef IS NOT NULL
				</cfquery>
			</cfif>
					
			<!--- Allow the users to revert back to the default content by deleting the current records in the db --->
			<cfif arguments.revertDesktop or arguments.revertMobile>
				
				<cfquery name="revertContentOutputDesktop" dbtype="hql">
					UPDATE ContentOutput
					SET 
					<cfif arguments.revertDesktop>
						ContentOutput = '',
					<cfelseif arguments.revertMobile>
						ContentOutputMobile = '',
					</cfif>
					Active = 0
					WHERE ContentTemplateRef = #ContentTemplateDbObj.getContentTemplateId()#
					<cfif len(arguments.themeId) and arguments.themeId neq 0>
						AND ThemeRef = <cfqueryparam value="#arguments.themeId#">
					</cfif>
				</cfquery>
						
				<!--- Set a status flag for debugging --->
				<cfset status ="Reverted Content">
						
			<cfelse>

				<!--- Now, update the content template if the content was supplied or the revert argument is true. This logic requires the templateId or template name --->
				<cfif ( len(arguments.contentOutputDesktop) or len(arguments.contentOutputMobile) )>

					<!--- Now, get the current content to determine if we need to update or insert the record --->
					<cfinvoke method="getContentOutputByContentTemplate" returnvariable="Data">
						<cfinvokeargument name="pageId" value="2">
						<cfif len(arguments.contentTemplateId)>
							<cfinvokeargument name="contentTemplateId" value="#arguments.contentTemplateId#">
						<cfelseif len(arguments.contentTemplate)>
							<cfinvokeargument name="contentTemplate" value="#arguments.contentTemplate#">
						</cfif>
						<!--- A themeId of 0 may be sent when the user selected 'All'. If this is the case, don't pass the themeId. 5.0
						(2026-10-19): the theme went in as the words "arguments.themeId" under a name the lookup didn't take, so a save
						updated whichever row came first, whatever its theme; it now finds the row for exactly this theme (or for all
						themes) and adds one when there is none. --->
						<cfif len(arguments.themeId) and arguments.themeId neq 0>
							<cfinvokeargument name="themeId" value="#arguments.themeId#">
						</cfif>
						<cfinvokeargument name="exactTheme" value="true">
					</cfinvoke>

					<!--- Load the content template entity --->
					<cfif arrayLen(Data)>
						<cfset ContentOutputDbObj = entityLoadByPk("ContentOutput", Data[1]["ContentOutputId"])>
					<cfelse>
						<cfset ContentOutputDbObj = entityNew("ContentOutput")>
					</cfif>

					<!--- Set the data --->
					<cfset ContentOutputDbObj.setPageRef(arguments.pageId)>
					<cfset ContentOutputDbObj.setContentTemplateRef(ContentTemplateDbObj)>	
					<!--- Update the themeId if available --->
					<cfif len(arguments.themeId) and arguments.themeId neq 0>
						<cfset ContentOutputDbObj.setThemeRef(arguments.themeId)>
					</cfif>
					<cfif len(arguments.contentOutputDesktop)>
						<cfset ContentOutputDbObj.setContentOutput(arguments.contentOutputDesktop)>
					</cfif>
					<cfif len(arguments.contentOutputMobile)>
						<cfset ContentOutputDbObj.setContentOutputMobile(arguments.contentOutputMobile)>
					</cfif>
					<cfset ContentOutputDbObj.setActive(arguments.active)>
					<cfset ContentOutputDbObj.setDate(blogNow())>	
					<!--- Save it --->
					<cfset entitySave(ContentOutputDbObj)>
						
					<!--- Set a status flag for debugging --->
					<cfset status ="Saved Content">
						
				</cfif><!---<cfif len(arguments.contentOutputDesktop) or len(arguments.contentOutputMobile)>--->
			
			</cfif><!---<cfif arguments.revert>--->

		</cftransaction>
						
		<!--- Refresh the Galaxie Cache post objects --->
		<!--- 5.0 (2026-10-19): the type was misspelled 'contentTemplatte', which matches nothing, so a saved footer, menu or pod kept
		showing its cached copy. --->
		<cfset flushGalaxieCache(type='content', themeId='#arguments.themeId#', contentTemplate="#arguments.contentTemplate#")>
						
		<cfreturn status>

	</cffunction>
					
	<!---//*****************************************************************************************
		User Information
	//******************************************************************************************--->
			
	<cffunction name="getUsersId" access="public" returnType="numeric" output="false" hint="Gets the userId of the user when logged in. If the user is not logged in, will return a zero">
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var usersId = "">
		<!--- Determine if the user is logged in --->
		<cfif structKeyExists(session,"userId")>
			<cfset usersId = session.userId>
		<cfelse>
			<cfset usersId = 0>
		</cfif>
		<cfreturn usersId>
	</cffunction>
			
	<!---******************************************************************************************************** 
		Security Keys
	*********************************************************************************************************--->
					
	<cffunction name="generateSalt" returnType="string" output="false" access="public" hint="I generate salt for use in hashing user passwords">
		<!--- Both ACF and Lucee use AES to generate the secret key --->
		<cfreturn generateSecretKey(instance.saltalgorithm, instance.saltkeysize)>
	</cffunction>
		
	<cffunction name="encryptKey" returnType="string" output="false" access="public" 
			hint="Encrypts a security key, such as a user password">
		<cfargument name="key" type="string" required="true">	
		<cfargument name="salt" type="string" required="true" hint="Use a secret key to use to encrypt the security key with. This is also known as 'salt'.">
		
		<!--- Both ACF and Lucee use AES to generate the key --->  
		<cfset encryptedKey = encrypt(arguments.key, arguments.salt, "AES", "UU") />
		
		<cfreturn encryptedKey>
	</cffunction>
			
	<cffunction name="decryptKey" returnType="string" output="false" access="public" 
			hint="Decrypts a security key, such as a user password">
		<cfargument name="key" type="string" required="true">	
		<cfargument name="salt" type="string" required="true" hint="Use a secret key to use to encrypt the security key with. This is also known as 'salt'.">
		
		<!--- Both ACF and Lucee use AES to decrypt the key --->  
		<cfset decryptedKey = decrypt( arguments.key, arguments.salt, "AES", "UU" ) />
		
		<cfreturn decryptedKey>
	</cffunction>
			
	<!---//*****************************************************************************************
		Authentication 
	//******************************************************************************************--->

	<cffunction name="authenticate" access="public" returnType="boolean" output="false" hint="Authenticates a user.">
		<cfargument name="username" type="string" required="true">
		<cfargument name="password" type="string" required="true">
		<!--- The IP address is not required for every single login. We don't  want to log the IP every single time that we authenticate, for example, when we require extra authentication for the same session before a user password changed. --->
		<cfargument name="ipAddress" type="string" required="false" default="">
		<cfargument name="remoteAgent" type="string" required="false" default="">

		<cfset var authenticated = false>
			
		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				UserId as UserId,
				UserName as UserName,
				Password as Password,
				Salt as Salt
			)
			FROM Users
			WHERE 
				UserName = <cfqueryparam value="#arguments.username#" cfsqltype="cf_sql_varchar" maxlength="255">
				AND Active = <cfqueryparam cfsqltype="cf_sql_bit" value="1">
		</cfquery>
		
		<!--- If the user name was found, see if the user passed in the proper credentials. --->
		<cfif arrayLen(Data)>
			<cfset thisPassword = Data[1]["Password"]>
			<cfset thisSalt = Data[1]["Salt"]>
			<cfset thisUserId = Data[1]["UserId"]>
			
			<cfif (thisPassword is hash(thisSalt & arguments.password, instance.hashalgorithm))>
				
				<cfset authenticated = true>
					
				<cftransaction>
					<!--- Log the login --->
					<cfset UsersDbObj = entityLoadByPK("Users", thisUserId)>
					<cfset UsersDbObj.setLastLogin(blogNow())>
					<!--- Save the users object --->
					<cfset EntitySave(UsersDbObj)>
						
					<!--- Create a record in the admin log --->
					<cfinvoke component="#application.blog#" method="saveAdminLog" returnVariable="adminLog">
						<cfinvokeargument name="userId" value="#thisUserId#">
						<cfinvokeargument name="ipAddress" value="#arguments.ipAddress#">
						<cfinvokeargument name="HttpUserAgent" value="#arguments.remoteAgent#">
					</cfinvoke>
							
					<cfinvoke component="#application.blog#" method="associateAnonymousUserWithUserId" returnVariable="sucess">
						<cfinvokeargument name="userId" value="#thisUserId#">
						<cfinvokeargument name="ipAddress" value="#arguments.ipAddress#">
						<cfinvokeargument name="HttpUserAgent" value="#arguments.remoteAgent#">
					</cfinvoke>
				
				</cftransaction>
	
			</cfif><!---<cfif (thisPassword is hash(thisSalt & arguments.password, instance.hashalgorithm))>--->

			<!--- Removed: a dormant "remember me"-style bypass that authenticated solely from
				hash(salt & storedPasswordHash) in a client-supplied cookie.cftokens value, with
				no plaintext password check at all, and without recording a login (it never called
				saveAdminLog/associateAnonymousUserWithUserId). Nothing in the application currently
				sets this cookie, so it was dead code -- but a landmine if it were ever revived, since
				anyone able to read/guess that derived hash (e.g. via a separate disclosure bug) could
				log in as any user without knowing their password. --->
		</cfif><!---<cfif arrayLen(Data)>--->

		<cfreturn authenticated>

	</cffunction>
							
	<!---//*****************************************************************************************
		Logging Functions
	//******************************************************************************************--->
						
	<!--- ************************** Admin Logs ************************** 
	Note: there is no get function as we are always inserting a new record.
	--->
							
	<cffunction name="saveAdminLog" access="public" returnType="numeric" output="false" hint="Gets an anonymous web user and returns the new id.">
		<cfargument name="userId" type="string" required="false" default="">
		<cfargument name="ipAddress" type="string" required="false" default="">
		<cfargument name="httpUserAgent" type="string" required="false" default="">
			
		<!--- Save the admin log. This will always create a new record --->
		<!--- Load the blog entity. --->
		<cfset BlogDbObj = entityLoadByPk("Blog", 1)>
		<!--- Load the user entity when the userId is passed in --->
		<cfif len(arguments.userId)>
			<cfset UserDbObj = entityLoadByPk("Users", arguments.userId)>
		</cfif>
			
		<!--- Save the annonymous user. This will return an anonymous user object. The anonymous user table stores the userId, ipAddress and user agent --->
		<cfinvoke component="#application.blog#" method="saveAnonymousUser" returnVariable="AnonymousUserDbObj">
			<cfinvokeargument name="ipAddress" value="#application.blog.getIpAddress()#">
			<cfinvokeargument name="httpUserAgent" value="#CGI.Http_User_Agent#">
		</cfinvoke>
			
		<cftransaction>
			<!--- Create a new entity --->
			<cfset AdminLogDbObj = entityNew("AdminLog")>
			<!--- Save it --->
			<cfset AdminLogDbObj.setBlogRef(BlogDbObj)>
			<cfif len(arguments.userId)>
				<cfset AdminLogDbObj.setUserRef(UserDbObj)>
			</cfif>
			<cfif isDefined("AnonymousUserDbObj")>
				<cfset AdminLogDbObj.setAnonymousUserRef(AnonymousUserDbObj)>
			</cfif>
			<cfset AdminLogDbObj.setDate(blogNow())>
			<cfset EntitySave(AdminLogDbObj)>

			<!--- Get the new ID --->
			<cfset AdminLogId = AdminLogDbObj.getAdminLogId()>
		</cftransaction>
			
		<!--- Return the new id --->
		<cfreturn AdminLogId>
			
	</cffunction>
				
	<cffunction name="associateAnonymousUserWithUserId" access="public" returnType="numeric" output="false" hint="Function used to associate the visitor logs with a user Id">
		<cfargument name="userId" type="string" required="true" default="">
		<cfargument name="ipAddress" type="string" required="true" default="">
		<cfargument name="httpUserAgent" type="string" required="true" default="">
			
		<!--- Save the anonymousUser with the userId --->
		<!--- Save the annonymous user. This will return an anonymous user object. The anonymous user table stores the userId, ipAddress and user agent --->
		<cfinvoke component="#application.blog#" method="saveAnonymousUser" returnVariable="AnonymousUserDbObj">
			<cfinvokeargument name="userId" value="#arguments.userId#">
			<cfinvokeargument name="ipAddress" value="#application.blog.getIpAddress()#">
			<cfinvokeargument name="httpUserAgent" value="#CGI.Http_User_Agent#">
		</cfinvoke>

		<cfreturn 1>	
	</cffunction>
	
	<!--- ************************** Admin Log ************************** --->
			
	<cffunction name="getAdminLog" access="public" returnType="array" output="false" hint="Gets the visitor log by a variety of args. This returns a ColdFusion HQL object.">
		<cfargument name="userId" type="string" required="false" default="">
		<cfargument name="fullName" type="string" required="false" default="">
		<cfargument name="ipAddress" type="string" required="false" default="">
		<cfargument name="httpUserAgent" type="string" required="false" default="">
			
		<!--- This needs to be limited to the first 10000 rows --->			
		<cfquery name="Data" dbtype="hql" ormoptions="#{maxresults=10000}#">		
			SELECT new Map (
				AdminLog.AdminLogId as AdminLogId,
				IpAddress.IpAddressId as IpAddressId,
				IpAddress.IpAddress as IpAddress,
				HttpUserAgent.HttpUserAgentId as HttpUserAgentId,
				HttpUserAgent.HttpUserAgent as HttpUserAgent,
				AnonymousUser.AnonymousUserId as AnonymousUserId,
				AnonymousUser.HitCount as HitCount,
				AnonymousUser.ScreenHeight as ScreenHeight,
				AnonymousUser.ScreenWidth as ScreenWidth,
				Users.UserId as UserId,
				Users.FullName as FullName,
				AdminLog.Date as Date
			)
			FROM
			AdminLog as AdminLog
			LEFT OUTER JOIN AdminLog.AnonymousUserRef as AnonymousUser
			LEFT OUTER JOIN AdminLog.AnonymousUserRef.HttpUserAgentRef as HttpUserAgent
			LEFT OUTER JOIN AdminLog.AnonymousUserRef.IpAddressRef as IpAddress
			<!--- Bug fix: this used to join Users via AdminLog.AnonymousUserRef.UserRef, but saveAdminLog
				(above) never passes a userId into the saveAnonymousUser call it makes, so that
				AnonymousUser row's own UserRef is essentially never populated at login time -- even
				though AdminLog.UserRef itself IS set correctly by saveAdminLog. Join Users directly off
				AdminLog.UserRef instead, which is the field that's actually populated on a successful
				login, so the grid's "User" column is populated again. --->
			LEFT OUTER JOIN AdminLog.UserRef as Users
			WHERE 0=0
			<cfif len(arguments.userId)>
				AND Users.UserId = <cfqueryparam value="#arguments.userId#" cfsqltype="integer"> 
			</cfif>
			<cfif len(arguments.fullName)>
				AND Users.FullName = <cfqueryparam value="#arguments.fullName#" cfsqltype="varchar"> 
			</cfif>
			<cfif len(arguments.ipAddress)>
				AND IpAddress.IpAddress = <cfqueryparam value="#arguments.ipAddress#" cfsqltype="varchar">
			</cfif>
			<cfif len(arguments.httpUserAgent)>
				AND HttpUserAgent.HttpUserAgent LIKE <cfqueryparam value="%#arguments.httpUserAgent#%" cfsqltype="varchar">
			</cfif>
				ORDER BY AdminLog.Date DESC
		</cfquery>
			
		<cfreturn Data>
			
	</cffunction>
							
	<!--- ************************** Visitor Logs ************************** --->
			
	<cffunction name="getVisitorLog" access="public" returnType="array" output="false" hint="Gets the visitor log by a variety of args. This returns a ColdFusion HQL object.">
		<cfargument name="anonymousUserId" type="string" required="false" default="">
		<cfargument name="userId" type="string" required="false" default="">
		<cfargument name="fullName" type="string" required="false" default="">
		<cfargument name="hitCount" type="string" required="false" default="">
		<cfargument name="ipAddressId" type="string" required="false" default="">
		<cfargument name="ipAddress" type="string" required="false" default="">
		<cfargument name="httpUserAgent" type="string" required="false" default="">
		<cfargument name="isBot" type="string" required="false" default="">
		<cfargument name="visitingHome" type="string" required="false" default="">
		<cfargument name="postId" type="string" required="false" default="">
		<cfargument name="PostTitle" type="string" required="false" default="">
		<cfargument name="onlyShowCurrentVisitors" type="boolean" required="false" default="false">
		<!--- The admin home's Visitors card (2026-10-20): people only (not bots) in the last few days, as the card counts them. --->
		<cfargument name="peopleOnly" type="boolean" required="false" default="false">
		<cfargument name="sinceDays" type="numeric" required="false" default="0">
		<!--- The admin home's Reading now card (11-07): the last few minutes. --->
		<cfargument name="sinceMinutes" type="numeric" required="false" default="0">
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var Data = "">
		<cfset var fiveMinutesAgo = "">
			
		<cfif arguments.onlyShowCurrentVisitors>
			<cfset fiveMinutesAgo = dateAdd("n", -5, now())>
		</cfif>
			
		<!--- This needs to be limited to the first 10000 rows --->			
		<cfquery name="Data" dbtype="hql" ormoptions="#{maxresults=5000}#">		
			SELECT new Map (
				VisitorLog.VisitorLogId as VisitorLogId,
				IpAddress.IpAddressId as IpAddressId,
				IpAddress.IpAddress as IpAddress,
			 	HttpUserAgent.HttpUserAgentId as HttpUserAgentId,
			 	HttpUserAgent.HttpUserAgent as HttpUserAgent,
				AnonymousUser.IsBot as IsBot,
				HttpReferrer.HttpReferrer as HttpReferrer,
				AnonymousUser.AnonymousUserId as AnonymousUserId,
				AnonymousUser.HitCount as HitCount,
				AnonymousUser.ScreenHeight as ScreenHeight,
				AnonymousUser.ScreenWidth as ScreenWidth,
				Users.UserId as UserId,
				Users.FullName as FullName,
				Post.PostId as PostId,
				Post.Title as PostTitle,
				VisitorLog.VisitingHomePage as VisitingHomePage,
				VisitorLog.Date as Date
			)
			FROM 
				VisitorLog as VisitorLog
				LEFT OUTER JOIN VisitorLog.AnonymousUserRef as AnonymousUser
				LEFT OUTER JOIN VisitorLog.AnonymousUserRef.HttpUserAgentRef as HttpUserAgent
				LEFT OUTER JOIN VisitorLog.HttpReferrerRef as HttpReferrer
				LEFT OUTER JOIN VisitorLog.AnonymousUserRef.IpAddressRef as IpAddress
				LEFT OUTER JOIN VisitorLog.PostRef as Post
				<!--- Bug fix: this used to join Users via VisitorLog.AnonymousUserRef.UserRef, but that
					indirect path depends on the linked AnonymousUser row having its own UserRef set,
					which isn't reliable. saveVisitorLog (below) sets VisitorLog.UserRef directly
					whenever a userId is passed in, so join Users straight off that field instead
					(same fix as getAdminLog above). --->
				LEFT OUTER JOIN VisitorLog.UserRef as Users
				WHERE 0=0
			<cfif len(arguments.anonymousUserId)>
				AND AnonymousUser.AnonymousUserId = <cfqueryparam value="#arguments.anonymousUserId#" cfsqltype="integer">
			</cfif>
			<cfif len(arguments.userId)>
				AND Users.UserId = <cfqueryparam value="#arguments.userId#" cfsqltype="integer">
			</cfif>
			<cfif len(arguments.fullName)>
				AND Users.FullName = <cfqueryparam value="#arguments.fullName#" cfsqltype="varchar">
			</cfif>
			<cfif len(arguments.hitCount)>
				AND AnonymousUser.HitCount = <cfqueryparam value="#arguments.hitCount#" cfsqltype="integer"> 
			</cfif>
			<cfif len(arguments.ipAddressId)>
				AND IpAddress.IpAddressId = <cfqueryparam value="#arguments.ipAddressId#" cfsqltype="integer">
			</cfif>
			<cfif len(arguments.ipAddress)>
				AND IpAddress.IpAddress = <cfqueryparam value="#arguments.ipAddress#" cfsqltype="varchar">
			</cfif>
			<cfif len(arguments.httpUserAgent)>
				AND AnonymousUser.HttpUserAgentRef.HttpUserAgent LIKE <cfqueryparam value="%#arguments.httpUserAgent#%" cfsqltype="varchar">
			</cfif>
			<cfif len(arguments.isBot)>
				AND AnonymousUser.IsBot = <cfqueryparam value="#arguments.isBot#" cfsqltype="bit"> 
			</cfif>
			<cfif len(arguments.visitingHome)>
				AND VisitorLog.VisitingHomePage = <cfqueryparam value="#arguments.visitingHome#" cfsqltype="bit">
			</cfif>
			<cfif len(arguments.postId) and isNumeric(postId)>
				AND Post.PostId = <cfqueryparam value="#arguments.postId#" cfsqltype="integer">
			</cfif>
			<cfif len(arguments.postTitle)>
				AND Post.Title = <cfqueryparam value="#arguments.postTitle#" cfsqltype="varchar">
			</cfif>
			<cfif arguments.onlyShowCurrentVisitors>
				AND VisitorLog.Date >= <cfqueryparam value="#fiveMinutesAgo#" cfsqltype="timestamp">
			</cfif>
			<cfif arguments.peopleOnly>
				AND (AnonymousUser.IsBot = <cfqueryparam value="0" cfsqltype="bit"> OR AnonymousUser.IsBot IS NULL)
			</cfif>
			<cfif arguments.sinceDays gt 0>
				AND VisitorLog.Date >= <cfqueryparam value="#dateAdd('d', -int(arguments.sinceDays), blogNow())#" cfsqltype="timestamp">
			</cfif>
			<cfif arguments.sinceMinutes gt 0>
				AND VisitorLog.Date >= <cfqueryparam value="#dateAdd('n', -int(arguments.sinceMinutes), blogNow())#" cfsqltype="timestamp">
			</cfif>
				ORDER BY VisitorLog.Date DESC
		</cfquery>
			
		<cfreturn Data>
			
	</cffunction>
							
	<cffunction name="getVisitorLogPage" access="public" returnType="struct" output="false"
			hint="One page of the visitor log for the virtual grid (2026-10-23, owner: the Visitors grid was slow because it loaded up to 5000 rows at once). The grid asks for rows skip+1..skip+take, sorted and filtered on the server; returns { rows, total }. Filters and sorting only use the columns listed below, and every value is a bound parameter. Works on every database ORM supports (HQL paging).">
		<cfargument name="skip" type="numeric" required="false" default="0">
		<cfargument name="take" type="numeric" required="false" default="100">
		<cfargument name="sort" type="array" required="false" default="#[]#" hint="Kendo's sort: [{ field, dir }].">
		<cfargument name="filter" type="any" required="false" default="" hint="Kendo's filter: { logic, filters: [{ field, operator, value } or a nested filter] }.">
		<!--- The window's own limits (a visitor, an IP address, a post, or the admin home's people-this-week). --->
		<cfargument name="anonymousUserId" type="string" required="false" default="">
		<cfargument name="ipAddressId" type="string" required="false" default="">
		<cfargument name="postId" type="string" required="false" default="">
		<cfargument name="peopleOnly" type="boolean" required="false" default="false">
		<cfargument name="sinceDays" type="numeric" required="false" default="0">
		<cfargument name="sinceMinutes" type="numeric" required="false" default="0" hint="11-07: the admin home's Reading now card.">
		<!--- Visits from one site (2026-10-25, the Traffic Sources window): google.com matches https://google.com/... and https://www.google.com/... --->
		<cfargument name="referrerHost" type="string" required="false" default="">
		<!--- The most rows one call returns: 500 for the grid's pages, up to 10,000 for the Excel export (2026-10-31). --->
		<cfargument name="maxTake" type="numeric" required="false" default="500">
		<cfset var columns = {
			AnonymousUserId: { path: "AnonymousUser.AnonymousUserId", type: "int" },
			IpAddress: { path: "IpAddress.IpAddress", type: "string" },
			FullName: { path: "Users.FullName", type: "string" },
			PostTitle: { path: "Post.Title", type: "string" },
			VisitingHomePage: { path: "VisitorLog.VisitingHomePage", type: "boolean" },
			IsBot: { path: "AnonymousUser.IsBot", type: "boolean" },
			HitCount: { path: "AnonymousUser.HitCount", type: "int" },
			HttpUserAgent: { path: "HttpUserAgent.HttpUserAgent", type: "string" },
			HttpReferrer: { path: "HttpReferrer.HttpReferrer", type: "string" },
			Date: { path: "VisitorLog.Date", type: "date" }
		}>
		<cfset var params = {}>
		<cfset var where = ["0=0"]>
		<cfset var orderBy = []>
		<cfset var sortItem = "">
		<cfset var fromClause = " FROM VisitorLog as VisitorLog
			LEFT OUTER JOIN VisitorLog.AnonymousUserRef as AnonymousUser
			LEFT OUTER JOIN AnonymousUser.HttpUserAgentRef as HttpUserAgent
			LEFT OUTER JOIN VisitorLog.HttpReferrerRef as HttpReferrer
			LEFT OUTER JOIN AnonymousUser.IpAddressRef as IpAddress
			LEFT OUTER JOIN VisitorLog.PostRef as Post
			LEFT OUTER JOIN VisitorLog.UserRef as Users ">
		<cfset var whereSql = "">
		<cfset var filterSql = "">
		<cfset var rows = []>
		<cfset var total = 0>
		<cfif len(arguments.anonymousUserId) and isNumeric(arguments.anonymousUserId)>
			<cfset arrayAppend(where, "AnonymousUser.AnonymousUserId = :fixedAnonymousUserId")><cfset params.fixedAnonymousUserId = javacast("int", arguments.anonymousUserId)>
		</cfif>
		<cfif len(arguments.ipAddressId) and isNumeric(arguments.ipAddressId)>
			<cfset arrayAppend(where, "IpAddress.IpAddressId = :fixedIpAddressId")><cfset params.fixedIpAddressId = javacast("int", arguments.ipAddressId)>
		</cfif>
		<cfif len(arguments.postId) and isNumeric(arguments.postId)>
			<cfset arrayAppend(where, "Post.PostId = :fixedPostId")><cfset params.fixedPostId = javacast("int", arguments.postId)>
		</cfif>
		<cfif arguments.peopleOnly>
			<cfset arrayAppend(where, "(AnonymousUser.IsBot = :notBot OR AnonymousUser.IsBot IS NULL)")><cfset params.notBot = false>
		</cfif>
		<cfif reFind("^[a-z0-9][a-z0-9.-]*$", arguments.referrerHost)>
			<cfset arrayAppend(where, "(lower(HttpReferrer.HttpReferrer) LIKE :fromHostA OR lower(HttpReferrer.HttpReferrer) LIKE :fromHostB)")>
			<cfset params.fromHostA = "%://" & arguments.referrerHost & "%"><cfset params.fromHostB = "%://www." & arguments.referrerHost & "%">
		</cfif>
		<cfif arguments.sinceDays gt 0>
			<cfset arrayAppend(where, "VisitorLog.Date >= :sinceDate")><cfset params.sinceDate = dateAdd("d", -int(arguments.sinceDays), blogNow())>
		</cfif>
		<cfif arguments.sinceMinutes gt 0>
			<cfset arrayAppend(where, "VisitorLog.Date >= :sinceTime")><cfset params.sinceTime = dateAdd("n", -int(arguments.sinceMinutes), blogNow())>
		</cfif>
		<!--- The grid's own filters. --->
		<cfif isStruct(arguments.filter)>
			<cfset filterSql = visitorLogFilterSql(arguments.filter, columns, params)>
			<cfif len(filterSql)><cfset arrayAppend(where, filterSql)></cfif>
		</cfif>
		<cfset whereSql = " WHERE " & arrayToList(where, " AND ")>
		<!--- Sorting: only known columns, asc or desc; the newest visit first by default. --->
		<cfloop array="#arguments.sort#" index="sortItem">
			<cfif isStruct(sortItem) and structKeyExists(sortItem, "field") and structKeyExists(columns, sortItem.field)>
				<cfset arrayAppend(orderBy, columns[sortItem.field].path & ((sortItem.dir ?: "asc") eq "desc" ? " DESC" : " ASC"))>
			</cfif>
		</cfloop>
		<cfif not arrayLen(orderBy)><cfset arrayAppend(orderBy, "VisitorLog.Date DESC")></cfif>
		<cfset arrayAppend(orderBy, "VisitorLog.VisitorLogId DESC")>
		<cfset total = ormExecuteQuery("SELECT count(VisitorLog.VisitorLogId)" & fromClause & whereSql, params, true)>
		<cfset rows = ormExecuteQuery("SELECT new Map (
				VisitorLog.VisitorLogId as VisitorLogId, IpAddress.IpAddressId as IpAddressId, IpAddress.IpAddress as IpAddress,
				HttpUserAgent.HttpUserAgentId as HttpUserAgentId, HttpUserAgent.HttpUserAgent as HttpUserAgent, AnonymousUser.IsBot as IsBot,
				HttpReferrer.HttpReferrer as HttpReferrer, AnonymousUser.AnonymousUserId as AnonymousUserId, AnonymousUser.HitCount as HitCount,
				Users.UserId as UserId, Users.FullName as FullName, Post.PostId as PostId, Post.Title as PostTitle,
				VisitorLog.VisitingHomePage as VisitingHomePage, VisitorLog.Date as Date
			)" & fromClause & whereSql & " ORDER BY " & arrayToList(orderBy, ", "), params, false,
			{ offset = max(0, int(arguments.skip)), maxresults = min(max(1, int(arguments.take)), min(max(1, int(arguments.maxTake)), 10000)) })>
		<cfreturn { rows: rows, total: val(total) }>
	</cffunction>

	<cffunction name="visitorLogFilterSql" access="private" returnType="string" output="false"
			hint="Kendo's filter object as an HQL condition for getVisitorLogPage, with bound parameters added to params. Unknown columns and operators are left out.">
		<cfargument name="filter" type="struct" required="true">
		<cfargument name="columns" type="struct" required="true">
		<cfargument name="params" type="struct" required="true">
		<cfset var parts = []>
		<cfset var item = "">
		<cfset var column = "">
		<cfset var name = "">
		<cfset var value = "">
		<cfset var op = "">
		<cfset var logic = (arguments.filter.logic ?: "and") eq "or" ? " OR " : " AND ">
		<cfset var nested = "">
		<cfset var numberOps = { eq: "=", neq: "<>", gt: ">", gte: ">=", lt: "<", lte: "<=" }>
		<cfset var dayStart = "">
		<cfif not structKeyExists(arguments.filter, "filters") or not isArray(arguments.filter.filters)>
			<cfreturn "">
		</cfif>
		<cfloop array="#arguments.filter.filters#" index="item">
			<cfif not isStruct(item)><cfcontinue></cfif>
			<cfif structKeyExists(item, "filters")>
				<cfset nested = visitorLogFilterSql(item, arguments.columns, arguments.params)>
				<cfif len(nested)><cfset arrayAppend(parts, nested)></cfif>
				<cfcontinue>
			</cfif>
			<cfif not structKeyExists(item, "field") or not structKeyExists(arguments.columns, item.field)><cfcontinue></cfif>
			<cfset column = arguments.columns[item.field]>
			<cfset op = lCase(item.operator ?: "eq")>
			<cfset name = "f" & (structCount(arguments.params) + 1)>
			<!--- Not item.value ?: "" (2026-10-28): Adobe ColdFusion's ?: treats false as missing, so a Yes/No column's "No" became "" and
			the filter was dropped - "Bot? is No" showed every visit. --->
			<cfset value = structKeyExists(item, "value") and not isNull(item.value) ? item.value : "">
			<cfif op eq "isnull"><cfset arrayAppend(parts, column.path & " IS NULL")><cfcontinue></cfif>
			<cfif op eq "isnotnull"><cfset arrayAppend(parts, column.path & " IS NOT NULL")><cfcontinue></cfif>
			<cfswitch expression="#column.type#">
				<cfcase value="string">
					<cfset value = lCase(toString(value))>
					<cfswitch expression="#op#">
						<cfcase value="eq"><cfset arrayAppend(parts, "lower(" & column.path & ") = :" & name)><cfset arguments.params[name] = value></cfcase>
						<cfcase value="neq"><cfset arrayAppend(parts, "(lower(" & column.path & ") <> :" & name & " OR " & column.path & " IS NULL)")><cfset arguments.params[name] = value></cfcase>
						<cfcase value="contains"><cfset arrayAppend(parts, "lower(" & column.path & ") LIKE :" & name)><cfset arguments.params[name] = "%" & value & "%"></cfcase>
						<cfcase value="doesnotcontain"><cfset arrayAppend(parts, "(lower(" & column.path & ") NOT LIKE :" & name & " OR " & column.path & " IS NULL)")><cfset arguments.params[name] = "%" & value & "%"></cfcase>
						<cfcase value="startswith"><cfset arrayAppend(parts, "lower(" & column.path & ") LIKE :" & name)><cfset arguments.params[name] = value & "%"></cfcase>
						<cfcase value="endswith"><cfset arrayAppend(parts, "lower(" & column.path & ") LIKE :" & name)><cfset arguments.params[name] = "%" & value></cfcase>
						<cfcase value="isempty"><cfset arrayAppend(parts, "(" & column.path & " = '' OR " & column.path & " IS NULL)")></cfcase>
						<cfcase value="isnotempty"><cfset arrayAppend(parts, "(" & column.path & " <> '' AND " & column.path & " IS NOT NULL)")></cfcase>
					</cfswitch>
				</cfcase>
				<cfcase value="int">
					<cfif isNumeric(value) and structKeyExists(numberOps, op)>
						<cfset arrayAppend(parts, column.path & " " & numberOps[op] & " :" & name)><cfset arguments.params[name] = javacast("int", value)>
					</cfif>
				</cfcase>
				<cfcase value="boolean">
					<cfif isBoolean(value)>
						<cfif (op eq "eq" and value) or (op eq "neq" and not value)>
							<cfset arrayAppend(parts, column.path & " = :" & name)><cfset arguments.params[name] = true>
						<cfelse>
							<!--- "No" includes the rows where it was never set. --->
							<cfset arrayAppend(parts, "(" & column.path & " = :" & name & " OR " & column.path & " IS NULL)")><cfset arguments.params[name] = false>
						</cfif>
					</cfif>
				</cfcase>
				<cfcase value="date">
					<!--- The grid sends the visitor's own time, "yyyy-MM-dd HH:mm:ss" (visitorLog.cfm's parameterMap). "Is equal to" means that day. --->
					<cfif isDate(value)>
						<cfset value = parseDateTime(value)>
						<cfset dayStart = createDate(year(value), month(value), day(value))>
						<cfswitch expression="#op#">
							<cfcase value="eq"><cfset arrayAppend(parts, "(" & column.path & " >= :" & name & "a AND " & column.path & " < :" & name & "b)")><cfset arguments.params[name & "a"] = dayStart><cfset arguments.params[name & "b"] = dateAdd("d", 1, dayStart)></cfcase>
							<cfcase value="neq"><cfset arrayAppend(parts, "(" & column.path & " < :" & name & "a OR " & column.path & " >= :" & name & "b)")><cfset arguments.params[name & "a"] = dayStart><cfset arguments.params[name & "b"] = dateAdd("d", 1, dayStart)></cfcase>
							<cfcase value="gt"><cfset arrayAppend(parts, column.path & " > :" & name)><cfset arguments.params[name] = value></cfcase>
							<cfcase value="gte"><cfset arrayAppend(parts, column.path & " >= :" & name)><cfset arguments.params[name] = value></cfcase>
							<cfcase value="lt"><cfset arrayAppend(parts, column.path & " < :" & name)><cfset arguments.params[name] = value></cfcase>
							<cfcase value="lte"><cfset arrayAppend(parts, column.path & " <= :" & name)><cfset arguments.params[name] = value></cfcase>
						</cfswitch>
					</cfif>
				</cfcase>
			</cfswitch>
		</cfloop>
		<cfreturn arrayLen(parts) ? "(" & arrayToList(parts, logic) & ")" : "">
	</cffunction>

	<cffunction name="saveVisitorLog" access="public" returnType="numeric" output="false" hint="Gets an anonymous web user and returns the new id.">
		<cfargument name="anonymousUserId" type="string" required="true" default="">
		<cfargument name="userId" type="string" required="false" default="">
		<cfargument name="httReferrer" type="string" required="false" default="">
		<cfargument name="knownReferrerId" type="string" required="false" default="" hint="The referrer's id when the caller already saved it (visitorTracking.cfm, 2026-10-27), so it isn't looked up again.">
		<cfargument name="visitingHomePage" type="string" required="false" default="false">
		<cfargument name="postId" type="string" required="false" default="">
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var AnonymousUserDbObj = "">
		<cfset var BlogDbObj = "">
		<cfset var HttpReferrerDbObj = "">
		<cfset var PostDbObj = "">
		<cfset var UserDbObj = "">
		<cfset var VisitorLogDbObj = "">
		<cfset var httpReferrerId = "">
		<cfset var visitorLogId = "">
			
		<cfparam name="visitorLogId" default="0">
				
		<!--- Save the visitor log. This will always create a new record --->
		<!--- Load the blog entity. --->
		<cfset BlogDbObj = entityLoadByPk("Blog", 1)>
		<!--- Load the anonymous user entity --->
		<cfif len(arguments.anonymousUserId)>
			<cfset AnonymousUserDbObj = entityLoadByPk("AnonymousUser", arguments.anonymousUserId)>
		</cfif>
		<!--- Load the user entity when the userId is passed in --->
		<cfif len(arguments.userId)>
			<cfset UserDbObj = entityLoadByPk("Users", arguments.userId)>
		</cfif>
		<!--- Save the http referrer. This will pass back the id. --->
		<cfif isNumeric(arguments.knownReferrerId)>
			<cfset httpReferrerId = arguments.knownReferrerId>
		<cfelse>
			<cfinvoke component="#application.blog#" method="saveHttpReferrer" returnVariable="httpReferrerId">
				<cfinvokeargument name="HttpReferrer" value="#CGI.Http_Referer#"><!--- This is mispelled and adopted as a standard --->
			</cfinvoke>
		</cfif>
		<!--- Load the referrer entity if it was passed in. val(): an empty id is no referrer, never an error. --->
		<cfset httpReferrerId = val(httpReferrerId)>
		<cfif httpReferrerId>
			<cfset HttpReferrerDbObj = entityLoadByPk("HttpReferrer", httpReferrerId)>
		</cfif>
		<!--- Load the post --->
		<cfif len(postId)>
			<cfset PostDbObj = entityLoadByPk("Post", arguments.postId)>
		</cfif>
			
		<cftry>
			<cftransaction>
				<!--- Create a new entity --->
				<cfset VisitorLogDbObj = entityNew("VisitorLog")>
				<!--- Save it --->
				<cfset VisitorLogDbObj.setBlogRef(BlogDbObj)>
				<cfif len(arguments.userId)>
					<cfset VisitorLogDbObj.setUserRef(UserDbObj)>
				</cfif>
				<cfset VisitorLogDbObj.setAnonymousUserRef(AnonymousUserDbObj)>
				<cfif httpReferrerId>
					<cfset VisitorLogDbObj.setHttpReferrerRef(HttpReferrerDbObj)>
				</cfif>
				<cfset VisitorLogDbObj.setVisitingHomePage(arguments.visitingHomePage)>
				<cfif len(postId)>
					<cfset VisitorLogDbObj.setPostRef(PostDbObj)>
				</cfif>
				<cfset VisitorLogDbObj.setDate(blogNow())>
				<cfset EntitySave(VisitorLogDbObj)>

				<!--- Get the new ID --->
				<cfset visitorLogId = VisitorLogDbObj.getVisitorLogId()>
			</cftransaction>
			<cfcatch type="any">
				<!--- TODO Occasionally, I am having a 'A different object with the same identier value was already associated with the sesion [blog#1]' error here that I am escaping. --->
				<cfset visitorLogId = 0>
			</cfcatch>
		</cftry>
			
		<!--- Return the new id --->
		<cfreturn visitorLogId>
			
	</cffunction>
		
	<!--- ************************** Error Logs ************************** --->
					
	<cffunction name="getErrorLog" access="public" returnType="array" output="false" hint="Gets the error log by a variety of args. This returns a ColdFusion HQL object.">
		<cfargument name="errorLogId" type="string" required="false" default="">
		<cfargument name="errorUrl" type="string" required="false" default="">
		<cfargument name="errorType" type="string" required="false" default="">
		<cfargument name="errorEvent" type="string" required="false" default="">
		<cfargument name="errorMessage" type="string" required="false" default="">
		<cfargument name="errorDetail" type="string" required="false" default="">
		<cfargument name="errorLine" type="string" required="false" default="">
		<cfargument name="errorTemplate" type="string" required="false" default="">
		<cfargument name="diagnosticsSent" type="string" required="false" default="">
		<cfargument name="errorStacktrace" type="string" required="false" default="">
		<cfargument name="errorResolved" type="string" required="false" default="">
		<cfargument name="ipAddressId" type="string" required="false" default="">
		<cfargument name="ipAddress" type="string" required="false" default="">
		<cfargument name="isBot" type="string" required="false" default="">
		<cfargument name="httpUserAgent" type="string" required="false" default="">		
		<cfargument name="errorDate" type="string" required="false" default="">
		<cfargument name="errorDateLte" type="string" required="false" default="" hint="Allows you to get records less than a certain date/time">
		<cfargument name="errorDateGte" type="string" required="false" default="" hint="Allows you to get records greater than a certain date/time">
			
		<!--- This needs to be limited to the first 10000 rows --->			
		<cfquery name="Data" dbtype="hql" ormoptions="#{maxresults=10000}#">		
			SELECT  
				new Map (
					ErrorLog.ErrorLogId as ErrorLogId,
					AnonymousUser.AnonymousUserId as AnonymousUserId,
					Users.FullName as FullName,
					HttpUserAgent.HttpUserAgent as HttpUserAgent, 
					IpAddress.IpAddress as IpAddress, 
					AnonymousUser.HitCount as HitCount,
					AnonymousUser.IsBot as IsBot,
					ErrorLog.ErrorURL as ErrorURL,
					ErrorLog.ErrorEvent as ErrorEvent, 
					ErrorLog.ErrorType as ErrorType,
					ErrorLog.ErrorMessage as ErrorMessage,
					ErrorLog.ErrorDetail as ErrorDetail,
					ErrorLog.ErrorTemplate as ErrorTemplate,
					ErrorLog.ErrorLine as ErrorLine, 
					ErrorLog.Stacktrace as Stacktrace, 
					ErrorLog.DiagnosticsSent as DiagnosticsSent,
					ErrorLog.Resolved as Resolved,
					ErrorLog.NumErrors as NumErrors,
					ErrorLog.ResolutionNotes as ResolutionNotes,
					ErrorLog.Date as Date 
				)
				FROM
				AnonymousUser as AnonymousUser LEFT OUTER JOIN
				Users as Users ON AnonymousUser.UserRef = Users.UserId LEFT OUTER JOIN
				IpAddress as IpAddress ON AnonymousUser.IpAddressRef = IpAddress.IpAddressId LEFT OUTER JOIN
				HttpUserAgent as HttpUserAgent ON AnonymousUser.HttpUserAgentRef = HttpUserAgent.HttpUserAgentId RIGHT OUTER JOIN
				ErrorLog as ErrorLog ON AnonymousUser.AnonymousUserId = ErrorLog.AnonymousUserRef
				WHERE 0=0
			<!------>
			<cfif len(arguments.errorLogId)>
				AND ErrorLog.ErrorLogId = <cfqueryparam value="#arguments.errorLogId#" cfsqltype="integer"> 
			</cfif>
			<cfif len(arguments.errorUrl)>
				AND ErrorLog.ErrorURL = <cfqueryparam value="#arguments.errorUrl#" cfsqltype="varchar"> 
			</cfif>
			<cfif len(arguments.errorEvent)>
				AND ErrorLog.ErrorEvent = <cfqueryparam value="#arguments.errorEvent#" cfsqltype="varchar"> 
			</cfif>
			<cfif len(arguments.errorType)>
				AND ErrorLog.ErrorType = <cfqueryparam value="#arguments.errorType#" cfsqltype="varchar"> 
			</cfif>
			
			<cfif len(arguments.errorMessage)>
				AND ErrorLog.ErrorMessage LIKE <cfqueryparam value="%#arguments.errorMessage#%" cfsqltype="varchar"> 
			</cfif>
			<cfif len(arguments.errorDetail)>
				AND ErrorLog.ErrorDetail LIKE <cfqueryparam value="%#arguments.errorDetail#%" cfsqltype="varchar"> 
			</cfif>
			<cfif len(arguments.errorTemplate)>
				AND ErrorLog.ErrorTemplate LIKE <cfqueryparam value="%#arguments.errorTemplate#%" cfsqltype="varchar"> 
			</cfif>
			<cfif len(arguments.errorLine)>
				AND ErrorLog.ErrorLine = <cfqueryparam value="#arguments.errorLine#" cfsqltype="varchar"> 
			</cfif>
			<cfif len(arguments.diagnosticsSent)>
				AND ErrorLog.DiagnosticsSent = <cfqueryparam value="#arguments.diagnosticsSent#" cfsqltype="bit"> 
			</cfif>
			<cfif len(arguments.errorResolved)>
				AND ErrorLog.Resolved = <cfqueryparam value="#arguments.errorResolved#" cfsqltype="bit"> 
			</cfif>
			<cfif len(arguments.ipAddressId) and isNumeric(arguments.ipAddressId)>
				AND IpAddress.IpAddressId = <cfqueryparam value="#arguments.ipAddressId#" cfsqltype="integer"> 
			</cfif>
			<cfif len(arguments.ipAddress)>
				AND IpAddress.IpAddress = <cfqueryparam value="#arguments.ipAddress#" cfsqltype="varchar"> 
			</cfif>
			<cfif len(arguments.httpUserAgent)>
				AND HttpUserAgent.HttpUserAgent = <cfqueryparam value="#arguments.httpUserAgent#" cfsqltype="varchar"> 
			</cfif>
			<cfif len(arguments.isBot)>
				AND AnonymousUser.IsBot = <cfqueryparam value="#arguments.isBot#" cfsqltype="bit"> 
			</cfif>
			<cfif len(arguments.errorDateLte)>
				AND ErrorLog.Date <= <cfqueryparam value="#arguments.errorDateLte#" cfsqltype="timestamp"> 
			</cfif>
			<cfif len(arguments.errorDateGte)>
				AND ErrorLog.Date >= <cfqueryparam value="#arguments.errorDateGte#" cfsqltype="timestamp"> 
			</cfif>
				ORDER BY ErrorLog.Date DESC
		</cfquery>
			
		<cfreturn Data>
			
	</cffunction>
					
	<cffunction name="saveErrorLog" access="public" returnType="numeric" output="false" hint="Saves global site errors. Used in the onError method in the application component">
		<cfargument name="errorLogId" type="string" required="false" default="">
		<cfargument name="errorUrl" type="string" required="true" default="">
		<cfargument name="errorEvent" type="string" required="false" default="">
		<cfargument name="errorType" type="string" required="false" default="">
		<cfargument name="errorMessage" type="string" required="false" default="">
		<cfargument name="errorDetail" type="string" required="false" default="">
		<cfargument name="errorLine" type="string" required="false" default="">
		<cfargument name="errorTemplate" type="string" required="false" default="">
		<cfargument name="errorStacktrace" type="string" required="false" default="">
		<cfargument name="autoTimeoutApplied" type="boolean" required="false" default="false" hint="Passed in by Application.cfc's onError when this specific error is the one that just tripped recordDatabaseLockError()'s threshold for this visitor's IP - i.e. this error's IP has just been placed into a temporary timeout. Noted in the email body below so a human doesn't have to go digging to find out the bot was already dealt with automatically.">
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var AnonymousUserDbObj = "">
		<cfset var ErrorLogDbObj = "">
		<cfset var emailBody = "">
		<cfset var errorDate = "">
		<cfset var errorMessageRecipients = "">
		<cfset var errorSignature = "">
		<cfset var isNewError = "">
		<cfset var knownError = "">
		<cfset var matchingError = "">
		<cfset var matchingErrors = "">
		<cfset var matchingMessage = "">
		<cfset var normalizedMessage = "">
		<cfset var saveCountNow = "">
		<cfset var savedErrorLogId = "">
		<cfset var suppressedEmailCount = "">
		<cfset var updateErrorCount = "">

		<!--- Set the date --->
		<cfset errorDate = "#dateFormat(blogNow(), 'short')# #timeFormat(now(), 'short')#">

		<!--- The columns of the ErrorLog table have a limited length. A longer value (a long address from a bot, for example) makes the insert fail, and the error handler must never fail. --->
		<cfset arguments.errorUrl = left(arguments.errorUrl, 250)>
		<cfset arguments.errorEvent = left(arguments.errorEvent, 125)>
		<cfset arguments.errorType = left(arguments.errorType, 125)>
		<cfset arguments.errorMessage = left(arguments.errorMessage, 500)>
		<cfset arguments.errorDetail = left(arguments.errorDetail, 1500)>
		<cfset arguments.errorTemplate = left(arguments.errorTemplate, 500)>
		<cfset arguments.errorLine = left(arguments.errorLine, 7)>

		<!---********************************************************************************************************
			Is this error already known? An error is identified by what went wrong and where (its type, its message and the template and line),
			NOT by the address that was requested and not by the numbers and ids in the message, which are different every time. A known error only
			has its counter raised: no new record is written, no visitor record is saved and no email is sent. This keeps the table and the inbox
			small when a bot, or one broken page, causes the same error thousands of times.
		*********************************************************************************************************--->
		<cfset normalizedMessage = reReplace(arguments.errorMessage, "[0-9a-fA-F]{8}(-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}", "<id>", "all")>
		<cfset normalizedMessage = reReplace(normalizedMessage, "[0-9]+", "<n>", "all")>
		<cfset errorSignature = hash(lCase(arguments.errorType & "|" & normalizedMessage & "|" & arguments.errorTemplate & "|" & arguments.errorLine), "MD5")>
		<cfset isNewError = true>
		<cfset knownError = "">
		<cfset savedErrorLogId = "">
		<cfset saveCountNow = false>

		<cfif not len(arguments.errorLogId)>
			<!--- 1. Is it in the memory of the application? --->
			<cflock name="galaxieBlog.errorSignatures" type="exclusive" timeout="10">
				<cfif not structKeyExists(application, "errorSignatures") or structCount(application.errorSignatures) gt 1000>
					<cfset application.errorSignatures = structNew()>
				</cfif>
				<cfif structKeyExists(application.errorSignatures, errorSignature)>
					<cfset knownError = application.errorSignatures[errorSignature]>
					<cfset knownError.count = knownError.count + 1>
					<cfset isNewError = false>
					<!--- The counter is written to the table at most once a minute for each error. --->
					<cfif dateDiff("n", knownError.lastSaved, now()) gte 1>
						<cfset knownError.lastSaved = now()>
						<cfset saveCountNow = true>
					</cfif>
				</cfif>
			</cflock>

			<!--- 2. Not in memory (the application was restarted, for example). Is it in the table? Only errors that have not been marked as resolved count. --->
			<cfif isNewError>
				<cftry>
					<cfquery name="matchingErrors" dbtype="hql" ormoptions="#{maxresults=50}#">
						SELECT new Map (
							ErrorLog.ErrorLogId as ErrorLogId,
							ErrorLog.ErrorMessage as ErrorMessage,
							ErrorLog.NumErrors as NumErrors
						)
						FROM ErrorLog as ErrorLog
						WHERE ErrorLog.ErrorType = <cfqueryparam value="#arguments.errorType#" cfsqltype="varchar">
						AND ErrorLog.ErrorTemplate = <cfqueryparam value="#arguments.errorTemplate#" cfsqltype="varchar">
						AND ErrorLog.ErrorLine = <cfqueryparam value="#arguments.errorLine#" cfsqltype="varchar">
						AND (ErrorLog.Resolved = <cfqueryparam value="0" cfsqltype="bit"> OR ErrorLog.Resolved IS NULL)
						ORDER BY ErrorLog.Date DESC
					</cfquery>
					<cfloop array="#matchingErrors#" index="matchingError">
						<cfset matchingMessage = reReplace(matchingError["ErrorMessage"], "[0-9a-fA-F]{8}(-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}", "<id>", "all")>
						<cfset matchingMessage = reReplace(matchingMessage, "[0-9]+", "<n>", "all")>
						<cfif matchingMessage eq normalizedMessage>
							<cfset knownError = { errorLogId: matchingError["ErrorLogId"], count: matchingError["NumErrors"] + 1, lastSaved: now() }>
							<cflock name="galaxieBlog.errorSignatures" type="exclusive" timeout="10">
								<cfset application.errorSignatures[errorSignature] = knownError>
							</cflock>
							<cfset isNewError = false>
							<cfset saveCountNow = true>
							<cfbreak>
						</cfif>
					</cfloop>
					<cfcatch type="any"></cfcatch>
				</cftry>
			</cfif>

			<!--- Write the counter of a known error. This is one small update, it does not load the record. --->
			<cfif not isNewError and saveCountNow and isStruct(knownError) and len(knownError.errorLogId)>
				<cftry>
					<cfquery name="updateErrorCount" dbtype="hql">
						UPDATE ErrorLog
						SET NumErrors = <cfqueryparam value="#knownError.count#" cfsqltype="integer">,
						Date = <cfqueryparam value="#blogNow()#" cfsqltype="cf_sql_timestamp">
						WHERE ErrorLogId = <cfqueryparam value="#knownError.errorLogId#" cfsqltype="integer">
					</cfquery>
					<cfcatch type="any"></cfcatch>
				</cftry>
			</cfif>
		</cfif>

		<!--- With the nightly summary (2026-10-18), a burst of errors - the site may be down - still sends one email right away. --->
		<cftry>
			<cfif application.sendDiagnostics and errorEmailMode() eq "daily" and getErrorDigest().isBurst()>
				<cfset getErrorDigest().sendBurstAlert(arguments.errorMessage, arguments.errorUrl)>
			</cfif>
			<cfcatch type="any"></cfcatch>
		</cftry>

		<!--- Admin notifications (2026-11-16, owner): counted here, every time, so repeats are counted too; bot probes are left out. --->
		<cftry>
			<cfif not isBotErrorSafe(arguments.errorMessage, arguments.errorType)>
				<cfset noteErrorForAdmins(errorSignature, arguments.errorMessage)>
			</cfif>
			<cfcatch type="any"></cfcatch>
		</cftry>

		<!--- A known error is done here. The email is only for new errors. --->
		<cfif not isNewError>
			<cfreturn 1>
		</cfif>

		<!---********************************************************************************************************
			Save the new error to the db. This must never raise an error of its own.
		*********************************************************************************************************--->
		<cftry>
			<!--- Save the annonymous user. This will return an anonymous user object --->
			<cfinvoke component="#application.blog#" method="saveAnonymousUser" returnVariable="AnonymousUserDbObj">
				<cfinvokeargument name="ipAddress" value="#application.blog.getIpAddress()#">
				<cfinvokeargument name="httpUserAgent" value="#CGI.Http_User_Agent#">
			</cfinvoke>
			<cfcatch type="any"></cfcatch>
		</cftry>

		<cftry>
			<cftransaction>
				<!--- Load the error object when a record was passed in, otherwise this is a new record --->
				<cfif len(arguments.errorLogId)>
					<cfset ErrorLogDbObj = entityLoadByPK("ErrorLog", arguments.errorLogId)>
				<cfelse>
					<cfset ErrorLogDbObj = entityNew("ErrorLog")>
				</cfif>
				<cfif isObject(AnonymousUserDbObj)>
					<cfset ErrorLogDbObj.setAnonymousUserRef(AnonymousUserDbObj)>
				</cfif>
				<cfset ErrorLogDbObj.setErrorURL(arguments.errorUrl)>
				<cfset ErrorLogDbObj.setErrorEvent(arguments.errorEvent)>
				<cfset ErrorLogDbObj.setErrorType(arguments.errorType)>
				<cfset ErrorLogDbObj.setErrorMessage(arguments.errorMessage)>
				<cfset ErrorLogDbObj.setErrorDetail(arguments.errorDetail)>
				<cfset ErrorLogDbObj.setErrorLine(arguments.errorLine)>
				<cfset ErrorLogDbObj.setErrorTemplate(arguments.errorTemplate)>
				<cfset ErrorLogDbObj.setDiagnosticsSent(application.sendDiagnostics)>
				<cfset ErrorLogDbObj.setStacktrace(arguments.errorStacktrace)>
				<cfset ErrorLogDbObj.setDate(errorDate)>
				<cfset ErrorLogDbObj.setNumErrors(1)>
				<cfset EntitySave(ErrorLogDbObj)>
			</cftransaction>
			<cfset savedErrorLogId = ErrorLogDbObj.getErrorLogId()>
			<cfcatch type="any"></cfcatch>
		</cftry>

		<!--- Remember this error, also when it could not be saved, so that a database problem does not turn into a storm of retries and emails. --->
		<cfif not len(arguments.errorLogId)>
			<cflock name="galaxieBlog.errorSignatures" type="exclusive" timeout="10">
				<cfset application.errorSignatures[errorSignature] = { errorLogId: savedErrorLogId, count: 1, lastSaved: now() }>
			</cflock>
		</cfif>

		<!---******************************************************************************************************** 
			Send email to the blog owner and developer. 
			I will only send email if this is a new error. I don't want to spam everyone
			Do not send any form values via email as they may contain sensitive login information
		*********************************************************************************************************--->
		<!--- A new kind of error: the admin home's Up next notices it at its next check (AdminHome.cfc changed, 2026-10-28). --->
		<cfif isNewError>
			<cftry><cfset getAdminHome().changed()><cfcatch type="any"></cfcatch></cftry>
		</cfif>
		<!--- Only in 'Right away' mode (2026-10-18). With the nightly summary (the default), new errors are in tonight's email - see common/cfc/ErrorDigest.cfc. --->
		<cfif isNewError and application.sendDiagnostics and errorEmailMode() eq "immediate" and application.blog.shouldSendErrorEmail()>
		<!---<cfif !arrayLen(getErrorLog) and !arrayLen(previousRecordsWithinPreviousMinute) and application.sendDiagnostics>--->

			<!--- How many emails the rate limiter above has silently dropped since the last one we actually sent. Fetching (and resetting) this here, right before building the email, means it gets reported exactly once per email rather than lost or repeated. --->
			<cfset suppressedEmailCount = application.blog.getAndClearSuppressedErrorEmailCount()>

			<cfsavecontent variable="errorString">
				<cfoutput>
				An error occurred: #errorUrl#<br/>
				<hr>
				Blog Owners Email: #application.BlogDbObj.getBlogEmail()#<br/>
				Time: #errorDate#<br/>
				Error Event: #errorEvent#<br/>
				Type: #errorType#<br/>
				Message: #errorMessage#<br/>
				Detail: #errorDetail#<br/>
				Template: #errorTemplate#<br/>
				Line: #errorLine#<br/>
				<cfif arguments.autoTimeoutApplied>
				<hr>
				<strong>This visitor's IP (#application.blog.getIpAddress()#) has just been automatically placed into a #application.dbLockTimeoutDurationMinutes#-minute timeout</strong> after causing #application.dbLockTimeoutThreshold# or more database lock errors within #application.dbLockTimeoutWindowSeconds# seconds. No action is required - further requests from this IP will be blocked for the duration of the timeout, and it won't generate more emails or ErrorLog rows while timed out.
				</cfif>
				<cfif suppressedEmailCount gt 0>
				<hr>
				#suppressedEmailCount# additional error email(s) were suppressed by the rate limiter (max #application.errorEmailMaxPerWindow# per #application.errorEmailWindowSeconds# seconds) since the last one sent. Check the Error Log admin grid for the full list.
				</cfif>
				<cfif len(arguments.errorStacktrace)>
				<hr>
				Stacktrace:<br/>
				#errorStacktrace#
				</cfif>
				</cfoutput>
			</cfsavecontent>

			<!--- The recipients: the blog owner, and the developer address (blog.ini.cfm developerEmail) only when the owner has ticked
			"Send a copy to Galaxie Blog's developer" in Blog Options (2026-11-04, off unless ticked), and never for a request that looks
			like a bot probing for files that don't exist (ErrorDigest.cfc isBotError). Empty addresses are left out. --->
			<cfset errorMessageRecipients = "">
			<cfif len(trim(application.BlogDbObj.getBlogEmail()))>
				<cfset errorMessageRecipients = listAppend(errorMessageRecipients, trim(application.BlogDbObj.getBlogEmail()))>
			</cfif>
			<cfif developerCopyOn() and not isBotErrorSafe(arguments.errorMessage, arguments.errorType)
				and len(trim(application.developerEmailAddress)) and not listFindNoCase(errorMessageRecipients, trim(application.developerEmailAddress))>
				<cfset errorMessageRecipients = listAppend(errorMessageRecipients, trim(application.developerEmailAddress))>
			</cfif>

			<!--- An error in the error email must never become a new error --->
			<cftry>
			<!--- mail() stops the request when the blog email address has not been set up yet --->
			<cfif len(errorMessageRecipients) and len(trim(application.BlogDbObj.getBlogEmail()))>
			<!--- Render the email body --->
			<cfinvoke component="#RendererObj#" method="renderEmail" returnvariable="emailBody">
				<cfinvokeargument name="email" value="#errorMessageRecipients#">
				<cfinvokeargument name="emailTitle" value="Galaxie Blog Error - #errorMessage#">
				<cfinvokeargument name="emailTitleLink" value="#errorUrl#">
				<cfinvokeargument name="emailBody" value="#errorString#">
			</cfinvoke>

			<!--- Send it --->
			<cfset UtilsObj.mail(
				to=errorMessageRecipients,
				subject="New Galaxie Blog Error",
				body=emailBody)>
			</cfif>
				<cfcatch type="any"></cfcatch>
			</cftry>

		</cfif>
				
		<cfreturn 1>
			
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

	<!--- Error notifications for admins (2026-11-16, owner): errors come in floods (bots crawling every theme...), so they're counted in
	memory and told at most once every 5 minutes: how many, how many different ones, and the newest. The first one is told at once;
	ones that come during the 5 minutes are told when they're up (flushErrorNotice, from the Live Updates check), so none is left
	waiting for a next error. --->
	<cffunction name="noteErrorForAdmins" access="private" returnType="void" output="false">
		<cfargument name="signature" type="string" required="true">
		<cfargument name="message" type="string" required="true">
		<cflock name="galaxieBlog.errorNotice" type="exclusive" timeout="2" throwontimeout="false">
			<cfif not structKeyExists(application, "galaxieErrorNotice")>
				<cfset application.galaxieErrorNotice = { count: 0, kinds: {}, latest: "", lastTold: dateAdd("n", -10, now()) }>
			</cfif>
			<cfset application.galaxieErrorNotice.count = application.galaxieErrorNotice.count + 1>
			<cfset application.galaxieErrorNotice.kinds[arguments.signature] = true>
			<cfset application.galaxieErrorNotice.latest = left(reReplace(arguments.message, "\s+", " ", "all"), 200)>
		</cflock>
		<cfset flushErrorNotice()>
	</cffunction>

	<cffunction name="flushErrorNotice" access="public" returnType="void" output="false"
			hint="Tells admins about the errors counted since the last notice, when there are any and 5 minutes have passed (noteErrorForAdmins). Called on each error and by the Live Updates check (common/services/pulse.cfm). Cheap when there's nothing to tell.">
		<cfset var notice = {}>
		<cfif not structKeyExists(application, "galaxieErrorNotice") or application.galaxieErrorNotice.count eq 0
			or dateDiff("s", application.galaxieErrorNotice.lastTold, now()) lt 300>
			<cfreturn>
		</cfif>
		<cflock name="galaxieBlog.errorNotice" type="exclusive" timeout="2" throwontimeout="false">
			<cfif application.galaxieErrorNotice.count gt 0 and dateDiff("s", application.galaxieErrorNotice.lastTold, now()) ge 300>
				<cfset notice = { "kind": "errors", "count": application.galaxieErrorNotice.count,
					"kinds": structCount(application.galaxieErrorNotice.kinds), "latest": application.galaxieErrorNotice.latest }>
				<cfset application.galaxieErrorNotice = { count: 0, kinds: {}, latest: "", lastTold: now() }>
			</cfif>
		</cflock>
		<cfif not structIsEmpty(notice)>
			<cfset adminActivity(notice, true)>
		</cfif>
	</cffunction>

	<cffunction name="isBotErrorSafe" access="private" returnType="boolean" output="false" hint="ErrorDigest.cfc isBotError, and true (treat it as a bot: no copy to the developer) if the error summary kept in memory is an older copy without it.">
		<cfargument name="message" type="string" required="true">
		<cfargument name="type" type="string" required="false" default="">
		<cftry>
			<cfreturn getErrorDigest().isBotError(arguments.message, arguments.type)>
			<cfcatch type="any"><cfreturn true></cfcatch>
		</cftry>
	</cffunction>

	<cffunction name="getErrorDigest" access="public" returnType="any" output="false" hint="The nightly error summary (common/cfc/ErrorDigest.cfc, 2026-10-18), created on first use and kept in application.errorDigest.">
		<cfif not structKeyExists(application, "errorDigest")>
			<cflock name="galaxieErrorDigestCreate_#application.applicationName#" type="exclusive" timeout="10">
				<cfif not structKeyExists(application, "errorDigest")>
					<cfset application.errorDigest = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".common.cfc.ErrorDigest" : "common.cfc.ErrorDigest")>
				</cfif>
			</cflock>
		</cfif>
		<cfreturn application.errorDigest>
	</cffunction>

	<cffunction name="getSetup" access="public" returnType="any" output="false" hint="The Site Wizard's saves (common/cfc/Setup.cfc, 5.0), created on first use - kept here like getScenes, so a reinit picks up a changed Setup.cfc.">
		<cfif not structKeyExists(variables, "setupObj")>
			<cflock name="galaxieSetupCreate_#application.applicationName#" type="exclusive" timeout="10">
				<cfif not structKeyExists(variables, "setupObj")>
					<cfset variables.setupObj = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".common.cfc.Setup" : "common.cfc.Setup")>
				</cfif>
			</cflock>
		</cfif>
		<cfreturn variables.setupObj>
	</cffunction>

	<cffunction name="getAdminHome" access="public" returnType="any" output="false" hint="The admin home's Up next suggestions (common/cfc/AdminHome.cfc, 5.0), created on first use - kept here like getSetup.">
		<cfif not structKeyExists(variables, "adminHomeObj")>
			<cflock name="galaxieAdminHomeCreate_#application.applicationName#" type="exclusive" timeout="10">
				<cfif not structKeyExists(variables, "adminHomeObj")>
					<cfset variables.adminHomeObj = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".common.cfc.AdminHome" : "common.cfc.AdminHome")>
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

	<cffunction name="getPostRevisions" access="public" returnType="any" output="false" hint="Revision history for posts and pages (common/cfc/PostRevisions.cfc, 2026-11-18).">
		<cfif not structKeyExists(variables, "postRevisionsObj")>
			<cflock name="galaxiePostRevisionsCreate_#application.applicationName#" type="exclusive" timeout="10">
				<cfif not structKeyExists(variables, "postRevisionsObj")>
					<cfset variables.postRevisionsObj = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".common.cfc.PostRevisions" : "common.cfc.PostRevisions")>
				</cfif>
			</cflock>
		</cfif>
		<cfreturn variables.postRevisionsObj>
	</cffunction>

	<cffunction name="getPostAutosave" access="public" returnType="any" output="false" hint="Edit Post's autosave, a crash copy that is never a revision (common/cfc/PostAutosave.cfc, 2026-11-18).">
		<cfif not structKeyExists(variables, "postAutosaveObj")>
			<cflock name="galaxiePostAutosaveCreate_#application.applicationName#" type="exclusive" timeout="10">
				<cfif not structKeyExists(variables, "postAutosaveObj")>
					<cfset variables.postAutosaveObj = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".common.cfc.PostAutosave" : "common.cfc.PostAutosave")>
				</cfif>
			</cflock>
		</cfif>
		<cfreturn variables.postAutosaveObj>
	</cffunction>

	<cffunction name="getIndexNow" access="public" returnType="any" output="false" hint="Tells search engines about new and changed posts (common/cfc/IndexNow.cfc, 2026-11-11).">
		<cfif not structKeyExists(variables, "indexNowObj")>
			<cflock name="galaxieIndexNowCreate_#application.applicationName#" type="exclusive" timeout="10">
				<cfif not structKeyExists(variables, "indexNowObj")>
					<cfset variables.indexNowObj = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".common.cfc.IndexNow" : "common.cfc.IndexNow")>
				</cfif>
			</cflock>
		</cfif>
		<cfreturn variables.indexNowObj>
	</cffunction>

	<!--- IndexNow around a change to a post (2026-11-11): the state before, then the send after. Neither ever stops a save. --->
	<cffunction name="indexNowBefore" access="private" returnType="struct" output="false">
		<cfargument name="postId" type="any" required="true">
		<cftry>
			<cfif isNumeric(arguments.postId) and getIndexNow().isOn()><cfreturn getIndexNow().snapshot(arguments.postId)></cfif>
			<cfcatch type="any"></cfcatch>
		</cftry>
		<cfreturn { live: false, url: "" }>
	</cffunction>

	<cffunction name="indexNowAfter" access="private" returnType="void" output="false">
		<cfargument name="postId" type="any" required="true">
		<cfargument name="before" type="struct" required="false" default="#{ live: false, url: '' }#">
		<cfargument name="gone" type="boolean" required="false" default="false">
		<cftry>
			<cfif isNumeric(arguments.postId)><cfset getIndexNow().changed(arguments.postId, arguments.before, arguments.gone)></cfif>
			<cfcatch type="any"></cfcatch>
		</cftry>
	</cffunction>

	<cffunction name="getThemeEditor" access="public" returnType="any" output="false" hint="The Themes window's saves and the preview draft (common/cfc/ThemeEditor.cfc, 5.0), created on first use - kept here like getSetup, so a reinit picks up a changed ThemeEditor.cfc.">
		<cfif not structKeyExists(variables, "themeEditorObj")>
			<cflock name="galaxieThemeEditorCreate_#application.applicationName#" type="exclusive" timeout="10">
				<cfif not structKeyExists(variables, "themeEditorObj")>
					<cfset variables.themeEditorObj = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".common.cfc.ThemeEditor" : "common.cfc.ThemeEditor")>
				</cfif>
			</cflock>
		</cfif>
		<cfreturn variables.themeEditorObj>
	</cffunction>

	<cffunction name="clearMovingHeroOnPost" access="public" returnType="void" output="false"
			hint="Takes the post's own moving hero (its scene post-hero-{postId}) off a Post entity that is getting a picture, video, map, carousel, gradient or animation hero (last hero wins, owner 11-05) (11-05, owner: a post had both, and the moving hero hid the new picture). Changes the entity's header only, so it saves with the caller's own entitySave, inside the caller's transaction. A full-page scene is left alone.">
		<cfargument name="post" type="any" required="true" hint="A Post entity.">
		<cfset var header = arguments.post.getPostHeader() ?: "">
		<cfset var movingHeroDirective = "\s*<galaxieScene>\s*post-hero-" & arguments.post.getPostId() & "\s*</galaxieScene>">
		<cfif reFindNoCase(movingHeroDirective, header)>
			<cfset arguments.post.setPostHeader(trim(reReplaceNoCase(header, movingHeroDirective, "", "all")))>
		</cfif>
	</cffunction>

	<cffunction name="applyLastHeroWins" access="public" returnType="boolean" output="false"
			hint="Last hero wins (owner, 11-05 and 11-06; the hero pipeline's write side): call on a Post entity that is getting a new hero, before the caller's own entitySave (inside its transaction). Takes every other hero off the post: the picture or video, the map, the carousel, the gradient, the animation and the post's own moving hero. Kept: the cover, the video's own cover and captions (they go with the video), a full-page scene on top, and anything else typed into the post header. The hero text (heading, second line and their look) stays when the new hero shows it (a picture, gradient or animation) and is removed when it can't (a video, map, carousel or moving hero; the Moving hero window starts from it instead). newKind: picture, video, map, carousel, gradient, animation, movingHero, or media (a picture or video: read from the post's EnclosureMedia, which the caller has set). Returns true when anything came off.">
		<cfargument name="post" type="any" required="true" hint="A Post entity.">
		<cfargument name="newKind" type="string" required="true">
		<cfset var p = arguments.post>
		<cfset var kind = arguments.newKind>
		<cfset var media = "">
		<cfset var mediaTypeName = "">
		<cfset var changed = false>
		<cfset var header = "">
		<cfif kind eq "media">
			<cfset kind = "picture">
			<cfset media = p.getEnclosureMedia()>
			<cfif not isNull(media) and not isNull(media.getMediaTypeRef())>
				<cfset mediaTypeName = media.getMediaTypeRef().getMediaType() ?: "">
				<cfif left(mediaTypeName, 5) eq "Video"><cfset kind = "video"></cfif>
			</cfif>
		</cfif>
		<cfif not listFind("picture,video,map,carousel,gradient,animation,movingHero", kind)>
			<cfthrow type="GalaxieBlog.Hero" message="Unknown hero kind: #kind#">
		</cfif>
		<cfif not listFind("picture,video", kind) and not isNull(p.getEnclosureMedia())>
			<cfset p.setEnclosureMedia(javaCast("null",""))><cfset changed = true>
		</cfif>
		<cfif kind neq "map" and not isNull(p.getEnclosureMap())>
			<cfset p.setEnclosureMap(javaCast("null",""))><cfset changed = true>
		</cfif>
		<cfif kind neq "carousel" and not isNull(p.getEnclosureCarousel())>
			<cfset p.setEnclosureCarousel(javaCast("null",""))><cfset changed = true>
		</cfif>
		<cfif kind neq "gradient" and len(p.getHeroGradient() ?: "")>
			<cfset p.setHeroGradient("")><cfset changed = true>
		</cfif>
		<cfif kind neq "animation" and (len(p.getHeroAnimationEffect() ?: "") or len(p.getHeroAnimationOptions() ?: ""))>
			<cfset p.setHeroAnimationEffect("")><cfset p.setHeroAnimationOptions("")><cfset changed = true>
		</cfif>
		<cfif kind neq "movingHero">
			<cfset header = p.getPostHeader() ?: "">
			<cfset clearMovingHeroOnPost(p)>
			<cfif (p.getPostHeader() ?: "") neq header><cfset changed = true></cfif>
		</cfif>
		<cfif listFind("video,map,carousel,movingHero", kind)>
			<!--- Called one by one (not through invoke): ColdFusion and Lucee both make these ORM accessors, but invoke() on them isn't the same on both. --->
			<cfif len(p.getHeroOverlayText() ?: "") or len(p.getHeroOverlaySubText() ?: "") or len(p.getHeroOverlayTextColor() ?: "") or len(p.getHeroOverlayFont() ?: "")
				or len(p.getHeroOverlayFontSize() ?: "") or len(p.getHeroOverlayFontSizePhone() ?: "") or len(p.getHeroOverlayShadow() ?: "") or len(p.getHeroOverlayShadowColor() ?: "")
				or len(p.getHeroOverlayGlowColor() ?: "") or len(p.getHeroOverlayGlowOpacity() ?: "") or len(p.getHeroOverlayGlowSoftness() ?: "")>
				<cfset p.setHeroOverlayText("")><cfset p.setHeroOverlaySubText("")><cfset p.setHeroOverlayTextColor("")><cfset p.setHeroOverlayFont("")>
				<cfset p.setHeroOverlayFontSize("")><cfset p.setHeroOverlayFontSizePhone("")><cfset p.setHeroOverlayShadow("")><cfset p.setHeroOverlayShadowColor("")>
				<cfset p.setHeroOverlayGlowColor("")><cfset p.setHeroOverlayGlowOpacity("")><cfset p.setHeroOverlayGlowSoftness("")>
				<cfset changed = true>
			</cfif>
		</cfif>
		<cfreturn changed>
	</cffunction>

	<cffunction name="getScenes" access="public" returnType="any" output="false" hint="Galaxie 5 scenes in the database (common/cfc/Scenes.cfc, 2026-10-19), created on first use. Kept in this component rather than the application scope, so a reinit (which makes a new application.blog) picks up a changed Scenes.cfc.">
		<cfif not structKeyExists(variables, "scenesObj")>
			<cflock name="galaxieScenesCreate_#application.applicationName#" type="exclusive" timeout="10">
				<cfif not structKeyExists(variables, "scenesObj")>
					<cfset variables.scenesObj = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".common.cfc.Scenes" : "common.cfc.Scenes")>
				</cfif>
			</cflock>
		</cfif>
		<cfreturn variables.scenesObj>
	</cffunction>

	<cffunction name="getHeroes" access="public" returnType="any" output="false" hint="What a post's hero is and which picture its cards and sharing use (common/cfc/Hero.cfc, 2026-11-05): getHeroes().getHero(postRow). Created on first use, like getScenes.">
		<cfif not structKeyExists(variables, "heroObj")>
			<cflock name="galaxieHeroCreate_#application.applicationName#" type="exclusive" timeout="10">
				<cfif not structKeyExists(variables, "heroObj")>
					<cfset variables.heroObj = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".common.cfc.Hero" : "common.cfc.Hero")>
				</cfif>
			</cflock>
		</cfif>
		<cfreturn variables.heroObj>
	</cffunction>

	<cffunction name="getPrivacy" access="public" returnType="any" output="false" hint="The privacy page and the analytics consent banner (common/cfc/Privacy.cfc, 2026-10-31). Created on first use, like getAdminNotes.">
		<cfif not structKeyExists(variables, "privacyObj")>
			<cflock name="galaxiePrivacyCreate_#application.applicationName#" type="exclusive" timeout="10">
				<cfif not structKeyExists(variables, "privacyObj")>
					<cfset variables.privacyObj = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".common.cfc.Privacy" : "common.cfc.Privacy")>
				</cfif>
			</cflock>
		</cfif>
		<cfreturn variables.privacyObj>
	</cffunction>

	<cffunction name="getPulse" access="public" returnType="any" output="false" hint="Live updates (common/cfc/Pulse.cfc, 2026-11-07): the in-memory change log that common/services/pulse.cfm answers from. Kept in the application scope itself (application.galaxiePulse), not in this component like getEmailLog: application.blog is made again on every request (Application.cfc OnRequestStart), and the log has to last between requests.">
		<cfif not structKeyExists(application, "galaxiePulse")>
			<cflock name="galaxiePulseCreate_#application.applicationName#" type="exclusive" timeout="10">
				<cfif not structKeyExists(application, "galaxiePulse")>
					<cfset application.galaxiePulse = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".common.cfc.Pulse" : "common.cfc.Pulse")>
				</cfif>
			</cflock>
		</cfif>
		<cfreturn application.galaxiePulse>
	</cffunction>

	<cffunction name="adminActivity" access="public" returnType="void" output="false"
			hint="Tells signed-in admins about something a visitor just did (2026-11-16, owner: new comments and subscribers): a change on the admin:activity live-update channel, which their open pages show as a notification (includes/templates/tailEndScripts.cfm). Not for what an admin does themselves. Never stops the caller.">
		<cfargument name="data" type="struct" required="true">
		<cfargument name="evenForAdmins" type="boolean" required="false" default="false" hint="Also when an admin did it (a post's email: they want to know it went out).">
		<cftry>
			<cfif arguments.evenForAdmins or not application.Udf.isLoggedIn()>
				<cfset getPulse().touch("admin:activity", arguments.data)>
				<!--- The Notification Log (window 128, 2026-11-16, owner). --->
				<cfset getNotificationLog().addForAdmins(arguments.data)>
			</cfif>
			<cfcatch type="any"></cfcatch>
		</cftry>
	</cffunction>

	<cffunction name="getLiveUpdates" access="public" returnType="struct" output="false" hint="The Live Updates settings in Blog Options (2026-11-07): { on, seconds } - whether pages check for changes (new comments now, notifications later), and how often. On, every 30 seconds, unless changed. Read once and kept in application.galaxieLiveUpdates; Blog Options clears it when saved.">
		<cfset var settings = "">
		<cfif structKeyExists(application, "galaxieLiveUpdates")>
			<cfreturn application.galaxieLiveUpdates>
		</cfif>
		<cfset settings = { on: true, seconds: 30 }>
		<cftry>
			<cfset settings.on = application.events.getSetting(0, "liveUpdates", "1") neq "0">
			<cfset settings.seconds = val(application.events.getSetting(0, "liveUpdatesSeconds", "30"))>
			<cfcatch type="any"></cfcatch>
		</cftry>
		<cfset settings.seconds = max(10, min(600, settings.seconds gt 0 ? settings.seconds : 30))>
		<cfset application.galaxieLiveUpdates = settings>
		<cfreturn settings>
	</cffunction>

	<cffunction name="getEmailLog" access="public" returnType="any" output="false" hint="The email sent log (common/cfc/EmailLog.cfc, 2026-10-31): what the blog sent, written by utils.cfc mail(). Created on first use, like getAdminNotes.">
		<cfif not structKeyExists(variables, "emailLogObj")>
			<cflock name="galaxieEmailLogCreate_#application.applicationName#" type="exclusive" timeout="10">
				<cfif not structKeyExists(variables, "emailLogObj")>
					<cfset variables.emailLogObj = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".common.cfc.EmailLog" : "common.cfc.EmailLog")>
				</cfif>
			</cflock>
		</cfif>
		<cfreturn variables.emailLogObj>
	</cffunction>

	<cffunction name="getNotificationLog" access="public" returnType="any" output="false" hint="The notification log (common/cfc/NotificationLog.cfc, 2026-11-16): every notification sent, written by adminActivity and Members.cfc. Created on first use and kept for the life of the application.">
		<cfif not structKeyExists(variables, "notificationLogObj")>
			<cflock name="galaxieNotificationLogCreate_#application.applicationName#" type="exclusive" timeout="10">
				<cfif not structKeyExists(variables, "notificationLogObj")>
					<cfset variables.notificationLogObj = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".common.cfc.NotificationLog" : "common.cfc.NotificationLog")>
				</cfif>
			</cflock>
		</cfif>
		<cfreturn variables.notificationLogObj>
	</cffunction>

	<cffunction name="getAdminNotes" access="public" returnType="any" output="false" hint="Private admin notes on posts, products, orders and the like (common/cfc/AdminNotes.cfc, 2026-10-22), created on first use, like getScenes.">
		<cfif not structKeyExists(variables, "adminNotesObj")>
			<cflock name="galaxieAdminNotesCreate_#application.applicationName#" type="exclusive" timeout="10">
				<cfif not structKeyExists(variables, "adminNotesObj")>
					<cfset variables.adminNotesObj = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".common.cfc.AdminNotes" : "common.cfc.AdminNotes")>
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

	<!--- ************************** Search Query ************************** --->
					
	<cffunction name="getSearchQuery" access="public" returnType="array" output="false" hint="Gets the search queries by a variety of args. This returns a ColdFusion HQL object.">
		<cfargument name="anonymousUserId" type="string" required="false" default="">
		<cfargument name="searchQueryId" type="string" required="false" default="">
		<cfargument name="searchQuery" type="string" required="false" default="">
		<cfargument name="fullName" type="string" required="false" default="">
		<cfargument name="ipAddress" type="string" required="false" default="">
		<cfargument name="httpUserAgent" type="string" required="false" default="">			
		<cfargument name="date" type="string" required="false" default="">
			
		<!--- This needs to be limited to the first 10000 rows --->			
		<cfquery name="Data" dbtype="hql" ormoptions="#{maxresults=10000}#">		
			SELECT  
				new Map (
					AnonymousUser.AnonymousUserId as AnonymousUserId,
					SearchQuery.SearchQueryId as SearchQueryId,
					Users.FullName as FullName,
					SearchQuery.SearchQuery as SearchQuery,
					HttpUserAgent.HttpUserAgent as HttpUserAgent, 
					IpAddress.IpAddress as IpAddress, 					
					SearchQuery.Date as Date 
				)
			FROM
				AnonymousUser as AnonymousUser LEFT OUTER JOIN
				HttpUserAgent as HttpUserAgent ON AnonymousUser.HttpUserAgentRef = HttpUserAgent.HttpUserAgentId LEFT OUTER JOIN
				IpAddress as IpAddress ON AnonymousUser.IpAddressRef = IpAddress.IpAddressId LEFT OUTER JOIN
				Users as Users ON AnonymousUser.UserRef = Users.UserId RIGHT OUTER JOIN
				SearchQuery as SearchQuery ON AnonymousUser.AnonymousUserId = SearchQuery.AnonymousUserRef
				WHERE 0=0
			<!------>
			<cfif len(arguments.anonymousUserId)>
				AND AnonymousUser.AnonymousUserId = <cfqueryparam value="#arguments.searchQueryId#" cfsqltype="integer"> 
			</cfif>
			<cfif len(arguments.searchQueryId)>
				AND SearchQuery.SearchQueryId = <cfqueryparam value="#arguments.searchQueryId#" cfsqltype="integer"> 
			</cfif>
			<cfif len(arguments.searchQuery)>
				AND SearchQuery.SearchQuery = <cfqueryparam value="#arguments.searchQuery#" cfsqltype="varchar"> 
			</cfif>
			<cfif len(arguments.fullName)>
				AND Users.FullName = <cfqueryparam value="#arguments.fullName#" cfsqltype="varchar"> 
			</cfif>
			<cfif len(arguments.ipAddress)>
				AND IpAddress.IpAddress = <cfqueryparam value="#arguments.ipAddress#" cfsqltype="varchar"> 
			</cfif>
			<cfif len(arguments.httpUserAgent)>
				AND HttpUserAgent.HttpUserAgent = <cfqueryparam value="#arguments.httpUserAgent#" cfsqltype="varchar"> 
			</cfif>
				ORDER BY SearchQuery.Date DESC
		</cfquery>
			
		<cfreturn Data>
			
	</cffunction>
					
	<cffunction name="cleanUpLogs" access="public" returnType="numeric" output="false" hint="Deletes log records that fall outside of the log retention periods (Blog Options). 2026-10-23 rewrite: it deletes in small batches, each its own short statement, oldest-dependent first, and stops after a time budget, so it never holds the database for long (the old version deleted everything in one statement each, and on a large log every page of every blog on the server waited behind it). What is left over is deleted on the next run. Returns the number of rows deleted.">
		<cfargument name="secondsBudget" type="numeric" required="false" default="20" hint="Stop starting new batches after this many seconds.">
		<cfargument name="batchSize" type="numeric" required="false" default="500">
		<cfset var deadline = dateAdd("s", arguments.secondsBudget, now())>
		<cfset var deleted = 0>
		<!--- The first of the month, as before: the visitor log keeps whole months. --->
		<cfset var visitorLogRetentionDate = dateAdd("m", -application.monthsToRetainVisitorLog, now())>
		<cfset var adminLogRetentionDate = dateAdd("m", -application.monthsToRetainAdminLog, now())>
		<cfset visitorLogRetentionDate = createDateTime(year(visitorLogRetentionDate), month(visitorLogRetentionDate), 1, 0, 0, 0)>
		<cfset adminLogRetentionDate = createDateTime(year(adminLogRetentionDate), month(adminLogRetentionDate), 1, 0, 0, 0)>

		<!--- 1. Old visits. Nothing points at a visit, so these can go first; then the referrers, visitors, addresses and browsers
		they pointed at may be free. --->
		<cfset deleted += deleteLogBatches("VisitorLog", "VisitorLogId", "e.Date <= :before", { before = visitorLogRetentionDate }, arguments.batchSize, deadline)>
		<!--- 2. The admin and error logs. --->
		<cfset deleted += deleteLogBatches("AdminLog", "AdminLogId", "e.Date <= :before", { before = adminLogRetentionDate }, arguments.batchSize, deadline)>
		<cfset deleted += deleteLogBatches("ErrorLog", "ErrorLogId", "e.Date <= :before", { before = adminLogRetentionDate }, arguments.batchSize, deadline)>
		<!--- 3. Referring addresses no visit uses any more. --->
		<cfset deleted += deleteLogBatches("HttpReferrer", "HttpReferrerId",
			"e.Date < :before AND NOT EXISTS (SELECT 1 FROM VisitorLog v WHERE v.HttpReferrerRef = e)", { before = visitorLogRetentionDate }, arguments.batchSize, deadline)>
		<!--- 4. Old anonymous visitors that nothing refers to: no visit, admin log entry, reaction, error, subscriber, search or read
		marker uses them. (The old version kept the admin log and reaction ones in lists; these checks do the same without the lists.) --->
		<cfset deleted += deleteLogBatches("AnonymousUser", "AnonymousUserId",
			"e.Date <= :before
			 AND NOT EXISTS (SELECT 1 FROM VisitorLog v WHERE v.AnonymousUserRef = e)
			 AND NOT EXISTS (SELECT 1 FROM AdminLog a WHERE a.AnonymousUserRef = e)
			 AND NOT EXISTS (SELECT 1 FROM PostRating r WHERE r.AnonymousUserRef = e)
			 AND NOT EXISTS (SELECT 1 FROM ErrorLog x WHERE x.AnonymousUserRef = e)
			 AND NOT EXISTS (SELECT 1 FROM Subscriber s WHERE s.AnonymousUserRef = e)
			 AND NOT EXISTS (SELECT 1 FROM SearchQuery q WHERE q.AnonymousUserRef = e)
			 AND NOT EXISTS (SELECT 1 FROM PostRead pr WHERE pr.AnonymousUserRef = e)
			 AND NOT EXISTS (SELECT 1 FROM CommentRead cr WHERE cr.AnonymousUserRef = e)", { before = visitorLogRetentionDate }, arguments.batchSize, deadline)>
		<!--- 5. Addresses and browsers no remaining visitor uses. --->
		<cfset deleted += deleteLogBatches("IpAddress", "IpAddressId",
			"e.Date <= :before AND NOT EXISTS (SELECT 1 FROM AnonymousUser u WHERE u.IpAddressRef = e)", { before = visitorLogRetentionDate }, arguments.batchSize, deadline)>
		<cfset deleted += deleteLogBatches("HttpUserAgent", "HttpUserAgentId",
			"e.Date <= :before AND NOT EXISTS (SELECT 1 FROM AnonymousUser u WHERE u.HttpUserAgentRef = e)", { before = visitorLogRetentionDate }, arguments.batchSize, deadline)>
		<cfreturn deleted>
	</cffunction>

	<cffunction name="deleteLogBatches" access="private" returnType="numeric" output="false"
			hint="Deletes the rows of one log table that match a condition, a batch at a time (find up to batchSize ids, then delete just those), until none are left or the deadline passes. Each statement is short, so other requests are never kept waiting for long. A batch that fails (eg. a row something else still refers to) stops this table for this run and is logged; tidying the logs must never break anything.">
		<cfargument name="entityName" type="string" required="true">
		<cfargument name="idName" type="string" required="true">
		<cfargument name="whereHql" type="string" required="true" hint="Uses the alias e.">
		<cfargument name="params" type="struct" required="true">
		<cfargument name="batchSize" type="numeric" required="true">
		<cfargument name="deadline" type="date" required="true">
		<cfset var ids = []>
		<cfset var total = 0>
		<cftry>
			<cfloop condition="dateCompare(now(), arguments.deadline) lt 0">
				<cfset ids = ormExecuteQuery("SELECT e.#arguments.idName# FROM #arguments.entityName# e WHERE #arguments.whereHql#", arguments.params, false, { maxresults = arguments.batchSize })>
				<cfif not arrayLen(ids)><cfbreak></cfif>
				<cfset ormExecuteQuery("DELETE FROM #arguments.entityName# WHERE #arguments.idName# IN (:ids)", { ids = ids })>
				<cfset total += arrayLen(ids)>
				<cfif arrayLen(ids) lt arguments.batchSize><cfbreak></cfif>
			</cfloop>
			<cfcatch type="any">
				<cflog file="galaxieBlogErrors" type="warning" text="cleanUpLogs: #arguments.entityName# stopped after #total# rows: #cfcatch.message#">
			</cfcatch>
		</cftry>
		<cfreturn total>
	</cffunction>

	<!--- ************************** Anonymous Users ************************** 
	Note: this table can store a bunch of other data, such as the time-zone, language, etc, however, I am only trying to get the IP and user agent to see who views certain posts and made comments. You can easilly use google analytics or another software if you want better user tracking here.
	--->
	<cffunction name="getAnonymousUser" access="public" returnType="array" output="false" hint="Gets an anonymous web user and returns a HQL array.">
		<cfargument name="anonymousUserId" type="string" required="false" default="">
		<cfargument name="ipAddressId" type="string" required="false" default="">
		<cfargument name="ipAddress" type="string" required="false" default="">
		<cfargument name="httpUserAgentId" type="string" required="false" default="">
		<cfargument name="httpUserAgent" type="string" required="false" default="">
		<cfargument name="isBot" type="string" required="false" default="">

		<cfset var Data = "[]">

		<!--- Looking a visitor up by IP address and browser (2026-10-27): every page view of a visitor without the gauid cookie - almost
		every bot - does this. The query below starts FROM VisitorLog and joins six tables, so it read through the visit log each time
		and got slower as the log grew (galaxieblog.org: visitor tracking went from 0.4 to 2.2 seconds a page in one day). The visitor is
		an AnonymousUser row, so look there directly. Same columns back; the newest matching visitor. --->
		<cfif len(arguments.ipAddress) and len(arguments.httpUserAgent) and not len(arguments.anonymousUserId) and not len(arguments.ipAddressId) and not len(arguments.httpUserAgentId) and not len(arguments.isBot)>
			<cfquery name="Data" dbtype="hql" ormoptions="#{maxresults=1}#">
				SELECT new Map (
					AnonymousUser.AnonymousUserId as AnonymousUserId,
					Users.UserId as UserId,
					Users.FullName as FullName,
					IpAddress.IpAddressId as IpAddressId,
					IpAddress.IpAddress as IpAddress,
					IpAddress.Ban as IpBanned,
					HttpUserAgent.HttpUserAgentId as HttpUserAgentId,
					HttpUserAgent.HttpUserAgent as HttpUserAgent,
					HttpUserAgent.Ban as UserAgentBanned,
					AnonymousUser.IsBot as IsBot,
					AnonymousUser.HitCount as HitCount,
					AnonymousUser.ScreenHeight as ScreenHeight,
					AnonymousUser.ScreenWidth as ScreenWidth
				)
				FROM AnonymousUser as AnonymousUser
					JOIN AnonymousUser.IpAddressRef as IpAddress
					JOIN AnonymousUser.HttpUserAgentRef as HttpUserAgent
					LEFT OUTER JOIN AnonymousUser.UserRef as Users
				WHERE IpAddress.IpAddress = <cfqueryparam value="#arguments.ipAddress#" cfsqltype="varchar">
				AND HttpUserAgent.HttpUserAgent = <cfqueryparam value="#left(arguments.httpUserAgent, 500)#" cfsqltype="varchar">
				ORDER BY AnonymousUser.AnonymousUserId DESC
			</cfquery>
			<cfreturn Data>
		</cfif>

		<!--- Note: the following query does not work with cfqueryparam. I get an invalid integer message no matter what I do (and this is typical of some ORM queries). It is not a security issue here as I am checking to see if it is a siple numeric value --->			
		<cfquery name="Data" dbtype="hql" ormoptions="#{maxresults=1}#">
			SELECT new Map (
				AnonymousUser.AnonymousUserId as AnonymousUserId,
				Users.UserId as UserId,
				Users.FullName as FullName,
				IpAddress.IpAddressId as IpAddressId,
				IpAddress.IpAddress as IpAddress,
				IpAddress.Ban as IpBanned,
				HttpUserAgent.HttpUserAgentId as HttpUserAgentId,
				HttpUserAgent.HttpUserAgent as HttpUserAgent,
				HttpUserAgent.Ban as UserAgentBanned,
				AnonymousUser.IsBot as IsBot,
				Users.UserId as UserId,
				Users.FullName as FullName,
				AnonymousUser.HitCount as HitCount,
				AnonymousUser.ScreenHeight as ScreenHeight,
				AnonymousUser.ScreenWidth as ScreenWidth
			)
			FROM 
				VisitorLog as VisitorLog
				LEFT OUTER JOIN VisitorLog.AnonymousUserRef as AnonymousUser
				LEFT OUTER JOIN VisitorLog.AnonymousUserRef.HttpUserAgentRef as HttpUserAgent
				LEFT OUTER JOIN VisitorLog.HttpReferrerRef as HttpReferrer
				LEFT OUTER JOIN VisitorLog.AnonymousUserRef.IpAddressRef as IpAddress
				LEFT OUTER JOIN VisitorLog.PostRef as Post
				<!--- Bug fix: join Users straight off VisitorLog.UserRef instead of the indirect
					VisitorLog.AnonymousUserRef.UserRef path (see getAdminLog above for the full
					explanation). --->
				LEFT OUTER JOIN VisitorLog.UserRef as Users
			WHERE
				0=0
			<cfif len(arguments.anonymousUserId) and isNumeric(arguments.anonymousUserId)>
				AND AnonymousUser.AnonymousUserId = #arguments.anonymousUserId#
			</cfif>
			<cfif len(arguments.ipAddressId) and isNumeric(arguments.ipAddressId)>
				AND IpAddress.IpAddressId = #arguments.ipAddressId#
			</cfif>
			<cfif len(arguments.ipAddress)>
				AND IpAddress.IpAddress = <cfqueryparam value="#arguments.ipAddress#" cfsqltype="varchar">
			</cfif>
			<cfif len(arguments.httpUserAgentId) and isNumeric(arguments.httpUserAgentId)>
				AND HttpUserAgent.HttpUserAgentId = #arguments.httpUserAgentId#
			</cfif>
			<cfif len(arguments.httpUserAgent)>
				AND HttpUserAgent.HttpUserAgent = <cfqueryparam value="#arguments.HttpUserAgent#" cfsqltype="varchar">
			</cfif>
			<cfif len(arguments.isBot)>
				AND AnonymousUser.IsBot = <cfqueryparam value="#arguments.isBot#" cfsqltype="bit">
			</cfif>
		</cfquery>
			
		<cfreturn Data>
			
	</cffunction>
				
	<cffunction name="getVisitedPosts" access="public" returnType="array" output="false" hint="Gets an anonymous web user and returns a HQL array.">
		<cfargument name="userId" type="string" required="false" default="">
		<cfargument name="anonymousUserId" type="string" required="false" default="">
		<cfargument name="ipAddressId" type="string" required="false" default="">
		<cfargument name="ipAddress" type="string" required="false" default="">
		<cfargument name="httpUserAgentId" type="string" required="false" default="">
		<cfargument name="httpUserAgent" type="string" required="false" default="">
		
		<cfset var Data = "[]">
					
		<!--- This is nearly identical to the getVisitorLog query, however, it limits records to users visiting the home or a blog post.  --->			
		<cfquery name="Data" dbtype="hql" ormoptions="#{maxresults=10000}#">		
			SELECT DISTINCT new Map (
				Post.PostId as PostId,
				Post.Title as Title,
				VisitorLog.VisitingHomePage as VisitingHomePage,
				VisitorLog.Date as Date
			)
			FROM 
				VisitorLog as VisitorLog
				LEFT OUTER JOIN VisitorLog.AnonymousUserRef as AnonymousUser
				LEFT OUTER JOIN VisitorLog.AnonymousUserRef.HttpUserAgentRef as HttpUserAgent
				LEFT OUTER JOIN VisitorLog.HttpReferrerRef as HttpReferrer
				LEFT OUTER JOIN VisitorLog.AnonymousUserRef.IpAddressRef as IpAddress
				LEFT OUTER JOIN VisitorLog.PostRef as Post
				<!--- Bug fix: join Users straight off VisitorLog.UserRef instead of the indirect
					VisitorLog.AnonymousUserRef.UserRef path (see getAdminLog above for the full
					explanation). --->
				LEFT OUTER JOIN VisitorLog.UserRef as Users
				WHERE 0=0
			<cfif len(arguments.anonymousUserId) and isNumeric(arguments.anonymousUserId)>
				AND AnonymousUser.AnonymousUserId = #arguments.anonymousUserId#
			</cfif>
			<cfif len(arguments.ipAddressId) and isNumeric(arguments.ipAddressId)>
				AND VisitorLog.AnonymousUserRef = #arguments.ipAddressId#
			</cfif>
			<cfif len(arguments.httpUserAgentId) and isNumeric(arguments.httpUserAgentId)>
				AND VisitorLog.AnonymousUserRef.HttpUserAgentRef = #arguments.httpUserAgentId#
			</cfif>
			<cfif len(arguments.ipAddress)>
				AND AnonymousUser.IpAddressRef.IpAddress = <cfqueryparam value="#arguments.ipAddress#" cfsqltype="varchar">
			</cfif>
			<cfif len(arguments.httpUserAgent)>
				AND AnonymousUser.HttpUserAgentRef.HttpUserAgent LIKE <cfqueryparam value="%#arguments.httpUserAgent#%" cfsqltype="varchar">
			</cfif>
				AND (VisitorLog.PostRef is not null or VisitorLog.VisitingHomePage IS NOT NULL)
				ORDER BY VisitorLog.Date DESC
		</cfquery>
			
		<cfreturn Data>
			
	</cffunction>
				
	<!--- Save the anonymous user --->
	<cffunction name="saveAnonymousUser" access="public" returnType="any" output="false" hint="Saves an anonymous web user and returns the anonymous user entity back to the client.">
		<cfargument name="anonymousUserId" type="string" required="false" default="">
		<cfargument name="userId" type="string" required="false" default="">
		<cfargument name="ipAddress" type="string" required="false" default="">
		<cfargument name="httpUserAgent" type="string" required="false" default="">
		<cfargument name="httpReferrer" type="string" required="false" default="">
		<cfargument name="ScreenWidth" type="string" required="false" default="9999">
		<cfargument name="ScreenHeight" type="string" required="false" default="9999">
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var AnonymousUserDbObj = "">
		<cfset var BlogDbObj = "">
		<cfset var HttpReferrerDbObj = "">
		<cfset var HttpUserAgentDbObj = "">
		<cfset var IpAddressDbObj = "">
		<cfset var UserDbObj = "">
		<cfset var anonymousUser = "">
		<!--- The columns are 500 long (the ip address is checked in getIpAddress). A longer value, from a scanner for example, made saving the visitor fail. --->
		<cfset arguments.httpUserAgent = left(arguments.httpUserAgent, 500)>
		<cfset arguments.httpReferrer = left(arguments.httpReferrer, 500)>

		<cfset var hitCount = "">
		<cfset var httpReferrerId = "">
		<cfset var httpUserAgentId = "">
		<cfset var ipAddressId = "">
			
		<cfparam name="httpUserAgentId" default="0">
			
		<!--- Get the user. This will return a query object. --->
		<cfinvoke component="#application.blog#" method="getAnonymousUser" returnVariable="anonymousUser">
			<cfif len(arguments.anonymousUserId)>
				<cfinvokeargument name="anonymousUserId" value="#arguments.anonymousUserId#">
			</cfif>
			<cfif len(arguments.ipAddress)>
				<cfinvokeargument name="ipAddress" value="#arguments.ipAddress#">
			</cfif>
			<cfif len(arguments.httpUserAgent)>
				<cfinvokeargument name="httpUserAgent" value="#arguments.httpUserAgent#">
			</cfif>
		</cfinvoke>
				
		<!--- Load the userDbObj if there is a userId --->
		<cfif len(arguments.userId)>
			<cfset UserDbObj = entityLoadByPk("Users", arguments.userId)>
		</cfif>
					
		<cfif not arrayLen(anonymousUser)>
			
			<!--- Get or save the IP Address Id --->
			<cfinvoke component="#application.blog#" method="saveIpAddress" returnVariable="ipAddressId">
				<cfinvokeargument name="ipAddress" value="#arguments.ipAddress#">
			</cfinvoke>
			<!--- saveIpAddress returns the text IP Error when it could not save the address. There is no visitor to save then, and loading it as an id raised an error on every page. --->
			<cfif not isNumeric(ipAddressId)>
				<cfreturn "">
			</cfif>
			<!--- Load the Ip Address entity --->
			<cfset IpAddressDbObj = entityLoadByPK("IpAddress", ipAddressId)>
				
			<!--- Get or save the http remote agent --->
			<cfinvoke component="#application.blog#" method="saveHttpUserAgent" returnVariable="httpUserAgentId">
				<cfinvokeargument name="httpUserAgent" value="#arguments.httpUserAgent#">
			</cfinvoke>
			<!--- Load the http referrer entity --->
			<cfset HttpUserAgentDbObj = entityLoadByPK("HttpUserAgent", httpUserAgentId)>
				
			<!--- Get or save the http referrer --->
			<cfinvoke component="#application.blog#" method="saveHttpReferrer" returnVariable="httpReferrerId">
				<cfinvokeargument name="httpReferrer" value="#arguments.httpReferrer#">
			</cfinvoke>
			<!--- Load the http referrer entity --->
			<!--- A visitor without a referrer (a direct visit) has no referrer id --->
			<cfif isNumeric(httpReferrerId) and httpReferrerId gt 0>
				<cfset HttpReferrerDbObj = entityLoadByPK("HttpReferrer", httpReferrerId)>
			</cfif>
				
			<!--- Load the blog entity. --->
			<cfset BlogDbObj = entityLoadByPk("Blog", 1)>
			
			<!--- Note: this occassionally fails with a 'Error: A different object with the same identifier value was already associated with the session : [AnonymousUser#xxx]' message so it is important to keep this in a try block --->
			<cftry>
				<cftransaction>
					<!--- Create a new entity --->
					<cfset AnonymousUserDbObj = entityNew("AnonymousUser")>
					<!--- Save it --->
					<cfset AnonymousUserDbObj.setBlogRef(BlogDbObj)>
					<!--- Save the userId if it exists --->
					<cfif len(arguments.userId) and isDefined("UserDbObj")>
						<cfset AnonymousUserDbObj.setUserRef(UserDbObj)>
					</cfif>
					<cfset AnonymousUserDbObj.setIpAddressRef(IpAddressDbObj)>
					<cfset AnonymousUserDbObj.setHttpUserAgentRef(HttpUserAgentDbObj)>
					<cfset AnonymousUserDbObj.setIsBot(this.isBot())>
					<cfset AnonymousUserDbObj.setScreenWidth(arguments.screenWidth)>
					<cfset AnonymousUserDbObj.setScreenHeight(arguments.screenHeight)>
					<cfset AnonymousUserDbObj.setHitCount(1)>
					<cfset AnonymousUserDbObj.setDate(blogNow())>
					<cfset EntitySave(AnonymousUserDbObj)>

					<!--- Get the new Ip Address ID --->
					<cfset anonymousUserId = AnonymousUserDbObj.getAnonymousUserId()>
				</cftransaction>
			<cfcatch type="any">
				<!--- Do nothing --->	
			</cfcatch>
			</cftry>
		<cfelse>
			<!--- Set the hit count --->
			<cftry>
				<cfset hitCount = round(anonymousUser[1]["HitCount"] + 1)>
				<cfcatch type="any">
					<cfset hitCount = 1>
				</cfcatch>
			</cftry>
			<!--- Set the Id --->
			<cfset anonymousUserId = anonymousUser[1]["AnonymousUserId"]>
			<!--- Note: this occassionally fails with a 'Error: A different object with the same identifier value was already associated with the session : [AnonymousUser#xxx]' message so it is important to keep this in a try block --->
			<cftry>
				<cftransaction>
					<!--- Load the entity --->
					<cfset AnonymousUserDbObj = entityLoadByPk("AnonymousUser", anonymousUserId)>
					<!--- Save data --->
					<!--- Save the userId if it exists --->
					<cfif len(arguments.userId) and isDefined("UserDbObj")>
						<cfset AnonymousUserDbObj.setUserRef(UserDbObj)>
					</cfif>
					<cfset AnonymousUserDbObj.setScreenWidth(arguments.screenWidth)>
					<cfset AnonymousUserDbObj.setScreenHeight(arguments.screenHeight)>
					<cfset AnonymousUserDbObj.setHitCount(hitCount)>
					<cfset AnonymousUserDbObj.setDate(blogNow())>
					<cfset EntitySave(AnonymousUserDbObj)>
				</cftransaction>
			<cfcatch type="any">
				<!--- Do nothing --->	
			</cfcatch>
			</cftry>
		</cfif>
			
		<!--- Return the entire ORM object --->
		<cfreturn AnonymousUserDbObj>
			
	</cffunction>
				
	<!--- ************************** Ip Address for logging (visits, comments, and admin logins) ************************** --->
	<cffunction name="getIpAddressId" access="public" returnType="string" output="false" hint="Gets an IP address.">
		<cfargument name="ipAddress" type="string" required="true">
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var getIpAddressId = "">
		<cfset var ipAddressId = "">
			
		<!--- Get the IP. ---> 	
		<cfquery name="getIpAddressId" dbtype="hql" ormoptions="#{maxresults=1}#">		
			SELECT new Map (
				IpAddressId as IpAddressId)
			<!--- Prefix the IP address table name as it will conflict with the identical column name. --->
			FROM IpAddress as tblIpAddress 
			WHERE IpAddress = <cfqueryparam value="#arguments.ipAddress#" cfsqltype="varchar">
		</cfquery>
		<!--- Return the first item in the query array --->
		<cfif arrayLen(getIpAddressId)>
			<cfset ipAddressId = getIpAddressId[1]["IpAddressId"]>
		<cfelse>
			<cfset ipAddressId = 0>
		</cfif>
		<cfreturn ipAddressId>
	</cffunction>
			
	<cffunction name="saveIpAddress" access="public" returnType="string" output="false" hint="Saves a unique IP to the db.">
		<cfargument name="ipAddress" type="string" required="true" default="">
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var BlogDbObj = "">
		<cfset var IpAddressDbObj = "">
		<cfset var ipAddressId = "">
		<!--- Get the IP. ---> 
		<cfset ipAddressId = this.getIpAddressId(arguments.ipAddress)>
		<cftry>
			<cfif ipAddressId eq 0>
				<!--- Load the blog entity. This is not functional at the moment to have several blogs on a site, but the logic is in the database. --->
				<cfset BlogDbObj = entityLoadByPk("Blog", 1)>

				<!--- Create a new entity --->
				<cfset IpAddressDbObj = entityNew("IpAddress")>
				<!--- Save it --->
				<cfset IpAddressDbObj.setBlogRef(BlogDbObj)>
				<cfset IpAddressDbObj.setIpAddress(arguments.ipAddress)>
				<cfset IpAddressDbObj.setDate(blogNow())>
				<cfset EntitySave(IpAddressDbObj)>
				<!--- Get the new Ip Address ID --->
				<cfset ipAddressId = IpAddressDbObj.getIpAddressId()>
			</cfif>
			<!--- Return the ipAddressId --->
			<cfreturn ipAddressId>
		<cfcatch type="any">
			<cfreturn "IP Error">
		</cfcatch>
		</cftry>
	</cffunction>
			
	<!--- ************************** Http User Agent strings for logging (visits, comments, and admin logins) ************************** --->
	<cffunction name="getHttpUserAgentId" access="public" returnType="string" output="false" hint="Gets a HTTP Remote Agent Id.">
		<cfargument name="httpUserAgent" type="string" required="true">
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var getHttpUserAgent = "">
		<cfset var httpUserAgentId = "">
			
		<!--- Get the remote agent from the db. ---> 
		<cfquery name="getHttpUserAgent" dbtype="hql" ormoptions="#{maxresults=1}#">		
			SELECT new Map (
				HttpUserAgentId as HttpUserAgentId)
			<!--- Prefix the HttpUserAgent table name as it will conflict with the identical column name. --->
			FROM HttpUserAgent as tblHttpUserAgent 
			WHERE HttpUserAgent = <cfqueryparam value="#arguments.httpUserAgent#" cfsqltype="varchar">
		</cfquery>
		<!--- Return the first item in the query array --->
		<cfif arrayLen(getHttpUserAgent)>
			<cfset httpUserAgentId = getHttpUserAgent[1]["HttpUserAgentId"]>
		<cfelse>
			<cfset httpUserAgentId = 0>
		</cfif>
		<cfreturn httpUserAgentId>
	</cffunction>
			
	<cffunction name="saveHttpUserAgent" access="public" returnType="string" output="false" hint="Saves a remote agent and passes back the HttpUserAgentId.">
		<cfargument name="httpUserAgent" type="string" required="true">
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var BlogDbObj = "">
		<cfset var HttpUserAgentObj = "">
		<cfset var httpUserAgentId = "">
			
		<!--- Preset the httpUserAgentId --->
		<cfparam name="httpUserAgentId" default="">
		
		<!--- Try to get the user agent. ---> 
		<cfset httpUserAgentId = this.getHttpUserAgentId(arguments.httpUserAgent)>
		<cfif httpUserAgentId eq 0>
			<!--- Load the blog entity. This is not functional at the moment to have several blogs on a site, but the logic is in the database. --->
			<cfset BlogDbObj = entityLoadByPk("Blog", 1)>
				
			<!--- Create a new entity --->
			<cfset HttpUserAgentObj = entityNew("HttpUserAgent")>
			<!--- Save it --->
			<cfset HttpUserAgentObj.setBlogRef(BlogDbObj)>
			<cfset HttpUserAgentObj.setHttpUserAgent(arguments.httpUserAgent)>
			<cfset HttpUserAgentObj.setDate(blogNow())>
			<cfset EntitySave(HttpUserAgentObj)>
			<!--- Get the new ID --->
			<cfset httpUserAgentId = HttpUserAgentObj.getHttpUserAgentId()>
		</cfif>
		<!--- Return the userAgentId --->
		<cfreturn httpUserAgentId>
	</cffunction>

	<!--- ************************** Ban Visitors admin interface (createAdminInterfaceWindow(66)) **************************
		Anonymous visitors can be banned by IP address or by HTTP User-Agent string. The ban flag lives directly on the
		IpAddress and HttpUserAgent tables (rather than on the AnonymousUser table) so that a ban takes effect for every
		past and future AnonymousUser record that shares that IP or User-Agent, including combinations that have not been
		seen yet. isVisitorBanned() is called from visitorTracking.cfm on every blog page view to enforce the ban.
	*************************************************************************************************************--->

	<cffunction name="getDistinctIpAddresses" access="public" returnType="array" output="false" hint="Returns every unique IP address logged for this blog along with its current ban status. Used to populate the Kendo MultiSelect on the Ban Visitors admin interface.">
		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				IpAddressId as IpAddressId,
				IpAddress as IpAddress,
				Ban as Ban,
				Note as Note
			)
			FROM IpAddress
			WHERE BlogRef = #application.BlogDbObj.getBlogId()#
			ORDER BY IpAddress ASC
		</cfquery>
		<cfreturn Data>
	</cffunction>

	<cffunction name="getDistinctHttpUserAgents" access="public" returnType="array" output="false" hint="Returns every unique HTTP User-Agent string logged for this blog along with its current ban status. Used to populate the Kendo MultiSelect on the Ban Visitors admin interface.">
		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				HttpUserAgentId as HttpUserAgentId,
				HttpUserAgent as HttpUserAgent,
				Ban as Ban,
				Note as Note
			)
			FROM HttpUserAgent
			WHERE BlogRef = #application.BlogDbObj.getBlogId()#
			ORDER BY HttpUserAgent ASC
		</cfquery>
		<cfreturn Data>
	</cffunction>

	<cffunction name="setIpAddressBan" access="public" returnType="boolean" output="false" hint="Bans or unbans one or more IP addresses. Called from the Ban Visitors admin interface (createAdminInterfaceWindow(66)) via ProxyController.saveAnonymousUserBan.">
		<cfargument name="ipAddresses" type="array" required="true" hint="Array of IP address strings to ban/unban.">
		<cfargument name="banned" type="boolean" required="false" default="true">
		<cfargument name="note" type="string" required="false" default="">

		<cfset var success = false>
		<cfset var thisIp = "">

		<cfif arrayLen(arguments.ipAddresses)>
			<cftry>
				<cftransaction>
					<cfloop array="#arguments.ipAddresses#" index="thisIp">
						<cfif len(trim(thisIp))>
							<cfquery name="updateIpAddressBan" dbtype="hql">
								UPDATE IpAddress
								SET		Ban = <cfqueryparam value="#arguments.banned#" cfsqltype="cf_sql_bit">,
										Note = <cfqueryparam value="#arguments.note#" cfsqltype="cf_sql_varchar" maxlength="255">,
										<!--- Stamp the BanDate when banning, and clear it again when unbanning, so the Banned Users grid (createAdminInterfaceWindow(67)) shows an accurate date. --->
										<cfif arguments.banned>
											BanDate = <cfqueryparam value="#blogNow()#" cfsqltype="cf_sql_timestamp">
										<cfelse>
											BanDate = NULL
										</cfif>
								WHERE	BlogRef = #application.BlogDbObj.getBlogId()#
								AND		IpAddress = <cfqueryparam value="#thisIp#" cfsqltype="cf_sql_varchar" maxlength="25">
							</cfquery>
						</cfif>
					</cfloop>
				</cftransaction>
				<cfset success = true>
			<cfcatch type="any">
				<cfset success = false>
			</cfcatch>
			</cftry>
			<!--- isVisitorBanned reads the banned lists from memory: reload them. --->
			<cfset structDelete(application, "galaxieBannedLists")>
		<cfelse>
			<!--- Nothing to do, but not an error. --->
			<cfset success = true>
		</cfif>
		<cfreturn success>
	</cffunction>

	<cffunction name="setHttpUserAgentBan"access="public" returnType="boolean" output="false" hint="Bans or unbans one or more HTTP User-Agent strings. Called from the Ban Visitors admin interface (createAdminInterfaceWindow(66)) via ProxyController.saveAnonymousUserBan.">
		<cfargument name="httpUserAgents" type="array" required="true" hint="Array of User-Agent strings to ban/unban.">
		<cfargument name="banned" type="boolean" required="false" default="true">
		<cfargument name="note" type="string" required="false" default="">
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var updateHttpUserAgentBan = "">

		<cfset var success = false>
		<cfset var thisUserAgent = "">

		<cfif arrayLen(arguments.httpUserAgents)>
			<cftry>
				<cftransaction>
					<cfloop array="#arguments.httpUserAgents#" index="thisUserAgent">
						<cfif len(trim(thisUserAgent))>
							<cfquery name="updateHttpUserAgentBan" dbtype="hql">
								UPDATE HttpUserAgent
								SET		Ban = <cfqueryparam value="#arguments.banned#" cfsqltype="cf_sql_bit">,
										Note = <cfqueryparam value="#arguments.note#" cfsqltype="cf_sql_varchar" maxlength="255">,
										<!--- Stamp the BanDate when banning, and clear it again when unbanning, so the Banned Users grid (createAdminInterfaceWindow(67)) shows an accurate date. --->
										<cfif arguments.banned>
											BanDate = <cfqueryparam value="#blogNow()#" cfsqltype="cf_sql_timestamp">
										<cfelse>
											BanDate = NULL
										</cfif>
								WHERE	BlogRef = #application.BlogDbObj.getBlogId()#
								AND		HttpUserAgent = <cfqueryparam value="#thisUserAgent#" cfsqltype="cf_sql_varchar" maxlength="500">
							</cfquery>
						</cfif>
					</cfloop>
				</cftransaction>
				<cfset success = true>
			<cfcatch type="any">
				<cfset success = false>
			</cfcatch>
			</cftry>
			<!--- isVisitorBanned reads the banned lists from memory: reload them. --->
			<cfset structDelete(application, "galaxieBannedLists")>
		<cfelse>
			<!--- Nothing to do, but not an error. --->
			<cfset success = true>
		</cfif>
		<cfreturn success>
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

	<cffunction name="isVisitorBanned"access="public" returnType="boolean" output="false" hint="Checks whether the given IP address or HTTP User-Agent string has been banned via the Ban Visitors admin interface. Called from visitorTracking.cfm on every blog page view, before any content is served, so brand new IP/User-Agent combinations are blocked even if this exact AnonymousUser pairing has never been seen before.">
		<cfargument name="ipAddress" type="string" required="false" default="">
		<cfargument name="httpUserAgent" type="string" required="false" default="">

		<!--- From memory (2026-10-27): this runs on every page view, and the two queries it made read the whole IpAddress (30,000+
		rows on gregoryalexander.com) and HttpUserAgent tables each time, with no index - from disk when the server was short of
		memory. Only a handful of rows are ever banned, so the banned lists are kept in the application and reloaded after
		setIpAddressBan / setHttpUserAgentBan change them. Compared without case, as SQL Server did. --->
		<cfset var lists = getBannedLists()>
		<cfif len(arguments.ipAddress) and structKeyExists(lists.ips, lCase(trim(arguments.ipAddress)))>
			<cfreturn true>
		</cfif>
		<cfif len(arguments.httpUserAgent) and structKeyExists(lists.userAgents, lCase(trim(arguments.httpUserAgent)))>
			<cfreturn true>
		</cfif>
		<cfreturn false>
	</cffunction>

	<cffunction name="isOff" access="public" returnType="boolean" output="false" hint="Off switches for the newer page features, to find a slow one by turning them off one at a time (owner, 2026-10-27). blog.ini.cfm, [default] section: switchesOff=feedPod,popularPosts (any of: feedPod, eventsPod, visitorTracking, banCheck, autoBan, errorDigest, memberLink, popularPosts, recentReads, postViews, cardEvents). Read once; ?reinit=1 reads it again. Everything is on when the line is missing.">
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

	<cffunction name="getBannedLists" access="public"returnType="struct" output="false" hint="The banned IP addresses and User-Agents, as { ips, userAgents } (lower-case keys), loaded once and kept in the application until a ban changes (isVisitorBanned, 2026-10-27).">
		<cfset var lists = "">
		<cfset var row = "">
		<cfif structKeyExists(application, "galaxieBannedLists")>
			<cfreturn application.galaxieBannedLists>
		</cfif>
		<cfset lists = { ips = {}, userAgents = {} }>
		<cfloop array="#ormExecuteQuery('SELECT IpAddress FROM IpAddress WHERE Ban = :yes', { yes = true })#" index="row">
			<cfif not isNull(row) and len(trim(row))><cfset lists.ips[lCase(trim(row))] = true></cfif>
		</cfloop>
		<cfloop array="#ormExecuteQuery('SELECT HttpUserAgent FROM HttpUserAgent WHERE Ban = :yes', { yes = true })#" index="row">
			<cfif not isNull(row) and len(trim(row))><cfset lists.userAgents[lCase(trim(row))] = true></cfif>
		</cfloop>
		<cfset application.galaxieBannedLists = lists>
		<cfreturn lists>
	</cffunction>

	<cffunction name="getBannedAnonymousUsers" access="public" returnType="array" output="false" hint="Returns every anonymous visitor (AnonymousUser) whose IP address or HTTP User-Agent is currently banned, along with the IP, User-Agent, ban reason and ban date. Used to populate the Banned Users grid (createAdminInterfaceWindow(67)). Note: an IP or User-Agent can be banned pre-emptively (see setIpAddressBan/setHttpUserAgentBan) before any AnonymousUser record exists for it - such entries will not appear here until a visitor is actually logged with that IP or User-Agent.">
		<!--- Arguments that may be supplied by the client jsGrid when filters are in place. These arguments are passed through the URL by ProxyController.getBannedUsersForGrid. --->
		<cfargument name="anonymousUserId" type="string" required="false" default="">
		<cfargument name="ipAddress" type="string" required="false" default="">
		<cfargument name="httpUserAgent" type="string" required="false" default="">
		<cfargument name="fullName" type="string" required="false" default="">
		<cfargument name="bannedBy" type="string" required="false" default="" hint="Free text typed into the grid's Banned By filter cell - matched against whether the IP, the User-Agent, or both are banned (the same values the BannedBy column itself displays).">
		<cfargument name="banReason" type="string" required="false" default="" hint="Matched against either the IP's or the User-Agent's ban note (whichever the grid's BanReason column would show for that row).">
		<cfargument name="bannedDate" type="string" required="false" default="" hint="Matched against whichever ban date the grid's BannedDate column displays for that row (the IP's ban date when the IP is banned, otherwise the User-Agent's).">
		<!--- sortField/sortOrder are sent automatically by jsGrid whenever the admin clicks a sortable column header (sorting: true in bannedUsers.cfm). --->
		<cfargument name="sortField" type="string" required="false" default="" hint="The jsGrid column name that was clicked to sort. Whitelisted below before being used in the ORDER BY clause.">
		<cfargument name="sortOrder" type="string" required="false" default="" hint="'asc' or 'desc' as sent by jsGrid. Whitelisted below before use.">

		<cfset var local = {}>

		<!--- Only ever allow 'ASC' or 'DESC' into the HQL - default to the original DESC behavior. --->
		<cfset local.sortDirection = (arguments.sortOrder eq "asc") ? "ASC" : "DESC">

		<!--- Whitelist the sortField against a known HQL expression so arbitrary text can never reach the ORDER BY clause. BannedBy/BanReason/BannedDate aren't real columns (they're computed client side from the Ip/UserAgent pair), so they're approximated here with a CASE/coalesce expression that mirrors what the grid displays. --->
		<cfswitch expression="#arguments.sortField#">
			<cfcase value="AnonymousUserId"><cfset local.sortColumn = "AnonymousUser.AnonymousUserId"></cfcase>
			<cfcase value="IpAddress"><cfset local.sortColumn = "IpAddress.IpAddress"></cfcase>
			<cfcase value="HttpUserAgent"><cfset local.sortColumn = "HttpUserAgent.HttpUserAgent"></cfcase>
			<cfcase value="FullName"><cfset local.sortColumn = "Users.FullName"></cfcase>
			<cfcase value="BannedBy"><cfset local.sortColumn = "CASE WHEN IpAddress.Ban = true AND HttpUserAgent.Ban = true THEN 2 WHEN IpAddress.Ban = true THEN 1 WHEN HttpUserAgent.Ban = true THEN 0 ELSE -1 END"></cfcase>
			<cfcase value="BanReason"><cfset local.sortColumn = "coalesce(IpAddress.Note, HttpUserAgent.Note)"></cfcase>
			<cfcase value="BannedDate"><cfset local.sortColumn = "coalesce(IpAddress.BanDate, HttpUserAgent.BanDate)"></cfcase>
			<!--- The newest ban first (owner 11-02); it was the newest visitor. --->
			<cfdefaultcase><cfset local.sortColumn = "coalesce(IpAddress.BanDate, HttpUserAgent.BanDate)"></cfdefaultcase>
		</cfswitch>

		<cfquery name="Data" dbtype="hql" ormoptions="#{maxresults=5000}#">
			SELECT new Map (
				AnonymousUser.AnonymousUserId as AnonymousUserId,
				IpAddress.IpAddressId as IpAddressId,
				IpAddress.IpAddress as IpAddress,
				IpAddress.Ban as IpBanned,
				IpAddress.BanDate as IpBanDate,
				IpAddress.Note as IpNote,
				HttpUserAgent.HttpUserAgentId as HttpUserAgentId,
				HttpUserAgent.HttpUserAgent as HttpUserAgent,
				HttpUserAgent.Ban as UserAgentBanned,
				HttpUserAgent.BanDate as UserAgentBanDate,
				HttpUserAgent.Note as UserAgentNote,
				Users.UserId as UserId,
				Users.FullName as FullName,
				AnonymousUser.IsBot as IsBot,
				AnonymousUser.HitCount as HitCount
			)
			FROM
				AnonymousUser as AnonymousUser
				LEFT OUTER JOIN AnonymousUser.IpAddressRef as IpAddress
				LEFT OUTER JOIN AnonymousUser.HttpUserAgentRef as HttpUserAgent
				LEFT OUTER JOIN AnonymousUser.UserRef as Users
			WHERE
				(
					IpAddress.Ban = <cfqueryparam value="true" cfsqltype="cf_sql_bit">
					OR HttpUserAgent.Ban = <cfqueryparam value="true" cfsqltype="cf_sql_bit">
				)
			<!--- Optional filters supplied by the jsGrid filter row. --->
			<cfif len(arguments.anonymousUserId) and isNumeric(arguments.anonymousUserId)>
				AND AnonymousUser.AnonymousUserId = <cfqueryparam value="#arguments.anonymousUserId#" cfsqltype="cf_sql_integer">
			</cfif>
			<cfif len(arguments.ipAddress)>
				AND IpAddress.IpAddress LIKE <cfqueryparam value="%#arguments.ipAddress#%" cfsqltype="cf_sql_varchar">
			</cfif>
			<cfif len(arguments.httpUserAgent)>
				AND HttpUserAgent.HttpUserAgent LIKE <cfqueryparam value="%#arguments.httpUserAgent#%" cfsqltype="cf_sql_varchar">
			</cfif>
			<cfif len(arguments.fullName)>
				AND Users.FullName LIKE <cfqueryparam value="%#arguments.fullName#%" cfsqltype="cf_sql_varchar">
			</cfif>
			<cfif len(arguments.bannedBy) and not findNoCase("agent", arguments.bannedBy)>
				AND IpAddress.Ban = <cfqueryparam value="true" cfsqltype="cf_sql_bit">
			</cfif>
			<cfif len(arguments.bannedBy) and findNoCase("agent", arguments.bannedBy)>
				AND HttpUserAgent.Ban = <cfqueryparam value="true" cfsqltype="cf_sql_bit">
			</cfif>
			<cfif len(arguments.banReason)>
				AND (
					IpAddress.Note LIKE <cfqueryparam value="%#arguments.banReason#%" cfsqltype="cf_sql_varchar">
					OR HttpUserAgent.Note LIKE <cfqueryparam value="%#arguments.banReason#%" cfsqltype="cf_sql_varchar">
				)
			</cfif>
			<cfif len(arguments.bannedDate) and isDate(arguments.bannedDate)>
				AND (
					(
						IpAddress.BanDate >= <cfqueryparam value="#dateFormat(arguments.bannedDate,'yyyy-mm-dd')# 00:00:00" cfsqltype="cf_sql_timestamp">
						AND IpAddress.BanDate < <cfqueryparam value="#dateFormat(dateAdd('d',1,arguments.bannedDate),'yyyy-mm-dd')# 00:00:00" cfsqltype="cf_sql_timestamp">
					)
					OR
					(
						HttpUserAgent.BanDate >= <cfqueryparam value="#dateFormat(arguments.bannedDate,'yyyy-mm-dd')# 00:00:00" cfsqltype="cf_sql_timestamp">
						AND HttpUserAgent.BanDate < <cfqueryparam value="#dateFormat(dateAdd('d',1,arguments.bannedDate),'yyyy-mm-dd')# 00:00:00" cfsqltype="cf_sql_timestamp">
					)
				)
			</cfif>
			ORDER BY #local.sortColumn# #local.sortDirection#, AnonymousUser.AnonymousUserId DESC
		</cfquery>
		<cfreturn Data>
	</cffunction>

	<!---
    Function: getBadBots
    Description: Checks a User-Agent string against a known blacklist of scrapers and malicious tools.
    Returns: Boolean (True if it's a bad bot, False if it is clean/unknown)
	--->
	<cffunction name="getBadBots" returnType="boolean" output="false" hint="Identifies if a User-Agent belongs to a bad bot or crawler.">
		<cfargument name="userAgent" type="string" required="false" default="#cgi.http_user_agent#" hint="The user agent string to evaluate. Defaults to the current request user agent.">

		<cfset var local = {}>
		<cfset local.isBadBot = false>

		<!--- Trim and check if user agent is provided --->
		<cfset local.cleanUA = trim(arguments.userAgent)>

		<cfif len(local.cleanUA) gt 0>
			<!--- List of known bad bots, AI scrapers, and malicious scanners --->
			<cfset local.badBots = [
				<!--- AI Scrapers & LLM Crawlers --->
				"GPTBot", "ClaudeBot", "Bytespider", "CCBot", "Google-Extended", "Applebot-Extended",
				"Meta-ExternalAgent", "FacebookBot", "Cohere-AI", "PerplexityBot", "YouBot",

				<!--- Aggressive SEO & Content Scrapers --->
				"AhrefsBot", "Semalt", "MJ12bot", "DotBot", "Rogerbot", "80legs", "MegaIndex",
				"BlexBot", "PetalBot", "Sogou", "Scrapy", "Python-urllib", "http-client", "jscrawler",

				<!--- Malicious Tools & Vulnerability Scanners --->
				"Zmeu", "Morfeus", "Nikto", "sqlmap", "masscan", "WPScan", "dirbuster",
				"Hydra", "Nmap", "Acunetix", "Netsparker", "Havij"
			]>

			<!--- Convert the array to a pipe-delimited regex string --->
			<cfset local.botRegex = arrayToList(local.badBots, "|")>

			<!--- Perform a case-insensitive regular expression match --->
			<cfif reFindNoCase(local.botRegex, local.cleanUA)>
				<cfset local.isBadBot = true>
			</cfif>
		</cfif>

		<cfreturn local.isBadBot>
	</cffunction>

	<cffunction name="autoBanBadBot" access="public" returnType="boolean" output="false" hint="Checks the given User-Agent (defaults to the current request's) against getBadBots()'s known-bad-bot list, and if it matches, automatically bans that User-Agent the same way an admin would from the Ban Visitors admin interface (createAdminInterfaceWindow(66)) - no admin action required. Called from visitorTracking.cfm on every blog page view, alongside isVisitorBanned(), so a bad bot is banned (and blocked) the very first time it is seen. Returns true if the User-Agent matches the bad bot list, whether or not it was already banned.">
		<cfargument name="userAgent" type="string" required="false" default="#cgi.http_user_agent#" hint="The user agent string to evaluate. Defaults to the current request user agent.">

		<cfset var isBadBot = this.getBadBots(arguments.userAgent)>

		<cfif isBadBot and len(trim(arguments.userAgent))>
			<!--- Only issue the ban write if this User-Agent isn't already banned, so a repeat-offender bot doesn't re-stamp BanDate/Note on every single request it makes. --->
			<cfif not this.isVisitorBanned(httpUserAgent=arguments.userAgent)>
				<cfset this.setHttpUserAgentBan(
					httpUserAgents = [arguments.userAgent],
					banned = true,
					note = "Auto-banned: matched the known bad bot / scraper list (getBadBots())."
				)>
			</cfif>
		</cfif>

		<cfreturn isBadBot>
	</cffunction>

	<!--- ************************** Error/lock storm throttling ************************** --->
	<!--- These four functions back Application.cfc's onError and visitorTracking.cfm's per-request ban check. They exist to stop a bot that is hammering the site - and causing org.hibernate.exception.LockAcquisitionException database lock errors in the process - from also flooding the ErrorLog table and the developer/blog owner's inbox. Unlike setIpAddressBan/setHttpUserAgentBan (permanent, admin-managed, persisted to the IpAddress/HttpUserAgent tables), the timeout here is temporary, automatic, and kept entirely in the application scope - never written to the database - specifically because the situation that triggers it means the database is already under strain. The tunable settings (dbLockTimeoutThreshold, dbLockTimeoutWindowSeconds, dbLockTimeoutDurationMinutes, errorEmailMaxPerWindow, errorEmailWindowSeconds) and the trackers themselves (dbLockTracker, temporaryTimeouts, errorEmailThrottle) are initialized once in Application.cfc's OnRequestStart. --->

	<cffunction name="isTemporarilyTimedOut" access="public" returnType="boolean" output="false" hint="Checks whether the given IP address is currently under a temporary, auto-expiring timeout applied by recordDatabaseLockError. Called first thing in Application.cfc's onError (so a flagged IP's errors stop being logged/emailed at all) and again in visitorTracking.cfm, ahead of the DB-backed isVisitorBanned() check, so a timed-out IP is actually blocked from loading pages - both checks are pure in-memory struct lookups, so neither adds any load to a database that may already be struggling.">
		<cfargument name="ipAddress" type="string" required="true">

		<cfset var isTimedOut = false>

		<cfif len(arguments.ipAddress) and structKeyExists(application, "temporaryTimeouts") and structKeyExists(application.temporaryTimeouts, arguments.ipAddress)>
			<cfif now() lt application.temporaryTimeouts[arguments.ipAddress]>
				<cfset isTimedOut = true>
			<cfelse>
				<!--- The timeout has expired - clean it up so the struct doesn't grow forever. --->
				<cflock name="galaxieBlog.temporaryTimeouts" type="exclusive" timeout="5">
					<cfif structKeyExists(application.temporaryTimeouts, arguments.ipAddress)>
						<cfset structDelete(application.temporaryTimeouts, arguments.ipAddress)>
					</cfif>
				</cflock>
			</cfif>
		</cfif>

		<cfreturn isTimedOut>
	</cffunction>

	<cffunction name="recordDatabaseLockError" access="public" returnType="boolean" output="false" hint="Tracks org.hibernate.exception.LockAcquisitionException errors per IP address, in memory only. Once the same IP causes more than application.dbLockTimeoutThreshold of these within application.dbLockTimeoutWindowSeconds seconds, that IP is placed into a temporary timeout for application.dbLockTimeoutDurationMinutes minutes (see isTemporarilyTimedOut). Called from Application.cfc's onError whenever the error being handled looks like a lock-acquisition error. Returns true only on the call that actually triggers a new timeout - not on every subsequent request from that IP - so the caller can log/email that fact once instead of repeating it for as long as the IP keeps trying.">
		<cfargument name="ipAddress" type="string" required="true">

		<cfset var justTimedOut = false>
		<cfset var nowTime = now()>

		<cfif len(arguments.ipAddress)>
			<cflock name="galaxieBlog.dbLockTracker" type="exclusive" timeout="5">
				<cfif not structKeyExists(application.dbLockTracker, arguments.ipAddress)
						or dateDiff("s", application.dbLockTracker[arguments.ipAddress].windowStart, nowTime) gt application.dbLockTimeoutWindowSeconds>
					<!--- First lock error we've seen from this IP, or its previous tracking window has expired - start a fresh window. --->
					<cfset application.dbLockTracker[arguments.ipAddress] = { windowStart: nowTime, count: 1 }>
				<cfelse>
					<cfset application.dbLockTracker[arguments.ipAddress].count = application.dbLockTracker[arguments.ipAddress].count + 1>
				</cfif>

				<cfif application.dbLockTracker[arguments.ipAddress].count gte application.dbLockTimeoutThreshold>
					<cfset application.temporaryTimeouts[arguments.ipAddress] = dateAdd("n", application.dbLockTimeoutDurationMinutes, nowTime)>
					<!--- Reset the counter so we don't keep re-triggering (and re-extending the timeout) on every single request for the rest of the window - isTemporarilyTimedOut() is what actually blocks this IP from here on. --->
					<cfset structDelete(application.dbLockTracker, arguments.ipAddress)>
					<cfset justTimedOut = true>
				</cfif>
			</cflock>
		</cfif>

		<cfreturn justTimedOut>
	</cffunction>

	<cffunction name="shouldSendErrorEmail" access="public" returnType="boolean" output="false" hint="Global rate limiter for error emails, independent of the per-error dedup already in saveErrorLog (which only dedupes an identical errorUrl+errorMessage pair, so a bot causing distinct-looking errors across many different URLs would sail right through it). Allows at most application.errorEmailMaxPerWindow emails within a rolling application.errorEmailWindowSeconds window; anything beyond that is counted (see getAndClearSuppressedErrorEmailCount) but not sent - the error is still written to the ErrorLog table either way, only the email is throttled.">

		<cfset var allowed = false>
		<cfset var nowTime = now()>

		<cfset var maxPerDay = application.errorEmailMaxPerDay ?: 15>

		<cflock name="galaxieBlog.errorEmailThrottle" type="exclusive" timeout="5">
			<!--- There is also a limit for a whole day, so that a blog that has many different errors can not fill the inbox. The day counter starts again every day. --->
			<cfif not structKeyExists(application, "errorEmailDay") or application.errorEmailDay neq dateFormat(nowTime, "yyyymmdd")>
				<cfset application.errorEmailDay = dateFormat(nowTime, "yyyymmdd")>
				<cfset application.errorEmailDayCount = 0>
			</cfif>
			<cfif dateDiff("s", application.errorEmailThrottle.windowStart, nowTime) gt application.errorEmailWindowSeconds>
				<!--- The window has expired - start a new one, but keep any suppressed count that hasn't been reported yet. --->
				<cfset application.errorEmailThrottle = { windowStart: nowTime, count: 0, suppressedCount: application.errorEmailThrottle.suppressedCount }>
			</cfif>

			<cfif application.errorEmailThrottle.count lt application.errorEmailMaxPerWindow and application.errorEmailDayCount lt maxPerDay>
				<cfset application.errorEmailThrottle.count = application.errorEmailThrottle.count + 1>
				<cfset application.errorEmailDayCount = application.errorEmailDayCount + 1>
				<cfset allowed = true>
			<cfelse>
				<cfset application.errorEmailThrottle.suppressedCount = application.errorEmailThrottle.suppressedCount + 1>
			</cfif>
		</cflock>

		<cfreturn allowed>
	</cffunction>

	<cffunction name="getAndClearSuppressedErrorEmailCount" access="public" returnType="numeric" output="false" hint="Returns how many error emails have been suppressed by shouldSendErrorEmail() since the last time this was called, then resets that counter to zero. saveErrorLog calls this right before sending an allowed email, so it can mention '(N further errors were suppressed)' in the body - otherwise a burst that keeps going past the rate limit would suppress emails with no record anywhere except the individual ErrorLog rows.">

		<cfset var count = 0>

		<cflock name="galaxieBlog.errorEmailThrottle" type="exclusive" timeout="5">
			<cfset count = application.errorEmailThrottle.suppressedCount>
			<cfset application.errorEmailThrottle.suppressedCount = 0>
		</cflock>

		<cfreturn count>
	</cffunction>

	<!--- ************************** Http Referrer strings ************************** --->
	<cffunction name="getHttpReferrerId" access="public" returnType="string" output="false" hint="Gets a HTTP Referrer Id.">
		<cfargument name="httpReferrer" type="string" required="true">
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var getHttpReferrer = "">
		<cfset var httpReferrerId = "">
			
		<!--- Get the remote agent from the db. ---> 
		<cfquery name="getHttpReferrer" dbtype="hql" ormoptions="#{maxresults=1}#">		
			SELECT new Map (
				HttpReferrerId as HttpReferrerId)
			<!--- Prefix the HttpReferrer table name as it will conflict with the identical column name. --->
			FROM HttpReferrer as tblHttpReferrer
			WHERE HttpReferrer = <cfqueryparam value="#arguments.httpReferrer#">
		</cfquery>
		<!--- Return the first item in the query array --->
		<cfif arrayLen(getHttpReferrer)>
			<cfset httpReferrerId = getHttpReferrer[1]["HttpReferrerId"]>
		<cfelse>
			<cfset httpReferrerId = 0>
		</cfif>
		<cfreturn httpReferrerId>
	</cffunction>
			
	<cffunction name="saveHttpReferrer" access="public" returnType="string" output="false" hint="Saves a HttpReferrer and passes back the HttpReferrerId.">
		<cfargument name="httpReferrer" type="string" required="true">
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var BlogDbObj = "">
		<cfset var HttpReferrerObj = "">
		<!--- 0, not "" (2026-10-25, found in the 5.0 install test): the cfparam that used to follow never applied to a var that already
		existed, so a visit with no referrer got "", saveVisitorLog's cfif failed on it, and no direct visit was saved from 10-20. --->
		<cfset var httpReferrerId = 0>
			
		<!--- 2026-10-20: this saved a referrer only when it was already saved, and dropped every new one, so no referrer was ever
		recorded (the admin home's "Where they came from" showed everyone as Straight in). Now a known referrer returns its id and a new
		one is saved. Kept to the column's 500 characters. --->
		<cfset arguments.httpReferrer = left(trim(arguments.httpReferrer), 500)>
		<cfif len(arguments.httpReferrer)>
			<!--- Get the referrer. ---> 
			<cfset httpReferrerId = this.getHttpReferrerId(arguments.httpReferrer)>
			<cfif httpReferrerId eq 0>
				<!--- Load the blog entity. This is not functional at the moment to have several blogs on a site, but the logic is in the database. --->
				<cfset BlogDbObj = entityLoadByPk("Blog", 1)>

				<!--- Create a new entity, in a transaction: ORM does not flush at the end of the request (Application.cfc). --->
				<cftransaction>
					<cfset HttpReferrerObj = entityNew("HttpReferrer")>
					<cfset HttpReferrerObj.setBlogRef(BlogDbObj)>
					<cfset HttpReferrerObj.setHttpReferrer(arguments.httpReferrer)>
					<cfset HttpReferrerObj.setDate(blogNow())>
					<cfset EntitySave(HttpReferrerObj)>
				</cftransaction>
				<!--- Return the new id --->
				<cfset httpReferrerId = HttpReferrerObj.getHttpReferrerId()>
			</cfif>
		</cfif>
		<cfreturn httpReferrerId>
		
	</cffunction>
							
	<!---//*****************************************************************************************
		Galaxie Cache functions
	//******************************************************************************************--->
					
	<cffunction name="getRelatedPostIdList" access="public" returntype="string" output="false"
			hint="Returns a list of the id's of the posts that are related to a post. Posts are related in both directions, so this returns the posts that this post points to and the posts that point to this post. Unlike getRelatedPosts this does not care whether the posts are released. This is used to find the cached pages that show this post in their list of related posts.">
		<cfargument name="postId" type="numeric" required="true" />

		<cfset var relatedPostIdList = "">
		<cfset var getRelated = []>
		<cfset var i = 0>

		<cfquery name="getRelated" dbtype="hql">
			SELECT new Map (
				RelatedPost.PostRef as PostRef,
				RelatedPost.RelatedPostRef as RelatedPostRef
			)
			FROM RelatedPost as RelatedPost
			WHERE RelatedPost.PostRef = #arguments.postId#
				OR RelatedPost.RelatedPostRef = #arguments.postId#
		</cfquery>

		<cfloop from="1" to="#arrayLen(getRelated)#" index="i">
			<!--- Add the post on the other side of the relation --->
			<cfif getRelated[i]["PostRef"] eq arguments.postId>
				<cfset relatedPostIdList = listAppend(relatedPostIdList, getRelated[i]["RelatedPostRef"])>
			<cfelse>
				<cfset relatedPostIdList = listAppend(relatedPostIdList, getRelated[i]["PostRef"])>
			</cfif>
		</cfloop>

		<cfreturn listRemoveDuplicates(relatedPostIdList)>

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
				<cfset postIdsToFlush = listAppend(postIdsToFlush, getRelatedPostIdList(arguments.postId))>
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
					<!--- The footer cache files are named by buildCacheKey (common/function/page.cfm): footerThemeId={themeId}[Mobile].cfm. This filter was 'footerHtml=' from before the key became theme-aware, so saving the Composite Footer never cleared the cached footer (found 2026-10-11 on gregoryalexander.com). A footer saved for all themes (no ThemeRef) shows on every theme, so clear every theme's footer. --->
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
			
	<cffunction name="getDisableCache" access="remote" output="yes" returntype="boolean" 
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

	<cffunction name="getServerJavaTimeZone" access="private" returntype="any" output="false"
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
				
	<!--- //************************************************************************************************************
			Calendar functions
	//**************************************************************************************************************--->

	<cffunction name="getActiveDays" returnType="string" output="false" 
			hint="Returns a list of unique days that have at least one post.">
		<cfargument name="year" type="numeric" required="true">
		<cfargument name="month" type="numeric" required="true">

		<cfset var Data = "[]">
		<cfset var dtMonth = createDateTime(arguments.year,arguments.month,1,0,0,0)>

		<cfset var dtEndOfMonth = createDateTime(arguments.year,arguments.month,daysInMonth(dtMonth),23,59,59)>
		<cfset var days = "">
		<cfset var posted = "">
			
		<cfquery name="Data" dbtype="hql">
			SELECT DISTINCT
				new Map (DatePosted as DatePosted)
			FROM Post
			WHERE
				DatePosted >= <cfqueryparam value="#dtMonth#" cfsqltype="cf_sql_timestamp">
				AND DatePosted <= <cfqueryparam value="#dtEndOfMonth#" cfsqltype="cf_sql_timestamp">
				<!--- Posts only, not pages (2026-11-17): see getArchives. --->
				AND (IsPage = <cfqueryparam value="0" cfsqltype="cf_sql_bit"> OR IsPage IS NULL)
		</cfquery>

		<!--- Prepare the list. --->
		<cfparam name="local.daysThatHavePosts" default="" type="string">
		<!--- Loop through the data --->
		<cfloop from="1" to="#arrayLen(Data)#" index="i">
			<cfif i lt arrayLen(Data)>
				<!--- Note: the query may have duplicate dates if more than one post was made during the day. Since we can't extract and group by the day in HQL (at least I don't  know how to do this), I am going to inspect the value and make sure that it is not already in the list before putting it in. --->
				<cfif not daysThatHavePosts contains day(Data[i]["DatePosted"])>
					<!--- Convert the date into a day and stuff it into the list and append a comma.--->
					<cfset daysThatHavePosts = daysThatHavePosts & day(Data[i]["DatePosted"]) & ",">
				</cfif>
			<cfelse>
				<cfif not daysThatHavePosts contains day(Data[i]["DatePosted"])>
					<!--- This is the last element in the array. We don't  need a comma here. --->
					<cfset daysThatHavePosts = daysThatHavePosts & day(Data[i]["DatePosted"])>
				</cfif>
			</cfif>
		</cfloop>

		<cfreturn daysThatHavePosts>

	</cffunction>
	
	<cffunction name="getArchives" access="public" returnType="array" output="false" 
			hint="I return a query containing all of the past months/years that have entries along with the entry count">
		<cfargument name="archiveYears" type="numeric" required="false" hint="Number of years back to pull archives for. This helps limit the result set that can be returned" default="0">
		
		<cfset var Data = "[]">	
		<cfset var getMonthlyArchives = "" />
		<cfset var fromYear = year(blogNow()) - arguments.archiveYears />
			
		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				month(DatePosted) as PreviousMonths, 
				year(DatePosted) as PreviousYears, 
				count(PostId) as EntryCount
			)
			FROM Post
			WHERE 0=0
				AND Released = 1
				AND Remove = 0
				<!--- Posts only (2026-11-17, owner): pages are Post rows too, and counting them made Monthly Archives say 70 posts in a
				month that was mostly new docs pages. The month's list (getPost) already leaves pages out, so now the counts match it. --->
				AND (IsPage = <cfqueryparam value="0" cfsqltype="cf_sql_bit"> OR IsPage IS NULL)
				AND YEAR(DatePosted) >= #fromYear#
				AND BlogRef = #application.BlogDbObj.getBlogId()#
			GROUP BY 
				YEAR(DatePosted), MONTH(DatePosted) 
			ORDER BY 
				year(DatePosted) desc, month(DatePosted) desc				
		</cfquery>
		
		<cfreturn Data>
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

	<cffunction name="promptToEmailToSubscribers" access="public" returnType="boolean" output="false"
			hint="Determines if the client should prompt the user to see if they want to send an email out to the subscribers. This is used to check to see when we should raise the prompt.">
		<cfargument name="postId" type="string" required="true">
			
		<!--- Set this to true and overwrite it if necessary --->
		<cfset promptToEmailToSubscribers = true>
			
		<!--- Error checking --->
		<!--- Get the post ( getPostByPostId(postId, showPendingPosts, showRemovedPosts) ) --->
		<cfset getPost = application.blog.getPostByPostId(arguments.postId,true,false)>
		<!--- A deleted post isn't there, and is never emailed (2026-12-02). --->
		<cfif not arrayLen(getPost)>
			<cfreturn false>
		</cfif>

		<!--- Pages are never emailed to subscribers, only blog posts (2026-10-09) - see sendPostEmailToSubscribers. --->
		<cfif not postIsBlogPost(arguments.postId)>
			<cfset promptToEmailToSubscribers = false>
		</cfif>

		<!--- Is the post released? --->
		<cfif not getPost[1]["Released"]>
			<cfset promptToEmailToSubscribers = false>
		</cfif>

		<!--- Was this already mailed? --->
		<cfif getPost[1]["Mailed"]>
			<cfset promptToEmailToSubscribers = false>
		</cfif>

		<!--- Is posted less than now? --->
		<cfif dateCompare(getPost[1]["DatePosted"], application.blog.blogNow()) is 1>
			<cfset promptToEmailToSubscribers = false>
		</cfif>
			
		<!--- Return it --->
		<cfreturn promptToEmailToSubscribers>
			
	</cffunction>
			
	<cffunction name="sendPostEmailToSubscribers" access="public" returnFormat="json" output="false"
			hint="Sends a new post to the blog subscribers">
		<cfargument name="postId" type="string" required="true">
		<cfargument name="byPassErrors" type="boolean" required="false" default="false">
		<cfargument name="individualEmailAddress" type="string" required="false" default="" hint="Used to send the post to an individual email address. This is optional and designed for future use">
			
		<cfparam name="local.error" default="false">
		<cfparam name="local.errorMessage" default="">
			
		<cfset response = {} />
			
		<!--- Error checking --->
		<!--- Get the post ( getPostByPostId(postId, showPendingPosts, showRemovedPosts) )--->
		<cfset getPost = application.blog.getPostByPostId(arguments.postId,true,false)>

		<!--- Is the post released? --->
		<cfif not getPost[1]["Released"]>
			<cfset error = true>
			<cfset response[ "notReleased" ] = true />
		</cfif>

		<!--- Was this already mailed? --->
		<cfif getPost[1]["Mailed"]>
			<cfset error = true>
			<cfset response[ "aldreadyMailed" ] = true />
		</cfif>

		<!--- Is posted less than now? --->
		<cfif dateCompare(getPost[1]["DatePosted"], application.blog.blogNow()) is 1>
			<cfset error = true>
			<cfset response[ "futurePost" ] = true />
		</cfif>
			
		<!--- Pages are never emailed, only blog posts - and unlike the checks above, byPassErrors does not skip this one
		(2026-10-09). The scheduled-release path (releaseFuturePosts) always passes byPassErrors=true, so a page scheduled
		for a later date was emailed to every subscriber the moment it went live. --->
		<cfif not postIsBlogPost(arguments.postId)>
			<cfset response[ "notBlogPost" ] = true />
			<cfreturn serializeJson(response)>
		</cfif>

		<!--- Send the email if there are no errors. The byPassErrors can be used to send the email anyway if the post has been revised and should be sent again. --->

		<cfif arguments.byPassErrors or not error>

			<!--- Blog title --->
			<cfset blogTitle = variables.utils.htmlToPlainText(application.BlogDbObj.getBlogTitle())>

			<!--- Get our subscribers. This will return the subscriber email addresses. --->
			<cfinvoke component="#application.blog#" method="getSubscriber" returnVariable="getSubscribers">
				<!--- Confirmed subscribers only (2026-12-02, owner): an address that never confirmed never agreed to the email, and bots never confirm. --->
				<cfinvokeargument name="verifiedOnly" value="true">
			</cfinvoke>
			<!--- A members-only post (2026-11-19, owner) goes only to subscribers who can read it: their email address belongs to an active
			member. Everyone else gets nothing, not a teaser. --->
			<cfif len(trim(getPost[1]["ReadAccess"] ?: ""))>
				<cfset local.postGroupIds = structKeyExists(application, "memberGroups") ? application.memberGroups.groupIdsFromAccess(getPost[1]["ReadAccess"]) : "">
				<cfif len(local.postGroupIds)>
					<!--- Members in a group (step 3): only the members in those groups now. --->
					<cfset local.memberEmails = application.memberGroups.getMemberEmailsInGroups(local.postGroupIds)>
				<cfelseif trim(getPost[1]["ReadAccess"]) eq "members">
					<cfset local.memberEmails = structKeyExists(application, "members") ? application.members.getActiveMemberEmails() : {}>
				<cfelse>
					<!--- A value this version doesn't know (or a group that's gone): nobody, never everyone. --->
					<cfset local.memberEmails = {}>
				</cfif>
				<cfset getSubscribers = arrayFilter(getSubscribers, function (subscriber) { return structKeyExists(memberEmails, lCase(trim(subscriber["SubscriberEmail"] ?: ""))); })>
				<cfset response[ "membersOnly" ] = true />
			</cfif>

			<cfif len(arguments.individualEmailAddress)>
				<!--- That subscriber's own token, for their unsubscribe link (2026-11-19). --->
				<cfset local.individualToken = "">
				<cfloop array="#getSubscribers#" index="local.oneSubscriber">
					<cfif compareNoCase(trim(local.oneSubscriber['SubscriberEmail'] ?: ''), trim(arguments.individualEmailAddress)) eq 0>
						<cfset local.individualToken = local.oneSubscriber['SubscriberToken']>
						<cfbreak>
					</cfif>
				</cfloop>
				<!--- Get the subscriber detail  --->
				<!--- Render the email --->
				<cfinvoke component="#RendererObj#" method="renderPostEmailToSubscribers" returnvariable="emailBody">
					<cfinvokeargument name="postId" value="#arguments.postId#">
					<cfinvokeargument name="email" value="#arguments.individualEmailAddress#">
					<!--- That subscriber's own token (2026-11-19): it was the first subscriber's, so the unsubscribe link in the email was theirs. --->
					<cfinvokeargument name="token" value="#local.individualToken#">
				</cfinvoke>

				<!--- Email it --->
				<cfset utils.mail(
					to=arguments.individualEmailAddress,
					subject="#blogTitle# / #getPost[1]['Title']#",
					body=emailBody)>
					
			<cfelseif not isProductionSite()>
				<!--- A development site (Is Production unchecked, 2026-11-18) may have a copy of the live blog's subscribers, so the
				post goes only to the blog's own email address, marked as a test. --->
				<cfif isValid("email", application.BlogDbObj.getBlogEmail() ?: "")>
					<cfinvoke component="#RendererObj#" method="renderPostEmailToSubscribers" returnvariable="emailBody">
						<cfinvokeargument name="postId" value="#arguments.postId#">
						<cfinvokeargument name="email" value="#application.BlogDbObj.getBlogEmail()#">
						<cfinvokeargument name="token" value="">
					</cfinvoke>
					<cfset utils.mail(
						to=application.BlogDbObj.getBlogEmail(),
						subject="[Development site, not sent to subscribers] #blogTitle# / #getPost[1]['Title']#",
						body=emailBody)>
				</cfif>
				<cfset response[ "developmentSite" ] = true />
				<cfset getSubscribers = []>
			<cfelse><!---<cfif len(individualEmailAddress)>--->
				<!--- Each subscriber on their own (2026-12-02): one address cfmail couldn't take stopped the whole send, so everyone after it
				got nothing and the post was never marked as mailed. An address that isn't one is skipped; a failure is already in the
				Email Log (utils.mail), and the rest still get the post. --->
				<cfset local.sentCount = 0>
				<cfset local.failedCount = 0>
				<cfloop from="1" to="#arrayLen(getSubscribers)#" index="i">
					<cfset local.subscriberEmail = trim(getSubscribers[i]['SubscriberEmail'] ?: '')>
					<cfif not isValid("email", local.subscriberEmail)>
						<cfset local.failedCount++>
						<cfcontinue>
					</cfif>
					<cftry>
						<!--- Render the email --->
						<cfinvoke component="#RendererObj#" method="renderPostEmailToSubscribers" returnvariable="emailBody">
							<cfinvokeargument name="postId" value="#arguments.postId#">
							<cfinvokeargument name="email" value="#local.subscriberEmail#">
							<!--- Each subscriber's own token (2026-11-19): it was the first subscriber's for everyone, so every unsubscribe link in the email unsubscribed that one person. --->
							<cfinvokeargument name="token" value="#getSubscribers[i]['SubscriberToken']#">
						</cfinvoke>

						<!--- Email it --->
						<cfset utils.mail(
							to=local.subscriberEmail,
							subject="#blogTitle# / #getPost[1]['Title']#",
							body=emailBody)>
						<cfset local.sentCount++>
						<cfcatch type="any">
							<cfset local.failedCount++>
						</cfcatch>
					</cftry>
				</cfloop><!---<cfloop from="1" to="#arrayLen(subscribers)#" index="i">--->
				<cfset response[ "sentCount" ] = local.sentCount />
				<cfset response[ "failedCount" ] = local.failedCount />
			</cfif><!---<cfif len(individualEmailAddress)>--->

			<!--- Indicate that the post was mailed. --->
			<cfquery name="Data" dbtype="hql">
				UPDATE Post
				SET Mailed = <cfqueryparam value="1" cfsqltype="bit">
				WHERE PostId = <cfqueryparam value="#arguments.postId#" cfsqltype="integer" maxlength="35">
			</cfquery>
				
			<cfset response[ "sentEmail" ] = true />
			<!--- Admin notifications (2026-11-16, owner): the post went out to the subscribers (not a copy to one address). --->
			<cfif not len(arguments.individualEmailAddress) and isProductionSite()>
				<cfset adminActivity({ "kind": "postEmail", "postTitle": getPost[1]["Title"], "count": structKeyExists(local, "sentCount") ? local.sentCount : arrayLen(getSubscribers) }, true)>
			</cfif>
				
		</cfif><!---<cfif arguments.byPassErrors or not error>--->
				
		<!--- Return the response --->
		<cfreturn serializeJson(response)>
			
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
			Themes
	//**************************************************************************************************************--->
			
	<cffunction name="getThemes" access="public" returnType="array" output="false" 
			hint="Returns a query containing all of the categories as well as their count for a specified blog.">
		<cfargument name="themeName" type="string" required="false" default="">
		<cfargument name="themeId" type="string" required="false" default="">
		<cfargument name="themeIdList" type="string" required="false" default="">
		<cfargument name="themeIdNotInList" type="string" required="false" default="">
		<cfargument name="kendoTheme" type="string" required="false" default="">
		<cfargument name="themeGenre" type="string" required="false" default="">
		<cfargument name="useTheme" type="string" required="false" default="">
		<cfargument name="selectedTheme" type="string" required="false" default="">
		<cfargument name="modernThemeStyle" type="string" required="false" default="">
			
		<cfset var Data = []>

		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				ThemeId as ThemeId,
				ThemeSettingRef.ThemeSettingId as ThemeSettingId,
				ThemeAlias as ThemeAlias,
				ThemeName as ThemeName,
				KendoThemeRef.KendoThemeId as KendoThemeId,
				KendoThemeRef.KendoTheme as KendoTheme,
				ThemeSettingRef.ContentWidth as ContentWidth,
				ThemeSettingRef.Breakpoint as Breakpoint,
				0 as ModernThemeStyle,
				KendoThemeRef.DarkTheme as DarkTheme,
				UseTheme as UseTheme,
				SelectedTheme as SelectedTheme
			)
			FROM 
				Theme as Theme
			WHERE 0=0
			<cfif arguments.themeId neq ''>
				AND ThemeId = <cfqueryparam value="#arguments.themeId#" cfsqltype="cf_sql_integer">
			</cfif>
			<cfif arguments.themeIdList neq ''>
				AND (ThemeId IN (#themeIdList#))
			</cfif>
			<cfif arguments.themeIdNotInList neq ''>
				AND (ThemeId NOT IN (#themeIdNotInList#))
			</cfif>
			<cfif arguments.themeName neq ''>
				AND ThemeName LIKE <cfqueryparam value="%#arguments.themeName#%" cfsqltype="cf_sql_varchar">
			</cfif>
			<cfif arguments.themeGenre neq ''>
				AND Theme.ThemeGenre = <cfqueryparam value="#arguments.themeGenre#" cfsqltype="cf_sql_varchar">
			</cfif>
			<cfif arguments.kendoTheme neq ''>
				AND KendoTheme.KendoTheme = <cfqueryparam value="#arguments.kendoTheme#" cfsqltype="cf_sql_bit">
			</cfif>
			<cfif arguments.kendoTheme neq ''>
				AND Theme.SelectedTheme = <cfqueryparam value="#arguments.kendoTheme#" cfsqltype="cf_sql_bit">
			</cfif>
			<cfif arguments.selectedTheme neq ''>
				AND Theme.SelectedTheme = <cfqueryparam value="#arguments.selectedTheme#" cfsqltype="cf_sql_bit">
			</cfif>
			<cfif arguments.useTheme neq ''>
				AND Theme.UseTheme = <cfqueryparam value="#arguments.useTheme#" cfsqltype="cf_sql_bit">
			</cfif>
			<!--- Modern theme style does not exist in the db --->
			ORDER BY Theme.ThemeName
		</cfquery>
				
		<!--- Loop through the data and set the modern theme style. ORM does not have reliable case statements. --->
		<cfloop from="1" to="#arrayLen(Data)#" index="i">
			<!--- A modern theme has 0 as the breakpoint. --->
			<cfif Data[i]["Breakpoint"] eq 0>
				<cfset Data[i]["ModernThemeStyle"] = 1>
			</cfif>	
		</cfloop>

		<cfreturn Data>
		
	</cffunction>
			
	<cffunction name="getThemeNameAndId" access="public" returnType="array" output="false" 
			hint="Identical to the get theme query, however, this returns just the theme and themeId. This is used to generate theme dropdowns">
		<cfargument name="themeName" type="string" required="false" default="">
		<cfargument name="themeId" type="string" required="false" default="">
		<cfargument name="themeIdList" type="string" required="false" default="">
		<cfargument name="themeIdNotInList" type="string" required="false" default="">
		<cfargument name="kendoTheme" type="string" required="false" default="">
		<cfargument name="themeGenre" type="string" required="false" default="">

		<cfargument name="includeAllLabel" type="boolean" required="false" default="false">
			
		<cfset var Data = []>

		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				ThemeId as ThemeId,
				ThemeName as ThemeName
			)
			FROM 
				Theme as Theme
			WHERE 0=0
			<cfif arguments.themeId neq ''>
				AND ThemeId = <cfqueryparam value="#arguments.themeId#" cfsqltype="cf_sql_integer">
			</cfif>
			<cfif arguments.themeIdList neq ''>
				AND (ThemeId IN (<cfqueryparam value="#arguments.themeIdList#" list="Yes" cfsqltype="varchar">))
			</cfif>
			<cfif arguments.themeIdNotInList neq ''>
				AND (ThemeId NOT IN (<cfqueryparam value="#arguments.themeIdNotInList#" list="Yes" cfsqltype="varchar">))
			</cfif>
			<cfif arguments.themeName neq ''>
				AND ThemeName LIKE <cfqueryparam value="%#arguments.themeName#%" cfsqltype="cf_sql_varchar">
			</cfif>
			<cfif arguments.kendoTheme neq ''>
				AND KendoThemeRef.KendoTheme = <cfqueryparam value="#arguments.kendoTheme#" cfsqltype="cf_sql_varchar">
			</cfif>
			<cfif arguments.themeGenre neq ''>
				AND Theme.ThemeGenre = <cfqueryparam value="#arguments.themeGenre#" cfsqltype="cf_sql_varchar">
			</cfif>
			ORDER BY Theme.ThemeName
		</cfquery>
				
		<cfif arguments.includeAllLabel>
				
			<!--- Create a new struct --->
			<cfset ThemeStruct = structNew()>

			<!--- Include 'All' for the themeName with a blank string for the themeId in the new structure. --->
			<cfset ThemeStruct["ThemeName"] = "All">
			<cfset ThemeStruct["ThemeId"] = "0">

			<!--- Append the final structure inside of an array. --->
			<cfset arrayPrepend(Data, ThemeStruct)>
			
		</cfif>

		<!--- Return the hash map --->
		<cfreturn Data>
		
	</cffunction>
				
	<cffunction name="getThemeNameAndIdAsJson" access="public" returnType="string" output="false" 
			hint="Identical to the getThemeNameAndId query, however, this returns the theme and themeId as a string. This is used to generate the default value for the theme dropdowns">
		<cfargument name="themeName" type="string" required="false" default="">
		<cfargument name="themeId" type="string" required="false" default="">
		<cfargument name="themeIdList" type="string" required="false" default="">
		<cfargument name="themeIdNotInList" type="string" required="false" default="">
		<cfargument name="kendoTheme" type="string" required="false" default="">
		<cfargument name="themeGenre" type="string" required="false" default="">
		<cfargument name="includeAllLabel" type="boolean" required="false" default="false">
			
		<!--- Get the data --->
		<cfinvoke method="getThemeNameAndId" component="#this#" returnvariable="Data">	
			<cfinvokeargument name="themeName" value="#arguments.themeName#">
			<cfinvokeargument name="themeId" value="#arguments.themeId#">
			<cfinvokeargument name="themeIdList" value="#arguments.themeIdList#">
			<cfinvokeargument name="themeIdNotInList" value="#arguments.themeIdNotInList#">
			<cfinvokeargument name="kendoTheme" value="#arguments.kendoTheme#">
			<cfinvokeargument name="themeGenre" value="#arguments.themeGenre#">
			<cfinvokeargument name="includeAllLabel" value="#arguments.includeAllLabel#">
		</cfinvoke>
				
		<!--- Loop through the array and get the theme if it exists. We are building a string like so:
		{"ThemeId": 1,"ThemeName": "Abstract Blue"},...
		--->
		<cfloop from="1" to="#arrayLen(Data)#" index="i">
			<!--- Note: the themeId may be blank --->
			<cfif isDefined('Data[i]["ThemeName"]')>
				<cfif i gt 1 and len(themeNameAndIdStr)>
					<cfset themeNameAndIdStr = themeNameAndIdStr & ',{"ThemeId":' & Data[i]["ThemeId"] & ',"ThemeName":"' & Data[i]["ThemeId"] & '"}'>
				<cfelse>
					<cfset themeNameAndIdStr = '{"ThemeId":' & Data[i]["ThemeId"] & ',"ThemeName":"' & Data[i]["ThemeName"] & '"}'>
				</cfif>
			</cfif>
		</cfloop>

		<cfreturn themeNameAndIdStr>
		
	</cffunction>
			
	<cffunction name="getThemeNames" access="public" returntype="array">
		<cfset var Data = []>
			
		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				ThemeId as ThemeId,
				ThemeAlias as ThemeAlias,
				ThemeName as ThemeName,
				KendoThemeRef.KendoTheme as KendoTheme
			)
			FROM 
				Theme as Theme
			WHERE 
				UseTheme =  <cfqueryparam value="1" cfsqltype="cf_sql_bit">
			ORDER BY ThemeName
		</cfquery>
		
		<cfreturn Data>
	</cffunction>
			
	<cffunction name="getSelectedThemeAlias" access="public" returnType="string" hint="This will return the ThemeAlias">
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var getSelectedThemeAlias = "">
		<cfset var theme = "">
		
		<!--- The Themes window's preview frame (5.0): a signed-in user sees the theme named in previewTheme, whichever theme is in use. --->
		<cfif isDefined("url.previewTheme") and getThemeEditor().isPreviewRequest()>
			<cfreturn url.previewTheme>
		</cfif>

		<!--- Get the selected theme. --->
		<cfquery name="getSelectedThemeAlias" dbtype="hql">
			SELECT new Map (
				ThemeAlias as ThemeAlias
			)
			FROM 
				Theme as Theme
			WHERE SelectedTheme = <cfqueryparam value="1" cfsqltype="cf_sql_integer">
		</cfquery>
		
		<!--- Is a theme selected? --->
		<cfif arrayLen(getSelectedThemeAlias)>
			<cfset theme = getSelectedThemeAlias[1]["ThemeAlias"]>
		<!--- Is the theme in the URL or cookie? --->
		<cfelseif isDefined("URL.theme")>
			<!--- Drop a cookie to use to store the theme --->
			<cfcookie name="theme" value="#URL.theme#">
			<cfset theme = URL.theme>
		<cfelseif isDefined("cookie.theme")>
			<cfset theme = cookie.theme>
		<cfelseif application.serverProduct eq 'Lucee'>
			<!--- With Lucee, I want the default theme to be golden-gate if the theme is not selected. --->
			<cfset theme = "golden-gate">
		<cfelse>
			<!--- Get a random theme by the day. --->
			<cfset theme = getThemeAliasByDay()>
		</cfif>

		<!--- Safety check in case something goes wrong. --->
		<cfif theme eq "">
			<cfset theme = "delicate-arch">
		</cfif>

		<!--- Return it --->
		<cfreturn theme>
			
	</cffunction>
			
	<cffunction name="getSelectedKendoTheme" access="public" returnType="string" 
			hint="This will return the selected kendo theme, or the default kendo theme by day if one is not selected.">
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var getTheme = "">
		<cfset var kendoTheme = "">
		<cfset var themeAlias = "">
		
		<!--- Get the selected theme alias. --->
		<cfset themeAlias = this.getSelectedThemeAlias()>
		<!--- Get the theme from the db --->
		<cfset getTheme = application.blog.getTheme(themeAlias=themeAlias)>
		<!--- Now get the Kendo theme --->
		<cfset kendoTheme = getTheme[1]["KendoTheme"]>

		<!--- Return it --->
		<cfreturn kendoTheme>
			
	</cffunction>

	<!--- Since we have a bunch of different themes, we am going to show a different theme each day to keep the site looking fresh and to show off the themes. --->
	<cffunction name="getThemeAliasByDay" access="public" returntype="string" hint="This will return the ThemeAlias">
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var theme = "">
		<cfset var thisDay = "">
		<!--- The blogNow() will return the current date minus the offset. --->
		<cfset thisDay = day(application.blog.blogNow())>
		<cfset theme = "">

		<cfif thisDay eq 1 or thisDay eq 14 or thisDay eq 27>
			<cfset theme = "zion"><!---default--->
		<cfelseif thisDay eq 2 or thisDay eq 15 or thisDay eq 28>
			<cfset theme = "pillars-of-creation">
		<cfelseif thisDay eq 3 or thisDay eq 16 or thisDay eq 29>
			<cfset theme = "blue-planet">
		<cfelseif thisDay eq 4 or thisDay eq 17 or thisDay eq 30>
			<cfset theme = "bahama-bank">
		<cfelseif thisDay eq 5 or thisDay eq 18 or thisDay eq 31>		
			<cfset theme = "orion">
		<cfelseif thisDay eq 6 or thisDay eq 19>		
			<cfset theme = "blue-wave">
		<cfelseif thisDay eq 7 or thisDay eq 20>		
			<cfset theme = "blue-wave-dark">
		<cfelseif thisDay eq 8 or thisDay eq 21>		
			<cfset theme = "grand-teton">
		<cfelseif thisDay eq 9 or thisDay eq 22>		
			<cfset theme = "yellowstone">
		<cfelseif thisDay eq 10 or thisDay eq 23>		
			<cfset theme = "mukilteo">
		<cfelseif thisDay eq 11 or thisDay eq 24>		
			<cfset theme = "abstract-blue">
		<cfelseif thisDay eq 12 or thisDay eq 25>		
			<cfset theme = "cobalt">
		<cfelseif thisDay eq 13 or thisDay eq 26>		
			<cfset theme = "sunrise">
		</cfif>
		<cfreturn theme>
	</cffunction>
			
	<cffunction name="getKendoThemeByTheme" access="public" returnType="string">
		<cfargument name="themeAlias" type="string" required="false" default="">
			<!--- See if the user has selected a theme from the database. --->
			<cfquery name="Data" dbtype="hql">
				SELECT new Map (
					KendoThemeRef.KendoTheme as KendoTheme
				)
				FROM 
					Theme as Theme
				WHERE ThemeAlias = <cfqueryparam value="#arguments.themeAlias#" cfsqltype="cf_sql_varchar">
			</cfquery>

		<!---Return it--->
		<cfreturn Data[1]["KendoTheme"]>
			
	</cffunction>
			
	<cffunction name="getTheme" access="public" returntype="array" output="false" hint="Returns theme data by the theme id, theme name, or the kendo theme">
		<cfargument name="themeId" type="string" required="false" default="">

		<cfargument name="themeAlias" type="string" required="false" default="">
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var getBlogNameFont = "">
		<cfset var getMenuFont = "">
		<cfset var i = "">
		<cfset var Data = []> 
			
		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				ThemeId as ThemeId,
				ThemeName as Theme,
				ThemeGenre as ThemeGenre,
				UseTheme as UseTheme,
				SelectedTheme as SelectedTheme,
				KendoThemeRef.KendoThemeId as KendoThemeId,
				KendoThemeRef.KendoTheme as KendoTheme,
				KendoThemeRef.KendoCommonCssFileLocation as KendoCommonCssFileLocation,
				KendoThemeRef.KendoThemeCssFileLocation as KendoThemeCssFileLocation,
				KendoThemeRef.KendoThemeMobileCssFileLocation as KendoThemeMobileCssFileLocation,
				KendoThemeRef.DarkTheme as DarkTheme,
				ThemeSettingRef.ThemeSettingId as ThemeSettingId,
				ThemeSettingRef.Breakpoint as Breakpoint,
				0 as ModernThemeStyle,
				ThemeSettingRef.FontRef.FontId as FontId,
				ThemeSettingRef.FontRef.Font as Font,
				ThemeSettingRef.FontRef.FontType as FontType,
				ThemeSettingRef.FontSize as FontSize,
				ThemeSettingRef.FontSizeMobile as FontSizeMobile,
				ThemeSettingRef.ContentWidth as ContentWidth,
				ThemeSettingRef.MainContainerWidth as MainContainerWidth,
				ThemeSettingRef.SideBarContainerWidth as SideBarContainerWidth,
				ThemeSettingRef.SiteOpacity as SiteOpacity,
				ThemeSettingRef.WebPImagesIncluded as WebPImagesIncluded,
				ThemeSettingRef.CustomHeaderHtml as CustomHeaderHtml,
				ThemeSettingRef.CustomHeaderHtmlApplyAcrossThemes as CustomHeaderHtmlApplyAcrossThemes,
				ThemeSettingRef.FavIconHtml as FavIconHtml,
				ThemeSettingRef.FavIconHtmlApplyAcrossThemes as FavIconHtmlApplyAcrossThemes,
				ThemeSettingRef.IncludeBackgroundImages as IncludeBackgroundImages,
				ThemeSettingRef.BlogBackgroundImage as BlogBackgroundImage,
				ThemeSettingRef.BlogBackgroundImageMobile as BlogBackgroundImageMobile,
				ThemeSettingRef.BlogBackgroundImageRepeat as BlogBackgroundImageRepeat,
				ThemeSettingRef.BlogBackgroundImagePosition as BlogBackgroundImagePosition,
				ThemeSettingRef.BlogBackgroundColor as BlogBackgroundColor,
				ThemeSettingRef.HeaderBackgroundColor as HeaderBackgroundColor,
				ThemeSettingRef.HeaderBackgroundImage as HeaderBackgroundImage,
				ThemeSettingRef.HeaderBodyDividerImage as HeaderBodyDividerImage,
				ThemeSettingRef.StretchHeaderAcrossPage as StretchHeaderAcrossPage,
				ThemeSettingRef.AlignBlogMenuWithBlogContent as AlignBlogMenuWithBlogContent,
				ThemeSettingRef.TopMenuAlign as TopMenuAlign,
				ThemeSettingRef.MenuFontRef as MenuFontId,
				'' as MenuFont,
				'' as MenuFontType,
				ThemeSettingRef.MenuBackgroundImage as MenuBackgroundImage,
				ThemeSettingRef.CoverKendoMenuWithMenuBackgroundImage as CoverKendoMenuWithMenuBackgroundImage,
				ThemeSettingRef.LogoImageMobile as LogoImageMobile,
				ThemeSettingRef.LogoMobileWidth as LogoMobileWidth,
				ThemeSettingRef.LogoImage as LogoImage,
				ThemeSettingRef.LogoPaddingTop as LogoPaddingTop,
				ThemeSettingRef.LogoPaddingRight as LogoPaddingRight,
				ThemeSettingRef.LogoPaddingLeft as LogoPaddingLeft,
				ThemeSettingRef.LogoPaddingBottom as LogoPaddingBottom,
				ThemeSettingRef.DefaultLogoImageForSocialMediaShare as DefaultLogoImageForSocialMediaShare,
				ThemeSettingRef.BlogNameFontRef as BlogNameFontId,
				'' as BlogNameFont,
				'' as BlogNameFontType,
				ThemeSettingRef.DisplayBlogName as DisplayBlogName,
				ThemeSettingRef.BlogNameTextColor as BlogNameTextColor,
				ThemeSettingRef.BlogNameFontSize as BlogNameFontSize,
				ThemeSettingRef.BlogNameFontSizeMobile as BlogNameFontSizeMobile,
				ThemeSettingRef.FooterImage as FooterImage,
				ThemeSettingRef.TailEndScripts as TailEndScripts,
				ThemeSettingRef.TailEndScriptsApplyAcrossThemes as TailEndScriptsApplyAcrossThemes
			)
			FROM 
				Theme as Theme
			WHERE 0 = 0
		<cfif arguments.themeId neq '' and isSimpleValue(arguments.themeId)>
			AND Theme.ThemeId = #arguments.themeId#
		<cfelseif arguments.themeAlias neq ''>
			AND Theme.ThemeAlias = <cfqueryparam value="#arguments.themeAlias#" cfsqltype="cf_sql_varchar">
		</cfif>
		</cfquery>
			
		<!--- Error handling. Use the delicate arch theme if there is no data --->
		<cfif not arrayLen(Data)>
			<cfquery name="Data" dbtype="hql">
				SELECT new Map (
					ThemeId as ThemeId,
					ThemeName as Theme,
					ThemeGenre as ThemeGenre,
					UseTheme as UseTheme,
					SelectedTheme as SelectedTheme,
					KendoThemeRef.KendoThemeId as KendoThemeId,
					KendoThemeRef.KendoTheme as KendoTheme,
					KendoThemeRef.KendoCommonCssFileLocation as KendoCommonCssFileLocation,
					KendoThemeRef.KendoThemeCssFileLocation as KendoThemeCssFileLocation,
					KendoThemeRef.KendoThemeMobileCssFileLocation as KendoThemeMobileCssFileLocation,
					KendoThemeRef.DarkTheme as DarkTheme,
					ThemeSettingRef.ThemeSettingId as ThemeSettingId,
					ThemeSettingRef.Breakpoint as Breakpoint,
					0 as ModernThemeStyle,
					ThemeSettingRef.FontRef.FontId as FontId,
					ThemeSettingRef.FontRef.Font as Font,
					ThemeSettingRef.FontRef.FontType as FontType,
					ThemeSettingRef.FontSize as FontSize,
					ThemeSettingRef.FontSizeMobile as FontSizeMobile,
					ThemeSettingRef.ContentWidth as ContentWidth,
					ThemeSettingRef.MainContainerWidth as MainContainerWidth,
					ThemeSettingRef.SideBarContainerWidth as SideBarContainerWidth,
					ThemeSettingRef.SiteOpacity as SiteOpacity,
					ThemeSettingRef.WebPImagesIncluded as WebPImagesIncluded,
					ThemeSettingRef.FavIconHtml as FavIconHtml,
					ThemeSettingRef.IncludeBackgroundImages as IncludeBackgroundImages,
					ThemeSettingRef.BlogBackgroundImage as BlogBackgroundImage,
					ThemeSettingRef.BlogBackgroundImageMobile as BlogBackgroundImageMobile,
					ThemeSettingRef.BlogBackgroundImageRepeat as BlogBackgroundImageRepeat,
					ThemeSettingRef.BlogBackgroundImagePosition as BlogBackgroundImagePosition,
					ThemeSettingRef.BlogBackgroundColor as BlogBackgroundColor,
					<!---Fix ThemeSettingRef.HeaderBackgroundColor as HeaderBackgroundColor,--->
					'' as HeaderBackgroundColor,
					ThemeSettingRef.HeaderBackgroundImage as HeaderBackgroundImage,
					ThemeSettingRef.HeaderBodyDividerImage as HeaderBodyDividerImage,
					ThemeSettingRef.StretchHeaderAcrossPage as StretchHeaderAcrossPage,
					ThemeSettingRef.AlignBlogMenuWithBlogContent as AlignBlogMenuWithBlogContent,
					ThemeSettingRef.TopMenuAlign as TopMenuAlign,
					ThemeSettingRef.MenuFontRef as MenuFontId,
					'' as MenuFont,
					'' as MenuFontType,
					ThemeSettingRef.MenuBackgroundImage as MenuBackgroundImage,
					ThemeSettingRef.CoverKendoMenuWithMenuBackgroundImage as CoverKendoMenuWithMenuBackgroundImage,
					ThemeSettingRef.LogoImageMobile as LogoImageMobile,
					ThemeSettingRef.LogoMobileWidth as LogoMobileWidth,
					ThemeSettingRef.LogoImage as LogoImage,
					ThemeSettingRef.LogoPaddingTop as LogoPaddingTop,
					ThemeSettingRef.LogoPaddingRight as LogoPaddingRight,
					ThemeSettingRef.LogoPaddingLeft as LogoPaddingLeft,
					ThemeSettingRef.LogoPaddingBottom as LogoPaddingBottom,
					ThemeSettingRef.DefaultLogoImageForSocialMediaShare as DefaultLogoImageForSocialMediaShare,
					ThemeSettingRef.BlogNameFontRef as BlogNameFontId,
					'' as BlogNameFont,
					'' as BlogNameFontType,
					ThemeSettingRef.DisplayBlogName as DisplayBlogName,
					ThemeSettingRef.BlogNameTextColor as BlogNameTextColor,
					ThemeSettingRef.BlogNameFontSize as BlogNameFontSize,
					ThemeSettingRef.BlogNameFontSizeMobile as BlogNameFontSizeMobile,
					ThemeSettingRef.FooterImage as FooterImage
				)
				FROM 
					Theme as Theme
				WHERE 0 = 0
				AND Theme.ThemeId = 11
			</cfquery>
			
		</cfif>
			
		<!--- We need to extract font information for the blog name and menu fonts. Only do this if there are theme records. --->
		<cfif arrayLen(Data)>
			
			<cfset getMenuFont = application.blog.getFont(fontId=Data[1]["MenuFontId"])>
			<cfif arrayLen(getMenuFont)>
				<!--- Set the value --->
				<cfset Data[1]["MenuFont"] = getMenuFont[1]["Font"]>
				<cfset Data[1]["MenuFontType"] = getMenuFont[1]["FontType"]>
			<cfelse>
				<cfset Data[1]["MenuFont"] = ''>
				<cfset Data[1]["MenuFontType"] = ''>
			</cfif>

			<cfset getBlogNameFont = application.blog.getFont(fontId=Data[1]["BlogNameFontId"])>
			<cfif arrayLen(getBlogNameFont)>
				<!--- Set the value --->
				<cfset Data[1]["BlogNameFont"] = getBlogNameFont[1]["Font"]>
				<cfset Data[1]["BlogNameFontType"] = getBlogNameFont[1]["FontType"]>
			<cfelse>
				<cfset Data[1]["BlogNameFont"] = ''>
				<cfset Data[1]["BlogNameFontType"] = ''>
			</cfif>
		</cfif>
				
		<!--- Loop through the data and set the modern theme style. ORM does not have reliable case statements. --->
		<cfloop from="1" to="#arrayLen(Data)#" index="i">
			<!--- A modern theme has 0 as the breakpoint. --->
			<cfif Data[i]["Breakpoint"] eq 0>
				<cfset Data[i]["ModernThemeStyle"] = 1>
			</cfif>	
		</cfloop>
				
		<!--- The Themes window's preview frame (5.0): the look being edited, laid over the saved one. --->
		<cfif isDefined("url.previewLook")>
			<cfset Data = getThemeEditor().applyDraft(Data)>
		</cfif>
				
		<cfreturn Data>
			
	</cffunction>
				
	<cffunction name="getThemeList" access="public" returntype="string" output="false" 
			hint="Returns a list of themes. Used to validate if the theme is unique when creating a new theme.">
		
		<cfparam name="local.themeList" default="">
		<cfset var Data = []> 
			
		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				ThemeName as Theme
			)
			FROM 
				Theme as Theme
			ORDER BY ThemeName
		</cfquery>
		<!--- Loop through the data and build the list --->
		<cfif arrayLen(Data)>
			<!--- Loop through the array and set the subscribe flag to false.--->
			<cfloop from="1" to="#arrayLen(Data)#" index="i">
				<cfset themeList = listAppend(themeList, Data[i]["Theme"])>
			</cfloop>
		</cfif>
			
		<cfreturn themeList>
			
	</cffunction>
			
	<cffunction name="getKendoThemes" access="public" returntype="array" output="false" hint="Returns the kendo themes">
		<cfargument name="kendoThemeId" type="string" required="false" default="">
		<cfargument name="kendoTheme" type="string" required="false" default="">
		<cfset var Data = []> 
			
		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				KendoThemeId as KendoThemeId,
				KendoTheme.KendoTheme as KendoTheme,
				KendoCommonCssFileLocation as KendoCommonCssFileLocation,
				KendoThemeCssFileLocation as KendoThemeCssFileLocation,
				KendoThemeMobileCssFileLocation as KendoThemeMobileCssFileLocation,
				DarkTheme as DarkTheme
			)
			FROM 
				KendoTheme as KendoTheme
			<!--- Don't get metroblack --->
			WHERE KendoThemeId < 15
		<!--- Validate the kendo theme Id to prevent injection. We cant use binding here due to a CF ORM issue with entity keys. --->
		<cfif arguments.kendoThemeId neq '' and isNumeric(arguments.kendoThemeId) and len(arguments.kendoThemeId) lt 5>
			AND KendoTheme.KendoThemeId = #arguments.kendoThemeId#
		<cfelseif arguments.kendoTheme neq ''>
			AND KendoTheme.KendoTheme = <cfqueryparam value="#arguments.kendoTheme#" cfsqltype="cf_sql_varchar">
		</cfif>
			ORDER BY KendoTheme.KendoTheme
		</cfquery>
			
		<cfreturn Data>
			
	</cffunction>
			
	<cffunction name="getLogoPathByTheme" access="public" returntype="string" output="false" 
			hint="Returns the path of the logo. This is used for branding purposes, such as placing the logo in our correspondence.">
		<cfargument name="themeId" type="string"  default="" required="false" hint="Either the themeId, theme, or kendoTheme is required">
		<cfargument name="themeName" type="string" required="false" default="">
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var Data = "">
		<cfset var logoImage = "">
		<cfset var themeAlias = "">
			
		<!--- First we need to get the theme if it has not been passed --->
		<cfif  arguments.themeId eq '' and arguments.themeName eq ''>
			<cfset themeAlias = application.blog.getSelectedThemeAlias()>
		</cfif>
			
		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				ThemeSettingRef.LogoImage as LogoImage
			)
			FROM 
				Theme as Theme
			WHERE 0 = 0
		<cfif arguments.themeId neq ''>
			AND Theme.ThemeId = <cfqueryparam value="#arguments.themeId#">
		<cfelseif arguments.themeName neq ''>
			AND Theme.ThemeName = <cfqueryparam value="#arguments.themeName#" cfsqltype="cf_sql_varchar">
		<cfelse>
			AND Theme.ThemeAlias = <cfqueryparam value="#themeAlias#" cfsqltype="cf_sql_varchar">
		</cfif>
		</cfquery>
			
		<cfif arrayLen(Data)>
			<cfset logoImage = Data[1]["LogoImage"]>
		<cfelse>
			<cfset logoImage = "">
		</cfif>
		<cfreturn logoImage>
			
	</cffunction>
			
	<cffunction name="getPrimaryColorsByTheme">
		<cfargument name="kendoTheme"  required="true" hint="Pass in the Kendo theme name."/>
		<cfargument name="setting"  required="true" hint="What setting name do you want to see?"/>
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var accentColor = "">
		<cfset var alternateBgColor = "">
		<cfset var baseColor = "">
		<cfset var buttonAccentColor = "">
		<cfset var contentBgColor = "">
		<cfset var contentBorderColor = "">
		<cfset var error = "">
		<cfset var headerBgColor = "">
		<cfset var headerTextColor = "">
		<cfset var hoverBgColor = "">
		<cfset var hoverBorderColor = "">
		<cfset var info = "">
		<cfset var selectedTextColor = "">
		<cfset var success = "">
		<cfset var textColor = "">
		<cfset var warning = "">
		<cfswitch expression="#kendoTheme#">
			<cfcase value="black">
				<cfset buttonAccentColor = "db4240">
				<cfset accentColor = "0066cc">
				<cfset baseColor = "292525">
				<cfset headerBgColor = "292525">
				<cfset headerTextColor = "fff">
				<cfset hoverBgColor = "3d3d3d">
				<cfset hoverBorderColor = "4d4d4d">
				<cfset textColor = "ffffff">
				<cfset selectedTextColor = "ffffff">
				<cfset contentBgColor = "4d4d4d">
				<cfset contentBorderColor = "000">
				<cfset alternateBgColor = "555">
				<cfset error = "db4240">
				<cfset warning = "ffc000">
				<cfset success = "2b893c">
				<cfset info = "0066cc">
			</cfcase>
			<cfcase value="blueOpal">
				<cfset buttonAccentColor = "0066cc">
				<cfset accentColor = "326891">
				<cfset baseColor = "fff">
				<cfset headerBgColor = "E3EFF7">
				<cfset headerTextColor = "000">
				<cfset hoverBgColor = "A1D6F7">
				<cfset hoverBorderColor = "3d3d3d">
				<cfset textColor = "000">
				<cfset selectedTextColor = "fff">
				<cfset contentBgColor = "fff">
				<cfset contentBorderColor = "a3d0e4">
				<cfset alternateBgColor = "e6f2f8">
				<cfset error = "db4240">
				<cfset warning = "ffb400">
				<cfset success = "37b400">
				<cfset info = "0066cc">
			</cfcase>
			<cfcase value="bootstrap">
				<cfset buttonAccentColor = "428bca">
				<cfset accentColor = "428bca">
				<cfset baseColor = "fff">
				<cfset headerBgColor = "f5f5f5">
				<cfset headerTextColor = "333333">
				<cfset hoverBgColor = "ebebeb">
				<cfset hoverBorderColor = "333333">
				<cfset textColor = "333333">
				<cfset selectedTextColor = "fff">
				<cfset contentBgColor = "fff">
				<cfset contentBorderColor = "dfdfdf">
				<cfset alternateBgColor = "f5f5f5">
				<cfset error = "ffe0d9">
				<cfset warning = "fbeed5">
				<cfset success = "eaf7ec">
				<cfset info = "e5f5fa">
			</cfcase>
			<cfcase value="default">
				<cfset buttonAccentColor = "0066cc">
				<cfset accentColor = "f35800"><!--- Contrast issue according to Google Lighthouse --->
				<cfset baseColor = "fff">
				<cfset headerBgColor = "eae8e8">
				<cfset headerTextColor = "000">
				<cfset hoverBgColor = "bcb4b0">
				<cfset hoverBorderColor = "3d3d3d">
				<cfset textColor = "000">
				<cfset selectedTextColor = "fff">
				<cfset contentBgColor = "fff">
				<cfset contentBorderColor = "d5d5d5">
				<cfset alternateBgColor = "f1f1f1">
				<cfset error = "db4240">
				<cfset warning = "ffc000">
				<cfset success = "37b400">
				<cfset info = "0066cc">
			</cfcase>
			<cfcase value="flat">
				<cfset buttonAccentColor = "0066cc">
				<cfset accentColor = "10c4b2"><!--- Contrast issue according to Google Lighthouse --->
				<cfset baseColor = "fff">
				<cfset headerBgColor = "363940">
				<cfset headerTextColor = "fff">
				<cfset hoverBgColor = "2eb3a6">
				<cfset hoverBorderColor = "3d3d3d">
				<cfset textColor = "000">
				<cfset selectedTextColor = "fff">
				<cfset contentBgColor = "fff">
				<cfset contentBorderColor = "fff">
				<cfset alternateBgColor = "f5f5f5">
				<cfset error = "ffdfd7">
				<cfset warning = "fff4d7">
				<cfset success = "eefbf0">
				<cfset info = "e6f9ff">
			</cfcase>
			<cfcase value="highContrast">
				<cfset buttonAccentColor = "0066cc">
				<cfset accentColor = "870074">
				<cfset baseColor = "2B232B">
				<cfset headerBgColor = "2c232b">
				<cfset headerTextColor = "fff">
				<cfset hoverBgColor = "a7008f">
				<cfset hoverBorderColor = "3d3d3d">
				<cfset textColor = "ffffff">
				<cfset selectedTextColor = "fff">
				<cfset contentBgColor = "2c232b">
				<cfset contentBorderColor = "674c63">
				<cfset alternateBgColor = "2c232b">
				<cfset error = "be5138">
				<cfset warning = "e9a71d">
				<cfset success = "2b893c">
				<cfset info = "007da7">
			</cfcase>
			<cfcase value="material">
				<cfset buttonAccentColor = "0066cc">
				<cfset accentColor = "5e6cbf">
				<cfset baseColor = "fff">
				<cfset headerBgColor = "fafafa">
				<cfset headerTextColor = "000">
				<cfset hoverBgColor = "ebebeb">
				<cfset hoverBorderColor = "3d3d3d">
				<cfset textColor = "000">
				<cfset selectedTextColor = "fff">
				<cfset contentBgColor = "fff">
				<cfset contentBorderColor = "e6e6e6">
				<cfset alternateBgColor = "F2F2F1">
				<cfset error = "ffcdd2">
				<cfset warning = "fdefba">
				<cfset success = "c8e6c9">
				<cfset info = "bbdefb">
			</cfcase>
			<cfcase value="materialBlack">
				<cfset buttonAccentColor = "0066cc">
				<cfset accentColor = "3f51b5">
				<cfset baseColor = "363636">
				<cfset headerBgColor = "5a5a5a">
				<cfset headerTextColor = "fff">
				<cfset hoverBgColor = "606060">
				<cfset hoverBorderColor = "3d3d3d">
				<cfset textColor = "fff">
				<cfset selectedTextColor = "fff">
				<cfset contentBgColor = "363636">
				<cfset contentBorderColor = "4d4d4d">
				<cfset alternateBgColor = "5a5a5a">
				<cfset error = "c93b31">
				<cfset warning = "cdaa1d">
				<cfset success = "429246">
				<cfset info = "207ec8">
			</cfcase>
			<cfcase value="metro">
				<cfset buttonAccentColor = "0066cc">
				<cfset accentColor = "7ea700">
				<cfset baseColor = "fff">
				<cfset headerBgColor = "fff">
				<cfset headerTextColor = "000">
				<cfset hoverBgColor = "8ebc00">
				<cfset hoverBorderColor = "3d3d3d">
				<cfset textColor = "000">
				<cfset selectedTextColor = "fff">
				<cfset contentBgColor = "fff">
				<cfset contentBorderColor = "dbdbdb">
				<cfset alternateBgColor = "f5f5f5">
				<cfset error = "ffb8a9">
				<cfset warning = "ffe44d">
				<cfset success = "ddffd0">
				<cfset info = "d0f8ff">
			</cfcase>
			<cfcase value="moonlight">
				<cfset buttonAccentColor = "0066cc">
				<cfset accentColor = "f4af03">
				<cfset baseColor = "424550">
				<cfset headerBgColor = "1f2a35">
				<cfset headerTextColor = "fff">
				<cfset hoverBgColor = "62656F">
				<cfset hoverBorderColor = "3d3d3d">
				<cfset textColor = "fff">

				<cfset selectedTextColor = "000">
				<cfset contentBgColor = "484c58">
				<cfset contentBorderColor = "232d36">
				<cfset alternateBgColor = "484c58">
				<cfset error = "be5138">
				<cfset warning = "ea9d07">
				<cfset success = "2b893c">
				<cfset info = "0c779b">
			</cfcase>
			<cfcase value="nova">
				<cfset buttonAccentColor = "e51a5f">
				<cfset accentColor = "de0010"><!---ff5763--->
				<cfset baseColor = "fafafa">
				<cfset headerBgColor = "fafafa">
				<cfset headerTextColor = "000">
				<cfset hoverBgColor = "f5f6f6">
				<cfset hoverBorderColor = "FAFAFA">
				<cfset textColor = "000">
				<cfset selectedTextColor = "fff">
				<cfset contentBgColor = "fff">
				<cfset contentBorderColor = "FAFAFA">
				<cfset alternateBgColor = "fafafa">
				<cfset error = "ffbfc4">
				<cfset warning = "ffecc7">
				<cfset success = "a5d6a7">
				<cfset info = "80deea">
			</cfcase>
			<cfcase value="office365">
				<cfset buttonAccentColor = "0066cc">
				<cfset accentColor = "005b9d">
				<cfset baseColor = "fff">
				<cfset headerBgColor = "fff">
				<cfset headerTextColor = "000">
				<cfset hoverBgColor = "f4f4f4">
				<cfset hoverBorderColor = "c9c9c9">
				<cfset textColor = "000">
				<cfset selectedTextColor = "fff">
				<cfset contentBgColor = "fff">
				<cfset contentBorderColor = "ffff0">
				<cfset alternateBgColor = "fff">
				<cfset error = "fccbc7">
				<cfset warning = "fff19d">
				<cfset success = "cbe9cc">
				<cfset info = "bbd9f7">
			</cfcase>
			<cfcase value="silver">
				<cfset buttonAccentColor = "0066cc">
				<cfset accentColor = "1777b4"><!--- Darkened 1984c8 by 10% for Google Lighthouse score --->
				<cfset baseColor = "fff">
				<cfset headerBgColor = "f3f3f4">
				<cfset headerTextColor = "000">
				<cfset hoverBgColor = "b6bdca">
				<cfset hoverBorderColor = "F6F6F6">
				<cfset textColor = "000">
				<cfset selectedTextColor = "fff">
				<cfset contentBgColor = "fff">
				<cfset contentBorderColor = "dedee0">
				<cfset alternateBgColor = "fbfbfb">
				<cfset error = "d92800">
				<cfset warning = "ff9800">
				<cfset success = "3ea44e">
				<cfset info = "2498bc">
			</cfcase>
			<cfcase value="uniform">
				<cfset buttonAccentColor = "0066cc">
				<cfset accentColor = "747474">
				<cfset baseColor = "fff">
				<cfset headerBgColor = "f5f5f5">
				<cfset headerTextColor = "000">
				<cfset hoverBgColor = "F6F6F6">
				<cfset hoverBorderColor = "F6F6F6">
				<cfset textColor = "000">
				<cfset selectedTextColor = "FFF">
				<cfset contentBgColor = "fff">
				<cfset contentBorderColor = "dedee0">
				<cfset alternateBgColor = "f5f5f5">
				<cfset error = "d92800">
				<cfset warning = "ff9800">
				<cfset success = "3ea44e">
				<cfset info = "2498bc">
			</cfcase>
			<cfdefaultcase>
				<cfset buttonAccentColor = "0066cc">
				<cfset accentColor = "f35800"><!--- Contrast issue according to Google Lighthouse --->
				<cfset baseColor = "fff">
				<cfset headerBgColor = "eae8e8">
				<cfset headerTextColor = "000">
				<cfset hoverBgColor = "bcb4b0">
				<cfset hoverBorderColor = "3d3d3d">
				<cfset textColor = "000">
				<cfset selectedTextColor = "fff">
				<cfset contentBgColor = "fff">
				<cfset contentBorderColor = "d5d5d5">
				<cfset alternateBgColor = "f1f1f1">
				<cfset error = "db4240">
				<cfset warning = "ffc000">
				<cfset success = "37b400">
				<cfset info = "0066cc">
			</cfdefaultcase>
		</cfswitch>
		<!--- Return the setting that was requested --->
		<!--- The setting is one of the variables set above (unscoped: the local scope on BoxLang, variables on Adobe ColdFusion and Lucee). No evaluate() (2026-11-01). --->
		<cfreturn structKeyExists(local, arguments.setting) ? local[arguments.setting] : variables[arguments.setting]>
	</cffunction>

	<!--- 2026-10-01: complementary/rotated-hue color helpers, for seeding the fallback CSS gradients
	(Image.cfc's generateHeroArt()/generateAnimationDefault()) off the live Kendo theme's own accentColor instead of
	a fixed hardcoded palette unrelated to the theme. Both go through java.awt.Color's RGBtoHSB/HSBtoRGB static
	methods - Lucee/CF run on the JVM, so this needs no external color library, just RGB -> HSB -> rotate hue ->
	RGB back. --->
	<cffunction name="getComplementaryColor" access="public" returntype="string" output="false"
			hint="Returns the complementary color (180 degrees opposite on the color wheel) of a hex color, via java.awt.Color - no external library needed on the JVM.">
		<cfargument name="hexColor" type="string" required="true" hint="6-digit hex, no leading ##, e.g. '326891' - same convention getPrimaryColorsByTheme() already returns.">
		<cfset var javaColor = createObject("java", "java.awt.Color")>
		<cfset var rgb = javaColor.decode("##" & arguments.hexColor)>
		<cfset var hsb = javaColor.RGBtoHSB(rgb.getRed(), rgb.getGreen(), rgb.getBlue(), javaCast("null", ""))>
		<!--- CFML's mod operator truncates both operands to integers before computing - fine for whole numbers,
		but it silently collapses every fractional hue (0.0-1.0) to 0 here, which made every rotated color come
		out identical during live testing. int() truncation is a safe floor for a non-negative value, so
		subtracting it is a correct floating-point-safe "mod 1". --->
		<cfset var rotatedHue = hsb[1] + 0.5>
		<cfset rotatedHue = rotatedHue - int(rotatedHue)>
		<cfset var complementRgb = javaColor.HSBtoRGB(javaCast("float", rotatedHue), hsb[2], hsb[3])>
		<cfreturn right("000000" & formatBaseN(bitAnd(complementRgb, 16777215), 16), 6)>
	</cffunction>

	<cffunction name="getRotatedThemeColors" access="public" returntype="array" output="false"
			hint="Returns 'count' colors evenly spaced around the color wheel, starting from the theme's own accentColor (getPrimaryColorsByTheme) - same java.awt.Color HSB approach as getComplementaryColor(), generalized to any rotation step. Used to seed the fallback-gradient palette so generated art stays on-theme, keyed deterministically off postId the same way the palette it replaces already was.">
		<cfargument name="kendoTheme" type="string" required="true">
		<cfargument name="count" type="numeric" required="false" default="8">
		<cfset var baseColor = getPrimaryColorsByTheme(kendoTheme=arguments.kendoTheme, setting="accentColor")>
		<cfset var javaColor = createObject("java", "java.awt.Color")>
		<cfset var rgb = javaColor.decode("##" & baseColor)>
		<cfset var hsb = javaColor.RGBtoHSB(rgb.getRed(), rgb.getGreen(), rgb.getBlue(), javaCast("null", ""))>
		<cfset var colors = []>
		<cfset var i = 0>
		<cfset var thisRgb = 0>
		<cfset var rotatedHue = 0>
		<cfloop from="0" to="#arguments.count - 1#" index="i">
			<!--- Same floating-point-safe "mod 1" as getComplementaryColor() above - CFML's mod operator
			truncates to integers and silently collapses every fractional hue to 0. --->
			<cfset rotatedHue = hsb[1] + (i / arguments.count)>
			<cfset rotatedHue = rotatedHue - int(rotatedHue)>
			<cfset thisRgb = javaColor.HSBtoRGB(javaCast("float", rotatedHue), hsb[2], hsb[3])>
			<cfset arrayAppend(colors, right("000000" & formatBaseN(bitAnd(thisRgb, 16777215), 16), 6))>
		</cfloop>
		<cfreturn colors>
	</cffunction>

	<cffunction name="saveTheme" access="public" returntype="string" output="false"
			hint="Updates the theme database">
		<cfargument name="themeId" type="string"  default="" required="false" hint="Either the themeId, theme, or kendoTheme is required">
		<cfargument name="kendoThemeId" type="string" required="false" default="" >
		<cfargument name="theme" type="string" required="false" default="">
		<!--- The following 3 args are checkboxes --->
		<cfargument name="useTheme" type="string" required="false" default="">
		<cfargument name="selectedTheme" type="string" required="false" default="">
		<cfargument name="darkTheme" type="string" required="false" default="">
		<!--- Kendo Theme settings --->
		<cfargument name="kendoCommonCssFileLocation" type="string" required="false" default="">
		<cfargument name="kendoThemeCssFileLocation" type="string" required="false" default="">
		<cfargument name="kendoThemeMobileCssFileLocation" type="string" required="false" default="">
		<!--- Fonts --->
		<cfargument name="fontId" type="string" required="false" default="">
		<cfargument name="menuFontId" type="string" required="false" default="">
		<cfargument name="blogNameFontId" type="string" required="false" default="">
		<!--- Container dimensions --->
		<cfargument name="contentWidth" type="string" required="false" default="">
		<cfargument name="mainContainerWidth" type="string" required="false" default="">
		<cfargument name="sideBarContainerWidth" type="string" required="false" default="">
		<!--- Backgrounds --->
		<cfargument name="includeBackgroundImages" type="string" required="false" default="">
		<cfargument name="blogBackgroundImage" type="string" required="false" default="">
		<cfargument name="blogBackgroundImageMobile" type="string" required="false" default="">
		<cfargument name="blogBackgroundImageRepeat" type="string" required="false" default="">
		<cfargument name="blogBackgroundImagePosition" type="string" required="false" default="">
		<cfargument name="siteOpacity" type="string" required="false" default="">
		<!--- Header --->
		<cfargument name="stretchHeaderAcrossPage" type="string" required="false" default="">
		<cfargument name="headerBackgroundImage" type="string" required="false" default="">
		<cfargument name="headerBodyDividerImage" type="string" required="false" default="">
		<!--- Title ---> 
		<cfargument name="blogNameTextColor" type="string" required="false" default="">
		<cfargument name="blogNameFontSize" type="string" required="false" default="">
		<cfargument name="blogNameFontSizeMobile" type="string" required="false" default="">
		<!--- Menu --->
		<cfargument name="alignBlogMenuWithBlogContent" type="string" required="false" default="">
		<cfargument name="topMenuAlign" type="string" required="false" default="">
		<cfargument name="menuBackgroundImage" type="string" required="false" default="">
		<cfargument name="coverKendoMenuWithMenuBackgroundImage" type="string" required="false" default="">
		<!--- Responsive breakpoint --->
		<cfargument name="breakpoint" type="string" required="false" default="">
		<!--- Logos --->
		<cfargument name="logoImage" type="string" required="false" default="">
		<cfargument name="logoImageMobile" type="string" required="false" default="">
		<cfargument name="logoMobileWidth" type="string" required="false" default="">
		<cfargument name="logoPaddingTop" type="string" required="false" default="">
		<cfargument name="logoPaddingRight" type="string" required="false" default="">
		<cfargument name="logoPaddingLeft" type="string" required="false" default="">
		<cfargument name="logoPaddingBottom" type="string" required="false" default="">
		<cfargument name="defaultLogoImageForSocialMediaShare" type="string" required="false" default="">
		<!--- Footer --->
		<cfargument name="footerImage" type="string" required="false" default="">
		
		<cftransaction>
			
			<!--- First, if a theme was selected, deselect any other selected themes. There can only be on selected theme. --->
			<cfif len(arguments.selectedTheme)>
				<cfquery name="selectNoTheme" dbtype="hql">
					UPDATE Theme
					SET SelectedTheme = ''
					WHERE SelectedTheme = 1
				</cfquery>
			</cfif>
			
			<!---Updating current theme records --->
			<cfif len(arguments.themeId)>
				<!--- Load the theme entity --->
				<cfset ThemeDbObj = entityLoadByPK("Theme", arguments.themeId)>
				<!--- Load the Kendo Theme entity ---> 
				<cfif len(arguments.kendoThemeId)>
					<!--- Change the Kendo theme ref column if the kendoThemeId was send in --->
					<!--- 5.0 (2026-10-20): this was "setKendoThemeRef = arguments.kendoThemeId", an assignment rather than a call, so a new
					Kendo theme was never saved. --->
					<cfset ThemeDbObj.setKendoThemeRef(entityLoadByPK("KendoTheme", arguments.kendoThemeId))>					
				</cfif>
				<!--- And load the KendoTheme entity. Note: the getKendoThemeRef() will retrive the KendoTheme object, and the getKendoThemeId() is a method in this object to get its Id. --->
				<cfset KendoThemeDbObj = entityLoadByPK("KendoTheme", ThemeDbObj.getKendoThemeRef().getKendoThemeId())>
				<!--- The ThemeSetting entity has a one to one relationship with the Theme table. Note: the getThemeSettingRef() will get the ThemeSettingObject, and the getThemeSettingId() will retrieve the ThemeSettingId. --->
				<cfset ThemeSettingDbObj = entityLoadByPK("ThemeSetting", ThemeDbObj.getThemeSettingRef().getThemeSettingId())>
					
			<!--- Create a new theme from an existing theme.--->
			<cfelse>
				
				<!--- Create a new theme entity --->
				<cfset ThemeDbObj = entityNew("Theme")>
				<!--- Load the Kendo theme entity --->
				<cfset KendoThemeDbObj = entityLoadByPK("KendoTheme", arguments.kendoThemeId)>
				<!--- Set the Kendo theme ref in the Theme table --->
				<cfset ThemeDbObj.setKendoThemeRef(KendoThemeDbObj)>
				<!--- Create a new theme setting entity. The ThemeSetting entity has a one to one relationship with the Theme table. --->
				<cfset ThemeSettingDbObj = entityNew("ThemeSetting")>
				<!--- Set the theme setting reference in the Theme table --->
				<cfset ThemeDbObj.setThemeSettingRef(ThemeSettingDbObj)>
				<!--- And finally, load the blog entity. This is not functional at the moment to have several blogs on a site, but the logic is in the database. --->
				<cfset BlogDbObj = entityLoadByPk("Blog", 1)>
				<!--- Set the blog ref the Theme table --->
				<cfset ThemeDbObj.setBlogRef(BlogDbObj)>
					
			</cfif>

			<!--- Set the data --->
			<cfif len(arguments.theme)>
				<cfset ThemeDbObj.setThemeName(arguments.theme)>
				<cfset ThemeDbObj.setThemeAlias(makeAlias(arguments.theme))>
			</cfif>
			<!--- Theme table properties --->
			<cfif len(arguments.useTheme)>
				<cfset ThemeDbObj.setUseTheme(true)>
			</cfif>
			<cfif len(arguments.selectedTheme)>
				<!--- Select the theme. --->
				<cfset ThemeDbObj.setSelectedTheme(true)>
			</cfif>
			<cfset ThemeDbObj.setDate(blogNow())>
			<!--- Kendo Theme settings --->
			<cfif len(arguments.kendoCommonCssFileLocation)>
				<cfset KendoThemeDbObj.setKendoCommonCssFileLocation(arguments.kendoCommonCssFileLocation)>
			</cfif>
			<cfif len(arguments.kendoThemeCssFileLocation)>
				<cfset KendoThemeDbObj.setKendoThemeCssFileLocation(arguments.kendoThemeCssFileLocation)>
			</cfif>
			<cfif len(arguments.kendoThemeMobileCssFileLocation)>
				<cfset KendoThemeDbObj.setKendoThemeMobileCssFileLocation(arguments.kendoThemeMobileCssFileLocation)>
			</cfif>
			<cfif len(arguments.darkTheme)>
				<cfset KendoThemeDbObj.setDarkTheme(arguments.darkTheme)>
			</cfif>
			<!--- Responsive breakpoint --->
			<cfif len(arguments.breakpoint)>
				<cfset ThemeSettingDbObj.setBreakpoint(arguments.breakpoint)>
			</cfif>
			<!--- Fonts --->
			<cfif len(arguments.fontId)>
				<!--- Load the font entity. This only needs to be done for the fontId. The other font properties (menuFontId and blogNameFontId) do not need the objects loaded. --->
				<cfset FontDbObj = entityLoadByPk("Font", arguments.fontId)>
				<cfset ThemeSettingDbObj.setFontRef(FontDbObj)>
			</cfif>
			<cfif len(arguments.menuFontId)>
				<cfset ThemeSettingDbObj.setMenuFontRef(arguments.menuFontId)>
			</cfif>
			<cfif len(arguments.blogNameFontId)>
				<cfset ThemeSettingDbObj.setBlogNameFontRef(arguments.blogNameFontId)>
			</cfif>
			<!--- Container dimensions --->
			<cfif len(arguments.contentWidth)>
				<cfset ThemeSettingDbObj.setContentWidth(arguments.contentWidth)>
			</cfif>
			<cfif len(arguments.mainContainerWidth)>
				<cfset ThemeSettingDbObj.setMainContainerWidth(arguments.mainContainerWidth)>
			</cfif>
			<cfif len(arguments.sideBarContainerWidth)>
				<cfset ThemeSettingDbObj.setSideBarContainerWidth(arguments.sideBarContainerWidth)>
			</cfif>
			<!--- Backgrounds --->
			<cfif len(arguments.includeBackgroundImages)>
				<cfset ThemeSettingDbObj.setIncludeBackgroundImages(arguments.includeBackgroundImages)>
			</cfif>
			<cfif len(arguments.blogBackgroundImage)>
				<cfset ThemeSettingDbObj.setBlogBackgroundImage(arguments.blogBackgroundImage)>
			</cfif>
			<cfif len(arguments.blogBackgroundImageMobile)>
				<cfset ThemeSettingDbObj.setBlogBackgroundImageMobile(arguments.blogBackgroundImageMobile)>
			</cfif>
			<cfif len(arguments.blogBackgroundImageRepeat)>
				<cfset ThemeSettingDbObj.setBlogBackgroundImageRepeat(arguments.blogBackgroundImageRepeat)>
			</cfif>
			<cfif len(arguments.blogBackgroundImagePosition)>
				<cfset ThemeSettingDbObj.setBlogBackgroundImagePosition(arguments.blogBackgroundImagePosition)>
			</cfif>
			<cfif len(arguments.siteOpacity)>
				<cfset ThemeSettingDbObj.setSiteOpacity(arguments.siteOpacity)>
			</cfif>
			<!--- Header --->
			<cfif len(arguments.stretchHeaderAcrossPage)>
				<cfset ThemeSettingDbObj.setStretchHeaderAcrossPage(arguments.stretchHeaderAcrossPage)>
			</cfif>
			<cfif len(arguments.headerBackgroundImage)>
				<cfset ThemeSettingDbObj.setHeaderBackgroundImage(arguments.headerBackgroundImage)>
			</cfif>
			<cfif len(arguments.headerBodyDividerImage)>
				<cfset ThemeSettingDbObj.setHeaderBodyDividerImage(arguments.headerBodyDividerImage)>
			</cfif>
			<!--- Title --->
			<cfif len(arguments.blogNameTextColor)>
				<cfset ThemeSettingDbObj.setBlogNameTextColor(arguments.blogNameTextColor)>
			</cfif>
			<cfif len(arguments.blogNameFontSize)>
				<cfset ThemeSettingDbObj.setBlogNameFontSize(arguments.blogNameFontSize)>
			</cfif>
			<cfif len(arguments.blogNameFontSizeMobile)>
				<cfset ThemeSettingDbObj.setBlogNameFontSizeMobile(arguments.blogNameFontSizeMobile)>
			</cfif>
			<!--- Menu --->
			<cfif len(arguments.alignBlogMenuWithBlogContent)>
				<cfset ThemeSettingDbObj.setAlignBlogMenuWithBlogContent(arguments.alignBlogMenuWithBlogContent)>
			</cfif>
			<cfif len(arguments.topMenuAlign)>
				<cfset ThemeSettingDbObj.setTopMenuAlign(arguments.topMenuAlign)>
			</cfif>
			<cfif len(arguments.menuBackgroundImage)>
				<cfset ThemeSettingDbObj.setMenuBackgroundImage(arguments.menuBackgroundImage)>
			</cfif>
			<cfif len(arguments.coverKendoMenuWithMenuBackgroundImage)>
				<cfset ThemeSettingDbObj.setCoverKendoMenuWithMenuBackgroundImage(arguments.coverKendoMenuWithMenuBackgroundImage)>
			</cfif>
			<!--- Logos --->
			<cfif len(arguments.logoImage)>
				<cfset ThemeSettingDbObj.setLogoImage(arguments.logoImage)>
			</cfif>
			<cfif len(arguments.logoImageMobile)>
				<cfset ThemeSettingDbObj.setLogoImageMobile(arguments.logoImageMobile)>
			</cfif>
			<cfif len(arguments.logoMobileWidth)>
				<cfset ThemeSettingDbObj.setLogoMobileWidth(arguments.logoMobileWidth)>
			</cfif>
			<cfif len(arguments.logoPaddingTop)>
				<cfset ThemeSettingDbObj.setLogoPaddingTop(arguments.logoPaddingTop)>
			</cfif>
			<cfif len(arguments.logoPaddingRight)>
				<cfset ThemeSettingDbObj.setLogoPaddingRight(arguments.logoPaddingRight)>
			</cfif>
			<cfif len(arguments.logoPaddingLeft)>
				<cfset ThemeSettingDbObj.setLogoPaddingLeft(arguments.logoPaddingLeft)>
			</cfif>
			<cfif len(arguments.logoPaddingBottom)>
				<cfset ThemeSettingDbObj.setLogoPaddingBottom(arguments.logoPaddingBottom)>
			</cfif>
			<cfif len(arguments.defaultLogoImageForSocialMediaShare)>
				<cfset ThemeSettingDbObj.setDefaultLogoImageForSocialMediaShare(arguments.defaultLogoImageForSocialMediaShare)>
			</cfif>
			<!--- Footer Image --->
			<cfif len(arguments.footerImage)>
				<cfset ThemeSettingDbObj.setFooterImage(arguments.footerImage)>
			</cfif>
			<cfset ThemeSettingDbObj.setDate(blogNow())>
			<!--- Save it --->
			<cfif isDefined("KendoThemeDbObj")>
				<cfset EntitySave(KendoThemeDbObj)>
			</cfif>
			<cfset EntitySave(ThemeSettingDbObj)>
			<cfset EntitySave(ThemeDbObj)>
		</cftransaction>
				
		<!--- Refresh the Galaxie Cache post objects --->
		<cfset flushGalaxieCache(type='theme', themeId='#arguments.themeId#')>
		
		<!--- Return the id --->
		<cfreturn ThemeDbObj.getThemeId()>
			
	</cffunction>
			
	<cffunction name="saveThemeSettingImage" access="public" returntype="numeric"
		hint="Sets one of a theme's pictures to a web address (a picture set by its URL in the image uploader, window 35). imageType is the theme setting's name - blogBackgroundImage, blogBackgroundImageMobile, headerBackgroundImage, headerBodyDividerImage, menuBackgroundImage, logoImage, logoImageMobile, footerImage or defaultLogoImageForSocialMediaShare. 5.0 (2026-10-19): this took (themeId, image), loaded the theme setting by the theme's id and compared the image to itself, so it never saved anything; it now saves through saveTheme, like an uploaded picture.">
		<cfargument name="themeId" type="numeric" required="true">
		<cfargument name="imageType" type="string" required="true">
		<cfargument name="externalUrl" type="string" required="true">
		<cfset var args = { themeId = arguments.themeId }>
		<cfif not listFindNoCase("blogBackgroundImage,blogBackgroundImageMobile,headerBackgroundImage,headerBodyDividerImage,menuBackgroundImage,logoImage,logoImageMobile,footerImage,defaultLogoImageForSocialMediaShare", arguments.imageType)>
			<cfthrow type="GalaxieBlog.Theme" message="A theme has no picture called '#arguments.imageType#'.">
		</cfif>
		<cfset args[arguments.imageType] = trim(arguments.externalUrl)>
		<cfreturn this.saveTheme(argumentCollection = args)>
	</cffunction>
		
				
	<!--- //************************************************************************************************************
			Fonts
	//**************************************************************************************************************--->
			
	<cffunction name="getDefaultFontId" access="public" returntype="numeric" 
		hint="Gets the fontId of the Arial font, for now...">		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var getDefaultFont = "">
	
		
		<cfquery name="getDefaultFont" dbtype="hql">
			SELECT new Map (
				FontId as FontId
			)
			FROM 
				Font as Font
			WHERE 
				Font.Font = <cfqueryparam value="Arial" cfsqltype="cf_sql_varchar">
		</cfquery>
			
		<cfif arrayLen(getDefaultFont)>
			<cfreturn getDefaultFont[1]["FontId"]>
		<cfelse>
			<cfreturn 0>
		</cfif>
	</cffunction>
					
	<cffunction name="fontExists" access="public" returntype="numeric" hint="returns a zero  or the fontId">	
		<cfargument name="font" required="yes" type="string">
		<cfargument name="fileName" required="yes" type="string">
		
		<cfquery name="getFontId" dbtype="hql">
			SELECT new Map (
				FontId as FontId
			)
			FROM 
				Font as Font
			WHERE 
				Font.Font = <cfqueryparam value="#trim(font)#" cfsqltype="cf_sql_varchar">
				OR Font.FileName = <cfqueryparam value="#trim(arguments.fileName)#" cfsqltype="cf_sql_varchar">
		</cfquery>
			
		<cfif arrayLen(getFontId)>
			<cfreturn getFontId[1]["FontId"]>
		<cfelse>
			<cfreturn 0>
		</cfif>
	</cffunction>
				
	<cffunction name="getThemeFonts" access="public" returntype="array" 
			hint="This function finds all of the fonts associated with a given theme or fonts that are marked as being used and returns the font data in a query">
		<cfargument name="themeId" required="true" type="numeric" />
		<cfargument name="selfHosted" required="false" type="boolean" default="true" />
		<cfargument name="includeWebSafeFonts" required="false" type="boolean" default="true" />
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var blogFontId = "">
		<cfset var fontId = "">
		<cfset var fontIdList = "">
		<cfset var getThemeFonts = "">
		<cfset var i = "">
		<cfset var menuFontId = "">
		
		<cfset var Data = []>
		
		<cfif isNumeric(arguments.themeId)>
			<cfquery name="getThemeFonts" dbtype="hql">
				SELECT new Map (
					ThemeSettingRef.FontRef.FontId as FontId,
					ThemeSettingRef.MenuFontRef as MenuFontId,
					ThemeSettingRef.BlogNameFontRef as BlogNameFontId
				)
				FROM 
					Theme as Theme
				WHERE 0 = 0
				AND Theme.ThemeId = #arguments.themeId#
			</cfquery>

			<cfparam name="fontIdList" default="">
			<!--- Loop through the dataset and build a list of fontIds --->
			<cfif arrayLen(getThemeFonts)>
				<cfloop from="1" to="#arrayLen(getThemeFonts)#" index="i">
					<!--- Note: the fonts may be defined so extra logic is required --->
					<cfif getThemeFonts[i]["FontId"]>
						<cfset fontId = getThemeFonts[i]["FontId"]>
					<cfelse>
						<cfset fontId = getDefaultFontId()><!---Arial--->
					</cfif>
					<cfif getThemeFonts[i]["MenuFontId"]>
						<cfset menuFontId = getThemeFonts[i]["MenuFontId"]>
					<cfelse>
						<cfset menuFontId = getDefaultFontId()><!---Arial--->
					</cfif>
					<cfif getThemeFonts[i]["BlogNameFontId"]>
						<cfset blogFontId = getThemeFonts[i]["BlogNameFontId"]>
					<cfelse>
						<cfset blogFontId = getDefaultFontId()><!---Arial--->
					</cfif>

					<cfif len(fontId)>
						<cfset fontIdList = listAppend(fontIdList, fontId)>
					</cfif>
					<cfif len(menuFontId)>
						<cfset fontIdList = listAppend(fontIdList, menuFontId)>
					</cfif>
					<cfif len(blogFontId)>
						<cfset fontIdList = listAppend(fontIdList, blogFontId)>
					</cfif>
				</cfloop>
				<!--- Remove the dups in the list --->
				<cfset fontIdList = listRemoveDuplicates(fontIdList)>

				<!--- Query the fonts.--->
				<cfquery name="Data" dbtype="hql">
					SELECT new Map (
						FontId as FontId, 
						Font.Font as Font, 
						FontAlias as FontAlias,
						FontWeight as FontWeight,
						Font.Font as FontFace,
						Italic as Italic,
						FileName as FileName,
						SelfHosted as SelfHosted,
						FontType as FontType, 
						WebSafeFont as WebSafeFont, 
						WebSafeFallback as WebSafeFallback,
						GoogleFont as GoogleFont, 
						Woff as Woff, 
						Woff2 as Woff2, 
						UseFont as UseFont
					)
					FROM 
						Font as Font
				<cfif arguments.selfHosted>
					WHERE (FontId IN (#fontIdList#) OR (UseFont = <cfqueryparam value="1" cfsqltype="bit">))
					AND SelfHosted = <cfqueryparam value="1" cfsqltype="bit">
					AND FileName <> ''
				<cfelse>
					WHERE (FontId IN (#fontIdList#))
				</cfif>
				<cfif arguments.includeWebSafeFonts>
					OR WebSafeFont = <cfqueryparam value="1" cfsqltype="bit">
				</cfif>
					ORDER BY Font.Font
				</cfquery>
			</cfif><!---<cfif arrayLen(getThemeFonts)>--->
		</cfif><!---<cfif isNumeric(arguments.themeId)>--->
		
		<cfreturn Data>
	</cffunction>
					
	<cffunction name="getFont" access="public" returntype="array">
		<cfargument name="fontId" required="false" default="" />
		<cfargument name="font" required="false" default="" />
		<cfargument name="fontAlias" required="false" default="" />
		<cfargument name="fontWeight" required="false" default="" />
		<cfargument name="italic" required="false" default="" />
		<cfargument name="fontType" required="false" default="" />
		<cfargument name="fileName" required="false" default="" />
		<cfargument name="webSafeFont" required="false" default="" hint="Certain fonts, such as Arial, are standard across platforms and do not need to be loaded." />
		<cfargument name="googleFont" required="false" default="" hint="Is this a google font? This blog can have many google fonts." />
		<cfargument name="SelfHosted" required="false" default="" hint="Is this font hosted on the server? Note: this is not used yet." />
		<cfargument name="useFont" required="false" default="" hint="Determines whether this font will be loaded on the page."/>
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var i = "">
		<cfset var Data = []>
			
		<cfquery name="Data" dbtype="hql">
			SELECT DISTINCT new Map (
				FontId as FontId, 
				Font.Font as Font, 
				'' as FontFace,
				FontAlias as FontAlias,
				FontWeight as FontWeight,
				Italic as Italic,
				FileName as FileName,
				Woff as Woff,
				Woff2 as Woff2,
				SelfHosted as SelfHosted,
				FontType as FontType, 

				WebSafeFont as WebSafeFont, 
				GoogleFont as GoogleFont, 
				UseFont as UseFont
			)
			FROM 
				Font as Font
			WHERE 0=0
			<cfif arguments.fontId neq ''>
				AND FontId = <cfqueryparam value="#arguments.fontId#" cfsqltype="cf_sql_integer">
			</cfif>
			<cfif arguments.font neq ''>
				AND Font.Font LIKE <cfqueryparam value="%#arguments.font#%" cfsqltype="cf_sql_varchar">
			</cfif>
			<cfif arguments.fontAlias neq ''>
				AND FontAlias =  <cfqueryparam value="#arguments.fontAlias#" cfsqltype="cf_sql_varchar">
			</cfif>
			<cfif arguments.fontWeight neq ''>
				AND FontWeight =  <cfqueryparam value="#arguments.fontWeight#" cfsqltype="cf_sql_varchar">
			</cfif>
			<cfif arguments.italic neq ''>
				AND Italic =  <cfqueryparam value="#arguments.italic#" cfsqltype="cf_sql_bit">
			</cfif>
			<cfif arguments.fontType neq ''>
				AND FontType =  <cfqueryparam value="#arguments.fontType#" cfsqltype="cf_sql_varchar">
			</cfif>
			<cfif arguments.fileName neq ''>
				AND FileName LIKE <cfqueryparam value="%#arguments.fileName#%" cfsqltype="cf_sql_varchar">
			</cfif>
			<cfif arguments.selfHosted neq ''>
				AND SelfHosted = <cfqueryparam value="#arguments.selfHosted#" cfsqltype="cf_sql_varchar">
			</cfif>
			<cfif arguments.webSafeFont neq ''>
				AND WebSafeFont = <cfqueryparam value="#arguments.webSafeFont#" cfsqltype="cf_sql_bit">
			</cfif>
			<cfif arguments.googleFont neq ''>
				AND GoogleFont =  <cfqueryparam value="#arguments.googleFont#" cfsqltype="cf_sql_bit">
			</cfif>
			<cfif arguments.useFont neq ''>
				AND UseFont = <cfqueryparam value="#arguments.useFont#" cfsqltype="cf_sql_bit">
			</cfif>
			ORDER BY Font.Font
		</cfquery>
				
		<!--- Loop through this again and set the font face. This is determined if the font is self hosted and if it is a websafe font. --->
		<cfloop from="1" to="#arrayLen(Data)#" index="i">
			<cftry>
				<cfif Data[i]["WebSafeFont"]>
					<cfset Data[i]["FontFace"] = Data[i]["Font"]>
				<cfelseif Data[i]["SelfHosted"]>
					<cfset Data[i]["FontFace"] = Data[i]["FileName"]>
				</cfif>
				<cfcatch type="any">
					<!--- Do nothing --->
				</cfcatch>
			</cftry>
		</cfloop>
		
		<cfreturn Data>
	</cffunction>
				
	<cffunction name="insertFontRecord" access="public" returnType="string" output="false"
			hint="Inserts a font database record after a file upload">
		<cfargument name="fileName" type="string" required="true">
		<!--- Optional args --->
		<cfargument name="woff" type="boolean" default="false" required="false">
		<cfargument name="woff2" type="boolean" default="false" required="false">
		<cfargument name="webSafeFont" type="boolean" default="false" required="false">
		<cfargument name="googleFont" type="boolean" default="false" required="false">
		<cfargument name="selfHosted" type="boolean" default="false" required="false">
		<cfargument name="useFont" type="boolean" default="false" required="false">
			
		<!--- We don't want to save the extension in the file name. We will determine it dyncamically based upon the woff and woff2 columns in the font table. --->
			
		<!--- I am receiving the following error: identifier of an instance of Font was altered from 533 to 534 --->
		<cfset fileNameWithoutExtension = trim(listGetAt(fileName, 1, '.'))>
		
		<!--- Check to see if the entity exists before loading the entity. --->
		<cfquery name="Data" dbtype="hql">
			SELECT DISTINCT new Map (
				FontId as FontId
			)
			FROM 
				Font as Font
			WHERE FileName = <cfqueryparam value="#fileNameWithoutExtension#" cfsqltype="cf_sql_varchar">
		</cfquery>
			
		<!--- Instantiate the font object --->
		<cfif not arrayLen(Data)>
			<cftransaction>
				<cfset FontDbObj = entityNew("Font")>
				<cfset FontDbObj.setFileName(fileNameWithoutExtension)>
				<!--- Insert the woff and woff2 records if true --->
				<cfif arguments.woff>
					<cfset FontDbObj.setWoff(arguments.woff)>
				</cfif>
				<cfif arguments.woff2>
					<cfset FontDbObj.setWoff2(arguments.woff2)>
				</cfif>
				<cfset FontDbObj.setWebSafeFont(0)>
				<cfset FontDbObj.setSelfHosted(1)>
				<cfset FontDbObj.setDate(application.blog.blogNow())>
				<!--- Save the media entity. --->
				<cfset EntitySave(FontDbObj)>

			</cftransaction>
		</cfif>
				
		<cfset thisFontId = FontDbObj.getFontId()>

		<!--- And return the fontId --->
		<cfreturn thisFontId>
	
	</cffunction>
					
	<cffunction name="updateFontRecordAfterUpload" access="public" returnType="string" output="false"
			hint="Inserts a font database record after a file upload">
		<cfargument name="fontId" type="string" required="true">
		<!--- Optional args --->
		<cfargument name="woff" type="boolean" default="false" required="false">
		<cfargument name="woff2" type="boolean" default="false" required="false">
		
		<!--- Update the font record and update the woff and woff2 columns --->
		<!--- Load the entity --->
		<cftransaction>
			<cfset FontDbObj = entityLoadByPK("Font", arguments.fontId)>
			<!--- Set the values. The only values that we are concerned here are the woff and woff2 values. Only set the values if the current record is true, otherwise we will overwrite the first record. --->
			<cfif woff>
				<cfset FontDbObj.setWoff(woff)>
			</cfif>
			<cfif woff2>
				<cfset FontDbObj.setWoff2(woff2)>
			</cfif>
		
			<!--- Save the media entity. --->
			<cfset EntitySave(FontDbObj)>
			<cfset ormFlush()>
		</cftransaction>
			
		<cfreturn fontId>
	</cffunction>
				
	<cffunction name="saveFont" access="public" returnType="string" output="false"
			hint="Updates a font in the database">
		<cfargument name="fontId" type="numeric" required="true">
		<!--- Optional args --->
		<cfargument name="fileName" type="string" default="" required="false">
		<cfargument name="font" type="string" default="" required="false">
		<cfargument name="fontAlias" type="string" default="" required="false">
		<cfargument name="fontWeight" type="string" default="" required="false">
		<cfargument name="italic" type="boolean" default="false" required="false">
		<cfargument name="fontType" type="string" default="" required="false">
		<cfargument name="webSafeFont" type="string" default="" required="false">
		<cfargument name="googleFont" type="string" default="" required="false">
		<cfargument name="selfHosted" type="string" default="" required="false">
		<cfargument name="useFont" type="string" default="" required="false"> 


			
		<cfparam name="fontAlias" type="string" default="">
			
		<!--- Create an alias --->
		<cfif len(arguments.font)>
			<cfset fontAlias = application.blog.makeAlias(arguments.font)>
		</cfif>
			
		<cftransaction>
				
			<!--- ************************* Save the data into the database ************************* --->
			<!--- Instantiate the font object --->
			<cfset FontDbObj = entityLoadByPK("Font", arguments.fontId)>
			<cfif isDefined("FontDbObj")>
				<!--- Set the values --->
				<!--- Only what was sent (2026-12-02): the Fonts grid doesn't send the name, and saving a row there emptied it. --->
				<cfif arguments.font neq ''>
					<cfset FontDbObj.setFont(arguments.font)>
				</cfif>
				<cfif arguments.fileName neq ''>
					<cfset FontDbObj.setFileName(arguments.fileName)>
				</cfif>
				<cfif arguments.webSafeFont neq ''>
					<cfset FontDbObj.setWebSafeFont(arguments.webSafeFont)>
				</cfif>
				<cfif fontAlias neq ''>
					<cfset FontDbObj.setFontAlias(fontAlias)>
				</cfif>
				<cfif arguments.fontWeight neq ''>
					<cfset FontDbObj.setFontWeight(arguments.fontWeight)>
				</cfif>
				<cfif arguments.italic neq ''>
					<cfset FontDbObj.setItalic(arguments.italic)>
				</cfif>
				<cfif arguments.fontType neq ''>
					<cfset FontDbObj.setFontType(arguments.fontType)>
				</cfif>
				<cfif arguments.selfHosted neq ''>
					<cfset FontDbObj.setSelfHosted(arguments.selfHosted)>
				</cfif>
				<cfif arguments.useFont neq ''>
					<cfset FontDbObj.setUseFont(arguments.useFont)>
				</cfif>
				<cfset FontDbObj.setDate(application.blog.blogNow())>
				<!--- Save the media entity. --->
				<cfset EntitySave(FontDbObj)>
			</cfif>
			
		</cftransaction>

		<!--- And return the fontId --->
		<cfreturn arguments.fontId>
	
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
			
	<!--- //************************************************************************************************************
			Categories
	//**************************************************************************************************************--->

	<cffunction name="getCategory" access="public" returnType="array" output="false" 
			hint="Returns an array containing the category name and alias for a specific blog entry. This is used in coreLogic.cfm, blogContentHtml.cfm, adminInterface.cfm, parsesses.cfm and xmlpc.cfm along with other places.">
		<!--- All of the types are strings as empty strings are passed in --->
		<cfargument name="categoryId" type="string" default="" required="false">
		<cfargument name="parentCategoryId" type="string" default="" required="false">
		<cfargument name="categoryUuid" type="string" default="" required="false">
		<cfargument name="category" type="string" default="" required="false">
		<cfargument name="categoryAlias" type="string" default="" required="false">
		<cfset var Data = "[]">
			
		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				Category.CategoryId as CategoryId,
				Category.ParentCategoryRef as ParentCategoryRef,
				Category.CategorySubLevel as CategorySubLevel,
				Category.Category as Category, 
				Category.Category as CategoryDesc, 
				Category.CategoryAlias as CategoryAlias,
				Category.CategoryUuid as CategoryUuid
			)
			FROM Category as Category
			WHERE 0=0
			<cfif len(arguments.categoryId)>
				AND CategoryId = <cfqueryparam value="#arguments.categoryId#" cfsqltype="cf_sql_integer">
			</cfif>
			<cfif len(arguments.categoryUuid)>
				AND CategoryUuid = <cfqueryparam value="#arguments.categoryUuid#" cfsqltype="cf_sql_varchar" maxlength="75">
			</cfif>
			<cfif len(arguments.category)>
				AND Category.Category = <cfqueryparam value="#arguments.category#" cfsqltype="cf_sql_varchar" maxlength="125">
			</cfif>
			<cfif len(arguments.categoryAlias)>
				AND CategoryAlias = <cfqueryparam value="#arguments.categoryAlias#" cfsqltype="cf_sql_varchar" maxlength="75">
			</cfif>
			<cfif len(arguments.parentCategoryId)>
				AND ParentCategoryRef = <cfqueryparam value="#arguments.parentCategoryId#" cfsqltype="cf_sql_integer">
			</cfif>
				AND BlogRef = #application.BlogDbObj.getBlogId()#
		</cfquery>
		
		<cfreturn Data>

	</cffunction>
			
	<cffunction name="getCategories" access="public" returnType="array" output="false" 
			hint="Returns a query containing all of the categories as well as their count for a specified blog. This is uses in the search.cfm, searchResults.cfm, ProxyController.cfc, adminInterface.cfm xmlrpc.cfm and blogContentHtml.cfm templates">
		
		<cfargument name="parentCategory" type="boolean" default="false" required="false">
		<cfargument name="childCategory" type="boolean" default="false" required="false">
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var categoryId = "">
		<cfset var getAllCategoryPostCounts = "">
		<cfset var i = "">
		<cfset var postCount = "">
		<cfset var postCountByCategoryId = "">
		
		<cfset var getCategories = []>
		<cfset var getTotal = "">

		<cfquery name="getCategories" dbtype="hql">
			SELECT new Map (
				Category.CategoryId as CategoryId,
				Category.ParentCategoryRef as ParentCategoryRef,
				Category.CategoryUuid as CategoryUuid,
				Category.Category as Category,
				Category.CategoryAlias as CategoryAlias,
				'' as PostCount
			)
			FROM  
				Category as Category
			WHERE 
				0=0
			<cfif arguments.parentCategory>
				AND ParentCategoryRef = 0
			</cfif>
			<cfif arguments.childCategory>
				AND ParentCategoryRef > 0 
			</cfif>
				AND Category.BlogRef = #application.BlogDbObj.getBlogId()#	
			ORDER BY Category.Category
		</cfquery>
		<!---<cfdump var="#getCategories#">--->

		<!--- Get the post count for every category in a single query instead of running one query per category in a loop. Originally this ran a separate HQL query per category (an N+1 pattern) from within a loop - since this function is called on essentially every page view (via topMenuHtml.cfm), that meant many small queries per request hammering the Post/PostCategoryLookup/Category tables, which showed up in production as SQL Server deadlocks (org.hibernate.exception.LockAcquisitionException) under concurrent traffic. Getting every count in one round trip removes that contention. --->
		<cfif arrayLen(getCategories)>

			<cfquery name="getAllCategoryPostCounts" dbtype="hql">
				SELECT new Map (
					Category.CategoryId as CategoryId,
					count(Post.PostId) as PostCount
				)
				FROM
					PostCategoryLookup as PostCategoryLookup
					JOIN PostCategoryLookup.CategoryRef as Category
					JOIN PostCategoryLookup.PostRef as Post
				WHERE
					Released = 1
					AND Post.Remove = <cfqueryparam value="0" cfsqltype="cf_sql_bit">
					AND Post.BlogRef = #application.BlogDbObj.getBlogId()#
					AND Category.BlogRef = #application.BlogDbObj.getBlogId()#
				GROUP BY
					Category.CategoryId
			</cfquery>

			<!--- Build a CategoryId -> PostCount lookup so every category can be populated in a single pass. --->
			<cfset postCountByCategoryId = structNew()>
			<cfloop from="1" to="#arrayLen(getAllCategoryPostCounts)#" index="i">
				<cfset postCountByCategoryId[getAllCategoryPostCounts[i]["CategoryId"]] = getAllCategoryPostCounts[i]["PostCount"]>
			</cfloop>

			<cfloop from="1" to="#arrayLen(getCategories)#" index="i">

				<cfset categoryId = getCategories[i]["CategoryId"]>

				<!--- Set the post count --->
				<cfif structKeyExists(postCountByCategoryId, categoryId) and isNumeric(postCountByCategoryId[categoryId])>
					<cfset postCount = postCountByCategoryId[categoryId]>
				<cfelse>
					<cfset postCount = 0>
				</cfif>

				<!--- Modify the array values and add the post count --->
				<cfset getCategories[i]["PostCount"] = postCount>
			</cfloop>
		</cfif><!---<cfif arrayLen(getCategories)>--->

		<cfreturn getCategories>
		
	</cffunction>
			
	<cffunction name="getCategoriesForGrid" access="public" returnType="array" output="false" 
			hint="Returns a query containing all of the categories as well as their count for a specified blog. This is used in ProxyController.cfc and the categories grid">
		<cfargument name="category" type="string" required="false" default="">
		<cfargument name="alias" type="string" required="false" default="">
		<cfargument name="date" type="string" required="false" default="">
			
		<cfset var getCategories = []>
		<cfset var getTotal = "">

		<!--- Note: caching may no longer be necessary here as the new ORM logic should fix some of the performance issues of the original ad-hoc BlogCfc query. --->
		<cfif structKeyExists(variables, "categoryCache") and arguments.usecache>
			<cfreturn variables.categoryCache>
		</cfif>

		<cfquery name="getCategories" dbtype="hql">
			SELECT new Map (
				Category.CategoryId as CategoryId,
				Category.CategoryUuid as CategoryUuid,
				Category.Category as Category,
				Category.CategoryAlias as CategoryAlias,
				'' as PostCount,
				Category.Date as Date
			)
			FROM  
				Category as Category
			WHERE 
				0=0
			<cfif arguments.category neq ''>
				AND Category.Category LIKE <cfqueryparam value="%#arguments.category#%">
			</cfif>
			<cfif arguments.alias neq ''>
				AND Category.CategoryAlias LIKE <cfqueryparam value="%#arguments.alias#%">
			</cfif>
			<cfif arguments.date neq ''>
				AND Category.Date LIKE <cfqueryparam value="%#arguments.date#%">
			</cfif>
				AND Category.BlogRef = #application.BlogDbObj.getBlogId()#	
				ORDER BY Category.Category
		</cfquery>
		<!---<cfdump var="#getCategories#">--->

		<!--- Get the post count for every category in a single query instead of running one query per category in a loop (see getCategories() above, which had the identical N+1 pattern and was fixed for the same reason - production SQL Server deadlocks under concurrent traffic). This grid is admin-only/lower-traffic than getCategories(), but it's the same defect so it's fixed the same way. --->
		<cfif arrayLen(getCategories)>

			<cfquery name="getAllCategoryPostCounts" dbtype="hql">
				SELECT new Map (
					Category.CategoryId as CategoryId,
					count(Post.PostId) as PostCount
				)
				FROM
					PostCategoryLookup as PostCategoryLookup
					JOIN PostCategoryLookup.CategoryRef as Category
					JOIN PostCategoryLookup.PostRef as Post
				WHERE
					Released = 1
					AND Post.BlogRef = #application.BlogDbObj.getBlogId()#
					AND Category.BlogRef = #application.BlogDbObj.getBlogId()#
				GROUP BY
					Category.CategoryId
			</cfquery>

			<!--- Build a CategoryId -> PostCount lookup so every category can be populated in a single pass. --->
			<cfset postCountByCategoryId = structNew()>
			<cfloop from="1" to="#arrayLen(getAllCategoryPostCounts)#" index="i">
				<cfset postCountByCategoryId[getAllCategoryPostCounts[i]["CategoryId"]] = getAllCategoryPostCounts[i]["PostCount"]>
			</cfloop>

			<cfloop from="1" to="#arrayLen(getCategories)#" index="i">

				<cfset categoryId = getCategories[i]["CategoryId"]>

				<!--- Set the post count --->
				<cfif structKeyExists(postCountByCategoryId, categoryId)>
					<cfset postCount = postCountByCategoryId[categoryId]>
				<cfelse>
					<cfset postCount = 0>
				</cfif>
				<!--- postCount: <cfoutput>#postCount#</cfoutput> --->

				<!--- Modify the array values and add the post count --->
				<cfset getCategories[i]["PostCount"] = postCount>
			</cfloop>
		</cfif><!---<cfif arrayLen(getCategories)>--->

		<cfreturn getCategories>
		
	</cffunction>

	<cffunction name="getCategoriesForPost" access="public" returnType="array" output="false" 
			hint="Returns a array containing all of the categories for a specific blog entry. Used in the adminInterface.cfm and xmlrpc.cfm templates">
		<cfargument name="postId" type="numeric" required="true">
			
		<cfset var Data = "[]">

		<cfif not postExists(arguments.postId) and !isNumeric(arguments.postId)>
			<cfset variables.utils.throw("'#arguments.postId#' does not exist.")>
		</cfif>

		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				Category.CategoryId as CategoryId,
				Category.ParentCategoryRef as ParentCategoryRef,
				Category.CategoryUuid as CategoryUuid, 
				Category.Category as Category
			)
			FROM 
				PostCategoryLookup as PostCategoryLookup,
				Category as Category
			WHERE 
				PostCategoryLookup.CategoryRef = Category.CategoryId
				AND PostCategoryLookup.PostRef = #arguments.postId#		
		</cfquery>

		<cfreturn Data>

	</cffunction>
			
	<cffunction name="getCategoriesByPostId" access="public" returntype="array" output="false"
		hint="Returns the categories for a given post id. Used in the blogContentHtml.cfm and Blog.cfc templates">	
		<cfargument name="postId" type="numeric" required="true">
			
		<cfset var Data = "[]">
			
		<cfif isNumeric(postId)>
			<!--- Get the categories. --->
			<cfquery name="Data" dbtype="hql">
				SELECT new Map (
					Category.CategoryId as CategoryId,
					Category.ParentCategoryRef as ParentCategoryRef,
					Category.CategorySubLevel as CategorySubLevel,
					Category.CategoryUuid as CategoryUuid, 
					Category.Category as Category
				)
				FROM 
					PostCategoryLookup as PostCategoryLookup,
					Category as Category
				WHERE 
					PostCategoryLookup.CategoryRef = Category.CategoryId
					<!--- Pass in the PostId --->
					AND PostCategoryLookup.PostRef = #arguments.postId#
			</cfquery>
		</cfif><!---<cfif isNumeric(postId)>--->
			
		<cfreturn Data>
			
	</cffunction>
			
	<cffunction name="getCategoryIdByCategoryAlias" access="public" returnType="string" output="false" 
			hint="Returns the categoryId, if it exists, using the category alias. This is used on the RSS feed when an alias is used in the catId URL">
		<cfargument name="categoryAlias" type="string" required="true">
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var Data = "">
			
		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				Category.CategoryId as CategoryId
			)
			FROM Category as Category
			WHERE 0=0
				AND CategoryAlias = <cfqueryparam value="#arguments.categoryAlias#" cfsqltype="cf_sql_varchar" maxlength="75">
				AND BlogRef = #application.BlogDbObj.getBlogId()#
		</cfquery>
		<cfif arrayLen(Data)>
			<cfreturn Data[1]["CategoryId"]>
		<cfelse>
			<cfreturn 0>
		</cfif>

	</cffunction>
		
	<!--- //******************************************************************************************************************
				Page Collections - a themed index linking out to two or more Pages (e.g. a Portfolio). Membership is
				decided from the Page side (see PageCollectionMemberLookup, managed via raw SQL rather than an ORM
				many-to-many - Post's own Categories/Tags many-to-many properties are inverse=true on both sides and
				silently do not persist through entity setters in this codebase). See [[front-page-page-groups-design-rethink]].
	//********************************************************************************************************************--->

	<cffunction name="savePageCollection" access="public" returnType="numeric" output="false"
			hint="Creates a new Page Collection (pageCollectionId=0) or updates an existing one's basic fields.">
		<cfargument name="pageCollectionId" type="numeric" required="false" default="0">
		<cfargument name="title" type="string" required="true">
		<cfargument name="description" type="string" required="false" default="">
		<cfargument name="heroImageUrl" type="string" required="false" hint="Omit to keep the current value - hero images are saved by savePageCollectionHeroImage, so callers that only edit other fields must not overwrite it.">
		<cfargument name="externalUrl" type="string" required="false" default="" hint="When set, this Collection is a pure cross-link - see PageCollection.cfc's own comment on ExternalUrl.">
		<cfargument name="menuOrder" type="string" required="false" default="" hint="Position in the top menu's collections menu. Blank keeps the current value.">
		<cfargument name="showInMenu" type="string" required="false" default="" hint="2026-10-10: true/false - list this collection in the top menu's collections menu. Blank keeps the current value.">
		<cfset var pc = "">
		<cftransaction>
			<cfif arguments.pageCollectionId eq 0>
				<cfset pc = entityNew("PageCollection")>
				<cfset pc.setBlogRef(application.BlogDbObj)>
				<!--- Never an alias a page or another collection already has (2026-12-08, see makeUniqueAlias). --->
				<cfset pc.setCollectionAlias(makeUniqueAlias(makeAlias(arguments.title), "collection"))>
				<cfset pc.setThemeRef(0)>
				<cfset pc.setCreated(now())>
				<!--- Never NULL: getAllPageCollections reads it, and on Lucee a NULL leaves the key out of its row (2026-12-08). --->
				<cfset pc.setHeroImageUrl("")>
			<cfelse>
				<cfset pc = entityLoadByPK("PageCollection", arguments.pageCollectionId)>
			</cfif>
			<cfset pc.setTitle(arguments.title)>
			<cfset pc.setDescription(arguments.description)>
			<cfif isDefined("arguments.heroImageUrl")>
				<cfset pc.setHeroImageUrl(arguments.heroImageUrl)>
			</cfif>
			<cfset pc.setExternalUrl(arguments.externalUrl)>
			<cfif len(arguments.menuOrder)><cfset pc.setMenuOrder(val(arguments.menuOrder))></cfif>
			<cfif isBoolean(arguments.showInMenu)><cfset pc.setShowInMenu(arguments.showInMenu ? true : false)></cfif>
			<cfset EntitySave(pc)>
		</cftransaction>
		<cfset flushGalaxieCache('pageCollection')>
		<cfreturn pc.getPageCollectionId()>
	</cffunction>

	<!---//************************************************************************************************
			Top menu (2026-10-10, 4.8): the owner's own links in the Menu dropdown, the collections menu and its
			label, and the label of the single dropdown that combines Categories and Collections on phones. Used by
			includes/templates/content/header/navigationMenu.cfm and the admin site's Configure Menu window.
	//**************************************************************************************************--->

	<cffunction name="getMenuLinks" access="public" returnType="array" output="false"
			hint="The blog owner's own Menu links, in order: an array of {menuLinkId, label, linkUrl, newWindow}.">
		<cfset var links = []>
		<cfset var rows = ormExecuteQuery("FROM MenuLink WHERE BlogRef = :blogId ORDER BY SortOrder ASC, MenuLinkId ASC", { blogId = application.BlogDbObj.getBlogId() })>
		<cfset var row = "">
		<cfloop array="#rows#" index="row">
			<cfset arrayAppend(links, {
				menuLinkId: row.getMenuLinkId(),
				label: isNull(row.getLabel()) ? "" : row.getLabel(),
				linkUrl: isNull(row.getLinkUrl()) ? "" : row.getLinkUrl(),
				newWindow: (not isNull(row.getNewWindow()) and isBoolean(row.getNewWindow()) and row.getNewWindow())
			})>
		</cfloop>
		<cfreturn links>
	</cffunction>

	<cffunction name="getMenuLabels" access="public" returnType="struct" output="false"
			hint="The two top menu labels, with their defaults filled in: {collections ('Collections'), mobile ('Explore')}, and combined: true when Categories and the collections menu are one menu on computers too (Configure Menu, 2026-10-24).">
		<cfset var labels = { collections: "Collections", mobile: "Explore", combined: false }>
		<!--- A blog setting (application.events, as the Site Wizard's footer choice), not a column, so no database change. --->
		<cfif structKeyExists(application, "events")>
			<cfset labels.combined = application.events.getSetting(0, "menuCombined", "") eq "1">
		</cfif>
		<!--- isNull() first: on a row from before these columns existed the getter returns null, and on Lucee assigning
		null to a variable leaves it undefined. --->
		<cfif not isNull(application.BlogOptionDbObj.getCollectionsMenuLabel()) and len(trim(application.BlogOptionDbObj.getCollectionsMenuLabel()))>
			<cfset labels.collections = trim(application.BlogOptionDbObj.getCollectionsMenuLabel())>
		</cfif>
		<cfif not isNull(application.BlogOptionDbObj.getMobileMenuLabel()) and len(trim(application.BlogOptionDbObj.getMobileMenuLabel()))>
			<cfset labels.mobile = trim(application.BlogOptionDbObj.getMobileMenuLabel())>
		</cfif>
		<cfreturn labels>
	</cffunction>

	<cffunction name="getMenuCollections" access="public" returnType="array" output="false"
			hint="The Page Collections to list in the top menu: marked Show in Menu and live (enough member pages to have a working address), in Menu Order then title.">
		<cfset var menuCollections = []>
		<cfset var oneCollection = "">
		<cfloop array="#getAllPageCollections()#" index="oneCollection">
			<cfif oneCollection.showInMenu and oneCollection.visible>
				<cfset arrayAppend(menuCollections, oneCollection)>
			</cfif>
		</cfloop>
		<cfreturn menuCollections>
	</cffunction>

	<cffunction name="isSafeMenuLinkUrl" access="public" returnType="boolean" output="false"
			hint="A Menu link may be a web address (http/https), an address on this site (starting with /), or an email link (mailto:). Anything else - javascript: in particular - is refused.">
		<cfargument name="linkUrl" type="string" required="true">
		<cfreturn reFindNoCase("^(https?://|/|mailto:)", trim(arguments.linkUrl)) eq 1>
	</cffunction>

	<cffunction name="saveMenuSettings" access="public" returnType="struct" output="false"
			hint="Saves the Configure Menu window: replaces the owner's Menu links (in the given order) and saves the two labels. Returns {success, errorMessage}.">
		<cfargument name="links" type="array" required="true" hint="Array of structs: {label, linkUrl, newWindow}, in display order.">
		<cfargument name="collectionsMenuLabel" type="string" required="false" default="">
		<cfargument name="mobileMenuLabel" type="string" required="false" default="">
		<cfset var result = { success: false, errorMessage: "" }>
		<cfset var oneLink = "">
		<cfset var newLink = "">
		<cfset var position = 0>
		<cfset var freshBlogOption = "">
		<!--- Check everything before changing anything. --->
		<cfloop array="#arguments.links#" index="oneLink">
			<cfif not structKeyExists(oneLink, "label") or not len(trim(oneLink.label)) or not structKeyExists(oneLink, "linkUrl") or not len(trim(oneLink.linkUrl))>
				<cfset result.errorMessage = "Every link needs both a label and an address.">
				<cfreturn result>
			</cfif>
			<cfif not isSafeMenuLinkUrl(oneLink.linkUrl)>
				<cfset result.errorMessage = "The address for """ & oneLink.label & """ must start with http://, https://, / or mailto:.">
				<cfreturn result>
			</cfif>
		</cfloop>
		<cftransaction>
			<cfset ormExecuteQuery("DELETE FROM MenuLink WHERE BlogRef = :blogId", { blogId = application.BlogDbObj.getBlogId() })>
			<cfloop array="#arguments.links#" index="oneLink">
				<cfset position = position + 1>
				<cfset newLink = entityNew("MenuLink")>
				<cfset newLink.setBlogRef(application.BlogDbObj.getBlogId())>
				<cfset newLink.setLabel(left(trim(oneLink.label), 125))>
				<cfset newLink.setLinkUrl(left(trim(oneLink.linkUrl), 500))>
				<cfset newLink.setNewWindow(structKeyExists(oneLink, "newWindow") and isBoolean(oneLink.newWindow) and oneLink.newWindow)>
				<cfset newLink.setSortOrder(position)>
				<cfset newLink.setDate(blogNow())>
				<cfset EntitySave(newLink)>
			</cfloop>
			<cfset freshBlogOption = entityLoadByPK("BlogOption", application.BlogOptionDbObj.getBlogOptionId())>
			<cfset freshBlogOption.setCollectionsMenuLabel(left(trim(arguments.collectionsMenuLabel), 50))>
			<cfset freshBlogOption.setMobileMenuLabel(left(trim(arguments.mobileMenuLabel), 50))>
			<cfset EntitySave(freshBlogOption)>
		</cftransaction>
		<!--- Refresh the shared copy, same as saveHomepageSettings, then rebuild every cached menu. --->
		<cfset application.BlogOptionDbObj = entityLoadByPK("BlogOption", application.BlogOptionDbObj.getBlogOptionId())>
		<cfset flushGalaxieCache('menu')>
		<cfset result.success = true>
		<cfreturn result>
	</cffunction>

	<cffunction name="deletePageCollection" access="public" returnType="boolean" output="false"
			hint="Deletes a Page Collection and its membership links. Member pages themselves are not affected.">
		<cfargument name="pageCollectionId" type="numeric" required="true">
		<cfset var pc = entityLoadByPK("PageCollection", arguments.pageCollectionId)>
		<cfif not isObject(pc)>
			<cfreturn false>
		</cfif>
		<cftransaction>
			<cfquery datasource="#application.dsn#">
				DELETE FROM PageCollectionMemberLookup
				WHERE PageCollectionRef = <cfqueryparam value="#arguments.pageCollectionId#" cfsqltype="cf_sql_integer">
			</cfquery>
			<cfset EntityDelete(pc)>
		</cftransaction>
		<cfset flushGalaxieCache('pageCollection')>
		<cfreturn true>
	</cffunction>

	<cffunction name="getPageCollectionMemberCount" access="public" returnType="numeric" output="false"
			hint="How many Pages currently belong to this Collection.">
		<cfargument name="pageCollectionId" type="numeric" required="true">
		<cfset var Data = "">
		<cfquery name="Data" datasource="#application.dsn#">
			SELECT COUNT(*) AS MemberCount
			FROM PageCollectionMemberLookup
			WHERE PageCollectionRef = <cfqueryparam value="#arguments.pageCollectionId#" cfsqltype="cf_sql_integer">
		</cfquery>
		<cfreturn val(Data.MemberCount)>
	</cffunction>

	<cffunction name="getPageCollectionRequiredMinimum" access="public" returnType="numeric" output="false"
			hint="How many member pages a Collection needs before it's visible/usable. Normally 2 (stops a Collection being used as a disguised single-page icon) - but only 1 for a cross-link Collection (ExternalUrl set), since that rationale doesn't apply to a deliberate external pointer.">
		<cfargument name="pageCollectionId" type="numeric" required="true">
		<cfset var pc = entityLoadByPK("PageCollection", arguments.pageCollectionId)>
		<cfif isObject(pc) and len(pc.getExternalUrl())>
			<cfreturn 1>
		</cfif>
		<cfreturn 2>
	</cffunction>

	<cffunction name="isPageCollectionVisible" access="public" returnType="boolean" output="false"
			hint="A Collection only gets a working URL / is selectable in Configure Homepage once it has enough members - see getPageCollectionRequiredMinimum().">
		<cfargument name="pageCollectionId" type="numeric" required="true">
		<cfreturn getPageCollectionMemberCount(arguments.pageCollectionId) gte getPageCollectionRequiredMinimum(arguments.pageCollectionId)>
	</cffunction>

	<cffunction name="getAllPageCollections" access="public" returnType="array" output="false"
			hint="Every Page Collection for this blog, with member count and visibility computed, alphabetical by Title.">
		<cfset var Data = []>
		<cfset var result = []>
		<cfset var i = 0>
		<cfset var oneMemberCount = 0>
		<cfset var oneRequiredMinimum = 2>
		<cfset var oneNeeded = 0>
		<!--- 2026-10-10: try with the 4.8 ShowInMenu column first. If the database doesn't have it yet (the new code was
		uploaded before the ORM restart that adds it), run the same query without it rather than failing - this function
		feeds the top menu on every page, so a failure here took down the whole site on gregoryalexander.com. --->
		<cftry>
			<cfquery name="Data" dbtype="hql">
				SELECT new Map (
					PageCollectionId as PageCollectionId,
					Title as Title,
					Description as Description,
					COALESCE(HeroImageUrl, '') as HeroImageUrl,
					COALESCE(HeroGradient, '') as HeroGradient,
					COALESCE(HeroOverlayText, '') as HeroOverlayText,
					COALESCE(HeroOverlayTextColor, '') as HeroOverlayTextColor,
					COALESCE(CollectionAlias, '') as CollectionAlias,
					ThemeRef as ThemeRef,
					ExternalUrl as ExternalUrl,
					COALESCE(MenuOrder, 0) as MenuOrder,
					<!--- CASE rather than the bare column - rows from before this column existed are NULL, and Lucee with
					MySQL hands back true/false where Adobe ColdFusion gives 1/0. This is a plain 1 or 0 on both. --->
					CASE WHEN ShowInMenu = 1 THEN 1 ELSE 0 END as ShowInMenu
				)
				FROM PageCollection
				WHERE BlogRef = #application.BlogDbObj.getBlogId()#
				ORDER BY COALESCE(MenuOrder, 0) ASC, Title ASC
			</cfquery>
			<cfcatch type="any">
				<cfquery name="Data" dbtype="hql">
					SELECT new Map (
						PageCollectionId as PageCollectionId,
						Title as Title,
						Description as Description,
						COALESCE(HeroImageUrl, '') as HeroImageUrl,
						COALESCE(HeroGradient, '') as HeroGradient,
						COALESCE(HeroOverlayText, '') as HeroOverlayText,
						COALESCE(HeroOverlayTextColor, '') as HeroOverlayTextColor,
						COALESCE(CollectionAlias, '') as CollectionAlias,
						ThemeRef as ThemeRef,
						ExternalUrl as ExternalUrl,
						COALESCE(MenuOrder, 0) as MenuOrder
					)
					FROM PageCollection
					WHERE BlogRef = #application.BlogDbObj.getBlogId()#
					ORDER BY COALESCE(MenuOrder, 0) ASC, Title ASC
				</cfquery>
			</cfcatch>
		</cftry>
		<cfloop from="1" to="#arrayLen(Data)#" index="i">
			<cfset oneMemberCount = getPageCollectionMemberCount(Data[i]["PageCollectionId"])>
			<cfset oneRequiredMinimum = len(Data[i]["ExternalUrl"]) ? 1 : 2>
			<cfset oneNeeded = oneRequiredMinimum - oneMemberCount>
			<!--- HeroGradient/HeroOverlayText/HeroOverlayTextColor are newly added columns - any pre-existing row
			still has a true SQL NULL for them until explicitly saved once. On Lucee, a null scalar in a HQL
			"SELECT new Map(...)" projection is left out of the resulting java.util.HashMap entirely (not present
			with a null value). On Adobe ColdFusion, projecting a column that is NULL on every returned row throws
			java.lang.NullPointerException: types[i] is null at query execution time (Hibernate can't infer a type
			with no non-null sample) - the COALESCE(..., '') above avoids this on both engines, same as the
			LEFT JOINed fields in getPageCollectionByPageCollectionId() above, just for a plain column instead of a join. --->
			<cfset arrayAppend(result, {
				pageCollectionId: Data[i]["PageCollectionId"],
				title: Data[i]["Title"],
				description: Data[i]["Description"],
				collectionAlias: Data[i]["CollectionAlias"],
				heroImageUrl: Data[i]["HeroImageUrl"],
				heroGradient: structKeyExists(Data[i], "HeroGradient") ? Data[i]["HeroGradient"] : "",
				heroOverlayText: structKeyExists(Data[i], "HeroOverlayText") ? Data[i]["HeroOverlayText"] : "",
				heroOverlayTextColor: structKeyExists(Data[i], "HeroOverlayTextColor") ? Data[i]["HeroOverlayTextColor"] : "",
				themeRef: Data[i]["ThemeRef"],
				externalUrl: Data[i]["ExternalUrl"],
				menuOrder: Data[i]["MenuOrder"],
				showInMenu: (structKeyExists(Data[i], "ShowInMenu") and Data[i]["ShowInMenu"] eq 1),
				memberCount: oneMemberCount,
				requiredMinimum: oneRequiredMinimum,
				visible: (oneMemberCount gte oneRequiredMinimum),
				status: (oneMemberCount gte oneRequiredMinimum) ? "Live" : "Needs " & oneNeeded & " more page" & (oneNeeded neq 1 ? "s" : "")
			})>
		</cfloop>
		<cfreturn result>
	</cffunction>

	<cffunction name="getEligiblePageCollectionsForHomepage" access="public" returnType="array" output="false"
			hint="Every visible (2+ member) Page Collection, alphabetical - the set selectable in Configure Homepage, and shown on /collections and the Page Collections pod.">
		<cfset var all = getAllPageCollections()>
		<cfset var result = []>
		<cfset var one = "">
		<cfloop array="#all#" index="one">
			<cfif one.visible>
				<cfset arrayAppend(result, one)>
			</cfif>
		</cfloop>
		<cfreturn result>
	</cffunction>

	<cffunction name="getPageCollectionsForPost" access="public" returnType="array" output="false"
			hint="Every Page Collection a given Post/Page currently belongs to.">
		<cfargument name="postId" type="numeric" required="true">
		<cfset var Data = "">
		<cfset var result = []>
		<cfquery name="Data" datasource="#application.dsn#">
			SELECT pc.PageCollectionId, pc.Title
			FROM PageCollectionMemberLookup pcm
			INNER JOIN PageCollection pc ON pc.PageCollectionId = pcm.PageCollectionRef
			WHERE pcm.PostRef = <cfqueryparam value="#arguments.postId#" cfsqltype="cf_sql_integer">
		</cfquery>
		<cfloop query="Data">
			<cfset arrayAppend(result, {pageCollectionId: Data.PageCollectionId, title: Data.Title})>
		</cfloop>
		<cfreturn result>
	</cffunction>

	<cffunction name="setPageCollectionsForPost" access="public" returnType="boolean" output="false"
			hint="Saves the multi-select of which Page Collection(s) a Page belongs to, from the Page editor - replaces the post's whole membership list wholesale (unlike addPagesToPageCollection, which is additive-only).">
		<cfargument name="postId" type="numeric" required="true">
		<cfargument name="pageCollectionIdList" type="string" required="false" default="">
		<cfset var previousCollections = getPageCollectionsForPost(arguments.postId)>
		<cfset var previousCollectionIdList = "">
		<cfset var oneOldCollection = "">
		<cfset var oneOldCollectionId = "">
		<cfset var oneNewCollectionId = "">
		<cfset var maxOrderQuery = "">
		<cfset var maxSortOrder = 0>
		<cfloop array="#previousCollections#" index="oneOldCollection">
			<cfset previousCollectionIdList = listAppend(previousCollectionIdList, oneOldCollection.pageCollectionId)>
		</cfloop>
		<cftransaction>
			<cfquery datasource="#application.dsn#">
				DELETE FROM PageCollectionMemberLookup
				WHERE PostRef = <cfqueryparam value="#arguments.postId#" cfsqltype="cf_sql_integer">
			</cfquery>
			<cfloop list="#arguments.pageCollectionIdList#" index="oneNewCollectionId">
				<cfquery name="maxOrderQuery" datasource="#application.dsn#">
					SELECT MAX(SortOrder) AS MaxSortOrder FROM PageCollectionMemberLookup
					WHERE PageCollectionRef = <cfqueryparam value="#oneNewCollectionId#" cfsqltype="cf_sql_integer">
				</cfquery>
				<cfset maxSortOrder = isNull(maxOrderQuery.MaxSortOrder) ? -1 : val(maxOrderQuery.MaxSortOrder)>
				<cfquery datasource="#application.dsn#">
					INSERT INTO PageCollectionMemberLookup (Date, PostRef, PageCollectionRef, SortOrder)
					VALUES (
						<cfqueryparam value="#now()#" cfsqltype="cf_sql_timestamp">,
						<cfqueryparam value="#arguments.postId#" cfsqltype="cf_sql_integer">,
						<cfqueryparam value="#oneNewCollectionId#" cfsqltype="cf_sql_integer">,
						<cfqueryparam value="#maxSortOrder + 1#" cfsqltype="cf_sql_integer">
					)
				</cfquery>
			</cfloop>
		</cftransaction>
		<!--- A collection this post just left may have dropped under the 2-page minimum. --->
		<cfloop list="#previousCollectionIdList#" index="oneOldCollectionId">
			<cfif not listFind(arguments.pageCollectionIdList, oneOldCollectionId)>
				<cfset checkAndDissolveIfUnderMinimum(oneOldCollectionId)>
			</cfif>
		</cfloop>
		<cfset flushGalaxieCache('pageCollection')>
		<cfreturn true>
	</cffunction>

	<cffunction name="addPagesToPageCollection" access="public" returnType="boolean" output="false"
			hint="Adds one or more Pages to a Page Collection - additive only, never touches a Page's other Collection memberships, silently skips anything already a member (safe to submit twice).">
		<cfargument name="pageCollectionId" type="numeric" required="true">
		<cfargument name="postIdList" type="string" required="false" default="">
		<cfset var onePostId = "">
		<cfset var existingCheck = "">
		<cfset var maxOrderQuery = "">
		<cfset var maxSortOrder = 0>
		<cftransaction>
			<cfloop list="#arguments.postIdList#" index="onePostId">
				<cfquery name="existingCheck" datasource="#application.dsn#">
					SELECT PageCollectionMemberLookupId FROM PageCollectionMemberLookup
					WHERE PageCollectionRef = <cfqueryparam value="#arguments.pageCollectionId#" cfsqltype="cf_sql_integer">
					AND PostRef = <cfqueryparam value="#onePostId#" cfsqltype="cf_sql_integer">
				</cfquery>
				<cfif existingCheck.recordCount eq 0>
					<cfquery name="maxOrderQuery" datasource="#application.dsn#">
						SELECT MAX(SortOrder) AS MaxSortOrder FROM PageCollectionMemberLookup
						WHERE PageCollectionRef = <cfqueryparam value="#arguments.pageCollectionId#" cfsqltype="cf_sql_integer">
					</cfquery>
					<cfset maxSortOrder = isNull(maxOrderQuery.MaxSortOrder) ? -1 : val(maxOrderQuery.MaxSortOrder)>
					<cfquery datasource="#application.dsn#">
						INSERT INTO PageCollectionMemberLookup (Date, PostRef, PageCollectionRef, SortOrder)
						VALUES (
							<cfqueryparam value="#now()#" cfsqltype="cf_sql_timestamp">,
							<cfqueryparam value="#onePostId#" cfsqltype="cf_sql_integer">,
							<cfqueryparam value="#arguments.pageCollectionId#" cfsqltype="cf_sql_integer">,
							<cfqueryparam value="#maxSortOrder + 1#" cfsqltype="cf_sql_integer">
						)
					</cfquery>
				</cfif>
			</cfloop>
		</cftransaction>
		<cfset flushGalaxieCache('pageCollection')>
		<cfreturn true>
	</cffunction>

	<cffunction name="removePageFromPageCollection" access="public" returnType="struct" output="false"
			hint="Takes one Page out of one Page Collection, from the Remove button on the Page Collection Detail window. The Page itself and its other Collection memberships are not touched. If that leaves the Collection under its required minimum (see getPageCollectionRequiredMinimum()), it is dissolved the same way setPageCollectionsForPost does it, and the notice that queues is returned here and marked shown, since the admin is looking at the window right now.">
		<cfargument name="pageCollectionId" type="numeric" required="true">
		<cfargument name="postId" type="numeric" required="true">
		<cfset var result = {}>
		<cfset var notice = "">
		<cfset result["removed"] = false>
		<cfset result["dissolved"] = false>
		<cfset result["message"] = "">
		<cfif not isObject(entityLoadByPK("PageCollection", arguments.pageCollectionId))>
			<cfreturn result>
		</cfif>
		<cftransaction>
			<cfquery datasource="#application.dsn#">
				DELETE FROM PageCollectionMemberLookup
				WHERE PageCollectionRef = <cfqueryparam value="#arguments.pageCollectionId#" cfsqltype="cf_sql_integer">
				AND PostRef = <cfqueryparam value="#arguments.postId#" cfsqltype="cf_sql_integer">
			</cfquery>
		</cftransaction>
		<cfset result["removed"] = true>
		<cfif checkAndDissolveIfUnderMinimum(arguments.pageCollectionId)>
			<cfset result["dissolved"] = true>
			<cfset notice = getAndDismissPendingDissolveNotices()>
			<cfset result["message"] = notice["message"]>
		</cfif>
		<cfset flushGalaxieCache('pageCollection')>
		<cfreturn result>
	</cffunction>

	<cffunction name="getPageCollectionMembers" access="public" returnType="array" output="false"
			hint="A Page Collection's member Pages, in their stored display order.">
		<cfargument name="pageCollectionId" type="numeric" required="true">
		<cfset var Data = "">
		<cfset var result = []>
		<cfquery name="Data" datasource="#application.dsn#">
			SELECT p.PostId, p.Title
			FROM PageCollectionMemberLookup pcm
			INNER JOIN Post p ON p.PostId = pcm.PostRef
			WHERE pcm.PageCollectionRef = <cfqueryparam value="#arguments.pageCollectionId#" cfsqltype="cf_sql_integer">
			<!--- SortOrder alone is not a reliable sort when two or more rows share the same value (eg. several
			members added before Save Order was ever used) - without a tie-breaker, the database is free to return
			tied rows in a different order on each run, which looked like the member list reordering itself between
			page loads. PageCollectionMemberLookupId is the insert order, so it keeps ties stable. --->
			ORDER BY pcm.SortOrder ASC, pcm.PageCollectionMemberLookupId ASC
		</cfquery>
		<cfloop query="Data">
			<cfset arrayAppend(result, {postId: Data.PostId, title: Data.Title})>
		</cfloop>
		<cfreturn result>
	</cffunction>

	<cffunction name="getRelatedPagesByCollection" access="public" returnType="array" output="false"
			hint="Related Pages for a Page editor/single-page view, sourced from Page Collection membership rather than a manually-curated relation like getRelatedPosts(). A Page in more than one Collection gets the combined, deduplicated member list from ALL of them. A Page in no Collection returns an empty array (no fallback). No cap for now - a Collection is a deliberate, curated grouping, not an algorithmic match that could grow unbounded; revisit with a simple LIMIT if a real Collection ever gets unwieldy.">
		<cfargument name="postId" type="numeric" required="true">
		<cfset var collections = getPageCollectionsForPost(arguments.postId)>
		<cfset var result = []>
		<cfset var seenPostIds = {}>
		<cfset var oneCollection = "">
		<cfset var members = "">
		<cfset var oneMember = "">
		<!--- Exclude the page itself from its own related-pages list. --->
		<cfset seenPostIds[arguments.postId] = true>
		<cfloop array="#collections#" index="oneCollection">
			<cfset members = getPageCollectionMembers(oneCollection.pageCollectionId)>
			<cfloop array="#members#" index="oneMember">
				<cfif not structKeyExists(seenPostIds, oneMember.postId)>
					<cfset seenPostIds[oneMember.postId] = true>
					<cfset arrayAppend(result, {PostId: oneMember.postId})>
				</cfif>
			</cfloop>
		</cfloop>
		<cfreturn result>
	</cffunction>

	<cffunction name="savePageCollectionMemberOrder" access="public" returnType="boolean" output="false"
			hint="Saves a new drag-and-drop member order, from Configure Page Collections.">
		<cfargument name="pageCollectionId" type="numeric" required="true">
		<cfargument name="postIdOrderedList" type="string" required="true">
		<cfset var postId = "">
		<cfset var i = -1>
		<cftransaction>
			<cfloop list="#arguments.postIdOrderedList#" index="postId">
				<cfset i = i + 1>
				<cfquery datasource="#application.dsn#">
					UPDATE PageCollectionMemberLookup
					SET SortOrder = <cfqueryparam value="#i#" cfsqltype="cf_sql_integer">
					WHERE PageCollectionRef = <cfqueryparam value="#arguments.pageCollectionId#" cfsqltype="cf_sql_integer">
					AND PostRef = <cfqueryparam value="#postId#" cfsqltype="cf_sql_integer">
				</cfquery>
			</cfloop>
		</cftransaction>
		<cfset flushGalaxieCache('pageCollection')>
		<cfreturn true>
	</cffunction>

	<cffunction name="savePageCollectionTheme" access="public" returnType="boolean" output="false"
			hint="Sets the theme used to render a Collection's own listing/array view - independent of any member Page's own theme. themeRef=0 is the dropdown's 'Inherit' choice - resolved here, once, to whichever theme is currently the site's active one, rather than stored as a live 0 that every page render would have to re-resolve.">
		<cfargument name="pageCollectionId" type="numeric" required="true">
		<cfargument name="themeRef" type="numeric" required="true">
		<cfset var pc = entityLoadByPK("PageCollection", arguments.pageCollectionId)>
		<cfset var resolvedThemeRef = arguments.themeRef>
		<cfset var currentThemeAlias = "">
		<cfset var currentTheme = "">
		<cfif resolvedThemeRef eq 0>
			<!--- Same resolution pageSettings.cfm already uses for every ordinary page render (getThemes(selectedTheme=1)
			comes back empty whenever no Theme row happens to have its SelectedTheme flag set, which
			getSelectedThemeAlias()'s own broader fallback chain - URL.theme/cookie/day-rotation/hardcoded default -
			is built to cover). Using the same call here means "Inherit" really does take on whatever the site is
			showing right now, not just whichever theme happens to be explicitly flagged. --->
			<cfset currentThemeAlias = trim(getSelectedThemeAlias())>
			<cfset currentTheme = getTheme(themeAlias=currentThemeAlias)>
			<cfif arrayLen(currentTheme)>
				<cfset resolvedThemeRef = currentTheme[1]["ThemeId"]>
			</cfif>
		</cfif>
		<cftransaction>
			<cfset pc.setThemeRef(resolvedThemeRef)>
			<cfset EntitySave(pc)>
		</cftransaction>
		<cfreturn true>
	</cffunction>

	<cffunction name="savePageCollectionHeroImage" access="public" returnType="boolean" output="false"
			hint="Updates just the Hero Image field on a Page Collection - used by the generic image-upload editor's pageCollectionHero branch.">
		<cfargument name="pageCollectionId" type="numeric" required="true">
		<cfargument name="heroImageUrl" type="string" required="true">
		<cfset var pc = entityLoadByPK("PageCollection", arguments.pageCollectionId)>
		<cftransaction>
			<cfset pc.setHeroImageUrl(arguments.heroImageUrl)>
			<cfset EntitySave(pc)>
		</cftransaction>
		<cfset flushGalaxieCache('pageCollection')>
		<cfreturn true>
	</cffunction>

	<cffunction name="savePageCollectionHeroGradient" access="public" returnType="boolean" output="false"
			hint="Updates the Hero Gradient (+ optional overlay text/color) fields on a Page Collection - used by
			gradientEditor.cfm's pageCollection save path. Clears HeroImageUrl so the two plain-string hero options
			(uploaded image vs. picked gradient) can't both be set at once and fight over which one renders - see
			admin/loadPreview.cfm's previewId=2 priority chain. Does not touch EnclosureMedia/Map/Carousel, same as
			savePageCollectionHeroImage above - those still take priority in the render chain if present.">
		<cfargument name="pageCollectionId" type="numeric" required="true">
		<cfargument name="heroGradient" type="string" required="true">
		<cfargument name="heroOverlayText" type="string" required="false" default="">
		<cfargument name="heroOverlayTextColor" type="string" required="false" default="">
		<cfset var pc = entityLoadByPK("PageCollection", arguments.pageCollectionId)>
		<cftransaction>
			<cfset pc.setHeroGradient(arguments.heroGradient)>
			<cfset pc.setHeroOverlayText(arguments.heroOverlayText)>
			<cfset pc.setHeroOverlayTextColor(arguments.heroOverlayTextColor)>
			<cfset pc.setHeroImageUrl("")>
			<cfset EntitySave(pc)>
		</cftransaction>
		<cfset flushGalaxieCache('pageCollection')>
		<cfreturn true>
	</cffunction>

	<cffunction name="savePostHeroGradient" access="public" returnType="boolean" output="false"
			hint="Updates the Hero Gradient (+ optional overlay text/color/font) fields on a Post - used by
			gradientEditor.cfm's TinyMCE (Post/Page enclosure editor) save path. Clears the EnclosureMedia/Map/
			Carousel relationships (same javaCast('null','') pattern as ProxyController.cfc's
			removeMediaEnclosure) so the gradient actually renders instead of getPost()/renderEnclosure()
			continuing to find the old image/video/map/carousel first - same mutual-exclusivity intent as
			savePageCollectionHeroGradient clearing HeroImageUrl, just across three relationships instead of one
			plain field. Also clears HeroAnimationEffect/HeroAnimationOptions (see savePostHeroAnimation) so the
			two hero overrides stay mutually exclusive in both directions. HeroOverlayText/HeroOverlayTextColor/
			HeroOverlayFont are shared with savePostHeroAnimation (2026-10-01) - both functions SET them from
			their own form now, whichever was saved most recently wins, same as HeroGradient vs
			HeroAnimationEffect themselves already work. No flushGalaxieCache() call - unlike PageCollection, Posts
			aren't run through that cache layer anywhere else in this file.">
		<cfargument name="postId" type="numeric" required="true">
		<cfargument name="heroGradient" type="string" required="true">
		<cfargument name="heroOverlayText" type="string" required="false" default="">
		<cfargument name="heroOverlayTextColor" type="string" required="false" default="">
		<cfargument name="heroOverlayFont" type="string" required="false" default="">
		<cfargument name="heroOverlayFontSize" type="string" required="false" default="">
		<!--- 11-03: the Hero text window owns the heading now; the gradient and animation editors no longer send it, so keep it. --->
		<cfargument name="keepHeroText" type="boolean" required="false" default="false">
		<cfset var post = entityLoadByPK("Post", arguments.postId)>
		<cftransaction>
			<!--- Last hero wins (applyLastHeroWins): a gradient takes the place of every other hero. An empty gradient only takes the
			gradient off. --->
			<cfif len(trim(arguments.heroGradient))><cfset applyLastHeroWins(post, "gradient")></cfif>
			<cfset post.setHeroGradient(arguments.heroGradient)>
			<cfif not arguments.keepHeroText>
				<cfset post.setHeroOverlayText(arguments.heroOverlayText)>
				<cfset post.setHeroOverlayTextColor(arguments.heroOverlayTextColor)>
				<cfset post.setHeroOverlayFont(arguments.heroOverlayFont)>
				<cfset post.setHeroOverlayFontSize(arguments.heroOverlayFontSize)>
			</cfif>
			<cfset EntitySave(post)>
		</cftransaction>
		<cfreturn true>
	</cffunction>

	<cffunction name="savePostHeroAnimation" access="public" returnType="boolean" output="false"
			hint="Updates the Hero animation effect (+ its JSON options, + optional overlay text/color/font) fields
			on a Post - used by heroAnimationEditor.cfm's per-post save path (window 79, 'post' context). Mirrors
			savePostHeroGradient closely: clears the EnclosureMedia/Map/Carousel relationships for the same reason
			(so the animation actually renders instead of renderEnclosure() continuing to find an old image/video/
			map/carousel first), and clears HeroGradient (the CSS string itself, not shared) so the two hero
			overrides stay mutually exclusive. 2026-10-01: HeroOverlayText/HeroOverlayTextColor/HeroOverlayFont are
			shared with savePostHeroGradient, not animation-exclusive - this function now SETS them from its own
			form instead of always clearing them, so the animation gets its own overlay text the same way
			Gradient already does. No flushGalaxieCache() call, same reasoning as savePostHeroGradient - this
			relies on blogContentHtml.cfm's +noAnimation cache-key component (not a cache flush) to keep the
			single-post render separate from every other page mode's cached render of the same post. 2026-10-03:
			renamed from savePostHeroVanta/vantaEffect/vantaOptions while still dev-only/unmigrated.">
		<cfargument name="postId" type="numeric" required="true">
		<cfargument name="animationEffect" type="string" required="true">
		<cfargument name="animationOptions" type="string" required="false" default="">
		<cfargument name="heroOverlayText" type="string" required="false" default="">
		<cfargument name="heroOverlayTextColor" type="string" required="false" default="">
		<cfargument name="heroOverlayFont" type="string" required="false" default="">
		<cfargument name="heroOverlayFontSize" type="string" required="false" default="">
		<!--- 11-03: the Hero text window owns the heading now; the gradient and animation editors no longer send it, so keep it. --->
		<cfargument name="keepHeroText" type="boolean" required="false" default="false">
		<cfset var post = entityLoadByPK("Post", arguments.postId)>
		<cftransaction>
			<!--- Last hero wins (applyLastHeroWins): an animation takes the place of every other hero. An empty one only takes the
			animation off. --->
			<cfif len(trim(arguments.animationEffect))><cfset applyLastHeroWins(post, "animation")></cfif>
			<cfif not arguments.keepHeroText>
				<cfset post.setHeroOverlayText(arguments.heroOverlayText)>
				<cfset post.setHeroOverlayTextColor(arguments.heroOverlayTextColor)>
				<cfset post.setHeroOverlayFont(arguments.heroOverlayFont)>
				<cfset post.setHeroOverlayFontSize(arguments.heroOverlayFontSize)>
			</cfif>
			<cfset post.setHeroAnimationEffect(arguments.animationEffect)>
			<cfset post.setHeroAnimationOptions(arguments.animationOptions)>
			<cfset EntitySave(post)>
		</cftransaction>
		<cfreturn true>
	</cffunction>

	<cffunction name="savePostHeroStyle" access="public" returnType="void" output="false"
			hint="A post's hero style (2026-10-24, owner: the style is the whole hero's, not only its text, so it is chosen in the Hero editor): classic, held, band or magazine, or empty for the blog's choice (Blog Options). Checked by the caller (ProxyController.cfc savePostHeroStyle). Updates Post.Date (dateModified) and clears the post's cached page.">
		<cfargument name="postId" type="numeric" required="true">
		<cfargument name="heroStyle" type="string" required="true">
		<cfset var post = entityLoadByPK("Post", arguments.postId)>
		<cfif isNull(post)>
			<cfthrow type="GalaxieBlog.HeroText" message="This post no longer exists.">
		</cfif>
		<cftransaction>
			<cfset post.setHeroStyle(arguments.heroStyle)>
			<cfset post.setDate(blogNow())>
			<cfset entitySave(post)>
		</cftransaction>
		<cftry>
			<cfset flushGalaxieCache(type = "post", postId = arguments.postId)>
			<cfcatch type="any"><!--- A cache that can't be cleared now is rebuilt when it expires; it mustn't fail the save. ---></cfcatch>
		</cftry>
	</cffunction>

	<cffunction name="savePostHeroTextMotion" access="public" returnType="void" output="false"
			hint="How a post's hero heading moves in a scene style (5.03, 11-06, owner), from the Hero style window: slideIn, words, letters or still, or empty to rise and fade as the page scrolls. Checked by the caller (ProxyController.cfc savePostHeroTextMotion). Updates Post.Date (dateModified) and clears the post's cached page.">
		<cfargument name="postId" type="numeric" required="true">
		<cfargument name="textMotion" type="string" required="true">
		<cfset var post = entityLoadByPK("Post", arguments.postId)>
		<cfif isNull(post)>
			<cfthrow type="GalaxieBlog.HeroText" message="This post no longer exists.">
		</cfif>
		<cftransaction>
			<cfset post.setHeroTextMotion(arguments.textMotion)>
			<cfset post.setDate(blogNow())>
			<cfset entitySave(post)>
		</cftransaction>
		<cftry>
			<cfset flushGalaxieCache(type = "post", postId = arguments.postId)>
			<cfcatch type="any"><!--- A cache that can't be cleared now is rebuilt when it expires; it mustn't fail the save. ---></cfcatch>
		</cftry>
	</cffunction>

	<cffunction name="savePostHeroText" access="public" returnType="void" output="false"
			hint="The text over a post's image, gradient or animated hero, from the Hero text window (109, 2026-10-19, Galaxie 5):
			the heading and second line, colour, font (a font NAME), heading size and phone size (px digits), and a shadow
			(none, soft, strong or glow) with its color, a glow (colour, opacity, softness), and the hero's style only when heroText has heroStyle (it is chosen in the Hero editor since 2026-10-24). Leaves the hero itself as it is. The values are checked by the caller
			(ProxyController.cfc savePostHeroText). Updates Post.Date (dateModified) and clears the post's cached page.">
		<cfargument name="postId" type="numeric" required="true">
		<cfargument name="heroText" type="struct" required="true">
		<cfset var post = entityLoadByPK("Post", arguments.postId)>
		<cfif isNull(post)>
			<cfthrow type="GalaxieBlog.HeroText" message="This post no longer exists.">
		</cfif>
		<cftransaction>
			<cfset post.setHeroOverlayText(arguments.heroText.heading)>
			<cfset post.setHeroOverlaySubText(arguments.heroText.subText)>
			<cfset post.setHeroOverlayTextColor(arguments.heroText.colour)>
			<cfset post.setHeroOverlayFont(arguments.heroText.font)>
			<cfset post.setHeroOverlayFontSize(arguments.heroText.size)>
			<cfset post.setHeroOverlayFontSizePhone(arguments.heroText.sizePhone)>
			<cfset post.setHeroOverlayShadow(arguments.heroText.shadow)>
			<cfset post.setHeroOverlayShadowColor(arguments.heroText.shadowColour)>
			<cfset post.setHeroOverlayGlowColor(arguments.heroText.glowColour)>
			<cfset post.setHeroOverlayGlowOpacity(arguments.heroText.glowOpacity)>
			<cfset post.setHeroOverlayGlowSoftness(arguments.heroText.glowSoftness)>
			<!--- The style is chosen in the Hero editor now (2026-10-24, savePostHeroStyle); only set here when given. --->
			<cfif structKeyExists(arguments.heroText, "heroStyle")><cfset post.setHeroStyle(arguments.heroText.heroStyle)></cfif>
			<cfset post.setDate(blogNow())>
			<cfset entitySave(post)>
		</cftransaction>
		<cftry>
			<cfset flushGalaxieCache(type = "post", postId = arguments.postId)>
			<cfcatch type="any"><!--- A cache that can't be cleared now is rebuilt when it expires; it mustn't fail the save. ---></cfcatch>
		</cftry>
	</cffunction>

	<cffunction name="savePostHeroCoverImage" access="public" returnType="boolean" output="false"
			hint="Updates a Post's HeroCoverImageUrl - the static uploaded photo used for cards/listings and
			social-media share images when the post has no real Image/Video/Map/Carousel enclosure (see
			Post.cfc's own comment on this column). Called from ProxyController.cfc's uploadImage() the moment
			the upload itself completes - 2026-10-01. Unlike savePostHeroGradient/savePostHeroAnimation, this never
			touches EnclosureMedia/Map/Carousel or HeroGradient/HeroAnimationEffect - the cover image is orthogonal
			to whichever hero type is active, not mutually exclusive with any of them.">
		<cfargument name="postId" type="numeric" required="true">
		<cfargument name="heroCoverImageUrl" type="string" required="true">
		<cfset var post = entityLoadByPK("Post", arguments.postId)>
		<cftransaction>
			<cfset post.setHeroCoverImageUrl(arguments.heroCoverImageUrl)>
			<cfset EntitySave(post)>
		</cftransaction>
		<cfreturn true>
	</cffunction>

	<cffunction name="saveBlogOptionAnimation" access="public" returnType="boolean" output="false"
			hint="Updates the site-wide default animation effect (+ its JSON options) on BlogOption - used by
			heroAnimationEditor.cfm's 'blogOption' context save path (window 79, opened from Blog Options'
			'Configure Animation Defaults' button). Deliberately a small, single-purpose save (same reasoning as
			savePostHeroGradient/savePostHeroAnimation) rather than routed through saveBlogOptions() - that
			function's ProxyController.cfc wrapper takes ~30 arguments, each with its own narrow default, so
			calling it from this small popup with only animationEffect/animationOptions supplied would silently
			reset every other Blog Options setting (Disqus keys, entriesPerBlogPage, etc.) back to those defaults.
			Still replicates saveBlogOptions()'s two mandatory post-save steps: re-pointing the app-scoped
			singleton cache at a fresh copy (same bug class as saveBlogSettings()/saveBlogOptions() themselves
			once had), and a broad cache/cards + cache/posts flush, since switching the site-wide fallback
			mode/effect can change what every previously-cached page should be showing, same as switching
			NoImageFallbackMode itself already requires. 2026-10-03: renamed from saveBlogOptionVanta/
			vantaEffect/vantaOptions/setVantaEffect/setVantaOptions while still dev-only/unmigrated.">
		<cfargument name="blogOptionId" type="numeric" required="true">
		<cfargument name="animationEffect" type="string" required="true">
		<cfargument name="animationOptions" type="string" required="false" default="">
		<cfset var optionObj = entityLoadByPK("BlogOption", arguments.blogOptionId)>
		<cftransaction>
			<cfset optionObj.setAnimationEffect(arguments.animationEffect)>
			<cfset optionObj.setAnimationOptions(arguments.animationOptions)>
			<cfset optionObj.setDate(blogNow())>
			<cfset EntitySave(optionObj)>
		</cftransaction>
		<cfset application.BlogOptionDbObj = EntityLoadByPk("BlogOption", arguments.blogOptionId)>
		<cfset flushGalaxieCacheFiles(application.baseUrl & '/cache/cards', '')>
		<cfset flushGalaxieCacheFiles(application.baseUrl & '/cache/posts', '')>
		<cfreturn true>
	</cffunction>

	<cffunction name="getPagesForDropdown" access="public" returnType="array" output="false"
			hint="Every Page (IsPage=1, not removed), alphabetical - for the Homepage/Add-Pages pickers.">
		<cfset var Data = []>
		<cfset var result = []>
		<cfset var i = 0>
		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				Post.PostId as PostId,
				Post.Title as Title
			)
			FROM Post as Post
			WHERE Post.IsPage = <cfqueryparam value="1" cfsqltype="cf_sql_bit">
			AND Post.Remove = <cfqueryparam value="0" cfsqltype="cf_sql_bit">
			AND Post.BlogRef = #application.BlogDbObj.getBlogId()#
			ORDER BY Post.Title ASC
		</cfquery>
		<cfloop from="1" to="#arrayLen(Data)#" index="i">
			<cfset arrayAppend(result, {postId: Data[i]["PostId"], title: Data[i]["Title"]})>
		</cfloop>
		<cfreturn result>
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

	<cffunction name="fixPageCollectionAliasClashes" access="public" returnType="array" output="false"
			hint="Gives a new alias to every Page Collection that shares its alias with a page that isn't removed, or with an older collection, and tells the admin once (the same one-time notice a dissolved collection uses). The page keeps its address, which is the one that worked. Returns what changed: an array of {title, oldAlias, newAlias}. Run once at each application start.">
		<cfset var changes = []>
		<cfset var collections = ormExecuteQuery("FROM PageCollection WHERE BlogRef = #application.BlogDbObj.getBlogId()# ORDER BY PageCollectionId ASC")>
		<cfset var pc = "">
		<cfset var oldAlias = "">
		<cfset var newAlias = "">
		<cfset var seenAliases = {}>
		<cfset var change = "">
		<cfset var message = "">
		<cfset var sharedWith = "">
		<cfloop array="#collections#" index="pc">
			<cfset oldAlias = isNull(pc.getCollectionAlias()) ? "" : pc.getCollectionAlias()>
			<cfif len(oldAlias) and (structKeyExists(seenAliases, oldAlias) or isAliasUsedByPage(oldAlias))>
				<cfset sharedWith = structKeyExists(seenAliases, oldAlias) ? "collection" : "page">
				<cfset newAlias = makeUniqueAlias(oldAlias, "collection", pc.getPageCollectionId())>
				<cftransaction>
					<cfset pc.setCollectionAlias(newAlias)>
					<cfset EntitySave(pc)>
				</cftransaction>
				<cfset change = {}>
				<cfset change["title"] = pc.getTitle()>
				<cfset change["oldAlias"] = oldAlias>
				<cfset change["newAlias"] = newAlias>
				<cfset change["sharedWith"] = sharedWith>
				<cfset arrayAppend(changes, change)>
				<cfset seenAliases[newAlias] = true>
			<cfelseif len(oldAlias)>
				<cfset seenAliases[oldAlias] = true>
			</cfif>
		</cfloop>
		<cfif arrayLen(changes)>
			<cfloop array="#changes#" index="change">
				<cfif change["sharedWith"] eq "page">
					<cfset message = "The page collection '" & change["title"] & "' had the same address as a page (/" & change["oldAlias"] & "), so its link opened the page instead. Its address is now /" & change["newAlias"] & ". The page keeps its own address.">
				<cfelse>
					<cfset message = "The page collection '" & change["title"] & "' had the same address as an older page collection (/" & change["oldAlias"] & "), so its link opened the other one. Its address is now /" & change["newAlias"] & ".">
				</cfif>
				<cflog file="galaxieBlog" type="information" text="Page collection alias changed: #change['oldAlias']# -> #change['newAlias']#">
				<cftransaction>
					<cfquery datasource="#application.dsn#">
						INSERT INTO PageCollectionDissolveNotice (BlogRef, Message, Created, Dismissed)
						VALUES (
							<cfqueryparam value="#application.BlogDbObj.getBlogId()#" cfsqltype="cf_sql_integer">,
							<cfqueryparam value="#message#" cfsqltype="cf_sql_nvarchar">,
							<cfqueryparam value="#now()#" cfsqltype="cf_sql_timestamp">,
							0
						)
					</cfquery>
				</cftransaction>
			</cfloop>
			<cfset variables.collectionAliasCache = structNew()>
			<cfset flushGalaxieCache('all')>
		</cfif>
		<cfreturn changes>
	</cffunction>

	<cffunction name="getPageCollectionByAlias" access="public" returnType="numeric" output="false"
			hint="Returns the matching visible Page Collection's id for a single-segment URL alias, or 0 if none matches (including one that exists but isn't visible yet).">
		<cfargument name="alias" type="string" required="true">
		<cfset var Data = []>
		<cfquery name="Data" dbtype="hql">
			SELECT new Map (PageCollectionId as PageCollectionId)
			FROM PageCollection
			WHERE CollectionAlias = <cfqueryparam value="#arguments.alias#" cfsqltype="cf_sql_varchar" maxlength="100">
			AND BlogRef = #application.BlogDbObj.getBlogId()#
		</cfquery>
		<cfif arrayLen(Data) and isPageCollectionVisible(Data[1]["PageCollectionId"])>
			<cfreturn Data[1]["PageCollectionId"]>
		</cfif>
		<cfreturn 0>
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

	<cffunction name="checkAndDissolveIfUnderMinimum" access="public" returnType="boolean" output="false"
			hint="If a Collection has dropped under its required minimum (2 members normally, 1 for a cross-link Collection - see getPageCollectionRequiredMinimum()), dissolve it: delete the Collection (its own address just stops working, no redirect kept) and queue a one-time admin notice explaining why.">
		<cfargument name="pageCollectionId" type="numeric" required="true">
		<cfset var pc = entityLoadByPK("PageCollection", arguments.pageCollectionId)>
		<cfset var memberCount = 0>
		<cfset var requiredMinimum = 2>
		<cfset var members = "">
		<cfset var remainingTitle = "">
		<cfset var message = "">
		<cfset var remainingCollectionIdList = "">
		<cfset var oneRemainingCollectionId = "">
		<cfif not isObject(pc)>
			<cfreturn false>
		</cfif>
		<cfset requiredMinimum = getPageCollectionRequiredMinimum(arguments.pageCollectionId)>
		<cfset memberCount = getPageCollectionMemberCount(arguments.pageCollectionId)>
		<cfif memberCount gte requiredMinimum>
			<cfreturn false>
		</cfif>
		<cfif requiredMinimum eq 2 and memberCount eq 1>
			<!--- The "2 needed, 1 left" case has a natural fallback (the one remaining page) to point the visitor at - not
			true for a cross-link Collection needing just 1, which has no remaining page to redirect to when it dissolves. --->
			<cfset members = getPageCollectionMembers(arguments.pageCollectionId)>
			<cfset remainingTitle = members[1].title>
			<cfset message = "A page collection needs at least two pages. Since '" & pc.getTitle() & "' only had one left, it was removed, and its old address no longer works - visitors go straight to " & remainingTitle & "'s own address now.">
		<cfelseif requiredMinimum eq 1>
			<cfset message = "A cross-link page collection needs at least one page. Since '" & pc.getTitle() & "' had none left, it was removed.">
		<cfelse>
			<cfset message = "A page collection needs at least two pages. Since '" & pc.getTitle() & "' had none left, it was removed.">
		</cfif>
		<!--- If this dissolved Collection was featured on the homepage, drop just this id from the list rather than resetting the whole homepage - Pages and Blog Posts sections (if on) are independent and should keep running. --->
		<cfif application.BlogOptionDbObj.getHomepageShowCollections() and listFindNoCase(application.BlogOptionDbObj.getHomepageCollectionIdList(), arguments.pageCollectionId)>
			<cfloop list="#application.BlogOptionDbObj.getHomepageCollectionIdList()#" index="oneRemainingCollectionId">
				<cfif oneRemainingCollectionId neq arguments.pageCollectionId>
					<cfset remainingCollectionIdList = listAppend(remainingCollectionIdList, oneRemainingCollectionId)>
				</cfif>
			</cfloop>
			<cfset saveHomepageSettings(
				showPages = application.BlogOptionDbObj.getHomepageShowPages(),
				pageIdList = application.BlogOptionDbObj.getHomepagePageIdList(),
				showCollections = len(remainingCollectionIdList) gt 0,
				collectionIdList = remainingCollectionIdList,
				showBlogPosts = application.BlogOptionDbObj.getHomepageShowBlogPosts())>
		</cfif>
		<cftransaction>
			<cfquery datasource="#application.dsn#">
				INSERT INTO PageCollectionDissolveNotice (BlogRef, Message, Created, Dismissed)
				VALUES (
					<cfqueryparam value="#application.BlogDbObj.getBlogId()#" cfsqltype="cf_sql_integer">,
					<cfqueryparam value="#message#" cfsqltype="cf_sql_nvarchar">,
					<cfqueryparam value="#now()#" cfsqltype="cf_sql_timestamp">,
					0
				)
			</cfquery>
		</cftransaction>
		<cfset deletePageCollection(arguments.pageCollectionId)>
		<cfreturn true>
	</cffunction>

	<cffunction name="getAndDismissPendingDissolveNotices" access="public" returnType="struct" output="false"
			hint="Called once when the admin UI loads. Returns every undismissed dissolve notice, combined into a single message (per the 'only pop up once, batched not stacked' decision), and marks them dismissed so they never show again.">
		<cfset var q = "">
		<cfset var messages = []>
		<cfset var combined = "">
		<cfquery name="q" datasource="#application.dsn#">
			SELECT PageCollectionDissolveNoticeId, Message
			FROM PageCollectionDissolveNotice
			WHERE BlogRef = <cfqueryparam value="#application.BlogDbObj.getBlogId()#" cfsqltype="cf_sql_integer">
			AND Dismissed = 0
			ORDER BY Created
		</cfquery>
		<!--- Built with explicit lowercase bracket keys, not {hasNotice:...} struct-literal syntax - Lucee uppercases bare struct-literal keys (HASNOTICE/MESSAGE) when serializing to JSON for the AJAX caller in configurePageCollections.cfm, which reads response.hasNotice/response.message with case-sensitive JS property access. --->
		<cfif q.recordCount eq 0>
			<cfset var emptyResult = {}>
			<cfset emptyResult["hasNotice"] = false>
			<cfset emptyResult["message"] = "">
			<cfreturn emptyResult>
		</cfif>
		<cfloop query="q">
			<cfset arrayAppend(messages, Message)>
		</cfloop>
		<cfset combined = arrayToList(messages, chr(10) & chr(10))>
		<cfquery datasource="#application.dsn#">
			UPDATE PageCollectionDissolveNotice
			SET Dismissed = 1
			WHERE BlogRef = <cfqueryparam value="#application.BlogDbObj.getBlogId()#" cfsqltype="cf_sql_integer">
			AND Dismissed = 0
		</cfquery>
		<cfset var result = {}>
		<cfset result["hasNotice"] = true>
		<cfset result["message"] = combined>
		<cfreturn result>
	</cffunction>

	<cffunction name="getHomepageSettings" access="public" returnType="struct" output="false"
			hint="For Configure Homepage: the current additive section toggles/lists, plus a plain-language description of what's live right now.">
		<!--- A blog from before 4.8 has nothing saved here until Configure Homepage is used (2026-12-02): that is the latest posts, as on a new blog. --->
		<cfset var showPages = application.BlogOptionDbObj.getHomepageShowPages()>
		<cfif isNull(showPages)><cfset showPages = false></cfif>
		<cfset var pageIdList = application.BlogOptionDbObj.getHomepagePageIdList()>
		<cfif isNull(pageIdList)><cfset pageIdList = ""></cfif>
		<cfset var showCollections = application.BlogOptionDbObj.getHomepageShowCollections()>
		<cfif isNull(showCollections)><cfset showCollections = false></cfif>
		<cfset var collectionIdList = application.BlogOptionDbObj.getHomepageCollectionIdList()>
		<cfif isNull(collectionIdList)><cfset collectionIdList = ""></cfif>
		<cfset var showBlogPosts = application.BlogOptionDbObj.getHomepageShowBlogPosts()>
		<cfif isNull(showBlogPosts)><cfset showBlogPosts = true></cfif>
		<cfset var post = "">
		<cfset var pc = "">
		<cfset var previewAbout = []>
		<!--- Site Wizard's preview (2026-10-20): a signed-in owner's ?previewHome=posts|featured|about shows that layout without saving it. --->
		<cfif isDefined("url.previewHome") and isSimpleValue(url.previewHome) and listFind("posts,featured,about", url.previewHome) and application.Udf.isLoggedIn()>
			<cfset previewAbout = ormExecuteQuery("SELECT PostId FROM Post WHERE Title = 'About' AND IsPage = :isPage AND Remove = :removed ORDER BY PostId", { isPage = true, removed = false })>
			<cfset showCollections = false>
			<cfset collectionIdList = "">
			<cfif url.previewHome eq "posts" or not arrayLen(previewAbout)>
				<cfset showPages = false><cfset pageIdList = ""><cfset showBlogPosts = true>
			<cfelse>
				<cfset showPages = true><cfset pageIdList = previewAbout[1]><cfset showBlogPosts = url.previewHome eq "featured">
			</cfif>
		</cfif>
		<cfset var oneId = "">
		<cfset var pageTitles = "">
		<cfset var collectionTitles = "">
		<cfset var textParts = []>
		<!--- The single-page override: if this is the ONLY thing enabled and there's exactly one Page, that Page IS the
		homepage (index.cfm handles the actual override - this just describes it in plain language too). --->
		<cfif showPages and listLen(pageIdList) eq 1>
			<cfset post = entityLoadByPK("Post", pageIdList)>
			<cfreturn { showPages: showPages, pageIdList: pageIdList, showCollections: showCollections, collectionIdList: collectionIdList, showBlogPosts: showBlogPosts, currentText: isObject(post) ? "the page '" & post.getTitle() & "'" : "the latest posts" }>
		</cfif>
		<cfif showPages and listLen(pageIdList) gt 1>
			<cfloop list="#pageIdList#" index="oneId">
				<cfset post = entityLoadByPK("Post", oneId)>
				<cfif isObject(post)>
					<cfset pageTitles = listAppend(pageTitles, "'" & post.getTitle() & "'")>
				</cfif>
			</cfloop>
			<cfif len(pageTitles)>
				<cfset arrayAppend(textParts, listLen(pageIdList) & " featured pages (" & pageTitles & ")")>
			</cfif>
		</cfif>
		<cfif showCollections and len(collectionIdList)>
			<cfloop list="#collectionIdList#" index="oneId">
				<cfset pc = entityLoadByPK("PageCollection", oneId)>
				<cfif isObject(pc) and isPageCollectionVisible(oneId)>
					<cfset collectionTitles = listAppend(collectionTitles, "'" & pc.getTitle() & "'")>
				</cfif>
			</cfloop>
			<cfif len(collectionTitles)>
				<cfset arrayAppend(textParts, listLen(collectionIdList) & " featured collections (" & collectionTitles & ")")>
			</cfif>
		</cfif>
		<cfif showBlogPosts>
			<cfset arrayAppend(textParts, "the latest blog posts")>
		</cfif>
		<cfreturn { showPages: showPages, pageIdList: pageIdList, showCollections: showCollections, collectionIdList: collectionIdList, showBlogPosts: showBlogPosts, currentText: arrayLen(textParts) ? arrayToList(textParts, ", then ") : "the latest posts" }>
	</cffunction>

	<cffunction name="getFrontPageStatus" access="public" returnType="struct" output="false"
			hint="After a post or page is released (2026-10-21, owner): whether it shows on the homepage, in a sentence for the post editor. Empty when it isn't live yet (not released, removed, or scheduled for later).">
		<cfargument name="postId" type="numeric" required="true">
		<cfset var post = entityLoadByPK("Post", arguments.postId)>
		<cfset var settings = "">
		<cfset var noun = "">
		<cfset var anySection = false>
		<cfset var collection = "">
		<cfset var summary = "">
		<cfset var summaryParts = []>
		<cfif not isObject(post) or not post.getReleased() or post.getRemove()>
			<cfreturn {}>
		</cfif>
		<cfif not isNull(post.getDatePosted()) and isDate(post.getDatePosted()) and post.getDatePosted() gt blogNow()>
			<cfreturn {}>
		</cfif>
		<cfset settings = getHomepageSettings()>
		<cfset noun = post.getIsPage() ? "page" : "post">
		<cfset anySection = settings.showPages or settings.showCollections or settings.showBlogPosts>
		<cfif post.getIsPage()>
			<cfif settings.showPages and listFind(settings.pageIdList, arguments.postId)>
				<cfif listLen(settings.pageIdList) eq 1 and not settings.showBlogPosts and not settings.showCollections>
					<cfreturn { "onFrontPage": "yes", "message": "Your page is live, and it's your homepage." }>
				</cfif>
				<cfreturn { "onFrontPage": "yes", "message": "Your page is live, and it's featured on your homepage." }>
			</cfif>
			<cfif settings.showCollections>
				<cfloop array="#getPageCollectionsForPost(arguments.postId)#" index="collection">
					<cfif listFind(settings.collectionIdList, collection.pageCollectionId)>
						<cfreturn { "onFrontPage": "yes", "message": "Your page is live, and it's on your homepage in the '" & collection.title & "' collection." }>
					</cfif>
				</cfloop>
			</cfif>
		<cfelseif not anySection or settings.showBlogPosts>
			<!--- Nothing chosen is the plain blog listing, which shows the newest posts too. --->
			<cfreturn { "onFrontPage": "yes", "message": "Your post is live, and it's on your homepage with your latest posts." }>
		</cfif>
		<!--- What the homepage shows, in counts like Configure Homepage's own summary (the titles of every featured collection made it too long). --->
		<cfif settings.showPages and listLen(settings.pageIdList) eq 1>
			<cfset summary = settings.currentText>
		<cfelse>
			<cfif settings.showPages and listLen(settings.pageIdList)>
				<cfset arrayAppend(summaryParts, listLen(settings.pageIdList) & " featured pages")>
			</cfif>
			<cfif settings.showCollections and listLen(settings.collectionIdList)>
				<cfset arrayAppend(summaryParts, listLen(settings.collectionIdList) & " featured " & (listLen(settings.collectionIdList) eq 1 ? "collection" : "collections"))>
			</cfif>
			<cfif settings.showBlogPosts>
				<cfset arrayAppend(summaryParts, "the latest blog posts")>
			</cfif>
			<cfset summary = arrayToList(summaryParts, ", then ")>
		</cfif>
		<!--- Say what Yes does (2026-11-11, owner 11-08: Yes opened Configure Homepage and nothing said where the page goes). "open" is what
		Configure Homepage starts with: the page picked under Featured Pages, or Blog Posts checked. --->
		<cfif post.getIsPage()>
			<cfreturn { "onFrontPage": "no", "open": arguments.postId, "message": "Your page is live, but it isn't on your homepage, which shows " & summary & ". Yes opens Configure Homepage with your page picked under Featured Pages; click Save there to add it. Add it to your homepage?" }>
		</cfif>
		<cfreturn { "onFrontPage": "no", "open": "blogPosts", "message": "Your post is live, but it isn't on your homepage, which shows " & summary & ". Yes opens Configure Homepage with Blog Posts checked; click Save there to show your latest posts. Show them on your homepage?" }>
	</cffunction>

	<cffunction name="saveHomepageSettings" access="public" returnType="boolean" output="false"
			hint="Saves the Configure Homepage picker - three independently toggled, additive sections. Every Page Collection selected must already have 2+ members - it must already be visible to be selectable here.">
		<cfargument name="showPages" type="boolean" required="false" default="false">
		<cfargument name="pageIdList" type="string" required="false" default="" hint="Comma separated, ORDERED list of PostIds. Ignored (saved empty) when showPages is false.">
		<cfargument name="showCollections" type="boolean" required="false" default="false">
		<cfargument name="collectionIdList" type="string" required="false" default="" hint="Comma separated, ORDERED list of PageCollectionIds. Ignored (saved empty) when showCollections is false.">
		<cfargument name="showBlogPosts" type="boolean" required="false" default="false">
		<cfset var safePageIdList = arguments.showPages ? arguments.pageIdList : "">
		<cfset var safeCollectionIdList = arguments.showCollections ? arguments.collectionIdList : "">
		<cfset var oneCollectionId = "">
		<cfif arguments.showPages and not len(safePageIdList)>
			<!--- The picker asked to show Pages but sent nothing to show - refuse rather than silently turning the toggle into a no-op the admin wouldn't understand. --->
			<cfreturn false>
		</cfif>
		<cfif arguments.showCollections>
			<cfif not len(safeCollectionIdList)>
				<cfreturn false>
			</cfif>
			<!--- Refuse the whole save if ANY selected Collection isn't visible yet (fewer than 2 members) - rather than silently dropping it, since that's not what the admin asked for. --->
			<cfloop list="#safeCollectionIdList#" index="oneCollectionId">
				<cfif not isPageCollectionVisible(oneCollectionId)>
					<cfreturn false>
				</cfif>
			</cfloop>
		</cfif>
		<!--- Update via the entity's own setters + EntitySave on a freshly-loaded instance, not the long-lived application.BlogOptionDbObj directly and not raw SQL - see checkAndDissolveIfUnderMinimum's own notes on why (stale in-request reads with raw SQL, NonUniqueObjectException with the shared instance directly). --->
		<cftransaction>
			<cfset var freshBlogOption = entityLoadByPK("BlogOption", application.BlogOptionDbObj.getBlogOptionId())>
			<cfset freshBlogOption.setHomepageShowPages(arguments.showPages)>
			<cfset freshBlogOption.setHomepagePageIdList(safePageIdList)>
			<cfset freshBlogOption.setHomepageShowCollections(arguments.showCollections)>
			<cfset freshBlogOption.setHomepageCollectionIdList(safeCollectionIdList)>
			<cfset freshBlogOption.setHomepageShowBlogPosts(arguments.showBlogPosts)>
			<cfset EntitySave(freshBlogOption)>
		</cftransaction>
		<!--- Now that the save has committed, refresh the shared application-scoped copy so other code reading it in this same request (or before the next reinit) sees the new value. --->
		<cfset application.BlogOptionDbObj = entityLoadByPK("BlogOption", application.BlogOptionDbObj.getBlogOptionId())>
		<!--- Configure Homepage's toggles/picks drive curatedHomepageContentHtml.cfm's Featured Pages/Collections
		sections, the Blog Posts row budget (so the "All Blogs" cache too), and pageCollectionListContentHtml.cfm's
		curated branch - flush them all now rather than waiting for their 24h timeout. --->
		<cfset flushGalaxieCache('pageCollection')>
		<cfreturn true>
	</cffunction>

	<cffunction name="getPageCollectionsForGrid" access="public" returnType="array" output="false"
			hint="Grid-shaped version of getAllPageCollections() - PascalCase Map fields (matching every other *ForGrid function's output shape, e.g. getPostsForGrid/getCategoriesForGrid) plus a computed Status column, for Configure Page Collections' Kendo/jsGrid pair.">
		<cfset var Data = []>
		<cfset var result = []>
		<cfset var i = 0>
		<cfset var oneMemberCount = 0>
		<cfset var oneRequiredMinimum = 2>
		<cfset var oneNeeded = 0>
		<cfset var oneRow = {}>
		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				PageCollectionId as PageCollectionId,
				Title as Title,
				Description as Description,
				HeroImageUrl as HeroImageUrl,
				ExternalUrl as ExternalUrl,
				Created as Created
			)
			FROM PageCollection
			WHERE BlogRef = #application.BlogDbObj.getBlogId()#
			ORDER BY Title ASC
		</cfquery>
		<!--- Explicit bracket-notation keys, not {PascalCase: ...} struct-literal syntax - Lucee uppercases bare
		struct-literal keys when serializing to JSON, which breaks the grids' case-sensitive JS field access
		(same lesson as getAndDismissPendingDissolveNotices/getHomepageSettings, confirmed the hard way here via
		a live grid showing "undefined" in every cell until this was fixed). --->
		<cfloop from="1" to="#arrayLen(Data)#" index="i">
			<cfset oneMemberCount = getPageCollectionMemberCount(Data[i]["PageCollectionId"])>
			<cfset oneRequiredMinimum = len(Data[i]["ExternalUrl"]) ? 1 : 2>
			<cfset oneNeeded = oneRequiredMinimum - oneMemberCount>
			<cfset oneRow = {}>
			<cfset oneRow["PageCollectionId"] = Data[i]["PageCollectionId"]>
			<cfset oneRow["Title"] = Data[i]["Title"]>
			<cfset oneRow["Description"] = Data[i]["Description"]>
			<cfset oneRow["HeroImageUrl"] = Data[i]["HeroImageUrl"]>
			<cfset oneRow["ExternalUrl"] = Data[i]["ExternalUrl"]>
			<cfset oneRow["MemberCount"] = oneMemberCount>
			<cfset oneRow["Status"] = (oneMemberCount gte oneRequiredMinimum) ? "Live" : "Needs " & oneNeeded & " more page" & (oneNeeded neq 1 ? "s" : "")>
			<cfset oneRow["Created"] = Data[i]["Created"]>
			<cfset arrayAppend(result, oneRow)>
		</cfloop>
		<cfreturn result>
	</cffunction>

	<cffunction name="getCategoryList" access="public" returnType="string" output="false"
			hint="Returns a list of category id's or names depending upon the listType argument.">
		<cfargument name="listType" type="string" required="true" hint="Either categoryList, categoryIdList, or categoryAliasList. This is  used in the add category admin UI">
			
		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				Category.CategoryId as CategoryId,
				Category.Category as Category, 
				Category.CategoryDesc as CategoryDesc, 
				Category.CategoryAlias as CategoryAlias
				
			)
			FROM Category
			WHERE 
				BlogRef = #application.BlogDbObj.getBlogId()#
		</cfquery>
		
		<cfif arguments.listType eq 'categoryIdList'>
			<cfparam name="local.categoryIdList" default="">
			<cfif arrayLen(Data)>
				<!--- Loop through the array and get the roles --->
				<cfloop from="1" to="#arrayLen(Data)#" index="i">
					<cfif i lt arrayLen(Data)>
						<cfset categoryIdList = categoryIdList & Data[i]["CategoryId"] & ",">
					<cfelse>
						<cfset categoryIdList = categoryIdList & Data[i]["CategoryId"]>
					</cfif>
				</cfloop>
			</cfif> 
			<!--- Return the list of id's --->
			<cfreturn categoryIdList>
				
		<cfelseif listType eq 'categoryList'>
			<cfparam name="local.categoryList" default="">
			<cfif arrayLen(Data)>
				<!--- Loop through the array and get the roles --->
				<cfloop from="1" to="#arrayLen(Data)#" index="i">
					<cfif i lt arrayLen(Data)>
						<cfset categoryList = categoryList & Data[i]["Category"] & ",">
					<cfelse>
						<cfset categoryList = categoryList & Data[i]["Category"]>
					</cfif>
				</cfloop>
			</cfif> 
			<!--- Return the list of categories --->
			<cfreturn categoryList>
				
		<cfelseif arguments.listType eq 'categoryAliasList'>
			<cfparam name="local.categoryAliasList" default="">
			<cfif arrayLen(Data)>
				<!--- Loop through the array and get the roles --->
				<cfloop from="1" to="#arrayLen(Data)#" index="i">
					<cfif i lt arrayLen(Data)>
						<cfset categoryAliasList = categoryAliasList & Data[i]["CategoryAlias"] & ",">
					<cfelse>
						<cfset categoryAliasList = categoryAliasList & Data[i]["CategoryAlias"]>
					</cfif>
				</cfloop>
			</cfif> 
			<!--- Return the list of id's --->
			<cfreturn categoryAliasList>
		</cfif>
						
	</cffunction>
			
	<cffunction name="getParentCategoryQuery" 
			hint="Finds and returns a query object of the parent categories to generate breadcrumb navigation.">
		<cfargument name="categoryId" required="true" hint="Pass in the initial cateoryId to start things off">
		<!--- Note: this argument is *not* used externally but called within this function recursively --->
		<cfargument name="parentCategoriesQuery" required="false" default="" hint="this is the final list that will be returned when there are no more parentCategoryId's left">
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var category = "">
		<cfset var categoryLevel = "">
		<cfset var categoryList = "">
		<cfset var getCategory = "">
		<cfset var parentCategoryId = "">

		<!---
		Example usage:
		<cfset categoryList = getParentCategoryQuery(56,'')> 
		<cfdump var="#categoryList#">
		--->
			
		<!--- Set the parentCategoriesQuery variable --->
		<cfset parentCategoriesQuery = arguments.parentCategoriesQuery>

		<!--- Get the current category (this is a HQL array) --->
		<cfset getCategory = application.blog.getCategory(categoryId=arguments.categoryId)>
		
		<!--- Extract the data --->
		<cfif arrayLen(getCategory)>
		
			<cfset parentCategoryId = getCategory[1]["ParentCategoryRef"]>
			<cfset categoryId = getCategory[1]["CategoryId"]>
			<cfset category = getCategory[1]["Category"]>
			<cfset categoryLevel = getCategory[1]["CategorySubLevel"]>

			<!--- Create a new three-column query, specifying the column data types. Note: don't use len() here to test for existence as its a copmlex object ---> 
			<cfif not isQuery(parentCategoriesQuery)>
				<cfset parentCategoriesQuery = queryNew("CategoryId, ParentCategoryId, Category, CategoryLink, CategoryLevel", "integer, integer, varchar, varchar, integer")> 
				<!--- Create new rows in the query. We need as many rows as we have category levels ---> 
				<cfset queryAddRow(parentCategoriesQuery, categoryLevel)>
			</cfif><!---<cfif not isQuery(parentCategoriesQuery)>--->

			<!--- Fallback condition --->
			<cfif parentCategoriesQuery.recordcount gte 7>

				<!---There should never be more than 7 rows in this query. Send the data back as is.--->
				<cfreturn parentCategoriesQuery>

			<cfelse><!---<cfif parentCategoriesQuery.recordcount gte 7>--->
				<!--- Set the values of the cells in the query ---> 
				<cfset querySetCell(parentCategoriesQuery, "CategoryId", categoryId, categoryLevel)> 
				<cfset querySetCell(parentCategoriesQuery, "ParentCategoryId", parentCategoryId, categoryLevel)> 
				<cfset querySetCell(parentCategoriesQuery, "Category", category, categoryLevel)> 
				<cfset querySetCell(parentCategoriesQuery, "CategoryLink", application.blog.makeCategoryLink(categoryId), categoryLevel)> 
				<cfset querySetCell(parentCategoriesQuery, "CategoryLevel", categoryLevel, categoryLevel)> 

				<!--- If there is a parentCategoryId, call this function recursively and pass in the new parentCategoryId. Otherwise, return the categoryIdList. Note: we must use a cfreturn to call the function recursively, otherwise the categoryIdList will not be returned properly. --->
				<cfif parentCategoryId>
					<cfreturn getParentCategoryQuery(parentCategoryId,parentCategoriesQuery)>			
				<cfelse>
					<cfreturn parentCategoriesQuery>
				</cfif>

			</cfif><!---<cfif parentCategoriesQuery.recordcount gte 7>--->
						
		<cfelse><!---<cfif arrayLen(getCategory)>--->
			<!--- Return the empty parentCategoriesQuery --->
			<cfreturn parentCategoriesQuery>		
		</cfif><!---<cfif arrayLen(getCategory)>--->

	</cffunction>
	
	<cffunction name="getPageCategories" access="public" returntype="array" output="false"
			hint="Gets all of the categories used by pages.">
		<cfargument name="pageCategoryType" type="string" required="false" default="all" hint="Determines if we should only get the 'parent', 'child' or 'all' of the page categories.">
		<cfargument name="released" type="boolean" required="false" default="true" hint="Only get released categories?">
		<cfargument name="postId" type="string" required="false" default="" hint="Gets the page categories for a given page by the postId">
			
		<cfset var Data = "[]">
			
		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				Category.CategoryId as CategoryId, 
				Category.CategorySubLevel as CategorySubLevel, 
				Category.Category as Category, 
				Category.CategoryDesc as CategoryDesc, 
				Category.CategoryThumbnail as CategoryThumbnail, 
				Category.CategoryLink as CategoryLink
			)
			FROM Category as Category INNER JOIN
			PostCategoryLookup as PostCategoryLookup ON Category.CategoryId = PostCategoryLookup.CategoryRef INNER JOIN
			Post as Post ON PostCategoryLookup.PostRef = Post.PostId
			WHERE Post.IsPage = 1
			<cfif arguments.released>
				AND Post.Released = 1
			</cfif>
			<cfif arguments.pageCategoryType eq 'parent'>
				AND CategorySubLevel = 1
			<cfelseif arguments.pageCategoryType eq 'child'>
				AND CategorySubLevel > 1
			</cfif>
			<cfif len(arguments.postId)>
				AND Post.PostId = <cfqueryparam value="#arguments.postId#" cfsqltype="integer">
			</cfif>
			ORDER BY Category.Category
		</cfquery>
			
		<cfreturn Data>
	</cffunction>
			
	<cffunction name="assignCategory" access="public" returnType="numeric" output="false"
			hint="Assigns postId to a category">
		<cfargument name="postId" type="numeric" required="true">
		<!--- Either the category, categoryId or the categoryUuid must be sent in --->
		<cfargument name="category" type="string" default="" required="false">
		<cfargument name="categoryId" type="numeric" default="" required="false">
		<cfargument name="categoryUuid" type="any" default="" required="false">
		
		<cfset var Data = "">
			
		<!--- Load the category object by the categoryId  --->
		<cfif len(arguments.categoryId) and isNumeric(categoryId)>
			<cfset CategoryRefObj = entityLoadByPK("Category", arguments.categoryId)>
		<cfelseif len(arguments.category)>
			<!--- Load the category object by the category  --->
			<cfset CategoryRefObj = entityLoad("Category", { Category = arguments.category }, "true" )>
		<cfelseif len(arguments.categoryUuid)>
			<!--- Load the category object with the category UUID  --->
			<cfset CategoryRefObj = entityLoad("Category", { CategoryUuid = arguments.categoryUuid }, "true" )>
		</cfif>
			
		<!--- Get the Post Id--->
		<cfset PostRefObj = entityLoad("Post", { PostId = arguments.postId }, "true" )>
		
		<!--- Are both of our objects defined? The entityLoad function will only create an object if the filters match existing records. --->
		<cfif isDefined("CategoryRefObj") and isDefined("PostRefObj")>
			
			<!--- See if the relationship exists. Note: HQL does not like when the primary keys are in a cfqueryparam tag. Sigh. I think that this is OK here. --->
			<cfif isSimpleValue(arguments.postId)>
				<cfquery name="Data" dbtype="hql">
					SELECT new Map(
						PostCategoryLookupId as PostCategoryLookupId
					)
					FROM PostCategoryLookup
					WHERE 0=0
						AND CategoryRef = #CategoryRefObj.getCategoryId()#
						AND PostRef = #arguments.postId#
				</cfquery>

				<cfif arrayLen(Data)>
					<cfreturn Data[1]["PostCategoryLookupId"]>
				<cfelse><!---<cfif arrayLen(Data)>--->
					<!--- Load the entity. --->
					<cfset PostCategoryObj = entityNew("PostCategoryLookup")>
					<!--- Use the entity objects to set the data. --->
					<cfset PostCategoryObj.setCategoryRef(CategoryRefObj)>
					<cfset PostCategoryObj.setPostRef(PostRefObj)>
					<cfset PostCategoryObj.setDate(blogNow())>

					<!--- Save it. Note: updates will automatically occur on persisted objects if the object notices any change. We don't  have to use entity save after the Entity has been loaded and saved. --->
					<cfset EntitySave(PostCategoryObj)>

					<!--- Return the categoryId --->
					<cfreturn PostCategoryObj.getPostCategoryLookupId()>
				</cfif><!---<cfif arrayLen(Data)>--->
			</cfif><!---<cfif isSimpleValue(arguments.postId)>--->
		<cfelse><!---<cfif isDefined("CategoryRefObj") and isDefined("PostRefObj")>--->
			<!--- Return a zero indicating that something went wrong. The category or post does not exist. --->
			<cfreturn 0>
		</cfif><!---<cfif isDefined("CategoryRefObj") and isDefined("PostRefObj")>--->
				
	</cffunction>
					
	<cffunction name="categoryExists" access="public" returnType="boolean" output="false"
			hint="Returns true or false if an entry exists. Used in this cfc and ProxyController.cfc to verify that the category does not exist. Also used in parses.cfm to distinquish between a category and a page when creating the param values">
		<cfargument name="categoryId" type="numeric" required="false">
		<cfargument name="categoryName" type="string" required="false">
		<cfargument name="categoryAlias" type="string" required="false">
			
		<cfquery name="Data" dbtype="hql">
			SELECT 
				CategoryId
			FROM Category
			WHERE 0=0
			<cfif isDefined("arguments.categoryId")>
				AND categoryId = <cfqueryparam value="#arguments.categoryId#" cfsqltype="cf_sql_varchar" maxlength="35">
			</cfif>
			<cfif isDefined("arguments.categoryName")>
				AND Category = <cfqueryparam value="#arguments.categoryName#" cfsqltype="cf_sql_varchar" maxlength="100">
			</cfif>
			<cfif isDefined("arguments.categoryAlias")>
				AND CategoryAlias = <cfqueryparam value="#arguments.categoryAlias#" cfsqltype="cf_sql_varchar" maxlength="75">
			</cfif>
				AND BlogRef = #application.BlogDbObj.getBlogId()#
		</cfquery>
			
		<cfif arrayLen(Data)>
			<cfset categoryFound = true>
		<cfelse>
			<cfset categoryFound = false>
		</cfif>
		
		<cfreturn categoryFound>

	</cffunction>
			
	<cffunction name="postCategoryExists" access="private" returnType="boolean" output="false"
			hint="Returns true or false if the relationship between a post and a category exists. Used to determine whether to insert records into the PostCategoryLookup table in order to prevent duplicate records.">
		<cfargument name="postId" type="numeric" required="true">
		<!--- Either the category, categoryId or the categoryUuid must be sent in --->
		<cfargument name="category" type="string" default="" required="false">
		<cfargument name="categoryId" type="numeric" default="" required="false">
		<cfargument name="categoryUuid" type="any" default="" required="false">
		
		<!--- Preset the data object --->
		<cfset var Data = "[]">
			
		<!--- Load the category object by the categoryId  --->
		<cfif len(arguments.categoryId) and isNumeric(categoryId)>
			<cfset CategoryRefObj = entityLoadByPK("Category", arguments.categoryId)>
		<cfelseif len(arguments.category)>
			<!--- Load the category object by the category  --->
			<cfset CategoryRefObj = entityLoad("Category", { Category = arguments.category }, "true" )>
		<cfelseif len(arguments.categoryUuid)>
			<!--- Load the category object with the category UUID  --->
			<cfset CategoryRefObj = entityLoad("Category", { CategoryUuid = arguments.categoryUuid }, "true" )>
		</cfif>
			
		<!--- Get the Post Id--->
		<cfset PostRefObj = entityLoad("Post", { PostId = arguments.postId }, "true" )>
			
		<!--- Validate the postId as it can't be inside a cfqueryparam with this ORM setup. --->
		<cfif isDefined("CategoryRefObj") and isDefined("PostRefObj") and isSimpleValue(arguments.postId)>
			<cfquery name="Data" dbtype="hql">
				SELECT new Map(
					PostCategoryLookupId as PostCategoryLookupId
				)
				FROM PostCategoryLookup
				WHERE 0=0
					AND CategoryRef = #CategoryRefObj.getCategoryId()#
					AND PostRef = #arguments.postId#
			</cfquery>

			<cfif arrayLen(Data)>
				<cfset postCategoryExists = true>
			<cfelse>
				<cfset postCategoryExists = false>
			</cfif>
		<cfelse>
			<cfset postCategoryExists = false>
		</cfif>
		
		<cfreturn postCategoryExists>

	</cffunction>

	<cffunction name="assignCategories" access="public" returnType="void" output="false"
			hint="Assigns a postId to multiple categories">
		<cfargument name="postId" type="numeric" required="true">
		<cfargument name="categoryids" type="string" required="true">

		<cfset var i=0>

		<!--- Loop through categories --->
		<cfloop index="i" from="1" to="#listLen(arguments.categoryids)#">
			<cfset assignCategory(postId=arguments.postId,categoryUuid=listGetAt(categoryids,i))>
		</cfloop>

	</cffunction>
			
	<cffunction name="addCategory" access="public" returnType="uuid" roles="admin,AddCategory,ManageCategory" output="false"
			hint="Adds a category.">
		<cfargument name="name" type="string" required="true">
		<cfargument name="alias" type="string" required="false">

		<cfset var checkC = "">
		<cfset var uuid = createUUID()>

		<!--- Don't create multiple categories. A new child category may be created programmatically tho. --->
		<cfif categoryExists(name="#arguments.name#")>
			<cfset variables.utils.throw("#arguments.name# already exists as a category.")>
		</cfif>
			
		<!--- Create the alias if it was not sent --->
		<cfif not len(arguments.alias)>
			<!--- If the alias was not sent, create a new SES friendly alias using the category --->
			<cfset arguments.alias = application.blog.makeAlias(arguments.category)>
		</cfif>
			
		<cftransaction>
			<!--- Load the blog table and get the first record (there only should be one record). This will pass back an object with the value of the blogId. --->
			<cfset BlogDbObj = entityLoadByPK("Blog", application.BlogDbObj.getBlogId())>
			<!--- Load the entity. --->
			<cfset CategoryDbObj = entityNew("Category")>
			<!--- Use the entity objects to set the data. --->
			<cfset CategoryDbObj.setBlogRef(blogRef)>
			<cfset CategoryDbObj.setCategoryUuid(uuid)>
			<cfset CategoryDbObj.setCategoryAlias(arguments.alias)>
			<cfset CategoryDbObj.setCategory(arguments.name)>
			<cfset CategoryDbObj.setDate(blogNow())>

			<!--- Save it. Note: updates will automatically occur on persisted objects if the object notices any change. We don't  have to use entity save after the Entity has been loaded and saved. --->
			<cfset EntitySave(CategoryDbObj)>
		</cftransaction>
				
		<!--- Delete the cached archives pods --->
		<cfset flushGalaxieCache(type='category')>

		<cfreturn id>
	</cffunction>

	<cffunction name="saveCategory" access="public" returnType="numeric" output="false"
			hint="Saves a category.">
		<!--- Pass in the categoryId if you want to update the record. The category is always required. --->
		<cfargument name="categoryId" type="any" default="" required="false">
		<cfargument name="parentCategoryId" type="any" default="0" required="false">
		<cfargument name="categoryUuid" type="any" default="" required="false" hint="Used when importing data from previous versions of BlogCfc">
		<cfargument name="category" type="string" required="true">
		<cfargument name="categoryAlias" type="string" default="" required="false">
			
		<!--- Create the alias --->
		<cfif not len(arguments.categoryAlias)>
			<!--- If the alias was not sent, create a new SES friendly alias using the category --->
			<cfset newAlias = application.blog.makeAlias(arguments.category)>
		<cfelse>
			<!--- Check to see if the alias is formatted properly. --->
			<cfif reFind("[^[:alnum:] -]", arguments.categoryAlias)>
				<!--- The alias contains something other than letters, numbers, spaces, or hyphens. Create a new alias using the category and continue. --->
				<!--- Create a new SES friendly alias using the category --->
				<cfset newAlias = application.blog.makeAlias(arguments.category)>
			<cfelse>
				<!--- Use the provided alias --->
				<cfset newAlias = arguments.categoryAlias>
			</cfif>
		</cfif>
					
		<!--- See if the record exists --->
		<cfset getCategory = this.getCategory(category=arguments.category)>
		<cfif arrayLen(getCategory) and isNumeric(getCategory[1]["CategoryId"])>
			<!--- Set the categoryId --->
			<cfset arguments.categoryId = getCategory[1]["CategoryId"]>
		</cfif>
		
		<!--- Insert or update the record. --->
		<cfif len(arguments.categoryId)>
			<cftransaction>
				<!--- Update the record. --->
				<cfquery name="Data" dbtype="hql">
					UPDATE Category
					SET
					<cfif len(arguments.categoryUuid)>
						CategoryUuid = <cfqueryparam value="#arguments.categoryUuid#" cfsqltype="cf_sql_varchar" maxlength="75">,
					</cfif>
					<cfif len(arguments.categoryAlias)>
						CategoryAlias = <cfqueryparam value="#arguments.categoryAlias#" cfsqltype="cf_sql_varchar" maxlength="75">,
					</cfif>
						ParentCategoryRef = <cfqueryparam value="#arguments.parentCategoryId#" cfsqltype="cf_sql_integer">,
						Category = <cfqueryparam value="#arguments.category#" cfsqltype="cf_sql_varchar" maxlength="50">
					WHERE 0=0
						AND CategoryId = <cfqueryparam value="#arguments.categoryId#" cfsqltype="cf_sql_integer">
				</cfquery>
			</cftransaction>
			<cfreturn arguments.categoryId>
				
		<cfelse><!---<cfif len(arguments.categoryId)>--->
			
			<!--- Insert the record --->
			<cfif len(arguments.categoryUuid)>
				<cfset categoryUuid = arguments.categoryUuid>
			<cfelse>
				<cfset categoryUuid = createUUID()>
			</cfif>
			<cftransaction>
				<!--- Create a new category entity --->
				<cfset CategoryDbObj = entityNew("Category")>
				<cfset CategoryDbObj.setCategoryUuid(categoryUuid)>
				<cfset CategoryDbObj.setParentCategoryRef(arguments.parentCategoryId)>
				<cfset CategoryDbObj.setCategory(arguments.category)>
				<cfset CategoryDbObj.setCategoryAlias(newAlias)>
				<cfset CategoryDbObj.setDate(blogNow())> 
				<cfset CategoryDbObj.setBlogRef(application.BlogDbObj)>
				<!---Save it--->
				<cfset EntitySave(CategoryDbObj)>
			</cftransaction>
			
			<!--- Return the new Id --->
			<cfreturn CategoryDbObj.getCategoryId()>
		
		</cfif><!---<cfif len(arguments.categoryId)>--->
					
		<!--- Flush the category cache --->
		<cfset flushGalaxieCache(type='category')>

	</cffunction>
			
	<cffunction name="savePostCategories" access="public" returnType="string" output="false"
			hint="Attaches a list of categories to a given post.">
		<!--- Pass in the categoryId if you want to update the record. The category is always required. --->
		<cfargument name="postId" type="any" default="" required="true">
		<cfargument name="categoryIdList" type="string" required="true">
			
		<!--- Paramaterize the arguments since these are entities and can't use cfqueryparam. --->
		<cfparam name="local.thisPostId" default="#arguments.postId#" type="integer" maxlength="9">
		<cfparam name="local.thisCategoryIdList" default="#arguments.categoryIdList#" type="string" maxlength="35">
		<cfparam name="local.thisBlogId" default="#application.BlogDbObj.getBlogId()#" type="integer" maxlength="9">
	
		<!--- Debugging carriage. Set output to true when debugging. You will have json errors when debugging due to the extra white space --->
		<cfset debug = 0>
			
		<!--- Validation --->
		<cfif !isNumeric(thisPostId)>
			<cfset variables.utils.throw("'#thisPostId#' must be numeric.")>
		</cfif>
		<cfif !isNumeric(thisBlogId)>
			<cfset variables.utils.throw("'#thisBlogId#' must be numeric.")>
		</cfif>

		<!---******************************************************************************************************** 
			Delete categories that are no longer used
		*********************************************************************************************************--->

		<!--- Note: 'PostCategoryLookup.CategoryRef as CategoryId' alone brings back the entire category entity object. --->
		<cfquery name="getCategoriesNotInList" dbtype="hql">
			SELECT new Map (
				PostCategoryLookup.CategoryRef.CategoryId as CategoryId
			)
			FROM  
				PostCategoryLookup as PostCategoryLookup
				JOIN PostCategoryLookup.CategoryRef as Category
				JOIN PostCategoryLookup.PostRef as Post
			WHERE 
				PostCategoryLookup.PostRef = #thisPostId#
				AND PostCategoryLookup.CategoryRef NOT IN (#thisCategoryIdList#)
				AND Post.BlogRef = #thisBlogId#		
		</cfquery>

		<!--- Loop through the recordset and delete these records in the PostCategoryLookup table. Unfortunately there is no clean way that I know of to get a value list from an Orm query, so we will do this one by one. --->
		<cfif arrayLen(getCategoriesNotInList)>
			<cfloop from="1" to="#arrayLen(getCategoriesNotInList)#" index="i">
				<cfset categoryId = getCategoriesNotInList[i]["CategoryId"]>
				<cfif debug><cfdump var="#categoryId#"></cfif>
				<!--- 2026-09-30: this used to delete CategoryRef = #categoryId# for every post on the entire site,
				not just this one - the SELECT above already scopes "categories no longer on this post" to
				PostCategoryLookup.PostRef = #thisPostId#, but the DELETE that ran per category it found was
				missing that same PostRef condition, so saving ANY post that dropped a category (or simply never
				resubmitted one, eg. a stale/missing option in the category multiselect's own datasource) wiped
				that category off every post site-wide that had ever been tagged with it. Confirmed live: the
				site's "Tech" category (a parent with several posts also directly tagged with a child category
				like "ColdFusion and Lucee") lost every historical post except the ones saved after this bug was
				triggered. See [[savepostcategories-global-delete-bug-2026-09-30]]. --->
				<cfquery name="deleteExcessCategories" dbtype="hql">
					DELETE
					FROM
						PostCategoryLookup as PostCategoryLookup
					WHERE
						PostCategoryLookup.PostRef = #thisPostId#
						AND PostCategoryLookup.CategoryRef = #categoryId#
				</cfquery>
			</cfloop>
		</cfif>

		<!---******************************************************************************************************** 
			Determine whether to insert or update the record
		*********************************************************************************************************--->

		<!--- Create a counter --->
		<cfset categoryListCounter = 1>
			
		<!--- Loop through the new category id list. There can be multple categories in this list- the first catgory found is a parent category and every category found later is a subcategory. --->
		<cfloop list="#categoryIdList#" index="i">
			
			<!--- Reset the getPostCategory array prior to making a new query --->
			<cfset getPostCategory = []>
				
			<!--- Determine if this is a parent or child category --->
			<cfif categoryListCounter eq 1>
				<cfset parentCategory = true>
				<!--- The parentCategoryId is 0 --->
				<cfset parentCategoryId = 0>
			<cfelse>
				<cfset parentCategory = false>
				<!--- Get the parentCategoryId, which is the previous CategoryId in the list. --->
				<cfset parentCategoryId = listGetAt(categoryIdList, categoryListCounter-1)>
			</cfif>
			<cfif debug><cfoutput>i:#i# categoryListCounter:#categoryListCounter# parentCategory:#parentCategory# parentCategoryId:#parentCategoryId#</cfoutput><br/></cfif>

			<!--- 
			Determine if this is record is already in the PostCategoryLookup table. However, we also need to get the proper sublevel so we will make a preliminary query based upon the category counter.
			Note: 'PostCategoryLookup.CategoryRef as CategoryId' alone brings back the entire category entity object. 
			--->
			<cfquery name="getPostCategoryAndSubLevel" dbtype="hql">
				SELECT new Map (
					PostCategoryLookup.PostCategoryLookupId as PostCategoryLookupId
				)
				FROM  
					PostCategoryLookup as PostCategoryLookup
					JOIN PostCategoryLookup.CategoryRef as Category
					JOIN PostCategoryLookup.PostRef as Post
				WHERE 
					PostCategoryLookup.PostRef = #thisPostId#
					AND Post.BlogRef = #thisBlogId#		
			</cfquery>
			<cfif debug><cfdump var="#getPostCategoryAndSubLevel#"></cfif>
					
			<!--- Try to get the proper Id by the sublevel --->
			<cfif categoryListCounter lte arrayLen(getPostCategoryAndSubLevel)>
				<cfset thisPostCategoryId = getPostCategoryAndSubLevel[categoryListCounter]["PostCategoryLookupId"]>
				<cfif debug><br/>thisPostCategoryId: <cfoutput>#thisPostCategoryId#</cfoutput><br/></cfif>
					
				<!--- Get the data --->
				<cfquery name="getPostCategory" dbtype="hql">
					SELECT new Map (
						PostCategoryLookup.PostCategoryLookupId as PostCategoryLookupId,
						PostCategoryLookup.CategoryRef.CategoryId as CategoryId,
						PostCategoryLookup.CategoryRef.Category as Category
					)
					FROM  
						PostCategoryLookup as PostCategoryLookup
						JOIN PostCategoryLookup.CategoryRef as Category
						JOIN PostCategoryLookup.PostRef as Post
					WHERE 
						PostCategoryLookup.PostRef = #thisPostId#
						AND PostCategoryLookup.PostCategoryLookupId = #thisPostCategoryId#
						AND Post.BlogRef = #thisBlogId#		
				</cfquery>
				<!---
				Test query
				SELECT     
					PostCategoryLookup.PostCategoryLookupId, 
					Category.ParentCategoryRef, 
					Category.CategorySubLevel, 
					Category.Category
				FROM        PostCategoryLookup INNER JOIN
					  Category ON PostCategoryLookup.CategoryRef = Category.CategoryId
				WHERE PostCategoryLookup.PostRef = 4153
				--->
					
			<cfelse>
				<!--- Set the getPostCategory to null in order to insert a new record. --->
				<cfset getPostCategory = []>
			</cfif>
				
			<cfif debug><cfdump var="#getPostCategory#"><br/></cfif>

			<!---******************************************************************************************************** 
					If the record is not found, insert it into the PostCategoryLookup table. Otherwise leave the current record intact
			*********************************************************************************************************--->
			<cfif arrayLen(getPostCategory) eq 0>
				<cfif debug>Inserting new category <cfoutput>i:#i#</cfoutput><br/><br/></cfif>
				<!--- Load the entities that will be used to populate the PostCategoryLookup entity --->
				<cfset PostDbObj = entityLoadByPK("Post", postId)>
				
				<!---******************************************************************************************************** 

					Update the ParentCategoryRef into the category table
				*********************************************************************************************************--->
				<cftransaction>
					<!--- Get a reference to the category entity --->
					<cfset CategoryDbObj = entityLoadByPK("Category", i)>
					<!--- Update the parentCategoryRef... --->
					<cfset CategoryDbObj.setParentCategoryRef(parentCategoryId)>
					<!--- And save the entity --->
					<cfset EntitySave(CategoryDbObj)>
				</cftransaction>
				
				<!---******************************************************************************************************** 
					Now, create a new post lookup entity
				*********************************************************************************************************--->
				<cftransaction>
					<cfset PostCategoryLookupDbObj = entityNew("PostCategoryLookup")>
					<cfset PostCategoryLookupDbObj.setPostRef(PostDbObj)>
					<cfset PostCategoryLookupDbObj.setCategoryRef(CategoryDbObj)>
					<cfset CategoryDbObj.setCategorySubLevel(categoryListCounter)>
					<cfset PostCategoryLookupDbObj.setDate(blogNow())>
					<!--- Save it --->
					<cfset EntitySave(PostCategoryLookupDbObj)>
				</cftransaction>
					
			<!---******************************************************************************************************** 
					Update the category and PostCategoryLookup tables. 
			*********************************************************************************************************--->
			<cfelse>
				
				<cfif debug><cfoutput>Updating record. i:#i# getPostCategory[1]["Category"]:#getPostCategory[1]["Category"]# PostCategoryLookupId:#getPostCategory[1]["PostCategoryLookupId"]#</cfoutput><br/><br/></cfif>
				
				<!--- Update the ParentCategoryRef and SubLevel into the category table --->
				<cftransaction>
					<!--- Get a reference to the category entity --->
					<cfset CategoryDbObj = entityLoadByPK("Category", i)>
					<!--- Update the parentCategoryRef... --->
					<cfset CategoryDbObj.setParentCategoryRef(parentCategoryId)>
					<!--- Update the sublevel --->
					<cfset CategoryDbObj.setCategorySubLevel(categoryListCounter)>
					<!--- And save the entity --->
					<cfset EntitySave(CategoryDbObj)>
				</cftransaction>
					
				<!--- Update the existing post category lookup record. This needs to be done as the category order may have been changed --->
				<cftransaction>
					<cfset PostCategoryLookupDbObj = entityLoadByPk("PostCategoryLookup", getPostCategory[1]["PostCategoryLookupId"])>
					<cfset PostCategoryLookupDbObj.setCategoryRef(CategoryDbObj)>
					<cfset PostCategoryLookupDbObj.setDate(blogNow())>
					<!--- Save it --->
					<cfset EntitySave(PostCategoryLookupDbObj)>
				</cftransaction>
						
			</cfif>
			<!--- Increment our counter --->
			<cfset categoryListCounter = categoryListCounter + 1>
		</cfloop>
						
		<!--- flush the cache by deleting the cached post files --->
		<cfset flushGalaxieCache(type='post', postId='#arguments.postId#')>
		
		<cfreturn arguments.categoryIdList>

	</cffunction>
					
	<cffunction name="removeCategory" access="public" returnType="void" output="false"
			hint="Deletes a relationshp between a post and a category.">
		<cfargument name="postId" type="numeric" required="true">
		<cfargument name="categoryid" type="numeric" required="true">
			
		<!--- Load the post object --->
		<cfset PostDbObj = entityLoad("Post", { PostId = arguments.postId }, "true" )>
		<!--- Load the category object --->
		<cfset CategoryDbObj = entityLoad("Category", { CategoryUuid = arguments.categoryid }, "true" )>
			
		<!--- Delete the record in the lookup table. --->
		<cfquery name="Data" dbtype="hql">
			DELETE FROM PostCategoryLookup
			WHERE PostRef = #PostDbObj#
			AND CategoryRef = #CategoryDbObj#
		</cfquery>
			
		<!--- flush the cache by deleting the cached archives pods --->
		<cfset flushGalaxieCache(type='category')>

	</cffunction>

	<cffunction name="removeCategories" access="public" returnType="void" output="false"
			hint="Remove all categories from an entry.">
		<cfargument name="postId" type="numeric" required="true">
			
		<!--- Load the post object --->
		<cfset PostDbObj = entityLoad("Post", { PostId = arguments.postId }, "true" )>
			
		<!--- Delete the record in the lookup table. --->
		<cfquery name="Data" dbtype="hql">
			DELETE FROM PostCategoryLookup
			WHERE PostRef = #PostDbObj#
		</cfquery>
			
		<!--- flush the cache by deleting the cached archives pods --->
		<cfset flushGalaxieCache(type='category')>

	</cffunction>

	<cffunction name="deleteCategory" access="public" returnType="void" roles="admin,ManageCategories" output="false"
			hint="Deletes a category.">
		<cfargument name="id" type="uuid" required="true">
			
		<!--- Load the Category entity by the CategoryUuid --->
		<cfset CategoryDbObj = entityLoad("Category", { CategoryUuid = arguments.id }, "true" )>
		<!--- Delete this record --->
		<cfset EntityDelete(CategoryDbObj)>
		<!--- And delete the variable to ensure that the record is deleted from ORM memory. --->
		<cfset void = structDelete( variables, "CategoryDbObj" )>
			
		<!--- flush the cache by deleting the cached archives pods --->
		<cfset flushGalaxieCache(type='category')>

	</cffunction>
			
	<!--- //************************************************************************************************************
			Tags
	//**************************************************************************************************************--->
		
	<cffunction name="getTagList" access="public" returnType="string" output="false" 
			hint="Returns a list of tag id's or names depending upon the listType argument.">
		<cfargument name="listType" type="string" required="true" hint="Either tagList, tagIdList, or tagAliasList. This is  used in the add category admin UI">
			
		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				Tag.TagId as TagId,
				Tag.Tag as Tag, 

				Tag.TagDesc as TagDesc, 
				Tag.TagAlias as TagAlias
				
			)
			FROM Tag
			WHERE 
				BlogRef = #application.BlogDbObj.getBlogId()#
		</cfquery>
		
		<cfif arguments.listType eq 'tagIdList'>
			<cfparam name="local.tagIdList" default="">
			<cfif arrayLen(Data)>
				<!--- Loop through the array and get the roles --->
				<cfloop from="1" to="#arrayLen(Data)#" index="i">
					<cfif i lt arrayLen(Data)>
						<cfset tagIdList = tagIdList & Data[i]["TagId"] & ",">
					<cfelse>
						<cfset tagIdList = tagIdList & Data[i]["TagId"]>
					</cfif>
				</cfloop>
			</cfif> 
			<!--- Return the list of id's --->
			<cfreturn tagIdList>
				
		<cfelseif listType eq 'tagList'>
			<cfparam name="local.tagList" default="">
			<cfif arrayLen(Data)>
				<!--- Loop through the array and get the roles --->
				<cfloop from="1" to="#arrayLen(Data)#" index="i">
					<cfif i lt arrayLen(Data)>
						<cfset tagList = tagList & Data[i]["Tag"] & ",">
					<cfelse>
						<cfset tagList = tagList & Data[i]["Tag"]>
					</cfif>
				</cfloop>
			</cfif> 
			<!--- Return the list of categories --->
			<cfreturn tagList>
				
		<cfelseif arguments.listType eq 'tagAliasList'>
			<cfparam name="local.tagAliasList" default="">
			<cfif arrayLen(Data)>
				<!--- Loop through the array and get the roles --->
				<cfloop from="1" to="#arrayLen(Data)#" index="i">
					<cfif i lt arrayLen(Data)>
						<cfset tagAliasList = tagAliasList & Data[i]["TagAlias"] & ",">
					<cfelse>
						<cfset tagAliasList = tagAliasList & Data[i]["TagAlias"]>
					</cfif>
				</cfloop>
			</cfif> 
			<!--- Return the list of id's --->
			<cfreturn tagAliasList>
		</cfif>
						
	</cffunction>

	<cffunction name="getTag" access="public" returnType="array" output="false" 
			hint="Returns an array containing the tag name and alias for a specific blog entry. This is used in coreLogic.cfm, blogContentHtml.cfm, adminInterface.cfm, parsesses.cfm and xmlpc.cfm along with other places.">
		<!--- All of the types are strings as empty strings are passed in --->
		<cfargument name="tagId" type="string" default="" required="false">
		<cfargument name="tagUuid" type="string" default="" required="false">
		<cfargument name="tag" type="string" default="" required="false">
		<cfargument name="tagAlias" type="string" default="" required="false">
		<cfset var Data = "[]">
			
		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				Tag.TagId as TagId,
				Tag.Tag as Tag, 
				Tag.Tag as TagDesc, 
				Tag.TagAlias as TagAlias,
				Tag.TagUuid as TagUuid
			)
			FROM Tag as Tag
			WHERE 0=0
			<cfif len(arguments.tagId)>
				AND TagId = <cfqueryparam value="#arguments.tagId#" cfsqltype="cf_sql_integer">
			</cfif>
			<cfif len(arguments.tagUuid)>
				AND TagUuid = <cfqueryparam value="#arguments.tagUuid#" cfsqltype="cf_sql_varchar" maxlength="75">
			</cfif>
			<cfif len(arguments.tag)>
				AND Tag.Tag = <cfqueryparam value="#arguments.tag#" cfsqltype="cf_sql_varchar" maxlength="125">
			</cfif>
			<cfif len(arguments.tagAlias)>
				AND TagAlias = <cfqueryparam value="#arguments.tagAlias#" cfsqltype="cf_sql_varchar" maxlength="75">
			</cfif>
				AND BlogRef = #application.BlogDbObj.getBlogId()#
		</cfquery>
		
		<cfreturn Data>

	</cffunction>
			
	<cffunction name="getTags" access="public" returnType="array" output="false" 
			hint="Returns a query containing all of the tags as well as their count for a specified blog. This is uses in the search.cfm, searchResults.cfm, ProxyController.cfc, adminInterface.cfm xmlrpc.cfm and blogContentHtml.cfm templates">
		<cfset var getTags = []>
		<cfset var getTotal = "">

		<cfquery name="getTags" dbtype="hql">
			SELECT DISTINCT new Map (
				Tag.TagId as TagId,
				Tag.TagUuid as TagUuid,
				Tag.Tag as Tag,
				Tag.TagAlias as TagAlias,
				'' as PostCount
			)
			FROM  
				Tag as Tag
			WHERE 
				0=0
				AND Tag.BlogRef = #application.BlogDbObj.getBlogId()#	
			ORDER BY Tag
		</cfquery>
		<!---<cfdump var="#getCategories#">--->

		<!--- Get the post count for every tag in a single query instead of running one query per tag in a loop. Same N+1 pattern (and same fix) as getCategories()/getCategoriesForGrid() above - this is called from blogContentHtml.cfm on essentially every post view, so the per-tag queries contributed to the same production SQL Server deadlocks under concurrent traffic. --->
		<cfif arrayLen(getTags)>

			<cfquery name="getAllTagPostCounts" dbtype="hql">
				SELECT new Map (
					Tag.TagId as TagId,
					count(Post.PostId) as PostCount
				)
				FROM
					PostTagLookup as PostTagLookup
					JOIN PostTagLookup.TagRef as Tag
					JOIN PostTagLookup.PostRef as Post
				WHERE
					Released = 1
					AND Post.Remove = <cfqueryparam value="0" cfsqltype="cf_sql_bit">
					AND Post.BlogRef = #application.BlogDbObj.getBlogId()#
					AND Tag.BlogRef = #application.BlogDbObj.getBlogId()#
				GROUP BY
					Tag.TagId
			</cfquery>

			<!--- Build a TagId -> PostCount lookup so every tag can be populated in a single pass. --->
			<cfset postCountByTagId = structNew()>
			<cfloop from="1" to="#arrayLen(getAllTagPostCounts)#" index="i">
				<cfset postCountByTagId[getAllTagPostCounts[i]["TagId"]] = getAllTagPostCounts[i]["PostCount"]>
			</cfloop>

			<cfloop from="1" to="#arrayLen(getTags)#" index="i">

				<cfset tagId = getTags[i]["TagId"]>

				<!--- Set the post count --->
				<cfif structKeyExists(postCountByTagId, tagId) and isNumeric(postCountByTagId[tagId])>
					<cfset postCount = postCountByTagId[tagId]>
				<cfelse>
					<cfset postCount = 0>
				</cfif>
				<!--- postCount: <cfoutput>#postCount#</cfoutput> --->

				<!--- Modify the array values and add the post count --->
				<cfset getTags[i]["PostCount"] = postCount>
			</cfloop>
		</cfif><!---<cfif arrayLen(getTags)>--->

		<cfreturn getTags>
		
	</cffunction>
			
	<cffunction name="getTagsForGrid" access="public" returnType="array" output="false" 
			hint="Returns a query containing all of the tags as well as their count for a specified blog. This is used in ProxyController.cfc and the tags grid">
		<cfargument name="tag" type="string" required="false" default="">
		<cfargument name="alias" type="string" required="false" default="">
		<cfargument name="date" type="string" required="false" default="">
			
		<cfset var getTags = []>
		<cfset var getTotal = "">

		<!--- Note: caching may no longer be necessary here as the new ORM logic should fix some of the performance issues of the original ad-hoc BlogCfc query. --->
		<cfif structKeyExists(variables, "tagCache") and arguments.usecache>
			<cfreturn variables.tagCache>
		</cfif>

		<cfquery name="getTags" dbtype="hql">
			SELECT new Map (
				Tag.TagId as TagId,
				Tag.TagUuid as TagUuid,
				Tag.Tag as Tag,
				Tag.TagAlias as TagAlias,

				'' as PostCount,
				Tag.Date as Date
			)
			FROM  
				Tag as Tag
			WHERE 
				0=0
			<cfif arguments.tag neq ''>
				AND Tag.Tag LIKE <cfqueryparam value="%#arguments.tag#%">
			</cfif>
			<cfif arguments.alias neq ''>
				AND Tag.TagAlias LIKE <cfqueryparam value="%#arguments.alias#%">
			</cfif>
			<cfif arguments.date neq ''>
				AND Tag.Date LIKE <cfqueryparam value="%#arguments.date#%">
			</cfif>
				AND Tag.BlogRef = #application.BlogDbObj.getBlogId()#
			<!--- In name order (11-02): there was no order, so the Tags grid showed them as the database returned them. --->
			ORDER BY Tag.Tag
		</cfquery>
		<!---<cfdump var="#getCategories#">--->

		<!--- Get the post count for every tag in a single query instead of running one query per tag in a loop (see getTags() above - identical N+1 pattern, fixed the same way, for the same production-deadlock reason). --->
		<cfif arrayLen(getTags)>

			<cfquery name="getAllTagPostCounts" dbtype="hql">
				SELECT new Map (
					Tag.TagId as TagId,
					count(Post.PostId) as PostCount
				)
				FROM
					PostTagLookup as PostTagLookup
					JOIN PostTagLookup.TagRef as Tag
					JOIN PostTagLookup.PostRef as Post
				WHERE
					Released = 1
					AND Post.Remove = <cfqueryparam value="0" cfsqltype="cf_sql_bit">
					AND Tag.BlogRef = #application.BlogDbObj.getBlogId()#
				GROUP BY
					Tag.TagId
			</cfquery>

			<!--- Build a TagId -> PostCount lookup so every tag can be populated in a single pass. --->
			<cfset postCountByTagId = structNew()>
			<cfloop from="1" to="#arrayLen(getAllTagPostCounts)#" index="i">
				<cfset postCountByTagId[getAllTagPostCounts[i]["TagId"]] = getAllTagPostCounts[i]["PostCount"]>
			</cfloop>

			<cfloop from="1" to="#arrayLen(getTags)#" index="i">

				<cfset tagId = getTags[i]["TagId"]>

				<!--- Set the post count --->
				<cfif structKeyExists(postCountByTagId, tagId)>
					<cfset postCount = postCountByTagId[tagId]>
				<cfelse>
					<cfset postCount = 0>
				</cfif>
				<!--- postCount: <cfoutput>#postCount#</cfoutput> --->

				<!--- Modify the array values and add the post count --->
				<cfset getTags[i]["PostCount"] = postCount>
			</cfloop>
		</cfif><!---<cfif arrayLen(getTags)>--->
		
		<cfreturn getTags>
		
	</cffunction>

	<cffunction name="getTagsForPost" access="public" returnType="array" output="false" 
			hint="Returns a array containing all of the categories for a specific blog entry. Used in the adminInterface.cfm and xmlrpc.cfm templates">
		<cfargument name="postId" type="numeric" required="true">
		<cfset var Data = "[]">

		<cfif not postExists(arguments.postId)>
			<cfset variables.utils.throw("'#arguments.postId#' does not exist.")>
		</cfif>		

		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				Tag.TagId as TagId,
				Tag.TagUuid as TagUuid, 
				Tag.Tag as Tag
			)
			FROM 
				PostTagLookup as PostTagLookup,
				Tag as Tag
			WHERE 
				PostTagLookup.TagRef = Tag.TagId
				AND PostTagLookup.PostRef = #arguments.postId#		
		</cfquery>

		<cfreturn Data>

	</cffunction>
			
	<cffunction name="getTagsByPostId" access="public" returntype="array" output="false"
		hint="Returns the tags for a given post id. Used in the blogContentHtml.cfm and Blog.cfc templates">	
		<cfargument name="postId" type="numeric" required="true">
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var Data = "">
			
		<!--- Get the categories. --->
		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				Tag.TagId as TagId,
				Tag.TagUuid as TagUuid, 
				Tag.Tag as Tag
			)
			FROM 
				PostTagLookup as PostTagLookup,
				Tag as Tag
			WHERE 
				PostTagLookup.TagRef = Tag.TagId
				<!--- Pass in the PostId --->
				AND PostTagLookup.PostRef = #arguments.postId#
		</cfquery>
			
		<cfreturn Data>
			
	</cffunction>
			
	<cffunction name="tagExists" access="private" returnType="boolean" output="false"
			hint="Returns true or false if an entry exists. Used in this cfc and ProxyController.cfc to verify that the category does not exist.">
		<cfargument name="id" type="uuid" required="false">
		<cfargument name="name" type="string" required="false">
		<cfset var checkC = "">

		<!--- must pass either ID or name, but not obth --->
		<cfif (not isDefined("arguments.id") and not isDefined("arguments.name")) or (isDefined("arguments.id") and isDefined("arguments.name"))>
			<cfset variables.utils.throw("tagExists method must be passed id or name, but not both.")>
		</cfif>
			
		<cfquery name="Data" dbtype="hql">
			SELECT 
				TagId
			FROM Tag
			WHERE 0=0
			<cfif isDefined("arguments.id")>
				AND TagUuid = <cfqueryparam value="#arguments.id#" cfsqltype="cf_sql_varchar" maxlength="35">
			</cfif>
			<cfif isDefined("arguments.name")>
				AND Tag = <cfqueryparam value="#arguments.name#" cfsqltype="cf_sql_varchar" maxlength="100">
			</cfif>
				AND BlogRef = #application.BlogDbObj.getBlogId()#
		</cfquery>
			
		<cfif arrayLen(Data)>
			<cfset TagFound = true>
		<cfelse>
			<cfset TagFound = false>
		</cfif>
		
		<cfreturn TagFound>

	</cffunction>
			
	<cffunction name="postTagExists" access="private" returnType="boolean" output="false"
			hint="Returns true or false if the relationship between a post and a tag exists. Used to determine whether to insert records into the PostTagLookup table in order to prevent duplicate records.">
		<cfargument name="postId" type="numeric" required="true">
		<!--- Either the tag, tagId or the tagUuid must be sent in --->
		<cfargument name="tag" type="string" default="" required="false">
		<cfargument name="tagId" type="numeric" default="" required="false">
		<cfargument name="tagUuid" type="any" default="" required="false">
			
		<!--- Load the tag object by the tagId  --->
		<cfif len(arguments.tagId) and isNumeric(tagId)>
			<cfset TagRefObj = entityLoadByPK("Tag", arguments.tagId)>
		<cfelseif len(arguments.tag)>
			<!--- Load the tag object by the tag  --->
			<cfset TagRefObj = entityLoad("Tag", { Tag = arguments.tag }, "true" )>
		<cfelseif len(arguments.tagUuid)>
			<!--- Load the tag object with the tag UUID  --->
			<cfset TagRefObj = entityLoad("Tag", { TagUuid = arguments.tagUuid }, "true" )>
		</cfif>
			
		<!--- Get the Post Id--->
		<cfset PostRefObj = entityLoad("Post", { PostId = arguments.postId }, "true" )>
			
		<cfif isDefined("TagRefObj") and isDefined("PostRefObj")>
			<cfquery name="Data" dbtype="hql">
				SELECT new Map(
					PostTagLookupId as PostTagLookupId
				)
				FROM PostTagLookup
				WHERE 0=0
					AND TagRef = #TagRefObj.getTagId()#
					AND PostRef = #arguments.postId#
			</cfquery>

			<cfif arrayLen(Data)>
				<cfset postTagExists = true>
			<cfelse>
				<cfset postTagExists = false>
			</cfif>
		<cfelse>
			<cfset postTagExists = false>
		</cfif>
		
		<cfreturn postTagExists>

	</cffunction>
			
	<cffunction name="assignTag" access="public" returnType="numeric" output="false"
			hint="Assigns postId to a Tag">
		<cfargument name="postId" type="numeric" required="true">
		<!--- Either the Tag, TagId or the TagUuid must be sent in --->
		<cfargument name="tag" type="string" default="" required="false">
		<cfargument name="tagId" type="numeric" default="" required="false">
		<cfargument name="tagUuid" type="any" default="" required="false">
		
		<cfset var Data = "">
			
		<!--- Load the Tag object by the TagId  --->
		<cfif len(arguments.tagId) and isNumeric(tagId)>
			<cfset TagRefObj = entityLoadByPK("Tag", arguments.TagId)>
		<cfelseif len(arguments.tag)>
			<!--- Load the tag object by the tag  --->
			<cfset TagRefObj = entityLoad("Tag", { Tag = arguments.tag }, "true" )>
		<cfelseif len(arguments.tagUuid)>
			<!--- Load the tag object with the tag UUID  --->
			<cfset TagRefObj = entityLoad("Tag", { TagUuid = arguments.tagUuid }, "true" )>
		</cfif>
			
		<!--- Get the Post Id--->
		<cfset PostRefObj = entityLoad("Post", { PostId = arguments.postId }, "true" )>
		
		<!--- Are both of our objects defined? The entityLoad function will only create an object if the filters match existing records. --->
		<cfif isDefined("TagRefObj") and isDefined("PostRefObj")>
			
			<!--- See if the relationship exists. Note: HQL does not like when the primary keys are in a cfqueryparam tag. Sigh. I think that this is OK here. --->
			<cfquery name="Data" dbtype="hql">
				SELECT new Map(
					PostTagLookupId as PostTagLookupId
				)
				FROM PostTagLookup
				WHERE 0=0
					AND TagRef = #TagRefObj.getTagId()#
					AND PostRef = #arguments.postId#
			</cfquery>

			<cfif arrayLen(Data)>
				<cfreturn Data[1]["PostTagLookupId"]>
			<cfelse><!---<cfif arrayLen(Data)>--->
				<!--- Load the entity. --->
				<cfset PostTagObj = entityNew("PostTagLookup")>
				<!--- Use the entity objects to set the data. --->
				<cfset PostTagObj.setTagRef(TagRefObj)>
				<cfset PostTagObj.setPostRef(PostRefObj)>
				<cfset PostTagObj.setDate(blogNow())>

				<!--- Save it. Note: updates will automatically occur on persisted objects if the object notices any change. We don't  have to use entity save after the Entity has been loaded and saved. --->
				<cfset EntitySave(PostTagObj)>

				<!--- Return the TagId --->
				<cfreturn PostTagObj.getPostTagLookupId()>
			</cfif><!---<cfif arrayLen(Data)>--->
		<cfelse><!---<cfif isDefined("TagRefObj") and isDefined("PostRefObj")>--->
			<!--- Return a zero indicating that something went wrong. The Tag or post does not exist. --->
			<cfreturn 0>
		</cfif><!---<cfif isDefined("TagRefObj") and isDefined("PostRefObj")>--->
			
		<!--- There is nothing to flush, tags don't have a pod as yet. --->
				
	</cffunction>

	<cffunction name="assignTags" access="public" returnType="void" output="false"
			hint="Assigns a postId to multiple categories">
		<cfargument name="postId" type="numeric" required="true">
		<cfargument name="tagids" type="string" required="true">

		<cfset var i=0>

		<!--- Loop through categories --->
		<cfloop index="i" from="1" to="#listLen(arguments.tagids)#">
			<cfset assignTag(postId=arguments.postId,tagUuid=listGetAt(tagids,i))>
		</cfloop>
			
		<!--- Tags don't have a pod, there is nothing to flush in the cache --->

	</cffunction>
			
	<cffunction name="addTag" access="public" returnType="uuid" roles="admin,AddTag,ManageTag" output="false"
			hint="Adds a tag.">
		<cfargument name="name" type="string" required="true">
		<cfargument name="alias" type="string" required="false">

		<cfset var checkC = "">
		<cfset var uuid = createUUID()>

		<cfif tagExists(name="#arguments.name#")>
			<cfset variables.utils.throw("#arguments.name# already exists as a tag.")>
		</cfif>
			
		<!--- Create the alias if it was not sent --->
		<cfif not len(arguments.alias)>
			<!--- If the alias was not sent, create a new SES friendly alias using the tag --->
			<cfset arguments.alias = application.blog.makeAlias(arguments.tag)>
		</cfif>
			
		<cftransaction>
			<!--- Load the blog table and get the first record (there only should be one record). This will pass back an object with the value of the blogId. --->
			<cfset BlogDbObj = entityLoadByPK("Blog", application.BlogDbObj.getBlogId())>
			<!--- Load the entity. --->
			<cfset TagDbObj = entityNew("Tag")>
			<!--- Use the entity objects to set the data. --->
			<cfset TagDbObj.setBlogRef(blogRef)>
			<cfset TagDbObj.setTagUuid(uuid)>
			<cfset TagDbObj.setTagAlias(arguments.alias)>
			<cfset TagDbObj.setTag(arguments.name)>
			<cfset TagDbObj.setDate(blogNow())>

			<!--- Save it. Note: updates will automatically occur on persisted objects if the object notices any change. We don't  have to use entity save after the Entity has been loaded and saved. --->
			<cfset EntitySave(TagDbObj)>
		</cftransaction>
				
		<!--- Tags don't have a pod, there is nothing to flush in the cache --->

		<cfreturn id>
	</cffunction>

	<cffunction name="saveTag" access="public" returnType="numeric" output="false"
			hint="Saves a tag.">
		<!--- Pass in the tagId if you want to update the record. The tag is always required. --->
		<cfargument name="tagId" type="any" default="" required="false">
		<cfargument name="tagUuid" type="any" default="" required="false" hint="Used when importing data from previous versions of BlogCfc">
		<cfargument name="tag" type="string" required="true">
		<cfargument name="tagAlias" type="string" default="" required="false">
			
		<!--- Create the alias --->
		<cfif not len(arguments.tagAlias)>
			<!--- If the alias was not sent, create a new SES friendly alias using the tag --->
			<cfset newAlias = application.blog.makeAlias(arguments.tag)>
		<cfelse>
			<!--- Check to see if the alias is formatted properly. --->
			<cfif reFind("[^[:alnum:] -]", arguments.tagAlias)>
				<!--- The alias contains something other than letters, numbers, spaces, or hyphens. Create a new alias using the tag and continue. --->
				<!--- Create a new SES friendly alias using the tag --->
				<cfset newAlias = application.blog.makeAlias(arguments.tag)>
			<cfelse>
				<!--- Use the provided alias --->
				<cfset newAlias = arguments.tagAlias>
			</cfif>
		</cfif>
					
		<!--- See if the record exists --->
		<cfset getTag = this.getTag(tag=arguments.tag)>
		<cfif arrayLen(getTag) and isNumeric(getTag[1]["TagId"])>
			<!--- Set the TagId --->
			<cfset arguments.tagId = getTag[1]["TagId"]>
		</cfif>
		
		<!--- Insert or update the record. --->
		<cfif len(arguments.tagId)>
			<cftransaction>
				<!--- Update the record. --->
				<cfquery name="Data" dbtype="hql">
					UPDATE Tag
					SET
					<cfif len(arguments.tagUuid)>
						TagUuid = <cfqueryparam value="#arguments.tagUuid#" cfsqltype="cf_sql_varchar" maxlength="75">,
					</cfif>
					<cfif len(arguments.tagAlias)>
						TagAlias = <cfqueryparam value="#arguments.tagAlias#" cfsqltype="cf_sql_varchar" maxlength="75">,
					</cfif>
						Tag = <cfqueryparam value="#arguments.tag#" cfsqltype="cf_sql_varchar" maxlength="50">
					WHERE 0=0
						AND TagId = <cfqueryparam value="#arguments.tagId#" cfsqltype="cf_sql_integer">
				</cfquery>
			</cftransaction>
			<cfreturn arguments.tagId>
				
		<cfelse><!---<cfif len(arguments.tagId)>--->
			
			<!--- Insert the record --->
			<cfif len(arguments.tagUuid)>
				<cfset tagUuid = arguments.tagUuid>
			<cfelse>
				<cfset tagUuid = createUUID()>
			</cfif>
			<cftransaction>
				<!--- Create a new tag entity --->
				<cfset TagDbObj = entityNew("Tag")>
				<cfset TagDbObj.setTagUuid(TagUuid)>
				<cfset TagDbObj.setTag(arguments.tag)>
				<cfset TagDbObj.setTagAlias(newAlias)>
				<cfset TagDbObj.setDate(blogNow())> 
				<cfset TagDbObj.setBlogRef(application.BlogDbObj)>
				<!---Save it--->
				<cfset EntitySave(TagDbObj)>
			</cftransaction>
			
			<!--- Return the new Id --->
			<cfreturn TagDbObj.getTagId()>
		
		</cfif><!---<cfif len(arguments.tag)>--->
					
		<!--- Tags don't have a pod, there is nothing to flush in the cache --->

	</cffunction>
			
	<cffunction name="savePostTags" access="public" returnType="string" output="false"
			hint="Attaches a list of categories to a given post.">
		<!--- Pass in the tagId if you want to update the record. The tag is always required. --->
		<cfargument name="postId" type="any" default="" required="true">
		<cfargument name="tagIdList" type="string" required="true">
			
		<!--- Paramaterize the arguments since these are entities and can't use cfqueryparam. --->
		<cfparam name="local.thisPostId" default="#arguments.postId#" type="integer" maxlength="9">
		<cfparam name="local.thisTagIdList" default="#arguments.tagIdList#" type="string" maxlength="35">
		<cfparam name="local.thisBlogId" default="#application.BlogDbObj.getBlogId()#" type="integer" maxlength="9">
	
		<!---Debugging carriage--->
		<cfset debug = 0>

		<!---******************************************************************************************************** 
			Delete categories that are no longer used
		*********************************************************************************************************--->

		<!--- Note: 'PostTagLookup.TagRef as TagId' alone brings back the entire Tag entity object. --->
		<cfquery name="getTagsNotInList" dbtype="hql">
			SELECT new Map (
				PostTagLookup.TagRef.TagId as TagId
			)
			FROM  
				PostTagLookup as PostTagLookup
				JOIN PostTagLookup.TagRef as Tag
				JOIN PostTagLookup.PostRef as Post
			WHERE 
				PostTagLookup.PostRef = #thisPostId#
				AND PostTagLookup.TagRef NOT IN (#thisTagIdList#)
				AND Post.BlogRef = #thisBlogId#		

		</cfquery>

		<!--- Loop through the recordset and delete these records in the PostTagLookup table. Unfortunately there is no clean way that I know of to get a value list from an Orm query, so we will do this one by one. --->
		<cfif arrayLen(getTagsNotInList)>
			<cfloop from="1" to="#arrayLen(getTagsNotInList)#" index="i">
				<cfset tagId = getTagsNotInList[i]["TagId"]>
				<cfif debug><cfdump var="#tagId#"></cfif>
				<!--- 2026-09-30: sibling of the savePostCategories() bug fixed the same day (see
				[[savepostcategories-global-delete-bug-2026-09-30]]) - this DELETE was missing the same PostRef
				scope the SELECT above it already has, so saving any post that dropped a tag wiped that tag off
				every post site-wide that had ever been tagged with it, not just this one. --->
				<cfquery name="deleteExcessTags" dbtype="hql">
					DELETE
					FROM
						PostTagLookup as PostTagLookup
					WHERE
						PostTagLookup.PostRef = #thisPostId#
						AND PostTagLookup.TagRef = #tagId#
				</cfquery>
			</cfloop>
		</cfif>

		<!---******************************************************************************************************** 
			Determine whether to insert the record
		*********************************************************************************************************--->

		<!--- Loop through the new tag id list --->
		<cfloop list="#tagIdList#" index="i">
			<cfif debug><cfoutput>i: #i#</cfoutput><br/></cfif>

			<!---Reset the getPostTag array prior to making a new query--->
			<cfset getPostTag = []>

			<!--- 
			Determine if this is record is already in the PostTagLookup table. 
			Note: 'PostTagLookup.TagRef as TagId' alone brings back the entire tag entity object. 
			--->
			<cfquery name="getPostTag" dbtype="hql">
				SELECT new Map (
					PostTagLookup.TagRef.TagId as TagId
				)
				FROM  
					PostTagLookup as PostTagLookup
					JOIN PostTagLookup.TagRef as Tag
					JOIN PostTagLookup.PostRef as Post
				WHERE 
					PostTagLookup.PostRef = #thisPostId#
					AND PostTagLookup.TagRef = #i#
					AND Post.BlogRef = #thisBlogId#		
			</cfquery>
			<cfif debug><cfdump var="#getPostTag#"></cfif>

			<!--- If the record is not found, insert it. Otherwise leave the current record intact. --->
			<cfif arrayLen(getPostTag) eq 0>
				<cfif debug>Insert tagId: <cfoutput>#i#</cfoutput></cfif>
				<!--- Load the entities that will be used to populate the PostTagLookup entity --->
				<cfset PostDbObj = entityLoadByPK("Post", postId)>
				<cfset TagDbObj = entityLoadByPK("Tag", i)>

				<!--- Create a new post lookup entity --->
				<cfset PostTagLookupDbObj = entityNew("PostTagLookup")>
				<cfset PostTagLookupDbObj.setPostRef(PostDbObj)>
				<cfset PostTagLookupDbObj.setTagRef(TagDbObj)>
				<cfset PostTagLookupDbObj.setDate(blogNow())>
				<!--- Save it --->
				<<cfset EntitySave(PostTagLookupDbObj)>
			</cfif>

		</cfloop>
					
		<!--- Tags don't have a pod, there is nothing to flush in the cache --->
		
		<cfreturn arguments.tagIdList>

	</cffunction>
					
	<cffunction name="removeTag" access="public" returnType="void" output="false"
			hint="Deletes a relationshp between a post and a tag.">
		<cfargument name="postId" type="numeric" required="true">
		<cfargument name="tagId" type="numeric" required="true">
			
		<!--- Load the post object --->
		<cfset PostDbObj = entityLoad("Post", { PostId = arguments.postId }, "true" )>
		<!--- Load the tag object --->
		<cfset TagDbObj = entityLoad("Tag", { TagUuid = arguments.tagId }, "true" )>
			
		<!--- Delete the record in the lookup table. --->
		<cfquery name="Data" dbtype="hql">
			DELETE FROM PostTagLookup
			WHERE PostRef = #PostDbObj#
			AND TagRef = #TagDbObj#
		</cfquery>
			
		<!--- Tags don't have a pod, there is nothing to flush in the cache --->

	</cffunction>

	<cffunction name="removeTags" access="public" returnType="void" output="false"
			hint="Remove all tags from an entry.">
		<cfargument name="postId" type="numeric" required="true">
			
		<!--- Load the post object --->
		<cfset PostDbObj = entityLoad("Post", { PostId = arguments.postId }, "true" )>
			
		<!--- Delete the record in the lookup table. --->
		<cfquery name="Data" dbtype="hql">
			DELETE FROM PostTagLookup
			WHERE PostRef = #PostDbObj#

		</cfquery>
			
		<!--- Tags don't have a pod, there is nothing to flush in the cache --->

	</cffunction>

	<cffunction name="deleteTag" access="public" returnType="void" roles="admin,ManageTags" output="false"
			hint="Deletes a tag.">
		<cfargument name="id" type="uuid" required="true">
			
		<!--- Load the tag entity by the TagUuid --->
		<cfset TagDbObj = entityLoad("Tag", { TagUuid = arguments.id }, "true" )>
		<!--- Delete this record --->
		<cfset EntityDelete(TagDbObj)>
		<!--- And delete the variable to ensure that the record is deleted from ORM memory. --->
		<cfset void = structDelete( variables, "TagDbObj" )>
			
		<!--- Tags don't have a pod, there is nothing to flush in the cache --->

	</cffunction>
			
	<!--- //************************************************************************************************************
			Comments
	//**************************************************************************************************************--->

	<cffunction name="getComment" access="public" returnType="array" output="false"
			hint="Gets a specific comment by the commentId.">
		<cfargument name="commentId" type="numeric" required="true">
		
		<cfset var Data = "[]">
			
		<cftransaction>
			
			<cfquery name="Data" dbtype="hql">
				SELECT new Map (
					Comment.CommentId as CommentId,
					Post.PostId as PostId,
					Post.PostUuid as PostUuid,
					Post.Title as PostTitle,
					Post.PostAlias as PostAlias,
					Comment.CommentUuid as CommentUuid,
					Comment.Comment as Comment,
					User.UserName as UserName,
					Commenter.FullName as CommenterFullName,
					Commenter.Email as CommenterEmail,
					Commenter.Website as CommenterWebsite,
					Comment.DatePosted as DatePosted,
					Comment.Subscribe as Subscribe,
					Comment.Moderated as Moderated,
					Comment.Approved as Approved,
					Comment.Promote as Promote,
					Comment.Hide as Hide,
					Comment.Spam as Spam,
					Comment.Remove as Remove
				)
				FROM 
					Comment as Comment
					LEFT OUTER JOIN Comment.UserRef as User
					LEFT OUTER JOIN Comment.CommenterRef as Commenter
					JOIN Comment.PostRef as Post
				WHERE 0 = 0
					AND Comment.CommentId = <cfqueryparam value="#arguments.commentId#" cfsqltype="integer">
			</cfquery>
			
		</cftransaction>

		<cfreturn Data>

	</cffunction>
			
	<cffunction name="getCommentByDate" access="public" returnType="array" output="false"
			hint="Gets a specific comment by the date including milliseconds.">
		<cfargument name="datePosted" type="string" required="true">
		
		<cfset var Data = "[]">
			
		<cftransaction>
			
			<cfquery name="Data" dbtype="hql">
				SELECT new Map (
					Comment.CommentId as CommentId,
					Post.PostId as PostId,
					Post.PostUuid as PostUuid,
					Post.Title as PostTitle,
					Post.PostAlias as PostAlias,
					Comment.CommentUuid as CommentUuid,
					Comment.Comment as Comment,
					User.UserName as UserName,
					Commenter.FullName as CommenterFullName,
					Commenter.Email as CommenterEmail,
					Commenter.Website as CommenterWebsite,
					Comment.DatePosted as DatePosted,
					Comment.Subscribe as Subscribe,
					Comment.Moderated as Moderated,
					Comment.Approved as Approved,
					Comment.Promote as Promote,
					Comment.Hide as Hide,
					Comment.Spam as Spam,
					Comment.Remove as Remove
				)
				FROM 
					Comment as Comment
					LEFT OUTER JOIN Comment.UserRef as User
					LEFT OUTER JOIN Comment.CommenterRef as Commenter
					JOIN Comment.PostRef as Post
				WHERE 0 = 0
					<!--- Note: with ACF- this does not work with a cfqueryparam. However, with Lucee, it does. Using ACF, I have tried everything trying to match a certain date/time with ORM and a cfquery parmams- its probably a stupid CF ORM thing. I have some validation below. --->
			<cfif len(arguments.datePosted) lt 125 and isSimpleValue(arguments.datePosted)>
				<cfif application.serverProduct eq 'Lucee'>
					AND Comment.DatePosted = <cfqueryparam value="#dateTimeFormat(now())#" cfsqltype="timestamp">
				<cfelse>
					AND Comment.DatePosted = '#dateTimeFormat(arguments.datePosted, "medium")#'
				</cfif>
			</cfif>
			</cfquery>
			
		</cftransaction>


		<cfreturn Data>

	</cffunction>

	<cffunction name="getComments" access="public" returnType="array" output="false"
			hint="Gets comments by a variety of options">
		<cfargument name="postId" type="numeric" required="false">
		<cfargument name="commentId" type="numeric" required="false">
		<cfargument name="commenterFullName" required="no" default="">
		<cfargument name="CommenterFullNameLike" required="no" default="">	
		<cfargument name="postTitle" required="no" default="">
		<cfargument name="datePosted" required="no" default="">
		<cfargument name="approved" required="no" default="">
		<cfargument name="subscribe" required="no" default="">
		<cfargument name="hide" required="no" default="">
		<!--- Calculated logic --->
		<cfargument name="new" required="no" default="">
		<cfargument name="commentLike" type="string" required="false" default="">
		<cfargument name="sortDir" type="string" required="false" default="DESC">
		<cfargument name="publicOnly" type="boolean" required="false" default="false" hint="Only what visitors may see (2026-10-22): approved (or old comments with no value), not hidden.">

		<cfset var getC = "">
		<cfset var getO = "">

		<cfif structKeyExists(arguments, "postId") and not postExists(arguments.postId)>
			<cfset variables.utils.throw("'#arguments.postId#' does not exist.")>
		</cfif>
			
		<cfset var Data = "[]">
			
		<!--- Note: ambiguous columns will not show up in the error message. Instead, you will see an 'org.hibernate.hql.internal.ast.QuerySyntaxException: unexpected token:' error. --->
		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				Comment.CommentId as CommentId,
				Post.PostId as PostId,
				Post.PostUuid as PostUuid,
				Post.IsPage as IsPage,
				Post.Title as PostTitle,
				Post.AllowComment as AllowComment,
				Post.PostAlias as PostAlias,
				Comment.CommentUuid as CommentUuid,
				Comment.Comment as Comment,
				User.UserName as UserName,
				Commenter.FullName as CommenterFullName,
				Commenter.Email as CommenterEmail,
				Commenter.Website as CommenterWebsite,
				Comment.DatePosted as DatePosted,
				Comment.Subscribe as Subscribe,
				Comment.Moderated as Moderated,
				Comment.Approved as Approved,
				Comment.Promote as Promote,
				Comment.Hide as Hide,
				Comment.Spam as Spam,
				Comment.Remove as Remove,
				Comment.ParentCommentRef as ParentCommentId
			)
			FROM 
				Comment as Comment
				LEFT OUTER JOIN Comment.UserRef as User
				LEFT OUTER JOIN Comment.CommenterRef as Commenter
				JOIN Comment.PostRef as Post
			WHERE 0 = 0
				AND Comment.Remove <> <cfqueryparam value="1" cfsqltype="cf_sql_bit">
				AND Comment.Spam <> <cfqueryparam value="1" cfsqltype="cf_sql_bit">
			<cfif structKeyExists(arguments, "postId") and len(arguments.postId)>
				AND Post.PostId = <cfqueryparam value="#arguments.postId#" cfsqltype="cf_sql_integer" maxlength="35">
			</cfif>
			<cfif structKeyExists(arguments, "commentId") and len(arguments.commentId)>
				AND Comment.CommentId = <cfqueryparam value="#arguments.commentId#" cfsqltype="cf_sql_integer" maxlength="35">
			</cfif>
			<cfif structKeyExists(arguments, "commenterFullName") and len(arguments.commenterFullName)>
				AND Commenter.FullName = <cfqueryparam value="#arguments.commenterFullName#" cfsqltype="cf_sql_varchar" maxlength="210">
			</cfif>
			<cfif structKeyExists(arguments, "commenterFullNameLike") and len(arguments.commenterFullNameLike)>
				AND Commenter.FullName LIKE <cfqueryparam value="%#arguments.CommenterFullName#%" cfsqltype="cf_sql_varchar">
			</cfif>
			<cfif structKeyExists(arguments, "postTitle") and len(arguments.postTitle)>
				AND Post.Title = <cfqueryparam value="#arguments.postTitle#" cfsqltype="cf_sql_varchar" maxlength="210">
			</cfif>
			<cfif structKeyExists(arguments, "datePosted") and len(arguments.datePosted)>
				AND Comment.DatePosted = <cfqueryparam value="#arguments.datePosted#" cfsqltype="cf_sql_varchar" maxlength="210">
			</cfif>
			<cfif structKeyExists(arguments, "approved") and len(arguments.approved)>
				AND Comment.Approved = <cfqueryparam value="#arguments.approved#" cfsqltype="cf_sql_bit" maxlength="35">
			</cfif>
			<cfif structKeyExists(arguments, "moderated") and len(arguments.moderated)>
				AND Comment.Moderated = <cfqueryparam value="#arguments.moderated#" cfsqltype="cf_sql_bit" maxlength="35">
			</cfif>
			<cfif structKeyExists(arguments, "subscribe") and len(arguments.subscribe)>
				AND Comment.Subscribe = <cfqueryparam value="#arguments.subscribe#" cfsqltype="cf_sql_bit" maxlength="35">
			</cfif>
			<cfif structKeyExists(arguments, "hide") and len(arguments.hide)>
				AND Comment.Hide = <cfqueryparam value="#arguments.hide#" cfsqltype="cf_sql_bit" maxlength="35">
			</cfif>
			<cfif structKeyExists(arguments, "new") and len(arguments.new)>
				<!--- Waiting for approval (2026-10-22): new comments are saved with Approved = false. Empty is only old imported comments, which are shown, so they count as approved. --->
				AND Comment.Approved = <cfqueryparam value="0" cfsqltype="cf_sql_bit"> AND (Comment.Remove = <cfqueryparam value="0" cfsqltype="cf_sql_bit"> OR Comment.Remove IS NULL) AND (Comment.Spam = <cfqueryparam value="0" cfsqltype="cf_sql_bit"> OR Comment.Spam IS NULL)
			</cfif>
			<cfif arguments.publicOnly>
				AND (Comment.Approved = <cfqueryparam value="1" cfsqltype="cf_sql_bit"> OR Comment.Approved IS NULL)
				AND (Comment.Hide = <cfqueryparam value="0" cfsqltype="cf_sql_bit"> OR Comment.Hide IS NULL)
			</cfif>
			<cfif structKeyExists(arguments, "commentLike") and len(arguments.commentLike)>
				AND Comment.Comment LIKE <cfqueryparam value="%#arguments.commentLike#%" cfsqltype="cf_sql_varchar">
			</cfif>
				AND Comment.BlogRef = #application.BlogDbObj.getBlogId()#
				ORDER BY 
					Comment.DatePosted #arguments.sortDir#, 
					Post.Title ASC,
					Commenter.FullName ASC
		</cfquery>

		<cfreturn Data>

	</cffunction>
				
	<cffunction name="getRecentCommentCount" access="public" returnType="numeric"  output="false"
			hint="Gets the number of recent comments that are not yet approved. This is used on the admin page to determine to prompt the admin to approve new comments.">
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var Data = "">
		<cfset var commentCount = "">

		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				count(CommentId) as CommentCount
			)
			FROM Comment
			WHERE 
				<!--- Waiting for approval (2026-10-22): new comments are saved with Approved = false, so "IS NULL" alone counted none and the
				admin home's "Unapproved Comments" prompt never showed. Empty is only old imported comments, which are shown, so they count
				as approved. Same rule as the admin home's Up next card (AdminHome.cfc). --->
				Comment.Approved = <cfqueryparam value="0" cfsqltype="cf_sql_bit"> AND (Comment.Remove = <cfqueryparam value="0" cfsqltype="cf_sql_bit"> OR Comment.Remove IS NULL) AND (Comment.Spam = <cfqueryparam value="0" cfsqltype="cf_sql_bit"> OR Comment.Spam IS NULL)
		</cfquery>	

		<cfif arrayLen(Data)>
			<cfset commentCount =  Data[1]["CommentCount"]>
		<cfelse>
			<cfset commentCount = 0>
		</cfif>
	
		<cfreturn CommentCount>
	</cffunction>
				
	<cffunction name="getCommentCountByPostId" access="public" returntype="numeric" output="false"
		hint="Returns number of comments for a postId.">	
		<cfargument name="postId" type="numeric" required="true">
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var Data = "">
		<!--- Get the number of comments --->
		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				count(Comment.CommentId) as CommentCount
			)
			FROM Post as Post 
			LEFT JOIN Post.Comments as Comment
			WHERE 0=0
				AND Post.Remove = <cfqueryparam value="0" cfsqltype="cf_sql_bit">
				AND Comment.Remove = <cfqueryparam value="0" cfsqltype="cf_sql_bit">
				<!--- What visitors see (2026-10-22): comments waiting for approval, spam and hidden ones were counted (and listed). --->
				AND (Comment.Approved = <cfqueryparam value="1" cfsqltype="cf_sql_bit"> OR Comment.Approved IS NULL)
				AND (Comment.Spam = <cfqueryparam value="0" cfsqltype="cf_sql_bit"> OR Comment.Spam IS NULL)
				AND (Comment.Hide = <cfqueryparam value="0" cfsqltype="cf_sql_bit"> OR Comment.Hide IS NULL)
				AND Post.PostId = #arguments.postId#
		</cfquery>
			
		<cfreturn Data[1]["CommentCount"]>
			
	</cffunction>
	
	<!--- Get the comment count for a given post --->
	<cffunction name="getCommentCount" access="public" returnType="numeric"  output="false"
				hint="Gets the total number of comments for a blog entry">
		<cfargument name="id" type="numeric" required="true">

			<cfquery name="Data" dbtype="hql">
				SELECT  new Map (
					count(CommentId) as CommentCount
				)
				FROM Comment
				WHERE 
					PostRef = #arguments.id#
				<cfif instance.moderate>
					AND Moderated = 1
				</cfif>
					AND Subscribe = 0 OR Subscribe IS NULL
			</cfquery>	
			
			<cfif arrayLen(Data)>
				<cfset CommentCount =  Data[1]["CommentCount"]>
			<cfelse>
				<cfset CommentCount = 0>
			</cfif>
	
		<cfreturn CommentCount>
	</cffunction>
				
	<cffunction name="getUnmoderatedComments" access="public" returnType="array" output="false"
				hint="Gets unmoderated comments for an entry.">
		<cfargument name="id" type="numeric" required="false">
		<cfargument name="sortdir" type="string" required="false" default="asc">

		<cfset var Data = "[]">

		<cfif structKeyExists(arguments, "id") and not postExists(arguments.id)>
			<cfset variables.utils.throw("'#arguments.id#' does not exist.")>
		</cfif>

		<cfif arguments.sortDir is not "asc" and arguments.sortDir is not "desc">
			<cfset arguments.sortDir = "asc">
		</cfif>
			
		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				<!--- Note: ambiguous columns will not show up in the error message. Instead, you will see an 'org.hibernate.hql.internal.ast.QuerySyntaxException: unexpected token:' error. --->
				Comment.CommentId as CommentId,
				Post.PostId as PostId,
				Post.PostUuid as PostUuid,
				Post.Title as Title,
				Comment.CommentUuid as CommentUuid,
				Comment.Comment as Comment,
				User.UserName as UserName,
				Commenter.FullName as CommenterFullName,
				Commenter.Website as Website,
				Comment.DatePosted as DatePosted,
				Comment.Subscribe as Subscribe,
				Comment.Moderated as Moderated,
				Comment.Approved as Approved,
				Comment.Promote as Promote,
				Comment.Hide as Hide,
				Comment.Spam as Spam,
				Comment.Remove as Remove
			)
			FROM 
				Comment as Comment
				<!--- A comment can have either a User or a Commenter. --->
				LEFT OUTER JOIN Comment.UserRef as User
				LEFT OUTER JOIN Comment.CommenterRef as Commenter
				JOIN Comment.PostRef as Post
			WHERE 0=0
			<cfif structKeyExists(arguments, "id")>
				CommentUuid = <cfqueryparam value="#arguments.id#" cfsqltype="CF_SQL_VARCHAR" maxlength="35">
			</cfif>
				AND Comment.Moderated = <cfqueryparam value="1" cfsqltype="bit">
				<!--- This was not present in the original BlogCfc, I added it. There is a very tiny and miniscule chance that a duplicate UUID may be formed and it is an easy line to add. --->
				AND Comment.BlogRef = #application.BlogDbObj.getBlogId()#
			ORDER BY Post.DatePosted #arguments.sortdir#
		</cfquery>

		<cfreturn Data>

	</cffunction>
				
	<cffunction name="addComment" access="public" returnType="numeric" output="false"
			hint="Adds a comment.">
		
		<cfargument name="postId" type="numeric" required="true">
		<cfargument name="name" type="string" required="true">
		<cfargument name="email" type="string" required="true">
		<cfargument name="website" type="string" required="true">
		<cfargument name="comments" type="string" required="true">
		<cfargument name="user" type="string" required="false" default="">
		<cfargument name="subscribe" type="boolean" required="true">
		<cfargument name="subscribeOnly" type="boolean" required="false" default="false">
		<cfargument name="overrideModeration" type="boolean" required="false" default="false">
		<cfargument name="parentCommentId" type="numeric" required="false" default="0" hint="A reply (2026-10-22): the comment it answers. A reply to a reply joins the same thread (one level).">
		<cfargument name="sendEmail" type="boolean" required="false" default="true" hint="Sometimes you will want to override sending email out, for example, when importing data when upgrading to a newer version of the blog">
		<cfargument name="datePosted" cfsqltype="cf_sql_varchar" maxlength="210" required="false" default="">
		<cfargument name="showPendingPosts"  type="boolean" required="false" default="false">
			
		<!---//*****************************************************************************************
			Prepare the arguments
		//******************************************************************************************--->
			
		<cfset var newUuid = createUUID()>
		<cfset var entry = "">
		<cfset var spam = "">
		<cfset var kill = createUUID()>
		<cfset var returnValue = 0/>

		<!--- 
		With the new kendo editor, we are not using encodeForHTML to store the comments. 
		<cfset arguments.comments = htmleditformat(arguments.comments)>
		--->
		<cfset arguments.comments = encodeForHTML(arguments.comments)>
		<cfset arguments.name = left(arguments.name,125)>
		<cfset arguments.email = left(arguments.email,125)>
		<cfset arguments.website = left(arguments.website,255)>

		<cfif not postExists(arguments.postId)>
			<cfset variables.utils.throw("#arguments.postId# is not a valid entry.")>
		</cfif>

		<!--- Get the entry so we can check for allowcomments ( getPostByPostId(postId, showPendingPosts, showRemovedPosts) ) --->
		<cfset getPost = getPostByPostId(arguments.postId,arguments.showPendingPosts,false)>
			
		<cfif arrayLen(getPost)>
			<!--- Validation --->
			<cfif structKeyExists(getPost[1], "AllowComment") and not getPost[1]["AllowComment"]>
				<cfset variables.utils.throw("#arguments.postId# does not allow for comments.")>
			</cfif>

			<!--- Check the spam list if the user made an actual comment and is just not subsribing to a post --->
			<cfif not arguments.subscribeOnly>
				<!--- check spam and IPs --->
				<cfloop index="spam" list="#instance.trackbackspamlist#">
					<cfif findNoCase(spam, arguments.comments) or
						  findNoCase(spam, arguments.name) or
						  findNoCase(spam, arguments.website) or
						  findNoCase(spam, arguments.email)>
						<cfset variables.utils.throw("Comment blocked for spam.")>
					</cfif>
				</cfloop>
			</cfif>

			<!--- Convert the subscribe to a boolean value --->
			<cfif arguments.subscribe>
				<cfset arguments.subscribe = 1>
			<cfelse>
				<cfset arguments.subscribe = 0>
			</cfif>

			<!--- The comment will be automatically approved if: the admin created the subscription: blog moderation is not turned on and: the override argument is set to false. --->
			<cfif not application.Udf.isLoggedIn() and instance.moderate and not arguments.overrideModeration>
				<cfset approved = 0>
			<cfelse>
				<cfset approved = 1>
			</cfif>	

			<!--- See if the comment exists. This gets the comment to the millisecond. --->
			<cfset getComment = this.getCommentByDate(datePosted=arguments.datePosted)>
			<cfif not arrayLen(getComment)>

				<!--- Wrap the db code with a transaction tag. --->
				<cftransaction>

					<!---//********************************************************************************************************
						Save the commenter
					//*********************************************************************************************************--->
					
					<!--- Get the top record that matches the email in the commenter table. --->
					<cfquery name="getCommenter" dbtype="hql" ormoptions="#{maxresults=1}#">		
						SELECT new Map (
							CommenterId as CommenterId)
						FROM Commenter as Commenter 
						WHERE Email = <cfqueryparam value="#arguments.email#">
					</cfquery>

					<!--- Load the commenter entity. If there are existing records, load the Comment object by the primary key. --->
					<cfif arrayLen(getCommenter)>
						<cfset CommenterRefDbObj = EntityLoadByPK("Commenter", getCommenter[1]["CommenterId"])>
					<!--- If the commenter was not found, create a new commenter object. --->
					<cfelse>
						<cfset CommenterRefDbObj = entityNew("Commenter")>
					</cfif>
						
					<!--- I could store the following user data from the anonymous table, but the records in the anonymous table have a set retention period and want to store the IP and user agent permenently --->
					<cfset CommenterRefDbObj.setIpAddress(application.blog.getIpAddress())>
					<cfset CommenterRefDbObj.setHttpUserAgent(CGI.Http_User_Agent)>
					<!--- And save the fullname, email, and website of the person whom made the comment or the person subscribing to the post. --->
					<cfset CommenterRefDbObj.setFullName(arguments.name)>
					<cfset CommenterRefDbObj.setEmail(arguments.email)>
					<cfset CommenterRefDbObj.setWebsite(arguments.website)>
					<cfset CommenterRefDbObj.setDate(blogNow())>
					<!--- Save the commenter entity --->
					<cfset EntitySave(CommenterRefDbObj)>

					<!---//***********************************************************************************************
						Save the comment
					//************************************************************************************************--->

					<!--- Load the blog table and get the first record (there only should be one record at this time). This will pass back an object with the value of the blogId. This is needed as the setBlogRef is a foreign key and for some odd reason ColdFusion or Hybernate must have an object passed as a reference instead of a hardcoded value. --->
					<cfset BlogDbObj = entityLoadByPK("Blog", application.BlogDbObj.getBlogId())>
					<!--- Get the post ref --->
					<cfset PostRefDbObj = entityLoad("Post", { PostId = arguments.postId }, "true" )>
					<!--- Create a new comment entity. --->
					<cfset CommentDbObj = entityNew("Comment")>

					<!--- Use the entity objects to set the data. --->
					<cfset CommentDbObj.setBlogRef(BlogDbObj)>
					<cfset CommentDbObj.setPostRef(PostRefDbObj)>
					<!--- The commenter's name, email and website, for every comment. A signed-in admin's comment is also linked to their
					account (2026-10-22): UserRefDbObj was checked here but never set, so the owner's comments looked like a visitor's. --->
					<cfset CommentDbObj.setCommenterRef(CommenterRefDbObj)>
					<cfif application.Udf.isLoggedIn() and structKeyExists(session, "userName") and len(session.userName)>
						<cfset local.commentUser = entityLoad("Users", { UserName = session.userName }, true)>
						<cfif not isNull(local.commentUser)><cfset CommentDbObj.setUserRef(local.commentUser)></cfif>
					</cfif>
					<cfset CommentDbObj.setComment(arguments.comments)>
					<!--- A reply (2026-10-22): the thread's first comment, on the same post. Replies are one level deep, so a reply to a reply
					is filed under the comment that started the thread. --->
					<cfif arguments.parentCommentId gt 0>
						<cfset local.parentComment = entityLoadByPK("Comment", arguments.parentCommentId)>
						<cfif not isNull(local.parentComment) and not isNull(local.parentComment.getParentCommentRef()) and val(local.parentComment.getParentCommentRef()) gt 0>
							<cfset local.parentComment = entityLoadByPK("Comment", val(local.parentComment.getParentCommentRef()))>
						</cfif>
						<cfif not isNull(local.parentComment) and local.parentComment.getPostRef().getPostId() eq arguments.postId>
							<cfset CommentDbObj.setParentCommentRef(local.parentComment.getCommentId())>
						</cfif>
					</cfif>
					<cfset CommentDbObj.setCommentUuid(newUuid)>
					<cfset CommentDbObj.setComment(arguments.comments)>
					<cfif len(arguments.datePosted)>
						<cfset CommentDbObj.setDatePosted(arguments.datePosted)>
					<cfelse>

						<cfset CommentDbObj.setDatePosted(application.blog.blogNow())>
					</cfif>
					<cfset CommentDbObj.setSubscribe(arguments.subscribe)>
					<cfset CommentDbObj.setApproved(approved)>
					<cfset CommentDbObj.setPromote(0)>	
					<cfset CommentDbObj.setHide(0)>		
					<!--- KillComment in BlogCfc is a UUID for some odd reason. I'm going to set this to false. --->
					<cfset CommentDbObj.setRemove(false)>	
					<cfset CommentDbObj.setDate(application.blog.blogNow())>

					<!---//*****************************************************************************************
						If the commenter unsubscribes from one comment, unsubscribe the commenter from all comments in this particular post.
					//******************************************************************************************--->
					<cfif not arguments.subscribe and len(CommenterRefDbObj.getCommenterId())>

						<cfquery name="Data" dbtype="hql">
							UPDATE Comment
							SET 
								Subscribe = false
							WHERE 
								PostRef = #PostRefDbObj.getPostId()#
								AND CommenterRef = #CommenterRefDbObj.getCommenterId()#
						</cfquery>
					</cfif><!---<cfif not arguments.subscribe>--->

					<!--- And save the comment entity --->
					<!---<cfset Post.addComment(CommentDbObj)>--->
					<cfset EntitySave(CommentDbObj)>

				</cftransaction>

				<!--- The post's cached comment list (2026-10-29): an approved comment was counted but not listed until the cache was cleared. --->
				<cfif approved>
					<cftry><cfset flushGalaxieCache(type = "comment", postId = PostRefDbObj.getPostId())><cfcatch type="any"></cfcatch></cftry>
				</cfif>

				<!--- Send out email to the subscribers if the comment was approved and the sendEmail argument is true (which it is by default). --->
				<cfif approved and arguments.sendEmail>

					<!--- Get the commentId from the entity --->
					<cfset commentId = CommentDbObj.getCommentId()>
					<!--- Get the comment. The comment table will have the postId --->
					<cfset getComment = application.blog.getComment(commentId=commentId)>
					<!--- Get all post subscribers --->
					<cfset getPostSubscribers = application.blog.getSubscriber(postId=postId, verifiedOnly=true)>

					<!--- Loop through the post subscribers --->
					<cfloop from="1" to="#arrayLen(getPostSubscribers)#" index="i">

						<!--- Set the recipient --->
						<!--- 2026-10-14: [i], not [1] - it sent every email to the first subscriber and none to the others. --->
						<cfset emailTo = getPostSubscribers[i]["SubscriberEmail"]>

						<!--- Render the email --->
						<cfinvoke component="#RendererObj#" method="renderCommentEmailToPostSubscribers" returnvariable="postSubscriberEmail">
							<cfinvokeargument name="commentId" value="#commentId#">
							<cfinvokeargument name="emailTo" value="#emailTo#">
						</cfinvoke>

						<!--- Email the rendered content to the post subscribers --->
						<cfset UtilsObj.mail(
							to=#emailTo#,
							subject="Message sent via #application.BlogDbObj.getBlogTitle()#",
							body=postSubscriberEmail)>

					</cfloop>

				</cfif><!---<cfif arguments.approved>--->

				<!--- Return the commentId --->
				<cfset returnValue = CommentDbObj.getCommentId()>
				<!--- Admin notifications (2026-11-16, owner): a new comment, or someone following a post's comments. --->
				<cfset adminActivity({ "kind": arguments.subscribeOnly ? "follow" : "comment", "postTitle": PostRefDbObj.getTitle(),
					"name": left(trim(arguments.name), 80), "email": arguments.subscribeOnly ? left(trim(arguments.email), 120) : "", "approved": approved eq 1 })>

			<cfelse>
				<!---Return the existing commentId --->
				<cfset returnValue = getComment[1]["CommentId"]>
			</cfif>

			<!--- Refresh the Galaxie Cache comment objects --->
			<cfset flushGalaxieCache(type='comment', postId='#arguments.postId#')>
			<!--- The admin home's Up next notices it at its next check (AdminHome.cfc changed, 2026-10-28). --->
			<cftry><cfset getAdminHome().changed()><cfcatch type="any"></cfcatch></cftry>

		</cfif><!---<cfif arrayLen(getPost)>--->

		<cfreturn returnValue>
		
	</cffunction>

	<cffunction name="sendCommentReplyEmail" access="public" returnType="boolean" output="false"
			hint="A reply (2026-10-22): emails the person whose comment it answers, once the reply is approved. Not when they wrote the reply themselves, and only to an address they gave with their comment, never shown to anyone.">
		<cfargument name="commentId" type="numeric" required="true">
		<cfset var reply = entityLoadByPK("Comment", arguments.commentId)>
		<cfset var parent = "">
		<cfset var toEmail = "">
		<cfset var fromName = "">
		<cfset var post = "">
		<cfset var link = "">
		<cfset var body = "">
		<cfif isNull(reply) or isNull(reply.getParentCommentRef()) or val(reply.getParentCommentRef()) eq 0 or not (reply.getApproved() eq true)>
			<cfreturn false>
		</cfif>
		<cfset parent = entityLoadByPK("Comment", val(reply.getParentCommentRef()))>
		<cfif isNull(parent) or isNull(parent.getCommenterRef())><cfreturn false></cfif>
		<cfset toEmail = trim(parent.getCommenterRef().getEmail() ?: "")>
		<cfset fromName = isNull(reply.getCommenterRef()) ? "Someone" : trim(reply.getCommenterRef().getFullName() ?: "Someone")>
		<cfif not isValid("email", toEmail) or (not isNull(reply.getCommenterRef()) and compareNoCase(toEmail, trim(reply.getCommenterRef().getEmail() ?: "")) eq 0)>
			<cfreturn false>
		</cfif>
		<cftry>
			<cfset post = reply.getPostRef()>
			<cfset link = makeLink(post.getPostId()) & "##c" & reply.getCommentId()>
			<cfsavecontent variable="body"><cfoutput><p>#encodeForHtml(fromName)# replied to your comment on <a href="#link#">#encodeForHtml(post.getTitle())#</a>:</p>
<blockquote style="margin: 0 0 1em 0; padding: 8px 14px; border-left: 4px solid ##cccccc;">#application.Udf.formatComment(reply.getComment())#</blockquote>
<p><a href="#link#">Read the reply and join the conversation</a></p></cfoutput></cfsavecontent>
			<cfset body = createObject("component", application.rendererComponentPath).renderEmail(email = toEmail, emailTitle = fromName & " replied to your comment", emailTitleLink = link, emailDesc = post.getTitle(), emailBody = body, callToActionText = "Read the reply", callToActionLink = link)>
			<cfset variables.utils.mail(to = toEmail, subject = fromName & " replied to your comment on " & post.getTitle(), body = body, cc = "")>
			<cfreturn true>
			<cfcatch type="any"><cfreturn false></cfcatch>
		</cftry>
	</cffunction>
				
	<cffunction name="tellMembersAboutComment" access="public" returnType="void" output="false"
			hint="Member notifications for a comment that is now on the page (2026-11-16, owner): the person it replies to (a reply), the members following the post (a new comment), and, when an admin just approved it, the person who wrote it. Each member once, never about their own comment. Members.cfc tellMember checks they are a member. Never stops the caller.">
		<cfargument name="commentId" type="numeric" required="true">
		<cfargument name="justApproved" type="boolean" required="false" default="false" hint="An admin just approved it: its writer is told.">
		<cfset var c = "">
		<cfset var told = {}>
		<cfset var writerEmail = "">
		<cfset var writerName = "">
		<cfset var postTitle = "">
		<cfset var parent = "">
		<cfset var email = "">
		<cfset var subscribers = []>
		<cfset var i = 0>
		<cftry>
			<cfif not structKeyExists(application, "members") or not application.members.isEnabled()><cfreturn></cfif>
			<cfset c = entityLoadByPK("Comment", arguments.commentId)>
			<cfif isNull(c) or not (c.getApproved() eq true)><cfreturn></cfif>
			<cfset writerEmail = isNull(c.getCommenterRef()) ? "" : lCase(trim(c.getCommenterRef().getEmail() ?: ""))>
			<cfset writerName = isNull(c.getCommenterRef()) ? "" : left(trim(c.getCommenterRef().getFullName() ?: ""), 80)>
			<cfset postTitle = c.getPostRef().getTitle()>
			<cfif len(writerEmail)><cfset told[writerEmail] = true></cfif>
			<cfif arguments.justApproved and len(writerEmail)>
				<cfset application.members.tellMember(writerEmail, { "kind": "approved", "postTitle": postTitle })>
			</cfif>
			<cfif not isNull(c.getParentCommentRef()) and val(c.getParentCommentRef()) gt 0>
				<cfset parent = entityLoadByPK("Comment", val(c.getParentCommentRef()))>
				<cfif not isNull(parent) and not isNull(parent.getCommenterRef())>
					<cfset email = lCase(trim(parent.getCommenterRef().getEmail() ?: ""))>
					<cfif len(email) and not structKeyExists(told, email)>
						<cfset told[email] = true>
						<cfset application.members.tellMember(email, { "kind": "reply", "name": writerName, "postTitle": postTitle })>
					</cfif>
				</cfif>
			</cfif>
			<cfset subscribers = getSubscriber(postId = c.getPostRef().getPostId(), verifiedOnly = true)>
			<cfloop from="1" to="#arrayLen(subscribers)#" index="i">
				<cfset email = lCase(trim(subscribers[i]["SubscriberEmail"] ?: ""))>
				<cfif len(email) and not structKeyExists(told, email)>
					<cfset told[email] = true>
					<cfset application.members.tellMember(email, { "kind": "newComment", "name": writerName, "postTitle": postTitle })>
				</cfif>
			</cfloop>
			<cfcatch type="any"></cfcatch>
		</cftry>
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
		Subscribers
	*********************************************************************************************************--->
			
	<cffunction name="hasSubscriberBeenVerified" access="public" returnType="boolean" output="false"
			hint="Determines if a subscriber has previously been verified. We don't  want to have a subsriber re-verify themselves everytime they want to subscribe to a post.">
		<cfargument name="subscriberEmail" type="string" required="true" default="">
			
		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				SubscriberId as SubscriberId
			)
			FROM Subscriber	
			WHERE SubscriberEmail = <cfqueryparam value="#arguments.subscriberEmail#" cfsqltype="cf_sql_varchar">
			AND SubscriberVerified = <cfqueryparam value="1" cfsqltype="cf_sql_bit">
		</cfquery>
			
		<cfif arrayLen(Data)>
			<cfset subscriberVerified = true>
		<cfelse>
			<cfset subscriberVerified = false>
		</cfif>

		<cfreturn subscriberVerified>
	</cffunction>
			
	<cffunction name="getSubscriberEmailList" access="public" returnType="string" output="false"
			hint="Returns a list of all people subscribed to the blog.">
		
		<cfparam name="local.subscriberEmailList" default="" type="string">
			
		<!--- Get the data.--->
		<cfinvoke method="getSubscriber" returnVariable="Data">
			<cfinvokeargument name="verifiedOnly" value="false">
		</cfinvoke>

		<!--- Loop through the data and build the list --->
		<cfif arrayLen(Data)>
			<!--- Loop through the array and set the subscribe flag to false.--->
			<cfloop from="1" to="#arrayLen(Data)#" index="i">
				<cfset subscriberEmailList = listAppend(subscriberEmailList, Data[i]["SubscriberEmail"])>
			</cfloop>
		</cfif>
			
		<cfreturn subscriberEmailList>
			
	</cffunction>
				
	<cffunction name="getSubscriber" access="public" returnType="array" output="false"
			hint="Get the subscriber details.">
		<cfargument name="subscriberId" type="string" required="false" default="">
		<cfargument name="postId" type="string" required="false" default="">
		<cfargument name="anonymousUserId" type="string" required="false" default="">
		<cfargument name="ipAddressId" type="string" required="false" default="">
		<cfargument name="subscriberEmail" type="string" required="false" default="">
		<cfargument name="subscriberToken" type="string" required="false" default="">
		<cfargument name="verifiedOnly" type="boolean" required="false" default="false">
		<cfargument name="subscribeAll" type="boolean" required="false" default="true">
		<cfargument name="active" type="boolean" required="false" default="true">
		
		<cfset var Data = "[]">
			
		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				Subscriber.SubscriberId as SubscriberId, 
				Subscriber.SubscriberEmail as SubscriberEmail, 
				Subscriber.SubscriberToken as SubscriberToken, 
				Subscriber.SubscriberVerified as SubscriberVerified, 
				Subscriber.SubscribeAll as SubscribeAll, 
				Subscriber.Active as Active, 
				Subscriber.Date as Date, 
				SubscriberPosts.PostId as PostId,
				SubscriberPosts.Title as PostTitle,
				AnonymousUser.AnonymousUserId as AnonymousUserId,
				HttpUserAgent.HttpUserAgentId as HttpUserAgentId,
				HttpUserAgent.HttpUserAgent as HttpUserAgent,
				IpAddress.IpAddressId as IpAddressId,
				IpAddress.IpAddress as IpAddress
				)
			FROM Subscriber as Subscriber 
			LEFT JOIN Subscriber.SubscriberPosts as SubscriberPosts
			LEFT JOIN Subscriber.AnonymousUserRef as AnonymousUser
			LEFT JOIN AnonymousUser.HttpUserAgentRef as HttpUserAgent
			LEFT JOIN AnonymousUser.IpAddressRef as IpAddress
			WHERE 0=0
			<cfif len(arguments.subscriberId)>
				AND Subscriber.SubscriberId = <cfqueryparam value="#arguments.subscriberId#" cfsqltype="cf_sql_integer">
			</cfif>
			<cfif len(arguments.anonymousUserId)>
				AND AnonymousUser.AnonymousUserId = <cfqueryparam value="#arguments.anonymousUserId#" cfsqltype="cf_sql_varchar">
			</cfif>
			<cfif len(arguments.ipAddressId)>
				AND IpAddress.IpAddressId = <cfqueryparam value="#arguments.ipAddressId#" cfsqltype="cf_sql_varchar">
			</cfif>
			<cfif len(arguments.subscriberEmail)>
				AND Subscriber.SubscriberEmail = <cfqueryparam value="#arguments.subscriberEmail#" cfsqltype="cf_sql_varchar">
			</cfif>
			<cfif len(arguments.subscriberToken)>
				AND Subscriber.SubscriberToken = <cfqueryparam value="#arguments.subscriberToken#" cfsqltype="cf_sql_varchar">
			</cfif>
			<cfif arguments.verifiedOnly>
				AND Subscriber.SubscriberVerified = <cfqueryparam value="#arguments.verifiedOnly#" cfsqltype="cf_sql_bit">
			</cfif>
			<cfif len(arguments.subscribeAll)>
				AND Subscriber.SubscribeAll = <cfqueryparam value="#arguments.subscribeAll#" cfsqltype="cf_sql_bit">
			</cfif>
			<cfif len(arguments.postId)>
				<!--- Validate the postId. This is an object so we can't use a cfqueryparam --->
				<cfif isValid("integer", arguments.postId)> 
					AND SubscriberPosts.PostId = #arguments.postId#
				</cfif>
			</cfif>
			<cfif len(arguments.active)>
				AND Subscriber.Active = <cfqueryparam value="#arguments.active#" cfsqltype="cf_sql_bit">
			</cfif>
				AND Subscriber.BlogRef = #application.BlogDbObj.getBlogId()#
			<!--- The newest subscriber first, for the Subscribers grid (owner 11-02). The other callers look up one subscriber or send to all. --->
			ORDER BY Subscriber.Date DESC, Subscriber.SubscriberId DESC
		</cfquery>

		<cfreturn Data>
	</cffunction>
			
	<cffunction name="addSubscriber" access="public" returnType="string" output="false"
			hint="Adds a subscriber to the blog.">
		<cfargument name="email" type="string" required="true">
		<cfargument name="postId" type="string" required="false" default="" hint="Allows a user to subscribe to a particular post. Only used when the user clicks on the subscribe button for a post.">
		<cfargument name="anonymousUserId" type="string" required="false" default="" hint="Will save the anonymousUserId if logging is enabled.">
			
		<cfset var token = createUUID()>
		<cfset var Data = "">

		<!--- Only a real email address is saved (2026-12-02). An empty token means nothing was added. --->
		<cfset arguments.email = trim(arguments.email)>
		<cfif not isValid("email", arguments.email)>
			<cfreturn "">
		</cfif>
			
		<!--- Load the post object if the user is only subscribing to a post. --->
		<cfif len(arguments.postId)>
			<!--- Verify the postId --->
			<cfif isValid("integer", arguments.postId)> 
				<!--- Load the post entity --->
				<cfset PostDbObj = entityLoadByPK("Post", arguments.postId)>
			</cfif>
		</cfif>

		<!--- Load the anonymousUser object if it exists --->
		<cfif len(arguments.anonymousUserId) and isNumeric(arguments.anonymousUserId)> 
			<!--- Load the anonymous user entity --->
			<cfset AnonymousUserDbObj = entityLoadByPK("AnonymousUser", arguments.anonymousUserId)>
		</cfif>

		<cfquery name="isSubscribedToAll" dbtype="hql">
			SELECT new Map (
				SubscriberId as SubscriberId
			)
			FROM Subscriber
			WHERE 
				SubscriberEmail = <cfqueryparam value="#arguments.email#" cfsqltype="cf_sql_varchar" maxlength="50">
				AND SubscribeAll = <cfqueryparam value="1" cfsqltype="cf_sql_bit">
				AND BlogRef = #application.BlogDbObj.getBlogId()#
		</cfquery>

		<!--- Check to see if the user is already subscribed to everything --->
		<cfif arrayLen(isSubscribedToAll)>
			<!--- The user is already subscribed. Just update the record with the most current anonymousUserId --->
			<cftransaction>
				<!--- Load the entity --->
				<cfset SubscriberDbObj = entityLoadByPK("Subscriber", isSubscribedToAll[1]["SubscriberId"])>
				<!--- Their own token (2026-12-02): a new one was returned but never saved, so the confirm link in a second email didn't work. --->
				<cfif len(SubscriberDbObj.getSubscriberToken() ?: "")><cfset token = SubscriberDbObj.getSubscriberToken()></cfif>
				<cfif len(arguments.anonymousUserId) and isDefined("AnonymousUserDbObj")>
					<cfset SubscriberDbObj.setAnonymousUserRef(AnonymousUserDbObj)>							   
				</cfif>
				<cfset SubscriberDbObj.setDate(now())>
				<!--- Save it. --->
				<cfset EntitySave(SubscriberDbObj)>
			</cftransaction>

		<!--- See if the user has already subscribed to this post --->
		<cfelseif len(arguments.postId) and isDefined("PostDbObj") and isNumeric(PostDbObj.getPostId())>
			
			<cfquery name="isSubscribedToPost" dbtype="hql">
				SELECT new Map (
					SubscriberId as SubscriberId
				)
				FROM Subscriber
				WHERE 
					SubscriberEmail = <cfqueryparam value="#arguments.email#" cfsqltype="cf_sql_varchar" maxlength="50">
					AND PostRef = #PostDbObj.getPostId()#
					AND SubscribeAll = <cfqueryparam value="0" cfsqltype="cf_sql_bit">
					AND BlogRef = #application.BlogDbObj.getBlogId()#
			</cfquery>

			<cfif arrayLen(isSubscribedToPost)>
				<!--- The user is already subscribed to this post. Just update the record with the most current anonymousUserId --->
				<cftransaction>
					<!--- Load the entity --->
					<cfset SubscriberDbObj = entityLoadByPK("Subscriber", isSubscribedToPost[1]["SubscriberId"])>
					<!--- Their own token (2026-12-02): a new one was returned but never saved, so the confirm link in a second email didn't work. --->
					<cfif len(SubscriberDbObj.getSubscriberToken() ?: "")><cfset token = SubscriberDbObj.getSubscriberToken()></cfif>
					<cfif len(arguments.anonymousUserId) and isDefined("AnonymousUserDbObj")>
						<cfset SubscriberDbObj.setAnonymousUserRef(AnonymousUserDbObj)>							   
					</cfif>
					<cfset SubscriberDbObj.setDate(now())>
					<!--- Save it. --->
					<cfset EntitySave(SubscriberDbObj)>
				</cftransaction>
			</cfif><!---<cfif arrayLen(isSubscribedToPost)>--->

		<cfelse><!---<cfif arrayLen(isSubscribedToAll)>--->

			<!--- Add the new subscriber --->
			<cftransaction>	
				<!--- Create a new entity. --->
				<cfset SubscriberDbObj = entityNew("Subscriber")>
				<!--- Use the entity objects to set the data. --->
				<cfset SubscriberDbObj.setBlogRef(application.BlogDbObj)>
				<!---The postRef should be left blank.It's not an option in BlogCfc.--->
				<cfset SubscriberDbObj.setSubscriberEmail(arguments.email)>
				<cfset SubscriberDbObj.setSubscriberToken(token)>
				<!--- The user has not yet been verified. The verification process is done in the administrative section--->
				<cfset SubscriberDbObj.setSubscriberVerified(false)>
				<!--- The anonymousUser may not exist --->
				<cfif len(arguments.anonymousUserId) and isDefined("AnonymousUserDbObj")>
					<cfset SubscriberDbObj.setAnonymousUserRef(AnonymousUserDbObj)>							   
				</cfif>
				<!--- The postId is optional --->
				<cfif len(arguments.postId) and isDefined("PostDbObj")>
					<!--- Subscribe to a post --->
					<cfset SubscriberDbObj.setPostRef(PostDbObj)>	
					<!--- Don't subscribe to everything --->
					<cfset SubscriberDbObj.setSubscribeAll(0)>	
				<cfelse>
					<!--- Subscribe to everything. --->
					<cfset SubscriberDbObj.setSubscribeAll(1)>	
				</cfif>
				<cfset SubscriberDbObj.setActive(1)>
				<cfset SubscriberDbObj.setDate(blogNow())>
				<!--- And save it. --->
				<cfset EntitySave(SubscriberDbObj)>
			</cftransaction>
			<!--- Admin notifications (2026-11-16, owner): a new subscriber, to the blog or to one post. --->
			<cfset adminActivity({ "kind": "subscriber", "email": left(trim(arguments.email), 120),
				"postTitle": len(arguments.postId) and isDefined("PostDbObj") ? PostDbObj.getTitle() : "" })>

		</cfif><!---<cfif arrayLen(isSubscribedToAll)>--->

		<!--- Return the token --->
		<cfreturn token>

	</cffunction>
			
	<cffunction name="confirmSubscription" access="public" returnType="void" output="false"
			hint="Confirms a user's subscription to the blog.">
		<cfargument name="token" type="uuid" required="false">
		<cfargument name="email" type="string" required="false">
			
		<!--- Load the entity by the email. --->
		<cfset CommentDbObj = entityLoad("Subscriber", { Email = arguments.email }, "true" )>
		<!--- Use the entity objects to set the data. --->
		<cfset SubscriberDbObj.setBlogRef(BlogRef)>
		<!--- The postRef should be left blank. its not an option in BlogCfc.--->
		<cfset SubscriberDbObj.setSubscriberEmail(email)>
		<cfset SubscriberDbObj.setSubscriberToken(token)>
		<cfset SubscriberDbObj.setSubscriberVerified(verified)>
		<!--- In BlogCfc, all subscribers subsribe to everything. --->
		<cfset SubscriberDbObj.setSubscribeAll(1)>	
		<cfset SubscriberDbObj.setDate(blogNow())>
			
		<cfquery name="Data" dbtype="hql">
			UPDATE Subscriber 
			SET
				SubscriberVerified = 1 
			WHERE 
				BlogRef = #application.BlogDbObj.getBlogId()#
			<cfif structKeyExists(arguments, "token")>
				AND SubscriberToken = <cfqueryparam cfsqltype="cf_sql_varchar" maxlength="35" value="#arguments.token#">
			<cfelseif structKeyExists(arguments, "email")>
				AND SubscriberEmail = <cfqueryparam value="#arguments.name#" cfsqltype="cf_sql_varchar" maxlength="100">
			<cfelse>
				<cfthrow message="Invalid call to confirmSubscription. Must pass token or email.">
			</cfif>
		</cfquery>

	</cffunction>
	
	<!--- I need to use this on the subscription interface on via the new subscription pod that I wrote. I need to rewrite this as I need to it return information. The current implementation is used on a different page and it fails when the token does not match the UUID in the database. I don't  want the index page to always fail as I am writing a SPA application, and need better error handling. However, the previous function which this is based on it used in the admin areas, and I don't  want to screw that side up, so here is my new function.--->
	<cffunction name="confirmSubscriptionViaToken" access="public" returnType="boolean" output="false"
			hint="Confirms a user's subscription to the blog. This should also confirm any post subscriptions.">
		<cfargument name="token" type="uuid" required="true">
			
		<cfparam name="local.subscribed" default="false" type="boolean">

		<cfif isValid("UUID", arguments.token)> 
			<!--- Get the email address from the token --->
			<cfquery name="Data" dbtype="hql">
				SELECT new Map (
					SubscriberEmail as SubscriberEmail
				)
				FROM
					Subscriber
				WHERE SubscriberToken = <cfqueryparam value="#arguments.token#" cfsqltype="cf_sql_varchar" maxlength="35">
			</cfquery>

			<cfif arrayLen(Data)>
				<cfquery name="updateSubscriber" dbtype="hql">
					UPDATE	Subscriber
					SET		SubscriberVerified = 1
					WHERE	SubscriberEmail = <cfqueryparam value="#Data[1]["SubscriberEmail"]#" cfsqltype="cf_sql_varchar" maxlength="125">
				</cfquery>
				<cfset subscribed = true>
			</cfif><!---<cfif arrayLen(Data) eq 0>--->
		</cfif><!---<cfif isValid("UUID", arguments.token)>--->
				
		<cfreturn subscribed>
	</cffunction>
			
	<cffunction name="unSubscribeFromPost" access="public" returnType="boolean" output="false"
			hint="Removes a subscriber from a post. This is not used yet.">
		<cfargument name="subscriberToken" type="string" required="true" />
		
		<cftransaction>
			<!--- Load the entity by the subscriberToken. --->
			<cfset SubscriberDbObj = entityLoad("Subscriber", { SubscriberToken = arguments.subscriberToken }, "true" )>
			<!--- Set the anonymousUserRef to null as it may cause a constraint error --->
			<cfset SubscriberDbObj.setAnonymousUserRef(javaCast("null",""))>
			<!--- Delete the entity --->
			<cfset EntityDelete(SubscriberDbObj)>
		</cftransaction>
			
		<cfreturn true />
	</cffunction>

	<cffunction name="removeSubscriber" access="public" returnType="boolean" output="false"
			hint="Removes a subscriber. This will remove all of the users subscriptions including posts.">
		<cfargument name="email" type="string" required="true">
		<cfargument name="token" type="uuid" required="false">

		<cfif not application.Udf.isLoggedIn() and not structKeyExists(arguments,"token")>
			<cfset variables.utils.throw("Unauthorized removal.")>
		</cfif>
			
		<!--- Verify the token before removing. This is a safety check. --->
		<cfquery name="Data" dbtype="hql">
			SELECT SubscriberEmail
			FROM Subscriber
			WHERE SubscriberEmail = <cfqueryparam value="#arguments.email#" cfsqltype="cf_sql_varchar" maxlength="125">
			AND SubscriberToken =  <cfqueryparam value="#arguments.token#" cfsqltype="cf_sql_varchar" maxlength="75">
		</cfquery>	

		<cfif arrayLen(Data)>

			<cftransaction>
				<!--- Load the entity by the subscriberToken. --->
				<cfset SubscriberDbObj = entityLoad("Subscriber", { SubscriberEmail = arguments.email }, "true" )>
				<!--- Set the anonymousUserRef to null as it may cause a constraint error --->
				<cfset SubscriberDbObj.setAnonymousUserRef(javaCast("null",""))>
				<!--- Delete the entity --->
				<cfset EntityDelete(SubscriberDbObj)>
			</cftransaction>
			
			<!--- Return true --->
			<cfreturn true>
		<cfelse>
			<!--- Return false --->
			<cfreturn false>
		</cfif>
				
	</cffunction>

	<cffunction name="removeUnverifiedSubscribers" access="public" returnType="void" output="false" 
			hint="Removes all subscribers who are not verified.">
		
		<cfif not application.Udf.isLoggedIn()>
			<cfset variables.utils.throw("Unauthorized removal.")>
		</cfif>
		
		<cfquery name="deleteSubscriber" dbtype="hql">
			DELETE FROM Subscriber
			WHERE Verified = <cfqueryparam value="0" cfsqltype="bit">
			AND BlogRef = #application.BlogDbObj.getBlogId()#
		</cfquery>

	</cffunction>
				
	<!---******************************************************************************************************** 
		Comments
	*********************************************************************************************************--->
			
	<cffunction name="getRecentComments" access="public" returnType="array" output="false"
        	hint="Returns the last N comments for a specific blog.">
        <cfargument name="maxEntries" type="numeric" required="false" default="9">
        
		<cfset var Data = [] />
			
		<cfquery name="Data" dbtype="hql" ormoptions="#{maxresults=arguments.maxEntries}#">
			SELECT new Map (
				Comment.CommentId as CommentId,
				Comment.CommentUuid as CommentUuid,
				Comment.Comment as Comment,
				Post.PostId as PostId,
				Post.PostUuid as PostUuid,
				Post.PostAlias as PostAlias,
				Post.Title as PostTitle,
				Post.DatePosted as PostDatePosted,
				User.UserId as UserId,
				User.FullName as UserFullName,
				User.Email as UserEmail,
				Commenter.FullName as CommenterFullName,
				Commenter.Email as CommenterEmail,
				Comment.DatePosted as DatePosted
			)
			FROM Post as Post 
			<!--- UserRef is the actual database foreign key pointing to the Users table. --->
			LEFT JOIN Post.UserRef as User
			<!--- Comments is a psuedo ORM column in the Post cfc --->
			LEFT JOIN Post.Comments as Comment
			<!--- CommenterRef is an actual DB key in the Comment table. --->
			JOIN Comment.CommenterRef as Commenter
			WHERE 0=0
				AND Post.Remove = <cfqueryparam value="0" cfsqltype="cf_sql_bit">
				AND Comment.Remove = <cfqueryparam value="0" cfsqltype="cf_sql_bit">
				<!--- Released posts only, and no spam or hidden comments (2026-10-14). --->
				AND Post.Released = <cfqueryparam value="1" cfsqltype="cf_sql_bit">
				<!--- Not the comments on a members-only post (2026-11-19): the pod is cached and shown to everyone. --->
				AND (Post.ReadAccess IS NULL OR Post.ReadAccess = '')
				AND Comment.Spam <> <cfqueryparam value="1" cfsqltype="cf_sql_bit">
				AND Comment.Hide <> <cfqueryparam value="1" cfsqltype="cf_sql_bit">
				<!--- Not comments waiting for approval (2026-10-22). --->
				AND (Comment.Approved = <cfqueryparam value="1" cfsqltype="cf_sql_bit"> OR Comment.Approved IS NULL)
			<!---<cfif instance.moderate>
				AND Comment.Moderated = <cfqueryparam value="1" cfsqltype="cf_sql_integer">
			</cfif>--->
				AND Post.BlogRef = #application.BlogDbObj.getBlogId()#
			ORDER BY Comment.DatePosted DESC
		</cfquery>

        <cfreturn Data>

    </cffunction>
			
	<cffunction name="getNumberUnmoderated" access="public" returntype="numeric" output="false"
			hint="Returns the number of unmodderated comments for a specific blog entry.">
		<cfset var Data = "[]" />
		
		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				count(Comment.Moderated )as NumModeratedPosts
			)
			FROM Comment as Comment 
			WHERE Comment.BlogRef = <cfqueryparam cfsqltype="cf_sql_integer" value="#application.BlogDbObj#">
		</cfquery>
			
		<cfif arrayLen(Data)>
			<cfset numModeratedPosts = Data[1]["NumModeratedPosts"]>
		<cfelse>
			<cfset numModeratedPosts = 0>
		</cfif>

		<cfreturn numModeratedPosts>
	</cffunction>

	<cffunction name="saveComment" access="public" output="false"
			hint="Saves a comment.">
		<cfargument name="commentId" type="numeric" required="true">
		<cfargument name="name" type="string" required="true">
		<cfargument name="email" type="string" required="true">
		<cfargument name="website" type="string" required="true">
		<cfargument name="ipAddress" type="string" required="true">
		<cfargument name="userAgent" type="string" required="true">
		<cfargument name="comments" type="string" required="true">
		<cfargument name="approved" type="boolean" required="true" default="false">
		<cfargument name="remove" type="boolean" required="false" default="false">
		<cfargument name="spam" type="boolean" required="false" default="false">
		<cfargument name="subscribe" type="boolean" required="false" default="false">
		<cfargument name="moderated" type="boolean" required="false" default="false">
		<cfargument name="promote" type="boolean" required="false" default="false">

		<!--- Note: comments are encoded on the proxyController page if they need to be --->
		<cfset arguments.comments = arguments.comments>
		<cfset arguments.name = left(arguments.name,125)>
		<cfset arguments.email = left(arguments.email,125)>
		<cfset arguments.website = left(arguments.website,255)>
			
		<!--- Automatically approve the comment if moderation is not turned on or if the user is logged in --->
		<cfif not arguments.moderated or application.Udf.isLoggedIn()>
			<cfset approved = 1>
		</cfif>	
			
		<cftransaction>
			
			<!--- **********************************************************************************************
			Save the user or commenter
			*************************************************************************************************--->

			<!--- The comment will use a UserRef if the commenter is a blog user (ie an admin or other role) --->
			<!--- 2026-12-07: by list, not as one record. entityLoad(..., true) stops with "query did not return a unique result: 2" when two
			records share the email (Ben Nadel has two Commenter records), so the comment could not be approved. The first (oldest) is used.
			The variables are cleared first: this component is shared, and a value left from an earlier save must not be reused. --->
			<cfset structDelete(variables, "UserDbObj")>
			<cfset structDelete(variables, "CommenterDbObj")>
			<cfset local.matchingUsers = entityLoad("Users", { Email = trim(arguments.email) }, "UserId asc")>
			<cfif arrayLen(local.matchingUsers)>
				<cfset UserDbObj = local.matchingUsers[1]>
			</cfif>
			<!--- The person making the comment is a generic commenter.  --->
			<cfif not isDefined("UserDbObj")>
				<!--- See if the commenter already exists. --->
				<!--- The commenter this comment already has, when its email is the one in the form; otherwise the oldest with that email (2026-12-07). --->
				<cfset local.matchingCommenters = entityLoad("Commenter", { Email = trim(arguments.email) }, "CommenterId asc")>
				<cfif len(arguments.commentId) and arrayLen(local.matchingCommenters) gt 1>
					<cfset local.currentComment = entityLoadByPK("Comment", val(arguments.commentId))>
					<cfif not isNull(local.currentComment) and not isNull(local.currentComment.getCommenterRef())>
						<cfloop array="#local.matchingCommenters#" index="local.thisCommenter">
							<cfif local.thisCommenter.getCommenterId() eq local.currentComment.getCommenterRef().getCommenterId()>
								<cfset CommenterDbObj = local.thisCommenter>
								<cfbreak>
							</cfif>
						</cfloop>
					</cfif>
				</cfif>
				<cfif not isDefined("CommenterDbObj") and arrayLen(local.matchingCommenters)>
					<cfset CommenterDbObj = local.matchingCommenters[1]>
				</cfif>
				<!--- If commenter does not exist, create a new commenter entity. --->
				<cfif not isDefined("CommenterDbObj")>
					<cfset CommenterDbObj =  entityNew("Commenter")>
				</cfif>
					
				<!--- 2026-11-22: this looked up a visitor record here and set it on the commenter with setAnonymousUserRef. The Commenter
				entity has no such property, and the record it found was the admin's own (this request), not the commenter's, so saving a
				visitor's comment in the comment window always stopped with an error. The commenter's IP address and browser are saved below. --->
				<cfset CommenterDbObj.setFullName(arguments.name)>
				<cfset CommenterDbObj.setEmail(arguments.email)>
				<cfset CommenterDbObj.setWebsite(arguments.website)>
				<cfset CommenterDbObj.setIpAddress(arguments.ipAddress)>
				<cfset CommenterDbObj.setHttpUserAgent(arguments.userAgent)>
				<!--- Ban the user if this is spam --->
				<cfif arguments.spam>
					<cfset CommenterDbObj.setBanned(true)>
				</cfif>

			</cfif><!---<cfif not isDefined("UserDbObj")>--->
					
			<!--- **********************************************************************************************
			Save the comment
			*************************************************************************************************--->

			<!--- Load the entity by the comment id. This is only available on update. --->
			<cfif len(arguments.commentId)>
				<cfset CommentDbObj = entityLoad("Comment", { CommentId = trim(arguments.commentId) }, "true" )>
			<cfelse>
				<cfset CommentDbObj = entityNew("Comment")>
			</cfif>
			<!--- Save the user or commenter --->
			<cfif isDefined("UserDbObj")>
				<cfset CommentDbObj.setUserRef(UserDbObj)>
			<cfelse>
				<cfset CommentDbObj.setCommenterRef(CommenterDbObj)>
			</cfif>
			<cfset CommentDbObj.setComment(arguments.comments)>
			<!--- don't  update the date posted if we are editing an existing comment --->
			<cfif not len(arguments.commentId)>
				<cfset CommentDbObj.setDatePosted(blogNow())>
			</cfif>
			<cfset CommentDbObj.setSubscribe(arguments.subscribe)>
			<cfset CommentDbObj.setModerated(arguments.moderated)>
			<!--- Whether it was approved before this save (2026-11-22), so the post's subscribers are only emailed when it is just approved. --->
			<cfset local.wasApproved = not isNull(CommentDbObj.getApproved()) and isBoolean(CommentDbObj.getApproved()) and CommentDbObj.getApproved()>
			<cfset CommentDbObj.setApproved(arguments.approved)>
			<cfset CommentDbObj.setSpam(arguments.spam)>		
			<cfset CommentDbObj.setRemove(arguments.remove)>
			<!--- Hide is not yet used. It is intended to allow the post to be seen by someone that is under a temporary ban without showing it to the general public. I am not yet there in my code. --->
			<cfset CommentDbObj.setHide(0)>	
			<!--- Promote is not yet used. --->
			<cfset CommentDbObj.setPromote(0)>
			<cfset CommentDbObj.setDate(blogNow())>

			<!--- Save the commenter (not there when the comment belongs to a blog user, 2026-12-07) --->
			<cfif isDefined("CommenterDbObj")>
				<cfset EntitySave(CommenterDbObj)>
			</cfif>
			<!--- Save the comment. --->
			<cfset EntitySave(CommentDbObj)>
			<!--- The post's cached comment list (2026-10-29): an approved or edited comment was counted but not listed until the cache was cleared. --->
			<cftry><cfset flushGalaxieCache(type = "comment", postId = CommentDbObj.getPostRef().getPostId())><cfcatch type="any"></cfcatch></cftry>
				
			<!--- **********************************************************************************************
			Email the post subscribers
			*************************************************************************************************--->
				
			<!--- Email the post subscribers when the comment was just approved (2026-11-22: not on every save of an approved comment, as the
			comment grid's approve does; getSubscriber - this called getSubscribers, which doesn't exist; local values; a failed email doesn't undo the save). --->
			<cfif arguments.approved and not local.wasApproved>
				<cftry>
					<cfset local.savedCommentId = CommentDbObj.getCommentId()>
					<cfset local.savedComment = application.blog.getComment(commentId=local.savedCommentId)>
					<cfset local.getPostSubscribers = application.blog.getSubscriber(postId=local.savedComment[1]["PostId"], verifiedOnly=true)>
					<cfloop from="1" to="#arrayLen(local.getPostSubscribers)#" index="local.i">
						<cfset local.emailTo = local.getPostSubscribers[local.i]["SubscriberEmail"]>
						<cfinvoke component="#RendererObj#" method="renderCommentEmailToPostSubscribers" returnvariable="local.postSubscriberEmail">
							<cfinvokeargument name="commentId" value="#local.savedCommentId#">
							<cfinvokeargument name="emailTo" value="#local.emailTo#">
						</cfinvoke>
						<cfset UtilsObj.mail(to=local.emailTo, subject="Message sent via #application.BlogDbObj.getBlogTitle()#", body=local.postSubscriberEmail)>
					</cfloop>
				<cfcatch type="any">
					<cflog file="galaxieBlogErrors" type="error" text="saveComment: the email to the post's subscribers for comment #arguments.commentId# was not sent: #cfcatch.message#">
				</cfcatch>
				</cftry>
			</cfif><!---<cfif arguments.approved>--->
				
			<!--- **********************************************************************************************
			Remove ALL of the users comments if this is spam (note: we're not deleting, just removing for now)
			*************************************************************************************************--->
			<cfif arguments.spam>
				
				<!--- Load the commenter object that was just saved. --->
				<cfset CommentDbObj = entityLoad("Comment", { CommentId = trim(arguments.commentId) }, "true" )>
					
				<!--- Get all of the records for this user or commenter and set them to spam --->
				<cfquery name="updateComment" dbtype="hql">
					UPDATE Comment
					SET 
						Spam = <cfqueryparam value="1" cfsqltype="bit">,
						Remove = <cfqueryparam value="1" cfsqltype="bit">
					WHERE 0=0
						AND CommenterRef = #CommenterDbObj.getCommenterId()#
				</cfquery>
			
			</cfif><!---<cfif arguments.spam>--->
					
		</cftransaction>
		
		<!--- Refresh the galaxie cache --->
		<cfif arguments.approved>
			<cfset flushGalaxieCache(type='comment', postId=CommentDbObj.getPostRef().getPostId())>
		</cfif>

		<cfreturn serializeJson(arguments.commentId)>
	</cffunction>
					
	<cffunction name="setModeratedComment" access="public" returnType="void" output="false" 
				hint="Sets a comment to approved">
		<cfargument name="id" type="string" required="true">
			
		<cfquery name="Data" dbtype="hql">
			UPDATE Post
			SET Moderated = <cfqueryparam value="1" cfsqltype="bit">
			WHERE PostId = <cfqueryparam value="#arguments.id#" cfsqltype="cf_sql_integer">
		</cfquery>

	</cffunction>
			
	<cffunction name="killComment" access="public" returnType="void" output="false"
				hint="Deletes a comment based on a separate id to identify the comment in email to the blog admin.">
		<cfargument name="kid" type="numeric" required="true">
		<cfset var q = "">
			
		<cfquery name="Data" dbtype="hql">
			DELETE FROM Comment
			WHERE Remove = <cfqueryparam value="1" cfsqltype="bit">
		</cfquery>

	</cffunction>
			
	<!---******************************************************************************************************** 
		Reactions
	*********************************************************************************************************--->
			
	<cffunction name="getPostLikeCount" access="public" returnType="numeric" output="false"
			hint="Gets the current reactions (like or dislike)">
		<cfargument name="postId" type="numeric" required="false" default="">
			
		<cfparam name="local.likes" type="numeric" default="0">
			
		<!--- This is a bit redundant, but validate that the postId is numeric. Using cfqueryparams with primary keys causes an error when using ORM --->
		<cfif not isNumeric(arguments.postId)>
			<cfset variables.utils.throw("'#arguments.postid#' must be numeric.")>
		</cfif>
			
		<!--- See if this user already hit a like or dislike. I want to save unique results. I need to use the db objects to extract the IDs --->
		<cfquery name="getPostLikes" dbtype="hql">
			SELECT new Map (
				COUNT(PostRatingId) as LikeCount
			)
			FROM PostRating
			WHERE 0=0
				AND Helpful = 1
				AND PostRef = #arguments.postId#
		</cfquery>
			
		<!--- Insert a record if it does not exist --->
		<cfif arrayLen(getPostLikes)>
			<cfset likeCount = getPostLikes[1]["LikeCount"]>
		</cfif>			
			
		<cfreturn likeCount>
			
	</cffunction>
			
	<cffunction name="getPostDislikeCount" access="public" returnType="numeric" output="false"
			hint="Gets the current reactions (like or dislike)">
		<cfargument name="postId" type="numeric" required="false" default="">
			
		<cfparam name="local.dislikes" type="numeric" default="0">
			
		<!--- This is a bit redundant, but validate that the postId is numeric. Using cfqueryparams with primary keys causes an error when using ORM --->
		<cfif not isNumeric(arguments.postId)>
			<cfset variables.utils.throw("'#arguments.postid#' must be numeric.")>
		</cfif>

		<!--- See if this user already hit a like or dislike. I want to save unique results. I need to use the db objects to extract the IDs --->
		<cfquery name="getPostDislikes" dbtype="hql">
			SELECT new Map (
				COUNT(PostRatingId) as DislikeCount
			)
			FROM PostRating
			WHERE 0=0
				AND Unhelpful = 1
				AND PostRef = #arguments.postId#
		</cfquery>
			
		<!--- Insert a record if it does not exist --->
		<cfif arrayLen(getPostDislikes)>
			<cfset dislikeCount = getPostDislikes[1]["DislikeCount"]>
		</cfif>			
			
		<cfreturn dislikeCount>
			
	</cffunction>
			
	<cffunction name="myVotes" access="public" returntype="string" output="false"
			hint="Determines if the user already voted for a like or dislike. Returns a list separated by an underscore ('likes_dislikes')">
		<cfargument name="postId" type="numeric" required="false" default="">
		<cfargument name="anonymousUserId" type="numeric" required="false" default="">
			
		<!--- This is a bit redundant, but validate that the postId is numeric. Using cfqueryparams with primary keys causes an error when using ORM --->
		<cfif not isNumeric(arguments.postId)>
			<cfset variables.utils.throw("'#arguments.postid#' must be numeric.")>
		</cfif>
		<cfif not isNumeric(arguments.anonymousUserId)>
			<cfset variables.utils.throw("'#arguments.anonymousUserId#' must be numeric.")>
		</cfif>

		<!--- See if this user already hit a like or dislike. I want to save unique results. I need to use the db objects to extract the IDs --->
		<cfquery name="MyLikes" dbtype="hql">
			SELECT new Map (
				COUNT(Helpful) as HelpfulCount
			)
			FROM PostRating
			WHERE 0=0
				AND Helpful > 0
				AND PostRef = #arguments.postId#
				AND AnonymousUserRef = #arguments.anonymousUserId#
		</cfquery>	
			
		<cfquery name="MyDislikes" dbtype="hql">
			SELECT new Map (
				COUNT(Unhelpful) as UnhelpfulCount
			)
			FROM PostRating
			WHERE 0=0
				AND Unhelpful > 0
				AND PostRef = #arguments.postId#
				AND AnonymousUserRef = #arguments.anonymousUserId#
		</cfquery>	
			
		<cfset myVotesStr = MyLikes[1]["HelpfulCount"] & "_" & MyDislikes[1]["UnhelpfulCount"]>
			
		<cfreturn myVotesStr>
			
	</cffunction>
			
	<cffunction name="getReactions" access="public" returntype="array" output="false"
			hint="Gets reactions based upon various optional criteria. Returns an HQL array">
		<cfargument name="postId" type="string" required="false" default="">
		<cfargument name="anonymousUserId" type="string" required="false" default="">
		<cfargument name="postTitle" type="string" required="false" default="">
		<cfargument name="httpUserAgent" type="string" required="false" default="">
		<cfargument name="ipAddressId" type="string" required="false" default="">
		<cfargument name="ipAddress" type="string" required="false" default="">
		<cfargument name="helpful" type="string" required="false" default="">
		<cfargument name="unhelpful" type="string" required="false" default="">
			
			<cfquery name="Data" dbtype="hql">
			SELECT new Map (     
				PostRating.PostRatingId as PostRatingId,
				Post.PostId as PostId, 
				Post.Title as Title, 
				AnonymousUser.AnonymousUserId as AnonymousUserId, 
				HttpUserAgent.HttpUserAgentId as HttpUserAgentId, 
				HttpUserAgent.HttpUserAgent as HttpUserAgent, 
				IpAddress.IpAddressId as IpAddressId, 
				IpAddress.IpAddress as IpAddress, 
				PostRating.Helpful as Helpful, 
				PostRating.Unhelpful as Unhelpful, 
				PostRating.Date as Date
				)
			FROM           
				Post as Post INNER JOIN
				PostRating as PostRating ON Post.PostId = PostRating.PostRef INNER JOIN
				AnonymousUser as AnonymousUser ON PostRating.AnonymousUserRef = AnonymousUser.AnonymousUserId INNER JOIN
				IpAddress as IpAddress ON AnonymousUser.IpAddressRef = IpAddress.IpAddressId INNER JOIN
				HttpUserAgent as HttpUserAgent ON AnonymousUser.HttpUserAgentRef = HttpUserAgent.HttpUserAgentId
			WHERE 0=0
			<!--- isNumeric was given the names in quotes, which are never numbers, so these two filters never applied (fixed 11-02). --->
			<cfif isSimpleValue(arguments.postId) and len(arguments.postId) and isNumeric(arguments.postId)>
				AND PostRating.PostRef = <cfqueryparam value="#arguments.postId#" cfsqltype="integer">
			</cfif>
			<cfif isSimpleValue(arguments.anonymousUserId) and len(arguments.anonymousUserId) and isNumeric(arguments.anonymousUserId)>
				AND PostRating.AnonymousUserRef = <cfqueryparam value="#arguments.anonymousUserId#" cfsqltype="integer">
			</cfif>
			<cfif len(arguments.postTitle)>
				AND Post.Title = <cfqueryparam value="#arguments.postTitle#" cfsqltype="varchar">
			</cfif>
			<cfif len(arguments.httpUserAgent)>
				AND HttpUserAgent.HttpUserAgent LIKE <cfqueryparam value="%#arguments.httpUserAgent#%" cfsqltype="varchar">
			</cfif>
			<cfif len(arguments.ipAddressId) and isNumeric(arguments.ipAddressId)>
				AND IpAddress.IpAddressId = <cfqueryparam value="#arguments.ipAddressId#" cfsqltype="integer">
			</cfif>
			<cfif len(arguments.ipAddress)>
				AND IpAddress.IpAddress = <cfqueryparam value="#arguments.ipAddress#" cfsqltype="varchar">
			</cfif>
			<cfif len(arguments.helpful)>
				AND PostRating.Helpful = <cfqueryparam value="#arguments.helpful#" cfsqltype="bit">
			</cfif>
			<cfif len(arguments.unhelpful)>
				AND PostRating.Unhelpful = <cfqueryparam value="#arguments.unhelpful#" cfsqltype="bit">
			</cfif>
			<!--- The newest reaction first (owner 11-02). --->
			ORDER BY PostRating.Date DESC, PostRating.PostRatingId DESC
		</cfquery>
				
		<cfreturn Data>
						
	</cffunction>

	<cffunction name="saveReaction" access="public" returnType="boolean" output="false"
			hint="Saves a user reaction (like or dislike). This will return a 0 if the user has already voted or a 1 if the vote was saved.">
		<cfargument name="postId" type="numeric" required="true">
		<cfargument name="anonymousUserId" type="numeric" required="true">
		<cfargument name="selectedId" type="string" required="true">
			
		<cfparam name="local.returnValue" default="0">
 			
		<!--- Load the post and anonymous user objects --->
		<cfset PostDbObj = entityLoad("Post", trim(arguments.postId), "true" )>
		<cfset AnonymousUserDbObj = entityLoad("AnonymousUser", trim(arguments.anonymousUserId), "true" )>

		<!--- See if this user already hit a like or dislike. I want to save unique results. I need to use the db objects to extract the IDs --->
		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				PostRatingId  as PostRatingId
			)
			FROM PostRating
			WHERE 0=0
				AND PostRef = #PostDbObj.getPostId()#
				AND AnonymousUserRef = #AnonymousUserDbObj.getAnonymousUserId()#
		</cfquery>
			
		<cftransaction>
			
		<!--- Insert a record if it does not exist --->
		<cfif arrayLen(Data)>
			<!--- Load it --->
			<cfset PostRatingDbObj = entityLoadByPk("PostRating", Data[1]["PostRatingId"] )>
		<cfelse>
			<!--- Create a new Post entity --->
			<cfset PostRatingDbObj = entityNew("PostRating")>
		</cfif>
		<!--- Use the entity objects to set the data. --->
		<cfset PostRatingDbObj.setPostRef(PostDbObj)>
		<cfset PostRatingDbObj.setAnonymousUserRef(AnonymousUserDbObj)>
		<cfif arguments.selectedId eq 'like'>
			<cfset PostRatingDbObj.setHelpful(1)>
			<cfset PostRatingDbObj.setUnHelpful(0)>
		<cfelse>
			<cfset PostRatingDbObj.setHelpful(0)>
			<cfset PostRatingDbObj.setUnHelpful(1)>
		</cfif>
		<cfset PostRatingDbObj.setDate(blogNow())>
		<!--- Save it. --->
		<cfset EntitySave(PostRatingDbObj)>
			
		</cftransaction>

		<!--- Return success back to the user --->
		<cfset returnValue = 1>		
		
		<cfreturn returnValue>
	</cffunction>
			
	<!---******************************************************************************************************** 
		Posts (an entry is a post)
	*********************************************************************************************************--->
			
	<cffunction name="postExists" access="public" returnType="boolean" output="false"
			hint="Returns true or false if an entry exists.">
		<cfargument name="id" type="numeric" required="true">
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var postFound = "">
			
		<cfset var Data = []>

		<cfif not structKeyExists(variables, "existsCache")>
			<cfset variables.existsCache = structNew() />
		</cfif>

		<cfif structKeyExists(variables.existsCache, arguments.id)>
			<cfreturn variables.existsCache[arguments.id]>
		</cfif>
			
		<cfquery name="Data" dbtype="hql">
			SELECT 
				new Map (PostId as PostId)
			FROM Post
			WHERE BlogRef = #application.BlogDbObj.getBlogId()#
				AND PostId = <cfqueryparam value="#arguments.id#" cfsqltype="cf_sql_varchar" maxlength="35">
		</cfquery>
			
		<cfif arrayLen(Data)>
			<cfset postFound = true>
		<cfelse>
			<cfset postFound = false>
		</cfif>

		<!--- I'm not sure what this really does, but I'll leave it and set it like Raymond did. --->
		<cfset variables.existsCache[arguments.id] = postFound>
			
		<!--- Return it. --->
		<cfreturn postFound>

	</cffunction>
			
	<cffunction name="pageExists" access="public" returnType="boolean" output="false"
			hint="Queries the Post table using the posId or alias and returns true or false if a page exists. Used in the parses.cfm tag to distinguish between a category and a page. Both categories and pages will only have one value in the URL, the category alias, or the post alias">
		<cfargument name="postId" type="string" required="false" default="">
		<cfargument name="postAlias" type="string" required="false" default="">
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var postFound = "">
			
		<cfset var Data = []>
			
		<cfquery name="Data" dbtype="hql">
			SELECT 
				new Map (PostId as PostId)
			FROM Post
			WHERE BlogRef = #application.BlogDbObj.getBlogId()#
			AND IsPage = 1
			<cfif len(arguments.postId)>
				AND PostId = <cfqueryparam value="#arguments.postId#" cfsqltype="cf_sql_integer">
			</cfif>
			<cfif len(arguments.postAlias)>
				AND PostAlias = <cfqueryparam value="#arguments.postAlias#" cfsqltype="cf_sql_varchar">
			</cfif>
		</cfquery>
			
		<cfif arrayLen(Data)>
			<cfset postFound = true>
		<cfelse>
			<cfset postFound = false>
		</cfif>
			
		<!--- Return it. --->
		<cfreturn postFound>

	</cffunction>
			
	<!---******************************************************************************************************** 
		Determine if post is a blog post or a page
	*********************************************************************************************************--->
			
	<cffunction name="postIsPage" access="public" returnType="boolean" output="false"
			hint="Returns true or false.">
		<cfargument name="id" type="numeric" required="true">
			
		<cfset var Data = []>
			
		<cfquery name="Data" dbtype="hql">
			SELECT 
				new Map (IsPage as IsPage)
			FROM Post
			WHERE BlogRef = #application.BlogDbObj.getBlogId()#
				AND PostId = <cfqueryparam value="#arguments.id#" cfsqltype="cf_sql_varchar" maxlength="35">
		</cfquery>
			
		<cfdump var="#Data#">
			
		<cfif arrayLen(Data)>
			<cfset isPage = Data[1]["IsPage"]>
		<cfelse>
			<cfset isPage = false>
		</cfif>
			
		<!--- Return it. --->
		<cfreturn isPage>

	</cffunction>
			
	<cffunction name="postIsBlogPost" access="public" returnType="boolean" output="false"
			hint="Returns true or false.">
		<cfargument name="id" type="numeric" required="true">
			
		<cfset var Data = []>
			
		<cfquery name="Data" dbtype="hql">
			SELECT 
				new Map (IsBlogPost as IsBlogPost)
			FROM Post
			WHERE BlogRef = #application.BlogDbObj.getBlogId()#
				AND PostId = <cfqueryparam value="#arguments.id#" cfsqltype="cf_sql_varchar" maxlength="35">
		</cfquery>
			
		<cfif arrayLen(Data)>
			<cfset isBlogPost = Data[1]["IsBlogPost"]>
		<cfelse>
			<cfset isBlogPost = false>
		</cfif>
			
		<!--- Return it. --->
		<cfreturn isBlogPost>

	</cffunction>
			
	<!--- **********************************************************************************************
		Get the posts that match the variables that were sent in.
	*************************************************************************************************--->
			
	<cffunction name="getPostsTitleAndId" access="public" returnType="array" output="false"
			hint="This only gets the PostId and Title and is used for the widgets that only need a tiny subset of the post data">
		<cfargument name="released" type="boolean" required="false" default="true" hint="If true, only displays posts that have been released.">
			
		<cfset var Data = []>

		<!--- Note: the original BlogCfc logic used date add functions on the sql column to get the proper date with the server offset values. I am performing operations on the where clause value. --->
		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				Post.PostId as PostId,
				Post.Title as Title)
			FROM Post as Post 
			WHERE 0=0
			AND Post.Remove = <cfqueryparam value="0" cfsqltype="cf_sql_bit">
		<cfif arguments.released eq true>
			AND Post.Released = <cfqueryparam value="1" cfsqltype="bit">
		</cfif>
			AND Post.BlogRef = #application.BlogDbObj.getBlogId()#
			ORDER BY 
				Post.DatePosted DESC, 
				Post.Title ASC
		</cfquery>	
						
		<!--- Return the data. --->
		<cfreturn Data><!---Debugging (change the return type when testing) --->

	</cffunction>
			
	<cffunction name="getPostAlias" access="public" returnType="string" output="false"
			hint="Gets a post alias. Used to validate that an alias is unique">
		<cfargument name="postAlias" type="string" required="true">
		
		<!--- Get the alias. --->
		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				PostAlias as PostAlias
			)
			FROM Post
			WHERE 
				PostAlias = <cfqueryparam value="#arguments.postAlias#" cfsqltype="cf_sql_varchar">
				AND Remove = <cfqueryparam value="0" cfsqltype="cf_sql_bit">
				AND BlogRef = #application.BlogDbObj.getBlogId()#
		</cfquery>
			
		<cfif arrayLen(Data)>
			<cfreturn Data[1]["PostAlias"]>
		<cfelse>
			<cfreturn ''>
		</cfif>
		
	</cffunction>
				
	<cffunction name="getPostTitle" access="public" returnType="string" output="false"
			hint="Gets a post title. Used to validate that a title is unique">
		<cfargument name="postTitle" type="string" required="true">
		
		<!--- Get the alias. --->
		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				Title as Title
			)
			FROM Post
			WHERE 
				Title = <cfqueryparam value="#arguments.postTitle#" cfsqltype="cf_sql_varchar">
				AND Remove = <cfqueryparam value="0" cfsqltype="cf_sql_bit">
				AND BlogRef = #application.BlogDbObj.getBlogId()#
		</cfquery>
		
		<cfif arrayLen(Data)>
			<cfreturn Data[1]["Title"]>
		<cfelse>
			<cfreturn ''>
		</cfif>
			
	</cffunction>
				
	<cffunction name="getPostByTitle" access="public" returnType="array" output="false"
			hint="Gets the post details by the title. Determines whether the post is unique">
		<cfargument name="postTitle" type="string" required="true">
		
		<!--- Get the alias. --->
		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				PostId as PostId,
				Title as Title,
				PostAlias as PostAlias
			)
			FROM Post
			WHERE 
				Title = <cfqueryparam value="#arguments.postTitle#" cfsqltype="cf_sql_varchar">
				AND Remove = <cfqueryparam value="0" cfsqltype="cf_sql_bit">
				AND BlogRef = #application.BlogDbObj.getBlogId()#
		</cfquery>
			
		<cfreturn Data>
			
	</cffunction>
			
	<cffunction name="getPostRedirect" access="public" returnType="array" output="false"
			hint="Gets a post redirect, if it exists">
		<cfargument name="postAlias" type="string" required="true">
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var Data = "">
		
		<!--- Get the alias. --->
		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				Post.RedirectUrl as RedirectUrl,
				Post.RedirectType as RedirectType
			)
			FROM Post as Post
			WHERE 
				PostAlias = <cfqueryparam value="#arguments.postAlias#" cfsqltype="cf_sql_varchar">
		</cfquery>
		
		<!--- Return it --->
		<cfreturn Data>
			
	</cffunction>
			
	<cffunction name="getPostList" access="public" returnType="string" output="false" 
			hint="Returns a list of post id's or names depending upon the listType argument. This list is unfiltered other than the filtering out posts that were deleted or removed.">
		<cfargument name="listType" type="string" required="true" hint="Either postIdList, postTitleList, or postAliasList">
			
		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				PostId as PostId,
				Title as Title, 
				PostAlias as PostAlias
			)
			FROM Post
			WHERE 
				Remove = <cfqueryparam value="0" cfsqltype="cf_sql_bit">
				AND BlogRef = #application.BlogDbObj.getBlogId()#
		</cfquery>
		
		<cfif arguments.listType eq 'postIdList'>
			<cfparam name="local.postIdList" default="">
			<cfif arrayLen(Data)>
				<!--- Loop through the array --->
				<cfloop from="1" to="#arrayLen(Data)#" index="i">
					<cfif i lt arrayLen(Data)>
						<cfset postIdList = postIdList & Data[i]["PostId"] & ",">
					<cfelse>
						<cfset postIdList = postIdList & Data[i]["PostId"]>
					</cfif>
				</cfloop>
			</cfif> 
			<!--- Return the list of id's --->
			<cfreturn postIdList>
				
		<cfelseif listType eq 'postTitleList'>
			<cfparam name="local.postTitleList" default="">
			<cfif arrayLen(Data)>
				<!--- Loop through the array --->
				<cfloop from="1" to="#arrayLen(Data)#" index="i">
					<cfif i lt arrayLen(Data)>
						<cfset postTitleList = postTitleList & Data[i]["Title"] & ",">
					<cfelse>
						<cfset postTitleList = postTitleList & Data[i]["Title"]>
					</cfif>
				</cfloop>
			</cfif> 
			<!--- Return the list of titles --->
			<cfreturn postTitleList>
				
		<cfelseif arguments.listType eq 'postAliasList'>
			<cfparam name="local.postAliasList" default="">
			<cfif arrayLen(Data)>
				<!--- Loop through the array --->
				<cfloop from="1" to="#arrayLen(Data)#" index="i">
					<cfif i lt arrayLen(Data)>
						<cfset postAliasList = postAliasList & Data[i]["PostAlias"] & ",">
					<cfelse>
						<cfset postAliasList = postAliasList & Data[i]["PostAlias"]>
					</cfif>
				</cfloop>
			</cfif> 
			<!--- Return the list of aliases --->
			<cfreturn postAliasList>
		</cfif>
						
	</cffunction>
					
	<cffunction name="getPostByPostUuid" access="public" returnType="array" output="false"
			hint="Gets the post details by the post UUID. Used to get the postId when importing data from previous versions of BlogCfc">
		<cfargument name="postUuid" type="string" required="true">
		
		<!--- Get the alias. --->
		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				PostId as PostId,
				Title as Title,
				PostAlias as PostAlias
			)
			FROM Post
			WHERE 
				PostUuid = <cfqueryparam value="#arguments.postUuid#" cfsqltype="cf_sql_varchar">
				AND Remove = <cfqueryparam value="0" cfsqltype="cf_sql_bit">
				AND BlogRef = #application.BlogDbObj.getBlogId()#
		</cfquery>
			
		<cfreturn Data>
			
	</cffunction>
			
	<cffunction name="getPostUrlByPostId" access="public" returnType="string" output="false"
			hint="The post URL is created dynamically. Use this function to get the postUrl by a given Post.PostId">
		<cfargument name="postId" required="yes">
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var postUrl = "">
		
		<!--- If the application.serverRewriteRuleInPlace variable has been set to true, we need to eliminate 'index.cfm' from the blog post link. --->
		<cfif application.serverRewriteRuleInPlace>
			<cfset postUrl = replaceNoCase(application.blog.makeLink(arguments.postId), '/index.cfm', '')>
		<cfelse>
			<cfset postUrl = application.blog.makeLink(arguments.postId)>
		</cfif>
		
		<cfreturn postUrl>
			
	</cffunction>
			
	<cffunction name="getPostByPostId" access="public" returntype="any" output="false"
			hint="Helper function for the getPost method. The getPost method expects a structure, so here we will take a postId and turn it into a structure that will be passed to the get post method that will allow us to use a single postId. Typically invoked with ( getPostByPostId(postId, showPendingPosts, showRemovedPosts) )">	
		<cfargument name="postId" type="numeric" required="true">
		<cfargument name="showPendingPosts" type="boolean" required="false" default="false">
		<cfargument name="showRemovedPosts" type="boolean" required="false" default="false">
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var getPost = "">
		<cfset var params = "">
		
		<!--- Create our parameters struct --->
		<cfset params = structNew()>
		<!--- Stuff the postId into the new struct. --->
		<cfset params.byEntry = val(arguments.postId)>
		<!--- Original code:
		Invoke the getPost method sending in the new struct ((getPost(params, showPendingPosts, showRemovedPosts, showJsonLd, showPromoteAtTopOfQuery))). 
		<cfset getPost = application.blog.getPost(params,showPendingPosts,showRemovedPosts,true,false)>
		--->
		<cfinvoke component="#application.blog#" method="getPost" returnvariable="getPost">
			<cfinvokeargument name="params" value="#params#">
			<!--- Only show blog posts --->
			<cfinvokeargument name="showPages" value="true">
			<cfinvokeargument name="showBlogPosts" value="true">
			<cfinvokeargument name="showPendingPosts" value="#arguments.showPendingPosts#">
			<cfinvokeargument name="showRemovedPosts" value="#arguments.showRemovedPosts#">
			<cfinvokeargument name="showJsonLd" value="true">
			<cfinvokeargument name="showPromoteAtTopOfQuery" value="false">
		</cfinvoke>
			
		<!--- Return it. --->
		<cfreturn getPost>

	</cffunction>

	<cffunction name="getPageCollectionByPageCollectionId" access="public" returntype="array" output="false"
			hint="Same shape/field names as getPostByPostId's enclosure-related fields (MediaId, MediaUrl, MediaPath,
			MediaType, MimeType, EnclosureMapId, EnclosureCarouselId, ProviderVideoId, MediaVideoCoverUrl,
			MediaVideoVttFileUrl), so enclosureImageEditor.cfm and azureMap.cfm can read either a Post or a Page
			Collection through the exact same getPost[1][...] code without branching on every field access.">
		<cfargument name="pageCollectionId" type="numeric" required="true">

		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				pc.PageCollectionId as PageCollectionId,
				pc.Title as Title,
				pc.Description as Description,
				Enclosure.MediaId as MediaId,
				Enclosure.MediaTitle as MediaTitle,
				Enclosure.MediaPath as MediaPath,
				Enclosure.MediaUrl as MediaUrl,
				Enclosure.MediaThumbnailUrl as MediaThumbnailUrl,
				Enclosure.MediaHeight as MediaHeight,
				Enclosure.MediaSize as MediaSize,
				Enclosure.MediaVideoCoverUrl as MediaVideoCoverUrl,
				Enclosure.MediaVideoVttFileUrl as MediaVideoVttFileUrl,
				Enclosure.ProviderVideoId as ProviderVideoId,
				EnclosureMap.MapId as EnclosureMapId,
				EnclosureCarousel.CarouselId as EnclosureCarouselId,
				MediaType.MediaType as MediaType,
				MimeType.MimeTypeId as MimeTypeId,
				MimeType.MimeType as MimeType
			)
			FROM PageCollection as pc
			LEFT JOIN pc.EnclosureMedia as Enclosure
			LEFT JOIN Enclosure.MediaTypeRef as MediaType
			LEFT JOIN Enclosure.MimeTypeRef as MimeType
			LEFT JOIN pc.EnclosureMap as EnclosureMap
			LEFT JOIN pc.EnclosureCarousel as EnclosureCarousel
			WHERE pc.PageCollectionId = <cfqueryparam value="#arguments.pageCollectionId#" cfsqltype="cf_sql_integer">
		</cfquery>

		<!--- Every LEFT JOINed column above is a true SQL/Java null when this Page Collection has no
		Enclosure/Map/Carousel row yet (the common case - a fresh collection). Adobe ColdFusion's
		<cfset x = nullValue> does not create the variable "x" at all (unlike Lucee), so a caller doing
		<cfset mediaUrl = getPost[1]["MediaUrl"]> on an untouched raw null throws "Variable MEDIAURL is undefined"
		the moment it's read - normalize every field to '' here (empty string reads as "no value" everywhere this
		result is consumed, e.g. len(enclosureMapId), matching Post's own convention) so this is a true drop-in
		replacement for getPostByPostId's enclosure fields regardless of engine. --->
		<cfset var normalizedFields = ["MediaId","MediaTitle","MediaPath","MediaUrl","MediaThumbnailUrl","MediaHeight","MediaSize","MediaVideoCoverUrl","MediaVideoVttFileUrl","ProviderVideoId","EnclosureMapId","EnclosureCarouselId","MediaType","MimeTypeId","MimeType"]>
		<cfif arrayLen(Data)>
			<cfloop array="#normalizedFields#" index="fieldName">
				<cfif not structKeyExists(Data[1], fieldName) or isNull(Data[1][fieldName])>
					<cfset Data[1][fieldName] = "">
				</cfif>
			</cfloop>
		</cfif>

		<cfreturn Data>

	</cffunction>

	<cffunction name="getDatePosted" access="public" returnType="date" output="false"
		hint="Returns the date/time the post was posted">
		<cfargument name="postId" type="numeric" required="true" hint="Supply the postId.">
		
		<cfset var Data = "[]" />
			
		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				Post.DatePosted as DatePosted
			)
			FROM Post as Post 
			WHERE 0=0
				AND Post.Remove = <cfqueryparam value="0" cfsqltype="cf_sql_bit">
				AND Post.PostId = <cfqueryparam cfsqltype="cf_sql_integer" value="#arguments.postId#">
		</cfquery>
    	
		<cfreturn Data[1]["DatePosted"]>
	</cffunction>
			
	<cffunction name="getTotalPostCount" access="public" returntype="numeric" output="false"
		hint="Returns the total number of posts in the blog minus any posts that have been removed.">

		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				count(Post.PostId) as PostCount
			)
			FROM Post as Post 
			WHERE Post.Released = <cfqueryparam cfsqltype="cf_sql_bit" value="1">
			AND Post.Remove = <cfqueryparam value="0" cfsqltype="cf_sql_bit">
			</cfquery>
		<cfreturn Data[1]["PostCount"]>

	</cffunction>
	
	<!--- Used with the recent posts pod --->
	<cffunction name="getRecentPosts" access="public" returntype="array" output="false"
		hint="Returns the last 5 posts.">
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var Data = "">
		
		<!--- The author too (2026-11-07, owner: the Recent Posts pod shows who wrote each post and when). coalesce: a column that is
		NULL on every row is left out of the map on one engine and not the other (DisplayName is often never set). --->
		<cfquery name="Data" dbtype="hql" ormoptions="#{maxresults=5}#">		
			SELECT new Map (
				Post.PostId as PostId,
				Post.IsPage as IsPage,
				Post.PostUuid as PostUuid,
				Post.PostAlias as PostAlias,
				Post.Title as Title,
				Post.DatePosted as DatePosted,
				coalesce(User.FullName, '') as FullName,
				coalesce(User.DisplayName, '') as DisplayName)
			FROM Post as Post
			LEFT JOIN Post.UserRef as User
			WHERE Post.Released = <cfqueryparam value="1" cfsqltype="cf_sql_bit">
			AND Post.Remove = <cfqueryparam value="0" cfsqltype="cf_sql_bit">
			AND (Post.IsPage = <cfqueryparam value="0" cfsqltype="cf_sql_bit"> OR Post.IsPage IS NULL)
			ORDER BY Post.DatePosted DESC
		</cfquery>

		<cfreturn Data>

	</cffunction>

	<!--- Used with the pages pod --->
	<cffunction name="getPages" access="public" returntype="array" output="false"
		hint="Returns the pages from the post table">
		<cfargument name="type" type="string" required="false" default="active" hint="Get 'active' pages, or 'all'">
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var Data = "">
		
		<cfquery name="Data" dbtype="hql">		
			SELECT DISTINCT new Map (
				Post.PostId as PostId,
				Post.PostUuid as PostUuid,
				Post.PostAlias as PostAlias,
				Post.Title as Title,
				Post.DatePosted as DatePosted)
			FROM Post as Post 
			WHERE Post.IsPage = <cfqueryparam value="1" cfsqltype="cf_sql_bit">
			<cfif arguments.type eq 'active'>
			AND Post.Released = <cfqueryparam value="1" cfsqltype="cf_sql_bit">
			</cfif>
			AND Post.Remove = <cfqueryparam value="0" cfsqltype="cf_sql_bit">
			ORDER BY Post.Title ASC
		</cfquery>
		
		<cfreturn Data>
			
	</cffunction>
				
	<!--- Used with the pages pod --->
	<cffunction name="getPagesByCategoryId" access="public" returntype="array" output="false"
		hint="Returns the pages from the post table">
		<cfargument name="categoryId" type="string" required="true" default="" hint="Gets the pages by a given categoryId">
		<cfargument name="type" type="string" required="false" default="active" hint="Get 'active' pages, or 'all'">
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var Data = "">
			
		<cfquery name="Data" dbtype="hql">
			SELECT new Map (       
				Post.PostId as PostId,
				Post.IsPage as IsPage,
				Post.PostUuid as PostUuid,
				Post.PostAlias as PostAlias,
				Post.Title as Title,
				Post.DatePosted as DatePosted
			)
			FROM    
				Post as Post INNER JOIN
				PostCategoryLookup as PostCategoryLookup ON Post.PostId = PostCategoryLookup.PostRef INNER JOIN
				Category as Category ON PostCategoryLookup.CategoryRef = Category.CategoryId
			WHERE        (Post.IsPage = 1) 
			AND (Category.CategoryId = <cfqueryparam value="#arguments.categoryId#" cfsqltype="integer">)
			<cfif arguments.type eq 'active'>
				AND (Post.Released = <cfqueryparam value="1" cfsqltype="cf_sql_bit">)
			</cfif>
			AND (Post.Remove = <cfqueryparam value="0" cfsqltype="cf_sql_bit">)
			ORDER BY Post.Title
		</cfquery>
		
		<cfreturn Data>
			
	</cffunction>
			
	<cffunction name="getRelatedPosts" access="public" returntype="array" output="false" 
			hint="returns related posts for a specific blog post.">
	    <cfargument name="postId" type="numeric" required="true" />
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var Data = "">
		<cfset var getBackwardRelatedPost = "">
		<cfset var getRelatedPost = "">
		<cfset var i = "">
		<cfset var relatedPosts = "">
	
		<!--- Initialize our data object.--->
		<cfset Data = [] />
		
		<!--- Note: ColdFusion ORM (Hibernate) does not support unions at this time so we will have to break out this query into individual parts. BlogThis under UNION --->
		<!--- Create an empty list to store the postId --->
		<cfset relatedPosts="">

		<!--- Get the related post. This will get the RelatedPostRef by the PostRef --->
		<cfquery name="getRelatedPost" dbtype="hql">
			SELECT DISTINCT new Map (
				RelatedPost.PostId as PostId
			)
			FROM Post as Post 
			JOIN Post.RelatedPosts as RelatedPost	
			WHERE Post.PostId = <cfqueryparam value="#postId#" cfsqltype="cf_sql_integer" maxlength="35" />
			<cfif not application.Udf.isLoggedIn()>
				AND Post.Released = <cfqueryparam value="1" cfsqltype="cf_sql_bit">
			</cfif>
			<!--- Do not include removed posts --->
			AND Post.Remove = <cfqueryparam value="0" cfsqltype="cf_sql_bit">
			AND Post.BlogRef = #application.BlogDbObj.getBlogId()#
		</cfquery>
		<!---<cfdump var="#getRelatedPost#">--->

		<!--- Collect the related post ID's --->
		<cfloop from="1" to="#arrayLen(getRelatedPost)#" index="i">
			  <cfset relatedPosts = listAppend(relatedPosts, getRelatedPost[i]["PostId"])>
		</cfloop>

		<!--- Get the backwards related post. This will get the PostRef by the RelatedPostRef --->
		<cfquery name="getBackwardRelatedPost" dbtype="hql">
			SELECT DISTINCT new Map (
				Post.PostId as PostId
			)
			FROM Post as Post 
			JOIN Post.RelatedPosts as RelatedPost	
			WHERE RelatedPost.PostId = <cfqueryparam value="#postId#" cfsqltype="cf_sql_integer" maxlength="35" />
			<cfif not application.Udf.isLoggedIn()>
				AND Post.Released = <cfqueryparam value="1" cfsqltype="cf_sql_bit">
			</cfif>
			<!--- Do not include removed posts --->
			AND Post.Remove = <cfqueryparam value="0" cfsqltype="cf_sql_bit">
			AND Post.BlogRef = #application.BlogDbObj.getBlogId()#
		</cfquery>
		<!---<cfdump var="#getBackwardRelatedPost#">--->

		<!--- Collect the backward post ID's --->
		<cfloop from="1" to="#arrayLen(getBackwardRelatedPost)#" index="i">
			  <cfset relatedPosts = listAppend(relatedPosts, getBackwardRelatedPost[i]["PostId"])>
		</cfloop>	
		<!---<cfdump var="#relatedPosts#">--->

		<!--- Now that we have collected our Id's, make the query that will be returned to the client. --->
		<cfif len(relatedPosts)>
			<cfquery name="Data" dbtype="hql">
				SELECT DISTINCT new Map (
					Post.PostId as PostId,
					Post.PostUuid as PostUuid,
					Post.PostAlias as PostAlias,
					Post.Title as Title,
					Post.DatePosted as DatePosted)
				FROM Post as Post 
				WHERE Post.PostId IN (<cfoutput>#relatedPosts#</cfoutput>)
				<!--- don't  include the current post --->
				AND Post.PostId <> <cfqueryparam value="#postId#" cfsqltype="cf_sql_integer" maxlength="35" />
				<!--- Do not include removed posts --->
				AND Post.Remove = <cfqueryparam value="0" cfsqltype="cf_sql_bit">
				ORDER BY Post.DatePosted ASC
			</cfquery>
			<!---<cfdump var="#Data#">--->
		</cfif>
					
		<!--- Return the array ---> 
		<cfreturn Data>

	</cffunction>
			
	<cffunction name="getRecentPostReads" access="public" returnType="struct" output="false"
			hint="Reads of each post by people (not bots) in the last few days, from the visitor log: { postId: reads }. Every page load counts, as on the admin home's Most read card (AdminHome.cfc getTraffic). Kept for five minutes.">
		<cfargument name="days" type="numeric" required="false" default="30">
		<cfset var cacheKey = "galaxieRecentReads" & application.BlogDbObj.getBlogId() & "_" & int(arguments.days)>
		<cfset var result = {}>
		<cfset var q = "">
		<cfif structKeyExists(application, cacheKey) and dateDiff("n", application[cacheKey].made, now()) lt 5>
			<cfreturn application[cacheKey].data>
		</cfif>
		<!--- Off switch (2026-10-27): no reads; Popular posts falls back to the old ranking. --->
		<cfif isOff("recentReads")>
			<cfreturn {}>
		</cfif>
		<!--- ReadCount, not Reads: READS is a reserved word in MySQL and MariaDB (2026-10-29). --->
		<cftry>
			<cfset q = queryExecute("
				SELECT v.PostRef AS PostId, COUNT(*) AS ReadCount
				FROM VisitorLog v JOIN Post p ON p.PostId = v.PostRef LEFT JOIN AnonymousUser a ON a.AnonymousUserId = v.AnonymousUserRef
				WHERE v.Date >= :since AND p.BlogRef = :blogId AND (a.IsBot = 0 OR a.IsBot IS NULL)
				GROUP BY v.PostRef",
				{ since = { value = dateAdd("d", -int(arguments.days), blogNow()), cfsqltype = "cf_sql_timestamp" }, blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" } },
				{ datasource = application.dsn })>
			<cfloop query="q"><cfset result[q.PostId] = val(q.ReadCount)></cfloop>
			<cfcatch type="any">
				<cflog file="galaxieBlogErrors" type="warning" text="getRecentPostReads: #cfcatch.message#">
			</cfcatch>
		</cftry>
		<cfset application[cacheKey] = { made: now(), data: result }>
		<cfreturn result>
	</cffunction>

	<cffunction name="getPopularPostIdList" access="public" returnType="string" output="false"
			hint="The popular posts strip (2026-10-24, owner): released blog posts most read by people in the last 30 days, then, to fill it on a quiet blog, the rest by the old ranking (lifetime views a month). A comma list of up to count PostIds, most popular first.">
		<cfargument name="count" type="numeric" required="false" default="12">
		<cfset var reads = getRecentPostReads(30)>
		<cfset var ranked = []>
		<cfset var postId = "">
		<cfset var item = {}>
		<cfset var ids = []>
		<cfset var live = []>
		<cfset var older = []>
		<cfset var readIds = []>
		<!--- Only released, not removed blog posts (not pages) of this blog. --->
		<cfif not structIsEmpty(reads)>
			<cfloop list="#structKeyList(reads)#" index="postId"><cfset arrayAppend(readIds, javacast("int", postId))></cfloop>
			<cfset live = ormExecuteQuery("SELECT Post.PostId FROM Post as Post WHERE Post.PostId IN (:ids) AND Post.Released = :yes AND Post.Remove = :no AND (Post.IsPage = :no OR Post.IsPage IS NULL) AND Post.BlogRef.BlogId = :blogId",
				{ ids = readIds, yes = true, no = false, blogId = application.BlogDbObj.getBlogId() })>
			<cfloop array="#live#" index="postId"><cfset arrayAppend(ranked, { id: postId, reads: reads[postId] })></cfloop>
			<cfset arraySort(ranked, function (a, b) { return b.reads - a.reads; })>
			<cfloop array="#ranked#" index="item"><cfif arrayLen(ids) lt arguments.count><cfset arrayAppend(ids, item.id)></cfif></cfloop>
		</cfif>
		<cfif arrayLen(ids) lt arguments.count>
			<cfset older = ormExecuteQuery("SELECT Post.PostId FROM Post as Post WHERE Post.Released = :yes AND Post.Remove = :no AND (Post.IsPage = :no OR Post.IsPage IS NULL) AND Post.BlogRef.BlogId = :blogId AND Post.DatePosted IS NOT NULL
				ORDER BY Post.NumViews/(month(current_date())-month(Post.DatePosted)+12*(year(current_date())-year(Post.DatePosted))+1) DESC",
				{ yes = true, no = false, blogId = application.BlogDbObj.getBlogId() }, false, { maxresults = arguments.count * 2 })>
			<cfloop array="#older#" index="postId">
				<cfif arrayLen(ids) lt arguments.count and not arrayFind(ids, postId)><cfset arrayAppend(ids, postId)></cfif>
			</cfloop>
		</cfif>
		<cfreturn arrayToList(ids)>
	</cffunction>

	<cffunction name="getPosts" access="public" returnType="array" output="false"
			hint="Gets data from the post table in the database. Used as the base query for various grid widgets. Note: to prevent a wierd Hibernate AST error, we need to limit the query to one query clause.">
		
		<cfargument name="user" required="no" default="">
		<cfargument name="alias" required="no" default="">
		<cfargument name="title" required="no" default="">
		<cfargument name="description" required="no" default="">
		<cfargument name="body" required="no" default="">
		<cfargument name="moreBody" required="no" default="">
		<cfargument name="numViews" required="no" default="">
		<cfargument name="posted" required="no" default="">
		<cfargument name="showBlogPosts" type="boolean" required="false" default="true">
		<cfargument name="showPages" type="boolean" required="false" default="false">
		<cfargument name="showRemovedPosts" type="boolean" required="false" default="false">
		<cfargument name="released" type="string" required="false" default="">
		
		<cfset var Data = []>
			
		<!--- **********************************************************************************************
			Get the posts that match the variables that were sent in.
		*************************************************************************************************--->

		<!--- Note: the original BlogCfc logic used date add functions on the sql column to get the proper date with the server offset values. I am performing operations on the where clause value. --->
		<!--- Note: I needed to remove some of the clauses prevent the following error: QuerySyntaxException: unexpected AST node: --->
		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				User.UserId as UserId,
				User.FullName as FullName,
				User.Email as Email,
				Post.PostId as PostId,
				Post.ThemeRef as ThemeRef,
				Post.PostUuid as PostUuid,
				Post.PostAlias as PostAlias,
				Post.Title as Title,
				Post.Description as Description,
				Post.Body as Body,
				Post.MoreBody as MoreBody,
				Enclosure.MediaId as MediaId,
				Enclosure.MediaTitle as MediaTitle,
				Enclosure.MediaPath as MediaPath,
				Enclosure.MediaUrl as MediaUrl,
				Enclosure.MediaHeight as MediaHeight,
				Enclosure.MediaSize as MediaSize,
				MediaType.MediaType as MediaType,
				MimeType.MimeTypeId as MimeTypeId,
				MimeType.MimeType as MimeType,
				Post.AllowComment as AllowComment,
				Post.NumViews as NumViews,
				Post.NumViews/(CASE WHEN (month(current_date())-month(DatePosted)+12*(year(current_date())-year(DatePosted))+1) < 1 THEN 1 ELSE (month(current_date())-month(DatePosted)+12*(year(current_date())-year(DatePosted))+1) END) as ViewsPerDay, 
				Post.Mailed as Mailed,
				Post.Released as Released,
				<!--- Who can read it (2026-11-20): the lock in the Blog Posts and Pages grids. --->
				COALESCE(Post.ReadAccess, '') as ReadAccess,
				Post.BlogSortDate as BlogSortDate,
				Post.DatePosted as DatePosted, 
				Post.Date as Date)
			FROM Post as Post 
			<!--- UserRef is the actual database foreign key pointing to the Users table. --->
			JOIN Post.UserRef as User
			<!--- EnclosureMedia is the psuedo object based key in Post.cfc that points to the Media table. --->
			LEFT JOIN Post.EnclosureMedia as Enclosure
			<!--- We need to traverse the Post.EnclosureMedia object to get to the MimeTypeRef and MediaType objects --->
			LEFT JOIN Enclosure.MediaTypeRef as MediaType 
			LEFT JOIN Enclosure.MimeTypeRef as MimeType
			WHERE 0=0
			<cfif arguments.alias neq "">
				AND Post.PostAlias = <cfqueryparam value="#left(arguments.alias,100)#" cfsqltype="cf_sql_varchar" maxlength="100">
			</cfif>
			<cfif arguments.title neq "">
				AND Post.Title LIKE <cfqueryparam value="%#arguments.title#%" cfsqltype="cf_sql_varchar" maxlength="100">
			</cfif>
			<cfif arguments.description neq "">
				AND Post.Description = <cfqueryparam value="#left(arguments.description,160)#" cfsqltype="cf_sql_varchar" maxlength="160">
			</cfif>
			<cfif arguments.body neq "">
				AND Post.Body LIKE <cfqueryparam value="%#arguments.body#%" cfsqltype="cf_sql_varchar">
			</cfif>
			<cfif arguments.posted neq "">
				AND date(Post.DatePosted) = <cfqueryparam value="#arguments.datePosted#" cfsqltype="cf_sql_date">
			</cfif>
			<cfif !arguments.showRemovedPosts>
				AND Post.Remove = <cfqueryparam value="0" cfsqltype="cf_sql_bit">
			</cfif>
			<cfif len(arguments.released)>
				AND Post.Released = <cfqueryparam value="#arguments.released#" cfsqltype="cf_sql_bit">
			</cfif>
			AND Post.IsBlogPost = <cfqueryparam value="#arguments.showBlogPosts#" cfsqltype="cf_sql_bit">
			AND Post.IsPage = <cfqueryparam value="#arguments.showPages#" cfsqltype="cf_sql_bit">
			ORDER BY 
				Post.BlogSortDate DESC,
				Post.DatePosted DESC,
				Post.Title ASC
		</cfquery>	

		<!--- Reads in the last 30 days by people (not bots), from the visitor log (2026-10-24, owner): the posts grids' "Reads (30 days)"
		column, the same count as the admin home's Most read card over a longer window. One query for all the posts. --->
		<cfset var recentReads = getRecentPostReads(30)>
		<cfset var readRow = "">
		<cfloop array="#Data#" index="readRow">
			<cfset readRow["Reads30"] = structKeyExists(recentReads, readRow["PostId"] ?: "") ? recentReads[readRow["PostId"]] : 0>
		</cfloop>
						
		<!--- Return the data. --->
		<cfreturn Data><!---Debugging (change the return type when testing) --->

	</cffunction>
				
	<!--- Inspect a post for any more blocks --->
	<cffunction name="getMoreBlocksFromPost" returntype="any" output="false"
			hint="Creates a structure of any more blocks found in the post content">
		<cfargument name="postContent" type="string" required="yes">
			
		<cfparam name="local.error" default="">
		<cfparam name="local.moreBody" default="">
			
		<cfset moreStr = "<more/>">
		<cfset moreStart = findNoCase(moreStr,arguments.postContent)>
		<cfif moreStart gt 1>
			<cfset moreBody = trim(mid(arguments.postContent,(moreStart+len(moreStr)),len(postContent)))>
			<cfset body = trim(left(arguments.postContent,moreStart-1))>
		<cfelseif moreStart is 1>
			<cfset error = "Post content not found">
		<cfelse>
			<cfset body = arguments.postContent>
			<cfset moreBody = "">
		</cfif>
			
		<cfif error neq ''>
			<cfreturn error>
		<cfelse>
			<!--- Return ani implicit structure of the moreBody and newBody --->
			<cfset moreBody = {
				"body" = body,
				"moreBody" = moreBody
			}>
			<!--- Return it --->
			<cfreturn moreBody>
		</cfif>
			
	</cffunction>
	
	<cffunction name="getPost" access="public" returnType="any" output="false"
			hint="This is Raymonds original function with major changes. Returns one more more posts. Allows for a params structure to configure what entries are returned. The params are generally set in the getMode.cfm template. I plan on revising this in a future version as the params are hard to identify and want to pass in the arguments in the params struct instead. Note: this used to be invoked using getPost(params,showPendingPosts,showRemovedPosts,showJsonLd,showPromoteAtTopOfQuery), however, I added two new args and now invoke it using tags">
			<!--- Important note: the URL and param variables that are used in this function are set in three places, parseses.cfm, getMode.cfm, and in the getPost method in blog.cfc. I need to consolidate this logic in the future. --->
		
		<cfargument name="params" type="struct" required="false" default="#structNew()#">
		<cfargument name="showPages" type="boolean" required="false" default="false">
		<cfargument name="showBlogPosts" type="boolean" required="false" default="true">
		<cfargument name="showPendingPosts" type="boolean" required="false" default="false">
		<cfargument name="showRemovedPosts" type="boolean" required="false" default="false">
		<cfargument name="showJsonLd" type="boolean" required="false" default="false" hint="The Json Ld sting can be quite large and it should not be included unless it is needed.">
		<cfargument name="showPromoteAtTopOfQuery" type="boolean" required="false" default="true" hint="The RSS template needs to order the query by the date and can't have the promoted posts at the top of the query">
		<cfargument name="showPopularPosts" type="boolean" required="false" default="false" hint="Orders the posts by the average number of monthly views.">	
		<cfargument name="postIdList" type="string" required="false" default="" hint="Allows sending in a comma separated list of postId's. This is used in the related posts widget at the bottom of a post.">
			
		<cfset debug = false>
			
		<!--- The showPages variable is either read in from the URL, or if the URL variable is not available, it can be sent in. If the URL.mode is 'page', the showPages argument will be reset --->
		<cfif structKeyExists(URL, "mode") and URL.mode eq 'page'>
			<cfset arguments.showPages = true>
		</cfif>
			
		<!--- Get 12 posts for the popular posts query --->
		<cfif arguments.showPopularPosts>
			<cfset arguments.params.maxEntries = 12>
			<!--- The most read by people in the last 30 days (2026-10-24, owner), topped up from the old lifetime ranking on a quiet blog.
			Put back into that order after the query (popularOrder below). --->
			<cfif not len(arguments.postIdList)>
				<cfset arguments.postIdList = getPopularPostIdList(12)>
			</cfif>
		</cfif>
		
		<!--- Preset vars. --->
		<cfset var getComments = "">
		<cfset var getCategories = "">
		<cfset var validOrderBy = "Post.DatePosted, Post.Title, Post.NumViews">
		<cfset var validOrderByDir = "ASC, DESC">
		<cfset var loadScrollMagic = false>
		<cfset var Data = []>
		<!--- These variables were not local to the function, so they lived in the component's variables scope, which is shared by every request. Two visitors at the same time overwrote each other's loop counter and post array (for example the error 'The element at position 7 of the array cannot be found'). --->
		<cfset var i = 0>
		<cfset var PostStruct = "">
		<cfset var postRow = "">
		<cfset var PostArray = "">
		<cfset var mapIds = "">
		<cfset var mapCount = 0>
		<cfset var offset = 0>
		<cfset var numRows = 0>
		<cfset var enclosureMapCount = 0>
		<cfset var categoryIdFromAlias = "">
		<cfset var lastXDaysDate = "">
		<cfset var title = "">
		<cfset var debug = false>
		<!--- And set the initial EnclosureMapCount --->
		<cfset enclosureMapCount = 0>

		<!--- **********************************************************************************************
			Set vars
		*************************************************************************************************--->	

		<!--- By default, order the results by the date posted --->
		<cfif not structKeyExists(arguments.params,"orderBy") or not listFindNoCase(validOrderBy,arguments.params.orderBy)>
			<cfset arguments.params.orderBy = "Post.DatePosted">
		</cfif>
		<!--- By default, order the results direction desc --->
		<cfif not structKeyExists(arguments.params,"orderByDir") or not listFindNoCase(validOrderByDir,arguments.params.orderByDir)>
			<cfset arguments.params.orderByDir = "DESC">

		</cfif>
		<!--- If lastXDays is passed, verify X is int between 1 and 365 --->
		<cfif structKeyExists(arguments.params,"lastXDays")>
			<cfif not val(arguments.params.lastXDays) or val(arguments.params.lastXDays) lt 1 or val(arguments.params.lastXDays) gt 365>
				<cfset structDelete(arguments.params,"lastXDays")>
			<cfelse>
				<cfset arguments.params.lastXDays = val(arguments.params.lastXDays)>
			</cfif>
			<cfset lastXDaysDate = dateAdd("d", -1 * arguments.params.lastXDays, blogNow())>
		</cfif>
		<!--- If byDay is passed, verify X is int between 1 and 31 --->
		<cfif structKeyExists(arguments.params,"byDay")>
			<cfif not val(arguments.params.byDay) or val(arguments.params.byDay) lt 1 or val(arguments.params.byDay) gt 31>
				<cfset structDelete(arguments.params,"byDay")>
			<cfelse>
				<cfset arguments.params.byDay = val(arguments.params.byDay)>
			</cfif>
		</cfif>
		<!--- If byMonth is passed, verify X is int between 1 and 12 --->
		<cfif structKeyExists(arguments.params,"byMonth")>
			<cfif not val(arguments.params.byMonth) or val(arguments.params.byMonth) lt 1 or val(arguments.params.byMonth) gt 12>
				<cfset structDelete(arguments.params,"byMonth")>
			<cfelse>
				<cfset arguments.params.byMonth = val(arguments.params.byMonth)>
			</cfif>
		</cfif>
		<!--- If byYear is passed, verify X is int  --->
		<cfif structKeyExists(arguments.params,"byYear")>
			<cfif not val(arguments.params.byYear)>
				<cfset structDelete(arguments.params,"byYear")>
			<cfelse>
				<cfset arguments.params.byYear = val(arguments.params.byYear)>
			</cfif>
		</cfif>
		<!--- If byTitle is passed, verify we have a length  --->
		<cfif structKeyExists(arguments.params,"byTitle")>
			<cfif not len(trim(arguments.params.byTitle))>
				<cfset structDelete(arguments.params,"byTitle")>
			<cfelse>
				<cfset arguments.params.byTitle = trim(arguments.params.byTitle)>
			</cfif>
		</cfif>
					
		<!--- The catId URL might be a category alias. When this is the case, convert it to the actual categoryId --->
		<cfif structKeyExists(arguments.params,"byCat") and not isNumeric(arguments.params.byCat) and arguments.params.byCat neq 'all'>
			<!--- Convert the category alias into an actual ID. --->
			<cfset categoryIdFromAlias = getCategoryIdByCategoryAlias(arguments.params.byCat)>
			<cfif len(categoryIdFromAlias)>
				<cfset arguments.params.byCat = categoryIdFromAlias>
			<cfelse>
				<cfset arguments.params.byCat = 0>
			</cfif>
		</cfif>

		<!--- handle searching --->
		<cfif structKeyExists(arguments.params,"searchTerms") and not len(trim(arguments.params.searchTerms))>
			<cfset structDelete(arguments.params,"searchTerms")>
		</cfif>
			
		<!--- Limit number returned. Thanks to Rob Brooks-Bilson --->
		<cfif not structKeyExists(arguments.params,"maxEntries") or (structKeyExists(arguments.params,"maxEntries") and not val(arguments.params.maxEntries))>
			<cfset arguments.params.maxEntries = 12>
		</cfif>

		<cfif not structKeyExists(arguments.params,"startRow") or (structKeyExists(arguments.params,"startRow") and not val(arguments.params.startRow))>
			<cfset arguments.params.startRow = 1>
		</cfif>
			
		<!--- byAlias retrieves on record. Set the number of records to return. This is required for pagination. --->
		<cfif structKeyExists(arguments.params,"byAlias")>
			<!--- When looking at an individual post, there is one row. --->
			<cfset numRows = 1>
			<!--- There is no offset when looking at an individual post. --->
			<cfset offset = 0>
		<cfelse>
			<cfset numRows = arguments.params.maxEntries>
			<!--- The offset only occurs when the start row is greater than 1 when the user has already paginated to the 2nd or greater page. --->
			<cfif arguments.params.startRow gt 1>
				<cfset offset = arguments.params.startRow>
			<cfelse>
				<!--- Set the offset to zero or you'll miss the first record in the dataset. --->
				<cfset offset = 0>
			</cfif>
		</cfif>
		<!--- Debugging: --->
		<cfif debug>
			<cfdump var="#arguments.params#">
			numRows: #numRows# offset: #offset#
		</cfif>
			
		<!--- **********************************************************************************************
			Get the posts that match the variables that were sent in.
		*************************************************************************************************--->

		<!--- Note: the original BlogCfc logic used date add functions on the sql column to get the proper date with the server offset values. I am performing operations on the where clause value. --->
		<!--- Two steps for a page of a listing (2026-10-27): gregoryalexander.com's home page waited ~25 seconds in this query on most loads.
		It sorted every post WITH its full text and JSON-LD before taking the first page, and a sort of rows that wide needs a large
		memory grant from SQL Server - which, on a busy server, waits for memory (RESOURCE_SEMAPHORE) and gives up after about 25
		seconds. Now the sort only reads the ids (step 1, paged), and the full rows are read for those few posts only (step 2). A single
		post, a list of ids, and a search keep the one query. --->
		<cfset var twoStep = not len(arguments.postIdList) and not structKeyExists(arguments.params, "searchTerms") and not structKeyExists(arguments.params, "byAlias") and not structKeyExists(arguments.params, "byEntry") and not arguments.showPopularPosts>
		<cfset var pageIds = []>
		<cfset var listOptions = { maxresults = numRows, offset = offset }>
		<cfif twoStep>
			<cfquery name="pageIds" dbtype="hql" ormoptions="#listOptions#">
				SELECT Post.PostId
				<cfinclude template="getPostFromWhere.cfm">
				<cfinclude template="getPostOrderBy.cfm">
			</cfquery>
			<cfset listOptions = {}>
		</cfif>
		<cfif twoStep and not arrayLen(pageIds)>
			<cfset Data = []>
		<cfelse>
		<cfquery name="Data" dbtype="hql" ormoptions="#listOptions#">
			SELECT new Map (
				Post.PostId as PostId,
				Post.IsPage as IsPage,
				Post.IsBlogPost as IsBlogPost,
				Post.Promote as Promoted,
				Post.DisplayOnRss as DisplayOnRss,
				User.UserId as UserId,
				User.FullName as FullName,
				User.DisplayName as DisplayName,
				User.ProfilePicture as ProfilePicture,
				User.Email as Email,
				Post.ThemeRef as ThemeRef,
				Post.PostUuid as PostUuid,
				Post.PostAlias as PostAlias,
				Post.Title as Title,
				Post.Description as Description,
				Post.PostHeader as PostHeader,
				Post.CSS as CSS,
				Post.JavaScript as JavaScript,
				Post.Body as Body,
				Post.MoreBody as MoreBody,
			<cfif showJsonLd>
				Post.JsonLd as JsonLd,
			</cfif>
				Post.Remove as Remove,
				Post.RedirectUrl as RedirectUrl,
				Post.RedirectType as RedirectType,
				COALESCE(Post.HeroGradient, '') as HeroGradient,
				COALESCE(Post.HeroOverlayText, '') as HeroOverlayText,
				COALESCE(Post.HeroOverlayTextColor, '') as HeroOverlayTextColor,
				COALESCE(Post.HeroOverlayFont, '') as HeroOverlayFont,
				COALESCE(Post.HeroOverlayFontSize, '') as HeroOverlayFontSize,
				COALESCE(Post.HeroOverlaySubText, '') as HeroOverlaySubText,
				COALESCE(Post.HeroOverlayFontSizePhone, '') as HeroOverlayFontSizePhone,
				COALESCE(Post.HeroOverlayShadow, '') as HeroOverlayShadow,
				COALESCE(Post.HeroOverlayShadowColor, '') as HeroOverlayShadowColor,
				COALESCE(Post.HeroOverlayGlowColor, '') as HeroOverlayGlowColor,
				COALESCE(Post.HeroOverlayGlowOpacity, '') as HeroOverlayGlowOpacity,
				COALESCE(Post.HeroOverlayGlowSoftness, '') as HeroOverlayGlowSoftness,
				COALESCE(Post.HeroStyle, '') as HeroStyle,
				COALESCE(Post.HeroTextMotion, '') as HeroTextMotion,
				COALESCE(Post.HeroAnimationEffect, '') as HeroAnimationEffect,
				COALESCE(Post.HeroAnimationOptions, '') as HeroAnimationOptions,
				COALESCE(Post.HeroCoverImageUrl, '') as HeroCoverImageUrl,
				Enclosure.MediaId as MediaId,
				Enclosure.MediaTitle as MediaTitle,
				Enclosure.MediaPath as MediaPath,
				Enclosure.MediaUrl as MediaUrl,
				Enclosure.MediaThumbnailUrl as MediaThumbnailUrl,
				Enclosure.MediaHeight as MediaHeight,
				Enclosure.MediaSize as MediaSize,
				Enclosure.MediaVideoCoverUrl as MediaVideoCoverUrl,
				Enclosure.MediaVideoVttFileUrl as MediaVideoVttFileUrl,
				Enclosure.ProviderVideoId as ProviderVideoId,
				EnclosureMap.MapId as EnclosureMapId,
				EnclosureCarousel.CarouselId as EnclosureCarouselId,
				MediaType.MediaType as MediaType,
				MimeType.MimeTypeId as MimeTypeId,
				MimeType.MimeType as MimeType,
				Post.AllowComment as AllowComment,
				Post.Promote as Promote,
				Post.NumViews as NumViews,
				Post.NumViews/(CASE WHEN (month(current_date())-month(DatePosted)+12*(year(current_date())-year(DatePosted))+1) < 1 THEN 1 ELSE (month(current_date())-month(DatePosted)+12*(year(current_date())-year(DatePosted))+1) END) as ViewsPerDay, 
				Post.Mailed as Mailed,
				Post.Released as Released,
				COALESCE(Post.ReadAccess, '') as ReadAccess,
				Post.BlogSortDate as BlogSortDate,
				Post.DatePosted as DatePosted, 
				Post.Date as Date
			)
			<cfinclude template="getPostFromWhere.cfm">
			<cfif twoStep>
				AND Post.PostId IN (<cfqueryparam value="#arrayToList(pageIds)#" cfsqltype="cf_sql_integer" list="yes">)
			</cfif>
			<cfinclude template="getPostOrderBy.cfm">
		</cfquery>
		</cfif>	
		<!---<cfdump var="#Data#">--->
				
		<!--- **********************************************************************************************
			Create the PostStruct structure
		*************************************************************************************************--->
		
		<!--- The popular posts in the order getPopularPostIdList gave (2026-10-24). --->
		<cfif arguments.showPopularPosts and len(arguments.postIdList) and arrayLen(Data) gt 1>
			<!--- A plain loop rather than a sort closure that reads popularOrder (closures over local variables have differed between engines). --->
			<cfset var popularOrder = listToArray(arguments.postIdList)>
			<cfset var popularSorted = []>
			<cfset var popularId = "">
			<cfset var popularRow = "">
			<cfloop array="#popularOrder#" index="popularId">
				<cfloop array="#Data#" index="popularRow"><cfif popularRow["PostId"] eq popularId><cfset arrayAppend(popularSorted, popularRow)></cfif></cfloop>
			</cfloop>
			<cfif arrayLen(popularSorted) eq arrayLen(Data)><cfset Data = popularSorted></cfif>
		</cfif>

		<!--- Create the array that we will place the structure into. --->
		<cfset PostArray = arrayNew(1)>
		
		<!--- Create our final structure --->
		<cfif arrayLen(Data)>
			
			<!--- Preset the map count. We will increment this every time a map is found and store it in the final structure. --->
			<cfset mapCount="0">
			<cfset mapIds="">
			
			<!--- Loop through the data to get the proper map count --->
			<cfloop from="1" to="#arrayLen(Data)#" index="i">
				<!--- Create a new struct --->
				<cfset PostStruct = structNew()>
				
				<!--- Set the values in the structure. --->
				<cfset postRow = Data[i]>
					
				<!--- Does the map exist? --->
				<cfif structKeyExists(postRow, "EnclosureMapId")>
					<!--- Store the enclosure mapId's --->
					<cfif mapIds eq ''>
						<cfset mapIds = Data[i]["EnclosureMapId"]>
					<cfelse>
						<cfset mapIds = mapIds & ',' & Data[i]["EnclosureMapId"]>
					</cfif>
					<!--- Increment the map count property --->
					<cfset mapCount = mapCount + 1> 
				</cfif>
						
				<!--- Determine if there is a scroll magic scene. We are doing this in order to load scroll magic only when it is needed. We only know if there may be a scene if the post header contains a cfinclude, or when there is a script with the string 'new ScrollMagic'. --->
				<cfif Data[i]["PostHeader"] contains '<cfincludeTemplate>' or Data[i]["PostHeader"] contains 'new ScrollMagic'>
					<cfset loadScrollMagic = true>
				</cfif>
			</cfloop>
			
			<!--- And loop through the data again to set the vars. --->
			<cfloop from="1" to="#arrayLen(Data)#" index="i">
				
				<!--- Create a new struct --->
				<cfset PostStruct = structNew()>
				
				<cftry>
					<!--- Set the values in the structure. --->
					<cfset postRow = Data[i]>
					<cfset PostStruct["IsPage"] = Data[i]["IsPage"]>
					<cfset PostStruct["UserId"] = Data[i]["UserId"]>
					<cfset PostStruct["FullName"] = Data[i]["FullName"]>
					<!--- Display name may not be present. its optional. --->
					<cfif structKeyExists(postRow, "ThemeRef")>
						<cfset PostStruct["DisplayName"] = Data[i]["DisplayName"]>
					<cfelse>
						<cfset PostStruct["DisplayName"] = "">
					</cfif>
					<!--- The author's picture, for the small circle by the byline (2026-11-04). Not every author has one, and a null leaves the key out. --->
					<cfset PostStruct["ProfilePicture"] = structKeyExists(postRow, "ProfilePicture") ? postRow["ProfilePicture"] : "">
					<cfset PostStruct["Email"] = Data[i]["Email"]>
					<cfset PostStruct["PostId"] = Data[i]["PostId"]>
					<!--- The theme id may not be present. its optional. --->
					<cfif structKeyExists(postRow, "ThemeRef")>
						<cfset PostStruct["ThemeRef"] = Data[i]["ThemeRef"]>
					<cfelse>
						<cfset PostStruct["ThemeRef"] = "">
					</cfif>
					<cfset PostStruct["Promoted"] = Data[i]["Promoted"]>
					<cfset PostStruct["DisplayOnRss"] = Data[i]["DisplayOnRss"]>
					<cfset PostStruct["PostUuid"] = Data[i]["PostUuid"]>
					<cfset PostStruct["PostAlias"] = Data[i]["PostAlias"]>
					<!--- The title can't have an apostrophe --->
					<cfset title = replace(Data[i]["Title"], "'", "", "all")>
					<cfset PostStruct["Title"] = title>
					<cfset PostStruct["Description"] = Data[i]["Description"]>
					<cfif showJsonLd>
						<!--- Json Ld may not exist --->
						<cfif structKeyExists(postRow, "JsonLd")>
							<cfset PostStruct["JsonLd"] = Data[i]["JsonLd"]>
						<cfelse>
							<cfset PostStruct["JsonLd"] = "">
						</cfif>
					</cfif>
					<cfset PostStruct["Remove"] = Data[i]["Remove"]>
					<!--- The PostRedirect and redirectType may be null --->
					<cfif structKeyExists(postRow, "RedirectUrl")>
						<cfset PostStruct["RedirectUrl"] = Data[i]["RedirectUrl"]>
					<cfelse>
						<cfset PostStruct["RedirectUrl"] = "">
					</cfif>
					<cfif structKeyExists(postRow, "RedirectType")>
						<cfset PostStruct["RedirectType"] = Data[i]["RedirectType"]>
					<cfelse>
						<cfset PostStruct["RedirectType"] = "">
					</cfif>
					<!--- HeroGradient/HeroOverlayText/HeroOverlayTextColor - newly added Post columns, so any
					pre-existing row still has a true SQL NULL until saved once. Same structKeyExists() guard as
					every other nullable field in this loop - Lucee's own HQL "SELECT new Map(...)" omits the key
					entirely for a null scalar (see the PageCollection.HeroGradient precedent from earlier today). --->
					<cfif structKeyExists(postRow, "HeroGradient")>
						<cfset PostStruct["HeroGradient"] = Data[i]["HeroGradient"]>
					<cfelse>
						<cfset PostStruct["HeroGradient"] = "">
					</cfif>
					<cfif structKeyExists(postRow, "HeroOverlayText")>
						<cfset PostStruct["HeroOverlayText"] = Data[i]["HeroOverlayText"]>
					<cfelse>
						<cfset PostStruct["HeroOverlayText"] = "">
					</cfif>
					<cfif structKeyExists(postRow, "HeroOverlayTextColor")>
						<cfset PostStruct["HeroOverlayTextColor"] = Data[i]["HeroOverlayTextColor"]>
					<cfelse>
						<cfset PostStruct["HeroOverlayTextColor"] = "">
					</cfif>
					<cfif structKeyExists(postRow, "HeroOverlayFont")>
						<cfset PostStruct["HeroOverlayFont"] = Data[i]["HeroOverlayFont"]>
					<cfelse>
						<cfset PostStruct["HeroOverlayFont"] = "">
					</cfif>
					<cfif structKeyExists(postRow, "HeroOverlayFontSize")>
						<cfset PostStruct["HeroOverlayFontSize"] = Data[i]["HeroOverlayFontSize"]>
					<cfelse>
						<cfset PostStruct["HeroOverlayFontSize"] = "">
					</cfif>
					<!--- 5.0: the hero text's second line, phone size and shadow (same guard as above). --->
					<cfloop list="HeroOverlaySubText,HeroOverlayFontSizePhone,HeroOverlayShadow,HeroOverlayShadowColor,HeroOverlayGlowColor,HeroOverlayGlowOpacity,HeroOverlayGlowSoftness,HeroStyle,HeroTextMotion" index="heroField">
						<cfset PostStruct[heroField] = structKeyExists(postRow, heroField) ? Data[i][heroField] : "">
					</cfloop>
					<!--- HeroAnimationEffect/HeroAnimationOptions - same newly-added-column guard as HeroGradient
					above, same reasoning. 2026-10-03: renamed from HeroVantaEffect/HeroVantaOptions while still
					dev-only/unmigrated. --->
					<cfif structKeyExists(postRow, "HeroAnimationEffect")>
						<cfset PostStruct["HeroAnimationEffect"] = Data[i]["HeroAnimationEffect"]>
					<cfelse>
						<cfset PostStruct["HeroAnimationEffect"] = "">
					</cfif>
					<cfif structKeyExists(postRow, "HeroAnimationOptions")>
						<cfset PostStruct["HeroAnimationOptions"] = Data[i]["HeroAnimationOptions"]>
					<cfelse>
						<cfset PostStruct["HeroAnimationOptions"] = "">
					</cfif>
					<!--- HeroCoverImageUrl - same newly-added-column guard as HeroGradient/HeroAnimationEffect above. --->
					<cfif structKeyExists(postRow, "HeroCoverImageUrl")>
						<cfset PostStruct["HeroCoverImageUrl"] = Data[i]["HeroCoverImageUrl"]>
					<cfelse>
						<cfset PostStruct["HeroCoverImageUrl"] = "">
					</cfif>
					<!--- The post header may be null as well --->
					<cfif structKeyExists(postRow, "PostHeader")>
						<cfset PostStruct["PostHeader"] = Data[i]["PostHeader"]>
					<cfelse>
						<cfset PostStruct["PostHeader"] = "">
					</cfif>
					<!--- Perform the same steps for CSS and Javascript --->
					<cfif structKeyExists(postRow, "CSS")>
						<cfset PostStruct["CSS"] = Data[i]["CSS"]>
					<cfelse>
						<cfset PostStruct["CSS"] = "">
					</cfif>
					<cfif structKeyExists(postRow, "JavaScript")>
						<cfset PostStruct["JavaScript"] = Data[i]["JavaScript"]>
					<cfelse>
						<cfset PostStruct["JavaScript"] = "">
					</cfif>
					<cfset PostStruct["Body"] = Data[i]["Body"]>
					<cfif structKeyExists(postRow, "MoreBody")>
						<cfset PostStruct["MoreBody"] = Data[i]["MoreBody"]>
					<cfelse>
						<cfset PostStruct["MoreBody"] = "">
					</cfif>
					<!--- There may not be any media. We need to see if the values are defined before setting them. --->
					<cfif structKeyExists(postRow, "MediaId")>
						<cfset PostStruct["MediaId"] = Data[i]["MediaId"]>
					<cfelse>
						<cfset PostStruct["MediaId"] = "">
					</cfif>
					<!--- Get the media type. The mime type may not always be available when there are external links. --->
					<cfif structKeyExists(postRow, "MediaType")>
						<cfset PostStruct["MediaType"] = Data[i]["MediaType"]>
					<cfelse>
						<cfset PostStruct["MediaType"] = "">
					</cfif>
					<cfif structKeyExists(postRow, "MimeType")>
						<cfset PostStruct["MimeType"] = Data[i]["MimeType"]>
					<cfelse>
						<cfset PostStruct["MimeType"] = "">
					</cfif>
					<cfif structKeyExists(postRow, "MediaTitle")>
						<cfset PostStruct["MediaTitle"] = Data[i]["MediaTitle"]>
					<cfelse>
						<cfset PostStruct["MediaTitle"] = "">
					</cfif>
					<cfif structKeyExists(postRow, "MediaWidth")>
						<cfset PostStruct["MediaWidth"] = Data[i]["MediaWidth"]>
					<cfelse>
						<cfset PostStruct["MediaWidth"] = "">
					</cfif>
					<cfif structKeyExists(postRow, "MediaHeight")>
						<cfset PostStruct["MediaHeight"] = Data[i]["MediaHeight"]>
					<cfelse>
						<cfset PostStruct["MediaHeight"] = "">
					</cfif>
					<cfif structKeyExists(postRow, "MediaSize")>
						<cfset PostStruct["MediaSize"] = Data[i]["MediaSize"]>
					<cfelse>
						<cfset PostStruct["MediaSize"] = "">
					</cfif>
					<cfif structKeyExists(postRow, "MediaPath")>
						<cfset PostStruct["MediaPath"] = Data[i]["MediaPath"]>
					<cfelse>
						<cfset PostStruct["MediaPath"] = "">
					</cfif>
					<cfif structKeyExists(postRow, "MediaUrl")>
						<cfset PostStruct["MediaUrl"] = Data[i]["MediaUrl"]>
					<cfelse>
						<cfset PostStruct["MediaUrl"] = "">
					</cfif>
					<cfif structKeyExists(postRow, "MediaThumbnailUrl")>
						<cfset PostStruct["MediaThumbnailUrl"] = Data[i]["MediaThumbnailUrl"]>
					<cfelse>
						<cfset PostStruct["MediaThumbnailUrl"] = "">
					</cfif>	
					<cfif structKeyExists(postRow, "MediaVideoCoverUrl")>
						<cfset PostStruct["MediaVideoCoverUrl"] = Data[i]["MediaVideoCoverUrl"]>
					<cfelse>
						<cfset PostStruct["MediaVideoCoverUrl"] = "">
					</cfif>
					<cfif structKeyExists(postRow, "MediaVideoVttFileUrl")>
						<cfset PostStruct["MediaVideoVttFileUrl"] = Data[i]["MediaVideoVttFileUrl"]>
					<cfelse>
						<cfset PostStruct["MediaVideoVttFileUrl"] = "">
					</cfif>
					<cfif structKeyExists(postRow, "ProviderVideoId")>
						<cfset PostStruct["ProviderVideoId"] = Data[i]["ProviderVideoId"]>
					<cfelse>
						<cfset PostStruct["ProviderVideoId"] = "">
					</cfif>
					<cfif structKeyExists(postRow, "EnclosureMapId")>
						<cfset PostStruct["EnclosureMapId"] = Data[i]["EnclosureMapId"]>
					<cfelse>
						<cfset PostStruct["EnclosureMapId"] = "">
					</cfif>
					<cfif structKeyExists(postRow, "EnclosureCarouselId")>
						<cfset PostStruct["EnclosureCarouselId"] = Data[i]["EnclosureCarouselId"]>
					<cfelse>
						<cfset PostStruct["EnclosureCarouselId"] = "">
					</cfif>
					<!--- These values should always be present. --->
					<cfset PostStruct["AllowComment"] = Data[i]["AllowComment"]>
					<cfset PostStruct["NumViews"] = Data[i]["NumViews"]>
					<cfset PostStruct["ViewsPerDay"] = Data[i]["ViewsPerDay"]>
					<cfset PostStruct["Mailed"] = Data[i]["Mailed"]>
					<cfset PostStruct["Released"] = Data[i]["Released"]>
					<!--- Who can read it (2026-11-19, members-only step 1): empty = everyone. --->
					<cfset PostStruct["ReadAccess"] = Data[i]["ReadAccess"]>
					<!--- Note: we are now getting the proper time when we are inserting the records instead of manipulating the data after it is in the database. --->
					<cfset PostStruct["BlogSortDate"] = Data[i]["BlogSortDate"]>
					<cfset PostStruct["DatePosted"] = Data[i]["DatePosted"]>
					<cfset PostStruct["Date"] = Data[i]["Date"]>

					<!--- Reset these values at the very end. --->
					<cfset PostStruct["LoadScrollMagic"] = loadScrollMagic>
					<cfset PostStruct["EnclosureMapCount"] = mapCount>
					<cfset PostStruct["EnclosureMapIdList"] = mapIds>

					<!--- Append the final structure inside of an array. --->
					<cfset arrayAppend(PostArray, PostStruct)>
				<cfcatch type="any">
					<!--- Do nothing --->
				</cfcatch>
				</cftry>
			</cfloop>
			
		</cfif>
					
		<!--- Return the structure. --->
		<cfreturn PostArray><!---Debugging (change the return type when testing) --->
		
	</cffunction>
					
	<cffunction name="getPostCount" access="public" returnType="numeric" output="false"
			hint="Gets the post count or the mapCount of the getPost function wich is used all over this blog to determine pagination and how to render the maps. Other than the ORDER BY statement, this must be identical to the top portion of the getPost function.">
		
		<cfargument name="params" type="struct" required="false" default="#structNew()#">
		<cfargument name="showRemovedPosts" type="boolean" required="false" default="false">
		<cfargument name="released" type="boolean" required="false" default="true">
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var lastXDaysDate = "">
		<cfset var numRows = "">
		<cfset var offset = "">
			
		<cfset var Data = []>

		<!--- **********************************************************************************************
			Set vars
		*************************************************************************************************--->	

		<!--- By default, order the results by posted col --->
		<cfif not structKeyExists(arguments.params,"orderBy")>
			<cfset arguments.params.orderBy = "Post.DatePosted">
		</cfif>
		<!--- By default, order the results direction desc --->
		<cfif not structKeyExists(arguments.params,"orderByDir")>
			<cfset arguments.params.orderByDir = "DESC">
		</cfif>
		<!--- If lastXDays is passed, verify X is int between 1 and 365 --->
		<cfif structKeyExists(arguments.params,"lastXDays")>
			<cfif not val(arguments.params.lastXDays) or val(arguments.params.lastXDays) lt 1 or val(arguments.params.lastXDays) gt 365>
				<cfset structDelete(arguments.params,"lastXDays")>
			<cfelse>
				<cfset arguments.params.lastXDays = val(arguments.params.lastXDays)>
			</cfif>
			<cfset lastXDaysDate = dateAdd("d", -1 * arguments.params.lastXDays, blogNow())>
		</cfif>
		<!--- If byDay is passed, verify X is int between 1 and 31 --->
		<cfif structKeyExists(arguments.params,"byDay")>
			<cfif not val(arguments.params.byDay) or val(arguments.params.byDay) lt 1 or val(arguments.params.byDay) gt 31>
				<cfset structDelete(arguments.params,"byDay")>
			<cfelse>
				<cfset arguments.params.byDay = val(arguments.params.byDay)>
			</cfif>
		</cfif>
		<!--- If byMonth is passed, verify X is int between 1 and 12 --->
		<cfif structKeyExists(arguments.params,"byMonth")>
			<cfif not val(arguments.params.byMonth) or val(arguments.params.byMonth) lt 1 or val(arguments.params.byMonth) gt 12>
				<cfset structDelete(arguments.params,"byMonth")>
			<cfelse>
				<cfset arguments.params.byMonth = val(arguments.params.byMonth)>
			</cfif>
		</cfif>
		<!--- If byYear is passed, verify X is int  --->
		<cfif structKeyExists(arguments.params,"byYear")>
			<cfif not val(arguments.params.byYear)>
				<cfset structDelete(arguments.params,"byYear")>
			<cfelse>
				<cfset arguments.params.byYear = val(arguments.params.byYear)>
			</cfif>
		</cfif>
		<!--- If byTitle is passed, verify we have a length  --->
		<cfif structKeyExists(arguments.params,"byTitle")>
			<cfif not len(trim(arguments.params.byTitle))>
				<cfset structDelete(arguments.params,"byTitle")>
			<cfelse>
				<cfset arguments.params.byTitle = trim(arguments.params.byTitle)>
			</cfif>
		</cfif>

		<!--- handle searching --->
		<cfif structKeyExists(arguments.params,"searchTerms") and not len(trim(arguments.params.searchTerms))>
			<cfset structDelete(arguments.params,"searchTerms")>
		</cfif>
			
		<!--- Limit number returned. Thanks to Rob Brooks-Bilson --->
		<cfif not structKeyExists(arguments.params,"maxEntries") or (structKeyExists(arguments.params,"maxEntries") and not val(arguments.params.maxEntries))>
			<cfset arguments.params.maxEntries = 9>
		</cfif>

		<cfif not structKeyExists(arguments.params,"startRow") or (structKeyExists(arguments.params,"startRow") and not val(arguments.params.startRow))>
			<cfset arguments.params.startRow = 1>
		</cfif>
			
		<!--- Set the number of records to return. This is required for pagination. --->
		<cfif structKeyExists(arguments.params,"byAlias")>
			<!--- When looking at an individual post, there is one row. --->
			<cfset numRows = 1>
			<!--- There is no offset when looking at an individual post. --->
			<cfset offset = 0>
		<cfelse>
			<cfset numRows = arguments.params.maxEntries + arguments.params.startRow-1>
			<!--- The offset only occurs when the start row is greater than 1 when the user has already paginated to the 2nd or greater page. --->
			<cfif arguments.params.startRow gt 1>
				<cfset offset = arguments.params.startRow>
			<cfelse>
				<!--- Set the offset to zero or you'll miss the first record in the dataset. --->
				<cfset offset = 0>
			</cfif>
		</cfif>
		<!--- Debugging: <cfdump var="#arguments.params#">--->
			
		<!--- **********************************************************************************************
			Get the posts that match the variables that were sent in.
		*************************************************************************************************--->

		<!--- Note: the original BlogCfc logic used date add functions on the sql column to get the proper date with the server offset values. I am performing operations on the where clause value. --->
		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				count(PostId) as PostCount
			)
			FROM Post as Post 
			<!--- UserRef is the actual database foreign key pointing to the Users table. --->
			LEFT JOIN Post.UserRef as User
			WHERE 0=0
			<cfif not arguments.showRemovedPosts>
				AND Post.Remove = <cfqueryparam value="0" cfsqltype="cf_sql_bit">
			</cfif>
			<cfif structKeyExists(arguments.params,"lastXDays")>
				AND date(Post.DatePosted) > <cfqueryparam value="#createDate(params.byYear, params.byMonth, params.byDay)#" cfsqltype="cf_sql_date">
			</cfif>
			<!--- Todo: serverOffset --->
			<cfif structKeyExists(arguments.params,"byDay") and not structKeyExists(arguments.params,"byAlias")>
			 	<!--- I am going to search between 24 hours on the given date. --->
				AND Post.DatePosted > <cfqueryparam value="#CreateDateTime(params.byYear, params.byMonth, params.byDay, '00', '00')#" cfsqltype="timestamp">
				AND Post.DatePosted < <cfqueryparam value="#CreateDateTime(params.byYear, params.byMonth, params.byDay, '23', '59')#" cfsqltype="timestamp">
			</cfif>
			<cfif structKeyExists(arguments.params,"byTitle")>
				AND Post.Title = <cfqueryparam value="#arguments.params.byTitle#" cfsqltype="cf_sql_varchar" maxlength="100">
			</cfif>
			<cfif structKeyExists(arguments.params,"byCat")>
				AND Post.PostId IN (
					SELECT PostRef
					FROM PostCategoryLookup
					WHERE CategoryRef IN (#arguments.params.byCat#)
				)
			</cfif>
			<cfif structKeyExists(arguments.params,"byTag")>
				AND Post.PostId IN (
					SELECT PostRef
					FROM PostTagLookup
					WHERE TagRef IN (#arguments.params.byTag#)
				)
			</cfif>
			<cfif structKeyExists(arguments.params,"byPosted")>
				AND User.UserName =  <cfqueryparam value="#arguments.params.byPosted#" cfsqltype="cf_sql_varchar" maxlength="50" list=true>
			</cfif>
			<cfif structKeyExists(arguments.params,"searchTerms")>
				<cfif not structKeyExists(arguments.params, "don'tlogsearch")>
					<cfset logSearch(arguments.params.searchTerms)>
				</cfif>
				<!--- A members-only post (2026-11-19) is found by the words of its text only by someone who can read it; anyone else finds it by its title. --->
				<cfset local.searchAccess = structKeyExists(application, "members") ? application.members.searchAccess() : { all: false, members: false, groupIds: "" }>
				AND (
						Post.Title LIKE <cfqueryparam value="%#arguments.params.searchTerms#%" cfsqltype="cf_sql_varchar">
						OR (
							<cfif not local.searchAccess.all>(Post.ReadAccess IS NULL OR Post.ReadAccess = ''<cfif local.searchAccess.members> OR Post.ReadAccess = 'members'<cfloop list="#local.searchAccess.groupIds#" index="local.searchGroupId"> OR Post.ReadAccess LIKE '%,#int(local.searchGroupId)#,%'</cfloop></cfif>) AND </cfif>
							(Post.Body LIKE <cfqueryparam value="%#arguments.params.searchTerms#%" cfsqltype="cf_sql_varchar">
							OR Post.MoreBody LIKE <cfqueryparam value="%#arguments.params.searchTerms#%" cfsqltype="cf_sql_varchar">)
						)
					)
			</cfif>
			<cfif structKeyExists(arguments.params,"byEntry")>
				AND Post.PostId = <cfqueryparam value="#arguments.params.byEntry#" cfsqltype="cf_sql_varchar" maxlength="35">
			</cfif>
			<cfif structKeyExists(arguments.params,"byAlias")>
				AND Post.PostAlias = <cfqueryparam value="#left(arguments.params.byAlias,100)#" cfsqltype="cf_sql_varchar" maxlength="100">
			</cfif>
			<!--- Date operations --->
			<cfif structKeyExists(arguments.params,"byDay")>
				AND day(Post.DatePosted) = <cfqueryparam value="#arguments.params.byDay#" cfsqltype="integer">
			</cfif>
			<cfif structKeyExists(arguments.params,"byMonth")>
				AND month(Post.DatePosted) = <cfqueryparam value="#arguments.params.byMonth#" cfsqltype="integer">
			</cfif>
			<cfif structKeyExists(arguments.params,"byYear")>
				AND year(Post.DatePosted) = <cfqueryparam value="#arguments.params.byYear#" cfsqltype="integer">
			</cfif>
			<!--- Allow admin's to see non-released posts and future posts. --->
			<cfif not application.Udf.isLoggedIn() or (structKeyExists(arguments.params, "releasedOnly") and arguments.params.releasedonly)>
				<cfif not application.Udf.isLoggedIn()>
					AND Post.Released = <cfqueryparam cfsqltype="cf_sql_bit" value="1">
				</cfif>
			</cfif>
			<cfif structKeyExists(arguments.params, "released")>
				AND	Post.Released = <cfqueryparam cfsqltype="cf_sql_bit" value="#arguments.params.released#">
			</cfif>
			<!--- When the admin is logged in, the params released will be set to false so the admin can see unreleased posts. However, this will screw up the pagination a bit as there are more posts. --->
			<cfif arguments.released>
				AND	Post.Released = <cfqueryparam cfsqltype="cf_sql_bit" value="1">
			</cfif>
				AND Post.Remove = <cfqueryparam value="0" cfsqltype="cf_sql_bit">
				AND Post.BlogRef = #application.BlogDbObj.getBlogId()#
		</cfquery>

		<cfreturn Data[1]["PostCount"]>

	</cffunction>

	<cffunction name="getBlogPostCount" access="public" returnType="numeric" output="false"
			hint="Count of real (non-Page) released blog posts. getPostCount() above has no IsPage-aware filter - it counts every non-removed Post row, Pages included - so it can't be reused here. Used for the curated homepage's Blog Posts section pagination (curatedHomepageContentHtml.cfm), which needs a total that matches what its own getPost(showPages=false, showBlogPosts=true) call actually returns.">
		<cfset var Data = []>
		<cfquery name="Data" dbtype="hql">
			SELECT new Map (count(PostId) as PostCount)
			FROM Post as Post
			WHERE Post.Remove = <cfqueryparam value="0" cfsqltype="cf_sql_bit">
			AND Post.Released = <cfqueryparam value="1" cfsqltype="cf_sql_bit">
			AND (Post.IsPage = <cfqueryparam value="0" cfsqltype="cf_sql_bit"> OR Post.IsPage IS NULL)
			<!--- The same rules as the listing's getPost(showBlogPosts=true) (2026-10-18): a post without IsBlogPost, a title or a date
			was counted but never shown, so the pager offered a last page that came back empty (page 17 of 145, 10/08). --->
			AND Post.IsBlogPost = <cfqueryparam value="1" cfsqltype="cf_sql_bit">
			AND Post.Title IS NOT NULL
			AND Post.DatePosted IS NOT NULL
			AND Post.BlogRef = #application.BlogDbObj.getBlogId()#
		</cfquery>
		<cfreturn Data[1]["PostCount"]>
	</cffunction>
						
	<cffunction name="getPopularPostsMinPosts" access="public" returnType="numeric" output="false"
			hint="The number of blog posts a blog needs before the home page shows its Popular Blogs strip (2026-10-31, owner: a new blog showed the same few posts twice on its home page). Blog Options; 20 until set; 0 shows it always. Kept as a setting (Events.cfc getSetting, post 0), not a BlogOption column, so no database change.">
		<cfset var value = application.events.getSetting(0, "popularPostsMinPosts", "20")>
		<cfreturn isNumeric(value) ? max(0, int(value)) : 20>
	</cffunction>

	<cffunction name="showPopularPostsStrip" access="public" returnType="boolean" output="false"
			hint="Whether the home page shows the Popular Blogs strip: not switched off (isOff), and the blog has at least getPopularPostsMinPosts() blog posts. The count is kept for ten minutes, since it is asked on every home page view.">
		<cfset var minPosts = 0>
		<cfset var kept = "">
		<cfif isOff("popularPosts")><cfreturn false></cfif>
		<cfset minPosts = getPopularPostsMinPosts()>
		<cfif minPosts eq 0><cfreturn true></cfif>
		<cfset kept = application.galaxieBlogPostCount ?: "">
		<cfif not isStruct(kept) or dateDiff("n", kept.made, now()) gte 10>
			<cfset kept = { made = now(), count = getBlogPostCount() }>
			<cfset application.galaxieBlogPostCount = kept>
		</cfif>
		<cfreturn kept.count gte minPosts>
	</cffunction>

	<cffunction name="insertNewPost" access="public" returnType="numeric" output="false"
			hint="Saves an entry.">
		<cfargument name="postType" type="string" required="true" hint="Pass in the post type- either blogPost or page">
		<cfargument name="author" type="string" required="true" hint="Pass in the userId of the post author">
		<cfargument name="title" type="string" required="true">
		<cfargument name="description" type="string" required="true">
		<cfargument name="datePosted" type="any" required="false" default="">
		<cfargument name="timePosted" type="any" required="false" default="">
		<cfargument name="postUuid" type="string" required="false" default="" hint="Used when importing data from previous versions of BlogCfc">
			
		<!--- See if the post exists by the title --->
		<cfset getPost = getPostByTitle(title)>
			
		<cfif arrayLen(getPost)>
			<!--- If the title exists, return the current postId and don't  insert. The postId is required for the import tasks --->
			<cfreturn getPost[1]["PostId"]>
		<cfelse>
			
			<!--- Load the blog table and get the first record (there only should be one record at this time). This will pass back an object with the value of the blogId. This is needed as the setBlogRef is a foreign key and for some odd reason ColdFusion or Hybernate must have an object passed as a reference instead of a hardcoded value. --->
			<cfset BlogDbObj = entityLoadByPK("Blog", application.BlogDbObj.getBlogId())>
				
			<!--- Determine post type. This will be either blogPost or page --->
			<cfif arguments.postType eq 'blogPost' or arguments.postType eq 'event'><!--- An event is a blog post with event details (2026-10-16). --->
				<cfset isBlogPost = true>
				<cfset isPage = false>
			<cfelse>
				<cfset isBlogPost = false>
				<cfset isPage = true>
			</cfif>

			<!--- Create a new alias since the title may change. This won't change unless the title was changed. --->
			<cfset postAlias = application.blog.makeAlias(arguments.title)>
			<!--- A page's address can't be one a page collection already has: the page would hide the collection (2026-12-08). --->
			<cfif isPage>
				<cfset postAlias = makeUniqueAlias(fitAlias(postAlias), "page")>
			</cfif>
			<!--- Set the UUID --->
			<cfif len(arguments.postUuid)>
				<cfset uuid = arguments.postUuid>
			<cfelse>
				<cfset uuid = createUUID()>
			</cfif>

			<!--- Set the date time. Note: the default date time on the dropdown is the current users time so no extra time zone calculations need to be done here. --->
			<cfif len(arguments.datePosted) and len(arguments.timePosted)>
				<!--- Extract the date.--->
				<cfset dateTimePosted = lsParseDateTime(arguments.datePosted & ' ' & arguments.timePosted)>
			<cfelse>
				<cfset dateTimePosted = blogNow()>	
			</cfif>
			<!---<cfoutput>dateTimePosted #dateTimePosted#</cfoutput>--->

			<!--- **********************************************************************************************
			Populate the Post table. 
			*************************************************************************************************--->

			<cftransaction>
				<!--- Get the user by the username in the Users Obj. --->
				<cfset UserDbObj = entityLoad("Users", { UserId = arguments.author }, "true" )>

				<!--- Create a new Post entity --->
				<cfset PostDbObj = entityNew("Post")>
				<!--- Use the entity objects to set the data. --->
				<cfset PostDbObj.setBlogRef(BlogDbObj)>
				<cfset PostDbObj.setUserRef(UserDbObj)>
				<cfset PostDbObj.setIsBlogPost(isBlogPost)>
				<cfset PostDbObj.setIsPage(isPage)>
				<cfset PostDbObj.setPostAlias(fitAlias(postAlias))>
				<cfset PostDbObj.setTitle(arguments.title)>
				<cfset PostDbObj.setDescription(arguments.description)>
				<!--- The blog sort date here is the same as the date posted --->
				<cfset PostDbObj.setBlogSortDate(dateTimePosted)>
				<cfset PostDbObj.setDatePosted(dateTimePosted)>
				<cfset PostDbObj.setPostUuid(uuid)>
				<cfset PostDbObj.setDate(blogNow())>
				<!--- Save the Post. --->
				<cfset EntitySave(PostDbObj)>
			</cftransaction>

			<cfreturn PostDbObj.getPostId()>
				
		</cfif><!---<cfif arrayLen(getPostByTitle)>--->

	</cffunction>

	<cffunction name="savePost" access="public" returnType="numeric" output="false"
			hint="Saves a post.">
		<cfargument name="postId" type="numeric" required="false">
		<cfargument name="postType" type="string" required="false" default="blogPost">
		<cfargument name="postUuid" type="string" required="false" default="">
		<cfargument name="alias" type="string" required="false" default="">
		<cfargument name="title" type="string" required="true">
		<cfargument name="changeTitleAndLink" type="boolean" required="false" default="false">	
		<cfargument name="description" type="string" required="true">
		<cfargument name="themeId" type="string" required="false" default="0">
		<cfargument name="jsonLd" type="string" required="false" default="">
		<cfargument name="postHeader" type="any" required="false" default="">
		<cfargument name="post" type="any" required="false" default="">
		<cfargument name="datePosted" type="any" required="false" default="">
		<cfargument name="timePosted" type="any" required="false" default="">
		<cfargument name="blogSortDate" type="any" required="false" default="">
		<cfargument name="blogSortDateChanged" type="boolean" required="false" default="false">
		<cfargument name="allowComment" type="boolean" required="false" default="true">
		<cfargument name="mediaId" type="string" required="false" default="">
		<cfargument name="released" type="boolean" required="false" default="true">
		<cfargument name="promote" type="boolean" required="false" default="false">
		<cfargument name="displayOnRss" type="boolean" required="false" default="true">
		<cfargument name="readAccess" type="string" required="false" default="(unchanged)" hint="Who can read it (2026-11-19): empty = everyone, members = signed-in members. Left out, the post keeps what it has, so other callers never open or close a post by accident.">
		<cfargument name="remove" type="boolean" required="false" default="false">
		<cfargument name="redirectUrl" type="string" required="false" default="">
		<cfargument name="redirectType" type="string" required="false" default="">
		<cfargument name="postCategories" type="string" required="false" default="">
		<cfargument name="postTags" type="string" required="false" default="">
		<cfargument name="pageCollectionIdList" type="string" required="false" default="" hint="Which Page Collection(s) this Page belongs to - only meaningful when the post is a Page.">
		<cfargument name="relatedPosts" type="string" required="false" default="">
		<cfargument name="numViews" type="string" required="false" default="">
		<cfargument name="emailSubscriber" type="boolean" required="false" default="false">

		<cfif not postExists(arguments.postId)>
			<cfset variables.utils.throw("The post, '#arguments.postid#', does not exist.")>
		</cfif>
			
		<!--- We need to inspect this post to determine if it had been released ( getPostByPostId(postId, showPendingPosts, showRemovedPosts) ). --->
		<cfset getPost = application.blog.getPostByPostId(arguments.postId,true,true)>
		<!--- IndexNow (2026-11-11): whether it was live, and where, before this save. --->
		<cfset var indexNowState = indexNowBefore(arguments.postId)>
		<!---<cfdump var="#getPost#" label="getPost"><br/>--->
			
		<!--- Determine post type. This will be either blogPost or page --->
		<cfif arguments.postType eq 'blogPost' or arguments.postType eq 'event'><!--- An event is a blog post with event details (2026-10-16). --->
			<cfset isBlogPost = true>
			<cfset isPage = false>
		<cfelse>
			<cfset isBlogPost = false>
			<cfset isPage = true>
		</cfif>

		<!--- Only certain authorized users may release a post. However, we don't  want to change a currently released post if the editor changed some of the text. Note: the session.capabilityList will not be present when importing data from a previous blog version. --->
		<cftry>
			<cfif arguments.postId and not application.blog.isCapabilityAuthorized(session.capabilityList,'ReleasePost')>
				<!--- Is the post in non released status? --->
				<cfif getPost[1]["Released"] neq 1>
					<!--- Keep it non released --->
					<cfset released = 0>
				</cfif>
			<cfelse>
				<cfset released = arguments.released>
			</cfif>
			<cfcatch type="any">
				<cfset released = 0>
			</cfcatch>
		</cftry>

		<!--- If the post has not yet been released, create a new alias since the title may change. Creating a new post link after the post has been released can impact SEO, especially if the post has already been indexed by Google. --->
		<cfif arguments.changeTitleAndLink>
			<!--- Sync the alias and title --->
			<cfset postAlias = application.blog.makeAlias(arguments.title)>
			<!--- A page's address can't be one a page collection already has: the page would hide the collection (2026-12-08). --->
			<cfif isPage>
				<cfset postAlias = makeUniqueAlias(fitAlias(postAlias), "page", structKeyExists(arguments, "postId") ? val(arguments.postId) : 0)>
			</cfif>
		<cfelse>
			<!--- Use the previous post alias for the link. If there is an error here it generally means that the getPost method did not return a post. Check the arguments for the getPost function above. --->
			<cfset postAlias = getPost[1]["PostAlias"]>
		</cfif>
			
		<!--- Handle the post --->
		<!--- Fix the tags that may come in with a &lt; and &gt; characters that tinyMce puts in. Most of the directives will be used using the postHeader interface which uses a textaread instead of tiny mce. --->
		<cfset arguments.post = RendererObj.renderMoreTagFromTinyMce(arguments.post)>

		<!--- Determine if there are any more blocks --->
		<cfset moreStruct = getMoreBlocksFromPost(arguments.post)>
		<!--- Get the body and more body from the struct. The body is everything before the more tag, more body is everything after. --->
		<cfset body = moreStruct.body>
		<cfset moreBody = moreStruct.moreBody>

		<!--- Set the date time. --->
		<cfif len(arguments.datePosted) and len(arguments.timePosted)>
			<!--- don't modify the date that the user sent in --->
			<cfset dateTimePosted = arguments.datePosted & ' ' & arguments.timePosted>
		<cfelseif len(arguments.datePosted)>
			<!--- We can also just send in a properly formatted datePosted with the time and omit the time arg --->
			<cfset dateTimePosted = arguments.datePosted>
		<cfelse>
			<!--- Blog now already has the time zone info --->
			<cfset dateTimePosted = blogNow()>	
		</cfif>
			
		<!--- Handle the sort date. This is only different than the date posted when the user wants to sort a blog post in a different order than the sort date. --->
		<cfif len(arguments.blogSortDate) and arguments.blogSortDateChanged>
			<cfset blogSortDate = arguments.blogSortDate>
		<cfelse>
			<cfset blogSortDate = dateTimePosted>
		</cfif>
			
		<!--- **********************************************************************************************
		Populate the Post table. 
		*************************************************************************************************--->
			
		<cftransaction>
			<!--- Get the user by the username in the Users Obj. --->
			<cfset UserDbObj = entityLoad("Users", { UserId = arguments.author }, "true" )>

			<cfif arguments.postId>
				<!--- Load the entity. --->
				<cfset PostDbObj = entityLoad("Post", { postId = arguments.postId }, "true" )>
			<cfelse>
				<!--- Create a new Post entity --->
				<cfset PostDbObj = entityNew("Post")>
			</cfif>
			<cfset PostDbObj.setIsBlogPost(isBlogPost)>
			<cfset PostDbObj.setIsPage(isPage)>
			<!--- Use the entity objects to set the data. --->
			<cfif len(arguments.postUuid)>
				<cfset PostDbObj.setPostUuid(arguments.postUuid)>
			</cfif>
			<cfset PostDbObj.setUserRef(UserDbObj)>
			<cfset PostDbObj.setThemeRef(arguments.themeId)>
			<cfset PostDbObj.setPostAlias(fitAlias(postAlias))>
			<!--- Apostrophe's can't be in the title --->
			<cfset PostDbObj.setTitle(replaceNoCase(arguments.title,"'","","all"))>
			<cfset PostDbObj.setDescription(arguments.description)>
			<cfif len(arguments.postHeader)>
				<cfset PostDbObj.setPostHeader(arguments.postHeader)>
			</cfif>
			<cfset PostDbObj.setBody(body)>
			<cfset PostDbObj.setMoreBody(moreBody)>
			<cfset PostDbObj.setReleased(released)>	
			<cfset PostDbObj.setAllowComment(arguments.allowcomment)>
			<cfset PostDbObj.setPromote(arguments.promote)>
			<cfset PostDbObj.setDisplayOnRss(arguments.displayOnRss)>
			<cfif arguments.readAccess neq "(unchanged)">
				<cfset PostDbObj.setReadAccess(arguments.readAccess)>
			</cfif>
			<cfset PostDbObj.setRemove(arguments.remove)>
			<cfset PostDbObj.setRedirectUrl(arguments.redirectUrl)>
			<cfif len(arguments.redirectUrl) and len(arguments.redirectType)>
				<cfset PostDbObj.setRedirectType(arguments.redirectType)>
			<cfelse>
				<!--- If the user eliminates the redirection string once it is set, also eliminate the redirect type. --->
				<cfset PostDbObj.setRedirectType('')>
			</cfif>
			<cfif isNumeric(arguments.numViews)>
				<cfset PostDbObj.setNumViews(arguments.numViews)>
			</cfif>
			<cfset PostDbObj.setBlogSortDate(blogSortDate)>
			<cfset PostDbObj.setDatePosted(dateTimePosted)>
			<cfset PostDbObj.setDate(blogNow())>
				
			<!--- **********************************************************************************************
			When inserting new records, if the mediaId was sent, insert a post reference into the Media table. 
			Note: when updating records, the save media function handles this for us.
			*************************************************************************************************--->

			<cfif not arguments.postId and arguments.mediaId>
				<!--- Instantiate the media obj--->
				<cfset MediaDbObj = entityLoadByPK("Media", arguments.mediaId)>
				<!--- Insert the PostRef into the media table --->
				<cfset MediaDbObj.setPostRef(PostDbObj)>
				<!--- Save Media. --->
				<cfset EntitySave(MediaDbObj)>
					
				<!--- Also, insert the EnclosureMediaRef into the Post table. --->
				<cfset PostDbObj.setEnclosureMediaRef = MediaDbObj>
			</cfif><!---<cfif arguments.mediaId>--->
					
			<!--- **********************************************************************************************
			When inserting new records, if the mapId was sent, insert the post reference into the Map table. 
			Note: when updating records, the save map function does this for us.
			*************************************************************************************************--->
					
			<cfif not arguments.postId and arguments.mapId>
				<!--- Instantiate the media obj--->
				<cfset MapDbObj = entityLoadByPK("Map", arguments.mediaId)>
				<!--- Insert the PostRef into the media table --->
				<cfset MapDbObj.setPostRef(PostDbObj)>
				<!--- Save Media. --->
				<cfset EntitySave(MapDbObj)>
					
				<!--- Also, insert the EnclosureMediaRef into the Post table. --->
				<cfset PostDbObj.setEnclosureMapRef = MapDbObj>
			</cfif><!---<cfif arguments.mediaId>--->
					
			<!--- Finally, save the Post. --->
			<cfset EntitySave(PostDbObj)>
		</cftransaction>
					
		<!--- **********************************************************************************************
		Save post categories 
		*************************************************************************************************--->
		<cfif len(arguments.postCategories)>
			<cfset savePostCategories(arguments.postId, arguments.postCategories) />
		</cfif>
					
		<!--- **********************************************************************************************
		Save post tags 
		*************************************************************************************************--->
		<cfif len(arguments.postTags)>
			<cfset savePostTags(arguments.postId, arguments.postTags) />
		</cfif>

		<!--- **********************************************************************************************
		Save Page Collections membership - only meaningful for a Page, but always safe to call (an empty
		list on a Post is just a no-op replace-all).
		*************************************************************************************************--->
		<cfif isPage>
			<cfset setPageCollectionsForPost(arguments.postId, arguments.pageCollectionIdList) />
		</cfif>

		<!--- **********************************************************************************************
		Save the related posts
		*************************************************************************************************--->
		<!--- Get the posts that are related to this post before the related posts are changed. The cached pages of these posts have to be cleared too (see the flush at the end of this function), and the posts that are no longer related to this post would be lost after saving. --->
		<cfset previousRelatedPostIdList = getRelatedPostIdList(arguments.postId)>
		<cfset saveRelatedPosts(arguments.postId, arguments.relatedPosts) />

		<!--- **********************************************************************************************
		Clear html cache, and schedule potential future posts.
		*************************************************************************************************--->
					
		<!--- Email to the subscribers if this is a blog post--->
		<cfif arguments.emailSubscriber and postIsBlogPost(arguments.postId)>
			
			<!--- Email the post --->
			<cfinvoke component="#application.blog#" method="sendPostEmailToSubscribers" returnvariable="emailSent">
				<cfinvokeargument name="postId" value="#arguments.postId#">
				<!--- Bypass any errors since the admin already confirmed that they want to send the email. --->
				<cfinvokeargument name="byPassErrors" value="true">
			</cfinvoke>

		</cfif><!---<cfif arguments.emailSubscriber>--->
			
		<!--- Handle future posts. --->
		<cfif dateCompare(dateTimePosted, blogNow()) is 1>
			
			<!--- Delete any previous tasks. --->
			<cftry>
				<cfschedule action="delete" task="schedulePost#URL.postId#">
				<cfcatch type="any"><cfset error="Task can't be found"></cfcatch>
			</cftry>
				
			<!--- To shedule the task to run at the correct date, translate the client date to the date on the server. The server may reside in a different time zone than the blog owner --->
			<cfset serverDateTime = application.blog.getServerDateTime(dateTimePosted)>
				
			<!--- Create a task to email and release the post in the future. --->
			<cfschedule action="update" 
				task="schedulePost#postId#" 
				operation="HTTPRequest"
				startDate="#dateFormat(serverDateTime)#" 
				startTime="#timeFormat(serverDateTime)#" 
				url="#application.blogHostUrl#/common/services/handleFuturePost.cfm?postId=#arguments.postId#" 
				interval="once">
		
		</cfif><!---<cfif dateCompare(getPost[1]["DatePosted"], blogNow()) is 1>--->
		
		<!--- Clear the cached html of this post (and the pods, cards and feeds that list it) whenever the post is saved. This must also be done when the post is not released: if the post was unreleased or edited, the html that was cached earlier would otherwise keep being shown. --->
		<cfset flushGalaxieCache(type='post', postId="#arguments.postId#", relatedPostIdList="#previousRelatedPostIdList#")>
		<!--- Tell the search engines when it's live now, or was live before (2026-11-11). --->
		<cfset indexNowAfter(arguments.postId, indexNowState)>
						
		<cfreturn PostDbObj.getPostId()>

	</cffunction>
			
	<cffunction name="releaseFuturePosts" access="public" returnType="numeric" output="false"
			hint="Handles future posts">
		<cfargument name="postId" type="numeric" required="true">

		<cfif not postExists(arguments.postId)>
			<cfset variables.utils.throw("The post, '#arguments.postId#', does not exist.")>
		</cfif>

		<!--- **********************************************************************************************
		Release the post. 
		*************************************************************************************************--->
			
		<cftransaction>
			<!--- Load the entity. --->
			<cfset PostDbObj = entityLoad("Post", { postId = arguments.postId }, "true" )>
			<cfset PostDbObj.setReleased(true)>
			<cfset PostDbObj.setDate(blogNow())>		
			<!--- Save the Post. --->
			<cfset EntitySave(PostDbObj)>
		</cftransaction>
				
		<!--- **********************************************************************************************
		Send email
		*************************************************************************************************--->
				
		<cfinvoke component="#application.blog#" method="sendPostEmailToSubscribers" returnvariable="emailSent">
			<cfinvokeargument name="postId" value="#arguments.postId#">
			<!--- Bypass any errors since the admin already confirmed that they want to send the email. --->
			<cfinvokeargument name="byPassErrors" value="true">
		</cfinvoke>
				
		<!--- Refresh the Galaxie Cache objects --->
		<cfset flushGalaxieCache(type='post', postId='#arguments.postId#')>
		<!--- It's live now: tell the search engines (2026-11-11). --->
		<cfset indexNowAfter(arguments.postId)>
						
		<cfreturn PostDbObj.getPostId()>

	</cffunction>

	<cffunction name="scheduleRelease" access="public" returnType="struct" output="false"
			hint="Schedules a post to release itself automatically at a future date/time, from the dedicated Schedule Release admin window (scheduleRelease.cfm) rather than only as a side effect of changing Date Posted on the main post form. Deliberately leaves Released false the whole time it's pending - releaseFuturePosts() (run by the cfschedule task this creates, same as the 'Handle future posts' block above) is what actually flips Released to true at the real release moment. Keeping Released false in the meantime means this window's own reschedule/cancel UI stays usable (it treats a Released post as already live and hides the scheduling form), and the post stays reliably hidden from the public site while pending regardless of how any given front-end query happens to treat a future DatePosted.">
		<cfargument name="postId" type="numeric" required="true">
		<cfargument name="releaseDateTime" type="date" required="true">

		<cfset var response = { success = false, errorMessage = "" }>
		<cfset var PostDbObj = "">
		<cfset var serverDateTime = "">

		<cfif not postExists(arguments.postId)>
			<cfset response.errorMessage = "The post, '#arguments.postId#', does not exist.">
			<cfreturn response>
		</cfif>

		<cfif dateCompare(arguments.releaseDateTime, blogNow()) is not 1>
			<cfset response.errorMessage = "Pick a date and time in the future.">
			<cfreturn response>
		</cfif>

		<!--- A live post that's scheduled again comes down until then (IndexNow, 2026-11-11). --->
		<cfset var indexNowState = indexNowBefore(arguments.postId)>
		<cftransaction>
			<cfset PostDbObj = entityLoad("Post", { postId = arguments.postId }, "true" )>
			<cfset PostDbObj.setReleased(false)>
			<cfset PostDbObj.setDatePosted(arguments.releaseDateTime)>
			<!--- The sort date follows (2026-11-20, owner): scheduled posts line up in the order they go out. --->
			<cfset PostDbObj.setBlogSortDate(arguments.releaseDateTime)>
			<cfset EntitySave(PostDbObj)>
		</cftransaction>

		<!--- Delete any previous task for this post before scheduling the new one, same as the savePost() "Handle future posts" block does. --->
		<cftry>
			<cfschedule action="delete" task="schedulePost#arguments.postId#">
			<cfcatch type="any"><cfset error="Task can't be found"></cfcatch>
		</cftry>

		<!--- Translate the client date to the date on the server, same as the savePost() block - the server may reside in a different time zone than the blog owner. --->
		<cfset serverDateTime = getServerDateTime(arguments.releaseDateTime)>

		<cfschedule action="update"
			task="schedulePost#arguments.postId#"
			operation="HTTPRequest"
			startDate="#dateFormat(serverDateTime)#"
			startTime="#timeFormat(serverDateTime)#"
			url="#application.blogHostUrl#/common/services/handleFuturePost.cfm?postId=#arguments.postId#"
			interval="once">

		<cfset flushGalaxieCache(type='post', postId="#arguments.postId#")>
		<cfset indexNowAfter(arguments.postId, indexNowState)>

		<cfset response.success = true>
		<cfreturn response>

	</cffunction>

	<cffunction name="cancelScheduledRelease" access="public" returnType="boolean" output="false"
			hint="Deletes a post's pending cfschedule release task, from the Schedule Release admin window. Deliberately leaves the Post row itself untouched (Released stays false, DatePosted stays whatever it was set to) - only the pending task goes away, matching the window's own 'The post itself was not changed' message.">
		<cfargument name="postId" type="numeric" required="true">

		<cfset var cancelled = false>

		<cftry>
			<cfschedule action="delete" task="schedulePost#arguments.postId#">
			<cfset cancelled = true>
			<cfcatch type="any"><cfset cancelled = false></cfcatch>
		</cftry>

		<cfreturn cancelled>

	</cffunction>

	<cffunction name="getScheduledReleaseInfo" access="public" returnType="struct" output="false"
			hint="Reads whether a post currently has a pending cfschedule release task (created by scheduleRelease() above, or by the savePost() 'Handle future posts' block), for the Schedule Release admin window to show current status instead of only working blind.">
		<cfargument name="postId" type="numeric" required="true">

		<cfset var info = { scheduled = false, startDate = "", startTime = "" }>
		<cfset var tasks = "">
		<cfset var getTask = "">

		<cfschedule action="list" result="tasks">

		<cfquery name="getTask" dbtype="query">
			SELECT StartDate, StartTime FROM tasks
			WHERE Task = <cfqueryparam value="schedulePost#arguments.postId#">
		</cfquery>

		<cfif getTask.recordCount>
			<cfset info.scheduled = true>
			<cfset info.startDate = dateFormat(getTask.startDate[1], "mmmm d, yyyy")>
			<cfset info.startTime = timeFormat(getTask.startTime[1], "h:mm tt")>
		</cfif>

		<cfreturn info>

	</cffunction>

	<cffunction name="savePostHeader" access="public" returnType="numeric" output="false"
			hint="Saves the post header.">
		<cfargument name="postId" type="numeric" required="false">
		<cfargument name="postHeader" type="string" required="false" default="">

		<cfif not postExists(arguments.postId)>
			<cfset variables.utils.throw("The post, '#arguments.postId#', does not exist.")>
		</cfif>

		<!--- **********************************************************************************************
		Populate the Post Header. 
		*************************************************************************************************--->
			
		<cftransaction>
			<!--- Load the entity. --->
			<cfset PostDbObj = entityLoad("Post", { postId = arguments.postId }, "true" )>
			<cfset PostDbObj.setPostHeader(arguments.postHeader)>
			<cfset PostDbObj.setDate(blogNow())>		
			<!--- Save the Post. --->
			<cfset EntitySave(PostDbObj)>
		</cftransaction>
						
		<cfreturn PostDbObj.getPostId()>

	</cffunction>
				
	<!--- **********************************************************************************************
		Populate the Post CSS. 
	*************************************************************************************************--->
				
	<cffunction name="savePostCss" access="public" returnType="numeric" output="false"
			hint="Saves the post CSS.">
		<cfargument name="postId" type="numeric" required="false">
		<cfargument name="postCss" type="string" required="false" default="">

		<cfif not postExists(arguments.postId)>
			<cfset variables.utils.throw("The post, '#arguments.postId#', does not exist.")>
		</cfif>
			
		<cftransaction>
			<!--- Load the entity. --->
			<cfset PostDbObj = entityLoad("Post", { postId = arguments.postId }, "true" )>
			<cfset PostDbObj.setCSS(arguments.postCss)>
			<cfset PostDbObj.setDate(blogNow())>		
			<!--- Save the Post. --->
			<cfset EntitySave(PostDbObj)>
		</cftransaction>
						
		<cfreturn PostDbObj.getPostId()>

	</cffunction>
			
	<cffunction name="savePostReadAccess" access="public" returnType="numeric" output="false"
			hint="Saves who can read a post (2026-11-20; used for a new post): empty = everyone, members, or groups:,1,4,. The caller normalizes the value. Clears the post's cached html, since a cached page could otherwise keep showing the whole post to everyone.">
		<cfargument name="postId" type="numeric" required="true">
		<cfargument name="readAccess" type="string" required="false" default="">

		<cfif not postExists(arguments.postId)>
			<cfset variables.utils.throw("The post, '#arguments.postId#', does not exist.")>
		</cfif>

		<cftransaction>
			<cfset local.PostDbObj = entityLoad("Post", { postId = arguments.postId }, "true" )>
			<cfset local.PostDbObj.setReadAccess(arguments.readAccess)>
			<cfset local.PostDbObj.setDate(blogNow())>
			<cfset EntitySave(local.PostDbObj)>
		</cftransaction>

		<cfset flushGalaxieCache(type='post', postId='#arguments.postId#')>

		<cfreturn local.PostDbObj.getPostId()>
	</cffunction>

	<!--- **********************************************************************************************
		Populate the Post Javascript. 
	*************************************************************************************************--->
				
	<cffunction name="savePostJavaScript" access="public" returnType="numeric" output="false"
			hint="Saves the post JavaScript.">
		<cfargument name="postId" type="numeric" required="false">
		<cfargument name="postJavaScript" type="string" required="false" default="">

		<cfif not postExists(arguments.postId)>
			<cfset variables.utils.throw("The post, '#arguments.postId#', does not exist.")>
		</cfif>

		<cftransaction>
			<!--- Load the entity. --->
			<cfset PostDbObj = entityLoad("Post", { postId = arguments.postId }, "true" )>
			<cfset PostDbObj.setJavaScript(arguments.postJavaScript)>
			<cfset PostDbObj.setDate(blogNow())>		
			<!--- Save the Post. --->
			<cfset EntitySave(PostDbObj)>
		</cftransaction>
						
		<cfreturn PostDbObj.getPostId()>

	</cffunction>
				
	<!--- **********************************************************************************************
		Populate the Post Alias. 
	*************************************************************************************************--->
						
	<cffunction name="savePostAlias" access="public" returnType="numeric" output="false"
			hint="Saves the post alias.">
		<cfargument name="postId" type="numeric" required="false">
		<cfargument name="postAlias" type="string" required="false" default="">

		<cfif not postExists(arguments.postId)>
			<cfset variables.utils.throw("The post, '#arguments.postId#', does not exist.")>
		</cfif>
			
		<!--- The old address, for IndexNow (2026-11-11). --->
		<cfset var indexNowState = indexNowBefore(arguments.postId)>
		<cftransaction>
			<!--- Load the entity. --->
			<cfset PostDbObj = entityLoad("Post", { PostId = arguments.postId }, "true" )>
			<cfset PostDbObj.setPostAlias(fitAlias(arguments.postAlias))>
			<cfset PostDbObj.setDate(blogNow())>		
			<!--- Save the Post. --->
			<cfset EntitySave(PostDbObj)>
		</cftransaction>
				
		<!--- Refresh the Galaxie Cache post objects. This clears the cached page of this post and the related posts that link to it, the comments, the pods, cards and feeds that list the post. Note: this used to use the 'theme' type, which cleared the posts, bio, fonts, footers and menus of every theme. --->
		<cfset flushGalaxieCache(type='post', postId='#arguments.postId#')>
		<!--- The post may be a page, and the navigation menu (the header) and the footer may link to it using the alias. --->
		<cfset flushGalaxieCacheFiles(application.baseUrl & '/cache/header', 'topMenu')>
		<cfset flushGalaxieCacheFiles(application.baseUrl & '/cache/footer', 'footer')>
		<!--- A live post's new address, and its old one (2026-11-11). --->
		<cfset indexNowAfter(arguments.postId, indexNowState)>
						
		<cfreturn PostDbObj.getPostId()>

	</cffunction>
		
	<cffunction name="deletePost" access="public" returnType="void" output="false"
			hint="Replaces the deleteEntry function">
		<cfargument name="postId" type="numeric" required="true">

		<!--- A last copy, so it can be brought back for 30 days (Deleted posts and pages, 2026-11-18, PostRevisions.cfc). --->
		<cfset getPostRevisions().keepDeleted(arguments.postId, isDefined("session.userName") ? val(getUserIdByUserName(session.userName)) : 0)>

		<!--- Everyone's autosave of it goes too (2026-11-18). --->
		<cftry>
			<cfset getPostAutosave().discardPost(arguments.postId)>
			<cfcatch type="any"><cflog file="galaxieBlogErrors" type="warning" text="Post #arguments.postId# deleted, but its autosaves were not: #cfcatch.message#"></cfcatch>
		</cftry>

		<!--- Get the posts that are related to this post before the relations are deleted. The cached pages of these posts list this post, so they have to be cleared after the post is deleted. --->
		<cfset relatedPostIdList = getRelatedPostIdList(arguments.postId)>
		<!--- Where it was, if it was live, so the search engines can drop it (IndexNow, 2026-11-11). --->
		<cfset var indexNowState = indexNowBefore(arguments.postId)>

		<cftransaction>
			
			<!--- Load the post object --->
			<cfset PostDbObj = entityLoadByPK("Post", arguments.postId)>
			<!--- Remove the enclosures so that we don't get a constraint errors --->
			<cfset PostDbObj.setEnclosureMedia(javaCast("null",""))>
			<!---And set the enclosureCarousel to null--->
			<cfset PostDbObj.setEnclosureCarousel(javaCast("null",""))>
			<!--- Write those null enclosure references now, while the row still exists. Otherwise the change is only flushed after the HQL delete below, and Hibernate tries to update a row that is already gone (OptimisticLockException). --->
			<cfset ormFlush()>
				
			<!--- Load and delete any associated maps. We must do this from the child map object and can't perform this on the parent post object without causing constraint related errors --->
			<cfset MapDbObj = entityLoad("Map", { PostRef = PostDbObj } )>
			<!--- Do one or more maps exist? --->
			<cfif !isNull(MapDbObj) and isObject(MapDbObj)>
				<!--- Loop over the map array. There may be multiple map objects --->
				<cfloop index="i" item="Map" array="#MapDbObj#">
					<!--- Remove the postRef in the parent post table to bypass constraint errors --->
					<cfset Map.setPostRef(javaCast("null",""))>
				</cfloop>
			</cfif>
				
			<!--- Delete the post media --->
			<cfquery name="Data" dbtype="hql">
				DELETE FROM PostMedia
				WHERE 
					PostRef = #PostDbObj.getPostId()#
			</cfquery>
				
			<!--- Delete the associated post categories --->
			<cfquery name="Data" dbtype="hql">
				DELETE FROM PostCategoryLookup
				WHERE 
					PostRef = #PostDbObj.getPostId()#
			</cfquery>
					
			<!--- Delete the associated post categories --->
			<cfquery name="Data" dbtype="hql">
				DELETE FROM PostCategoryLookup
				WHERE 
					PostRef = #PostDbObj.getPostId()#
			</cfquery>
				
			<!--- Delete the rows that reference this post and were not handled above. Each one is a foreign key to Post, so the Post delete below fails with a constraint error while any of them still exist (this is what blocked the delete on a live post with reads). The read rows of this post's comments must go before the comments do. --->
			<cfquery name="Data" dbtype="hql">
				DELETE FROM CommentRead
				WHERE CommentRef IN (SELECT CommentId FROM Comment WHERE PostRef = #PostDbObj.getPostId()#)
			</cfquery>
			<cfquery name="Data" dbtype="hql">
				DELETE FROM PostRead
				WHERE PostRef = #PostDbObj.getPostId()#
			</cfquery>
			<cfquery name="Data" dbtype="hql">
				DELETE FROM PostRating
				WHERE PostRef = #PostDbObj.getPostId()#
			</cfquery>
			<cfquery name="Data" dbtype="hql">
				DELETE FROM PostRssFeed
				WHERE PostRef = #PostDbObj.getPostId()#
			</cfquery>
			<cfquery name="Data" dbtype="hql">
				DELETE FROM PostSubscriber
				WHERE PostRef = #PostDbObj.getPostId()#
			</cfquery>
			<cfquery name="Data" dbtype="hql">
				DELETE FROM PostTagLookup
				WHERE PostRef = #PostDbObj.getPostId()#
			</cfquery>

			<!--- Delete related posts. --->
			<cfquery name="Data" dbtype="hql">
				DELETE FROM RelatedPost
				WHERE 
					PostRef = #PostDbObj.getPostId()#
					OR RelatedPostRef = #PostDbObj.getPostId()#
			</cfquery>

			<!--- Delete the comments. --->
			<cfquery name="Data" dbtype="hql">
				DELETE FROM Comment
				WHERE 
					PostRef = #PostDbObj.getPostId()#
			</cfquery>
				
			<!--- Delete the visitor logs. --->
			<cfquery name="Data" dbtype="hql">
				DELETE FROM VisitorLog
				WHERE 
					PostRef = #PostDbObj.getPostId()#
			</cfquery>
					
			<!--- Remove the post's docs/page collection memberships. PageCollectionMemberLookup is managed with raw SQL (not an ORM entity), so the HQL deletes above don't reach it. Without this, deleted pages leave orphan rows that still count toward a collection. The table may be missing on a database that has never had page collections, so a failure here is ignored. --->
			<cftry>
				<cfquery name="Data" datasource="#application.dsn#">
					DELETE FROM PageCollectionMemberLookup
					WHERE PostRef = <cfqueryparam value="#arguments.postId#" cfsqltype="cf_sql_integer">
				</cfquery>
				<cfcatch type="any"></cfcatch>
			</cftry>

			<!--- Finally, delete the post record --->
			<cfquery name="Data" dbtype="hql">
				DELETE FROM Post
				WHERE 
					PostId = #PostDbObj.getPostId()#
			</cfquery>
			<!---<cfset EntityDelete(PostDbObj)>--->
				
			<!--- Delete the PostDbObj variable to ensure that the record doesn't stick around and is deleted from ORM memory. --->
			<cftry>
				<cfset void = structDelete( variables, "PostDbObj" )>
				<cfcatch type="Any"></cfcatch>
			</cftry>
			
		</cftransaction>
				
		<!--- Refresh the Galaxie Cache post objects, including the pages of the posts that were related to this post --->
		<cfset flushGalaxieCache(type='post', postId='#arguments.postId#', relatedPostIdList='#relatedPostIdList#')>
		<cfset indexNowAfter(arguments.postId, indexNowState, true)>

	</cffunction>
				
	<!--- **********************************************************************************************
		Log that a post is read
	*************************************************************************************************--->
						
	<cffunction name="logPostRead" access="public" returnType="numeric" output="false"
			hint="Logs the user that read the post.">
		<cfargument name="postId" type="numeric" required="true">
		<cfargument name="AnonymousUserDbObj" type="any" required="false" hint="Pass in the anonymous user db object. It may already be available as it is loaded using the core logic template">
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var PostDbObj = "">
		<cfset var PostReadDbObj = "">
		<cfset var getAnonymousUser = "">
			
		<!--- Visitor Logging off (Blog Options): reads aren't saved (2026-10-28). --->
		<cfif not application.logVisitors>
			<cfreturn 0>
		</cfif>

		<!--- Load the post entity. --->
		<cfset PostDbObj = entityLoad("Post", { PostId = arguments.postId }, "true" )>

		<!--- Load the AnonymousUserDbObj object using the ip and user agent string --->
		<cfif !isDefined("arguments.AnonymousUserDbObj")>
			<!--- Get the primary key of the AnonymousUser user --->
			<cfset getAnonymousUser = application.blog.getAnonymousUser(ipAddress=application.blog.getIpAddress(),httpUserAgent=CGI.Http_User_Agent)>
			<!--- Load the db object --->
			<cfset AnonymousUserDbObj = entityLoadByPK("AnonymousUser", getAnonymousUser[1]["AnonymousUserId"])>
		</cfif>

		<!--- Create a new PostRead object --->
		<cfset PostReadDbObj = entityNew("PostRead")>
		<!--- Insert the data --->
		<cfset PostReadDbObj.setPostRef(PostDbObj)>
		<cfset PostReadDbObj.setAnonymousUserRef(AnonymousUserDbObj)>
		<cfset PostReadDbObj.setUserRef(AnonymousUserDbObj.getUserRef())>
		<cfset PostReadDbObj.setDate(now())>
		<cfset entitySave(PostReadDbObj)>
			
		<cfreturn 1>

	</cffunction>
				
	<cffunction name="removeAllEnclosures" access="remote" output="false" returnformat="json"
			hint="This removes all post enclosures from a post. This function is not used yet">
		<cfargument name="csrfToken" required="yes" default="" hint="Pass in the csrfToken">
		<cfargument name="postId" default="" required="yes">
		
		<!--- Error params --->
		<cfparam name="local.error" default="false" type="boolean">
		<cfparam name="local.errorMessage" default="" type="string">
			
		<cfset debug = false>
			
		<!--- Verify the token --->
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfreturn serializeJSON(false)>	
			<!--- Abort the process if the token is not validated. --->
			<cfabort>
		</cfif>
		
		<!--- Secure this function. This will abort the page and set a 403 status code if the user is not logged in --->
		<cfset secureFunction('AssetEditor,EditComment,EditPost,ReleasePost')>
			
		<!---<cfoutput>arguments.externalUrl: #arguments.externalUrl#</cfoutput>--->
			
		<cfif application.Udf.isLoggedIn()>
			
			<cftransaction>
				<!--- Load the entity. --->
				<cfset PostDbObj = entityLoad("Post", { postId = arguments.postId }, "true" )>
				<!--- Set the enclosureMedia column. Note: this is a psuedo name. The actual column is Post.EnclosureMediaRef --->
				<cfset PostDbObj.setEnclosureMedia(javaCast("null",""))>
				<!--- Set the enclosureMap column to null. --->
				<cfset PostDbObj.setEnclosureMap(javaCast("null",""))>
				<!---And set the enclosureCarousel to null--->
				<cfset PostDbObj.setEnclosureCarousel(javaCast("null",""))>
				
				<!--- Save the Post. --->
				<cfset EntitySave(PostDbObj)>
			</cftransaction>
			
			<cfreturn arguments.postId>
		<cfelse>
			<cfreturn 0>
		</cfif>
					
	</cffunction>
				
	<cffunction name="postNeedsKendoCommercial" access="public" returntype="boolean" output="false"
			hint="Scans a post's content for anything that requires the Kendo UI Professional library rather than the much smaller Kendo Core. Used on the public-facing site when the DeferKendoCommercialOnPublicSite blog option is enabled, so a post only pulls in the larger Professional download when it actually needs it - see includes/templates/core/seoMetaTags.cfm. Keep this list of signatures up to date as more Professional-only widgets (Scheduler, Gantt, Spreadsheet, PivotGrid, TreeList, etc.) get used in posts - this is the one place that needs to change, rather than every call site.">
		<cfargument name="body" type="string" required="false" default="" hint="The post's Body">
		<cfargument name="moreBody" type="string" required="false" default="" hint="The post's MoreBody (content after a Read More break)">
		<cfargument name="javaScript" type="string" required="false" default="" hint="The post's JavaScript (the scripts above the post). A Kendo demo usually puts its grid there.">
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var i = "">
		<cfset var kendoProfessionalSignatures = "">
		<cfset var postContent = "">

		<!--- Add a signature here for every Kendo Professional-only widget that might be embedded in a post. A post embeds these by hand-writing the widget's init script directly (eg. $("#id").kendoGrid({...})), rather than through any structured wrapper element, so a plain substring check against the raw content is the only reliable signal. --->
		<cfset kendoProfessionalSignatures = [
			".kendoGrid("
		]>

		<!--- The post's JavaScript too (2026-12-06): posts that keep their grid script there loaded Kendo Core and the grid did not show. --->
		<cfset postContent = arguments.body & " " & arguments.moreBody & " " & arguments.javaScript>

		<cfloop from="1" to="#arrayLen(kendoProfessionalSignatures)#" index="i">
			<cfif findNoCase(kendoProfessionalSignatures[i], postContent)>
				<cfreturn true>
			</cfif>
		</cfloop>

		<cfreturn false>

	</cffunction>

	<cffunction name="postNeedsFullKendoCore" access="public" returntype="boolean" output="false"
			hint="Scans a post's content for a Kendo Core widget that is not in the small bundle that the public site loads (kendo.galaxie.public.min.js, see /common/libs/kendoCore/build-galaxie-bundle.sh). Returns true if the post needs the full Kendo Core bundle (kendo.ui.core.min.js). Keep the list of widgets in the bundle up to date: it is the PUBLIC list in build-galaxie-bundle.sh. Note: this is only used with Kendo Core, a post that needs Kendo Professional is handled by postNeedsKendoCommercial().">
		<cfargument name="postContent" type="string" required="false" default="" hint="The text of the post to scan: the Body, MoreBody, JavaScript and PostHeader">

		<!--- The widgets in the public bundle. The plugin names that are only used by Galaxie Blog directives and the extended dialogs (ExtAlertDialog, etc) are also fine. --->
		<cfset var bundledWidgets = "Window,Validator,PanelBar,ResponsivePanel,Pager,Calendar,Menu,MultiSelect,Splitter,Animate,Stop,Destroy,Widget,Commercial,SourceLocation,Source">
		<cfset var bundledDataRoles = "window,validator,panelbar,responsivepanel,pager,calendar,menu,multiselect,splitter">
		<cfset var match = "">
		<cfset var widgetName = "">
		<cfset var dataRolePrefix = 'data-role\s*=\s*["'']?'>

		<!--- Widgets that are called with jQuery ($("#id").kendoTabStrip()) or read by name (.data("kendoTabStrip")), and the widget classes that are used directly (kendo.ui.TabStrip) --->
		<cfloop array="#reMatch('kendo[A-Z][A-Za-z]*', arguments.postContent)#" index="match">
			<cfset widgetName = right(match, len(match) - 5)>
			<cfif not listFind(bundledWidgets, widgetName) and left(widgetName, 3) neq "Ext">
				<cfreturn true>
			</cfif>
		</cfloop>
		<cfloop array="#reMatch('kendo\.ui\.[A-Z][A-Za-z]*', arguments.postContent)#" index="match">
			<cfset widgetName = listLast(match, ".")>
			<cfif not listFind(bundledWidgets, widgetName) and left(widgetName, 3) neq "Ext" and widgetName neq "progress">
				<cfreturn true>
			</cfif>
		</cfloop>
		<!--- The widgets that are created with the data-role attribute --->
		<cfloop array="#reMatchNoCase(dataRolePrefix & '[a-z]+', arguments.postContent)#" index="match">
			<cfset widgetName = lCase(reReplaceNoCase(match, dataRolePrefix, ''))>
			<cfif not listFind(bundledDataRoles, widgetName)>
				<cfreturn true>
			</cfif>
		</cfloop>

		<cfreturn false>

	</cffunction>

	<!--- //***********************************************************************************************
			Post Content Inspection Functions
	//*************************************************************************************************--->

	<!--- We can now use cfincludes and other stuff in the post. I put this into a function as I anticipate that this methodology will be used for other purposes other than a cfinclude.  --->
	<cffunction name="inspectPostContentForXmlKeywords" access="public" returntype="string"
			hint="Determines if there is any action needed if the post content contains certain keywords. Returns a list of keywords if the xml keyword has been found.">
		<cfargument name="postContent" required="yes" hint="Pass in the post body">
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var xmlKeyWords = "">

		<!--- Preset the var as an empty string. --->
		<cfset xmlKeyWords="">
				
		<!--- 
		Notes: as of version 3, all of these are placed in the PostHeader column.
		Some may wonder why I chose this weird format for the directives. Prior to version 3 I needed to include these tags in the actual post, and the original method allowed me to hide the tags and code from being displayed. Using <cfincludeTemplate>path</cfincludeTemplate> would show the content between the tags (ie path) and it was quick to deploy. However, in version 3 I don't need to display these tags in the actual post and am instead putting them in a different column in the database. 
		--->
		<!--- Use a cfinclude. --->
		<cfif arguments.postContent contains "<cfincludeTemplate:" or arguments.postContent contains "<cfincludeTemplate>">
			<cfif xmlKeyWords eq "">
				<cfset xmlKeyWords = "cfincludeTemplate">
			<cfelse>
				<cfset xmlKeyWords = xmlKeyWords & "," & "cfincludeTemplate">
			</cfif>
		</cfif>
					
		<!--- Kendo Commercial. Note: the next two keyword items are new and does not need support using the original directive format with the colon --->
		<!--- A Galaxie 5 scene as the post's hero (2026-10-19, common/js/galaxieScene.js): <galaxieScene>name</galaxieScene>. --->
		<cfif arguments.postContent contains "<galaxieScene>">
			<cfset xmlKeyWords = listAppend(xmlKeyWords, "galaxieScene")>
		</cfif>
		<cfif arguments.postContent contains "<kendoCommercial>">
			<!--- Get the social media image description if available. --->
			<cfif xmlKeyWords eq "">
				<cfset xmlKeyWords = "kendoCommercial">
			<cfelse>
				<cfset xmlKeyWords = xmlKeyWords & "," & "kendoCommercial">
			</cfif>
		</cfif>
		<cfif arguments.postContent contains "<kendoSourceLocation>">
			<!--- Get the social media image description if available. --->
			<cfif xmlKeyWords eq "">
				<cfset xmlKeyWords = "kendoSourceLocation">
			<cfelse>
				<cfset xmlKeyWords = xmlKeyWords & "," & "kendoSourceLocation">
			</cfif>
		</cfif>

		<!--- Meta tags. --->
		<cfif arguments.postContent contains "<titleMetaTag:" or arguments.postContent contains "<titleMetaTag>">
			<!--- Get the social media image description if available. --->
			<cfif xmlKeyWords eq "">
				<cfset xmlKeyWords = "titleMetaTag">
			<cfelse>
				<cfset xmlKeyWords = xmlKeyWords & "," & "titleMetaTag">
			</cfif>
		</cfif>
		<cfif arguments.postContent contains "<descMetaTag:" or arguments.postContent contains "<descMetaTag>">
			<!--- Get the social media image description if available. --->
			<cfif xmlKeyWords eq "">
				<cfset xmlKeyWords = "descMetaTag">
			<cfelse>
				<cfset xmlKeyWords = xmlKeyWords & "," & "descMetaTag">
			</cfif>
		</cfif>

		<!--- Social media sharing. --->
		<!--- Images --->
		<cfif arguments.postContent contains "<facebookImageUrlMetaData:" or arguments.postContent contains "<facebookImageUrlMetaData>">
			<!--- Get the social media image description if available. --->
			<cfif xmlKeyWords eq "">
				<cfset xmlKeyWords = "facebookImageUrlMetaData">
			<cfelse>
				<cfset xmlKeyWords = xmlKeyWords & "," & "facebookImageUrlMetaData">
			</cfif>
		</cfif>
		<cfif arguments.postContent contains "<twitterImageUrlMetaData:" or arguments.postContent contains "<twitterImageUrlMetaData>">
			<!--- Get the social media image description if available. --->
			<cfif xmlKeyWords eq "">
				<cfset xmlKeyWords = "twitterImageUrlMetaData">
			<cfelse>
				<cfset xmlKeyWords = xmlKeyWords & "," & "twitterImageUrlMetaData">
			</cfif>
		</cfif>	

		<!--- Media --->
		<cfif arguments.postContent contains "<facebookVideoUrlMetaData:" or arguments.postContent contains "<facebookVideoUrlMetaData>">
			<!--- Get the facebook video url if available. --->
			<cfif xmlKeyWords eq "">
				<cfset xmlKeyWords = "facebookVideoUrlMetaData">
			<cfelse>
				<cfset xmlKeyWords = xmlKeyWords & "," & "facebookVideoUrlMetaData">
			</cfif>
		</cfif>
		<cfif arguments.postContent contains "<twitterVideoUrlMetaData:" or arguments.postContent contains "<twitterVideoUrlMetaData>">
			<!--- Get the twitter video url if available. If this argument is set, the twitter card will change from 'summary_large_image' to 'player'. --->
			<cfif xmlKeyWords eq "">
				<cfset xmlKeyWords = "twitterVideoUrlMetaData">
			<cfelse>
				<cfset xmlKeyWords = xmlKeyWords & "," & "twitterVideoUrlMetaData">
			</cfif>
		</cfif>	

		<!--- Custom social media description (I am not using this in Gregory's Blog yet) --->
		<cfif arguments.postContent contains "<socialMediaDescMetaData:" or arguments.postContent contains "<socialMediaDescMetaData>">
			<!--- Get the social media image description if available. --->
			<cfif xmlKeyWords eq "">
				<cfset xmlKeyWords = "socialMediaDescMetaData">
			<cfelse>
				<cfset xmlKeyWords = xmlKeyWords & "," & "socialMediaDescMetaData">
			</cfif>
		</cfif>

		<!--- Media player arguments --->
		<cfif arguments.postContent contains "<videoType:" or arguments.postContent contains "<videoType>">
			<!--- The video type will be either video/mp4, video/webm, audio/mp3, audio/ogg, YouTube, or Vimeo --->
			<cfif xmlKeyWords eq "">
				<cfset xmlKeyWords = "videoType">
			<cfelse>
				<cfset xmlKeyWords = xmlKeyWords & "," & "videoType">
			</cfif>
		</cfif>
		<!--- The image on top of the video when it does not play. --->
		<cfif arguments.postContent contains "<videoPosterImageUrl:" or arguments.postContent contains "<videoPosterImageUrl>">
			<!--- Get the social media image description if available. --->
			<cfif xmlKeyWords eq "">
				<cfset xmlKeyWords = "videoPosterImageUrl">
			<cfelse>
				<cfset xmlKeyWords = xmlKeyWords & "," & "videoPosterImageUrl">
			</cfif>
		</cfif>
		<cfif arguments.postContent contains "<smallVideoSourceUrl:" or arguments.postContent contains "<smallVideoSourceUrl>">
			<!--- We are supplying different sizes to fit the device. --->
			<cfif xmlKeyWords eq "">
				<cfset xmlKeyWords = "smallVideoSourceUrl">
			<cfelse>
				<cfset xmlKeyWords = xmlKeyWords & "," & "smallVideoSourceUrl">
			</cfif>
		</cfif>
		<cfif arguments.postContent contains "<mediumVideoSourceUrl:" or arguments.postContent contains "<mediumVideoSourceUrl>">
			<!--- We are supplying different sizes to fit the device. --->
			<cfif xmlKeyWords eq "">
				<cfset xmlKeyWords = "mediumVideoSourceUrl">
			<cfelse>
				<cfset xmlKeyWords = xmlKeyWords & "," & "mediumVideoSourceUrl">
			</cfif>
		</cfif>
		<cfif arguments.postContent contains "<largeVideoSourceUrl:" or arguments.postContent contains "<largeVideoSourceUrl>">
			<!--- We are supplying different sizes to fit the device. --->
			<cfif xmlKeyWords eq "">
				<cfset xmlKeyWords = "largeVideoSourceUrl">
			<cfelse>
				<cfset xmlKeyWords = xmlKeyWords & "," & "largeVideoSourceUrl">
			</cfif>
		</cfif>
		<!--- Video captions --->
		<cfif arguments.postContent contains "<videoCaptionsUrl:" or arguments.postContent contains "<videoCaptionsUrl>">
			<!--- Supply the link to the WebVTT file --->
			<cfif xmlKeyWords eq "">
				<cfset xmlKeyWords = "videoCaptionsUrl">
			<cfelse>
				<cfset xmlKeyWords = xmlKeyWords & "," & "videoCaptionsUrl">
			</cfif>
		</cfif>
		<!--- Set videoCrossOrigin to true when using media outside of your own site. --->
		<cfif arguments.postContent contains "<videoCrossOrigin:" or arguments.postContent contains "<videoCrossOrigin>">
			<!--- Get the cross origin property --->
			<cfif xmlKeyWords eq "">
				<cfset xmlKeyWords = "videoCrossOrigin">
			<cfelse>
				<cfset xmlKeyWords = xmlKeyWords & "," & "videoCrossOrigin">
			</cfif>
		</cfif>

		<!--- The next two blocks, videoWidthMetaData and videoHeightMetaData, apply to both facebook and twitter. --->
		<cfif arguments.postContent contains "<videoWidthMetaData:" or arguments.postContent contains "<videoWidthMetaData>">
			<!--- Get the width. --->
			<cfif xmlKeyWords eq "">
				<cfset xmlKeyWords = "videoWidthMetaData">
			<cfelse>
				<cfset xmlKeyWords = xmlKeyWords & "," & "videoWidthMetaData">
			</cfif>
		</cfif>
		<cfif arguments.postContent contains "<videoHeightMetaData:" or arguments.postContent contains "<videoHeightMetaData>">
			<!--- meta data. --->
			<cfif xmlKeyWords eq "">
				<cfset xmlKeyWords = "videoHeightMetaData">
			<cfelse>
				<cfset xmlKeyWords = xmlKeyWords & "," & "videoHeightMetaData">
			</cfif>
		</cfif>	

		<!--- YouTube  --->
		<cfif arguments.postContent contains "<youTubeUrl:" or arguments.postContent contains "<youTubeUrl>">
			<!--- Get the url. --->
			<cfif xmlKeyWords eq "">
				<cfset xmlKeyWords = "youTubeUrl">
			<cfelse>
				<cfset xmlKeyWords = xmlKeyWords & "," & "youTubeUrl">
			</cfif>
		</cfif>	

		<!--- Vimeo  --->
		<cfif arguments.postContent contains "<vimeoVideoId:" or arguments.postContent contains "<vimeoVideoId>">
			<!--- Get the url. --->
			<cfif xmlKeyWords eq "">
				<cfset xmlKeyWords = "vimeoVideoId">
			<cfelse>
				<cfset xmlKeyWords = xmlKeyWords & "," & "vimeoVideoId">
			</cfif>
		</cfif>	

		<!--- Structured data (Not used yet) --->
		<cfif arguments.postContent contains "<articleStructuredOrgLogoUrl:" or arguments.postContent contains "<articleStructuredOrgLogoUrl>">
			<!--- Include the full path to the org logo. The org logo should be 112x112px at a minimum. --->
			<cfif xmlKeyWords eq "">
				<cfset xmlKeyWords = "articleStructuredOrgLogoUrl">
			<cfelse>
				<cfset xmlKeyWords = xmlKeyWords & "," & "articleStructuredOrgLogoUrl">
			</cfif>
		</cfif>
		<!--- Google prefers to have 3 images: a 16/9 image, 4/3 and a 1/1.  --->
		<cfif arguments.postContent contains "<includeGoogleStructuredImage16_9:" or arguments.postContent contains "<includeGoogleStructuredImage16_9>">
			<!--- The 16x9 image is 1200 pixels wide and 675 wide. The Image.cfc will autormatically create this image when making a post and save it to the /enclosures/google/16_9 directory if it can.  --->
			<cfif xmlKeyWords eq "">
				<cfset xmlKeyWords = "includeGoogleStructuredImage16_9">
			<cfelse>
				<cfset xmlKeyWords = xmlKeyWords & "," & "includeGoogleStructuredImage16_9">
			</cfif>
		</cfif>
		<cfif arguments.postContent contains "<includeGoogleStructuredImage4_3:" or arguments.postContent contains "<includeGoogleStructuredImage4_3>">
			<!--- The 16x9 image is 1100 pixels wide and 825 wide. The Image.cfc will autormatically create this image when making a post and save it to the /enclosures/google/4_3 directory if it can.  --->
			<cfif xmlKeyWords eq "">
				<cfset xmlKeyWords = "includeGoogleStructuredImage4_3">
			<cfelse>
				<cfset xmlKeyWords = xmlKeyWords & "," & "includeGoogleStructuredImage4_3">
			</cfif>
		</cfif>
		<cfif arguments.postContent contains "<includeGoogleStructuredImage1_1:" or arguments.postContent contains "<includeGoogleStructuredImage1_1>">
			<!--- The 16x9 image is 630 pixels wide and 630 wide. The Image.cfc will autormatically create this image when making a post and save it to the /enclosures/google/1_1 directory if it can.  --->
			<cfif xmlKeyWords eq "">
				<cfset xmlKeyWords = "includeGoogleStructuredImage1_1">
			<cfelse>
				<cfset xmlKeyWords = xmlKeyWords & "," & "includeGoogleStructuredImage1_1">
			</cfif>
		</cfif>

		<!--- Return it. --->
		<cfreturn xmlKeyWords>

	</cffunction>
					
	<cffunction name="getXmlKeywordStruct" access="public" returnType="any" output="false"
			hint="Gets the XML keywords from the post header">
		<cfargument name="postHeader" type="string" required="false" default="">
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var cfincludePath = "">
		<cfset var largeVideoSourceUrl = "">
		<cfset var mediumVideoSourceUrl = "">
		<cfset var smallVideoSourceUrl = "">
		<cfset var videoCaptionsUrl = "">
		<cfset var videoCrossOrigin = "">
		<cfset var videoDirective = "">
		<cfset var videoPosterImageUrl = "">
		<cfset var videoType = "">
		<cfset var vimeoVideoId = "">
		<cfset var xmlKeywords = "">
		<cfset var youTubeUrl = "">

		<!--- Inspect they xml keywords for directives. --->
		<cfset xmlKeywords = application.blog.inspectPostContentForXmlKeywords(postHeader)>
		<!---<cfoutput>xmlKeywords: #xmlKeywords#</cfoutput>--->
			
		<!--- Preset vars --->
		<cfscript>
		cfincludePath = "";
		videoDirective = "";
		videoType = "";
		youTubeUrl = "";
		vimeoVideoId = "";
		videoPosterImageUrl = "";
		smallVideoSourceUrl = "";
		mediumVideoSourceUrl = "";
		largeVideoSourceUrl = "";
		videoCaptionsUrl = "";
		videoCrossOrigin = "";			
		</cfscript>

		<!--- Get all of the xml keywords --->
		<!--- Cfinclude. This takes precedent above the enclosure and post. If an include was made, no other post content will be displayed --->
		<cfif findNoCase("cfincludeTemplate", xmlKeywords) gt 0>
			<!--- Inject the include. Note: there is no enclosure or body here. --->
			<cfset cfincludePath = application.blog.getXmlKeywordValue(postHeader, 'cfincludeTemplate')>
		<cfelse><!---<cfif findNoCase("cfincludeTemplate", xmlKeywords) gt 0>--->

			<!--- Handle video directives. --->				
			<!--- Determine if there are video related directives --->
			<cfif findNoCase("videoType", xmlKeywords) gt 0> 
				<cfset videoType = application.blog.getXmlKeywordValue(postHeader, 'videoType')>
				<cfset videoDirective = true>
			</cfif>
			<cfif findNoCase("youTubeUrl", xmlKeywords) gt 0> 
				<cfset youTubeUrl = application.blog.getXmlKeywordValue(postHeader, 'youTubeUrl')>
				<cfset videoDirective = true>
			</cfif>
			<cfif findNoCase("vimeoVideoId", xmlKeywords) gt 0> 
				<cfset vimeoVideoId = application.blog.getXmlKeywordValue(postHeader, 'vimeoVideoId')>
				<cfset videoDirective = true>
			</cfif>
			<cfif findNoCase("videoPosterImageUrl", xmlKeywords) gt 0> 
				<cfset videoPosterImageUrl = application.blog.getXmlKeywordValue(postHeader, 'videoPosterImageUrl')>
				<cfset videoDirective = true>
			</cfif>	
			<cfif findNoCase("smallVideoSourceUrl", xmlKeywords) gt 0> 
				<cfset smallVideoSourceUrl = application.blog.getXmlKeywordValue(postHeader, 'smallVideoSourceUrl')>
				<cfset videoDirective = true>
			</cfif>
			<cfif findNoCase("mediumVideoSourceUrl", xmlKeywords) gt 0> 
				<cfset mediumVideoSourceUrl = application.blog.getXmlKeywordValue(postHeader, 'mediumVideoSourceUrl')>
				<cfset videoDirective = true>
			</cfif>
			<cfif findNoCase("largeVideoSourceUrl", xmlKeywords) gt 0> 
				<cfset largeVideoSourceUrl = application.blog.getXmlKeywordValue(postHeader, 'largeVideoSourceUrl')>
				<cfset videoDirective = true>
			</cfif>
			<cfif findNoCase("videoCaptionsUrl", xmlKeywords) gt 0> 
				<cfset videoCaptionsUrl = application.blog.getXmlKeywordValue(postHeader, 'videoCaptionsUrl')>
				<cfset videoDirective = true>
			</cfif>
			<cfif findNoCase("videoCrossOrigin", xmlKeywords) gt 0> 
				<cfset videoCrossOrigin = application.blog.getXmlKeywordValue(postHeader, 'videoCrossOrigin')>
				<cfset videoDirective = true>
			</cfif>
		</cfif>

		<!--- Preset vars and create a structure --->

		<cfscript>			
		xmlKeywordsStruct=StructNew();
			
		xmlKeywordsStruct.cfincludePath = cfincludePath;
		xmlKeywordsStruct.videoDirective = videoDirective;
		xmlKeywordsStruct.youTubeUrl = youTubeUrl;
		xmlKeywordsStruct.vimeoVideoId = vimeoVideoId;
		xmlKeywordsStruct.videoType = videoType;
		xmlKeywordsStruct.videoPosterImageUrl = videoPosterImageUrl;
		xmlKeywordsStruct.smallVideoSourceUrl = smallVideoSourceUrl;
		xmlKeywordsStruct.mediumVideoSourceUrl = mediumVideoSourceUrl;
		xmlKeywordsStruct.largeVideoSourceUrl = largeVideoSourceUrl;
		xmlKeywordsStruct.videoCaptionsUrl = videoCaptionsUrl;
		xmlKeywordsStruct.videoCrossOrigin = videoCrossOrigin;
		</cfscript>

		<cfreturn xmlKeywordsStruct>

	</cffunction>

	<cffunction name="getXmlKeywordValue" access="public" output="false" returntype="string" 
			hint="Gets the variable in one of our xml strings.">
		<cfargument name="postContent" required="yes" hint="The post content is typically 'RendererObj.renderBody(body,mediaPath)'.">
		<cfargument name="xmlKeyword" required="yes" hint="Grab the keyword from the inspectPostContent function.">
		<cfargument name="xmlVersion" required="no" default="2" hint="I changed the structure to a more standard format on version 2.">
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var error = "">
		<cfset var keyWordEndPos = "">
		<cfset var keyWordEndString = "">
		<cfset var keyWordStartPos = "">
		<cfset var keyWordStartString = "">
		<cfset var keyWordValue = "">
		<cfset var keyWordValueStartPos = "">
		<cfset var valueCount = "">
		
		<cfparam name="keyWordValue" default="">
			
		<cfif xmlVersion eq 2>
			<!--- Get the keyword using jSoup --->
			<cfobject component="#application.jsoupComponentPath#" name="JSoupObj">
			<cfset keyWordValue = JSoupObj.getTagFromPost(postContent,xmlKeyword)>
		
		<cfelse>
			<!---Get the keyword by the string position--->
			<cftry>

				<!--- Set the strings that we're searching for. --->
				<cfset keyWordStartString = "<" & arguments.xmlKeyword & ">">
				<cfset keyWordEndString = "</" & arguments.xmlKeyword & ">">

				<!--- Find the start and end position of the keywords. --->
				<cfset keyWordStartPos = findNoCase(keyWordStartString, arguments.postContent)>
				<cfset keyWordEndPos = findNoCase(keyWordEndString, arguments.postContent)>
				<!--- Add the lengh of the keyword to get the proper start position. --->
				<cfset keyWordValueStartPos = keyWordStartPos + len(keyWordStartString)>
				<!--- And determine the count --->
				<cfset valueCount = keyWordEndPos - keyWordValueStartPos>
				<!---<cfoutput>#keyWordStartString# #keyWordEndString# StartPos:#keyWordValueStartPos# EndPos:#keyWordEndPos# count:#valueCount#</cfoutput>--->
				<!--- Get the value in the xml string. --->
				<cfset keyWordValue = mid(arguments.postContent, keyWordValueStartPos, valueCount)>
				<!---<cfoutput>keyWordValue:#keyWordValue#</cfoutput>--->

				<cfcatch type="any">
					<cfset error = cfcatch.detail>
				</cfcatch>

			</cftry>
					
		</cfif>

		<!--- Return the value --->
		<cfreturn keyWordValue>

	</cffunction>
				
	<!---******************************************************************************************************** 
		Post Logging and Statistics
	*********************************************************************************************************--->

	<cffunction name="logSearch" access="private" returnType="void" output="false"
			hint="Logs the search.">
		<cfargument name="searchterm" type="string" required="true">
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var AnonymousUserDbObj = "">
		<cfset var BlogDbObj = "">
		<cfset var SearchQueryObj = "">
		<cfset var getAnonymousUser = "">
		<cfset var sanitizedSearchTerm = "">
			
		<!--- Visitor Logging off (Blog Options): searches aren't saved either (2026-10-28). --->
		<cfif not application.logVisitors>
			<cfreturn>
		</cfif>

		<!--- Sanitize the search term --->
		<cfset sanitizedSearchTerm = sanitizeString(arguments.searchTerm)>
			
		<!--- Load the blog table and get the first record (there only should be one record at this time). This will pass back an object with the value of the blogId. This is needed as the setBlogRef is a foreign key and for some odd reason ColdFusion or Hybernate must have an object passed as a reference instead of a hardcoded value. --->
		<cfset BlogDbObj = entityLoadByPK("Blog", application.BlogDbObj.getBlogId())>
			
		<!--- Get the user information if possible. This should include the users IP and the client user agent string --->
		<cfset getAnonymousUser = application.blog.getAnonymousUser(ipAddress=application.blog.getIpAddress(),httpUserAgent=CGI.Http_User_Agent)>
		<cfif arrayLen(getAnonymousUser)>
			<!--- Load the  anonymous user db object --->
			<cfset AnonymousUserDbObj = entityLoadByPK("AnonymousUser", getAnonymousUser[1]["AnonymousUserId"])>
		</cfif>

		<!--- Load the entity. --->
		<cfset SearchQueryObj = entityNew("SearchQuery")>
		<!--- Use the entity objects to set the data. --->
		<cfset SearchQueryObj.setBlogRef(BlogDbObj)>
		<cfif arrayLen(getAnonymousUser) and isDefined("AnonymousUserDbObj")>
			<cfset SearchQueryObj.setAnonymousUserRef(AnonymousUserDbObj)>
		</cfif>
		<cfset SearchQueryObj.setSearchQuery(sanitizedSearchTerm)>
		<cfset SearchQueryObj.setDate(blogNow())>

		<!--- Save it. --->
		<cfset EntitySave(SearchQueryObj)>

	</cffunction>

	<cffunction name="logView" access="public" returnType="void" output="false"
				hint="Handles adding a view to an entry.">
		<cfargument name="postId" type="numeric" required="true">
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var Data = "">
		<!--- Off switch (2026-10-27). --->
		<cfif isOff("postViews")>
			<cfreturn>
		</cfif>
			
		<cfquery name="Data" dbtype="hql">
			UPDATE Post
			SET NumViews = NumViews + 1
			WHERE PostId = <cfqueryparam value="#arguments.postId#" cfsqltype="integer" maxlength="35">
		</cfquery>

	</cffunction>
				
	<!---******************************************************************************************************** 
		Media functions
	*********************************************************************************************************--->
				
	<cffunction name="getPostEnclosureMediaIdByUrl" access="public" returnType="numeric" output="false"
			hint="Used to determine if the media exists by a given postId and url. Used on media uploads to determine if we should update the media record or insert a new one.">
		<cfargument name="postId" type="numeric" required="true">
		<cfargument name="mediaUrl" type="string" required="true">
	
		<!--- Get the current enclosure for this post --->
		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				<!--- Traverse Media object to get the MediaId. --->
				Enclosure.MediaId as MediaId,
				Enclosure.MediaUrl as MediaUrl
			)
			FROM Post as Post 
			<!--- Assets is the psuedo object based key in Post.cfc that points to the Media table. --->
			LEFT JOIN Post.EnclosureMedia as Enclosure
			WHERE 0=0
				AND Post.PostId = <cfqueryparam value="#arguments.postId#">	
				AND Enclosure.MediaUrl = <cfqueryparam value="#arguments.mediaUrl#">	
				AND Enclosure.MediaId <> ''
		</cfquery>
			
		<cfif arrayLen(Data)>
			<cfset mediaId = Data[1]["MediaId"]>
		<cfelse>
			<cfset mediaId = 0>
		</cfif>

		<!--- Return it --->
		<cfreturn mediaId>

	</cffunction>

	<cffunction name="getPageCollectionEnclosureMediaIdByUrl" access="public" returnType="numeric" output="false"
			hint="Same as getPostEnclosureMediaIdByUrl, but for a Page Collection's hero enclosure instead of a Post's.">
		<cfargument name="pageCollectionId" type="numeric" required="true">
		<cfargument name="mediaUrl" type="string" required="true">

		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				Enclosure.MediaId as MediaId,
				Enclosure.MediaUrl as MediaUrl
			)
			FROM PageCollection as PageCollection
			LEFT JOIN PageCollection.EnclosureMedia as Enclosure
			WHERE 0=0
				AND PageCollection.PageCollectionId = <cfqueryparam value="#arguments.pageCollectionId#">
				AND Enclosure.MediaUrl = <cfqueryparam value="#arguments.mediaUrl#">
				AND Enclosure.MediaId <> ''
		</cfquery>

		<cfif arrayLen(Data)>
			<cfset mediaId = Data[1]["MediaId"]>
		<cfelse>
			<cfset mediaId = 0>
		</cfif>

		<cfreturn mediaId>

	</cffunction>

	<cffunction name="getEnclosureMediaIdByPostId" access="public" returnType="numeric" output="false"
			hint="This returns the mediaId of the post enclosure">
		<cfargument name="postId" type="numeric" required="true">
	
		<!--- Get the current enclosure for this post --->
		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				<!--- Traverse Media object to get the MediaId. --->
				Enclosure.MediaId as MediaId
			)
			FROM Post as Post 
			<!--- Assets is the psuedo object based key in Post.cfc that points to the Media table. --->
			LEFT JOIN Post.EnclosureMedia as Enclosure
			WHERE 0=0
				AND Post.PostId = <cfqueryparam value="#arguments.postId#">	
				AND Enclosure.MediaId <> ''
		</cfquery>
			
		<cfif arrayLen(Data)>
			<cfset mediaId = Data[1]["MediaId"]>
		<cfelse>
			<cfset mediaId = 0>
		</cfif>
			
		<!--- Return it --->
		<cfreturn mediaId>
			
	</cffunction>
			
	<cffunction name="getMediaUrlByMediaId" access="public" returnType="string" output="false"
			hint="Extract the media URL for a given mediaId">
		<cfargument name="mediaId" type="numeric" required="true">
			
		<cfparam name="local.mediaUrl" default="">
			
		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				MediaUrl as MediaUrl,
				MediaThumbnailUrl as MediaThumbnailUrl
			)

			FROM Media
			WHERE MediaId = <cfqueryparam value="#arguments.mediaId#" cfsqltype="integer">
		</cfquery>
			
		<!--- Return it --->
		<cfif arrayLen(Data)>
			<cfset mediaUrl = Data[1]["MediaUrl"]>
		</cfif>
		<cfreturn mediaUrl>
			
	</cffunction>
			
	<cffunction name="getMediaIdByMediaUrl" access="public" returnType="string" output="false"
			hint="Extract the mediaId by the media URL. This is used to determine if we have media in our system prior to playing it using the galaxiePlayer.cfm template. We need to make sure that we are only playing videos that we have in the media table, otherwise, bad actors can use the videoUrl to host bad stuff, like porn.">
		<cfargument name="mediaUrl" type="string" required="true">
			
		<cfparam name="local.mediaId" default="">
			
		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				MediaId as MediaId,
				MediaUrl as MediaUrl,
				MediaThumbnailUrl as MediaThumbnailUrl
			)
			FROM Media

			WHERE MediaUrl = <cfqueryparam value="#arguments.mediaUrl#" cfsqltype="integer">
		</cfquery>
			
		<!--- Return it --->
		<cfif arrayLen(Data)>
			<cfset mediaId = Data[1]["MediaId"]>
		</cfif>
		<cfreturn mediaId>
			
	</cffunction>
			
	<cffunction name="getEnclosureUrlFromMediaPath" access="public" returnType="string" output="false"
			hint="Helper function to extract the enclosures mediaUrl from the mediaPath.">
		<cfargument name="mediaPath" type="string" required="true">
		<cfargument name="returnAbsolutePath" type="boolean" required="false" default="true" hint="If set to true, this only returns the absolute path minus the domain name (ie https://www.google.com)">
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var enclosureUrl = "">
			
		<cfparam name="enclosureUrl" default="">
		
		<!--- Note: the getFileFromPath is a native ColdFusion function. --->
		<cfif arguments.returnAbsolutePath>
			<cfset enclosureUrl = application.baseUrl & "/enclosures/" & getFileFromPath(arguments.mediaPath)>
		<cfelse>
			<cfset enclosureUrl = application.baseUrl & "/enclosures/" & arguments.mediaPath>
		</cfif>
			
		<cfreturn enclosureUrl>
			
	</cffunction>
		
	<cffunction name="getPostMedia" access="public" returnType="array" output="false"
			hint="Gets all of the media for a given post. The other functions just return the enclosure record.">
		<cfargument name="postId" type="string" required="true">
			

		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				<!--- The PostMedia.MediaRef is an ORM obect that we are traversing to get the featured image from. This data is in the Media table and has a many to many relationship, but since there is only one featured image, there won't be duplicate records here. --->
				PostAssets.MediaRef.MediaId as MediaId,
				PostAssets.MediaRef.MediaHeight as MediaHeight,
				PostAssets.MediaRef.MediaTypeRef.MediaType as MediaType,
				PostAssets.MediaRef.MimeTypeRef.MimeType as MimeType,
				PostAssets.MediaRef.MediaTitle as MediaTitle,
				PostAssets.MediaRef.MediaWidth as MediaWidth,
				PostAssets.MediaRef.MediaHeight as MediaHeight,
				PostAssets.MediaRef.MediaPath as MediaPath,
				PostAssets.MediaRef.MediaUrl as MediaUrl)
			FROM Post as Post 
			LEFT JOIN Post.PostAssets as PostAssets
			WHERE 0=0
				AND Post.PostId = <cfqueryparam value="#arguments.postId#">
				AND MediaId <> ''
		</cfquery>
		
		<cfreturn Data>
			
	</cffunction>
		
	<cffunction name="insertMediaRecord" access="public" returnType="string" output="false"
			hint="Inserts a media database record after a file upload">
		<cfargument name="mediaPath" type="string" required="true">
		<cfargument name="mediaUrl" type="string" required="true">
		<cfargument name="mediaThumbnailUrl" type="string" default="" required="false">
		<cfargument name="mediaType" type="string" required="true">
		<!--- Optional args --->
		<!--- Mime types may not be available for external links --->
		<cfargument name="mimeType" type="string" default="" required="false">
		<cfargument name="enclosure" type="boolean" default="false" required="false">
		<cfargument name="mediaTitle" type="string" default="" required="false">
		<cfargument name="mediaHeight" type="string" default="" required="false">
		<cfargument name="mediaWidth" type="string" default="" required="false">
		<cfargument name="mediaSize" type="string" default="" required="false">
		<cfargument name="providerVideoId" type="string" default="" required="false">
		<!--- Media can be placed into either a comment or a post - or, for the same enclosure system reused on
		a Page Collection's hero, a page collection. Mutually exclusive with postId. --->
		<cfargument name="postId"  default="" required="false">
		<cfargument name="commentId" default="" required="false">
		<cfargument name="pageCollectionId" default="" required="false">

		<cftransaction>

			<!--- Load the media type and media ORM database objects. --->
			<cfif len(arguments.mediaType)>
				<cfset MediaTypeDbObj = entityLoad("MediaType", { MediaTypeStrId = arguments.mediaType }, "true" )>
			</cfif>
			<!--- Load the mime type --->
			<cfif len(arguments.mimeType)>
				<cfset MimeTypeDbObj = entityLoad("MimeType", { MimeType = arguments.mimeType }, "true" )>
			</cfif>
			<!--- If this is an enclosure, load the post or page collection object --->
			<cfif arguments.enclosure and arguments.postId neq ''>
				<cfset PostDbObj = entityLoad("Post", { PostId = arguments.postId }, "true" )>
			<cfelseif arguments.enclosure and len(arguments.pageCollectionId)>
				<cfset PageCollectionDbObj = entityLoad("PageCollection", { PageCollectionId = arguments.pageCollectionId }, "true" )>
			</cfif>

			<!--- ************************* Save the data into the database ************************* --->
			<!--- Instantiate the media object --->
			<cfset MediaDbObj = entityNew("Media")>
			<cfif arguments.mediaType neq "">
				<cfset MediaDbObj.setMediaTypeRef(MediaTypeDbObj)>
			</cfif>
			<!--- The mime type may be coming in incorrectly and is not being properly loaded in the code above. Check on next version. --->
			<cfif len(arguments.mimeType) and isDefined("MimeTypeDbObj")>
				<cfset MediaDbObj.setMimeTypeRef(MimeTypeDbObj)>
			</cfif>
			<cfset MediaDbObj.setMediaTitle(arguments.mediaTitle)>
			<cfset MediaDbObj.setMediaPath(arguments.mediaPath)><!---destination & UploadFileObj.serverFile--->
			<cfset MediaDbObj.setMediaUrl(arguments.mediaUrl)><!---imageUrl--->
			<cfset MediaDbObj.setMediaThumbnailUrl(arguments.mediaThumbnailUrl)><!---imageUrl--->
			<cfset MediaDbObj.setMediaHeight(arguments.mediaHeight)><!---imageInfo.height--->
			<cfset MediaDbObj.setMediaWidth(arguments.mediaWidth)><!---imageInfo.width--->
			<cfset MediaDbObj.setMediaSize(arguments.mediaSize)><!---UploadFileObj.filesize--->
			<cfset MediaDbObj.setProviderVideoId(arguments.providerVideoId)>
			<cfset MediaDbObj.setDate(application.blog.blogNow())>

			<!--- Save the postId and commentId into the junction tables if they were supplied. --->

			<!--- Save the postId into the junction table when updating a post. --->
			<cfif len(arguments.postId)>
				<!--- Load the post entity --->
				<cfset PostDbObj = entityLoad("Post", { PostId = arguments.postId }, "true" )>
				<!--- If this is an enclosure, populate the enclosure column with the mediaId --->
				<cfif arguments.enclosure>
					<!--- Set the enclosureMedia column. Note: this is a psuedo name. The actual column is Post.EnclosureMediaRef --->
					<cfset PostDbObj.setEnclosureMedia(MediaDbObj)>
					<!--- Last hero wins (applyLastHeroWins): a new picture or video takes the place of every other hero. --->
					<cfset applyLastHeroWins(PostDbObj, "media")>
				</cfif>
					
				<!--- Create a new PostMedia entity --->
				<cfset PostMediaDbObj = entityNew("PostMedia")>
				<!--- Set data in the post media table --->
				<cfset PostMediaDbObj.setPostRef(PostDbObj)>
				<cfset PostMediaDbObj.setMediaRef(MediaDbObj)>
				<cfset PostMediaDbObj.setDate(application.blog.blogNow())>
				<!--- Save it --->
				<cfset EntitySave(PostMediaDbObj)>
			</cfif>
					
			<!--- Save the commentId into the junction table when updating a comment. --->
			<cfif len(arguments.commentId)>
				<!--- Load the comment entity --->
				<cfset CommentDbObj = entityLoad("Comment", { CommentId = arguments.commentId }, "true" )>
				<!--- Create a new CommentMedia entity --->
				<cfset CommentMediaDbObj = entityNew("CommentMedia")>
				<!--- Set data --->
				<cfset CommentMediaDbObj.setCommentRef(CommentDbObj)>
				<cfset CommentMediaDbObj.setMediaRef(MediaDbObj)>
				<cfset CommentMediaDbObj.setDate(application.blog.blogNow())>
				<!--- Save it --->
				<cfset EntitySave(CommentMediaDbObj)>
			</cfif>

			<!--- Set the enclosure directly on the page collection - no junction table needed, a hero is always
			exactly one media/map/carousel (unlike Post's PostMedia, which tracks a whole gallery per post). --->
			<cfif len(arguments.pageCollectionId)>
				<cfset PageCollectionDbObj = entityLoad("PageCollection", { PageCollectionId = arguments.pageCollectionId }, "true" )>
				<cfif arguments.enclosure>
					<cfset PageCollectionDbObj.setEnclosureMedia(MediaDbObj)>
					<cfset PageCollectionDbObj.setEnclosureMap(javaCast("null",""))>
					<cfset PageCollectionDbObj.setEnclosureCarousel(javaCast("null",""))>
				</cfif>
				<cfset EntitySave(PageCollectionDbObj)>
			</cfif>

			<!--- Save the post object if the postId was sent in --->
			<cfif len(arguments.postId) gt 0>
				<cfset EntitySave(PostDbObj)>
			</cfif>
			<!--- Save the media entity. --->
			<cfset EntitySave(MediaDbObj)>

		</cftransaction>

		<!--- And return the MediaId --->
		<cfreturn MediaDbObj.getMediaId()>
	
	</cffunction>
				
	<cffunction name="updateMediaRecord" access="public" returnType="string" output="false"
			hint="Updates a media database record after a file upload or a url to an external image source has been provided.">
		<!--- The mediaId argument is the only required argument. All other args are not required. --->
		<cfargument name="mediaId" type="string" required="true">
		<!--- Non required args --->
		<cfargument name="mediaPath" type="string" default="" required="false">
		<cfargument name="mediaUrl" type="string" default="" required="false">
		<cfargument name="mediaThumbnailUrl" type="string" default="" required="false">
		<cfargument name="mediaType" type="string" default="" required="false">
		<!--- Optional args --->
		<cfargument name="mimeType" type="string" default="" required="false">
		<cfargument name="enclosure" type="boolean" default="false" required="false">
		<cfargument name="mediaTitle" type="string" default="" required="false">
		<cfargument name="mediaWidth" type="string" default="" required="false">
		<cfargument name="mediaHeight" type="string" default="" required="false">
		<cfargument name="mediaSize" type="string" default="" required="false">
		<!--- Video captions and cover --->
		<cfargument name="mediaVideoCoverUrl" type="string" default="" required="false">
		<cfargument name="mediaVideoVttFileUrl" type="string" default="" required="false">
		<cfargument name="providerVideoId" type="string" default="" required="false">
		<!--- Media can be placed into either a comment or a post - or, for the same enclosure system reused on
		a Page Collection's hero, a page collection. Mutually exclusive with postId. --->
		<cfargument name="postId"  default="" required="false">
		<cfargument name="commentId" default="" required="false">
		<cfargument name="pageCollectionId" default="" required="false">

		<cftransaction>

			<!--- Load the media type and media ORM database objects if the arguments are present. --->
			<cfif len(arguments.MediaType) gt 0>
				<cfset MediaTypeObj = entityLoad("MediaType", { MediaTypeStrId = arguments.mediaType }, "true" )>
			</cfif>
			<!--- Load the mime type --->
			<cfif len(arguments.mimeType) gt 0>
				<cfset MimeTypeDbObj = entityLoad("MimeType", { MimeType = arguments.mimeType }, "true" )>
			</cfif>
			<!--- If this is an enclosure, load the post or page collection object --->
			<cfif arguments.enclosure and arguments.postId neq ''>
				<cfset PostDbObj = entityLoad("Post", { PostId = arguments.postId }, "true" )>
			<cfelseif arguments.enclosure and len(arguments.pageCollectionId)>
				<cfset PageCollectionDbObj = entityLoad("PageCollection", { PageCollectionId = arguments.pageCollectionId }, "true" )>
			</cfif>

			<!--- ************************* Save the data into the database ************************* --->
			<!--- Instantiate the media object --->
			<cfset MediaDbObj = entityLoad("Media", { MediaId = arguments.mediaId }, "true" )>
			<cfif len(arguments.MediaType) gt 0 and isDefined("MediaTypeObj")> 
				<cfset MediaDbObj.setMediaTypeRef(MediaTypeObj)>
			</cfif>
			<cfif len(arguments.mimeType) gt 0 and isDefined("MimeTypeDbObj")> 
				<cfset MediaDbObj.setMimeTypeRef(MimeTypeDbObj)>
			</cfif>
			<cfif len(arguments.mediaTitle) gt 0>
				<cfset MediaDbObj.setMediaTitle(arguments.mediaTitle)>
			</cfif>
			<cfif len(arguments.mediaPath) gt 0>
				<cfset MediaDbObj.setMediaPath(arguments.mediaPath)>
			</cfif>
			<cfif len(arguments.mediaUrl) gt 0>
				<cfset MediaDbObj.setMediaUrl(arguments.mediaUrl)>
			</cfif>
			<cfif len(arguments.mediaThumbnailUrl) gt 0>
				<cfset MediaDbObj.setMediaThumbnailUrl(arguments.mediaThumbnailUrl)>
			</cfif>
			<cfif len(arguments.mediaHeight) gt 0>
				<cfset MediaDbObj.setMediaHeight(arguments.mediaHeight)><!---imageInfo.height--->
			</cfif>
			<cfif len(arguments.mediaWidth) gt 0>
				<cfset MediaDbObj.setMediaWidth(arguments.mediaWidth)><!---imageInfo.width--->
			</cfif>
			<cfif len(arguments.mediaSize) gt 0>
				<cfset MediaDbObj.setMediaSize(arguments.mediaSize)><!---UploadFileObj.filesize--->
			</cfif>
			<!--- Video captions and image cover --->
			<cfif len(arguments.mediaVideoCoverUrl) gt 0>
				<cfset MediaDbObj.setMediaVideoCoverUrl(arguments.mediaVideoCoverUrl)>
			</cfif>
			<cfif len(arguments.mediaVideoVttFileUrl) gt 0>
				<cfset MediaDbObj.setMediaVideoVttFileUrl(arguments.mediaVideoVttFileUrl)>
			</cfif>
			<cfif len(arguments.providerVideoId) gt 0>
				<cfset MediaDbObj.setProviderVideoId(arguments.providerVideoId)>
			</cfif>
			<cfset MediaDbObj.setDate(application.blog.blogNow())>

			<!--- Save the postId and commentId into the junction tables if they were supplied. --->

			<!--- Save the postId into the junction table when updating a post. --->
			<cfif arguments.enclosure and arguments.postId neq ''>
				<!--- Load the post entity --->
				<cfset PostDbObj = entityLoad("Post", { PostId = arguments.postId }, "true" )>
				<!--- If this is an enclosure, populate the enclosure column with the mediaId --->
				<!--- Note: this is a psuedo name. The actual column is Post.EnclosureMediaRef --->
				<cfset PostDbObj.setEnclosureMedia(MediaDbObj)>
				<!--- Last hero wins (applyLastHeroWins): a new picture or video takes the place of every other hero. --->
				<cfset applyLastHeroWins(PostDbObj, "media")>
			</cfif>

			<!--- Same enclosure handling for a page collection hero - no junction table, always exactly one. --->
			<cfif arguments.enclosure and len(arguments.pageCollectionId)>
				<cfset PageCollectionDbObj.setEnclosureMedia(MediaDbObj)>
				<cfset PageCollectionDbObj.setEnclosureMap(javaCast("null",""))>
				<cfset PageCollectionDbObj.setEnclosureCarousel(javaCast("null",""))>
			</cfif>

			<!--- Save the post object if this is an enclosure --->
			<cfif arguments.enclosure and arguments.postId neq ''>
				<cfset EntitySave(PostDbObj)>
			</cfif>
			<!--- Save the page collection object if this is an enclosure --->
			<cfif arguments.enclosure and len(arguments.pageCollectionId)>
				<cfset EntitySave(PageCollectionDbObj)>
			</cfif>
			<!--- Save the media entity. --->
			<cfset EntitySave(MediaDbObj)>

		</cftransaction>

		<!--- And return the MediaId --->
		<cfreturn MediaDbObj.getMediaId()>

	</cffunction>

	<!---********************************************************************************************************
		Media Helpers
	*********************************************************************************************************--->
				
	<cffunction name="getMediaTypeByVideoProvider" access="public" returnType="string" output="false"
			hint="Determines the media type record for a video provider (i.e. Vimeo or YouTube)">
		<cfargument name="provider" type="string" required="true" hint="Either Vimeo or youTube.">
		<cfargument name="returnType" type="string" default="mediaTypeStrId" required="false" hint="mediaTypeStrId, mediaType">
			
		<!--- Translate the provider into the string we have in the MediaType table --->
		<cfswitch expression="#arguments.provider#">
			<cfcase value="youtube">
				<cfset mediaTypeStrId = "youTube">
				<cfset mediaTypeId = "Video - YouTube URL">
			</cfcase>
			<cfcase value="vimeo">
				<cfset mediaTypeStrId = "vimeo">
				<cfset mediaTypeId = "Video - Vimeo URL">
			</cfcase>
		</cfswitch>
				
		<!--- Return it --->
		<cfswitch expression="#returnType#">
			<cfcase value="mediaTypeStrId">
				<cfreturn mediaTypeStrId>
			</cfcase>
			<cfcase value="mediaType">
				<cfreturn mediaType>
			</cfcase>
		</cfswitch>
			
	</cffunction>
			
	<cffunction name="getYouTubeVideoId" returnType="string" 
			hint="Function to get the YouTube ID. This should work for most URL's. Gregory Alexander modified an approach suggested by Ray Camden">
		<cfargument name="youTubeUrl" default="" required="yes">

		<!---Check to see if this is a short YouTube URL (http://youtu.be/f89niPP64Hg) --->
		<cfif listGetAt(arguments.youTubeUrl, 2, '/') eq 'youtu.be'>
			<cfset youTubeId = listLast(arguments.youTubeUrl, '/')>
		<cfelse>
			<cfset youTubeId = reReplaceNoCase(arguments.youTubeUrl, ".*?v=([a-z0-9\-_]+).*","\1")>
		</cfif>

		<cfreturn youTubeId>

	</cffunction>
			
	<cffunction name="getVimeoVideoId" returnType="string" 
			hint="Function to get the Vimeo ID. This should work for most URL's. This gets all of the numeric values in a string">
		<cfargument name="vimeoUrl" default="" required="yes">

		<cfset arrUrl = rematch("[\d]+",arguments.vimeoUrl)>

		<cfreturn arrUrl[1]>

	</cffunction>
			
	<!---******************************************************************************************************** 
		Map functions
	*********************************************************************************************************--->
			
	<cffunction name="getMapProviderIdByProviderStr" access="public" returnType="string" output="false"
			hint="Determines the MapProviderId by a provider (i.e. Bing or Google)">
		<cfargument name="provider" type="string" required="true" hint="Either Vimeo or youTube.">
			
		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				MapProviderId 
				)
			FROM MapProvider as MapProvider 
			WHERE 0=0
				AND MapProvider.MapProvider = <cfqueryparam value="#arguments.provider#">
		</cfquery>
		
		<cfreturn Data[1]["MapProviderId"]>
			
	</cffunction>
			
	<cffunction name="getMapRoutesByMapId" access="public" returnType="array" output="false"
			hint="Get's the routes for a given map id">
		<cfargument name="mapId" type="string" required="true" hint="Pass in the map id.">
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var Data = "">
		<cfset var MapDbObj = "">
			
		<!--- Load the map entity. We need to do this as using a cfqueryparam does not work when using values for a primary or a foriegn key. --->
		<cfset MapDbObj = entityLoadByPK("Map", arguments.mapId)>

		<!--- Get the routes --->
		<cfquery name="Data" dbtype="hql"> 
			SELECT new Map (
				MapRoute.MapRef.MapId as MapId,
				MapRoute.MapRef.MapProviderRef.MapProviderId as MapProviderId,
				MapRoute.MapRef.MapProviderRef.MapProvider as MapProvider,
				MapRoute.MapRouteId as MapRouteId,
				MapRoute.Location as Location,
				MapRoute.MapRef.Zoom as Zoom, 
				MapRoute.MapRef.OutlineMap as OutlineMap, 
				MapRoute.MapRef.HasMapRoutes as HasMapRoutes, 
				MapRoute.MapRef.CustomMarkerUrl as CustomMarkerUrl, 
				MapRoute.GeoCoordinates as GeoCoordinates,
				MapRoute.Latitude as Latitude,
				MapRoute.Longitude as Longitude,
				<!--- The camera positions are not available with routes --->
				'' as TopLeftLatitude,
				'' as TopLeftLongitude,
				'' as BottomRightLatitude,
				'' as BottomRightLongitude 
			)
			FROM MapRoute as MapRoute
			WHERE 
				MapRoute.MapRef = #MapDbObj.getMapId()#
		</cfquery>
			
		<cfreturn Data>
			
	</cffunction>
			
	<cffunction name="getMapByMapId" access="public" returnType="any" output="false"
			hint="Get's the map for a given map id">
		<cfargument name="mapId" type="string" required="true" hint="Pass in the map id.">
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var Data = "">
		<cfset var MapArray = "">
		<cfset var MapDbObj = "">
		<cfset var MapStruct = "">
		<cfset var i = "">
		<cfset var mapRow = "">
			
		<!--- Load the map entity. We need to do this as using a cfqueryparam does not work when using values for a primary or a foriegn key. --->
		<cfset MapDbObj = entityLoadByPK("Map", arguments.mapId)>
			
		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				Map.MapId as MapId,
				MapProviderRef.MapProvider as MapProvider,
				<!--- MapTypeRef.MapType as MapType, (this is causing errors after v4.13+--->
				'satellite_road_labels' as MapType,
				PostRef.PostId as PostId,
				Map.HasMapRoutes as HasMapRoutes,
				Map.MapName as MapName,
				Map.MapTitle as MapTitle,
				Map.Location as Location,
				Map.GeoCoordinates as GeoCoordinates,
				Map.Latitude as Latitude,
				Map.Longitude as Longitude,
				<!--- These properties may not be defined in the db. --->
				Map.TopLeftLatitude as TopLeftLatitude,
				Map.TopLeftLongitude as TopLeftLongitude,
				Map.BottomRightLatitude as BottomRightLatitude,
				Map.BottomRightLongitude as BottomRightLongitude,
				<!--- User defined properties --->
				Map.Zoom as Zoom,
				Map.OutlineMap as OutlineMap,
				Map.CustomMarkerUrl as CustomMarkerUrl
			)
			FROM Map as Map
			WHERE 0=0
				AND Map.MapId = #MapDbObj.getMapId()#
		</cfquery>
			
		<!--- **********************************************************************************************
			Create the MapStruct structure. This logic is similiar to the getPost function that returns an array of structures
		*************************************************************************************************--->

		<!--- Create the array that we will place the structure into. --->
		<cfset MapArray = arrayNew(1)>
			
		<!--- Create our final structure --->
		<cfif arrayLen(Data)>
			
			<!--- Loop through the data to set the vars. --->
			<cfloop from="1" to="#arrayLen(Data)#" index="i">
				
				<!--- Create a new struct --->
				<cfset MapStruct = structNew()>

				<!--- Set the values in the structure. --->
				<cfset mapRow = Data[i]>
				<cfset MapStruct["MapId"] = Data[i]["MapId"]>
				<cfset MapStruct["MapProvider"] = Data[i]["MapProvider"]>
				<cfset MapStruct["MapType"] = Data[i]["MapType"]>
				<cfset MapStruct["PostId"] = Data[i]["PostId"]>
				<cfset MapStruct["HasMapRoutes"] = Data[i]["HasMapRoutes"]>
				<cfset MapStruct["MapName"] = Data[i]["MapName"]>
				<cfset MapStruct["MapTitle"] = Data[i]["MapTitle"]>
				<cfset MapStruct["Location"] = Data[i]["Location"]>
				<cfset MapStruct["GeoCoordinates"] = Data[i]["GeoCoordinates"]>
				<!--- I did not store the latitude and longitude separately with Bing Maps as all it needed was a comma separated value that I stored in the GeoCoordinates column. However, Azure Maps does not always use the same geo coordinate strucuture, sometimes it wants 'longitude,latidude' and other cases uses 'latitude,longitude' so I am storing both in the database to make it easier to understand what is going on. If the latitude and longitude is not defined, get the values from the geo coordinates which is always stored as latitude, longitude. --->
				<cfif structKeyExists(mapRow, "Latitude")>
					<cfset MapStruct["Latitude"] = Data[i]["Latitude"]>
				<cfelse>
					<!--- The GeoCoordinates will be blank with map routes. Also guard against a GeoCoordinates value that's non-empty but doesn't actually have a first comma-separated part (eg. malformed/incomplete data) - len() alone doesn't catch that and listGetAt() throws if the position isn't there. --->
					<cfif listLen(Data[i]["GeoCoordinates"]) gte 1>
						<cfset MapStruct["Latitude"] = listGetAt(Data[i]["GeoCoordinates"],1)>
					<cfelse>
						<cfset MapStruct["Latitude"] = "">
					</cfif>
				</cfif>
				<cfif structKeyExists(mapRow, "Longitude")>
					<cfset MapStruct["Longitude"] = Data[i]["Longitude"]>
				<cfelse>
					<!--- The GeoCoordinates will be blank with map routes. Also guard against a GeoCoordinates value with no second comma-separated part (eg. malformed/incomplete data) - len() alone doesn't catch that and listGetAt() throws if the position isn't there. --->
					<cfif listLen(Data[i]["GeoCoordinates"]) gte 2>
						<cfset MapStruct["Longitude"] = listGetAt(Data[i]["GeoCoordinates"],2)>
					<cfelse>
						<cfset MapStruct["Longitude"] = "">
					</cfif>
				</cfif>
				<!--- The following columns may be null and I need to replace the null with empty strings. I introduced them with version 4 --->
				<cfif structKeyExists(mapRow, "TopLeftLatitude")>
					<cfset MapStruct["TopLeftLatitude"] = Data[i]["TopLeftLatitude"]>
				<cfelse>
					<cfset MapStruct["TopLeftLatitude"] = "">
				</cfif>
				<cfif structKeyExists(mapRow, "TopLeftLongitude")>
					<cfset MapStruct["TopLeftLongitude"] = Data[i]["TopLeftLongitude"]>
				<cfelse>
					<cfset MapStruct["TopLeftLongitude"] = "">
				</cfif>
				<cfif structKeyExists(mapRow, "BottomRightLatitude")>
					<cfset MapStruct["BottomRightLatitude"] = Data[i]["BottomRightLatitude"]>
				<cfelse>
					<cfset MapStruct["BottomRightLatitude"] = "">
				</cfif>
				<cfif structKeyExists(mapRow, "BottomRightLongitude")>
					<cfset MapStruct["BottomRightLongitude"] = Data[i]["BottomRightLongitude"]>
				<cfelse>
					<cfset MapStruct["BottomRightLongitude"] = "">
				</cfif>
				<!--- User defined properties --->
				<cfset MapStruct["Zoom"] = Data[i]["Zoom"]>
				<cfset MapStruct["OutlineMap"] = Data[i]["OutlineMap"]>
				<cfset MapStruct["CustomMarkerUrl"] = Data[i]["CustomMarkerUrl"]>
					
				<!--- Append the final structure inside of an array. --->
				<cfset arrayAppend(MapArray, MapStruct)>
					
			</cfloop><!---<cfloop from="1" to="#arrayLen(Data)#" index="i">--->
					
		</cfif><!---<cfif arrayLen(Data)>--->
			
		<cfreturn MapArray>
			
	</cffunction>
			
	<cffunction name="saveMap" access="public" returnType="string" output="false"
			hint="Saves a map into the database">
		
		<cfargument name="postId" type="string" required="false" default="" hint="Pass in the postId - mutually exclusive with pageCollectionId">
		<cfargument name="pageCollectionId" type="string" required="false" default="" hint="Pass in the pageCollectionId when this map is a Page Collection's hero enclosure instead of a Post's">
		<cfargument name="mapId" type="string" required="false" default="" hint="Pass in the mapId if present">
		<cfargument name="mapName" type="string" required="false" default="" hint="Not used in this version">
		<cfargument name="provider" type="string" required="false" default="Azure Maps" hint="Pass in the provider (Bing Maps is retired on June 2025).">
		<cfargument name="mapAddress" type="string" required="true" default="" hint="Pass in the location or address">
		<cfargument name="mapCoordinates" type="string" required="true" default="" hint="Pass in latitude and longitude separated by a comma">
		<cfargument name="latitude" type="string" required="true" default="" hint="Pass in latitude. Use with Azure maps">
		<cfargument name="longitude" type="string" required="true" default="" hint="Pass in the longitude. Used with Azure maps">
		<cfargument name="mapType" type="string" required="false" default="" hint="Pass in the mapType">
		<cfargument name="mapZoom" type="string" required="false" default="" hint="Pass in zoom level. It is a number between 1 and 19">
		<!--- Optional args --->
		<cfargument name="isEnclosure" type="string" required="false" default="" hint="We need to know if this map will be used for an enclosure or in the post body.">
		<cfargument name="outlineMap" type="boolean" required="false" default="false" hint="This is a boolean value">
		<cfargument name="customMarker" type="string" required="false" default="" hint="Pass in the URL of your custom marker, if any"> 
		
		<cftransaction>
			<!--- Get the provider. We are using Azure Maps right now --->
			<cfset ProviderDbObj = entityLoad("MapProvider", { MapProvider = 'Azure Maps' }, "true" )>
			<!--- And the map type. Our default is aerial --->
			<!--- MapType.MapProviderRef is a plain int column, not a relation, so filter on the provider's id. Passing the entity itself throws a ClassCastException. --->
			<cfset MapTypeDbObj = entityLoad("MapType", { MapType = arguments.mapType, MapProviderRef = ProviderDbObj.getMapProviderId() }, "true" )>
		
			<cfif arguments.mapId neq ''>
				<!--- Load the Map entity --->
				<cfset MapDbObj = entityLoadByPK("Map", arguments.mapId)>
			<cfelse>
				<!--- Create a new Map entity --->
				<cfset MapDbObj = entityNew("Map")>
			</cfif>
			<!--- Set the values --->
			<cfset MapDbObj.setMapProviderRef(ProviderDbObj)>
			<cfset MapDbObj.setMapTypeRef(MapTypeDbObj)>
			<cfset MapDbObj.setMapName(arguments.mapName)>
			<cfset MapDbObj.setZoom(arguments.mapZoom)>
			<cfset MapDbObj.setLocation(arguments.mapAddress)>
			<cfset MapDbObj.setGeoCoordinates(arguments.mapCoordinates)>
			<cfset MapDbObj.setLatitude(arguments.latitude)> 
			<cfset MapDbObj.setLongitude(arguments.longitude)>
			<cfset MapDbObj.setCustomMarkerUrl(arguments.customMarker)>
			<cfset MapDbObj.setOutlineMap(arguments.outlineMap)>
			<!--- Note: for routes, we don't  need the geocoordinates on the map --->
			<cfset MapDbObj.setDate(application.blog.blogNow())>

			<!--- Finally, save the MapId into the post table. --->
			<cfif arguments.postId neq ''>
				<!--- Load the post entity --->
				<cfset PostDbObj = entityLoad("Post", { PostId = arguments.postId }, "true" )>
				<!--- Save the PostRef --->
				<cfset MapDbObj.setPostRef(PostDbObj)>
				<!--- If this is an enclosure, remove the media enclosure and set the new map encosure with the map id --->
				<cfif arguments.isEnclosure>
					<!--- Set the enclosureMap. The actual column is Post.EnclosureMapRef. --->
					<cfset PostDbObj.setEnclosureMap(MapDbObj)>
					<!--- Last hero wins (applyLastHeroWins): a map takes the place of every other hero. --->
					<cfset applyLastHeroWins(PostDbObj, "map")>

					<!--- Save it --->
					<cfset EntitySave(PostDbObj)>
				</cfif>
			<cfelseif len(arguments.pageCollectionId)>
				<!--- Same handling for a page collection hero. --->
				<cfset PageCollectionDbObj = entityLoad("PageCollection", { PageCollectionId = arguments.pageCollectionId }, "true" )>
				<cfset MapDbObj.setPageCollectionRef(PageCollectionDbObj)>
				<cfif arguments.isEnclosure>
					<cfset PageCollectionDbObj.setEnclosureMap(MapDbObj)>
					<cfset PageCollectionDbObj.setEnclosureMedia(javaCast("null",""))>
					<cfset PageCollectionDbObj.setEnclosureCarousel(javaCast("null",""))>
					<cfset EntitySave(PageCollectionDbObj)>
				</cfif>
			</cfif>
			<!--- Save the map. --->
			<cfset EntitySave(MapDbObj)>
		</cftransaction>

		<!--- Return the mapId --->
		<cfreturn MapDbObj.getMapId()>

	</cffunction>
			
	<cffunction name="saveMapRoute" access="public" returnType="string" output="false"
			hint="Saves a map into the database">
		<cfargument name="mapId" type="string" required="false" default="" hint="Pass in the mapId if present">
		<cfargument name="mapRouteId" type="string" required="false" default="" hint="Pass in the mapRouteId if present">
		<cfargument name="postId" type="string" required="false" default="" hint="Pass in the postId - mutually exclusive with pageCollectionId">
		<cfargument name="pageCollectionId" type="string" required="false" default="" hint="Pass in the pageCollectionId when this map route is a Page Collection's hero enclosure instead of a Post's">
		<cfargument name="provider" type="string" required="true" default="Azure Maps" hint="Pass in the provider">
		<cfargument name="isEnclosure" type="boolean" required="true" default="true" hint="We need to determine if this is an enclosure in order to create the proper relationships in the database.">
		<cfargument name="locationGeoCoordinates" type="string" required="false" default="" hint="Pass in the address, and latitude and longitude separated by a comma. The locationGeoCoordinates should be a CF list object. The data should be formatted like so: address_geoCoordinates_address1_geoCoordinates1_address2_geoCoordinates2_ etc">
		<cfargument name="mapType" type="string" required="false" default="" hint="Pass in the map type (i.e. 'road'">
		<cfargument name="mapZoom" type="string" required="false" default="" hint="Pass in selected zoom">
		
		<cftransaction>
			<!--- Get the provider. We are using Azure Maps right now --->
			<cfset ProviderDbObj = entityLoad("MapProvider", { MapProvider = 'Azure Maps' }, "true" )>
			<!--- And the map type. This used to be a hard-coded entityLoadByPK("MapType", 11) ("our default is
			satellite_road_labels") - but MapType ids differ between installs, and on galaxieblog.org there is no id 11, so
			the lookup returned null and every route save failed with "variable [MAPTYPEDBOBJ] doesn't exist" (Lucee
			drops a variable set to null). Look it up the same way saveMap() does - by the style the map was saved with
			and the provider - then fall back to id 11, then to any type for this provider. --->
			<cfset MapTypeDbObj = "">
			<cfif len(arguments.mapType) and isObject(ProviderDbObj)>
				<cfset MapTypeDbObj = entityLoad("MapType", { MapType = arguments.mapType, MapProviderRef = ProviderDbObj.getMapProviderId() }, "true" )>
			</cfif>
			<cfif isNull(MapTypeDbObj) or not isObject(MapTypeDbObj)>
				<cfset MapTypeDbObj = entityLoadByPK("MapType", 11 )>
			</cfif>
			<cfif (isNull(MapTypeDbObj) or not isObject(MapTypeDbObj)) and isObject(ProviderDbObj)>
				<cfset providerMapTypes = entityLoad("MapType", { MapProviderRef = ProviderDbObj.getMapProviderId() })>
				<cfif arrayLen(providerMapTypes)>
					<cfset MapTypeDbObj = providerMapTypes[1]>
				</cfif>
			</cfif>
		
			<cfif arguments.mapId neq ''>
				<!--- Load the Map entity --->
				<cfset MapDbObj = entityLoadByPK("Map", arguments.mapId)>
				<!--- Load the MapRoute entity --->
				<cfset MapRouteDbObj = entityLoad("MapRoute", { MapRef = MapDbObj }, "false" )>
				<!--- And delete the map route records. According to my limited testing, is probably the most efficient way to delete bulk records. --->	
				<cfquery name="deleteMapRoutes" dbtype="hql">
					DELETE MapRoute
					WHERE MapRef = #MapDbObj.getMapId()#
				</cfquery>
			<cfelse>
				<!--- Create a new Map entity --->
				<cfset MapDbObj = entityNew("Map")>
			</cfif> 
			<!--- Set the values --->
			<cfset MapDbObj.setMapProviderRef(ProviderDbObj)>
			<!--- Only when a type was found above - a route still saves and draws without one. --->
			<cfif not isNull(MapTypeDbObj) and isObject(MapTypeDbObj)>
				<cfset MapDbObj.setMapTypeRef(MapTypeDbObj)>
			</cfif>
			<cfset MapDbObj.setHasMapRoutes(true)>

			<!--- location is derived from the map coordinate string --->
			<!--- Note: for routes, we don't need the geocoordinates on the map --->
			<cfset MapDbObj.setDate(application.blog.blogNow())>

			<!--- Save the the routes into the database --->
			<!--- Loop through our custom location geo coordinate object that was sent --->
			<cfloop from="1" to="#listLen(arguments.locationGeoCoordinates, ':')#" index="i">
				<!--- Extract the data from the list. --->
				<cfset geoLocObject = listGetAt(arguments.locationGeoCoordinates, i, ':')> 
				<cfset routeLocation = listGetAt(geoLocObject, 1, '_')>
				<cfset routeLatitude = listGetAt(geoLocObject, 2, '_')>
				<cfset routeLongitude = listGetAt(geoLocObject, 3, '_')>
				<!---<cfoutput>#routeLocation#<br/></cfoutput>--->
				<!--- If this is an enclosure, delete any previous map routes --->

				<cftransaction>
					<cfset MapRouteDbObj = entityNew("MapRoute")>
					<!---Debugging: 
					i:#i# locObject: #locObject# location: #location# latitude: #latitude# longitude: #longitude#<br/>
					--->
					<!--- Set the values --->
					<cfset MapRouteDbObj.setMapRef(MapDbObj)>
					<!--- Loop through the location geocoordinate list that was sent in. --->
					<cfset MapRouteDbObj.setLocation(routeLocation)>
					<cfset MapRouteDbObj.setGeoCoordinates(routeLatitude & ',' & routeLongitude)>
					<!--- Set the latitude and longitude for Azure Maps.  --->
					<cfset MapRouteDbObj.setLatitude(routeLatitude)>
					<cfset MapRouteDbObj.setLongitude(routeLongitude)>
					<cfset MapRouteDbObj.setDate(application.blog.blogNow())>
					<!--- Save it --->
					<cfset EntitySave(MapRouteDbObj)>
				</cftransaction>
			</cfloop>

			
			<!--- The route changed, so drop its cached thumbnail. Renderer rebuilds it on the next view. --->
			<cftry>
				<cfset staleThumbnailFolder = expandPath(application.baseUrl & "/enclosures/thumbnails/maps")>
				<cfif directoryExists(staleThumbnailFolder)><cfdirectory action="list" directory="#staleThumbnailFolder#" filter="map-#MapDbObj.getMapId()#*.png" name="staleThumbnails"><cfloop query="staleThumbnails"><cffile action="delete" file="#staleThumbnailFolder#/#staleThumbnails.name#"></cfloop></cfif>
				<cfcatch type="any"></cfcatch>
			</cftry>

			<!--- Finally, save the MapId into the post table. --->
			<cfif arguments.postId neq ''>
				<!--- Load the post entity --->
				<cfset PostDbObj = entityLoad("Post", { PostId = arguments.postId }, "true" )>
					
				<!--- Save the PostRef --->
				<cfset MapDbObj.setPostRef(PostDbObj)>
				<!--- If this is an enclosure, remove the media enclosure and set the new map encosure with the map id --->
				<cfif arguments.isEnclosure>
					<!--- Set the enclosureMap. The actual column is Post.EnclosureMapRef --->
					<cfset PostDbObj.setEnclosureMap(MapDbObj)>
					<!--- Last hero wins (applyLastHeroWins): a map takes the place of every other hero. --->
					<cfset applyLastHeroWins(PostDbObj, "map")>
				</cfif>
				<cfset EntitySave(PostDbObj)>
			<cfelseif len(arguments.pageCollectionId)>
				<!--- Same handling for a page collection hero. --->
				<cfset PageCollectionDbObj = entityLoad("PageCollection", { PageCollectionId = arguments.pageCollectionId }, "true" )>
				<cfset MapDbObj.setPageCollectionRef(PageCollectionDbObj)>
				<cfif arguments.isEnclosure>
					<cfset PageCollectionDbObj.setEnclosureMap(MapDbObj)>
					<cfset PageCollectionDbObj.setEnclosureMedia(javaCast("null",""))>
					<cfset PageCollectionDbObj.setEnclosureCarousel(javaCast("null",""))>
				</cfif>
				<cfset EntitySave(PageCollectionDbObj)>
			</cfif>
			<!--- Save the map. --->
			<cfset EntitySave(MapDbObj)>
		</cftransaction>

		<!--- Return the mapId --->
		<cfreturn MapDbObj.getMapId()>

	</cffunction>

	<!---****************************************************************************************************
		Carousel functions
	******************************************************************************************************--->
				
	<cffunction name="getCarousel" access="public" returnType="any" output="false"
			hint="Returns the carousel data for a given post">
		<cfargument name="carouselId" required="true">
		<cfargument name="itemIdList" type="string" required="false" default="" hint="Optional, comma-separated CarouselItemIds - when non-empty, only those items are returned (in the given order isn't guaranteed by SQL, callers that care re-sort client side). Added for the hero image pool feature, which shows a deterministic subset of a shared pool carousel rather than every item in it - every existing caller passes nothing and is unaffected.">
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var Data = "">

		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				Carousel.CarouselId as CarouselId,
				Carousel.CarouselName as CarouselName,
				Carousel.CarouselTitle as CarouselTitle,
				Carousel.CarouselEffect as CarouselEffect,
				Carousel.CarouselShader as CarouselShader,
				Carousel.CarouselTextShadow as CarouselTextShadow,
				Carousel.CarouselTextShadowColor as CarouselTextShadowColor,
				CarouselItem.CarouselItemId as CarouselItemId,
				CarouselItem.CarouselItemTitle as CarouselItemTitle,
				CarouselItem.CarouselItemTitleFontColor as CarouselItemTitleFontColor,
				CarouselItem.CarouselItemTitleFontSize as CarouselItemTitleFontSize,
				CarouselItem.CarouselItemBody as CarouselItemBody,
				CarouselItem.CarouselItemBodyFontColor as CarouselItemBodyFontColor,
				CarouselItem.CarouselItemBodyFontSize as CarouselItemBodyFontSize,
				CarouselItem.CarouselItemUrl as CarouselItemUrl,
				CarouselItem.MediaRef.MediaUrl as MediaUrl,
				CarouselItem.MediaRef.MediaThumbnailUrl as MediaThumbnailUrl,
				Font.FontId as FontId,
				Font.Font as Font
			)
			FROM
				Carousel as Carousel
				JOIN Carousel.CarouselItems as CarouselItem
				JOIN CarouselItem.CarouselItemTitleFontRef as Font
			WHERE Carousel.CarouselId = <cfqueryparam value="#arguments.carouselId#" cfsqltype="cf_sql_integer">
			<cfif len(arguments.itemIdList)>
				AND CarouselItem.CarouselItemId IN (<cfqueryparam value="#arguments.itemIdList#" cfsqltype="cf_sql_integer" list="true">)
			</cfif>
			<!--- Slides are saved in the order they were picked, so their ids are in that order. Without an ORDER BY, the
			database could return them in any order. --->
			ORDER BY CarouselItem.CarouselItemId
		</cfquery>

		<!--- Return the array. --->
		<cfreturn Data>

	</cffunction>

	<cffunction name="getHeroImagePoolCarouselId" access="public" returnType="string" output="false"
			hint="The blog-wide hero image pool's CarouselId (BlogOption.HeroImagePoolCarouselRef), or '' if no pool has been created yet - the admin UI creates it lazily on first use, so a fresh blog legitimately has none.">
		<cfset var Data = "">

		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				BlogOption.HeroImagePoolCarouselRef.CarouselId as CarouselId
			)
			FROM
				BlogOption as BlogOption
			WHERE BlogOption.BlogOptionId = 1
		</cfquery>

		<cfif arrayLen(Data) and len(Data[1]["CarouselId"])>
			<cfreturn Data[1]["CarouselId"]>
		<cfelse>
			<cfreturn "">
		</cfif>

	</cffunction>

								
	<!---******************************************************************************************************** 
		Related posts
	*********************************************************************************************************--->
						
	<cffunction name="saveRelatedPost" access="public" returnType="string" output="false"
			hint="Checks to see if both the post and related post exists, and if they don't , inserts a new relatedPost record. Use this if you have a one to one relationship between a post and a related post.">
		<cfargument name="postId" type="numeric" required="true" />
		<cfargument name="relatedPostId" type="string" required="true" hint="This can be either one or more related post id's"/>
		
		<!--- I put in a debugging carriage as the logic was getting obnoxious. Set output to true when debugging. --->
		<cfset debug = 0>
		
		<!--- Determine if the record exists --->
		<cfquery name="getRelatedPost" dbtype="hql">
			SELECT new Map (
				Post.PostId as PostId,
				RelatedPost.PostId as RelatedPostId
			)
			FROM Post as Post
			JOIN Post.RelatedPosts as RelatedPost
			WHERE Post.PostId = <cfqueryparam value="#arguments.postId#" cfsqltype="cf_sql_integer" maxlength="35" />
			AND RelatedPost.PostId = <cfqueryparam value="#arguments.relatedPostId#" cfsqltype="cf_sql_integer" maxlength="35" />
		</cfquery>
		<cfif debug>
			getRelatedPost: <cfdump var="#getRelatedPost#"><br/>
		</cfif>
		
		<cfif arrayLen(getRelatedPost)>
			<!--- Return the relatedPostId --->
			<cfset relatedPostId = getRelatedPost[1]["RelatedPostId"]>
		<cfelse>
			<cftransaction>
				<!--- Create a new related post entity. --->
				<cfset RelatedPostObj = entityNew("RelatedPost")>
				<!--- We need to use primitive datatypes to set the arguments since this is a link table with no relationships --->
				<cfset RelatedPostObj.setPostRef(arguments.postId)>
				<cfset RelatedPostObj.setRelatedPostRef(arguments.relatedPostId)>
				<cfset RelatedPostObj.setDate(blogNow())>
				<!--- Save it. --->
				<cfset entitySave(RelatedPostObj)>
				<cfset relatedPostId = RelatedPostObj.getRelatedPostId()>
			</cftransaction>
		</cfif>
		
		<cfreturn relatedPostId>
	
	</cffunction>

	<cffunction name="saveRelatedPosts" access="public" returnType="string" output="false"
			hint="Checks to see if there are any related posts to delete from the database, and then inserts new related posts if necessary. Send in the postId and one or more related post Id's. Note: this was designed to keep the current relatedPostId and to have one post and one or more relalated posts. It does not work if you have multiple posts sent in that are the same.">
		<cfargument name="postId" type="numeric" required="true" />
		<cfargument name="relatedPosts" type="string" required="true" hint="This can be either one or more related post id's"/>
		
		<!--- I put in a debugging carriage as the logic was getting obnoxious. Set output to true when debugging. --->
		<cfset debug = 0>
		<!--- Create a list of current posts found in the database. --->
		<cfparam name="local.currentRelatedPosts" type="string" default="">
		<!--- Create a var to hold the records that need to be deleted. --->
		<cfparam name="local.deleteRelatedPostList" type="string" default=""> 
		
		<!--- Load the Post entity for the given postId. We will need this later to perform inserts --->
		<cfset PostDbObj = entityLoadByPk("Post", arguments.postId)>
		<cfif debug>
			PostId: #arguments.postId# title: #PostDbObj.getTitle()#<br/>
		</cfif>
		
		<!--- **********************************************************************************************
		Are there related posts to delete?
		*************************************************************************************************--->
		
		<!--- Loop through the related posts and see if the current data matches what is in the list before we delete anything. The original logic deleted everything and reinserted what was in the arguments. I don't  want to do this as I would like to keep the key sequence somewhat relevant. --->
		
		<!--- Determine if this post Id exists in the related posts. This query will not return the postId if there is *not* a related post. --->
		<cfquery name="getRelatedPostId" dbtype="hql">
			SELECT new Map (
				RelatedPost.PostId as RelatedPostId
			)
			FROM Post as Post
			JOIN Post.RelatedPosts as RelatedPost
			WHERE Post.PostId = <cfqueryparam value="#arguments.postId#" cfsqltype="cf_sql_integer" maxlength="35" />
		</cfquery>
		<cfif debug>
			Current Related Posts Obj: <cfdump var="#getRelatedPostId#"><br/>
		</cfif>
		
		<!--- Create some lists to determine if we need to delete records from the db. --->
		<cfif arrayLen(getRelatedPostId)>
			
			<!--- Loop through the database records --->
			<cfloop from="1" to="#arrayLen(getRelatedPostId)#" index="i">
				<!--- Create a list of the current posts. --->
				<cfset currentRelatedPosts = listAppend(currentRelatedPosts, getRelatedPostId[i]["RelatedPostId"])>
			</cfloop>
			<cfif debug>
				Current Related Posts List: #currentRelatedPosts#<br/>
			</cfif>
				
			<!--- **********************************************************************************************
			Should we delete some of the current related posts?
			*************************************************************************************************--->
			<cfloop list="#currentRelatedPosts#" item="currentRelatedPost"> 
				<cfif debug>
					<cfoutput>
						currentRelatedPost: #currentRelatedPost#<br/>
						listFind(arguments.relatedPosts,currentRelatedPost): #listFind(arguments.relatedPosts,currentRelatedPost)#<br/>
					</cfoutput>
				</cfif>
				<!--- See if the related post is in the supplied arguments. If it was not found, delete it. --->
				<cfif listFind(arguments.relatedPosts,currentRelatedPost) eq 0>
					<!--- Create a list of related posts to delete. --->
					<cfset deleteRelatedPostList = listAppend(deleteRelatedPostList, currentRelatedPost)>
				</cfif>
			</cfloop>
			<cfif debug>
				Delete Related Post List: <cfdump var="#deleteRelatedPostList#"><br/>
			</cfif>
		</cfif><!---<cfif arrayLen(getRelatedPostId)>--->
			
		<cfif len(deleteRelatedPostList)>
			<!--- Delete any records that are not in the supplied related post list if they were found. --->
			<cfquery name="deleteRelatedPosts" dbtype="hql">
				DELETE FROM RelatedPost
				WHERE PostRef IN (#deleteRelatedPostList#)
			</cfquery>
		</cfif>
			
		<!--- **********************************************************************************************
		Are there new related posts to insert?
		*************************************************************************************************--->
		<cfif debug>	
			<cfoutput>relatedPosts: #arguments.relatedPosts# currentRelatedPosts: #currentRelatedPosts#</cfoutput><br/>
		</cfif>
		
		<!--- Now, we need to go the other way and see if new related posts should be inserted into the db. --->
		<cfloop list="#arguments.relatedPosts#" index="relatedPost">
			
			<!--- Note: the relatedPost can't be paramaritized using a cfqueryparam here so I am setting a cfparam instead. --->
			<cfparam name="local.relatedPost" type="integer" default="#relatedPost#">
				
			<cfif debug>
				listFind(currentRelatedPosts, relatedPost): <cfoutput>#listFind(currentRelatedPosts, relatedPost)#</cfoutput><br/>
			</cfif>
				
			<!--- If it does not exist, insert the new related post. --->
			<cfif listFind(currentRelatedPosts, relatedPost) eq 0>
				<cfif debug>
					relatedPostNotFound for <cfoutput>#relatedPost#</cfoutput><br/>
				</cfif>
				<cftransaction>
					<!--- Get the Post object for the *related post*. Note: this is a manually built link table with no defined relationships (ie. one-to-one, many-to-many etc) as it is assumed that the relationship will automatically be a many-to-many. Since there is no defined relationships, we can't use objects here to populate the columns. Instead, we need to use primitive datatypes, in this case, and integer. --->

					<!--- Create a new related post entity. --->
					<cfset RelatedPostObj = entityNew("RelatedPost")>
					<!--- We need to use primitive datatypes to set the arguments since this is a link table with no relationships --->
					<cfset RelatedPostObj.setPostRef(arguments.postId)>
					<cfset RelatedPostObj.setRelatedPostRef(relatedPost)>
					<cfset RelatedPostObj.setDate(blogNow())>
					<!--- Save it. --->
					<cfset entitySave(RelatedPostObj)>
				</cftransaction>
			</cfif><!---<cfif listFind(currentRelatedPosts, relatedPost) eq 0>--->
					
		</cfloop><!---<cfloop list="#arguments.relatedPosts#" index="relatedPost">--->

	</cffunction>
						
	<!---******************************************************************************************************** 
		JSON LD
	*********************************************************************************************************--->
	
	<cffunction name="cleanJsonLd" access="public" returnType="string" output="false" 
			hint="Cleans a JSON LD string by removing the HTML that we use to prettify the string.">
		<cfargument name="jsonLd" type="string" required="true" default="">
			
		<!--- We need to clean up the html and other special characters from the json ---> 
		<!--- Remove non breaking spaces --->
		<cfset jsonLd = replaceNoCase(jsonLd, '&nbsp;', '', "all")>
		<!--- Remove page breaks --->
		<cfset jsonLd = replaceNoCase(jsonLd, '<br/>', '', "all")>
		<cfset jsonLd = replaceNoCase(jsonLd, '<br>', '', "all")>
		<!--- And replace the HTML colons that we use when prettifying the string. --->
		<cfset jsonLd = replaceNoCase(arguments.jsonLd, '&##58;', ':', 'all')>
			
		<cfreturn jsonLd>
			
	</cffunction>
						
	<cffunction name="saveJsonLd" access="public" returnType="boolean" output="false" hint="Saves a JSON LD in the Post.JsonLd column.">
		<cfargument name="postId" type="string" required="true" default="">
		<cfargument name="jsonLd" type="string" required="true" default="">
			
		<cftransaction>
			<!--- Load the post entity --->
			<cfset PostDbObj = entityLoadByPk("Post", arguments.postId)>

			<!--- Create a new related post entity. --->
			<cfset PostDbObj.setJsonLd(jsonLd)>
			<cfset PostDbObj.setDate(blogNow())>
			<!--- Save it. --->
			<cfset entitySave(PostDbObj)>
		</cftransaction>
				
		<cfreturn true>
			

	</cffunction>
						
	<!---******************************************************************************************************** 
		Users
	*********************************************************************************************************--->
			
	<cffunction name="getUser" access="public" returnType="array" output="false" hint="Returns a HQL query object for  users.">
		<cfargument name="userName" type="string" required="false" default="">
		<cfargument name="userId" type="string" required="false" default="">
		<cfargument name="userToken" type="string" required="false" default="">
		<cfargument name="firstName" type="string" required="false" default="">
		<cfargument name="lastName" type="string" required="false" default="">
		<cfargument name="email" type="string" required="false" default="">
		<cfargument name="active" type="boolean" required="false" default="true">
		<cfargument name="includeSecurityCredentials" type="boolean" required="false" default="true">
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var UserArray = "">
		<cfset var i = "">
		<cfset var userRow = "">
			
		<cfset var Data = "[]">
			
		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				User.UserId as UserId,
				User.UserName as UserName,
				User.UserToken as UserToken,
				User.FirstName as FirstName,
				User.LastName as LastName,
				User.FullName as FullName,
				User.DisplayName as DisplayName,
				User.Email as Email,
				User.DisplayEmailOnBio as DisplayEmailOnBio,
				User.Biography as Biography,
				User.ProfilePicture as ProfilePicture,
				User.Website as Website,
				User.LinkedInUrl as LinkedInUrl,
				User.FacebookUrl as FacebookUrl,
				User.TwitterUrl as TwitterUrl,

				User.InstagramUrl as InstagramUrl
			<cfif arguments.includeSecurityCredentials>
				,User.Password as Password,
				User.SecurityAnswer1 as SecurityAnswer1,
				User.SecurityAnswer2 as SecurityAnswer2,
				User.SecurityAnswer3 as SecurityAnswer3
			</cfif>
			)
			FROM 
				Users as User
			WHERE 0=0
			<cfif arguments.userId neq ''>
				AND UserId = <cfqueryparam value="#arguments.userId#" cfsqltype="cf_sql_integer">
			</cfif>
			<cfif arguments.userToken neq ''>
				AND UserToken = <cfqueryparam value="#arguments.userToken#" cfsqltype="cf_sql_varchar">
			</cfif>
			<cfif arguments.userName neq ''>
				AND UserName = <cfqueryparam value="#arguments.userName#" cfsqltype="cf_sql_varchar" maxlength="35">
			</cfif>
			<cfif arguments.firstName neq ''>
				AND FirstName = <cfqueryparam value="#arguments.firstName#" cfsqltype="cf_sql_varchar" maxlength="50">
			</cfif>
			<cfif arguments.lastName neq ''>
				AND LastName = <cfqueryparam value="#arguments.lastName#" cfsqltype="cf_sql_varchar" maxlength="50">
			</cfif>
			<cfif arguments.email neq ''>
				AND Email = <cfqueryparam value="#arguments.email#" cfsqltype="cf_sql_varchar" maxlength="50">
			</cfif>
			<cfif arguments.active>
				AND Active = <cfqueryparam value="#arguments.active#" cfsqltype="cf_sql_bit">
			</cfif>
				AND Active = <cfqueryparam cfsqltype="cf_sql_bit" value="1">
				AND BlogRef = #application.BlogDbObj.getBlogId()#
		</cfquery>
				
		<!--- **********************************************************************************************
			Create the UserStruct structure
		*************************************************************************************************--->
			
		<!--- Create the array that we will place the structure into. --->
		<cfset UserArray = arrayNew(1)>
	
		<cfif arrayLen(Data)>
				
			<!--- Loop through the data again to set the vars if they are null. Note: this should only have one row --->		
			<cfloop from="1" to="#arrayLen(Data)#" index="i">

				<!--- Set the values in the structure. --->
				<cfset userRow = Data[i]>

				<!--- These variables are optional and may not be present. --->
				<cfif not structKeyExists(userRow, "DisplayEmailOnBio")>
					<cfset Data[i]["DisplayEmailOnBio"] = "false">	
				</cfif>
				<cfif not structKeyExists(userRow, "Biography")>
					<cfset Data[i]["Biography"] = "">	
				</cfif>
				<cfif not structKeyExists(userRow, "ProfilePicture")>
					<cfset Data[i]["ProfilePicture"] = "">	
				</cfif>
				<cfif not structKeyExists(userRow, "LinkedInUrl")>
					<cfset Data[i]["LinkedInUrl"] = "">	
				</cfif>
				<cfif not structKeyExists(userRow, "FacebookUrl")>
					<cfset Data[i]["FacebookUrl"] = "">
				</cfif>
				<cfif not structKeyExists(userRow, "TwitterUrl")>
					<cfset Data[i]["TwitterUrl"] = "">
				</cfif>
				<cfif not structKeyExists(userRow, "InstagramUrl")>
					<cfset Data[i]["InstagramUrl"] = "">
				</cfif>
			</cfloop>
					
		</cfif><!---<cfif arrayLen(Data)>--->

		<cfreturn Data>
		
	</cffunction>
					
	<cffunction name="getBlogOwner" access="public" returnType="array" output="false" 
			hint="Returns the user information for the blog owner">
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var blogOwner = "">
		<cfset var ownerName = trim(application.blogOwner ?: "")>
		<!--- No owner kept yet (a new blog starts before the installer writes the user name): read it now (2026-10-25). --->
		<cfif not len(ownerName) and structKeyExists(application, "blogIniPath")>
			<cftry>
				<cfset ownerName = trim(getProfileString(application.blogIniPath, "default", "username"))>
				<cfif len(ownerName)><cfset application.blogOwner = ownerName></cfif>
				<cfcatch type="any"></cfcatch>
			</cftry>
		</cfif>
		<cfif len(ownerName)>
			<cfset blogOwner = this.getUser(userName=ownerName)>
		</cfif>
		<!--- Nobody by that name: the first user is the owner (the installer makes the first account). --->
		<cfif not isArray(blogOwner) or not arrayLen(blogOwner)>
			<cfset blogOwner = this.getUser()>
			<cfif arrayLen(blogOwner) gt 1>
				<cfset arraySort(blogOwner, function (a, b) { return val(a["UserId"]) - val(b["UserId"]); })>
				<cfset blogOwner = [ blogOwner[1] ]>
			</cfif>
		</cfif>
		<cfreturn blogOwner>
	</cffunction>
				
	<cffunction name="getUsers" access="public" returnType="array" output="false" 
			hint="Returns users for a blog.">
		<cfargument name="firstName" type="string" required="false" default="">
		<cfargument name="lastName" type="string" required="false" default="">
		<cfargument name="email" type="string" required="false" default="">
		
		
		<cfset var Data = "[]">

		<!--- Note: ambiguous columns will not show up in the error message. Instead, you will see an 'org.hibernate.hql.internal.ast.QuerySyntaxException: unexpected token:' error. --->
		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				User.UserId as UserId,
				User.UserToken as UserToken,
				User.UserName as UserName,
				User.FirstName as FirstName,
				User.LastName as LastName,
				User.FullName as FullName,
				User.DisplayName as DisplayName,
				User.Email as Email,
				User.Biography as Biography,
				User.DisplayEmailOnBio as DisplayEmailOnBio,
				User.Website as Website,
				User.LinkedInUrl as LinkedInUrl,
				User.FacebookUrl as FacebookUrl,
				User.LinkedInUrl as LinkedInUrl,
				User.InstagramUrl as InstagramUrl
			)
			FROM 
				Users as User
			WHERE 0=0
			<cfif arguments.firstName neq ''>
				AND FirstName LIKE <cfqueryparam value="%#arguments.firstName#%" cfsqltype="cf_sql_varchar" maxlength="50">
			</cfif>
			<cfif arguments.lastName neq ''>
				AND LastName LIKE <cfqueryparam value="%#arguments.lastName#%" cfsqltype="cf_sql_varchar" maxlength="50">
			</cfif>
			<cfif arguments.email neq ''>
				AND Email LIKE <cfqueryparam value="%#arguments.email#%" cfsqltype="cf_sql_varchar" maxlength="50">
			</cfif>
				AND Active = <cfqueryparam value="1">
				AND BlogRef = #application.BlogDbObj.getBlogId()#
			<!--- In name order (11-02): there was no order before. --->
			ORDER BY User.FullName
		</cfquery>

		<cfreturn Data>
	</cffunction>
			
	<cffunction name="getUserAsStruct" access="public" returnType="struct" output="false" 
			hint="Returns a user struct for a blog.">
		<cfargument name="userName" type="string" required="true">
		<cfset var Data = "[]">
		<cfset var userStruct = structNew()>
			
		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				UserName as UserName,
				Password as Password,
				FullName as FullName
			)
			FROM Users
			WHERE 
				UserName = <cfqueryparam value="#arguments.username#" cfsqltype="cf_sql_varchar" maxlength="35">
				AND Active = <cfqueryparam cfsqltype="cf_sql_bit" value="1">
				AND BlogRef = #application.BlogDbObj.getBlogId()#
		</cfquery>
			
		<!--- Create our struct--->
		<cfif arrayLen(Data)>
			<cfset userStruct.UserName = Data[1]["UserName"]>
			<cfset userStruct.Password = Data[1]["Password"]>
			<cfset userStruct.FullName = Data[1]["FullName"]>
		<cfelse>
			<cfthrow message="Unknown user #arguments.username# for blog.">
		</cfif>

		<cfreturn userStruct>
		
	</cffunction>
		
	<cffunction name="getUserIdByUserName" access="public" returnType="numeric" output="false"
			hint="Get userId by the username. Will return a 0 if nothing was found.">
		<cfargument name="userName" type="string" required="true">
			
		<!--- Get the user Id. We have multiple user entities to load and it is more efficient to load them by the Id --->
		<cfquery name="Data" dbtype="hql" ormoptions="#{maxresults=1}#">		
			SELECT new Map (
				UserId as UserId)
			FROM Users as Users 
			WHERE UserName = <cfqueryparam value="#arguments.userName#">
			AND Active = <cfqueryparam cfsqltype="cf_sql_bit" value="1">
		</cfquery>
			
		<cfif arrayLen(Data)>
			<cfset userId = Data[1]["UserId"]>
		<cfelse>
			<cfset userId = 0>
		</cfif>
		
		<!--- Return it --->
		<cfreturn userId>

	</cffunction>

	<cffunction name="getUserByName" access="public" returnType="string" output="false"
			hint="Get username based on encoded name.">
		<cfargument name="name" type="string" required="true">
			
		<cfset var Data = "[]">
		<cfset var userName = ''>
			
		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				UserName as UserName
			)

			FROM Users
			WHERE 
				FullName = <cfqueryparam cfsqltype="cf_sql_varchar" value="#replace(arguments.name,"_"," ","all")#" maxlength="50">
				AND Active = <cfqueryparam cfsqltype="cf_sql_bit" value="1">
				AND BlogRef = #application.BlogDbObj.getBlogId()#
		</cfquery>
			
		<cfif arrayLen(Data)>
			<cfset userName = Data[1]["UserName"]>
		</cfif>
		
		<cfreturn userName>

	</cffunction>
			
	<cffunction name="getNameForUser" access="public" returnType="string" output="false"
			hint="Returns the full name of a user.">
		<cfargument name="username" type="string" required="true" />
		<cfset var Data = "[]" />

		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				User.FullName as FullName
			)
			FROM Users as User 
			WHERE User.UserName = <cfqueryparam cfsqltype="cf_sql_varchar" value="admin">
			AND Active = <cfqueryparam cfsqltype="cf_sql_bit" value="1">
		</cfquery>

		<cfreturn Data[1]["FullName"]>
	</cffunction>
			
	<cffunction name="getCurrentUserNameList" access="public" returnType="string" output="false" 
			hint="Gets all user names for validation to ensure that the assigned roles are unique.">
			
		<!--- Get all user names for validation. We will use client side logic (and server side) to ensure that the assigned roles are unique. --->
		<cfset currentUserNames = getUsers()>
		<cfparam name="local.currentUserNameList" default="">

		<cfif arrayLen(currentUserNames)>
			<!--- Loop through the array and get the user names --->
			<cfloop from="1" to="#arrayLen(currentUserNames)#" index="i">
				<cfif i lt arrayLen(currentUserNames)>
					<cfset currentUserNameList = currentUserNameList & currentUserNames[i]["UserName"] & ",">
				<cfelse>
					<cfset currentUserNameList = currentUserNameList & currentUserNames[i]["UserName"]>
				</cfif>
			</cfloop>
		</cfif><!---<cfif arrayLen(currentUserNames)>--->
		
		<!--- Return it --->
		<cfreturn currentUserNameList>
			
	</cffunction>
					
	<cffunction name="getUserLoginHistory" access="public" returnType="array" output="false"
			hint="Returns the users login history with IP addresses and the user agent.">
		<cfargument name="userName" type="string" required="true" />
		<cfargument name="ipAddress" required="no" default="">
		<cfargument name="userAgent" required="no" default="">
		<cfargument name="loginDate" required="no" default="">
		
		<cfset var Data = "[]" />

		<cfset UserDbObj = entityLoad("Users", { UserName = arguments.userName }, "true" )>
		<!--- There are no logins if the user does not exist --->
		<cfif isNull(UserDbObj)>
			<cfreturn []>
		</cfif>
		
		<!--- Note: we need to specify the IpAddress table using an alias (IpAddress.IpAddress) to ensure that we will not get the IP address object stored in the Users table if I load the Users entity. --->
		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				AdminLogId as AdminLogId,
				UserRef.UserId as UserId,
				UserRef.FullName as FullName,
				IpAddressRef.IpAddressId as IpAddressId,
				IpAddressRef.IpAddress as IpAddress,
				HttpUserAgentRef.HttpUserAgentId as HttpUserAgentIdId,
				HttpUserAgentRef.HttpUserAgent as HttpUserAgent,
				AdminLog.Date as Date
			)
			FROM   AdminLog as AdminLog
			WHERE 0=0
				AND UserRef.UserId = #UserDbObj.getUserId()#
			<cfif arguments.ipAddress neq ''>
				AND IpAddressRef.IpAddress = <cfqueryparam value="#arguments.ipAddress#" cfsqltype="varchar">
			</cfif>
			<cfif arguments.userAgent neq ''>
				AND HttpUserAgentRef.HttpUserAgent = <cfqueryparam value="#arguments.userAgent#" cfsqltype="varchar">
			</cfif>
			<cfif arguments.loginDate neq ''>
				AND AdminLog.Date = <cfqueryparam value="#arguments.loginDate#" cfsqltype="timestamp">
			</cfif>
			ORDER BY AdminLog.Date DESC
		</cfquery>

		<cfreturn Data>
			
	</cffunction>
			
	<cffunction name="addUser" access="public" returnType="void" output="false" hint="Adds a user.">
		<cfargument name="username" type="string" required="true">
		<cfargument name="name" type="string" required="true">
		<cfargument name="password" type="string" required="true">
		
		<cfset var q = "">
		<cfset var salt = application.blog.generateSalt()>
		<cfset var uuid = createUUID()>

		<cflock name="blogcfc.adduser" type="exclusive" timeout="60">
			
			<cfquery name="Data" dbtype="hql">
				SELECT new Map (
					UserName as UserName
				)
				FROM Users
				WHERE 
					UserName = <cfqueryparam cfsqltype="cf_sql_varchar" value="#arguments.username#" maxlength="50">
					AND Active = <cfqueryparam cfsqltype="cf_sql_bit" value="1">
					AND BlogRef = #application.BlogDbObj.getBlogId()#
			</cfquery>

			<cfif arrayLen(Data) gt 0>
				<cfset variables.utils.throw("#arguments.name# already exists as a user.")>
			<cfelse><!---<cfif arrayLen(Data) gt 0>--->
				<!--- Wrap the ORM code with a transaction. --->
				<cftransaction>
					<!--- Create a new entity. --->
					<cfset UserDbObj = entityNew("Users")>
					<!--- Use the entity objects to set the data. --->
					<cfset UserDbObj.setBlogRef(blogRef)>
					<cfset UserDbObj.setUserToken(uuid)>
					<cfset UserDbObj.setFirstName("")>
					<cfset UserDbObj.setLastName("")>
					<cfset UserDbObj.setFullName(arguments.name)>	
					<cfset UserDbObj.setEmail(blogEmail)>
					<cfset UserDbObj.setDisplayEmailOnBio(false)>
					<cfset UserDbObj.setProfilePicture("")>
					<cfset UserDbObj.setBiography("")>
					<cfset UserDbObj.setWebsite("")>
					<cfset UserDbObj.setLinkedInUrl("")>
					<cfset UserDbObj.setFacebookUrl("")>
					<cfset UserDbObj.setInstagramUrl("")>
					<cfset UserDbObj.setUserName(arguments.username)>
					<cfset UserDbObj.setPassword(#hash(salt & arguments.password, instance.hashalgorithm)#)>
					<cfset UserDbObj.setSalt(salt)>

					<cfset UserDbObj.setActive(true)>
					<cfset UserDbObj.setDate(blogNow())>
					<!--- Save it --->
					<cfset EntitySave(UserDbObj)>
				</cftransaction>
			</cfif><!---<cfif arrayLen(Data) gt 0>--->

		</cflock>

	</cffunction>

	<cffunction name="saveUser" access="public" returnType="any" output="false"
			hint="Saves a user. This is used when adding or updating a user.">
		<cfargument name="action" type="string" required="true" hint="This will be update, updateProfile or insert">
		<cfargument name="currentUser" type="string" required="true">	
		<cfargument name="firstName" type="string" required="true">
		<cfargument name="lastName" type="string" required="true">
		<cfargument name="displayName" type="string" required="true">
		<cfargument name="email" type="string" required="true">
		<cfargument name="displayEmail" type="string" required="false">
		<cfargument name="biography" type="string" required="false" default="">
		<cfargument name="profilePicture" type="string" required="false">
		<cfargument name="website" type="string" required="false">
		<cfargument name="facebookUrl" type="string" required="false">
		<cfargument name="linkedInUrl" type="string" required="false">
		<cfargument name="instagramUrl" type="string" required="false">
		<cfargument name="twitterUrl" type="string" required="false">
		<cfargument name="userName" type="string" required="true">
		<cfargument name="password" type="string" default="" required="false">
		<cfargument name="confirmedPasword" type="string" default="" required="false">
		<cfargument name="securityAnswer1" type="string" default="" required="false">
		<cfargument name="securityAnswer2" type="string" default="" required="false">
		<cfargument name="securityAnswer3" type="string" default="" required="false">
		<cfargument name="notify" type="string" default="false" required="false">
		<cfargument name="roleId" type="string"  default="" required="false">
		<cfargument name="newRole" type="string" default="" required="false">
		<cfargument name="newRoleDesc" type="string"  default="" required="false">
		<cfargument name="capabilities" type="string" default="" required="false">
		
		<cfset var salt = application.blog.generateSalt()>
		<cfset var uuid = createUUID()>
			
		<!--- Use a transaction --->
		<cftransaction>
			<!--- ******************** Save the user ******************** --->
			<!--- Load the blog table and get the first record (there only should be one record at this time). This will pass back an object with the value of the blogId. This is needed as the setBlogRef is a foreign key and for some odd reason ColdFusion or Hybernate must have an object passed as a reference instead of a hardcoded value. --->
			<cfset BlogDbObj = entityLoadByPK("Blog", application.BlogDbObj.getBlogId())>
				
			<!--- Get the userId and current password. We will only update the password if it has been changed --->
			<cfquery name="getUserIdAndPassword" dbtype="hql">
				SELECT new Map ( 
					UserId as UserId,
					Password as Password
				)
				FROM Users 
				WHERE UserName = <cfqueryparam value="#userName#">
				AND Active = <cfqueryparam cfsqltype="cf_sql_bit" value="1">
			</cfquery>
			<!---<cfdump var="#getUserIdAndPassword#" label="getUserId">--->
				
			<!--- Load the entity. --->
			<cfif arrayLen(getUserIdAndPassword)>
				<!--- Load the entity by the username --->
				<cfset UserDbObj = entityLoadByPk("Users", getUserIdAndPassword[1]["UserId"])>
				<cfset currentHashedPassword = getUserIdAndPassword[1]["Password"]>
			<cfelse>
				<!--- Create a new entity --->
				<cfset UserDbObj = entityNew("Users")>
				<cfset currentHashedPassword = "">
			</cfif>
			<!--- Use the entity objects to set the data. --->
			<cfset UserDbObj.setBlogRef(BlogDbObj)>
			<!--- Create the UUID for new records. --->
			<cfif not arrayLen(getUserIdAndPassword)>
				<cfset UserDbObj.setUserToken(uuid)>
			</cfif>
			<cfset UserDbObj.setFirstName(arguments.firstName)>
			<cfset UserDbObj.setLastName(arguments.lastName)>
			<cfset UserDbObj.setDisplayName(arguments.displayName)>
			<cfset UserDbObj.setFullName("#arguments.firstName# #arguments.lastName#")>
			<cfset UserDbObj.setEmail(arguments.email)>
			<cfset UserDbObj.setDisplayEmailOnBio(arguments.displayEmail)>
			<cfset UserDbObj.setProfilePicture(arguments.profilePicture)>
			<!--- Sanitize on save (not just on display) so every place the biography is later shown - the admin edit view and the author bio at the end of their posts - gets clean content. Uses the JSoup wrapper, which degrades gracefully to plain text on Lucee (JSoup's clean() isn't supported there) rather than trying to selectively allow tags on both engines. --->
			<cfset UserDbObj.setBiography(sanitizeString(arguments.biography))>
			<cfset UserDbObj.setWebsite(arguments.website)>
			<cfset UserDbObj.setLinkedInUrl(arguments.linkedInUrl)>
			<cfset UserDbObj.setFacebookUrl(arguments.facebookUrl)>
			<cfset UserDbObj.setInstagramUrl(arguments.instagramUrl)>
			<cfset UserDbObj.setTwitterUrl(arguments.twitterUrl)>
			<cfset UserDbObj.setUserName(arguments.username)>
			<!--- We are only updating the password if it has been changed. Also, the confirmedPassword will only be sent when the password is being changed. --->
			<cfif len(arguments.password) and arguments.password neq currentHashedPassword>
				<cfset UserDbObj.setPassword(#hash(salt & arguments.password, instance.hashalgorithm)#)>
				<cfset UserDbObj.setSalt(salt)>
			</cfif>
			<cfif len(arguments.securityAnswer1) and len(securityAnswer2) and len(securityAnswer3)>
				<cfset UserDbObj.setSecurityAnswer1(arguments.securityAnswer1)>
				<cfset UserDbObj.setSecurityAnswer2(arguments.securityAnswer2)>
				<cfset UserDbObj.setSecurityAnswer3(arguments.securityAnswer3)>
			</cfif>
			<!--- The notify argument will only be true when an admin is creating a new user account and has clicked the notify user checkbox. --->
			<cfif arguments.action eq 'insert' and arguments.notify>
				<cfset UserDbObj.setChangePasswordOnLogin(true)>
			</cfif>
			<!--- The new user is updating their profile. Change the on next login to false. --->
			<cfif action neq 'updateProfile'>
				<cfset UserDbObj.setChangePasswordOnLogin(false)>
			</cfif>
			<cfset UserDbObj.setLastLogin(javaCast("null", ""))><!--- No date yet: null. BoxLang's ORM can't store "" in a date column (2026-11-01). --->
			<cfset UserDbObj.setActive(true)>
			<cfset UserDbObj.setDate(blogNow())>
				
			<!--- Roles are not updated when updating your own profile --->
			<cfif action eq 'update'>
				
				<!--- ******************** Save the role ******************** --->

				<!--- Instantiate the Role entity. its an existing role that needs to be editted if the newRole arg was not sent in and is an emtpy string --->
				<cfif arguments.newRole eq ''>
					<!--- Load the role object. --->
					<cfset RoleDbObj = entityLoadByPK("Role", arguments.roleId)>
					<!--- We don't  need to save anything. We just need to instantiate the role entity --->
				<cfelse>
					<!--- Set a role uuid --->
					<cfset roleUuid = createUUID()>

					<!--- Create a new Role entity and save the data --->
					<cfset RoleDbObj = entityNew("Role")>
					<!--- Save it --->
					<cfset RoleDbObj.setBlogRef(BlogDbObj)>
					<cfset RoleDbObj.setRoleUuid(roleUuid)>
					<cfset RoleDbObj.setRoleName(arguments.newRole)>
					<cfset RoleDbObj.setDescription(arguments.newRoleDesc)>
					<cfset RoleDbObj.setDate(blogNow())>
				</cfif>

				<!--- ******************** Save the user role ******************** --->

				<!--- Does the user role exist? --->
				<cfset getUserRole = getUserBlogRoles(arguments.roleId)>
				<cfif arrayLen(getUserRole)>
					<!--- Load the user role object with the users and role objects as filters. --->
					<cfset UserRoleDbObj = entityLoadByPK("UserRole", arguments.roleId)>
				<cfelse>
					<!--- Create a new entity --->
					<cfset UserRoleDbObj = entityNew("UserRole")>
				</cfif>
				<cfset UserRoleDbObj.setBlogRef(BlogDbObj)>
				<cfset UserRoleDbObj.setRoleRef(RoleDbObj)>
				<cfset UserRoleDbObj.setUserRef(UserDbObj)>
				<cfset UserRoleDbObj.setDate(blogNow())>

				<!--- ******************** Save capabilities ******************** --->

				<!--- The capabilities only need to be stored when a new role was made. The client side will create a prompt for a new role when the default capabilities for an existing role changed. --->
				<cfif arguments.newRole neq ''>
					<!--- Loop through the passed in capabilities and populate the db --->
					<cfloop list="#arguments.capabilities#" index="i">
						<!--- Create a new role capability entity --->
						<cfset RoleCapabilityDbObj = entityNew("RoleCapability")>
						<!--- Load the capability entity (the user can't create new capabilities) --->
						<cfset CapabilityDbObj = entityLoadByPK("Capability", i)>
						<!--- Populate it --->
						<cfset RoleCapabilityDbObj.setBlogRef(BlogDbObj)>
						<cfset RoleCapabilityDbObj.setRoleRef(RoleDbObj)>
						<cfset RoleCapabilityDbObj.setCapabilityRef(CapabilityDbObj)>
						<cfset RoleCapabilityDbObj.setDate(blogNow())>
						<!--- Save the entity. Nothing else is dependent upon this entity object --->
						<cfset EntitySave(RoleCapabilityDbObj)>
					</cfloop><!---<cfloop list="#arguments.capabilities#" index="i">--->
				</cfif><!---<cfif not arrayLen(getRole)>--->

				<!--- Save the entities in reverse order that they were instantiated --->
				<cfset EntitySave(UserRoleDbObj)>
				<cfset EntitySave(RoleDbObj)>
			</cfif><!---<cfif detailAction eq 'update'>--->
			<cfset EntitySave(UserDbObj)>
				
		</cftransaction>
			
		<cfif arguments.notify>

			<!--- Get the logo image --->
			<!--- First we need to get the theme --->
			<cfset kendoTheme = this.getSelectedKendoTheme()>
			<!--- Get the logo path  --->
			<cfset logoPath = application.blog.getLogoPathByTheme(kendoTheme='default')>

			<!--- Email the new user --->
			<cfsavecontent variable="mainBody">
				<cfoutput>
				<h2>New user account setup</h2>
				<p>Hello #firstName# #lastName#,<br/>
				#arguments.currentUser# has set up a new #instance.blogTitle# account for you.</p>

				<p>Please click on the 'Setup Account' button below to complete your account setup.</p>
				</cfoutput>
			</cfsavecontent>
				
			<!--- Send email to the new user --->
			<!--- ************* Render email to new user asking them to setup their new account ************* --->
			<cfset email = arguments.email>
			<cfset emailTitle = instance.blogTitle & " user confirmation">
			<cfset emailTitleLink = application.blogHostUrl & '/admin/?ukey=#uuid#&pkey=#hash(salt & arguments.password, instance.hashalgorithm)#'>
			<cfset emailDesc = "Please setup your new user account">
			<cfset callToActionText = "Setup Acccount">
			<cfset callToActionLink = emailTitleLink>

			<!--- Render the email --->
			<cfinvoke component="#RendererObj#" method="renderEmail" returnvariable="emailBody">
				<cfinvokeargument name="email" value="#email#">
				<cfinvokeargument name="emailTitle" value="A new #variables.utils.htmlToPlainText(instance.blogtitle)# user account has been set up for you.">
				<cfinvokeargument name="emailTitleLink" value="#emailTitleLink#">
				<cfinvokeargument name="emailDesc" value="#emailDesc#">
				<cfinvokeargument name="emailBody" value="#mainBody#">
				<cfinvokeargument name="callToActionText" value="#callToActionText#">
				<cfinvokeargument name="callToActionLink" value="#callToActionLink#">
			</cfinvoke>

			<!--- Email the new user asking them to confirm ---> 
			<cfset UtilsObj.mail(
				to=#email#,
				subject="A new #variables.utils.htmlToPlainText(instance.blogtitle)# user account has been set up for you",
				body=emailBody)>

		</cfif><!---<cfif arguments.action eq 'insert' and arguments.notify>--->
		
		<!--- Return a value back to the client indicating success --->
		<cfreturn 1>
				
	</cffunction>
					
	<cffunction name="saveUserProfileImage" access="public" returnType="void" output="false"
			hint="Saves the profile image to the users table">
		<cfargument name="userId" type="string" required="true">
		<cfargument name="profilePicture" type="string" required="true">	
			
		<!--- Use a transaction --->
		<cftransaction>
			
			<!--- Load the entity. --->
			<cfset UserDbObj = entityLoadByPk("Users", arguments.userId)>
			<cfset UserDbObj.setProfilePicture(arguments.profilePicture)>
			<cfset EntitySave(UserDbObj)>
				
		</cftransaction>
				
	</cffunction>
				
	<cffunction name="deleteUser" access="public" returnType="void" output="false" 
			hint="Deletes a user.">
		<cfargument name="username" type="string" required="true">
			
		<!--- Delete the user. --->
		<cfquery dbtype="hql">
			DELETE FROM Users
			WHERE 
				UserName = <cfqueryparam value="#arguments.username#" cfsqltype="CF_SQL_VARCHAR" maxlength="50">
				AND BlogRef = #application.BlogDbObj.getBlogId()#
		</cfquery>
			
		<!--- Delete the PostDbObj variable to ensure that the record doesn't stick around and is deleted from ORM memory. --->
		<cfset void = structDelete( variables, "Data" )>

	</cffunction>
				
	<cffunction name="updatePassword" access="public" returnType="boolean" output="false"
			hint="Updates the current user's password.">
		<cfargument name="userName" type="string" required="false" default="" />
		<cfargument name="password" type="string" required="true" />
		
		<cfset var Data = "[]" />
		<cfset var salt = application.blog.generateSalt()>
			
		<cfif arguments.userName eq ''>
			<cfset userName = session.userName ?: "">
		</cfif>
			
		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				UserId as UserId,
				UserName as UserName,
				Password as Password,
				Salt as Salt
			)
			FROM Users
			WHERE 
				UserName = <cfqueryparam cfsqltype="cf_sql_varchar" value="#userName#" maxlength="50">
				AND Active = <cfqueryparam cfsqltype="cf_sql_bit" value="1">
				AND BlogRef = #application.BlogDbObj.getBlogId()#
		</cfquery>

		<!--- Update the database. --->
		<cfif arrayLen(Data)>
			
			<!--- Wrap the ORM code with a transaction. --->
			<cftransaction>
				<!--- Load the user entity. --->
				<cfset UsersDbObj = entityLoadByPK("Users", Data[1]["UserId"])>

				<!--- Set the values. --->
				<cfset UsersDbObj.setPassword(#hash(salt & arguments.password, instance.hashalgorithm)#)>
				<cfset UsersDbObj.setSalt(salt)>
				<cfset UsersDbObj.setDate(blogNow())>
				<!--- Save it --->
				<cfset EntitySave(UsersDbObj)>
			</cftransaction>
					
			<cfreturn true />			
		<cfelse>
			<cfreturn false />
		</cfif>
					
	</cffunction>
		
	<!---******************************************************************************************************** 
		Roles
	*********************************************************************************************************--->
		
	<cffunction name="getRoleByRoleName" access="public" returnType="array" output="false"
			hint="Gets role data by the role name">
		<cfargument name="roleName" type="string" required="true">
			
		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				RoleId as RoleId,
				RoleUuid as RoleUuid,
				RoleName as RoleName,
				Description as Description
			)
			FROM 
				Role as Role
			WHERE 0=0
				AND RoleName = <cfqueryparam cfsqltype="cf_sql_varchar" value="#arguments.roleName#" maxlength="50">
				AND BlogRef = #application.BlogDbObj.getBlogId()#
		</cfquery>
			
		<!--- Return the HQL array --->
		<cfreturn Data>
			
	</cffunction>
		
	<cffunction name="getBlogRoles" access="public" returnType="array" output="false">
		
		<cfset var Data = "[]">

		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				RoleId as RoleId,
				RoleName as RoleName, 
				Description as Description
			)
			FROM Role
		</cfquery>

		<cfreturn Data>
	</cffunction>
				
	<cffunction name="getBlogRolesList" access="public" returnType="string" output="false">
		
		<!--- Get all blog roles for validation. We will use client side logic (and server side) to ensure that the assigned roles are unique. --->
		<cfset currentBlogRoles = getBlogRoles()>
		<cfparam name="local.currentBlogRolesList" default="">

		<cfif arrayLen(currentBlogRoles)>
			<!--- Loop through the array and get the user names --->
			<cfloop from="1" to="#arrayLen(currentBlogRoles)#" index="i">
				<cfif i lt arrayLen(currentBlogRoles)>
					<cfset currentBlogRolesList = currentBlogRolesList & currentBlogRoles[i]["RoleName"] & ",">
				<cfelse>
					<cfset currentBlogRolesList = currentBlogRolesList & currentBlogRoles[i]["RoleName"]>
				</cfif>
			</cfloop>
		</cfif><!---<cfif arrayLen(currentBlogRoles)>--->

		<cfreturn currentBlogRolesList>
	</cffunction>
				
	<cffunction name="getUserBlogRoles" access="public" returnType="any" output="false"
			hint="The return type is specified in the returnType argument. This can return a list of RoleId's (returnType=roleIdList), a list of Role Names (returnType=roleList), or by default a HQL query object.">
		<cfargument name="username" type="string" required="true">
		<cfargument name="returnType" type="string" required="false" default="" hint="Either an emtpyString (''), 'roleIdList', 'roleList', or HQL. This can return a list of the roles, or a HQL query array of structs object">
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var i = "">
			
		<cfset var Data = "[]">
		<cfset var roleIdList = "">
		<cfset var roleList = "">
			
		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				UserRole.UserRoleId as UserRoleId,
				Role.RoleId as RoleId,
				Role.RoleName as RoleName
			)	
			FROM 
				Users as User
				JOIN User.UserRoles as UserRole
				JOIN UserRole.RoleRef as Role
			WHERE 0=0
				AND User.UserName = <cfqueryparam value="#arguments.username#">
				AND User.Active = <cfqueryparam cfsqltype="cf_sql_bit" value="1">
				AND User.BlogRef = #application.BlogDbObj.getBlogId()#
		</cfquery>
			
		<cfif returnType eq 'roleIdList'>
			<cfif arrayLen(Data)>
				<!--- Loop through the array and get the roles --->
				<cfloop from="1" to="#arrayLen(Data)#" index="i">
					<cfif i lt arrayLen(Data)>
						<cfset roleIdList = roleIdList & Data[i]["RoleId"] & ",">
					<cfelse>
						<cfset roleIdList = roleIdList & Data[i]["RoleId"]>
					</cfif>
				</cfloop>
			<cfelse>
				<!--- Return the guest role --->
				<cfset roleIdList = 5>
			</cfif> 
			<!--- Return the list of the role id's --->
			<cfreturn roleIdList>
				
		<cfelseif returnType eq 'roleList'>
			<cfif arrayLen(Data)>
				<!--- Loop through the array and get the roles --->
				<cfloop from="1" to="#arrayLen(Data)#" index="i">
					<cfif i lt arrayLen(Data)>
						<cfset roleList = roleList & Data[i]["RoleName"] & ",">
					<cfelse>
						<cfset roleList = roleList & Data[i]["RoleName"]>
					</cfif>
				</cfloop>
			<cfelse>
				<!--- Return the guest role --->
				<cfset roleIdList = "Guest">
			</cfif> 
			<!--- Return the list of roles --->
			<cfreturn roleList>
				
		<cfelse>
			<!--- Return the HQL object --->
			<cfreturn Data>
		</cfif>

	</cffunction>

	<cffunction name="updateUserBlogRoles" access="public" returnType="void" output="false" 
			hint="Sets a user's blog roles">
		<cfargument name="username" type="string" required="true" />
		<cfargument name="roles" type="string" required="true" />
		
		<cfset var getRoles = "[]">
			
		<!--- Get the user Id. We have multiple user entities to load and it is more efficient to load them by the Id --->
		<cfset getUserId = getUserIdByUserName(arguments.username)>
			
		<!--- **********************************************************************************************
		Are there user roles to delete?
		*************************************************************************************************--->
		
		<!--- Loop through the roles and see if the current data matches what is in the list before we delete anything. The original logic deleted everything and reinserted what was in the arguments. I don't  want to do this as I would like to keep the key sequence somewhat relevant. --->
		<cfquery name="getUserRole" dbtype="hql">
			SELECT new Map (
				User.UserId as UserId,
				Role.RoleId as RoleId,
				Role.RoleName as RoleName
			)
			FROM 
				Users as User
				LEFT OUTER JOIN User.UserRoles as UserRole
				JOIN UserRole.RoleRef as Role
			WHERE 0=0
				AND Role.RoleName = <cfqueryparam cfsqltype="cf_sql_varchar" value="#arguments.roles#" maxlength="50">
				AND User.UserName = <cfqueryparam cfsqltype="cf_sql_varchar" value="#arguments.username#" maxlength="50">
				AND User.Active = <cfqueryparam cfsqltype="cf_sql_bit" value="1">
				AND User.BlogRef = #application.BlogDbObj.getBlogId()#
		</cfquery>
		
		<!--- If user roles exist in the db, loop through the current db records. --->
		<cfif arrayLen(getUserRole)>
			
			<cfloop from="1" to="#arrayLen(getUserRole)#" index="i">
				<!--- See if the related post is in the supplied arguments. --->
				<cfif not arguments.roles contains getUserRole[i]["Role"]>
					<cftransaction>
						<!--- Delete this record as it is not contained in the list. --->
						<!--- Load the users object --->
						<cfset UsersDbObj = entityLoadByPK("Users", getUserId)>
						<!--- And the role object. --->
						<cfset RoleDbObj = entityLoadByPK("Role", getUserRole[i]["Role"])>
						<!--- Now load the user role object with the users and role objects as filters. --->
						<cfset UserRoleDbObj = entityLoad("UserRole", { UserRef = UsersDbObj, RoleRef = RoleDbObj }, "true" )>
						<!--- Delete the entity --->
						<cfset EntityDelete(UserRoleDbObj)>
					</cftransaction>
				</cfif>
			</cfloop>
		</cfif><!---<cfif arrayLen(getUserRole)>--->
			
		<!--- **********************************************************************************************
		Are there new roles to insert?
		*************************************************************************************************--->
		
		<!--- Now, we need to go the other way and see if new roles should be inserted into the db. --->
		<cfloop list="#arguments.roles#" index="userRole">
			
			<!--- Does the user role already exist in the database? --->
			<cfquery name="getUserRole" dbtype="hql">
				SELECT new Map (
					User.UserId as UserId,
					Role.RoleId as RoleId,
					Role.RoleName as Role

				)
				FROM 
					Users as User
					LEFT OUTER JOIN User.UserRoles as UserRole
					JOIN UserRole.RoleRef as Role
				WHERE 0=0
					AND Role.RoleName = <cfqueryparam cfsqltype="cf_sql_varchar" value="#userRole#" maxlength="50">
					AND User.UserName = <cfqueryparam cfsqltype="cf_sql_varchar" value="#arguments.username#" maxlength="50">
					AND User.Active = <cfqueryparam cfsqltype="cf_sql_bit" value="1">
					AND User.BlogRef = #application.BlogDbObj.getBlogId()#
			</cfquery>
			
			<!--- If it does not exist, insert it. --->
			<cfif not arrayLen(getUserRole)>
				<cftransaction>
					<!--- Add the new role. --->
					<!--- Load the entity by the userId --->
					<cfset UsersDbObj = entityLoadByPK("Users", getUserId)>
					<!--- And the role object. --->
					<cfset RoleDbObj = entityLoad("Role", { RoleName = userRole }, "true" )>
					<!--- Now load the user role object with the users and role objects as filters. --->
					<cfset UserRoleDbObj = entityLoad("UserRole", { UserRef = UsersDbObj, RoleRef = RoleDbObj }, "true" )>
					<!--- Save the entity --->
					<cfset EntitySave(UserRoleDbObj)>
				</cftransaction>
			</cfif><!---<cfif not arrayLen(getUserRole)>--->
					
		</cfloop><!---<cfloop list="#arguments.roles#" index="userRole">--->

	</cffunction>
					
	<!---******************************************************************************************************** 
		Capabilities
	*********************************************************************************************************--->
					
	<cffunction name="getCapabilitiesByRole" access="public" returnType="any" output="false"
			hint="The return type is specified in the returnType argument. This can return a list of CapabilityId's, a list of capabilities, or a HQL query object for a given role.">
		<cfargument name="roles" type="string" required="true" hint="Pass in the session roles variable. This can (and often is) a list.">
		<cfargument name="returnType" type="string" required="false" default="capabilityIdList" hint="Either capabilityIdList, capabilityList, or HQL. This can return a list of the capabilities, or a HQL query array of structs object">
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var Data = "">
		<cfset var capabilityIdList = "">
		<cfset var capabilityList = "">
		<cfset var i = "">
			
		<!--- Preset the lists. --->
		<cfparam name="capabilityIdList" default="">
		<cfparam name="capabilityList" default="">
			
		<cfquery name="Data" dbtype="hql">
			SELECT DISTINCT new Map (
				Role.RoleName as RoleName,
				Capability.CapabilityId as CapabilityId,
				Capability.CapabilityName as CapabilityName
			)
			FROM 
				Role as Role
				<!--- After establishing a pointer to the UserRole table, we need to get to the RoleCapability table which is another array. --->
				JOIN Role.RoleCapability as RoleCapability
				<!--- Finally, we need to traverse to the actual CapabilityRef column in the Capability table that holds an array of capability data. --->
				JOIN RoleCapability.CapabilityRef as Capability
			WHERE 0=0
				AND Role.RoleName IN (<cfqueryparam cfsqltype="varchar" value="#arguments.roles#" list="yes">)
				AND Role.BlogRef = #application.BlogDbObj.getBlogId()#
		</cfquery>

		<cfif returnType eq 'capabilityIdList'>
			<cfif arrayLen(Data)>
				<!--- Loop through the array and get the roles --->
				<cfloop from="1" to="#arrayLen(Data)#" index="i">
					<!--- Make sure that there is unique data. There may be multiple items in this list. --->
					<cfif listFindNoCase(capabilityIdList, Data[i]["CapabilityId"]) eq 0>
						<cfif i lt arrayLen(Data)>
							<cfset capabilityIdList = capabilityIdList & Data[i]["CapabilityId"] & ",">
						<cfelse>
							<cfset capabilityIdList = capabilityIdList & Data[i]["CapabilityId"]>
						</cfif><!---<cfif i lt arrayLen(Data)>--->
					</cfif><!---<cfif listFindNoCase(capabilityIdList, Data[i]["CapabilityId"]) eq 0>--->
				</cfloop>
			</cfif><!---<cfif arrayLen(Data)>--->
			<!--- Return the list of capabilities --->
			<cfreturn capabilityIdList>
				
		<cfelseif returnType eq 'capabilityList'>
			<cfif arrayLen(Data)>
				<!--- Loop through the array and get the roles --->
				<cfloop from="1" to="#arrayLen(Data)#" index="i">
					<!--- Make sure that there is unique data. There may be multiple items in this list. --->
					<cfif listFindNoCase(capabilityList, Data[i]["CapabilityName"]) eq 0>
						<cfif i lt arrayLen(Data)>
							<cfset capabilityList = capabilityList & Data[i]["CapabilityName"] & ",">
						<cfelse>
							<cfset capabilityList = capabilityList & Data[i]["CapabilityName"]>
						</cfif>
					</cfif><!---<cfif listFindNoCase(capabilityList, Data[i]["CapabilityName"]) eq 0>--->
				</cfloop>
			</cfif><!---<cfif arrayLen(Data)>--->
			<!--- Return the list of capabilities --->
			<cfreturn capabilityList>
				
		<cfelse>
			<!--- Return the HQL object --->
			<cfreturn Data>
		</cfif>
				
	</cffunction>

	<cffunction name="isCapabilityAuthorized" access="public" returnType="boolean" output="false" 
			hint="Simple wrapper to check session capabilities for authorization.">
		
		<cfargument name="userCapabilities" type="string" required="true" hint="Typically the session capabilities is passed in.">
		<cfargument name="authorizedCapability" type="string" required="true" hint="What capability do you want to test.">
		
			
		<cfif arguments.userCapabilities contains arguments.authorizedCapability>
			<cfset capabilityAuth = true>
		<cfelse>
			<cfset capabilityAuth = false>
		</cfif>

		<cfreturn capabilityAuth>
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
			
	<!---//*****************************************************************************************
		RSS
	//******************************************************************************************--->

	<cffunction name="feedHtml" access="private" returnType="string" output="false" hint="A post's HTML for a full feed (2026-11-19): its text and the rest after a <more/>, with addresses from the site's root made whole so they work anywhere.">
		<cfargument name="body" type="string" required="true">
		<cfargument name="moreBody" type="string" required="false" default="">
		<cfset var html = arguments.body & (len(trim(arguments.moreBody)) ? "<more/>" & arguments.moreBody : "")>
		<cfset var origin = reReplaceNoCase(application.blogHostUrl, "^(https?://[^/]+).*$", "\1")>
		<cfreturn xmlSafe(reReplaceNoCase(html, "(\s(src|href|poster)\s*=\s*[""'])/(?!/)", "\1" & origin & "/", "all"))>
	</cffunction>

	<cffunction name="xmlSafe" access="private" returnType="string" output="false" hint="Text without the characters XML doesn't allow (2026-11-19): control characters other than tab and line breaks, and U+FFFE/U+FFFF. One backspace in an old GA post (a \b in a pasted Windows path) made the full feed unreadable.">
		<cfargument name="text" type="string" required="true">
		<cfreturn javaCast("string", arguments.text).replaceAll("[\x00-\x08\x0B\x0C\x0E-\x1F￾￿]", "")>
	</cffunction>

	<cffunction name="generateRSS" access="public" returnType="string" output="true"
			hint="Generates RSSa 2 feeds. This was updated and validated in Galaxie Blog 3.0">
		<cfargument name="mode" type="string" required="false" default="short" hint="If mode=short, show EXCERPT chars of entries. Otherwise, show all. Note: don't confuse this with the URL.mode for posts. This particular argument only applies to the RSS feed.">
		<cfargument name="excerpt" type="numeric" required="false" default="750" hint="If mode=short, this how many chars to show. The excerpt only applies to the body.">
		<cfargument name="params" type="struct" required="false" default="#structNew()#" hint="Passed to getPost. Note, maxEntries can't be bigger than 30 and is always 9 on the landing page with the card layout.">
		<cfargument name="version" type="numeric" required="false" default="2" hint="Depracated. No longer supporting version 1">
		<cfargument name="additionalTitle" type="string" required="false" default="" hint="Adds a title to the end of your blog title. Used mainly by the cat view.">
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var blogTimeZone = "">
		<cfset var blogTimeZoneId = "">
		<cfset var blogTimeZoneList = "">
		<cfset var body = "">
		<cfset var datePosted = "">
		<cfset var description = "">
		<cfset var email = "">
		<cfset var fullName = "">
		<cfset var getCategoriesArray = "">
		<cfset var getPost = "">
		<cfset var i = "">
		<cfset var mediaPath = "">
		<cfset var mediaSize = "">
		<cfset var mediaType = "">
		<cfset var mimeType = "">
		<cfset var moreBody = "">
		<cfset var postId = "">
		<cfset var thisDesc = "">
		<cfset var title = "">
		<cfset var xmlLink = "">
			
		<!--- 
		Important note: the feed now works with a ?category=categoryId in the url (ie https://gregoryalexander.com/blog/rss.cfm?category=59)
		You can also use the original method to restrict by category, such as https://www.gregoryalexander.com/blog/rss.cfm?mode=full&mode2=cat&catid=59.
		--->

		<cfset var articles = "">
		<cfset var z = getTimeZoneInfo()>
		<cfset var header = "">
		<cfset var channel = "">
		<cfset var items = "">
		<cfset var dateStr = "">
		<cfset var rssStr = "">
		<!--- Note: we are not using the UTC Previx in v3. Keeping around just in case --->
		<cfset var utcPrefix = "">
		<cfset var rootUrl = "">
		<cfset var cat = "">
		<cfset var categoryId = "">
		<cfset var catlist = "">
			
		<!--- Include the string utilities cfc. --->
		<cfobject component="#application.stringUtilsComponentPath#" name="StringUtilsObj">
		<!--- Include the time zone cfc so we can compute a DST-aware GMT offset per date instead of a single fixed offset. --->
		<cfobject component="#application.timeZoneComponentPath#" name="TimeZoneObj">
		<!--- Get the blog time zone --->
		<cfset blogTimeZone = application.BlogDbObj.getBlogTimeZone()>
		<!--- The blog time zone is stored as a raw GMT offset (eg -8), which doesn't say whether that zone observes DST.
		Resolve it to a real IANA zone id sharing that raw offset so getTZOffset() below can give the correct offset,
		DST or not, for any specific date (same approach already used by getServerDateTime()). --->
		<!--- 2026-10-12: Blog Settings now stores a time zone id; getBlogTimeZoneId() also handles the old numeric setting. With no time zone set, the post dates are server times. --->
		<cfset blogTimeZoneId = getBlogTimeZoneId()>
		<cfif not len(blogTimeZoneId)><cfset blogTimeZoneId = getServerJavaTimeZone().getID()></cfif>

		<!--- Right now, we force this in. Useful to limit throughput of RSS feed. I may remove this later. --->
		<!--- How many: the Blog Options setting (2026-11-19, 15 unless changed), never more than 50. rss.cfm passes it, with ?page=. --->
		<cfif not structKeyExists(arguments.params,"maxEntries") or not val(arguments.params.maxEntries)>
			<cfset arguments.params.maxEntries = getFeedPostCount()>
		</cfif>
		<cfset arguments.params.maxEntries = min(val(arguments.params.maxEntries), 50)>
		<!--- Allow the feed to be queried by the category alias. This is a new feature added in version GB 3.57. Note: this must use the categoryId, not the category name! This may be a list. --->
		<cfif structKeyExists(url, 'category') and trim(url.category) neq "">
			<cfset arguments.params.byCat = URL.category>
		</cfif>
		<!--- Filter by tag (new feature 3.9). This uses the tagId. This can be a list. --->
		<cfif structKeyExists(url, 'tag') and trim(url.tag) neq "">
			<cfset arguments.params.byTag = URL.tag>
		</cfif>
		<!--- 
		Debugging carriage
		<cfdump var="#params#" label="params">
		<cfabort>
		--->
			
		<!---
		Original code
		Get the array from the database. Do not show the promoted posts at the top of the query (getPost(params, showPendingPosts, showRemovedPosts, showJsonLd, showPromoteAtTopOfQuery)).  
		<cfset getPost = application.blog.getPost(arguments.params,false,false,false,false)>
		--->
		<cfinvoke component="#application.blog#" method="getPost" returnvariable="getPost">
			<cfinvokeargument name="params" value="#arguments.params#">
			<!--- Show blog posts and pages --->
			<cfinvokeargument name="showPages" value="false">
			<cfinvokeargument name="showBlogPosts" value="true">
			<cfinvokeargument name="showPendingPosts" value="false">
			<cfinvokeargument name="showRemovedPosts" value="false">
			<cfinvokeargument name="showJsonLd" value="false">
			<cfinvokeargument name="showPromoteAtTopOfQuery" value="false">
		</cfinvoke>
		
		<!---
		Debugging carriage
		<cfdump var="#params#">
		<cfdump var="#getPost#" label="getPost">
		<cfabort>
		--->

		<cfscript>
			// Returns the RFC 822 GMT offset (eg "-0700" or "+0530") for the blog time zone, correct for
			// whatever date is passed in - so posts published during DST get a different offset than ones
			// published during standard time, instead of the feed always using one fixed offset.
			// A closure, not a plain nested function (2026-10-09): Lucee doesn't let a function declared inside another
			// see that function's local (var) variables, so blogTimeZoneId was "undefined" and the whole RSS feed
			// failed on Lucee (Adobe ColdFusion allowed it). A closure carries them with it on both engines.
			var formatRSSOffset = function(thisDate) {
				var offsetHours = TimeZoneObj.getTZOffset(arguments.thisDate, blogTimeZoneId);
				var sign = (offsetHours < 0) ? "-" : "+";
				var absOffsetMinutes = round(abs(offsetHours) * 60);
				var oHours = int(absOffsetMinutes / 60);
				var oMinutes = absOffsetMinutes mod 60;
				return sign & numberFormat(oHours, "00") & numberFormat(oMinutes, "00");
			};
		</cfscript>

		<!--- The channel header below (lastBuildDate/managingEditor/webMaster) needs the first post that will
		actually appear in the feed, not just getPost[1] - a post can be excluded via Post.DisplayOnRss (the admin
		checkbox in postDetail.cfm), and using the raw first row would show that excluded post's date/author in the
		header even though it isn't in the item list below, out of sync with what readers actually see. --->
		<cfset firstVisiblePost = "">
		<cfloop from="1" to="#arrayLen(getPost)#" index="i">
			<cfif not (structKeyExists(getPost[i], "DisplayOnRss") and not getPost[i]["DisplayOnRss"])>
				<cfset firstVisiblePost = getPost[i]>
				<cfbreak>
			</cfif>
		</cfloop>

		<cfsavecontent variable="header">
			<cfoutput><?xml version="1.0" encoding="utf-8"?>

			<rss version="2.0" xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns##" xmlns:cc="http://web.resource.org/cc/" xmlns:itunes="http://www.itunes.com/dtds/podcast-1.0.dtd" xmlns:content="http://purl.org/rss/1.0/modules/content/">

			<channel>
			<title>#xmlFormat(instance.blogTitle)##xmlFormat(arguments.additionalTitle)#</title>
			<link>#StringUtilsObj.trimStr(xmlFormat(application.blogHostUrl))#</link>
			<description>#xmlFormat(instance.blogDescription)#</description>
			<language>en</language>
			<pubDate>#dateFormat(blogNow(),"ddd, dd mmm yyyy") & " " & timeFormat(blogNow(),"HH:mm:ss") & " " & formatRSSOffset(blogNow())#</pubDate>
			<lastBuildDate>{LAST_BUILD_DATE}</lastBuildDate>
			<generator>Galaxie Blog</generator>
			<docs>http://blogs.law.harvard.edu/tech/rss</docs>
			<managingEditor>#xmlFormat(instance.owneremail)# <cfif isStruct(firstVisiblePost)>(#xmlFormat(firstVisiblePost["FullName"])#)</cfif></managingEditor>
			<webMaster>#xmlFormat(instance.owneremail)# <cfif isStruct(firstVisiblePost)>(#xmlFormat(firstVisiblePost["FullName"])#)</cfif></webMaster>
			</cfoutput>
		</cfsavecontent>

		<cfsavecontent variable="items">
		<cfloop from="1" to="#arrayLen(getPost)#" index="i">
			<!--- Skip posts explicitly marked out of the RSS feed (Post.DisplayOnRss, admin checkbox in postDetail.cfm) - structKeyExists guards a pre-existing row from before this column existed, same defensive pattern already used for Promoted/AllowComment elsewhere in this file. --->
			<cfif structKeyExists(getPost[i], "DisplayOnRss") and not getPost[i]["DisplayOnRss"]>
				<cfcontinue>
			</cfif>
			<!--- Extract data from the post --->
			<cfset postId = getPost[i]["PostId"]>
			<cfset fullName = getPost[i]["FullName"]>
			<cfset email = getPost[i]["Email"]>
			<cfset mediaPath = getPost[i]["MediaPath"]>
			<cfset mediaType = getPost[i]["MediaType"]>
			<cfset mediaSize = getPost[i]["MediaSize"]>
			<cfset mimeType = getPost[i]["MimeType"]>
			<cfset title = getPost[i]["Title"]>
			<cfset description = getPost[i]["Description"]>
			<!--- A form placed in the post can't work in a feed reader: it becomes "Fill in the form "Title" on the website" (2026-10-13, WebForms.cfc). --->
			<cfif structKeyExists(application, "webForms")>
				<cfset local.htmlBody = application.webForms.addPlacementLinks(application.webForms.replacePlaceholders(getPost[i]["Body"], makeLink(postId)), postId, makeLink(postId))>
				<cfset local.htmlMore = application.webForms.replacePlaceholders(getPost[i]["MoreBody"], makeLink(postId))>
			<cfelse>
				<cfset local.htmlBody = getPost[i]["Body"]>
				<cfset local.htmlMore = getPost[i]["MoreBody"]>
			</cfif>
			<!--- "Show only to" blocks (step 6): a feed reader isn't signed in. --->
			<cfset local.htmlBody = RendererObj.filterShowTo(local.htmlBody, { all: false, members: false, groupIds: "" })>
			<cfset local.htmlMore = RendererObj.filterShowTo(local.htmlMore, { all: false, members: false, groupIds: "" })>
			<!--- A members-only post (2026-11-19): the teaser and a link, never the rest. Feed readers and cfblogs.org aren't signed in. --->
			<cfif len(trim(getPost[i]["ReadAccess"] ?: ""))>
				<cfset local.htmlBody = RendererObj.getTeaserHtml(local.htmlBody, local.htmlMore) & '<p><em>The rest of this post is for members: <a href="' & encodeForHtmlAttribute(makeLink(postId)) & '">read it on the site</a>.</em></p>'>
				<cfset local.htmlMore = "">
			</cfif>
			<cfset body = StringUtilsObj.getTextFromBody(local.htmlBody)>
			<cfset moreBody = StringUtilsObj.getTextFromBody(local.htmlMore)>
			<cfset datePosted = getPost[i]["DatePosted"]>
			<!--- We need to remove the 'index.cfm' string when a rewrite rule is in place. --->
			<cfif application.serverRewriteRuleInPlace>
				<cfset xmlLink = xmlFormat(replaceNoCase(xmlFormat(makeLink(postId)), '/index.cfm', ''))>
			<cfelse>
				<cfset xmlLink = xmlFormat(makeLink(postId))>
			</cfif>
				
			<cfset dateStr = dateFormat(datePosted,"ddd, dd mmm yyyy") & " " & timeFormat(datePosted,"HH:mm:ss") & " " & formatRSSOffset(datePosted)>
				
			<!--- Description. --->
			<cfif len(description)>
				<cfset thisDesc = description>
			<cfelse>
				<!--- Set the description if it is not available. --->
				<cfif arguments.mode is "short" and len(body) gte arguments.excerpt>
					<!--- Remove the HTML tags and get the first x characters of the text. --->
					<cfset thisDesc = left( body, arguments.excerpt ) & "...">
				<cfelse>
					<cfset thisDesc = body & morebody>
				</cfif>
			</cfif>
			<!--- The text still has the post's HTML entities (eg. &nbsp; from an empty paragraph), which xmlFormat would encode again, so feed readers showed "&nbsp;" (2026-10-13). --->
			<cfset thisDesc = feedPlainText(thisDesc)>

			<cfoutput>
			<item>
				<title>#xmlFormat(title)#</title>
				<link>#xmlLink#</link>
				<description>#xmlFormat(thisDesc)#</description>
				<!--- The whole post as HTML, for mode=full only (2026-11-19): what feed readers show in full and what another blog's feed
				import brings in (FeedImporter.cfc). A <more/> marks where the rest of the post starts. --->
				<cfif arguments.mode neq "short"><content:encoded><![CDATA[#replace(feedHtml(local.htmlBody, local.htmlMore), "]]>", "]]]]><![CDATA[>", "all")#]]></content:encoded></cfif>
			<cfset getCategoriesArray = application.blog.getCategoriesByPostId(postId)>
			<!--- Note: this reuses the post loop's i. Nothing below reads getPost[i], so it does no harm, but use another name if that changes. --->
			<cfloop from="1" to="#arrayLen(getCategoriesArray)#" index="i">
				<category>#xmlFormat(getCategoriesArray[i]["Category"])#</category>
			</cfloop>
				<pubDate>#dateStr#</pubDate>
				<guid>#xmlLink#</guid>
				<author>#xmlFormat(email)# (#xmlFormat(fullName)#)</author>
				<cfif len(mediaPath)>
				<cfif mimetype neq "">
				<enclosure url="#xmlFormat( application.blogHostUrl & '/enclosures/' & getFileFromPath(mediaPath) )#" length="#mediaSize#" type="#mimetype#"></enclosure>
				<cfelse><!---<cfif len(mediaPath)>--->
				<enclosure url="#xmlFormat( application.blogHostUrl & '/enclosures/' & getFileFromPath(mediaPath) )#" length="#mediaSize#" type="image/jpeg"></enclosure>
				</cfif><!---<cfif len(mimetype)>--->
				</cfif><!---<cfif len(mediaPath)>--->
			</item>
			</cfoutput>
		 	</cfloop>
		</cfsavecontent>

		<cfif isStruct(firstVisiblePost)>
			<cfset header = replace(header,'{LAST_BUILD_DATE}','#dateFormat(firstVisiblePost["DatePosted"],"ddd, dd mmm yyyy") & " " & timeFormat(firstVisiblePost["DatePosted"],"HH:mm:ss") & " " & formatRSSOffset(firstVisiblePost["DatePosted"])#','one')>
		<cfelse>
			<!--- Every post on this page is excluded from RSS (or there are none) - fall back to now rather than leaving the literal {LAST_BUILD_DATE} placeholder in the output. --->
			<cfset header = replace(header,'{LAST_BUILD_DATE}','#dateFormat(blogNow(),"ddd, dd mmm yyyy") & " " & timeFormat(blogNow(),"HH:mm:ss") & " " & formatRSSOffset(blogNow())#','one')>
		</cfif>
		<cfset rssStr = trim(header & items & "</channel></rss>")>

		<cfreturn rssStr>

	</cffunction>

	<cffunction name="feedPlainText" access="private" returnType="string" output="false"
			hint="Readies a post's text for the RSS and Atom feeds (2026-10-13): getTextFromBody removes the tags but leaves HTML entities such as &nbsp; and &amp;, which xmlFormat would then encode a second time, so feed readers showed them as text. This decodes them, and turns non-breaking spaces into plain ones. Only for the feeds: the text is xmlFormatted afterwards, so decoding is safe here; it would not be on a web page.">
		<cfargument name="text" type="string" required="true">
		<cfset var plainText = arguments.text>
		<cftry>
			<cfset plainText = decodeForHtml(plainText)>
			<cfcatch type="any">
				<!--- Leave the text as it was rather than break the feed. --->
			</cfcatch>
		</cftry>
		<cfreturn xmlSafe(replace(plainText, chr(160), " ", "all"))>
	</cffunction>

	<cffunction name="generateAtom" access="public" returnType="string" output="false"
			hint="Generates an Atom 1.0 feed (RFC 4287) - added 2026-10-09 on request. Same posts, filters, excerpt rules and DisplayOnRss checkbox as generateRSS, so the two feeds always list the same posts; only the XML differs. Atom requires a permanent id and an updated date for the feed and every entry: posts have no last-edited date, so DatePosted is used for both published and updated.">
		<cfargument name="mode" type="string" required="false" default="short" hint="short: a plain-text summary of each post (excerpt characters). full: the whole post as plain text, same as the RSS feed.">
		<cfargument name="excerpt" type="numeric" required="false" default="750">
		<cfargument name="params" type="struct" required="false" default="#structNew()#" hint="Passed to getPost, same as generateRSS. maxEntries is capped at 15.">
		<cfargument name="additionalTitle" type="string" required="false" default="">
		<cfargument name="selfUrl" type="string" required="false" default="" hint="The feed's own address, for the rel=self link Atom expects.">
		<cfset var StringUtilsObj = "">
		<cfset var TimeZoneObj = "">
		<cfset var blogTimeZoneId = "">
		<cfset var getPost = "">
		<cfset var visiblePosts = []>
		<cfset var thisPost = "">
		<cfset var postLink = "">
		<cfset var body = "">
		<cfset var atomBody = "">
		<cfset var atomMoreBody = "">
		<cfset var text = "">
		<cfset var postDate = "">
		<cfset var feedUpdated = "">
		<cfset var postCategories = "">
		<cfset var thisCategory = "">
		<cfset var enclosureType = "">
		<cfset var feedHostUrl = "">
		<cfset var entries = "">
		<cfset var feed = "">

		<cfobject component="#application.stringUtilsComponentPath#" name="StringUtilsObj">
		<cfobject component="#application.timeZoneComponentPath#" name="TimeZoneObj">
		<!--- Same DST-aware blog time zone lookup generateRSS uses. --->
		<cfset blogTimeZoneId = getBlogTimeZoneId()>
		<cfif not len(blogTimeZoneId)><cfset blogTimeZoneId = getServerJavaTimeZone().getID()></cfif>

		<!--- Same as generateRSS (2026-11-19): the Blog Options setting, never more than 50. --->
		<cfif not structKeyExists(arguments.params, "maxEntries") or not val(arguments.params.maxEntries)>
			<cfset arguments.params.maxEntries = getFeedPostCount()>
		</cfif>
		<cfset arguments.params.maxEntries = min(val(arguments.params.maxEntries), 50)>
		<!--- ?category= and ?tag= work on this feed too, same as rss.cfm. --->
		<cfif structKeyExists(url, "category") and trim(url.category) neq "">
			<cfset arguments.params.byCat = url.category>
		</cfif>
		<cfif structKeyExists(url, "tag") and trim(url.tag) neq "">
			<cfset arguments.params.byTag = url.tag>
		</cfif>

		<cfinvoke component="#application.blog#" method="getPost" returnvariable="getPost">
			<cfinvokeargument name="params" value="#arguments.params#">
			<cfinvokeargument name="showPages" value="false">
			<cfinvokeargument name="showBlogPosts" value="true">
			<cfinvokeargument name="showPendingPosts" value="false">
			<cfinvokeargument name="showRemovedPosts" value="false">
			<cfinvokeargument name="showJsonLd" value="false">
			<cfinvokeargument name="showPromoteAtTopOfQuery" value="false">
		</cfinvoke>

		<!--- Skip posts unchecked for the feed (Post.DisplayOnRss), same as generateRSS. --->
		<cfloop array="#getPost#" item="thisPost">
			<cfif not (structKeyExists(thisPost, "DisplayOnRss") and not thisPost["DisplayOnRss"])>
				<cfset arrayAppend(visiblePosts, thisPost)>
			</cfif>
		</cfloop>

		<cfscript>
			// RFC 3339 date-time, which Atom requires (eg 2026-10-09T14:05:00-07:00), with the blog time zone's
			// DST-aware offset for that particular date.
			// A closure, not a nested function - see formatRSSOffset in generateRSS: on Lucee a nested function can't see
			// this function's local TimeZoneObj/blogTimeZoneId.
			var formatAtomDate = function(thisDate) {
				var offsetHours = TimeZoneObj.getTZOffset(arguments.thisDate, blogTimeZoneId);
				var sign = (offsetHours < 0) ? "-" : "+";
				var absOffsetMinutes = round(abs(offsetHours) * 60);
				return dateFormat(arguments.thisDate, "yyyy-mm-dd") & "T" & timeFormat(arguments.thisDate, "HH:mm:ss")
					& sign & numberFormat(int(absOffsetMinutes / 60), "00") & ":" & numberFormat(absOffsetMinutes mod 60, "00");
			};
		</cfscript>

		<cfset feedHostUrl = StringUtilsObj.trimStr(application.blogHostUrl)>
		<cfset feedUpdated = arrayLen(visiblePosts) ? formatAtomDate(visiblePosts[1]["DatePosted"]) : formatAtomDate(blogNow())>

		<cfsavecontent variable="entries">
		<cfloop array="#visiblePosts#" item="thisPost">
			<cfif application.serverRewriteRuleInPlace>
				<cfset postLink = replaceNoCase(makeLink(thisPost["PostId"]), "/index.cfm", "")>
			<cfelse>
				<cfset postLink = makeLink(thisPost["PostId"])>
			</cfif>
			<cfset postDate = formatAtomDate(thisPost["DatePosted"])>
			<!--- A form placed in the post becomes "Fill in the form "Title" on the website", as in generateRSS (2026-10-13, WebForms.cfc). --->
			<cfset atomBody = thisPost["Body"]>
			<cfset atomMoreBody = thisPost["MoreBody"]>
			<cfif structKeyExists(application, "webForms")>
				<cfset atomBody = application.webForms.addPlacementLinks(application.webForms.replacePlaceholders(atomBody, postLink), thisPost["PostId"], postLink)>
				<cfset atomMoreBody = application.webForms.replacePlaceholders(atomMoreBody, postLink)>
			</cfif>
			<!--- "Show only to" blocks (step 6), as in generateRSS. --->
			<cfset atomBody = RendererObj.filterShowTo(atomBody, { all: false, members: false, groupIds: "" })>
			<cfset atomMoreBody = RendererObj.filterShowTo(atomMoreBody, { all: false, members: false, groupIds: "" })>
			<!--- A members-only post (2026-11-19): the teaser and a link, never the rest, as in generateRSS. --->
			<cfif len(trim(thisPost["ReadAccess"] ?: ""))>
				<cfset atomBody = RendererObj.getTeaserHtml(atomBody, atomMoreBody) & '<p><em>The rest of this post is for members: <a href="' & encodeForHtmlAttribute(postLink) & '">read it on the site</a>.</em></p>'>
				<cfset atomMoreBody = "">
			</cfif>
			<cfset body = StringUtilsObj.getTextFromBody(atomBody)>
			<!--- Same text rules as generateRSS: the post's description if it has one, otherwise an excerpt (short) or the whole post (full). --->
			<cfif len(thisPost["Description"])>
				<cfset text = thisPost["Description"]>
			<cfelseif arguments.mode is "short" and len(body) gte arguments.excerpt>
				<cfset text = left(body, arguments.excerpt) & "...">
			<cfelse>
				<cfset text = body & StringUtilsObj.getTextFromBody(atomMoreBody)>
			</cfif>
			<!--- Decode the post's HTML entities before xmlFormat, as in generateRSS (2026-10-13). --->
			<cfset text = feedPlainText(text)>
			<cfset postCategories = getCategoriesByPostId(thisPost["PostId"])>
			<cfoutput>
	<entry>
		<title type="text">#xmlFormat(thisPost["Title"])#</title>
		<link rel="alternate" type="text/html" href="#xmlFormat(postLink)#"/>
		<id>#xmlFormat(postLink)#</id>
		<published>#postDate#</published>
		<updated>#postDate#</updated>
		<author><name>#xmlFormat(thisPost["FullName"])#</name></author>
		<cfloop array="#postCategories#" item="thisCategory"><category term="#xmlFormat(thisCategory["Category"])#"/>
		</cfloop><cfif arguments.mode is "short"><summary type="text">#xmlFormat(text)#</summary><cfelse><summary type="text">#xmlFormat(text)#</summary><content type="html">#xmlFormat(feedHtml(atomBody, atomMoreBody))#</content></cfif>
		<cfif len(thisPost["MediaPath"])><cfset enclosureType = len(thisPost["MimeType"]) ? thisPost["MimeType"] : "image/jpeg"><link rel="enclosure" type="#xmlFormat(enclosureType)#"<cfif isNumeric(thisPost["MediaSize"])> length="#thisPost["MediaSize"]#"</cfif> href="#xmlFormat(feedHostUrl & '/enclosures/' & getFileFromPath(thisPost["MediaPath"]))#"/></cfif>
	</entry></cfoutput>
		</cfloop>
		</cfsavecontent>

		<cfsavecontent variable="feed"><cfoutput><?xml version="1.0" encoding="utf-8"?>
<feed xmlns="http://www.w3.org/2005/Atom" xml:lang="en">
	<title type="text">#xmlFormat(instance.blogTitle)##xmlFormat(arguments.additionalTitle)#</title>
	<subtitle type="text">#xmlFormat(instance.blogDescription)#</subtitle>
	<link rel="alternate" type="text/html" href="#xmlFormat(feedHostUrl)#"/>
	<cfif len(arguments.selfUrl)><link rel="self" type="application/atom+xml" href="#xmlFormat(arguments.selfUrl)#"/></cfif>
	<id>#xmlFormat(len(arguments.selfUrl) ? arguments.selfUrl : feedHostUrl & "/atom.cfm")#</id>
	<updated>#feedUpdated#</updated>
	<generator uri="https://galaxieblog.org/">Galaxie Blog</generator>
#entries#
</feed></cfoutput></cfsavecontent>

		<cfreturn trim(feed)>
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
			<cfset salt = generateSalt()>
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
			
</cfcomponent>
