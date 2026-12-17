<!---<cfdump var="#getTheme#">--->
<cfsilent><!--- Note: this page depends on the pageSettings.cfm template. And, this page is often used in a standalone environment to pass css vars to the tinymce editor. If the page is standalone, we need to include the pageSettings template, remove the style tags and set the page content as css. --->
<cfparam name="URL.standalone" default="" type="any">
<cfif isDefined("URL.standalone") and len(URL.standalone)>
	<cfscript>
		standAlone = true;
		pageTypeId = 1;
	</cfscript><!--- Blog --->
	<!--- Include the page functions in standalone mode --->
	<cfinclude template="../../includes/helpers/page.cfm">	
	<!--- Now include the pageSettings template that uses the functions in the page template --->
	<cfinclude template="pageSettings.cfm">	
<cfelse>
	<cfset standAlone = false>
</cfif>

<!--- Get the theme properties --->
<cfscript>
	theme = getTheme[1]["Theme"];
	selectedTheme = getTheme[1]["SelectedTheme"];
	// Get Kendo Theme color properties
	accentColor = application.blog.themes.getPrimaryColorsByTheme(kendoTheme:kendoTheme,setting:'accentColor');
	baseColor = application.blog.themes.getPrimaryColorsByTheme(kendoTheme:kendoTheme,setting:'baseColor');
	headerBgColor = application.blog.themes.getPrimaryColorsByTheme(kendoTheme:kendoTheme,setting:'headerBgColor');
	headerTextColor = application.blog.themes.getPrimaryColorsByTheme(kendoTheme:kendoTheme,setting:'headerTextColor');
	hoverBgColor = application.blog.themes.getPrimaryColorsByTheme(kendoTheme:kendoTheme,setting:'hoverBgColor');
	// This is the separater color on the standard breadcrumb
	hoverBorderColor = application.blog.themes.getPrimaryColorsByTheme(kendoTheme:kendoTheme,setting:'hoverBorderColor');
	textColor = application.blog.themes.getPrimaryColorsByTheme(kendoTheme:kendoTheme,setting:'textColor');
	selectedTextColor = application.blog.themes.getPrimaryColorsByTheme(kendoTheme:kendoTheme,setting:'selectedTextColor');
	contentBorderColor = application.blog.themes.getPrimaryColorsByTheme(kendoTheme:kendoTheme,setting:'contentBorderColor');
	contentBgColor = application.blog.themes.getPrimaryColorsByTheme(kendoTheme:kendoTheme,setting:'contentBgColor');
	alternateBgColor = application.blog.themes.getPrimaryColorsByTheme(kendoTheme:kendoTheme,setting:'alternateBgColor');
	errorColor = application.blog.themes.getPrimaryColorsByTheme(kendoTheme:kendoTheme,setting:'error');
	warningColor = application.blog.themes.getPrimaryColorsByTheme(kendoTheme:kendoTheme,setting:'warning');
	successColor = application.blog.themes.getPrimaryColorsByTheme(kendoTheme:kendoTheme,setting:'success');
	infoColor = application.blog.themes.getPrimaryColorsByTheme(kendoTheme:kendoTheme,setting:'info');
	// The accent color behind text in the selected text color (2026-12-06, owner): the date badge and the current breadcrumb item. Some
	// Kendo themes' accent (Orange: f35800) is too light for white text (Lighthouse: under 4.5:1), so this is the accent made darker, or
	// lighter for dark text, until the text can be read: 5:1, a margin over the 4.5:1 that Lighthouse asks for, which it measured as 4.42 on a page still
	// fading in. A theme whose accent already passes keeps its own color.
	galaxieLuminance = function(hex) {
		var c = 0; var i = 0; var parts = [];
		hex = reReplace(hex, "[^0-9A-Fa-f]", "", "all");
		if (len(hex) eq 3) { hex = left(hex, 1) & left(hex, 1) & mid(hex, 2, 1) & mid(hex, 2, 1) & right(hex, 1) & right(hex, 1); }
		if (len(hex) neq 6) { return -1; }
		for (i = 0; i lt 3; i++) {
			c = inputBaseN(mid(hex, i * 2 + 1, 2), 16) / 255;
			arrayAppend(parts, c lte 0.03928 ? c / 12.92 : ((c + 0.055) / 1.055) ^ 2.4);
		}
		return 0.2126 * parts[1] + 0.7152 * parts[2] + 0.0722 * parts[3];
	};
	galaxieReadableBackground = function(bgHex, textHex) {
		var textLum = galaxieLuminance(textHex);
		var bgLum = galaxieLuminance(bgHex);
		var rgb = [];
		var step = 0;
		var i = 0;
		var out = "";
		var darken = textLum gt bgLum;
		if (textLum lt 0 or bgLum lt 0) { return bgHex; }
		bgHex = reReplace(bgHex, "[^0-9A-Fa-f]", "", "all");
		for (i = 0; i lt 3; i++) { arrayAppend(rgb, inputBaseN(mid(bgHex, i * 2 + 1, 2), 16)); }
		for (step = 0; step lt 60; step++) {
			out = "";
			for (i = 1; i lte 3; i++) { out &= right("0" & formatBaseN(round(rgb[i]), 16), 2); }
			bgLum = galaxieLuminance(out);
			if ((max(textLum, bgLum) + 0.05) / (min(textLum, bgLum) + 0.05) gte 5) { return out; }
			for (i = 1; i lte 3; i++) { rgb[i] = darken ? rgb[i] * 0.96 : rgb[i] + (255 - rgb[i]) * 0.04; }
		}
		return out;
	};
	readableAccentColor = galaxieReadableBackground(accentColor, selectedTextColor);
	// Logic to determine what side the padding should occur when the alignBlogMenuWithBlogContent argument is true.
	// Don't set any padding unless the stretchHeaderAcrossPage is true. Otherwise the header will be scrunched up in the center of the page.
	if (stretchHeaderAcrossPage and alignBlogMenuWithBlogContent) {
		if (topMenuAlign eq 'left') {
			topWrapperCssString = "padding-left: var(--contentPaddingPixelWidth);";
		} else if (topMenuAlign eq 'right') {
			topWrapperCssString = "padding-right: var(--contentPaddingPixelWidth);";
		} else {
			topWrapperCssString = "margin: auto;";
		}
	} else {
		topWrapperCssString = "margin: auto;";
	}
	// Breadcrumb and stepper vars.
	customSeparater = "#application.baseUrl#/images/separator/cd-custom-separator.svg";
	customIcon = "#application.baseUrl#/images/icons/small/cd-custom-icons-01.svg";
	// The following sets the height of the triangles. The height includes additional padding and 15px is aproximately 45pixels in actual height.
	breadCrumbTrianagleHeight = "15px";
</cfscript>
</cfsilent>
	<!--- Minimized using https://minifycode.com/css-minifier/ --->
<cfif not standAlone>
	<style>
<cfelse>
	<cfcontent type="text/css" />
</cfif>
<!--- We don't want the background images to show up in the tinymce editor --->
	<cfif not standAlone>
		<!--- --- Global CSS vars and body. Create a content width global css var. We will change this with Javascript depending upon the screen resolution --- --->
		html {
			<!--- The scroll position needs to be adjusted due to the floating menu at the top of the page. When clicking on an anchor, without this, the content is behind the nav menu --->
		   	scroll-padding-top: 70px; 
		}
		
		<!--- The page had no margin because the jQuery Notify stylesheet (notify.css) that was loaded before version 4.66 had a global 'html, body { margin: 0; padding: 0 }' rule. That library was removed, so the margin is set here. Without this the browser adds an 8px margin and the background shows above and to the left of the page. --->
		html, body {
			margin: 0;
			padding: 0;
		}
		
		:root {
			-- contentWidth: <cfoutput><cfif session.isMobile>95<cfelse>#contentWidth#</cfif></cfoutput>%;
			-- contentPaddingPercent: <cfoutput>#round((contentWidth/2)/2)#</cfoutput>%;
			-- mainContainerWidth: <cfoutput>#mainContainerWidth#</cfoutput>%;
		}

		<cfif session.isMobile>/* This should work to apply a fixed background on iOs */
		body:before {
			content: "";
			display: block;
			position: fixed;
			left: 0;
			top: 0;
			width: 100%;
			height: 100%;
			z-index: -10;
			<cfif includeBackgroundImages>background-image: url(<cfoutput>#application.baseUrl##blogBackgroundImage#</cfoutput>);
			background-repeat: <cfoutput>#blogBackgroundImageRepeat#</cfoutput>;
			background-position: <cfoutput>#blogBackgroundImagePosition#</cfoutput>; /* Center the image */
			-webkit-background-size: cover;
			-moz-background-size: cover;
			-o-background-size: cover;
			background-size: cover;
			<cfelseif len(blogBackgroundColor)>background-color: <cfoutput>#blogBackgroundColor#</cfoutput>;</cfif>
		}
		
		html, body {
			font-family: <cfoutput>'#font#', #fontType#</cfoutput>;
			<!--- Set the global font size. Mobile should be two sizes smaller to maximize screen real estate. --->
			font-size: <cfoutput>#fontSizeMobile#</cfoutput>pt;
		}
			
		<cfelse>body {
			<cfif includeBackgroundImages>background-image: url(<cfoutput>#application.baseUrl##blogBackgroundImage#</cfoutput>);
			background-repeat: <cfoutput>#blogBackgroundImageRepeat#</cfoutput>;
			background-position: <cfoutput>#blogBackgroundImagePosition#</cfoutput>; /* Center the image */
			<cfif blogBackgroundImageRepeat eq "no-repeat">background-size: cover;</cfif>
			background-attachment: fixed;
			<cfelseif len(blogBackgroundColor)>background-color: <cfoutput>#blogBackgroundColor#</cfoutput>;</cfif>
			<!--- Opacity trick --->
			filter: alpha(Opacity=<cfoutput>#siteOpacity#</cfoutput>);
			opacity: <cfoutput>#siteOpacityCss#</cfoutput>;
			<!--- Set the global font properties. --->
			font-family: <cfoutput>'#font#', #fontType#</cfoutput>;
			font-size: <cfoutput>#fontSize#</cfoutput>pt;
		}</cfif><!---<cfif session.isMobile>--->

		<!--- The theme's fonts for scenes (2026-10-21, owner): a scene's large headings in the theme's Text font and its text in
		the Menu font, unless a section picks its own (assets/js/galaxieScene.js reads these). --->
		:root {
			<cfif len(trim(font))>--galaxieSceneHeadingFont: <cfoutput>'#font#'<cfif len(trim(fontType))>, #fontType#</cfif></cfoutput>;</cfif>
			<cfif len(trim(menuFont))>--galaxieSceneTextFont: <cfoutput>'#menuFont#'<cfif len(trim(menuFontType))>, #menuFontType#</cfif></cfoutput>;</cfif>
		}
				
	</cfif><!---<cfif not standAlone>--->
				
		<!--- Decrease the size of the h1 tag --->
		h1 {
			font-size: <cfif session.isMobile>14<cfelse>18</cfif>pt;
		}
			
		<!--- --- Header Styles --- --->
		<!--- Headers. The H1 header is already set for the blog title and set at 18pt --->
		h2 {
		  font-size: 1.2em;
		}
		h3 {
		  font-size: 1.1em;
		}
		
		<!--- --- Link Styles --- --->
		a {
		<cfif darkTheme>color: whitesmoke;
			text-decoration: underline;
			<cfelse>text-decoration: underline;</cfif>
		}
			
		<!--- States for the header menu --->
		ul.k-hover { 
		  background-color: transparent !important;
		  background-image: url('<cfoutput>#menuBackgroundImage#</cfoutput>');
		  border: 0;
		  border-right: none;
		} 

		ul.k-link { 
		  background-color: transparent !important;
		  background-image: url('<cfoutput>#menuBackgroundImage#</cfoutput>');
		  border: 0;
		} 
				
		<!--- --- Flex Classes --- --->
		.flexParent {
			display: flex;
			justify-content: center;
			align-items: stretch;
		}
				
		<!--- Force items to be 100% width, via flex-basis --->
		.flexParent > * {
		  flex: 1 100%;
		}

		.flexHeader { 
			order: 1;
		}
		
		.flexMainContent { 
			order: 2; 
		}
		
		.flexSidebar { 
			order: 3; 
		}
				
		.flexFooter { 
			order: 4; 
		}
				
		.flexItem {
  			flex: 0 0 auto; 
		}
		
		<!--- [1]: Make a flex container so all our items align as necessary [2]: Prevent items from wrapping [3]: Automatic overflow means a scroll bar won’t be present if it isn’t needed [4]: Make it smooth scrolling on iOS devices [5]: Hide the ugly scrollbars in Edge until the scrollable area is hovered [6]: Hide the scroll bar in WebKit browsers --->
		.flexScroll {
			display: flex; /* [1] */
			flex-wrap: nowrap; /* [1] */
			overflow-x: auto; /* [1] */
			-webkit-overflow-scrolling: touch; /* [4] */
			-ms-overflow-style: -ms-autohiding-scrollbar; /* [5] */ 
		}

		<!--- [6] --->
		.scroll::-webkit-scrollbar {
			display: none; 
		}
		
		<!--- Reset the z-index of the code-toolbar class as the code will float above the staticly positioned fixedNavBar at the top of the page --->
		div.code-toolbar {
			z-index:0 !important;
		}
		<!--- Code blocks name their language (2026-10-24, owner: readers should see PowerShell vs Bash without pointing at the block). Prism's
		toolbar (the language and Copy) floats over the code's first line, pale, and only on hover. It sits on its own line above the block
		instead, always showing, in the page's text color, so it never covers code and can be read. --->
		<!--- Prism adds the toolbar after the code; order puts it on top. --->
		div.code-toolbar {
			display: flex;
			flex-direction: column;
		}
		div.code-toolbar > .toolbar {
			order: -1;
			position: static;
			opacity: 1;
			text-align: right;
			margin-bottom: 4px;
		}
		div.code-toolbar > .toolbar > .toolbar-item > span,
		div.code-toolbar > .toolbar > .toolbar-item > button,
		div.code-toolbar > .toolbar > .toolbar-item > a {
			color: inherit;
			font-size: 13px;
			background: rgba(128, 128, 128, .15);
			box-shadow: none;
			padding: 2px 8px;
		}
				
		<!--- --- Header Classes --- --->
		#logo {
			border: 0;
			position: relative;
			padding-top: <cfoutput>#logoPaddingTop#</cfoutput>;
			padding-left: <cfoutput>#logoPaddingLeft#</cfoutput>;
			padding-right: <cfoutput>#logoPaddingRight#</cfoutput>;
			padding-bottom: <cfoutput>#logoPaddingBottom#</cfoutput>;
		}		
		
		<!--- Fixed navigation menu at the top of the page when the user scrolls down --->
		#fixedNavHeader {
			position: fixed;
			<!--- 2 on phones: above #mainBlog, which is 1 there (see #mainBlog). --->
			z-index: <cfif session.isMobile>2<cfelse>1</cfif>;
			visibility: hidden; /* This will be overridden and set to visible when the page fully loads */
			top: 0px;
			height: <cfif kendoTheme contains 'materialblack'><cfif session.isMobile>55<cfelse>65</cfif><cfelse><cfif session.isMobile>35<cfelse>45</cfif></cfif>px;
			width: var(--contentWidth);
			color: <cfoutput>#blogNameTextColor#</cfoutput>; /* text color */
			font-family: <cfoutput>'#menuFont#', #menuFontType#</cfoutput>;
			font-size: <cfif kendoTheme eq 'office365'><cfif session.isMobile>.75em<cfelse>1em</cfif><cfelse><cfif session.isMobile>.9em<cfelse>1em</cfif></cfif>;
		<cfif menuBackgroundImage neq "">
			background-color: transparent !important;
			background-image: url('<cfoutput>#menuBackgroundImage#</cfoutput>');/* Without this, there is a white ghosting around this div. */
			background-repeat: repeat-x;
		</cfif>
			<!--- Subtle drop shadow on the header banner that stretches across the page. --->
			box-shadow: 0 4px 8px 0 rgba(0, 0, 0, 0.2), 0 6px 20px 0 rgba(0, 0, 0, 0.19);
			<!--- Center it --->
			margin-left: auto;
			margin-right: auto;
		}
		
		<!--- Main wrapper within the header table. --->
		#topWrapper {
			<cfoutput>#topWrapperCssString#</cfoutput>
		}
		
		.headerBackground {
			background: url(<cfoutput>#headerBackgroundImage#</cfoutput>);
			background-repeat: repeat-x;
		}
				
		<!--- The headerContainer is a *child* flex container of the mainPanel below. This may be counter-intuitive, but the main content is stuffed into the blogContent and I want the header to play nicely and following along. This container will be resized if it does not match the parent mainPanel container using the setScreenProperties function at the top of the page. --->
		#headerContainer {
			width: 100%; 
			<!--- Note: if the headerBackgroundImage is not specified, we will not use a drop shadow here --->
			<cfif headerBackgroundImage neq ''>
			<!--- Subtle drop shadow on the header banner. --->
			box-shadow: 0 4px 8px 0 rgba(0, 0, 0, 0.2), 0 6px 20px 0 rgba(0, 0, 0, 0.19);
			</cfif>
		}

		#blogNameContainer {
			<!--- The blog title at the top of the page --->
			font-family: <cfoutput>'#blogNameFont#', #BlogNameFontType#</cfoutput>; 
			font-size: <cfoutput><cfif session.isMobile>#blogNameFontSizeMobile#<cfelse>#blogNameFontSize#</cfif></cfoutput>px; 
			<!--- The container may need to have some padding as the menu underneath it is not going to left align with the text since the menu is going to start prior to the first text item. --->
			padding-left: 13px; 
			text-shadow: 0px 4px 8px rgba(0, 0, 0, 0.19); /* The drop shadow should closely mimick the shadow on the main blog layer.*/
			color: <cfoutput>#blogNameTextColor#</cfoutput>; /* Plain white has too high of a contrast imo. */
			vertical-align: center;
		}

		<!--- Menu container. Controls the placement of the menu and creates a transparency so that the menu and menu background image is seen --->
		#topMenuContainer {
			visibility: none;
			position: relative; 
			left: 0px; 
		<cfif menuBackgroundImage neq "">
			background-color: transparent !important;
		</cfif>
			vertical-align: center;
		}

		<!--- Menu's --->
		#topMenu {	
			<!--- We need to hide the menu momentarilly on page load as the menu looks scrunched up initially. The menu will fade in as soon as the page loads. However, we also need to remove this when the page is in admin preview mode otherwise the menu will not appear in the preview. --->
			visibility: hidden;
		}
		
		#topMenuPreview {	
			visibility: visible;
		}
		
		<!--- No jumping while the page loads (phones, 2026-12-05). Until Kendo turns the list into a menu, show it as the one row it
		will be, with the drop-down lists hidden, instead of a tall plain list. And give the menu's icons their final width from the
		start: they grew when the icon font arrived, which pushed the last item (search) onto a second line after the member
		script had already checked that everything fits. --->
		ul.topMenu:not(.k-menu) {
			list-style: none;
			margin: 0;
			padding: 0;
			white-space: nowrap;
		}
		ul.topMenu:not(.k-menu) ul {
			display: none;
		}
		<!--- Floated, like Kendo's items: the cell around the menu grows to fit floats, so the row is its final height from the start. --->
		ul.topMenu:not(.k-menu) > li {
			float: left;
			padding: .5em .7em;
		}
		ul.topMenu .fa {
			display: inline-block;
			width: 1.25em;
			text-align: center;
		}
			
		<!--- Common properties for the both topMenu and topMenuPreview. --->
		#topMenu, #topMenuPreview {	
		<cfif menuBackgroundImage neq "">
			background-color: transparent !important;
			background-image: url('<cfoutput>#menuBackgroundImage#</cfoutput>');/* Without this, there is a white ghosting around this div. */
			background-repeat: repeat-x;
		</cfif>
			border: 0;
			color: <cfoutput>#blogNameTextColor#</cfoutput>; /* text color */
			font-family: <cfoutput>'#menuFont#', #menuFontType#</cfoutput>;
			font-size: <cfif kendoTheme eq 'office365'><cfif session.isMobile>.75em<cfelse>1em</cfif><cfelse><cfif session.isMobile>.9em<cfelse>1em</cfif></cfif>;
			<!--- Note: the top menu is handled differently depending upon the version of Kendo --->
			<cfif not application.kendoCommercial>top: 32px;</cfif>
			height: 20px;
			<!--- Note: an incorrect width setting will stretch the table container and skew the center allignment if not set properly. --->
		}
		
		<!--- Apply a little bit of padding to the bars icon --->
		.toggleSidebarPanelButton {
			padding-left: 7px;
		}
		
		.siteSearchButton {
			/* Set the site search icon to match the blog text color 
			color: <cfoutput>#blogNameTextColor#</cfoutput>; 
			*/
		}
			
		<cfif kendoTheme eq 'nova'>
		<!--- Override some of the Kendo buttons to improve the contrast of the text against certain button backgrounds. Added in V4 --->
		.k-button {
			color: #000!important;
		}
		</cfif>
		
		<!--- Remove the vertical border. The borders display a vertical line between the menu items and since we have custom images and colors on the banners, I want to remove these. --->
		.k-widget.k-menu-horizontal>.k-item {
		  border: 0;
		}
		
		<!--- Override the menu and remove some of the extra padding to make it fit the page (default padding is 0.5em 1em 0.4em). When there is not a selected theme, make this even smaller so the header does not wrap --->
		.k-menu .k-item>.k-link, .k-menu-scroll-wrapper .k-item>.k-link, .k-popups-wrapper .k-item>.k-link {
			display: block;
    		padding: <cfif !selectedTheme>0.3em .6em<cfelse>0.4em .7em</cfif> 0.4em;
		}
			
		<!--- Fixed nav menu. Note: the script at the tail end of the page will set this to visible after the page loads. --->
		#fixedNavMenu {
			<!--- Hide the menu on page load --->
			visibility: hidden;
			<cfif not stretchHeaderAcrossPage>
			<!--- Center it --->
			left: calc(-50vw + 50vw);
			right: calc(-50vw + 50vw);
			margin-left: auto;
			margin-right: auto;
			</cfif>
		}
		
	 <!--- When a theme is not selected, we must descrease the font size as the theme menu is displayed taking up more room on the page. The menu font size is smaller when using the Delicate Arch theme, otherwise, the menu will wrap as the content size is smaller than usual to show the background --->
	<cfif !selectedTheme and (theme eq 'Delicate Arch' or theme eq 'Joshua Tree')>
		.k-menu .k-menu-item {
        	font-size: 18px; /* Don't wrap the menu */
    	}
	</cfif>
				
	<cfif kendoTheme eq 'default' or kendoTheme eq 'highcontrast' or kendoTheme eq 'material' or kendoTheme eq 'silver'><!--- Both default and high contrast have the same header. Material needs to have a darker text when selecting a menu item--->
		<!--- fixedNavMenu states. --->
		#fixedNavMenu.k-menu .k-state-hover,
		#fixedNavMenu.k-menu .k-state-hover .k-link,
		#fixedNavMenu.k-menu .k-state-border-down
		 <!--- .k-menu .k-state-hover, (background and selected item when hovering) .k-menu .k-state-hover .k-link (background and selected item with a link when hovering) .k-menu .k-state-border-down, (backgound and selected item when scrolling down) --->
		{
			color: <cfoutput>#blogNameTextColor#</cfoutput>;
			font-family: <cfoutput>'#menuFont#', #menuFontType#</cfoutput>;
			background-image: url('<cfoutput>#menuBackgroundImage#</cfoutput>');
		}
		
		<!--- topMenu States (also for the preview). This allows the menu to become visible as well as placing the menu background image when the menu is first clicked. This must be applied to both the topMenu and topMenuPreview divs --->
		.topMenu.k-menu .k-state-hover,
		.topMenu.k-menu .k-state-hover .k-link,
		.topMenu.k-menu .k-state-border-down
		 <!--- .k-menu .k-state-hover, (background and selected item when hovering) .k-menu .k-state-hover .k-link (background and selected item with a link when hovering) .k-menu .k-state-border-down, (backgound and selected item when scrolling down) --->
		{
			color: <cfoutput>#blogNameTextColor#</cfoutput>;
			font-family: <cfoutput>'#menuFont#', #menuFontType#</cfoutput>;
			background-image: url('<cfoutput>#menuBackgroundImage#</cfoutput>');
		}
	</cfif><!---<cfif kendoTheme eq 'default' or kendoTheme eq 'highcontrast'>--->
		
	<cfif application.kendoCommercial>
		<!--- When using Kendo commercial, the link overrides the menu's text color --->
		<!--- #topMenu.k-menu .k-link { --->
		.topMenu.k-item.k-link.k-header {
			color: <cfoutput>#blogNameTextColor#</cfoutput>;
		}
		
		<!--- Also remove the vertical borders on the menu --->
		.topMenu.k-menu-horizontal .k-menu-link {
			border: 0px;
		}
	</cfif>
		
		<!--- Remove the vertical border. The borders display a vertical line between the menu items and since we have custom images and colors on the banners, I want to remove these. --->
		.k-widget.k-menu-horizontal>.k-item {
		  border: 0;
		}
		
		<!--- Adjust the padding of the menu to try to evenly distribute the search and hamburger icons across devices. --->
		.k-menu .k-item>.k-link {
			padding-left: <cfif session.isMobile>.7em<cfelse>1.1</cfif>;/* The default Kendo setting is 1.1em */
			padding-right: <cfif session.isMobile>.7em<cfelse>1.1</cfif>;
		}
		
		<!--- Kendo class over-rides. --->
		<cfif session.isMobile>
		<!--- Increase the close button on mobile --->
		.k-window-titlebar .k-i-close {
			zoom: 1.2;
		}
		</cfif>
		<!--- Change the window font size (its too big for mobile). The Kendo window is not responsive, and has its own internal properties that are hardcoded, so I need to reset properties using inline styles, such as font-size. --->
		.k-window-titlebar {
			font-size: 16px; /* set font-size */
		}
		
		<!--- --- Blog Styles --- --->
		.innerContentContainer { 
			<!--- Apply padding to all of the elements within a blog post. --->
			margin-top: 5px; 
			padding-left: 20px; 
			padding-right: 20px; 
			display:block; 
		}
				
		#mainBlog {
			<!--- This is the main flex container (set by class) and essentially the outer table --->
			position: relative;
		<cfif session.isMobile>
			<!--- 2026-10-16: on phones the sidebar fly-out (#sidebarPanel) is inside this table, whose opacity makes it its own layer,
			so the panel's z-index can't lift it out. The footer comes after it at the same level, so on a post shorter than the
			panel the open panel slid behind the footer. One level up puts the panel over the footer; #fixedNavHeader is 2 there
			so the floating menu stays on top. --->
			z-index: 1;
		</cfif>
			display: table;
			width: var(--contentWidth); 
			margin:0 auto;
			<!--- Subtle drop shadow on the main layer --->
			box-shadow: 0 4px 8px 0 rgba(0, 0, 0, 0.2), 0 6px 20px 0 rgba(0, 0, 0, 0.19);
		<cfif session.isMobile>
			<!--- Opacity for iOs --->
			opacity: <cfoutput>#siteOpacityCss#</cfoutput>;
			visibility: visible;
		</cfif>
		}
		
		<!--- The main container is also the parent flex container for the blogContent and sidebar elements. It also controls the header width after the body is resized using the setScreenProperties function at the top of the page. --->
		#mainPanel  {
			display: table-row;
			width: var(--contentWidth); 
		<cfif session.isMobile>
			<!--- Opacity for iOs --->
			opacity: <cfoutput>#siteOpacityCss#</cfoutput>;
			visibility: visible;
		</cfif>
		}
		
		<!--- This is a child container of the mainPanel. Note: the formatter forces the width of this element to exceed the width of the mainPanel. --->
		#blogContent {
			display: table-cell;
			margin: 0;
		<cfif session.isMobile>
			width: 95%;	
			<!--- Contstrain the width. --->
			max-width: var(--mainContainerWidth);
			<!--- On mobile devices, cut the padding in half as screen real estate is not cheap. We don't have to worry about having extra padding to the right as the side-bar element is not used in mobile. --->
			padding-top: 10px;
			padding-right: 10px;
			padding-bottom: 10px;
			padding-left: 10px;
			<!--- Opacity for iOs --->
			opacity: <cfoutput>#siteOpacityCss#</cfoutput>;
			visibility: visible;
		<cfelse>
			width: <cfoutput>#mainContainerWidth#</cfoutput>%;
			<!--- Constrain the width. --->
			max-width: var(--mainContainerWidth);
			<!--- Apply a min width of 600 pixels. We are making an assumption that the minimum display resolution will be 800 pixels and apply the 200 pixels to the outer container. --->
			min-width: 600px;
			<!--- On mobile, apply less padding on the right to keep things uniform. Otherwise, keep the padding consistent. --->
			padding-top: 20px;
			padding-right: 20px;
			padding-bottom: 20px;
			padding-left: 20px;
		</cfif>
			vertical-align: top;
			<!--- clear the floating sidebar --->
      		overflow: hidden;
		}

		<!--- The next three classes will be used to create a calendar date placard --->
		.blogPost p.postDate {
		  position: relative;
		  width: 38px;
		  <!--- The dark theme height must be increased with the dark themes otherwise the line at the bottom will not be displayed. --->
		  height: <cfif darkTheme>50px<cfelse>38px</cfif>;
		  display: block;
		  margin: 0;
		  padding: 0px;
		  text-align: center;
		  float: left;
		  line-height: 100%;
		  /* background: #fff url(<cfoutput>#application.blogCfcUrl#</cfoutput>/images/date-bg.png) no-repeat left bottom; */
		  border: 1px solid #fff;
		}

		.blogPost p.postDate span.month {
		  position: absolute;
		  <!--- Set the font size to 14px --->
		  font-size: <cfif session.isMobile>0.55em<cfelse>0.70em</cfif>;
		  <!--- The next two properties are new as of v4 --->
		  color: #<cfoutput>#selectedTextColor#</cfoutput>;
		  background-color: #<cfoutput>#readableAccentColor#</cfoutput>;
		  <!--- Note: the additional 'k-primary' kendo class attached to the span will set the background --->
		  border-bottom: 1px solid #fff;
		  <!--- The width is set at 36px for the dark themes. If set to 100%, the white line that surrounds the date will disappear on the right side of the date. --->
		  width: <cfif darkTheme>34px<cfelse>100%</cfif>;
		  top: 0;
		  left: 0;
		  height: 19px;
		  text-transform: uppercase;
		  padding: 2px;
		}

		.blogPost p.postDate span.day {
		  <!--- Set the font size to 14px --->
		  font-size: <cfif session.isMobile>0.60em<cfelse>0.75em</cfif>;
		  <!--- Note: the additional 'k-alt' kendo class attached to the span will set the background. The calendar image is rather dificult to control. I would not adjust these settings much. It took me a long time to get it right. --->
		  display: table-cell;
		  vertical-align: middle;
		  bottom: 1px;
		  top: 25px;
		  left: 0;
		  height: 19px;/*30%*/
		   /* The width is set at 36px for the dark themes. If set to 100%, the white line that surrounds the date will disappear on the right side of the date. */
		  width: <cfif darkTheme>34px<cfelse>100%</cfif>;
		  padding: 2px;
		  position: absolute;
		}

		.blogPost p.postAuthor span.info {
		  margin-top: 15px;
		  display: block;
		}

		/* The author's picture in a small circle before "by ..." on post cards and the post byline (2026-11-04). Computers only. */
		img.authorPicture {
		  width: 20px;
		  height: 20px;
		  border-radius: 50%;
		  object-fit: cover;
		  vertical-align: middle;
		  margin: 0 6px 2px 0;
		}
		/* With the picture, no "by" (2026-11-06, owner: the picture says who it is). Phones hide the picture, so they keep "by". */
		img.authorPicture + .authorBy { display: none; }
		/* On the post cards, a little bigger and a link (2026-11-07, owner: like Quora's): the owner's opens the Bio window. */
		img.authorPicture.authorPictureCard { width: 32px; height: 32px; margin: 0 8px 1px 0; }
		a.authorPictureLink { text-decoration: none; }
		a.authorPictureLink + .authorBy { display: none; }
		/* A card's byline with the picture (2026-11-07, owner): the name and the date stacked beside it, two lines that fit the picture. */
		p.cardBylineWithPicture { display: flex; align-items: center; }
		p.cardBylineWithPicture a.authorPictureLink { flex: 0 0 auto; line-height: 0; }
		p.cardBylineWithPicture img.authorPicture.authorPictureCard { margin: 0 8px 0 0; }
		p.cardBylineWithPicture .cardBylineText { display: flex; flex-direction: column; line-height: 1.3; min-width: 0; }
		p.cardBylineWithPicture .authorBy, p.cardBylineWithPicture .cardBylineDot { display: none; }
		@media (max-width: 767px) {
		  img.authorPicture, a.authorPictureLink { display: none; }
		  img.authorPicture + .authorBy, a.authorPictureLink + .authorBy { display: inline; }
		  /* Phones hide the picture: one line again, "by Name · date". */
		  p.cardBylineWithPicture { display: block; }
		  p.cardBylineWithPicture .cardBylineText { display: inline; }
		  p.cardBylineWithPicture .authorBy, p.cardBylineWithPicture .cardBylineDot { display: inline; }
		}

		/* A post card's author at the bottom (2026-11-19, owner, like the Ortus blog): a short line, then a bigger picture with the name
		and the date under it. Renderer.cfc renderCardFooter. Phones keep the picture here: there's room for it at the bottom. */
		.cardFooter { padding: 0 16px 14px; margin-top: auto; }
		.cardFooter hr.cardFooterLine { margin: 4px 0 12px; }
		.cardFooter p.cardByline { margin: 0 !important; font-size: 14px !important; opacity: 1 !important; }
		.cardFooter img.authorPicture.authorPictureCard { width: 40px; height: 40px; margin: 0 12px 0 0; }
		.cardFooter .cardBylineName { font-size: 15px; }
		.cardFooter .cardBylineText time { font-size: 13px; opacity: .75; }
		@media (max-width: 767px) {
		  .cardFooter a.authorPictureLink, .cardFooter img.authorPicture { display: inline-block; }
		  .cardFooter p.cardBylineWithPicture, .cardFooter p.cardBylineWithPicture .cardBylineText { display: flex; }
		  .cardFooter p.cardBylineWithPicture .authorBy, .cardFooter p.cardBylineWithPicture .cardBylineDot { display: none; }
		}
		/* The whole card opens the post, and it rises and grows a little under the mouse (2026-11-19, owner). Only where there's a
		mouse; with reduced motion asked for, just the shadow. The Popular strip only rises: it scrolls sideways, so growing would be cut off. */
		.k-card.galaxieCard { position: relative; transition: transform .25s ease, box-shadow .25s ease; }
		/* The raised card's z-index stays inside its own row of cards, so the menu that sticks to the top when scrolling stays over it (11-20). */
		:has(> .k-card.galaxieCard) { isolation: isolate; }
		/* Kendo hides anything outside a row of cards, which cut the top and bottom border off a raised card (12-05, owner). The grid rows
		don't scroll, so they can show it; the Popular strip scrolls sideways and keeps its own room above and below. */
		:not(.k-card-deck-scrollwrap) > .k-card-deck:has(> .k-card.galaxieCard) { overflow: visible; }
		@media (hover: hover) {
		  .k-card.galaxieCard { cursor: pointer; }
		  .k-card.galaxieCard:hover { transform: translateY(-3px) scale(1.015); box-shadow: 0 8px 20px rgba(0, 0, 0, .18); z-index: 2; }
		  .k-card-deck-scrollwrap .k-card.galaxieCard:hover { transform: translateY(-4px); }
		}
		@media (prefers-reduced-motion: reduce) {
		  .k-card.galaxieCard, .k-card.galaxieCard:hover { transform: none !important; transition: box-shadow .25s ease; }
		}
		/* Room above and below the Popular strip's cards for the rise and the shadow. The deck has a -20px bottom margin (it hides the sideways scroll bar), so 28px leaves about 8px below the cards. */
		.k-card-deck-scrollwrap .k-card-deck { padding-top: 8px; padding-bottom: 28px; }

		.blogPost p.postAuthor {
		  <!--- background: transparent url(images/post-info.png) no-repeat left top; --->
		  margin: 0 0 0 <cfif session.isMobile>43<cfelse>0</cfif>px;
		  padding: 0 12px;
		  font-size: 1em;
		  font-style: italic;
		  <!--- border: 1px solid #f2efe5; --->
		  min-height: 38px;
		  color: #75695e;
		  height: auto !important;
		  height: 38px;
		  line-height: 100%;
		}

		.postContent {
			<!--- Apply padding to post content. --->
			margin-top: 5px; 
			display: block;
		}
				
		<!--- --- Image and Map Hero Classes --- --->
		<!--- Constraining images to a max width so that they don't push the content containers out to the right --->
		.entryImage img {
			max-width: 100%;
			height: auto; 
			<!--- Subtle drop shadow on the image layer --->
			box-shadow: 0 4px 8px 0 rgba(0, 0, 0, 0.2), 0 6px 20px 0 rgba(0, 0, 0, 0.19);
		}
		
		.entryMap {
			height: <cfif session.isMobile>320<cfelse>564</cfif>px;
			width: 100%;
			<!--- Subtle drop shadow on the layer --->
			box-shadow: 0 4px 8px 0 rgba(0, 0, 0, 0.2), 0 6px 20px 0 rgba(0, 0, 0, 0.19);
		}

		<!--- A Vanta.js canvas, like a map iframe, isn't an <img> with its own natural intrinsic size - .entryImage
		img's height:auto would collapse it to 0, so this needs an explicit height the same way .entryMap already
		does. The live animation itself only ever renders on desktop (see Renderer.cfc's isSinglePostPage gating -
		session.isMobile always falls through to the generated gradient instead), so there's no mobile-height case
		to handle here. 2026-10-03: renamed from .entryVanta while still dev-only/unmigrated. --->
		.entryAnimation {
			position: relative;
			<!--- Its own layer (2026-12-05, owner): the hero text has z-index 1 to stay above the animation, the same as the menu bar
			that shows when the page is scrolled (#fixedNavHeader), so the text came out on top of that menu. Now the text's
			z-index only counts inside the hero. --->
			isolation: isolate;
			height: 564px;
			width: 100%;
			box-shadow: 0 4px 8px 0 rgba(0, 0, 0, 0.2), 0 6px 20px 0 rgba(0, 0, 0, 0.19);
		}
		
		<!--- --- Image Transitions --- --->
		.img-hover-zoom {
			height: auto;
			overflow: hidden;
		}

		<!--- Brightness-zoom Container --->
		.img-hover-brightzoom img {
			transition: transform 2s, filter 1.5s ease-in-out;
			transform-origin: center center;
			filter: brightness(90%);
		}

		<!--- The transformation --->
		.img-hover-brightzoom:hover img {
			filter: brightness(100%);
			transform: scale(1.2);
		}
		
		<!--- Login screen needs some extra height otherwise it will be at the top of the screen --->
		.login {
			height: 480px;
			margin-bottom: -240px; /* half of width */
			margin-top: -240px;  /* half of height */
			top: 50%;
			left: 50%;
		}
		
		<!--- --- Lazy loading image classes --- --->
		<!--- hide the element with opacity is set to 0 --->
		.fade {
			transition: opacity 500ms ease-in-out;
			opacity: 0;
		}

		<!--- show it with the 'shown' class --->
		.fade.shown {
			opacity: 1;
			background: 0 0;
		}
		
		<!--- --- Panel Classes --- --->
		<!--- Class to force the div to expand in width --->
		.panel {
			margin: 0;
			<!--- Set to 100% --->
		<cfif session.isMobile>
			<!--- On mobile devices, cut the padding in half as screen real estate is not cheap. We don't have to worry about having extra padding to the right as the side-bar element is not used in mobile. --->
			padding-top: 10px;
			padding-right: 10px;
			padding-bottom: 10px;
			padding-left: 10px;
			<!--- Opacity for iOs --->
			opacity: <cfoutput>#siteOpacityCss#</cfoutput>;
			visibility: visible;
		<cfelse>
			<!--- On mobile, apply less padding on the right to keep things uniform. Otherwise, keep the padding consistent. --->
			padding-top: 20px;
			padding-right: 20px;
			padding-bottom: 20px;
			padding-left: 20px;
		</cfif>
			vertical-align: top;
			<!--- clear the floating sidebar --->
      		overflow: hidden;
		}
		
		.panel-wrap {
			display: table;
			margin: 0 0 20px;
			<!--- Controls the width of the container --->
			border: 1px solid #e5e5e5;
		}
		
		<!--- Kendo UI applies default min-width (320px) to left and right panel elements, which causes the difference in width between top and left/right panels. We are overriding this default style with the following CSS rule: --->
		.k-rpanel-left, .k-rpanel-right {
			min-width: 0px;
		 }
		
		<!--- Sidebar elements --->
		#sidebar {
			<!--- We are going to eliminate this sidebar for small screen sizes and mobile. --->
			<!--- todo hide this on mobile. --->
			display: <cfif session.isMobile>none<cfelse>table-cell</cfif>;
			margin: 0;
			<!--- Apply less padding to the left to keep things uniform. On mobile devices, cut the padding in half as screen real estate is not cheap. --->
			padding-top: 20px;
			padding-right: 20px;
			padding-bottom: 20px;
			padding-left: 10px;
			width: <cfoutput>#sideBarContainerWidth#</cfoutput>%;
			min-width: 375px;
			vertical-align: top;
			overflow: hidden;
		}
		
		<!--- The side bar panel is essentially a duplicate of the sidbar div, however, it is a responsive panel used when the screen size gets small. --->
		#sidebarPanel {
			<!--- Hide the sidebarPanel --->
			visibility: hidden;
			flex-direction: column;
		<cfif not session.isMobile>/* On desktop, we want the sidebar panel to also scroll with the page. Otherwise, the padding that places it underneath the header is disruped and it looks wierd. */
			position: absolute;
		</cfif>
			height: 100%;
			<!--- The panel needs to drop down below the page when the page does not have a lot of content --->
    		min-height: 1440px;
    		width: <cfif session.isMobile>275px<cfelse>425px</cfif>;
			-webkit-touch-overflow: scroll;
			<!--- Note: the panel will not scroll with the blog content unless there is a css position: absolute. --->
			z-index: 5;
			opacity: <cfoutput>#siteOpacity#</cfoutput>;
			margin: 0;
			<!--- All padding should be set at 10px --->
			padding: 10px 10px 10px 10px;
			vertical-align: top;
			border-right: thin;
		}
		
		<!--- 2026-10-13: until Kendo's responsive panel has set the panel up (it adds the k-rpanel class and positions it off-screen),
		take it out of the page flow. On phones the rule above leaves it in the flow, invisible, so when the panel script ran late
		or not at all (seen on an iPhone) its ~3,700px of hidden pods sat between the posts and the footer, and the footer looked gone.
		Once the k-rpanel class is there this rule no longer matches, so the fly-out and the floating menu's hamburger work as before. --->
		#sidebarPanel:not(.k-rpanel) {
			position: absolute;
			left: -10000px;
			top: 0;
		}

		<!--- Place the layer where we want it and put a drop shadow on the panel when it is expanded. Note! the setSidebarPadding javascript function also sets some style properties. --->
		#sidebarPanel.k-rpanel-expanded {
		<cfif pageTypeId eq 1 or pageTypeId eq 8><!--- Both blogs and custom pages have rhw left margin set at 9 --->/* The sidebar panel is inside the main container and we don't want any top margin*/<cfelse><cfif session.isMobile>/* On mobile, the table height is 100px. We want to give about 5 pixels more height to allow the divider to be seen. */<cfelse>/* On desktop, the table height is 105px. We want to give about 5 pixels more height to allow the divider to be seen. */</cfif></cfif>
			margin-top: 0px;
			margin-left: <cfif session.isMobile>10px<cfelse>0px</cfif>;
			-webkit-box-shadow: 0px 0 10px 0 rgba(0,0,0,.3);
    		-moz-box-shadow: 0px 0 10px 0 rgba(0,0,0,.3);
            box-shadow: 0 0 10px rgba(0,0,0,.3);
        }
		
		#sidebarPanelWrapper {
			<!--- This is both the flex parent and a flex child item. Flex is being used here in order to put up a scroll bar. iOs devices will not allow the panel to be scrolled along with the main container as iOs considers a scroll event past the bottom of the screen to be a screen refresh and this causes the responsive panel to close when scrolled. Instead, we are allowing the user to scroll either the panel or the body. --->
			display: flex;
			flex-direction: column;
    		height: 100%;
    		width: 100%;
			<!--- iOs and mobile --->
			-webkit-touch-overflow: scroll;
		}
		
		<!--- --- Calendar Classes --- --->
		#blogCalendar {
			<!--- Push this behind the fixedNavContainer --->
			z-index: 0;
			<!--- Align the calendar in the center. We must use the text-align property for this (I know that this is counter-intuitive). --->
			text-align: center;
			width: 100%;
		}
		
		#blogCalendarPanel {
			<!--- Align the calendar in the center. We must use the text-align property for this (I know that this is counter-intuitive). --->
			text-align: center;
			width: 100%;
		}
		
		
		<!--- Title bar of the calendar (we need more space for this widget) --->
		.calendarWidget h2.h3.topContent {
			font-size: 1em;
			padding-top: 0px;
			padding-right: 0px;
			padding-bottom: 10px;
			padding-left: 0px;
			border-bottom: 1px solid #e2e2e2;
			text-align: left;
		}
		
		<!--- The calendar widget should have no padding (we need all of the space that we can get to ensure that it is displayed properly). --->
		.calendarWidget {
			padding: 0;
		}
		
		.calendarWidget div {
			padding: 0px;

		}
		
		<!--- widget class (the panels) --->
		.widget {
			margin-top: 0px;
			margin-right: 0px;
			margin-bottom: 20px;
			margin-left: 0px;
			padding: 0;
			border: 1px solid #e2e2e2;
			border-radius: 3px;
			<!--- cursor: move; --->
		}
				
		

		<!--- This syle affects the div containers within the widget on the left side of the page. --->
		.widget div {
			<!--- padding: 10px; The padding screws up the Kendo media player widget. --->
		}
		
		<!--- Title bar on blog post --->
		.widget h1.topContent {
    		margin-bottom: 10px;
		}

		<!--- Title bar --->
		.widget h2.topContent,h3.topContent {
			font-size: 1em;
			padding-top: 0px;
			padding-right: 0px;
			padding-bottom: 10px;
			padding-left: 0px;
			border-bottom: 1px solid #e2e2e2;
			text-align: left;
		}

		<!--- A long unbroken line (a stack trace, an error message, a raw URL) in a post's own <pre><code> block was
		spilling out past the article width instead of wrapping - there's already a similar rule further down scoped
		to pre[class*="language-"] (Prism-classified blocks only), but it isn't reaching this page at all, and it
		wouldn't help an intentionally-unclassed block (like a plain error transcript) anyway. Scoped directly to the
		post content wrapper so it applies regardless of whether Prism put a language class on the block. --->
		.postContent pre, .postContent code {
			white-space: pre-wrap;
			word-break: break-word;
			overflow-wrap: break-word;
		}
		<!--- Same idea for pictures: one wider than the post column ran out past it - a 687px docs screenshot in a 558px
		column on galaxieblog.org (2026-10-09). Smaller pictures keep their own size; height:auto keeps the shape.
		:where() gives this zero specificity, so carousel slides, gallery thumbnails and any other picture with its own
		sizing rule keep it - this only catches plain pictures. --->
		:where(.postContent img) {
			max-width: 100%;
			height: auto;
		}

		<!--- mainBlog bottom bar --->
		.widget p.bottomContent {
			padding-top: 10px;
			padding-right: 0px;
			padding-bottom: 0px;
			padding-left: 0px;
			border-top: 1px solid #e2e2e2;
		}

		<!--- Arrow on to show comments --->
		.widget #collapse {
			float: right;
		}
		
		.widget.placeholder {
			opacity: 0.4;
			border: 1px dashed #a6a6a6;
		}
		
		<!--- Higlighted panel for promoted posts --->
		.highlightedWidget {
			margin-top: 0px;
			margin-right: 0px;
			margin-bottom: 20px;
			margin-left: 0px;
			padding: 0;
			border: 3px solid #<cfoutput>#accentColor#</cfoutput> !important;
			border-radius: 4px;
			<!--- cursor: move; --->
		}
		
		<!--- Nearly identical to the widget class without any boder --->
		.author-bio {
			margin-top: 0px;
			margin-right: 0px;
			margin-bottom: 20px;
			margin-left: 0px;
			padding: 0;
			border-radius: 3px;
		}
				
		<!--- Author name --->
		.author-bio h2.topContent,h3.topContent {
			font-size: 1em;
			padding-top: 0px;
			padding-right: 0px;
			padding-bottom: 10px;
			padding-left: 0px;
			border-bottom: 1px solid #e2e2e2;
			text-align: left;
		}
		
		<!--- These arrows are used to indicate that this is a promoted post --->
		.arrow-highlight{
			position: relative;
			margin: 0 0.5em;
			padding: 0 0.2em;
			}
		
		<!--- These arrows are used to indicate that this is a promoted post --->
		.arrow-highlight:before{
			content: "";
			z-index: -1;
			left: -0.5em;
			top: 0.1em;
			border-width: 0.5em;
			border-style: solid;
			border-color: #<cfoutput>#accentColor#</cfoutput>;
			position: absolute;
			width: calc(100% - 0.5em);
			border-left-color: transparent;
		}

		<!--- These arrows are used to indicate that this is a promoted post --->
		.arrow-highlight:after{
			content: "";
			z-index: -1;
			right: 0;
			top: 0.1em;
			border-width:0.5em;
			border-style: solid;
			border-color: #<cfoutput>#accentColor#</cfoutput>;
			position: absolute;
			border-top-color: transparent;
			border-bottom-color: transparent;
			border-left-color: transparent;
			transform: rotate(180deg);
			transform-origin: center right;
		}
		
		<!--- --- Media Classes --- --->
		.mediaPlayer {
			white-space: nowrap;
			overflow: hidden;
			<!--- The players z-index must be set lower than the rest of the elements, or the media player will bleed through the other elements that should be on top of this --->
			z-index: 0;
		}
		
		video {
		  max-width: 100%;
		  height: auto;
		}
		
		<!--- YouTube and Vimeo Video classes --->
		.video-container {
			position: relative;
			padding-bottom: 56.25%; /* - 16:9 aspect ratio (most common) */
			<!--- padding-bottom: 62.5%; - 16:10 aspect ratio --->
			<!--- padding-bottom: 75%; - 4:3 aspect ratio --->
			padding-top: 30px;
			height: 0;
			overflow: hidden;
		}

		.video-container iframe,
		.video-container object,
		.video-container embed {
			border: 0;
			position: absolute;
			top: 0;
			left: 0;
			width: 100%;
			height: 100%;
		}
		
		<!--- --- Table Classes --- --->
		<!--- Applies a border on the outside of the table --->
		table.tableBorder {
			border: 1px solid <cfif darkTheme>whitesmoke<cfelse>black</cfif>;
			width: 100%;
			border-radius: 3px; 
  			border-spacing: 0;
		}

		.fixedCommentTable {
			table-layout: fixed;
			width: 100%;
		}

		<!--- Column widths are based on these cells --->
		.fixedCommentTablePadding {
			width: 5px;
		}

		.fixedCommentTableContent {
			min-width: 100%;
			width: 100%;
		}

		<!--- We need to fix all content within the tables in the pods, otherwise, the tables may not be resized. --->
		.fixedPodTable {
			table-layout: fixed;
			width: 100%;
		}

		<!--- Other than the recent comment pod, don't wrap pod content, and if the text exceeds the size of the html tables, ellipsis the text (like so 'and...') --->
		.fixedPodTable td {
			color: <cfif darkTheme>whitesmoke<cfelse>#2e2e2e</cfif>;
			white-space: nowrap;
			overflow: hidden;
			text-overflow: ellipsis;
		}

		<!--- Other than the recent comment pod, don't wrap pod content, and if the text exceeds the size of the html tables, ellipsis the text (like so 'and...') --->
		.fixedPodTableWithWrap td {
			color: <cfif darkTheme>whitesmoke<cfelse>#2e2e2e</cfif>;
			overflow: hidden;
			text-overflow: ellipsis;
		}

		td.border {
			border-top: 1px solid #ddd;
		}

		<!--- The event card at the top of an event post (2026-10-15, models/Events.cfc renderCard): a date block on the left, the details on the right. Colors come from the theme (k-content, k-header). --->
		.galaxieEventCard { display: flex; gap: 14px; align-items: flex-start; border: 1px solid #ddd; border-radius: 6px; padding: 12px; margin: 0 0 16px 0; }
		<!--- Events page: every other event is k-alt; the same tint as the admin blocks, as some themes draw k-alt like k-content. --->
		.galaxieEventsItem.k-alt { background-image: linear-gradient(<cfif darkTheme>rgba(255,255,255,0.06), rgba(255,255,255,0.06)<cfelse>rgba(0,0,0,0.04), rgba(0,0,0,0.04)</cfif>); }
		.galaxieEventDate { flex: 0 0 64px; text-align: center; border-radius: 6px; padding: 6px 0; line-height: 1.1; }
		.galaxieEventMonth { display: block; font-size: 0.8em; letter-spacing: 1px; }
		.galaxieEventDay { display: block; font-size: 1.8em; font-weight: bold; }
		.galaxieEventBody { flex: 1 1 auto; min-width: 0; overflow-wrap: anywhere; }
		.galaxieEventBody p { margin: 0 0 6px 0; }
		.galaxieEventPlace { margin: 0 0 4px 0; }
		.galaxieEventButtons { margin-top: 10px !important; }
		.galaxieEventButtons .k-button { margin: 0 6px 6px 0; }
		.galaxieEventIsOver .galaxieEventCalendarButton { display: none; }
		<!--- The Upcoming Events pod and the Events page (2026-10-15, Events.cfc renderPodHtml / renderEventsPageHtml). --->
		.galaxieEventPodList { list-style: none; margin: 0; padding: 0; }
		.galaxieEventPodItem { display: flex; gap: 10px; align-items: flex-start; margin: 0 0 10px 0; }
		.galaxieEventPodItem .galaxieEventDate { flex: 0 0 44px; padding: 3px 0; }
		.galaxieEventPodItem .galaxieEventDay { font-size: 1.3em; }
		.galaxieEventPodText { flex: 1 1 auto; min-width: 0; overflow-wrap: anywhere; }
		.galaxieEventPodWhen { font-size: 0.9em; }
		.galaxieEventPodLinks { margin: 4px 0 0 0; }
		.galaxieEventsCalendar { margin: 0 0 16px 0; max-width: 340px; }
		.galaxieEventsCalendar.k-calendar { width: 100%; }
		.galaxieEventsDayMark { font-weight: bold; text-decoration: underline; }
		.galaxieEventsItemTitle { margin: 0 0 6px 0; }
		<!--- The Events page's headings and foot: the same thin lines as a post's (.widget h2.topContent / p.bottomContent), without the box (2026-10-17). --->
		.galaxieEventsPage h2.topContent { font-size: 1em; padding: 0 0 10px 0; border-bottom: 1px solid #e2e2e2; text-align: left; }
		.galaxieEventsPage p.bottomContent { padding: 10px 0 0 0; border-top: 1px solid #e2e2e2; }
		.galaxieEventsItem.galaxieEventIsOver { opacity: 0.8; }
		.galaxieEventsPicked { outline: 3px solid currentColor; }
		<!--- Event posts in the card listings (2026-10-16, Events.cfc renderDateTileHtml / renderCardStripHtml). The date tile is
		a calendar page on the post's generated art, in the same box as the card pictures (3:2, at most 210px tall); once the
		event is over (cardScript adds galaxieEventIsOver) it turns grey and says Ended. --->
		.galaxieEventTile { position: relative; width: 100%; aspect-ratio: 3 / 2; max-height: 210px; display: flex; align-items: center; justify-content: center; margin-bottom: 5px; overflow: hidden; }
		<!--- The art at 50% (owner, 10-16), so the calendar page stands out; it is drawn on a layer behind the page, as a background
		picture can't be faded on its own. The art's address comes in the --galaxie-tile-art style (Events.cfc renderDateTileHtml). --->
		.galaxieEventTile::before { content: ""; position: absolute; top: 0; right: 0; bottom: 0; left: 0; background-image: var(--galaxie-tile-art, none); background-size: cover; background-position: center; opacity: 0.5; }
		.galaxieEventTile .galaxieEventSheet { position: relative; }
		<!--- The large tile at the top of an event's own page when it has no picture (2026-10-17): the hero's shape, a bigger calendar page. --->
		.galaxieEventTileLarge { aspect-ratio: 1200 / 630; max-height: 420px; margin-bottom: 10px; }
		.galaxieEventTileLarge .galaxieEventSheet { width: 170px; font-size: 1.45em; }
		<!--- The date is in the theme's primary font (owner, 10-16). --->
		.galaxieEventSheet { font-family: <cfoutput>'#font#', #fontType#</cfoutput>; width: 112px; background: #ffffff; color: #2c2c2a; border-radius: 10px; overflow: hidden; text-align: center; line-height: 1.15; box-shadow: 0 2px 8px rgba(0,0,0,0.3); }
		<!--- The tile sits inside the card's link: inline-block spans keep the link's underline off the date. --->
		.galaxieEventSheet span { display: inline-block; width: 100%; box-sizing: border-box; text-decoration: none; }
		.galaxieEventSheetMonth { background: #d9443a; color: #ffffff; font-size: 0.85em; font-weight: bold; letter-spacing: 1px; text-transform: uppercase; padding: 4px 0; }
		.galaxieEventSheetDay { color: #2c2c2a; font-size: 2.6em; font-weight: bold; padding-top: 2px; }
		.galaxieEventSheet .galaxieEventEnded[hidden] { display: none; }
		.galaxieEventSheetTime, .galaxieEventSheet .galaxieEventEnded { font-size: 0.8em; color: #5f5e5a; padding: 0 4px 7px 4px; }
		.galaxieEventTile.galaxieEventIsOver { filter: grayscale(1); }
		<!--- The calendar page centred over an event card's own picture or gradient (2026-10-16). Clicks go through to the card's link. --->
		.galaxieEventOnPicture { position: relative; }
		<!--- The picture under the calendar page at 50% (owner, 10-16), the same as the tile's art. --->
		.galaxieEventOnPicture > :not(.galaxieEventSheetOverlay):not(script) { opacity: 0.5; }
		.galaxieEventSheetOverlay { position: absolute; top: 0; right: 0; bottom: 5px; left: 0; display: flex; align-items: center; justify-content: center; pointer-events: none; z-index: 20; }
		.galaxieEventSheetOverlay.galaxieEventIsOver .galaxieEventSheet { filter: grayscale(1); }
		.galaxieEventSheetOverlay.galaxieEventIsOver .galaxieEventSheetTime { display: none; }
		.galaxieEventTile.galaxieEventIsOver .galaxieEventSheetTime { display: none; }
		<!--- Smaller, one line each, so the details don't wrap on the cards (owner, 10-16); a long line ends in "...". --->
		.galaxieEventStrip { margin: 0 0 8px 0; font-size: 0.85em; }
		.galaxieEventStrip p { margin: 0 0 3px 0; white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
		.galaxieEventStrip i { width: 1.3em; text-align: center; margin-right: 4px; }
		.galaxieEventStrip.galaxieEventIsOver .galaxieEventStripSignup { display: none; }
		.galaxieEventStrip .galaxieEventEnded { margin-right: 4px; }
		<!--- Post type choices in the post editor and New post (2026-10-16): Blog post (Article or Event), then Page, spaced apart. --->
		.postTypeGroup { display: inline-block; margin-right: 32px; white-space: nowrap; }
		.postTypeGroupLabel { margin-right: 6px; }
		.postTypeChoice { display: inline-block; margin-right: 18px; cursor: pointer; }
		.postEventRow { margin-left: 4px; }
		<!--- The event card on an event post (2026-10-16, after Meetup's; Events.cfc renderCard): a rounded card below the hero, one
		row per detail with an icon, divided by thin lines. --->
		.galaxieEventCard.galaxieEventInfo { display: block; padding: 0; border-radius: 12px; overflow: hidden; margin: 16px 0; }
		.galaxieEventRow { display: flex; gap: 14px; align-items: flex-start; padding: 14px 18px; }
		.galaxieEventRow[hidden] { display: none; }
		.galaxieEventRow + .galaxieEventRow, .galaxieEventInfo .galaxieEventChoice, .galaxieEventInfo .galaxieEventRsvp { border-top: 1px solid <cfif darkTheme>rgba(255,255,255,0.15)<cfelse>#e2e2e2</cfif>; }
		.galaxieEventRow > i { flex: 0 0 1.5em; font-size: 1.35em; text-align: center; margin-top: 2px; }
		.galaxieEventRowBody { flex: 1 1 auto; min-width: 0; overflow-wrap: anywhere; }
		.galaxieEventRowBody p { margin: 0 0 4px 0; }
		.galaxieEventRowTitle { font-weight: bold; }
		.galaxieEventRowBody .galaxieEventButtons { margin: 8px 0 0 0 !important; }
		.galaxieEventInfo .galaxieEventChoice { margin: 0; padding: 10px 18px; }
		.galaxieEventInfo .galaxieEventRsvp { padding: 14px 18px; }
		@media (max-width: 600px) {
			.galaxieEventCard { gap: 10px; padding: 10px; }
			.galaxieEventDate { flex-basis: 46px; }
			.galaxieEventDay { font-size: 1.4em; }
		}

		<!--- Admin windows (2026-10-15): one look for every form table with the adminBlocks class. Blocks alternate k-content /
		k-alt (HtmlUtils.cfc getKendoClass); a blockSpacer row in the old color, then one with the 'border' line in the new color,
		divides blocks; a thin 'border' row divides rows inside a block. Long descriptions get their own row at the top of a block;
		short hints (k-form-hint) sit under their field. Section titles are h4.adminBlockHeading. --->
		<!--- Dropdowns with nothing to show: every Kendo theme writes it in small, pale capitals, which also changed what was typed (2026-12-03). --->
		body .k-nodata { color: inherit; font-size: 1em; font-weight: normal; text-transform: none; }
		table.adminBlocks > tbody > tr > td { padding: 5px 10px; }
		table.adminBlocks > tbody > tr > td:first-child:not([colspan]) { width: 20%; }
		<!--- Room between a right-aligned label and its field, in every admin form table. --->
		table.k-content > tbody > tr > td[align="right"]:not([colspan]) { padding-right: 7px !important; }
		table.adminBlocks > tbody > tr.blockSpacer > td { height: 4px; padding: 0; line-height: 0; font-size: 0; }
		<!--- Older windows (eg. Blog Options) build their spacer rows as <tr height="2px"> with an empty cell; keep those thin too. --->
		table.adminBlocks > tbody > tr[height] > td:empty, table.adminBlocks > tbody > tr > td.border:empty { height: 4px; padding: 0 !important; line-height: 0; font-size: 0; }
		<!--- The thin line between rows and blocks: visible on light and dark themes (owner, 10-16; #ddd was too faint). --->
		<!--- Older admin windows (eg. Edit Post, Blog Settings, Theme Settings) alternate the same k-content / k-alt classes in a plain
		table.k-content, so they get the same line and tint as table.adminBlocks without its padding and column rules. --->
		table.adminBlocks td.border, .k-window-content table.k-content td.border { border-top: 1px solid <cfif darkTheme>rgba(255,255,255,0.2)<cfelse>#c8c8c8</cfif> !important; }
		.k-window-content table.k-content > tbody > tr > td.k-alt { background-image: linear-gradient(<cfif darkTheme>rgba(255,255,255,0.06), rgba(255,255,255,0.06)<cfelse>rgba(0,0,0,0.04), rgba(0,0,0,0.04)</cfif>); }
		<!--- A row's inner table (eg. Edit Post's Released / Allow Comments row) repeats the row's class, and its plain theme color hid the
		tint above, so the row showed two shades (owner, 11-06). Let the cell's tint show through. --->
		.k-window-content table.k-content > tbody > tr > td.k-alt table.k-alt, .k-window-content table.k-content > tbody > tr > td.k-alt table.k-content,
		table.adminBlocks > tbody > tr > td.k-alt table.k-alt, table.adminBlocks > tbody > tr > td.k-alt table.k-content { background-color: transparent; }
		<!--- Hub windows (eg. Bookings) list sections side by side; a clearer line marks where each one starts. --->
		table.adminHub td.border { border-top: 1px solid <cfif darkTheme>rgba(255,255,255,0.35)<cfelse>#b3b3b3</cfif> !important; }
		<!--- Some themes draw k-alt the same color as k-content (uniform, office365, highcontrast) or barely different, so the
		blocks would not show. A light tint over the theme's own color makes every other block visible in any theme. --->
		table.adminBlocks > tbody > tr > td.k-alt { background-image: linear-gradient(<cfif darkTheme>rgba(255,255,255,0.06), rgba(255,255,255,0.06)<cfelse>rgba(0,0,0,0.04), rgba(0,0,0,0.04)</cfif>); }
		<!--- The same blocks for a narrow column with labels above the fields (5.0, 2026-10-20: the scene editor's settings, the Themes
		window's Customize panel): div.adminDivBlock alternates k-content / k-alt, with the same line between its rows and between blocks. --->
		.adminDivBlock { padding: 6px 10px; }
		.adminDivBlock.k-alt { background-image: linear-gradient(<cfif darkTheme>rgba(255,255,255,0.06), rgba(255,255,255,0.06)<cfelse>rgba(0,0,0,0.04), rgba(0,0,0,0.04)</cfif>); }
		.adminDivBlock + .adminDivBlock { border-top: 1px solid <cfif darkTheme>rgba(255,255,255,0.2)<cfelse>#c8c8c8</cfif>; }
		.adminDivBlock > * + * { border-top: 1px solid <cfif darkTheme>rgba(255,255,255,0.2)<cfelse>#c8c8c8</cfif>; padding-top: 8px; margin-top: 8px; }
		.adminDivBlock:empty { display: none; }
		<!--- The same blocks on the public pages (2026-10-22, owner): lists in a post or page (booking types, products, member lists...)
		are div.galaxieBlocks holding div.galaxieBlock sections that alternate k-content / k-alt, with the admin's line between the items
		inside a block. Each block is its own card with rounded corners, like the admin home's cards (owner, same day). --->
		.galaxieBlocks { margin: 1em 0; }
		.galaxieBlock { padding: 12px 14px; border: 1px solid <cfif darkTheme>rgba(255,255,255,0.2)<cfelse>rgba(128,128,128,0.35)</cfif>; border-radius: 8px; }
		.galaxieBlock.k-alt { background-image: linear-gradient(<cfif darkTheme>rgba(255,255,255,0.06), rgba(255,255,255,0.06)<cfelse>rgba(0,0,0,0.04), rgba(0,0,0,0.04)</cfif>); }
		.galaxieBlock + .galaxieBlock { margin-top: 12px; }
		.galaxieBlock > * + * { border-top: 1px solid <cfif darkTheme>rgba(255,255,255,0.2)<cfelse>#c8c8c8</cfif>; padding-top: 10px; margin-top: 10px; }
		.galaxieBlock > :first-child { margin-top: 0; }
		<!--- Comment replies (2026-10-22, owner): indented under the comment they answer, with a line down the left, and a Reply link
		under every comment. --->
		td.galaxieCommentReply { padding-left: 52px !important; border-left: 3px solid <cfif darkTheme>rgba(255,255,255,0.2)<cfelse>#c8c8c8</cfif>; }
		<!--- The comment's footer (2026-11-16): reactions on the left, Reply on the right. Small round buttons in the theme's colors;
		the visitor's own choice uses the theme's primary color (k-primary). --->
		.galaxieCommentFooter { clear: both; display: flex; align-items: center; justify-content: space-between; gap: 10px; margin: 10px 0 2px 0; }
		/* Sliders (Blog Options' Default Image Quality, the Image Quality slider of the upload windows, the hero text sliders): the filled part and
		   the handle in the theme's primary (k-primary) color, like the primary buttons; some Kendo themes draw them grey on grey (owner, 2026-12-13). */
		.k-slider .k-slider-selection { background-color: #<cfoutput>#accentColor#</cfoutput> !important; background-image: none !important; }
		.k-slider .k-draghandle, .k-slider .k-draghandle:hover, .k-slider .k-draghandle.k-state-focused, .k-slider .k-draghandle.k-state-selected {
			background-color: #<cfoutput>#accentColor#</cfoutput> !important; background-image: none !important; border-color: <cfif darkTheme>rgba(255,255,255,0.85)<cfelse>#ffffff</cfif> !important;
			box-shadow: 0 0 0 1px #<cfoutput>#accentColor#</cfoutput>, 0 1px 3px rgba(0,0,0,0.35) !important; }
		.k-slider .k-slider-track { background-color: <cfif darkTheme>rgba(255,255,255,0.22)<cfelse>rgba(0,0,0,0.14)</cfif> !important; }
		/* Tiles of network choices with a checkbox (Blog Options > Sharing > Buttons, Post to social media > Send a post now): a thin border,
		   a plain background so every tile looks alike wherever it sits, and a picked one shaded only a little (owner, 2026-12-13: Threads looked
		   too dark beside the unpicked ones next to it). */
		.galaxieChoiceTiles { display: grid; grid-template-columns: repeat(auto-fill, minmax(170px, 1fr)); gap: 10px; margin: 2px 0 10px; }
		.galaxieChoiceTiles .shareNetworkTile { display: flex; align-items: center; gap: 8px; padding: 8px 10px; border-radius: 4px;
			border: 1px solid <cfif darkTheme>rgba(255,255,255,0.25)<cfelse>rgba(128,128,128,0.45)</cfif>; background-color: #<cfoutput>#contentBgColor#</cfoutput>; }
		.galaxieChoiceTiles .shareNetworkTile:has(input:checked) { background-image: linear-gradient(<cfif darkTheme>rgba(255,255,255,0.07), rgba(255,255,255,0.07)<cfelse>rgba(0,0,0,0.045), rgba(0,0,0,0.045)</cfif>); }
		.galaxieChoiceTiles .shareNetworkTile label { flex: 1; cursor: pointer; }
		.galaxieChoiceTiles .shareNetworkTile i.shareNetworkIcon { width: 18px; text-align: center; }
		/* Light alternating rows for a list of settings (2026-12-13, owner: "alternating rows"; Post to social media > Which posts go where): every
		   other row a little darker, or in a dark theme a little lighter, so the tint shows on any theme. */
		.galaxieAltRows > :nth-child(odd) { background-image: linear-gradient(<cfif darkTheme>rgba(255,255,255,0.06), rgba(255,255,255,0.06)<cfelse>rgba(0,0,0,0.04), rgba(0,0,0,0.04)</cfif>); }
		/* Share buttons (shareButtons.cfm): the hover color is the theme's primary (k-primary) color, made dark or light enough for its text like the date badge (2026-12-09, owner). */
		.galaxieShare { --galaxieShareHover: #<cfoutput>#readableAccentColor#</cfoutput>; --galaxieShareHoverText: #<cfoutput>#selectedTextColor#</cfoutput>; }
		/* The Follow pod (2026-12-13, pods/follow.cfm): the blog's profiles, round icons like the share buttons, or a list with their names.
		   In the header (topMenuHtml.cfm): round icons in each network's color at its right side, as on CfBlogs (2026-12-17), placed by the script in topMenu.cfm. */
		.galaxieFollow { --galaxieShareHover: #<cfoutput>#readableAccentColor#</cfoutput>; --galaxieShareHoverText: #<cfoutput>#selectedTextColor#</cfoutput>;
			display: flex; flex-wrap: wrap; gap: 8px; list-style: none; margin: 6px 0 12px; padding: 0; }
		.galaxieFollow .galaxieFollowLink { width: 40px; height: 40px; border-radius: 50%; display: inline-flex; align-items: center; justify-content: center;
			font-size: 17px; text-decoration: none; color: inherit; border: 1px solid <cfif darkTheme>rgba(255,255,255,0.3)<cfelse>rgba(128,128,128,0.45)</cfif>;
			transition: background-color .15s, color .15s, border-color .15s; }
		.galaxieFollow .galaxieFollowLink:hover, .galaxieFollow .galaxieFollowLink:focus-visible { background: var(--galaxieShareHover); color: var(--galaxieShareHoverText); border-color: transparent; }
		.galaxieFollow .galaxieFollowLink:focus-visible { outline: 2px solid currentColor; outline-offset: 2px; }
		.galaxieFollow.galaxieFollowNames { display: block; }
		.galaxieFollow.galaxieFollowNames li + li { margin-top: 6px; }
		.galaxieFollow.galaxieFollowNames .galaxieFollowLink { width: auto; height: auto; border: none; border-radius: 4px; justify-content: flex-start; gap: 10px; padding: 4px 6px; font-size: inherit; }
		.galaxieFollow.galaxieFollowNames .galaxieFollowLink i { width: 1.3em; text-align: center; font-size: 1.1em; }
		.galaxieFollow.galaxieFollowNames .galaxieFollowLink:hover span, .galaxieFollow.galaxieFollowNames .galaxieFollowLink:focus-visible span { text-decoration: none; }
		.galaxieHeaderEnd { position: relative; }
		.galaxieHeaderFollow { position: absolute; top: 0; right: <cfif stretchHeaderAcrossPage>max(14px, var(--contentPaddingPixelWidth))<cfelse>14px</cfif>; display: flex; gap: 4px; list-style: none; margin: 0; padding: 0; visibility: hidden; font-size: 20px; }
		.galaxieHeaderFollow a { display: flex; align-items: center; justify-content: center; box-sizing: border-box; width: 36px; height: 36px; border: 1px solid rgba(255,255,255,.3); border-radius: 50%; background-color: #333; color: #fff; text-decoration: none; transition: filter .15s; }
		.galaxieHeaderFollow a:hover, .galaxieHeaderFollow a:focus-visible { color: #fff; text-decoration: none; filter: brightness(.85); }
		.galaxieHeaderFollow a:focus-visible { outline: 2px solid #fff; outline-offset: 1px; }
		i.galaxieFollowMenuIcon { width: 1.3em; text-align: center; }
		.galaxieCommentReactions { display: inline-flex; align-items: center; gap: 4px; }
		.galaxieCommentReactions .galaxieReact { width: 28px; height: 28px; min-width: 0; padding: 0; border-radius: 50%; font-size: 13px; line-height: 1; }
		.galaxieCommentReactions .galaxieReactCount { min-width: 18px; margin-right: 8px; font-size: 13px; }
		.galaxieCommentFooter .galaxieCommentReplyLink { margin-left: auto; }
		/* Edit (2026-12-12): shown by galaxieCommentEdit.js; it sits on the right next to Reply. "edited" after a comment's date. */
		.galaxieCommentFooter .galaxieCommentEditLink { margin-left: auto; flex-shrink: 0; }
		.galaxieCommentFooter .galaxieCommentEditLink + .galaxieCommentReplyLink { margin-left: 0; }
		.galaxieCommentEdited { opacity: 0.75; font-style: italic; }
		<!--- Callouts in posts (2026-10-22, owner): a quote block with one of Kendo's k-notification-info / -success / -warning / -error
		classes (the editor's Styles > Callouts) keeps the theme's color as a faint wash and a strong left stripe, with the page's own
		text color instead of Kendo's white-on-color. --->
		blockquote.k-notification-info, blockquote.k-notification-success, blockquote.k-notification-warning, blockquote.k-notification-error {
			margin: 1em 0; padding: 10px 16px; border-width: 1px 1px 1px 5px; border-style: solid; border-radius: 4px; color: inherit !important;
			background-image: linear-gradient(<cfif darkTheme>rgba(0,0,0,.6), rgba(0,0,0,.6)<cfelse>rgba(255,255,255,.82), rgba(255,255,255,.82)</cfif>);
		}
		blockquote.k-notification-info > :first-child, blockquote.k-notification-success > :first-child, blockquote.k-notification-warning > :first-child, blockquote.k-notification-error > :first-child { margin-top: 0; }
		blockquote.k-notification-info > :last-child, blockquote.k-notification-success > :last-child, blockquote.k-notification-warning > :last-child, blockquote.k-notification-error > :last-child { margin-bottom: 0; }
		.galaxieBlock > :last-child { margin-bottom: 0; }
		<!--- Kendo before 2020 (eg. Kendo UI Professional 2019) hides input.k-checkbox and input.k-radio and draws the box on a
		label.k-checkbox-label / k-radio-label right after them. Galaxie's checkboxes and radios have no such label, so with an old
		Kendo they vanished. head.cfm adds galaxieLegacyKendoInputs to the html tag for those versions; show the browser's own
		control then, except where the old-style label is there to draw it. --->
		html.galaxieLegacyKendoInputs input.k-checkbox:not(:has(+ .k-checkbox-label)),
		html.galaxieLegacyKendoInputs input.k-radio:not(:has(+ .k-radio-label)) {
			opacity: 1 !important; position: static !important; width: auto !important; height: auto !important; overflow: visible !important;
			-webkit-appearance: auto !important; appearance: auto !important; margin: 0 4px 0 0 !important; vertical-align: middle;
		}
		<!--- Disabled fields look disabled in every theme (owner, 10-16): dimmed, with a not-allowed pointer, and so does the hint beside them. --->
		.k-window-content input.k-textbox:disabled, .k-window-content textarea.k-textbox:disabled, .k-window-content .k-textbox.k-state-disabled { opacity: 0.55; cursor: not-allowed; }
		.k-window-content .k-textbox:disabled + .k-form-hint { opacity: 0.55; }
		<!--- The Yes/No and message dialogs set a width 10px wider than their window, which drew a scrollbar along the bottom (2026-11-08). --->
		.k-window-content .k-ext-dialog-content { box-sizing: border-box; max-width: 100%; }
		h4.adminBlockHeading { margin: 4px 0; }
		table.adminBlocks .k-form-hint, table.k-content .k-form-hint { display: block; font-size: inherit; margin-top: 4px; }
		<!--- A short hint beside a small field stays on its line; anything longer gets its own row above the field. --->
		table.adminBlocks span.k-form-hint, table.k-content span.k-form-hint { display: inline; margin: 0 0 0 8px; }
		<!--- The "Sign in with your Windows account" link under Submit is a little smaller than the form, 14px (owner, 11-16). --->
		table.k-content .k-form-hint.windowsSignInHint { font-size: 14px; }
	<cfif session.isMobile>
		<!--- Mobile: one column. The fixed 20% label column (colgroup + table-layout: fixed) that lines labels up on a wide
		screen would squeeze everything into that narrow column here, so it's switched off and every cell takes the full width. --->
		table.adminBlocks { table-layout: auto !important; display: block; width: 100%; }
		table.adminBlocks > colgroup { display: none; }
		table.adminBlocks > tbody, table.adminBlocks > tbody > tr { display: block; width: 100%; }
		<!--- A row's old height attribute (eg. height="30px") is only a minimum on a table row, but becomes a fixed height once the row is a block,
		so long text spilled over the rows below it (Blog Options on an iPhone, 2026-10-17). Let each row grow with its text. --->
		table.adminBlocks > tbody > tr[height] { height: auto !important; }
		table.adminBlocks > tbody > tr > td { display: block; width: auto !important; text-align: left !important; }
		table.adminBlocks > tbody > tr.blockSpacer > td { height: 4px; }
		<!--- No window's tables run off a phone's screen: a table is never wider than its container, and a long word or web
		address in a cell wraps. --->
		.k-window-content table { max-width: 100%; }
		.k-window-content td { overflow-wrap: anywhere; }
		<!--- A dropdown showing long text (eg. a time zone name) won't shrink below that text, which pushed whole tables wider than
		the phone. Tables keep the screen's width, and the dropdown's text ends in "..." instead. --->
		.k-window-content table.k-content:not(.adminBlocks) { table-layout: fixed; width: 100%; }
		.k-window-content .k-dropdown { max-width: 100%; }
		.k-window-content .k-dropdown .k-input { min-width: 0; overflow: hidden; text-overflow: ellipsis; }
		.k-window-content .tox-tinymce { max-width: 100%; }
	</cfif>

		<!--- Divider styles to get around IE's goofyness. IE 8+ will not render elemetns that are larger than the default font size, so I am setting the font property to 0. Stupid.... --->
		.rowDivider{
			font-size: 0px;
			height: 1px; 
			background:#F00;
			border: solid 1px #F00;
			width: 100%;   
			overflow: hidden;
		}
		
		<!--- Kendo class over-rides --->
		td.k-alt {
			font-weight: normal !important;
		}
		
		<!--- For some odd reason, using width: 100% causes the month toolbar at the top of the calendar to be wider than the calendar widget. I tried 300 px, and that didn't look right either. Sticking with 90% for now. I am assuming that my display css is screwing things up here. --->
		.k-widget.k-calendar {
			width: 90%;
		}
		
		.k-widget.k-calendar .k-content tbody td {
			width: 90%;
		}

		<!--- Make the avatar round. I personally don't like squares, especially when I put some of the data into Kendo grids (in a later version). --->
		.avatar {
			border-radius: 50%;
			-moz-border-radius: 50%;
			-webkit-border-radius: 50%;
			<!--- Crop, never squeeze (2026-10-27, owner: his author picture looked skewed): a photo that isn't square was stretched to
			the avatar's square size. Kept a little above the middle, where a face usually is. --->
			object-fit: cover;
			object-position: 50% 30%;
		}
	<cfif isDefined("condensedGridView") and condensedGridView or (isDefined("postFound") and postFound and getPageMode() eq 'post')>
		<!--- --- Cards (displays popular and related posts) --- --->
		<!--- Handle the k-cards when in condensed mode (for the categories for example) --->
		.cards-container {
			display: flex;
			flex-wrap: wrap;
			justify-content: center;
		}
		
		.k-card-image {
			display: block;
			width: 100%;
			height: auto;
		<cfif not session.isMobile and not showSidebar>
			<!--- Desktop without the sidebar: a fixed 3:2 shape (the shape of the blog's own image crops) instead of the
			old fixed 150px height, which turned into a thin strip as the cards widened on wide windows. Capped at
			210px tall so very wide cards don't get huge images - beyond that the image is cropped, centered. --->
			aspect-ratio: 3 / 2;
			max-height: 210px;
			object-position: center;
		<cfelse>
			object-position: 0 100%;   /*positioned top left of the content box */
		</cfif>
			object-fit: cover;
			padding-bottom: 5px;
		}
		
		.k-card-media {
			display: block;
			width: 100%;
		<cfif not session.isMobile and showSidebar>
			height: 380px;
		<cfelse>
			height: auto;
		</cfif>
			object-fit: cover;
			object-position: 0 100%;   /*positioned top left of the content box */
			padding-bottom: 5px;
		}

		.k-card-deck {
			box-sizing: border-box;
			<cfif not showSidebar>
			<!--- 2026-10-03: tried two approaches before this one - justify-content:center (centers the whole
			row as a block, which un-aligns its left edge from the search/button row above it) and a
			calc(100% + 32px) !important width paired with the -16px/-16px bleed margins below (which worked
			numerically on cfblogs.org but produced a small, inconsistent left-vs-right gap here, likely
			sub-pixel rounding in how the bleed math interacts with this page's own layout). #blogContent
			itself (this element's ancestor) already has clean, equal 20px padding on every side - confirmed
			directly via devtools - so the simplest, most robust fix is to stop fighting bleed-margin math
			entirely: no negative margins, no extra padding of its own, just width:100% of its already-correctly
			-padded container. Scoped to the non-sidebar case - the sidebar/"Popular Posts" use of this same
			class is a fixed-width horizontal scroll strip, not a full-width row, and keeps its own margins/
			padding below untouched. --->
			width: 100% !important;
			margin-left: 0;
			margin-right: 0;
			padding-left: 0;
			padding-right: 0;
			<cfelse>
			margin-left: -16px;
			margin-right: -16px;
			padding-left: 16px;
			</cfif>
			<!--- padding: 16px 16px 16px; --->
			overflow-y: hidden;
			overflow-x: hidden;/* used to be auto, changed to remove scrollbars */
			<cfif showSidebar>/* We need to contstrain the height when used for the popular posts widget */
			min-height: 325px;
			</cfif>
		}

		<cfif not showSidebar>
		<!--- 2026-10-03: each .k-card has an inline width:31% (cardGridSection.cfm's cardGridCardWidth, 3 cards
		= 93%) but Kendo's own default flex:0 0 auto keeps it fixed there even once the deck-width fix above
		gives the deck its full real width to work with - without this, the cards would still leave the
		remaining ~7% (now correctly split since the deck itself isn't shifted, but still dead space) unused on
		the right. flex-grow:1 lets the cards stretch to fill it instead, so the row's right edge reaches the
		deck's true right edge, matching the search/button row on both sides. --->
		.k-card-deck > .k-card {
			flex-grow: 1;
		}
		/* A deck holding only one card (a lone card, or the last row of a grid, or both cards of a 2-card last row)
		must not stretch; keep it at its normal 31% width. Full 3-card rows keep the stretch above. */
		.k-card-deck > .k-card:only-child,
		.k-card-deck > .k-card:first-child:nth-last-child(2),
		.k-card-deck > .k-card:nth-child(2):last-child {
			flex-grow: 0;
		}
		/* ...but at the exact width a stretched card in a full row ends up with - a third of the row minus the two
		16px gaps - so a short last row lines up with the columns above it. At the plain 31% it was a little
		narrower (2026-10-09, the homepage's Featured Collections). Only for the standard 3-across 31% cards; the
		inline width needs !important to be overridden. */
		.k-card-deck > .k-card[style*="31%"]:only-child,
		.k-card-deck > .k-card[style*="31%"]:first-child:nth-last-child(2),
		.k-card-deck > .k-card[style*="31%"]:nth-child(2):last-child {
			width: calc((100% - 32px) / 3) !important;
			/* Include the card's 1px border in that width, or the row ends up 2px wider per card. */
			box-sizing: border-box;
		}
		</cfif>

		<!--- 2026-10-03: popularPosts.cfm's own deck (Popular Posts widget, Related Blogs widget) must always get
		the compact horizontal-scroll-strip styling above (the showSidebar-true branch), never the main post grid's
		full-width/flex-grow styling - it's inherently a fixed-width scroll strip, not a 3-column row. The two
		branches above key off showSidebar, a single page-wide flag (set once per request from the theme's
		breakpoint, same value for the whole page) that has nothing to do with which kind of deck this is. On a
		theme/page where showSidebar is false, that left this widget's deck getting the main grid's rules instead
		of its own - with a single related/popular post, flex-grow:1 stretched that one card edge-to-edge across
		the whole content width instead of leaving it at its normal card width. popularPosts.cfm's deck is the only
		.k-card-deck ever wrapped in .k-card-deck-scrollwrap, so that ancestor is used here as the discriminator
		instead of showSidebar - unconditional (no cfif), and it always wins over the rules above because 3
		chained classes out-specifies 1-2. --->
		<!--- 2026-10-03: was a fixed height: 325px. A card whose title/text runs long had nowhere to grow -
		the card was stretched to the deck's fixed height by flex's default align-items:stretch, so content
		below the fixed point (the Read More button) got pushed out of the visible card entirely instead of
		the card just growing taller. min-height keeps every card in the row the same height in the common
		case (flex stretch still applies) while letting the whole row grow taller together when one card
		actually needs it. --->
		.k-card-deck-scrollwrap .k-card-deck {
			width: auto !important;
			margin-left: -16px;
			margin-right: -16px;
			padding-left: 16px;
			min-height: 325px;
		}

		.k-card-deck-scrollwrap .k-card-deck > .k-card {
			flex-grow: 0;
		}

		<!--- Used for the cards in the k-card-deck scroll container when using the sidebar (for example popular posts). This class should replace the k-card-media class to get the media to fit into the small card. --->
		.k-card-scroll-image {
			display: block;
			width: 100%;
			height: auto;
			<!--- Same shape as .k-card-image above: 3:2 (the shape of the blog's own image crops), at most 210px tall,
			cropped from the center. Was a fixed 150px height, which turned into a thin strip on the wider cards
			(Related Pages/Related Blogs/Popular Posts). Card carousels in this strip use the same box - see
			Renderer.cfc's .swiperCard. --->
			aspect-ratio: 3 / 2;
			max-height: 210px;
			object-fit: cover;
			object-position: center;
			padding-bottom: 5px;
		}

		<!--- Video cards put this same class on the galaxiePlayer.cfm <iframe> (Renderer.cfc's
		renderEnclosureVideoPreview). An uploaded video now fills and crops the 3:2 box above itself (galaxiePlayer.cfm's
		kcard styles, 2026-10-09), so it lines up with the picture cards. A YouTube or Vimeo player can't be cropped -
		it fits the video to the frame's width - so those frames (k-card-video-embed) stay 16:9, the shape of nearly
		every video. --->
		iframe.k-card-scroll-image.k-card-video-embed,
		iframe.k-card-image.k-card-video-embed {
			aspect-ratio: 16 / 9;
			max-height: none;
		}

		<!--- A post's Table of Contents (TinyMCE's .mce-toc, turned into a Kendo PanelBar by blogJsContent.cfm). Its
		links were plain ~21px lines stacked with no gap, which Lighthouse's accessibility check flags as touch targets
		too small and too close together (WCAG 2.5.8 asks for 24px). A little vertical padding makes each one at least
		24px tall without changing the text. 2026-10-09. --->
		.mce-toc .k-panelbar .k-group .k-link {
			min-height: 24px;
			padding-top: 3px;
			padding-bottom: 3px;
			box-sizing: border-box;
		}

		<!--- A list in a post where an item is just a link, like a See Also list. Each link was a plain ~19px line
		with no gap, so Lighthouse flagged them as touch targets too small and too close together (WCAG 2.5.8 asks for
		24px). Making the link at least 24px tall fixes it without changing the text. Links inside a sentence are not
		flagged and are left alone. The TOC above has its own rule. 2026-12-07. --->
		.postContent li > a:only-child:not(.k-link) {
			display: inline-block;
			min-height: 24px;
			padding-top: 2px;
			padding-bottom: 2px;
			box-sizing: border-box;
		}
		
		.k-card-action {
			<!--- Witthout this declaration, the button can be quite tall if there are other k-cards in the same row with different dimensions --->
			max-height: 40px;
		}
		
		.blog-content {
			white-space: pre-wrap !important;
			word-break: break-word !important;
		}
	</cfif>
				
	<cfif pageTypeId gt 1><!--- Used on admin and custom page types --->	
		<!--- --- Content Classes for Custom Pages --- --->
		#contentDiv {
			<!--- Note: opacity and transform will set this block to behave like a z-index:0 on mobile devices, so we need to set a position and a z-index here to make the fixedNavHeader menu float above this layer --->
			position: relative;
			z-index: 0;
		<cfif session.isMobile>
			<!--- Opacity for iOs --->
			opacity: <cfoutput>#siteOpacityCss#</cfoutput>;
			visibility: visible;
		<cfelse>
			<!--- Apply a min width of 600 pixels. We are making an assumption that the minimum display resolution will be 800 pixels and apply the 200 pixels to the outer container. --->
			min-width: 600px;
		</cfif>
			<!--- Don't supply the width --->
			<!--- Subtle drop shadow on the header banner that stretches across the page. --->
			box-shadow: 0 4px 8px 0 rgba(0, 0, 0, 0.2), 0 6px 20px 0 rgba(0, 0, 0, 0.19);
			<!--- Center it --->
			left: calc(-50vw + 50vw);
			right: calc(-50vw + 50vw);
			margin-left: auto;
			margin-right: auto;
			border: 1px solid #e2e2e2;
			border-radius: 3px;
		}
		
		#contentInnerContainer {
			<!--- Apply padding to all of the elements. --->
			margin-top: <cfif session.isMobile>10<cfelse>20</cfif>px; 
			margin-left: <cfif session.isMobile>10<cfelse>20</cfif>px; 
			margin-right: <cfif session.isMobile>10<cfelse>20</cfif>px;
			margin-bottom: <cfif session.isMobile>10<cfelse>20</cfif>px; 
			padding: <cfif session.isMobile>10<cfelse>20</cfif>px; 
			<!--- background-color: whitesmoke; --->
			display: block;
			border: 1px solid #e2e2e2;
			border-radius: 3px;
		}
		
		<!--- Title bar for the footer --->
		#contentInnerContainer h4 {
			font-size: 1em;
			padding-top: 0px;
			padding-right: 0px;
			padding-bottom: 10px;
			padding-left: 0px;
			border-bottom: 1px solid #e2e2e2;
			text-align: left;
		}

		<!--- Footer main content --->
		##contentInnerContainer p {
			padding-top: 10px;
			padding-right: 0px;
			padding-bottom: 0px;
			padding-left: 0px;
		}
		
		<!--- Center the logo --->
		##contentInnerContainer img {
			display: block;
  			margin-left: auto;
  			margin-right: auto;
		}
		
		<!--- Center the logo --->
		##contentInnerContainer a {
			<!--- color: whitesmoke; --->
		}		
	</cfif><!---<cfif pageTypeId eq 8>--->			
				
		<!--- --- Footer Classes --- --->
		#footerDiv {
			<!--- Note: opacity and transform will set this block to behave like a z-index:0 on mobile devices, so we need to set a position and a z-index here to make the fixedNavHeader menu float above this layer --->
			position: relative;
			z-index: 0;
		<cfif session.isMobile>
			<!--- Opacity for iOs --->
			opacity: <cfoutput>#siteOpacityCss#</cfoutput>;
			visibility: visible;
		<cfelse>
			<!--- Apply a min width of 600 pixels. We are making an assumption that the minimum display resolution will be 800 pixels and apply the 200 pixels to the outer container. --->
			min-width: 600px;
		</cfif>
			width: var(--contentWidth);
			<!--- Subtle drop shadow on the header banner that stretches across the page. --->
			box-shadow: 0 4px 8px 0 rgba(0, 0, 0, 0.2), 0 6px 20px 0 rgba(0, 0, 0, 0.19);
			<!--- Center it --->
			left: calc(-50vw + 50vw);
			right: calc(-50vw + 50vw);
			margin-left: auto;
			margin-right: auto;
			border: 1px solid #e2e2e2;
			border-radius: 3px;
		}
		
		#footerInnerContainer {
			<!--- Apply padding to all of the elements. --->
			margin-top: <cfif session.isMobile>10<cfelse>20</cfif>px; 
			margin-left: <cfif session.isMobile>10<cfelse>20</cfif>px; 
			margin-right: <cfif session.isMobile>10<cfelse>20</cfif>px;
			margin-bottom: <cfif session.isMobile>10<cfelse>20</cfif>px; 
			padding: <cfif session.isMobile>10<cfelse>20</cfif>px; 
			<!--- background-color: whitesmoke; --->
			display: block;
			border: 1px solid #e2e2e2;
			border-radius: 3px;
		}
		
		<!--- Title bar for the footer --->
		#footerInnerContainer h4 {
			font-size: 1em;
			padding-top: 0px;
			padding-right: 0px;
			padding-bottom: 10px;
			padding-left: 0px;
			border-bottom: 1px solid #e2e2e2;
			text-align: left;
		}

		<!--- Footer main content --->
		#footerInnerContainer p {
			padding-top: 10px;
			padding-right: 0px;
			padding-bottom: 0px;
			padding-left: 0px;
		}
		
		<!--- Center the logo --->
		#footerInnerContainer img {
			display: block;
  			margin-left: auto;
  			margin-right: auto;
		}
		<!--- The footer logo (2026-10-21): up to 300 pixels wide, never wider than the screen. --->
		#footerInnerContainer img.siteFooterLogo {
			max-width: min(300px, 100%);
			height: auto;
		}
		<!--- A logo mark in the footer (2026-10-26, owner): twice its 48 pixel header size. Change the height here to resize it. --->
		#footerInnerContainer img.siteFooterLogo.siteFooterMark {
			height: 96px;
			width: auto;
		}
		
		<!--- Center the logo --->
		#footerInnerContainer a {
			<!--- color: whitesmoke; --->
		}
				
		<!--- Breadcrumb and stepper classes --->
		<!--- --- xnugget info --- --->
		.cd-nugget-info {
		  text-align: center;
		  position: absolute;
		  width: 100%;
		  height: 40px;
		  line-height: 40px;
		  top: 0;
		  left: 0;
		}
		.cd-nugget-info a {
		  position: relative;
		  font-size: 14px;
		  color: #<cfoutput>#accentColor#</cfoutput>;
		  -webkit-transition: all 0.2s;
		  -moz-transition: all 0.2s;
		  transition: all 0.2s;
		}
		.no-touch .cd-nugget-info a:hover {
		  opacity: .8;
		}
		.cd-nugget-info span {
		  vertical-align: middle;
		  display: inline-block;
		}
		.cd-nugget-info span svg {
		  display: block;
		}
		.cd-nugget-info .cd-nugget-info-arrow {
		  fill: #<cfoutput>#accentColor#</cfoutput>;
		}
		<!--- --- Basic Breadcrumb Styles --- --->
		.cd-breadcrumb, .cd-multi-steps {
		  max-width: 768px;
		  padding: 0.5em 1em;
		  margin: 1em auto;
		  background-color: #<cfoutput>#alternateBgColor#</cfoutput>;
		  border-radius: .25em;
		}
		.cd-breadcrumb::after, .cd-multi-steps::after {
		  clear: both;
		  content: "";
		  display: table;
		}
		.cd-breadcrumb li, .cd-multi-steps li {
		  display: inline-block;
		  float: left;
		  margin: 0.5em 0;
		}
		.cd-breadcrumb li::after, .cd-multi-steps li::after {
		  <!--- this is the separator between items --->
		  display: inline-block;
		  content: '\00bb';
		  margin: 0 .6em;
		  color: #<cfoutput>#selectedTextColor#</cfoutput>;
		}
		.cd-breadcrumb li:last-of-type::after, .cd-multi-steps li:last-of-type::after {
		  <!--- hide separator after the last item --->
		  display: none;
		}
		.cd-breadcrumb li > *, .cd-multi-steps li > * {
		  <!--- single step --->
		  display: inline-block;
		  font-size: 1.4rem;
		  color: #<cfoutput>#selectedTextColor#</cfoutput>; /*#2c3f4c*/
		}
		.cd-breadcrumb li.current > *, .cd-multi-steps li.current > * {
		  <!--- selected step --->
		  color: #<cfoutput>#selectedTextColor#</cfoutput>;
		}
		.no-touch .cd-breadcrumb a:hover, .no-touch .cd-multi-steps a:hover {
		  <!--- steps already visited --->
		  color: #<cfoutput>#accentColor#</cfoutput>;
		}
		.cd-breadcrumb.custom-separator li::after, .cd-multi-steps.custom-separator li::after {
		  <!--- replace the default separator with a custom icon --->
		  content: '';
		  height: 16px;
		  width: 16px;
		  background: url(<cfoutput>#customSeparater#</cfoutput>) no-repeat center center;
		  vertical-align: middle;
		}
		.cd-breadcrumb.custom-icons li > *::before, .cd-multi-steps.custom-icons li > *::before {
		  <!--- add a custom icon before each item --->
		  content: '';
		  display: inline-block;
		  height: 20px;
		  width: 20px;
		  margin-right: .4em;
		  margin-top: -2px;
		  background: url(<cfoutput>#customIcon#</cfoutput>) no-repeat 0 0;
		  vertical-align: middle;
		}
		.cd-breadcrumb.custom-icons li:not(.current):nth-of-type(2) > *::before, .cd-multi-steps.custom-icons li:not(.current):nth-of-type(2) > *::before {
		  <!--- change custom icon using image sprites --->
		  background-position: -20px 0;
		}
		.cd-breadcrumb.custom-icons li:not(.current):nth-of-type(3) > *::before, .cd-multi-steps.custom-icons li:not(.current):nth-of-type(3) > *::before {
		  background-position: -40px 0;
		}
		.cd-breadcrumb.custom-icons li:not(.current):nth-of-type(4) > *::before, .cd-multi-steps.custom-icons li:not(.current):nth-of-type(4) > *::before {
		  background-position: -60px 0;
		}
		.cd-breadcrumb.custom-icons li.current:first-of-type > *::before, .cd-multi-steps.custom-icons li.current:first-of-type > *::before {
		  <!--- change custom icon for the current item --->
		  background-position: 0 -20px;
		}
		.cd-breadcrumb.custom-icons li.current:nth-of-type(2) > *::before, .cd-multi-steps.custom-icons li.current:nth-of-type(2) > *::before {
		  background-position: -20px -20px;
		}
		.cd-breadcrumb.custom-icons li.current:nth-of-type(3) > *::before, .cd-multi-steps.custom-icons li.current:nth-of-type(3) > *::before {
		  background-position: -40px -20px;
		}
		.cd-breadcrumb.custom-icons li.current:nth-of-type(4) > *::before, .cd-multi-steps.custom-icons li.current:nth-of-type(4) > *::before {
		  background-position: -60px -20px;
		}
		@media only screen and (min-width: 768px) {
		  .cd-breadcrumb, .cd-multi-steps {
			padding: 0 1.2em;
		  }
		  .cd-breadcrumb li, .cd-multi-steps li {
			margin: 1.2em 0;
		  }
		  .cd-breadcrumb li::after, .cd-multi-steps li::after {
			margin: 0 1em;
		  }
		  .cd-breadcrumb li > *, .cd-multi-steps li > * {
			font-size: 1.6rem;
		  }
		}
		<!--- --- Triangle breadcrumb --- --->
		@media only screen and (min-width: 768px) {
		  .cd-breadcrumb.triangle {
			<!--- reset basic style --->
			background-color: transparent;
			padding: 0;
			margin: 0;
			font-size: 20%;
		  }
		  .cd-breadcrumb.triangle li {
			position: relative;
			padding: 0;
			margin: 0px 4px 0px 0;
		  }
		  .cd-breadcrumb.triangle li:last-of-type {
			margin-right: 0;
		  }
		  .cd-breadcrumb.triangle li > * {
			position: relative;
			<!--- This creates the arrow, oroginal padding: 1em .8em 1em 2.5em; --->
			padding: 1em .8em 1em 2.5em;
			margin: 0;
			color: #<cfoutput>#textColor#</cfoutput>;
			background-color: #<cfoutput>#alternateBgColor#</cfoutput>;
			<!--- the border color is used to style its ::after pseudo-element --->
			border-color: #<cfoutput>#alternateBgColor#</cfoutput>;
			font-size: <cfoutput>#breadCrumbTrianagleHeight#</cfoutput>!important;
		  }
		  .cd-breadcrumb.triangle li.current > * {
			<!--- selected step --->
			color: #<cfoutput>#selectedTextColor#</cfoutput>;/*Text color on the selected item */
			background-color: #<cfoutput>#readableAccentColor#</cfoutput>;
			border-color: #<cfoutput>#readableAccentColor#</cfoutput>;
			<cfoutput>#breadCrumbTrianagleHeight#</cfoutput>!important;
		  }
		  .cd-breadcrumb.triangle li:first-of-type > * {
			padding-left: 1.6em;
			border-radius: .25em 0 0 .25em;
		  }
		  .cd-breadcrumb.triangle li:last-of-type > * {
			padding-right: 1.6em;
			border-radius: 0 .25em .25em 0;
		  }
		  .no-touch .cd-breadcrumb.triangle a:hover {
			<!--- steps already visited --->
			color: #<cfoutput>#selectedTextColor#</cfoutput>;/*ffffff*/
			background-color: #<cfoutput>#readableAccentColor#</cfoutput>;/*2c3f4c;*/
			border-color: #<cfoutput>#readableAccentColor#</cfoutput>;/*2c3f4c;*/
		  }
		  .cd-breadcrumb.triangle li::after, .cd-breadcrumb.triangle li > *::after {
			<!--- li > *::after is the colored triangle after each item li::after is the white separator between two items --->
			content: '';
			position: absolute;
			top: 0;
			left: 100%;
			content: '';
			height: 0;
			width: 0;
			<!--- 48px is the height of the <a> element --->
			border: 24px solid transparent;
			border-right-width: 0;
			border-left-width: 20px;
		  }
		  .cd-breadcrumb.triangle li::after {
			<!--- this is the white separator between two items --->
			z-index: 1;
			-webkit-transform: translateX(4px);
			-moz-transform: translateX(4px);
			-ms-transform: translateX(4px);
			-o-transform: translateX(4px);
			transform: translateX(4px);
			border-left-color: #ffffff;
			<!--- reset style --->
			margin: 0;
		  }
		  .cd-breadcrumb.triangle li > *::after {
			<!--- this is the colored triangle after each element --->
			z-index: 2;
			border-left-color: inherit;
		  }
		  .cd-breadcrumb.triangle li:last-of-type::after, .cd-breadcrumb.triangle li:last-of-type > *::after {
			<!--- hide the triangle after the last step --->
			display: none;
		  }
		  .cd-breadcrumb.triangle.custom-separator li::after {
			<!--- reset style --->
			background-image: none;
		  }
		  .cd-breadcrumb.triangle.custom-icons li::after, .cd-breadcrumb.triangle.custom-icons li > *::after {
			<!--- 50px is the height of the <a> element --->
			border-top-width: 25px;
			border-bottom-width: 25px;
		  }

		  @-moz-document url-prefix() {
				.cd-breadcrumb.triangle li::after,
				.cd-breadcrumb.triangle li > *::after {
					<!--- fix a bug on Firefix - tooth edge on css triangle --->
					border-left-style: dashed;
			}
		}
		<!--- --- Custom icons hover effects - breadcrumb and multi-steps --- --->
		@media only screen and (min-width: 768px) {
		  .no-touch .cd-breadcrumb.triangle.custom-icons li:first-of-type a:hover::before, .cd-breadcrumb.triangle.custom-icons li.current:first-of-type em::before, .no-touch .cd-multi-steps.text-center.custom-icons li:first-of-type a:hover::before, .cd-multi-steps.text-center.custom-icons li.current:first-of-type em::before {
			<!--- change custom icon using image sprites - hover effect or current item --->
			background-position: 0 -40px;
		  }
		  .no-touch .cd-breadcrumb.triangle.custom-icons li:nth-of-type(2) a:hover::before, .cd-breadcrumb.triangle.custom-icons li.current:nth-of-type(2) em::before, .no-touch .cd-multi-steps.text-center.custom-icons li:nth-of-type(2) a:hover::before, .cd-multi-steps.text-center.custom-icons li.current:nth-of-type(2) em::before {
			background-position: -20px -40px;
		  }
		  .no-touch .cd-breadcrumb.triangle.custom-icons li:nth-of-type(3) a:hover::before, .cd-breadcrumb.triangle.custom-icons li.current:nth-of-type(3) em::before, .no-touch .cd-multi-steps.text-center.custom-icons li:nth-of-type(3) a:hover::before, .cd-multi-steps.text-center.custom-icons li.current:nth-of-type(3) em::before {
			background-position: -40px -40px;
		  }
		  .no-touch .cd-breadcrumb.triangle.custom-icons li:nth-of-type(4) a:hover::before, .cd-breadcrumb.triangle.custom-icons li.current:nth-of-type(4) em::before, .no-touch .cd-multi-steps.text-center.custom-icons li:nth-of-type(4) a:hover::before, .cd-multi-steps.text-center.custom-icons li.current:nth-of-type(4) em::before {
			background-position: -60px -40px;
		  }
		}
		<!--- --- Multi steps indicator --- --->
		@media only screen and (min-width: 768px) {
		  .cd-multi-steps {
			<!--- reset style --->
			background-color: transparent;
			padding: 0;
			text-align: center;
		  }

		  .cd-multi-steps li {
			position: relative;
			float: none;
			margin: 0.4em 40px 0.4em 0;
		  }
		  .cd-multi-steps li:last-of-type {
			margin-right: 0;
		  }
		  .cd-multi-steps li::after {
			<!--- this is the line connecting 2 adjacent items --->
			position: absolute;
			content: '';
			height: 4px;
			background: #<cfoutput>#alternateBgColor#</cfoutput>;
			<!--- reset style --->
			margin: 0;
		  }
		  .cd-multi-steps li.visited::after {
			background-color: #<cfoutput>#accentColor#</cfoutput>;
		  }
		  .cd-multi-steps li > *, .cd-multi-steps li.current > * {
			position: relative;
			color: #<cfoutput>#accentColor#</cfoutput>/*2c3f4c*/
		  }

		  .cd-multi-steps.custom-separator li::after {
			<!--- reset style --->
			height: 4px;
			background: #<cfoutput>#alternateBgColor#</cfoutput>;
		  }

		  .cd-multi-steps.text-center li::after {
			width: 100%;
			top: 50%;
			left: 100%;
			-webkit-transform: translateY(-50%) translateX(-1px);
			-moz-transform: translateY(-50%) translateX(-1px);
			-ms-transform: translateY(-50%) translateX(-1px);
			-o-transform: translateY(-50%) translateX(-1px);
			transform: translateY(-50%) translateX(-1px);
		  }
		  .cd-multi-steps.text-center li > * {
			z-index: 1;
			padding: .6em 1em;
			border-radius: .25em;
			background-color: #<cfoutput>#alternateBgColor#</cfoutput>;
		  }
		  .no-touch .cd-multi-steps.text-center a:hover {
			background-color: #<cfoutput>#accentColor#</cfoutput>/*2c3f4c*/
		  }
		  .cd-multi-steps.text-center li.current > *, .cd-multi-steps.text-center li.visited > * {
			color: #ffffff;
			background-color: #<cfoutput>#accentColor#</cfoutput>;
		  }
		  .cd-multi-steps.text-center.custom-icons li.visited a::before {
			<!--- change the custom icon for the visited item - check icon --->
			background-position: 0 -60px;
		  }

		  .cd-multi-steps.text-top li, .cd-multi-steps.text-bottom li {
			width: 80px;
			text-align: center;
		  }
		  .cd-multi-steps.text-top li::after, .cd-multi-steps.text-bottom li::after {
			<!--- this is the line connecting 2 adjacent items --->
			position: absolute;
			left: 50%;
			<!--- 40px is the <li> right margin value --->
			width: calc(100% + 40px);
		  }
		  .cd-multi-steps.text-top li > *::before, .cd-multi-steps.text-bottom li > *::before {
			<!--- this is the spot indicator --->
			content: '';
			position: absolute;
			z-index: 1;
			left: 50%;
			right: auto;
			-webkit-transform: translateX(-50%);
			-moz-transform: translateX(-50%);
			-ms-transform: translateX(-50%);
			-o-transform: translateX(-50%);
			transform: translateX(-50%);
			height: 12px;
			width: 12px;
			border-radius: 50%;
			background-color: #<cfoutput>#alternateBgColor#</cfoutput>;
		  }
		  .cd-multi-steps.text-top li.visited > *::before,
		  .cd-multi-steps.text-top li.current > *::before, .cd-multi-steps.text-bottom li.visited > *::before,
		  .cd-multi-steps.text-bottom li.current > *::before {
			background-color: #<cfoutput>#accentColor#</cfoutput>;
		  }
		  .no-touch .cd-multi-steps.text-top a:hover, .no-touch .cd-multi-steps.text-bottom a:hover {
			color: #<cfoutput>#accentColor#</cfoutput>;
		  }
		  .no-touch .cd-multi-steps.text-top a:hover::before, .no-touch .cd-multi-steps.text-bottom a:hover::before {
			box-shadow: 0 0 0 3px rgba(150, 192, 61, 0.3);
		  }

		  .cd-multi-steps.text-top li::after {
			<!--- this is the line connecting 2 adjacent items --->
			bottom: 4px;
		  }
		  .cd-multi-steps.text-top li > * {
			padding-bottom: 10px;
		  }
		  .cd-multi-steps.text-top li > *::before {
			<!--- this is the spot indicator --->
			bottom: 0;
		  }

		  .cd-multi-steps.text-bottom li::after {
			<!--- this is the line connecting 2 adjacent items --->
			top: 3px;
		  }
		  .cd-multi-steps.text-bottom li > * {
			padding-top: 10px;
		  }
		  .cd-multi-steps.text-bottom li > *::before {
			<!--- this is the spot indicator --->
			top: 0;
		  }
		}
		<!--- --- Add a counter to the multi-steps indicator --- --->
		.cd-multi-steps.count li {
		  counter-increment: steps;
		}

		.cd-multi-steps.count li > *::before {
		  content: counter(steps) " - ";
		}

		@media only screen and (min-width: 768px) {
		  .cd-multi-steps.text-top.count li > *::before,
		  .cd-multi-steps.text-bottom.count li > *::before {
			<!--- this is the spot indicator --->
			content: counter(steps);
			height: 26px;
			width: 26px;
			line-height: 26px;
			font-size: 1.4rem;
			color: #ffffff;
		  }

		  .cd-multi-steps.text-top.count li:not(.current) em::before,
		  .cd-multi-steps.text-bottom.count li:not(.current) em::before {
			<!--- steps not visited yet - counter color --->
			color: #<cfoutput>#accentColor#</cfoutput>/*2c3f4c*/
		  }

		  .cd-multi-steps.text-top.count li::after {
			bottom: 11px;
		  }

		  .cd-multi-steps.text-top.count li > * {
			padding-bottom: 24px;
		  }

		  .cd-multi-steps.text-bottom.count li::after {
			top: 11px;
		  }

		  .cd-multi-steps.text-bottom.count li > * {
			padding-top: 24px;
		  }
		}
		
		<!--- --- Dialogs --- --->
		<!--- Hide scrollbar for Chrome, Safari and Opera --->
		#extAlertDialog::-webkit-scrollbar {
		  display: none;
		}

		<!--- Hide scrollbar for IE, Edge and Firefox --->
		#extAlertDialog {
		  -ms-overflow-style: none;  /* IE and Edge */
		  scrollbar-width: none;  /* Firefox */
		}
		
		<!--- Hide scrollbar for Chrome, Safari and Opera --->
		#extOkCancelDialog::-webkit-scrollbar {
		  display: none;
		}

		<!--- Hide scrollbar for IE, Edge and Firefox --->
		#extOkCancelDialog {
		  -ms-overflow-style: none;  /* IE and Edge */
		  scrollbar-width: none;  /* Firefox */
		}
		
		<!--- Hide scrollbar for Chrome, Safari and Opera --->
		#yesNoDialog::-webkit-scrollbar {
		  display: none;
		}

		<!--- Hide scrollbar for IE, Edge and Firefox --->
		#yesNoDialog {
		  -ms-overflow-style: none;  /* IE and Edge */
		  scrollbar-width: none;  /* Firefox */
		}
		
		<!--- --- Utility Classes --- --->
		applyPadding { 
			padding: <cfif session.isMobile>10<cfelse>20</cfif>px !important;
		} 
		
		.wide {
			min-width: 100% !important;
		}
		
		<!--- The constrainer table will constrain one or many different div's and spans to a certain size. It is handy to use when you are trying to contain the size of elements created by an older libary that does not use responsive design. --->
		.constrainerTable {
			<!--- The parent element (this table) should be positioned relatively. --->
			position: relative;
			<!--- Now that the parent element has a width setting, make sure that the width does not ever exceed this --->
			max-width: 100%;
		}	
		
		<!--- Helper function to the constrainerTable to break the text when it exceeds the table dimensions --->
		.constrainerTable .constrainContent {
			<!--- Use the root width var --->
			width: var(--contentWidth);
			max-width: 100%
		}
		
		.constrainerTable th {
			max-width: var(--contentWidth);
		}
		
		.constrainerTable td {
			word-break: break-word;
		}
		
		<!--- code to make sure that a horizontal scroll bar does not appear in prism's code widget --->
		code[class*="language-"], pre[class*="language-"] {
			white-space: pre-wrap !important;
			word-break: break-word !important;
		}
		
		.spacer {
			display: inline-block;
			width: 100%;
		}
		
		<!--- Used to force a cell to only use the space that is necessary to fit its content --->
		td.fitwidth {
			width: 1%;
			white-space: nowrap;
		}
		
		<!--- Remove the padding of the li elements when using the disqus recent comments widget. --->
		#removeUlPadding ul  {
			padding: 0;
			list-style-type: none;
		}
		
		<!--- --- Fancybox --- --->
		.glightbox img {
			border: 1px solid #808080; /* Gray border */
			border-radius: 3px;  /* Rounded border */
			padding: 5px; 
		}

		<!--- Add a hover effect (blue shadow) --->
		.glightbox img:hover {
		  	box-shadow: 0 0 2px 1px rgba(0, 140, 186, 0.5);
			opacity: .82;
		}
		
		<!--- --- Kendo FX --- --->
		 #fxZoom {
			left: 0px;
            position: relative;
            -webkit-transform: translateZ(0);
			width: 500px;
            height: 250px;
        }

        #fxZoom img {
			<!--- Force the image to 50% --->
			-moz-transform:scale(0.5);
    		-webkit-transform:scale(0.5);
    		transform:scale(0.5);
        }
		
		<!--- FancyBox Thumnails --->
		.thumbnail {
			position: relative;
			<cfif darkTheme>/* Darken the image for dark themes */
			filter: brightness(90%);</cfif>
			width: <cfif session.isMobile>100<cfelse>225</cfif>px;
			height: <cfif session.isMobile>100<cfelse>128</cfif>px;
			padding: 5px;
			padding-top: 5px;
			padding-left: 5px;
			padding-right: 5px;
			padding-bottom: 5px;
			box-shadow: 0 2px 4px 0 rgba(0, 0, 0, 0.2), 0 4px 8px 0 rgba(0, 0, 0, 0.19);
			overflow: hidden;
		}
		
		.thumbnail img {
			position: absolute;
			left: 50%;
			top: 50%;
			height: 100%;
			width: auto;
			-webkit-transform: translate(-50%,-50%);
			  -ms-transform: translate(-50%,-50%);
				  transform: translate(-50%,-50%);
		}
		
		.thumbnail img.portrait {
		  width: 100%;
		  height: auto;
		}
		
		<!--- See https://aaronparecki.com/2016/08/13/4/css-thumbnails --->
		.squareThumbnail {
			<!--- set the desired width/height and margin here --->
			width: 128px;
			height: 128px;
			<cfif darkTheme>/* Darken the image for dark themes */
			filter: brightness(90%);</cfif>
			margin-right: 1px;
			position: relative;
			overflow: hidden;
			display: inline-block;
		}
		
		.squareThumbnail img {
			position: absolute;
			left: 50%;
			top: 50%;
			height: 100%;
			width: auto;
			-webkit-transform: translate(-50%,-50%);
			  -ms-transform: translate(-50%,-50%);
				  transform: translate(-50%,-50%);
		}
		.squareThumbnail img.portrait {
			width: 100%;
			height: auto;
		}
		
		<!--- --- Kendo Theme Color Properties --- --->
		.kendo-accent-color {background-color: #<cfoutput>#accentColor#</cfoutput>; }
		.kendo-base-color {background-color: #<cfoutput>#baseColor#</cfoutput>; }
		.kendo-header-bg-color {background-color: #<cfoutput>#headerBgColor#</cfoutput>; }
		.kendo-header-text-color {background-color: #<cfoutput>#headerTextColor#</cfoutput>; }
		.kendo-hover-bg-color {background-color: #<cfoutput>#hoverBgColor#</cfoutput>; }
		.kendo-text-color {color: #<cfoutput>#textColor#</cfoutput>; }
		.kendo-selected-text-color {color: #<cfoutput>#selectedTextColor#</cfoutput>; }
		.kendo-content-bg-color {background-color: #<cfoutput>#contentBgColor#</cfoutput>; }
		.kendo-alternate-bg-color {background-color: #<cfoutput>#alternateBgColor#</cfoutput>; }
		.kendo-error-color {background-color: #<cfoutput>#errorColor#</cfoutput>; }
		.kendo-warning-color {background-color: #<cfoutput>#warningColor#</cfoutput>; }
		.kendo-success-color {background-color: #<cfoutput>#successColor#</cfoutput>; }
		.kendo-info-color {background-color: #<cfoutput>#infoColor#</cfoutput>; }
	<cfif len(headerSolidColor)>
		<!--- A solid header color (5.0, 2026-10-25): only for a theme set to it in the Themes window (pageSettings.cfm), laid over the
		header and menu picture rules above. The menu in the header is see-through so the header color shows behind it; the bar that
		appears on scrolling down (#fixedNavMenu, otherwise Kendo's own menu color) takes the header color and the site name color. --->
		.headerBackground, #fixedNavHeader, #fixedNavMenu.k-menu {
			background: <cfoutput>#headerSolidColor#</cfoutput> none !important;
		}
		#fixedNavMenu.k-menu > .k-item > .k-link {
			color: <cfoutput>#blogNameTextColor#</cfoutput> !important;
		}
		#topMenu, #topMenuPreview, .topMenu.k-menu,
		.topMenu.k-menu > .k-item, .topMenu.k-menu > .k-item > .k-link, #fixedNavMenu.k-menu > .k-item {
			background-color: transparent !important;
			background-image: none !important;
		}
		.topMenu.k-menu > .k-item.k-state-hover, .topMenu.k-menu > .k-item.k-state-border-down,
		#fixedNavMenu.k-menu > .k-item.k-state-hover, #fixedNavMenu.k-menu > .k-item.k-state-border-down {
			background-color: rgba(127, 127, 127, .2) !important;
			background-image: none !important;
		}
		<!--- Kendo greys a hovered or open item's text, which is lost on a dark color. --->
		.topMenu.k-menu > .k-item.k-state-hover > .k-link, .topMenu.k-menu > .k-item.k-state-border-down > .k-link {
			color: <cfoutput>#blogNameTextColor#</cfoutput> !important;
		}
	</cfif>
<cfif not standAlone>
	</style>
	<!--- Script to resize the square thumnails. --->
	<script>
		document.addEventListener("DOMContentLoaded", function(event) { 
				var addImageOrientationClass = function(img) {
				if (img.naturalHeight > img.naturalWidth) {
					img.classList.add("portrait");
				}
			}

			<!--- Add "portrait" class to thumbnail images that are portrait orientation --->
			var images = document.querySelectorAll(".squareThumbnail img");
			for (var i=0; i<images.length; i++) {
				if(images[i].complete) {
					addImageOrientationClass(images[i]);
				} else {
					images[i].addEventListener("load", function(evt) {
						addImageOrientationClass(evt.target);
					});
				}
			}
		});
	</script>
</cfif><!---<cfif not standAlone>--->