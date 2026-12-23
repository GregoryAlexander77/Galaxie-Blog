<cfif not application.kendoCommercial>
	<!--- Include the stylesheet for the theme for jsGrid. The Kendo grid stylsheet will be included if we are using the commerial version of Kendo --->
	<cfinclude template="#application.baseUrl#/assets/libs/jsGrid/kendoThemeCss.cfm">
</cfif>
<cfsilent>

<!--- Get a CSRF token for the Refresh Site / Reload ORM Objects icons below. forceNew=false reuses the
	existing session token (matching the same csrfGenerateToken("admin", false) call used in
	adminInterface.cfm and latestVersionCheck.cfm) rather than minting a new one. --->
<cfset csrfToken = csrfGenerateToken("admin", false)>

<!--- Clean up the logs: delete records that fall outside of the retention period. Tidying the logs must never stop the admin home
from opening (2026-10-20). 2026-10-23: it ran on EVERY load of the admin home, and its deletes (the referrer one checks the whole
visitor log) made every page of every blog on the server wait whenever the admin was opened, worse with two loads at once. Now it runs
at most once a day, one at a time, in the background. --->
<cfif not structKeyExists(application, "logCleanupStarted") or dateDiff("h", application.logCleanupStarted, now()) gte 24>
	<cflock name="galaxieLogCleanup#application.applicationName#" type="exclusive" timeout="1" throwOnTimeout="false">
		<cfif not structKeyExists(application, "logCleanupStarted") or dateDiff("h", application.logCleanupStarted, now()) gte 24>
			<cfset application.logCleanupStarted = now()>
			<cfthread name="galaxieLogCleanup#getTickCount()#" action="run">
				<cfscript>
					try {
						application.blog.visitors.cleanUpLogs();
					} catch (any cfcatch) {
						cflog(file="galaxieBlogErrors", type="warning", text=(request.galaxieLogSite ?: "") & "cleanUpLogs failed: #cfcatch.message#");
					}
				</cfscript>
			</cfthread>
		</cfif>
	</cflock>
</cfif>
	
<!--- Get roles and capabilities. This is used to determine what to display depending upon the permissions --->
<!--- Get the list of roles (a user should only be one role at in V2). We can either extract a roleId list, or a role list. Here, we want to get the actual role name (roleList) --->
<cfscript>
	currentUserRole = application.blog.users.getUserBlogRoles(session.userName, 'roleList');
	// Manage Documents (2026-12-17): made, and given to Administrators, the first time anyone opens the admin home.
	application.blog.getDocuments().ensureCapability();
	// Approve Releases (2026-12-19c): made, and given to Administrators, the first time the admin home opens with releaseUpdater=yes.
	try { createObject("component", application.modelsComponentPath & ".services.ReleaseApproval").init().ensureCapability(); } catch (any releaseCapabilityError) {}
	// Return a list of capabilities. We need this to determine whether to show the log button that displays all of the user logins (by looking at the editUser capability)
	currentUserCapabilityList = application.blog.users.getCapabilitiesByRole(currentUserRole, 'capabilityList');
	// A session from before Approve Releases was given to the person's role doesn't have it, and the approval window stayed shut
	// without a word (2026-12-23, owner on GA: "that url does nothing?"). The admin home reads the person's roles afresh above, so
	// when those have it and the session doesn't, the session's roles and capabilities are read again, for this person only.
	if (listFindNoCase(currentUserCapabilityList, 'ApproveReleases') and not application.blog.users.sessionMay('ApproveReleases') and structKeyExists(session, "capabilityList")) {
		session.roles = currentUserRole;
		session.capabilityList = currentUserCapabilityList;
		session.capabilityIdList = application.blog.users.getCapabilitiesByRole(currentUserRole, 'capabilityIdList');
	}
	// The privacy page (2026-10-31, Privacy.cfc): made once, the first time someone who may change the site's pages opens the admin
	// home. A failure here never stops the admin home.
	if (listFindNoCase(currentUserCapabilityList, 'EditPage') or listFindNoCase(currentUserCapabilityList, 'EditPost') or listFindNoCase(currentUserCapabilityList, 'EditServerSetting')) {
		try {
			application.blog.getPrivacy().ensurePage(val(session.userId ?: 0));
		} catch (any cfcatch) {
			cflog(file="galaxieBlogErrors", type="warning", text=(request.galaxieLogSite ?: "") & "Privacy page not made: #cfcatch.message#");
		}
	}
	// Determine if the post should be shown
	// An icon whose list would be empty opens the window to add the first one instead (owner, 10-16), eg. Forms opens a new
	// form when there are none. One query counts them; if it fails, every icon opens its list as before.
	adminHomeCounts = { posts: -1, pages: -1, collections: -1, forms: -1, events: -1, categories: -1, tags: -1, subscribers: -1 };
	try {
		adminHomeCountQuery = queryExecute("
		SELECT
			(SELECT COUNT(*) FROM Post WHERE BlogRef = :blogId AND IsPage = #application.sqlFalse# AND Remove = #application.sqlFalse#) AS PostCount,
			(SELECT COUNT(*) FROM Post WHERE BlogRef = :blogId AND IsPage = #application.sqlTrue# AND Remove = #application.sqlFalse#) AS PageCount,
			(SELECT COUNT(*) FROM PageCollection WHERE BlogRef = :blogId) AS CollectionCount,
			(SELECT COUNT(*) FROM WebForm WHERE BlogRef = :blogId) AS FormCount,
			(SELECT COUNT(*) FROM BlogEvent WHERE BlogRef = :blogId) AS EventCount,
			(SELECT COUNT(*) FROM Category WHERE BlogRef = :blogId) AS CategoryCount,
			(SELECT COUNT(*) FROM Tag WHERE BlogRef = :blogId) AS TagCount,
			(SELECT COUNT(*) FROM Subscriber WHERE BlogRef = :blogId) AS SubscriberCount",
		{ blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" } }, { datasource = application.dsn });
		adminHomeCounts = {
		posts: val(adminHomeCountQuery.PostCount), pages: val(adminHomeCountQuery.PageCount), collections: val(adminHomeCountQuery.CollectionCount),
		forms: val(adminHomeCountQuery.FormCount), events: val(adminHomeCountQuery.EventCount), categories: val(adminHomeCountQuery.CategoryCount),
		tags: val(adminHomeCountQuery.TagCount), subscribers: val(adminHomeCountQuery.SubscriberCount)
	};
	} catch (any cfcatch) {
		// Keep the lists.
	}
	// Each icon shows when its window opens for this role (2026-12-16): the same list of rules as the windows themselves, in
	// models/services/Users.cfc adminWindowCapabilities. Make something new: Create Post.
	adminHomeMayCreate = application.blog.users.sessionMay('AddPost');
	// An Author writes articles, not pages (2026-12-16).
	adminHomeOwnPostsOnly = application.blog.users.sessionPostRights().ownOnly;
	// Create an empty list
	param name="iconList" type="string" default="";
	param name="titleList" type="string" default="";
	param name="linkList" type="string" default="";
	param name="imageList" type="string" default="";
	// Append the values to the list
	// See if the posts should be shown
	if (adminHomeMayCreate) {
		iconList = listAppend(iconList, 'addPost');
		titleList = listAppend(titleList, 'Create Post');
		linkList = listAppend(linkList, "javascript:createAdminInterfaceWindow(24);");
		imageList = listAppend(imageList, "/images/icons/post.png");
	}
	if (application.blog.users.windowOpens(5)) {
		iconList = listAppend(iconList, 'Posts');
		titleList = listAppend(titleList, 'Posts');
		linkList = listAppend(linkList, adminHomeCounts.posts eq 0 and adminHomeMayCreate ? "javascript:createAdminInterfaceWindow(24);" : "javascript:createAdminInterfaceWindow(5);");
		imageList = listAppend(imageList, "/images/icons/posts.png");
	}
	// A direct shortcut into the same 3-way New chooser (createAdminInterfaceWindow(24,...)) used by "Create Post" above,
	// pre-selecting the Page radio instead of leaving the owner to land on Post and switch it manually - was parked earlier
	// ("don't do it now") and is being added now.
	if (not adminHomeOwnPostsOnly and adminHomeMayCreate) {
		iconList = listAppend(iconList, 'CreatePage');
		titleList = listAppend(titleList, 'Create Page');
		// iconList/titleList/linkList/imageList are plain comma-delimited lists, so a literal comma inside an appended
		// value (as in a multi-argument createAdminInterfaceWindow(24,'newPage') call) silently splits into an extra list
		// item and desyncs every icon after it by one position. Use the HTML entity &#44; instead of a literal comma - the
		// browser decodes it back to a comma when parsing the href attribute, so the executed JS is unaffected.
		linkList = listAppend(linkList, "javascript:createAdminInterfaceWindow(24&##44;'newPage');");
		imageList = listAppend(imageList, "/images/icons/newPage.gif");
	}
	if (not adminHomeOwnPostsOnly and application.blog.users.windowOpens(57)) {
		iconList = listAppend(iconList, 'Pages');
		titleList = listAppend(titleList, 'Pages');
		linkList = listAppend(linkList, adminHomeCounts.pages eq 0 and adminHomeMayCreate ? "javascript:createAdminInterfaceWindow(24&##44;'newPage');" : "javascript:createAdminInterfaceWindow(57);");
		imageList = listAppend(imageList, "/images/icons/pages2.gif");   // the owner's Pages icon (2026-12-18)
	}
	// A third shortcut into the same 3-way New chooser used by "Create Post"/"Create Page" above, pre-selecting the
	// Page Collection radio - completes the Create Post/Posts, Create Page/Pages, Create Page Collection/Page Collections
	// grouping. Placed right after Pages, with Page Collections (moved down from its old spot near Blog Options) right
	// next to it, same &#44; comma-escaping trick "Create Page" already uses.
	if (adminHomeMayCreate and application.blog.users.windowOpens(72)) {
		iconList = listAppend(iconList, 'CreatePageCollection');
		titleList = listAppend(titleList, 'Create Page Collection');
		linkList = listAppend(linkList, "javascript:createAdminInterfaceWindow(24&##44;'newPageCollection');");
		imageList = listAppend(imageList, "/images/icons/newCollection.gif");
	}
	if (application.blog.users.windowOpens(68)) {
		iconList = listAppend(iconList, 'ConfigurePageCollections');
		titleList = listAppend(titleList, 'Page Collections');
		// Always the grid (owner, 2026-12-09): it has a Create New Page Collection button at the top, and the Create Page
		// Collection icon next to this one already opens the form. Opening the form when the count was 0 confused the owner on GA.
		linkList = listAppend(linkList, "javascript:createAdminInterfaceWindow(68);");
		imageList = listAppend(imageList, "/images/icons/pageCollection.gif");
	}
	// Configure Homepage - the global "what shows as homepage" toggle. Moved here 2026-10-18 (owner), right after Page
	// Collections and before Configure Menu, so the homepage and menu settings sit together.
	if (application.blog.users.sessionMay('EditServerSetting') and application.blog.users.windowOpens(70)) {
		iconList = listAppend(iconList, 'ConfigureHomepage');
		titleList = listAppend(titleList, 'Configure Homepage');
		linkList = listAppend(linkList, "javascript:createAdminInterfaceWindow(70);");
		imageList = listAppend(imageList, "/images/icons/configureSite.gif");
	}
	// Configure Menu (2026-10-10, 4.8): the owner's Menu links and the top menu's names. Same capability as Themes.
	if (application.blog.users.windowOpens(82)) {
		iconList = listAppend(iconList, 'ConfigureMenu');
		titleList = listAppend(titleList, 'Configure Menu');
		linkList = listAppend(linkList, "javascript:createAdminInterfaceWindow(82);");
		imageList = listAppend(imageList, "/images/icons/configureMenu.gif");
	}
	// Scenes (2026-10-19, Galaxie 5): the scrolling heroes for posts and pages. Used in posts, so the same capability as editing posts.
	if (application.blog.users.windowOpens(106)) {
		iconList = listAppend(iconList, 'Scenes');
		titleList = listAppend(titleList, 'Scenes');
		linkList = listAppend(linkList, "javascript:createAdminInterfaceWindow(106);");
		imageList = listAppend(imageList, "/images/icons/scenes.gif");
	}
	// Forms (2026-10-13): forms the blog owner builds and places in posts. They collect visitors' personal details, so the
	// same capability as Blog Settings.
	if (application.blog.users.windowOpens(83)) {
		iconList = listAppend(iconList, 'Forms');
		titleList = listAppend(titleList, 'Forms');
		linkList = listAppend(linkList, adminHomeCounts.forms eq 0 ? "javascript:createAdminInterfaceWindow(84&##44;0);" : "javascript:createAdminInterfaceWindow(83);");
		imageList = listAppend(imageList, "/images/icons/forms.gif");
	}
	// Bookings (2026-10-14): appointments visitors book with the blog owner. Same capability as Forms (visitors' personal
	// details).
	if (application.blog.users.windowOpens(87)) {
		iconList = listAppend(iconList, 'Bookings');
		titleList = listAppend(titleList, 'Bookings');
		linkList = listAppend(linkList, "javascript:createAdminInterfaceWindow(87);");
		imageList = listAppend(imageList, "/images/icons/bookings.gif");
	}
	// The shop (2026-10-21): products and orders. Orders hold buyers' names, emails and addresses, so the same capability as Forms.
	if (application.blog.users.windowOpens(111)) {
		// Called Shop, not Products (owner, 10-22): the window holds the shop's settings and pages as well as its products.
		iconList = listAppend(iconList, 'Shop');
		titleList = listAppend(titleList, 'Shop');
		linkList = listAppend(linkList, "javascript:createAdminInterfaceWindow(111);");
		imageList = listAppend(imageList, "/images/icons/shop.gif");
		iconList = listAppend(iconList, 'Orders');
		titleList = listAppend(titleList, 'Orders');
		linkList = listAppend(linkList, "javascript:createAdminInterfaceWindow(113&##44;'paid');");
		imageList = listAppend(imageList, "/images/icons/shopOrders.svg");
	}
	// Events (2026-10-15): posts that are events, and who signed up. Made from a post, so the same capability as editing posts.
	if (application.blog.users.windowOpens(101)) {
		iconList = listAppend(iconList, 'Events');
		titleList = listAppend(titleList, 'Events');
		linkList = listAppend(linkList, adminHomeCounts.events eq 0 and adminHomeMayCreate ? "javascript:createAdminInterfaceWindow(24&##44;'newEvent');" : "javascript:createAdminInterfaceWindow(101);");
		imageList = listAppend(imageList, "/images/icons/event.gif");
	}
	// Don't include the comment interface with Disqus
	if (not application.includeDisqus and application.blog.users.windowOpens(1)) {
		iconList = listAppend(iconList, 'Comments');
		titleList = listAppend(titleList, 'Comments');
		linkList = listAppend(linkList, "javascript:createAdminInterfaceWindow(1);");
		imageList = listAppend(imageList, "/images/icons/comments.png");
	}
	if (application.blog.users.windowOpens(25)) {
		// Categories
		iconList = listAppend(iconList, 'Categories');
		titleList = listAppend(titleList, 'Categories');
		linkList = listAppend(linkList, adminHomeCounts.categories eq 0 ? "javascript:createAdminInterfaceWindow(12);" : "javascript:createAdminInterfaceWindow(25);");
		imageList = listAppend(imageList, "/images/icons/categories.png");
	}
	if (application.blog.users.windowOpens(50)) {
		iconList = listAppend(iconList, 'Tags');
		titleList = listAppend(titleList, 'Tags');
		linkList = listAppend(linkList, adminHomeCounts.tags eq 0 ? "javascript:createAdminInterfaceWindow(49);" : "javascript:createAdminInterfaceWindow(50);");
		imageList = listAppend(imageList, "/images/icons/tags.png");
	}
	if (application.blog.users.windowOpens(33)) {
		iconList = listAppend(iconList, 'Fonts');
		titleList = listAppend(titleList, 'Fonts');
		linkList = listAppend(linkList, "javascript:createAdminInterfaceWindow(33);");
		imageList = listAppend(imageList, "/images/icons/fonts.png");
	}
	if (application.blog.users.windowOpens(26)) {
		iconList = listAppend(iconList, 'Subscriber');
		titleList = listAppend(titleList, 'Subscribers');
		linkList = listAppend(linkList, adminHomeCounts.subscribers eq 0 ? "javascript:createAdminInterfaceWindow(27);" : "javascript:createAdminInterfaceWindow(26);");
		imageList = listAppend(imageList, "/images/icons/subscriber.png");
	}
	if (application.blog.users.windowOpens(28)) {
		iconList = listAppend(iconList, 'Users');
		titleList = listAppend(titleList, 'Users');
		linkList = listAppend(linkList, "javascript:createAdminInterfaceWindow(28);");
		imageList = listAppend(imageList, "/images/icons/users.png");
	}
	// Roles (2026-12-10, owner): what each role may do, and roles of your own (window 136). Administrators only: a role decides what
	// people may do. Icon: role.gif (owner, 12-16).
	if (application.blog.users.windowOpens(136)) {
		iconList = listAppend(iconList, 'Roles');
		titleList = listAppend(titleList, 'Roles');
		linkList = listAppend(linkList, "javascript:createAdminInterfaceWindow(136);");
		imageList = listAppend(imageList, "/images/icons/role.gif");
	}
	// Sign-in Options (2026-11-13, owner): Windows sign-in (window 127). Administrators only: it decides who can become one.
	// Icon: signUp.gif (owner, 11-14).
	if (application.blog.users.windowOpens(127)) {
		iconList = listAppend(iconList, 'SignInOptions');
		titleList = listAppend(titleList, 'Sign-in Options (Optional)');
		linkList = listAppend(linkList, "javascript:createAdminInterfaceWindow(127);");
		imageList = listAppend(imageList, "/images/icons/signUp.gif");
	}
	// Integrations (2026-11-22, owner: public API design step 2): outgoing webhooks (window 133). Manage Settings, as the window asks:
	// a webhook sends the blog's events to another service. Icon: resources.gif FOR NOW - the owner picks the icon.
	if (application.blog.users.windowOpens(133)) {
		iconList = listAppend(iconList, 'Integrations');
		titleList = listAppend(titleList, 'Integrations (Optional)');
		linkList = listAppend(linkList, "javascript:createAdminInterfaceWindow(133);");
		imageList = listAppend(imageList, "/images/icons/integrations.gif");
	}
	// Plugins (2026-11-23, owner: public API design step 4, window 134). Icon: resources.gif FOR NOW - the owner
	// picks the icon (with Integrations, around Dec 1).
	if (application.blog.users.windowOpens(134)) {
		iconList = listAppend(iconList, 'Plugins');
		titleList = listAppend(titleList, 'Plugins (Optional)');
		linkList = listAppend(linkList, "javascript:createAdminInterfaceWindow(134);");
		imageList = listAppend(imageList, "/images/icons/plugin.gif");
	}
	// The People icon (2026-10-16) was removed 2026-10-17: profiles on the site are part of Members now, which uses its people.gif (owner).
	// Members (2026-10-17): everyone who isn't running the blog - accounts, subscribers, bookings, sign-ups, forms and profiles on the site (window 97). Icon: people.gif (owner, 10-17).
	if (application.blog.users.windowOpens(97)) {
		iconList = listAppend(iconList, 'Members');
		titleList = listAppend(titleList, 'Members');
		linkList = listAppend(linkList, "javascript:createAdminInterfaceWindow(97);");
		imageList = listAppend(imageList, "/images/icons/people.gif");
		// Member Groups (window 132; owner, 2026-12-03). Icon: members.gif.
		if (structKeyExists(application, "memberGroups")) {
			iconList = listAppend(iconList, 'MemberGroups');
			titleList = listAppend(titleList, 'Member Groups');
			linkList = listAppend(linkList, "javascript:createAdminInterfaceWindow(132);");
			imageList = listAppend(imageList, "/images/icons/members.gif");
		}
	}
	// Trusted Commenters (window 125; owner, 2026-12-12: it was only reached from Blog Options > Member Accounts and a member's detail
	// window). Members whose comments are approved straight away. The same capability as the window's API (api/Comments.cfc: EditComment).
	// Icon: comments.gif (Comments uses comments.png).
	if (application.blog.users.windowOpens(125)) {
		iconList = listAppend(iconList, 'TrustedCommenters');
		titleList = listAppend(titleList, 'Trusted Commenters');
		linkList = listAppend(linkList, "javascript:createAdminInterfaceWindow(125);");
		imageList = listAppend(imageList, "/images/icons/comments.gif");
	}
	// Every user has a profile
	iconList = listAppend(iconList, 'userProfile');
	titleList = listAppend(titleList, 'User Profile');
	linkList = listAppend(linkList, "javascript:createAdminInterfaceWindow(7);");
	imageList = listAppend(imageList, "/images/icons/userProfile.gif");
	// Site Wizard (5.0, 2026-10-19): the wizard that makes a new install the owner's own site - a full page, not a window.
	// Icon: siteWizard.gif, the owner's own (2026-12-09).
	if (listFindNoCase(currentUserCapabilityList, 'EditServerSetting') gt 0) {
		iconList = listAppend(iconList, 'SiteSetup');
		titleList = listAppend(titleList, 'Site Wizard');
		linkList = listAppend(linkList, application.baseUrl & "/admin/setup.cfm");
		imageList = listAppend(imageList, "/images/icons/siteWizard.gif");
	}
	if (application.blog.users.windowOpens(38)) {
		iconList = listAppend(iconList, 'BlogOptions');
		titleList = listAppend(titleList, 'Blog Options');
		linkList = listAppend(linkList, "javascript:createAdminInterfaceWindow(38);");
		imageList = listAppend(imageList, "/images/icons/settings.gif");
	}
	if (application.blog.users.windowOpens(39)) {
		iconList = listAppend(iconList, 'BlogSettings');
		titleList = listAppend(titleList, 'Blog Settings');
		linkList = listAppend(linkList, "javascript:createAdminInterfaceWindow(39);");
		imageList = listAppend(imageList, "/images/icons/serverSettings.gif");
	}
	// Languages (5.35): the languages the blog offers its readers (window 160, admin/adminInterface/languages.cfm). Icon: settings.gif until
	// there is one of its own.
	if (application.blog.users.windowOpens(160)) {
		iconList = listAppend(iconList, 'Languages');
		titleList = listAppend(titleList, 'Languages');
		linkList = listAppend(linkList, "javascript:createAdminInterfaceWindow(160);");
		imageList = listAppend(imageList, fileExists(expandPath(application.baseUrl & "/images/icons/languages.gif")) ? "/images/icons/languages.gif" : "/images/icons/settings.gif");
	}
	if (application.blog.users.windowOpens(110)) {
		iconList = listAppend(iconList, 'Themes');
		titleList = listAppend(titleList, 'Themes & Content');
		// 5.0: the Themes window (110) - themes, branding, content and custom code. It links to the old screen (29) for the rest.
		linkList = listAppend(linkList, "javascript:createAdminInterfaceWindow(110);");
		imageList = listAppend(imageList, "/images/icons/themes.png");
	}
	// There are occassional ORM lock issues on occassion since the logging requires capturing data for each visitor
	if (application.blog.users.windowOpens(48)) {
		// Visitor Log
		iconList = listAppend(iconList, 'VisitorLog');
		titleList = listAppend(titleList, 'Visitor Log');
		linkList = listAppend(linkList, "javascript:createAdminInterfaceWindow(48);");
		imageList = listAppend(imageList, "/images/icons/visitorLog.gif");
	}
	// Traffic Sources (2026-10-25, owner): the sites people came from, the last 30 days. Its data is the Visitor Log's (EditUser).
	if (application.blog.users.windowOpens(117)) {
		iconList = listAppend(iconList, 'TrafficSources');
		titleList = listAppend(titleList, 'Traffic Sources');
		// No second argument: linkList is a comma list, so a comma here split the link and shifted the icons after it (the window
		// opens at 30 days by default).
		linkList = listAppend(linkList, "javascript:createAdminInterfaceWindow(117);");
		imageList = listAppend(imageList, "/images/icons/trafficSources.gif");
	}
	// Statistics (2026-12-17, owner): charts of visits, reads, sources, posts, countries and engagement over a period. The Visitor Log's rights (EditUser).
	if (application.blog.users.windowOpens(138)) {
		iconList = listAppend(iconList, 'Statistics');
		titleList = listAppend(titleList, 'Statistics');
		linkList = listAppend(linkList, "javascript:createAdminInterfaceWindow(138);");
		imageList = listAppend(imageList, "/images/icons/statistics.png");
	}
	// Visitor paths (2026-12-20, owner): only while they are on (Blog Options, Logging). The Visitor Log's rights (EditUser).
	if (application.blog.users.windowOpens(150) and application.blog.getVisitorPaths().isOn()) {
		iconList = listAppend(iconList, 'VisitorPaths');
		titleList = listAppend(titleList, 'Visitor Paths');
		linkList = listAppend(linkList, "javascript:createAdminInterfaceWindow(150);");
		imageList = listAppend(imageList, "/images/icons/visitorLog.gif");
	}
	// Email Log (2026-10-31, owner): what the blog sent. The same rights as the Error Log (EditUser).
	if (application.blog.users.windowOpens(118)) {
		iconList = listAppend(iconList, 'EmailLog');
		titleList = listAppend(titleList, 'Email Log');
		linkList = listAppend(linkList, "javascript:createAdminInterfaceWindow(118);");
		imageList = listAppend(imageList, "/images/icons/emailLog.gif");
	}
	// Notification Log (2026-11-16, owner): every notification sent, for debugging. The same rights as the Email Log (EditUser).
	// Icon: notificationLog.gif (owner, 11-18).
	if (application.blog.users.windowOpens(128)) {
		iconList = listAppend(iconList, 'NotificationLog');
		titleList = listAppend(titleList, 'Notification Log');
		linkList = listAppend(linkList, "javascript:createAdminInterfaceWindow(128);");
		imageList = listAppend(imageList, "/images/icons/notificationLog.gif");
	}
	if (application.blog.users.windowOpens(66)) {
		// Ban Visitors by IP address or HTTP User-Agent string
		iconList = listAppend(iconList, 'BanVisitors');
		titleList = listAppend(titleList, 'Ban Visitors');
		linkList = listAppend(linkList, "javascript:createAdminInterfaceWindow(66);");
		imageList = listAppend(imageList, "/images/icons/banUser.gif");
	}
	if (application.blog.users.windowOpens(67)) {
		// Grid of anonymous visitors currently blocked by a banned IP address or User-Agent
		iconList = listAppend(iconList, 'BannedUsers');
		titleList = listAppend(titleList, 'Banned Users');
		linkList = listAppend(linkList, "javascript:createAdminInterfaceWindow(67);");
		imageList = listAppend(imageList, "/images/icons/banUserGrid.gif");
	}
	if (application.blog.users.windowOpens(58)) {
		// Visitor Log
		iconList = listAppend(iconList, 'AdminLog');
		titleList = listAppend(titleList, 'Admin Log');
		linkList = listAppend(linkList, "javascript:createAdminInterfaceWindow(58);");
		imageList = listAppend(imageList, "/images/icons/adminLog.gif");
	}
	// Member Log (2026-10-17, owner): every time a member signed in (window 105, admin/adminInterface/memberSignIns.cfm). Icon: userLog.gif (owner).
	if (application.blog.users.windowOpens(105)) {
		iconList = listAppend(iconList, 'MemberLog');
		titleList = listAppend(titleList, 'Member Log');
		// No comma: linkList is a comma-separated list. No member (optArgs) means everyone's sign-ins.
		linkList = listAppend(linkList, "javascript:createAdminInterfaceWindow(105);");
		imageList = listAppend(imageList, "/images/icons/userLog.gif");
	}
	if (application.blog.users.windowOpens(59)) {
		// Visitor Log
		iconList = listAppend(iconList, 'ErrorLog');
		titleList = listAppend(titleList, 'Error Log');
		linkList = listAppend(linkList, "javascript:createAdminInterfaceWindow(59);");
		imageList = listAppend(imageList, "/images/icons/errorLog.gif");
	}
	if (application.blog.users.windowOpens(62)) {
		// Reaaction Log
		iconList = listAppend(iconList, 'reactionLog');
		titleList = listAppend(titleList, 'Reaction Log');
		linkList = listAppend(linkList, "javascript:createAdminInterfaceWindow(62);");
		imageList = listAppend(imageList, "/images/icons/likes.gif");
	}
	if (application.blog.users.windowOpens(61)) {
		// Visitor Log
		iconList = listAppend(iconList, 'SearchQuery');
		titleList = listAppend(titleList, 'Search Queries');
		linkList = listAppend(linkList, "javascript:createAdminInterfaceWindow(61);");
		imageList = listAppend(imageList, "/images/icons/searchQuery.gif");
	}
	if (application.blog.users.windowOpens(41)) {
		iconList = listAppend(iconList, 'ImportData');
		titleList = listAppend(titleList, 'Backup&##44; Import and Export');
		// &##44;: a comma would split the list (see above).
		linkList = listAppend(linkList, "javascript:createAdminInterfaceWindow(41);");
		imageList = listAppend(imageList, "/images/icons/import.png");
	}
	if (application.blog.users.windowOpens(40)) {
		iconList = listAppend(iconList, 'BlogUpdate');
		// Let the administrator know when the files are newer than the database. See DatabaseUpdater.cfc
		if (isDefined("application.dbBlogVersion") and val(application.dbBlogVersion) lt val(application.blog.getVersion())) {
			titleList = listAppend(titleList, 'Blog Updates (update needed)');
		} else {
			titleList = listAppend(titleList, 'Blog Updates');
		}
		linkList = listAppend(linkList, "javascript:createAdminInterfaceWindow(40);");
		imageList = listAppend(imageList, "/images/icons/blogUpdates.gif");
	}
	// Note: this used to be a plain href to "#application.baseUrl#/?reinit=1", which navigated the
	// whole browser away from the admin page to reinitialize the site. It's now a javascript: call so we
	// can show a small Kendo confirmation window instead -- the refreshSite() function (defined below)
	// makes an AJAX request back to this same "?reinit=1" URL param, which Application.cfc's
	// onRequestStart still processes exactly as before, and then reports success/failure.
	// Refresh Site and Reload ORM (2026-11-20): only for administrators who may change server settings; Application.cfc
	// allows the reload only for them.
	if (listFindNoCase(currentUserCapabilityList, 'EditServerSetting') gt 0) {
		iconList = listAppend(iconList, 'RefreshSite');
		titleList = listAppend(titleList, 'Refresh Site');
		linkList = listAppend(linkList, "javascript:refreshSite();");
		imageList = listAppend(imageList, "/images/icons/refresh.gif");
		// Reload the ColdFusion ORM (Hibernate) object metadata. Same pattern as Refresh Site above -- the
		// reloadOrmObjects() function makes an AJAX request carrying "?reloadOrm=1", which Application.cfc's
		// onRequestStart already knows how to handle, and then reports success/failure in a Kendo window.
		iconList = listAppend(iconList, 'ReloadOrm');
		titleList = listAppend(titleList, 'Reload ORM Objects');
		linkList = listAppend(linkList, "javascript:reloadOrmObjects();");
		imageList = listAppend(imageList, "/images/icons/refreshOrm.gif");
	}
	// Documents (2026-12-17, owner): files for readers to download and who can open them (window 139, admin/adminInterface/documents.cfm), with
	// the posts and pages since it is content. Manage Documents (ManageDocuments). Icon: an owner's documents.gif when there is one, until then resources.gif.
	if (application.blog.users.windowOpens(139)) {
		iconList = listAppend(iconList, 'Documents');
		titleList = listAppend(titleList, 'Documents');
		linkList = listAppend(linkList, "javascript:createAdminInterfaceWindow(139);");
		imageList = listAppend(imageList, fileExists(expandPath(application.baseUrl & "/images/icons/documents.gif")) ? "/images/icons/documents.gif" : "/images/icons/resources.gif");
	}
	// Files (2026-12-16, owner): the file manager (window 137, admin/adminInterface/fileManager.cfm), in Tools. Manage Files (EditFile);
	// the other roles and the owner's switch say which folders (models/services/FileManager.cfc). Icon: fileManager.gif, which was already in images/icons.
	if (application.blog.users.windowOpens(137)) {
		iconList = listAppend(iconList, 'Files');
		titleList = listAppend(titleList, 'File Manager');
		linkList = listAppend(linkList, "javascript:createAdminInterfaceWindow(137);");
		imageList = listAppend(imageList, "/images/icons/fileManager.gif");
	}
	// Sites (2026-12-22, multi-site management step 5): every Galaxie site on one screen (window 151, admin/adminInterface/sites.cfm), in Tools.
	// Administrators only, and only with sitesPage=yes in config/galaxie.ini.cfm (models/services/SitesWatch.cfc).
	if (application.blog.users.windowOpens(151)) {
		try { sitesTileOn = createObject("component", application.modelsComponentPath & ".services.SitesWatch").init().enabled(); } catch (any e) { sitesTileOn = false; }
		if (sitesTileOn) {
			iconList = listAppend(iconList, 'Sites');
			titleList = listAppend(titleList, 'Sites');
			linkList = listAppend(linkList, "javascript:createAdminInterfaceWindow(151);");
			imageList = listAppend(imageList, "/images/icons/serverSettings.gif");
		}
	}
	// Get any new recent comments and prompt the user if they want to review them.
	recentCommentCount = application.blog.comments.getRecentCommentCount();
</cfscript>
</cfsilent>
<!--- Refresh Site / Reload ORM Objects. Both follow the same shape: show a "please wait" window,
	make an AJAX call to a ProxyController function whose URL also carries the same reinit/reloadOrm
	param that Application.cfc's onRequestStart already knows how to process, then swap the "please
	wait" window for a small Kendo confirmation (or error) window once the response comes back. --->
<script type="<cfoutput>#scriptTypeString#</cfoutput>">
	function refreshSite(){

		// Open the please wait window while the request is in flight.
		$.when(kendo.ui.ExtWaitDialog.show({ title: "Please wait...", message: "Refreshing the site...", icon: "k-ext-information" }));

		$.ajax({
			type: 'post',
			// The reinit=1 param is what Application.cfc's onRequestStart looks for to reset the app
			// vars and flush the caches -- it runs before this method's own code executes.
			url: '<cfoutput>#application.apiUrl#</cfoutput>/Settings.cfc?method=refreshSite&reinit=1',
			data: {
				csrfToken: '<cfoutput>#csrfToken#</cfoutput>'
			},
			dataType: "json",
			cache: false,
			success: function(data){
				kendo.ui.ExtWaitDialog.hide();
				// The session ended: the sign-in window opens instead (blogJsContent.cfm, 2026-11-01).
				if (window.galaxieIsInvalidToken && galaxieIsInvalidToken(data)){ return; }
				if (data && data.success){
					$.when(kendo.ui.ExtAlertDialog.show({ title: "Site Refreshed", message: "The site has been successfully refreshed.", icon: "k-ext-information", width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>", height: "215px"}));
				} else {
					$.when(kendo.ui.ExtAlertDialog.show({ title: "Refresh Failed", message: "Unable to refresh the site" + (data && data.errorMessage ? ": " + data.errorMessage : "."), icon: "k-ext-error", width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>", height: "215px"}));
				}
			},
			error: function(xhr){
				kendo.ui.ExtWaitDialog.hide();
				// Signed out (403): the sign-in window opens instead.
				if (xhr && xhr.status === 403){ return; }
				$.when(kendo.ui.ExtAlertDialog.show({ title: "Refresh Failed", message: "Unable to refresh the site.", icon: "k-ext-error", width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>", height: "215px"}));
			}
		});

		// Prevent the anchor's href from doing anything else.
		return false;
	}//..function refreshSite()

	function reloadOrmObjects(){

		// Open the please wait window while the request is in flight.
		$.when(kendo.ui.ExtWaitDialog.show({ title: "Please wait...", message: "Reloading the ORM objects...", icon: "k-ext-information" }));

		$.ajax({
			type: 'post',
			// The reloadOrm=1 param is what Application.cfc's onRequestStart looks for to call
			// ORMReload() -- it runs before this method's own code executes.
			url: '<cfoutput>#application.apiUrl#</cfoutput>/Settings.cfc?method=reloadOrmObjects&reloadOrm=1',
			data: {
				csrfToken: '<cfoutput>#csrfToken#</cfoutput>'
			},
			dataType: "json",
			cache: false,
			success: function(data){
				kendo.ui.ExtWaitDialog.hide();
				// The session ended: the sign-in window opens instead (blogJsContent.cfm, 2026-11-01).
				if (window.galaxieIsInvalidToken && galaxieIsInvalidToken(data)){ return; }
				if (data && data.success){
					$.when(kendo.ui.ExtAlertDialog.show({ title: "ORM Objects Reloaded", message: "The ORM objects have been successfully reloaded.", icon: "k-ext-information", width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>", height: "215px"}));
				} else {
					$.when(kendo.ui.ExtAlertDialog.show({ title: "Reload Failed", message: "Unable to reload the ORM objects" + (data && data.errorMessage ? ": " + data.errorMessage : "."), icon: "k-ext-error", width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>", height: "215px"}));
				}
			},
			error: function(xhr){
				kendo.ui.ExtWaitDialog.hide();
				// Signed out (403): the sign-in window opens instead.
				if (xhr && xhr.status === 403){ return; }
				$.when(kendo.ui.ExtAlertDialog.show({ title: "Reload Failed", message: "Unable to reload the ORM objects.", icon: "k-ext-error", width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>", height: "215px"}));
			}
		});

		// Prevent the anchor's href from doing anything else.
		return false;
	}//..function reloadOrmObjects()
</script>
<!--- The passkey prompt (2026-12-10, roadmap: "Offer a passkey after two-step sign-in"). After a code and "remember this device",
someone with no passkey is asked once whether they'd like one (models/TwoStep.cfc passkeyPromptDue). Not when the admin was opened at
a window from a link: the prompt would cover the window they came for. The comments prompt below waits until it's closed. --->
<cfset offerPasskeyNow = false>
<cfif not structKeyExists(URL, "open")>
	<cftry>
		<cfif not structKeyExists(application, "signIn") or not structKeyExists(application.signIn, "encryptText")>
			<cfset application.signIn = createObject("component", application.modelsComponentPath & ".SignIn").init()>
		</cfif>
		<cfset offerPasskeyNow = createObject("component", application.modelsComponentPath & ".TwoStep").init(application.signIn).passkeyPromptDue()>
		<cfcatch type="any"><cfset offerPasskeyNow = false></cfcatch>
	</cftry>
</cfif>
<script type="<cfoutput>#scriptTypeString#</cfoutput>">
	// What runs when the passkey prompt is closed, or straight away when there is none.
	var adminHomeAfterPasskeyPrompt = [];
</script>
<cfif offerPasskeyNow>
<div id="passkeyPrompt" style="display: none;">
	<p style="margin-top: 0;"><strong>Sign in faster next time?</strong></p>
	<p>Add a passkey and you can use your fingerprint, face, PIN or phone instead of typing a code. Your password is still asked for. It only takes a moment.</p>
	<p id="passkeyPromptMessage" style="font-weight: bold;" role="status"></p>
	<div style="text-align: right; margin-top: 14px;">
		<button type="button" id="passkeyPromptNever" class="k-button" title="Don't show this again. You can still add a passkey from your user window.">Don't ask again</button>
		<button type="button" id="passkeyPromptLater" class="k-button" style="margin-left: 6px;" title="Ask me after my next sign-in with a code">Not now</button>
		<button type="button" id="passkeyPromptAdd" class="k-button k-primary" style="margin-left: 6px;">Add a passkey</button>
	</div>
</div>
<script type="<cfoutput>#scriptTypeString#</cfoutput>">
	$(function () {
		var url = "<cfoutput>#application.baseUrl#</cfoutput>/api/SignIn.cfc?method=";
		var token = "<cfoutput>#csrfToken#</cfoutput>";
		var box = $("#passkeyPrompt");
		var note = $("#passkeyPromptMessage");
		var answered = false;
		function call(method, data, done) {
			jQuery.ajax({ type: "post", url: url + method, data: $.extend({ csrfToken: token }, data || {}), dataType: "json",
				success: function (r) { if (typeof r === "string") { try { r = JSON.parse(r); } catch (e) { r = {}; } } done(r || {}); },
				error: function () { done({ success: false, message: "The server could not be reached. Please try again." }); } });
		}
		function fromB64url(v) { var s = String(v).replace(/-/g, "+").replace(/_/g, "/"); while (s.length % 4) { s += "="; } var b = atob(s), a = new Uint8Array(b.length); for (var i = 0; i < b.length; i++) { a[i] = b.charCodeAt(i); } return a.buffer; }
		function toB64url(buf) { var a = new Uint8Array(buf), b = ""; for (var i = 0; i < a.length; i++) { b += String.fromCharCode(a[i]); } return btoa(b).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, ""); }
		function runAfter() { while (adminHomeAfterPasskeyPrompt.length) { try { adminHomeAfterPasskeyPrompt.shift()(); } catch (e) {} } }
		// A browser that can't make passkeys isn't asked; it is asked again after a sign-in on one that can.
		if (!window.PublicKeyCredential || !navigator.credentials) { runAfter(); return; }
		var win = box.kendoWindow({ title: "Add a passkey?", modal: true, width: "<cfoutput>#session.isMobile ? '92%' : '460px'#</cfoutput>", actions: ["Close"],
			close: function () {
				// Closing it with the x is the same as Not now.
				if (!answered) { answered = true; call("passkeyPromptAnswer", { answer: "later" }, function () {}); }
				setTimeout(function () { try { win.destroy(); } catch (e) {} runAfter(); }, 0);
			}
		}).data("kendoWindow");
		function answer(value) { answered = true; call("passkeyPromptAnswer", { answer: value }, function () {}); win.close(); }
		$("#passkeyPromptLater").on("click", function () { answer("later"); });
		$("#passkeyPromptNever").on("click", function () { answer("never"); });
		$("#passkeyPromptAdd").on("click", function () {
			var buttons = box.find("button").prop("disabled", true);
			note.text("Follow what your browser asks.");
			call("adminPasskeyOptions", {}, function (r) {
				if (!r.success) { note.text(r.message || "Please sign in again."); buttons.prop("disabled", false); return; }
				var o = r.options;
				navigator.credentials.create({ publicKey: {
					challenge: fromB64url(o.challenge), rp: o.rp, user: { id: fromB64url(o.user.id), name: o.user.name, displayName: o.user.displayName },
					pubKeyCredParams: [ { type: "public-key", alg: -7 }, { type: "public-key", alg: -257 } ],
					authenticatorSelection: { residentKey: "preferred", userVerification: "preferred" },
					excludeCredentials: $.map(o.excludeCredentials || [], function (id) { return { type: "public-key", id: fromB64url(id) }; }),
					timeout: o.timeout, attestation: "none" } })
				.then(function (cred) {
					var res = cred.response;
					if (!res.getPublicKey || !res.getAuthenticatorData || !res.getPublicKeyAlgorithm) { note.text("This browser is too old to add a passkey. Please update it, or add one later from your user window."); buttons.prop("disabled", false); return; }
					call("adminPasskeyRegister", { credential: JSON.stringify({ id: cred.id, clientDataJSON: toB64url(res.clientDataJSON), authenticatorData: toB64url(res.getAuthenticatorData()),
						publicKey: toB64url(res.getPublicKey()), publicKeyAlgorithm: res.getPublicKeyAlgorithm() }) }, function (r2) {
						if (r2.success) {
							answered = true;
							call("passkeyPromptAnswer", { answer: "added" }, function () {});
							note.text("Your passkey is added. Next time, use it instead of a code.");
							box.find("#passkeyPromptNever, #passkeyPromptLater").hide();
							$("#passkeyPromptAdd").text("Done").prop("disabled", false).off("click").on("click", function () { win.close(); });
						} else {
							note.text(r2.message || "The passkey couldn't be added.");
							buttons.prop("disabled", false);
						}
					});
				}, function (e) {
					note.text(e && e.name === "NotAllowedError" ? "The passkey wasn't made (it was cancelled, or took too long). You can try again." : (e && e.name === "InvalidStateError" ? "This device already has a passkey for you." : "The passkey didn't work on this device."));
					buttons.prop("disabled", false);
				});
			});
		});
		box.show();
		win.center().open();
	});
</script>
<cfelse>
<script type="<cfoutput>#scriptTypeString#</cfoutput>">
	$(function () { while (adminHomeAfterPasskeyPrompt.length) { try { adminHomeAfterPasskeyPrompt.shift()(); } catch (e) {} } });
</script>
</cfif>
<!--- If there are any unapproved comments, launch a prompt asking the user if they want to review the comments. Not when the admin
was opened at a window from a link (?open=, 2026-10-22): the prompt would cover the window they came for. Since 2026-12-10 it waits
for the passkey prompt above. --->
<cfif recentCommentCount gt 0 and not structKeyExists(URL, "open") and application.blog.users.windowOpens(1)>
	
<script type="<cfoutput>#scriptTypeString#</cfoutput>">
	// Prompt the user
	adminHomeAfterPasskeyPrompt.push(function () {
	$.when(kendo.ui.ExtYesNoDialog.show({ 
		title: "Unapproved Comments.", 
		message: "There are <cfoutput>#recentCommentCount#</cfoutput> comments that have not been approved. Do you want to review?",
		icon: "k-ext-question" })
	).done(function (response) {
		// If the user clicked 'yes', launch the grid.
		if (response['button'] == 'Yes'){// remember that js is case sensitive.
			// Launch the grid
			createAdminInterfaceWindow(1, 'recentComments');
		}
	});
	});
</script>
</cfif><!---<cfif recentCommentCount gt 0>--->
<!--- Waiting for you (2026-12-10): Approve and Decline. --->
<script type="<cfoutput>#scriptTypeString#</cfoutput>">
	$(function () {
		$("#adminWaiting").on("click", ".adminWaitingApprove, .adminWaitingDecline", function () {
			var row = $(this).closest(".adminWaitingRow");
			var approve = $(this).hasClass("adminWaitingApprove");
			var buttons = row.find("button").prop("disabled", true);
			var result = row.find(".adminWaitingResult").text(approve ? "Doing it..." : "");
			jQuery.ajax({ type: "post", url: "<cfoutput>#application.baseUrl#</cfoutput>/api/Approvals.cfc?method=decide", dataType: "json",
				data: { csrfToken: "<cfoutput>#csrfToken#</cfoutput>", requestId: row.data("request"), decision: approve ? "approve" : "decline" },
				success: function (r) {
					if (typeof r === "string") { try { r = JSON.parse(r); } catch (e) { r = {}; } }
					r = r || {};
					var status = r.request && r.request.status;
					if (r.success || status === "failed") {
						row.find(".adminWaitingButtons").empty();
						result.text(status === "declined" ? "Declined." : (r.message || (r.success ? "Done." : "It couldn't be done.")));
					} else {
						result.text(r.message || "Please try again.");
						buttons.prop("disabled", false);
					}
				},
				error: function (jqXHR) { if (jqXHR.status === 403) { createLoginWindow(); } else { result.text("The server could not be reached. Please try again."); buttons.prop("disabled", false); } }
			});
		});
	});
</script>
<cfsilent>
<!--- 
	Debugging
	<input type="hidden" id="sidebarPanelState" name="sidebarPanelState" value="initial"/>
	<cfset iconLoopIndex = 1>
	<cfloop list="#iconList#" index="icon">
		<cfoutput>#iconLoopIndex# #icon#</cfoutput><br/>
		<cfset iconLoopIndex = iconLoopIndex + 1>
	</cfloop>
	<cfset linkLoopIndex = 1>
	<cfloop list="#linkList#" index="link">
		<cfoutput>#linkLoopIndex# #link#</cfoutput><br/>
		<cfset linkLoopIndex = linkLoopIndex + 1>
	</cfloop>
--->
	
<!--- Forms that hold state. --->
<!--- This is the sidebar responsive navigation panel that is triggered when the screen gets to a certain size. It is a duplicate of the sidebar div above, however, I can't properly style the sidebar the way that I want to within the blog content, so it is duplicated withoout the styles here. --->
</cfsilent>

<!--- This is our container that we will use to swap templates using SWUP. --->
<span id="innerContentContainer">

	<h4 class="topContent">
		Blog Administration
	</h4>

	<p class="bottomContent">

		<!-- Content --> 
		<span id="iconNavMenu" class="postContent">	


			<!--- Until the owner finishes the Site Wizard (5.0): how many screens are done, and a button to carry on. --->
			<!--- A brand new blog (5.0): the first visit to the administration page in a session opens the wizard, until the owner has
			saved its first screen. Blogs updated from older versions are never sent there (Setup.cfc shouldAutoOpen). --->
			<cfif listFindNoCase(currentUserCapabilityList, 'EditServerSetting') and application.blog.getSetup().shouldAutoOpen()
					and not (structKeyExists(session, "setupAutoOpened") and session.setupAutoOpened)>
				<cfset session.setupAutoOpened = true>
				<script>window.location.replace("<cfoutput>#application.baseUrl#</cfoutput>/admin/setup.cfm");</script>
			</cfif>
			<!--- Finish setting up your site is the first of the Up next suggestions below (5.0, 2026-10-20); it was a banner here. --->

				<!--- 5.0 (2026-10-19, owner's pick C): the everyday actions one click away, everything else in six groups, each group with
				its own page of icons, and what needs the owner shown on the tiles. The icons, their permissions and links are the lists
				above; this only lays them out. Room is left below the groups for charts of traffic and popular posts, some day. --->
				<cfsilent>
					<cfscript>
						homeGroups = [
						/* Statistics first (owner, 2026-12-18: "the statistics icon should be the very first icon on the page"). A card of its own
						that opens the window straight away (window), not a group page with one icon. It stays in Logs too. */
						{ key: "statistics", name: "Statistics", image: "/images/icons/statistics.png", what: "Visits, reads and where people came from", icons: "Statistics", window: 138 },
						{ key: "posts", name: "Posts, Pages and Comments", image: "/images/icons/posts.png", what: "Write and organize", icons: "addPost,Posts,CreatePage,Pages,Comments,Documents,Scenes,CreatePageCollection,ConfigurePageCollections,Categories,Tags" },
						/* Look and Layout split in two (owner, 2026-12-09: the home page and menu were hard to find): Look is how the site looks,
						Home Page and Menu is what is on it. Page Collections show in Posts too. The tile's picture is the owner's homePage.gif. Renamed Themes (owner, 2026-12-10); its key stays "look". */
						{ key: "look", name: "Themes", image: "/images/icons/themes.png", what: "Themes and fonts", icons: "Themes,Fonts" },
						{ key: "layout", name: "Home Page and Menu", image: "/images/icons/homePage.gif", what: "The home page, the menu and page collections", icons: "ConfigureHomepage,ConfigureMenu,ConfigurePageCollections" },
						{ key: "forms", name: "Forms, Bookings and Shop", image: "/images/icons/forms.gif", what: "Forms, bookings, events and the shop", icons: "Forms,Bookings,Events,Shop,Orders" },
						{ key: "people", name: "People", image: "/images/icons/users.png", what: "Users, members, groups, trusted commenters and subscribers", icons: "userProfile,Users,Roles,SignInOptions,Members,MemberGroups,TrustedCommenters,Subscriber,BannedUsers,BanVisitors" },
						{ key: "settings", name: "Settings", image: "/images/icons/settings.gif", what: "Set-up, options and settings", icons: "SiteSetup,BlogOptions,BlogSettings,Languages" },
						/* Extensions (owner, 2026-12-16): Plugins and Integrations add to the blog, they aren't settings. The picture is the
						owner's extensions.gif; until it is there, the Plugins icon. */
						{ key: "extensions", name: "Extensions", image: fileExists(expandPath(application.baseUrl & "/images/icons/extensions.gif")) ? "/images/icons/extensions.gif" : "/images/icons/plugin.gif", what: "Plugins, and connections to other services", icons: "Plugins,Integrations" },
						/* Tools (owner, 2026-10-20): the upkeep that isn't a setting, out of Posts and Settings. */
						/* Blog Updates moved here from Settings (owner, 2026-12-18: "Is blog updates really a setting?"): it is upkeep. Up next still
						brings it forward when the database needs an update. */
						{ key: "tools", name: "Tools", image: "/images/icons/tools.gif", what: "File Manager, reload, refresh, import, export and updates", icons: "Files,ReloadOrm,RefreshSite,ImportData,BlogUpdate,Sites" },
						/* Logs last (owner, 2026-10-20): Up next brings forward new errors and This week the visitors, so it is opened least.
						Statistics (2026-12-17) first in it: the charts of what the logs hold. */
						{ key: "logs", name: "Logs", image: "/images/icons/adminLog.gif", what: "What happened on the site", icons: "Statistics,ErrorLog,EmailLog,NotificationLog,AdminLog,MemberLog,VisitorLog,VisitorPaths,TrafficSources,reactionLog,SearchQuery" }
					];
						// A role that has only a few of a group's icons (2026-12-16): the card says which, instead of naming things the person
						// doesn't have. Only one: the card takes its name. Not Tools, whose icons are few and say what they are.
						for (homeGroupNumber = 1; homeGroupNumber lte arrayLen(homeGroups); homeGroupNumber++) {
							homeGroupShown = [];
							for (homeGroupIcon in listToArray(homeGroups[homeGroupNumber].icons)) {
								if (listFindNoCase(iconList, homeGroupIcon)) {
									arrayAppend(homeGroupShown, listGetAt(titleList, listFindNoCase(iconList, homeGroupIcon)));
								}
							}
							if (homeGroups[homeGroupNumber].key eq "tools" or not arrayLen(homeGroupShown) or arrayLen(homeGroupShown) gt 3 or arrayLen(homeGroupShown) eq listLen(homeGroups[homeGroupNumber].icons)) {
								continue;
							}
							if (arrayLen(homeGroupShown) eq 1) {
								homeGroups[homeGroupNumber].name = homeGroupShown[1];
								homeGroups[homeGroupNumber].what = "";
							} else {
								homeGroups[homeGroupNumber].what = arrayToList(arraySlice(homeGroupShown, 1, arrayLen(homeGroupShown) - 1), ", ") & " and " & homeGroupShown[arrayLen(homeGroupShown)];
							}
						}
						// Hover popups on the group pages' icons whose names are upkeep terms (owner, 2026-11-20): plain title attributes.
						homeIconHints = { Documents: "Files for your readers to download, and who can open them", Files: "Upload, download and back up the blog's files", ImportData: "Download a backup, or bring in posts from another blog", RefreshSite: "Reload the settings and clear stored pages so changes show", ReloadOrm: "Reload how the blog reads its database; useful after an update" };
						// Up next (owner, 2026-10-20): three tiles. What goes in each spot is chosen in Blog Options, Admin Home (2026-11-11,
						// owner): Create Post, Edit Posts, Create Page, or a suggestion (AdminHome.cfc getSuggestions, most important first, each
						// with an x to hide it until something new happens, which brings up the next one). The default is Create Post, Edit Posts,
						// then a suggestion. A spot with nothing to suggest gets a card that isn't showing yet (AdminHome.cfc getUpNextTiles).
						upNext = [];
						try {
							upNext = application.blog.getAdminHome().getSuggestions(iconList, linkList, listFindNoCase(currentUserCapabilityList, "EditServerSetting") gt 0, listFindNoCase(titleList, "Blog Updates (update needed)") gt 0);
							// Its fingerprint, so the page can tell when Up next would change (2026-10-28, see the script below).
							upNextSignature = application.blog.getAdminHome().rememberSignature(upNext, iconList, linkList, listFindNoCase(currentUserCapabilityList, "EditServerSetting") gt 0, listFindNoCase(titleList, "Blog Updates (update needed)") gt 0);
						} catch (any cfcatch) {
							upNext = [];
							upNextSignature = "";
						}
						upNextIcons= { setup: "SiteSetup", devSite: "BlogSettings", bookings: "Bookings", newBookings: "Bookings", shipOrders: "Orders", comments:"Comments", update: "BlogUpdate", signups: "Forms", errors: "ErrorLog", draft: "Posts", scheduled: "Posts" };
						upNextTiles = [];
						try {
							upNextTiles = application.blog.getAdminHome().getUpNextTiles(upNext, iconList);
						} catch (any cfcatch) {
						}
						// "All caught up" only when a spot was meant for a suggestion and there was none to show.
						upNextWantsSuggestion = false;
						upNextShowsSuggestion = false;
						try {
							upNextWantsSuggestion = arrayFind(application.blog.getAdminHome().getUpNextOrder(), "suggestion") gt 0;
						} catch (any cfcatch) {
						}
						for (tile in upNextTiles) {
							if (structKeyExists(tile, "suggestion")) {
								upNextShowsSuggestion = true;
							}
						}
						// What needs the owner, for the badges: comments waiting, errors in the last day, new sign-ups and bookings this week.
						// If the counts can't be read, the tiles simply show none.
						homeStatus = { comments: 0, errors: 0, signUps: 0 };
						try {
							homeStatusQuery = queryExecute("
							SELECT
								(SELECT COUNT(*) FROM #application.sqlComment# WHERE BlogRef = :blogId AND Approved = #application.sqlFalse# AND (Remove = #application.sqlFalse# OR Remove IS NULL) AND (Spam = #application.sqlFalse# OR Spam IS NULL)) AS CommentCount,
								(SELECT COUNT(*) FROM ErrorLog WHERE #application.sqlDate# >= :dayAgo AND (Resolved = #application.sqlFalse# OR Resolved IS NULL)) AS ErrorCount,
								(SELECT COUNT(*) FROM WebFormSubmission s JOIN WebForm f ON f.WebFormId = s.WebFormRef WHERE f.BlogRef = :blogId AND s.Created >= :weekAgo) AS SubmissionCount,
								(SELECT COUNT(*) FROM Booking WHERE BlogRef = :blogId AND Created >= :weekAgo) AS BookingCount",
							{ blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" },
							  dayAgo = { value = dateAdd("d", -1, now()), cfsqltype = "cf_sql_timestamp" },
							  weekAgo = { value = dateAdd("d", -7, now()), cfsqltype = "cf_sql_timestamp" } }, { datasource = application.dsn });
							homeStatus = { comments: val(homeStatusQuery.CommentCount), errors: val(homeStatusQuery.ErrorCount), signUps: val(homeStatusQuery.SubmissionCount) + val(homeStatusQuery.BookingCount) };
						} catch (any cfcatch) {
						}
						// Coming up (owner, 2026-10-21): the next bookings, for someone who may open them, once the blog has booking types.
						comingUp = { show: false, total: 0, items: [] };
						if (listFindNoCase(iconList, "Bookings")) {
							try {
								comingUp = application.blog.getAdminHome().getComingUp();
							} catch (any cfcatch) {
							}
						}
						// Paid shop orders this week count with the sign-ups (2026-10-21).
						try {
							if (listFindNoCase(iconList, "Orders")) {
								homeStatus.signUps = homeStatus.signUps + application.shop.getAdminCounts().newThisWeek;
							}
						} catch (any cfcatch) {
						}
						homeGroupStatus = {
						forms: homeStatus.signUps and (listFindNoCase(iconList, "Forms") or listFindNoCase(iconList, "Bookings")) ? homeStatus.signUps & " new this week" : "",
						logs: homeStatus.errors and listFindNoCase(iconList, "ErrorLog") ? homeStatus.errors & (homeStatus.errors eq 1 ? " new error" : " new errors") : "",
						tools: listFindNoCase(titleList, "Blog Updates (update needed)") ? "Update needed" : "",
						posts: homeStatus.comments and listFindNoCase(iconList, "Comments") ? homeStatus.comments & (homeStatus.comments eq 1 ? " comment waiting" : " comments waiting") : ""
					};
					</cfscript>
				</cfsilent>
				<cfoutput>
				<!--- Nothing but their own profile: say why (2026-12-16). --->
				<cfif listLen(iconList) eq 1>
				<blockquote class="k-notification-info" id="adminHomeEmpty"><p><strong>There's nothing to manage here yet.</strong> Your role only includes your own user profile. To write posts or help run the site, ask the blog's owner or an Administrator for another role.</p></blockquote>
				</cfif>
				<div id="adminHome">
					<!--- The sections take turns, k-content first, then k-alt, with a line between them, like the admin windows (owner, 2026-10-21). --->
					<!--- Search (owner, 2026-12-09; 2026-12-11 a Kendo AutoComplete with groups): type a word and pick a result. Screens come from
					the icons on this page (their names, their group and a few other words for each, below), so it only finds what this user
					may open. Posts, pages, comments, people, IP addresses, orders, settings and the rest come from the server
					(api/Search.cfc adminSearch, models/AdminSearch.cfc), which only searches what this person may open. --->
					<div class="adminHomeSearch"<cfif listLen(iconList) eq 1> style="display: none;"</cfif>>
						<!--- A magnifying glass inside the box, on the left, like the Windows search box (owner, 2026-12-11). --->
						<svg class="adminHomeSearchIcon" aria-hidden="true" focusable="false" viewBox="0 0 24 24" width="18" height="18"><circle cx="10.5" cy="10.5" r="6.5" fill="none" stroke="currentColor" stroke-width="2.2"/><line x1="15.5" y1="15.5" x2="21" y2="21" stroke="currentColor" stroke-width="2.4" stroke-linecap="round"/></svg>
						<input type="search" id="adminHomeSearch" autocomplete="off" spellcheck="false" placeholder="Search: posts, people, settings, screens..." aria-label="Search the administration">
					</div>
					<cfset homeBlock = "k-content">
					<!--- Waiting for you (2026-12-10, approval requests): changes a program asked for with an API token, such as publishing a
					draft, that wait for this person's yes (models/services/Approvals.cfc). Only when there are some. Approve does the change
					as this person; a publish under another author's name shows here for them, and as "waiting for" them to others. --->
					<cfscript>
						homeApprovals = [];
						try {
							homeApprovals = application.blog.approvals.waitingFor({ "kind": "browser", "userId": session.userId ?: 0, "userName": session.userName ?: "", "roles": session.roles ?: "", "capabilities": session.capabilityList ?: "", "tokenId": 0 });
						} catch (any cfcatch) {
							homeApprovals = [];
						}
					</cfscript>
					<cfif arrayLen(homeApprovals)>
					<div class="adminHomeSection #homeBlock#" id="adminWaiting">
						<h5 class="adminHomeHeading">Waiting for you</h5>
						<cfloop array="#homeApprovals#" index="approval">
						<div class="adminWaitingRow k-content" data-request="#approval.id#">
							<div class="adminWaitingText">
								<div class="adminWaitingWhat"><cfif len(approval.link)><a href="#encodeForHtmlAttribute(approval.link)#" target="_blank" rel="noopener" title="Look at it first (opens in a new tab)">#encodeForHtml(approval.summary)#</a><cfelse>#encodeForHtml(approval.summary)#</cfif></div>
								<div class="adminWaitingWho">Asked by #encodeForHtml(approval.token)#<cfif not structIsEmpty(approval.author)> for #encodeForHtml(approval.author.name)#</cfif>, #encodeForHtml(dateTimeFormat(application.blog.getBlogDateTime(application.blog.publicApi.parseSince(approval.asked)), "mmm d, h:nn tt"))#</div>
								<cfif len(approval.note)><div class="adminWaitingNote">"#encodeForHtml(approval.note)#"</div></cfif>
								<div class="adminWaitingResult" role="status"></div>
							</div>
							<div class="adminWaitingButtons">
							<cfif approval.canDecide>
								<button type="button" class="k-button k-primary adminWaitingApprove" title="Do it now, as you">Approve</button>
								<button type="button" class="k-button adminWaitingDecline" title="Nothing changes; the program is told it was declined">Decline</button>
							<cfelse>
								<span class="adminWaitingFor">Waiting for #encodeForHtml(approval.waitingFor)#</span>
							</cfif>
							</div>
						</div>
						</cfloop>
					</div>
					<cfset homeBlock = "k-alt">
					</cfif>
					<div class="adminHomeSection adminHomeQuick #homeBlock#" id="adminUpNext"<cfif not arrayLen(upNextTiles) and listLen(iconList) eq 1> style="display: none;"</cfif> data-signature="#encodeForHtmlAttribute(upNextSignature ?: "")#">
						<h5 class="adminHomeHeading">Up next</h5>
						<cfif upNextWantsSuggestion and not upNextShowsSuggestion><p class="adminHomeCaughtUp">All caught up. Here are some things to do.</p></cfif>
						<div class="adminHomeGrid">
						<cfloop array="#upNextTiles#" index="tile">
						<cfif structKeyExists(tile, "suggestion")>
							<cfscript>
								suggestion = tile.suggestion;
								i = listFindNoCase(iconList, upNextIcons[suggestion.kind] ?: "");
							</cfscript>
							<div class="adminHomeSuggestWrap">
								<a class="adminHomeTile adminHomeSuggest k-content" href="#encodeForHtmlAttribute(suggestion.link)#">
									<cfif i><img src="#application.baseUrl##listGetAt(imageList, i)#" alt=""></cfif>
									<span class="adminHomeSuggestText">
										<span class="adminHomeName">#encodeForHtml(suggestion.label)#</span>
										<span class="adminHomeWhat">#encodeForHtml(suggestion.detail)#</span>
									</span>
								</a>
								<button type="button" class="adminHomeHide" title="Hide until something new happens" aria-label="Hide #encodeForHtmlAttribute(suggestion.label)#"
									data-kind="#encodeForHtmlAttribute(suggestion.kind)#" data-signature="#encodeForHtmlAttribute(suggestion.signature)#">&times;</button>
							</div>
						<cfelse>
							<cfset i = listFindNoCase(iconList, tile.key)>
							<!--- The Posts grid is "Edit Posts" here, as in Blog Options (owner, 11-08). --->
							<a class="adminHomeTile k-content" id="#listGetAt(iconList, i)#" href="#listGetAt(linkList, i)#">
								<img src="#application.baseUrl##listGetAt(imageList, i)#" alt="">
								<span class="adminHomeName">#tile.key eq "Posts" ? "Edit Posts" : listGetAt(titleList, i)#</span>
							</a>
						</cfif>
						</cfloop>
						</div>
					</div>
					<!--- Traffic this week (owner, 2026-10-20): four cards drawn by the page itself (no chart library), filled after the page
					shows from ProxyController getAdminTraffic -> AdminHome.cfc getTraffic. Only for someone who may open the Visitor Log. --->
					<!--- The visitor cards only while Visitor Logging is on (owner, 2026-10-28): with it off they'd show old or empty numbers. --->
					<cfset showVisitorCards = listFindNoCase(iconList, "VisitorLog") and application.logVisitors>
					<cfif showVisitorCards or comingUp.show>
					<cfset homeBlock = homeBlock eq "k-content" ? "k-alt" : "k-content">
					<div class="adminHomeSection #homeBlock#" id="adminTraffic">
						<h5 class="adminHomeHeading">This week</h5>
						<cfif showVisitorCards><div class="adminTrafficNote" id="trafficUpdated"></div></cfif>
						<div class="adminTrafficGrid">
							<cfif comingUp.show>
							<!--- Coming up (owner, 2026-10-21): the next bookings, soonest first; the card opens the bookings list, a booking opens that booking. --->
							<div class="adminTrafficCard adminTrafficLink k-content" role="button" tabindex="0" title="See your bookings" onclick="createAdminInterfaceWindow(94, 'upcoming');" onkeydown="if (event.key === 'Enter' || event.key === ' ') { event.preventDefault(); createAdminInterfaceWindow(94, 'upcoming'); }">
								<div class="adminTrafficTitle">Coming up</div>
								<div class="adminTrafficBody">
									<div class="adminTrafficBig">#comingUp.total#</div>
									<div class="adminTrafficNote">#comingUp.total eq 1 ? "booking" : "bookings"# in the next two weeks</div>
									<cfloop array="#comingUp.items#" index="booking">
										<div class="adminComingUpRow" role="button" tabindex="0" title="Open this booking" onclick="event.stopPropagation(); createAdminInterfaceWindow(95, #booking.bookingId#);" onkeydown="if (event.key === 'Enter') { event.stopPropagation(); createAdminInterfaceWindow(95, #booking.bookingId#); }">
											<div class="adminComingUpWhen">#encodeForHtml(booking.when)#<cfif booking.pending> <span class="adminComingUpWaiting">waiting for your OK</span></cfif></div>
											<div class="adminTrafficNote" title="#encodeForHtmlAttribute(booking.typeName & (len(booking.location) ? ', ' & booking.location : ''))#">#encodeForHtml(left(booking.name, 40))#, #encodeForHtml(booking.typeName)#<cfif len(booking.location)>, #encodeForHtml(booking.location)#</cfif></div>
										</div>
									</cfloop>
								</div>
							</div>
							</cfif>
							<cfif showVisitorCards>
							<!--- Clicking the card opensthe Visitor Log with this week's people only, bots left out (owner, 2026-10-20). --->
							<div class="adminTrafficCard adminTrafficLink k-content" role="button" tabindex="0" title="See these visitors in the Visitor Log" onclick="createAdminInterfaceWindow(48, 'people');" onkeydown="if (event.key === 'Enter' || event.key === ' ') { event.preventDefault(); createAdminInterfaceWindow(48, 'people'); }"><div class="adminTrafficTitle">Visitors</div><div id="trafficVisitors" class="adminTrafficBody">Loading...</div></div>
							<!--- Most read and Reading now open their own lists too (11-07, owner), as Visitors and Where they came from do. --->
							<div class="adminTrafficCard adminTrafficLink k-content" role="button" tabindex="0" title="See every post read this week" onclick="createAdminInterfaceWindow(124, 0);" onkeydown="if (event.key === 'Enter' || event.key === ' ') { event.preventDefault(); createAdminInterfaceWindow(124, 0); }"><div class="adminTrafficTitle">Most read</div><div id="trafficTop" class="adminTrafficBody"></div></div>
							<div class="adminTrafficCard adminTrafficLink k-content" role="button" tabindex="0" title="See the sites in Traffic Sources" onclick="createAdminInterfaceWindow(117, 7);" onkeydown="if (event.key === 'Enter' || event.key === ' ') { event.preventDefault(); createAdminInterfaceWindow(117, 7); }"><div class="adminTrafficTitle">Where they came from</div><div id="trafficSources" class="adminTrafficBody"></div></div>
							<div class="adminTrafficCard adminTrafficLink k-content" role="button" tabindex="0" title="See these people in the Visitor Log" onclick="createAdminInterfaceWindow(48, 'now');" onkeydown="if (event.key === 'Enter' || event.key === ' ') { event.preventDefault(); createAdminInterfaceWindow(48, 'now'); }"><div class="adminTrafficTitle">Reading now</div><div id="trafficNow" class="adminTrafficBody"></div></div>
							</cfif>
						</div>
					</div>
					</cfif>
					<cfset homeBlock = homeBlock eq "k-content" ? "k-alt" : "k-content">
					<div class="adminHomeSection #homeBlock#">
						<cfif listLen(iconList) gt 1><h5 class="adminHomeHeading">Everything else</h5></cfif>
						<div class="adminHomeGrid adminHomeGroups">
						<cfloop array="#homeGroups#" index="group">
							<cfscript>
								groupCount = 0;
								cfloop(list=group.icons, index="key") {
									if (listFindNoCase(iconList, key)) {
										groupCount++;
									}
								}
							</cfscript>
							<cfif groupCount>
							<button type="button" class="adminHomeTile adminHomeGroup k-content" data-group="#group.key#"<cfif structKeyExists(group, "window")> data-window="#group.window#"</cfif>>
								<img src="#application.baseUrl##group.image#" alt="">
								<span class="adminHomeName">#group.name#</span>
								<cfif len(group.what)><span class="adminHomeWhat">#group.what#</span></cfif>
								<cfif len(homeGroupStatus[group.key] ?: "")><span class="adminHomeStatus<cfif group.key eq 'forms'> adminHomeInfo</cfif>">#homeGroupStatus[group.key]#</span></cfif>
							</button>
							</cfif>
						</cfloop>
						</div>
					</div>
					<!--- Later: charts of traffic and the most popular posts go here. --->
				</div>
				<cfloop array="#homeGroups#" index="group">
				<div class="adminGroupPage" id="adminGroup-#group.key#" style="display: none;">
					<!--- The blog's own breadcrumb (owner, 10-20; cd-breadcrumb in blogContentCss.cfm): the site, the administration home, this group. --->
					<div class="adminHomeCrumb k-content"><nav><ol class="cd-breadcrumb triangle">
						<li><a href="#application.blogHostUrl#" aria-label="Your site"><i class="fas fa-house" style="alignment-baseline:middle;"></i></a></li>
						<li><a href="##" class="adminHomeBack">Administration</a></li>
						<li class="current"><a href="##group-#group.key#" class="k-content">#group.name#</a></li>
					</ol></nav></div>
					<h5 class="adminHomeHeading">#group.name#</h5>
					<div class="adminHomeGrid">
					<cfloop list="#group.icons#" index="key">
						<cfset i = listFindNoCase(iconList, key)>
						<cfif i>
						<cfset iconHint = structKeyExists(homeIconHints, key) ? homeIconHints[key] : "">
						<a class="adminHomeTile adminHomeIcon k-content" id="adminIcon-#group.key#-#listGetAt(iconList, i)#" data-key="#listGetAt(iconList, i)#" data-group-name="#encodeForHtmlAttribute(group.name)#" href="#listGetAt(linkList, i)#"<cfif len(iconHint)> title="#iconHint#"</cfif>>
							<img src="#application.baseUrl##listGetAt(imageList, i)#" alt="">
							<span class="adminHomeName">#listGetAt(titleList, i)#</span>
							<cfif key eq "Comments" and homeStatus.comments><span class="adminHomeBadge">#homeStatus.comments#</span></cfif>
						</a>
						</cfif>
					</cfloop>
					</div>
				</div>
				</cfloop>
				</cfoutput>
				<script>
					<!--- Search (2026-12-09, a Kendo AutoComplete with groups since 2026-12-11): see the box above Up next. Screens are found here,
					from the icons; everything else comes from api/Search.cfc adminSearch. The groups come in the order of their "NN|" prefix,
					each with its name as a label. --->
					(function () {
						var input = $("#adminHomeSearch");
						if (!input.length || !window.kendo || !kendo.ui.AutoComplete) { return; }
						<!--- Other words people use for a screen, by its icon key. --->
						var more = {
							addPost: "new write create article blog", Posts: "articles blog entries edit", CreatePage: "new page", Pages: "static pages",
							Comments: "moderate spam replies discussion", Scenes: "animation hero", CreatePageCollection: "new collection series",
							ConfigurePageCollections: "collections series group pages", Categories: "category topics", Tags: "tag keywords labels",
							Themes: "theme colors colours design skin look style logo", Fonts: "font typeface typography text",
							ConfigureHomepage: "home homepage front page featured landing start", ConfigureMenu: "menu navigation nav top bar links follow us on social icons profiles",
							Forms: "form contact survey", Bookings: "booking appointments calendar schedule", Events: "event rsvp signups",
							Shop: "store products sell", Orders: "order sales purchases", userProfile: "profile my account password",
							Users: "user admins authors", Roles: "role roles permissions capabilities rights access administrator editor author", SignInOptions: "sign in login logon google microsoft passkey two step 2fa",
							Members: "member members-only accounts", MemberGroups: "groups member groups", TrustedCommenters: "trusted commenters approve approved automatically auto-approve straight away moderation", Subscriber: "subscribers email newsletter mailing list",
							BannedUsers: "ban block", BanVisitors: "ban block ip address", SiteSetup: "wizard set up setup start",
							Languages: "languages language translations translate translation french spanish german multilingual hreflang switcher", BlogSettings: "server settings database email smtp mail address url", BlogOptions: "options share sharing buttons comments captcha profiles your profiles site social accounts follow social icons rel me",
							Integrations: "extensions connections services api tokens webhooks ai claude social media autopost auto-post facebook mastodon bluesky linkedin twitter threads instagram zapier slack fediverse activitypub followers rss feed feeds custom atom", Plugins: "plugin plugins extensions add-ons addons fediverse autopost",
							BlogUpdate: "update upgrade version database", Sites: "sites multi-site servers status down up memory monitor", ImportData: "backup export import download restore wordpress",
							RefreshSite: "refresh cache clear reinit reload", Documents: "documents document files downloads download pdf word excel share shared private groups members access who downloaded", Files: "files file manager upload uploads download folders folder ftp drag drop zip unzip plugin code cfm cfc template cache clear trusted backup restore pictures images", ReloadOrm: "orm reload database",
							ErrorLog: "errors error log problems", EmailLog: "email log mail sent", NotificationLog: "notifications",
							AdminLog: "admin log sign ins", MemberLog: "member log", VisitorLog: "visitors visits traffic",
							TrafficSources: "referrers where from sources", reactionLog: "likes reactions", SearchQuery: "searches search terms"
						};
						var seen = {}, screens = [];
						Array.prototype.forEach.call(document.querySelectorAll(".adminGroupPage .adminHomeIcon"), function (a) {
							var key = a.getAttribute("data-key") || "";
							if (seen[key]) { return; }
							seen[key] = true;
							var name = (a.querySelector(".adminHomeName") || a).textContent.trim();
							var group = a.getAttribute("data-group-name") || "";
							var img = a.querySelector("img");
							screens.push({ group: "01|Screens", name: name, detail: group, img: img ? img.src : "", href: a.getAttribute("href"),
								words: (name + " " + group + " " + (a.getAttribute("title") || "") + " " + (more[key] || "") + " " + key).toLowerCase() });
						});
						function findScreens(text) {
							var words = text.toLowerCase().replace(/[^a-z0-9 -]/g, " ").split(/\s+/).filter(Boolean);
							if (!words.length) { return []; }
							var hits = [];
							screens.forEach(function (item) {
								var score = 0, name = item.name.toLowerCase();
								for (var i = 0; i < words.length; i++) {
									if (item.words.indexOf(words[i]) === -1) { return; }
									score += name.indexOf(words[i]) === 0 ? 3 : (name.indexOf(words[i]) > 0 ? 2 : 1);
								}
								hits.push({ item: item, score: score });
							});
							hits.sort(function (x, y) { return y.score - x.score || x.item.name.localeCompare(y.item.name); });
							return hits.slice(0, 6).map(function (h) { return h.item; });
						}
						var asked = 0;
						var source = new kendo.data.DataSource({
							serverFiltering: true,
							group: { field: "group" },
							transport: {
								read: function (o) {
									var f = o.data && o.data.filter && o.data.filter.filters && o.data.filter.filters[0];
									var text = $.trim(f ? String(f.value) : input.val());
									var mine = ++asked;
									var found = findScreens(text);
									if (text.length < 2) { o.success(found); return; }
									jQuery.ajax({ type: "post", url: "<cfoutput>#application.baseUrl#</cfoutput>/api/Search.cfc?method=adminSearch",
										data: { csrfToken: "<cfoutput>#csrfToken#</cfoutput>", term: text }, dataType: "json" })
										.done(function (r) {
											if (typeof r === "string") { try { r = JSON.parse(r); } catch (e) { r = null; } }
											<!--- An answer to an older search (the person kept typing) is not shown over the newer one. --->
											if (mine !== asked) { return; }
											o.success(found.concat(r && r.success && r.results ? r.results : []));
										})
										.fail(function () { if (mine === asked) { o.success(found); } });
								}
							}
						});
						var esc = kendo.htmlEncode;
						function label(g) { g = String(g); return esc(g.indexOf("|") > -1 ? g.substring(g.indexOf("|") + 1) : g); }
						function row(d) {
							var icon = d.img ? '<img src="' + esc(d.img) + '" alt="">' : '<i class="fas ' + esc(d.icon || "fa-search") + '" aria-hidden="true"></i>';
							return '<span class="adminSearchRow"><span class="adminSearchIcon">' + icon + '</span><span class="adminSearchText"><span class="adminSearchName">' + esc(d.name) + '</span>'
								+ (d.detail ? '<span class="adminSearchDetail">' + esc(d.detail) + '</span>' : '') + '</span></span>';
						}
						function go(d) {
							if (!d) { return; }
							if (d.href) {
								var a = document.createElement("a");
								a.href = d.href;
								document.body.appendChild(a); a.click(); a.remove();
							} else if (d.url) {
								window.open(d.url, "_blank", "noopener");
							} else if (d.win) {
								var args = [d.win];
								<!--- A word, such as a member's email, is passed in the window's address. --->
								var a1 = typeof d.a1 === "string" ? encodeURIComponent(d.a1) : d.a1;
								if (d.a2 !== "" && d.a2 !== null && d.a2 !== undefined) { args.push(a1 === "" ? 0 : a1, typeof d.a2 === "string" ? encodeURIComponent(d.a2) : d.a2); }
								else if (a1 !== "" && a1 !== null && a1 !== undefined) { args.push(a1); }
								createAdminInterfaceWindow.apply(window, args);
							}
						}
						var widget = input.kendoAutoComplete({
							dataSource: source,
							dataTextField: "name",
							filter: "contains",
							minLength: 1,
							delay: 250,
							height: 440,
							highlightFirst: true,
							clearButton: false,
							template: row,
							groupTemplate: label,
							fixedGroupTemplate: label,
							noDataTemplate: "Nothing found. Try another word.",
							popup: { appendTo: $(".adminHomeSearch") },
							select: function (e) {
								e.preventDefault();
								var d = this.dataItem(e.item);
								var me = this;
								setTimeout(function () { me.value(""); me.close(); go(d); }, 0);
							}
						}).data("kendoAutoComplete");
						widget.list.addClass("adminHomeSearchList");
						input.on("keydown", function (e) { if (e.key === "Escape") { widget.value(""); widget.close(); } });
					})();
				</script>
				<script>
					<!--- Traffic cards: drawn here from the numbers (a trend line, bars), so no chart library is downloaded.
					They refresh themselves (owner, 2026-10-30): asked again once a minute while this tab is in view (and when it comes back
					into view). The server keeps the counts 15 minutes and Reading now 1 minute (AdminHome.cfc getTraffic), so asking is cheap. --->
					(function () {
						if (!document.getElementById("trafficVisitors")) { return; }
						var esc = function (t) { return $("<div/>").text(t).html(); };
						var drawn = false, busy = false;
						function load() {
							if (busy || document.visibilityState !== "visible" || document.getElementById("adminHome").style.display === "none") { return; }
							busy = true;
							jQuery.ajax({ type: "post", url: "<cfoutput>#application.baseUrl#</cfoutput>/api/Visitors.cfc?method=getAdminTraffic",
								data: { csrfToken: "<cfoutput>#csrfToken#</cfoutput>" }, dataType: "json" }).done(draw)
								.fail(function () { if (!drawn) { $("#trafficVisitors").text("The visitor numbers couldn't be read."); } })
								.always(function () { busy = false; });
						}
						function draw(response) {
							if (typeof response === "string") { try { response = JSON.parse(response); } catch (e) {} }
							// A failed refresh keeps the cards already drawn.
							if (!response || !response.success) { if (!drawn) { $("#trafficVisitors").text("The visitor numbers couldn't be read."); } return; }
							drawn = true;
							var t = response.traffic, n = function (x) { return Math.round(+x || 0); };
							var age = n(t.countsAgeMinutes);
							$("#trafficUpdated").text("Visitor counts are updated every 15 minutes (these are " + (age < 1 ? "from just now" : age + (age === 1 ? " minute" : " minutes") + " old") + "). Reading now is updated every minute.");
							// Visitors: this week, the change on last week, a 30-day line.
							var change = "";
							if (n(t.peopleLastWeek) > 0) {
								var pct = Math.round((n(t.peopleThisWeek) - n(t.peopleLastWeek)) / n(t.peopleLastWeek) * 100);
								change = (pct >= 0 ? "\u25B2 " : "\u25BC ") + Math.abs(pct) + "% on last week";
							} else if (n(t.peopleThisWeek) > 0) { change = "None last week"; }
							var points = (t.days || []).map(function (d) { return n(d.people); }), max = Math.max.apply(null, points.concat([1]));
							var line = points.map(function (v, i) { return (i * (300 / Math.max(1, points.length - 1))).toFixed(1) + "," + (56 - v / max * 50).toFixed(1); }).join(" ");
							$("#trafficVisitors").html('<div class="adminTrafficBig">' + n(t.peopleThisWeek) + '</div><div class="adminTrafficNote">' + esc(change || "people this week") + '</div>'
								+ '<svg class="adminTrafficLine" viewBox="0 0 300 60" preserveAspectRatio="none" aria-label="Visitors a day, the last 30 days"><polyline points="' + line + '" fill="none" stroke="currentColor" stroke-width="2" vector-effect="non-scaling-stroke"/></svg>'
								+ '<div class="adminTrafficNote">Last 30 days' + (n(t.botsThisWeek) ? ', plus ' + n(t.botsThisWeek) + ' bots this week (not counted)' : '') + '</div>'
								// Statistics (2026-12-17): the charts behind this line.
								+ '<div class="adminTrafficNote"><a href="javascript:void(0)" onclick="event.stopPropagation(); createAdminInterfaceWindow(138, 30);" onkeydown="event.stopPropagation();">See the charts</a></div>'
								// The top countries this week (2026-12-16), while the Visitor locations plugin is on.
								+ ((t.countries || []).length ? '<div class="adminTrafficNote">Most from ' + esc(t.countries.map(function (c) { return (c.country || c.countryCode) + " (" + n(c.people) + ")"; }).join(", "))
									+ (t.geoCredit && t.geoCredit.text ? ' &middot; <a href="' + esc(t.geoCredit.url) + '" target="_blank" rel="noopener">' + esc(t.geoCredit.text) + '</a>' : '') + '</div>' : ''));
							// Most read.
							var top = t.topPosts || [], most = top.length ? Math.max.apply(null, top.map(function (p) { return n(p.reads); })) : 1;
							$("#trafficTop").html(top.length ? top.map(function (p) {
								return '<div class="adminTrafficRow"><span class="adminTrafficLabel" title="' + esc(p.title) + '">' + esc(p.title) + '</span><span class="adminTrafficCount">' + n(p.reads) + '</span>'
									+ '<span class="adminTrafficBar"><span style="width:' + Math.max(4, n(p.reads) / most * 100) + '%"></span></span></div>';
							}).join("") : '<div class="adminTrafficNote">No reads yet this week.</div>');
							// Where they came from.
							var s = t.sources || {}, parts = [["search", "Search engines"], ["social", "Social media"], ["sites", "Other sites"], ["direct", "Straight in"]];
							var total = parts.reduce(function (a, p) { return a + n(s[p[0]]); }, 0);
							$("#trafficSources").html(total ? '<div class="adminTrafficStack">' + parts.map(function (p, i) {
								return n(s[p[0]]) ? '<span class="adminTrafficPart' + i + '" style="width:' + (n(s[p[0]]) / total * 100) + '%" title="' + p[1] + '"></span>' : "";
							}).join("") + '</div>' + parts.map(function (p, i) {
								return '<div class="adminTrafficRow"><span class="adminTrafficDot adminTrafficPart' + i + '"></span><span class="adminTrafficLabel">' + p[1] + '</span><span class="adminTrafficCount">' + n(s[p[0]]) + '</span></div>';
							}).join("") : '<div class="adminTrafficNote">No visitors yet this week.</div>');
							// Reading now.
							var now = t.now || [];
							$("#trafficNow").html('<div class="adminTrafficBig">' + n(t.nowCount) + '</div><div class="adminTrafficNote">' + (n(t.nowCount) === 1 ? "person" : "people") + ' in the last 15 minutes</div>'
								+ now.map(function (r) { return '<div class="adminTrafficRow"><span class="adminTrafficLabel">' + esc(r.page) + '</span><span class="adminTrafficCount">' + (n(r.minutesAgo) ? n(r.minutesAgo) + " min" : "now") + '</span></div>'; }).join(""));
						}
						load();
						setInterval(load, 60000);
						document.addEventListener("visibilitychange", load);
					})();
					<!--- Up next refreshes itself (owner, 2026-10-28): once a minute while this tab is in view, and as soon as it comes back
					into view, ask whether Up next would look different (ProxyController getUpNextSignature - a fingerprint kept in memory,
					worked out again at most once a minute, or at once after a new comment or a new kind of error). If it would, read this
					page again in the background and swap in its Up next row and the group tiles' notes. Nothing is asked while the tab is
					hidden or a group's page is open. --->
					(function () {
						var box = document.getElementById("adminUpNext");
						if (!box) { return; }
						var busy = false;
						function swapIn(html) {
							var doc = new DOMParser().parseFromString(html, "text/html");
							var fresh = doc.getElementById("adminUpNext");
							if (!fresh) { return; }
							box.innerHTML = fresh.innerHTML;
							box.setAttribute("data-signature", fresh.getAttribute("data-signature") || "");
							// The group tiles' notes (comments waiting, new errors) - only the notes, so the tiles keep their click handlers.
							Array.prototype.forEach.call(doc.querySelectorAll(".adminHomeGroup"), function (tile) {
								var mine = document.querySelector('.adminHomeGroup[data-group="' + tile.getAttribute("data-group") + '"]');
								if (!mine) { return; }
								var oldNote = mine.querySelector(".adminHomeStatus"), newNote = tile.querySelector(".adminHomeStatus");
								if (oldNote) { oldNote.remove(); }
								if (newNote) { mine.appendChild(newNote.cloneNode(true)); }
							});
						}
						function check(fresh) {
							if (busy || document.visibilityState !== "visible" || document.getElementById("adminHome").style.display === "none") { return; }
							busy = true;
							jQuery.ajax({ type: "post", url: "<cfoutput>#application.baseUrl#</cfoutput>/api/Posts.cfc?method=getUpNextSignature",
								data: { csrfToken: "<cfoutput>#csrfToken#</cfoutput>", fresh: fresh === true }, dataType: "json" })
								.done(function (r) {
									if (typeof r === "string") { try { r = JSON.parse(r); } catch (e) { r = null; } }
									if (!r || !r.success || !r.signature || r.signature === box.getAttribute("data-signature")) { busy = false; return; }
									jQuery.ajax({ url: window.location.pathname + window.location.search, dataType: "html", cache: false })
										.done(swapIn).always(function () { busy = false; });
								})
								.fail(function () { busy = false; });
						}
						setInterval(check, 60000);
						document.addEventListener("visibilitychange", check);
						// As soon as the last admin window closes (2026-11-04, owner): what was just done in it - running the update, a new post,
						// a setting - shows in Up next now. Counting the open windows every couple of seconds costs next to nothing.
						var windowsOpen = 0;
						setInterval(function () {
							var open = jQuery(".k-window:visible").length;
							if (windowsOpen > 0 && open === 0) { setTimeout(function () { check(true); }, 400); }
							windowsOpen = open;
						}, 2000);
					})();
					<!--- Up next: the x hides a suggestion until something new happens (AdminHome.cfc hide). --->
					$(document).on("click", ".adminHomeHide", function () {
						var button = $(this), wrap = button.closest(".adminHomeSuggestWrap");
						wrap.fadeTo(150, .3);
						jQuery.ajax({ type: "post", url: "<cfoutput>#application.baseUrl#</cfoutput>/api/Posts.cfc?method=hideUpNext",
							data: { csrfToken: "<cfoutput>#csrfToken#</cfoutput>", kind: button.data("kind"), signature: String(button.data("signature")) }, dataType: "json" })
							.done(function () { wrap.remove(); }).fail(function () { wrap.fadeTo(150, 1); });
					});
					<!--- A group's page in place of the home; the address carries it (group-logs), so Back and a refresh keep it. --->
					(function () {
						function show() {
							var m = /^#group-([a-z]+)$/.exec(window.location.hash), page = m ? document.getElementById("adminGroup-" + m[1]) : null;
							document.getElementById("adminHome").style.display = page ? "none" : "";
							Array.prototype.forEach.call(document.querySelectorAll(".adminGroupPage"), function (p) { p.style.display = p === page ? "" : "none"; });
						}
						<!--- No page loads: a group is shown in place, and the address changes only after the #, so the browser's Back
						button returns to the home view and a refresh keeps the group open. --->
						Array.prototype.forEach.call(document.querySelectorAll(".adminHomeGroup"), function (b) {
							b.addEventListener("click", function () {
								// A card that is one window (Statistics, 2026-12-18) opens it.
								if (b.getAttribute("data-window")) { createAdminInterfaceWindow(Number(b.getAttribute("data-window"))); return; }
								window.history.pushState(null, "", "#group-" + b.getAttribute("data-group")); show(); window.scrollTo(0, 0);
							});
						});
						Array.prototype.forEach.call(document.querySelectorAll(".adminHomeBack"), function (a) {
							a.addEventListener("click", function (e) { e.preventDefault(); window.history.replaceState(null, "", window.location.pathname + window.location.search); show(); });
						});
						window.addEventListener("popstate", show);
						window.addEventListener("hashchange", show);
						show();
					})();
				</script>

			</span>
		</div>

		<!--- The Kendo theme's primary color (owner, 10-20), as its primary buttons use it (blog.cfc getPrimaryColorsByTheme): the
		edge of an Up next suggestion, the new-this-week note on the groups, and the This week line and bars. Blue if it can't be read. --->
		<cfscript>
			try {
				homeAccent = application.blog.themes.getPrimaryColorsByTheme(kendoTheme: kendoTheme, setting: "accentColor");
			} catch (any cfcatch) {
				homeAccent = "";
			}
			if (not reFindNoCase("^##?[0-9a-f]{3,8}$|^rgba?\(", trim(homeAccent))) {
				homeAccent = "##0969da";
			}
			if (reFindNoCase("^[0-9a-f]{3,8}$", trim(homeAccent))) {
				homeAccent = "##" & trim(homeAccent);
			}
		</cfscript>
		<!--- Stylesheet for the icon and tooltips. --->
		<style>
			<!--- The regrouped home (5.0). --->
			#adminHome, .adminGroupPage { --homeAccent: <cfoutput>#homeAccent#</cfoutput>; }
			#adminHome, .adminGroupPage { max-width: 980px; margin: 0 auto; }
			.adminHomeSection { margin-top: 0; padding: 2px 12px 16px; }
			.adminHomeSection + .adminHomeSection { border-top: 1px solid rgba(128, 128, 128, .35); }
			<!--- Less room above Up next (owner, 2026-10-28): the paragraph and menu wrapper around the home add no space of their own, and the first heading sits close under the page title. --->
			#innerContentContainer > p.bottomContent { margin: 0; padding: 0; }
			#iconNavMenu { margin-top: 0; }
			#adminHome > .adminHomeSection:first-child .adminHomeHeading { margin-top: 4px; }
			.adminHomeSearch { position: relative; max-width: 520px; margin: 4px 0 6px; }
			.adminHomeSearch .k-autocomplete { width: 100%; }
			.adminHomeSearch input { width: 100%; box-sizing: border-box; padding-left: 34px !important; }
			.adminHomeSearchIcon { position: absolute; left: 11px; top: 50%; transform: translateY(-50%); opacity: .75; pointer-events: none; z-index: 2; }
			<!--- The results (2026-12-11): a Kendo list with a label over each group, like a header, instead of Kendo's small tag on the right. --->
			.adminHomeSearchList .k-list .k-item { padding: 4px 10px; min-height: 0; }
			.adminHomeSearchList .k-list .k-item.k-first { position: relative; padding-top: 31px; border-top: 1px solid rgba(128,128,128,.3); }
			.adminHomeSearchList .k-list .k-item.k-first:first-child { border-top: 0; }
			.adminHomeSearchList .k-list .k-item > .k-group { position: absolute; top: 0; left: 0; right: 0; padding: 7px 10px 4px; margin: 0; border-radius: 0; font-size: 11px; font-weight: 600; line-height: 1.6; text-transform: uppercase; letter-spacing: .06em; text-align: left; background: transparent; color: inherit; opacity: .7; pointer-events: none; }
			<!--- The label of the group at the top of the list (Kendo keeps it there while the list scrolls). --->
			.adminHomeSearchList .k-group-header { padding: 7px 10px 4px !important; font-size: 11px; font-weight: 600; line-height: 1.6; text-transform: uppercase; letter-spacing: .06em; text-align: left; opacity: .7; border: 0; color: inherit !important; background: transparent !important; }
			.adminSearchRow { display: flex; align-items: center; gap: 10px; min-width: 0; }
			.adminSearchIcon { flex: 0 0 28px; width: 28px; height: 28px; display: inline-flex; align-items: center; justify-content: center; }
			.adminSearchIcon img { max-width: 28px; max-height: 28px; object-fit: cover; border-radius: 3px; }
			.adminSearchIcon i { font-size: 16px; opacity: .8; }
			.adminSearchText { display: flex; flex-direction: column; min-width: 0; line-height: 1.3; }
			.adminSearchName { font-size: 14px; }
			.adminSearchName, .adminSearchDetail { white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
			.adminSearchDetail { font-size: 12px; opacity: .7; }
			.adminHomeHeading { font-size: 13px; text-transform: uppercase; letter-spacing: .06em; opacity: .75; margin: 18px 0 10px; text-align: left; }
			.adminHomeGrid { display: grid; grid-template-columns: repeat(auto-fill, minmax(<cfif session.isMobile>130<cfelse>150</cfif>px, 1fr)); gap: 14px;  grid-auto-rows: 1fr; }
			.adminHomeTile { position: relative; display: flex; flex-direction: column; align-items: center; gap: 8px; padding: 14px 8px 12px; border: 1px solid rgba(128,128,128,.35); border-radius: 8px; text-align: center; text-decoration: none; color: inherit; cursor: pointer; font: inherit; }
			.adminHomeTile:hover, .adminHomeTile:focus { box-shadow: 0 0 2px 1px rgba(0, 140, 186, 0.5); }
			.adminHomeTile img { width: <cfif session.isMobile>56<cfelse>72</cfif>px; height: <cfif session.isMobile>56<cfelse>72</cfif>px; object-fit: contain; }
			.adminHomeName { font-weight: bold; }
			.adminHomeWhat { font-size: 13px; opacity: .75; line-height: 1.3; }
			.adminHomeStatus { font-size: 13px; font-weight: bold; color: #d1242f; }
			.adminHomeStatus.adminHomeInfo { color: var(--homeAccent); }
			.adminHomeBadge { position: absolute; top: 8px; right: 8px; background: #d1242f; color: #ffffff; font-size: 12px; font-weight: bold; border-radius: 10px; padding: 2px 7px; }
			<!--- Up next is always three tiles (2026-10-20): three equal columns on a computer. --->
			.adminHomeQuick .adminHomeGrid { grid-template-columns: <cfif session.isMobile>repeat(auto-fill, minmax(150px, 1fr))<cfelse>repeat(3, minmax(0, 1fr))</cfif>; }
			.adminHomeQuick .adminHomeTile { flex-direction: row; justify-content: flex-start; padding: 10px 12px; text-align: left; }
			.adminHomeQuick .adminHomeTile img { width: 40px; height: 40px; }
			<!--- Up next suggestions (things that need the owner now) have a line in the theme's primary color down the left, and an x at the
			top right; the always-there shortcuts (Create Post, Create Page...) have neither. --->
			.adminHomeSuggestWrap { position: relative; }
			.adminHomeSuggestWrap > .adminHomeTile { box-sizing: border-box; height: 100%; border-left: 4px solid var(--homeAccent); }
			.adminHomeSuggestText { display: flex; flex-direction: column; gap: 2px; min-width: 0; }
			.adminHomeQuick .adminHomeGrid { grid-auto-rows: 1fr; }   <!--- every tile as tall as the tallest, also when the row wraps --->
			.adminHomeQuick .adminHomeGrid > * { align-self: stretch; }
			.adminHomeQuick .adminHomeGrid > a.adminHomeTile { box-sizing: border-box; height: 100%; }
			.adminHomeHide { position: absolute; top: 4px; right: 6px; border: 0; background: none; color: inherit; opacity: .55; font-size: 18px; line-height: 1; cursor: pointer; padding: 2px 4px; }
			.adminHomeHide:hover, .adminHomeHide:focus { opacity: 1; }
			.adminHomeCaughtUp { text-align: left; margin: -4px 0 10px; opacity: .8; }
			<!--- Traffic cards (5.0). --->
			.adminTrafficGrid { display: grid; grid-template-columns: repeat(auto-fill, minmax(<cfif session.isMobile>220<cfelse>210</cfif>px, 1fr)); gap: 14px; text-align: left; }
			.adminTrafficCard { border: 1px solid rgba(128,128,128,.35); border-radius: 8px; padding: 12px 14px; min-width: 0; }
			.adminComingUpRow { margin-top: 8px; padding: 2px 4px; border-radius: 4px; }
			.adminComingUpRow:hover, .adminComingUpRow:focus { outline: 1px solid var(--homeAccent); }
			.adminComingUpWhen { font-size: 13px; }
			.adminComingUpWaiting { opacity: .75; }
			/* Waiting for you (2026-12-10). */
			.adminWaitingRow { display: flex; align-items: center; gap: 12px; padding: 10px 12px; margin-bottom: 8px; border-radius: 6px; text-align: left; flex-wrap: wrap; }
			.adminWaitingText { flex: 1 1 280px; min-width: 0; }
			.adminWaitingWhat { font-weight: bold; word-break: break-word; }
			.adminWaitingWho, .adminWaitingNote, .adminWaitingFor { opacity: .8; font-size: 90%; margin-top: 2px; }
			.adminWaitingResult { font-weight: bold; margin-top: 4px; }
			.adminWaitingButtons { display: flex; gap: 6px; align-items: center; }
			.adminComingUpRow .adminTrafficNote { white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
			.adminTrafficLink { cursor: pointer; } .adminTrafficLink:hover, .adminTrafficLink:focus { border-color: var(--homeAccent); outline: none; }
			.adminTrafficTitle { font-weight: bold; margin-bottom: 8px; }
			.adminTrafficBig { font-size: 30px; font-weight: bold; line-height: 1.1; }
			.adminTrafficNote { font-size: 13px; opacity: .75; margin-top: 2px; }
			.adminTrafficLine { display: block; width: 100%; height: 56px; margin-top: 8px; color: var(--homeAccent); }
			.adminTrafficRow { display: grid; grid-template-columns: auto 1fr auto; gap: 2px 8px; align-items: center; font-size: 13px; margin-top: 6px; }
			.adminTrafficRow .adminTrafficLabel { grid-column: 1 / 3; white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
			.adminTrafficRow .adminTrafficDot + .adminTrafficLabel { grid-column: 2 / 3; }
			.adminTrafficCount { font-weight: bold; }
			.adminTrafficBar { grid-column: 1 / -1; height: 5px; border-radius: 3px; background: rgba(128,128,128,.2); overflow: hidden; }
			.adminTrafficBar > span { display: block; height: 100%; background: var(--homeAccent); }
			.adminTrafficStack { display: flex; height: 12px; border-radius: 6px; overflow: hidden; background: rgba(128,128,128,.2); margin-bottom: 4px; }
			.adminTrafficDot { width: 10px; height: 10px; border-radius: 50%; }
			.adminTrafficPart0 { background: var(--homeAccent); } .adminTrafficPart1 { background: color-mix(in srgb, var(--homeAccent) 55%, #ffffff); } .adminTrafficPart2 { background: color-mix(in srgb, var(--homeAccent) 60%, #000000); } .adminTrafficPart3 { background: #9aa4ae; }
			.adminHomeCrumb { text-align: left; margin: 10px 0 0; padding: 5px; }
			<!--- Phones (2026-10-24, owner): below 768px the breadcrumb isn't the triangle kind, it's a box in the theme's alternate color with
			the "selected" text color - hard to read on some themes - and the current group's link (k-content) drew as a blank white bar. In
			the admin it is plain text in the page's own color, the current group in bold. --->
			@media only screen and (max-width: 767px) {
				.adminHomeCrumb .cd-breadcrumb { background-color: transparent; padding: 0; margin: 0; }
				.adminHomeCrumb .cd-breadcrumb li > *, .adminHomeCrumb .cd-breadcrumb li::after { color: inherit; font-size: 1rem; }
				<!--- Its own rule: the theme's .cd-breadcrumb li.current > * is as specific as the line above and comes later. --->
				.adminHomeCrumb .cd-breadcrumb li.current > * { color: inherit; background: transparent; font-weight: bold; }
			}

			span.icon {
				<!--- To correctly align image, regardless of content height: --->
				vertical-align: top;
				display: inline-block;
				<!--- To horizontally center images and caption --->
				text-align: center;
				<!--- The width of the container also implies margin around the images. --->
				width: <cfif session.isMobile>105<cfelse>125</cfif>px;
				height: <cfif session.isMobile>130<cfelse>195</cfif>px;
			}

			<!--- Room under the last row, so that a caption that wraps to two lines does not run into the border of the panel. --->
			#iconNavMenu {
				display: block;
				padding-bottom: 25px;
			}

			.icon img {
				width: <cfif session.isMobile>90<cfelse>133</cfif>px;
				height: <cfif session.isMobile>90<cfelse>133</cfif>px;;
			}

			<!--- Add a hover effect (blue shadow) --->
			.icon img:hover {
				box-shadow: 0 0 2px 1px rgba(0, 140, 186, 0.5);
				opacity: .82;
			}

			.caption {
				<!--- Make the caption a block so it occupies its own line. --->
				display: block;
			}

			<!--- Custom classes for the tooltips. These classes will be used to override the base k-tooltip class. --->
			.iconBottomRow {
				width: var(--toolTipWidth);
				height: var(--toolTipHeight);
				font-size: var(--toolTipFontSize);
				border-radius: 10px;
			}

			<!--- Custom classes for the tooltips. These classes will be used to override the base k-tooltip class. --->
			.iconTopRow {
				width: var(--toolTipWidth);
				height: var(--toolTipHeight);
				font-size: var(--toolTipFontSize);
				border-radius: 10px;
			}

			.tooltipTemplateWrapper h3 {
				font-size: <cfif session.isMobile>12px<cfelse>1em</cfif>;
				font-weight: bold;
				padding: 0px 10px 5px;
				border-bottom: 1px solid #e2e2e2;
				text-align: left;
			}

			.tooltipTemplateWrapper p {
				font-size: <cfif session.isMobile>12px<cfelse>1em</cfif>;
				padding-top: 0px;
				padding-right: 10px;
				padding-bottom: 10px;
				padding-left: 10px;
				text-align: left;
			}
		</style>

		</span><!---<span id="iconNavMenu" class="postContent">	--->
		<!--- Build stamp (2026-12-17, owner: "beta version names shown somewhere, at least for admins, so we can easily determine where we are"):
		which deploy package this site is at, for whoever may open Blog Updates, which has the whole list. Visitors never see it. --->
		<cfif application.blog.users.windowOpens(40)>
			<cftry>
				<cfset buildStampLine = createObject("component", application.modelsComponentPath & ".services.BuildStamps").init().getLine()>
				<cfcatch type="any"><cfset buildStampLine = ""></cfcatch>
			</cftry>
			<cfif len(buildStampLine)>
				<cfoutput><span id="buildStamp" style="display: block; text-align: center; font-size: .8em; opacity: .7; padding: 0 0 10px;"><a href="javascript:createAdminInterfaceWindow(40);" title="This site's build: the last deploy package applied. Blog Updates lists them all.">Galaxie #encodeForHTML(buildStampLine)#</a></span></cfoutput>
			</cfif>
		</cfif>

	</p><!---<p class="bottomContent">--->

</div><!---<span id="innerContentContainer" class="transition-fade">--->
<!--- ?editPost=<id> (2026-10-20): opens that post in the editor, eg. from the Edit link in Site Wizard's starter content. --->
<!--- Blog Updates opens by itself with ?blogUpdates=1 (2026-12-23): the approval window comes back here after an update when the database
needs updating too. --->
<cfif structKeyExists(url, "blogUpdates") and application.blog.users.windowOpens(40)>
	<script>$(function () { setTimeout(function () { createAdminInterfaceWindow(40); }, 300); });</script>
</cfif>
<cfif structKeyExists(url, "editPost") and isValid("integer", url.editPost) and url.editPost gt 0>
	<script>$(function () { setTimeout(function () { createAdminInterfaceWindow(6, <cfoutput>#int(url.editPost)#</cfoutput>); }, 300); });</script>
</cfif>
<!--- Approve an update (2026-12-19, owner: "I would prefer a popup window in a kendo window"): while the release updater on the server
waits for an answer, window 141 opens by itself, here and with ?approveRelease=1. The page asks every 15 seconds
while it is in view, and opens the window once for each update; closed, it stays closed until the next one. A window still open
from an earlier update is replaced by the new one (2026-12-22). Only with
releaseUpdater=yes in config/galaxie.ini.cfm, for those with Approve Releases (models/services/ReleaseApproval.cfc). --->
<!--- ?approveRelease=1 never ends in silence (2026-12-23, owner: "This should indicate my role in the next update (Your current roles
are: xxx')"): when the approval window can't open, a message says why, with the person's own roles, and what to do. --->
<cfif structKeyExists(url, "approveRelease")>
	<cfset releaseWhy = "">
	<cftry>
		<cfset releaseWhyService = createObject("component", application.modelsComponentPath & ".services.ReleaseApproval").init()>
		<cfset releaseRoles = len(trim(currentUserRole)) ? listChangeDelims(currentUserRole, ", ") : "none">
		<cfif not releaseWhyService.enabled()>
			<cfset releaseWhy = "Approving updates in the blog isn't switched on here. Put releaseUpdater=yes under [default] in config/galaxie.ini.cfm on the server; the blog reads it each time, so no restart is needed.">
		<cfelseif not application.blog.users.windowOpens(141)>
			<cfset releaseCapabilityMade = arrayLen(ormExecuteQuery("FROM Capability WHERE CapabilityName = :name", { name: "ApproveReleases" })) gt 0>
			<cfif not releaseCapabilityMade>
				<cfset releaseWhy = "Your current roles are: #releaseRoles#. The Approve Releases permission hasn't been made in this blog yet: it is made when the admin home opens with the switch on, so reload this page once. If this message comes back, the blog's error log says why (""The Approve Releases capability couldn't be made"").">
			<cfelse>
				<cfset releaseWhy = "Your current roles are: #releaseRoles#. None of them has Approve Releases, which approving an update needs. " & (application.blog.users.windowOpens(136) ? "Open Roles, choose your role and turn on Approve Releases, then open this page again." : "Ask an Administrator to turn on Approve Releases for your role in Roles, then sign out and in again.")>
			</cfif>
		</cfif>
		<cfcatch type="any">
			<cfset releaseWhy = "The approval window couldn't be prepared: #cfcatch.message#">
		</cfcatch>
	</cftry>
	<cfif len(releaseWhy)>
		<cfoutput>
		<script>
			$(function () {
				setTimeout(function () {
					var why = "#encodeForJavaScript(releaseWhy)#";
					if (window.kendo && kendo.ui && kendo.ui.ExtAlertDialog) {
						$.when(kendo.ui.ExtAlertDialog.show({ title: "The approval window can't open", message: $("<div>").text(why).html(), icon: "k-ext-warning", width: "#application.kendoExtendedUiWindowWidth#", height: "260px" }));
					} else { alert(why); }
				}, 500);
			});
		</script>
		</cfoutput>
	</cfif>
</cfif>
<cfif application.blog.users.windowOpens(141)>
	<cftry>
		<cfset releaseHome = createObject("component", application.modelsComponentPath & ".services.ReleaseApproval").init()>
		<cfset releaseHomeOn = releaseHome.enabled()>
		<cfset releaseHomeRequest = releaseHomeOn ? releaseHome.pending() : { waiting: false, id: "" }>
		<cfcatch type="any"><cfset releaseHomeOn = false></cfcatch>
	</cftry>
	<cfif releaseHomeOn>
		<cfoutput>
		<script>
			$(function () {
				var shownFor = "";
				function openApproval(id) {
					shownFor = id;
					// Leave a window that already shows this request alone (a code may be half typed); any other one is replaced.
					if (id && $("##releaseApprovalWindow ##ra").attr("data-request") === id) { return; }
					createAdminInterfaceWindow(141);
				}
				<cfif releaseHomeRequest.waiting or structKeyExists(url, "approveRelease")>setTimeout(function () { openApproval("#encodeForJavaScript(releaseHomeRequest.id)#"); }, 400);</cfif>
				setInterval(function () {
					if (document.hidden) { return; }
					$.ajax({ type: "post", url: "#application.baseUrl#/api/Release.cfc?method=getState", dataType: "json", data: { csrfToken: "#csrfToken#" } }).then(function (r) {
						if (r && r.success && r.request && r.request.waiting && r.request.id !== shownFor) { openApproval(r.request.id); }
					});
				}, 15000);
			});
		</script>
		</cfoutput>
	</cfif>
</cfif>
