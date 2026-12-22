/*
	Site's social accounts (Your profiles until 2026-12-17) (2026-12-13, owner: "a new ui to fill out the various social media sites ... to automatically create links to them
	in the menu", and "menu and sidebar"; then, having seen it: "if it's 3 or less we can put them in the header, and only put 5 in
	the sidebar. Additionally, put them all in either menu or about > follow us on", "on desktop").

	The blog's own accounts elsewhere: Mastodon or another fediverse server, Bluesky, Facebook, Nextdoor, X, LinkedIn, GitHub, YouTube and so on.
	The owner fills them in under Blog Options > Site's social accounts (admin/adminInterface/yourProfiles.cfm, api/Integrations.cfc), in the
	order they want them shown. Galaxie then shows them:
	- as round icons in each network's color (as on CfBlogs; owner, 2026-12-17) at the right side of the header, and of the bar that shows when scrolling, when "Icons in the header" is ticked, on
	  computers only, the first two (variables.menuIconMax, getMenuIcons; includes/templates/topMenuHtml.cfm);
	- all of them, with their names, in a "Follow us on" submenu under About (or under Menu: Configure Menu sets it,
	  getFollowMenu, saveFollowMenu), on computers and phones. Turned on and off on its own, apart from the header's icons (owner,
	  2026-12-18): "Follow us on" in the menu, here, or Not in the menu in Configure Menu; both are the one setting profilesFollowMenu;
	- in a Follow box in the sidebar, a pod like the others, the first five (variables.podMax, getPodProfiles;
	  includes/templates/content/pods/index.cfm, content template followPod, shown or hidden here or in Themes > Content);
	- not in the footer: the row of icons there was taken out (owner, 2026-12-16: "they seem awkward and a bit lonely there");
	- in the page head, as <link rel="me"> for each one (head.cfm): Mastodon checks this and gives the profile its green
	  "verified" link to the blog;
	- in the home page's structured data, as the Organization's sameAs (HomeSeo.cfc siteJsonLd), so search engines tie the
	  profiles to the blog.

	What the owner types, a full address or just a name, is stored as a full https address (normalize below): @user@mastodon.social
	becomes https://mastodon.social/@user, a Bluesky handle https://bsky.app/profile/handle, a GitHub name https://github.com/name.

	Settings in BlogEventSetting (post 0), like Blog Options' Sharing and Live Updates, so there's no table to add: profileUrl_<key>
	for each network, profileOrder (the keys in the owner's order), profilesInMenu (the icons in the header) and profilesFollowNames (1 or 0), profilesFollowMenu (about, menu or off), profilesFollowMenuPlace (where it was before it was turned off) and profilesFollowLabel. Read once into
	application.galaxieProfiles and kept until they are saved. Reached as application.blog.socialProfiles.

	Suggestions: what the blog's own settings know, shown as a hint with a Use this button and never saved by themselves (owner,
	2026-12-17): the blog's own fediverse account (the Fediverse plugin), the Facebook Page Post to social media posts to and the X
	name for share buttons (Blog Options, Sharing). Not the links on anyone's user profile: those are the person's, shown in their bio.
*/
component displayName="SocialProfiles" output="false" hint="Your profiles (2026-12-13): the blog's own accounts on other sites, for the menu, the Follow pod, rel=me and sameAs. Reached as application.blog.socialProfiles." {

	// Every network, in the order a new blog lists them. key: setting name; label: shown to people; icon: Font Awesome 6.7 classes; color: its round icon's in the header;
	// hint: what to type; base: the address a bare name is added to (see normalize).
	variables.networks = [
		{ "key": "mastodon", "label": "Mastodon", "icon": "fa-brands fa-mastodon", "color": "6364FF", "hint": "@you@mastodon.social, or your profile's address. Any fediverse server works." },
		{ "key": "bluesky", "label": "Bluesky", "icon": "fa-brands fa-bluesky", "color": "1185FE", "hint": "Your handle, like you.bsky.social" },
		{ "key": "facebook", "label": "Facebook", "icon": "fa-brands fa-facebook-f", "color": "1877F2", "hint": "Your Page's or profile's name, or its address" },
		// Nextdoor (owner, 2026-12-13, from the "Find us on" menu of a site he made): Font Awesome has no Nextdoor mark, so a house.
		{ "key": "nextdoor", "label": "Nextdoor", "icon": "fa-solid fa-house-chimney", "color": "1B8751", "hint": "Your business page's address, like nextdoor.com/pages/yourbusiness" },
		{ "key": "x", "label": "X", "icon": "fa-brands fa-x-twitter", "color": "000000", "hint": "@yourname" },
		{ "key": "linkedin", "label": "LinkedIn", "icon": "fa-brands fa-linkedin-in", "color": "0A66C2", "hint": "Your profile's address, or in/yourname or company/yourcompany" },
		{ "key": "github", "label": "GitHub", "icon": "fa-brands fa-github", "color": "24292F", "hint": "Your user or organization name" },
		{ "key": "youtube", "label": "YouTube", "icon": "fa-brands fa-youtube", "color": "FF0000", "hint": "@yourchannel, or its address" },
		{ "key": "instagram", "label": "Instagram", "icon": "fa-brands fa-instagram", "color": "D62976", "hint": "@yourname" },
		{ "key": "threads", "label": "Threads", "icon": "fa-brands fa-threads", "color": "000000", "hint": "@yourname" },
		{ "key": "tiktok", "label": "TikTok", "icon": "fa-brands fa-tiktok", "color": "000000", "hint": "@yourname" },
		{ "key": "pinterest", "label": "Pinterest", "icon": "fa-brands fa-pinterest-p", "color": "BD081C", "hint": "Your user name" },
		{ "key": "reddit", "label": "Reddit", "icon": "fa-brands fa-reddit-alien", "color": "FF4500", "hint": "u/yourname, or r/yoursubreddit" },
		{ "key": "twitch", "label": "Twitch", "icon": "fa-brands fa-twitch", "color": "9146FF", "hint": "Your channel name" },
		{ "key": "discord", "label": "Discord", "icon": "fa-brands fa-discord", "color": "5865F2", "hint": "Your server's invite link, like discord.gg/abc123" }
	];

	// Owner, 2026-12-16: icons at the right side of the header, two at most (it was three); 2026-12-13: "only put 5 in the sidebar". rel="me" and sameAs keep
	// every profile: nobody sees them, and each one verified is worth having.
	variables.menuIconMax = 2;
	variables.podMax = 5;
	variables.followMenuDefaultLabel = "Follow us on";

	public any function init() output="false" {
		// Made again by a reinit: read the settings again too.
		structDelete(application, "galaxieProfiles");
		return this;
	}

	// ********************************************************************************************
	//	Reading
	// ********************************************************************************************

	/**
	 * @hint { profiles: the filled-in ones in the owner's order [{ key, label, icon, color, url }], inMenu, followNames }. Read once and kept until they are saved.
	 */
	public struct function getSettings() output="false" {
		var settings = {};
		var urls = {};
		var network = "";
		var key = "";
		if (structKeyExists(application, "galaxieProfiles")) {
			return application.galaxieProfiles;
		}
		settings = { "profiles": [], "inMenu": false, "followNames": false, "followMenu": "about", "followLabel": variables.followMenuDefaultLabel };
		try {
			for (network in variables.networks) {
				urls[network.key] = toString(application.events.getSetting(0, "profileUrl_" & network.key, ""));
			}
			for (key in listToArray(cleanOrder(application.events.getSetting(0, "profileOrder", "")))) {
				if (len(urls[key])) {
					network = networkFor(key);
					arrayAppend(settings.profiles, { "key": key, "label": network.label, "icon": network.icon, "color": network.color, "url": urls[key] });
				}
			}
			settings.inMenu = application.events.getSetting(0, "profilesInMenu", "0") eq "1";
			settings.followNames = application.events.getSetting(0, "profilesFollowNames", "0") eq "1";
			settings.followMenu = listFindNoCase("about,menu,off", application.events.getSetting(0, "profilesFollowMenu", "about")) ? lCase(application.events.getSetting(0, "profilesFollowMenu", "about")) : "about";
			settings.followLabel = len(trim(application.events.getSetting(0, "profilesFollowLabel", ""))) ? trim(application.events.getSetting(0, "profilesFollowLabel", "")) : variables.followMenuDefaultLabel;
		} catch (any readError) {}
		application.galaxieProfiles = settings;
		return settings;
	}

	public array function getProfiles() output="false" hint="The filled-in profiles in the owner's order: [{ key, label, icon, color, url }]." {
		return getSettings().profiles;
	}

	public boolean function showInMenu() output="false" {
		return getSettings().inMenu and arrayLen(getSettings().profiles) gt 0;
	}

	public array function getMenuIcons() output="false" hint="The icons at the right side of the header: the first two profiles in the owner's order, when Icons in the header is ticked. The header leaves them out on phones." {
		var all = getProfiles();
		if (not getSettings().inMenu) {
			return [];
		}
		return arrayLen(all) gt variables.menuIconMax ? arraySlice(all, 1, variables.menuIconMax) : all;
	}

	public array function getPodProfiles() output="false" hint="The profiles for the Follow box: the first five, in the owner's order." {
		var all = getProfiles();
		return arrayLen(all) gt variables.podMax ? arraySlice(all, 1, variables.podMax) : all;
	}

	public struct function getFollowMenu() output="false" hint="The Follow us on submenu: { place: about, menu or off; label }." {
		return { "place": getSettings().followMenu, "label": getSettings().followLabel };
	}

	public string function getFollowMenuDefaultLabel() output="false" {
		return variables.followMenuDefaultLabel;
	}

	public numeric function getMenuIconMax() output="false" {
		return variables.menuIconMax;
	}

	public numeric function getPodMax() output="false" {
		return variables.podMax;
	}

	public string function getFollowMenuPlace() output="false" hint="about or menu: where the Follow us on submenu is, or, when it's off, where it goes when it's turned on again." {
		var place = getSettings().followMenu;
		if (place eq "off") {
			place = application.events.getSetting(0, "profilesFollowMenuPlace", "about") eq "menu" ? "menu" : "about";
		}
		return place;
	}

	private void function saveFollowMenuPlace(required string place) output="false" hint="about, menu or off. Off remembers where it was." {
		if (arguments.place eq "off") {
			application.events.setSetting(0, "profilesFollowMenuPlace", getFollowMenuPlace());
		}
		application.events.setSetting(0, "profilesFollowMenu", arguments.place);
	}

	public void function saveFollowMenu(required string place, string label = "") output="false" hint="From Configure Menu: where the Follow us on submenu goes (about, menu or off) and its name (blank for Follow us on). The caller clears the menu cache." {
		saveFollowMenuPlace(listFindNoCase("about,menu,off", arguments.place) ? lCase(arguments.place) : "about");
		application.events.setSetting(0, "profilesFollowLabel", left(trim(arguments.label), 50));
		structDelete(application, "galaxieProfiles");
	}

	/**
	 * @hint For the Integrations window: every network in the owner's order, each with its saved address and a suggestion, and the switches.
	 */
	public struct function getForAdmin() output="false" {
		var out = { "networks": [], "inMenu": javaCast("boolean", getSettings().inMenu), "followNames": javaCast("boolean", getSettings().followNames), "followPod": javaCast("boolean", isFollowPodShown()), "menuIconMax": javaCast("int", variables.menuIconMax), "podMax": javaCast("int", variables.podMax), "followMenu": getSettings().followMenu, "followMenuPlace": getFollowMenuPlace(), "followLabel": getSettings().followLabel, "saved": javaCast("boolean", hasSaved()) };
		var suggestions = getSuggestions();
		var key = "";
		var network = "";
		for (key in listToArray(cleanOrder(application.events.getSetting(0, "profileOrder", "")))) {
			network = networkFor(key);
			arrayAppend(out.networks, {
				"key": key, "label": network.label, "icon": network.icon, "hint": network.hint,
				"url": toString(application.events.getSetting(0, "profileUrl_" & key, "")),
				"suggestion": structKeyExists(suggestions, key) ? suggestions[key].url : "",
				"suggestedBy": structKeyExists(suggestions, key) ? suggestions[key].from : ""
			});
		}
		return out;
	}

	public string function headLinks() output="false" hint="A <link rel=""me""> for each profile, for the page head. Mastodon looks for these to verify a profile's link to the blog." {
		var out = "";
		var profile = "";
		for (profile in getProfiles()) {
			// Only & < > and quotes encoded, so the address reads as it is in the page source (encodeForHtmlAttribute also encodes : and /).
			out &= '<link rel="me" href="' & replaceList(profile.url, "&,<,>,"",'", "&amp;,&lt;,&gt;,&quot;,&##39;") & '" />' & chr(10);
		}
		return out;
	}

	public array function sameAs() output="false" hint="The profiles' addresses, for schema.org sameAs." {
		var out = [];
		var profile = "";
		for (profile in getProfiles()) {
			if (not arrayFindNoCase(out, profile.url)) {
				arrayAppend(out, profile.url);
			}
		}
		return out;
	}

	// ********************************************************************************************
	//	Saving
	// ********************************************************************************************

	/**
	 * @hint Saves every network's address (urls: { key: what was typed }), their order (a list of keys), and the switches (followMenu: true or false, or blank to leave the submenu as it is). Answers { success, message, problems: [{ key, message }], profiles: the saved addresses by key }.
	 */
	public struct function save(required struct urls, required string order, required boolean inMenu, required boolean followNames, required boolean followPod, string followMenu = "") output="false" {
		var result = { "success": true, "message": "Saved.", "problems": [], "profiles": {} };
		var network = "";
		var typed = "";
		var clean = "";
		for (network in variables.networks) {
			typed = structKeyExists(arguments.urls, network.key) ? trim(toString(arguments.urls[network.key])) : "";
			clean = len(typed) ? normalize(network.key, typed) : "";
			if (len(typed) and not len(clean)) {
				arrayAppend(result.problems, { "key": network.key, "message": network.label & ": that doesn't look like a profile's address or name, so it wasn't saved." });
				// Keep what was saved before.
				clean = toString(application.events.getSetting(0, "profileUrl_" & network.key, ""));
			}
			application.events.setSetting(0, "profileUrl_" & network.key, clean);
			result.profiles[network.key] = clean;
		}
		application.events.setSetting(0, "profileOrder", cleanOrder(arguments.order));
		application.events.setSetting(0, "profilesInMenu", arguments.inMenu ? "1" : "0");
		if (isBoolean(arguments.followMenu)) {
			saveFollowMenuPlace(arguments.followMenu ? getFollowMenuPlace() : "off");
		}
		application.events.setSetting(0, "profilesFollowNames", arguments.followNames ? "1" : "0");
		application.events.setSetting(0, "profilesSaved", "1");
		structDelete(application, "galaxieProfiles");
		try {
			setFollowPodShown(arguments.followPod);
		} catch (any podError) {
			arrayAppend(result.problems, { "key": "", "message": "The Follow box couldn't be " & (arguments.followPod ? "shown" : "hidden") & ": " & podError.message });
		}
		// The menu, the sidebar and the home page's head are in the page cache.
		try {
			application.blog.flushGalaxieCache(type = "all");
		} catch (any flushError) {}
		// The phone sidebar panel is kept in memory for 30 minutes (index.cfm, galaxieCache scope application): made again now.
		structDelete(application, "galaxieCache");
		if (arrayLen(result.problems)) {
			result.success = false;
			result.message = "Saved, except: " & arrayToList(arrayMap(result.problems, function (p) { return p.message; }), " ");
		}
		return result;
	}

	/**
	 * @hint Post to social media's follow prompt (2026-12-14, owner: when a network is filled in there, offer "a follow me" link too).
	 * For each of these networks (a list of keys) that has no address in Your profiles and hasn't been asked about: { key, label, icon,
	 * hint, url }, url being the address Post to social media knows (the Facebook Page, the Bluesky handle, the account names its
	 * Test found), or empty. accounts (2026-12-16): { key: the name a Test just found }, used when the saved one isn't there. knownOnly:
	 * leave out the networks whose address isn't known. A Cancel of a window that had no address to offer counts only until there is one.
	 */
	public array function getFollowPrompts(required string keys, struct accounts = {}, boolean knownOnly = false) output="false" {
		var out = [];
		var key = "";
		var network = "";
		var address = "";
		var answered = "";
		for (key in listToArray(lCase(arguments.keys))) {
			network = networkFor(trim(key));
			if (structIsEmpty(network) or len(application.events.getSetting(0, "profileUrl_" & network.key, ""))) {
				continue;
			}
			answered = application.events.getSetting(0, "profilePromptAnswered_" & network.key, "0");
			if (answered eq "1") {
				continue;
			}
			address = autopostAddress(network.key);
			if (not len(address) and structKeyExists(arguments.accounts, network.key) and isSimpleValue(arguments.accounts[network.key])
					and reFind("^@", trim(arguments.accounts[network.key]))) {
				address = normalize(network.key, left(trim(arguments.accounts[network.key]), 200));
			}
			if (not len(address) and (arguments.knownOnly or answered eq "noaddress")) {
				continue;
			}
			arrayAppend(out, { "key": network.key, "label": network.label, "icon": network.icon, "hint": network.hint, "url": address });
		}
		return out;
	}

	/**
	 * @hint The answer to the follow prompt: add (Add) with what was typed, or not (Cancel, or the window closed). Either way that network isn't asked
	 * about again. Add never replaces an address that is there already, and puts the new one after the profiles already filled in.
	 * { success, message, url }.
	 */
	public struct function answerFollowPrompt(required string key, required boolean add, string typed = "", boolean offered = true) output="false" {
		var network = networkFor(lCase(trim(arguments.key)));
		var clean = "";
		var order = "";
		var filled = "";
		var item = "";
		if (structIsEmpty(network)) {
			return { "success": false, "message": "That network isn't one of the site's social accounts.", "url": "" };
		}
		if (not arguments.add) {
			application.events.setSetting(0, "profilePromptAnswered_" & network.key, arguments.offered ? "1" : "noaddress");
			return { "success": true, "message": "", "url": "" };
		}
		if (len(application.events.getSetting(0, "profileUrl_" & network.key, ""))) {
			application.events.setSetting(0, "profilePromptAnswered_" & network.key, "1");
			return { "success": false, "message": "The site's social accounts have a " & network.label & " address already, so it was left as it is.", "url": "" };
		}
		clean = normalize(network.key, trim(arguments.typed));
		if (not len(clean)) {
			return { "success": false, "message": "That doesn't look like a " & network.label & " profile's address or name.", "url": "" };
		}
		application.events.setSetting(0, "profileUrl_" & network.key, clean);
		application.events.setSetting(0, "profilePromptAnswered_" & network.key, "1");
		// After the profiles already filled in, before the empty ones.
		for (item in listToArray(cleanOrder(application.events.getSetting(0, "profileOrder", "")))) {
			if (item eq network.key) {
				continue;
			}
			if (len(application.events.getSetting(0, "profileUrl_" & item, ""))) {
				filled = listAppend(filled, item);
			} else {
				order = listAppend(order, item);
			}
		}
		application.events.setSetting(0, "profileOrder", cleanOrder(listAppend(listAppend(filled, network.key), order)));
		structDelete(application, "galaxieProfiles");
		try {
			application.blog.flushGalaxieCache(type = "all");
		} catch (any flushError) {}
		structDelete(application, "galaxieCache");
		return { "success": true, "message": network.label & " was added to the site's social accounts.", "url": clean };
	}

	private string function autopostAddress(required string key) output="false" {
		var value = "";
		try {
			if (arguments.key eq "facebook") {
				value = trim(application.blog.plugins.getSetting("autopost", "facebook.pageId", ""));
				return reFind("^[0-9]{5,30}$", value) ? "https://www.facebook.com/" & value : "";
			}
			if (arguments.key eq "bluesky") {
				value = reReplace(trim(application.blog.plugins.getSetting("autopost", "bluesky.handle", "")), "^@", "");
				return len(value) ? normalize("bluesky", value) : "";
			}
			value = trim(application.blog.plugins.getSetting("autopost", arguments.key & ".account", ""));
			return reFind("^@", value) ? normalize(arguments.key, value) : "";
		} catch (any cfcatch) {}
		return "";
	}

	public boolean function hasSaved() output="false" hint="Whether the owner has saved this section at least once (kept for older windows)." {
		return application.events.getSetting(0, "profilesSaved", "0") eq "1";
	}

	// ********************************************************************************************
	//	The Follow pod (content template followPod)
	// ********************************************************************************************

	public void function ensurePodTemplate() output="false" hint="Makes sure the Follow pod has its ContentTemplate row, so it can be shown or hidden here and in Themes > Content. Off on a blog that has it for the first time: the owner turns it on. Once per application start; safe to run more than once." {
		var found = 0;
		if (structKeyExists(variables, "podTemplateChecked")) {
			return;
		}
		// Once per start, also when it fails (as Events.ensurePodTemplate: the sidebar calls this on every page).
		variables.podTemplateChecked = true;
		try {
			found = queryExecute("SELECT COUNT(*) AS FoundRows FROM ContentTemplate WHERE ContentTemplateName = :name", { name = { value = "followPod", cfsqltype = "varchar" } }).FoundRows;
			if (val(found) eq 0) {
				application.events.addContentTemplateRow("followPod", "The Follow pod: the blog's profiles on other sites", "includes/templates/sideBar.cfm", "includes/layers/sideBar.cfm", 2);
				queryExecute("UPDATE ContentTemplate SET Active = :no WHERE ContentTemplateName = :name", { no = { value = 0, cfsqltype = "bit" }, name = { value = "followPod", cfsqltype = "varchar" } });
			}
		} catch (any cfcatch) {
			cflog(file="galaxieBlogErrors", type="error", text=(request.galaxieLogSite ?: "") & "Your profiles: the Follow pod template could not be added: #cfcatch.message#");
		}
	}

	public boolean function isFollowPodShown() output="false" {
		ensurePodTemplate();
		try {
			return application.blog.themes.isContentTemplateActive(contentTemplate = "followPod") eq true;
		} catch (any cfcatch) {
			return false;
		}
	}

	public void function setFollowPodShown(required boolean shown) output="false" {
		ensurePodTemplate();
		queryExecute("UPDATE ContentTemplate SET Active = :shown WHERE ContentTemplateName = :name", { shown = { value = arguments.shown ? 1 : 0, cfsqltype = "bit" }, name = { value = "followPod", cfsqltype = "varchar" } });
	}

	// ********************************************************************************************
	//	Addresses
	// ********************************************************************************************

	/**
	 * @hint What was typed, as a full https address, or "" when it isn't one. A full address is kept (http becomes https); a name or handle becomes the network's profile address.
	 */
	public string function normalize(required string key, required string value) output="false" {
		var v = trim(arguments.value);
		var match = [];
		var name = "";
		var host = "";
		v = reReplace(v, "[\s]+", "", "all");
		if (not len(v) or len(v) gt 300 or reFind("[<>""'\\]", v)) {
			return "";
		}
		// The blog's own fediverse account (the Fediverse plugin), typed as its handle: its actor's address. Galaxie has no /@name page.
		if (arguments.key eq "mastodon" and reFindNoCase("^@?[a-z0-9_.-]+@[a-z0-9.-]+$", v)) {
			match = ownFediverse();
			if (len(match.handle) and compareNoCase("@" & reReplace(v, "^@", ""), match.handle) eq 0) {
				return match.url;
			}
		}
		// A full address: kept, as https. A bare host and path (mastodon.social/@you, www.facebook.com/you) too.
		if (reFindNoCase("^https?://", v) or reFindNoCase("^(www\.)?[a-z0-9-]+(\.[a-z0-9-]+)+/", v)) {
			v = reReplaceNoCase(v, "^https?://", "");
			host = lCase(listFirst(v, "/?##"));
			if (not reFind("^[a-z0-9-]+(\.[a-z0-9-]+)+(:[0-9]{1,5})?$", host) or reFind("^(localhost|[0-9.]+)(:|$)", host)) {
				return "";
			}
			return "https://" & host & mid(v, len(host) + 1, len(v));
		}
		name = reReplace(v, "^@", "");
		switch (arguments.key) {
			case "mastodon":
				// @user@server (or user@server): the server's profile page.
				match = reMatchNoCase("^[a-z0-9_.-]+@[a-z0-9-]+(\.[a-z0-9-]+)+$", name);
				return arrayLen(match) ? "https://" & lCase(listLast(name, "@")) & "/@" & listFirst(name, "@") : "";
			case "bluesky":
				if (reFind("^did:plc:[a-z0-9]{10,60}$", name)) {
					return "https://bsky.app/profile/" & name;
				}
				return reFindNoCase("^[a-z0-9-]+(\.[a-z0-9-]+)+$", name) ? "https://bsky.app/profile/" & lCase(name) : "";
			case "facebook":
				return reFindNoCase("^[a-z0-9.]{2,80}$", name) ? "https://www.facebook.com/" & name : "";
			case "x":
				return reFind("^[A-Za-z0-9_]{1,15}$", name) ? "https://x.com/" & name : "";
			case "linkedin":
				if (reFindNoCase("^(in|company|school|showcase)/[a-z0-9_%-]{2,100}/?$", name)) {
					return "https://www.linkedin.com/" & reReplace(name, "/$", "");
				}
				return reFindNoCase("^[a-z0-9_%-]{3,100}$", name) ? "https://www.linkedin.com/in/" & name : "";
			case "github":
				return reFindNoCase("^[a-z0-9](-?[a-z0-9]){0,38}$", name) ? "https://github.com/" & name : "";
			case "youtube":
				return reFindNoCase("^[a-z0-9._-]{3,100}$", name) ? "https://www.youtube.com/@" & name : "";
			case "instagram":
				return reFindNoCase("^[a-z0-9._]{1,30}$", name) ? "https://www.instagram.com/" & name : "";
			case "threads":
				return reFindNoCase("^[a-z0-9._]{1,30}$", name) ? "https://www.threads.net/@" & name : "";
			case "tiktok":
				return reFindNoCase("^[a-z0-9._]{2,24}$", name) ? "https://www.tiktok.com/@" & name : "";
			case "pinterest":
				return reFindNoCase("^[a-z0-9_]{3,30}$", name) ? "https://www.pinterest.com/" & name : "";
			case "reddit":
				if (reFindNoCase("^/?r/[a-z0-9_]{2,21}$", name)) {
					return "https://www.reddit.com/r/" & listLast(name, "/");
				}
				name = reReplaceNoCase(name, "^/?u(ser)?/", "");
				return reFindNoCase("^[a-z0-9_-]{3,20}$", name) ? "https://www.reddit.com/user/" & name : "";
			case "twitch":
				return reFindNoCase("^[a-z0-9_]{3,25}$", name) ? "https://www.twitch.tv/" & lCase(name) : "";
			case "nextdoor":
				// pages/name or profile/id, or a page's name: its business page.
				name = reReplace(name, "^/|/$", "", "all");
				if (reFindNoCase("^(pages|profile|p)/[a-z0-9_-]{2,100}$", name)) {
					return "https://nextdoor.com/" & name & "/";
				}
				return reFindNoCase("^[a-z0-9_-]{2,100}$", name) ? "https://nextdoor.com/pages/" & lCase(name) & "/" : "";
			case "discord":
				return reFind("^[A-Za-z0-9-]{2,40}$", name) ? "https://discord.gg/" & name : "";
		}
		return "";
	}

	// ********************************************************************************************
	//	Suggestions
	// ********************************************************************************************

	/**
	 * @hint What the blog's own settings know, by network key: { url, from }. Only for networks that have no saved address. Never a person's
	 * own links from their user profile: those show in the bio (owner, 2026-12-17).
	 */
	public struct function getSuggestions() output="false" {
		var out = {};
		var fedi = {};
		var account = "";
		var value = "";
		var suggest = function (required string key, required string url, required string from) {
			if (len(arguments.url) and not structKeyExists(out, arguments.key) and not len(application.events.getSetting(0, "profileUrl_" & arguments.key, ""))) {
				out[arguments.key] = { "url": arguments.url, "from": arguments.from };
			}
		};
		// The blog's own fediverse account.
		fedi = ownFediverse();
		if (len(fedi.url)) {
			suggest("mastodon", fedi.url, "The blog's own fediverse account, " & fedi.handle & ". A browser that opens it gets the blog's home page");
		}
		// The Facebook Page Post to social media posts to. Its other networks are offered by its own window (getFollowPrompts).
		try {
			if (application.blog.plugins.isPluginName("autopost")) {
				value = trim(application.blog.plugins.getSetting("autopost", "facebook.pageId", ""));
				if (reFind("^[0-9]{5,30}$", value)) {
					account = trim(application.blog.plugins.getSetting("autopost", "facebook.account", ""));
					suggest("facebook", "https://www.facebook.com/" & value, "The Facebook Page" & (len(account) ? ", " & account & "," : "") & " that Post to social media posts to");
				}
			}
		} catch (any autopostError) {}
		// The X name for the share buttons (Blog Options, Sharing).
		try {
			value = application.blog.sharing.getXHandle();
			if (len(value)) {
				suggest("x", "https://x.com/" & value, "The X name in Blog Options, Sharing");
			}
		} catch (any sharingError) {}
		return out;
	}

	private struct function ownFediverse() output="false" hint="{ handle, url } of the blog's own fediverse account, when the Fediverse plugin is on; empty strings otherwise." {
		var out = { "handle": "", "url": "" };
		var user = "";
		var domain = "";
		try {
			if (application.blog.plugins.isPluginName("fediverse") and application.blog.plugins.isEnabled("fediverse")) {
				user = trim(application.blog.plugins.getSetting("fediverse", "username", ""));
				domain = lCase(trim(application.blog.plugins.getSetting("fediverse", "domain", "")));
				if (not len(user)) {
					user = "blog";
				}
				if (not len(domain)) {
					domain = lCase(application.blog.plugins.hostOf(application.blogHostUrl));
				}
				out.handle = "@" & user & "@" & domain;
				out.url = application.blog.plugins.routeUrl("/fediverse/actor");
			}
		} catch (any fediError) {
			out = { "handle": "", "url": "" };
		}
		return out;
	}

	public struct function getOwnFediverse() output="false" {
		return ownFediverse();
	}

	// ********************************************************************************************
	//	Helpers
	// ********************************************************************************************

	private struct function networkFor(required string key) output="false" {
		var network = "";
		for (network in variables.networks) {
			if (network.key eq arguments.key) {
				return network;
			}
		}
		return {};
	}

	private string function cleanOrder(required string order) output="false" hint="The keys in the order given, unknown ones dropped, and every network not in it added at the end in Galaxie's order." {
		var out = "";
		var item = "";
		var network = "";
		var known = "";
		for (network in variables.networks) {
			known = listAppend(known, network.key);
		}
		for (item in listToArray(arguments.order)) {
			item = lCase(trim(item));
			if (listFind(known, item) and not listFind(out, item)) {
				out = listAppend(out, item);
			}
		}
		for (item in listToArray(known)) {
			if (not listFind(out, item)) {
				out = listAppend(out, item);
			}
		}
		return out;
	}

}
