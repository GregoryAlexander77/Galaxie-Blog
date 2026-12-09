component displayName="DefaultContent" output="false" hint="Sets the default website content for preview when designing themes" {
/*
	2026-11-21: converted from tags to script (no change in what it does).
*/

remote function getDefaultContentPreview(
		required getTheme="" hint="Pass in the getTheme HQL query object. This should be available when invoking this function",
		required contentTemplate="" hint="Pass in the template that you want to preview",
		isMobileDevice="false" hint="Pass in whether to display the code for mobile devices"
	) output="false"
		hint="Gets the default content when manually designing content templates using the administrator. This is not used in the default Galaxie Blog code, but used to generate the manual content suggested when using the content preview window." {
	// (cfdump var="#getTheme#")
	// Get the Kendo Theme
	kendoTheme = getTheme[1]["KendoTheme"];
	modernTheme = getTheme[1]["ModernThemeStyle"];
	darkTheme = getTheme[1]["DarkTheme"];
	// Set the button styles. These are used on many of the interfaces
	if (kendoTheme contains 'material') {
		if (isMobileDevice) {
			kendoButtonStyle = "width:90px; font-size:0.55em;";
		} else {
			kendoButtonStyle = "width:125px; font-size:0.70em;";
		}
	} else {
		// (cfif kendoTheme contains 'material')
		if (isMobileDevice) {
			kendoButtonStyle = "width:90px; font-size:0.75em;";
		} else {
			kendoButtonStyle = "width:125px; font-size:0.875em;";
		}
	}
	// (cfif kendoTheme contains 'material')
	// The icon buttons are smaller as there is no text, just an icon such as a facebook link
	if (kendoTheme contains 'material') {
		if (isMobileDevice) {
			kendoIconButtonStyle = "width:45px; font-size:0.55em;";
		} else {
			kendoIconButtonStyle = "width:45px; font-size:0.70em;";
		}
	} else {
		// (cfif kendoTheme contains 'material')
		if (isMobileDevice) {
			kendoIconButtonStyle = "width:45px; font-size:0.75em;";
		} else {
			kendoIconButtonStyle = "width:55px; font-size:0.875em;";
		}
	}
	// (cfif kendoTheme contains 'material')
	// Note: some of the code is being stripped by tinyMce and the code below may be a little bit different than the code in production
	if (findNoCase('customHeaderHtml', arguments.contentTemplate)) {
		if (len(getTheme[1]["CustomHeaderHtml"])) {
			customHeaderHtml = getTheme[1]["CustomHeaderHtml"];
		} else {
			customHeaderHtml = '';
		}
		savecontent variable="contentPreview" {
			writeOutput(customHeaderHtml);
		}
	} else if (findNoCase('favIconHtml', arguments.contentTemplate)) {
		if (len(getTheme[1]["FavIconHtml"])) {
			favIconHtml = getTheme[1]["FavIconHtml"];
		} else {
			favIconHtml = "";
		}
		savecontent variable="contentPreview" {
			writeOutput(favIconHtml);
		}
	} else if (findNoCase('compositeHeader', arguments.contentTemplate)) {
		// Global theme properties
		kendoTheme = getTheme[1]["KendoTheme"];
		selectedTheme = getTheme[1]["SelectedTheme"];
		// Menu theme properties
		topMenuAlign = getTheme[1]["TopMenuAlign"];
		// Generic Logo Properties.
		// Both desktop and mobile logos. The mobile logo should be smaller than the desktop obviously.
		logoImageMobile = application.baseUrl & getTheme[1]["LogoImageMobile"];
		logoMobileWidth = getTheme[1]["LogoMobileWidth"];
		logoImage = application.baseUrl & getTheme[1]["LogoImage"];
		// Padding. The most important setting here is logoPaddingLeft which gives space between the logo and the blog text and menu. I have designed the logo image with padding on the left to take care of this without applying this setting. Padding right and bottom can be used to fine tune the placement of the logo but I am not using them currently in my theme designs.
		logoPaddingTop = getTheme[1]["LogoPaddingTop"];
		logoPaddingRight = getTheme[1]["LogoPaddingRight"];
		logoPaddingLeft = getTheme[1]["LogoPaddingLeft"];
		logoPaddingBottom = getTheme[1]["LogoPaddingBottom"];
		// Logo image check (there may be one common logo for all things).
		if (isMobileDevice) {
			logoSourcePath = "#logoImageMobile#";
		} else {
			logoSourcePath = "#logoImage#";
		}
		// The divider between the header and body
		headerBodyDividerImage = application.baseUrl & getTheme[1]["HeaderBodyDividerImage"];
		// The following code is identitical to the topMenuHtml.cfm template
		menuDivName = "topMenuPreview";
		savecontent variable="contentPreview" {
			writeOutput('
				<header>
				<div id="fixedNavHeader">
					');
			cfsilent() {
				/* 
					Needed arguments: 
					pageId: using the pageId found in the root index.cfm template
					menuDivName: either topMenu or fixedNavMenu
					isMobileDevice (true/false). This is typically session.isMobile, but on the preview it is a variable in order to determine what to display.
					This menu is used on two different div's, and each div has a different menu script for mobile and desktop. The topMenu is invoked when the page initially loads and is at the top of the page underneath the title, and the fixedNavMenu is fixed to the very top of the page when the user scrolls down the page. The menu's should be identical but there are two different scripts.
					We need to set a numeric value to determine what div is calling the toggleSideBarPanel javascript menu as our "javascript:toggleSideBarPanel('divName'); statement is failing with a single qouted string. Send 1 for topManu, and 2 for the fixedNavMenu.
					*/
				// Get the parent categories
				parentCategories = application.blog.categories.getCategories(parentCategory=1);
				// Get the themes. This is a HQL array
				themeNames = application.blog.themes.getThemeNames();
				// We are not going to cache this template. There would be no gain due to the number of conditional blocks requred.
				// Optional header composite zone
			}
			// elimnate hardcoded width below. change logo to around 80 to 120px. maybe make new row.
			writeOutput('
				</div>
				<!-- Include the display -->
				<table id="headerContainer" cellpadding="0" cellspacing="0" align="center" class="flexHeader headerBackground">
				  <tr>
					<td>
					<!-- Inner table. The width setting in the topMenu css will set the overall width of the table. If the alignment is off, adjust the setting. -->
					<table id="topWrapper" name="topWrapper" cellpadding="0" cellspacing="0" border="0" align="' & topMenuAlign & '">
						<!-- If you want the blog title lower, increase the tr height below and decrease the tr height in the *next* row to keep everything aligned. -->
						<tr height="50px;" valign="bottom">
							<!-- Give sufficient room for a logo. This row will bleed into the next row (rowspan="2") -->
							<td id="logo" name="logo"  valign="middle" rowspan="2">
								
								');
			if (application.parentSiteLink neq '') {
				writeOutput('<a href="' & application.parentSiteLink & '" aria-label="' & application.parentSiteName & '">');
			}
			writeOutput('<img src="' & logoSourcePath & '" style="padding-left: ' & logoPaddingLeft & 'px;" align="left" valign="center" alt="Header Logo" />');
			if (application.parentSiteLink neq '') {
				writeOutput('</a>');
			}
			writeOutput('
							</td>
							<td id="blogNameContainer">
								<!-- The blog name may not always be displayed. The blog name maybe in the logo for example. -->
								');
			if (getTheme[1]["DisplayBlogName"]) {
				writeOutput(encodeForHTML(application.BlogDbObj.getBlogTitle()));
			}
			writeOutput('
							</td>
						</tr>
						<tr>
						  <td id="topMenuContainer" height="55px"><!-- Holds the menu. -->
							');
			cfsilent() {
				/*//************************************************************************************************
										Top menu javascript (controls the menu at the top of the page)
							//**************************************************************************************************/
			}
			// (cfset divName = "topMenu") This is set twice
			writeOutput('
							
							');
			include "#application.baseUrl#/includes/templates/content/header/topMenu.cfm";
			writeOutput('
						 </td>
					  </tr>
					</table>
					</td>
					<td>
					</td>
				  </tr>
				  <tr>
					<td height="2px" background="' & headerBodyDividerImage & '"></td>
				  </tr>
				</table>
			');
		}
	} else if (findNoCase('navigationMenu', arguments.contentTemplate)) {
		param name="menuDivName" default="";
		param name="layerNumber" default="";
		// Get the parent categories
		parentCategories = application.blog.categories.getCategories(parentCategory=1);
		// Get the themes. This is a HQL array
		themeNames = application.blog.themes.getThemeNames();
		savecontent variable="contentPreview" {
			// Include the content template for the navigation script
			// Note: the first menu option should not have spaces if you want the menu to be aligned with the blog text.
			writeOutput('

				
				<ul id="menuDivName" class="topMenu">
					<li class="toggleSidebarPanelButton">
						<a href="javascript:toggleSideBarPanel(layerNumber)" aria-label="Menu"><span class="fa fa-bars"></span></a>
					</li>
					<li>
						Menu
						<ul>
							
							');
			if (menuDivName eq 'fixedNavMenu') {
				writeOutput('<li onclick="javascript:scrollToTop();"><span class="fa fa-arrow-circle-up"></span> Top</li>');
			}
			writeOutput('
							<li><a href="' & reReplaceNoCase(application.siteUrl, "/index\.cfm$", "/") & '">' & encodeForHTML(application.BlogDbObj.getBlogTitle()) & '</a></li>
						');
			if (len(application.parentSiteName)) {
				writeOutput('
							<li><a href="' & application.parentSiteLink & '">' & application.parentSiteName & '</a></li>
						');
			}
			// or <li><a href="http://www.gregoryalexander.com/blog/?contact">Contact</a></li>
			writeOutput('
							<li><a href="javascript:createAddCommentSubscribeWindow('''', ''contact'', ' & isMobileDevice & ');">Contact</a></li>
							
							');
			if (menuDivName eq 'fixedNavMenu') {
				writeOutput('<li onclick="javascript:scrollToBottom();"><span class="fa fa-arrow-circle-down"></span> Bottom</li>');
			}
			writeOutput('
						</ul>
					</li>
					<li>
						Categories
						<ul>
						');
			for (i = 1; i <= arrayLen(parentCategories); i++) {
				writeOutput('
							');
				cfsilent() {
					try {
						// Extract the data
						parentCategoryId = parentCategories[i]["CategoryId"];
						parentCategory = parentCategories[i]["Category"];
						parentCategoryLink = application.blog.makeCategoryLink(parentCategoryId);
						parentCategoryPostCount = parentCategories[i]["PostCount"];
					} catch (any cfcatch) {
						parentCategoryId = "";
						parentCategory = "";
						parentCategoryLink = "";
					}
				}
				writeOutput('
							');
				if (isNumeric(parentCategoryPostCount) and parentCategoryPostCount gt 0) {
					writeOutput('<li><a href="' & parentCategoryLink & '">' & parentCategory & '</a></li>');
				}
				writeOutput('
						');
			}
			// Don't include the themes on mobile devices
			writeOutput('
						</ul>
					</li>
					<li>
						About
						<ul>
							<li><a href="javascript:createAboutWindow(1);">About this Blog</a></li>
							<li><a href="javascript:createAboutWindow(2);">Biography</a></li>
							<li><a href="javascript:createAboutWindow(3);">Download</a></li>
						</ul>
					</li>
					
					');
			if (!URL.otherArgs1) {
				writeOutput('
					<li>
						Themes
						<ul>
							');
				for (i = 1; i <= arrayLen(themeNames); i++) {
					writeOutput('<li><a href="' & application.baseUrl & '/?theme=' & themeNames[i]['ThemeAlias'] & '" rel="nofollow">' & themeNames[i]['ThemeName'] & '</a></li>');
				}
				writeOutput('
						</ul>
					</li>
					');
			}
			writeOutput('
					<li class="siteSearchButton">
						');
			cfsilent() {
				// Set the font size of the search and menu icons. This logic sets the icons to be (2 for desktop, 0 for mobile) tenths of a percentage less than the font size of the menu font's above.
				if (kendoTheme eq 'office365') {
					if (isMobileDevice) {
						searchAndMenuFontSize = ".75em";
					} else {
						searchAndMenuFontSize = ".8em";
					}
				} else {
					if (isMobileDevice) {
						searchAndMenuFontSize = "1em";
					} else {
						searchAndMenuFontSize = ".8em";
					}
				}
			}
			writeOutput('
						<a href="javascript:createSearchWindow();" aria-label="Search"><span class="fa fa-search" style="font-size:' & searchAndMenuFontSize & '"></span></a>
					</li>
				</ul>

			');
		}
	} else if (findNoCase('bioWindow', arguments.contentTemplate)) {
		/* Not shown (the function's output="false" drops text outside cfsavecontent), kept as it was in the tag version:
			
			<!-- Font Awesome 6.7.2 from cdnjs (2026-10-20; 6.1 had no X logo) -->
			<script>
				$('head').append( $('<link rel="stylesheet" type="text/css" />').attr('href', 'https://cdnjs.cloudflare.com/ajax/libs/font-awesome/6.7.2/css/all.min.css') );
			</script>
			
			*/
		// Get the author from the user table
		authorData = application.blog.users.getUser(userId=session.userId, includeSecurityCredentials=false);
		savecontent variable="contentPreview" {
			// Only when there is a picture (2026-11-08, owner): with none, this drew a broken image with its alt text cut off by the round frame.
			writeOutput('
				
				<table align="center" class="k-content" width="100%" cellpadding="5" cellspacing="5" border="0">
					<tr>
						<td width="150">
							
							');
			if (len(authorData[1]['ProfilePicture'] ?: '')) {
				writeOutput('<img src="' & authorData[1]['ProfilePicture'] & '" title="' & authorData[1]['FullName'] & ' Profile" alt="' & authorData[1]['FullName'] & ' Profile" border="0" class="avatar avatar-64 photo" height="135" width="135" align="left" style="padding: 10px">');
			}
			writeOutput('
						</td>
						<td>
							<div class="author-bio k-content flexItem">
								<h3 class="topContent">' & authorData[1]['FullName'] & '</h3>
							</div>
							<div class="author-bio k-content flexItem">
							');
			if (structKeyExists(authorData[1], "FacebookUrl") and len(authorData[1]['FacebookUrl'])) {
				writeOutput('
								<a href="' & authorData[1]['FacebookUrl'] & '" aria-label="' & authorData[1]['FacebookUrl'] & '" class="k-content"><button id="facebookUrl" aria-label="facebook" class="k-button" style="##kendoIconButtonStyle##">
									&nbsp;<i class="fa-brands fa-facebook"></i>&nbsp;
								</button></a>
							');
			}
			if (structKeyExists(authorData[1], "LinkedInUrl") and len(authorData[1]['LinkedInUrl'])) {
				writeOutput('
								<a href="' & authorData[1]['LinkedInUrl'] & '" aria-label="' & authorData[1]['LinkedInUrl'] & '" class="k-content"><button id="linkedInUrl" aria-label="linkedIn" class="k-button" style="##kendoIconButtonStyle##">
									&nbsp;<i class="fa-brands fa-linkedin"></i>&nbsp;
								</button></a>
							');
			}
			if (structKeyExists(authorData[1], "InstagramUrl") and len(authorData[1]['InstagramUrl'])) {
				writeOutput('
								<a href="' & authorData[1]['InstagramUrl'] & '" aria-label="' & authorData[1]['InstagramUrl'] & '" class="k-content"><button id="instagramUrl" aria-label="instagram" class="k-button" style="##kendoIconButtonStyle##">
									&nbsp;<i class="fa-brands fa-instagram"></i>&nbsp;
								</button></a>
							');
			}
			if (structKeyExists(authorData[1], "TwitterUrl") and len(authorData[1]['TwitterUrl'])) {
				writeOutput('
								<a href="' & authorData[1]['TwitterUrl'] & '" aria-label="' & authorData[1]['TwitterUrl'] & '" class="k-content"><button id="twitterUrl" aria-label="twitter" class="k-button" style="##kendoIconButtonStyle##">
									&nbsp;<i class="fa-brands fa-x-twitter"></i>&nbsp;
								</button></a>
							');
			}
			if (structKeyExists(authorData[1], "DisplayEmailOnBio") and authorData[1]["DisplayEmailOnBio"]) {
				writeOutput('
								<a href="mailto:' & authorData[1]['Email'] & '" aria-label="mailto:' & authorData[1]['Email'] & '" class="k-content"><button id="email" aria-label="email" class="k-button" style="##kendoIconButtonStyle##">
									&nbsp;<i class="fa-solid fa-envelope"></i>&nbsp;
								</button></a>
							');
			}
			// The same text as the Bio window (bio.cfm, 2026-11-08): the owner's own biography, or for a blog updated from an older version the text below.
			writeOutput('
							</div>
						</td>
					</tr>
					<tr>
						<td colspan="2">
							
							');
			if (application.blog.getSetup().usesOwnText()) {
				writeOutput('
								' & (authorData[1]["Biography"] ?: "") & '
							');
			} else {
				writeOutput('
							<p>I have over 23 years of web development experience. After serving in the Navy- I went to college in the mid-90s and obtained several degrees in computer graphics and multimedia authoring. My timing was terrific; as soon as I had graduated, the web exploded onto the scene.</p>

							<p>I started developing with ColdFusion 2.5, which was the original ‘middle-ware’ tool to drive database-driven websites. Later, I also learned classic ASP. Soon, I became the lead web developer at Boeing’s Everett site and helped to build the largest intranet site in the world at the time.</p>

							<p>I moved on to the University of Washington Genome Center, where I worked in Bioinformatics and built collaborative web applications for the Human Genome Project. After completing the Human Genome Project in the mid-2000s, I started developing critical web applications for Harborview Medical Center.</p>

							<p>At Harborview, I developed and maintained a web application used in every hospital ICU for multiple states to deliver critical care patients to the nearest hospital en route. If I had made a bug, someone could have very well died. I am happy to say I never made a bug on that production site there!</p>

							<p>Currently, I am working at the University of Washington Medical developing web applications used at various hospitals. I am working on developing this application for the open-source community in my off time.</p>

							<p>My passions include photography, cooking, building and engineering mountain trail systems (I started building trail systems as a kid), long road trips, and hiking!</p>
							');
			}
			writeOutput('
							
						</td>
					</tr>
				</table>
				<br/>
				
			');
		}
	} else if (findNoCase('downloadWindow', arguments.contentTemplate)) {
		savecontent variable="contentPreview" {
			writeOutput('
				
				<div class="k-content">
					<p><b>License</b></p>
					<p>Galaxie Blog, and its associated software, is governed by the <a href="https://www.apache.org/licenses/LICENSE-2.0.html">Apache 2.0 license</a>. 
					Unless required by applicable law or agreed to in writing, software distributed under the License is distributed on an "AS IS" BASIS, WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied. See the License for the specific language governing permissions and limitations under the License.</p>

					<p><b>Credits</b></p>
					<p>This blog would not have been possible without <a href="http://www.coldfusionjedi.com">Raymond Camden</a>. Raymond developed <a href="http://www.blogcfc.com/views/main/docs/index.htm">BlogCfc</a>, on which this platform was originally based. Raymond is a ColdFusion enthusiast who authored thousands of ColdFusion related posts on the internet. Like every senior ColdFusion web developer; I have found his posts invaluable and have based many of my own ColdFusion libraries based upon his approach.</p>

					<p><b>Getting the software</b></p>
					<ol>
						<li>Galaxie Blog can be downloaded from the <a title="Galaxie Blog Git Hub Repository" href="https://github.com/gregoryalexander77/Galaxie-Blog" target="_blank" rel="noopener">Galaxie Blog Git Hub Repository</a>.</li>
					</ol>
		
					<button type="button" class="k-button k-primary" style="' & kendoButtonStyle & ' width:auto; white-space:nowrap;">
						<i class="fab fa-github" style="color:whitesmoke"></i>&nbsp;&nbsp;<a href="https://github.com/GregoryAlexander77/Galaxie-Blog" style="color:whitesmoke">Github Project</a>
					</button>

					<p><b>Prerequisites</b></p>
					<ol>
						<li>You must have ColdFusion or Lucee installed on the web server.
							<ul>
								<li>&nbsp;<strong>Lucee</strong>
									<ul>
										<li>Galaxie Blog has been tested using Lucee 6.0.3.1 through <span>Lucee 7.1. Due to ORM issues, Galaxie Blog does not work with versions below 6.0.</span></li>
										<li><span>You must have the following packages installed: <a href="https://www.ortussolutions.com/products/orm-extension">Ortus ORM Extension</a> 6.0+, Image Extension 2.0+, EHCache 2.0+, Mail, and the extensions for the database of your choice.&nbsp;</span></li>
									</ul>
								</li>
								<li><strong>ColdFusion</strong>
									<ul>
										<li>Galaxie Blog has been tested on ColdFusion 2016, 2018, 2021, 2023, and 2025.</li>
										<li>If you use ColdFusion 2023 Update 26, ColdFusion 2025 Update 14, or later, and your blog''s domain points to the server itself (for example, in the server''s hosts file), read <a href="https://www.gregoryalexander.com/blog/2026/10/18/coldfusions-october-update-quietly-stopped-my-scheduled-tasks">ColdFusion''s October Update Quietly Stopped My Scheduled Tasks</a>. The new outbound network policy can block the blog''s scheduled posts and booking reminders.</li>
										<li>The blog may theoretically support any ColdFusion edition starting from ColdFusion 9; however, your mileage may vary.</li>
										<li>The following packages must be installed: Cacheing, Feed, Image, Mail, ODBC, ORM, and the extensions for the database of your choice.</li>
									</ul>
								</li>
								<li>We have successfully tested using Apache, TomCat, and IIS. We also have successfully tested both Lucee and Adobe ColdFusion with CommandBox.<br><br></li>
							</ul>
						</li>
						<li>Hosting: many ISPs offer ColdFusion and Lucee Hosting. I use <a href="https://www.media3.net">Media3.net</a> for Adobe ColdFusion and <a href="https://viviotech.net/">VivioTech</a> with Lucee, which are terrific! Search the web for ColdFusion or Lucee hosting to find out more.<br><br></li>
						<li>Once downloaded, upload the content to your desired location on a web server. If you are uploading the blog folder, change the folder name as desired.<br>
							<ul>
								<li>You can install the contents in the root or a folder in your server''s root directory.</li>
								<li>You can use the root or a subfolder. I have tested the blog in the root (''/''), ''/blog'', and ''/galaxie'' folders.<br><br></li>
							</ul>
						</li>
						<li><span>You must have a database that is accessible to the web server. The blog supports one of the following databases. I have tested it using Microsoft SQL Server, MySQL, and MariaDB:</span><br><br>
							<ul>
								<li>Microsoft SQL Server</li>
								<li>MySQL</li>
								<li>MariaDB</li>
								<li>PostgreSQL<br><br></li>
							</ul>
						</li>
						<li>Create the database.<br><br>
							<ul>
								<li>Create a new, empty database for the blog. The installer will not install into a database that already contains a blog, so it can never overwrite an existing one.<br><br></li>
							</ul>
						</li>
						<li>Create the Blogs ColdFusion DSN.
							<ol>
								<li>The installer asks for the name of the DSN and saves it in the galaxie.ini.cfm file, on ColdFusion and on <strong>Lucee</strong>. The DSN can have any name, but it must exist in the ColdFusion or Lucee administrator before you run the installer. Each blog should have its own DSN and database if more than one blog is installed on a server.</li>
								<li>As a precaution, set the maximum connections setting to&nbsp; a value that is less than the database max connections if you''re using&nbsp; <strong>Lucee </strong>and one of the flavors of MySql</li>
							</ol>
						</li>
					</ol>
					<hr>
					<p><b>Enable Woff and Woff2 Font Support on the Webserver</b></p>
					<p>Galaxie Blog uses web fonts for typography and needs web font mime types set up on the web server. Most modern web servers already support these web font mime types, but you may need to set up the following mime types on some servers. Certain textual elements will not be displayed if the server does not support these mime types.&nbsp;</p>
					<ol>
						<li>.woff (use font/woff as the mime type).</li>
						<li>.woff2 (use font/woff2 as the mime type).</li>
					</ol>
					<hr>
					<p><b>Installing the Software</b></p>
					<p>Galaxie Blog is simple to install and uses a built-in multi-step installer. However, a few manual steps are required after uploading the software to your web server.</p>
					<ol>
						<li>Migrate to the URL of your uploaded blog, and the blog should automatically open the installer.
							<ul>
								<li>For example, if you uploaded the files to the root directory, go to <a href="http://yourdomain.com/">http://yourdomain.com/</a>.</li>
								<li>If you uploaded to a blog directory in your root, go to <a href="http://yourdomain.com/blog/">http://yourdomain.com/blog/</a>, etc.</li>
							</ul>
						</li>
						<li>The installer will guide you and ask you to enter your URL, blog name, and other information.&nbsp;</li>
						<li>The installer is a four-step process. Each screen may provide information and ask you to hit the next button or have multiple questions. It should not take more than five minutes to complete.</li>
						<li>Be sure to write down your chosen username and password. You will need to retain this information. Galaxie Blog does not keep passwords&mdash;they are hashed using the strongest publicly available encryption process and cannot be recovered.</li>
						<li>Once you are done, the installer will automatically create the database and import the needed data. The final step may take a while for the software to install. If you receive a time-out error, refresh the browser, and the installation should continue.</li>
						<li>Once installed, your new blog should have a ''No Entries'' message on the front page. However, you will not see any blog posts until you create them using the administrative site at /admin.</li>
						<li>The first thing to do after signing in: open Blog Settings and fill in the Blog Email Address. The installer leaves it empty, and the blog sends no email until it is filled in. If you leave the Mail Server empty, the blog uses the mail server set in the ColdFusion or Lucee administrator.</li>
					</ol>
					<p>For the complete instructions, see <a href="https://galaxieblog.org/installing-galaxie-blog-466">Installing Galaxie Blog</a> in the Galaxie Blog documentation.</p>

					<p>If you use this blog, I hope that you will give me credit and link back to <a href="http://www.gregoryalexander.com">www.gregoryalexander.com</a>, preferably by leaving this content found under ''about'' - ''download'' link intact in the menu. I also ask that you inform me if you find bugs, or have any suggestions.</p>

					<p>Copyright ' & year(now()) & ' Gregory Alexander</p>

					<p>Version ' & application.blog.getVersion() & '.</p>
				</div>
			');
		}
	} else if (findNoCase('aboutWindow', arguments.contentTemplate)) {
		savecontent variable="contentPreview" {
			writeOutput('
				
				<div class="k-content">
					<img src="');
			if (URL.otherArgs1 eq 1) {
				writeOutput(application.baseUrl & '/assets/images/logo/gregorysBlogMobile.png');
			} else {
				writeOutput(application.baseUrl & '/assets/images/logo/gregorysBlogLogo.gif');
			}
			writeOutput('" id="about" align="left" alt="Gregory Alexander" style="margin: 15px;"/>

					<p style="display: none;">About this blog.</p>

					<p>Question for the seasoned developer- when was the last time that you actually bought a computer programming book? If you’re like me, it has been a long time ago when we had different stacks of different books filled with sticky notes laying next to us. Instead, I rely upon the web, and blogs like this to solve my programming needs. I often joke that my actual job is using search engines as a living. Often, meeting a goal depends on using the right search phrases to find an answer to the current challenge that I am facing. Developing this blog is one way that I can try to give back to this community.</p>

					<p><b>Galaxie Blog</b> is intended to be the most beautiful and functional open sourced ColdFusion based blog in the world. While I can’t go toe to toe with Wordpress functionality, I believe that Gregory’s Blog competes with Wordpress in core functionality, especially with its abundant theme related features. This blog was built from the ground up to be eminently themeable. Galaxie Blog is a responsive web application, and should be fully functional and work on any modern device: desktop: tablet: and mobile. With a limited amount of time and knowledge, a user can change the background and logo images, set the various container widths, opacities, and even skin and share their own personal themes. I have also developed scores of pre-defined themes.</p>

					<p><b>Gregory’s Blog</b> is a HTML5 interface, has built in social sharing, theme-based code formatters, a web based installer, enclosure support, supports inline .CSS, scripts and HTML, engaging media and animation capabilities using <b><a href="https://greensock.com/">GreenSock</a></b>, an HTML 5 based media player, captcha, comment moderation, search capabilities, RSS feeds and CFBlogger integration, textblock support, and has a plug-in architecture where you can isolate and potentially share your own custom code. Additionally, this blog uses the exact same database and ColdFusion server side logic as another older popular ColdFusion blog engine, blogCfc, so if you are familiar with ColdFusion, or have used BlogCfc, you should be able to convert your current blog and get this up and running quite easily.</p>

					<p>To keep this project moving forward, I hope to elicit your help. I hope to continue developing this blog with rich editor support and hopefully add some features for photographers. If you have a suggestion, or have a bug to report; please don’t hesitate to contact me. Your input and suggestions are welcomed. Finally, if you blog and program in ColdFusion, I would encourage you to consider sharing your own ColdFusion based blogging solution. I designed this blog to support rudimentary plug-in functionality so that others can share their own code.</p>

					<p>The blogging content that I will contribute mainly will deal with the support of Gregory’s Blog, and hopefully provide helpful articles about how to incorporate Telerik’s Kendo UI with ColdFusion. I would like to believe that I am an expert at both technologies and hope to share some of my insight. Also, this blog is intended to be downloaded so that others can learn by examining my code. I also hope to publish a few random non tech articles from time to time, share a recipe or two, and to share my adventures from a recent hiking trip.</p>

					<p>Thanks!</p> 

					<p>Gregory Alexander</p> 

					<p><a href="http://gregoryalexander.com/blog/">http://gregoryalexander.com/blog/</a></p> 
					
				</div>
			');
		}
	} else if (findNoCase('downloadPod', arguments.contentTemplate)) {
		savecontent variable="contentPreview" {
			writeOutput('
				<div class="widget k-content flexItem">
					<span class="innerContentContainer">
						<h3 class="topContent"><i class="fas fa-file-download"></i> Download Galaxie Blog</h3>
						<table align="center" class="k-content fixedPodTable" width="100%" cellpadding="0" cellspacing="0">
						  <tr class="k-content">
							<td align="left"><button type="button" class="k-button k-primary" style="##kendoButtonStyle##" onClick="createAboutWindow(3);"> Download </button></td>
						  </tr>
						</table>
						<br/>
					</span>
				</div>
			');
		}
	} else if (findNoCase('subscribePod', arguments.contentTemplate)) {
		savecontent variable="contentPreview" {
			writeOutput('
				
				<div class="widget k-content flexItem"> <span class="innerContentContainer">
				  <h3 class="topContent"><i class="fas fa-envelope-open-text"></i> Subscribe</h3>
				  <div class="calendar">  
					Enter your email address to subscribe to this blog.
					<form id="subscribeViaDivForm" name="subscribeViaDivForm" action="##chr(35)##" method="post" data-role="validator">
					  <input type="email" id="subscribeViaDiv" name="subscribeViaDiv" value="" class="k-textbox" aria-label="Enter your email address" required validationMessage="Email is required" data-email-msg="Email is not valid" />
					  <br/>
					  <input type="button" id="subscribeViaDivSubmit" name="subscribeViaDivSubmit" value="Subscribe" class="k-button k-primary" style="##kendoButtonStyle##">
					</form>
				  </div>
				  <br/>
				  </span> 
				</div>

			');
		}
	} else if (findNoCase('cfblogsFeedPod', arguments.contentTemplate)) {
		savecontent variable="contentPreview" {
			writeOutput('
				<div class="innerContentContainer k-content">
					<h3 class="topContent"><i class="fas fa-rss-square"></i> CfBlogs.org Feed</h3>
					<table align="center" class="k-content fixedPodTableWithWrap" width="100%" cellpadding="7" cellspacing="0">
					<tr class="k-content" height="35px;"> 
						<!--Create the nice borders after the first row.-->
						<td valign="top"><!--Display the content.--> 
						Ben Nadel<br/>
						<a href="https://www.bennadel.com/blog/4744-unreasonable-hospitality-by-will-guidara.htm" style="color:whitesmoke">Unreasonable Hospitality By Will Guidara</a><br /></td>
					  </tr>
					<tr class="k-alt" height="35px;"> 
						<!--Create the nice borders after the first row.-->
						<td align="left" valign="top" class="border"><!--Display the content.--> 
						ColdFusion<br/>
						<a href="https://coldfusion.adobe.com/2024/12/released-coldfusion-2023-and-2021-december-23th-2024-security-updates/" style="color:whitesmoke">RELEASED- ColdFusion 2023 and 2021 December 23rd, 2024 Security Updates</a><br /></td>
					  </tr>
					<tr class="k-content" height="35px;"> 
						<!--Create the nice borders after the first row.-->
						<td align="left" valign="top" class="border"><!--Display the content.--> 
						ColdFusion<br/>
						<a href="https://coldfusion.adobe.com/2024/12/released-coldfusion-2023-and-2021-december-23rd-2024-security-updates/" style="color:whitesmoke">RELEASED- ColdFusion 2023 and 2021 December 23rd, 2024 Security Updates</a><br /></td>
					  </tr>
					<tr class="k-alt" height="35px;"> 
						<!--Create the nice borders after the first row.-->
						<td align="left" valign="top" class="border"><!--Display the content.--> 
						Gregory''s Blog<br/>
						<a href="https://www.gregoryalexander.com/blog/2024/12/22/things-that-i-wish-i-had-known-before-setting-up-a-smart-home--a-smart-home-primer" style="color:whitesmoke">Things that I Wish I Had Known Before Setting Up a Smart Home - A Smart Home Primer</a><br /></td>
					  </tr>
					<tr class="k-content" height="35px;"> 
						<!--Create the nice borders after the first row.-->
						<td align="left" valign="top" class="border"><!--Display the content.--> 
						FusionReactor<br/>
						<a href="https://fusion-reactor.com/blog/fusionreactor-dominates-g2s-winter-2025-awards-with-multiple-leadership-recognitions/" style="color:whitesmoke">FusionReactor Dominates G2’s Winter 2025 Awards with Multiple Leadership Recognitions</a><br /></td>
					  </tr>
				  </table><br/>
				</div>
			');
		}
	} else if (findNoCase('recentPostsPod', arguments.contentTemplate)) {
		// Get the new recent posts
		recentPosts = application.blog.posts.getRecentPosts();
		savecontent variable="contentPreview" {
			writeOutput('
			
				<table align="center" class="k-content fixedPodTableWithWrap" width="100%" cellpadding="7" cellspacing="0">
					');
			if (not arrayLen(recentPosts)) {
				writeOutput('
						<tr>
							<td class="k-content">
							There are no recent posts.
							</td>
						</tr>
					');
			}
			// Set a loop counter to mimic ColdFusion's currentRow
			writeOutput('
				
				');
			param name="recentPostLoopCount" default="1";
			// Loop through the array
			writeOutput('
				
				');
			for (i = 1; i <= arrayLen(recentPosts); i++) {
				writeOutput('
					');
				cfsilent() {
					// Set the values.
					recentPostUuid = recentPosts[i]["PostUuid"];
					recentPostId = recentPosts[i]["PostId"];
					recentPostTitle = recentPosts[i]["Title"];
					// Create the link
					entryLink = application.blog.makeLink(
						isPage=recentPosts[i]["IsPage"], 
						postAlias=recentPosts[i]["PostAlias"], 
						datePosted=recentPosts[i]["DatePosted"]);
				}
				/*Create alternating rows in the table. The Kendo classes which we will use are k-alt and k-content.
						We will create a border between the rows if the current row is not the first row. */
				writeOutput('
					
					<tr class="' & iif(recentPostLoopCount MOD 2,DE('k-content'),DE('k-alt')) & '">
						
						');
				if (recentPostLoopCount eq 1) {
					writeOutput('
							<td>
						');
				} else {
					writeOutput('
							<td align="left" class="border" height="20px">
						');
				}
				writeOutput('
						<a href="' & entryLink & '" aria-label="' & recentPostTitle & '" ');
				if (darkTheme) {
					writeOutput('style="color:whitesmoke"');
				}
				// Who and when (2026-11-07, owner), as in Recent Comments: text only, no picture.
				writeOutput('>' & recentPostTitle & '</a>
						
						');
				recentPostAuthor = len(recentPosts[i]["DisplayName"] ?: "") ? recentPosts[i]["DisplayName"] : (recentPosts[i]["FullName"] ?: "");
				writeOutput('
						');
				recentPostDate = recentPosts[i]["DatePosted"];
				writeOutput('
						<span class="recentPostByline k-card-subtitle" style="display: block;">');
				if (len(recentPostAuthor)) {
					writeOutput(encodeForHtml(recentPostAuthor));
				}
				if (isDate(recentPostDate)) {
					if (len(recentPostAuthor)) {
						writeOutput(' &middot; ');
					}
					writeOutput('<time datetime="' & dateFormat(recentPostDate, 'yyyy-mm-dd') & '">' & dateFormat(recentPostDate, year(recentPostDate) eq year(now()) ? 'mmm d' : 'mmm d, yyyy') & '</time>');
				}
				writeOutput('</span>
						</td>
					</tr>
					
					');
				recentPostLoopCount = recentPostLoopCount + 1;
				writeOutput('
				');
			}
			writeOutput('
				</table>
			');
		}
	} else if (findNoCase('recentCommentsPod', arguments.contentTemplate)) {
		numComments = 5;
		// How many comments do you want to retrived to be displayed on the sidebar? Default value is 5.
		// Comment Settings.
		// How long do you want the comment to be?
		lenComment = "200";
		if (not application.includeDisqus) {
			// We will use the revised commenting interface that was built into Galaxie Blog
			getRecentComments = application.blog.comments.getRecentComments(numComments);
		}
		// (cfif application.includeDisqus)
		// Set the name of the element that will contain the recent disqus comments.
		recentCommentsElementId="recentCommentsDiv";
		// Set the padding for the avatar. Mobile is smaller than desktop.
		if (isMobileDevice) {
			avatarPadding = "3px 3px 3px 3px";
		} else {
			avatarPadding = "6px 6px 6px 6px";
		}
		savecontent variable="contentPreview" {
			writeOutput('
						
					<table align="center" class="k-content fixedPodTableWithWrap" width="100%" cellpadding="0" cellspacing="0">
				');
			if (not application.includeDisqus) {
				writeOutput('
					');
				if (not arrayLen(getRecentComments)) {
					writeOutput('
						<tr>
							<td class="k-content">
							There are no recent comments.
							</td>
						</tr>
					');
				}
				// (cfif not getComments.recordCount)
				// Set a loop counter to mimic ColdFusion's currentRow
				writeOutput('
					
					');
				param name="recentCommentLoopCount" default="1";
				// Loop through the array
				writeOutput('
					
					');
				for (i = 1; i <= arrayLen(getRecentComments); i++) {
					writeOutput('
						');
					cfsilent() {
						// Set the values.
						commentId =  getRecentComments[i]["CommentId"];
						commentUuid =  getRecentComments[i]["CommentUuid"];
						comment =  getRecentComments[i]["Comment"];
						commentPostId = getRecentComments[i]["PostId"];
						PostDatePosted = getRecentComments[i]["PostDatePosted"];
						commentPostUuiId = getRecentComments[i]["PostUuid"];
						commentPostAlias = getRecentComments[i]["PostAlias"];
						commentPostTitle = getRecentComments[i]["PostTitle"];
						commenterFullName = getRecentComments[i]["CommenterFullName"];
						commenterEmail = getRecentComments[i]["CommenterEmail"];
						commentDatePosted = getRecentComments[i]["DatePosted"];
						// Set the anchor link that will be wrapped around the title. There is extra logic required here as we need to grab this from various functions.
						// Set the link
						commentLink = application.blog.makeCommentLink(commentPostId, PostDatePosted, commentPostAlias, commentId);
						// Shorten and format the comment.
						// Without the formatting marks (5.03): **, ` and code fences mean nothing in a short preview.
						formattedComment = application.Udf.commentSnippet(comment);
						if (len(formattedComment) gt len(lenComment)) {
							formattedComment = left(formattedComment, lenComment);
						}
						formattedComment = application.Udf.replaceLinks(formattedComment,25);
						if (len(comment) gt lenComment) {
							formattedComment = formattedComment & "...";
						}
					}
					/* Create alternating rows in the table. The Kendo classes which we will use are k-alt and k-content.
						We will create a border between the rows if the current row is not the first row. */
					writeOutput('
					
					<tr class="' & iif(recentCommentLoopCount MOD 2,DE('k-content'),DE('k-alt')) & '" height="50px;">
						
						');
					if (recentCommentLoopCount eq 1) {
						writeOutput('
							<td valign="top">
						');
					} else {
						writeOutput('
							<td align="left" valign="top" class="border">
						');
					}
					/* Create the comment link
							See notes above the showComment function on index.cfm template for more information.  */
					writeOutput('
							
						');
					/* Lucee writes the text between the end of cfcatch and the end of cftry as part of the try (Adobe drops it); the text before the
					gravatar address was already written if gravatarUrl throws. Both kept as the tag version had them on Lucee. */
					try {
						writeOutput('
							<img src="');
						writeOutput(encodeForHtmlAttribute(application.Udf.gravatarUrl(commenterEmail)) & '" title="' & commenterFullName & '''s Gravatar" alt="' & commenterFullName & '''s Gravatar" border="0" class="avatar avatar-64 photo" height="64" width="64" align="left" style="padding: 5px"  />
							');
						writeOutput('
						');
					} catch (any cfcatch) {
						writeOutput('
							');
					}
					writeOutput('
							<a href="' & commentLink & '" aria-label="' & commentLink & '" style="display: block; padding-top: 10px; padding-bottom: 5px;');
					if (darkTheme) {
						writeOutput(' color:whitesmoke');
					}
					writeOutput('">' & commentPostTitle & ':</a>
							<span style="display: block; padding-bottom: 10px; color:');
					if (darkTheme) {
						writeOutput('whitesmoke');
					} else {
						writeOutput('black');
					}
					writeOutput('">' & formattedComment & '</span>
						</td>
					</tr>
					
					');
					recentCommentLoopCount = recentCommentLoopCount + 1;
					writeOutput('
					');
				}
				writeOutput('

			');
			} else {
				// (cfif not application.includeDisqus)
				// There are two ways to display the disqus recent comments: with an API key using the Disqus API, and without an API key using a recent comments widget. The method you take is up to you.
				writeOutput('

				 
				');
				if (application.disqusApiKey neq "") {
					// Comments will be displayed here.
					writeOutput('
						<tr>
							<td>
								
								<div id="' & recentCommentsElementId & '"></div>
							</td>
						</tr>
				');
				} else {
					// (cfif application.disqusApiKey neq "")
					// We are using the recent comments widget.
					writeOutput('
					<tr class="k-content" height="75px;">
						<td align="left" valign="top" id="removeUlPadding">
							
							<script type="text/javascript" src="https://' & application.disqusBlogIdentifier & '.disqus.com/recent_comments_widget.js?num_items=' & numComments & '&hide_avatars=0&avatar_size=40&excerpt_length=100"></script>
						</td>
					</tr>
				');
				}
				// (cfif application.disqusApiKey neq "")
				writeOutput('
			');
			}
			// (cfif not application.includeDisqus)
			writeOutput('				
				</table>
				<br/>
			');
		}
	} else if (findNoCase('categoriesPod', arguments.contentTemplate)) {
		savecontent variable="contentPreview" {
			writeOutput('
				
				');
			categories = application.blog.categories.getCategories(parentCategory=1);
			writeOutput('
	
				<table align="center" class="k-content fixedPodTable" width="100%" cellpadding="0" cellspacing="0">
				');
			if (not arrayLen(categories)) {
				writeOutput('
					<tr><td>There are no Category Archives.</td></tr>
				');
			}
			writeOutput('
				');
			for (i = 1; i <= arrayLen(categories); i++) {
				writeOutput('
					');
				cfsilent() {
					try {
						// Extract the values from the category array
						categoryId = categories[i]["CategoryId"];
						categoryUuid = categories[i]["CategoryUuid"];
						category = categories[i]["Category"];
						categoryPostCount = categories[i]["PostCount"];
						categoryLink = application.blog.makeCategoryLink(categoryId);
						param name="categoryRowCount" default="1";
					} catch (any cfcatch) {
						error = 'Error trying to render Archive Pod';
					}
				}
				writeOutput('
					
				');
				if (isNumeric(categoryPostCount) and categoryPostCount gt 0) {
					/* Create alternating rows in the table. The Kendo classes which we will use are k-alt and k-content.
						We will create a border between the rows if the current row is not the first row. */
					writeOutput('
					<tr class="' & iif(categoryRowCount MOD 2,DE('k-content'),DE('k-alt')) & '">
						
						');
					if (i eq 1) {
						writeOutput('
							<td>
						');
					} else {
						writeOutput('
							<td align="left" class="border" height="20px">
						');
					}
					writeOutput('
						<a href="' & categoryLink & '" title="' & category & ' RSS" ');
					if (darkTheme) {
						writeOutput('style="color:whitesmoke"');
					}
					writeOutput('>' & category & ' (' & categoryPostCount & ')</a> [<a href="' & application.baseUrl & '/rss.cfm?mode=full&amp;mode2=cat&amp;catid=' & categoryId & '" rel="noindex,nofollow" ');
					if (darkTheme) {
						writeOutput('style="color:whitesmoke"');
					}
					// Increment our counter
					writeOutput('>RSS</a>]
						</td>
					</tr>
					
					');
					categoryRowCount = categoryRowCount + 1;
					writeOutput('
				');
				}
				// (cfif isNumeric(categoryPostCount) and categoryPostCount gt 0)
				writeOutput('
					
				');
			}
			writeOutput('
				</table>
				<br/>
				
			');
		}
	} else if (findNoCase('monthlyArchivesPod', arguments.contentTemplate)) {
		// Is there a URL rewrite rule in place? If so, we need to eliminate the 'index.cfm' string from all of our links. A rewrite rule on the server allows the blog owners to to obsfucate the 'index.cfm' string from the URL. This setting is in the application.cfc template.
		if (application.serverRewriteRuleInPlace) {
			thisUrl = replaceNoCase(application.baseUrl, '/index.cfm', '');
		} else {
			thisUrl = application.baseUrl;
		}
		savecontent variable="contentPreview" {
			// get the last 5 years by default. If you want all months/years, remove the param
			writeOutput('					
					
				
				');
			getMonthlyArchives = application.blog.posts.getArchives(archiveYears=5);
			writeOutput('

				<table align="center" class="k-content fixedPodTable" width="100%" cellpadding="0" cellspacing="0">
				');
			if (not arrayLen(getMonthlyArchives)) {
				writeOutput('
					<tr><td>There are no Monthly Archives.</td></tr>
				');
			}
			// Loop through the month archives ORM object.
			writeOutput('
				
				');
			for (i = 1; i <= arrayLen(getMonthlyArchives); i++) {
				writeOutput('
					');
				cfsilent() {
					// Extract the values from the array.
					previousMonths = getMonthlyArchives[i]["PreviousMonths"];
					previousYears = getMonthlyArchives[i]["PreviousYears"];
					entryCount = getMonthlyArchives[i]["EntryCount"];
				}
				/*Create alternating rows in the table. The Kendo classes which we will use are k-alt and k-content.
						We will create a border between the rows if the current row is not the first row. */
				writeOutput('
					<tr class="##iif(i MOD 2,DE(''k-content''),DE(''k-alt''))##">
						
						');
				if (i eq 1) {
					writeOutput('
							<td>
						');
				} else {
					writeOutput('
							<td align="left" class="border" height="20px">
						');
				}
				// "/" before "?" (2026-11-17): without it, on a blog at the root of its domain the link was relative and pointed at the current page with the month added (Application.cfc moveMonthArchiveToHome).
				writeOutput('
						
						
						<a href="' & thisUrl & '/?mode=month&amp;month=' & previousMonths & '&amp;year=' & previousYears & '" aria-label="' & monthAsString(previousMonths) & ' ' & previousYears & ' (' & entryCount & ')" ');
				if (darkTheme) {
					writeOutput('style="color:whitesmoke"');
				}
				writeOutput('>' & monthAsString(previousMonths) & ' ' & previousYears & ' (' & entryCount & ')</a>
						
						</td>
					</tr>	
				');
			}
			writeOutput('
				</table>
				<br/>
			
			');
		}
	} else if (findNoCase('compositeFooter', arguments.contentTemplate)) {
		footerImage = getTheme[1]["FooterImage"];
		// Note: spans and footer tags are stripped by tinymce and are not included in the preview
		savecontent variable="contentPreview" {
			// A neutral starting point for the owner's own footer. The Galaxie Blog version and copyright lines are added under every footer automatically by footer.cfm, so they are not part of this content. (This used to be gregoryalexander.com's own footer text, which every new blog inherited.)
			writeOutput('
			
				<img src="' & application.baseUrl & footerImage & '" alt="Footer Logo" style="display: block; margin-left: auto; margin-right: auto;" />

				
				<p>Thanks for visiting ' & encodeForHtml(application.BlogDbObj.getBlogTitle()) & '!</p>

			');
		}
	} else if (findNoCase('customFooterHtml', arguments.contentTemplate)) {
		tailEndScripts = getTheme[1]["TailEndScripts"];
		savecontent variable="contentPreview" {
			writeOutput('
				
				' & tailEndScripts & '
				
			');
		}
	}
	// (cfelseif findNoCase('compositeFooter', arguments.contentTemplate))
	return contentPreview;
}

// customHeaderHtml (this word stood alone at the end of the tag version, outside any function; output="false" kept it from showing)
}
