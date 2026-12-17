<!--- Auto-post to social media: its settings (2026-11-23; one card per network in 5.3 beta 2, 2026-12-10). 2026-12-12 (owner): they
live in Integrations (window 133, admin/adminInterface/integrations.cfm), above Webhooks, as "Post to social media". This file writes
table rows only (in a tbody, #apSettings), so Integrations puts them in its own table, and each section's <tr> has a data-ig name for
its recolor(). admin.cfm (the plugin's own Settings button) points to Integrations, or wraps these rows in a table of its own for
someone who may manage plugins but not open Integrations. It finds plugin (this plugin's PluginContext) and csrfToken, and talks to
Plugin.cfc adminAction through api/Plugins.cfc pluginAction. Test connection, Send a test post and Send now use what is typed in a card, saved or not; only Save
stores it. Passwords and tokens are never written into this page: a saved one shows as "Saved", and an empty box keeps it.
2026-12-13 (owner: which posts go to which network): "Which posts go where" lists the networks, each with the categories it takes (a
Kendo MultiSelect; empty = every category), in light alternating rows; Save keeps them with the rest. Send a post now starts with the
networks the chosen post would go to: its own picks from the post editor (postEditor.cfm), or else these rules. --->
<!--- Only from Integrations or admin.cfm, which give it plugin: opened by itself, it writes nothing. --->
<cfif not structKeyExists(variables, "plugin") or not isObject(variables.plugin)><cfexit method="exitTemplate"></cfif>
<cfsilent>
<cfscript>
	apInstance = application.blog.plugins.getSettingsInstance(plugin.getName());
	apInstance.setPlugin(plugin);
	apNetworks = apInstance.getNetworks();
	apHistory = apInstance.getHistory();
	apRecent = plugin.getRecentPosts(15);
	apHelpUrl = apInstance.getHelpUrl();
	apClass = HtmlUtilsObj.getKendoClass('');
	// One line on what each network needs. The steps are on the docs page ("How to get this").
	apNeeds = {
		"bluesky": "Your handle and an app password (not your own password).",
		"mastodon": "Your server and an access token with write:statuses and read:accounts.",
		"linkedin": "Your LinkedIn app's Client ID and Client Secret, then Connect LinkedIn. LinkedIn ends a connection after 60 days; you get a notice before, and Reconnect takes one click.",
		"x": "The four keys of an X developer app with Read and write. X may charge for its API.",
		"facebook": "Your Page's id and the Page's own access token. Facebook doesn't let apps post to a person's timeline.",
		"threads": "A long-lived access token with threads_basic and threads_content_publish. It lasts 60 days.",
		"instagram": "A business or creator account's token, from Instagram login or Facebook login (Unified login). A post needs a JPEG cover picture."
	};
	apLabels = { "clientId": "Client ID", "clientSecret": "Client Secret", "handle": "Handle", "service": "Server", "server": "Server", "author": "Post as", "pageId": "Page id", "accountId": "Account id",
	"appPassword": "App password", "token": "Access token", "apiKey": "API key", "apiSecret": "API key secret", "accessToken": "Access token", "accessSecret": "Access token secret" };
	// The Mastodon card is the owner's own account, posted to with a token; the blog's own fediverse account (the Fediverse plugin)
	// sends by itself. Owner, 2026-12-13, who took one for the other: relabel it, and say so on the card when Fediverse is on.
	apLabelOf = function (required struct net) {
		return net.key eq "mastodon" ? net.label & " (your account)" : net.label;
	};
	apFediverseOn = false;
	try {
		apFediverseOn = application.blog.plugins.isPluginName("fediverse") and application.blog.plugins.isEnabled("fediverse");
	} catch (any cfcatch) {}
	apIcons = {};
	for (apNet in apNetworks) {
		apIcons[apNet.key] = apNet.icon ?: "fa-solid fa-share-nodes";
	}
	// The blog's categories, for Which posts go where.
	apCategories = [];
	try {
		apCategories = plugin.getCategories();
	} catch (any cfcatch) {
		apCategories = [];
	}
	// And its tags (2026-12-13, owner: "add tags ... a unique tag instead of a category").
	apTags = [];
	try {
		apTags = plugin.getTags();
	} catch (any cfcatch) {
		apTags = [];
	}
	// The rules as the page starts, for its script: { network: [category ids] } and { network: [tag ids] }.
	apRules = {};
	apTagRules = {};
	for (apNet in apNetworks) {
		apRules[apNet.key] = listToArray(apNet.categories ?: "");
		apTagRules[apNet.key] = listToArray(apNet.tags ?: "");
	}
	apHints = { "handle": "eg. yourname.bsky.social", "service": "Leave it empty for bsky.social.", "server": "eg. mastodon.social",
	"author": "Empty: your profile. Or your Page's number, from its admin address.", "clientId": "From your LinkedIn app's Auth tab", "pageId": "Only digits.",
	"accountId": "Optional: found from your Page" };
</cfscript>
</cfsilent>
<style>
	/* The follow prompt (2026-12-14), like Blog Options' X user name window. */
	#apFollowWindow .apFollowAsk { padding: 4px 2px; }
	#apFollowWindow .apFollowAsk p { margin: 0 0 10px; }
	#apFollowWindow .apFollowRow { display: flex; align-items: center; gap: 8px; flex-wrap: wrap; }
	#apFollowWindow .apFollowRow label { white-space: nowrap; }
	#apFollowWindow .apFollowRow .k-textbox { flex: 1 1 14em; min-width: 0; width: auto; }
	#apFollowWindow .apFollowProblem { display: block; min-height: 1.2em; margin-top: 4px; color: #c0392b; }
	#apFollowWindow .apFollowButtons { display: flex; gap: 8px; margin-top: 10px; }
	/* A phone: the address on a line of its own, so all of it shows. */
	@media (max-width: 600px) { #apFollowWindow .apFollowRow .k-textbox { flex-basis: 100%; } }
	#apSettings .apHistory { width: 100%; border-collapse: collapse; }
	#apSettings .apHistory td { padding: 4px 6px; border-top: 1px solid rgba(128,128,128,.25); vertical-align: top; }
	#apSettings .apHistory tr:first-child td { border-top: none; }
	#apSettings textarea { width: 95%; }
	#apSettings .apCards { display: grid; grid-template-columns: repeat(auto-fill, minmax(330px, 1fr)); gap: 14px; }
	#apSettings .apCard { border: 1px solid rgba(128,128,128,.35); border-radius: 6px; padding: 12px 14px; }
	#apSettings .apCard.apIsOn { border-color: rgba(60,140,231,.7); box-shadow: 0 0 0 1px rgba(60,140,231,.35); }
	#apSettings .apCardHead { display: flex; align-items: center; justify-content: space-between; gap: 10px; margin-bottom: 6px; }
	#apSettings .apCardHead h4 { margin: 0; }
	#apSettings .apNeeds { margin: 0 0 10px; }
	#apSettings .apRow { margin: 0 0 8px; }
	#apSettings .apRow label { display: block; margin-bottom: 2px; }
	#apSettings .apRow input { width: 100%; box-sizing: border-box; }
	/* LinkedIn's redirect URL (2026-12-17): the address and its Copy button on one line. */
	#apSettings .apCopyRow { display: flex; gap: 6px; }
	#apSettings .apCopyRow input { flex: 1; min-width: 0; }
	#apSettings .apConnectState { margin-top: 4px; }
	#apSettings .apButtons { display: flex; flex-wrap: wrap; gap: 6px; margin-top: 10px; }
	#apSettings .apResult blockquote { margin: 10px 0 0; }
	#apSettings .apResult a { word-break: break-all; }
	/* Send a post now: the networks as tiles, the same as Blog Options > Sharing > Buttons (blogContentCss.cfm .galaxieChoiceTiles):
	   a thin border, the checkbox, the icon and the name; a picked tile is shaded a little (owner, 2026-12-13: plainer, no blue).
	   The shading follows the checkbox, so it updates when a card's switch ticks it too. */
	#apSettings .apSendTo { max-width: 95%; grid-template-columns: repeat(auto-fill, minmax(min(200px, 100%), 1fr)); grid-auto-rows: 1fr; }
	#apSettings .apUnsaved { margin: 0 0 10px; }
	#apSettings .apCardsSave { margin-top: 14px; }
	/* Which posts go where (2026-12-13): one row a network, every other one lightly tinted (.galaxieAltRows, blogContentCss.cfm); the name on the
	   left and the categories beside it, one under the other in a narrow window. */
	#apSettings .apRules { max-width: 95%; margin: 4px 0 8px; }
	/* The pickers sit beside the name while there's room for both, and go under it (still side by side where they fit) when there isn't. */
	#apSettings .apRule { display: flex; flex-wrap: wrap; column-gap: 12px; row-gap: 6px; align-items: center; padding: 7px 8px; border-radius: 4px; }
	#apSettings .apRuleName { flex: 0 0 16em; display: flex; align-items: center; gap: 8px; min-width: 0; white-space: nowrap; }
	#apSettings .apRuleName i.apRuleIcon { width: 18px; text-align: center; flex: none; }
	#apSettings .apRuleName .apRuleText { display: flex; flex-direction: column; min-width: 0; }
	#apSettings .apRuleName .apRuleLabel { overflow: hidden; text-overflow: ellipsis; }
	/* A network that isn't enabled: its name and icon a little lighter, "Not enabled" under the name, and its pickers locked (owner,
	   2026-12-13: "disable the forms that are not enabled"); they open as soon as Enabled is ticked in its card. */
	#apSettings .apRule.apIsOff .apRuleName { opacity: .65; }
	#apSettings .apRuleOff { font-size: .85em; line-height: 1.2; }
	/* Categories and tags side by side, each with its icon; one under the other in a narrow window. */
	#apSettings .apRulePickers { flex: 1 1 24em; display: grid; grid-template-columns: repeat(auto-fit, minmax(min(11em, 100%), 1fr)); gap: 8px; min-width: 0; }
	#apSettings .apRulePicker { display: flex; align-items: center; gap: 8px; min-width: 0; }
	#apSettings .apRulePicker > i { width: 16px; text-align: center; flex: none; opacity: .7; }
	#apSettings .apRulePicker .k-multiselect { flex: 1; min-width: 0; width: 100%; }
	/* A box with a category or tag in it keeps its typing space small until it's clicked, so a long name doesn't push it onto a second line. */
	#apSettings .apRulePicker .k-multiselect-wrap:has(li) > input.k-input:not(:focus) { position: absolute; width: 1px !important; height: 1px; min-width: 0; opacity: 0; }
	#apSettings .apRulesHint { display: block; max-width: 95%; }
	@media (max-width: 640px) {
		#apSettings .apRuleName, #apSettings .apRulePickers { flex: 1 1 100%; }
	}
</style>
<cfoutput>
<tbody id="apSettings">
	<!--- The networks first (owner, 2026-12-12): one card each, with its keys, On, and Test. --->
	<tr data-ig="social"><td colspan="2" class="#apClass#">
		<h4 class="adminBlockHeading">Post to social media</h4>
		<p>When a post goes live, Galaxie posts it to each enabled network, a few seconds later, with its title, description, hashtags,
		link and cover picture. A post goes to each network once. Give a network its keys, click Test connection, and tick Enabled; the
		test uses what you typed, even before you save. <a href="#apHelpUrl#" target="_blank" rel="noopener">Learn more</a></p>
		<div class="apCards">
		<cfloop array="#apNetworks#" index="apNet">
			<div class="apCard<cfif apNet.on> apIsOn</cfif>" id="apCard_#apNet.key#" data-net="#apNet.key#" data-label="#encodeForHtmlAttribute(apLabelOf(apNet))#">
				<div class="apCardHead">
					<h4>#encodeForHtml(apLabelOf(apNet))#</h4>
					<span><input type="checkbox" class="k-checkbox apOn apTrack" id="apOn_#apNet.key#" data-net="#apNet.key#"<cfif apNet.on> checked</cfif>> <label for="apOn_#apNet.key#">Enabled</label></span>
				</div>
				<p class="k-form-hint apNeeds">#encodeForHtml(apNeeds[apNet.key])# <a href="#apHelpUrl####apNet.key#" target="_blank" rel="noopener">How to get this</a></p>
				<cfif apNet.key eq "mastodon" and apFediverseOn><p class="k-form-hint apNeeds apFediNote">The blog's own fediverse account is set up under Fediverse below, and needs no token.</p></cfif>
				<!--- LinkedIn's Connect (2026-12-17): the address to give the LinkedIn app, and how long the connection lasts. --->
				<cfif structKeyExists(apNet, "connect")>
					<div class="apRow apRedirect">
						<label for="apRedirect_#apNet.key#">Redirect URL for your app's Auth tab</label>
						<span class="apCopyRow"><input type="text" class="k-textbox" id="apRedirect_#apNet.key#" value="#encodeForHtmlAttribute(apNet.connect.redirectUri)#" readonly spellcheck="false"><button type="button" class="k-button normalFontWeight apCopy" data-for="apRedirect_#apNet.key#" title="Copy the address">Copy</button></span>
					</div>
				</cfif>
				<!--- The boxes, in the network's order when it has one (LinkedIn: Client ID, Client Secret, Post as, then a token instead). --->
				<cfif structKeyExists(apNet, "order")><cfset apOrder = apNet.order><cfelse><cfset apOrder = duplicate(apNet.fields)><cfset arrayAppend(apOrder, apNet.secrets, true)></cfif>
				<cfloop array="#apOrder#" index="apField">
					<div class="apRow">
					<cfif arrayFind(apNet.secrets, apField)>
						<label for="ap_#apNet.key#_#apField#">#(apNet.key eq "linkedin" and apField eq "token") ? "Or paste an access token instead" : apLabels[apField]#</label>
						<input type="password" class="k-textbox apField apSecret apTrack" id="ap_#apNet.key#_#apField#" data-net="#apNet.key#" data-field="#apField#" maxlength="2000" autocomplete="new-password" spellcheck="false" placeholder="#apNet.saved[apField] ? "Saved. Type a new one to change it." : ""#">
					<cfelse>
						<label for="ap_#apNet.key#_#apField#">#apLabels[apField]#</label>
						<input type="text" class="k-textbox apField apTrack" id="ap_#apNet.key#_#apField#" data-net="#apNet.key#" data-field="#apField#" maxlength="200" autocomplete="off" spellcheck="false" value="#encodeForHtmlAttribute(apNet.values[apField])#"<cfif structKeyExists(apHints, apField)> placeholder="#encodeForHtmlAttribute(apHints[apField])#"</cfif>>
					</cfif>
					</div>
				</cfloop>
				<cfif structKeyExists(apNet, "connect")>
					<div class="k-form-hint apConnectState" id="apConnectState_#apNet.key#"><cfif apNet.connect.connected and apNet.connect.ended>The connection ended on #encodeForHtml(apNet.connect.expires)#: press Reconnect LinkedIn.<cfelseif apNet.connect.connected and apNet.connect.renews>Connected until #encodeForHtml(apNet.connect.expires)#. It renews itself.<cfelseif apNet.connect.connected>Connected until #encodeForHtml(apNet.connect.expires)#. You'll get a notice 10 days before.</cfif></div>
				</cfif>
				<div class="k-form-hint apAccount" id="apAccount_#apNet.key#"><cfif len(apNet.account)>Connected: #encodeForHtml(apNet.account)#</cfif></div>
				<div class="apButtons">
					<cfif structKeyExists(apNet, "connect")><button type="button" class="k-button k-primary normalFontWeight apConnect" data-net="#apNet.key#" title="Sign in to LinkedIn in a new tab and let the blog post for you">#apNet.connect.connected ? "Reconnect LinkedIn" : "Connect LinkedIn"#</button></cfif>
					<button type="button" class="k-button normalFontWeight apCheck" data-net="#apNet.key#" title="Sign in to #encodeForHtmlAttribute(apNet.label)# with what is typed here, without posting">Test connection</button>
					<button type="button" class="k-button normalFontWeight apTest" data-net="#apNet.key#" title="Post a short test to #encodeForHtmlAttribute(apNet.label)# with what is typed here">Send a test post</button>
					<button type="button" class="k-button normalFontWeight apForget" data-net="#apNet.key#" title="Remove the saved password or keys">Forget the keys</button>
				</div>
				<div class="apResult" id="apResult_#apNet.key#"></div>
			</div>
		</cfloop>
		</div>
		<div class="apCardsSave igEndButtons">
			<blockquote class="k-notification-info apUnsaved" style="display: none"><p>Nothing is saved yet: click Save to keep your changes.</p></blockquote>
			<button type="button" class="k-button k-primary normalFontWeight apSave" title="Save the networks, which posts go where, and the settings under What to post">Save</button>
		</div>
	</td></tr>

	<!--- Which posts go where (2026-12-13, owner): the categories each network takes. The post editor's tiles start from these. --->
	<cfset apClass = HtmlUtilsObj.getKendoClass(apClass)>
	<tr data-ig="socialroutes" class="blockSpacer"><td colspan="2" class="#apClass# border"></td></tr>
	<tr data-ig="socialroutes"><td colspan="2" class="#apClass#">
		<h4 class="adminBlockHeading">Which posts go where</h4>
		<p>Choose the categories and tags each network gets. A post goes to a network when it has one of its categories or one of its
		tags; leave both empty to send it every post. In the post editor, you can still change the networks for one post.</p>
		<cfif arrayLen(apCategories) or arrayLen(apTags)>
		<div class="apRules galaxieAltRows">
		<cfloop array="#apNetworks#" index="apNet">
			<div class="apRule<cfif not apNet.on> apIsOff</cfif>" id="apRule_#apNet.key#" data-net="#apNet.key#">
				<div class="apRuleName"><i class="#apIcons[apNet.key]# apRuleIcon" aria-hidden="true"></i><span class="apRuleText"><span class="apRuleLabel">#encodeForHtml(apLabelOf(apNet))#</span><span class="apRuleOff"<cfif apNet.on> style="display: none"</cfif>>Not enabled</span></span></div>
				<div class="apRuleCats apRulePickers">
					<cfif arrayLen(apCategories)><div class="apRulePicker" title="Categories"><i class="fa-solid fa-folder-open" aria-hidden="true"></i><select class="apCats" id="apCats_#apNet.key#" data-net="#apNet.key#" multiple="multiple" aria-label="Categories #encodeForHtmlAttribute(apLabelOf(apNet))# gets"></select></div></cfif>
					<cfif arrayLen(apTags)><div class="apRulePicker" title="Tags"><i class="fa-solid fa-tag" aria-hidden="true"></i><select class="apTags" id="apTags_#apNet.key#" data-net="#apNet.key#" multiple="multiple" aria-label="Tags #encodeForHtmlAttribute(apLabelOf(apNet))# gets"></select></div></cfif>
				</div>
			</div>
		</cfloop>
		</div>
		<span class="k-form-hint apRulesHint">Pages have no categories or tags: with Pages too on (below), they go only to the networks with neither picked.</span>
		<cfelse>
		<p class="k-form-hint">The blog has no categories or tags yet, so every network gets every post.</p>
		</cfif>
	</td></tr>

	<!--- What to post, and Save (it saves the cards too). --->
	<cfset apClass = HtmlUtilsObj.getKendoClass(apClass)>
	<tr data-ig="socialopts" class="blockSpacer"><td colspan="2" class="#apClass# border"></td></tr>
	<tr data-ig="socialopts"><td colspan="2" class="#apClass#"><h4 class="adminBlockHeading">What to post</h4></td></tr>
	<tr data-ig="socialopts">
		<td class="#apClass#" align="right"><input type="checkbox" class="k-checkbox apTrack" id="apPaused"<cfif plugin.getSetting("paused", "0") eq "1"> checked</cfif>></td>
		<td class="#apClass#"><label for="apPaused">Don't post anything for now</label> <span class="k-form-hint">Your keys are kept.</span></td>
	</tr>
	<tr data-ig="socialopts">
		<td class="#apClass#" align="right"><input type="checkbox" class="k-checkbox apTrack" id="apPages"<cfif plugin.getSetting("pages", "0") eq "1"> checked</cfif>></td>
		<td class="#apClass#"><label for="apPages">Pages too, not only blog posts</label></td>
	</tr>
	<tr data-ig="socialopts">
		<td class="#apClass#" align="right"><input type="checkbox" class="k-checkbox apTrack" id="apMembers"<cfif plugin.getSetting("membersOnly", "1") eq "1"> checked</cfif>></td>
		<td class="#apClass#"><label for="apMembers">Members-only posts too</label> <span class="k-form-hint">Others see its start.</span></td>
	</tr>
	<tr data-ig="socialopts">
		<td class="#apClass#" align="right"><label for="apTemplate">Words:</label></td>
		<td class="#apClass#">
			<textarea id="apTemplate" class="k-textbox apTrack" rows="4" maxlength="1000">#encodeForHtml(plugin.getSetting("template", apInstance.getDefaultTemplate()))#</textarea>
			<div class="k-form-hint"><code>{title}</code>, <code>{description}</code>, <code>{hashtags}</code> and <code>{url}</code> are filled in. Without <code>{url}</code>, each network gets the link its own way.</div>
		</td>
	</tr>

	<tr data-ig="socialopts" class="blockSpacer"><td colspan="2" class="#apClass# border"></td></tr>
	<tr data-ig="socialopts" class="igButtonRow">
		<td class="#apClass#"></td>
		<td class="#apClass#">
			<blockquote class="k-notification-info apUnsaved" style="display: none"><p>Nothing is saved yet: click Save to keep your changes.</p></blockquote>
			<button type="button" class="k-button k-primary normalFontWeight apSave" title="Save these settings, which posts go where, and the networks above">Save</button>
		</td>
	</tr>

	<cfset apClass = HtmlUtilsObj.getKendoClass(apClass)>
	<tr data-ig="socialsend" class="blockSpacer"><td colspan="2" class="#apClass# border"></td></tr>
	<tr data-ig="socialsend"><td colspan="2" class="#apClass#">
		<h4 class="adminBlockHeading">Send a post now</h4>
		Posts one that is already live, such as a post from before you turned this on.
	</td></tr>
	<tr data-ig="socialsend">
		<td class="#apClass#" align="right"><label for="apPost">Post:</label></td>
		<td class="#apClass#">
			<select id="apPost" style="width: 95%">
				<cfloop array="#apRecent#" index="apItem"><option value="#apItem.id#">#encodeForHtml(apItem.title)#</option></cfloop>
			</select>
		</td>
	</tr>
	<tr data-ig="socialsend">
		<td class="#apClass#" align="right" valign="top" style="padding-top: 12px;">To:</td>
		<td class="#apClass#">
			<div class="apSendTo galaxieChoiceTiles">
			<cfloop array="#apNetworks#" index="apNet">
				<div class="shareNetworkTile"><input type="checkbox" class="k-checkbox apTo" id="apTo_#apNet.key#" value="#apNet.key#"<cfif apNet.on> checked</cfif>> <label for="apTo_#apNet.key#"><i class="#structKeyExists(apIcons, apNet.key) ? apIcons[apNet.key] : 'fa-solid fa-share-nodes'# shareNetworkIcon" aria-hidden="true"></i> #encodeForHtml(apLabelOf(apNet))#</label></div>
			</cfloop>
			</div>
			<div class="k-form-hint" id="apToHint">Tick the networks to send it to. The ones the post would go to start ticked.</div>
		</td>
	</tr>
	<tr data-ig="socialsend">
		<td class="#apClass#" align="right"><input type="checkbox" class="k-checkbox" id="apAgain"></td>
		<td class="#apClass#"><label for="apAgain">Even to a network that already has it</label></td>
	</tr>
	<!--- A line above the button, and room below it (owner, 2026-12-13; igButtonRow, in integrations.cfm). --->
	<tr data-ig="socialsend" class="blockSpacer"><td colspan="2" class="#apClass# border"></td></tr>
	<tr data-ig="socialsend" class="igButtonRow">
		<td class="#apClass#"></td>
		<td class="#apClass#">
			<button type="button" class="k-button normalFontWeight" id="apSend" title="Post it to the ticked networks">Send now</button>
			<div class="apResult" id="apSendResult"></div>
		</td>
	</tr>

	<cfset apClass = HtmlUtilsObj.getKendoClass(apClass)>
	<tr data-ig="socialhist" class="blockSpacer"><td colspan="2" class="#apClass# border"></td></tr>
	<tr data-ig="socialhist"><td colspan="2" class="#apClass#">
		<h4 class="adminBlockHeading">The last ones sent to social media</h4>
		<div id="apHistoryBox">
		<cfif arrayLen(apHistory)>
			<table class="apHistory">
				<cfloop array="#apHistory#" index="apRow">
					<tr>
						<td style="white-space: nowrap">#encodeForHtml(apRow.at)#</td>
						<td>#encodeForHtml(apRow.network)#</td>
						<td>#encodeForHtml(apRow.title)#</td>
						<td><cfif apRow.ok><cfif len(apRow.link)><a href="#encodeForHtmlAttribute(apRow.link)#" target="_blank" rel="noopener">Posted</a><cfelse>Posted</cfif><cfelse>Not posted: #encodeForHtml(apRow.message)#</cfif></td>
					</tr>
				</cfloop>
			</table>
		<cfelse>
			None yet.
		</cfif>
		</div>
	</td></tr>
	<cfif arrayLen(apHistory)>
		<tr data-ig="socialhist" class="blockSpacer"><td colspan="2" class="#apClass# border"></td></tr>
		<tr data-ig="socialhist" class="igButtonRow">
			<td class="#apClass#"></td>
			<td class="#apClass#"><button type="button" class="k-button normalFontWeight" id="apClear" title="Empty this list">Clear the list</button></td>
		</tr>
	</cfif>
</tbody>
</cfoutput>
<script>
(function () {
	var box = $("#apSettings");
	var toTouched = false;
	var categoryList = <cfoutput>#serializeJSON(apCategories)#</cfoutput>;
	var startRules = <cfoutput>#serializeJSON(apRules)#</cfoutput>;
	var tagList = <cfoutput>#serializeJSON(apTags)#</cfoutput>;
	var startTagRules = <cfoutput>#serializeJSON(apTagRules)#</cfoutput>;
	// The chosen post in Send a post now: { picks: { chosen, networks }, categories, tags, isPage }, from postPicks.
	var sendPost = null;
	function ids(list) { return $.map(list || [], function (id) { return String(id); }); }
	$.each(categoryList, function (i, c) { c.id = String(c.id || c.ID); c.name = c.name || c.NAME; });
	$.each(tagList, function (i, c) { c.id = String(c.id || c.ID); c.name = c.name || c.NAME; });
	function picker(kind, net, list, start) {
		box.find(kind + '[data-net="' + net + '"]').kendoMultiSelect({
			dataSource: list, dataTextField: "name", dataValueField: "id", valuePrimitive: true, autoClose: false, filter: "contains",
			placeholder: "", value: ids(start[net]),
			change: function () { unsaved(true); placeholders(net); sendDefaults(); }
		});
	}
	box.find(".apCats").each(function () { picker(".apCats", $(this).data("net"), categoryList, startRules); });
	box.find(".apTags").each(function () { picker(".apTags", $(this).data("net"), tagList, startTagRules); });
	function rulesOf(net) {
		var ms = $("#apCats_" + net).data("kendoMultiSelect");
		return ms ? ms.value() : ids(startRules[net]);
	}
	function tagRulesOf(net) {
		var ms = $("#apTags_" + net).data("kendoMultiSelect");
		return ms ? ms.value() : ids(startTagRules[net]);
	}
	// What an empty box says: with nothing picked in either, the network gets every post ("All categories", "All tags"); once one
	// has something, the other's empty box takes none ("No categories", "No tags").
	function setPlaceholder(ms, text) {
		if (!ms || ms.options.placeholder === text) { return; }
		ms.options.placeholder = text;
		try { if (ms._placeholder) { ms._placeholder(); } } catch (e) {}
		if (!ms.value().length) { ms.input.attr("placeholder", text); if (ms.input.hasClass("k-readonly")) { ms.input.val(text); } }
	}
	function placeholders(net) {
		var all = !rulesOf(net).length && !tagRulesOf(net).length;
		setPlaceholder($("#apCats_" + net).data("kendoMultiSelect"), all ? "All categories" : "No categories");
		setPlaceholder($("#apTags_" + net).data("kendoMultiSelect"), all ? "All tags" : "No tags");
	}
	// A network that isn't enabled has its pickers locked (what's picked stays, greyed); Enabled in its card unlocks them at once.
	function lockRule(net, on) {
		$("#apRule_" + net).toggleClass("apIsOff", !on).find(".apRuleOff").toggle(!on);
		$.each(["#apCats_", "#apTags_"], function (i, kind) { var ms = $(kind + net).data("kendoMultiSelect"); if (ms) { ms.enable(on); } });
	}
	box.find(".apOn").each(function () { var net = $(this).data("net"); placeholders(net); lockRule(net, this.checked); });
	// Send a post now ticks the networks that are on and that the post would go to: its own picks from the post editor, or else the rules
	// as they are on this page (saved or not). Once you change a tick yourself, it's left alone.
	function sendDefaults() {
		if (toTouched) { return; }
		box.find(".apOn").each(function () {
			var net = $(this).data("net");
			var go = this.checked;
			if (go && sendPost) {
				if (sendPost.picks && sendPost.picks.chosen) {
					go = $.inArray(net, sendPost.picks.networks || []) >= 0;
				} else {
					var rule = rulesOf(net), tagRule = tagRulesOf(net);
					var cats = ids(sendPost.categories), tags = ids(sendPost.tags);
					go = (!rule.length && !tagRule.length) || (!sendPost.isPage && ($.grep(cats, function (id) { return $.inArray(id, rule) >= 0; }).length > 0
						|| $.grep(tags, function (id) { return $.inArray(id, tagRule) >= 0; }).length > 0));
				}
			}
			$("#apTo_" + net).prop("checked", go);
		});
	}
	function loadSendPost() {
		var id = $("#apPost").val();
		sendPost = null;
		if (!id) { return; }
		send("postPicks", { postId: id }, function (r) {
			if (r.success && String($("#apPost").val()) === String(id)) {
				sendPost = { picks: r.picks || {}, categories: r.categories || [], tags: r.tags || [], isPage: !!r.isPage };
				sendDefaults();
				$("#apToHint").text(sendPost.picks.chosen ? "Tick the networks to send it to. This post's own picks (from the post editor) start ticked."
					: "Tick the networks to send it to. The ones it would go to by your rules (Which posts go where) start ticked.");
			}
		});
	}
	$("#apPost").kendoDropDownList({ filter: "contains", change: function () { toTouched = false; loadSendPost(); } });
	function send(action, data, done) {
		jQuery.post("<cfoutput>#application.baseUrl#</cfoutput>/api/Plugins.cfc?method=pluginAction", {
			csrfToken: "<cfoutput>#csrfToken#</cfoutput>", name: "autopost", action: action, data: JSON.stringify(data || {})
		}, function (r) {
			if (typeof r === "string") { try { r = JSON.parse(r); } catch (e) { r = {}; } }
			done(r || {});
		}).fail(function () { done({ success: false, message: "The server didn't answer. Please try again." }); });
	}
	function fieldsOf(net) {
		var out = {};
		box.find('.apField[data-net="' + net + '"]').each(function () { out[$(this).data("field")] = $(this).val(); });
		return out;
	}
	function busy(button, on, text) {
		if (on) { button.data("words", button.text()).text(text || button.text()); } else if (button.data("words")) { button.text(button.data("words")); }
		button.prop("disabled", on);
	}
	// A result in the card: a success or error callout, with a link to the post when there is one.
	function show(where, ok, message, link) {
		var p = $("<p></p>").text(message || (ok ? "Done." : "Please try again."));
		if (link) { p.append(" ", $('<a target="_blank" rel="noopener"></a>').attr("href", link).text("See it")); }
		$(where).empty().append($("<blockquote></blockquote>").addClass(ok ? "k-notification-success" : "k-notification-error").append(p));
	}
	function unsaved(on) { box.find(".apUnsaved").toggle(on); }
	box.on("input change", ".apTrack", function () { unsaved(true); });
	// Send now ticks the networks that are on, until you change its ticks yourself.
	box.on("change", ".apOn", function () {
		var net = $(this).data("net");
		$("#apCard_" + net).toggleClass("apIsOn", this.checked);
		lockRule(net, this.checked);
		sendDefaults();
	});
	box.on("change", ".apTo", function () { toTouched = true; });

	// The account each card's last good Test found, with what was in its boxes then (2026-12-16): Save forgets the account of a network
	// whose keys changed, so the follow prompt gets it from here.
	var tested = {};

	// Two Save buttons, under the cards and under What to post: each saves everything.
	box.on("click", ".apSave", function () {
		var button = $(this);
		var networks = {}, accounts = {};
		box.find(".apOn").each(function () {
			var net = $(this).data("net");
			networks[net] = fieldsOf(net);
			if (tested[net] && tested[net].fields === JSON.stringify(networks[net])) { accounts[net] = tested[net].account; }
			networks[net].on = this.checked;
			if ($("#apCats_" + net).data("kendoMultiSelect")) { networks[net].categories = rulesOf(net); }
			if ($("#apTags_" + net).data("kendoMultiSelect")) { networks[net].tags = tagRulesOf(net); }
		});
		busy(button, true, "Saving...");
		send("save", { paused: $("#apPaused").prop("checked"), pages: $("#apPages").prop("checked"), membersOnly: $("#apMembers").prop("checked"),
			template: $("#apTemplate").val(), networks: networks }, function (r) {
			busy(button, false);
			if (r.success) {
				box.find(".apSecret").each(function () { if ($(this).val()) { $(this).val("").attr("placeholder", "Saved. Type a new one to change it."); } });
				unsaved(false);
				galaxieNotify("Auto-post", r.message || "Saved.", "info");
				askFollow($.grep(Object.keys(networks), function (net) { return networks[net].on; }), accounts, false);
			} else {
				alert2("Auto-post", r.message || "Please try again.");
			}
		});
	});

	// After a Save: for each enabled network with no address in Your profiles yet, one at a time, "Also show a Follow icon...?" with
	// the address this card knows filled in (2026-12-14, owner: "if I fill out an auto post to lets say facebook, there is a prompt to
	// also create a follow me", then "just a simple cancel or no"). Add saves it to Your profiles; Cancel, or closing the window, says
	// no. Either way, that network isn't asked about again. A small window like Blog Options' X user name.
	// Also after a Test connection with saved keys (2026-12-16, owner: none came for Instagram), then only with an address to offer.
	// accounts: { network: the name its Test found }.
	var followWin = null;
	function askFollow(nets, accounts, afterTest) {
		if (!nets.length || followWin) { return; }
		jQuery.post("<cfoutput>#application.baseUrl#</cfoutput>/api/Integrations.cfc?method=getFollowPrompts", { csrfToken: "<cfoutput>#csrfToken#</cfoutput>", keys: nets.join(","), accounts: JSON.stringify(accounts || {}), knownOnly: !!afterTest }, function (r) {
			if (typeof r === "string") { try { r = JSON.parse(r); } catch (e) { r = {}; } }
			if (r && r.success && r.prompts && r.prompts.length) { followNext(r.prompts); }
		});
	}
	function followNext(prompts) {
		var one = prompts.shift();
		if (!one) { return; }
		var name = one.key === "facebook" ? "Facebook Page" : one.label;
		var body = $('<div class="apFollowAsk"></div>');
		$('<p></p>').text("Also show a Follow icon for your " + name + "? Visitors then find it in the menu's Follow us on (Blog Options, Site's social accounts).").appendTo(body);
		var row = $('<div class="apFollowRow"></div>').appendTo(body);
		$('<label for="apFollowUrl"></label>').append($('<i aria-hidden="true"></i>').addClass(one.icon), " Address").appendTo(row);
		var input = $('<input type="text" id="apFollowUrl" class="k-textbox" maxlength="300" autocomplete="off">').attr("placeholder", one.hint || "").val(one.url || "").appendTo(row);
		var problem = $('<span class="k-form-hint apFollowProblem"></span>').appendTo(body);
		var buttons = $('<div class="apFollowButtons"></div>').appendTo(body);
		var answered = false;
		function answer(add) {
			if (add && !$.trim(input.val())) { problem.text("Type the address, or choose Cancel."); input.trigger("focus"); return; }
			buttons.find("button").prop("disabled", true);
			jQuery.post("<cfoutput>#application.baseUrl#</cfoutput>/api/Integrations.cfc?method=answerFollowPrompt", { csrfToken: "<cfoutput>#csrfToken#</cfoutput>", key: one.key, add: add, url: $.trim(input.val()), offered: !!one.url }, function (a) {
				if (typeof a === "string") { try { a = JSON.parse(a); } catch (e) { a = {}; } }
				buttons.find("button").prop("disabled", false);
				if (add && !(a && a.success) && !/already/.test((a && a.message) || "")) { problem.text((a && a.message) || "Please try again."); return; }
				if (add && a && a.message) { galaxieNotify("Site's social accounts", a.message, a.success ? "info" : "warning"); }
				if (add && typeof window.galaxieReloadProfiles === "function") { window.galaxieReloadProfiles(); }
				answered = true;
				followWin.close();
				setTimeout(function () { followNext(prompts); }, 300);
			}).fail(function () { buttons.find("button").prop("disabled", false); problem.text("The server didn't answer. Please try again."); });
		}
		$('<button type="button" class="k-button k-primary">Add</button>').on("click", function () { answer(true); }).appendTo(buttons);
		$('<button type="button" class="k-button">Cancel</button>').on("click", function () { answer(false); }).appendTo(buttons);
		input.on("keydown", function (e) { if (e.key === "Enter") { e.preventDefault(); answer(true); } });
		followWin = $('<div id="apFollowWindow"></div>').appendTo("body").append(body).kendoWindow({
			title: "Follow icon for " + one.label, modal: true, width: "<cfoutput>#session.isMobile ? '92%' : '460px'#</cfoutput>", actions: ["Close"],
			close: function () {
				var w = followWin;
				followWin = null;
				setTimeout(function () { try { w.destroy(); } catch (e) {} }, 0);
				// The window's X: the same as Cancel.
				if (!answered) {
					answered = true;
					jQuery.post("<cfoutput>#application.baseUrl#</cfoutput>/api/Integrations.cfc?method=answerFollowPrompt", { csrfToken: "<cfoutput>#csrfToken#</cfoutput>", key: one.key, add: false, offered: !!one.url });
					setTimeout(function () { followNext(prompts); }, 300);
				}
			}
		}).data("kendoWindow");
		followWin.center().open();
		setTimeout(function () { input.trigger("focus"); }, 50);
	}

	box.on("click", ".apCheck", function () {
		var button = $(this);
		var net = button.data("net");
		var fields = fieldsOf(net);
		busy(button, true, "Testing...");
		send("check", { network: net, fields: fields }, function (r) {
			busy(button, false);
			if (r.success) { $("#apAccount_" + net).text("Connected: " + r.account); }
			show("#apResult_" + net, r.success, r.message);
			delete tested[net];
			if (r.success) {
				tested[net] = { account: r.account, fields: JSON.stringify(fields) };
				// Keys that aren't saved yet: Save asks.
				if (!r.typed) { var accounts = {}; accounts[net] = r.account; askFollow([net], accounts, true); }
			}
		});
	});

	// Connect LinkedIn (2026-12-17): the tab opens at once (a browser blocks one opened after waiting for the server), then goes to
	// LinkedIn's sign-in. LinkedIn sends it back to admin/oauthReturn.cfm, which tells this page how it went and closes itself.
	box.on("click", ".apConnect", function () {
		var button = $(this);
		var net = button.data("net");
		var tab = window.open("", "galaxieConnect_" + net, "width=620,height=760");
		if (tab) { try { tab.document.title = "Connecting..."; tab.document.body.innerHTML = '<p style="font-family: Arial, sans-serif; margin: 40px">Opening LinkedIn...</p>'; } catch (e) {} }
		busy(button, true, "Opening LinkedIn...");
		send("connect", { network: net, fields: fieldsOf(net) }, function (r) {
			busy(button, false);
			if (!r.success || !r.url) {
				if (tab) { tab.close(); }
				show("#apResult_" + net, false, r.message);
				return;
			}
			if (tab && !tab.closed) { tab.location.href = r.url; } else { window.location.href = r.url; }
			show("#apResult_" + net, true, "Sign in on LinkedIn's page in the new tab and allow it. This card updates when you come back.");
		});
	});
	$(window).off("message.apConnect").on("message.apConnect", function (e) {
		var ev = e.originalEvent || e;
		var note = ev.data && ev.data.galaxieSignIn;
		if (ev.origin !== window.location.origin || !note || !note.network || !$("#apCard_" + note.network).length) { return; }
		show("#apResult_" + note.network, note.success, note.message);
		if (note.success) {
			$("#apAccount_" + note.network).text("Connected: " + note.account);
			$("#apConnectState_" + note.network).text(note.expires ? "Connected until " + note.expires + "." : "");
			box.find('.apConnect[data-net="' + note.network + '"]').text("Reconnect LinkedIn");
			box.find('.apSecret[data-net="' + note.network + '"]').each(function () { if (!$(this).val()) { $(this).attr("placeholder", "Saved. Type a new one to change it."); } });
			// Connect saved it and turned it on: tick Enabled without calling it a change to save.
			$("#apOn_" + note.network).prop("checked", true);
			$("#apCard_" + note.network).addClass("apIsOn");
			lockRule(note.network, true);
			sendDefaults();
		}
	});
	box.on("click", ".apCopy", function () {
		var input = document.getElementById($(this).data("for"));
		var button = $(this);
		input.select();
		(navigator.clipboard ? navigator.clipboard.writeText(input.value) : Promise.reject()).catch(function () { document.execCommand("copy"); });
		button.text("Copied");
		setTimeout(function () { button.text("Copy"); }, 1500);
	});

	box.on("click", ".apTest", function () {
		var button = $(this);
		var net = button.data("net");
		var label = $("#apCard_" + net).data("label");
		galaxieConfirm("Send a test post", "Post a short test to " + label + " now? It links to your blog's home page, and you can delete it there.", function () {
			busy(button, true, "Sending...");
			send("test", { network: net, fields: fieldsOf(net) }, function (r) {
				busy(button, false);
				show("#apResult_" + net, r.success, r.message, r.link);
				refreshHistory();
			});
		});
	});

	box.on("click", ".apForget", function () {
		var net = $(this).data("net");
		var label = $("#apCard_" + net).data("label");
		galaxieConfirm("Forget the keys", "Remove the saved password or keys for " + label + "? It stops posting there until you add new ones.", function () {
			var networks = {};
			networks[net] = { forget: true, on: false };
			send("save", { paused: $("#apPaused").prop("checked"), pages: $("#apPages").prop("checked"), membersOnly: $("#apMembers").prop("checked"),
				template: $("#apTemplate").val(), networks: networks }, function (r) {
				if (r.success) {
					box.find('.apSecret[data-net="' + net + '"]').val("").attr("placeholder", "");
					$("#apOn_" + net).prop("checked", false).trigger("change");
					$("#apAccount_" + net).text("");
					show("#apResult_" + net, true, "The keys for " + label + " are gone.");
				} else {
					show("#apResult_" + net, false, r.message);
				}
			});
		});
	});

	$("#apSend").on("click", function () {
		var button = $(this);
		var networks = [];
		var typed = {};
		if (!$("#apPost").val()) { show("#apSendResult", false, "There's no live post to send."); return; }
		box.find(".apTo:checked").each(function () { networks.push(this.value); typed[this.value] = fieldsOf(this.value); });
		if (!networks.length) { show("#apSendResult", false, "Tick at least one network to send it to."); return; }
		busy(button, true, "Sending...");
		send("send", { postId: $("#apPost").val(), again: $("#apAgain").prop("checked"), networks: networks, typed: typed }, function (r) {
			busy(button, false);
			show("#apSendResult", r.success, r.message);
			refreshHistory();
		});
	});

	// Loads "The last ones sent" again, without reloading the window (that would lose what is typed).
	function refreshHistory() {
		var win = box.closest(".k-window-content");
		var url = win.data("kendoWindow") && win.data("kendoWindow").options.content;
		url = url && (url.url || url);
		if (!url || typeof url !== "string") { return; }
		$.get(url, function (html) {
			var fresh = $("<div></div>").append($.parseHTML(html)).find("#apHistoryBox"); // parseHTML leaves the scripts out
			if (fresh.length) { $("#apHistoryBox").replaceWith(fresh); }
		});
	}

	$("#apClear").on("click", function () {
		send("clearHistory", {}, function (r) {
			if (r.success) { $("#apHistoryBox").html("None yet."); $("#apClear").closest("tr").remove(); }
		});
	});
	loadSendPost();
})();
</script>
