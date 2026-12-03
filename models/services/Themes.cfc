<cfcomponent displayName="Themes" extends="GalaxieService" output="true" hint="Themes, fonts and the content templates and their output. Split out of Galaxie.cfc (2026-11-22); reached as application.blog.themes.">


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

		<cfinvoke component="#application.blog.themes#" method="getPageContent" returnvariable="pageContent">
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

		<cfinvoke component="#application.blog.themes#" method="getContentOutputThemeIdList" returnvariable="themeIdList">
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

		<cfinvoke component="#application.blog.themes#" method="getContentOutputThemes" returnvariable="Data">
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
		<cfinvoke component="#application.blog.themes#" method="getContentOutputByContentTemplate" returnvariable="getOutputContent">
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
					<cfset ContentOutputDbObj.setDate(variables.blog.blogNow())>	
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
		<cfset variables.blog.flushGalaxieCache(type='content', themeId='#arguments.themeId#', contentTemplate="#arguments.contentTemplate#")>
						
		<cfreturn status>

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
		<cfif isDefined("url.previewTheme") and variables.blog.getThemeEditor().isPreviewRequest()>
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
		<cfset getTheme = application.blog.themes.getTheme(themeAlias=themeAlias)>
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
		<!--- The variables.blog.blogNow() will return the current date minus the offset. --->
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
			
			<cfset getMenuFont = application.blog.themes.getFont(fontId=Data[1]["MenuFontId"])>
			<cfif arrayLen(getMenuFont)>
				<!--- Set the value --->
				<cfset Data[1]["MenuFont"] = getMenuFont[1]["Font"]>
				<cfset Data[1]["MenuFontType"] = getMenuFont[1]["FontType"]>
			<cfelse>
				<cfset Data[1]["MenuFont"] = ''>
				<cfset Data[1]["MenuFontType"] = ''>
			</cfif>

			<cfset getBlogNameFont = application.blog.themes.getFont(fontId=Data[1]["BlogNameFontId"])>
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
			<cfset Data = variables.blog.getThemeEditor().applyDraft(Data)>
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
			<cfset themeAlias = application.blog.themes.getSelectedThemeAlias()>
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
				<cfset ThemeDbObj.setThemeAlias(variables.blog.makeAlias(arguments.theme))>
			</cfif>
			<!--- Theme table properties --->
			<cfif len(arguments.useTheme)>
				<cfset ThemeDbObj.setUseTheme(true)>
			</cfif>
			<cfif len(arguments.selectedTheme)>
				<!--- Select the theme. --->
				<cfset ThemeDbObj.setSelectedTheme(true)>
			</cfif>
			<cfset ThemeDbObj.setDate(variables.blog.blogNow())>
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
			<cfset ThemeSettingDbObj.setDate(variables.blog.blogNow())>
			<!--- Save it --->
			<cfif isDefined("KendoThemeDbObj")>
				<cfset EntitySave(KendoThemeDbObj)>
			</cfif>
			<cfset EntitySave(ThemeSettingDbObj)>
			<cfset EntitySave(ThemeDbObj)>
		</cftransaction>
				
		<!--- Refresh the Galaxie Cache post objects --->
		<cfset variables.blog.flushGalaxieCache(type='theme', themeId='#arguments.themeId#')>
		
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
</cfcomponent>
