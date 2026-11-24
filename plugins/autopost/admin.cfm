<!--- Auto-post to social media: its settings page (2026-11-23). Opened from the Plugins window (window 135). It finds plugin (this
plugin's PluginContext) and csrfToken, and saves through api/Plugins.cfc pluginAction, which calls Plugin.cfc adminAction.
Passwords and tokens are never written into this page: a saved one shows as "Saved", and an empty box keeps it. --->
<cfsilent>
<cfset apInstance = application.blog.plugins.getLoaded(plugin.getName())>
<cfset apInstance.setPlugin(plugin)>
<cfset apNetworks = apInstance.getNetworks()>
<cfset apHistory = apInstance.getHistory()>
<cfset apRecent = plugin.getRecentPosts(15)>
<cfset apClass = HtmlUtilsObj.getKendoClass('')>
<!--- What each network needs, in words, and where to get it. --->
<cfset apHelp = {
	"bluesky": 'In Bluesky, open Settings, Privacy and security, <a href="https://bsky.app/settings/app-passwords" target="_blank" rel="noopener">App passwords</a>, and add one. Use it here instead of your own password. Each post gets a link card with its cover picture.',
	"mastodon": 'On your Mastodon server, open Preferences, Development, New application. Check <code>write:statuses</code> and <code>read:accounts</code>, save it, and copy &ldquo;Your access token&rdquo;.',
	"linkedin": 'Make an app at <a href="https://www.linkedin.com/developers/apps" target="_blank" rel="noopener">LinkedIn Developers</a> and add &ldquo;Share on LinkedIn&rdquo; and &ldquo;Sign In with LinkedIn using OpenID Connect&rdquo; to it. Then make a token with the <a href="https://www.linkedin.com/developers/tools/oauth/token-generator" target="_blank" rel="noopener">token generator</a>, with <code>openid</code>, <code>profile</code> and <code>w_member_social</code>. A token lasts 60 days; you get a notice when it stops working.',
	"x": 'Make an app in the <a href="https://developer.x.com/en/portal/dashboard" target="_blank" rel="noopener">X Developer Portal</a>, set its permissions to Read and write, and copy its API key and secret. Then make an access token and secret (after changing the permissions). X may charge for using its API.',
	"facebook": 'Facebook lets apps post to a Page, not to your own timeline. Make an app at <a href="https://developers.facebook.com/apps/" target="_blank" rel="noopener">Meta for Developers</a>, and get a Page access token that doesn&rsquo;t run out, with <code>pages_manage_posts</code> and <code>pages_read_engagement</code>. The Page id is in the Page&rsquo;s About, Page transparency.',
	"threads": 'Make an app at <a href="https://developers.facebook.com/apps/" target="_blank" rel="noopener">Meta for Developers</a> with the Threads API, with <code>threads_basic</code> and <code>threads_content_publish</code>, and make a long-lived access token. It lasts 60 days.',
	"instagram": 'It needs a business or creator account, and an app at <a href="https://developers.facebook.com/apps/" target="_blank" rel="noopener">Meta for Developers</a> with the Instagram API with Instagram Login (<code>instagram_business_basic</code>, <code>instagram_business_content_publish</code>). Instagram posts a picture with words, so a post needs a JPEG cover picture, and the link in the words can&rsquo;t be clicked.'
}>
<cfset apLabels = { "handle": "Handle", "service": "Server", "server": "Server", "author": "Post as", "pageId": "Page id",
	"appPassword": "App password", "token": "Access token", "apiKey": "API key", "apiSecret": "API key secret", "accessToken": "Access token", "accessSecret": "Access token secret" }>
<cfset apHints = { "handle": "eg. yourname.bsky.social", "service": "Leave it empty for bsky.social.", "server": "eg. mastodon.social",
	"author": "Leave it empty to post as yourself. A company page: urn:li:organization: and its number (needs w_organization_social).", "pageId": "Only digits." }>
</cfsilent>
<style>
	#apSettings .apHistory { width: 100%; border-collapse: collapse; }
	#apSettings .apHistory td { padding: 4px 6px; border-top: 1px solid rgba(128,128,128,.25); vertical-align: top; }
	#apSettings .apHistory tr:first-child td { border-top: none; }
	#apSettings .apAccount { margin-left: 8px; }
	#apSettings textarea { width: 95%; }
</style>
<cfoutput>
<div id="apSettings">
<table class="k-content adminBlocks" width="100%" cellpadding="5" cellspacing="0" border="0" style="table-layout: fixed">
	<colgroup><col style="width: 20%"><col></colgroup>

	<tr><td colspan="2" class="#apClass#">
		<h4 class="adminBlockHeading">Auto-post to social media</h4>
		When a post goes live, it is posted to each network you turn on below, a few seconds later. That includes a post you
		scheduled, at the time it goes live. A post goes to each network once, even if you take it down and put it live again.
	</td></tr>
	<tr><td colspan="2" class="#apClass# border"></td></tr>
	<tr>
		<td class="#apClass#" align="right"><input type="checkbox" class="k-checkbox" id="apPaused"<cfif plugin.getSetting("paused", "0") eq "1"> checked</cfif>></td>
		<td class="#apClass#"><label for="apPaused">Don't post anything for now</label> <span class="k-form-hint">Your keys are kept.</span></td>
	</tr>
	<tr>
		<td class="#apClass#" align="right"><input type="checkbox" class="k-checkbox" id="apPages"<cfif plugin.getSetting("pages", "0") eq "1"> checked</cfif>></td>
		<td class="#apClass#"><label for="apPages">Pages too, not only blog posts</label></td>
	</tr>
	<tr>
		<td class="#apClass#" align="right"><input type="checkbox" class="k-checkbox" id="apMembers"<cfif plugin.getSetting("membersOnly", "1") eq "1"> checked</cfif>></td>
		<td class="#apClass#"><label for="apMembers">Members-only posts too</label> <span class="k-form-hint">Others see its start.</span></td>
	</tr>
	<tr><td colspan="2" class="#apClass# border"></td></tr>
	<tr><td colspan="2" class="#apClass#">
		The words of each post. <code>{title}</code>, <code>{description}</code>, <code>{hashtags}</code> (the post's tags) and
		<code>{url}</code> are filled in. Without <code>{url}</code>, each network gets the link its own way: a card on Bluesky,
		LinkedIn and Facebook, and the address at the end on Mastodon, X and Threads. Words that are too long for a network are cut.
	</td></tr>
	<tr>
		<td class="#apClass#" align="right"><label for="apTemplate">Words:</label></td>
		<td class="#apClass#"><textarea id="apTemplate" class="k-textbox" rows="5" maxlength="1000">#encodeForHtml(plugin.getSetting("template", apInstance.getDefaultTemplate()))#</textarea></td>
	</tr>

	<cfloop array="#apNetworks#" index="apNet">
		<cfset apClass = HtmlUtilsObj.getKendoClass(apClass)>
		<tr class="blockSpacer"><td colspan="2" class="#apClass# border"></td></tr>
		<tr><td colspan="2" class="#apClass#">
			<h4 class="adminBlockHeading">#encodeForHtml(apNet.label)#</h4>
			#apHelp[apNet.key]#
		</td></tr>
		<tr>
			<td class="#apClass#" align="right"><input type="checkbox" class="k-checkbox apOn" id="apOn_#apNet.key#" data-net="#apNet.key#"<cfif apNet.on> checked</cfif>></td>
			<td class="#apClass#"><label for="apOn_#apNet.key#">Post new posts to #encodeForHtml(apNet.label)#</label></td>
		</tr>
		<cfloop array="#apNet.fields#" index="apField">
			<tr>
				<td class="#apClass#" align="right"><label for="ap_#apNet.key#_#apField#">#apLabels[apField]#:</label></td>
				<td class="#apClass#">
					<input type="text" class="k-textbox apField" id="ap_#apNet.key#_#apField#" data-net="#apNet.key#" data-field="#apField#" style="width: #apField eq "author" ? "95%" : "60%"#" maxlength="200" autocomplete="off" spellcheck="false" value="#encodeForHtmlAttribute(apNet.values[apField])#"<cfif structKeyExists(apHints, apField) and apField neq "author"> placeholder="#encodeForHtmlAttribute(apHints[apField])#"</cfif>>
					<cfif apField eq "author"><div class="k-form-hint">#encodeForHtml(apHints.author)#</div></cfif>
				</td>
			</tr>
		</cfloop>
		<cfloop array="#apNet.secrets#" index="apField">
			<tr>
				<td class="#apClass#" align="right"><label for="ap_#apNet.key#_#apField#">#apLabels[apField]#:</label></td>
				<td class="#apClass#"><input type="password" class="k-textbox apField apSecret" id="ap_#apNet.key#_#apField#" data-net="#apNet.key#" data-field="#apField#" style="width: 60%" maxlength="2000" autocomplete="new-password" spellcheck="false" placeholder="#apNet.saved[apField] ? "Saved. Type a new one to change it." : ""#"></td>
			</tr>
		</cfloop>
		<tr>
			<td class="#apClass#"></td>
			<td class="#apClass#">
				<button type="button" class="k-button normalFontWeight apCheck" data-net="#apNet.key#" title="Sign in to #encodeForHtmlAttribute(apNet.label)# without posting anything">Check</button>
				<button type="button" class="k-button normalFontWeight apForget" data-net="#apNet.key#" data-label="#encodeForHtmlAttribute(apNet.label)#" title="Remove the saved password or keys">Forget the keys</button>
				<span class="k-form-hint apAccount" id="apAccount_#apNet.key#"><cfif len(apNet.account)>Signs in as #encodeForHtml(apNet.account)#</cfif></span>
			</td>
		</tr>
	</cfloop>

	<cfset apClass = HtmlUtilsObj.getKendoClass(apClass)>
	<tr class="blockSpacer"><td colspan="2" class="#apClass# border"></td></tr>
	<tr>
		<td class="#apClass#"></td>
		<td class="#apClass#"><button type="button" class="k-button k-primary normalFontWeight" id="apSave" title="Save these settings">Save</button></td>
	</tr>

	<cfset apClass = HtmlUtilsObj.getKendoClass(apClass)>
	<tr class="blockSpacer"><td colspan="2" class="#apClass# border"></td></tr>
	<tr><td colspan="2" class="#apClass#">
		<h4 class="adminBlockHeading">Send a post now</h4>
		Posts one that is already live to the networks that are on, such as a post from before you turned this on. Save first.
	</td></tr>
	<tr>
		<td class="#apClass#" align="right"><label for="apPost">Post:</label></td>
		<td class="#apClass#">
			<select id="apPost" style="width: calc(95% - 110px)">
				<cfloop array="#apRecent#" index="apItem"><option value="#apItem.id#">#encodeForHtml(apItem.title)#</option></cfloop>
			</select>
			<button type="button" class="k-button normalFontWeight" id="apSend" title="Post it to the networks that are on">Send now</button>
		</td>
	</tr>
	<tr>
		<td class="#apClass#" align="right"><input type="checkbox" class="k-checkbox" id="apAgain"></td>
		<td class="#apClass#"><label for="apAgain">Even to a network that already has it</label></td>
	</tr>

	<cfset apClass = HtmlUtilsObj.getKendoClass(apClass)>
	<tr class="blockSpacer"><td colspan="2" class="#apClass# border"></td></tr>
	<tr><td colspan="2" class="#apClass#">
		<h4 class="adminBlockHeading">The last ones sent</h4>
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
	</td></tr>
	<cfif arrayLen(apHistory)>
		<tr>
			<td class="#apClass#"></td>
			<td class="#apClass#"><button type="button" class="k-button normalFontWeight" id="apClear" title="Empty this list">Clear the list</button></td>
		</tr>
	</cfif>
</table>
</div>
</cfoutput>
<script>
(function () {
	var box = $("#apSettings");
	$("#apPost").kendoDropDownList({ filter: "contains" });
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
	function busy(button, on) { button.prop("disabled", on); }

	$("#apSave").on("click", function () {
		var button = $(this);
		var networks = {};
		box.find(".apOn").each(function () {
			var net = $(this).data("net");
			networks[net] = fieldsOf(net);
			networks[net].on = this.checked;
		});
		busy(button, true);
		send("save", { paused: $("#apPaused").prop("checked"), pages: $("#apPages").prop("checked"), membersOnly: $("#apMembers").prop("checked"),
			template: $("#apTemplate").val(), networks: networks }, function (r) {
			busy(button, false);
			if (r.success) {
				box.find(".apSecret").each(function () { if ($(this).val()) { $(this).val("").attr("placeholder", "Saved. Type a new one to change it."); } });
				galaxieNotify("Auto-post", r.message || "Saved.", "info");
			} else {
				alert2("Auto-post", r.message || "Please try again.");
			}
		});
	});

	box.on("click", ".apCheck", function () {
		var button = $(this);
		var net = button.data("net");
		busy(button, true);
		$("#apAccount_" + net).text("Checking...");
		send("check", { network: net, fields: fieldsOf(net) }, function (r) {
			busy(button, false);
			$("#apAccount_" + net).text(r.success ? "Signs in as " + r.account : "");
			if (r.success) { galaxieNotify("Auto-post", r.message, "info"); } else { alert2("Auto-post", r.message || "Please try again."); }
		});
	});

	box.on("click", ".apForget", function () {
		var net = $(this).data("net");
		var label = $(this).data("label");
		galaxieConfirm("Forget the keys", "Remove the saved password or keys for " + label + "? It stops posting there until you add new ones.", function () {
			var networks = {};
			networks[net] = { forget: true, on: false };
			send("save", { paused: $("#apPaused").prop("checked"), pages: $("#apPages").prop("checked"), membersOnly: $("#apMembers").prop("checked"),
				template: $("#apTemplate").val(), networks: networks }, function (r) {
				if (r.success) {
					box.find('.apSecret[data-net="' + net + '"]').val("").attr("placeholder", "");
					$("#apOn_" + net).prop("checked", false);
					$("#apAccount_" + net).text("");
					galaxieNotify("Auto-post", "The keys for " + label + " are gone.", "info");
				} else {
					alert2("Auto-post", r.message || "Please try again.");
				}
			});
		});
	});

	$("#apSend").on("click", function () {
		var button = $(this);
		if (!$("#apPost").val()) { alert2("Auto-post", "There's no live post to send."); return; }
		busy(button, true);
		button.text("Sending...");
		send("send", { postId: $("#apPost").val(), again: $("#apAgain").prop("checked") }, function (r) {
			busy(button, false);
			button.text("Send now");
			if (r.success) { galaxieNotify("Auto-post", r.message, "info"); } else { alert2("Auto-post", r.message || "Please try again."); }
			refreshList();
		});
	});

	// Shows the new sends in "The last ones sent" by loading the window again.
	function refreshList() {
		var win = box.closest(".k-window-content").data("kendoWindow");
		if (win && win.options && win.options.content) { win.refresh(); }
	}

	$("#apClear").on("click", function () {
		send("clearHistory", {}, function (r) {
			if (r.success) { box.find(".apHistory").replaceWith("None yet."); $("#apClear").closest("tr").remove(); }
		});
	});
})();
</script>
