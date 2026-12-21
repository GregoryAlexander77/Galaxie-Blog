component displayName="Themes" output="true" hint="Themes, fonts and the content templates and their output. Split out of Galaxie.cfc (2026-11-22); reached as application.blog.themes." {
	// What every service shares (galaxieServiceShared.cfm, 2026-12-09: included instead of extending a base component, which made
	// every call with named arguments slow on Adobe ColdFusion).
	include "galaxieServiceShared.cfm";

	// //************************************************************************************************************
	// 		Page content
	// //**************************************************************************************************************

	public boolean function isContentTemplateActive(string contentTemplateId="", string contentTemplate="") output="false" hint="Determines if a content template is active" {
		// Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values.
		var Data = "";
		// Content template names are stored in the db. Some of these are:
		// navigationMenu
		// compositeHeader
		// aboutWindow
		// bioWindow
		// contactWindow
		// searchWindow
		// downloadWindow
		// subscribe
		// popularPosts
		// authorBio
		// downloadPod
		// subscribePod
		// cfBlogsFeedPod
		// recentPostsPod
		// recentCommentsPod
		// categoriesPod
		// archivesPod
		// monthlyArchivesPod
		// blogPostCalendarPod
		// compositeFooter
		// We need the contentTemplateId or the contentTemplate
		if (len(arguments.contentTemplateId) or len(arguments.contentTemplate)) {
			cfquery(name="Data", dbtype="hql") {
				writeOutput(" SELECT new Map (
					ContentTemplate.Active as Active
					)
					FROM ContentTemplate as ContentTemplate
					WHERE 0=0 ");
				if (len(arguments.contentTemplateId)) {
					writeOutput(" AND ContentTemplate.ContentTemplateId = ");
					cfqueryparam(value=arguments.contentTemplateId);
				}
				if (len(arguments.contentTemplate)) {
					writeOutput(" AND ContentTemplate.ContentTemplateName = ");
					cfqueryparam(value=arguments.contentTemplate);
				}
			}
			if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
			// 2026-10-13: a template is enabled unless it was explicitly turned off. An empty (NULL) Active, or a key the HQL map
			// left out because the value was NULL (Lucee), counts as enabled, matching the entity's default and what the installer
			// saves. Previously a NULL showed the Enable checkbox unchecked.
			if (arrayLen(Data)) {
				if (not structKeyExists(Data[1], "Active") or isNull(Data[1]["Active"]) or not isBoolean(Data[1]["Active"])) {
					return true;
				}
				return Data[1]["Active"];
			} else {
				return 0;
			}
		}
		// cfif len(arguments.contentTemplateId) or len(arguments.contentTemplate)
	}

	public array function getPageContent(required string pageId="", string contentZoneId="", string contentZoneName="", string contentTemplateId="", string contentTemplate="", string themeId="") output="false" hint="Gets page data by the pageId and other optional args. The pageId is required, all other arguements are optional" {
		cfquery(name="Data", dbtype="hql") {
			writeOutput(" SELECT new Map (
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
				ContentOutput.ContentOutputHtml as ContentOutput,
				ContentOutput.ThemeRef as ContentOutputThemeId,
				ContentOutput.Active as ContentOutputActive
				)
				FROM Page as Page ");
			writeOutput(" JOIN Page.PageTypeRef as PageType ");
			writeOutput(" JOIN Page.ContentTemplates as ContentTemplate
				JOIN ContentTemplate.ContentZones as ContentZone
				LEFT JOIN ContentTemplate.ContentOutput as ContentOutput
				WHERE 0=0
				AND (Page.PageId = ");
			cfqueryparam(cfsqltype="cf_sql_integer", value=arguments.pageId);
			writeOutput(" )
				AND (Page.Active = ");
			cfqueryparam(cfsqltype="cf_sql_bit", value="1");
			writeOutput(" ) ");
			if (len(arguments.contentZoneId)) {
				writeOutput(" AND (ContentZone.ContentZoneId = ");
				cfqueryparam(value=arguments.contentZoneId, cfsqltype="integer");
				writeOutput(" ) ");
			}
			if (len(arguments.contentZoneName)) {
				writeOutput(" AND (ContentZone.ContentZoneName = ");
				cfqueryparam(value=arguments.contentZoneName, cfsqltype="varchar");
				writeOutput(" ) ");
			}
			if (len(arguments.contentTemplateId)) {
				writeOutput(" AND (ContentTemplate.ContentTemplateId = ");
				cfqueryparam(value=arguments.contentTemplateId, cfsqltype="integer");
				writeOutput(" ) ");
			}
			if (len(arguments.contentTemplate)) {
				writeOutput(" AND (ContentTemplate.ContentTemplateName = ");
				cfqueryparam(value=arguments.contentTemplate, cfsqltype="varchar");
				writeOutput(" ) ");
			}
			if (len(arguments.themeId)) {
				writeOutput(" AND (ContentOutput.ThemeRef  = ");
				cfqueryparam(cfsqltype="cf_sql_integer", value=arguments.themeId);
				writeOutput(" OR ContentOutput.ThemeRef IS NULL) ");
			}
			writeOutput(" ORDER BY
				ContentTemplateId ");
		}
		if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
		return Data;
	}

	public string function getContentOutputThemeIdList(required string pageId, required string contentTemplate, string themeId="", string includeAllLabel="false") output="false" hint="Returns a list of page content theme Id's. This function is used to determine the value of the theme dropdown values when setting content in the admin page. Typically this is either 'all' and the assigned theme, or 'all' and the theme chosen in the theme settings grid." {
		param name="local.themeIdList" default="";
		cfinvoke(component=application.blog.themes, method="getPageContent", returnvariable="pageContent") {
			cfinvokeargument(name="pageId", value=arguments.pageId);
			cfinvokeargument(name="contentTemplate", value=arguments.contentTemplate);
			if (len(arguments.themeId)) {
				cfinvokeargument(name="themeId", value=arguments.themeId);
			}
			if (len(arguments.themeId)) {
				cfinvokeargument(name="themeId", value=arguments.themeId);
			}
		}
		// Loop through the array and get the theme if it exists
		cfloop(from="1", to=arrayLen(pageContent), index="i") {
			// ACF and Lucee handle null values in hashmaps differently.
			if (application.serverProduct eq 'Lucee') {
				if (isDefined("pageContent[i]['ContentOutputThemeId']")) {
					if (len(themeIdList)) {
						themeIdList = themeIdList & ',' & pageContent[i]["ContentOutputThemeId"];
					} else {
						themeIdList = pageContent[i]["ContentOutputThemeId"];
					}
				} else {
					// If there are no assigned themes, send a 0 to create an all themes label
					themeIdList = "0";
				}
			} else {
				if (len(pageContent[i]["ContentOutputThemeId"])) {
					if (len(themeIdList)) {
						themeIdList = themeIdList & ',' & pageContent[i]["ContentOutputThemeId"];
					} else {
						themeIdList = pageContent[i]["ContentOutputThemeId"];
					}
				} else {
					// If there are no assigned themes, send a 0 to create an all themes label
					themeIdList = "0";
				}
			}
		}
		return themeIdList;
	}

	public array function getContentOutputThemes(required string pageId, required string contentTemplate, string themeId="", string includeAllThemes="false", string includeAllLabel="false") output="false" hint="Returns a list of page content theme Id's. This function is used to determine the value of the theme dropdown values when setting content in the admin page. Typically this is either 'all' and the assigned theme, or 'all' and the theme chosen in the theme settings grid." {
		Data = [];
		cfinvoke(component=application.blog.themes, method="getContentOutputThemeIdList", returnvariable="themeIdList") {
			cfinvokeargument(name="pageId", value=arguments.pageId);
			cfinvokeargument(name="contentTemplate", value=arguments.contentTemplate);
			if (len(arguments.themeId)) {
				cfinvokeargument(name="themeId", value=arguments.themeId);
			}
		}
		// Get both the themeName and themeId as an HQL query
		if (len(themeIdList)) {
			Data = getThemeNameAndId(themeIdList=themeIdList, includeAllLabel=arguments.includeAllLabel);
		} else {
			if (arguments.includeAllLabel) {
				// Put in a ficticious themeId to get a blank query with all as the theme label
				Data = getThemeNameAndId(themeIdList="9999", includeAllLabel=arguments.includeAllLabel);
			}
		}
		return Data;
	}

	public string function getContentOutputThemesAsJson(required string pageId, required string contentTemplate, string themeId="", string includeAllThemes="false", string includeAllLabel="false") output="false" hint="This is indentical to the getContentOutputThemes method, but returns the themes as a Json string. This is used to populate multiselect theme values." {
		Data = [];
		themeNameAndIdStr = "";
		cfinvoke(component=application.blog.themes, method="getContentOutputThemes", returnvariable="Data") {
			cfinvokeargument(name="pageId", value=arguments.pageId);
			cfinvokeargument(name="contentTemplate", value=arguments.contentTemplate);
			if (len(arguments.themeId)) {
				cfinvokeargument(name="themeId", value=arguments.themeId);
			}
			if (len(arguments.includeAllThemes)) {
				cfinvokeargument(name="includeAllThemes", value=arguments.includeAllThemes);
			}
			if (len(arguments.includeAllLabel)) {
				cfinvokeargument(name="includeAllLabel", value=arguments.includeAllLabel);
			}
		}
		// Loop through the array and get the theme if it exists. We are building a string like so:
		// {"ThemeId": 1,"ThemeName": "Abstract Blue"},...
		cfloop(from="1", to=arrayLen(Data), index="i") {
			// Note: the themeId may be blank
			if (len(Data[i]["ThemeName"])) {
				if (len(themeNameAndIdStr)) {
					themeNameAndIdStr = themeNameAndIdStr & ',{"ThemeId":' & Data[i]["ThemeId"] & ',"ThemeName":"' & Data[i]["ThemeId"] & '"}';
				} else {
					themeNameAndIdStr = '{"ThemeId":' & Data[i]["ThemeId"] & ',"ThemeName":"' & Data[i]["ThemeName"] & '"}';
				}
			}
		}
		return themeNameAndIdStr;
	}

	public string function getContentOutputData(required any contentTemplate="", required any isMobile="", any themeId="", any themeRef="" hint="Another name for themeId: the content templates (pods, windows, header and footer) pass themeRef. 5.0 (2026-10-19): it was not declared, so the theme was ignored.") output="false" hint="This function is used by most of the content output templates and returns the content output for the device if available. This should not be cached as it needs to be used for each theme. The content template and isMobile arguments are required." {
		// Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values.
		var contentOutputData = "";
		var getOutputContent = "";
		// Note: the following function should not be cached as each theme may return a different content template and it would overwhelm the cache memory. Instead, I am caching the content output which is the same for most themes.
		// Reset the contentOutputData var
		contentOutputData = "";
		if (not len(arguments.themeId)) {
			arguments.themeId = arguments.themeRef;
		}
		// This template drives the navigation menu and is a unordered HTML list. This template uses the getPageContent function to determine the content. It will display custom content that is in the database or use the default code below if no custom code exists
		cfinvoke(component=application.blog.themes, method="getContentOutputByContentTemplate", returnvariable="getOutputContent") {
			cfinvokeargument(name="pageId", value="2");
			// Note: pageId 1 is the landing blog page, 2 is a blog post
			cfinvokeargument(name="contentTemplate", value=arguments.contentTemplate);
			if (len(arguments.themeId)) {
				cfinvokeargument(name="themeId", value=arguments.themeId);
			}
		}
		// Set a content output var
		if (arrayLen(getOutputContent)) {
			if (arguments.isMobile) {
				if (structKeyExists(getOutputContent[1], "ContentOutputMobile")) {
					contentOutputData = getOutputContent[1]["ContentOutputMobile"];
				}
			} else {
				if (structKeyExists(getOutputContent[1], "ContentOutput")) {
					contentOutputData = getOutputContent[1]["ContentOutput"];
				}
			}
		}
		// Return the string. It may be empty
		try {
			return contentOutputData;
		} catch (any cfcatch) {
			return '';
		}
	}

	public array function getContentOutputByContentTemplate(required string pageId="", string contentTemplateId="", string contentTemplate="", string device="", string themeId="", string themeRef="" hint="Another name for themeId (5.0, 2026-10-19).", boolean exactTheme="false" hint="True to find only the rows saved for exactly this theme (or, with no theme, only the rows for all themes) - for saving. False (reading) returns this theme's rows and the all-theme rows, this theme's first.", string active="") output="false" hint="Gets page output content by the contentTemple and theme Id. This is designed to be used in conjunction with the getPageContent function to obtain output content for mobile and desktop clients. The themeId is not required here." {
		// Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values.
		var Data = "";
		// Initialize our data object.
		if (not len(arguments.themeId)) {
			arguments.themeId = arguments.themeRef;
		}
		Data = [];
		// We need the contentTemplateId or the contentTemplate
		if (len(arguments.contentTemplateId) or len(arguments.contentTemplate)) {
			cfquery(name="Data", dbtype="hql") {
				writeOutput(" SELECT new Map (
					Page.PageId as PageId,
					ContentTemplate.ContentTemplateId as ContentTemplateId,
					ContentTemplate.ContentTemplateName as ContentTemplateName,
					ContentTemplate.CustomOutput as CustomOutput,
					ContentOutput.ContentOutputId as ContentOutputId, ");
				if (len(arguments.device)) {
					if (arguments.device eq 'Mobile') {
						writeOutput(" ContentOutput.ContentOutputMobile as ContentOutputMobile, ");
					} else {
						writeOutput(" ContentOutput.ContentOutputHtml as ContentOutput, ");
					}
				} else {
					writeOutput(" ContentOutput.ContentOutputMobile as ContentOutputMobile,
						ContentOutput.ContentOutputHtml as ContentOutput, ");
				}
				writeOutput(" ContentOutput.ThemeRef as ContentOutputThemeId,
					ContentTemplate.Active as Active
					)
					FROM Page as Page ");
				writeOutput(" JOIN Page.ContentTemplates as ContentTemplate
					JOIN ContentTemplate.ContentOutput as ContentOutput
					WHERE 0=0
					AND Page.PageId = ");
				cfqueryparam(value=arguments.pageId);
				if (len(arguments.contentTemplateId)) {
					writeOutput(" AND ContentTemplate.ContentTemplateId = ");
					cfqueryparam(value=arguments.contentTemplateId);
				}
				if (len(arguments.contentTemplate)) {
					writeOutput(" AND ContentTemplate.ContentTemplateName = ");
					cfqueryparam(value=arguments.contentTemplate);
				}
				if (arguments.exactTheme) {
					if (len(arguments.themeId) and arguments.themeId neq 0) {
						writeOutput(" AND ContentOutput.ThemeRef = ");
						cfqueryparam(value=arguments.themeId);
					} else {
						writeOutput(" AND ContentOutput.ThemeRef IS NULL ");
					}
				} else if (len(arguments.themeId)) {
					writeOutput(" AND ( ContentOutput.ThemeRef = ");
					cfqueryparam(value=arguments.themeId);
					writeOutput(" OR ContentOutput.ThemeRef IS NULL ) ");
				}
				if (len(arguments.active)) {
					writeOutput(" AND ContentOutput.Active = ");
					cfqueryparam(value=arguments.active);
				}
				writeOutput(" ORDER BY ");
				if (len(arguments.themeId) and not arguments.exactTheme) {
					writeOutput(" ContentOutput.ThemeRef DESC, ");
				}
				writeOutput(" ContentOutput.ContentOutputId ");
			}
			if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
		}
		// cfif len(arguments.contentTemplateId) or len(arguments.contentTemplate)
		return Data;
	}

	public string function saveContentOutput(string pageId="2", string contentTemplateId="", string contentTemplate="", string themeId="", string contentOutputDesktop="", string contentOutputMobile="", string revertDesktop="false", string revertMobile="false", string active="true") output="false" hint="Saves content to the database." {
		// Either the Id or template is required, but not both
		param name="local.status" default="Not Processed";
		// We are always going to update the template with the active argument. Users have the ability to disable the controls
		transaction {
			if (len(arguments.contentTemplateId)) {
				// Load the entity by the id
				ContentTemplateDbObj = entityLoadByPk("ContentTemplate", arguments.contentTemplateId);
			} else if (len(arguments.contentTemplate)) {
				// Load the content object by the content template name. 2026-10-13: the first (original) row by id, not
				// entityLoad(..., unique), which throws when the name matches more than one row (a database restored from a backup can
				// have a duplicate). The entity name in entityLoadByPk above was also missing its quotes.
				ContentTemplateDbObj = ormExecuteQuery("FROM ContentTemplate WHERE ContentTemplateName = :name ORDER BY ContentTemplateId", { name = arguments.contentTemplate }, true, { maxresults = 1 });
			} else {
				// Either the contentTemplateId or contentTemplate is required here
				return 0;
				abort;
			}
			// There can be one or more themes. Records with null indicate that the output belongs to all themes. If this is the case, we need to delete the other records that have a theme assigned to it.
			if (!len(themeId) or arguments.themeId eq 0) {
				// The object itself, not its id (2026-12-20): ContentTemplateRef is mapped missingRowIgnored, so Hibernate 5 adds a join for its id, which a DELETE can't have.
				ormExecuteQuery("DELETE FROM ContentOutput as ContentOutput WHERE ContentOutput.ContentTemplateRef = :template AND ContentOutput.ThemeRef IS NOT NULL", { template = ContentTemplateDbObj });
			}
			// Allow the users to revert back to the default content by deleting the current records in the db
			if (arguments.revertDesktop or arguments.revertMobile) {
				// The template itself, not its id (as above: an UPDATE can't have the join).
				var revertColumn = arguments.revertDesktop ? "ContentOutput.ContentOutputHtml = ''" : "ContentOutput.ContentOutputMobile = ''";
				var revertTheme = len(arguments.themeId) and arguments.themeId neq 0;
				var revertParams = { template = ContentTemplateDbObj };
				if (revertTheme) {
					revertParams["themeId"] = javacast("int", arguments.themeId);
				}
				ormExecuteQuery("UPDATE ContentOutput as ContentOutput SET #revertColumn#, ContentOutput.Active = false
					WHERE ContentOutput.ContentTemplateRef = :template" & (revertTheme ? " AND ContentOutput.ThemeRef = :themeId" : ""), revertParams);
				// Set a status flag for debugging
				status ="Reverted Content";
			} else {
				// Now, update the content template if the content was supplied or the revert argument is true. This logic requires the templateId or template name
				if (( len(arguments.contentOutputDesktop) or len(arguments.contentOutputMobile) )) {
					// Now, get the current content to determine if we need to update or insert the record
					cfinvoke(method="getContentOutputByContentTemplate", returnvariable="Data") {
						cfinvokeargument(name="pageId", value="2");
						if (len(arguments.contentTemplateId)) {
							cfinvokeargument(name="contentTemplateId", value=arguments.contentTemplateId);
						} else if (len(arguments.contentTemplate)) {
							cfinvokeargument(name="contentTemplate", value=arguments.contentTemplate);
						}
						// A themeId of 0 may be sent when the user selected 'All'. If this is the case, don't pass the themeId. 5.0
						// (2026-10-19): the theme went in as the words "arguments.themeId" under a name the lookup didn't take, so a save
						// updated whichever row came first, whatever its theme; it now finds the row for exactly this theme (or for all
						// themes) and adds one when there is none.
						if (len(arguments.themeId) and arguments.themeId neq 0) {
							cfinvokeargument(name="themeId", value=arguments.themeId);
						}
						cfinvokeargument(name="exactTheme", value="true");
					}
					// Load the content template entity
					if (arrayLen(Data)) {
						ContentOutputDbObj = entityLoadByPk("ContentOutput", Data[1]["ContentOutputId"]);
					} else {
						ContentOutputDbObj = entityNew("ContentOutput");
					}
					// Set the data
					ContentOutputDbObj.setPageRef(arguments.pageId);
					ContentOutputDbObj.setContentTemplateRef(ContentTemplateDbObj);
					// Update the themeId if available
					if (len(arguments.themeId) and arguments.themeId neq 0) {
						ContentOutputDbObj.setThemeRef(arguments.themeId);
					}
					if (len(arguments.contentOutputDesktop)) {
						ContentOutputDbObj.setContentOutputHtml(arguments.contentOutputDesktop);
					}
					if (len(arguments.contentOutputMobile)) {
						ContentOutputDbObj.setContentOutputMobile(arguments.contentOutputMobile);
					}
					ContentOutputDbObj.setActive(arguments.active);
					ContentOutputDbObj.setDate(variables.blog.blogNow());
					// Save it
					entitySave(ContentOutputDbObj);
					// Set a status flag for debugging
					status ="Saved Content";
				}
				// cfif len(arguments.contentOutputDesktop) or len(arguments.contentOutputMobile)
			}
			// cfif arguments.revert
		}
		// Refresh the Galaxie Cache post objects
		// 5.0 (2026-10-19): the type was misspelled 'contentTemplatte', which matches nothing, so a saved footer, menu or pod kept
		// showing its cached copy.
		variables.blog.flushGalaxieCache(type='content', themeId='#arguments.themeId#', contentTemplate="#arguments.contentTemplate#");
		return status;
	}

	// //************************************************************************************************************
	// 		Themes
	// //**************************************************************************************************************

	public array function getThemes(string themeName="", string themeId="", string themeIdList="", string themeIdNotInList="", string kendoTheme="", string themeGenre="", string useTheme="", string selectedTheme="", string modernThemeStyle="") output="false" hint="Returns a query containing all of the categories as well as their count for a specified blog." {
		var Data = [];
		cfquery(name="Data", dbtype="hql") {
			writeOutput(" SELECT new Map (
				ThemeId as ThemeId,
				Theme.ThemeSettingRef.ThemeSettingId as ThemeSettingId,
				ThemeAlias as ThemeAlias,
				ThemeName as ThemeName,
				Theme.KendoThemeRef.KendoThemeId as KendoThemeId,
				Theme.KendoThemeRef.KendoThemeName as KendoTheme,
				Theme.ThemeSettingRef.ContentWidth as ContentWidth,
				Theme.ThemeSettingRef.Breakpoint as Breakpoint,
				0 as ModernThemeStyle,
				Theme.KendoThemeRef.DarkTheme as DarkTheme,
				UseTheme as UseTheme,
				SelectedTheme as SelectedTheme
				)
				FROM
				Theme as Theme
				WHERE 0=0 ");
			if (arguments.themeId neq '') {
				writeOutput(" AND ThemeId = ");
				cfqueryparam(value=arguments.themeId, cfsqltype="cf_sql_integer");
			}
			if (arguments.themeIdList neq '') {
				writeOutput(" AND (ThemeId IN (#themeIdList#)) ");
			}
			if (arguments.themeIdNotInList neq '') {
				writeOutput(" AND (ThemeId NOT IN (#themeIdNotInList#)) ");
			}
			if (arguments.themeName neq '') {
				writeOutput(" AND ThemeName LIKE ");
				cfqueryparam(value="%#arguments.themeName#%", cfsqltype="cf_sql_varchar");
			}
			if (arguments.themeGenre neq '') {
				writeOutput(" AND Theme.ThemeGenre = ");
				cfqueryparam(value=arguments.themeGenre, cfsqltype="cf_sql_varchar");
			}
			if (arguments.kendoTheme neq '') {
				writeOutput(" AND Theme.KendoThemeRef.KendoThemeName = ");
				cfqueryparam(value=arguments.kendoTheme, cfsqltype="cf_sql_bit");
			}
			if (arguments.kendoTheme neq '') {
				writeOutput(" AND Theme.SelectedTheme = ");
				cfqueryparam(value=arguments.kendoTheme, cfsqltype="cf_sql_bit");
			}
			if (arguments.selectedTheme neq '') {
				writeOutput(" AND Theme.SelectedTheme = ");
				cfqueryparam(value=arguments.selectedTheme, cfsqltype="cf_sql_bit");
			}
			if (arguments.useTheme neq '') {
				writeOutput(" AND Theme.UseTheme = ");
				cfqueryparam(value=arguments.useTheme, cfsqltype="cf_sql_bit");
			}
			writeOutput(" ORDER BY Theme.ThemeName ");
		}
		if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
		// Loop through the data and set the modern theme style. ORM does not have reliable case statements.
		cfloop(from="1", to=arrayLen(Data), index="i") {
			// A modern theme has 0 as the breakpoint.
			if (Data[i]["Breakpoint"] eq 0) {
				Data[i]["ModernThemeStyle"] = 1;
			}
		}
		return Data;
	}

	public array function getThemeNameAndId(string themeName="", string themeId="", string themeIdList="", string themeIdNotInList="", string kendoTheme="", string themeGenre="", boolean includeAllLabel="false") output="false" hint="Identical to the get theme query, however, this returns just the theme and themeId. This is used to generate theme dropdowns" {
		var Data = [];
		cfquery(name="Data", dbtype="hql") {
			writeOutput(" SELECT new Map (
				ThemeId as ThemeId,
				ThemeName as ThemeName
				)
				FROM
				Theme as Theme
				WHERE 0=0 ");
			if (arguments.themeId neq '') {
				writeOutput(" AND ThemeId = ");
				cfqueryparam(value=arguments.themeId, cfsqltype="cf_sql_integer");
			}
			if (arguments.themeIdList neq '') {
				writeOutput(" AND (ThemeId IN ( ");
				cfqueryparam(value=arguments.themeIdList, list="Yes", cfsqltype="varchar");
				writeOutput(" )) ");
			}
			if (arguments.themeIdNotInList neq '') {
				writeOutput(" AND (ThemeId NOT IN ( ");
				cfqueryparam(value=arguments.themeIdNotInList, list="Yes", cfsqltype="varchar");
				writeOutput(" )) ");
			}
			if (arguments.themeName neq '') {
				writeOutput(" AND ThemeName LIKE ");
				cfqueryparam(value="%#arguments.themeName#%", cfsqltype="cf_sql_varchar");
			}
			if (arguments.kendoTheme neq '') {
				writeOutput(" AND Theme.KendoThemeRef.KendoThemeName = ");
				cfqueryparam(value=arguments.kendoTheme, cfsqltype="cf_sql_varchar");
			}
			if (arguments.themeGenre neq '') {
				writeOutput(" AND Theme.ThemeGenre = ");
				cfqueryparam(value=arguments.themeGenre, cfsqltype="cf_sql_varchar");
			}
			writeOutput(" ORDER BY Theme.ThemeName ");
		}
		if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
		if (arguments.includeAllLabel) {
			// Create a new struct
			ThemeStruct = structNew();
			// Include 'All' for the themeName with a blank string for the themeId in the new structure.
			ThemeStruct["ThemeName"] = "All";
			ThemeStruct["ThemeId"] = "0";
			// Append the final structure inside of an array.
			arrayPrepend(Data, ThemeStruct);
		}
		// Return the hash map
		return Data;
	}

	public string function getThemeNameAndIdAsJson(string themeName="", string themeId="", string themeIdList="", string themeIdNotInList="", string kendoTheme="", string themeGenre="", boolean includeAllLabel="false") output="false" hint="Identical to the getThemeNameAndId query, however, this returns the theme and themeId as a string. This is used to generate the default value for the theme dropdowns" {
		// Get the data
		cfinvoke(method="getThemeNameAndId", component=this, returnvariable="Data") {
			cfinvokeargument(name="themeName", value=arguments.themeName);
			cfinvokeargument(name="themeId", value=arguments.themeId);
			cfinvokeargument(name="themeIdList", value=arguments.themeIdList);
			cfinvokeargument(name="themeIdNotInList", value=arguments.themeIdNotInList);
			cfinvokeargument(name="kendoTheme", value=arguments.kendoTheme);
			cfinvokeargument(name="themeGenre", value=arguments.themeGenre);
			cfinvokeargument(name="includeAllLabel", value=arguments.includeAllLabel);
		}
		// Loop through the array and get the theme if it exists. We are building a string like so:
		// {"ThemeId": 1,"ThemeName": "Abstract Blue"},...
		cfloop(from="1", to=arrayLen(Data), index="i") {
			// Note: the themeId may be blank
			if (isDefined('Data[i]["ThemeName"]')) {
				if (i gt 1 and len(themeNameAndIdStr)) {
					themeNameAndIdStr = themeNameAndIdStr & ',{"ThemeId":' & Data[i]["ThemeId"] & ',"ThemeName":"' & Data[i]["ThemeId"] & '"}';
				} else {
					themeNameAndIdStr = '{"ThemeId":' & Data[i]["ThemeId"] & ',"ThemeName":"' & Data[i]["ThemeName"] & '"}';
				}
			}
		}
		return themeNameAndIdStr;
	}

	public array function getThemeNames() {
		var Data = [];
		cfquery(name="Data", dbtype="hql") {
			writeOutput(" SELECT new Map (
				ThemeId as ThemeId,
				ThemeAlias as ThemeAlias,
				ThemeName as ThemeName,
				Theme.KendoThemeRef.KendoThemeName as KendoTheme
				)
				FROM
				Theme as Theme
				WHERE
				UseTheme = ");
			cfqueryparam(value="1", cfsqltype="cf_sql_bit");
			writeOutput(" ORDER BY ThemeName ");
		}
		if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
		return Data;
	}

	public string function getSelectedThemeAlias() hint="This will return the ThemeAlias" {
		// Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values.
		var getSelectedThemeAlias = "";
		var theme = "";
		// The Themes window's preview frame (5.0): a signed-in user sees the theme named in previewTheme, whichever theme is in use.
		if (isDefined("url.previewTheme") and variables.blog.getThemeEditor().isPreviewRequest()) {
			return url.previewTheme;
		}
		// Get the selected theme.
		cfquery(name="getSelectedThemeAlias", dbtype="hql") {
			writeOutput(" SELECT new Map (
				ThemeAlias as ThemeAlias
				)
				FROM
				Theme as Theme
				WHERE SelectedTheme = ");
			cfqueryparam(value="1", cfsqltype="cf_sql_integer");
		}
		if (application.oracleEmptyText ?: false) { getSelectedThemeAlias = application.emptyTextObj.fix(getSelectedThemeAlias); }
		// Is a theme selected?
		if (arrayLen(getSelectedThemeAlias)) {
			theme = getSelectedThemeAlias[1]["ThemeAlias"];
			// Is the theme in the URL or cookie?
		} else if (isDefined("URL.theme")) {
			// Drop a cookie to use to store the theme
			cfcookie(name="theme", value=URL.theme);
			theme = URL.theme;
		} else if (isDefined("cookie.theme")) {
			theme = cookie.theme;
		} else if (application.serverProduct eq 'Lucee') {
			// With Lucee, I want the default theme to be golden-gate if the theme is not selected.
			theme = "golden-gate";
		} else {
			// Get a random theme by the day.
			theme = getThemeAliasByDay();
		}
		// Safety check in case something goes wrong.
		if (theme eq "") {
			theme = "delicate-arch";
		}
		// Return it
		return theme;
	}

	public string function getSelectedKendoTheme() hint="This will return the selected kendo theme, or the default kendo theme by day if one is not selected." {
		// Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values.
		var getTheme = "";
		var kendoTheme = "";
		var themeAlias = "";
		// Get the selected theme alias.
		themeAlias = this.getSelectedThemeAlias();
		// Get the theme from the db
		getTheme = application.blog.themes.getTheme(themeAlias=themeAlias);
		// Now get the Kendo theme
		kendoTheme = getTheme[1]["KendoTheme"];
		// Return it
		return kendoTheme;
	}

	// Since we have a bunch of different themes, we am going to show a different theme each day to keep the site looking fresh and to show off the themes.
	public string function getThemeAliasByDay() hint="This will return the ThemeAlias" {
		// Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values.
		var theme = "";
		var thisDay = "";
		// The variables.blog.blogNow() will return the current date minus the offset.
		thisDay = day(application.blog.blogNow());
		theme = "";
		if (thisDay eq 1 or thisDay eq 14 or thisDay eq 27) {
			theme = "zion";
			// default
		} else if (thisDay eq 2 or thisDay eq 15 or thisDay eq 28) {
			theme = "pillars-of-creation";
		} else if (thisDay eq 3 or thisDay eq 16 or thisDay eq 29) {
			theme = "blue-planet";
		} else if (thisDay eq 4 or thisDay eq 17 or thisDay eq 30) {
			theme = "bahama-bank";
		} else if (thisDay eq 5 or thisDay eq 18 or thisDay eq 31) {
			theme = "orion";
		} else if (thisDay eq 6 or thisDay eq 19) {
			theme = "blue-wave";
		} else if (thisDay eq 7 or thisDay eq 20) {
			theme = "blue-wave-dark";
		} else if (thisDay eq 8 or thisDay eq 21) {
			theme = "grand-teton";
		} else if (thisDay eq 9 or thisDay eq 22) {
			theme = "yellowstone";
		} else if (thisDay eq 10 or thisDay eq 23) {
			theme = "mukilteo";
		} else if (thisDay eq 11 or thisDay eq 24) {
			theme = "abstract-blue";
		} else if (thisDay eq 12 or thisDay eq 25) {
			theme = "cobalt";
		} else if (thisDay eq 13 or thisDay eq 26) {
			theme = "sunrise";
		}
		return theme;
	}

	public string function getKendoThemeByTheme(string themeAlias="") {
		// See if the user has selected a theme from the database.
		cfquery(name="Data", dbtype="hql") {
			writeOutput(" SELECT new Map (
				Theme.KendoThemeRef.KendoThemeName as KendoTheme
				)
				FROM
				Theme as Theme
				WHERE ThemeAlias = ");
			cfqueryparam(value=arguments.themeAlias, cfsqltype="cf_sql_varchar");
		}
		if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
		// Return it
		return Data[1]["KendoTheme"];
	}

	public array function getTheme(string themeId="", string themeAlias="") output="false" hint="Returns theme data by the theme id, theme name, or the kendo theme" {
		// Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values.
		var getBlogNameFont = "";
		var getMenuFont = "";
		var i = "";
		var Data = [];
		cfquery(name="Data", dbtype="hql") {
			writeOutput(" SELECT new Map (
				ThemeId as ThemeId,
				ThemeName as Theme,
				ThemeGenre as ThemeGenre,
				UseTheme as UseTheme,
				SelectedTheme as SelectedTheme,
				Theme.KendoThemeRef.KendoThemeId as KendoThemeId,
				Theme.KendoThemeRef.KendoThemeName as KendoTheme,
				Theme.KendoThemeRef.KendoCommonCssFileLocation as KendoCommonCssFileLocation,
				Theme.KendoThemeRef.KendoThemeCssFileLocation as KendoThemeCssFileLocation,
				Theme.KendoThemeRef.KendoThemeMobileCssFileLocation as KendoThemeMobileCssFileLocation,
				Theme.KendoThemeRef.DarkTheme as DarkTheme,
				Theme.ThemeSettingRef.ThemeSettingId as ThemeSettingId,
				Theme.ThemeSettingRef.Breakpoint as Breakpoint,
				0 as ModernThemeStyle,
				Theme.ThemeSettingRef.FontRef.FontId as FontId,
				Theme.ThemeSettingRef.FontRef.FontName as Font,
				Theme.ThemeSettingRef.FontRef.FontType as FontType,
				Theme.ThemeSettingRef.FontSize as FontSize,
				Theme.ThemeSettingRef.FontSizeMobile as FontSizeMobile,
				Theme.ThemeSettingRef.ContentWidth as ContentWidth,
				Theme.ThemeSettingRef.MainContainerWidth as MainContainerWidth,
				Theme.ThemeSettingRef.SideBarContainerWidth as SideBarContainerWidth,
				Theme.ThemeSettingRef.SiteOpacity as SiteOpacity,
				Theme.ThemeSettingRef.WebPImagesIncluded as WebPImagesIncluded,
				Theme.ThemeSettingRef.CustomHeaderHtml as CustomHeaderHtml,
				Theme.ThemeSettingRef.CustomHeaderHtmlApplyAcrossThemes as CustomHeaderHtmlApplyAcrossThemes,
				Theme.ThemeSettingRef.FavIconHtml as FavIconHtml,
				Theme.ThemeSettingRef.FavIconHtmlApplyAcrossThemes as FavIconHtmlApplyAcrossThemes,
				Theme.ThemeSettingRef.IncludeBackgroundImages as IncludeBackgroundImages,
				Theme.ThemeSettingRef.BlogBackgroundImage as BlogBackgroundImage,
				Theme.ThemeSettingRef.BlogBackgroundImageMobile as BlogBackgroundImageMobile,
				Theme.ThemeSettingRef.BlogBackgroundImageRepeat as BlogBackgroundImageRepeat,
				Theme.ThemeSettingRef.BlogBackgroundImagePosition as BlogBackgroundImagePosition,
				Theme.ThemeSettingRef.BlogBackgroundColor as BlogBackgroundColor,
				Theme.ThemeSettingRef.HeaderBackgroundColor as HeaderBackgroundColor,
				Theme.ThemeSettingRef.HeaderBackgroundImage as HeaderBackgroundImage,
				Theme.ThemeSettingRef.HeaderBodyDividerImage as HeaderBodyDividerImage,
				Theme.ThemeSettingRef.StretchHeaderAcrossPage as StretchHeaderAcrossPage,
				Theme.ThemeSettingRef.AlignBlogMenuWithBlogContent as AlignBlogMenuWithBlogContent,
				Theme.ThemeSettingRef.TopMenuAlign as TopMenuAlign,
				Theme.ThemeSettingRef.MenuFontRef as MenuFontId,
				'' as MenuFont,
				'' as MenuFontType,
				Theme.ThemeSettingRef.MenuBackgroundImage as MenuBackgroundImage,
				Theme.ThemeSettingRef.CoverKendoMenuWithMenuBackgroundImage as CoverKendoMenuWithMenuBackgroundImage,
				Theme.ThemeSettingRef.LogoImageMobile as LogoImageMobile,
				Theme.ThemeSettingRef.LogoMobileWidth as LogoMobileWidth,
				Theme.ThemeSettingRef.LogoImage as LogoImage,
				Theme.ThemeSettingRef.LogoPaddingTop as LogoPaddingTop,
				Theme.ThemeSettingRef.LogoPaddingRight as LogoPaddingRight,
				Theme.ThemeSettingRef.LogoPaddingLeft as LogoPaddingLeft,
				Theme.ThemeSettingRef.LogoPaddingBottom as LogoPaddingBottom,
				Theme.ThemeSettingRef.DefaultLogoImageForSocialMediaShare as DefaultLogoImageForSocialMediaShare,
				Theme.ThemeSettingRef.BlogNameFontRef as BlogNameFontId,
				'' as BlogNameFont,
				'' as BlogNameFontType,
				Theme.ThemeSettingRef.DisplayBlogName as DisplayBlogName,
				Theme.ThemeSettingRef.BlogNameTextColor as BlogNameTextColor,
				Theme.ThemeSettingRef.BlogNameFontSize as BlogNameFontSize,
				Theme.ThemeSettingRef.BlogNameFontSizeMobile as BlogNameFontSizeMobile,
				Theme.ThemeSettingRef.FooterImage as FooterImage,
				Theme.ThemeSettingRef.TailEndScripts as TailEndScripts,
				Theme.ThemeSettingRef.TailEndScriptsApplyAcrossThemes as TailEndScriptsApplyAcrossThemes
				)
				FROM
				Theme as Theme
				WHERE 0 = 0 ");
			if (arguments.themeId neq '' and isSimpleValue(arguments.themeId)) {
				writeOutput(" AND Theme.ThemeId = #arguments.themeId# ");
			} else if (arguments.themeAlias neq '') {
				writeOutput(" AND Theme.ThemeAlias = ");
				cfqueryparam(value=arguments.themeAlias, cfsqltype="cf_sql_varchar");
			}
		}
		if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
		// Error handling. Use the delicate arch theme if there is no data
		if (not arrayLen(Data)) {
			cfquery(name="Data", dbtype="hql") {
				writeOutput(" SELECT new Map (
					ThemeId as ThemeId,
					ThemeName as Theme,
					ThemeGenre as ThemeGenre,
					UseTheme as UseTheme,
					SelectedTheme as SelectedTheme,
					Theme.KendoThemeRef.KendoThemeId as KendoThemeId,
					Theme.KendoThemeRef.KendoThemeName as KendoTheme,
					Theme.KendoThemeRef.KendoCommonCssFileLocation as KendoCommonCssFileLocation,
					Theme.KendoThemeRef.KendoThemeCssFileLocation as KendoThemeCssFileLocation,
					Theme.KendoThemeRef.KendoThemeMobileCssFileLocation as KendoThemeMobileCssFileLocation,
					Theme.KendoThemeRef.DarkTheme as DarkTheme,
					Theme.ThemeSettingRef.ThemeSettingId as ThemeSettingId,
					Theme.ThemeSettingRef.Breakpoint as Breakpoint,
					0 as ModernThemeStyle,
					Theme.ThemeSettingRef.FontRef.FontId as FontId,
					Theme.ThemeSettingRef.FontRef.FontName as Font,
					Theme.ThemeSettingRef.FontRef.FontType as FontType,
					Theme.ThemeSettingRef.FontSize as FontSize,
					Theme.ThemeSettingRef.FontSizeMobile as FontSizeMobile,
					Theme.ThemeSettingRef.ContentWidth as ContentWidth,
					Theme.ThemeSettingRef.MainContainerWidth as MainContainerWidth,
					Theme.ThemeSettingRef.SideBarContainerWidth as SideBarContainerWidth,
					Theme.ThemeSettingRef.SiteOpacity as SiteOpacity,
					Theme.ThemeSettingRef.WebPImagesIncluded as WebPImagesIncluded,
					Theme.ThemeSettingRef.FavIconHtml as FavIconHtml,
					Theme.ThemeSettingRef.IncludeBackgroundImages as IncludeBackgroundImages,
					Theme.ThemeSettingRef.BlogBackgroundImage as BlogBackgroundImage,
					Theme.ThemeSettingRef.BlogBackgroundImageMobile as BlogBackgroundImageMobile,
					Theme.ThemeSettingRef.BlogBackgroundImageRepeat as BlogBackgroundImageRepeat,
					Theme.ThemeSettingRef.BlogBackgroundImagePosition as BlogBackgroundImagePosition,
					Theme.ThemeSettingRef.BlogBackgroundColor as BlogBackgroundColor, ");
				writeOutput(" '' as HeaderBackgroundColor,
					Theme.ThemeSettingRef.HeaderBackgroundImage as HeaderBackgroundImage,
					Theme.ThemeSettingRef.HeaderBodyDividerImage as HeaderBodyDividerImage,
					Theme.ThemeSettingRef.StretchHeaderAcrossPage as StretchHeaderAcrossPage,
					Theme.ThemeSettingRef.AlignBlogMenuWithBlogContent as AlignBlogMenuWithBlogContent,
					Theme.ThemeSettingRef.TopMenuAlign as TopMenuAlign,
					Theme.ThemeSettingRef.MenuFontRef as MenuFontId,
					'' as MenuFont,
					'' as MenuFontType,
					Theme.ThemeSettingRef.MenuBackgroundImage as MenuBackgroundImage,
					Theme.ThemeSettingRef.CoverKendoMenuWithMenuBackgroundImage as CoverKendoMenuWithMenuBackgroundImage,
					Theme.ThemeSettingRef.LogoImageMobile as LogoImageMobile,
					Theme.ThemeSettingRef.LogoMobileWidth as LogoMobileWidth,
					Theme.ThemeSettingRef.LogoImage as LogoImage,
					Theme.ThemeSettingRef.LogoPaddingTop as LogoPaddingTop,
					Theme.ThemeSettingRef.LogoPaddingRight as LogoPaddingRight,
					Theme.ThemeSettingRef.LogoPaddingLeft as LogoPaddingLeft,
					Theme.ThemeSettingRef.LogoPaddingBottom as LogoPaddingBottom,
					Theme.ThemeSettingRef.DefaultLogoImageForSocialMediaShare as DefaultLogoImageForSocialMediaShare,
					Theme.ThemeSettingRef.BlogNameFontRef as BlogNameFontId,
					'' as BlogNameFont,
					'' as BlogNameFontType,
					Theme.ThemeSettingRef.DisplayBlogName as DisplayBlogName,
					Theme.ThemeSettingRef.BlogNameTextColor as BlogNameTextColor,
					Theme.ThemeSettingRef.BlogNameFontSize as BlogNameFontSize,
					Theme.ThemeSettingRef.BlogNameFontSizeMobile as BlogNameFontSizeMobile,
					Theme.ThemeSettingRef.FooterImage as FooterImage
					)
					FROM
					Theme as Theme
					WHERE 0 = 0
					AND Theme.ThemeId = 11 ");
			}
			if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
		}
		// We need to extract font information for the blog name and menu fonts. Only do this if there are theme records.
		if (arrayLen(Data)) {
			getMenuFont = application.blog.themes.getFont(fontId=Data[1]["MenuFontId"]);
			if (arrayLen(getMenuFont)) {
				// Set the value
				Data[1]["MenuFont"] = getMenuFont[1]["Font"];
				Data[1]["MenuFontType"] = getMenuFont[1]["FontType"];
			} else {
				Data[1]["MenuFont"] = '';
				Data[1]["MenuFontType"] = '';
			}
			getBlogNameFont = application.blog.themes.getFont(fontId=Data[1]["BlogNameFontId"]);
			if (arrayLen(getBlogNameFont)) {
				// Set the value
				Data[1]["BlogNameFont"] = getBlogNameFont[1]["Font"];
				Data[1]["BlogNameFontType"] = getBlogNameFont[1]["FontType"];
			} else {
				Data[1]["BlogNameFont"] = '';
				Data[1]["BlogNameFontType"] = '';
			}
		}
		// Loop through the data and set the modern theme style. ORM does not have reliable case statements.
		cfloop(from="1", to=arrayLen(Data), index="i") {
			// A modern theme has 0 as the breakpoint.
			if (Data[i]["Breakpoint"] eq 0) {
				Data[i]["ModernThemeStyle"] = 1;
			}
		}
		// The Themes window's preview frame (5.0): the look being edited, laid over the saved one.
		if (isDefined("url.previewLook")) {
			Data = variables.blog.getThemeEditor().applyDraft(Data);
		}
		return Data;
	}

	public string function getThemeList() output="false" hint="Returns a list of themes. Used to validate if the theme is unique when creating a new theme." {
		param name="local.themeList" default="";
		var Data = [];
		cfquery(name="Data", dbtype="hql") {
			writeOutput(" SELECT new Map (
				ThemeName as Theme
				)
				FROM
				Theme as Theme
				ORDER BY ThemeName ");
		}
		if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
		// Loop through the data and build the list
		if (arrayLen(Data)) {
			// Loop through the array and set the subscribe flag to false.
			cfloop(from="1", to=arrayLen(Data), index="i") {
				themeList = listAppend(themeList, Data[i]["Theme"]);
			}
		}
		return themeList;
	}

	public array function getKendoThemes(string kendoThemeId="", string kendoTheme="") output="false" hint="Returns the kendo themes" {
		var Data = [];
		cfquery(name="Data", dbtype="hql") {
			writeOutput(" SELECT new Map (
				KendoThemeId as KendoThemeId,
				KendoTheme.KendoThemeName as KendoTheme,
				KendoCommonCssFileLocation as KendoCommonCssFileLocation,
				KendoThemeCssFileLocation as KendoThemeCssFileLocation,
				KendoThemeMobileCssFileLocation as KendoThemeMobileCssFileLocation,
				DarkTheme as DarkTheme
				)
				FROM
				KendoTheme as KendoTheme ");
			writeOutput(" WHERE KendoThemeId < 15 ");
			if (arguments.kendoThemeId neq '' and isNumeric(arguments.kendoThemeId) and len(arguments.kendoThemeId) lt 5) {
				writeOutput(" AND KendoTheme.KendoThemeId = #arguments.kendoThemeId# ");
			} else if (arguments.kendoTheme neq '') {
				writeOutput(" AND KendoTheme.KendoThemeName = ");
				cfqueryparam(value=arguments.kendoTheme, cfsqltype="cf_sql_varchar");
			}
			writeOutput(" ORDER BY KendoTheme.KendoThemeName ");
		}
		if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
		return Data;
	}

	public string function getLogoPathByTheme(string themeId="" hint="Either the themeId, theme, or kendoTheme is required", string themeName="") output="false" hint="Returns the path of the logo. This is used for branding purposes, such as placing the logo in our correspondence." {
		// Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values.
		var Data = "";
		var logoImage = "";
		var themeAlias = "";
		// First we need to get the theme if it has not been passed
		if (arguments.themeId eq '' and arguments.themeName eq '') {
			themeAlias = application.blog.themes.getSelectedThemeAlias();
		}
		cfquery(name="Data", dbtype="hql") {
			writeOutput(" SELECT new Map (
				Theme.ThemeSettingRef.LogoImage as LogoImage
				)
				FROM
				Theme as Theme
				WHERE 0 = 0 ");
			if (arguments.themeId neq '') {
				writeOutput(" AND Theme.ThemeId = ");
				cfqueryparam(value=arguments.themeId);
			} else if (arguments.themeName neq '') {
				writeOutput(" AND Theme.ThemeName = ");
				cfqueryparam(value=arguments.themeName, cfsqltype="cf_sql_varchar");
			} else {
				writeOutput(" AND Theme.ThemeAlias = ");
				cfqueryparam(value=themeAlias, cfsqltype="cf_sql_varchar");
			}
		}
		if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
		if (arrayLen(Data)) {
			logoImage = Data[1]["LogoImage"];
		} else {
			logoImage = "";
		}
		return logoImage;
	}

	function getPrimaryColorsByTheme(required any kendoTheme hint="Pass in the Kendo theme name.", required any setting hint="What setting name do you want to see?") {
		// Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values.
		var accentColor = "";
		var alternateBgColor = "";
		var baseColor = "";
		var buttonAccentColor = "";
		var contentBgColor = "";
		var contentBorderColor = "";
		var error = "";
		var headerBgColor = "";
		var headerTextColor = "";
		var hoverBgColor = "";
		var hoverBorderColor = "";
		var info = "";
		var selectedTextColor = "";
		var success = "";
		var textColor = "";
		var warning = "";
		switch (kendoTheme) {
			case "black":
				buttonAccentColor = "db4240";
				accentColor = "0066cc";
				baseColor = "292525";
				headerBgColor = "292525";
				headerTextColor = "fff";
				hoverBgColor = "3d3d3d";
				hoverBorderColor = "4d4d4d";
				textColor = "ffffff";
				selectedTextColor = "ffffff";
				contentBgColor = "4d4d4d";
				contentBorderColor = "000";
				alternateBgColor = "555";
				error = "db4240";
				warning = "ffc000";
				success = "2b893c";
				info = "0066cc";
				break;
			case "blueOpal":
				buttonAccentColor = "0066cc";
				accentColor = "326891";
				baseColor = "fff";
				headerBgColor = "E3EFF7";
				headerTextColor = "000";
				hoverBgColor = "A1D6F7";
				hoverBorderColor = "3d3d3d";
				textColor = "000";
				selectedTextColor = "fff";
				contentBgColor = "fff";
				contentBorderColor = "a3d0e4";
				alternateBgColor = "e6f2f8";
				error = "db4240";
				warning = "ffb400";
				success = "37b400";
				info = "0066cc";
				break;
			case "bootstrap":
				buttonAccentColor = "428bca";
				accentColor = "428bca";
				baseColor = "fff";
				headerBgColor = "f5f5f5";
				headerTextColor = "333333";
				hoverBgColor = "ebebeb";
				hoverBorderColor = "333333";
				textColor = "333333";
				selectedTextColor = "fff";
				contentBgColor = "fff";
				contentBorderColor = "dfdfdf";
				alternateBgColor = "f5f5f5";
				error = "ffe0d9";
				warning = "fbeed5";
				success = "eaf7ec";
				info = "e5f5fa";
				break;
			case "default":
				buttonAccentColor = "0066cc";
				accentColor = "f35800";
				// Contrast issue according to Google Lighthouse
				baseColor = "fff";
				headerBgColor = "eae8e8";
				headerTextColor = "000";
				hoverBgColor = "bcb4b0";
				hoverBorderColor = "3d3d3d";
				textColor = "000";
				selectedTextColor = "fff";
				contentBgColor = "fff";
				contentBorderColor = "d5d5d5";
				alternateBgColor = "f1f1f1";
				error = "db4240";
				warning = "ffc000";
				success = "37b400";
				info = "0066cc";
				break;
			case "flat":
				buttonAccentColor = "0066cc";
				accentColor = "10c4b2";
				// Contrast issue according to Google Lighthouse
				baseColor = "fff";
				headerBgColor = "363940";
				headerTextColor = "fff";
				hoverBgColor = "2eb3a6";
				hoverBorderColor = "3d3d3d";
				textColor = "000";
				selectedTextColor = "fff";
				contentBgColor = "fff";
				contentBorderColor = "fff";
				alternateBgColor = "f5f5f5";
				error = "ffdfd7";
				warning = "fff4d7";
				success = "eefbf0";
				info = "e6f9ff";
				break;
			case "highContrast":
				buttonAccentColor = "0066cc";
				accentColor = "870074";
				baseColor = "2B232B";
				headerBgColor = "2c232b";
				headerTextColor = "fff";
				hoverBgColor = "a7008f";
				hoverBorderColor = "3d3d3d";
				textColor = "ffffff";
				selectedTextColor = "fff";
				contentBgColor = "2c232b";
				contentBorderColor = "674c63";
				alternateBgColor = "2c232b";
				error = "be5138";
				warning = "e9a71d";
				success = "2b893c";
				info = "007da7";
				break;
			case "material":
				buttonAccentColor = "0066cc";
				accentColor = "5e6cbf";
				baseColor = "fff";
				headerBgColor = "fafafa";
				headerTextColor = "000";
				hoverBgColor = "ebebeb";
				hoverBorderColor = "3d3d3d";
				textColor = "000";
				selectedTextColor = "fff";
				contentBgColor = "fff";
				contentBorderColor = "e6e6e6";
				alternateBgColor = "F2F2F1";
				error = "ffcdd2";
				warning = "fdefba";
				success = "c8e6c9";
				info = "bbdefb";
				break;
			case "materialBlack":
				buttonAccentColor = "0066cc";
				accentColor = "3f51b5";
				baseColor = "363636";
				headerBgColor = "5a5a5a";
				headerTextColor = "fff";
				hoverBgColor = "606060";
				hoverBorderColor = "3d3d3d";
				textColor = "fff";
				selectedTextColor = "fff";
				contentBgColor = "363636";
				contentBorderColor = "4d4d4d";
				alternateBgColor = "5a5a5a";
				error = "c93b31";
				warning = "cdaa1d";
				success = "429246";
				info = "207ec8";
				break;
			case "metro":
				buttonAccentColor = "0066cc";
				accentColor = "7ea700";
				baseColor = "fff";
				headerBgColor = "fff";
				headerTextColor = "000";
				hoverBgColor = "8ebc00";
				hoverBorderColor = "3d3d3d";
				textColor = "000";
				selectedTextColor = "fff";
				contentBgColor = "fff";
				contentBorderColor = "dbdbdb";
				alternateBgColor = "f5f5f5";
				error = "ffb8a9";
				warning = "ffe44d";
				success = "ddffd0";
				info = "d0f8ff";
				break;
			case "moonlight":
				buttonAccentColor = "0066cc";
				accentColor = "f4af03";
				baseColor = "424550";
				headerBgColor = "1f2a35";
				headerTextColor = "fff";
				hoverBgColor = "62656F";
				hoverBorderColor = "3d3d3d";
				textColor = "fff";
				selectedTextColor = "000";
				contentBgColor = "484c58";
				contentBorderColor = "232d36";
				alternateBgColor = "484c58";
				error = "be5138";
				warning = "ea9d07";
				success = "2b893c";
				info = "0c779b";
				break;
			case "nova":
				buttonAccentColor = "e51a5f";
				accentColor = "de0010";
				// ff5763
				baseColor = "fafafa";
				headerBgColor = "fafafa";
				headerTextColor = "000";
				hoverBgColor = "f5f6f6";
				hoverBorderColor = "FAFAFA";
				textColor = "000";
				selectedTextColor = "fff";
				contentBgColor = "fff";
				contentBorderColor = "FAFAFA";
				alternateBgColor = "fafafa";
				error = "ffbfc4";
				warning = "ffecc7";
				success = "a5d6a7";
				info = "80deea";
				break;
			case "office365":
				buttonAccentColor = "0066cc";
				accentColor = "005b9d";
				baseColor = "fff";
				headerBgColor = "fff";
				headerTextColor = "000";
				hoverBgColor = "f4f4f4";
				hoverBorderColor = "c9c9c9";
				textColor = "000";
				selectedTextColor = "fff";
				contentBgColor = "fff";
				contentBorderColor = "ffff0";
				alternateBgColor = "fff";
				error = "fccbc7";
				warning = "fff19d";
				success = "cbe9cc";
				info = "bbd9f7";
				break;
			case "silver":
				buttonAccentColor = "0066cc";
				accentColor = "1777b4";
				// Darkened 1984c8 by 10% for Google Lighthouse score
				baseColor = "fff";
				headerBgColor = "f3f3f4";
				headerTextColor = "000";
				hoverBgColor = "b6bdca";
				hoverBorderColor = "F6F6F6";
				textColor = "000";
				selectedTextColor = "fff";
				contentBgColor = "fff";
				contentBorderColor = "dedee0";
				alternateBgColor = "fbfbfb";
				error = "d92800";
				warning = "ff9800";
				success = "3ea44e";
				info = "2498bc";
				break;
			case "uniform":
				buttonAccentColor = "0066cc";
				accentColor = "747474";
				baseColor = "fff";
				headerBgColor = "f5f5f5";
				headerTextColor = "000";
				hoverBgColor = "F6F6F6";
				hoverBorderColor = "F6F6F6";
				textColor = "000";
				selectedTextColor = "FFF";
				contentBgColor = "fff";
				contentBorderColor = "dedee0";
				alternateBgColor = "f5f5f5";
				error = "d92800";
				warning = "ff9800";
				success = "3ea44e";
				info = "2498bc";
				break;
			default:
				buttonAccentColor = "0066cc";
				accentColor = "f35800";
				// Contrast issue according to Google Lighthouse
				baseColor = "fff";
				headerBgColor = "eae8e8";
				headerTextColor = "000";
				hoverBgColor = "bcb4b0";
				hoverBorderColor = "3d3d3d";
				textColor = "000";
				selectedTextColor = "fff";
				contentBgColor = "fff";
				contentBorderColor = "d5d5d5";
				alternateBgColor = "f1f1f1";
				error = "db4240";
				warning = "ffc000";
				success = "37b400";
				info = "0066cc";
				break;
		}
		// Return the setting that was requested
		// The setting is one of the variables set above (unscoped: the local scope on BoxLang, variables on Adobe ColdFusion and Lucee). No evaluate() (2026-11-01).
		return structKeyExists(local, arguments.setting) ? local[arguments.setting] : variables[arguments.setting];
	}

	// 2026-10-01: complementary/rotated-hue color helpers, for seeding the fallback CSS gradients
	// (Image.cfc's generateHeroArt()/generateAnimationDefault()) off the live Kendo theme's own accentColor instead of
	// a fixed hardcoded palette unrelated to the theme. Both go through java.awt.Color's RGBtoHSB/HSBtoRGB static
	// methods - Lucee/CF run on the JVM, so this needs no external color library, just RGB -> HSB -> rotate hue ->
	// RGB back.
	public string function getComplementaryColor(required string hexColor hint="6-digit hex, no leading ##, e.g. '326891' - same convention getPrimaryColorsByTheme() already returns.") output="false" hint="Returns the complementary color (180 degrees opposite on the color wheel) of a hex color, via java.awt.Color - no external library needed on the JVM." {
		var javaColor = createObject("java", "java.awt.Color");
		var rgb = javaColor.decode("##" & arguments.hexColor);
		var hsb = javaColor.RGBtoHSB(rgb.getRed(), rgb.getGreen(), rgb.getBlue(), javaCast("null", ""));
		// CFML's mod operator truncates both operands to integers before computing - fine for whole numbers,
		// but it silently collapses every fractional hue (0.0-1.0) to 0 here, which made every rotated color come
		// out identical during live testing. int() truncation is a safe floor for a non-negative value, so
		// subtracting it is a correct floating-point-safe "mod 1".
		var rotatedHue = hsb[1] + 0.5;
		rotatedHue = rotatedHue - int(rotatedHue);
		var complementRgb = javaColor.HSBtoRGB(javaCast("float", rotatedHue), hsb[2], hsb[3]);
		return right("000000" & formatBaseN(bitAnd(complementRgb, 16777215), 16), 6);
	}

	public array function getRotatedThemeColors(required string kendoTheme, numeric count="8") output="false" hint="Returns 'count' colors evenly spaced around the color wheel, starting from the theme's own accentColor (getPrimaryColorsByTheme) - same java.awt.Color HSB approach as getComplementaryColor(), generalized to any rotation step. Used to seed the fallback-gradient palette so generated art stays on-theme, keyed deterministically off postId the same way the palette it replaces already was." {
		var baseColor = getPrimaryColorsByTheme(kendoTheme=arguments.kendoTheme, setting="accentColor");
		var javaColor = createObject("java", "java.awt.Color");
		var rgb = javaColor.decode("##" & baseColor);
		var hsb = javaColor.RGBtoHSB(rgb.getRed(), rgb.getGreen(), rgb.getBlue(), javaCast("null", ""));
		var colors = [];
		var i = 0;
		var thisRgb = 0;
		var rotatedHue = 0;
		cfloop(from="0", to=arguments.count - 1, index="i") {
			// Same floating-point-safe "mod 1" as getComplementaryColor() above - CFML's mod operator
			// truncates to integers and silently collapses every fractional hue to 0.
			rotatedHue = hsb[1] + (i / arguments.count);
			rotatedHue = rotatedHue - int(rotatedHue);
			thisRgb = javaColor.HSBtoRGB(javaCast("float", rotatedHue), hsb[2], hsb[3]);
			arrayAppend(colors, right("000000" & formatBaseN(bitAnd(thisRgb, 16777215), 16), 6));
		}
		return colors;
	}

	public string function saveTheme(string themeId="" hint="Either the themeId, theme, or kendoTheme is required", string kendoThemeId="", string theme="", string useTheme="", string selectedTheme="", string darkTheme="", string kendoCommonCssFileLocation="", string kendoThemeCssFileLocation="", string kendoThemeMobileCssFileLocation="", string fontId="", string menuFontId="", string blogNameFontId="", string contentWidth="", string mainContainerWidth="", string sideBarContainerWidth="", string includeBackgroundImages="", string blogBackgroundImage="", string blogBackgroundImageMobile="", string blogBackgroundImageRepeat="", string blogBackgroundImagePosition="", string siteOpacity="", string stretchHeaderAcrossPage="", string headerBackgroundImage="", string headerBodyDividerImage="", string blogNameTextColor="", string blogNameFontSize="", string blogNameFontSizeMobile="", string alignBlogMenuWithBlogContent="", string topMenuAlign="", string menuBackgroundImage="", string coverKendoMenuWithMenuBackgroundImage="", string breakpoint="", string logoImage="", string logoImageMobile="", string logoMobileWidth="", string logoPaddingTop="", string logoPaddingRight="", string logoPaddingLeft="", string logoPaddingBottom="", string defaultLogoImageForSocialMediaShare="", string footerImage="") output="false" hint="Updates the theme database" {
		// The following 3 args are checkboxes
		// Kendo Theme settings
		// Fonts
		// Container dimensions
		// Backgrounds
		// Header
		// Title
		// Menu
		// Responsive breakpoint
		// Logos
		// Footer
		transaction {
			// First, if a theme was selected, deselect any other selected themes. There can only be on selected theme.
			if (len(arguments.selectedTheme)) {
				cfquery(name="selectNoTheme", dbtype="hql") {
					writeOutput(" UPDATE Theme
						SET SelectedTheme = false
						WHERE SelectedTheme = true ");
				}
			}
			// Updating current theme records
			if (len(arguments.themeId)) {
				// Load the theme entity
				ThemeDbObj = entityLoadByPK("Theme", arguments.themeId);
				// Load the Kendo Theme entity
				if (len(arguments.kendoThemeId)) {
					// Change the Kendo theme ref column if the kendoThemeId was send in
					// 5.0 (2026-10-20): this was "setKendoThemeRef = arguments.kendoThemeId", an assignment rather than a call, so a new
					// Kendo theme was never saved.
					ThemeDbObj.setKendoThemeRef(entityLoadByPK("KendoTheme", arguments.kendoThemeId));
				}
				// And load the KendoTheme entity. Note: the getKendoThemeRef() will retrive the KendoTheme object, and the getKendoThemeId() is a method in this object to get its Id.
				KendoThemeDbObj = entityLoadByPK("KendoTheme", ThemeDbObj.getKendoThemeRef().getKendoThemeId());
				// The ThemeSetting entity has a one to one relationship with the Theme table. Note: the getThemeSettingRef() will get the ThemeSettingObject, and the getThemeSettingId() will retrieve the ThemeSettingId.
				ThemeSettingDbObj = entityLoadByPK("ThemeSetting", ThemeDbObj.getThemeSettingRef().getThemeSettingId());
				// Create a new theme from an existing theme.
			} else {
				// Create a new theme entity
				ThemeDbObj = entityNew("Theme");
				// Load the Kendo theme entity
				KendoThemeDbObj = entityLoadByPK("KendoTheme", arguments.kendoThemeId);
				// Set the Kendo theme ref in the Theme table
				ThemeDbObj.setKendoThemeRef(KendoThemeDbObj);
				// Create a new theme setting entity. The ThemeSetting entity has a one to one relationship with the Theme table.
				ThemeSettingDbObj = entityNew("ThemeSetting");
				// Set the theme setting reference in the Theme table
				ThemeDbObj.setThemeSettingRef(ThemeSettingDbObj);
				// And finally, load the blog entity. This is not functional at the moment to have several blogs on a site, but the logic is in the database.
				BlogDbObj = entityLoadByPk("Blog", 1);
				// Set the blog ref the Theme table
				ThemeDbObj.setBlogRef(BlogDbObj);
			}
			// Set the data
			if (len(arguments.theme)) {
				ThemeDbObj.setThemeName(arguments.theme);
				ThemeDbObj.setThemeAlias(variables.blog.makeAlias(arguments.theme));
			}
			// Theme table properties
			if (len(arguments.useTheme)) {
				ThemeDbObj.setUseTheme(true);
			}
			if (len(arguments.selectedTheme)) {
				// Select the theme.
				ThemeDbObj.setSelectedTheme(true);
			}
			ThemeDbObj.setDate(variables.blog.blogNow());
			// Kendo Theme settings
			if (len(arguments.kendoCommonCssFileLocation)) {
				KendoThemeDbObj.setKendoCommonCssFileLocation(arguments.kendoCommonCssFileLocation);
			}
			if (len(arguments.kendoThemeCssFileLocation)) {
				KendoThemeDbObj.setKendoThemeCssFileLocation(arguments.kendoThemeCssFileLocation);
			}
			if (len(arguments.kendoThemeMobileCssFileLocation)) {
				KendoThemeDbObj.setKendoThemeMobileCssFileLocation(arguments.kendoThemeMobileCssFileLocation);
			}
			if (len(arguments.darkTheme)) {
				KendoThemeDbObj.setDarkTheme(arguments.darkTheme);
			}
			// Responsive breakpoint
			if (len(arguments.breakpoint)) {
				ThemeSettingDbObj.setBreakpoint(arguments.breakpoint);
			}
			// Fonts
			if (len(arguments.fontId)) {
				// Load the font entity. This only needs to be done for the fontId. The other font properties (menuFontId and blogNameFontId) do not need the objects loaded.
				FontDbObj = entityLoadByPk("Font", arguments.fontId);
				ThemeSettingDbObj.setFontRef(FontDbObj);
			}
			if (len(arguments.menuFontId)) {
				ThemeSettingDbObj.setMenuFontRef(arguments.menuFontId);
			}
			if (len(arguments.blogNameFontId)) {
				ThemeSettingDbObj.setBlogNameFontRef(arguments.blogNameFontId);
			}
			// Container dimensions
			if (len(arguments.contentWidth)) {
				ThemeSettingDbObj.setContentWidth(arguments.contentWidth);
			}
			if (len(arguments.mainContainerWidth)) {
				ThemeSettingDbObj.setMainContainerWidth(arguments.mainContainerWidth);
			}
			if (len(arguments.sideBarContainerWidth)) {
				ThemeSettingDbObj.setSideBarContainerWidth(arguments.sideBarContainerWidth);
			}
			// Backgrounds
			if (len(arguments.includeBackgroundImages)) {
				ThemeSettingDbObj.setIncludeBackgroundImages(arguments.includeBackgroundImages);
			}
			if (len(arguments.blogBackgroundImage)) {
				ThemeSettingDbObj.setBlogBackgroundImage(arguments.blogBackgroundImage);
			}
			if (len(arguments.blogBackgroundImageMobile)) {
				ThemeSettingDbObj.setBlogBackgroundImageMobile(arguments.blogBackgroundImageMobile);
			}
			if (len(arguments.blogBackgroundImageRepeat)) {
				ThemeSettingDbObj.setBlogBackgroundImageRepeat(arguments.blogBackgroundImageRepeat);
			}
			if (len(arguments.blogBackgroundImagePosition)) {
				ThemeSettingDbObj.setBlogBackgroundImagePosition(arguments.blogBackgroundImagePosition);
			}
			if (len(arguments.siteOpacity)) {
				ThemeSettingDbObj.setSiteOpacity(arguments.siteOpacity);
			}
			// Header
			if (len(arguments.stretchHeaderAcrossPage)) {
				ThemeSettingDbObj.setStretchHeaderAcrossPage(arguments.stretchHeaderAcrossPage);
			}
			if (len(arguments.headerBackgroundImage)) {
				ThemeSettingDbObj.setHeaderBackgroundImage(arguments.headerBackgroundImage);
			}
			if (len(arguments.headerBodyDividerImage)) {
				ThemeSettingDbObj.setHeaderBodyDividerImage(arguments.headerBodyDividerImage);
			}
			// Title
			if (len(arguments.blogNameTextColor)) {
				ThemeSettingDbObj.setBlogNameTextColor(arguments.blogNameTextColor);
			}
			if (len(arguments.blogNameFontSize)) {
				ThemeSettingDbObj.setBlogNameFontSize(arguments.blogNameFontSize);
			}
			if (len(arguments.blogNameFontSizeMobile)) {
				ThemeSettingDbObj.setBlogNameFontSizeMobile(arguments.blogNameFontSizeMobile);
			}
			// Menu
			if (len(arguments.alignBlogMenuWithBlogContent)) {
				ThemeSettingDbObj.setAlignBlogMenuWithBlogContent(arguments.alignBlogMenuWithBlogContent);
			}
			if (len(arguments.topMenuAlign)) {
				ThemeSettingDbObj.setTopMenuAlign(arguments.topMenuAlign);
			}
			if (len(arguments.menuBackgroundImage)) {
				ThemeSettingDbObj.setMenuBackgroundImage(arguments.menuBackgroundImage);
			}
			if (len(arguments.coverKendoMenuWithMenuBackgroundImage)) {
				ThemeSettingDbObj.setCoverKendoMenuWithMenuBackgroundImage(arguments.coverKendoMenuWithMenuBackgroundImage);
			}
			// Logos
			if (len(arguments.logoImage)) {
				ThemeSettingDbObj.setLogoImage(arguments.logoImage);
			}
			if (len(arguments.logoImageMobile)) {
				ThemeSettingDbObj.setLogoImageMobile(arguments.logoImageMobile);
			}
			if (len(arguments.logoMobileWidth)) {
				ThemeSettingDbObj.setLogoMobileWidth(arguments.logoMobileWidth);
			}
			if (len(arguments.logoPaddingTop)) {
				ThemeSettingDbObj.setLogoPaddingTop(arguments.logoPaddingTop);
			}
			if (len(arguments.logoPaddingRight)) {
				ThemeSettingDbObj.setLogoPaddingRight(arguments.logoPaddingRight);
			}
			if (len(arguments.logoPaddingLeft)) {
				ThemeSettingDbObj.setLogoPaddingLeft(arguments.logoPaddingLeft);
			}
			if (len(arguments.logoPaddingBottom)) {
				ThemeSettingDbObj.setLogoPaddingBottom(arguments.logoPaddingBottom);
			}
			if (len(arguments.defaultLogoImageForSocialMediaShare)) {
				ThemeSettingDbObj.setDefaultLogoImageForSocialMediaShare(arguments.defaultLogoImageForSocialMediaShare);
			}
			// Footer Image
			if (len(arguments.footerImage)) {
				ThemeSettingDbObj.setFooterImage(arguments.footerImage);
			}
			ThemeSettingDbObj.setDate(variables.blog.blogNow());
			// Save it
			if (isDefined("KendoThemeDbObj")) {
				EntitySave(KendoThemeDbObj);
			}
			EntitySave(ThemeSettingDbObj);
			EntitySave(ThemeDbObj);
		}
		// Refresh the Galaxie Cache post objects
		variables.blog.flushGalaxieCache(type='theme', themeId='#arguments.themeId#');
		// Return the id
		return ThemeDbObj.getThemeId();
	}

	public numeric function saveThemeSettingImage(required numeric themeId, required string imageType, required string externalUrl) hint="Sets one of a theme's pictures to a web address (a picture set by its URL in the image uploader, window 35). imageType is the theme setting's name - blogBackgroundImage, blogBackgroundImageMobile, headerBackgroundImage, headerBodyDividerImage, menuBackgroundImage, logoImage, logoImageMobile, footerImage or defaultLogoImageForSocialMediaShare. 5.0 (2026-10-19): this took (themeId, image), loaded the theme setting by the theme's id and compared the image to itself, so it never saved anything; it now saves through saveTheme, like an uploaded picture." {
		var args = { themeId = arguments.themeId };
		if (not listFindNoCase("blogBackgroundImage,blogBackgroundImageMobile,headerBackgroundImage,headerBodyDividerImage,menuBackgroundImage,logoImage,logoImageMobile,footerImage,defaultLogoImageForSocialMediaShare", arguments.imageType)) {
			throw(type="GalaxieBlog.Theme", message="A theme has no picture called '#arguments.imageType#'.");
		}
		args[arguments.imageType] = trim(arguments.externalUrl);
		return this.saveTheme(argumentCollection = args);
	}

	// //************************************************************************************************************
	// 		Fonts
	// //**************************************************************************************************************

	public numeric function getDefaultFontId() hint="Gets the fontId of the Arial font, for now..." {
		// Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values.
		var getDefaultFont = "";
		cfquery(name="getDefaultFont", dbtype="hql") {
			writeOutput(" SELECT new Map (
				FontId as FontId
				)
				FROM
				Font as Font
				WHERE
				Font.FontName = ");
			cfqueryparam(value="Arial", cfsqltype="cf_sql_varchar");
		}
		if (application.oracleEmptyText ?: false) { getDefaultFont = application.emptyTextObj.fix(getDefaultFont); }
		if (arrayLen(getDefaultFont)) {
			return getDefaultFont[1]["FontId"];
		} else {
			return 0;
		}
	}

	public numeric function fontExists(required string font, required string fileName) hint="returns a zero  or the fontId" {
		cfquery(name="getFontId", dbtype="hql") {
			writeOutput(" SELECT new Map (
				FontId as FontId
				)
				FROM
				Font as Font
				WHERE
				Font.FontName = ");
			cfqueryparam(value=trim(font), cfsqltype="cf_sql_varchar");
			writeOutput(" OR Font.FileName = ");
			cfqueryparam(value=trim(arguments.fileName), cfsqltype="cf_sql_varchar");
		}
		if (application.oracleEmptyText ?: false) { getFontId = application.emptyTextObj.fix(getFontId); }
		if (arrayLen(getFontId)) {
			return getFontId[1]["FontId"];
		} else {
			return 0;
		}
	}

	public array function getThemeFonts(required numeric themeId, boolean selfHosted="true", boolean includeWebSafeFonts="true") hint="This function finds all of the fonts associated with a given theme or fonts that are marked as being used and returns the font data in a query" {
		// Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values.
		var blogFontId = "";
		var fontId = "";
		var fontIdList = "";
		var getThemeFonts = "";
		var i = "";
		var menuFontId = "";
		var Data = [];
		if (isNumeric(arguments.themeId)) {
			cfquery(name="getThemeFonts", dbtype="hql") {
				writeOutput(" SELECT new Map (
					Theme.ThemeSettingRef.FontRef.FontId as FontId,
					Theme.ThemeSettingRef.MenuFontRef as MenuFontId,
					Theme.ThemeSettingRef.BlogNameFontRef as BlogNameFontId
					)
					FROM
					Theme as Theme
					WHERE 0 = 0
					AND Theme.ThemeId = #arguments.themeId# ");
			}
			if (application.oracleEmptyText ?: false) { getThemeFonts = application.emptyTextObj.fix(getThemeFonts); }
			param name="fontIdList" default="";
			// Loop through the dataset and build a list of fontIds
			if (arrayLen(getThemeFonts)) {
				cfloop(from="1", to=arrayLen(getThemeFonts), index="i") {
					// Note: the fonts may be defined so extra logic is required
					if (getThemeFonts[i]["FontId"]) {
						fontId = getThemeFonts[i]["FontId"];
					} else {
						fontId = getDefaultFontId();
						// Arial
					}
					if (getThemeFonts[i]["MenuFontId"]) {
						menuFontId = getThemeFonts[i]["MenuFontId"];
					} else {
						menuFontId = getDefaultFontId();
						// Arial
					}
					if (getThemeFonts[i]["BlogNameFontId"]) {
						blogFontId = getThemeFonts[i]["BlogNameFontId"];
					} else {
						blogFontId = getDefaultFontId();
						// Arial
					}
					if (len(fontId)) {
						fontIdList = listAppend(fontIdList, fontId);
					}
					if (len(menuFontId)) {
						fontIdList = listAppend(fontIdList, menuFontId);
					}
					if (len(blogFontId)) {
						fontIdList = listAppend(fontIdList, blogFontId);
					}
				}
				// Remove the dups in the list
				fontIdList = listRemoveDuplicates(fontIdList);
				// Query the fonts.
				cfquery(name="Data", dbtype="hql") {
					writeOutput(" SELECT new Map (
						FontId as FontId,
						Font.FontName as Font,
						FontAlias as FontAlias,
						FontWeight as FontWeight,
						Font.FontName as FontFace,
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
						Font as Font ");
					if (arguments.selfHosted) {
						writeOutput(" WHERE (FontId IN (#fontIdList#) OR (UseFont = ");
						cfqueryparam(value="1", cfsqltype="bit");
						writeOutput(" ))
							AND SelfHosted = ");
						cfqueryparam(value="1", cfsqltype="bit");
						writeOutput(" AND FileName #application.sqlNotBlank# ");
					} else {
						writeOutput(" WHERE (FontId IN (#fontIdList#)) ");
					}
					if (arguments.includeWebSafeFonts) {
						writeOutput(" OR WebSafeFont = ");
						cfqueryparam(value="1", cfsqltype="bit");
					}
					writeOutput(" ORDER BY Font.FontName ");
				}
				if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
			}
			// cfif arrayLen(getThemeFonts)
		}
		// cfif isNumeric(arguments.themeId)
		return Data;
	}

	public array function getFont(any fontId="", any font="", any fontAlias="", any fontWeight="", any italic="", any fontType="", any fileName="", any webSafeFont="" hint="Certain fonts, such as Arial, are standard across platforms and do not need to be loaded.", any googleFont="" hint="Is this a google font? This blog can have many google fonts.", any SelfHosted="" hint="Is this font hosted on the server? Note: this is not used yet.", any useFont="" hint="Determines whether this font will be loaded on the page.") {
		// Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values.
		var i = "";
		var Data = [];
		cfquery(name="Data", dbtype="hql") {
			writeOutput(" SELECT DISTINCT new Map (
				FontId as FontId,
				Font.FontName as Font,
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
				WHERE 0=0 ");
			if (arguments.fontId neq '') {
				writeOutput(" AND FontId = ");
				cfqueryparam(value=arguments.fontId, cfsqltype="cf_sql_integer");
			}
			if (arguments.font neq '') {
				writeOutput(" AND Font.FontName LIKE ");
				cfqueryparam(value="%#arguments.font#%", cfsqltype="cf_sql_varchar");
			}
			if (arguments.fontAlias neq '') {
				writeOutput(" AND FontAlias = ");
				cfqueryparam(value=arguments.fontAlias, cfsqltype="cf_sql_varchar");
			}
			if (arguments.fontWeight neq '') {
				writeOutput(" AND FontWeight = ");
				cfqueryparam(value=arguments.fontWeight, cfsqltype="cf_sql_varchar");
			}
			if (arguments.italic neq '') {
				writeOutput(" AND Italic = ");
				cfqueryparam(value=arguments.italic, cfsqltype="cf_sql_bit");
			}
			if (arguments.fontType neq '') {
				writeOutput(" AND FontType = ");
				cfqueryparam(value=arguments.fontType, cfsqltype="cf_sql_varchar");
			}
			if (arguments.fileName neq '') {
				writeOutput(" AND FileName LIKE ");
				cfqueryparam(value="%#arguments.fileName#%", cfsqltype="cf_sql_varchar");
			}
			if (arguments.selfHosted neq '') {
				writeOutput(" AND SelfHosted = ");
				cfqueryparam(value=arguments.selfHosted, cfsqltype="cf_sql_varchar");
			}
			if (arguments.webSafeFont neq '') {
				writeOutput(" AND WebSafeFont = ");
				cfqueryparam(value=arguments.webSafeFont, cfsqltype="cf_sql_bit");
			}
			if (arguments.googleFont neq '') {
				writeOutput(" AND GoogleFont = ");
				cfqueryparam(value=arguments.googleFont, cfsqltype="cf_sql_bit");
			}
			if (arguments.useFont neq '') {
				writeOutput(" AND UseFont = ");
				cfqueryparam(value=arguments.useFont, cfsqltype="cf_sql_bit");
			}
			writeOutput(" ORDER BY Font.FontName ");
		}
		if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
		// Loop through this again and set the font face. This is determined if the font is self hosted and if it is a websafe font.
		cfloop(from="1", to=arrayLen(Data), index="i") {
			try {
				if (Data[i]["WebSafeFont"]) {
					Data[i]["FontFace"] = Data[i]["Font"];
				} else if (Data[i]["SelfHosted"]) {
					Data[i]["FontFace"] = Data[i]["FileName"];
				}
			} catch (any cfcatch) {
				// Do nothing
			}
		}
		return Data;
	}

	public string function insertFontRecord(required string fileName, boolean woff="false", boolean woff2="false", boolean webSafeFont="false", boolean googleFont="false", boolean selfHosted="false", boolean useFont="false") output="false" hint="Inserts a font database record after a file upload" {
		// Optional args
		// We don't want to save the extension in the file name. We will determine it dyncamically based upon the woff and woff2 columns in the font table.
		// I am receiving the following error: identifier of an instance of Font was altered from 533 to 534
		fileNameWithoutExtension = trim(listGetAt(fileName, 1, '.'));
		// Check to see if the entity exists before loading the entity.
		cfquery(name="Data", dbtype="hql") {
			writeOutput(" SELECT DISTINCT new Map (
				FontId as FontId
				)
				FROM
				Font as Font
				WHERE FileName = ");
			cfqueryparam(value=fileNameWithoutExtension, cfsqltype="cf_sql_varchar");
		}
		if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
		// Instantiate the font object
		if (not arrayLen(Data)) {
			transaction {
				FontDbObj = entityNew("Font");
				FontDbObj.setFileName(fileNameWithoutExtension);
				// Insert the woff and woff2 records if true
				if (arguments.woff) {
					FontDbObj.setWoff(arguments.woff);
				}
				if (arguments.woff2) {
					FontDbObj.setWoff2(arguments.woff2);
				}
				FontDbObj.setWebSafeFont(0);
				FontDbObj.setSelfHosted(1);
				FontDbObj.setDate(application.blog.blogNow());
				// Save the media entity.
				EntitySave(FontDbObj);
			}
		}
		thisFontId = FontDbObj.getFontId();
		// And return the fontId
		return thisFontId;
	}

	public string function updateFontRecordAfterUpload(required string fontId, boolean woff="false", boolean woff2="false") output="false" hint="Inserts a font database record after a file upload" {
		// Optional args
		// Update the font record and update the woff and woff2 columns
		// Load the entity
		transaction {
			FontDbObj = entityLoadByPK("Font", arguments.fontId);
			// Set the values. The only values that we are concerned here are the woff and woff2 values. Only set the values if the current record is true, otherwise we will overwrite the first record.
			if (woff) {
				FontDbObj.setWoff(woff);
			}
			if (woff2) {
				FontDbObj.setWoff2(woff2);
			}
			// Save the media entity.
			EntitySave(FontDbObj);
			ormFlush();
		}
		return fontId;
	}

	public string function saveFont(required numeric fontId, string fileName="", string font="", string fontAlias="", string fontWeight="", boolean italic="false", string fontType="", string webSafeFont="", string googleFont="", string selfHosted="", string useFont="") output="false" hint="Updates a font in the database" {
		// Optional args
		param name="fontAlias" type="string" default="";
		// Create an alias
		if (len(arguments.font)) {
			fontAlias = application.blog.makeAlias(arguments.font);
		}
		transaction {
			// ************************* Save the data into the database *************************
			// Instantiate the font object
			FontDbObj = entityLoadByPK("Font", arguments.fontId);
			if (isDefined("FontDbObj")) {
				// Set the values
				// Only what was sent (2026-12-02): the Fonts grid doesn't send the name, and saving a row there emptied it.
				if (arguments.font neq '') {
					FontDbObj.setFontName(arguments.font);
				}
				if (arguments.fileName neq '') {
					FontDbObj.setFileName(arguments.fileName);
				}
				if (arguments.webSafeFont neq '') {
					FontDbObj.setWebSafeFont(arguments.webSafeFont);
				}
				if (fontAlias neq '') {
					FontDbObj.setFontAlias(fontAlias);
				}
				if (arguments.fontWeight neq '') {
					FontDbObj.setFontWeight(arguments.fontWeight);
				}
				if (arguments.italic neq '') {
					FontDbObj.setItalic(arguments.italic);
				}
				if (arguments.fontType neq '') {
					FontDbObj.setFontType(arguments.fontType);
				}
				if (arguments.selfHosted neq '') {
					FontDbObj.setSelfHosted(arguments.selfHosted);
				}
				if (arguments.useFont neq '') {
					FontDbObj.setUseFont(arguments.useFont);
				}
				FontDbObj.setDate(application.blog.blogNow());
				// Save the media entity.
				EntitySave(FontDbObj);
			}
		}
		// And return the fontId
		return arguments.fontId;
	}

	public boolean function savePageCollectionTheme(required numeric pageCollectionId, required numeric themeRef) output="false" hint="Sets the theme used to render a Collection's own listing/array view - independent of any member Page's own theme. themeRef=0 is the dropdown's 'Inherit' choice - resolved here, once, to whichever theme is currently the site's active one, rather than stored as a live 0 that every page render would have to re-resolve." {
		var pc = entityLoadByPK("PageCollection", arguments.pageCollectionId);
		var resolvedThemeRef = arguments.themeRef;
		var currentThemeAlias = "";
		var currentTheme = "";
		if (resolvedThemeRef eq 0) {
			// Same resolution pageSettings.cfm already uses for every ordinary page render (getThemes(selectedTheme=1)
			// comes back empty whenever no Theme row happens to have its SelectedTheme flag set, which
			// getSelectedThemeAlias()'s own broader fallback chain - URL.theme/cookie/day-rotation/hardcoded default -
			// is built to cover). Using the same call here means "Inherit" really does take on whatever the site is
			// showing right now, not just whichever theme happens to be explicitly flagged.
			currentThemeAlias = trim(getSelectedThemeAlias());
			currentTheme = getTheme(themeAlias=currentThemeAlias);
			if (arrayLen(currentTheme)) {
				resolvedThemeRef = currentTheme[1]["ThemeId"];
			}
		}
		transaction {
			pc.setThemeRef(resolvedThemeRef);
			EntitySave(pc);
		}
		return true;
	}
}
