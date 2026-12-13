<!--- Auto-post to social media: its settings (2026-11-23; one card per network in 5.3 beta 2, 2026-12-10). 2026-12-12 (owner): they
live in Integrations (window 133, admin/adminInterface/integrations.cfm), above Webhooks, as "Post to social media". This file writes
table rows only (in a tbody, #apSettings), so Integrations puts them in its own table, and each section's <tr> has a data-ig name for
its recolor(). admin.cfm (the plugin's own Settings button) points to Integrations, or wraps these rows in a table of its own for
someone who may manage plugins but not open Integrations. It finds plugin (this plugin's PluginContext) and csrfToken, and talks to
Plugin.cfc adminAction through api/Plugins.cfc pluginAction. Test connection, Send a test post and Send now use what is typed in a card, saved or not; only Save
stores it. Passwords and tokens are never written into this page: a saved one shows as "Saved", and an empty box keeps it. --->
<!--- Only from Integrations or admin.cfm, which give it plugin: opened by itself, it writes nothing. --->
<cfif not structKeyExists(variables, "plugin") or not isObject(variables.plugin)><cfexit method="exitTemplate"></cfif>
<cfsilent>
<cfscript>
	apInstance = application.blog.plugins.getLoaded(plugin.getName());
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
		"linkedin": "An access token with openid, profile and w_member_social. It lasts 60 days.",
		"x": "The four keys of an X developer app with Read and write. X may charge for its API.",
		"facebook": "Your Page's id and the Page's own access token. Facebook doesn't let apps post to a person's timeline.",
		"threads": "A long-lived access token with threads_basic and threads_content_publish. It lasts 60 days.",
		"instagram": "A business or creator account's token. A post needs a JPEG cover picture."
	};
	apLabels = { "handle": "Handle", "service": "Server", "server": "Server", "author": "Post as", "pageId": "Page id",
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
	apIcons = { "bluesky": "fa-brands fa-bluesky", "mastodon": "fa-brands fa-mastodon", "linkedin": "fa-brands fa-linkedin-in", "x": "fa-brands fa-x-twitter",
		"facebook": "fa-brands fa-facebook-f", "threads": "fa-brands fa-threads", "instagram": "fa-brands fa-instagram" };
	apHints = { "handle": "eg. yourname.bsky.social", "service": "Leave it empty for bsky.social.", "server": "eg. mastodon.social",
	"author": "Leave it empty to post as yourself, or urn:li:organization: and a number for a company page.", "pageId": "Only digits." };
</cfscript>
</cfsilent>
<style>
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
	#apSettings .apButtons { display: flex; flex-wrap: wrap; gap: 6px; margin-top: 10px; }
	#apSettings .apResult blockquote { margin: 10px 0 0; }
	#apSettings .apResult a { word-break: break-all; }
	/* Send a post now: the networks as buttons with their icon, like the round social icons of Your profiles and the footer (owner,
	   2026-12-13: "the checkboxes are hard to read and crowded"). A real checkbox under each, out of sight, so the keyboard and the
	   values sent are as before; ticked is filled blue with a check, unticked is outlined. */
	#apSettings .apSendTo { display: flex; flex-wrap: wrap; gap: 8px; max-width: 95%; margin: 6px 0 4px; }
	#apSettings .apToTile { position: relative; display: inline-flex; align-items: center; gap: 8px; padding: 4px 12px 4px 4px; margin: 0;
		border: 1px solid rgba(128,128,128,.5); border-radius: 999px; cursor: pointer; user-select: none; white-space: nowrap; line-height: 1.2; }
	#apSettings .apToTile:hover { border-color: rgba(60,140,231,.9); }
	#apSettings .apToBox { position: absolute; opacity: 0; width: 1px; height: 1px; margin: 0; pointer-events: none; }
	#apSettings .apToIcon { width: 30px; height: 30px; border-radius: 50%; display: inline-flex; align-items: center; justify-content: center;
		border: 1px solid rgba(128,128,128,.5); font-size: 15px; }
	#apSettings .apToCheck { display: none; font-size: .85em; }
	#apSettings .apToTile:has(.apToBox:checked) { background: #2f78d0; border-color: #2f78d0; color: #fff; }
	#apSettings .apToTile:has(.apToBox:checked) .apToIcon { background: #fff; color: #2f78d0; border-color: #fff; }
	#apSettings .apToTile:has(.apToBox:checked) .apToCheck { display: inline; }
	#apSettings .apToTile:has(.apToBox:focus-visible) { outline: 2px solid #2f78d0; outline-offset: 2px; }
	#apSettings .apUnsaved { margin: 0 0 10px; }
	#apSettings .apCardsSave { margin-top: 14px; }
</style>
<cfoutput>
<tbody id="apSettings">
	<!--- The networks first (owner, 2026-12-12): one card each, with its keys, On, and Test. --->
	<tr data-ig="social"><td colspan="2" class="#apClass#">
		<h4 class="adminBlockHeading">Post to social media</h4>
		<p>When a post goes live, Galaxie posts it to each network that is on, a few seconds later, with its title, description, hashtags,
		link and cover picture. A post goes to each network once. Turn a network on, give it its keys, and click Test connection; it uses
		what you typed, even before you save. <a href="#apHelpUrl#" target="_blank" rel="noopener">Learn more</a></p>
		<div class="apCards">
		<cfloop array="#apNetworks#" index="apNet">
			<div class="apCard<cfif apNet.on> apIsOn</cfif>" id="apCard_#apNet.key#" data-net="#apNet.key#" data-label="#encodeForHtmlAttribute(apLabelOf(apNet))#">
				<div class="apCardHead">
					<h4>#encodeForHtml(apLabelOf(apNet))#</h4>
					<span><input type="checkbox" class="k-checkbox apOn apTrack" id="apOn_#apNet.key#" data-net="#apNet.key#"<cfif apNet.on> checked</cfif>> <label for="apOn_#apNet.key#">On</label></span>
				</div>
				<p class="k-form-hint apNeeds">#encodeForHtml(apNeeds[apNet.key])# <a href="#apHelpUrl####apNet.key#" target="_blank" rel="noopener">How to get this</a></p>
				<cfif apNet.key eq "mastodon" and apFediverseOn><p class="k-form-hint apNeeds apFediNote">The blog's own fediverse account is set up under Fediverse below, and needs no token.</p></cfif>
				<cfloop array="#apNet.fields#" index="apField">
					<div class="apRow">
						<label for="ap_#apNet.key#_#apField#">#apLabels[apField]#</label>
						<input type="text" class="k-textbox apField apTrack" id="ap_#apNet.key#_#apField#" data-net="#apNet.key#" data-field="#apField#" maxlength="200" autocomplete="off" spellcheck="false" value="#encodeForHtmlAttribute(apNet.values[apField])#"<cfif structKeyExists(apHints, apField)> placeholder="#encodeForHtmlAttribute(apHints[apField])#"</cfif>>
					</div>
				</cfloop>
				<cfloop array="#apNet.secrets#" index="apField">
					<div class="apRow">
						<label for="ap_#apNet.key#_#apField#">#apLabels[apField]#</label>
						<input type="password" class="k-textbox apField apSecret apTrack" id="ap_#apNet.key#_#apField#" data-net="#apNet.key#" data-field="#apField#" maxlength="2000" autocomplete="new-password" spellcheck="false" placeholder="#apNet.saved[apField] ? "Saved. Type a new one to change it." : ""#">
					</div>
				</cfloop>
				<div class="k-form-hint apAccount" id="apAccount_#apNet.key#"><cfif len(apNet.account)>Connected: #encodeForHtml(apNet.account)#</cfif></div>
				<div class="apButtons">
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
			<button type="button" class="k-button k-primary normalFontWeight apSave" title="Save the networks and the settings under What to post">Save</button>
		</div>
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
			<button type="button" class="k-button k-primary normalFontWeight apSave" title="Save these settings and the networks above">Save</button>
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
		<td class="#apClass#" align="right">To:</td>
		<td class="#apClass#">
			<div class="apSendTo">
			<cfloop array="#apNetworks#" index="apNet">
				<label class="apToTile" for="apTo_#apNet.key#"><input type="checkbox" class="apTo apToBox" id="apTo_#apNet.key#" value="#apNet.key#"<cfif apNet.on> checked</cfif>><span class="apToIcon" aria-hidden="true"><i class="#structKeyExists(apIcons, apNet.key) ? apIcons[apNet.key] : 'fa-solid fa-share-nodes'#"></i></span><span class="apToName">#encodeForHtml(apLabelOf(apNet))#</span><i class="fa-solid fa-check apToCheck" aria-hidden="true"></i></label>
			</cfloop>
			</div>
			<div class="k-form-hint">Click a network to pick it or leave it out. The ones that are on start picked.</div>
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
		if (!toTouched) { $("#apTo_" + net).prop("checked", this.checked); }
	});
	box.on("change", ".apTo", function () { toTouched = true; });

	// Two Save buttons, under the cards and under What to post: each saves everything.
	box.on("click", ".apSave", function () {
		var button = $(this);
		var networks = {};
		box.find(".apOn").each(function () {
			var net = $(this).data("net");
			networks[net] = fieldsOf(net);
			networks[net].on = this.checked;
		});
		busy(button, true, "Saving...");
		send("save", { paused: $("#apPaused").prop("checked"), pages: $("#apPages").prop("checked"), membersOnly: $("#apMembers").prop("checked"),
			template: $("#apTemplate").val(), networks: networks }, function (r) {
			busy(button, false);
			if (r.success) {
				box.find(".apSecret").each(function () { if ($(this).val()) { $(this).val("").attr("placeholder", "Saved. Type a new one to change it."); } });
				unsaved(false);
				galaxieNotify("Auto-post", r.message || "Saved.", "info");
			} else {
				alert2("Auto-post", r.message || "Please try again.");
			}
		});
	});

	box.on("click", ".apCheck", function () {
		var button = $(this);
		var net = button.data("net");
		busy(button, true, "Testing...");
		send("check", { network: net, fields: fieldsOf(net) }, function (r) {
			busy(button, false);
			if (r.success) { $("#apAccount_" + net).text("Connected: " + r.account); }
			show("#apResult_" + net, r.success, r.message);
		});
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
})();
</script>
