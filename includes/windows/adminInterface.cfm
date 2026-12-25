<!--- Which windows can be shown (2026-10-14):
	- a logged-in user: the windows their role has the capability for (2026-12-16; the list is in models/services/Users.cfc
	  adminWindowCapabilities). For the others, a note saying what's missing;
	- otherwise: the login window (0), and the new-user profile (11) when opened from the invite link (login.cfm passes the
	  invite key as otherArgs1). --->
<cfscript>
	param name="URL.adminInterfaceId" default="";
	adminWindowAllowed = URL.adminInterfaceId eq "0";
	adminWindowRefusal = "";
	if (URL.adminInterfaceId eq "11" and structKeyExists(URL, "optArgs") and structKeyExists(URL, "otherArgs1") and len(trim(URL.otherArgs1)) gte 20) {
		invitedUserMatch = ormExecuteQuery("SELECT u.UserId FROM Users u WHERE u.UserName = :userName AND u.Password = :inviteKey AND u.Active = :active", { userName = trim(URL.optArgs), inviteKey = trim(URL.otherArgs1), active = true });
		adminWindowAllowed = arrayLen(invitedUserMatch) gt 0;
	}
	if (not adminWindowAllowed and application.Udf.isLoggedIn()) {
		// The user window reads this id; a plain whole number, so that it is the same one that is checked.
		if (URL.adminInterfaceId eq "7" and structKeyExists(URL, "optArgs") and isNumeric(URL.optArgs)) {
			URL.optArgs = int(URL.optArgs);
		}
		adminWindowRefusal = application.blog.users.adminWindowRefusal(URL.adminInterfaceId, URL.optArgs ?: "", URL.otherArgs ?: "");
		adminWindowAllowed = not len(adminWindowRefusal);
	}
	if (len(adminWindowRefusal)) {
		// Signed in, without the right: say so in the window. (With a 403 the window would stay empty.)
		cfcontent(reset="true");
		cfheader(name="X-Galaxie-Refused", value="1");
		writeOutput('<blockquote class="k-notification-info" style="margin: 20px;"><p><strong>You can''t open this.</strong> ' & encodeForHtml(adminWindowRefusal) & '</p></blockquote>');
		abort;
	}
	if (not adminWindowAllowed) {
		cfheader(statuscode="403");
		cfcontent(reset="true");
		abort;
	}
</cfscript>
<html> 
<!--- Buttons and links to windows this role can't open (2026-12-16, Users.cfc). --->
<cfset closedWindowCss = application.blog.users.closedWindowCss()>
<cfif len(closedWindowCss)><style><cfoutput>#closedWindowCss#</cfoutput></style></cfif>
<cfsilent>
<!--- Debug flag. This will print the interfaceId along with the args send via the URL --->
<cfscript>
	debug = false;
	// Generate the session Cross-Site Request Forgery (CSRF) token. This will be validated on the server prior to the login logic for security.
	// The forceNew argument does not work for versions less than 2018, however, CF2021 needs this argument or the token will change every time causing errors. Note: while the forceNew argument was not introduced until 2018, having csrfGenerateToken on the page with a forceNew argument will cause an error with 2016, even if you put it in a catch block or have two logical branches depending upon the version.
	csrfToken = csrfGenerateToken("admin", false);
	// forceNew=false
	// Get the current theme
	selectedThemeAlias= trim(application.blog.themes.getSelectedThemeAlias());
	// Get the Theme data for this theme.
	getTheme = application.blog.themes.getTheme(themeAlias=selectedThemeAlias);
	// Get the Kendo theme.
	kendoTheme = getTheme[1]["KendoTheme"];
	// Get the current theme Id
	themeId = getTheme[1]["ThemeId"];
	// Get the body font
	themeBodyFont = getTheme[1]["Font"];
	// Is this a dark theme (such as Orion)?
	darkTheme = getTheme[1]["DarkTheme"];
	// Instantiate the HTMLUtils cfc. This is used to create alternating table rows
	HtmlUtilsObj = createObject("component", application.htmlUtilsComponentPath);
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
</cfscript>

<!--- Clear CF Caching 
Note: the following flush line is broke with CF2023
<cfcache action="flush"></cfcache>
--->
	
<!--- Note:  --->
<!--- Include tinymce. --->
<!--- TinyMce notes: the tinymce scripts may be also placed in the head tag on the /admin/index.cfm page. 
If I place the tinymce scripts here, the setContent method does not work and the editors are not kept in memory. Nor can I get the content of the editor. This is also the case if the scripts are included here and on the index.cfm page. If I don't  place them here and keep the script in the head of the index page, the editors are preserved in memory, I can get the content and use the setContent method as well- but the editors disappear after the first use. --->
</cfsilent>
<cfif debug>
	<cfscript>
		cfinvoke(component="#application.apiComponentPath#.SignIn", method="verifyCsrfToken", returnvariable="validCsrf") {
			cfinvokeargument(name="csrfToken", value=csrfToken);
		}
	</cfscript>
	Debugging:<br/>
	<!---<cfdump var="#session#">--->
	<!---<cfdump var="#cgi#">--->
	<cfoutput>
	adminInterfaceId: #URL.adminInterfaceId# <br>
	URL.optArgs: #URL.optArgs#<br>
	<cfif isDefined("URL.otherArgs")> URL.otherArgs:  #URL.otherArgs#</cfif>
	<cfif isDefined("URL.otherArgs1")> URL.otherArgs1: #URL.otherArgs1#</cfif><br/>
	
	csrfToken: #csrfToken#<br/>
	CSRFVerifyToken('admin', csrfToken): #CSRFVerifyToken(csrfToken, 'admin')#<br/>
	validCsrf: #validCsrf#<br/>
	screenHeight: #screenHeight#<br/>
	screenWidth: #screenWidth#<br/>
	smallScreen: #smallScreen#<br/>
	</cfoutput>
</cfif>
	
<!--- 
TinyMce styles 
!!! This style is critical for tiny mce dialogs to work properly!!! 
--->
<style>
	<!--- Set the z-index of the dialogs so that they appear above any other dialog windows. This is absolutely necessary when the UI is already in a dialog, such as a Kendo window. --->
	.tox {
		z-index: 16000 !important;
	}
	
	.tox-tinymce-inline {
		z-index: 30050 !important;
	}
	
	.tox-silver-sink .tox-tinymce-aux {
		z-index: 30060 !important;
	}
	
	.tox-pop .tox-pop--top .tox-pop__dialog .tox-tinymce-aux .tox-toolbar {
		z-index: 30070 !important;
	}
	
	.modal {
		z-index: 30040;
	}

	<!--- A ribbon button drawn with a Font Awesome icon keeps its color when TinyMCE disables it; grey it like Kendo's disabled
	look (11-05, owner: Edit picture greyed out for a picture linked from another site). --->
	.tox .tox-tbtn--disabled .fontAwesomeIcon {
		opacity: .4;
	}
	.modal-backdrop {
		z-index: 30030;
	}

	label {
		font-weight: normal;
	}

	.normalFontWeight {
		font-weight: 300;
	}
</style>

<!--- Common scripts --->
<script>
	<!--- Post editor scripts This function reloads the media preview when new media has been uploaded --->
	function reloadEnclosureThumbnailPreview(postId){
		<!--- alert('reloading thumbnail') --->
		$("#mediaPreview").html("<p>Retrieving media....</p>").load("loadPreview.cfm?previewId=1&optArgs=" + postId);
	}

	<!--- Same pattern as reloadEnclosureThumbnailPreview() above, for a Page Collection's hero image - see
	loadPreview.cfm's previewId=2 and pageCollectionDetail.cfm's #pcHeroPreview-<id> div. --->
	function reloadPageCollectionHeroPreview(pageCollectionId){
		$("#pcHeroPreview-" + pageCollectionId).html("<p>Retrieving media....</p>").load("loadPreview.cfm?previewId=2&optArgs=" + pageCollectionId);
	}
</script>

<!--- This window handles many interfaces. Pass in the interfaceId. Other arguments may include the URL.optArgs, URL.otherArgs, and URL.otherArgs1. See the createAdminInterface javascript function in the /includes/templates/blogJsContent.cfm template for more information. --->

<cfswitch expression="#URL.adminInterfaceId#">
	
<!---//***********************************************************************************************
						Login
//************************************************************************************************--->
	
<cfcase value="0">
	<cfinclude template="../../admin/adminInterface/ajaxLogin.cfm">
</cfcase>
	
<!---//***********************************************************************************************
						Comments Grid
//************************************************************************************************--->
	
<cfcase value=1>
	<cfif application.kendoCommercial>
		<!---//***********************************************************************************************
						kendo grid Comments
		//************************************************************************************************--->
		<cfinclude template="../grids/kendo/comments.cfm">

	<cfelse><!---<cfif application.kendoCommercial>--->
		<!---//***********************************************************************************************
						jsGrid Comments
		//************************************************************************************************--->
		<cfinclude template="../grids/jsGrid/comments.cfm">

	</cfif><!---<cfif application.kendoCommercial>--->
</cfcase>
			
<!---//*******************************************************************************************************************
				Comment Detail Page
//********************************************************************************************************************--->
			
<cfcase value=2>
	<cfinclude template="../../admin/adminInterface/commentDetail.cfm">	  
</cfcase>
			
<!--- //************************************************************************************************
		Photo Gallery and Carousel
//**************************************************************************************************--->
			
<cfcase value=3>
	<cfinclude template="../../admin/adminInterface/uppyGalleryAndCarousel.cfm">	
</cfcase>
	
<!--- //************************************************************************************************
		Gallery Items
//**************************************************************************************************--->
		
<cfcase value=4>
	<cfinclude template="../../admin/adminInterface/galleryItems.cfm">  		
</cfcase>
		
<!---//*******************************************************************************************************************
				Post Grid
//********************************************************************************************************************--->
<cfcase value=5>
	<!--- Blog Posts / Pages / Page Collections switcher (contentGridSwitcher.cfm). --->
	<cfset currentGridWindowId = 5><cfinclude template="contentGridSwitcher.cfm">
	
	<cfif application.kendoCommercial>
		<!---//***********************************************************************************************
						kendo grid Comments
		//************************************************************************************************--->
		<cfinclude template="../grids/kendo/posts.cfm">

	<cfelse><!---<cfif application.kendoCommercial>--->
		<!---//***********************************************************************************************
						jsGrid Comments
		//************************************************************************************************--->
		<cfinclude template="../grids/jsGrid/posts.cfm">

	</cfif><!---<cfif application.kendoCommercial>--->
</cfcase>
			
<!---//*******************************************************************************************************************
				Post Detail Page
//********************************************************************************************************************--->
<cfcase value=6>
	<cfinclude template="../../admin/adminInterface/postDetail.cfm">  
</cfcase>

<!--- //************************************************************************************************
		User Detail (this is used for new and current users)
//**************************************************************************************************--->
	
<cfcase value=7>
	<cfinclude template="../../admin/adminInterface/userDetail.cfm">  
</cfcase>
				
<!--- //************************************************************************************************
		New Role
//**************************************************************************************************--->
				
<cfcase value=8>
	<cfinclude template="../../admin/adminInterface/newRole.cfm">
</cfcase>
				
<!--- //************************************************************************************************
		Confirm Password
//**************************************************************************************************--->
				
<cfcase value=9>
	<cfinclude template="../../admin/adminInterface/confirmPassword.cfm">  
</cfcase>
		 
<!--- //************************************************************************************************
		Login history
//**************************************************************************************************--->
				
<cfcase value=10>
	
	<cfif application.kendoCommercial>
		<!---//***********************************************************************************************
						kendo grid 
		//************************************************************************************************--->
		<cfinclude template="../grids/kendo/userHistory.cfm">

	<cfelse><!---<cfif application.kendoCommercial>--->
		<!---//***********************************************************************************************
						jsGrid 
		//************************************************************************************************--->
		<cfinclude template="../grids/jsGrid/userHistory.cfm">

	</cfif><!---<cfif application.kendoCommercial>--->
		  
</cfcase>
			
<!--- //************************************************************************************************
		User Profile for new users that were invited
//**************************************************************************************************--->
	
<cfcase value=11>
	<cfinclude template="../../admin/adminInterface/invitedUsers.cfm"> 		  
</cfcase>
			  
<!--- //************************************************************************************************
		Add Category 
//**************************************************************************************************--->
	
<cfcase value=12>
	<cfinclude template="../../admin/adminInterface/addCategory.cfm">			
</cfcase>

<!--- //************************************************************************************************
		Enclosure image tiny mce editor
//**************************************************************************************************--->
				
<cfcase value=13>
	<cfinclude template="../../admin/adminInterface/enclosureImageEditor.cfm">			
</cfcase>
		  
<!--- //************************************************************************************************
		Video Upload
//**************************************************************************************************--->
		  
<cfcase value=14>
	<cfinclude template="../../admin/adminInterface/uppyVideoUpload.cfm">
</cfcase>
			
<!--- //************************************************************************************************
		LD JSON
//**************************************************************************************************--->
				
<cfcase value=15>
	<cfinclude template="../../admin/adminInterface/ldJson.cfm">			
</cfcase>
				
<!--- //************************************************************************************************
		Video WebVtt File tiny mce editor
//**************************************************************************************************--->
				
<cfcase value=16>
	<cfinclude template="../../admin/adminInterface/webVttEditor.cfm">	
</cfcase>
				
<!--- //************************************************************************************************
		Video WebVTT file uploader
//**************************************************************************************************--->
				
<cfcase value=17>
	<cfinclude template="../../admin/adminInterface/webVttFileUploader.cfm">			
</cfcase>
			
<!--- //************************************************************************************************
		Video Image Cover tiny mce editor
//**************************************************************************************************--->
				
<cfcase value=18>
	<cfinclude template="../../admin/adminInterface/videoImageEditor.cfm">	
</cfcase>
	
<!--- //************************************************************************************************
		Maps
//**************************************************************************************************--->
				
<cfcase value=19>
	<cfinclude template="../../admin/adminInterface/azureMap.cfm">
	<!--- Azure Maps replaced Bing Maps in June of 2025
	<cfinclude template="../../admin/adminInterface/bingMap.cfm">
	--->	
</cfcase>
		
<!--- //************************************************************************************************
		Map Routing
//**************************************************************************************************--->
		
<cfcase value=20>
	<cfinclude template="../../admin/adminInterface/azureMapRoute.cfm">
	<!--- Azure Maps replaced Bing Maps in June of 2025
	<cfinclude template="../../admin/adminInterface/bingMapRoute.cfm">
	--->
</cfcase>
		
<!--- //************************************************************************************************
		Map Cursor Image Uploader 
//**************************************************************************************************--->
		
<cfcase value=21>
	<cfinclude template="../../admin/adminInterface/mapCursorEditor.cfm"> 
</cfcase>
		
<!--- //************************************************************************************************
		Interface Displaying the Compressed JSON-LD String (for testing using external sites)
//**************************************************************************************************--->
		
<cfcase value=22>
	<cfinclude template="../../admin/adminInterface/jsonLdString.cfm">		
</cfcase>
		
<!--- //************************************************************************************************
		Post Alias 
//**************************************************************************************************--->
	
<cfcase value=23>
	<cfinclude template="../../admin/adminInterface/postAlias.cfm">		
</cfcase>
		  
<!---//*******************************************************************************************************************
				Create New Post
//********************************************************************************************************************--->
<cfcase value=24>
	<cfinclude template="../../admin/adminInterface/newPost.cfm">		  
</cfcase>
			  
<!---//*******************************************************************************************************************
				Categories Grid
//********************************************************************************************************************--->
			  
<cfcase value=25>
			  
	<cfif application.kendoCommercial>
		<!---//***********************************************************************************************
						kendo grid 
		//************************************************************************************************--->
		<cfinclude template="../grids/kendo/categories.cfm">

	<cfelse><!---<cfif application.kendoCommercial>--->
		<!---//***********************************************************************************************
						jsGrid 
		//************************************************************************************************--->
		<cfinclude template="../grids/jsGrid/categories.cfm">

	</cfif><!---<cfif application.kendoCommercial>--->
		
</cfcase>
			
<!---//*******************************************************************************************************************
				Subscriber Grid
//********************************************************************************************************************--->
<cfcase value=26>
			  
	<cfif application.kendoCommercial>
		<!---//***********************************************************************************************
						kendo grid 
		//************************************************************************************************--->
		<cfinclude template="../grids/kendo/subscribers.cfm">

	<cfelse><!---<cfif application.kendoCommercial>--->
		<!---//***********************************************************************************************
						jsGrid 
		//************************************************************************************************--->
		<cfinclude template="../grids/jsGrid/subscribers.cfm">

	</cfif><!---<cfif application.kendoCommercial>--->
		
</cfcase>
			
<!--- //************************************************************************************************
		Add Subscriber 
//**************************************************************************************************--->
	
<cfcase value=27>
	<cfinclude template="../../admin/adminInterface/addSubscriber.cfm">				
</cfcase>
		  
<!---//*******************************************************************************************************************
				User Grid
//********************************************************************************************************************--->
		  
<cfcase value=28>
			  
	<cfif application.kendoCommercial>
		<!---//***********************************************************************************************
						kendo grid 
		//************************************************************************************************--->
		<cfinclude template="../grids/kendo/users.cfm">

	<cfelse><!---<cfif application.kendoCommercial>--->
		<!---//***********************************************************************************************
						jsGrid 
		//************************************************************************************************--->
		<cfinclude template="../grids/jsGrid/users.cfm">

	</cfif><!---<cfif application.kendoCommercial>--->
		
</cfcase>
	
<!---//*******************************************************************************************************************
				Themes Grid
//********************************************************************************************************************--->
			
<cfcase value=29>
	
	<!--- The themes grid is used for multiple purposes differentiated by the themeType --->
	<cfset themeGridType = "themeProperty">
			  
	<cfif application.kendoCommercial>
		<!---//***********************************************************************************************
						kendo grid 
		//************************************************************************************************--->
		<cfinclude template="../grids/kendo/themes.cfm">

	<cfelse><!---<cfif application.kendoCommercial>--->
		<!---//***********************************************************************************************
						jsGrid 
		//************************************************************************************************--->
		<cfinclude template="../grids/jsGrid/themes.cfm">

	</cfif><!---<cfif application.kendoCommercial>--->
		
</cfcase>
			
<!--- //************************************************************************************************
		Theme Settings
//**************************************************************************************************--->
	
<cfcase value=30>
	<cfinclude template="../../admin/adminInterface/themeSettings.cfm">				
</cfcase>
				
<!--- //************************************************************************************************
		Font Uploader
//**************************************************************************************************--->
			
<cfcase value=31>
	<cfinclude template="../../admin/adminInterface/fontUploader.cfm">	
</cfcase>
	
<!--- //************************************************************************************************
		Font Items
//**************************************************************************************************--->
		

<cfcase value=32>
	<cfinclude template="../../admin/adminInterface/fontUploadDetail.cfm">
</cfcase>
		
<!--- //************************************************************************************************
		Fonts Grid
//**************************************************************************************************--->
		
<cfcase value=33>
		
	<cfif application.kendoCommercial>
		<!---//***********************************************************************************************
						kendo grid Comments
		//************************************************************************************************--->
		<cfinclude template="../grids/kendo/fonts.cfm">

	<cfelse><!---<cfif application.kendoCommercial>--->
		<!---//***********************************************************************************************
						jsGrid Comments
		//************************************************************************************************--->
		<cfinclude template="../grids/jsGrid/fonts.cfm">

	</cfif><!---<cfif application.kendoCommercial>--->
		
</cfcase>
			
<!--- //************************************************************************************************
		Font Details (note: use https://google-webfonts-helper.herokuapp.com/fonts/oswald?subsets=latin to download new fonts)
//**************************************************************************************************--->
		
<cfcase value=34>
	<cfinclude template="../../admin/adminInterface/fontDetail.cfm">	
</cfcase>
		
<!--- //************************************************************************************************
		Generic tiny mce image editor used for themes and settings. This is used to upload all of the theme related images.
//**************************************************************************************************--->
				
<cfcase value=35>
	<cfinclude template="../../admin/adminInterface/imageUploader.cfm">			
</cfcase>
		  
<!--- //************************************************************************************************
		FavIcon Uploader
//**************************************************************************************************--->
			
<cfcase value=36>
	<cfinclude template="../../admin/adminInterface/favIconUploader.cfm">	
</cfcase>
		
<!--- //************************************************************************************************
		New Theme
//**************************************************************************************************--->
			
<cfcase value=37>
	<cfinclude template="../../admin/adminInterface/newTheme.cfm">
</cfcase>
				
<!--- //************************************************************************************************
		Blog Options
//**************************************************************************************************--->
			
<cfcase value=38>
	<cfinclude template="../../admin/adminInterface/blogOptions.cfm">	   
</cfcase>
			  
<!--- //************************************************************************************************
		Blog Settings
//**************************************************************************************************--->
			
<cfcase value=39>
	<cfinclude template="../../admin/adminInterface/blogSettings.cfm">   
</cfcase>
			
<!--- //************************************************************************************************
		Blog Updates
//**************************************************************************************************--->
			
<cfcase value=40>
	<cfinclude template="../../admin/adminInterface/blogUpdate.cfm">  
</cfcase>
			  
<!--- //************************************************************************************************
		Blog CFC Import
//**************************************************************************************************--->
			
<!--- 41 Import and Export (2026-11-17, owner): backups and Galaxie Blog packages (BlogPackage.cfc). --->
<cfcase value=41>
	<cfinclude template="../../admin/adminInterface/importExport.cfm">
</cfcase>
<!--- 129 The older BlogCFC import (WDDX files), until the BlogCFC import is in the Import and Export window. --->
<cfcase value=129>
	<cfinclude template="../../admin/adminInterface/blogCfcImport.cfm">
</cfcase>
			  
<!--- //************************************************************************************************
		Post Header
//**************************************************************************************************--->
			
<cfcase value=42>
	<cfinclude template="../../admin/adminInterface/postHeader.cfm">  
</cfcase>
		  
<!---//*************************************************************************************************
				Sort Order Date
//**************************************************************************************************--->
		  
<cfcase value=43>
	<cfinclude template="../../admin/adminInterface/blogSortDate.cfm"> 	
</cfcase>
		  
<!---//*************************************************************************************************
				Set Post Theme
//**************************************************************************************************--->
		  
<cfcase value=44>
	<cfinclude template="../../admin/adminInterface/postTheme.cfm"> 	
</cfcase>
		
<!---//*************************************************************************************************
				Custom Window
//**************************************************************************************************--->
		  
<cfcase value=45>
	<cfinclude template="../../admin/adminInterface/customWindow.cfm"> 
</cfcase>
	
<!--- //************************************************************************************************
		Post CSS
//**************************************************************************************************--->

			
<cfcase value=46>
	<cfinclude template="../../admin/adminInterface/postCss.cfm"> 
</cfcase>
		  
<!--- //************************************************************************************************
		Post JavaScript
//**************************************************************************************************--->
			
<cfcase value=47>
	<cfinclude template="../../admin/adminInterface/postJavaScript.cfm"> 
</cfcase>
		  
<cfcase value="48">
		  
		<cfif application.kendoCommercial>
		<!---//*****************************************************************************************
						jsGrid visitor log
		//******************************************************************************************--->
		<cfinclude template="../grids/kendo/visitorLog.cfm">

	<cfelse><!---<cfif application.kendoCommercial>--->
		<!---//*****************************************************************************************
						jsGrid visitor log
		//******************************************************************************************--->
		<cfinclude template="../grids/jsGrid/visitorLog.cfm">

	</cfif><!---<cfif application.kendoCommercial>--->  
		  
</cfcase>
			
<!--- //************************************************************************************************
		Add Tag 
//**************************************************************************************************--->
	
<cfcase value=49>
	<cfinclude template="../../admin/adminInterface/addTag.cfm"> 		
</cfcase>
		
<!---//*******************************************************************************************************************
				Tags Grid
//********************************************************************************************************************--->
			  
<cfcase value=50>
			  
	<cfif application.kendoCommercial>
		<!---//***********************************************************************************************
						kendo grid 
		//************************************************************************************************--->
		<cfinclude template="../grids/kendo/tags.cfm">

	<cfelse><!---<cfif application.kendoCommercial>--->
		<!---//***********************************************************************************************
						jsGrid 
		//************************************************************************************************--->
		<cfinclude template="../grids/jsGrid/tags.cfm">

	</cfif><!---<cfif application.kendoCommercial>--->
		
</cfcase>
			
<!--- //************************************************************************************************
		Carousel Items
//**************************************************************************************************--->
			
<cfcase value=51>
	<cfinclude template="../../admin/adminInterface/carouselItems.cfm"> 		
</cfcase>
			
<!--- //************************************************************************************************
		Code Mirror
//**************************************************************************************************--->
	
<cfcase value=52>
	<cfinclude template="../../admin/adminInterface/codeMirrorTemplateEditor.cfm"> 
</cfcase>
		
<!--- //************************************************************************************************
		Content Template Editor
//**************************************************************************************************--->
				
<cfcase value=53>
	<cfinclude template="../../admin/adminInterface/contentTemplateEditor.cfm"> 			
</cfcase>
		  
<!---//*******************************************************************************************************************
				Content Themes Grid
//********************************************************************************************************************--->
			
<cfcase value=54>
	
	<!--- The themes grid is used for multiple purposes differentiated by the themeType --->
	<cfset themeGridType = "contentTemplate">
			  
	<cfif application.kendoCommercial>
		<!---//***********************************************************************************************
						kendo grid 
		//************************************************************************************************--->
		<cfinclude template="../grids/kendo/themes.cfm">

	<cfelse><!---<cfif application.kendoCommercial>--->
		<!---//***********************************************************************************************
						jsGrid 
		//************************************************************************************************--->
		<cfinclude template="../grids/jsGrid/themes.cfm">

	</cfif><!---<cfif application.kendoCommercial>--->
		
</cfcase>
			
<!---//*******************************************************************************************************************
				Content Templates
//********************************************************************************************************************--->
			
<cfcase value=55>
	<!--- Instantiate the sting utility object.. We are using this to remove empty strings from the code preview windows. --->
	<cfobject component="#application.stringUtilsComponentPath#" name="StringUtilsObj">
	<!--- Not used yet --->
			
</cfcase>
	
<!--- //************************************************************************************************
		Content Template Editor
//**************************************************************************************************--->
				
<cfcase value=56>
	<cfinclude template="../../admin/adminInterface/postUrlRedirect.cfm"> 			
</cfcase>
	
<!---//*******************************************************************************************************************
				Page Grid
//********************************************************************************************************************--->
<cfcase value=57>
	<!--- Blog Posts / Pages / Page Collections switcher (contentGridSwitcher.cfm). --->
	<cfset currentGridWindowId = 57><cfinclude template="contentGridSwitcher.cfm">
	
	<cfif application.kendoCommercial>
		<!---//***********************************************************************************************
						kendo grid 
		//************************************************************************************************--->
		<cfinclude template="../grids/kendo/pages.cfm">

	<cfelse><!---<cfif application.kendoCommercial>--->
		<!---//***********************************************************************************************
						jsGrid 
		//************************************************************************************************--->
		<cfinclude template="../grids/jsGrid/pages.cfm">

	</cfif><!---<cfif application.kendoCommercial>--->
</cfcase>
			
<!---//*******************************************************************************************************************
				Admin Grid
//********************************************************************************************************************--->
<cfcase value=58>
	
	<cfif application.kendoCommercial>
		<!---//***********************************************************************************************
						kendo grid 
		//************************************************************************************************--->
		<cfinclude template="../grids/kendo/adminLog.cfm">

	<cfelse><!---<cfif application.kendoCommercial>--->
		<!---//***********************************************************************************************
						jsGrid 
		//************************************************************************************************--->
		<cfinclude template="../grids/jsGrid/adminLog.cfm">

	</cfif><!---<cfif application.kendoCommercial>--->
</cfcase>
			
<!---//*******************************************************************************************************************
				Error Grid
//********************************************************************************************************************--->
<cfcase value=59>
	<!--- Opening the Error Log: the errors so far are no longer new for the admin home's Up next row (5.0). --->
	<cfscript>
		try {
			application.blog.getAdminHome().markErrorsSeen();
		} catch (any cfcatch) {
		}
	</cfscript>
	
	<cfif application.kendoCommercial>
		<!---//***********************************************************************************************
						kendo grid 
		//************************************************************************************************--->
		<cfinclude template="../grids/kendo/errorLog.cfm">

	<cfelse><!---<cfif application.kendoCommercial>--->
		<!---//***********************************************************************************************
						jsGrid 
		//************************************************************************************************--->
		<cfinclude template="../grids/jsGrid/errorLog.cfm">

	</cfif><!---<cfif application.kendoCommercial>--->
</cfcase>
			
<!--- //************************************************************************************************
		Error Details 
//**************************************************************************************************--->
		
<cfcase value=60>
	<cfinclude template="../../admin/adminInterface/errorDetail.cfm">	
</cfcase>
	
<!--- //************************************************************************************************
		Search Query Grid 
//**************************************************************************************************--->
		
<cfcase value=61>
	<cfif application.kendoCommercial>
		<!---//*****************************************************************************************
						Kendo Grid
		//******************************************************************************************--->
		<cfinclude template="../grids/kendo/searchQuery.cfm">

	<cfelse><!---<cfif application.kendoCommercial>--->
		<!---//*****************************************************************************************
						jSGrid
		//******************************************************************************************--->
		<cfinclude template="../grids/jsGrid/searchQuery.cfm">

	</cfif><!---<cfif application.kendoCommercial>--->
</cfcase>

<!--- //************************************************************************************************
		Reaction Log Grid
//**************************************************************************************************--->

<cfcase value=62>
	<cfif application.kendoCommercial>
		<!---//*****************************************************************************************
						Kendo Grid
		//******************************************************************************************--->
		<cfinclude template="../grids/kendo/rating.cfm">

	<cfelse><!---<cfif application.kendoCommercial>--->
		<!---//*****************************************************************************************
						jSGrid
		//******************************************************************************************--->
		<cfinclude template="../grids/jsGrid/rating.cfm">

	</cfif><!---<cfif application.kendoCommercial>--->
</cfcase>
	
<!--- //************************************************************************************************
		Anonymous User Detail
//**************************************************************************************************--->
	
<cfcase value=63>
	<cfinclude template="../../admin/adminInterface/anonymousUserDetail.cfm">	
</cfcase>
	
<cfcase value="64">
		  
	<cfif application.kendoCommercial>
		<!---//*****************************************************************************************
						jsGrid visitor log
		//******************************************************************************************--->
		<cfinclude template="../grids/kendo/userVisits.cfm">

	<cfelse><!---<cfif application.kendoCommercial>--->
		<!---//*****************************************************************************************
						jsGrid visitor log
		//******************************************************************************************--->
		<cfinclude template="../grids/jsGrid/userVisits.cfm">

	</cfif><!---<cfif application.kendoCommercial>--->  
		  
</cfcase>
			
<cfcase value="65">
		  
	<cfif application.kendoCommercial>
		<!---//*****************************************************************************************
						Kendo Grid
		//******************************************************************************************--->
		<cfinclude template="../grids/kendo/rating.cfm">

	<cfelse><!---<cfif application.kendoCommercial>--->
		<!---//*****************************************************************************************
						jSGrid
		//******************************************************************************************--->
		<cfinclude template="../grids/jsGrid/rating.cfm">

	</cfif><!---<cfif application.kendoCommercial>--->

</cfcase>

<!--- //************************************************************************************************
		Ban Visitors (by IP address or HTTP User-Agent, via a Kendo MultiSelect)
//**************************************************************************************************--->

<cfcase value="66">
	<cfinclude template="../../admin/adminInterface/banVisitors.cfm">
</cfcase>

<!--- //************************************************************************************************
		Banned Users grid (read only) - shows anonymous visitors whose IP or User-Agent is currently banned
//**************************************************************************************************--->

<cfcase value="67">

	<cfif application.kendoCommercial>
		<!---//*****************************************************************************************
						Kendo Grid
		//******************************************************************************************--->
		<cfinclude template="../grids/kendo/bannedUsers.cfm">

	<cfelse><!---<cfif application.kendoCommercial>--->
		<!---//*****************************************************************************************
						jsGrid
		//******************************************************************************************--->
		<cfinclude template="../grids/jsGrid/bannedUsers.cfm">

	</cfif><!---<cfif application.kendoCommercial>--->

</cfcase>

<!--- //************************************************************************************************
		Schedule Release (the post editor's Schedule Release button)
//**************************************************************************************************--->

<cfcase value="69">
	<cfinclude template="../../admin/adminInterface/scheduleRelease.cfm">
</cfcase>

<cfcase value="68">
	<!--- Blog Posts / Pages / Page Collections switcher (contentGridSwitcher.cfm). --->
	<cfset currentGridWindowId = 68><cfinclude template="contentGridSwitcher.cfm">

	<cfif application.kendoCommercial>
		<!---//***********************************************************************************************
						kendo grid
		//************************************************************************************************--->
		<cfinclude template="../grids/kendo/pageCollections.cfm">

	<cfelse><!---<cfif application.kendoCommercial>--->
		<!---//***********************************************************************************************
						jsGrid
		//************************************************************************************************--->
		<cfinclude template="../grids/jsGrid/pageCollections.cfm">

	</cfif><!---<cfif application.kendoCommercial>--->

</cfcase>

<cfcase value="70">
	<cfinclude template="../../admin/adminInterface/configureHomepage.cfm">
</cfcase>

<cfcase value="71">
	<cfinclude template="../../admin/adminInterface/addPagesToCollection.cfm">
</cfcase>

<cfcase value="72">
	<cfinclude template="../../admin/adminInterface/pageCollectionDetail.cfm">
</cfcase>

<cfcase value="73">
	<cfinclude template="../../admin/adminInterface/heroImagePool.cfm">
</cfcase>

<!--- //************************************************************************************************
		Standalone Uppy cropping uploader - bridges TinyMCE's native "Insert/Edit Image" dialog (Upload tab) to
		the Uppy Dashboard for a Post/Page enclosure. See includes/templates/js/tinyMce.cfm's OpenWindow listener.
		2026-09-26: renumbered 68/69/70 -> 74/75/76 after discovering those numbers were already in use by
		Page Collections (scheduleRelease/pageCollections grid/configureHomepage) - a same-day file sync from D:
		master (which never had the Page Collections cases) had overwritten them. Restored above from git history
		(CF2025 dev's own local repo) - see galaxie-blog-environment-gotchas memory for why D: master and CF2025
		dev are NOT simply "one is newer than the other" for every file.
//**************************************************************************************************--->

<cfcase value=74>
	<cfinclude template="../../admin/adminInterface/enclosureUppyUploadWindow.cfm">
</cfcase>

<!--- //************************************************************************************************
		Standalone Uppy cropping uploader - same bridge as 74, for a Post/Page video cover image.
//**************************************************************************************************--->

<cfcase value=75>
	<cfinclude template="../../admin/adminInterface/videoCoverUppyUploadWindow.cfm">
</cfcase>

<!--- //************************************************************************************************
		Standalone Uppy cropping uploader - same bridge as 74, for imageUploader.cfm's generic theme/profile
		image screens.
//**************************************************************************************************--->

<cfcase value=76>
	<cfinclude template="../../admin/adminInterface/imageUploadUppyUploadWindow.cfm">
</cfcase>

<!--- //************************************************************************************************
		Insert/Edit Gradient - Grapick + Pickr popup, for either a Page Collection's hero
		(URL.entityType eq 'pageCollection') or a TinyMCE Insert > Gradient body-content insert.
//**************************************************************************************************--->

<cfcase value=77>
	<cfinclude template="../../admin/adminInterface/gradientEditor.cfm">
</cfcase>

<!--- //************************************************************************************************
		Paste Custom Gradient - plain textarea popup for pasting a raw CSS gradient() string from an
		external tool, opened from within window 77 (see gradientEditor.cfm's Paste Custom Gradient button).
//**************************************************************************************************--->

<cfcase value=78>
	<cfinclude template="../../admin/adminInterface/gradientPasteEditor.cfm">
</cfcase>

<!--- //************************************************************************************************
		Choose Animation - animation effect picker popup (currently Vanta.js), for a Post's per-post hero
		override (URL.entityType eq 'post') or the site-wide default (URL.entityType eq 'blogOption', from
		Blog Options' "Configure Animation Defaults" button). 2026-10-03: renamed from vantaEditor.cfm
		while still dev-only/unmigrated.
//**************************************************************************************************--->

<cfcase value=79>
	<cfinclude template="../../admin/adminInterface/heroAnimationEditor.cfm">
</cfcase>

<!--- //************************************************************************************************
		Hero Cover Image editor - static uploaded photo for a post whose hero is Gradient/the animation/the
		generated fallback art, used on cards/listings and for social-media share images. URL.optArgs is
		the postId. See heroCoverImageEditor.cfm.
//**************************************************************************************************--->

<cfcase value=80>
	<cfinclude template="../../admin/adminInterface/heroCoverImageEditor.cfm">
</cfcase>

<!--- //************************************************************************************************
		Same Uppy cropping bridge as 74/75/76, for the Hero Cover Image editor above.
//**************************************************************************************************--->

<cfcase value=81>
	<cfinclude template="../../admin/adminInterface/heroCoverImageUppyUploadWindow.cfm">
</cfcase>

<!--- //************************************************************************************************
		Configure Menu (2026-10-10, 4.8) - the owner's own Menu links and the names of the collections menu and the
		combined mobile menu. See admin/adminInterface/configureMenu.cfm.
//**************************************************************************************************--->

<cfcase value=82>
	<cfinclude template="../../admin/adminInterface/configureMenu.cfm">
</cfcase>

<!--- //************************************************************************************************
		Forms (2026-10-13): 83 the list of forms, 84 the form editor (optArgs = webFormId, 0 for a new form), 85 a form's
		submissions (optArgs = webFormId). See admin/adminInterface/webForms*.cfm and models/WebForms.cfc.
//**************************************************************************************************--->

<cfcase value=83>
	<cfinclude template="../../admin/adminInterface/webForms.cfm">
</cfcase>

<cfcase value=84>
	<cfinclude template="../../admin/adminInterface/webFormDetail.cfm">
</cfcase>

<cfcase value=85>
	<cfinclude template="../../admin/adminInterface/webFormSubmissions.cfm">
</cfcase>

<!--- Insert Form (2026-10-13): opened by the post editor's Insert Form button. See admin/adminInterface/insertWebForm.cfm. --->
<cfcase value=86>
	<cfinclude template="../../admin/adminInterface/insertWebForm.cfm">
</cfcase>

<!--- Bookings (2026-10-14): 87 the Bookings window (from the admin icon), 88 Locations, 89 the location editor (optArgs =
locationOptionId, 0 for a new one). See admin/adminInterface/bookings.cfm and models/Locations.cfc. --->
<cfcase value=87>
	<cfinclude template="../../admin/adminInterface/bookings.cfm">
</cfcase>
<cfcase value=88>
	<cfinclude template="../../admin/adminInterface/locations.cfm">
</cfcase>
<cfcase value=89>
	<cfinclude template="../../admin/adminInterface/locationDetail.cfm">
</cfcase>
<!--- Bookings (2026-10-14): 90 Booking types, 91 the booking type editor (optArgs = bookingTypeId, 0 for a new one), 92 Hours and
days off. See models/Bookings.cfc. --->
<cfcase value=90>
	<cfinclude template="../../admin/adminInterface/bookingTypes.cfm">
</cfcase>
<cfcase value=91>
	<cfinclude template="../../admin/adminInterface/bookingTypeDetail.cfm">
</cfcase>
<cfcase value=92>
	<cfinclude template="../../admin/adminInterface/bookingHours.cfm">
</cfcase>
<!--- Insert Booking (2026-10-14): opened by the post editor's Insert Booking button. See admin/adminInterface/insertBooking.cfm. --->
<cfcase value=93>
	<cfinclude template="../../admin/adminInterface/insertBooking.cfm">
</cfcase>
<!--- Bookings (2026-10-14): 94 the bookings list (optArgs = upcoming, past or all), 95 one booking (optArgs = bookingId). --->
<cfcase value=94>
	<!--- Opening the bookings: the new and changed ones so far are no longer new for the admin home's Up next row (5.0). --->
	<cfscript>
		try {
			application.blog.getAdminHome().markBookingsSeen();
		} catch (any cfcatch) {
		}
	</cfscript>
	<cfinclude template="../../admin/adminInterface/bookingsList.cfm">
</cfcase>
<cfcase value=95>
	<cfinclude template="../../admin/adminInterface/bookingDetail.cfm">
</cfcase>
<!--- Bookings (2026-10-15): 96 the bookings calendar. --->
<cfcase value=96>
	<cfscript>
		try {
			application.blog.getAdminHome().markBookingsSeen();
		} catch (any cfcatch) {
		}
	</cfscript>
	<cfinclude template="../../admin/adminInterface/bookingsCalendar.cfm">
</cfcase>
<!--- Member accounts (2026-10-15): 97 the members list. --->
<cfcase value=97>
	<cfinclude template="../../admin/adminInterface/members.cfm">
</cfcase>
<!--- 98 one member. --->
<cfcase value=98>
	<cfinclude template="../../admin/adminInterface/memberDetail.cfm">
</cfcase>
<!--- Events (2026-10-15): 99 the event on a post. --->
<cfcase value=99>
	<cfinclude template="../../admin/adminInterface/eventDetail.cfm">
</cfcase>
<!--- 100 an event's sign-ups (RSVPs). --->
<cfcase value=100>
	<cfinclude template="../../admin/adminInterface/eventRsvps.cfm">
</cfcase>
<!--- 101 every event (the Events icon). --->
<cfcase value=101>
	<cfinclude template="../../admin/adminInterface/events.cfm">
</cfcase>

<!--- 102 is retired (2026-10-17): it was the People window, replaced by Members (97). Don't reuse the number. --->

<!--- 103 a person's profile on the site, from Members or an event's Add a person. --->
<cfcase value=103>
	<cfinclude template="../../admin/adminInterface/personDetail.cfm">
</cfcase>

<!--- 104 a booking page: what it offers (2026-10-17). --->
<cfcase value=104>
	<cfinclude template="../../admin/adminInterface/bookingPageDetail.cfm">
</cfcase>

<!--- 105 member sign-ins (2026-10-17): every time a member signed in, like the admin log. optArgs = MemberId, or 0 for everyone. --->
<cfcase value=105>
	<cfinclude template="../../admin/adminInterface/memberSignIns.cfm">
</cfcase>

<!--- Scenes (2026-10-19, Galaxie 5): 106 every scene, 107 the Scene editor (optArgs = SceneId, 0 for a new scene). See
admin/adminInterface/scenes.cfm, sceneDetail.cfm and models/Scenes.cfc. --->
<cfcase value=106>
	<cfinclude template="../../admin/adminInterface/scenes.cfm">
</cfcase>
<cfcase value=107>
	<cfinclude template="../../admin/adminInterface/sceneDetail.cfm">
</cfcase>
<!--- 108 a post's scene, from the Scene button in the post editor (optArgs = PostId). See admin/adminInterface/postScene.cfm. --->
<cfcase value=108>
	<cfinclude template="../../admin/adminInterface/postScene.cfm">
</cfcase>
<!--- 109 a post's hero text, from the Hero text button in the post editor (optArgs = PostId). See admin/adminInterface/postHeroText.cfm. --->
<cfcase value=109>
	<cfinclude template="../../admin/adminInterface/postHeroText.cfm">
</cfcase>
<!--- The shop (2026-10-21): 111 Products and the shop's settings, 112 a product (optArgs = ProductId, 0 for a new one), 113 Orders
(optArgs = paid, toShip or all), 114 an order (optArgs = ShopOrderId). See models/Shop.cfc. --->
<cfcase value=111>
	<cfinclude template="../../admin/adminInterface/products.cfm">
</cfcase>
<cfcase value=112>
	<cfinclude template="../../admin/adminInterface/productDetail.cfm">
</cfcase>
<cfcase value=113>
	<cfinclude template="../../admin/adminInterface/shopOrders.cfm">
</cfcase>
<cfcase value=114>
	<cfinclude template="../../admin/adminInterface/shopOrderDetail.cfm">
</cfcase>
<!--- 115 Insert Product, from the post editor's Insert Product button. See admin/adminInterface/insertProduct.cfm. --->
<cfcase value=115>
	<cfinclude template="../../admin/adminInterface/insertProduct.cfm">
</cfcase>
<!--- 116 a shop page: what it offers (optArgs = PostId). See admin/adminInterface/shopPageDetail.cfm. --->
<cfcase value=116>
	<cfinclude template="../../admin/adminInterface/shopPageDetail.cfm">
</cfcase>
<!--- 117 Traffic Sources (2026-10-25, owner): the sites people came from, from the visitor log. optArgs is the days (7, 30, 90 or 0
for everything in the log). A site opens the Visitor Log (48) with its visits. --->
<cfcase value=117>
	<cfif application.kendoCommercial>
		<cfinclude template="../grids/kendo/trafficSources.cfm">
	<cfelse>
		<cfinclude template="../grids/jsGrid/trafficSources.cfm">
	</cfif>
</cfcase>
<!--- 138 Statistics (2026-12-17, owner): charts of the visitor log's daily summary and engagement, with a period and zoom. Kendo's
charts with Kendo UI Professional, Chart.js otherwise. optArgs is the days to open with (7, 30, 90 or 365; 30 when empty). --->
<cfcase value=138>
	<cfinclude template="../../admin/adminInterface/statistics.cfm">
</cfcase>
<!--- 150 Visitor paths (2026-12-20, owner): one visitor's visits, or everyone's on an IP address, as sessions. optArgs is the visitor's
AnonymousUserId (empty: search by IP). Only while Visitor paths are on (Blog Options). See models/services/VisitorPaths.cfc. --->
<cfcase value=150>
	<cfinclude template="../../admin/adminInterface/visitorPaths.cfm">
</cfcase>
<!--- 119 Moving hero wizard (11-04, owner): the post's moving hero, one step at a time. optArgs is the postId. Opened from the Hero
window (enclosureImageEditor.cfm galaxieOpenMovingHero). --->
<cfcase value=119>
	<cfinclude template="../../admin/adminInterface/movingHeroWizard.cfm">
</cfcase>
<!--- 170 Journey (2026-12-25, owner): a road trip that plays in a post's hero, with its stops, pictures and options. optArgs is the
postId. Opened from the Hero window's toolbar. See models/services/Journeys.cfc. --->
<cfcase value=170>
	<cfinclude template="../../admin/adminInterface/journeyEditor.cfm">
</cfcase>
<!--- 131 Deleted posts and pages (11-18, owner): deleted in the last 30 days, with Bring back. --->
<!--- 132 Member Groups (2026-11-19, owner, members-only step 3): the groups a post or page can be limited to, and who is in them. --->
<cfcase value=132>
	<cfinclude template="../../admin/adminInterface/memberGroups.cfm">
</cfcase>
<cfcase value=131>
	<cfinclude template="../../admin/adminInterface/deletedPosts.cfm">
</cfcase>
<!--- 137 Files (2026-12-16, owner): the file manager. Manage Files (EditFile); see models/services/FileManager.cfc for who may work in which folder. --->
<cfcase value=137>
	<cfinclude template="../../admin/adminInterface/fileManager.cfm">
</cfcase>
<!--- 160 Languages (5.35, multi-language step 4): the languages the blog offers its readers. Edit Server Settings; see models/Translations.cfc. --->
<cfcase value=160>
	<cfinclude template="../../admin/adminInterface/languages.cfm">
</cfcase>
<!--- 139 Documents (2026-12-17, owner): files for readers to download, in folders, and who can open each. Manage Documents; see models/services/Documents.cfc. --->
<cfcase value=139>
	<cfinclude template="../../admin/adminInterface/documents.cfm">
</cfcase>
<!--- 140 Insert Documents, from the post editor. See admin/adminInterface/insertDocuments.cfm. --->
<cfcase value=140>
	<cfinclude template="../../admin/adminInterface/insertDocuments.cfm">
</cfcase>
<!--- 141 Approve an update (2026-12-19, owner): the release updater on the server waits for Approve or Cancel here. Edit Server Settings,
and only when releaseUpdater=yes is in config/galaxie.ini.cfm. See models/services/ReleaseApproval.cfc. --->
<cfcase value=141>
	<cfinclude template="../../admin/adminInterface/releaseApproval.cfm">
</cfcase>
<!--- 151 Sites (2026-12-22, multi-site management step 5): every Galaxie site on one screen. Administrators; the window switches it on
(sitesPage in config/galaxie.ini.cfm). See models/services/SitesWatch.cfc. --->
<cfcase value=151>
	<cfinclude template="../../admin/adminInterface/sites.cfm">
</cfcase>
<!--- 134 Plugins (2026-11-23, public API design step 4): the plugins in the plugins folder, on and off. Administrators see it; only the
blog's owner and the roles with the Manage plugins capability turn them on and off (Plugins.cfc canManage). 135: a plugin's own settings page. --->
<cfcase value=134>
	<cfinclude template="../../admin/adminInterface/plugins.cfm">
</cfcase>
<cfcase value=135>
	<cfinclude template="../../admin/adminInterface/pluginSettings.cfm">
</cfcase>
<!--- 136 Roles (2026-12-10, owner): what each role may do, and roles of your own. Administrators only (above, and api/Roles.cfc). --->
<cfcase value=136>
	<cfinclude template="../../admin/adminInterface/roles.cfm">
</cfcase>
<!--- 133 Integrations (2026-11-22, owner: public API design step 2): outgoing webhooks. Administrators only (EditServerSetting). --->
<cfcase value=133>
	<cfinclude template="../../admin/adminInterface/integrations.cfm">
</cfcase>
<!--- 130 Revision history (11-18, owner): the copies kept each time a post or page was saved. optArgs = postId. --->
<cfcase value=130>
	<cfinclude template="../../admin/adminInterface/postRevisions.cfm">
</cfcase>
<!--- 127 Sign-in Options (11-13, owner): Windows sign-in, its directory, and which groups give which roles. Administrators only. --->
<cfcase value=127>
	<cfinclude template="../../admin/adminInterface/signInOptions.cfm">
</cfcase>
<!--- 126 Reply to a comment (11-07, owner): from the Comments grid's Reply button and the comment's detail window. optArgs = commentId. --->
<cfcase value=126>
	<cfinclude template="../../admin/adminInterface/commentReply.cfm">
</cfcase>
<!--- 125 Trusted Commenters (11-07, owner): members whose comments are approved straight away while they're signed in. --->
<cfcase value=125>
	<cfinclude template="../../admin/adminInterface/trustedCommenters.cfm">
</cfcase>
<!--- 124 Most read (11-07, owner): every post read this week, from the admin home's Most read card. --->
<cfcase value=124>
	<cfinclude template="../../admin/adminInterface/mostRead.cfm">
</cfcase>
<!--- 123 Forms wizard (11-07, owner): a form in three steps. otherArgs is a title typed in Insert Form's search, or nothing. --->
<cfcase value=123>
	<cfinclude template="../../admin/adminInterface/formWizard.cfm">
</cfcase>
<!--- 122 Insert Scene (11-07, owner): a scrolling scene at the top of the post or in its text. optArgs is the postId. --->
<cfcase value=122>
	<cfinclude template="../../admin/adminInterface/insertScene.cfm">
</cfcase>
<!--- 121 Scene wizard (11-06, owner): a scrolling scene in three steps. optArgs is 0, "new:{postId}" or "insert:{postId}". --->
<cfcase value=121>
	<cfinclude template="../../admin/adminInterface/sceneWizard.cfm">
</cfcase>
<!--- 120 Hero style (11-04, owner): a post's hero style cards, moved out of the Hero window. optArgs is the postId. --->
<cfcase value=120>
	<cfinclude template="../../admin/adminInterface/postHeroStyle.cfm">
</cfcase>

<!--- 128 Notification Log (2026-11-16, owner: useful when debugging): every notification sent in the last 90 days (NotificationLog.cfc). Read-only. --->
<cfcase value=128>
	<cfif application.kendoCommercial>
		<cfinclude template="../grids/kendo/notificationLog.cfm">
	<cfelse>
		<cfinclude template="../grids/jsGrid/notificationLog.cfm">
	</cfif>
</cfcase>
<!--- 118 Email Log (2026-10-31, owner): what the blog sent in the last 90 days (EmailLog.cfc). Read-only. --->
<cfcase value=118>
	<cfif application.kendoCommercial>
		<cfinclude template="../grids/kendo/emailLog.cfm">
	<cfelse>
		<cfinclude template="../grids/jsGrid/emailLog.cfm">
	</cfif>
</cfcase>
<!--- 110 Themes (5.0): pick the theme in use, customize a theme with a live preview, the site's pictures, content and custom code.
See admin/adminInterface/themeEditor.cfm. The old Themes grid (29) and settings (30) stay for the settings not moved yet. --->
<cfcase value=110>
	<cfinclude template="../../admin/adminInterface/themeEditor.cfm">
</cfcase>

</cfswitch>

</html>