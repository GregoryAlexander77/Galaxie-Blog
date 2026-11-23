<cfcomponent displayName="Themes" extends="ApiBase" output="false" hint="Themes, fonts, the favicon, content templates and the theme editor. Called by the browser (2026-11-22, split out of ProxyController.cfc).">

				
	<!---*****************************************************************************************************
		Theme functions
	******************************************************************************************************--->
				
	<!--- Save the users theme preference. --->
	<cffunction name="getTheme" access="public" returntype="stuct" hint="Allows the users to change the blogs theme.">
		<cfargument name="theme" type="string" required="no" default="">
		
		<cfif theme neq ''>

			<!--- Get the selected value --->
			<cfset kendoTheme = Form.selectedTheme>
			<!--- Determine the method to use (update or insert). --->
			<cfif getUiPreference.recordcount gt 0>
				<cfset UiPreferenceMethod = 'updateUiPreference'>
			<cfelse><!--- <cfif getUiPreference.recordcount gt 0> --->
				<cfset UiPreferenceMethod = 'insertUiPreference'>
			</cfif><!--- <cfif getUiPreference.recordcount gt 0> --->

			<!--- TODO Version 1 Save the record into the database. --->
			<cfif uiPreferenceMethod eq 'updateUiPreference'>
				<cfquery name="updateUiPreference" datasource="#dsn#">
					UPDATE dbo.UiPreference
					SET UserRef = <cfqueryparam value="#getUserId()#" cfsqltype="cf_sql_integer">,
					ApplicationId = <cfqueryparam value="#applicationId#" cfsqltype="cf_sql_integer">,
					PreferenceName = <cfqueryparam value="kendoTheme" cfsqltype="cf_sql_varchar">,
					PreferenceValue = <cfqueryparam value="#kendoTheme#" cfsqltype="cf_sql_varchar">
					WHERE UserRef = <cfqueryparam value="#getUserId()#" cfsqltype="cf_sql_integer">
					AND ApplicationId = <cfqueryparam value="#applicationId#" cfsqltype="cf_sql_integer">
				</cfquery>
			<cfelse><!--- <cfif uiPreferenceMethod eq 'updateUiPreference'> --->
				<!--- Insert the record into the database. --->
				<cfinvoke component="#UiPreferenceObj#" method="#UiPreferenceMethod#" returnvariable="UiPreferenceId">
					<cfinvokeargument name="UserRef" value="#getUserId()#">
					<cfinvokeargument name="ApplicationId" value="#applicationId#">
					<cfinvokeargument name="PreferenceName" value="kendoTheme">
					<cfinvokeargument name="PreferenceValue" value="#kendoTheme#">
				</cfinvoke>
			</cfif><!--- <cfif uiPreferenceMethod eq 'updateUiPreference'> --->
		</cfif><!--- <cfif isDefined("Form.selectedTheme")> --->
	</cffunction>
				
	<!---*****************************************************************************************************
		Theme grid functions
	******************************************************************************************************--->
				
	<cffunction name="getThemesForGrid" access="remote" returnformat="json" output="false" 
			hint="Returns a json array to populate the recent comments grid.">
		<cfargument name="csrfToken" default="" required="true">
		<cfargument name="gridType" required="yes" default="kendo" hint="Either Kendo or jsGrid">
		<cfargument name="commentType" required="yes" default="all" hint="Either recent or all">
		<!--- Arguments that may be supplied by the client jsGrid when filters are in place. These arguments are passed through the URL. --->
		<cfargument name="themeName" required="no" default="">
		<cfargument name="kendoTheme" required="no" default="">
		<cfargument name="darkTheme" required="no" default="">
		<cfargument name="selectedTheme" required="no" default="">
		<cfargument name="useTheme" required="no" default="">
		<cfargument name="modernThemeStyle" required="no" default="">	
			
		<!--- Verify the token --->
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<!--- Abort the process if the token is not validated. --->
			<!--- Set the response --->
			<cfset response = false>
			<!--- Return it --->
			<cfif application.serverProduct eq 'Lucee'>
				<!--- Do not serialize the response --->
				<cfreturn response>
			<cfelse>
				<!--- Serialize the response --->
				<cfset serializedResponse = serializeJSON( response ) />
				<!--- Send the response back to the client. --->
				<cfreturn serializedResponse>
			</cfif>	
			<!--- Abort the process if the token is not validated. --->
			<cfabort>
		</cfif>
			
		<!--- Secure this function. This will set a 403 status code and abort the page if the user is not logged in --->
		<cfset secureFunction('EditTheme')>
			
		<cfinvoke component="#application.blog.themes#" method="getThemes" returnvariable="Data">
			<!--- Note: the following options are used on the open source jsGrid. The Kendo commercial grid has client side filtering and these are not used. --->
			<cfif arguments.themeName neq ''>
				<cfinvokeargument name="themeName" value="#arguments.themeName#"/>
			</cfif>
			<cfif arguments.kendoTheme neq ''>
				<cfinvokeargument name="kendoTheme" value="#arguments.kendoTheme#"/>
			</cfif>
			<cfif arguments.useTheme neq ''>
				<cfinvokeargument name="useTheme" value="#arguments.useTheme#"/>
			</cfif>
			<cfif arguments.selectedTheme neq ''>
				<cfinvokeargument name="selectedTheme" value="#arguments.selectedTheme#"/>
			</cfif>
			<cfif arguments.modernThemeStyle neq ''>
				<cfinvokeargument name="modernThemeStyle" value="#arguments.modernThemeStyle#"/>
			</cfif>
		</cfinvoke>
		
		<!--- Return the data as a json object. --->
		<cfinvoke component="#jsonArray#" method="convertHqlQuery2JsonStruct" returnvariable="jsonString">
			<cfinvokeargument name="hqlQueryObj" value="#Data#">
			<cfinvokeargument name="includeTotal" value="false">
			<!--- When we use server side paging, we need to override the total and specify a new total which is the sum of the entire query. --->
			<cfinvokeargument name="overRideTotal" value="false">
			<cfinvokeargument name="newTotal" value="">
			<!--- The Kendo grid is not using the data handle, the jsGrid does. --->
			<cfif gridType eq 'jsGrid'>
				<!--- The includeDataHandle is used when the format is json (or jsonp), however, the data handle is not included when you want to make a javascript object embedded in the page. ---> 
				<cfinvokeargument name="includeDataHandle" value="true">
				<!--- If the data handle is not used, this can be left blank. If you are going to use a service on the cfc, typically, the value would be 'data'. --->
				<cfinvokeargument name="dataHandleName" value="data">
			<cfelse>
				<cfinvokeargument name="includeDataHandle" value="false">
				<cfinvokeargument name="dataHandleName" value="">
			</cfif>
			<!--- Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee. --->
			<cfif application.serverProduct eq 'Lucee'>
				<cfinvokeargument name="serializeData" value="false">	
			</cfif>
		</cfinvoke>
		
		<!--- Return the json string. --->
		<cfreturn jsonString>
    
	</cffunction>
			
	<cffunction name="updateThemeViaJsGrid" access="remote" returnformat="json" output="false" 
			hint="Updates the comments via the jsGrid.">
		<cfargument name="csrfToken" required="yes" default="" hint="Pass in the csrfToken">
		<cfargument name="themeId" type="string" required="yes" hint="Pass in the themeId">
		<cfargument name="themeSettingId" type="string" required="yes">
		<cfargument name="modernThemeStyle" type="string" required="no">
		<cfargument name="useTheme" type="string" required="no">
		<cfargument name="selectedTheme" type="string" required="no">
			
		<!--- Verify the csrftoken. --->
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<!--- Set the response --->
			<cfset response = "Inavalid Token">
			<!--- Return it --->
			<cfif application.serverProduct eq 'Lucee'>
				<!--- Do not serialize the response --->
				<cfreturn response>
			<cfelse>
				<!--- Serialize the response --->
				<cfset serializedResponse = serializeJSON( response ) />
				<!--- Send the response back to the client. --->
				<cfreturn serializedResponse>
			</cfif>	
			<!--- Abort the process if the token is not validated. --->
			<cfabort>
		</cfif>
			
		<!--- Secure this function. This will abort the page and set a 403 status code if the user is not logged in --->
		<cfset secureFunction('editTheme')>
			
		<!--- Was this theme selected? The grids send true or false. There can only be one selected theme. --->
		<cfset isSelectedTheme = structKeyExists(arguments, "selectedTheme") and isBoolean(arguments.selectedTheme) and arguments.selectedTheme>

		<cftransaction>
			<!--- If this theme was selected, deselect all of the other themes first (the theme settings form does the same). --->
			<cfif isSelectedTheme>
				<cfquery name="deselectAllThemes" dbtype="hql">
					UPDATE Theme
					SET SelectedTheme = ''
					WHERE SelectedTheme = 1
				</cfquery>
			</cfif>
			<!--- Load the theme entity. --->
			<cfset ThemeDbObj = entityLoadByPK("Theme", arguments.themeId)>
			<!--- Load the theme setting entity --->
			<cfset ThemeSettingDbObj = entityLoad("ThemeSetting", { ThemeSettingId = arguments.themeSettingId }, "true" )>

			<!--- Set the values. 5.0 (2026-10-19): modernThemeStyle and useTheme are optional - a grid that leaves one out no longer
			fails the save ("Element MODERNTHEMESTYLE is undefined"); a value that isn't sent is left as it is. --->
			<cfif structKeyExists(arguments, "modernThemeStyle") and isBoolean(arguments.modernThemeStyle) and arguments.modernThemeStyle>
				<cfset ThemeSettingDbObj.setBreakpoint(0)>
				<!--- Set the content width to 50 if it was not already been changed. The Kendo grid does not send the contentWidth. --->
				<cfif structKeyExists(arguments, "contentWidth") and arguments.contentWidth eq '66'>
					<cfset ThemeSettingDbObj.setContentWidth('50')>
				</cfif>
			</cfif>
			<cfset ThemeDbObj.setSelectedTheme(isSelectedTheme)>
			<cfif structKeyExists(arguments, "useTheme") and isBoolean(arguments.useTheme)>
				<cfset ThemeDbObj.setUseTheme(arguments.useTheme)>
			</cfif>				
			<!--- Save the entities --->
			<cfset EntitySave(ThemeSettingDbObj)>
			<cfset EntitySave(ThemeDbObj)>
		</cftransaction>
			
		<!--- Set the response vars --->
		<cfset response[ "success" ] = true />
		<cfset response[ "themeId" ] = ThemeDbObj.getThemeId() />
    
		<!--- Return it --->
		<cfif application.serverProduct eq 'Lucee'>
			<!--- Do not serialize the response --->
			<cfreturn response>
		<cfelse>
			<!--- Serialize the response --->
			<cfset serializedResponse = serializeJSON( response ) />
			<!--- Send the response back to the client. --->
			<cfreturn serializedResponse>
		</cfif>	
		
	</cffunction>
					
	<cffunction name="createNewThemeFromCurrentTheme" access="remote" returnformat="json" output="false" 
			hint="Returns a json array to populate the comments grid.">
		<cfargument name="csrfToken" required="yes">
		<cfargument name="themeName" required="yes">
		<cfargument name="themeId" required="yes">
			
		<!--- Verify the csrftoken. --->
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<!--- Set the response --->
			<cfset response = false>
			<!--- Return it --->
			<cfif application.serverProduct eq 'Lucee'>
				<!--- Do not serialize the response --->
				<cfreturn response>
			<cfelse>
				<!--- Serialize the response --->
				<cfset serializedResponse = serializeJSON( response ) />
				<!--- Send the response back to the client. --->
				<cfreturn serializedResponse>
			</cfif>	
			<!--- Abort the process if the token is not validated. --->
			<cfabort>
		</cfif>
			
		<!--- Secure this function. This will abort the page and set a 403 status code if the user is not logged in --->
		<cfset secureFunction('EditTheme')>
			
		<!--- Get the theme that we will copy the data from --->
		<cfset Data = application.blog.themes.getTheme(themeId=arguments.themeId)>
	
		<!--- This should only loop once. I am putting this in a loop as this logic is also intended to also be used to populate the initial database.--->
		<cfloop from="1" to="#arrayLen(Data)#" index="i">  

			<cfinvoke component="#application.blog.themes#" method="saveTheme" returnvariable="newThemeId">
				<cfinvokeargument name="kendoThemeId" value="#Data[i]['KendoThemeId']#">
				<cfinvokeargument name="theme" value="#arguments.themeName#">
				<cfinvokeargument name="useTheme" value="#Data[i]['UseTheme']#">
				<!--- The copy isn't the theme in use; the user picks it to use it. 5.0 (2026-10-20): this sent "0", and blog.saveTheme
				selects the theme whenever selectedTheme has any value, so every copy became the site's theme. Empty leaves it unselected. --->
				<cfinvokeargument name="selectedTheme" value="">
				<!--- Kendo Theme settings --->
				<cfinvokeargument name="kendoCommonCssFileLocation" value="#Data[i]['KendoCommonCssFileLocation']#">
				<cfinvokeargument name="kendoThemeCssFileLocation" value="#Data[i]['KendoThemeCssFileLocation']#">
				<cfinvokeargument name="kendoThemeMobileCssFileLocation" value="#Data[i]['KendoThemeMobileCssFileLocation']#">
				<cfinvokeargument name="darkTheme" value="#Data[i]['DarkTheme']#">
				<!--- Fonts --->
				<cfinvokeargument name="fontId" value="#Data[i]['FontId']#">
				<cfinvokeargument name="menuFontId" value="#Data[i]['MenuFontId']#">
				<cfinvokeargument name="blogNameFontId" value="#Data[i]['BlogNameFontId']#">
				<cfinvokeargument name="blogNameFontSize" value="#Data[i]['BlogNameFontSize']#">
				<cfinvokeargument name="blogNameFontSizeMobile" value="#Data[i]['BlogNameFontSizeMobile']#">
				<!--- Container dimensions --->
				<cfinvokeargument name="contentWidth" value="#Data[i]['ContentWidth']#">
				<cfinvokeargument name="mainContainerWidth" value="#Data[i]['MainContainerWidth']#">
				<cfinvokeargument name="sideBarContainerWidth" value="#Data[i]['SideBarContainerWidth']#">
				<!--- Backgrounds --->
				<cfinvokeargument name="blogBackgroundImage" value="#Data[i]['BlogBackgroundImage']#">
				<cfinvokeargument name="blogBackgroundImageMobile" value="#Data[i]['BlogBackgroundImageMobile']#">
				<cfinvokeargument name="blogBackgroundImageRepeat" value="#Data[i]['BlogBackgroundImageRepeat']#">
				<cfinvokeargument name="blogBackgroundImagePosition" value="#Data[i]['BlogBackgroundImagePosition']#">
				<cfinvokeargument name="siteOpacity" value="#Data[i]['SiteOpacity']#">
				<!--- Header --->
				<cfinvokeargument name="stretchHeaderAcrossPage" value="#Data[i]['StretchHeaderAcrossPage']#">
				<cfinvokeargument name="headerBackgroundImage" value="#Data[i]['HeaderBackgroundImage']#">
				<cfinvokeargument name="headerBodyDividerImage" value="#Data[i]['HeaderBodyDividerImage']#">
				<!--- Title --->
				<cfinvokeargument name="blogNameTextColor" value="#Data[i]['BlogNameTextColor']#">
				<!--- Menu --->
				<cfinvokeargument name="alignBlogMenuWithBlogContent" value="#Data[i]['AlignBlogMenuWithBlogContent']#">
				<cfinvokeargument name="topMenuAlign" value="#Data[i]['TopMenuAlign']#">
				<cfinvokeargument name="menuBackgroundImage" value="#Data[i]['MenuBackgroundImage']#">
				<cfinvokeargument name="coverKendoMenuWithMenuBackgroundImage" value="#Data[i]['CoverKendoMenuWithMenuBackgroundImage']#">
				<!--- Responsive breakpoint --->
				<cfinvokeargument name="breakpoint" value="#Data[i]['Breakpoint']#">
				<!--- Logos --->
				<cfinvokeargument name="logoImage" value="#Data[i]['LogoImage']#">
				<cfinvokeargument name="logoImageMobile" value="#Data[i]['LogoImageMobile']#">
				<cfinvokeargument name="logoMobileWidth" value="#Data[i]['LogoMobileWidth']#">
				<cfinvokeargument name="logoPaddingTop" value="#Data[i]['LogoPaddingTop']#">
				<cfinvokeargument name="logoPaddingRight" value="#Data[i]['LogoPaddingRight']#">
				<cfinvokeargument name="logoPaddingLeft" value="#Data[i]['LogoPaddingLeft']#">
				<cfinvokeargument name="logoPaddingBottom" value="#Data[i]['LogoPaddingBottom']#">
			</cfinvoke>
					
			<cfset response[ "themeId" ] = newThemeId />

		</cfloop>
			
		<!--- Return the new theme id --->
		<cfif application.serverProduct eq 'Lucee'>
			<!--- Do not serialize the response --->
			<cfreturn response>
		<cfelse>
			<!--- Serialize the response --->
			<cfset serializedResponse = serializeJSON( response ) />
			<!--- Send the response back to the client. --->
			<cfreturn serializedResponse>
		</cfif>	
	
	</cffunction>
				
	<cffunction name="deleteThemeViaKendoGrid" access="remote" returnformat="json" output="false" 
			hint="Switches themes off from the Kendo grid, one row at a time through deleteThemeViaJsGrid.">
		<cfargument name="csrfToken" required="yes" default="" hint="Pass in the csrfToken">
		<!--- Note: when using the Kendo grid, the incoming string arguments will be like so:
		models: [{"Hide":false,"PostUuid":"23B17AD3-B14A-1408-C282B3B6C49B0AC0","Comment":"test 3","UserName":null,"Approved":true,"Promote":false,"Subscribe":false,"Remove":false,"CommenterWebsite":"http://www.gregoryalexander.com","PostTitle":"test","PostId":13,"DatePosted":"August, 25 2020 23:44:00","Spam":false,"CommentId":32,"CommentUuid":"9F051589-CF87-E1AF-D2505B6B468293C4","CommenterFullName":"Gregory Alexander","CommenterEmail":"gregoryalexander77@gmail.com","Moderated":false,"PostAlias":"test"}]  --->
		<cfargument name="models" type="string" required="yes" default="" hint="This argument is bound to the model of the kendo grid. The models is a json string that is sent to this function via ajax whenever a change has been made to the grid. Query kendo grid model or look at the comments in this function for clarification.">
			
		<!--- Verify the csrftoken. --->
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<!--- Set the response --->
			<cfset response = "Invalid token">
			<!--- Return it --->
			<cfif application.serverProduct eq 'Lucee'>
				<!--- Do not serialize the response --->
				<cfreturn response>
			<cfelse>
				<!--- Serialize the response --->
				<cfset serializedResponse = serializeJSON( response ) />
				<!--- Send the response back to the client. --->
				<cfreturn serializedResponse>
			</cfif>	
			<!--- Abort the process if the token is not validated. --->
			<cfabort>
		</cfif>
			
		<!--- Secure this function. This will abort the page and set a 403 status code if the user is not logged in --->
		<cfset secureFunction('EditTheme')>

		<!--- Remove the models in the string ---> 
		<cfset thisStr = replaceNoCase(models, 'models=', '', 'one')>
		<!--- Decode the string and make it into an array --->
		<cfset thisStr = urlDecode(thisStr)>
		<!--- Use the deserialize function to get at the underlying data. --->
		<cfset thisStruct = deserializeJson(thisStr, false)>

		<!--- 2026-10-24: this used to be a copy of the comments grid's version (it loaded a Comment by CommentId, or flagged a
		column nothing reads), so deleting a theme from the Kendo grid never worked. Each row now goes through deleteThemeViaJsGrid,
		which the jsGrid has always used. --->
		<cfloop array="#thisStruct#" index="i">
			<cfif structKeyExists(i, "ThemeId") and isNumeric(i["ThemeId"])>
				<cfset deleteThemeViaJsGrid(csrfToken=arguments.csrfToken, themeId=i["ThemeId"])>
			</cfif>
		</cfloop>
								
    	<cfset jsonString = []><!--- '{"data":null}', --->
			
		<!--- Return it --->
		<cfif application.serverProduct eq 'Lucee'>
			<!--- Do not serialize the response --->
			<cfreturn jsonString>
		<cfelse>
			<!--- Serialize the response --->
			<cfset serializedResponse = serializeJSON( jsonString ) />
			<!--- Send the response back to the client. --->
			<cfreturn serializedResponse>
		</cfif>	
			
	</cffunction>
				
	<cffunction name="deleteThemeViaJsGrid" access="remote" returnformat="json" output="false" 
			hint="Switches a theme off (Use Theme unchecked); its settings are kept.">
		<cfargument name="csrfToken" required="yes" default="" hint="Pass in the csrfToken">
		<cfargument name="themeId" hint="Pass in the themeSettingId" required="yes">
			
		<!--- Verify the csrftoken. --->
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<!--- Set the response --->
			<cfset response = "Invalid token">
			<!--- Return it --->
			<cfif application.serverProduct eq 'Lucee'>
				<!--- Do not serialize the response --->
				<cfreturn response>
			<cfelse>
				<!--- Serialize the response --->
				<cfset serializedResponse = serializeJSON( response ) />
				<!--- Send the response back to the client. --->
				<cfreturn serializedResponse>
			</cfif>	
			<!--- Abort the process if the token is not validated. --->
			<cfabort>
		</cfif>
			
		<!--- Secure this function. This will abort the page and set a 403 status code if the user is not logged in --->
		<cfset secureFunction('EditTheme')>
			
			<cftransaction>

				<!--- Update the database. --->
				<!--- Load the entity. --->
				<cfset ThemeDbObj = entityLoadByPK("Theme", arguments.themeId)>
				<!--- Set the remove column to true --->
				<cfset ThemeDbObj.setUseTheme(0)>
				<!--- Save it --->
				<cfset EntitySave(ThemeDbObj)>

			</cftransaction>
    	
		<!--- Return it --->
		<cfif application.serverProduct eq 'Lucee'>
			<!--- Do not serialize the response --->
			<cfreturn arguments.themeId>
		<cfelse>
			<!--- Serialize the response --->
			<cfset serializedResponse = serializeJSON( arguments.themeId ) />
			<!--- Send the response back to the client. --->
			<cfreturn serializedResponse>
		</cfif>	
				
	</cffunction>
					
	<!---******************************************************************************************************
		Content Output
	*******************************************************************************************************--->
				
	<cffunction name="saveContentTemplate" access="remote" returnformat="json" output="false" 
		hint="Returns a json array.">
		<cfargument name="csrfToken" required="yes" default="" hint="Pass in the csrfToken">
		<cfargument name="action" default="" required="true" hint="Either updateCode or revertCode">
		<cfargument name="selectedContentThemes" default="" required="true">
		<cfargument name="contentTemplate" default="" required="true">
		<cfargument name="codeColumn" default="" required="false" hint="The column in the contentOutput table that stores the code (example 'aboutWindowDesktop')"> 
		<cfargument name="code" default="" required="false">
		<cfargument name="applyAcrossDevices" default="" required="false">	
		
		<!--- Verify the csrftoken. --->
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<!--- Set the response --->
			<cfset response = "Invalid token">
			<!--- Return it --->
			<cfif application.serverProduct eq 'Lucee'>
				<!--- Do not serialize the response --->
				<cfreturn response>
			<cfelse>
				<!--- Send the response back to the client. --->
				<cfreturn serializeJSON( response )>
			</cfif>	
			<!--- Abort the process if the token is not validated. --->
			<cfabort>
		</cfif>
			
		<!--- Secure this function. This will abort the page and set a 403 status code if the user is not logged in --->
		<cfset secureFunction('EditTheme')>
			
		<!--- Include the string utilities. --->
		<cfobject component="#application.stringUtilsComponentPath#" name="StringUtilsObj">
			
		<!--- The code or action argument set to revertCode is necessary --->
		<cfif len(arguments.code) or ( len(arguments.action) and arguments.action eq 'revertCode' )>
			<!--- Each theme will have its own record. There can be one or more themes. A zero indicates that all was themes were selected and we will not create a unique theme record --->
			<cfloop list="#arguments.selectedContentThemes#" index="thisThemeId">
				
				<!--- Save it --->
				<cfinvoke component="#application.blog.themes#" method="saveContentOutput" returnvariable="contentTemplateId">
					<cfinvokeargument name="contentTemplate" value="#arguments.contentTemplate#">
					<!--- Pass in the themeId, if it is 0 we wil not use it. --->
					<cfif thisThemeId is not 0>
						<cfinvokeargument name="themeId" value="#thisThemeId#">
					</cfif>
					<cfif arguments.action eq 'updateCode' and len(arguments.code)>
						<!--- Send the sanitized code with all forms used in the code mirror editor. If the applyAcrossDevices argument is true, update both columns --->
						<cfif arguments.applyAcrossDevices>
							<cfinvokeargument name="contentOutputMobile" value="#StringUtilsObj.sanitizeStrForDb(arguments.code)#">
							<cfinvokeargument name="contentOutputDesktop" value="#StringUtilsObj.sanitizeStrForDb(arguments.code)#">
						<cfelse>
							<!--- Only update one column --->
							<cfif arguments.codeColumn contains 'Mobile'>
								<cfinvokeargument name="contentOutputMobile" value="#StringUtilsObj.sanitizeStrForDb(arguments.code)#">
							<cfelse>
								<cfinvokeargument name="contentOutputDesktop" value="#StringUtilsObj.sanitizeStrForDb(arguments.code)#">
							</cfif> 
						</cfif>
						
						<!--- Set the active flag to true --->
						<cfinvokeargument name="active" value="1">
					<cfelseif arguments.action eq 'revertCode'>
						<cfif arguments.codeColumn contains 'Mobile'>
							<cfinvokeargument name="revertMobile" value="true">
						<cfelse>
							<cfinvokeargument name="revertDesktop" value="true">
						</cfif>
						<!--- Set the active flag to false. 2026-10-13: this sat after the cfif, so it overrode active=1 above and every
						saved content template was stored as inactive; it belongs to reverting only. --->
						<cfinvokeargument name="active" value="0">
					</cfif>
				</cfinvoke>
				
			</cfloop><!---<cfloop list="#thisContentTemplateThemes#" index="themeId">--->
			
			<!--- Return true --->
			<cfif application.serverProduct eq 'Lucee'>
				<!--- Do not serialize the response --->
				<cfreturn 1>
			<cfelse>
				<!--- Serialize the response --->
				<cfset serializedResponse = serializeJSON( 1 ) />
				<!--- Send the response back to the client. --->
				<cfreturn serializedResponse>
			</cfif>	
			
		<cfelse>
			<cfreturn "Must send code or revert arguments">
		</cfif>
			
	</cffunction>
				
	<cffunction name="getThemesForDropdown" access="remote" returnformat="json" output="false" 
			hint="Returns a json array to populate the themes dropdown used to create a new theme.">
		<cfargument name="csrfToken" default="" required="true">
		<cfargument name="themeId" type="string" required="false" default="">
		<cfargument name="themeIdList" type="string" required="false" default="">
		<cfargument name="themeIdNotInList" type="string" required="false" default="">
		<cfargument name="includeAllLabel" type="boolean" required="false" default="false">
		<!--- Unused argument needed to prevent a bug after CF2023 Update 14 --->
		<cfargument name="_" required="no" default="" hint="This is required when there is an error on the server when Kendo UI automatically appends a '_' with a string to the URL when calling a remote method. This behavior is typical with the Kendo dropdowns, but it causes a bug that this solves with CF 2023 update 14.">
			
		<!--- Get the theme name and id. --->
		<cfinvoke component="#application.blog.themes#" method="getThemeNameAndId" returnvariable="Data">
			<cfinvokeargument name="themeId" value="#arguments.themeId#">
			<cfinvokeargument name="themeIdList" value="#arguments.themeIdList#">
			<cfinvokeargument name="themeIdNotInList" value="#arguments.themeIdNotInList#">
			<cfinvokeargument name="includeAllLabel" value="#arguments.includeAllLabel#">
		</cfinvoke>
		
		<!--- Return the data as a json object. --->
		<cfinvoke component="#jsonArray#" method="convertHqlQuery2JsonStruct" returnvariable="jsonString">
			<cfinvokeargument name="hqlQueryObj" value="#Data#">
			<cfinvokeargument name="includeTotal" value="false">
			<cfinvokeargument name="includeDataHandle" value="false">
			<!--- Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee. --->
			<cfif application.serverProduct eq 'Lucee'>
				<cfinvokeargument name="serializeData" value="false">	
			</cfif>
		</cfinvoke>
		
		<!--- Return the json string. --->
		<cfreturn jsonString>
    
	</cffunction>
				
	<cffunction name="getKendoThemesForDropdown" access="remote" returnformat="json" output="false" 
			hint="Returns a json array to populate the kendo themes dropdown. Note: this function is not locked down as it is used for demonstration purposes.">
		<!--- Unused argument needed to prevent a bug after CF2023 Update 14 --->
		<cfargument name="_" required="no" default="" hint="This is required when there is an error on the server when Kendo UI automatically appends a '_' with a string to the URL when calling a remote method. This behavior is typical with the Kendo dropdowns, but it causes a bug that this solves with CF 2023 update 14.">
			
		<!--- Get all of the kendo themes. --->
		<cfset Data = application.blog.themes.getKendoThemes()> 
		
		<!--- Return the data as a json object. --->
		<cfinvoke component="#jsonArray#" method="convertHqlQuery2JsonStruct" returnvariable="jsonString">
			<cfinvokeargument name="hqlQueryObj" value="#Data#">
			<cfinvokeargument name="includeTotal" value="false">
			<cfinvokeargument name="includeDataHandle" value="false">
			<!--- Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee. --->
			<cfif application.serverProduct eq 'Lucee'>
				<cfinvokeargument name="serializeData" value="false">	
			</cfif>
		</cfinvoke>
		
		<!--- Return the json string. --->
		<cfreturn jsonString>
    
	</cffunction>
				
	<cffunction name="getFontsForDropdown" access="remote" returnformat="json" output="false" 
			hint="Returns a json array to populate the font dropdown.">
		<cfargument name="webSafeFont" default="false" required="no">
		<cfargument name="themeFont" default="false" required="no">
		<cfargument name="themeId" default="false" required="no" hint="Required when using themeFont">
		<!--- Unused argument needed to prevent a bug after CF2023 Update 14 --->
		<cfargument name="_" required="no" default="" hint="This is required when there is an error on the server when Kendo UI automatically appends a '_' with a string to the URL when calling a remote method. This behavior is typical with the Kendo dropdowns, but it causes a bug that this solves with CF 2023 update 14.">
		<!--- Note: the csrfToken is not required for this query is also used on the external blog (non-admin). This query is not secured. --->
			
		<!--- Get the fonts, don't  use the cached values. --->
		<cfif arguments.webSafeFont>
			<cfset Data = application.blog.themes.getFont(webSafeFont=true)>
		<cfelseif arguments.themeFont>
			<cfset Data = application.blog.themes.getThemeFonts(themeId=arguments.themeId)>
		<cfelse>
			<cfset Data = application.blog.themes.getFont()>
		</cfif>
		
		<!--- Return the data as a json object. --->
		<cfinvoke component="#jsonArray#" method="convertHqlQuery2JsonStruct" returnvariable="jsonString">
			<cfinvokeargument name="hqlQueryObj" value="#Data#">
			<cfinvokeargument name="includeTotal" value="false">
			<cfinvokeargument name="includeDataHandle" value="false">
			<!--- Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee. --->
			<cfif application.serverProduct eq 'Lucee'>
				<cfinvokeargument name="serializeData" value="false">	
			</cfif>
		</cfinvoke>
		
		<!--- Return the json string. --->
		<cfreturn jsonString>
    
	</cffunction>
				
	<!---****************************************************************************************************
		Font Grid functions
	******************************************************************************************************--->
				
	<cffunction name="getFontsForGrid" access="remote" returnformat="json" output="false" 
			hint="Returns a json array to populate the fonts grid.">
		<cfargument name="csrfToken" default="" required="true">
		<cfargument name="gridType" required="yes" default="kendo" hint="Either Kendo or jsGrid">
		<!--- Arguments that may be supplied by the client jsGrid when filters are in place. These arguments are passed through the URL. --->
		<cfargument name="font" required="no" default="">
		<cfargument name="fontWeight" required="no" default="">
		<cfargument name="italic" required="no" default="">
		<cfargument name="fontType" required="no" default="">
		<cfargument name="fileName" required="no" default="">
		<cfargument name="webSafeFont" required="no" default="">
		<cfargument name="googleFont" required="no" default="">
		<cfargument name="useFont" required="no" default="">
			
		<!--- Verify the token --->
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<!--- Set the response --->
			<cfset response = "Invalid token">
			<!--- Return it --->
			<cfif application.serverProduct eq 'Lucee'>
				<!--- Do not serialize the response --->
				<cfreturn response>
			<cfelse>
				<!--- Serialize the response --->
				<cfset serializedResponse = serializeJSON( response ) />
				<!--- Send the response back to the client. --->
				<cfreturn serializedResponse>
			</cfif>	
			<!--- Abort the process if the token is not validated. --->
			<cfabort>
		</cfif>
			
		<!--- Secure this function. This will set a 403 status code and abort the page if the user is not logged in --->
		<cfset secureFunction('EditTheme')>
			
		<cfinvoke component="#application.blog.themes#" method="getFont" returnvariable="Data">
			<!--- Note: the following options are used on the open source jsGrid. The Kendo commercial grid has client side filtering and these are not used. --->
			<cfif arguments.font neq ''>
				<cfinvokeargument name="font" value="#arguments.font#"/>
			</cfif>
			<cfif arguments.fontWeight neq ''>
				<cfinvokeargument name="fontWeight" value="#arguments.fontWeight#"/>
			</cfif>
			<cfif arguments.italic neq ''>
				<cfinvokeargument name="italic" value="#arguments.italic#"/>
			</cfif>
			<cfif arguments.fontType neq ''>
				<cfinvokeargument name="fontType" value="#arguments.fontType#"/>
			</cfif>
			<cfif arguments.fileName neq ''>
				<cfinvokeargument name="fileName" value="#arguments.fileName#"/>
			</cfif>
			<cfif arguments.webSafeFont neq ''>
				<cfinvokeargument name="webSafeFont" value="#arguments.webSafeFont#"/>
			</cfif>
			<cfif arguments.googleFont neq ''>
				<cfinvokeargument name="googleFont" value="#arguments.googleFont#"/>
			</cfif>
			<cfif arguments.useFont neq ''>
				<cfinvokeargument name="useFont" value="#arguments.useFont#"/>
			</cfif>
		</cfinvoke>
		
		<!--- Return the data as a json object. --->
		<cfinvoke component="#jsonArray#" method="convertHqlQuery2JsonStruct" returnvariable="jsonString">
			<cfinvokeargument name="hqlQueryObj" value="#Data#">
			<cfinvokeargument name="includeTotal" value="false">
			<!--- When we use server side paging, we need to override the total and specify a new total which is the sum of the entire query. --->
			<cfinvokeargument name="overRideTotal" value="false">
			<cfinvokeargument name="newTotal" value="">
			<!--- The Kendo grid is not using the data handle, the jsGrid does. --->
			<cfif gridType eq 'jsGrid'>
				<!--- The includeDataHandle is used when the format is json (or jsonp), however, the data handle is not included when you want to make a javascript object embedded in the page. ---> 
				<cfinvokeargument name="includeDataHandle" value="true">
				<!--- If the data handle is not used, this can be left blank. If you are going to use a service on the cfc, typically, the value would be 'data'. --->
				<cfinvokeargument name="dataHandleName" value="data">
			<cfelse>
				<cfinvokeargument name="includeDataHandle" value="false">
				<cfinvokeargument name="dataHandleName" value="">
			</cfif>
			<!--- Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee. --->
			<cfif application.serverProduct eq 'Lucee'>
				<cfinvokeargument name="serializeData" value="false">	
			</cfif>
		</cfinvoke>
		
		<!--- Return the json string. --->
		<cfreturn jsonString>
    
	</cffunction>
					
	<cffunction name="updateFontViaJsGrid" access="remote" returnformat="json" output="false" 
			hint="Updates the font via the jsGrid.">
		<cfargument name="csrfToken" required="yes" default="" hint="Pass in the csrfToken">
		<cfargument name="fontId" type="numeric" required="no">
		<cfargument name="fontWeight" type="string" required="no">
		<cfargument name="fontType" type="string" required="no">
		<cfargument name="italic" type="boolean" required="no">
		<cfargument name="webSafeFont" type="boolean" required="no">
		<cfargument name="fileName" type="string" required="no">
		<cfargument name="useFont" type="boolean" required="no">
			
		<cfparam name="error" type="boolean" default="false">
		<cfparam name="errorMessage" type="string" default="">
			
		<!--- Validate the data --->
		<!--- Verify the csrftoken. --->
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset error = true>
			<cfset errorMessage = errorMessage & "<li>Invalid token</li>">
		</cfif>
			
		<cfif not error>
			
			<!--- Secure this function. This will abort the page and set a 403 status code if the user is not logged in --->
			<cfset secureFunction('editTheme')>

			<cfinvoke component="#application.blog.themes#" method="saveFont" returnvariable="fontId">
				<cfinvokeargument name="fontId" value="#arguments.fontId#">
				<cfinvokeargument name="fontWeight" value="#arguments.fontWeight#">
				<cfinvokeargument name="fontType" value="#arguments.fontType#">
				<cfinvokeargument name="italic" value="#arguments.italic#">
				<cfinvokeargument name="webSafeFont" value="#arguments.webSafeFont#">
				<cfinvokeargument name="fileName" value="#arguments.fileName#">
				<cfinvokeargument name="useFont" value="#arguments.useFont#">
			</cfinvoke>

			<!---For the jsGrid, we need to return: updatedItem: 1 (ie the fontId)--->
			<cfset response[ "success" ] = true />
			<cfset response[ "fontId" ] = arguments.fontId />
		
		<cfelse><!---<cfif application.Udf.isLoggedIn()>--->
			<cfset response[ "success" ] = false />
			<cfset response[ "errorMessage" ] = errorMessage />
		</cfif>
					
		<!--- Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee. --->
		<cfif application.serverProduct eq 'Lucee'>
			<cfset thisResponse = response />
		<cfelse>
			<cfset thisResponse = serializeJSON( response ) />
		</cfif>
    
    	<!--- Send the response back to the client. This is a custom function in the jsonArray.cfc template. --->
    	<cfreturn thisResponse>	
		
	</cffunction>	
					
	<cffunction name="deleteFontViaJsGrid" access="remote" returnformat="json" output="false" 
			hint="Removes a font via the jsGrid.">
		<cfargument name="csrfToken" required="yes" default="" hint="Pass in the csrfToken">
		<cfargument name="fontId" hint="Pass in the fontId" required="yes">
			
		<!--- Verify the csrftoken. --->
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<!--- Set the response --->
			<cfset response = "Invalid token">
			<!--- Return it --->
			<cfif application.serverProduct eq 'Lucee'>
				<!--- Do not serialize the response --->
				<cfreturn response>
			<cfelse>
				<!--- Serialize the response --->
				<cfset serializedResponse = serializeJSON( response ) />
				<!--- Send the response back to the client. --->
				<cfreturn serializedResponse>
			</cfif>	
			<!--- Abort the process if the token is not validated. --->
			<cfabort>
		</cfif>
			
		<!--- Secure this function. This will abort the page and set a 403 status code if the user is not logged in --->
		<cfset secureFunction('EditTheme')>
			
			<cftransaction>

				<!--- Update the database. --->
				<!--- Load the entity. --->
				<cfset FontDbObj = entityLoad("Font", { FontId = arguments.fontId }, "true" )>
				<!--- Delete it --->
				<cfset EntityDelete(FontDbObj)>

			</cftransaction>
					
			<!--- Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee. --->
			<cfif application.serverProduct eq 'Lucee'>
				<cfset thisResponse = arguments.fontId />
			<cfelse>
				<cfset thisResponse = serializeJSON( arguments.fontId ) />
			</cfif>
    	
		<cfreturn thisResponse>
	</cffunction>
					
	<!---******************************************************************************************************
		Fonts
	*******************************************************************************************************--->
									
	<cffunction name="uploadFont" access="remote" output="false" returnformat="json"
			hint="Very similiar to the uploadImage and uploadVideo functions, but this function uploads fonts and inserts a font record into the database. If the updates were successful, it returns an empty json array.">
		<cfargument name="csrfToken" required="yes" default="" hint="Pass in the csrfToken">
		<cfargument name="fontName" type="string" default="" required="false">
		<!--- Error params --->
		<cfparam name="error" default="false" type="boolean">
		<cfparam name="errorMessage" default="" type="string">
			
		<!--- Verify the token --->
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<!--- Set the response --->
			<cfset response = "Invalid token">
			<!--- Return it --->
			<cfif application.serverProduct eq 'Lucee'>
				<!--- Do not serialize the response --->
				<cfreturn response>
			<cfelse>
				<!--- Serialize the response --->
				<cfset serializedResponse = serializeJSON( response ) />
				<!--- Send the response back to the client. --->
				<cfreturn serializedResponse>
			</cfif>	
			<!--- Abort the process if the token is not validated. --->
			<cfabort>
		</cfif>
			
		<!--- Secure this function. This will abort the page and set a 403 status code if the user is not logged in --->
		<cfset secureFunction('EditTheme')>
			
		<cfif application.Udf.isLoggedIn()>
		
			<!--- Note: this function follows the best practices given by http://learncfinaweek.com/course/index/section/Security/item/File_Uploads/. ---> 
			
			<!--- ************************************ Error checking ************************************ --->

			<!--- Put this in a catch block --->
			<cftry>
				
				<!--- Upload all of the files to ColdFusion's temporary directory and then check the file(s) before we upload them to our permanent destination. The file field name may vary here, its different for the uppy (ie. files[]) and tinymce (ie file) interfaces, so don't  use it. Note: I am having problems nailing down the font mime type and need to turn off the scrict argument here as the upload fails with the arg set to true. --->
				<cffile 
					action="uploadAll" 
					accept=".otf, .ttf, .woff, .woff2"
					strict="false" 
					destination="#getTempDirectory()#" 
					mode = "644"
					nameconflict="overwrite"
					result="UploadObj">
					
				<cfcatch type="any">
					<!--- File is not written to disk if error is thrown  --->
					<!--- Prevent zero length files --->
					<cfif findNoCase( "No data was received in the uploaded", cfcatch.message )>
						<cfset error = true>
						<cfset errorMessage = errorMessage & "<li>Zero length file</li>">
					<!--- Prevent invalid file types --->
					<cfelseif findNoCase( "No data was received in the uploaded", cfcatch.message )>
						<cfset error = true>
						<cfset errorMessage = errorMessage & "<li>The MIME type or the Extension of the uploaded file</li>">
					<!--- Prevent empty form field --->
					<cfelseif findNoCase( "did not contain a file.", cfcatch.message )>
						<cfset error = true>
						<cfset errorMessage = errorMessage & "<li>Empty form</li>">
					<!--- Catch all other errors --->
					<cfelse>
						<cfset error = true>
						<cfset errorMessage = errorMessage & "<li>Unhandled File Upload Error: #cfcatch.message#</li>">
					</cfif>
				</cfcatch>
			</cftry>
							
			<!--- *********** If there were no errors, move the font to the desired destination  ************ --->
			<cfif not error>
					
				<!--- There can be one or more font. Loop through the font array provided by cffile --->
				<cfloop array="#UploadObj#" item="font">

					<!--- Reject anything over 2MB - a real webfont file (woff/woff2/ttf/otf) is virtually always
					well under 1MB, so this is already generous. Lower risk than images/video (fonts are small by
					nature), but the same missing check as uploadImage/uploadVideo existed here too. --->
					<cfif font.fileSize gt (2 * 1024 * 1024)>
						<cffile action="delete" file="#font.ServerDirectory#/#font.ServerFile#">
						<cfset response = {}>
						<cfset response["errorMessage"] = "<ul><li>Font file is too large (" & numberFormat(font.fileSize / 1024 / 1024, "0.0") & "MB). The maximum allowed size is 2MB.</li></ul>">
						<cfif application.serverProduct eq 'Lucee'>
							<cfreturn response>
						<cfelse>
							<cfreturn serializeJSON(response)>
						</cfif>
					</cfif>

					<!--- Determine the mime type --->
					<cfset mimeType = fileGetMimeType( font.ServerDirectory & '/' & font.ServerFile, true )>

					<!--- Set our final destination. --->
					<cfset destination = expandPath("#application.baseUrl#/assets/fonts/")>
					
					<!--- Move the file to the final destination. --->
					<cffile 
						action="move"
						source="#font.serverDirectory#/#font.serverFile#"
						destination="#destination#" 
						mode="644">
						
					<!--- Get the file name --->
					<cfset fileName = font.serverFile>
					<!--- Get the full path and the name of the file --->
					<cfset fontUrl = application.baseUrl & "/common/font/" & font.serverFile>
						
					<!--- Determine if this is a woff or woff2 file --->
					<cfparam name="woff" default="false">
					<cfparam name="woff2" default="false">
					<cfif fileName contains '.woff2'>
						<cfset woff2 = true>
					<cfelseif fileName contains '.woff'>
						<cfset woff = true>
					</cfif> 

					<!--- We don't  want to save the extension in the file name. We will determine it dyncamically based upon the woff and woff2 columns in the font table. --->
					<cfset fileNameWithoutExtension = trim(listGetAt(fileName, 1, '.'))>
						
					<cfquery name="Data" dbtype="hql">
						SELECT new Map (
							FontId as FontId,
							FileName
						)
						FROM 
							Font as Font
						WHERE 
							Font.FileName = <cfqueryparam value="#trim(fileNameWithoutExtension)#" cfsqltype="cf_sql_varchar">
					</cfquery>

					<cfif arrayLen(Data)>
						<cfinvoke component="#application.blog.themes#" method="updateFontRecordAfterUpload" returnvariable="fontId">
							<cfinvokeargument name="fontId" value="#Data[1]['FontId']#">
							<cfinvokeargument name="woff" value="#woff#">
							<cfinvokeargument name="woff2" value="#woff2#">
						</cfinvoke>
					<cfelse>
						<cfinvoke component="#application.blog.themes#" method="insertFontRecord" returnvariable="fontId">
							<cfinvokeargument name="fileName" value="#fileName#">
							<cfinvokeargument name="woff" value="#woff#">
							<cfinvokeargument name="woff2" value="#woff2#">
							<cfinvokeargument name="webSafeFont" value="0">
							<cfinvokeargument name="selfHosted" value="1">
							<cfinvokeargument name="useFont" value="1">
						</cfinvoke>
					</cfif>
				
				</cfloop><!---<cfloop array="#UploadObj#" item="video">--->
					
				<!--- Create a new location struct with the new video URL. Also include the new mediaId. This is needed as we have not yet saved the comment when the video is uploaded. --->
								
				<!--- Get the extension --->
				<cfif woff>
					<cfset woffExtension = '.woff'>
				<cfelseif woff2>
					<cfset woffExtension = '.woff2'>
				</cfif>
				<!--- Note: the following syntax no longer works with CF2021 (it worked in CF2016). The keys are not preserved and are in uppercase.
				<cfset uploadedFontStruct = { fontUrl="#fontUrl#", fontId="#fontId#" }>
				--->
				<cfset uploadedFontStruct["fontUrl"] = "#fontUrl#">
				<cfset uploadedFontStruct["fontId"] = "#fontId#">
					
				<!--- Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee. --->
				<cfif application.serverProduct eq 'Lucee'>
					<cfset thisResponse = uploadedFontStruct />
				<cfelse>
					<cfset thisResponse = serializeJSON( uploadedFontStruct ) />
				</cfif>

				<cfreturn thisResponse>
					
			<cfelse>
				
				<!--- Serialize our error list --->
				<cfset response[ "errorMessage" ] = "<ul>" & errorMessage & "</ul>" />
				
				<!--- Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee. --->
				<cfif application.serverProduct eq 'Lucee'>
					<cfset thisResponse = response />
				<cfelse>
					<cfset thisResponse = serializeJSON( response ) />
				</cfif>

				<cfreturn thisResponse>
			</cfif>
		<cfelse>
			<cfset response[ "errorMessage" ] = "<ul>Not logged in</ul>" />
			<!--- Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee. --->
			<cfif application.serverProduct eq 'Lucee'>
				<cfset thisResponse = response />
			<cfelse>
				<cfset thisResponse = serializeJSON( response ) />
			</cfif>

			<cfreturn thisResponse>
		</cfif><!---<cfif application.Udf.isLoggedIn()>--->

	</cffunction>
				
	<cffunction name="saveFontAfterUpload" access="remote" output="false" returnformat="json"
			hint="This takes a list of font id's and passes what the user entered into the form to upload the font records after an upload.">
		<cfargument name="csrfToken" required="yes" default="" hint="Pass in the csrfToken">
		<cfargument name="fontIdList" type="string" required="true">
		
		<!--- Error params --->
		<cfparam name="error" default="false" type="boolean">
		<cfparam name="errorMessage" default="" type="string">
			
		<!--- Verify the token --->
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<!--- Set the response --->
			<cfset response = "Invalid token">
			<!--- Return it --->
			<cfif application.serverProduct eq 'Lucee'>
				<!--- Do not serialize the response --->
				<cfreturn response>
			<cfelse>
				<!--- Serialize the response --->
				<cfset serializedResponse = serializeJSON( response ) />
				<!--- Send the response back to the client. --->
				<cfreturn serializedResponse>
			</cfif>	
			<!--- Abort the process if the token is not validated. --->
			<cfabort>
		</cfif>
			
		<!--- Secure this function. This will abort the page and set a 403 status code if the user is not logged in --->
		<cfset secureFunction('EditTheme')>
			
		<!--- Remove any duplicates in the list that was send in --->
		<cfset sanitizedFontIdList = listRemoveDuplicates(fontIdList, '_', true)>
			
		<cfif application.Udf.isLoggedIn()>
			
			<!--- Loop through the fontIdList --->
			<cfloop from="1" to="#listLen(sanitizedFontIdList, '_')#" index="i">
				<!--- Get the values of the form --->
				<cfset fontId = listGetAt(sanitizedFontIdList, i, '_')>
				<!--- The font and other fields are coming in as a form like so: font1, 2, 3, etc --->
				<cfset font = postedValue("font#i#", arguments)>
				<cfset fileName = postedValue("fileName#i#", arguments)>
				<cfset fontWeight = postedValue("fontWeight#i#", arguments)>
				<cfset fontType = postedValue("fontType#i#", arguments)>
				<!---Note: these checkboxes are not sent along if they were not checked. --->
				<cfif isDefined("italic#i#")>
					<cfset italic = postedValue("italic#i#", arguments)>
				<cfelse>
					<cfset italic = false>
				</cfif>
				<cfif isDefined("googleFont#i#")>
					<cfset googleFont = postedValue("googleFont#i#", arguments)>
				<cfelse>
					<cfset googleFont = false>
				</cfif>
				
				<!--- Save the font --->
				<!---<cftry>--->
					<cfinvoke component="#application.blog.themes#" method="saveFont" returnvariable="fontId">
						<cfinvokeargument name="fontId" value="#fontId#">
						<!--- Optional args --->
						<cfinvokeargument name="fileName" value="#fileName#">
						<cfinvokeargument name="font" value="#font#">
						<cfinvokeargument name="fontWeight"  value="#fontWeight#">
						<cfinvokeargument name="italic" value="#italic#">
						<cfinvokeargument name="fontType" value="#fontType#">
						<cfinvokeargument name="selfHosted" value="1">
					</cfinvoke>

					<!---<cfcatch type="any">
						<cfset response[ "errorMessage" ] = "<ul>" & errorMessage & "</ul>" />
					</cfcatch>
				</cftry>--->
		
			</cfloop><!---<cfloop from="1" to="#listLen(sanitizedFontIdList)#" index="i">--->
						
			<cfset response[ "success" ] = "true" />
			
		<cfelse>
			<cfset response[ "errorMessage" ] = "<ul>Not logged in</ul>" />
		</cfif><!---<cfif application.Udf.isLoggedIn()>--->
				
		<!--- Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee. --->
		<cfif application.serverProduct eq 'Lucee'>
			<cfset thisResponse = response />
		<cfelse>
			<cfset thisResponse = serializeJSON( response ) />
		</cfif>
			
		<cfreturn thisResponse>

	</cffunction>
				
	<cffunction name="saveFont" access="remote" output="false" returnformat="json"
			hint="Used to save a font in the database. If the updates were successful, it returns an empty json array.">
		<cfargument name="csrfToken" required="yes" default="" hint="Pass in the csrfToken">
		<cfargument name="fontId" type="string" required="true">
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
		<!--- Error params --->
		<cfparam name="error" default="false" type="boolean">
		<cfparam name="errorMessage" default="" type="string">
			
		<!--- Verify the token --->
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<!--- Set the response --->
			<cfset response = "Invalid token">
			<!--- Return it --->
			<cfif application.serverProduct eq 'Lucee'>
				<!--- Do not serialize the response --->
				<cfreturn response>
			<cfelse>
				<!--- Serialize the response --->
				<cfset serializedResponse = serializeJSON( response ) />
				<!--- Send the response back to the client. --->
				<cfreturn serializedResponse>
			</cfif>	
			<!--- Abort the process if the token is not validated. --->
			<cfabort>
		</cfif>
			
		<!--- Secure this function. This will abort the page and set a 403 status code if the user is not logged in --->
		<cfset secureFunction('EditTheme')>
			
		<cfif application.Udf.isLoggedIn()>
			
			<!--- ************************************ Error checking ************************************ --->

			<!--- Put this in a catch block --->
			<cftry>
				
				<cfinvoke component="#application.blog.themes#" method="saveFont" returnvariable="fontId">
					<cfinvokeargument name="fontId" value="#arguments.fontId#">
					<!--- Optional args --->
					<cfinvokeargument name="fileName" value="#arguments.fileName#">
					<cfinvokeargument name="font" value="#arguments.font#">
					<cfinvokeargument name="fontAlias" value="#arguments.fontAlias#">
					<cfif arguments.fontWeight neq "">
						<cfinvokeargument name="fontWeight"  value="#arguments.fontWeight#">
					</cfif>
					<cfif arguments.italic neq "">
						<cfinvokeargument name="italic" value="#arguments.italic#">
					</cfif>
					<cfif arguments.fontType neq "">
						<cfinvokeargument name="fontType" value="#arguments.fontType#">
					</cfif>
					<cfif arguments.webSafeFont neq "">
						<cfinvokeargument name="webSafeFont" value="#arguments.webSafeFont#">
					</cfif>
					<cfif arguments.googleFont neq "">
						<cfinvokeargument name="googleFont" value="#arguments.googleFont#">
					</cfif>
					<cfif arguments.selfHosted neq "">
						<cfinvokeargument name="selfHosted" value="#arguments.selfHosted#">
					</cfif>
					<cfif arguments.useFont neq "">
						<cfinvokeargument name="useFont" value="#arguments.useFont#">
					</cfif>
				</cfinvoke>
				<!--- Pass back the font id--->
				<cfset response[ "success" ] = true />
				<cfset response[ "fontId" ] = #fontId# />
				
			<cfcatch type="any">
				<!--- Serialize our error list --->
				<cfset response[ "errorMessage" ] = "<ul>" & errorMessage & "</ul>" />
			</cfcatch>
			</cftry>
		<cfelse>
			<cfset response[ "errorMessage" ] = "<ul>Not logged in</ul>" />
		</cfif><!---<cfif application.Udf.isLoggedIn()>--->
				
		<!--- Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee. --->
		<cfif application.serverProduct eq 'Lucee'>
			<cfset thisResponse = response />
		<cfelse>
			<cfset thisResponse = serializeJSON( response ) />
		</cfif>
			
		<cfreturn thisResponse>

	</cffunction>
						
	<!---******************************************************************************************************
		FavIcon
	*******************************************************************************************************--->
						
	<cffunction name="uploadFavIcon" access="remote" output="false" returnformat="json"
			hint="Very similiar to the uploadImage, uploadFont and uploadVideo functions, but this function uploads FavoriteIcons to the root directory of the blog. If the updates were successful, it returns a 1 indicating success">
		<cfargument name="csrfToken" required="yes" default="" hint="Pass in the csrfToken">
		<!--- Error params --->
		<cfparam name="error" default="false" type="boolean">
		<cfparam name="errorMessage" default="" type="string">
			
		<!--- Verify the token --->
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<!--- Set the response --->
			<cfset response = "Invalid token">
			<!--- Return it --->
			<cfif application.serverProduct eq 'Lucee'>
				<!--- Do not serialize the response --->
				<cfreturn response>
			<cfelse>
				<!--- Serialize the response --->
				<cfset serializedResponse = serializeJSON( response ) />
				<!--- Send the response back to the client. --->
				<cfreturn serializedResponse>
			</cfif>	
			<!--- Abort the process if the token is not validated. --->
			<cfabort>
		</cfif>
			
		<!--- Secure this function. This will abort the page and set a 403 status code if the user is not logged in --->
		<cfset secureFunction('EditTheme')>
			
		<cfif application.Udf.isLoggedIn()>
		
			<!--- Note: this function follows the best practices given by http://learncfinaweek.com/course/index/section/Security/item/File_Uploads/. ---> 
			
			<!--- ************************************ Error checking ************************************ --->

			<!--- Put this in a catch block --->
			<cftry>
				
				<!--- Upload all of the files to ColdFusion's temporary directory and then check the file(s) before we upload them to our permanent destination. The file field name may vary here, its different for the uppy (ie. files[]) and tinymce (ie file) interfaces, so don't  use it. Note: I am having problems nailing down the font mime type and need to turn off the scrict argument here as the upload fails with the arg set to true. --->
				<cffile 
					action="uploadAll" 
					accept=".png, .webmanifest, .json, .ico"
					strict="false" 
					destination="#getTempDirectory()#" 
					mode = "644"
					nameconflict="overwrite"
					result="UploadObj">
					
				<cfcatch type="any">
					<!--- File is not written to disk if error is thrown  --->
					<!--- Prevent zero length files --->
					<cfif findNoCase( "No data was received in the uploaded", cfcatch.message )>
						<cfset error = true>
						<cfset errorMessage = errorMessage & "<li>Zero length file</li>">
					<!--- Prevent invalid file types --->
					<cfelseif findNoCase( "No data was received in the uploaded", cfcatch.message )>
						<cfset error = true>
						<cfset errorMessage = errorMessage & "<li>The MIME type or the Extension of the uploaded file</li>">
					<!--- Prevent empty form field --->
					<cfelseif findNoCase( "did not contain a file.", cfcatch.message )>
						<cfset error = true>
						<cfset errorMessage = errorMessage & "<li>Empty form</li>">
					<!--- Catch all other errors --->
					<cfelse>
						<cfset error = true>
						<cfset errorMessage = errorMessage & "<li>Unhandled File Upload Error: #cfcatch.message#</li>">
					</cfif>
				</cfcatch>
			</cftry>
							
			<!--- *********** If there were no errors, move the font to the desired destination  ************ --->
			<cfif not error>
					
				<!--- There can be one or more font. Loop through the font array provided by cffile --->
				<cfloop array="#UploadObj#" item="file"> 

					<!--- Set our final destination. --->
					<cfset destination = expandPath("#application.baseUrl#/")>
					
					<!--- Move the file to the final destination. --->
					<cffile 
						action="move"
						source="#file.serverDirectory#/#file.serverFile#"
						destination="#destination#" 
						mode="644">
						
				</cfloop><!---<cfloop array="#UploadObj#" item="video">--->
					
				<!--- Create a new success struct --->
				<!---CF2021 converts this to uppercase.			
				<cfset successStruct = { success="1" }>--->
				<cfset successStruct["success"] = "1">
				
					<!--- Return the structure with the video back to the client --->
				<!--- Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee. --->
				<cfif application.serverProduct eq 'Lucee'>
					<cfset thisResponse = successStruct />
				<cfelse>
					<cfset thisResponse = serializeJSON( successStruct ) />
				</cfif>

				<cfreturn thisResponse>
					
			<cfelse>
				
				<!--- Serialize our error list --->
				<cfset response[ "errorMessage" ] = "<ul>" & errorMessage & "</ul>" />
				<!--- Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee. --->
				<cfif application.serverProduct eq 'Lucee'>
					<cfset thisResponse = response />
				<cfelse>
					<cfset thisResponse = serializeJSON( response ) />
				</cfif>
			
		<cfreturn thisResponse>
			</cfif>
		<cfelse>
			<cfset response[ "errorMessage" ] = "<ul>Not logged in</ul>" />
			<!--- Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee. --->
			<cfif application.serverProduct eq 'Lucee'>
				<cfset thisResponse = response />
			<cfelse>
				<cfset thisResponse = serializeJSON( response ) />
			</cfif>

			<cfreturn thisResponse>
		</cfif><!---<cfif application.Udf.isLoggedIn()>--->

	</cffunction>

	<cffunction name="saveThemeEditor" access="remote" returnformat="json" output="false"
			hint="The Themes window (110, admin/adminInterface/themeEditor.cfm, 5.0) - through models/ThemeEditor.cfc. action = use (the theme in use; themeId 0 for none), look (save a theme's look), draft (the look being edited, for the preview), picture (upload a theme picture), brand (the site's logo, mobile logo, social or footer picture, in every theme), shown (show or hide a window, pod, the menu or the footer) or code (the site's custom code). Only for someone who may edit themes (EditTheme).">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="action" type="string" default="" required="true">
		<cfargument name="themeId" type="string" default="0" required="false">
		<cfargument name="look" type="string" default="{}" required="false" hint="The look as JSON, keyed like blog.cfc getTheme().">
		<cfargument name="field" type="string" default="" required="false" hint="picture: the theme picture's name, such as BlogBackgroundImage.">
		<cfargument name="kind" type="string" default="" required="false" hint="brand: logo, logoMobile, social or footer.">
		<cfargument name="dataUrl" type="string" default="" required="false" hint="picture and brand: the picture as a data URL. Empty clears a brand picture.">
		<cfargument name="name" type="string" default="" required="false" hint="shown: the content template's name.">
		<cfargument name="shown" type="string" default="true" required="false">
		<cfargument name="head" type="string" default="" required="false">
		<cfargument name="tail" type="string" default="" required="false">
		<cfargument name="favicon" type="string" default="" required="false">

		<cfset var response = { "success": false, "errorMessage": "" }>
		<cfset var editor = "">
		<cfset var lookStruct = {}>

		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<cfset secureFunction('EditTheme')>

		<cfif application.Udf.isLoggedIn()>
			<cfset editor = application.blog.getThemeEditor()>
			<cftry>
				<cfif listFind("look,draft", arguments.action)>
					<cfset lookStruct = isJSON(arguments.look) ? deserializeJSON(arguments.look) : {}>
					<cfif not isStruct(lookStruct)><cfset lookStruct = {}></cfif>
				</cfif>
				<cfswitch expression="#arguments.action#">
					<cfcase value="use"><cfset editor.useTheme(val(arguments.themeId))></cfcase>
					<cfcase value="look"><cfset editor.saveLook(val(arguments.themeId), lookStruct)></cfcase>
					<cfcase value="draft"><cfset editor.saveDraft(val(arguments.themeId), lookStruct)></cfcase>
					<cfcase value="picture"><cfset response[ "path" ] = editor.saveThemePicture(arguments.field, arguments.dataUrl)></cfcase>
					<cfcase value="brand"><cfset response[ "url" ] = editor.saveBrandPicture(arguments.kind, arguments.dataUrl)></cfcase>
					<cfcase value="shown"><cfset editor.setContentShown(arguments.name, isBoolean(arguments.shown) and arguments.shown)></cfcase>
					<cfcase value="code"><cfset editor.saveCustomCode(arguments.head, arguments.tail, arguments.favicon)></cfcase>
					<cfdefaultcase><cfthrow type="GalaxieBlog.ThemeEditor" message="Unknown action."></cfdefaultcase>
				</cfswitch>
				<cfset response[ "success" ] = true>
				<cfcatch type="any">
					<cfset response[ "errorMessage" ] = cfcatch.type eq "GalaxieBlog.ThemeEditor" ? cfcatch.message : "This could not be saved: " & cfcatch.message>
				</cfcatch>
			</cftry>
		</cfif>

		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

</cfcomponent>
	
