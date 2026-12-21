<cfsilent>	
<!--- This window is opened by the blog with URL.aboutWhat: 1 is about, 2 is the bio and 3 is the download. Stop quietly when it is missing or is something else (a bot, for example) instead of raising an error. --->
<cfscript>
	param name="URL.aboutWhat" default="";
	if (not listFind("1,2,3", URL.aboutWhat)) {
		abort;
	}
	// Get the current theme
	selectedThemeAlias = trim(application.blog.themes.getSelectedThemeAlias());
	// Get the Theme data for this theme.
	getTheme = application.blog.themes.getTheme(themeAlias=selectedThemeAlias);
	// Set the Kendo theme
	kendoTheme = getTheme[1]["KendoTheme"];
	// Is this a dark theme (such as Orion)?
	darkTheme = getTheme[1]["DarkTheme"];
</cfscript>
</cfsilent>
<style>
	#about {
		<!--- Subtle drop shadow on the header banner that stretches across the page. --->
		box-shadow: 0 4px 8px 0 rgba(0, 0, 0, 0.2), 0 6px 20px 0 rgba(0, 0, 0, 0.19);	
	}
</style>
<cfif URL.aboutWhat eq 1>
	<cfinclude  template="#application.baseUrl#/includes/templates/content/windows/about.cfm">
<cfelseif URL.aboutWhat eq 2>
	<cfinclude  template="#application.baseUrl#/includes/templates/content/windows/bio.cfm">
<cfelseif URL.aboutWhat eq 3>
	<cfinclude  template="#application.baseUrl#/includes/templates/content/windows/download.cfm">	
</cfif>