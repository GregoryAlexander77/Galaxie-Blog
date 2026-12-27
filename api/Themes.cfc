component displayName="Themes" extends="ApiBase" output="false" hint="Themes, fonts, the favicon, content templates and the theme editor. Called by the browser (2026-11-22, split out of ProxyController.cfc)." {


	/*****************************************************************************************************
		Theme functions
	******************************************************************************************************/

	// Save the users theme preference.
	public stuct function getTheme(string theme="") hint="Allows the users to change the blogs theme." {

		if (theme neq '') {

			// Get the selected value
			kendoTheme = Form.selectedTheme;
			// Determine the method to use (update or insert).
			if (getUiPreference.recordcount gt 0) {
				UiPreferenceMethod = 'updateUiPreference';
			} else { // cfif getUiPreference.recordcount gt 0
				UiPreferenceMethod = 'insertUiPreference';
			} // cfif getUiPreference.recordcount gt 0

			// TODO Version 1 Save the record into the database.
			if (uiPreferenceMethod eq 'updateUiPreference') {
				updateUiPreference = queryExecute("
					UPDATE dbo.UiPreference
					SET UserRef = :userRef,
					ApplicationId = :applicationId,
					PreferenceName = :preferenceName,
					PreferenceValue = :preferenceValue
					WHERE UserRef = :userRef
					AND ApplicationId = :applicationId
				", {
					userRef: { value: getUserId(), cfsqltype: "cf_sql_integer" },
					applicationId: { value: applicationId, cfsqltype: "cf_sql_integer" },
					preferenceName: { value: "kendoTheme", cfsqltype: "cf_sql_varchar" },
					preferenceValue: { value: kendoTheme, cfsqltype: "cf_sql_varchar" }
				}, { datasource: dsn });
			} else { // cfif uiPreferenceMethod eq 'updateUiPreference'
				// Insert the record into the database.
				UiPreferenceId = invoke(UiPreferenceObj, UiPreferenceMethod, {
					UserRef: getUserId(),
					ApplicationId: applicationId,
					PreferenceName: "kendoTheme",
					PreferenceValue: kendoTheme
				});
			} // cfif uiPreferenceMethod eq 'updateUiPreference'
		} // cfif isDefined("Form.selectedTheme")
	}

	/*****************************************************************************************************
		Theme grid functions
	******************************************************************************************************/

	remote function getThemesForGrid(
		required csrfToken="",
		required gridType="kendo" hint="Either Kendo or jsGrid",
		required commentType="all" hint="Either recent or all",
		// Arguments that may be supplied by the client jsGrid when filters are in place. These arguments are passed through the URL.
		themeName="",
		kendoTheme="",
		darkTheme="",
		selectedTheme="",
		useTheme="",
		modernThemeStyle=""
	) returnformat="json" output="false" hint="Returns a json array to populate the recent comments grid." {

		// Verify the token
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			// Abort the process if the token is not validated.
			// Set the response
			response = false;
			// Return it
			if (application.serverProduct eq 'Lucee') {
				// Do not serialize the response
				return response;
			} else {
				// Serialize the response
				serializedResponse = serializeJSON( response );
				// Send the response back to the client.
				return serializedResponse;
			}
			// Abort the process if the token is not validated.
			abort;
		}

		// Secure this function. This will set a 403 status code and abort the page if the user is not logged in
		secureFunction('EditTheme');

		local.themesArgs = {};
		// Note: the following options are used on the open source jsGrid. The Kendo commercial grid has client side filtering and these are not used.
		if (arguments.themeName neq '') {
			local.themesArgs["themeName"] = arguments.themeName;
		}
		if (arguments.kendoTheme neq '') {
			local.themesArgs["kendoTheme"] = arguments.kendoTheme;
		}
		if (arguments.useTheme neq '') {
			local.themesArgs["useTheme"] = arguments.useTheme;
		}
		if (arguments.selectedTheme neq '') {
			local.themesArgs["selectedTheme"] = arguments.selectedTheme;
		}
		if (arguments.modernThemeStyle neq '') {
			local.themesArgs["modernThemeStyle"] = arguments.modernThemeStyle;
		}
		Data = application.blog.themes.getThemes(argumentCollection = local.themesArgs);

		// Return the data as a json object.
		local.jsonArgs = {};
		local.jsonArgs["hqlQueryObj"] = Data;
		local.jsonArgs["includeTotal"] = "false";
		// When we use server side paging, we need to override the total and specify a new total which is the sum of the entire query.
		local.jsonArgs["overRideTotal"] = "false";
		local.jsonArgs["newTotal"] = "";
		// The Kendo grid is not using the data handle, the jsGrid does.
		if (gridType eq 'jsGrid') {
			// The includeDataHandle is used when the format is json (or jsonp), however, the data handle is not included when you want to make a javascript object embedded in the page.
			local.jsonArgs["includeDataHandle"] = "true";
			// If the data handle is not used, this can be left blank. If you are going to use a service on the cfc, typically, the value would be 'data'.
			local.jsonArgs["dataHandleName"] = "data";
		} else {
			local.jsonArgs["includeDataHandle"] = "false";
			local.jsonArgs["dataHandleName"] = "";
		}
		// Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee.
		if (application.serverProduct eq 'Lucee') {
			local.jsonArgs["serializeData"] = "false";
		}
		jsonString = jsonArray.convertHqlQuery2JsonStruct(argumentCollection = local.jsonArgs);

		// Return the json string.
		return jsonString;

	}

	remote function updateThemeViaJsGrid(
		required csrfToken="" hint="Pass in the csrfToken",
		required string themeId hint="Pass in the themeId",
		required string themeSettingId,
		string modernThemeStyle,
		string useTheme,
		string selectedTheme,
		string contentWidth // Sent by the jsGrid. Adobe ColdFusion refuses an argument that isn't declared (2026-12-02).
	) returnformat="json" output="false" hint="Updates the comments via the jsGrid." {

		// Verify the csrftoken.
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			// Set the response
			response = "Inavalid Token";
			// Return it
			if (application.serverProduct eq 'Lucee') {
				// Do not serialize the response
				return response;
			} else {
				// Serialize the response
				serializedResponse = serializeJSON( response );
				// Send the response back to the client.
				return serializedResponse;
			}
			// Abort the process if the token is not validated.
			abort;
		}

		// Secure this function. This will abort the page and set a 403 status code if the user is not logged in
		secureFunction('editTheme');

		// Was this theme selected? The grids send true or false. There can only be one selected theme.
		isSelectedTheme = structKeyExists(arguments, "selectedTheme") and isBoolean(arguments.selectedTheme) and arguments.selectedTheme;

		transaction {
			// If this theme was selected, deselect all of the other themes first (the theme settings form does the same).
			if (isSelectedTheme) {
				deselectAllThemes = ormExecuteQuery("
					UPDATE Theme
					SET SelectedTheme = false
					WHERE SelectedTheme = true
				");
			}
			// Load the theme entity.
			ThemeDbObj = entityLoadByPK("Theme", arguments.themeId);
			// Load the theme setting entity
			ThemeSettingDbObj = entityLoad("ThemeSetting", { ThemeSettingId = arguments.themeSettingId }, "true" );

			/* Set the values. 5.0 (2026-10-19): modernThemeStyle and useTheme are optional - a grid that leaves one out no longer
			fails the save ("Element MODERNTHEMESTYLE is undefined"); a value that isn't sent is left as it is. */
			if (structKeyExists(arguments, "modernThemeStyle") and isBoolean(arguments.modernThemeStyle) and arguments.modernThemeStyle) {
				ThemeSettingDbObj.setBreakpoint(0);
				// Set the content width to 50 if it was not already been changed.
				if (not isNull(ThemeSettingDbObj.getContentWidth()) and ThemeSettingDbObj.getContentWidth() eq '66') {
					ThemeSettingDbObj.setContentWidth('50');
				}
			// Unchecked: back to the classic themes' breakpoint. It stayed at 0, so the box came back checked (2026-12-02).
			} else if (structKeyExists(arguments, "modernThemeStyle") and isBoolean(arguments.modernThemeStyle) and not isNull(ThemeSettingDbObj.getBreakpoint()) and ThemeSettingDbObj.getBreakpoint() eq "0") {
				ThemeSettingDbObj.setBreakpoint(1300);
				if (not isNull(ThemeSettingDbObj.getContentWidth()) and ThemeSettingDbObj.getContentWidth() eq '50') {
					ThemeSettingDbObj.setContentWidth('66');
				}
			}
			ThemeDbObj.setSelectedTheme(isSelectedTheme);
			if (structKeyExists(arguments, "useTheme") and isBoolean(arguments.useTheme)) {
				ThemeDbObj.setUseTheme(arguments.useTheme);
			}
			// Save the entities
			EntitySave(ThemeSettingDbObj);
			EntitySave(ThemeDbObj);
		}

		// Set the response vars
		response[ "success" ] = true;
		response[ "themeId" ] = ThemeDbObj.getThemeId();

		// Return it
		if (application.serverProduct eq 'Lucee') {
			// Do not serialize the response
			return response;
		} else {
			// Serialize the response
			serializedResponse = serializeJSON( response );
			// Send the response back to the client.
			return serializedResponse;
		}

	}

	remote function createNewThemeFromCurrentTheme(
		required csrfToken,
		required themeName,
		required themeId
	) returnformat="json" output="false" hint="Returns a json array to populate the comments grid." {

		// Verify the csrftoken.
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			// Set the response
			response = false;
			// Return it
			if (application.serverProduct eq 'Lucee') {
				// Do not serialize the response
				return response;
			} else {
				// Serialize the response
				serializedResponse = serializeJSON( response );
				// Send the response back to the client.
				return serializedResponse;
			}
			// Abort the process if the token is not validated.
			abort;
		}

		// Secure this function. This will abort the page and set a 403 status code if the user is not logged in
		secureFunction('EditTheme');

		// Get the theme that we will copy the data from
		Data = application.blog.themes.getTheme(themeId=arguments.themeId);

		// This should only loop once. I am putting this in a loop as this logic is also intended to also be used to populate the initial database.
		cfloop(from="1", to=arrayLen(Data), index="i") {

			newThemeId = application.blog.themes.saveTheme(
				kendoThemeId = Data[i]['KendoThemeId'],
				theme = arguments.themeName,
				useTheme = Data[i]['UseTheme'],
				/* The copy isn't the theme in use; the user picks it to use it. 5.0 (2026-10-20): this sent "0", and blog.saveTheme
				selects the theme whenever selectedTheme has any value, so every copy became the site's theme. Empty leaves it unselected. */
				selectedTheme = "",
				// Kendo Theme settings
				kendoCommonCssFileLocation = Data[i]['KendoCommonCssFileLocation'],
				kendoThemeCssFileLocation = Data[i]['KendoThemeCssFileLocation'],
				kendoThemeMobileCssFileLocation = Data[i]['KendoThemeMobileCssFileLocation'],
				darkTheme = Data[i]['DarkTheme'],
				// Fonts
				fontId = Data[i]['FontId'],
				menuFontId = Data[i]['MenuFontId'],
				blogNameFontId = Data[i]['BlogNameFontId'],
				blogNameFontSize = Data[i]['BlogNameFontSize'],
				blogNameFontSizeMobile = Data[i]['BlogNameFontSizeMobile'],
				// Container dimensions
				contentWidth = Data[i]['ContentWidth'],
				mainContainerWidth = Data[i]['MainContainerWidth'],
				sideBarContainerWidth = Data[i]['SideBarContainerWidth'],
				// Backgrounds
				blogBackgroundImage = Data[i]['BlogBackgroundImage'],
				blogBackgroundImageMobile = Data[i]['BlogBackgroundImageMobile'],
				blogBackgroundImageRepeat = Data[i]['BlogBackgroundImageRepeat'],
				blogBackgroundImagePosition = Data[i]['BlogBackgroundImagePosition'],
				siteOpacity = Data[i]['SiteOpacity'],
				// Header
				stretchHeaderAcrossPage = Data[i]['StretchHeaderAcrossPage'],
				headerBackgroundImage = Data[i]['HeaderBackgroundImage'],
				headerBodyDividerImage = Data[i]['HeaderBodyDividerImage'],
				// Title
				blogNameTextColor = Data[i]['BlogNameTextColor'],
				// Menu
				alignBlogMenuWithBlogContent = Data[i]['AlignBlogMenuWithBlogContent'],
				topMenuAlign = Data[i]['TopMenuAlign'],
				menuBackgroundImage = Data[i]['MenuBackgroundImage'],
				coverKendoMenuWithMenuBackgroundImage = Data[i]['CoverKendoMenuWithMenuBackgroundImage'],
				// Responsive breakpoint
				breakpoint = Data[i]['Breakpoint'],
				// Logos
				logoImage = Data[i]['LogoImage'],
				logoImageMobile = Data[i]['LogoImageMobile'],
				logoMobileWidth = Data[i]['LogoMobileWidth'],
				logoPaddingTop = Data[i]['LogoPaddingTop'],
				logoPaddingRight = Data[i]['LogoPaddingRight'],
				logoPaddingLeft = Data[i]['LogoPaddingLeft'],
				logoPaddingBottom = Data[i]['LogoPaddingBottom']
			);

			response[ "themeId" ] = newThemeId;

		}

		// Return the new theme id
		if (application.serverProduct eq 'Lucee') {
			// Do not serialize the response
			return response;
		} else {
			// Serialize the response
			serializedResponse = serializeJSON( response );
			// Send the response back to the client.
			return serializedResponse;
		}

	}

	remote function deleteThemeViaKendoGrid(
		required csrfToken="" hint="Pass in the csrfToken",
		/* Note: when using the Kendo grid, the incoming string arguments will be like so:
		models: [{"Hide":false,"PostUuid":"23B17AD3-B14A-1408-C282B3B6C49B0AC0","Comment":"test 3","UserName":null,"Approved":true,"Promote":false,"Subscribe":false,"Remove":false,"CommenterWebsite":"http://www.gregoryalexander.com","PostTitle":"test","PostId":13,"DatePosted":"August, 25 2020 23:44:00","Spam":false,"CommentId":32,"CommentUuid":"9F051589-CF87-E1AF-D2505B6B468293C4","CommenterFullName":"Gregory Alexander","CommenterEmail":"pat@example.com","Moderated":false,"PostAlias":"test"}]  */
		required string models="" hint="This argument is bound to the model of the kendo grid. The models is a json string that is sent to this function via ajax whenever a change has been made to the grid. Query kendo grid model or look at the comments in this function for clarification."
	) returnformat="json" output="false" hint="Switches themes off from the Kendo grid, one row at a time through deleteThemeViaJsGrid." {

		// Verify the csrftoken.
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			// Set the response
			response = "Invalid token";
			// Return it
			if (application.serverProduct eq 'Lucee') {
				// Do not serialize the response
				return response;
			} else {
				// Serialize the response
				serializedResponse = serializeJSON( response );
				// Send the response back to the client.
				return serializedResponse;
			}
			// Abort the process if the token is not validated.
			abort;
		}

		// Secure this function. This will abort the page and set a 403 status code if the user is not logged in
		secureFunction('EditTheme');

		// Remove the models in the string
		thisStr = replaceNoCase(models, 'models=', '', 'one');
		// Decode the string and make it into an array
		thisStr = urlDecode(thisStr);
		// Use the deserialize function to get at the underlying data.
		thisStruct = deserializeJson(thisStr, false);

		/* 2026-10-24: this used to be a copy of the comments grid's version (it loaded a Comment by CommentId, or flagged a
		column nothing reads), so deleting a theme from the Kendo grid never worked. Each row now goes through deleteThemeViaJsGrid,
		which the jsGrid has always used. */
		cfloop(array=thisStruct, index="i") {
			if (structKeyExists(i, "ThemeId") and isNumeric(i["ThemeId"])) {
				deleteThemeViaJsGrid(csrfToken=arguments.csrfToken, themeId=i["ThemeId"]);
			}
		}

    	jsonString = []; // '{"data":null}',

		// Return it
		if (application.serverProduct eq 'Lucee') {
			// Do not serialize the response
			return jsonString;
		} else {
			// Serialize the response
			serializedResponse = serializeJSON( jsonString );
			// Send the response back to the client.
			return serializedResponse;
		}

	}

	remote function deleteThemeViaJsGrid(
		required csrfToken="" hint="Pass in the csrfToken",
		required any themeId hint="Pass in the themeSettingId",
		string themeSettingId="" // Sent by the jsGrid, and not used. Adobe ColdFusion (2025 Update 2, 2023 Update 14 and later) refuses an argument that isn't declared (2026-12-27).
	) returnformat="json" output="false" hint="Switches a theme off (Use Theme unchecked); its settings are kept." {

		// Verify the csrftoken.
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			// Set the response
			response = "Invalid token";
			// Return it
			if (application.serverProduct eq 'Lucee') {
				// Do not serialize the response
				return response;
			} else {
				// Serialize the response
				serializedResponse = serializeJSON( response );
				// Send the response back to the client.
				return serializedResponse;
			}
			// Abort the process if the token is not validated.
			abort;
		}

		// Secure this function. This will abort the page and set a 403 status code if the user is not logged in
		secureFunction('EditTheme');

			transaction {

				// Update the database.
				// Load the entity.
				ThemeDbObj = entityLoadByPK("Theme", arguments.themeId);
				// Set the remove column to true
				ThemeDbObj.setUseTheme(0);
				// Save it
				EntitySave(ThemeDbObj);

			}

		// Return it
		if (application.serverProduct eq 'Lucee') {
			// Do not serialize the response
			return arguments.themeId;
		} else {
			// Serialize the response
			serializedResponse = serializeJSON( arguments.themeId );
			// Send the response back to the client.
			return serializedResponse;
		}

	}

	/******************************************************************************************************
		Content Output
	*******************************************************************************************************/

	remote function saveContentTemplate(
		required csrfToken="" hint="Pass in the csrfToken",
		required action="" hint="Either updateCode or revertCode",
		required selectedContentThemes="",
		required contentTemplate="",
		codeColumn="" hint="The column in the contentOutput table that stores the code (example 'aboutWindowDesktop')",
		code="",
		applyAcrossDevices=""
	) returnformat="json" output="false" hint="Returns a json array." {

		// Verify the csrftoken.
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			// Set the response
			response = "Invalid token";
			// Return it
			if (application.serverProduct eq 'Lucee') {
				// Do not serialize the response
				return response;
			} else {
				// Send the response back to the client.
				return serializeJSON( response );
			}
			// Abort the process if the token is not validated.
			abort;
		}

		// Secure this function. This will abort the page and set a 403 status code if the user is not logged in
		secureFunction('EditTheme');

		// Include the string utilities.
		StringUtilsObj = createObject("component", application.stringUtilsComponentPath);

		// The code or action argument set to revertCode is necessary
		if (len(arguments.code) or ( len(arguments.action) and arguments.action eq 'revertCode' )) {
			// Each theme will have its own record. There can be one or more themes. A zero indicates that all was themes were selected and we will not create a unique theme record
			cfloop(list=arguments.selectedContentThemes, index="thisThemeId") {

				// Save it
				local.saveArgs = {};
				local.saveArgs["contentTemplate"] = arguments.contentTemplate;
				// Pass in the themeId, if it is 0 we wil not use it.
				if (thisThemeId is not 0) {
					local.saveArgs["themeId"] = thisThemeId;
				}
				if (arguments.action eq 'updateCode' and len(arguments.code)) {
					// Send the sanitized code with all forms used in the code mirror editor. If the applyAcrossDevices argument is true, update both columns
					if (arguments.applyAcrossDevices) {
						local.saveArgs["contentOutputMobile"] = StringUtilsObj.sanitizeStrForDb(arguments.code);
						local.saveArgs["contentOutputDesktop"] = StringUtilsObj.sanitizeStrForDb(arguments.code);
					} else {
						// Only update one column
						if (arguments.codeColumn contains 'Mobile') {
							local.saveArgs["contentOutputMobile"] = StringUtilsObj.sanitizeStrForDb(arguments.code);
						} else {
							local.saveArgs["contentOutputDesktop"] = StringUtilsObj.sanitizeStrForDb(arguments.code);
						}
					}

					// Set the active flag to true
					local.saveArgs["active"] = "1";
				} else if (arguments.action eq 'revertCode') {
					if (arguments.codeColumn contains 'Mobile') {
						local.saveArgs["revertMobile"] = "true";
					} else {
						local.saveArgs["revertDesktop"] = "true";
					}
					/* Set the active flag to false. 2026-10-13: this sat after the cfif, so it overrode active=1 above and every
					saved content template was stored as inactive; it belongs to reverting only. */
					local.saveArgs["active"] = "0";
				}
				contentTemplateId = application.blog.themes.saveContentOutput(argumentCollection = local.saveArgs);

			} // cfloop list="#thisContentTemplateThemes#" index="themeId"

			// Return true
			if (application.serverProduct eq 'Lucee') {
				// Do not serialize the response
				return 1;
			} else {
				// Serialize the response
				serializedResponse = serializeJSON( 1 );
				// Send the response back to the client.
				return serializedResponse;
			}

		} else {
			return "Must send code or revert arguments";
		}

	}

	remote function getThemesForDropdown(
		required csrfToken="",
		string themeId="",
		string themeIdList="",
		string themeIdNotInList="",
		boolean includeAllLabel="false",
		// Sent by contentTemplateEditor.cfm, and not used. Adobe ColdFusion (2025 Update 2, 2023 Update 14 and later) refuses an argument that isn't declared (2026-12-27).
		string includeAllThemes="",
		// Unused argument needed to prevent a bug after CF2023 Update 14
		_="" hint="This is required when there is an error on the server when Kendo UI automatically appends a '_' with a string to the URL when calling a remote method. This behavior is typical with the Kendo dropdowns, but it causes a bug that this solves with CF 2023 update 14."
	) returnformat="json" output="false" hint="Returns a json array to populate the themes dropdown used to create a new theme." {

		// Get the theme name and id.
		Data = application.blog.themes.getThemeNameAndId(
			themeId = arguments.themeId,
			themeIdList = arguments.themeIdList,
			themeIdNotInList = arguments.themeIdNotInList,
			includeAllLabel = arguments.includeAllLabel
		);

		// Return the data as a json object.
		local.jsonArgs = {};
		local.jsonArgs["hqlQueryObj"] = Data;
		local.jsonArgs["includeTotal"] = "false";
		local.jsonArgs["includeDataHandle"] = "false";
		// Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee.
		if (application.serverProduct eq 'Lucee') {
			local.jsonArgs["serializeData"] = "false";
		}
		jsonString = jsonArray.convertHqlQuery2JsonStruct(argumentCollection = local.jsonArgs);

		// Return the json string.
		return jsonString;

	}

	remote function getKendoThemesForDropdown(
		// Unused argument needed to prevent a bug after CF2023 Update 14
		_="" hint="This is required when there is an error on the server when Kendo UI automatically appends a '_' with a string to the URL when calling a remote method. This behavior is typical with the Kendo dropdowns, but it causes a bug that this solves with CF 2023 update 14."
	) returnformat="json" output="false" hint="Returns a json array to populate the kendo themes dropdown. Note: this function is not locked down as it is used for demonstration purposes." {

		// Get all of the kendo themes.
		Data = application.blog.themes.getKendoThemes();

		// Return the data as a json object.
		local.jsonArgs = {};
		local.jsonArgs["hqlQueryObj"] = Data;
		local.jsonArgs["includeTotal"] = "false";
		local.jsonArgs["includeDataHandle"] = "false";
		// Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee.
		if (application.serverProduct eq 'Lucee') {
			local.jsonArgs["serializeData"] = "false";
		}
		jsonString = jsonArray.convertHqlQuery2JsonStruct(argumentCollection = local.jsonArgs);

		// Return the json string.
		return jsonString;

	}

	remote function getFontsForDropdown(
		webSafeFont="false",
		themeFont="false",
		themeId="false" hint="Required when using themeFont",
		// Unused argument needed to prevent a bug after CF2023 Update 14
		_="" hint="This is required when there is an error on the server when Kendo UI automatically appends a '_' with a string to the URL when calling a remote method. This behavior is typical with the Kendo dropdowns, but it causes a bug that this solves with CF 2023 update 14."
		// Note: the csrfToken is not required for this query is also used on the external blog (non-admin). This query is not secured.
	) returnformat="json" output="false" hint="Returns a json array to populate the font dropdown." {

		// Get the fonts, don't  use the cached values.
		if (arguments.webSafeFont) {
			Data = application.blog.themes.getFont(webSafeFont=true);
		} else if (arguments.themeFont) {
			Data = application.blog.themes.getThemeFonts(themeId=arguments.themeId);
		} else {
			Data = application.blog.themes.getFont();
		}

		// Return the data as a json object.
		local.jsonArgs = {};
		local.jsonArgs["hqlQueryObj"] = Data;
		local.jsonArgs["includeTotal"] = "false";
		local.jsonArgs["includeDataHandle"] = "false";
		// Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee.
		if (application.serverProduct eq 'Lucee') {
			local.jsonArgs["serializeData"] = "false";
		}
		jsonString = jsonArray.convertHqlQuery2JsonStruct(argumentCollection = local.jsonArgs);

		// Return the json string.
		return jsonString;

	}

	/****************************************************************************************************
		Font Grid functions
	******************************************************************************************************/

	remote function getFontsForGrid(
		required csrfToken="",
		required gridType="kendo" hint="Either Kendo or jsGrid",
		// Arguments that may be supplied by the client jsGrid when filters are in place. These arguments are passed through the URL.
		font="",
		fontWeight="",
		italic="",
		fontType="",
		fileName="",
		webSafeFont="",
		googleFont="",
		useFont=""
	) returnformat="json" output="false" hint="Returns a json array to populate the fonts grid." {

		// Verify the token
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			// Set the response
			response = "Invalid token";
			// Return it
			if (application.serverProduct eq 'Lucee') {
				// Do not serialize the response
				return response;
			} else {
				// Serialize the response
				serializedResponse = serializeJSON( response );
				// Send the response back to the client.
				return serializedResponse;
			}
			// Abort the process if the token is not validated.
			abort;
		}

		// Secure this function. This will set a 403 status code and abort the page if the user is not logged in
		secureFunction('EditTheme');

		local.fontArgs = {};
		// Note: the following options are used on the open source jsGrid. The Kendo commercial grid has client side filtering and these are not used.
		if (arguments.font neq '') {
			local.fontArgs["font"] = arguments.font;
		}
		if (arguments.fontWeight neq '') {
			local.fontArgs["fontWeight"] = arguments.fontWeight;
		}
		if (arguments.italic neq '') {
			local.fontArgs["italic"] = arguments.italic;
		}
		if (arguments.fontType neq '') {
			local.fontArgs["fontType"] = arguments.fontType;
		}
		if (arguments.fileName neq '') {
			local.fontArgs["fileName"] = arguments.fileName;
		}
		if (arguments.webSafeFont neq '') {
			local.fontArgs["webSafeFont"] = arguments.webSafeFont;
		}
		if (arguments.googleFont neq '') {
			local.fontArgs["googleFont"] = arguments.googleFont;
		}
		if (arguments.useFont neq '') {
			local.fontArgs["useFont"] = arguments.useFont;
		}
		Data = application.blog.themes.getFont(argumentCollection = local.fontArgs);

		// Return the data as a json object.
		local.jsonArgs = {};
		local.jsonArgs["hqlQueryObj"] = Data;
		local.jsonArgs["includeTotal"] = "false";
		// When we use server side paging, we need to override the total and specify a new total which is the sum of the entire query.
		local.jsonArgs["overRideTotal"] = "false";
		local.jsonArgs["newTotal"] = "";
		// The Kendo grid is not using the data handle, the jsGrid does.
		if (gridType eq 'jsGrid') {
			// The includeDataHandle is used when the format is json (or jsonp), however, the data handle is not included when you want to make a javascript object embedded in the page.
			local.jsonArgs["includeDataHandle"] = "true";
			// If the data handle is not used, this can be left blank. If you are going to use a service on the cfc, typically, the value would be 'data'.
			local.jsonArgs["dataHandleName"] = "data";
		} else {
			local.jsonArgs["includeDataHandle"] = "false";
			local.jsonArgs["dataHandleName"] = "";
		}
		// Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee.
		if (application.serverProduct eq 'Lucee') {
			local.jsonArgs["serializeData"] = "false";
		}
		jsonString = jsonArray.convertHqlQuery2JsonStruct(argumentCollection = local.jsonArgs);

		// Return the json string.
		return jsonString;

	}

	remote function updateFontViaJsGrid(
		required csrfToken="" hint="Pass in the csrfToken",
		numeric fontId,
		string fontWeight="",
		string fontType="",
		boolean italic,
		boolean webSafeFont,
		string fileName="",
		boolean useFont
	) returnformat="json" output="false" hint="Updates the font via the jsGrid." {

		param name="error" type="boolean" default="false";
		param name="errorMessage" type="string" default="";

		// Validate the data
		// Verify the csrftoken.
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			error = true;
			errorMessage = errorMessage & "<li>Invalid token</li>";
		}

		if (not error) {

			// Secure this function. This will abort the page and set a 403 status code if the user is not logged in
			secureFunction('editTheme');

			fontId = application.blog.themes.saveFont(
				fontId = arguments.fontId,
				fontWeight = arguments.fontWeight,
				fontType = arguments.fontType,
				italic = arguments.italic,
				webSafeFont = arguments.webSafeFont,
				fileName = arguments.fileName,
				useFont = arguments.useFont
			);

			// For the jsGrid, we need to return: updatedItem: 1 (ie the fontId)
			response[ "success" ] = true;
			response[ "fontId" ] = arguments.fontId;

		} else { // cfif application.Udf.isLoggedIn()
			response[ "success" ] = false;
			response[ "errorMessage" ] = errorMessage;
		}

		// Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee.
		if (application.serverProduct eq 'Lucee') {
			thisResponse = response;
		} else {
			thisResponse = serializeJSON( response );
		}

    	// Send the response back to the client. This is a custom function in the jsonArray.cfc template.
    	return thisResponse;

	}

	remote function deleteFontViaJsGrid(
		required csrfToken="" hint="Pass in the csrfToken",
		required any fontId hint="Pass in the fontId"
	) returnformat="json" output="false" hint="Removes a font via the jsGrid." {

		// Verify the csrftoken.
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			// Set the response
			response = "Invalid token";
			// Return it
			if (application.serverProduct eq 'Lucee') {
				// Do not serialize the response
				return response;
			} else {
				// Serialize the response
				serializedResponse = serializeJSON( response );
				// Send the response back to the client.
				return serializedResponse;
			}
			// Abort the process if the token is not validated.
			abort;
		}

		// Secure this function. This will abort the page and set a 403 status code if the user is not logged in
		secureFunction('EditTheme');

			transaction {

				// Update the database.
				// Load the entity.
				FontDbObj = entityLoad("Font", { FontId = arguments.fontId }, "true" );
				// Delete it
				EntityDelete(FontDbObj);

			}

			// Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee.
			if (application.serverProduct eq 'Lucee') {
				thisResponse = arguments.fontId;
			} else {
				thisResponse = serializeJSON( arguments.fontId );
			}

		return thisResponse;
	}

	/******************************************************************************************************
		Fonts
	*******************************************************************************************************/

	remote function uploadFont(
		required csrfToken="" hint="Pass in the csrfToken",
		string fontName="",
		files="" // The upload itself, which cffile reads from the form. Adobe ColdFusion (2025 Update 2, 2023 Update 14 and later) refuses an argument that isn't declared (2026-12-27).
	) output="false" returnformat="json" hint="Very similiar to the uploadImage and uploadVideo functions, but this function uploads fonts and inserts a font record into the database. If the updates were successful, it returns an empty json array." {
		// Error params
		param name="error" default="false" type="boolean";
		param name="errorMessage" default="" type="string";

		// Verify the token
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			// Set the response
			response = "Invalid token";
			// Return it
			if (application.serverProduct eq 'Lucee') {
				// Do not serialize the response
				return response;
			} else {
				// Serialize the response
				serializedResponse = serializeJSON( response );
				// Send the response back to the client.
				return serializedResponse;
			}
			// Abort the process if the token is not validated.
			abort;
		}

		// Secure this function. This will abort the page and set a 403 status code if the user is not logged in
		secureFunction('EditTheme');

		if (application.Udf.isLoggedIn()) {

			// Note: this function follows the best practices given by http://learncfinaweek.com/course/index/section/Security/item/File_Uploads/.

			// ************************************ Error checking ************************************

			// Put this in a catch block
			try {

				// Upload all of the files to ColdFusion's temporary directory and then check the file(s) before we upload them to our permanent destination. The file field name may vary here, its different for the uppy (ie. files[]) and tinymce (ie file) interfaces, so don't  use it. Note: I am having problems nailing down the font mime type and need to turn off the scrict argument here as the upload fails with the arg set to true.
				cffile(
					action="uploadAll",
					accept=".otf, .ttf, .woff, .woff2",
					strict="false",
					destination=getTempDirectory(),
					mode="644",
					nameconflict="overwrite",
					result="UploadObj"
				);

			} catch (any cfcatch) {
				// File is not written to disk if error is thrown
				// Prevent zero length files
				if (findNoCase( "No data was received in the uploaded", cfcatch.message )) {
					error = true;
					errorMessage = errorMessage & "<li>Zero length file</li>";
				// Prevent invalid file types
				} else if (findNoCase( "No data was received in the uploaded", cfcatch.message )) {
					error = true;
					errorMessage = errorMessage & "<li>The MIME type or the Extension of the uploaded file</li>";
				// Prevent empty form field
				} else if (findNoCase( "did not contain a file.", cfcatch.message )) {
					error = true;
					errorMessage = errorMessage & "<li>Empty form</li>";
				// Catch all other errors
				} else {
					error = true;
					errorMessage = errorMessage & "<li>Unhandled File Upload Error: #errorText(cfcatch.message)#</li>";
				}
			}

			// *********** If there were no errors, move the font to the desired destination  ************
			if (not error) {

				// There can be one or more font. Loop through the font array provided by cffile
				cfloop(array=UploadObj, item="font") {

					/* Reject anything over 2MB - a real webfont file (woff/woff2/ttf/otf) is virtually always
					well under 1MB, so this is already generous. Lower risk than images/video (fonts are small by
					nature), but the same missing check as uploadImage/uploadVideo existed here too. */
					if (font.fileSize gt (2 * 1024 * 1024)) {
						cffile(action="delete", file="#font.ServerDirectory#/#font.ServerFile#");
						response = {};
						response["errorMessage"] = "<ul><li>Font file is too large (" & numberFormat(font.fileSize / 1024 / 1024, "0.0") & "MB). The maximum allowed size is 2MB.</li></ul>";
						if (application.serverProduct eq 'Lucee') {
							return response;
						} else {
							return serializeJSON(response);
						}
					}

					// Determine the mime type
					mimeType = fileGetMimeType( font.ServerDirectory & '/' & font.ServerFile, true );

					// Set our final destination.
					destination = expandPath("#application.baseUrl#/assets/fonts/");

					// Move the file to the final destination.
					cffile(
						action="move",
						source="#font.serverDirectory#/#font.serverFile#",
						destination=destination,
						mode="644"
					);

					// Get the file name
					fileName = font.serverFile;
					// Get the full path and the name of the file
					fontUrl = application.baseUrl & "/assets/fonts/" & font.serverFile; // 2026-11-22: was /common/font/, a folder that never existed

					// Determine if this is a woff or woff2 file
					param name="woff" default="false";
					param name="woff2" default="false";
					if (fileName contains '.woff2') {
						woff2 = true;
					} else if (fileName contains '.woff') {
						woff = true;
					}

					// We don't  want to save the extension in the file name. We will determine it dyncamically based upon the woff and woff2 columns in the font table.
					fileNameWithoutExtension = trim(listGetAt(fileName, 1, '.'));

					Data = ormExecuteQuery("
						SELECT new Map (
							FontId as FontId,
							FileName
						)
						FROM
							Font as Font
						WHERE
							Font.FileName = :fileName
					", { fileName: trim(fileNameWithoutExtension) });

					if (arrayLen(Data)) {
						fontId = application.blog.themes.updateFontRecordAfterUpload(
							fontId = Data[1]['FontId'],
							woff = woff,
							woff2 = woff2
						);
					} else {
						fontId = application.blog.themes.insertFontRecord(
							fileName = fileName,
							woff = woff,
							woff2 = woff2,
							webSafeFont = "0",
							selfHosted = "1",
							useFont = "1"
						);
					}

				} // cfloop array="#UploadObj#" item="video"

				// Create a new location struct with the new video URL. Also include the new mediaId. This is needed as we have not yet saved the comment when the video is uploaded.

				// Get the extension
				if (woff) {
					woffExtension = '.woff';
				} else if (woff2) {
					woffExtension = '.woff2';
				}
				/* Note: the following syntax no longer works with CF2021 (it worked in CF2016). The keys are not preserved and are in uppercase.
				cfset uploadedFontStruct = { fontUrl="#fontUrl#", fontId="#fontId#" }
				*/
				uploadedFontStruct["fontUrl"] = "#fontUrl#";
				uploadedFontStruct["fontId"] = "#fontId#";

				// Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee.
				if (application.serverProduct eq 'Lucee') {
					thisResponse = uploadedFontStruct;
				} else {
					thisResponse = serializeJSON( uploadedFontStruct );
				}

				return thisResponse;

			} else {

				// Serialize our error list
				response[ "errorMessage" ] = "<ul>" & errorMessage & "</ul>";

				// Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee.
				if (application.serverProduct eq 'Lucee') {
					thisResponse = response;
				} else {
					thisResponse = serializeJSON( response );
				}

				return thisResponse;
			}
		} else {
			response[ "errorMessage" ] = "<ul>Not logged in</ul>";
			// Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee.
			if (application.serverProduct eq 'Lucee') {
				thisResponse = response;
			} else {
				thisResponse = serializeJSON( response );
			}

			return thisResponse;
		} // cfif application.Udf.isLoggedIn()

	}

	remote function saveFontAfterUpload(
		required csrfToken="" hint="Pass in the csrfToken",
		required string fontIdList,
		string fields="" hint="JSON, the fields of all the fonts: { font1, fileName1, fontWeight1, font2, ... }. As one argument, because Adobe ColdFusion (2025 Update 2, 2023 Update 14 and later) refuses the call for each field that isn't one (2026-12-27)."
	) output="false" returnformat="json" hint="This takes a list of font id's and passes what the user entered into the form to upload the font records after an upload." {

		// Error params
		param name="error" default="false" type="boolean";
		param name="errorMessage" default="" type="string";

		// Verify the token
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			// Set the response
			response = "Invalid token";
			// Return it
			if (application.serverProduct eq 'Lucee') {
				// Do not serialize the response
				return response;
			} else {
				// Serialize the response
				serializedResponse = serializeJSON( response );
				// Send the response back to the client.
				return serializedResponse;
			}
			// Abort the process if the token is not validated.
			abort;
		}

		// Secure this function. This will abort the page and set a 403 status code if the user is not logged in
		secureFunction('EditTheme');

		// As if each field was sent by itself. The arguments above are never overwritten.
		if (isJSON(arguments.fields) and isStruct(deserializeJSON(arguments.fields))) {
			structAppend(arguments, deserializeJSON(arguments.fields), false);
		}

		// Remove any duplicates in the list that was send in
		sanitizedFontIdList = listRemoveDuplicates(fontIdList, '_', true);

		if (application.Udf.isLoggedIn()) {

			// Loop through the fontIdList
			cfloop(from="1", to=listLen(sanitizedFontIdList, '_'), index="i") {
				// Get the values of the form
				fontId = listGetAt(sanitizedFontIdList, i, '_');
				// The font and other fields are coming in as a form like so: font1, 2, 3, etc
				font = postedValue("font#i#", arguments);
				fileName = postedValue("fileName#i#", arguments);
				fontWeight = postedValue("fontWeight#i#", arguments);
				fontType = postedValue("fontType#i#", arguments);
				// Note: these checkboxes are not sent along if they were not checked.
				if (isDefined("italic#i#")) {
					italic = postedValue("italic#i#", arguments);
				} else {
					italic = false;
				}
				if (isDefined("googleFont#i#")) {
					googleFont = postedValue("googleFont#i#", arguments);
				} else {
					googleFont = false;
				}

				// Save the font
				// cftry
					fontId = application.blog.themes.saveFont(
						fontId = fontId,
						// Optional args
						fileName = fileName,
						font = font,
						fontWeight = fontWeight,
						italic = italic,
						fontType = fontType,
						selfHosted = "1"
					);

					/* cfcatch type="any"
						cfset response[ "errorMessage" ] = "<ul>" & errorMessage & "</ul>"
					/cfcatch
				/cftry */

			} // cfloop from="1" to="#listLen(sanitizedFontIdList)#" index="i"

			response[ "success" ] = "true";

		} else {
			response[ "errorMessage" ] = "<ul>Not logged in</ul>";
		} // cfif application.Udf.isLoggedIn()

		// Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee.
		if (application.serverProduct eq 'Lucee') {
			thisResponse = response;
		} else {
			thisResponse = serializeJSON( response );
		}

		return thisResponse;

	}

	remote function saveFont(
		required csrfToken="" hint="Pass in the csrfToken",
		required string fontId,
		// Optional args
		string fileName="",
		string font="",
		string fontAlias="",
		string fontWeight="",
		boolean italic="false",
		string fontType="",
		string webSafeFont="",
		string googleFont="",
		string selfHosted="",
		string useFont=""
	) output="false" returnformat="json" hint="Used to save a font in the database. If the updates were successful, it returns an empty json array." {
		// Error params
		param name="error" default="false" type="boolean";
		param name="errorMessage" default="" type="string";

		// Verify the token
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			// Set the response
			response = "Invalid token";
			// Return it
			if (application.serverProduct eq 'Lucee') {
				// Do not serialize the response
				return response;
			} else {
				// Serialize the response
				serializedResponse = serializeJSON( response );
				// Send the response back to the client.
				return serializedResponse;
			}
			// Abort the process if the token is not validated.
			abort;
		}

		// Secure this function. This will abort the page and set a 403 status code if the user is not logged in
		secureFunction('EditTheme');

		if (application.Udf.isLoggedIn()) {

			// ************************************ Error checking ************************************

			// Put this in a catch block
			try {

				local.fontArgs = {};
				local.fontArgs["fontId"] = arguments.fontId;
				// Optional args
				local.fontArgs["fileName"] = arguments.fileName;
				local.fontArgs["font"] = arguments.font;
				local.fontArgs["fontAlias"] = arguments.fontAlias;
				if (arguments.fontWeight neq "") {
					local.fontArgs["fontWeight"] = arguments.fontWeight;
				}
				if (arguments.italic neq "") {
					local.fontArgs["italic"] = arguments.italic;
				}
				if (arguments.fontType neq "") {
					local.fontArgs["fontType"] = arguments.fontType;
				}
				if (arguments.webSafeFont neq "") {
					local.fontArgs["webSafeFont"] = arguments.webSafeFont;
				}
				if (arguments.googleFont neq "") {
					local.fontArgs["googleFont"] = arguments.googleFont;
				}
				if (arguments.selfHosted neq "") {
					local.fontArgs["selfHosted"] = arguments.selfHosted;
				}
				if (arguments.useFont neq "") {
					local.fontArgs["useFont"] = arguments.useFont;
				}
				fontId = application.blog.themes.saveFont(argumentCollection = local.fontArgs);
				// Pass back the font id
				response[ "success" ] = true;
				response[ "fontId" ] = fontId;

			} catch (any cfcatch) {
				// Serialize our error list
				response[ "errorMessage" ] = "<ul>" & errorMessage & "</ul>";
			}
		} else {
			response[ "errorMessage" ] = "<ul>Not logged in</ul>";
		} // cfif application.Udf.isLoggedIn()

		// Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee.
		if (application.serverProduct eq 'Lucee') {
			thisResponse = response;
		} else {
			thisResponse = serializeJSON( response );
		}

		return thisResponse;

	}

	/******************************************************************************************************
		FavIcon
	*******************************************************************************************************/

	remote function uploadFavIcon(
		required csrfToken="" hint="Pass in the csrfToken",
		files="" // The upload itself, which cffile reads from the form. Adobe ColdFusion (2025 Update 2, 2023 Update 14 and later) refuses an argument that isn't declared (2026-12-27).
	) output="false" returnformat="json" hint="Very similiar to the uploadImage, uploadFont and uploadVideo functions, but this function uploads FavoriteIcons to the root directory of the blog. If the updates were successful, it returns a 1 indicating success" {
		// Error params
		param name="error" default="false" type="boolean";
		param name="errorMessage" default="" type="string";

		// Verify the token
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			// Set the response
			response = "Invalid token";
			// Return it
			if (application.serverProduct eq 'Lucee') {
				// Do not serialize the response
				return response;
			} else {
				// Serialize the response
				serializedResponse = serializeJSON( response );
				// Send the response back to the client.
				return serializedResponse;
			}
			// Abort the process if the token is not validated.
			abort;
		}

		// Secure this function. This will abort the page and set a 403 status code if the user is not logged in
		secureFunction('EditTheme');

		if (application.Udf.isLoggedIn()) {

			// Note: this function follows the best practices given by http://learncfinaweek.com/course/index/section/Security/item/File_Uploads/.

			// ************************************ Error checking ************************************

			// Put this in a catch block
			try {

				// Upload all of the files to ColdFusion's temporary directory and then check the file(s) before we upload them to our permanent destination. The file field name may vary here, its different for the uppy (ie. files[]) and tinymce (ie file) interfaces, so don't  use it. Note: I am having problems nailing down the font mime type and need to turn off the scrict argument here as the upload fails with the arg set to true.
				cffile(
					action="uploadAll",
					accept=".png, .webmanifest, .json, .ico",
					strict="false",
					destination=getTempDirectory(),
					mode="644",
					nameconflict="overwrite",
					result="UploadObj"
				);

			} catch (any cfcatch) {
				// File is not written to disk if error is thrown
				// Prevent zero length files
				if (findNoCase( "No data was received in the uploaded", cfcatch.message )) {
					error = true;
					errorMessage = errorMessage & "<li>Zero length file</li>";
				// Prevent invalid file types
				} else if (findNoCase( "No data was received in the uploaded", cfcatch.message )) {
					error = true;
					errorMessage = errorMessage & "<li>The MIME type or the Extension of the uploaded file</li>";
				// Prevent empty form field
				} else if (findNoCase( "did not contain a file.", cfcatch.message )) {
					error = true;
					errorMessage = errorMessage & "<li>Empty form</li>";
				// Catch all other errors
				} else {
					error = true;
					errorMessage = errorMessage & "<li>Unhandled File Upload Error: #errorText(cfcatch.message)#</li>";
				}
			}

			// *********** If there were no errors, move the font to the desired destination  ************
			if (not error) {

				// There can be one or more font. Loop through the font array provided by cffile
				cfloop(array=UploadObj, item="file") {

					// Set our final destination.
					destination = expandPath("#application.baseUrl#/");

					// Move the file to the final destination.
					cffile(
						action="move",
						source="#file.serverDirectory#/#file.serverFile#",
						destination=destination,
						mode="644"
					);

				} // cfloop array="#UploadObj#" item="video"

				// Create a new success struct
				/* CF2021 converts this to uppercase.
				cfset successStruct = { success="1" } */
				successStruct["success"] = "1";

					// Return the structure with the video back to the client
				// Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee.
				if (application.serverProduct eq 'Lucee') {
					thisResponse = successStruct;
				} else {
					thisResponse = serializeJSON( successStruct );
				}

				return thisResponse;

			} else {

				// Serialize our error list
				response[ "errorMessage" ] = "<ul>" & errorMessage & "</ul>";
				// Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee.
				if (application.serverProduct eq 'Lucee') {
					thisResponse = response;
				} else {
					thisResponse = serializeJSON( response );
				}

		return thisResponse;
			}
		} else {
			response[ "errorMessage" ] = "<ul>Not logged in</ul>";
			// Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee.
			if (application.serverProduct eq 'Lucee') {
				thisResponse = response;
			} else {
				thisResponse = serializeJSON( response );
			}

			return thisResponse;
		} // cfif application.Udf.isLoggedIn()

	}

	remote function saveThemeEditor(
		required string csrfToken="",
		required string action="",
		string themeId="0",
		string look="{}" hint="The look as JSON, keyed like blog.cfc getTheme().",
		string field="" hint="picture: the theme picture's name, such as BlogBackgroundImage.",
		string kind="" hint="brand: logo, logoMobile, social or footer.",
		string dataUrl="" hint="picture and brand: the picture as a data URL. Empty clears a brand picture.",
		string name="" hint="shown: the content template's name.",
		string shown="true",
		string head="",
		string tail="",
		string favicon="",
		string path="" hint="brand: the path of a picture already in the images folder, instead of dataUrl (2026-12-07)."
	) returnformat="json" output="false" hint="The Themes window (110, admin/adminInterface/themeEditor.cfm, 5.0) - through models/ThemeEditor.cfc. action = use (the theme in use; themeId 0 for none), look (save a theme's look), draft (the look being edited, for the preview), picture (upload a theme picture), brand (the site's logo, mobile logo, social or footer picture, in every theme), shown (show or hide a window, pod, the menu or the footer) or code (the site's custom code). Only for someone who may edit themes (EditTheme)." {

		var response = { "success": false, "errorMessage": "" };
		var editor = "";
		var lookStruct = {};

		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		secureFunction('EditTheme');

		if (application.Udf.isLoggedIn()) {
			editor = application.blog.getThemeEditor();
			try {
				if (listFind("look,draft", arguments.action)) {
					lookStruct = isJSON(arguments.look) ? deserializeJSON(arguments.look) : {};
					if (not isStruct(lookStruct)) { lookStruct = {}; }
				}
				switch (arguments.action) {
					case "use": editor.useTheme(val(arguments.themeId)); break;
					case "look": editor.saveLook(val(arguments.themeId), lookStruct); break;
					case "draft": editor.saveDraft(val(arguments.themeId), lookStruct); break;
					case "picture": response[ "path" ] = editor.saveThemePicture(arguments.field, arguments.dataUrl); break;
					case "brand": response[ "url" ] = editor.saveBrandPicture(arguments.kind, arguments.dataUrl, arguments.path); break;
					case "shown": editor.setContentShown(arguments.name, isBoolean(arguments.shown) and arguments.shown); break;
					case "code": editor.saveCustomCode(arguments.head, arguments.tail, arguments.favicon, val(arguments.themeId)); break;
					// 2026-12-07: a theme's name, and whether visitors are offered it.
					case "rename": editor.renameTheme(val(arguments.themeId), arguments.name); break;
					case "offer": editor.setThemeOffered(val(arguments.themeId), isBoolean(arguments.shown) and arguments.shown); break;
					default: throw(type="GalaxieBlog.ThemeEditor", message="Unknown action.");
				}
				response[ "success" ] = true;
			} catch (any cfcatch) {
				response[ "errorMessage" ] = cfcatch.type eq "GalaxieBlog.ThemeEditor" ? errorText(cfcatch.message) : "This could not be saved: " & errorText(cfcatch.message);
			}
		}

		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

}

