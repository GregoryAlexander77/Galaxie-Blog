<!--- Integrations (window 133, 2026-11-22, owner: public API design step 2). Outgoing webhooks: the blog tells another service when
something happens (a post goes live, a comment is approved...). Administrators only (EditServerSetting), like Sign-in Options.
The work is in models/services/Webhooks.cfc; this window calls api/Integrations.cfc. 2026-11-23 (step 3): the public API's address,
its docs and its tokens (models/services/PublicApi.cfc). 2026-12-12 (owner): Post to social media, above Webhooks: the Auto-post
plugin's cards, one per network (plugins/autopost/settings.cfm), when the plugin is there. They were on the plugin's own Settings page,
which now points here. 2026-12-13 (owner): an accordion like Blog Options, one section each (see the order below).
createAdminInterfaceWindow(133, 'fediverse') opens at a section: a plugin's folder name, api or webhooks. --->
<cfsilent>
<cfset igBlockClass = HtmlUtilsObj.getKendoClass('')>
</cfsilent>
<style>
	#integrationsWindow .k-button .fontAwesomeIcon { margin-right: 6px; }
	#integrationsWindow .igRow { display: flex; align-items: center; gap: 10px; padding: 8px 4px; border-top: 1px solid rgba(128,128,128,.25); flex-wrap: wrap; }
	#integrationsWindow .igRow:first-child { border-top: none; }
	#integrationsWindow .igWho { flex: 1 1 260px; min-width: 0; }
	#integrationsWindow .igWho .igUrl { word-break: break-all; }
	#integrationsWindow .igButtons { display: flex; gap: 6px; flex-wrap: wrap; }
	#integrationsWindow .igEmpty { padding: 8px 4px; opacity: .8; }
	#integrationsWindow .igEvents .igOption { margin-bottom: 8px; }
	#integrationsWindow .igEvents .k-form-hint.igEventHint { display: block; margin-top: 4px; }
	/* The event picker's list (a Kendo MultiSelect, 2026-12-10): what happens, with the event's name under it. */
	.igEventItem .k-form-hint { display: block; margin: 0; font-size: 85%; }
	#integrationsWindow .igSecret { font-family: Consolas, "Courier New", monospace; word-break: break-all; padding: 8px; border: 1px dashed rgba(128,128,128,.6); margin: 6px 0; }
	#integrationsWindow table.igLog { width: 100%; border-collapse: collapse; }
	#integrationsWindow table.igLog td, #integrationsWindow table.igLog th { padding: 4px 6px; border-top: 1px solid rgba(128,128,128,.25); text-align: left; vertical-align: top; }
	#integrationsWindow table.igLog td.igText { word-break: break-word; max-width: 320px; }
	/* "Shown only this once" is a warning callout (blockquote.k-notification-warning, blogContentCss.cfm; 2026-12-10, owner). What a
	   receiving service gets is on galaxieblog.org (Receiving Galaxie Webhooks). */
	#integrationsWindow blockquote.k-notification-info, #integrationsWindow blockquote.k-notification-warning { margin: 0; }
	#integrationsWindow blockquote p { margin: 0 0 8px; }
	#integrationsWindow .igScopes label { display: flex; align-items: flex-start; gap: 6px; margin: 3px 0; max-width: 95%; }
	#integrationsWindow .igScopes label .k-checkbox { flex: none; margin-top: .25em; }
	/* The parts a token may use, in three groups (2026-12-10, owner): each part is a box, its name, and one line about it. */
	#integrationsWindow .igScopeGroup { margin: 0 0 14px; }
	#integrationsWindow .igScopeGroup:last-child { margin-bottom: 8px; }
	#integrationsWindow .igScopeGroupTitle { font-weight: 600; margin: 0 0 6px; }
	#integrationsWindow .igTokenForm .igScopeGroupTitle .k-form-hint { display: inline; font-weight: normal; margin-left: 6px; }
	#integrationsWindow .igScopeGroup .igOption { margin: 0; padding: 7px 8px; row-gap: 0; border-radius: 4px; }
	/* Every other part tinted, like the lists (owner, 2026-12-13: "can make a token have alternating rows"); the group's title is the first child. */
	#integrationsWindow .igScopeGroup .igOption:nth-child(odd) { background-image: linear-gradient(rgba(128,128,128,.07), rgba(128,128,128,.07)); }
	#integrationsWindow .igTokenForm .igScopeGroup .igOption .k-form-hint { margin-top: 0; }
	/* The token form's help lines line up with the boxes above them (95% wide) and wrap there (2026-12-10). */
	#integrationsWindow .igTokenForm .k-form-hint { display: block; max-width: 95%; margin-top: 4px; }
	/* A switch with its help (2026-12-10, owner: "crowded"): the box, its name, and the help lined up under the name, with room
	   before the next one. */
	#integrationsWindow .igOption { display: grid; grid-template-columns: auto 1fr; column-gap: 8px; row-gap: 4px; align-items: start; max-width: 95%; margin: 0 0 16px; }
	#integrationsWindow .igOption .k-checkbox { margin-top: .2em; }
	/* Changes made with tokens: a line between its two switches (2026-12-10, owner). */
	#integrationsWindow .igApiSwitches .igOption + .igOption { border-top: 1px solid rgba(128,128,128,.45); padding-top: 12px; }
	#integrationsWindow .igOption .k-form-hint { grid-column: 2; display: block; margin: 0; max-width: none; }
	#integrationsWindow .igOption:last-child { margin-bottom: 0; }
	/* The theme gives .k-form-hint an 8px left margin, which made help lines start a little right of the text above them. */
	#integrationsWindow .k-form-hint { margin-left: 0; }
	#integrationsWindow .igSectionButtons { margin-top: 4px; }
	#integrationsWindow code.igApiUrl { word-break: break-all; }
	/* The accordion (2026-12-13), flat like Blog Options': Kendo's own lines off, the rows' dividing lines back on. */
	#integrationsPanelBar, #integrationsPanelBar .k-item, #integrationsPanelBar .k-link, #integrationsPanelBar .k-header,
	#integrationsPanelBar .k-content, #integrationsPanelBar .k-panelbar-content, #integrationsPanelBar .k-panelbar-item,
	#integrationsPanelBar .k-panelbar-link, #integrationsPanelBar .k-group,
	#integrationsPanelBar > .k-item > *, #integrationsPanelBar > .k-item > * > * { border: none !important; box-shadow: none !important; background-image: none !important; }
	#integrationsPanelBar td.border { border-top: 1px solid #ddd !important; }
	#integrationsPanelBar .igPanel { padding: 15px; }
	/* Buttons at the end of a block (owner, 2026-12-13: "a divider between this submit button and the body above it", "some space
	   underneath"), in every section: a row of buttons (tr.igButtonRow) has a dividing line above it like the other rows and room
	   below before the next bar; buttons under text in the same cell (.igEndButtons) get the same line and room. */
	#integrationsPanelBar tr.igButtonRow > td { padding-top: 10px !important; padding-bottom: 22px !important; }
	/* Make a token (owner, 2026-12-13: "this button needs some room at the bottom"): the token form opens right under it, so more room there. */
	#integrationsPanelBar tr.igButtonRow:has(#igTokenAdd) > td { padding-bottom: 32px !important; }
	/* The lists (owner, 2026-12-13: "Use alternating colors in these rows and make the buttons wider so they don't wrap"): Fediverse's
	   Recent posts, Followers and messages sent, The last ones sent to social media, the webhooks, tokens, deliveries and changes.
	   The light tint of Roles and Configure Menu on every other row, cells centred, buttons on one line. */
	#integrationsWindow table.fvList > tbody > tr:nth-child(even) > td, #integrationsWindow table.apHistory > tbody > tr:nth-child(odd) > td,
	#integrationsWindow table.igLog > tbody > tr:nth-child(odd) > td, #integrationsWindow .igRow:nth-child(odd) { background-image: linear-gradient(rgba(128,128,128,.07), rgba(128,128,128,.07)); }
	#integrationsWindow table.fvList td, #integrationsWindow table.fvList th, #integrationsWindow table.apHistory td,
	#integrationsWindow table.igLog td, #integrationsWindow table.igLog th { vertical-align: middle !important; padding-top: 6px !important; padding-bottom: 6px !important; }
	#integrationsWindow table.fvList .k-button, #integrationsWindow table.apHistory .k-button, #integrationsWindow table.igLog .k-button,
	#integrationsWindow .igRow .k-button { white-space: nowrap; min-width: max-content; }
	#integrationsWindow table.fvList td:last-child, #integrationsWindow table.igLog td:last-child { width: 1%; white-space: nowrap; }
	#integrationsPanelBar .igEndButtons { border-top: 1px solid #ddd; margin-top: 12px; padding-top: 12px; padding-bottom: 14px; }
	/* The section's title is on its bar, so the same heading at the top of the section isn't shown again. */
	#integrationsPanelBar table.igTable > tbody:first-of-type > tr:first-child > td > h4.adminBlockHeading:first-child { display: none; }
	/* Your profiles (2026-12-13): one row a network, its icon and name on the left; the address, the arrows that set the order and
	   an Open button on the right, with its help (or a suggestion) under them. */
	/* The same padding on every row: the theme pads a k-alt cell and not a k-content one, which made every other row's box start further right. */
	#integrationsWindow tr[data-key] > td, #integrationsWindow tr[data-ig="pfshow"]:not(.blockSpacer):not(.igButtonRow) > td { padding: 8px 6px !important; }
	#integrationsWindow .pfName { white-space: nowrap; }
	#integrationsWindow .pfName i { width: 1.25em; text-align: center; margin-right: 4px; }
	#integrationsWindow .pfLine { display: flex; align-items: center; gap: 6px; max-width: 95%; }
	#integrationsWindow .pfLine .k-textbox { flex: 1 1 auto; min-width: 0; width: auto; }
	#integrationsWindow .pfLine .k-button { flex: none; padding-left: 8px; padding-right: 8px; }
	#integrationsWindow .pfLine .k-button .fontAwesomeIcon { margin-right: 0; }
	#integrationsWindow .pfLine .k-textbox.pfSuggested { font-style: italic; }
	#integrationsWindow .pfHelp { display: block; max-width: 95%; margin-top: 4px; }
	#integrationsWindow .pfSuggestion { display: block; max-width: 95%; margin-top: 4px; }
	/* Past the first five (owner, 2026-12-13: "only put 5 in the sidebar"): not in the Follow box or the footer. */
	#integrationsWindow tr.pfBeyond .pfName { opacity: .55; }
	#integrationsWindow .pfBeyondHint { display: block; max-width: 95%; margin-top: 4px; font-style: italic; }
	#integrationsWindow .pfSuggestion .k-button { margin-left: 6px; padding: 0 8px; }
	#integrationsWindow .pfProblem { display: block; max-width: 95%; margin-top: 4px; color: #c0392b; }
	@media (max-width: 640px) {
		#integrationsWindow .pfName span.pfLabel { display: none; }
	}
	/* Custom feeds (2026-12-14): one row a feed, its name on the left; on the right its name, address, categories and tags, whole posts
	   or summaries and Show on the site, then how many posts it has and its buttons. The same padding on every row, as for Your profiles. */
	#integrationsWindow tr[data-cf] > td { padding: 10px 6px !important; }
	#integrationsWindow .cfTitle { word-break: break-word; }
	#integrationsWindow .cfTitle i { width: 1.25em; text-align: center; margin-right: 4px; color: #f26522; }
	#integrationsWindow .cfGrid { display: grid; grid-template-columns: max-content minmax(0, 1fr); column-gap: 12px; row-gap: 9px; align-items: center; max-width: 95%; }
	#integrationsWindow .cfGrid > .cfLabel { text-align: right; }
	#integrationsWindow .cfGrid .k-textbox { width: 100%; box-sizing: border-box; }
	/* The blog's part of the address, then the box for the feed's own part; on a narrow screen the box goes under it. */
	#integrationsWindow .cfAddress { display: flex; flex-wrap: wrap; align-items: center; column-gap: 4px; row-gap: 4px; min-width: 0; }
	#integrationsWindow .cfAddressStart { flex: 0 1 auto; min-width: 0; overflow-wrap: anywhere; opacity: .75; }
	#integrationsWindow .cfAddress .k-textbox { flex: 1 1 10em; width: auto; min-width: 8em; }
	#integrationsWindow .cfPickers { display: grid; grid-template-columns: repeat(auto-fit, minmax(min(12em, 100%), 1fr)); gap: 8px; min-width: 0; }
	#integrationsWindow .cfPicker { display: flex; align-items: center; gap: 6px; min-width: 0; }
	#integrationsWindow .cfPicker > i { flex: none; width: 16px; text-align: center; opacity: .7; }
	#integrationsWindow .cfPicker .k-multiselect { flex: 1; min-width: 0; width: 100%; }
	/* A box with a category or tag in it keeps its typing space out of the way until it's clicked, so a long name doesn't make it two lines. */
	#integrationsWindow .cfPicker .k-multiselect-wrap:has(li) > input.k-input:not(:focus) { position: absolute; width: 1px !important; height: 1px; min-width: 0; opacity: 0; }
	#integrationsWindow .cfChoices { display: flex; flex-wrap: wrap; align-items: center; column-gap: 18px; row-gap: 6px; }
	#integrationsWindow .cfChoices label { margin: 0; }
	#integrationsWindow .cfShowHint { display: block; margin-top: 3px; }
	#integrationsWindow .cfLine { display: flex; flex-wrap: wrap; align-items: center; gap: 6px; max-width: 95%; margin-top: 12px; }
	#integrationsWindow .cfCount { flex: 1 1 12em; margin: 0; }
	#integrationsWindow .cfLine .k-button { flex: none; white-space: nowrap; }
	#integrationsWindow .cfLine .k-button.cfIcon { padding-left: 8px; padding-right: 8px; }
	#integrationsWindow .cfLine .k-button.cfIcon .fontAwesomeIcon { margin-right: 0; }
	#integrationsWindow .cfProblem { display: block; max-width: 95%; margin-top: 6px; color: #c0392b; }
	#integrationsWindow .cfBad { border-color: #c0392b !important; }
	@media (max-width: 640px) {
		#integrationsWindow .cfTitle .cfTitleText { display: none; }
		#integrationsWindow .cfGrid { grid-template-columns: minmax(0, 1fr); row-gap: 4px; }
		#integrationsWindow .cfGrid > .cfLabel { text-align: left; margin-top: 6px; }
		#integrationsWindow .cfGrid > .cfLabel:empty { display: none; }
		/* On a phone the buttons are their icons (each still has its name for screen readers and as its tip), so they fit on one line. */
		#integrationsWindow .cfLine .k-button .cfButtonText { display: none; }
		#integrationsWindow .cfLine { gap: 4px; }
		#integrationsWindow .cfLine .k-button, #integrationsWindow .cfLine .k-button.cfIcon { padding-left: 7px; padding-right: 7px; min-width: 0; }
		#integrationsWindow .cfLine .k-button .fontAwesomeIcon { margin-right: 0; }
		#integrationsWindow .cfCount { flex-basis: 100%; }
		/* The left column holds only each feed's icon on a phone: narrow, so the boxes and buttons get the room. */
		#integrationsPanelBar li[data-section="feeds"] table.igTable col:first-child { width: 34px !important; }
		#integrationsWindow tr[data-cf] > td.cfTitle { padding-left: 2px !important; padding-right: 2px !important; text-align: center; }
	}
</style>
<cfscript>
	// The plugins with a card here (2026-12-13, Plugins.cfc getIntegrations): Post to social media (autopost) and the Fediverse, each
	// there only when its plugin is in the plugins folder. Their settings need the plugin on, and someone who may manage plugins
	// (api/Plugins.cfc pluginAction checks the same). 2026-12-12: autopost's was written here by name.
	igPlugins = [];
	try {
		igPlugins = application.blog.plugins.getIntegrations();
	} catch (any cfcatch) {
		igPlugins = [];
	}
	igSocial = arrayLen(igPlugins) ? "yes" : "";
</cfscript>
<cfsavecontent variable="igTableStart"><table class="k-content adminBlocks igTable" width="100%" cellpadding="5" cellspacing="0" border="0" style="table-layout: fixed">
	<colgroup><col style="width: 20%"><col></colgroup></cfsavecontent>
<!--- Your profiles (2026-12-13, owner): the blog's own accounts on other sites, for the menu, the Follow box in the sidebar, the footer, rel="me"
and the structured data (models/services/SocialProfiles.cfc). The networks' rows are drawn by the script below, in the owner's order. --->
<cfscript>
	// The numbers for the hints (before a reinit, the service isn't there yet: its own defaults).
	pfMenuIconMax = 3;
	pfPodMax = 5;
	pfFollowLabel = "Follow us on";
	try {
		pfMenuIconMax = application.blog.socialProfiles.getMenuIconMax();
		pfPodMax = application.blog.socialProfiles.getPodMax();
		pfFollowLabel = application.blog.socialProfiles.getFollowMenu().label;
	} catch (any cfcatch) {}
</cfscript>
<cfsavecontent variable="igProfilesSection"><cfoutput>
	<li data-section="profiles">Your profiles
	<div class="k-content"><div class="igPanel">#igTableStart#
	<cfset igPfClass = HtmlUtilsObj.getKendoClass('')>
	<tr data-ig="pfintro"><td colspan="2" class="#igPfClass#">
		<h4 class="adminBlockHeading">Your profiles</h4>
		Your accounts on other sites. Galaxie links to them from the menu, a Follow box in the sidebar and the footer, and tells
		Mastodon and search engines that they're yours. Type the address, or just the name: <em>@you@mastodon.social</em>, <em>you.bsky.social</em> or a
		GitHub name each become the full address when you save. Leave a site empty to skip it. The arrows set the order they're shown in.
		<span class="k-form-hint" style="display: block; margin-top: 6px;">The first #pfPodMax# you fill in show in the Follow box and the footer; the menu's #encodeForHtml(pfFollowLabel)# submenu has them all.</span>
	</td></tr>
	<tr data-ig="pfloading"><td colspan="2" class="#igPfClass#"><div class="igEmpty" id="pfLoading">Loading...</div></td></tr>
	<cfset igPfShowClass = HtmlUtilsObj.getKendoClass(igPfClass)>
	<tr data-ig="pfshow" class="blockSpacer"><td colspan="2" class="#igPfShowClass# border"></td></tr>
	<tr data-ig="pfshow">
		<td class="#igPfShowClass#" align="right" valign="top">Show them:</td>
		<td class="#igPfShowClass#">
			<div class="igOption"><input type="checkbox" class="k-checkbox" id="pfInMenu"><label for="pfInMenu">Show icons in the menu</label>
				<span class="k-form-hint">Small icons at the end of the menu bar, on computers, only while you have #pfMenuIconMax# or fewer. With more, and on phones, they're under About, #encodeForHtml(pfFollowLabel)#.</span></div>
			<div class="igOption"><input type="checkbox" class="k-checkbox" id="pfFollowPod"><label for="pfFollowPod">In a Follow box in the sidebar</label>
				<span class="k-form-hint">The first #pfPodMax#. The same switch as Sidebar: Follow in Themes, Content. It shows near the top of the sidebar, under Subscribe.</span></div>
			<div class="igOption"><input type="checkbox" class="k-checkbox" id="pfFollowNames"><label for="pfFollowNames">With their names in the Follow box</label>
				<span class="k-form-hint">A list with each site's name beside its icon, instead of a row of icons.</span></div>
			<div class="igOption"><input type="checkbox" class="k-checkbox" id="pfInFooter"><label for="pfInFooter">Show icons in the footer</label>
				<span class="k-form-hint">The same first #pfPodMax#, as a row of round icons near the top of the footer, on every page.</span></div>
			<div class="igOption" style="margin-top: 8px;"><span class="k-form-hint" id="pfFollowMenuHint" style="display: block;"></span></div>
		</td>
	</tr>
	<tr data-ig="pfshow" class="blockSpacer"><td colspan="2" class="#igPfShowClass# border"></td></tr>
	<tr data-ig="pfshow" class="igButtonRow">
		<td class="#igPfShowClass#"></td>
		<td class="#igPfShowClass#"><button type="button" class="k-button k-primary normalFontWeight" id="pfSave" title="Save your profiles"><i class="fontAwesomeIcon fas fa-check"></i>Save</button></td>
	</tr>
	<cfset igPfMeClass = HtmlUtilsObj.getKendoClass(igPfShowClass)>
	<tr data-ig="pfme" class="blockSpacer"><td colspan="2" class="#igPfMeClass# border"></td></tr>
	<tr data-ig="pfme"><td colspan="2" class="#igPfMeClass#">
		<h4 class="adminBlockHeading">The green check on Mastodon</h4>
		Every page links to your profiles with rel="me", whether or not they're shown. To have Mastodon show your blog's address with a green
		check on your profile, also put your blog's address, <em>#encodeForHtml(reReplace(application.blogHostUrl, "/$", "") & "/")#</em>, in one of your
		Mastodon profile's extra fields (Edit profile, Extra fields), and save it there after you save here.
	</td></tr>
	</table></div></div></li>
</cfoutput></cfsavecontent>
<!--- Custom feeds (2026-12-14, owner: "allow blog authors to create custom RSS feeds"): RSS feeds of the posts with some categories or
tags, each at its own address (models/services/CustomFeeds.cfc). The feeds' rows are drawn by the script below, in the owner's order. --->
<cfsavecontent variable="igFeedsSection"><cfoutput>
	<li data-section="feeds">Custom feeds
	<div class="k-content"><div class="igPanel">#igTableStart#
	<cfset igCfClass = HtmlUtilsObj.getKendoClass('')>
	<tr data-ig="cfintro"><td colspan="2" class="#igCfClass#">
		<h4 class="adminBlockHeading">Custom feeds</h4>
		Make an RSS feed of only some of your posts, such as one for your photography, for readers who don't want everything. A post is
		in a feed when it has one of the feed's categories or one of its tags; leave both empty for every post. Each feed has its own
		address, to share or put in a link.
		<span class="k-form-hint" style="display: block; margin-top: 6px;">Your blog's usual feed, which has every post, stays as it is.</span>
	</td></tr>
	<tr data-ig="cfloading"><td colspan="2" class="#igCfClass#"><div class="igEmpty" id="cfLoading">Loading...</div></td></tr>
	<tr data-ig="cfnone" style="display: none"><td colspan="2" class="#igCfClass#"><div class="igEmpty">No custom feeds yet. Click Add a feed to make one.</div></td></tr>
	<tr data-ig="cfbuttons" class="blockSpacer"><td colspan="2" class="#igCfClass# border"></td></tr>
	<tr data-ig="cfbuttons" class="igButtonRow">
		<td class="#igCfClass#"></td>
		<td class="#igCfClass#">
			<button type="button" class="k-button normalFontWeight" id="cfAdd" title="Add a feed to the list"><i class="fontAwesomeIcon fas fa-plus"></i>Add a feed</button>
			<button type="button" class="k-button k-primary normalFontWeight" id="cfSave" title="Save the feeds"><i class="fontAwesomeIcon fas fa-check"></i>Save</button>
		</td>
	</tr>
	</table></div></div></li>
</cfoutput></cfsavecontent>
<cfscript>
	// Right after Post to social media (2026-12-13), or first when that plugin isn't there.
	igProfilesFirst = not arrayLen(arrayFilter(igPlugins, function (p) { return p.name eq "autopost"; }));
</cfscript>
<!--- Section order (2026-12-13, owner): what works with every post first (Post to social media, Your profiles, Custom feeds (2026-12-14), then the Fediverse: the
plugins' cards, in their plugin.json order), then Webhooks, then API and tokens. --->
<ul id="integrationsPanelBar">
	<cfif igProfilesFirst><cfoutput>#igProfilesSection##igFeedsSection#</cfoutput></cfif>
	<cfloop array="#igPlugins#" index="igPlugin">
		<cfset igBlockClass = HtmlUtilsObj.getKendoClass('')>
		<cfset igPluginTitle = application.blog.plugins.getPluginTitle(igPlugin.name)>
		<!--- 2026-12-13 (owner): while the plugin is off, its settings show locked, under a notice with a Turn on button
		(pluginOffLock.cfm). They used to be left out, with only the notice. --->
		<cfset igShowLocked = false>
		<cfif igPlugin.state eq "off">
			<cftry>
				<cfset plugin = application.blog.plugins.getSettingsContext(igPlugin.name)>
				<cfset igShowLocked = isObject(plugin) and isObject(application.blog.plugins.getSettingsInstance(igPlugin.name))>
				<cfcatch type="any"><cfset igShowLocked = false></cfcatch>
			</cftry>
		</cfif>
		<cfoutput><li data-section="#encodeForHtmlAttribute(lCase(igPlugin.name))#"<cfif igShowLocked> class="igPluginOff" data-plugin="#encodeForHtmlAttribute(igPlugin.name)#" data-title="#encodeForHtmlAttribute(igPluginTitle)#"</cfif>>#encodeForHtml(igPlugin.title)#
		<div class="k-content"><div class="igPanel">
		<cfif igShowLocked>
			<div class="#igBlockClass# plOffNotice" style="padding: 12px; margin-bottom: 12px">
				<strong>#encodeForHtml(igPluginTitle)# is off.</strong> #encodeForHtml(igPlugin.offText)#
				Its settings are below, but they can't be changed until it is turned on.
				<div class="plOffButtons">
					<button type="button" class="k-button k-primary normalFontWeight igTurnOn" title="Turn this plugin on"><i class="fontAwesomeIcon fas fa-power-off"></i>Turn on #encodeForHtml(igPluginTitle)#</button>
					<button type="button" class="k-button normalFontWeight igOpenPlugins" title="Open the Plugins window"><i class="fontAwesomeIcon fas fa-puzzle-piece"></i>Open Plugins</button>
				</div>
			</div>
		</cfif>
		#igTableStart#</cfoutput>
		<cfif igPlugin.state eq "on" or igShowLocked>
			<cftry>
				<cfif not igShowLocked><cfset plugin = application.blog.plugins.getContext(igPlugin.name)></cfif>
				<cfset apClass = igBlockClass>
				<cfinclude template="../../plugins/#igPlugin.name#/settings.cfm">
				<cfcatch type="any">
					<cflog file="galaxiePlugins" type="error" text="#igPlugin.name# settings in Integrations: #cfcatch.message#">
					<cfoutput><tr data-ig="plugin-#igPlugin.name#"><td colspan="2" class="#igBlockClass#">
						<h4 class="adminBlockHeading">#encodeForHtml(igPlugin.title)#</h4>
						Its settings have a problem: #encodeForHtml(cfcatch.message)#
					</td></tr></cfoutput>
				</cfcatch>
			</cftry>
		<cfelse>
			<cfoutput><tr data-ig="plugin-#igPlugin.name#"><td colspan="2" class="#igBlockClass#">
				<h4 class="adminBlockHeading">#encodeForHtml(igPlugin.title)#</h4>
				<cfif igPlugin.state eq "off">
					#encodeForHtml(igPlugin.offText)#
					Turn on <strong>#encodeForHtml(igPluginTitle)#</strong> in Plugins, then open Integrations again: its settings show here.
					<div class="igSectionButtons igEndButtons"><button type="button" class="k-button normalFontWeight igOpenPlugins" title="Open the Plugins window"><i class="fontAwesomeIcon fas fa-puzzle-piece"></i>Open Plugins</button></div>
				<cfelse>
					#encodeForHtml(igPlugin.title)# is set up by the blog's owner, or by someone whose role may manage plugins.
				</cfif>
			</td></tr></cfoutput>
		</cfif>
		</table></div></div></li>
		<cfif igPlugin.name eq "autopost"><cfoutput>#igProfilesSection##igFeedsSection#</cfoutput></cfif>
	</cfloop>

<cfoutput>
	<li data-section="webhooks">Webhooks
	<div class="k-content"><div class="igPanel">#igTableStart#
	<!--- What this is --->
	<cfset igBlockClass = HtmlUtilsObj.getKendoClass('')>
	<tr data-ig="intro"><td colspan="2" class="#igBlockClass#">
		<h4 class="adminBlockHeading">Webhooks</h4>
		A webhook tells another service when something happens on your blog, for example when a post goes live or a comment is
		approved, so it can update a mailing list, tell a Slack channel or start an automation in a service like Zapier. To post to
		social media, use Post to social media at the top. Galaxie sends a short message
		to the address you give it, signed with a secret so the other side can check it really came from your blog. If the other
		service doesn't answer, Galaxie tries again after 1, 5, 30 and 120 minutes.
	</td></tr>
	<cfset igBlockClass = HtmlUtilsObj.getKendoClass(igBlockClass)>
	<tr data-ig="list" class="blockSpacer"><td colspan="2" class="#igBlockClass# border"></td></tr>

	<!--- The list --->
	<tr data-ig="list"><td colspan="2" class="#igBlockClass#">
		<h4 class="adminBlockHeading">Your webhooks</h4>
		<div id="igList"><div class="igEmpty">Loading...</div></div>
	</td></tr>
	<tr data-ig="list" class="blockSpacer"><td colspan="2" class="#igBlockClass# border"></td></tr>
	<tr data-ig="list" class="igButtonRow">
		<td class="#igBlockClass#"></td>
		<td class="#igBlockClass#"><button type="button" class="k-button k-primary normalFontWeight" id="igAdd" title="Add a webhook"><i class="fontAwesomeIcon fas fa-plus"></i>Add a webhook</button></td>
	</tr>
	<cfscript>
		igFormClass = HtmlUtilsObj.getKendoClass(igBlockClass);
		igLogClass = HtmlUtilsObj.getKendoClass(igFormClass);
	</cfscript>

	<!--- Add or change one --->
	<tr data-ig="form" class="igForm blockSpacer" style="display: none"><td colspan="2" class="#igFormClass# border"></td></tr>
	<tr data-ig="form" class="igForm" style="display: none"><td colspan="2" class="#igFormClass#"><h4 class="adminBlockHeading" id="igFormTitle">Add a webhook</h4></td></tr>
	<tr data-ig="form" class="igForm blockSpacer" style="display: none"><td colspan="2" class="#igFormClass# border"></td></tr>
	<tr data-ig="form" class="igForm" style="display: none">
		<td class="#igFormClass#" align="right"><label for="igName">Name:</label></td>
		<td class="#igFormClass#"><input type="text" id="igName" class="k-textbox" style="width: 95%" maxlength="100" placeholder="eg. Zapier, or Slack"></td>
	</tr>
	<tr data-ig="form" class="igForm blockSpacer" style="display: none"><td colspan="2" class="#igFormClass# border"></td></tr>
	<tr data-ig="form" class="igForm" style="display: none"><td colspan="2" class="#igFormClass#"><span class="k-form-hint">The address the other service gave you for webhooks. It has to start with https:// (or http://).</span></td></tr>
	<tr data-ig="form" class="igForm" style="display: none">
		<td class="#igFormClass#" align="right"><label for="igUrl">Address:</label></td>
		<td class="#igFormClass#"><input type="text" id="igUrl" class="k-textbox" style="width: 95%" maxlength="500" placeholder="https://"></td>
	</tr>
	<tr data-ig="form" class="igForm blockSpacer" style="display: none"><td colspan="2" class="#igFormClass# border"></td></tr>
	<tr data-ig="form" class="igForm" style="display: none">
		<td class="#igFormClass#" align="right" valign="top">Events:</td>
		<td class="#igFormClass# igEvents">
			<div class="igOption"><input type="checkbox" class="k-checkbox" id="igAll" checked><label for="igAll"><strong>All events</strong>, including ones added in later versions</label></div>
			<select id="igEventList" multiple style="width: 95%"></select>
			<span class="k-form-hint igEventHint">Untick All events to pick them. Type to find one.</span>
		</td>
	</tr>
	<tr data-ig="form" class="igForm blockSpacer" style="display: none"><td colspan="2" class="#igFormClass# border"></td></tr>
	<tr data-ig="form" class="igForm" style="display: none">
		<td class="#igFormClass#" align="right"><label for="igActive">On:</label></td>
		<td class="#igFormClass#"><div class="igOption"><input type="checkbox" class="k-checkbox" id="igActive" checked><span class="k-form-hint">Turn it off to stop sending without losing it.</span></div></td>
	</tr>
	<tr data-ig="form" class="igForm blockSpacer" style="display: none"><td colspan="2" class="#igFormClass# border"></td></tr>
	<tr data-ig="form" class="igForm igButtonRow" style="display: none">
		<td class="#igFormClass#"></td>
		<td class="#igFormClass#">
			<button type="button" class="k-button k-primary normalFontWeight" id="igSave" title="Save this webhook"><i class="fontAwesomeIcon fas fa-check"></i>Save</button>
			<button type="button" class="k-button normalFontWeight" id="igCancel" title="Close the form without saving">Cancel</button>
		</td>
	</tr>
	<tr data-ig="form" class="igSecretRow igSecretSpacer blockSpacer" style="display: none"><td colspan="2" class="#igFormClass# border"></td></tr>
	<tr data-ig="form" class="igSecretRow" style="display: none"><td colspan="2" class="#igFormClass#">
		<blockquote class="k-notification-warning">
			<p><strong>The webhook's secret</strong>. Copy it into the other service now: it's shown only this once. Galaxie signs every message
			with it, and the other service uses it to check the message is real. If you lose it, make a new one.</p>
			<div class="igSecret" id="igSecretText"></div>
			<button type="button" class="k-button normalFontWeight" id="igCopy" title="Copy the secret"><i class="fontAwesomeIcon fas fa-copy"></i>Copy</button>
		</blockquote>
	</td></tr>

	<!--- The delivery log --->
	<tr data-ig="log" class="igLogRow blockSpacer" style="display: none"><td colspan="2" class="#igLogClass# border"></td></tr>
	<tr data-ig="log" class="igLogRow" style="display: none"><td colspan="2" class="#igLogClass#">
		<h4 class="adminBlockHeading" id="igLogTitle">Deliveries</h4>
		<span class="k-form-hint">The last 50 messages to this webhook, newest first. Send again sends the same message once more.</span>
		<div id="igLog"></div>
	</td></tr>

	<!--- For whoever builds the receiver --->
	<cfset igHelpClass = HtmlUtilsObj.getKendoClass(igLogClass)>
	<tr data-ig="help" class="blockSpacer"><td colspan="2" class="#igHelpClass# border"></td></tr>
	<tr data-ig="help"><td colspan="2" class="#igHelpClass#">
		<h4 class="adminBlockHeading">For whoever receives them</h4>
		<a href="https://galaxieblog.org/receiving-galaxie-webhooks" target="_blank" rel="noopener">Receiving Galaxie Webhooks</a> on galaxieblog.org
		shows what the other service gets, how it can check that a message came from your blog, and every event.
	</td></tr>

	</table></div></div></li>

	<li data-section="api">API and tokens
	<div class="k-content"><div class="igPanel">#igTableStart#
	<!--- The public API (2026-11-23): its address, docs and tokens. --->
	<cfset igApiClass = HtmlUtilsObj.getKendoClass('')>
	<tr data-ig="api"><td colspan="2" class="#igApiClass#">
		<h4 class="adminBlockHeading">API</h4>
		Other sites and apps can read your released posts and pages, categories and tags as JSON, the same things your RSS feed
		shows. Members-only posts give their teaser only. Comments and the list of changes need a token, which you make below.
		The <a href="#encodeForHtmlAttribute(application.blogHostUrl & '/api/v1/docs.cfm')#" target="_blank" rel="noopener">API docs</a>
		explain how to use it, for whoever builds the other side. Its address:
		<div><code class="igApiUrl">#encodeForHtml(application.blog.publicApi.getBaseUrl())#</code></div>
	</td></tr>
	<!--- API, Changes made with tokens and Your tokens each have their own color (2026-12-10, owner); recolor() keeps them alternating. --->
	<cfset igApiChangesClass = HtmlUtilsObj.getKendoClass(igApiClass)>
	<tr data-ig="apichanges" class="blockSpacer"><td colspan="2" class="#igApiChangesClass# border"></td></tr>
	<tr data-ig="apichanges"><td colspan="2" class="#igApiChangesClass#">
		<h4 class="adminBlockHeading">Changes made with tokens</h4>
		<div class="igApiSwitches">
		<div class="igOption"><input type="checkbox" class="k-checkbox" id="igWritesOn"><label for="igWritesOn">Tokens may change things</label>
			<span class="k-form-hint">Turn this off to stop every token from adding or changing drafts and pictures at once, for example if a token or an AI tool does something you didn't expect. Reading goes on. Every change, and every refused one, is kept in the log for a year.</span></div>
		<div class="igOption"><input type="checkbox" class="k-checkbox" id="igTrustedOn"><label for="igTrustedOn">Trusted tokens may publish</label>
			<span class="k-form-hint">A token you mark "Trusted to publish" publishes or schedules your own posts at once, without waiting for your yes. Untick this to make every publish wait for approval again. Deletes always wait.</span></div>
		</div>
		<div class="igSectionButtons igEndButtons"><button type="button" class="k-button normalFontWeight" id="igActionsShow" title="The last 100 changes made with tokens"><i class="fontAwesomeIcon fas fa-list"></i>Show the log</button></div>
		<div id="igActions" style="display: none; margin-top: 6px"></div>
	</td></tr>
	<cfset igApiTokensClass = HtmlUtilsObj.getKendoClass(igApiChangesClass)>
	<tr data-ig="apitokens" class="blockSpacer"><td colspan="2" class="#igApiTokensClass# border"></td></tr>
	<tr data-ig="apitokens"><td colspan="2" class="#igApiTokensClass#">
		<h4 class="adminBlockHeading">Your tokens</h4>
		<div id="igTokenList"><div class="igEmpty">Loading...</div></div>
	</td></tr>
	<tr data-ig="apitokens" class="blockSpacer"><td colspan="2" class="#igApiTokensClass# border"></td></tr>
	<tr data-ig="apitokens" class="igButtonRow">
		<td class="#igApiTokensClass#"></td>
		<td class="#igApiTokensClass#"><button type="button" class="k-button k-primary normalFontWeight" id="igTokenAdd" title="Make a token for another site or app"><i class="fontAwesomeIcon fas fa-plus"></i>Make a token</button></td>
	</tr>
	<cfset igTokenFormClass = HtmlUtilsObj.getKendoClass(igApiTokensClass)>
	<tr data-ig="apiform" class="igTokenForm blockSpacer" style="display: none"><td colspan="2" class="#igTokenFormClass# border"></td></tr>
	<tr data-ig="apiform" class="igTokenForm" style="display: none"><td colspan="2" class="#igTokenFormClass#"><h4 class="adminBlockHeading" id="igTokenFormTitle">Make a token</h4></td></tr>
	<tr data-ig="apiform" class="igTokenForm blockSpacer" style="display: none"><td colspan="2" class="#igTokenFormClass# border"></td></tr>
	<tr data-ig="apiform" class="igTokenForm" style="display: none">
		<td class="#igTokenFormClass#" align="right"><label for="igTokenName">Name:</label></td>
		<td class="#igTokenFormClass#"><input type="text" id="igTokenName" class="k-textbox" style="width: 95%" maxlength="100" placeholder="eg. My phone app"></td>
	</tr>
	<tr data-ig="apiform" class="igTokenForm blockSpacer" style="display: none"><td colspan="2" class="#igTokenFormClass# border"></td></tr>
	<tr data-ig="apiform" class="igTokenForm" style="display: none">
		<td class="#igTokenFormClass#" align="right" valign="top">May also:</td>
		<td class="#igTokenFormClass# igScopes"><div id="igScopeList"></div><span class="k-form-hint">Released posts, pages, categories, tags and search need no token.</span></td>
	</tr>
	<tr data-ig="apiform" class="igTokenForm igTokenUserRow blockSpacer" style="display: none"><td colspan="2" class="#igTokenFormClass# border"></td></tr>
	<tr data-ig="apiform" class="igTokenForm igTokenUserRow" style="display: none">
		<td class="#igTokenFormClass#" align="right" valign="top"><label for="igTokenUser">Works as:</label></td>
		<td class="#igTokenFormClass#"><select id="igTokenUser" style="width: 95%"></select><span class="k-form-hint">A token that may change things works as this user, and can do only what the user may do. A user of its own with a narrow role is safest.</span></td>
	</tr>
	<tr data-ig="apiform" class="igTokenForm igTokenAuthorRow blockSpacer" style="display: none"><td colspan="2" class="#igTokenFormClass# border"></td></tr>
	<tr data-ig="apiform" class="igTokenForm igTokenAuthorRow" style="display: none">
		<td class="#igTokenFormClass#" align="right" valign="top">Writes for:</td>
		<td class="#igTokenFormClass# igScopes"><div id="igAuthorList"></div><span class="k-form-hint">The authors whose byline its drafts may carry, and whose posts it may ask to publish. None ticked: only the user it works as. A draft always has a real author's byline.</span></td>
	</tr>
	<tr data-ig="apiform" class="igTokenForm igTokenTrustedRow blockSpacer" style="display: none"><td colspan="2" class="#igTokenFormClass# border"></td></tr>
	<tr data-ig="apiform" class="igTokenForm igTokenTrustedRow" style="display: none">
		<td class="#igTokenFormClass#" align="right" valign="top">Trusted:</td>
		<td class="#igTokenFormClass#"><div class="igOption"><input type="checkbox" class="k-checkbox" id="igTokenTrusted"><label for="igTokenTrusted">Trusted to publish</label><span class="k-form-hint">Its requests to publish or schedule your own posts are done at once, as you, instead of waiting on the admin home page. Posts under another author's name still wait for that author. Every publish is in the log and can be taken down. Leave it off unless you're sure.</span></div></td>
	</tr>
	<tr data-ig="apiform" class="igTokenForm blockSpacer" style="display: none"><td colspan="2" class="#igTokenFormClass# border"></td></tr>
	<tr data-ig="apiform" class="igTokenForm" style="display: none">
		<td class="#igTokenFormClass#" align="right" valign="top"><label for="igTokenEnds">Stops working:</label></td>
		<td class="#igTokenFormClass#"><select id="igTokenEnds" style="width: 95%"></select><span class="k-form-hint">After that it's refused, and you can give it a new date here. A token that changes things, like one for an AI assistant, is safest with an end date.</span></td>
	</tr>
	<tr data-ig="apiform" class="igTokenForm blockSpacer" style="display: none"><td colspan="2" class="#igTokenFormClass# border"></td></tr>
	<tr data-ig="apiform" class="igTokenForm" style="display: none">
		<td class="#igTokenFormClass#" align="right" valign="top"><label for="igTokenOrigins">Web sites:</label></td>
		<td class="#igTokenFormClass#"><textarea id="igTokenOrigins" class="k-textbox" style="width: 95%; height: 4.5em" maxlength="1000" placeholder="https://"></textarea><span class="k-form-hint">Only if pages on another web site call the API from the visitor's browser: that site's address, like https://example.com, one per line. Leave it empty for apps and servers.</span></td>
	</tr>
	<tr data-ig="apiform" class="igTokenForm blockSpacer" style="display: none"><td colspan="2" class="#igTokenFormClass# border"></td></tr>
	<tr data-ig="apiform" class="igTokenForm igButtonRow" style="display: none">
		<td class="#igTokenFormClass#"></td>
		<td class="#igTokenFormClass#">
			<button type="button" class="k-button k-primary normalFontWeight" id="igTokenSave" title="Save this token"><i class="fontAwesomeIcon fas fa-check"></i>Save</button>
			<button type="button" class="k-button normalFontWeight" id="igTokenCancel" title="Close the form without saving">Cancel</button>
		</td>
	</tr>
	<tr data-ig="apiform" class="igTokenShown igTokenShownSpacer blockSpacer" style="display: none"><td colspan="2" class="#igTokenFormClass# border"></td></tr>
	<tr data-ig="apiform" class="igTokenShown" style="display: none"><td colspan="2" class="#igTokenFormClass#">
		<blockquote class="k-notification-warning">
			<p><strong>The token</strong>. Copy it into the other site or app now: it's shown only this once. If you lose it, revoke it and make a new one.</p>
			<div class="igSecret" id="igTokenText"></div>
			<button type="button" class="k-button normalFontWeight" id="igTokenCopy" title="Copy the token"><i class="fontAwesomeIcon fas fa-copy"></i>Copy</button>
		</blockquote>
	</td></tr>
	</table></div></div></li>
</ul>
</cfoutput>
<cfinclude template="pluginOffLock.cfm">
<script>
(function () {
	var BASE = "<cfoutput>#application.baseUrl#</cfoutput>";
	var CSRF = "<cfoutput>#csrfToken#</cfoutput>";
	var events = [];
	var editingId = 0;
	var logFor = 0;

	// One color per section, alternating, counting only the sections that are showing (owner's rule): the form, the secret and
	// the delivery log come and go, so the colors are set again each time.
	function recolor() {
		// Each accordion section starts again (2026-12-13); inside it, each part in its order (the plugins' cards add their own,
		// eg. social, fedi). Hidden rows of a closed section still count, so the colors are right when it opens.
		$("#integrationsPanelBar table.igTable").each(function () {
			var table = $(this);
			var order = [];
			table.find("tr[data-ig]").each(function () { var name = $(this).attr("data-ig"); if (order.indexOf(name) < 0) { order.push(name); } });
			var color = "k-content";
			$.each(order, function (i, name) {
				var rows = table.find('tr[data-ig="' + name + '"]').filter(function () { return this.style.display !== "none"; });
				if (!rows.length) { return; }
				rows.children("td").removeClass("k-content k-alt").addClass(color);
				color = color === "k-content" ? "k-alt" : "k-content";
			});
		});
	}

	function call(method, data, done) {
		jQuery.ajax({
			type: "post", url: BASE + "/api/Integrations.cfc?method=" + method, dataType: "json",
			data: $.extend({ csrfToken: CSRF }, data || {}),
			success: function (r) {
				if (typeof r === "string") { try { r = JSON.parse(r); } catch (e) {} }
				done(r && typeof r === "object" ? r : { success: false, message: "Unexpected answer from the server." });
			},
			error: function (jqXHR) { if (jqXHR.status === 403) { createLoginWindow(); } else { done({ success: false, message: "The server could not be reached." }); } }
		});
	}

	function eventLabel(name) {
		for (var i = 0; i < events.length; i++) { if (events[i].name === name) { return events[i].label; } }
		return name;
	}

	function describeEvents(list) {
		if (list === "*") { return "All events"; }
		return $.map(list.split(","), eventLabel).join(", ");
	}

	function drawList() {
		call("getWebhooks", {}, function (r) {
			var box = $("#igList").empty();
			if (!r.success) { box.append($('<div class="igEmpty"></div>').text(r.message || "Couldn't be loaded.")); return; }
			events = r.events || [];
			drawEventChoices();
			var rows = r.webhooks || [];
			if (!rows.length) { box.append('<div class="igEmpty">None yet. Add one below.</div>'); return; }
			$.each(rows, function (i, w) {
				var row = $('<div class="igRow"></div>');
				var who = $('<div class="igWho"></div>')
					.append($("<strong></strong>").text(w.name), w.active ? "" : ' <span class="k-form-hint">(off)</span>', "<br>")
					.append($('<span class="igUrl k-form-hint"></span>').text(w.url), "<br>")
					.append($('<span class="k-form-hint"></span>').text(describeEvents(w.events)));
				var state = w.lastDeliveryAt ? "Last message " + w.lastDeliveryAt + ": " + ({ sent: "delivered", failed: "not delivered yet, trying again", gaveUp: "not delivered, gave up", pending: "waiting" }[w.lastStatus] || w.lastStatus) : "Nothing sent yet";
				if (w.failingSince) { state += ". Not getting through since " + w.failingSince + "."; }
				who.append("<br>", $('<span class="k-form-hint"></span>').text(state));
				var buttons = $('<div class="igButtons"></div>');
				$('<button type="button" class="k-button normalFontWeight" title="Change the name, address or events"><i class="fontAwesomeIcon fas fa-pen"></i>Edit</button>').on("click", function () { openForm(w); }).appendTo(buttons);
				$('<button type="button" class="k-button normalFontWeight" title="Send a webhook.test message now and show what the other side answered"><i class="fontAwesomeIcon fas fa-paper-plane"></i>Send a test</button>').on("click", function () { sendTest(w, $(this)); }).appendTo(buttons);
				$('<button type="button" class="k-button normalFontWeight" title="The last 50 messages to this webhook"><i class="fontAwesomeIcon fas fa-list"></i>Deliveries</button>').on("click", function () { showLog(w); }).appendTo(buttons);
				$('<button type="button" class="k-button normalFontWeight" title="Make a new secret; the old one stops working at once"><i class="fontAwesomeIcon fas fa-key"></i>New secret</button>').on("click", function () { newSecret(w); }).appendTo(buttons);
				$('<button type="button" class="k-button normalFontWeight" title="Remove this webhook and its delivery log"><i class="fontAwesomeIcon fas fa-trash"></i>Delete</button>').on("click", function () { remove(w); }).appendTo(buttons);
				row.append(who, buttons);
				box.append(row);
			});
			if (logFor) { var still = $.grep(rows, function (w) { return w.webhookId === logFor; }); if (still.length) { showLog(still[0]); } else { hideLog(); } }
		});
	}

	// The events are a Kendo MultiSelect (2026-12-10, owner): the chips show what's picked, and each choice in the list says what
	// happens, with the event's name under it. All events (the box above it) stands for every event, also ones added later.
	var eventPicker = null;
	function drawEventChoices() {
		if (eventPicker) { eventPicker.setDataSource(events); return; }
		eventPicker = $("#igEventList").kendoMultiSelect({
			dataSource: events, dataTextField: "label", dataValueField: "name",
			itemTemplate: '<div class="igEventItem">#: label #<span class="k-form-hint">#: name #</span></div>',
			placeholder: "Pick the events", autoClose: false, filter: "contains", clearButton: true
		}).data("kendoMultiSelect");
		syncAll();
	}

	function syncAll() {
		var all = $("#igAll").prop("checked");
		if (eventPicker) { eventPicker.enable(!all); }
		$(".igEventHint").toggle(all);
	}
	$("#igAll").on("change", syncAll);

	function openForm(w) {
		editingId = w ? w.webhookId : 0;
		$("#igFormTitle").text(w ? "Change " + w.name : "Add a webhook");
		$("#igName").val(w ? w.name : "");
		$("#igUrl").val(w ? w.url : "");
		$("#igActive").prop("checked", w ? w.active : true);
		var list = w ? w.events : "*";
		$("#igAll").prop("checked", list === "*");
		if (eventPicker) { eventPicker.value(list === "*" ? [] : list.split(",")); }
		syncAll();
		$(".igSecretRow").hide();
		$(".igForm").show();
		recolor();
		$("#igName").focus();
	}

	function closeForm() { $(".igForm").hide(); editingId = 0; recolor(); }
	$("#igAdd").on("click", function () { openForm(null); });
	$("#igCancel").on("click", closeForm);

	function showSecret(secret) {
		$("#igSecretText").text(secret);
		$(".igSecretRow").show();
		$(".igSecretSpacer").toggle(!$(".igForm").is(":visible"));
		recolor();
	}
	$("#igCopy").on("click", function () {
		var text = $("#igSecretText").text();
		if (navigator.clipboard) { navigator.clipboard.writeText(text).then(function () { galaxieNotify("Copied", "The secret is on your clipboard.", "info"); }); }
	});

	$("#igSave").on("click", function () {
		var btn = $(this).prop("disabled", true);
		var list = $("#igAll").prop("checked") ? "*" : (eventPicker ? eventPicker.value().join(",") : "");
		call("saveWebhook", { webhookId: editingId, name: $.trim($("#igName").val()), url: $.trim($("#igUrl").val()), events: list, active: $("#igActive").prop("checked") }, function (r) {
			btn.prop("disabled", false);
			if (!r.success) { alert2("Not saved", r.message || "Please try again."); return; }
			closeForm();
			drawList();
			if (r.secret) { showSecret(r.secret); }
			galaxieNotify("Saved", r.secret ? "Copy the secret below into the other service." : "The webhook was saved.", "info");
		});
	});

	function sendTest(w, btn) {
		btn.prop("disabled", true);
		call("sendWebhookTest", { webhookId: w.webhookId }, function (r) {
			btn.prop("disabled", false);
			if (r.success) { galaxieNotify("Delivered", w.name + " answered " + r.responseCode + ".", "info"); }
			else { alert2("Not delivered", (r.message || "No answer.") + (r.status === "failed" ? " Galaxie will try again." : "")); }
			drawList();
		});
	}

	function newSecret(w) {
		galaxieConfirm("Make a new secret for " + w.name + "?", "The old secret stops working at once, so the other service has to get the new one before it can check the next message.", function () {
			call("newWebhookSecret", { webhookId: w.webhookId }, function (r) {
				if (!r.success) { alert2("No new secret", r.message || "Please try again."); return; }
				closeForm();
				showSecret(r.secret);
				$(".igForm").hide();
				$("#igFormTitle").text(w.name);
				galaxieNotify("New secret", "Copy it below into the other service.", "info");
			});
		});
	}

	function remove(w) {
		galaxieConfirm("Delete " + w.name + "?", "Nothing more is sent to it, and its delivery log is removed.", function () {
			call("deleteWebhook", { webhookId: w.webhookId }, function (r) {
				if (!r.success) { alert2("Not deleted", r.message || "Please try again."); return; }
				if (logFor === w.webhookId) { hideLog(); }
				if (editingId === w.webhookId) { closeForm(); }
				drawList();
			});
		});
	}

	function hideLog() { $(".igLogRow").hide(); logFor = 0; recolor(); }

	function showLog(w) {
		logFor = w.webhookId;
		$("#igLogTitle").text("Deliveries to " + w.name);
		$(".igLogRow").show();
		recolor();
		call("getWebhookDeliveries", { webhookId: w.webhookId }, function (r) {
			var box = $("#igLog").empty();
			var rows = (r && r.deliveries) || [];
			if (!rows.length) { box.append('<div class="igEmpty">Nothing sent yet.</div>'); return; }
			var table = $('<table class="igLog"><thead><tr><th>When</th><th>Event</th><th>Result</th><th>Answer</th><th></th></tr></thead><tbody></tbody></table>');
			$.each(rows, function (i, d) {
				var result = { sent: "Delivered", failed: "Trying again" + (d.nextAttemptAt ? " at " + d.nextAttemptAt.substr(11, 5) : ""), gaveUp: "Gave up", pending: "Waiting" }[d.status] || d.status;
				var again = $('<button type="button" class="k-button normalFontWeight" title="Send this message once more now">Send again</button>').on("click", function () {
					var btn = $(this).prop("disabled", true);
					call("sendWebhookAgain", { deliveryId: d.deliveryId }, function (res) {
						if (res.success) { galaxieNotify("Delivered", "It was answered " + res.responseCode + ".", "info"); } else { alert2("Not delivered", res.message || "No answer."); }
						showLog(w); drawList();
					});
				});
				$("<tr></tr>")
					.append($("<td></td>").text(d.sentAt || d.created))
					.append($("<td></td>").text(d.event))
					.append($("<td></td>").text(result + (d.attempts > 1 ? " (" + d.attempts + " tries)" : "")))
					.append($('<td class="igText"></td>').text((d.responseCode ? d.responseCode + " " : "") + (d.responseText || "")))
					.append($("<td></td>").append(again))
					.appendTo(table.find("tbody"));
			});
			box.append(table);
		});
	}

	// ********************************************************************************************
	//	API tokens (2026-11-23)
	// ********************************************************************************************
	var scopes = [];
	var editingTokenId = 0;
	// "Works as" and "Stops working" are Kendo DropDownLists, like the other admin windows (2026-12-10). usersById gives a
	// user's name for the token list; endsTouched is set once the owner picks an end date, so ticking parts no longer changes it.
	var usersById = {};
	var endsTouched = false;
	var endChoices = [{ text: "In 30 days", value: "30" }, { text: "In 90 days", value: "90" }, { text: "In a year", value: "365" }, { text: "Never", value: "never" }];
	var userDrop = $("#igTokenUser").kendoDropDownList({
		dataTextField: "text", dataValueField: "value",
		dataSource: [{ text: "Nobody (it only reads)", value: "0" }],
		change: function () { showTokenUser(); }
	}).data("kendoDropDownList");
	var endsDrop = $("#igTokenEnds").kendoDropDownList({
		dataTextField: "text", dataValueField: "value",
		dataSource: endChoices, value: "never",
		change: function () { endsTouched = true; }
	}).data("kendoDropDownList");

	function scopeLabel(name) {
		for (var i = 0; i < scopes.length; i++) { if (scopes[i].name === name) { return scopes[i].label; } }
		return name;
	}

	function drawTokens() {
		call("getApiTokens", {}, function (r) {
			var box = $("#igTokenList").empty();
			if (!r.success) { box.append($('<div class="igEmpty"></div>').text(r.message || "Couldn't be loaded.")); return; }
			scopes = r.scopes || [];
			drawScopeChoices();
			var userChoices = [{ text: "Nobody (it only reads)", value: "0" }];
			usersById = {};
			$.each(r.users || [], function (i, u) { usersById[String(u.userId)] = u.name; userChoices.push({ text: u.name, value: String(u.userId) }); });
			userDrop.setDataSource(userChoices);
			var authorBox = $("#igAuthorList").empty();
			$.each(r.users || [], function (i, u) { authorBox.append($("<label></label>").append($('<input type="checkbox" class="k-checkbox igAuthor">').val(u.userId), " ", document.createTextNode(u.name))); });
			$("#igWritesOn").prop("checked", r.writesOn !== false);
			$("#igTrustedOn").prop("checked", r.trustedOn !== false);
			var rows = r.tokens || [];
			if (!rows.length) { box.append('<div class="igEmpty">None yet. The public parts work without one.</div>'); return; }
			$.each(rows, function (i, t) {
				var row = $('<div class="igRow"></div>');
				var parts = t.scopes ? $.map(t.scopes.split(","), scopeLabel).join(", ") : "only the public parts";
				var asUser = t.userId ? (usersById[String(t.userId)] || "") : "";
				if (asUser && t.authorIds) { asUser += ", writing for " + $.map(t.authorIds.split(","), function (id) { return usersById[$.trim(id)] || ("user " + id); }).join(", "); }
				var who = $('<div class="igWho"></div>')
					.append($("<strong></strong>").text(t.name), t.revoked ? ' <span class="k-form-hint">(revoked)</span>' : (t.expired ? ' <span class="k-form-hint">(ended)</span>' : ""), "<br>")
					.append($('<span class="k-form-hint"></span>').text(t.tokenStart + "... May use " + parts.toLowerCase() + "." + (asUser ? " Works as " + asUser + "." : "") + (t.trusted ? " Trusted to publish." : "")), "<br>");
				if (t.allowedOrigins) { who.append($('<span class="igUrl k-form-hint"></span>').text("Web sites: " + t.allowedOrigins.split(",").join(", ")), "<br>"); }
				who.append($('<span class="k-form-hint"></span>').text("Made " + t.created + ". " + (t.revoked ? "Revoked " + t.revoked + "." : (t.lastUsed ? "Last used " + t.lastUsed + "." : "Not used yet.")) + (t.revoked ? "" : (t.expires ? (t.expired ? " Ended " : " Stops working ") + t.expires + "." : " No end date."))));
				var buttons = $('<div class="igButtons"></div>');
				if (!t.revoked) {
					$('<button type="button" class="k-button normalFontWeight" title="Change the name, what it may read, or the web sites"><i class="fontAwesomeIcon fas fa-pen"></i>Edit</button>').on("click", function () { openTokenForm(t); }).appendTo(buttons);
					$('<button type="button" class="k-button normalFontWeight" title="Stop this token working at once"><i class="fontAwesomeIcon fas fa-ban"></i>Revoke</button>').on("click", function () { revokeToken(t); }).appendTo(buttons);
				}
				$('<button type="button" class="k-button normalFontWeight" title="Remove this token from the list"><i class="fontAwesomeIcon fas fa-trash"></i>Delete</button>').on("click", function () { deleteToken(t); }).appendTo(buttons);
				row.append(who, buttons);
				box.append(row);
			});
		});
	}

	function drawScopeChoices() {
		var box = $("#igScopeList");
		if (box.children().length) { return; }
		// Three groups (2026-12-10): what it may read, what it may change itself, and what it may only ask for.
		var groups = [
			{ key: "read", title: "Read", about: "" },
			{ key: "change", title: "Change", about: "done at once, as the user it works as" },
			{ key: "ask", title: "Needs your yes", about: "each waits on the admin home page" }
		];
		$.each(groups, function (g, group) {
			var parts = $.grep(scopes, function (s) { return (s.group || "read") === group.key; });
			if (!parts.length) { return; }
			var block = $('<div class="igScopeGroup"></div>').appendTo(box);
			var title = $('<div class="igScopeGroupTitle"></div>').text(group.title).appendTo(block);
			if (group.about) { title.append($('<span class="k-form-hint"></span>').text(group.about)); }
			$.each(parts, function (i, s) {
				var id = "igScope_" + s.name.replace(/[^a-z]/gi, "_");
				var option = $('<div class="igOption"></div>').appendTo(block);
				option.append($('<input type="checkbox" class="k-checkbox igScope">').attr("id", id).val(s.name), $("<label></label>").attr("for", id).text(s.label));
				if (s.about) { option.append($('<span class="k-form-hint"></span>').text(s.about)); }
			});
		});
		box.on("change", "input", showTokenUser);
	}

	// The user row only matters for a token that may change things (2026-12-09).
	function showTokenUser() {
		var writes = $("#igScopeList input:checked").filter(function () { return /:write$/.test(this.value); }).length > 0;
		$(".igTokenUserRow").toggle(writes || String(userDrop.value() || "0") !== "0");
		$(".igTokenAuthorRow").toggle($("#igScopeList input[value='drafts:write']").prop("checked") === true || $("#igScopeList input[value='publish:request']").prop("checked") === true);
		$(".igTokenTrustedRow").toggle($("#igScopeList input[value='publish:request']").prop("checked") === true);
		if (!editingTokenId && !endsTouched) {
			var changes = $("#igScopeList input:checked").filter(function () { return /:(write|request)$/.test(this.value); }).length > 0;
			endsDrop.value(changes ? "90" : "never");
		}
		recolor();
	}

	function openTokenForm(t) {
		editingTokenId = t ? t.tokenId : 0;
		$("#igTokenFormTitle").text(t ? "Change " + t.name : "Make a token");
		$("#igTokenName").val(t ? t.name : "");
		var list = t ? t.scopes : "comments,changes";
		$("#igScopeList input").each(function () { this.checked = $.inArray(this.value, list.split(",")) > -1; });
		$("#igTokenOrigins").val(t && t.allowedOrigins ? t.allowedOrigins.split(",").join("\n") : "");
		userDrop.value(t && t.userId ? String(t.userId) : "0");
		var authors = t && t.authorIds ? t.authorIds.split(",") : [];
		$("#igAuthorList input").each(function () { this.checked = $.inArray(this.value, authors) > -1; });
		$("#igTokenTrusted").prop("checked", !!(t && t.trusted));
		// A new token: 90 days when it may change things, set as the parts are ticked; an old one keeps its date.
		endsDrop.setDataSource(t ? [{ text: "On the date it has (" + (t.expires || "never") + ")", value: "keep" }].concat(endChoices) : endChoices);
		endsDrop.value(t ? "keep" : "never");
		endsTouched = false;
		$(".igTokenShown").hide();
		$(".igTokenForm").show();
		showTokenUser();
		recolor();
		$("#igTokenName").focus();
	}

	function closeTokenForm() { $(".igTokenForm").hide(); editingTokenId = 0; recolor(); }
	$("#igTokenAdd").on("click", function () { openTokenForm(null); });
	$("#igTokenCancel").on("click", closeTokenForm);


	$("#igTokenSave").on("click", function () {
		var btn = $(this).prop("disabled", true);
		var list = $("#igScopeList input:checked").map(function () { return this.value; }).get().join(",");
		call("saveApiToken", { tokenId: editingTokenId, name: $.trim($("#igTokenName").val()), scopes: list, allowedOrigins: $("#igTokenOrigins").val(), userId: userDrop.value() || 0, authorIds: $("#igAuthorList input:checked").map(function () { return this.value; }).get().join(","), trusted: $("#igTokenTrusted").prop("checked") && $("#igScopeList input[value='publish:request']").prop("checked") ? true : false, ends: endsDrop.value() || "keep" }, function (r) {
			btn.prop("disabled", false);
			if (!r.success) { alert2("Not saved", r.message || "Please try again."); return; }
			closeTokenForm();
			drawTokens();
			if (r.token) {
				$("#igTokenText").text(r.token);
				$(".igTokenShown").show();
				recolor();
			}
			galaxieNotify("Saved", r.token ? "Copy the token below into the other site or app." : "The token was saved.", "info");
		});
	});

	$("#igTokenCopy").on("click", function () {
		var text = $("#igTokenText").text();
		if (navigator.clipboard) { navigator.clipboard.writeText(text).then(function () { galaxieNotify("Copied", "The token is on your clipboard.", "info"); }); }
	});

	function revokeToken(t) {
		galaxieConfirm("Revoke " + t.name + "?", "It stops working at once. It stays in the list, marked revoked, until you delete it.", function () {
			call("revokeApiToken", { tokenId: t.tokenId }, function (r) {
				if (!r.success) { alert2("Not revoked", r.message || "Please try again."); return; }
				if (editingTokenId === t.tokenId) { closeTokenForm(); }
				drawTokens();
			});
		});
	}

	function deleteToken(t) {
		galaxieConfirm("Delete " + t.name + "?", t.revoked ? "It's removed from the list." : "It stops working at once and is removed from the list.", function () {
			call("deleteApiToken", { tokenId: t.tokenId }, function (r) {
				if (!r.success) { alert2("Not deleted", r.message || "Please try again."); return; }
				if (editingTokenId === t.tokenId) { closeTokenForm(); }
				drawTokens();
			});
		});
	}

	// Changes made with tokens on or off, and their log (2026-12-09).
	$("#igWritesOn").on("change", function () {
		var box = $(this);
		var on = box.prop("checked");
		call("setApiWrites", { writesOn: on }, function (r) {
			if (!r.success) { box.prop("checked", !on); alert2("Not saved", r.message || "Please try again."); return; }
			box.prop("checked", r.writesOn);
			galaxieNotify("Saved", r.writesOn ? "Tokens may change things again." : "Tokens can't change anything now. Reading goes on.", "info");
		});
	});

	$("#igTrustedOn").on("change", function () {
		var box = $(this);
		var on = box.prop("checked");
		call("setTrustedPublishing", { trustedOn: on }, function (r) {
			if (!r.success) { box.prop("checked", !on); alert2("Not saved", r.message || "Please try again."); return; }
			box.prop("checked", r.trustedOn);
			galaxieNotify("Saved", r.trustedOn ? "Trusted tokens may publish again." : "Every publish waits for your approval now.", "info");
		});
	});

	$("#igActionsShow").on("click", function () {
		var box = $("#igActions");
		if (box.is(":visible")) { box.hide(); recolor(); return; }
		box.html('<div class="igEmpty">Loading...</div>').show();
		call("getApiActions", {}, function (r) {
			box.empty();
			if (!r.success) { box.append($('<div class="igEmpty"></div>').text(r.message || "Couldn't be loaded.")); return; }
			if (!(r.actions || []).length) { box.append('<div class="igEmpty">No changes made with tokens yet.</div>'); recolor(); return; }
			var table = $('<table class="igLog"><thead><tr><th>When</th><th>Token</th><th>Change</th><th>Result</th><th></th></tr></thead><tbody></tbody></table>');
			$.each(r.actions, function (i, a) {
				var who = a.token + (a.user ? " as " + a.user : "") + (a.author && a.author !== a.user ? " for " + a.author : "");
				var what = $('<td class="igText"></td>').append($("<div></div>").text(a.summary || (a.method + " " + a.route)), $('<span class="k-form-hint"></span>').text(a.method + " " + a.route + (a.address ? " from " + a.address : "")));
				// Undo (2026-12-10): an organizing change puts back what it replaced.
				var undoCell = $("<td></td>");
				if (a.canUndo) {
					$('<button type="button" class="k-button igUndo" title="Put back what this change replaced"><i class="fontAwesomeIcon fas fa-undo"></i>Undo</button>').data("id", a.id).appendTo(undoCell);
				} else if (a.undone) {
					undoCell.append($('<span class="k-form-hint"></span>').text("Undone " + a.undone));
				}
				$("<tr></tr>").append($("<td></td>").text(a.when), $('<td class="igText"></td>').text(who), what, $("<td></td>").text(a.status + (a.result && a.result !== "ok" ? " " + a.result : "")), undoCell).appendTo(table.find("tbody"));
			});
			box.append(table);
			recolor();
		});
	});

	$("#igActions").on("click", ".igUndo", function () {
		var button = $(this).prop("disabled", true);
		call("undoApiAction", { actionId: button.data("id") }, function (r) {
			if (!r.success) { button.prop("disabled", false); alert2("Not undone", r.message || "Please try again."); return; }
			button.replaceWith($('<span class="k-form-hint"></span>').text("Undone"));
			galaxieNotify("Undone", r.message || "It's back as it was.", "info");
		});
	});

	// A plugin with a card here is off: open Plugins to turn it on (2026-12-12; any plugin's card, 2026-12-13).
	// A plugin that is off (2026-12-13, owner): its settings are locked; its notice turns it on, then opens Integrations again there.
	$("#integrationsPanelBar > li.igPluginOff").each(function () {
		galaxiePluginOffLock($(this).find(".igPanel > table.igTable"), $(this).data("title"));
	});
	$("#integrationsWindow").on("click", ".igTurnOn", function () {
		var btn = $(this), li = btn.closest("li.igPluginOff"), name = li.data("plugin"), title = li.data("title");
		btn.prop("disabled", true);
		jQuery.ajax({
			type: "post", url: BASE + "/api/Plugins.cfc?method=enablePlugin", dataType: "json", data: { csrfToken: CSRF, name: name },
			success: function (r) {
				if (typeof r === "string") { try { r = JSON.parse(r); } catch (e) { r = {}; } }
				btn.prop("disabled", false);
				if (!r || !r.success) { alert2("Not turned on", (r && r.message) || "Please try again."); return; }
				galaxieNotify("Turned on", title + " is on.", "info");
				var win = btn.closest(".k-window-content").data("kendoWindow");
				if (win) { win.close(); }
				createAdminInterfaceWindow(133, name);
			},
			error: function (jqXHR) { btn.prop("disabled", false); if (jqXHR.status === 403) { createLoginWindow(); } else { alert2("Not turned on", "The server could not be reached."); } }
		});
	});
	$("#integrationsWindow").on("click", ".igOpenPlugins", function () {
		var win = $(this).closest(".k-window-content").data("kendoWindow");
		if (win) { win.close(); }
		createAdminInterfaceWindow(134);
	});

	// The accordion (2026-12-13), like Blog Options. Opened at a section when asked (optArgs: a plugin's folder name, api or webhooks).
	// No opening and closing animation (2026-12-13): a click while a tall section was still sliding was ignored, so a bar sometimes
	// took several clicks to open.
	var panelBar = $("#integrationsPanelBar").kendoPanelBar({ expandMode: "multiple", animation: false }).data("kendoPanelBar");
	var wanted = <cfoutput>#serializeJson(reFind("^[A-Za-z0-9_-]+$", URL.optArgs ?: "") ? lCase(URL.optArgs) : "")#</cfoutput>;
	// Opened with no section (the Integrations icon, admin search), the first one, Post to social media, opens, so the auto-post
	// settings are one click away (2026-12-13, owner).
	if (panelBar) {
		var section = (wanted && wanted !== "undefined") ? $('#integrationsPanelBar > li[data-section="' + wanted + '"]') : $();
		if (!section.length) { section = $('#integrationsPanelBar > li').first(); }
		if (section.length) { panelBar.expand(section, false); }
		// A section opened lower down opened below what the window showed, so it looked as if nothing happened, and a second click
		// closed it again (owner, 2026-12-13: "when i click on this button the ui does not expand"). Once it has opened, its bar goes
		// to the top of the window, with what it holds under it.
		panelBar.bind("activate", function (e) {
			var item = $(e.item), box = item.closest(".k-window-content");
			if (!item.is("#integrationsPanelBar > li") || !box.length) { return; }
			var top = item.offset().top - box.offset().top + box.scrollTop();
			box.stop(true).animate({ scrollTop: Math.max(0, top - 4) }, 250);
		});
	}

	// ---------- Your profiles (2026-12-13) ----------
	// One row a network, in the owner's order: its icon and name, the address, Up and Down, and Open to try the address. Before the
	// first save, what Galaxie already knows is filled in, in italics and marked as a suggestion; after that, a suggestion for an empty
	// row has a Use button instead, so a profile the owner cleared on purpose doesn't come back.
	var pfNetworks = [], pfPodMax = 5;
	function pfRowsOf(key) { return $('#integrationsPanelBar tr[data-ig="pf-' + key + '"]'); }
	function pfIsUrl(v) { return /^https:\/\/[^\s<>"']+$/i.test(v); }
	function pfSyncOpen(row) {
		var v = $.trim(row.find(".pfUrl").val());
		row.find(".pfOpen").prop("disabled", !pfIsUrl(v)).toggleClass("k-state-disabled", !pfIsUrl(v));
	}
	function pfDraw(settings) {
		$('#integrationsPanelBar tr[data-ig^="pf-"]').remove();
		$('#integrationsPanelBar tr[data-ig="pfloading"]').hide();
		pfNetworks = settings.networks || [];
		var after = $('#integrationsPanelBar tr[data-ig="pfloading"]');
		$.each(pfNetworks, function (i, n) {
			var id = "pfUrl_" + n.key;
			var spacer = $('<tr class="blockSpacer"><td colspan="2" class="border"></td></tr>').attr("data-ig", "pf-" + n.key);
			var row = $("<tr></tr>").attr({ "data-ig": "pf-" + n.key, "data-key": n.key });
			var name = $('<td align="right" valign="top" class="pfName"></td>').append($('<label></label>').attr({ "for": id, "title": n.label })
				.append($('<i aria-hidden="true"></i>').addClass(n.icon), $('<span class="pfLabel"></span>').text(n.label)));
			var input = $('<input type="text" class="k-textbox pfUrl" maxlength="300" autocomplete="off" spellcheck="false">').attr({ id: id, placeholder: "https://", "aria-label": n.label + " profile" }).val(n.url);
			var line = $('<div class="pfLine"></div>').append(input,
				$('<button type="button" class="k-button pfUp" title="Move up"><i class="fontAwesomeIcon fas fa-arrow-up"></i></button>').attr("aria-label", "Move " + n.label + " up"),
				$('<button type="button" class="k-button pfDown" title="Move down"><i class="fontAwesomeIcon fas fa-arrow-down"></i></button>').attr("aria-label", "Move " + n.label + " down"),
				$('<button type="button" class="k-button pfOpen" title="Open this address in a new tab"><i class="fontAwesomeIcon fas fa-arrow-up-right-from-square"></i></button>').attr("aria-label", "Open the " + n.label + " address"));
			var cell = $('<td></td>').append(line, $('<span class="k-form-hint pfHelp"></span>').text(n.hint));
			if (n.suggestion && !n.url) {
				if (!settings.saved) {
					input.val(n.suggestion).addClass("pfSuggested");
					cell.append($('<span class="k-form-hint pfSuggestion"></span>').text("Suggested: " + n.suggestedBy + ". Save to keep it, or clear it."));
				} else {
					cell.append($('<span class="k-form-hint pfSuggestion"></span>').text("Suggestion: " + n.suggestion + " (" + n.suggestedBy + ")")
						.append($('<button type="button" class="k-button pfUse" title="Put the suggestion in the box">Use</button>').data("url", n.suggestion)));
				}
			}
			row.append(name, cell);
			after.after(spacer, row);
			after = row;
			pfSyncOpen(row);
		});
		$("#pfInMenu").prop("checked", !!settings.inMenu);
		$("#pfFollowPod").prop("checked", !!settings.followPod);
		$("#pfFollowNames").prop("checked", !!settings.followNames);
		$("#pfInFooter").prop("checked", !!settings.inFooter);
		pfPodMax = settings.podMax || 5;
		var where = { about: "under About", menu: "under Menu" }[settings.followMenu];
		$("#pfFollowMenuHint").text(where ? "All of them are in the menu " + where + ", in a submenu named " + settings.followLabel + ". Configure Menu moves it or takes it out." : "The " + settings.followLabel + " submenu is off. Configure Menu puts it back.");
		pfSyncArrows();
		recolor();
	}
	// The first row has no Up, the last no Down. A filled-in row past the first five is marked: it isn't in the Follow box or the footer.
	function pfSyncArrows() {
		var keys = pfOrder(), filled = 0;
		$.each(keys, function (i, key) {
			var row = pfRowsOf(key).not(".blockSpacer");
			row.find(".pfUp").prop("disabled", i === 0).toggleClass("k-state-disabled", i === 0);
			row.find(".pfDown").prop("disabled", i === keys.length - 1).toggleClass("k-state-disabled", i === keys.length - 1);
			var beyond = false;
			if ($.trim(row.find(".pfUrl").val()).length) { filled++; beyond = filled > pfPodMax; }
			row.toggleClass("pfBeyond", beyond);
			if (beyond && !row.find(".pfBeyondHint").length) {
				row.find(".pfHelp").after($('<span class="k-form-hint pfBeyondHint"></span>').text("Not in the Follow box or the footer: only the first " + pfPodMax + " are. It's still in the menu's submenu. Move it up to show it."));
			} else if (!beyond) {
				row.find(".pfBeyondHint").remove();
			}
		});
	}
	function pfOrder() {
		return $('#integrationsPanelBar tr[data-key]').map(function () { return $(this).attr("data-key"); }).get();
	}
	function pfMove(key, step) {
		var keys = pfOrder(), at = keys.indexOf(key), to = at + step;
		if (at < 0 || to < 0 || to >= keys.length) { return; }
		var rows = pfRowsOf(key), other = pfRowsOf(keys[to]);
		if (step < 0) { other.first().before(rows); } else { other.last().after(rows); }
		pfSyncArrows();
		recolor();
		rows.not(".blockSpacer").find(step < 0 ? ".pfUp" : ".pfDown").filter(":enabled").focus();
	}
	// Post to social media's follow prompt adds a profile (2026-12-14): it draws this section again.
	window.galaxieReloadProfiles = function () { pfLoad(); };
	function pfLoad() {
		call("getProfiles", {}, function (r) {
			if (!r.success) { $("#pfLoading").text(r.message || "Couldn't be loaded."); return; }
			pfDraw(r.settings || {});
		});
	}
	var pfTable = $('#integrationsPanelBar li[data-section="profiles"] table.igTable');
	pfTable.on("click", ".pfUp", function () { pfMove($(this).closest("tr").attr("data-key"), -1); });
	pfTable.on("click", ".pfDown", function () { pfMove($(this).closest("tr").attr("data-key"), 1); });
	pfTable.on("click", ".pfOpen", function () {
		var v = $.trim($(this).closest("tr").find(".pfUrl").val());
		if (pfIsUrl(v)) { window.open(v, "_blank", "noopener"); }
	});
	pfTable.on("click", ".pfUse", function () {
		var row = $(this).closest("tr");
		row.find(".pfUrl").val($(this).data("url")).focus();
		pfSyncOpen(row);
		pfSyncArrows();
	});
	pfTable.on("input", ".pfUrl", function () {
		var row = $(this).closest("tr");
		$(this).removeClass("pfSuggested");
		row.find(".pfProblem").remove();
		pfSyncOpen(row);
		pfSyncArrows();
	});
	$("#pfSave").on("click", function () {
		var btn = $(this).prop("disabled", true), urls = {};
		$('#integrationsPanelBar tr[data-key]').each(function () { urls[$(this).attr("data-key")] = $.trim($(this).find(".pfUrl").val()); });
		call("saveProfiles", { urls: JSON.stringify(urls), order: pfOrder().join(","), inMenu: $("#pfInMenu").prop("checked"), followPod: $("#pfFollowPod").prop("checked"), followNames: $("#pfFollowNames").prop("checked"), inFooter: $("#pfInFooter").prop("checked") }, function (r) {
			btn.prop("disabled", false);
			if (r.settings) { pfDraw(r.settings); }
			if (r.problems && r.problems.length) {
				$.each(r.problems, function (i, p) {
					if (p.key) {
						pfRowsOf(p.key).not(".blockSpacer").find(".pfUrl").val(urls[p.key]).closest("td").append($('<span class="k-form-hint pfProblem"></span>').text(p.message));
					}
				});
				alert2("Not all saved", r.message || "Please check the boxes marked in red.");
				return;
			}
			if (!r.success) { alert2("Not saved", r.message || "Please try again."); return; }
			galaxieNotify("Saved", "Your profiles were saved. The menu, the sidebar and the footer show them now.", "info");
		});
	});

	// ---------- Custom feeds (2026-12-14) ----------
	// One row a feed, in the owner's order: its name, its address, its categories and tags (a post with any of them is in the feed;
	// neither picked: every post), whole posts or summaries, and Show on the site. Under them, how many posts it has (counted again as
	// the boxes change), Copy and Open for its address, Up, Down and Delete. Nothing is kept until Save, which saves them all.
	var cfData = { categories: [], tags: [], max: 20, addressStart: "" }, cfNext = 0, cfCountTimers = {};
	var cfTable = $('#integrationsPanelBar li[data-section="feeds"] table.igTable');
	function cfRowsOf(uid) { return cfTable.find('tr[data-ig="cf-' + uid + '"]'); }
	function cfRow(uid) { return cfTable.find('tr[data-cf="' + uid + '"]'); }
	function cfUids() { return cfTable.find("tr[data-cf]").map(function () { return $(this).attr("data-cf"); }).get(); }
	function cfSlugOf(text) { return $.trim(String(text || "")).toLowerCase().replace(/[^a-z0-9]+/g, "-").replace(/^-+|-+$/g, "").substr(0, 40).replace(/-+$/, ""); }
	function cfPicker(uid, kind) { return cfRow(uid).find("select.cf" + kind).data("kendoMultiSelect"); }
	function cfValues(uid, kind) { var ms = cfPicker(uid, kind); return ms ? $.map(ms.value(), function (v) { return parseInt(v, 10); }) : []; }
	// The empty boxes say what empty means: with nothing in either, every post; once one has something, the other adds nothing.
	function cfPlaceholders(uid) {
		var any = cfValues(uid, "Cats").length || cfValues(uid, "Tags").length;
		$.each([["Cats", "categories"], ["Tags", "tags"]], function (i, k) {
			var ms = cfPicker(uid, k[0]);
			if (!ms) { return; }
			var text = (any ? "No " : "All ") + k[1];
			if (ms.options.placeholder !== text) { ms.options.placeholder = text; ms.input.attr("placeholder", text); if (ms._placeholder) { ms._placeholder(); } }
		});
	}
	function cfShowCount(uid, count) {
		var any = cfValues(uid, "Cats").length || cfValues(uid, "Tags").length;
		var text = count === 1 ? "1 post" : count + " posts";
		cfRow(uid).find(".cfCount").text(any ? text + " with these categories or tags." : "Every post: " + text + ".");
	}
	function cfRecount(uid) {
		clearTimeout(cfCountTimers[uid]);
		cfRow(uid).find(".cfCount").text("Counting...");
		cfCountTimers[uid] = setTimeout(function () {
			call("countCustomFeedPosts", { cats: cfValues(uid, "Cats").join(","), tags: cfValues(uid, "Tags").join(","), feedId: cfRow(uid).attr("data-feed-id") || "" }, function (r) {
				if (r && r.success) { cfShowCount(uid, r.count); } else { cfRow(uid).find(".cfCount").text(""); }
			});
		}, 300);
	}
	// Copy and Open use the saved address: a new feed, or one whose address was changed, works at its address once saved.
	function cfSyncAddress(uid) {
		var row = cfRow(uid), slug = cfSlugOf(row.find(".cfSlug").val()), saved = row.attr("data-saved-slug") || "";
		var ready = saved && slug === saved;
		row.find(".cfCopy, .cfOpen").prop("disabled", !ready).toggleClass("k-state-disabled", !ready)
			.attr("title", ready ? null : "Save first: the address works once it's saved");
		row.find(".cfCopy").attr("title", ready ? "Copy the feed's address" : row.find(".cfCopy").attr("title"));
		row.find(".cfOpen").attr("title", ready ? "Open the feed in a new tab" : row.find(".cfOpen").attr("title"));
	}
	function cfUrlOf(uid) { return cfData.addressStart + cfSlugOf(cfRow(uid).find(".cfSlug").val()); }
	function cfAddRow(feed, after) {
		var uid = String(++cfNext), isNew = !feed;
		feed = feed || { name: "", slug: "", cats: [], tags: [], full: true, show: true };
		var spacer = $('<tr class="blockSpacer"><td colspan="2" class="border"></td></tr>').attr("data-ig", "cf-" + uid);
		var row = $("<tr></tr>").attr({ "data-ig": "cf-" + uid, "data-cf": uid, "data-saved-slug": feed.slug || "", "data-feed-id": feed.id || "" });
		var title = $('<td align="right" valign="top" class="cfTitle"></td>').append('<i class="fas fa-rss" aria-hidden="true"></i>', $('<span class="cfTitleText"></span>').text(feed.name || "New feed"));
		var grid = $('<div class="cfGrid"></div>');
		grid.append($('<label class="cfLabel"></label>').attr("for", "cfName_" + uid).text("Name"),
			$('<input type="text" class="k-textbox cfName" maxlength="60" autocomplete="off">').attr({ id: "cfName_" + uid, placeholder: "Photography" }).val(feed.name));
		grid.append($('<label class="cfLabel"></label>').attr("for", "cfSlug_" + uid).text("Address"),
			$('<div class="cfAddress"></div>').append($('<span class="cfAddressStart"></span>').text(cfData.addressStart.replace(/([\/?])/g, "$1\u200B")).attr("title", cfData.addressStart),
				$('<input type="text" class="k-textbox cfSlug" maxlength="40" autocomplete="off" spellcheck="false">').attr({ id: "cfSlug_" + uid, placeholder: "photography", "aria-label": "The end of the feed's address" }).val(feed.slug)));
		grid.append($('<span class="cfLabel">Posts</span>'),
			$('<div class="cfPickers"></div>').append(
				$('<div class="cfPicker" title="Categories"></div>').append('<i class="fas fa-folder-open" aria-hidden="true"></i>', $('<select multiple class="cfCats"></select>').attr({ id: "cfCats_" + uid, "aria-label": "The categories this feed has" })),
				$('<div class="cfPicker" title="Tags"></div>').append('<i class="fas fa-tag" aria-hidden="true"></i>', $('<select multiple class="cfTags"></select>').attr({ id: "cfTags_" + uid, "aria-label": "The tags this feed has" }))));
		grid.append($('<span class="cfLabel">Each post</span>'),
			$('<div class="cfChoices"></div>').append(
				$('<span></span>').append($('<input type="radio" class="k-radio cfFull" value="full">').attr({ id: "cfFull_" + uid, name: "cfMode_" + uid }).prop("checked", feed.full !== false), " ", $("<label></label>").attr("for", "cfFull_" + uid).text("The whole post")),
				$('<span></span>').append($('<input type="radio" class="k-radio cfShort" value="short">').attr({ id: "cfShort_" + uid, name: "cfMode_" + uid }).prop("checked", feed.full === false), " ", $("<label></label>").attr("for", "cfShort_" + uid).text("A summary"))));
		grid.append($('<span class="cfLabel"></span>'),
			$('<div></div>').append($('<input type="checkbox" class="k-checkbox cfShow">').attr("id", "cfShow_" + uid).prop("checked", !!feed.show), " ",
				$("<label></label>").attr("for", "cfShow_" + uid).text("Show on the site"),
				$('<span class="k-form-hint cfShowHint">In the Subscribe box in the sidebar, and in each page\'s head, where feed readers look for feeds.</span>')));
		var line = $('<div class="cfLine"></div>').append($('<span class="k-form-hint cfCount"></span>'),
			$('<button type="button" class="k-button normalFontWeight cfCopy"><i class="fontAwesomeIcon fas fa-copy"></i><span class="cfButtonText">Copy</span></button>').attr("aria-label", "Copy this feed's address"),
			$('<button type="button" class="k-button normalFontWeight cfOpen"><i class="fontAwesomeIcon fas fa-arrow-up-right-from-square"></i><span class="cfButtonText">Open</span></button>').attr("aria-label", "Open this feed in a new tab"),
			$('<button type="button" class="k-button cfIcon cfUp" title="Move up"><i class="fontAwesomeIcon fas fa-arrow-up"></i></button>').attr("aria-label", "Move this feed up"),
			$('<button type="button" class="k-button cfIcon cfDown" title="Move down"><i class="fontAwesomeIcon fas fa-arrow-down"></i></button>').attr("aria-label", "Move this feed down"),
			$('<button type="button" class="k-button normalFontWeight cfDelete" title="Take this feed off the list"><i class="fontAwesomeIcon fas fa-trash-can"></i><span class="cfButtonText">Delete</span></button>').attr("aria-label", "Delete this feed"));
		row.append(title, $("<td></td>").append(grid, line));
		after.after(spacer, row);
		$.each([["Cats", cfData.categories, feed.cats, "categories"], ["Tags", cfData.tags, feed.tags, "tags"]], function (i, k) {
			row.find("select.cf" + k[0]).kendoMultiSelect({
				dataTextField: "name", dataValueField: "id", dataSource: k[1], value: k[2] || [], autoClose: false, filter: "contains",
				placeholder: "All " + k[3], noDataTemplate: "The blog has no " + k[3] + " yet.",
				change: function () { cfPlaceholders(uid); cfRecount(uid); }
			});
		});
		row.attr("data-slug-follows", isNew ? "1" : (cfSlugOf(feed.name) === feed.slug ? "1" : "0"));
		cfPlaceholders(uid);
		if (typeof feed.count === "number") { cfShowCount(uid, feed.count); } else { cfRecount(uid); }
		cfSyncAddress(uid);
		return row;
	}
	function cfSync() {
		var uids = cfUids();
		$.each(uids, function (i, uid) {
			var row = cfRow(uid);
			row.find(".cfUp").prop("disabled", i === 0).toggleClass("k-state-disabled", i === 0);
			row.find(".cfDown").prop("disabled", i === uids.length - 1).toggleClass("k-state-disabled", i === uids.length - 1);
		});
		cfTable.find('tr[data-ig="cfnone"]').toggle(!uids.length);
		$("#cfAdd").prop("disabled", uids.length >= cfData.max).toggleClass("k-state-disabled", uids.length >= cfData.max)
			.attr("title", uids.length >= cfData.max ? "A blog can have up to " + cfData.max + " custom feeds" : "Add a feed to the list");
		recolor();
	}
	function cfDraw(settings) {
		cfTable.find("tr[data-cf]").each(function () { $(this).find("select").each(function () { var ms = $(this).data("kendoMultiSelect"); if (ms) { ms.destroy(); } }); });
		cfTable.find('tr[data-ig^="cf-"]').remove();
		cfTable.find('tr[data-ig="cfloading"]').hide();
		cfData = settings;
		var after = cfTable.find('tr[data-ig="cfnone"]');
		$.each(settings.feeds || [], function (i, feed) { after = cfAddRow(feed, after); });
		cfSync();
	}
	function cfMove(uid, step) {
		var uids = cfUids(), at = uids.indexOf(uid), to = at + step;
		if (at < 0 || to < 0 || to >= uids.length) { return; }
		var rows = cfRowsOf(uid), other = cfRowsOf(uids[to]);
		if (step < 0) { other.first().before(rows); } else { other.last().after(rows); }
		cfSync();
		cfRow(uid).find(step < 0 ? ".cfUp" : ".cfDown").filter(":enabled").focus();
	}
	function cfLoad() {
		call("getCustomFeeds", {}, function (r) {
			if (!r.success) { $("#cfLoading").text(r.message || "Couldn't be loaded."); return; }
			cfDraw(r.settings || {});
		});
	}
	$("#cfAdd").on("click", function () {
		if (cfUids().length >= cfData.max) { return; }
		var last = cfTable.find('tr[data-ig^="cf-"]').last();
		var row = cfAddRow(null, last.length ? last : cfTable.find('tr[data-ig="cfnone"]'));
		cfSync();
		row.find(".cfName").focus();
	});
	cfTable.on("input", ".cfName", function () {
		var row = $(this).closest("tr"), uid = row.attr("data-cf"), name = $(this).val();
		row.find(".cfTitleText").text($.trim(name) || "New feed");
		// The address follows the name until it's changed by hand.
		if (row.attr("data-slug-follows") === "1") { row.find(".cfSlug").val(cfSlugOf(name)); cfSyncAddress(uid); }
		$(this).removeClass("cfBad");
		row.find(".cfProblem").remove();
	});
	cfTable.on("input", ".cfSlug", function () {
		var row = $(this).closest("tr");
		row.attr("data-slug-follows", "0");
		$(this).removeClass("cfBad");
		row.find(".cfProblem").remove();
		cfSyncAddress(row.attr("data-cf"));
	});
	// Tidied as it's left: lower case, dashes for spaces, so what's shown is the address it will have.
	cfTable.on("change", ".cfSlug", function () { $(this).val(cfSlugOf($(this).val())); cfSyncAddress($(this).closest("tr").attr("data-cf")); });
	cfTable.on("click", ".cfUp", function () { cfMove($(this).closest("tr").attr("data-cf"), -1); });
	cfTable.on("click", ".cfDown", function () { cfMove($(this).closest("tr").attr("data-cf"), 1); });
	cfTable.on("click", ".cfCopy", function () {
		var text = cfUrlOf($(this).closest("tr").attr("data-cf"));
		if (navigator.clipboard) { navigator.clipboard.writeText(text).then(function () { galaxieNotify("Copied", "The feed's address is on your clipboard.", "info"); }); }
	});
	cfTable.on("click", ".cfOpen", function () { window.open(cfUrlOf($(this).closest("tr").attr("data-cf")), "_blank", "noopener"); });
	cfTable.on("click", ".cfDelete", function () {
		var row = $(this).closest("tr"), uid = row.attr("data-cf"), name = $.trim(row.find(".cfName").val()) || "this feed";
		var saved = !!row.attr("data-saved-slug");
		var remove = function () {
			row.find("select").each(function () { var ms = $(this).data("kendoMultiSelect"); if (ms) { ms.destroy(); } });
			cfRowsOf(uid).remove();
			cfSync();
			if (saved) { galaxieNotify("Taken off the list", "Click Save to delete it for good.", "info"); }
		};
		if (!saved) { remove(); return; }
		galaxieConfirm("Delete " + name + "?", "Once you save, its address stops working, and anyone following it gets no new posts.", remove);
	});
	$("#cfSave").on("click", function () {
		var btn = $(this).prop("disabled", true), feeds = [], uids = cfUids();
		cfTable.find(".cfProblem").remove();
		cfTable.find(".cfBad").removeClass("cfBad");
		$.each(uids, function (i, uid) {
			var row = cfRow(uid);
			feeds.push({ id: row.attr("data-feed-id") || "", name: $.trim(row.find(".cfName").val()), slug: cfSlugOf(row.find(".cfSlug").val()), cats: cfValues(uid, "Cats"), tags: cfValues(uid, "Tags"), full: row.find(".cfFull").prop("checked"), show: row.find(".cfShow").prop("checked") });
		});
		call("saveCustomFeeds", { feeds: JSON.stringify(feeds) }, function (r) {
			btn.prop("disabled", false);
			if (r.problems && r.problems.length) {
				$.each(r.problems, function (i, p) {
					var row = cfRow(uids[p.index]);
					row.find(p.field === "slug" ? ".cfSlug" : ".cfName").addClass("cfBad");
					row.find(".cfLine").before($('<span class="k-form-hint cfProblem"></span>').text(p.message));
				});
				alert2("Not saved", r.message || "Please check the feeds marked in red.");
				return;
			}
			if (!r.success) { alert2("Not saved", r.message || "Please try again."); return; }
			if (r.settings) { cfDraw(r.settings); }
			galaxieNotify("Saved", "Your feeds were saved. The ones shown on the site are in the Subscribe box now.", "info");
		});
	});

	recolor();
	pfLoad();
	cfLoad();
	drawList();
	drawTokens();
})();
</script>
