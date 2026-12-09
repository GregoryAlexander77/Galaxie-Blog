<cfsilent>
<!--- This window is opened by the blog with URL arguments. When it is requested without them (a bot, for example), use empty values instead of raising an error. --->
<cfscript>
	param name="URL.otherArgs" default="";
	param name="URL.otherArgs1" default="";
	param name="URL.optArgs" default="";
	param name="URL.interfaceId" default="";
	// Debug flag. This will print the interfaceId along with the args send via the URL
	debug = 0;
	// Get the current theme
	selectedThemeAlias= trim(application.blog.themes.getSelectedThemeAlias());
	// Get the Theme data for this theme.
	getTheme = application.blog.themes.getTheme(themeAlias=selectedThemeAlias);
	// Get the Kendo theme.
	kendoTheme = getTheme[1]["KendoTheme"];
	// Also set the selectedTheme var for the menu. This should always be false here
	selectedTheme = false;
	// Get the current theme Id
	themeId = getTheme[1]["ThemeId"];
	// Get the body font
	themeBodyFont = getTheme[1]["Font"];
	// Is this a dark theme (such as Orion)?
	darkTheme = getTheme[1]["DarkTheme"];
	// Instantiate the default content object
	DefaultContentObj = createObject("component", application.defaultContentObjPath);
	// Instantiate the sting utility object
	StringUtilsObj = createObject("component", application.stringUtilsComponentPath);
	if (application.deferScriptsAndCss) {
		// Defers the loading of the script and css using the deferjs library.
		scriptTypeString = "deferjs";
	} else {
		scriptTypeString = "text/javascript";
	}
	// Get client properties. This will be used to set the interfaces depending upon the screen size
	try {
		screenHeight = cookie['screenHeight'];
		screenWidth = cookie['screenWidth'];
	} catch (any cfcatch) {
		screenHeight = 9999;
		screenWidth = 9999;
	}
	// Determine if we should show the interface for small screens
	if (session.isMobile or session.isTablet) {
		smallScreen = true;
	} else {
		smallScreen = false;
	}
	// Instantiate the HTMLUtils cfc. This is used to create alternating table rows
	HtmlUtilsObj = createObject("component", application.htmlUtilsComponentPath);
	// Instantiate the sting utility object. We are using this to remove empty strings from the code preview.
	StringUtilsObj = createObject("component", application.stringUtilsComponentPath);
	// Instantiate the default content object to get the preview
	DefaultContentObj = createObject("component", application.defaultContentObjPath);
</cfscript>
</cfsilent>
<cfif debug>
	<cfdump var="#URL#">
</cfif>
<!--- This window handles many interfaces. Pass in the interfaceId. Other arguments may include the URL.optArgs, URL.otherArgs, and URL.otherArgs1. See the createAdminInterface javascript function in the /includes/templates/blogJsContent.cfm template for more information. --->
<cfswitch expression="#URL.otherArgs#">
	
<!---//***********************************************************************************************
						Header with Navigation Menu
//************************************************************************************************--->
<cfcase value="compositeHeaderDesktop">
	<!--- Output the content and remote any empty lines --->
	<cfoutput>#StringUtilsObj.removeEmptyLinesInStr(DefaultContentObj.getDefaultContentPreview(getTheme,URL.otherArgs))#</cfoutput>
</cfcase>
									   
</cfswitch>
