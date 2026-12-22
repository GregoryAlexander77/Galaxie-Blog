	<cfset menuDivName = "fixedNavMenu">
	<!--- Follow icons at the right side of the header (owner, 2026-12-16: "on the right side of the header if there [are] two or less"):
	the blog's profiles on other sites, with "Icons in the header" ticked in Blog Options, Site's social accounts: the first two
	(models/services/SocialProfiles.cfc getMenuIcons), on computers only. Once in the bar that shows when scrolling, once in the header.
	Round, in each network's color, as on CfBlogs (owner, 2026-12-17: "the icons are not on the header, like cfblogs"). The script in
	topMenu.cfm puts them level with the menu, or with the blog's name when the menu needs the room, or leaves them out when neither has
	room: the menu's Follow us on, its own choice, has every profile. --->
	<cfsilent>
	<cfscript>
		headerFollow = [];
		try {
			if (not session.isMobile and structKeyExists(application.blog, "socialProfiles")) {
				headerFollow = application.blog.socialProfiles.getMenuIcons();
			}
		} catch (any cfcatch) {
			headerFollow = [];
		}
	</cfscript>
	<cfsavecontent variable="headerFollowHtml"><cfif arrayLen(headerFollow)><ul class="galaxieHeaderFollow" aria-label="<cfoutput>#encodeForHtmlAttribute(application.blog.t('pods.follow'))#</cfoutput>"><cfloop array="#headerFollow#" index="headerProfile"><cfoutput><li><a href="#encodeForHtmlAttribute(headerProfile.url)#" target="_blank" rel="me noopener"<cfif structKeyExists(headerProfile, "color")> style="background-color: ###headerProfile.color#"</cfif> title="#encodeForHtmlAttribute(headerProfile.label)#" aria-label="#encodeForHtmlAttribute(headerProfile.label)#"><i class="#headerProfile.icon#" aria-hidden="true"></i></a></li></cfoutput></cfloop></ul></cfif></cfsavecontent>
	</cfsilent>
	<header>
	<!--- This container will be displayed when the user scrolls down past the header. It is intended to allow for navigation when the user is down the page.--->
	<div id="fixedNavHeader">
		<cfsilent>
		<!--- Get the parent categories --->
		<cfscript>
			parentCategories = application.blog.categories.getCategories(parentCategory=1);
			// Get the themes. This is a HQL array
			themeNames = application.blog.themes.getThemeNames();
			// Parent link logic- if the parent site is specified in the admin site, link it to the logo. Otherwise, use the blog site.
			if (len(application.parentSiteLink)) {
				logoLink = application.parentSiteLink;
				logoAriaLabel = application.parentSiteName;
			} else {
				logoLink = application.blog.getHomeLink();
				logoAriaLabel = application.BlogDbObj.getBlogTitle();
			}
		</cfscript>
		<!--- We are not going to cache this template. There would be no gain due to the number of conditional blocks requred.--->
		</cfsilent>
		
		<!--- Include the topMenu template. Note: even though there is not much logic in this template- it is included as it is included in other templates and I am designing this so I don't have to edit duplicate code in multiple locations. I want one location for the code even if it is located in several sections of the code. --->
		<cfinclude template="#application.baseUrl#/includes/templates/content/header/topMenu.cfm">
		<cfoutput>#headerFollowHtml#</cfoutput>
	</div>
<cfif session.isMobile>			
	<table id="headerContainer" cellpadding="0" cellspacing="0" align="center" class="flexHeader headerBackground">
	  <tr>
		<td>
		<!-- Inner table. The width setting in the topMenu css will set the overall width of the table. If the alignment is off, adjust the setting. -->
		<table id="topWrapper" name="topWrapper" cellpadding="0" cellspacing="0" border="0" align="<cfoutput>#topMenuAlign#</cfoutput>" valign="bottom">
			<tr valign="middle">
				<td id="logo" name="logo" valign="middle" width="<cfoutput>#logoMobileWidth#</cfoutput>">
					<!--- Link the logo to the parent site if it exists, otherwise, link to the blog. No logo picture (2026-10-26: the Site
					Wizard's "your theme's font" name logo leaves the name to the theme): no picture, only the site name beside it. --->
					<!--- 2026-12-07: max-height keeps the phone logo at its usual size, so a logo file twice as big (sharper on phone screens, which Lighthouse checks) shows the same size. --->
					<!--- 2026-12-07: the logo's width and height on the img, so the header keeps its space before the picture arrives. Without
					them the header was about 30px shorter until the logo loaded, and the menu and posts jumped down (seen on iPhones). The size
					comes from the file's own header (PNG, GIF, JPG, WebP or SVG), read once and kept in the application scope. --->
					<cfsilent>
					<cfscript>
						phoneLogoAttrs = "";
						if (len(trim(logoSourcePath)) and not reFindNoCase("^[a-z]+:", logoSourcePath)) {
							try {
								phoneLogoFile = expandPath(logoSourcePath);
								if (fileExists(phoneLogoFile)) {
									phoneLogoKey = logoSourcePath & "|" & getFileInfo(phoneLogoFile).lastModified;
									if (not structKeyExists(application, "phoneLogoSizes")) { application.phoneLogoSizes = {}; }
									if (not structKeyExists(application.phoneLogoSizes, phoneLogoKey)) {
										phoneLogoW = 0; phoneLogoH = 0;
										phoneLogoBytes = fileReadBinary(phoneLogoFile);
										phoneLogoLen = arrayLen(phoneLogoBytes);
										// One byte, 0 to 255 (Java bytes are signed). i counts from 0.
										phoneLogoB = function(i) { return (i lt phoneLogoLen) ? bitAnd(phoneLogoBytes[i + 1], 255) : 0; };
										if (phoneLogoLen gt 24 and phoneLogoB(0) eq 137 and phoneLogoB(1) eq 80 and phoneLogoB(2) eq 78 and phoneLogoB(3) eq 71) {
											// PNG: IHDR width and height, big-endian.
											phoneLogoW = phoneLogoB(16) * 16777216 + phoneLogoB(17) * 65536 + phoneLogoB(18) * 256 + phoneLogoB(19);
											phoneLogoH = phoneLogoB(20) * 16777216 + phoneLogoB(21) * 65536 + phoneLogoB(22) * 256 + phoneLogoB(23);
										} else if (phoneLogoLen gt 10 and phoneLogoB(0) eq 71 and phoneLogoB(1) eq 73 and phoneLogoB(2) eq 70) {
											// GIF: little-endian.
											phoneLogoW = phoneLogoB(6) + phoneLogoB(7) * 256;
											phoneLogoH = phoneLogoB(8) + phoneLogoB(9) * 256;
										} else if (phoneLogoLen gt 30 and phoneLogoB(0) eq 82 and phoneLogoB(1) eq 73 and phoneLogoB(8) eq 87 and phoneLogoB(9) eq 69) {
											// WebP: VP8 (lossy), VP8L (lossless) or VP8X (extended).
											if (phoneLogoB(15) eq 32) {
												phoneLogoW = bitAnd(phoneLogoB(26) + phoneLogoB(27) * 256, 16383);
												phoneLogoH = bitAnd(phoneLogoB(28) + phoneLogoB(29) * 256, 16383);
											} else if (phoneLogoB(15) eq 76) {
												phoneLogoW = 1 + bitAnd(phoneLogoB(22), 63) * 256 + phoneLogoB(21);
												phoneLogoH = 1 + bitAnd(phoneLogoB(24), 15) * 1024 + phoneLogoB(23) * 4 + int(bitAnd(phoneLogoB(22), 192) / 64);
											} else if (phoneLogoB(15) eq 88) {
												phoneLogoW = 1 + phoneLogoB(24) + phoneLogoB(25) * 256 + phoneLogoB(26) * 65536;
												phoneLogoH = 1 + phoneLogoB(27) + phoneLogoB(28) * 256 + phoneLogoB(29) * 65536;
											}
										} else if (phoneLogoLen gt 4 and phoneLogoB(0) eq 255 and phoneLogoB(1) eq 216) {
											// JPG: the first frame header (SOF), skipping the segments before it.
											phoneLogoI = 2;
											while (phoneLogoI + 9 lt phoneLogoLen and phoneLogoB(phoneLogoI) eq 255) {
												phoneLogoM = phoneLogoB(phoneLogoI + 1);
												if (phoneLogoM ge 192 and phoneLogoM le 207 and phoneLogoM neq 196 and phoneLogoM neq 200 and phoneLogoM neq 204) {
													phoneLogoH = phoneLogoB(phoneLogoI + 5) * 256 + phoneLogoB(phoneLogoI + 6);
													phoneLogoW = phoneLogoB(phoneLogoI + 7) * 256 + phoneLogoB(phoneLogoI + 8);
													break;
												}
												phoneLogoI = phoneLogoI + 2 + phoneLogoB(phoneLogoI + 2) * 256 + phoneLogoB(phoneLogoI + 3);
											}
										} else {
											// SVG: the svg tag's width and height in pixels, or else its viewBox.
											phoneLogoTag = reMatchNoCase("<svg[^>]*>", left(toString(phoneLogoBytes, "utf-8"), 4000));
											if (arrayLen(phoneLogoTag)) {
												phoneLogoTag = phoneLogoTag[1];
												phoneLogoWm = reMatchNoCase('\swidth\s*=\s*"[0-9.]+(px)?"', phoneLogoTag);
												phoneLogoHm = reMatchNoCase('\sheight\s*=\s*"[0-9.]+(px)?"', phoneLogoTag);
												phoneLogoVm = reMatchNoCase('viewBox\s*=\s*"[^"]*"', phoneLogoTag);
												if (arrayLen(phoneLogoWm) and arrayLen(phoneLogoHm)) {
													phoneLogoW = round(val(reReplace(phoneLogoWm[1], "[^0-9.]", "", "all")));
													phoneLogoH = round(val(reReplace(phoneLogoHm[1], "[^0-9.]", "", "all")));
												} else if (arrayLen(phoneLogoVm)) {
													phoneLogoV = listToArray(reReplace(phoneLogoVm[1], '^[^"]*"|"$', "", "all"), " ,");
													if (arrayLen(phoneLogoV) eq 4) { phoneLogoW = round(val(phoneLogoV[3])); phoneLogoH = round(val(phoneLogoV[4])); }
												}
											}
										}
										application.phoneLogoSizes[phoneLogoKey] = { "width" = phoneLogoW, "height" = phoneLogoH };
									}
									phoneLogoW = application.phoneLogoSizes[phoneLogoKey].width;
									phoneLogoH = application.phoneLogoSizes[phoneLogoKey].height;
									// Shown no taller than the theme's mobile logo size, as the max-height does.
									if (phoneLogoW gt 0 and phoneLogoH gt 0) {
										if (val(logoMobileWidth) gt 0 and phoneLogoH gt val(logoMobileWidth)) {
											phoneLogoW = round(phoneLogoW * val(logoMobileWidth) / phoneLogoH);
											phoneLogoH = val(logoMobileWidth);
										}
										phoneLogoAttrs = ' width="' & phoneLogoW & '" height="' & phoneLogoH & '"';
									}
								}
							} catch (any e) {
								phoneLogoAttrs = "";
							}
						}
					</cfscript>
					</cfsilent>
					<cfif len(trim(logoSourcePath))><cfoutput><a href="#logoLink#" aria-label="#logoAriaLabel#"><img src="#logoSourcePath#"#phoneLogoAttrs# style="padding-left: #logoPaddingLeft#px; max-height: #logoMobileWidth#px; width: auto;" align="left" valign="center" alt="#encodeForHtmlAttribute(application.blog.t("header.logo"))#" /></a></cfoutput></cfif>
				</td>
				<td id="blogNameContainer">
					<!-- The blog name may not always be displayed. The blog name maybe in the logo for example. -->
					<cfif getTheme[1]["DisplayBlogName"]><cfoutput>#encodeForHTML(application.BlogDbObj.getBlogTitle())#</cfoutput></cfif>
				</td>
			</tr>
			<tr>
				<td id="topMenuContainer" colspan="2"><!-- Holds the menu. -->
				<cfsilent>
				<!---//************************************************************************************************
							Top menu javascript (controls the menu at the top of the page)
				//*************************************************************************************************--->
				</cfsilent>
				<cfset menuDivName = "topMenu">
				<cfinclude template="#application.baseUrl#/includes/templates/content/header/topMenu.cfm">
				</td>
		  </tr>
		</table>
		</td>
	  </tr>
	  <!--- Note: the headerBodyDividerImage has a bug and is the same as the headerBackgroundImage 
	  <tr>
		<td height="2px" background="<cfoutput>#headerBodyDividerImage#</cfoutput>"></td>
	  </tr>
 	  ---->
	</table>
<cfelse><!---<cfif session.isMobile>--->
	<table id="headerContainer" cellpadding="0" cellspacing="0" align="center" class="flexHeader headerBackground">
	  <tr>
		<td>
		<!-- Inner table. The width setting in the topMenu css will set the overall width of the table. If the alignment is off, adjust the setting. -->
		<table id="topWrapper" name="topWrapper" cellpadding="0" cellspacing="0" border="0" align="<cfoutput>#topMenuAlign#</cfoutput>">
			<!-- If you want the blog title lower, increase the tr height below and decrease the tr height in the *next* row to keep everything aligned. -->
			<tr height="50px;" valign="bottom">
				<!-- Give sufficient room for a logo. This row will bleed into the next row (rowspan="2") -->
				<td id="logo" name="logo"  valign="middle" rowspan="2" data-spans-menu="true">
					<!--- Link the logo to the parent site if it exists, otherwise, link to the blog. No logo picture: see the mobile header above. --->
					<cfif len(trim(logoSourcePath))><cfoutput><a href="#logoLink#" aria-label="#logoAriaLabel#"><img src="#logoSourcePath#" style="padding-left: #logoPaddingLeft#px;" align="left" valign="center" alt="#encodeForHtmlAttribute(application.blog.t("header.logo"))#" /></a></cfoutput></cfif>
				</td>
				<td id="blogNameContainer">
					<!-- The blog name may not always be displayed. The blog name maybe in the logo for example. -->
					<cfif getTheme[1]["DisplayBlogName"]><cfoutput>#encodeForHTML(application.BlogDbObj.getBlogTitle())#</cfoutput></cfif>
				</td>
			</tr>
			<tr>
			  <td id="topMenuContainer" height="55px" class="topMenu"><!-- Holds the menu. -->
				<cfsilent>
				<!---//************************************************************************************************
							Top menu javascript (controls the menu at the top of the page)
				//*************************************************************************************************--->
				</cfsilent>
				<cfset menuDivName = "topMenu">
				<cfinclude template="#application.baseUrl#/includes/templates/content/header/topMenu.cfm">
			 </td>
		  </tr>
		</table>
		</td>
		<td class="galaxieHeaderEnd"><cfoutput>#headerFollowHtml#</cfoutput></td>
	  </tr>
	  <!--- Note: the headerBodyDividerImage has a bug and is the same as the headerBackgroundImage 
	  <tr>
		<td height="2px" background="<cfoutput>#headerBodyDividerImage#</cfoutput>"></td>
	  </tr>
	  --->
	</table>
</cfif><!---<cfif session.isMobile>--->
	</header>
	<!-- End header -->