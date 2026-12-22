/*
	Sharing (2026-11-23, owner: "social media sharing with Facebook, LinkedIn, X and Instagram, along with any other suggestions").

	Share buttons under a post (and on pages, when chosen), drawn by includes/templates/content/shareButtons.cfm and
	assets/js/galaxieShare.js. Plain links to each network's own share page: no outside script, no tracking, nothing loaded until
	someone clicks. It replaces AddThis, which shut down in 2023 (its two Blog Options fields are left alone).

	Instagram and Mastodon have no share page for a link, so their buttons work in the browser (galaxieShare.js):
	- Instagram: on a phone, the phone's own share sheet (Instagram is in it); on a computer, the link is copied.
	- Mastodon: asks once for the reader's server (eg. mastodon.social), remembers it in their browser, and opens its share page.
	"Share..." (the phone's share sheet) shows only where the browser has one.

	Settings (Blog Options, Sharing), kept in BlogEventSetting like Live Updates and read once into application.galaxieShare:
	on (posts), on pages too, the buttons and their order, and the blog's X user name (for "via @name" and twitter:site).
	Reached as application.blog.sharing.
*/
component displayName="Sharing" output="false" hint="Share buttons (2026-11-23): settings and the links for each network. Reached as application.blog.sharing." {

	// Every button Galaxie knows, in the order they show. key: setting name; label: the button's words; icon: Font Awesome 6 classes.
	variables.networks = [
		{ key: "facebook", label: "Facebook", icon: "fa-brands fa-facebook-f" },
		{ key: "linkedin", label: "LinkedIn", icon: "fa-brands fa-linkedin-in" },
		{ key: "x", label: "X", icon: "fa-brands fa-x-twitter" },
		{ key: "instagram", label: "Instagram", icon: "fa-brands fa-instagram" },
		{ key: "bluesky", label: "Bluesky", icon: "fa-brands fa-bluesky" },
		{ key: "threads", label: "Threads", icon: "fa-brands fa-threads" },
		{ key: "mastodon", label: "Mastodon", icon: "fa-brands fa-mastodon" },
		{ key: "reddit", label: "Reddit", icon: "fa-brands fa-reddit-alien" },
		{ key: "pinterest", label: "Pinterest", icon: "fa-brands fa-pinterest-p" },
		{ key: "whatsapp", label: "WhatsApp", icon: "fa-brands fa-whatsapp" },
		{ key: "email", label: "Email", icon: "fa-solid fa-envelope" },
		{ key: "copy", label: "Copy link", icon: "fa-solid fa-link" },
		{ key: "native", label: "More", icon: "fa-solid fa-share-nodes" }
	];
	variables.defaultNetworks = "facebook,linkedin,x,instagram,bluesky,threads,email,copy,native";

	public any function init() output="false" {
		return this;
	}

	/**
	 * @hint { posts, pages, networks (comma list), xHandle }. Read once and kept until Blog Options saves.
	 */
	public struct function getSettings() output="false" {
		var settings = {};
		if (structKeyExists(application, "galaxieShare")) {
			return application.galaxieShare;
		}
		settings = { posts: true, pages: false, networks: variables.defaultNetworks, xHandle: "" };
		try {
			settings.posts = application.events.getSetting(0, "sharePosts", "1") neq "0";
			settings.pages = application.events.getSetting(0, "sharePages", "0") eq "1";
			settings.networks = cleanNetworks(application.events.getSetting(0, "shareNetworks", variables.defaultNetworks));
			settings.xHandle = cleanHandle(application.events.getSetting(0, "shareXHandle", ""));
		} catch (any readError) {}
		application.galaxieShare = settings;
		return settings;
	}

	public void function saveSettings(required boolean posts, required boolean pages, required string networks, required string xHandle) output="false" {
		application.events.setSetting(0, "sharePosts", arguments.posts ? "1" : "0");
		application.events.setSetting(0, "sharePages", arguments.pages ? "1" : "0");
		application.events.setSetting(0, "shareNetworks", cleanNetworks(arguments.networks));
		application.events.setSetting(0, "shareXHandle", cleanHandle(arguments.xHandle));
		structDelete(application, "galaxieShare");
	}

	/**
	 * @hint Every button Galaxie knows (for Blog Options), each with whether it is on.
	 */
	public array function getNetworkChoices() output="false" {
		var on = getSettings().networks;
		var out = [];
		var network = "";
		for (network in variables.networks) {
			arrayAppend(out, { key: network.key, label: network.label, icon: network.icon, on: listFindNoCase(on, network.key) gt 0 });
		}
		return out;
	}

	/**
	 * @hint Whether share buttons go on this post or page.
	 */
	public boolean function showOn(required boolean isPage) output="false" {
		var settings = getSettings();
		return len(settings.networks) and (arguments.isPage ? settings.pages : settings.posts);
	}

	/**
	 * @hint The buttons for one post: [{ key, label, icon, href, title }]. href is empty for the ones galaxieShare.js handles.
	 */
	public array function getButtons(required string postUrl, required string title, string description = "") output="false" {
		var settings = getSettings();
		var u = enc(arguments.postUrl);
		var t = enc(arguments.title);
		var tu = enc(arguments.title & " " & arguments.postUrl);
		var out = [];
		var network = "";
		var href = "";
		for (network in variables.networks) {
			if (not listFindNoCase(settings.networks, network.key)) {
				continue;
			}
			switch (network.key) {
				case "facebook": href = "https://www.facebook.com/sharer/sharer.php?u=" & u; break;
				case "linkedin": href = "https://www.linkedin.com/sharing/share-offsite/?url=" & u; break;
				case "x": href = "https://x.com/intent/tweet?url=" & u & "&text=" & t & (len(settings.xHandle) ? "&via=" & enc(settings.xHandle) : ""); break;
				case "bluesky": href = "https://bsky.app/intent/compose?text=" & tu; break;
				case "threads": href = "https://www.threads.net/intent/post?text=" & tu; break;
				case "reddit": href = "https://www.reddit.com/submit?url=" & u & "&title=" & t; break;
				case "pinterest": href = "https://www.pinterest.com/pin/create/button/?url=" & u & "&description=" & t; break;
				case "whatsapp": href = "https://wa.me/?text=" & tu; break;
				case "email": href = "mailto:?subject=" & t & "&body=" & enc((len(arguments.description) ? arguments.description & chr(10) & chr(10) : "") & arguments.postUrl); break;
				default: href = "";
			}
			arrayAppend(out, {
				key: network.key,
				label: network.label,
				icon: network.icon,
				href: href,
				title: network.key eq "copy" ? application.blog.t("share.copyLink") : (network.key eq "native" ? application.blog.t("share.moreWays") : (network.key eq "email" ? application.blog.t("share.byEmail") : application.blog.t("share.on", { network: network.label })))
			});
		}
		return out;
	}

	public string function getXHandle() output="false" {
		return getSettings().xHandle;
	}

	private string function enc(required string text) output="false" hint="Encoded for an address, with spaces as %20 on both engines: Adobe ColdFusion writes +, which an email program shows as a plus." {
		return replace(encodeForUrl(arguments.text), "+", "%20", "all");
	}

	private string function cleanNetworks(required string networks) output="false" {
		var out = "";
		var item = "";
		var known = "";
		var network = "";
		for (network in variables.networks) {
			known = listAppend(known, network.key);
		}
		for (item in listToArray(arguments.networks)) {
			if (listFindNoCase(known, trim(item)) and not listFindNoCase(out, trim(item))) {
				out = listAppend(out, lCase(trim(item)));
			}
		}
		return out;
	}

	private string function cleanHandle(required string handle) output="false" hint="An X user name without the @: letters, digits and underscores, at most 15." {
		var clean = reReplace(trim(arguments.handle), "^@", "");
		return reFind("^[A-Za-z0-9_]{1,15}$", clean) ? clean : "";
	}

}
