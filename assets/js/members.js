/*
	Galaxie Blog member accounts on the site (2026-10-15).

	Visitors sign in with a one-time link emailed to them - there are no passwords. This script is downloaded only when the
	blog's owner has turned member accounts on (Blog Options > Member Accounts): see galaxieLoader.members in
	includes/templates/head.cfm and the call in includes/templates/tailEndScripts.cfm. Pages are cached, so nothing about the
	visitor is in the page itself: on each page this asks the server who is signed in (ProxyController.cfc's memberStatus) and
	adds "Sign in" or the member's name to the menu.

	The emailed link brings the visitor back to the page they were on with ?memberSignIn=<token>. The token is only used when
	they click Sign in on that page (a POST), so a mail scanner that opens links can't use it up. The server checks
	everything (models/Members.cfc); nothing here is relied on for safety.
*/
var galaxieMembers = (function($) {

	var proxyUrl = "";
	var baseUrl = "";
	var blogTitle = "";
	var state = { enabled: false, signedIn: false, member: {}, csrf: "", accounts: [] };
	var statusRequest = null;

	// Layout only. Colors and fonts come from the Kendo theme's classes.
	function addStyles() {
		if ($("#galaxieMemberStyles").length) { return; }
		$("head").append($('<style id="galaxieMemberStyles"></style>').text(
			".galaxieMemberForm .galaxieMemberField { margin: 0 0 1em 0; }" +
			".galaxieMemberForm .galaxieMemberField > label { display: block; margin-bottom: 0.3em; }" +
			".galaxieMemberForm .k-textbox, .galaxieMemberForm .k-dropdown { width: 100%; box-sizing: border-box; }" +
			".galaxieMemberHp { position: absolute; left: -10000px; top: auto; width: 1px; height: 1px; overflow: hidden; }" +
			// The signed-in member in the menu (2026-10-17): a small circle with their initials, colored by the Kendo theme's own
			// selected color (k-state-selected) so it suits every theme. Their picture will go in the same circle.
			".galaxieMemberAvatar { display: inline-flex; align-items: center; justify-content: center; width: 2em; height: 2em; border-radius: 50%; overflow: hidden; font-size: 0.8em; font-weight: bold; line-height: 1; vertical-align: middle; letter-spacing: 0.02em; }" +
			".galaxieMemberAvatar img { width: 100%; height: 100%; object-fit: cover; }" +
			// A picture gets a thin white ring with a faint dark edge (owner, 2026-10-25), so it stands out on light and dark headers.
			".galaxieMemberAvatarPicture { box-shadow: 0 0 0 1.5px rgba(255,255,255,.95), 0 0 0 2.5px rgba(0,0,0,.25); }" +
			".galaxieMemberAvatarLarge { width: 3.5em; height: 3.5em; font-size: 1.1em; }" +
			".galaxieMemberPictureRow { display: flex; align-items: center; gap: 0.6em; flex-wrap: wrap; }" +
			".galaxieMemberMessage { margin: 0 0 1em 0; }" +
			".galaxieMemberButtons .k-button { margin: 0 0.5em 0.5em 0; }" +
			// Hints read like normal text (the owner's admin look), not Kendo's small hint font.
			".galaxieMemberForm .k-form-hint { display: block; font-size: inherit; margin: 0 0 0.3em 0; }" +
			// The sections are blocks, white and gray in turn (galaxieBlocks in blogContentCss.cfm, 2026-10-22), with a line between the items.
			".galaxieMemberSection h4 { margin: 0; }" +
			".galaxieMemberItem { padding: 0.4em 0; }" +
			".galaxieMemberItem + .galaxieMemberItem { border-top: 1px solid rgba(128,128,128,0.4); padding-top: 0.6em; }" +
			".galaxieMemberFacts { margin-top: 0.2em; }" +
			".galaxieMemberItem .galaxieMemberButtons { margin-top: 0.5em; }" +
			".galaxieMemberFollowed { margin-top: 0.3em; }" +
			".galaxieMemberLink { background: none; border: 0; padding: 0; font: inherit; color: inherit; text-decoration: underline; cursor: pointer; }" +
			// Continue with Google (etc., 2026-11-15). Google's own look for its button (white, gray edge, its G), which its rules ask for.
			".galaxieMemberAccounts { margin: 0 0 1em 0; }" +
			".galaxieMemberAccount { display: flex; align-items: center; justify-content: center; gap: 10px; width: 100%; box-sizing: border-box; min-height: 40px; margin: 0 0 0.6em 0; padding: 0 12px; text-decoration: none; }" +
			".galaxieMemberAccountGoogle { background: #fff; color: #1f1f1f; border: 1px solid #747775; border-radius: 4px; font-family: Roboto, Arial, sans-serif; font-size: inherit; font-weight: 500; }" +
			".galaxieMemberAccountGoogle:hover, .galaxieMemberAccountGoogle:focus { background: #f8f9fa; color: #1f1f1f; text-decoration: none; }" +
			".galaxieMemberAccountGoogle svg { width: 18px; height: 18px; flex: 0 0 18px; }" +
			// Microsoft's and GitHub's own looks for their buttons (2026-11-15): Microsoft white with its four squares, GitHub dark with its mark.
			".galaxieMemberAccountMicrosoft { background: #fff; color: #5e5e5e; border: 1px solid #8c8c8c; border-radius: 0; font-family: 'Segoe UI', Arial, sans-serif; font-size: inherit; font-weight: 600; }" +
			".galaxieMemberAccountMicrosoft:hover, .galaxieMemberAccountMicrosoft:focus { background: #f3f3f3; color: #5e5e5e; text-decoration: none; }" +
			".galaxieMemberAccountGithub { background: #24292f; color: #fff; border: 1px solid #24292f; border-radius: 6px; font-family: -apple-system, 'Segoe UI', Arial, sans-serif; font-size: inherit; font-weight: 600; }" +
			".galaxieMemberAccountGithub:hover, .galaxieMemberAccountGithub:focus { background: #32383f; color: #fff; text-decoration: none; }" +
			".galaxieMemberAccountMicrosoft svg, .galaxieMemberAccountGithub svg { width: 18px; height: 18px; flex: 0 0 18px; }" +
			".galaxieMemberOr { display: flex; align-items: center; gap: 0.8em; margin: 0 0 1em 0; opacity: 0.8; }" +
			".galaxieMemberOr:before, .galaxieMemberOr:after { content: ''; flex: 1; border-top: 1px solid rgba(128,128,128,0.5); }"
		));
	}

	function post(method, data) {
		return $.ajax({ type: "post", url: proxyUrl + "/Members.cfc?method=" + method, data: data || {}, dataType: "json", cache: false });
	}

	// Asks first (owner 11-02). galaxieConfirm is in blogJsContent.cfm; a Kendo window of our own if it isn't there.
	function galaxieMembersAsk(title, message, onYes) {
		if (typeof window.galaxieConfirm === "function") { window.galaxieConfirm(title, message, onYes); }
		else {
			// Public pages don't load galaxieConfirm: a small Kendo window like the rest of My account (owner 11-15), not the browser's box.
			var yes = $('<button type="button" class="k-button k-primary"></button>').text(tx("js.buttonYes", {}, "Yes"));
			var no = $('<button type="button" class="k-button"></button>').text(tx("js.buttonNo", {}, "No"));
			var ask = openWindow(title, $("<div></div>").append($("<p></p>").text(message)).append($('<div class="galaxieMemberButtons"></div>').append(yes, no)), 420);
			yes.on("click", function() { ask.close(); onYes(); });
			no.on("click", function() { ask.close(); });
			yes.trigger("focus");
		}
	}
	function esc(text) { return $("<div/>").text(text == null ? "" : String(text)).html(); }

	function openWindow(title, content, width) {
		var box = $("<div></div>").addClass("galaxieMemberForm").append(content).appendTo("body");
		var dialog = box.kendoWindow({
			title: title, modal: true, visible: false, resizable: false,
			width: Math.min(width || 520, $(window).width() - 30),
			maxHeight: Math.round($(window).height() * 0.85),
			close: function() { this.destroy(); }
		}).data("kendoWindow");
		dialog.center().open();
		return dialog;
	}

	// The current page without a sign-in token (the link comes back to the page the visitor asked from).
	function currentPage() {
		return window.location.href.split("#")[0].replace(/([?&])memberSignIn=[^&]*&?/, "$1").replace(/[?&]$/, "");
	}

	// ---------------------------------------------------------------------------------------------------------- menu

	// The page's words (window.galaxieT, lang/<code>/public.json), with the English kept here for a page without them. A text that
	// depends on a count is { one, other }.
	function tx(key, values, english) {
		values = values || {};
		if (window.galaxieT && window.galaxieText && window.galaxieText[key] != null) { return window.galaxieT(key, values); }
		if (typeof english === "object") { english = values.count === 1 ? english.one : english.other; }
		return String(english).replace(/\{(\w+)\}/g, function(all, name) { return values[name] != null ? values[name] : all; });
	}
	// The same, ready to put in HTML or an attribute.
	function txh(key, values, english) { return $("<div></div>").text(tx(key, values, english)).html().replace(/"/g, "&quot;"); }
	// The page's language, or empty on an English page, where dates and times are written as they always were.
	function pageLanguage() {
		var code = document.documentElement.lang || "en";
		return /^en(-|$)/i.test(code) ? "" : code;
	}
	// A yyyy-mm-dd date in the page's language: Dec 19, 2026, or December 19, 2026 with full.
	function dayText(value, full) {
		var d = /^(\d{4})-(\d{2})-(\d{2})/.exec(value || "");
		if (!d) { return ""; }
		if (pageLanguage()) { return new Date(+d[1], d[2] - 1, +d[3]).toLocaleDateString(pageLanguage(), { day: "numeric", month: full ? "long" : "short", year: "numeric" }); }
		var months = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"];
		var month = months[parseInt(d[2], 10) - 1];
		return (full ? month : month.substring(0, 3)) + " " + parseInt(d[3], 10) + ", " + d[1];
	}

	function menuText() {
		if (!state.signedIn) { return tx("js.signIn", {}, "Sign in"); }
		return state.member.name ? state.member.name : tx("js.myAccount", {}, "My account");
	}

	// The member's initials for the menu circle: the first letters of the first and last words of their name ("Jane Smith" is
	// JS), or the first letter of their email address when they haven't given a name.
	function initials() {
		var words = $.trim(state.member.name || "").split(/\s+/).filter(function(word) { return word.length; });
		if (words.length > 1) { return (words[0].charAt(0) + words[words.length - 1].charAt(0)).toUpperCase(); }
		if (words.length === 1) { return words[0].charAt(0).toUpperCase(); }
		return (state.member.email || "").charAt(0).toUpperCase();
	}

	// Fills a round picture: the member's own picture (2026-10-17) when they've uploaded one, else (2026-10-25) the profile picture
	// of an author or administrator with their email, otherwise their initials.
	function avatarPicture() { return state.member.picture || state.member.profilePicture || ""; }
	function fillAvatar(circle) {
		circle.empty();
		if (avatarPicture()) {
			circle.removeClass("k-state-selected").addClass("galaxieMemberAvatarPicture").append($('<img alt="">').attr("src", avatarPicture()));
		} else {
			circle.removeClass("galaxieMemberAvatarPicture").addClass("k-state-selected").text(initials());
		}
		return circle;
	}

	// Adds "Sign in" / the member's name to both menus (the one under the title and the one fixed to the top when scrolling).
	// Where the words would make the menu wrap to a second line (phones, or a long name), a person icon is shown instead,
	// with the words as its label and tooltip.
	function updateMenus() {
		$("#topMenu, #fixedNavMenu").each(function() {
			var menuElement = $(this);
			var menu = menuElement.data("kendoMenu");
			var item = menuElement.find("> li.galaxieMemberMenuItem");
			if (!item.length) {
				var markup = '<span class="galaxieMemberMenuText"></span>';
				var before = menuElement.find("> li.siteSearchButton");
				if (menu && before.length) {
					menu.insertBefore({ text: markup, encoded: false, cssClass: "galaxieMemberMenuItem" }, before);
				} else if (menu) {
					menu.append({ text: markup, encoded: false, cssClass: "galaxieMemberMenuItem" });
				} else {
					menuElement.append($('<li class="galaxieMemberMenuItem"></li>').html(markup));
				}
				item = menuElement.find("> li.galaxieMemberMenuItem");
			}
			item.find(".galaxieMemberMenuText").text(menuText()).removeClass("galaxieMemberMenuIcon").removeAttr("aria-label title role");
			// Signed in (owner, 2026-10-17): a small round picture instead of the name, like most sites - their initials for now.
			if (state.signedIn && (avatarPicture() || initials())) {
				item.find(".galaxieMemberMenuText").empty().addClass("galaxieMemberMenuIcon")
					.attr({ "aria-label": menuText(), title: menuText(), role: "img" })
					.append(fillAvatar($('<span class="galaxieMemberAvatar" aria-hidden="true"></span>')));
			}
		});
		if (state.signedIn && (avatarPicture() || initials())) { return; }
		// The menu fixed to the top is hidden until the page scrolls, so the menu under the title decides for both.
		var measured = $("#topMenu:visible");
		if (!measured.length) { measured = $("#fixedNavMenu:visible"); }
		if (measured.length && menuWraps(measured)) {
			$("#topMenu, #fixedNavMenu").find("> li.galaxieMemberMenuItem .galaxieMemberMenuText").each(function() {
				$(this).empty().addClass("galaxieMemberMenuIcon")
					.attr({ "aria-label": menuText(), title: menuText(), role: "img" })
					.append('<span class="k-icon k-i-user" aria-hidden="true"></span>');
			});
		}
	}

	// True when the menu's items no longer fit on one line (an item starts lower than the first one).
	function menuWraps(menuElement) {
		var items = menuElement.children("li:visible");
		if (items.length < 2) { return false; }
		var top = items.first()[0].getBoundingClientRect().top;
		var wraps = false;
		items.each(function() { if (this.getBoundingClientRect().top > top + 4) { wraps = true; return false; } });
		return wraps;
	}

	// The phone turned, or the window changed size: the words may fit now (or no longer).
	var resizeTimer = null;
	$(window).on("resize orientationchange", function() {
		clearTimeout(resizeTimer);
		resizeTimer = setTimeout(function() { if (state.enabled) { updateMenus(); } }, 250);
	});

	$(document).on("click", ".galaxieMemberMenuItem", function(e) {
		e.preventDefault();
		if (state.signedIn) { openAccount(); } else { openSignIn(); }
	});

	// ------------------------------------------------------------------------------------------------------- sign in

	// Google's G, as its sign-in button rules ask for.
	var googleLogo = '<svg viewBox="0 0 48 48" aria-hidden="true" focusable="false"><path fill="#EA4335" d="M24 9.5c3.54 0 6.71 1.22 9.21 3.6l6.85-6.85C35.9 2.38 30.47 0 24 0 14.62 0 6.51 5.38 2.56 13.22l7.98 6.19C12.43 13.72 17.74 9.5 24 9.5z"/><path fill="#4285F4" d="M46.98 24.55c0-1.57-.15-3.09-.38-4.55H24v9.02h12.94c-.58 2.96-2.26 5.48-4.78 7.18l7.73 6c4.51-4.18 7.09-10.36 7.09-17.65z"/><path fill="#FBBC05" d="M10.53 28.59c-.48-1.45-.76-2.99-.76-4.59s.27-3.14.76-4.59l-7.98-6.19C.92 16.46 0 20.12 0 24c0 3.88.92 7.54 2.56 10.78l7.97-6.19z"/><path fill="#34A853" d="M24 48c6.48 0 11.93-2.13 15.89-5.81l-7.73-6c-2.15 1.45-4.92 2.3-8.16 2.3-6.26 0-11.57-4.22-13.47-9.91l-7.98 6.19C6.51 42.62 14.62 48 24 48z"/></svg>';

	// Microsoft's four squares and GitHub's mark, as their sign-in button rules ask for.
	var microsoftLogo = '<svg viewBox="0 0 21 21" aria-hidden="true" focusable="false"><rect x="1" y="1" width="9" height="9" fill="#f25022"/><rect x="11" y="1" width="9" height="9" fill="#7fba00"/><rect x="1" y="11" width="9" height="9" fill="#00a4ef"/><rect x="11" y="11" width="9" height="9" fill="#ffb900"/></svg>';
	var githubLogo = '<svg viewBox="0 0 16 16" aria-hidden="true" focusable="false"><path fill="#fff" d="M8 0C3.58 0 0 3.58 0 8c0 3.54 2.29 6.53 5.47 7.59.4.07.55-.17.55-.38 0-.19-.01-.82-.01-1.49-2.01.37-2.53-.49-2.69-.94-.09-.23-.48-.94-.82-1.13-.28-.15-.68-.52-.01-.53.63-.01 1.08.58 1.23.82.72 1.21 1.87.87 2.33.66.07-.52.28-.87.51-1.07-1.78-.2-3.64-.89-3.64-3.95 0-.87.31-1.59.82-2.15-.08-.2-.36-1.02.08-2.12 0 0 .67-.21 2.2.82.64-.18 1.32-.27 2-.27.68 0 1.36.09 2 .27 1.53-1.04 2.2-.82 2.2-.82.44 1.1.16 1.92.08 2.12.51.56.82 1.27.82 2.15 0 3.07-1.87 3.75-3.65 3.95.29.25.54.73.54 1.48 0 1.07-.01 1.93-.01 2.2 0 .21.15.46.55.38A8.01 8.01 0 0 0 16 8c0-4.42-3.58-8-8-8z"/></svg>';

	// Continue with Google (and the other services the blog owner turned on), above the email field (2026-11-15). Each one leaves
	// the page for the service's own sign-in and comes back to this page signed in (signin/<service>/, MemberSignIn.cfc).
	function accountButtons() {
		if (!state.accounts || !state.accounts.length) { return null; }
		var box = $('<div class="galaxieMemberAccounts"></div>');
		$.each(state.accounts, function(i, account) {
			var button = $('<a class="galaxieMemberAccount"></a>').attr("href", account.startUrl);
			if (account.id === "google") { button.addClass("galaxieMemberAccountGoogle").html(googleLogo); }
			else if (account.id === "microsoft") { button.addClass("galaxieMemberAccountMicrosoft").html(microsoftLogo); }
			else if (account.id === "github") { button.addClass("galaxieMemberAccountGithub").html(githubLogo); }
			else { button.addClass("k-button"); }
			button.append($("<span></span>").text(tx("signin.continueWith", { provider: account.label }, "Continue with {provider}")));
			button.on("click", function(e) {
				e.preventDefault();
				var remember = box.find(".galaxieMemberAccountRemember").is(":checked");
				window.location.href = account.startUrl + "&returnUrl=" + encodeURIComponent(currentPage()) + (remember ? "&remember=1" : "");
			});
			box.append(button);
		});
		box.append('<div class="galaxieMemberField"><label><input type="checkbox" class="k-checkbox galaxieMemberAccountRemember" checked> ' + txh("signin.keepSignedIn", {}, "Keep me signed in on this device") + '</label></div>');
		box.append('<div class="galaxieMemberOr">' + txh("signin.or", {}, "or") + '</div>');
		return box;
	}

	// Passkeys (2026-11-19, members-only step 9): fingerprint, face or phone unlock. The server (Passkeys.cfc) checks everything;
	// here the browser's bytes go to and from base64url. Shown only where the browser can do it.
	function passkeysSupported() {
		return !!(window.PublicKeyCredential && navigator.credentials && navigator.credentials.create);
	}
	function fromB64url(value) {
		var s = String(value).replace(/-/g, "+").replace(/_/g, "/");
		while (s.length % 4) { s += "="; }
		var bin = atob(s), bytes = new Uint8Array(bin.length);
		for (var i = 0; i < bin.length; i++) { bytes[i] = bin.charCodeAt(i); }
		return bytes.buffer;
	}
	function toB64url(buffer) {
		var bytes = new Uint8Array(buffer), bin = "";
		for (var i = 0; i < bytes.length; i++) { bin += String.fromCharCode(bytes[i]); }
		return btoa(bin).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
	}
	function passkeyProblem(error) {
		if (error && error.name === "NotAllowedError") { return tx("signin.passkeyNotUsed", {}, "The passkey wasn't used (it was cancelled, or took too long)."); }
		if (error && error.name === "InvalidStateError") { return tx("signin.passkeyAlready", {}, "This device already has a passkey for your account."); }
		return tx("signin.passkeyFailed", {}, "The passkey didn't work on this device. You can still sign in with an emailed link.");
	}
	function signInWithPasskey(content) {
		var message = content.find(".galaxieMemberMessage");
		post("memberPasskeyOptions", { purpose: "signin" }).done(function(response) {
			if (!response || !response.success) { message.text((response && response.message) || tx("signin.passkeyUnavailable", {}, "Passkeys can't be used right now.")); return; }
			var o = response.options;
			navigator.credentials.get({ publicKey: { challenge: fromB64url(o.challenge), rpId: o.rpId, timeout: o.timeout, userVerification: "preferred" } })
				.then(function(cred) {
					var remember = content.find(".galaxieMemberAccountRemember");
					return post("memberPasskeySignIn", { remember: remember.length ? remember.is(":checked") : true, credential: JSON.stringify({
						id: cred.id, clientDataJSON: toB64url(cred.response.clientDataJSON), authenticatorData: toB64url(cred.response.authenticatorData), signature: toB64url(cred.response.signature)
					}) });
				})
				.then(function(result) {
					if (result && result.success) { window.location.reload(); }
					else { message.text((result && result.message) || tx("signin.passkeyNotAccepted", {}, "That passkey couldn't sign you in.")); }
				}, function(error) { message.text(passkeyProblem(error)); });
		}).fail(function() { message.text(tx("member.somethingWrong", {}, "Something went wrong. Please try again.")); });
	}
	function addPasskey(content, dialog) {
		var hint = content.find(".galaxieMemberPasskeyHint");
		post("memberPasskeyOptions", { purpose: "register", csrf: state.csrf }).done(function(response) {
			if (!response || !response.success) { hint.text((response && response.message) || tx("signin.again", {}, "Please sign in again.")); return; }
			var o = response.options;
			navigator.credentials.create({ publicKey: {
				challenge: fromB64url(o.challenge), rp: o.rp,
				user: { id: fromB64url(o.user.id), name: o.user.name, displayName: o.user.displayName },
				pubKeyCredParams: [ { type: "public-key", alg: -7 }, { type: "public-key", alg: -257 } ],
				authenticatorSelection: { residentKey: "required", requireResidentKey: true, userVerification: "preferred" },
				excludeCredentials: $.map(o.excludeCredentials || [], function(id) { return { type: "public-key", id: fromB64url(id) }; }),
				timeout: o.timeout, attestation: "none"
			} }).then(function(cred) {
				var r = cred.response;
				if (!r.getPublicKey || !r.getAuthenticatorData || !r.getPublicKeyAlgorithm) { hint.text(tx("account.passkeyOldBrowser", {}, "This browser is too old to add a passkey here. Please update it.")); return; }
				return post("memberPasskeyRegister", { csrf: state.csrf, credential: JSON.stringify({
					id: cred.id, clientDataJSON: toB64url(r.clientDataJSON), authenticatorData: toB64url(r.getAuthenticatorData()),
					publicKey: toB64url(r.getPublicKey()), publicKeyAlgorithm: r.getPublicKeyAlgorithm()
				}) }).then(function(result) {
					if (result && result.success) { loadAccount(content, dialog); }
					else { hint.text((result && result.message) || tx("account.passkeyNotAdded", {}, "The passkey couldn't be added.")); }
				});
			}, function(error) { hint.text(passkeyProblem(error)); });
		});
	}

	function openSignIn(message, email) {
		var content = $(
			'<form novalidate>' +
				'<p class="galaxieMemberMessage"></p>' +
				'<div class="galaxieMemberField"><label for="galaxieMemberEmail">' + txh("signin.emailLabel", {}, "Your email address") + '</label>' +
				'<input type="email" id="galaxieMemberEmail" class="k-textbox" maxlength="255" autocomplete="email" required></div>' +
				'<div class="galaxieMemberHp" aria-hidden="true"><label>' + txh("signin.leaveEmpty", {}, "Leave this empty") + ' <input type="text" name="website" tabindex="-1" autocomplete="off"></label></div>' +
				'<div class="galaxieMemberButtons"><button type="submit" class="k-button k-primary">' + txh("signin.emailLink", {}, "Email me a sign-in link") + '</button></div>' +
				'<div class="k-form-hint">' + txh("signin.noPassword", {}, "No password needed: we email you a link that signs you in. It works once, for 15 minutes.") + '</div>' +
			'</form>'
		);
		content.find(".galaxieMemberMessage").text(message || tx("signin.intro", {}, "Sign in to see your bookings and sign-ups, and have your details filled in for you."));
		var accounts = accountButtons();
		if (accounts) { content.find(".galaxieMemberMessage").after(accounts); }
		// Sign in with a passkey (step 9): first, as it's the quickest for someone who has added one.
		if (passkeysSupported()) {
			var passkeyBox = $('<div class="galaxieMemberButtons"><button type="button" class="k-button galaxieMemberPasskeySignIn">' + txh("signin.withPasskey", {}, "Sign in with a passkey") + '</button></div>');
			content.find(".galaxieMemberMessage").after(passkeyBox);
			passkeyBox.find("button").on("click", function() { signInWithPasskey(content); });
		}
		var dialog = openWindow(tx("signin.title", { blog: blogTitle }, "Sign in to {blog}"), content);
		if (email) { content.find("#galaxieMemberEmail").val(email); }
		content.find(email ? "button[type=submit]" : "#galaxieMemberEmail").focus();
		content.on("submit", function(e) {
			e.preventDefault();
			var button = content.find("button[type=submit]").prop("disabled", true);
			post("memberRequestSignIn", { email: $.trim(content.find("#galaxieMemberEmail").val()), returnUrl: currentPage(), website: content.find("input[name=website]").val() })
				.done(function(response) {
					if (response && response.success) {
						content.empty().append($('<p class="galaxieMemberMessage"></p>').text(response.message))
							.append($('<div class="k-form-hint"></div>').text(tx("signin.checkInbox", {}, "Check your inbox (and the spam folder). You can close this window.")));
					} else {
						content.find(".galaxieMemberMessage").text((response && response.message) || tx("member.somethingWrong", {}, "Something went wrong. Please try again."));
						button.prop("disabled", false);
					}
				})
				.fail(function() {
					content.find(".galaxieMemberMessage").text(tx("member.somethingWrong", {}, "Something went wrong. Please try again."));
					button.prop("disabled", false);
				});
		});
		return dialog;
	}

	// The page an emailed link opens: one click finishes signing in.
	function completeSignIn(token) {
		var content = $(
			'<div>' +
				'<p class="galaxieMemberMessage"></p>' +
				'<div class="galaxieMemberField"><label><input type="checkbox" class="k-checkbox" id="galaxieMemberRemember" checked> ' + txh("signin.keepSignedIn", {}, "Keep me signed in on this device") + '</label></div>' +
				'<div class="k-form-hint">' + txh("signin.sharedComputer", {}, "Uncheck this on a shared or public computer.") + '</div>' +
				'<div class="galaxieMemberButtons" style="margin-top: 1em;"><button type="button" class="k-button k-primary galaxieMemberGo">' + txh("js.signIn", {}, "Sign in") + '</button></div>' +
			'</div>'
		);
		content.find(".galaxieMemberMessage").text(tx("signin.finish", { blog: blogTitle }, "Welcome back. Click Sign in to finish signing in to {blog}."));
		var dialog = openWindow(tx("js.signIn", {}, "Sign in"), content);
		// The token is no longer needed in the address bar (or in a bookmark of this page).
		if (window.history && window.history.replaceState) { window.history.replaceState(null, "", currentPage()); }
		content.find(".galaxieMemberGo").on("click", function() {
			var button = $(this).prop("disabled", true);
			post("memberCompleteSignIn", { token: token, remember: content.find("#galaxieMemberRemember").is(":checked") })
				.done(function(response) {
					if (response && response.success) {
						state.signedIn = true;
						state.member = response.member || {};
						state.csrf = response.csrf || "";
						updateMenus();
						$(document).trigger("galaxieMemberChanged", [state]);
						dialog.close();
						if (!state.member.name) { openAccount(tx("signin.addYourName", {}, "You're signed in. Add your name so it can be filled in for you.")); }
						else { welcome(); }
					} else {
						content.empty().append($('<p class="galaxieMemberMessage"></p>').text((response && response.message) || tx("signin.linkNotUsable", {}, "This sign-in link can't be used.")))
							.append($('<div class="galaxieMemberButtons"><button type="button" class="k-button k-primary">' + txh("signin.newLink", {}, "Email me a new link") + '</button></div>'));
						content.find("button").on("click", function() { dialog.close(); openSignIn(); });
					}
				})
				.fail(function() {
					content.find(".galaxieMemberMessage").text(tx("member.somethingWrong", {}, "Something went wrong. Please try again."));
					button.prop("disabled", false);
				});
		});
	}

	// ------------------------------------------------------------------------------------------------------ account

	function timeZoneOptions(selected) {
		var zones = [];
		try { zones = Intl.supportedValuesOf("timeZone"); } catch (error) { zones = []; }
		var guess = "";
		try { guess = Intl.DateTimeFormat().resolvedOptions().timeZone; } catch (error) { guess = ""; }
		var value = selected || guess || "";
		if (value && zones.indexOf(value) < 0) { zones.unshift(value); }
		// The label reads "America/Los Angeles"; the value keeps the real id, "America/Los_Angeles".
		var items = $.map(zones, function(zone) { return { text: zone.replace(/_/g, " "), value: zone }; });
		return { zones: items, value: value };
	}

	// White and gray in turn over the sections that show (Your orders only shows to members who have bought something).
	function stripeBlocks(content) {
		content.find(".galaxieBlocks").children(".galaxieBlock").not("[hidden]").each(function(i) {
			$(this).toggleClass("k-alt", i % 2 === 1).toggleClass("k-content", i % 2 === 0);
		});
	}

	// My account: the member's bookings, sign-ups and emails (ProxyController.cfc's memberAccount), then their details.
	function openAccount(message) {
		var m = state.member || {};
		var content = $(
			'<div>' +
				'<p class="galaxieMemberMessage"></p>' +
				'<div class="galaxieBlocks">' +
				// Bookings and sign-ups (owner, 2026-10-25): shown only to members who have ever booked or signed up for something,
				// even when nothing is coming up now - like the orders below.
				'<div class="galaxieBlock galaxieMemberSection galaxieMemberBookings" hidden><h4>' + txh("account.bookings", {}, "Your bookings") + '</h4><div class="galaxieMemberList">' + txh("account.loading", {}, "Loading...") + '</div></div>' +
				// Shop orders (2026-10-21): shown only to members who have bought something.
				'<div class="galaxieBlock galaxieMemberSection galaxieMemberOrders" hidden><h4>' + txh("account.orders", {}, "Your orders") + '</h4><div class="galaxieMemberList"></div></div>' +
				'<div class="galaxieBlock galaxieMemberSection galaxieMemberSignups" hidden><h4>' + txh("account.signups", {}, "Your sign-ups") + '</h4><div class="galaxieMemberList">' + txh("account.loading", {}, "Loading...") + '</div></div>' +
				'<div class="galaxieBlock galaxieMemberSection galaxieMemberEmails"><h4>' + txh("account.subscriptions", {}, "Subscriptions") + '</h4><div class="galaxieMemberList">' + txh("account.loading", {}, "Loading...") + '</div></div>' +
				// My reactions (2026-12-07, owner): the comments and posts they liked, each with Remove, and whether their name shows on
				// the comments they like (ReactionsProxy.cfc). Loaded on its own, so it never holds up the rest of the window.
				'<div class="galaxieBlock galaxieMemberSection galaxieMemberReactions"><h4>' + txh("account.reactions", {}, "My reactions") + '</h4>' +
					'<div class="galaxieMemberField galaxieMemberLikeNameField" hidden>' +
						// One line, like "Email me new posts" (2026-12-07): the label holds the checkbox.
						'<label for="galaxieMemberLikeName"><input type="checkbox" class="k-checkbox" id="galaxieMemberLikeName"> ' + txh("account.showName", {}, "Show my name on the comments I like") + '</label>' +
						'<div class="k-form-hint">' + txh("account.showNameHint", {}, "When this is on, a comment you like while signed in says \"Liked by\" with your name, for everyone to see. Turning it off hides your name on the ones you already liked too; your likes still count.") + '</div>' +
						'<div class="galaxieMemberLikeNameSaved" role="status"></div>' +
					'</div>' +
					'<div class="galaxieMemberList">' + txh("account.loading", {}, "Loading...") + '</div>' +
				'</div>' +
				'<form novalidate class="galaxieBlock galaxieMemberSection galaxieMemberDetails"><h4>' + txh("account.details", {}, "Your details") + '</h4>' +
					'<div class="galaxieMemberField"><label>' + txh("account.picture", {}, "Picture") + '</label>' +
						'<div class="galaxieMemberPictureRow"><span class="galaxieMemberAvatar galaxieMemberAvatarLarge" aria-hidden="true"></span>' +
						'<button type="button" class="k-button galaxieMemberPictureUpload">' + txh("account.uploadPicture", {}, "Upload a picture") + '</button>' +
						'<button type="button" class="k-button galaxieMemberPictureRemove">' + txh("account.remove", {}, "Remove") + '</button>' +
						'<input type="file" class="galaxieMemberPictureFile" accept="image/jpeg,image/png,image/gif,image/webp" hidden></div>' +
						'<div class="k-form-hint">' + txh("account.pictureHint", {}, "Shown in the menu when you are signed in, and next to comments you post while signed in. JPG, PNG, GIF or WebP, up to 5 MB; a square one looks best.") + '</div>' +
						'<div class="galaxieMemberPictureStatus" role="status"></div>' +
					'</div>' +
					'<div class="galaxieMemberField"><label>' + txh("account.email", {}, "Email") + '</label><div class="galaxieMemberEmail"></div></div>' +
					'<div class="galaxieMemberField"><label for="galaxieMemberName">' + txh("account.name", {}, "Name") + '</label><input type="text" id="galaxieMemberName" class="k-textbox" maxlength="125" autocomplete="name"></div>' +
					'<div class="galaxieMemberField"><label for="galaxieMemberPhone">' + txh("account.phone", {}, "Phone") + '</label><div class="k-form-hint">' + txh("account.phoneHint", {}, "Optional. Filled in when you book.") + '</div><input type="tel" id="galaxieMemberPhone" class="k-textbox" maxlength="50" autocomplete="tel"></div>' +
					'<div class="galaxieMemberField"><label for="galaxieMemberTimeZone">' + txh("account.timeZone", {}, "Time zone") + '</label><div class="k-form-hint">' + txh("account.timeZoneHint", {}, "Booking times are shown in this time zone.") + '</div><input id="galaxieMemberTimeZone"></div>' +
					'<div class="galaxieMemberButtons"><button type="submit" class="k-button k-primary">' + txh("account.save", {}, "Save my details") + '</button> <span class="galaxieMemberSaved" role="status"></span></div>' +
				'</form>' +
				// Signed in with (2026-11-15): their Google, Microsoft... accounts, each with Unlink. Shown only when they have one.
				// Passkeys (step 9): shown only where the browser can make one.
				'<div class="galaxieBlock galaxieMemberSection galaxieMemberPasskeys" hidden><h4>' + txh("account.passkeys", {}, "Passkeys") + '</h4>' +
					'<div class="k-form-hint galaxieMemberPasskeyHint">' + txh("account.passkeysHint", {}, "Sign in with your fingerprint, face or phone instead of waiting for an email. The emailed link still works.") + '</div>' +
					'<div class="galaxieMemberList"></div>' +
					'<div class="galaxieMemberButtons"><button type="button" class="k-button galaxieMemberAddPasskey">' + txh("account.addPasskey", {}, "Add a passkey") + '</button></div>' +
				'</div>' +
				'<div class="galaxieBlock galaxieMemberSection galaxieMemberLinked" hidden><h4>' + txh("account.linked", {}, "Signed in with") + '</h4>' +
					'<div class="k-form-hint">' + txh("account.linkedHint", {}, "You can sign in with these as well as with an emailed link. Unlinking one deletes nothing: the emailed link still works, and signing in with it again links it again.") + '</div>' +
					'<div class="galaxieMemberList"></div>' +
				'</div>' +
				'<div class="galaxieBlock galaxieMemberSection"><h4>' + txh("account.data", {}, "Your data") + '</h4>' +
					'<div class="k-form-hint">' + txh("account.dataHint", {}, "Download a copy of everything this site keeps about you, or delete your account.") + '</div>' +
					'<div class="galaxieMemberButtons"><button type="button" class="k-button galaxieMemberDownload">' + txh("account.download", {}, "Download my data") + '</button><button type="button" class="k-button galaxieMemberDelete">' + txh("account.delete", {}, "Delete my account") + '</button></div>' +
				'</div>' +
				'<div class="galaxieBlock galaxieMemberSection"><h4>' + txh("account.signingOut", {}, "Signing out") + '</h4>' +
					'<div class="k-form-hint">' + txh("account.signingOutHint", {}, "Sign out everywhere also signs you out of every device that was kept signed in.") + '</div>' +
					'<div class="galaxieMemberButtons"><button type="button" class="k-button galaxieMemberSignOut">' + txh("account.signOut", {}, "Sign out") + '</button><button type="button" class="k-button galaxieMemberSignOutAll">' + txh("account.signOutAll", {}, "Sign out everywhere") + '</button></div>' +
				'</div>' +
				'</div>' +
			'</div>'
		);
		stripeBlocks(content);
		content.find(".galaxieMemberMessage").text(message || "");
		content.find(".galaxieMemberMessage").toggle(!!message);
		content.find(".galaxieMemberEmail").text(m.email || "");
		content.find("#galaxieMemberName").val(m.name || "");
		content.find("#galaxieMemberPhone").val(m.phone || "");
		var dialog = openWindow(tx("js.myAccount", {}, "My account"), content, 720);
		loadAccount(content, dialog);

		var tz = timeZoneOptions(m.timeZone);
		var zonePicker = null;
		galaxieLoader.kendoDropDownList(function() {
			zonePicker = content.find("#galaxieMemberTimeZone").kendoDropDownList({ dataSource: tz.zones, dataTextField: "text", dataValueField: "value", value: tz.value, filter: "contains" }).data("kendoDropDownList");
		});
		content.find("form.galaxieMemberDetails").on("submit", function(e) {
			e.preventDefault();
			var button = $(this).find("button[type=submit]").prop("disabled", true);
			var saved = content.find(".galaxieMemberSaved").text("");
			post("memberSaveProfile", { csrf: state.csrf, name: $.trim(content.find("#galaxieMemberName").val()), phone: $.trim(content.find("#galaxieMemberPhone").val()), timeZone: zonePicker ? zonePicker.value() : tz.value })
				.done(function(response) {
					button.prop("disabled", false);
					if (response && response.success) {
						state.member = response.member;
						updateMenus();
						$(document).trigger("galaxieMemberChanged", [state]);
						// Saved: the window closes (owner, 2026-10-17); My account opens again from the menu, with booking
						// times in the new time zone. A problem keeps it open with the message below.
						dialog.close();
					} else {
						saved.text(((response && response.errors) || [tx("account.somethingWrong", {}, "Something went wrong.")]).join(" "));
					}
				})
				.fail(function() { button.prop("disabled", false); saved.text(tx("member.somethingWrong", {}, "Something went wrong. Please try again.")); });
		});
		// The picture (2026-10-17): saved as soon as it's chosen, and shown in the menu straight away.
		function showPicture() {
			fillAvatar(content.find(".galaxieMemberAvatarLarge"));
			content.find(".galaxieMemberPictureRemove").toggle(!!state.member.picture);
			content.find(".galaxieMemberPictureUpload").text(state.member.picture ? tx("account.changePicture", {}, "Change picture") : tx("account.uploadPicture", {}, "Upload a picture"));
		}
		showPicture();
		content.find(".galaxieMemberPictureUpload").on("click", function() { content.find(".galaxieMemberPictureFile").val("").trigger("click"); });
		content.find(".galaxieMemberPictureFile").on("change", function() {
			var file = this.files && this.files[0];
			var status = content.find(".galaxieMemberPictureStatus");
			if (!file) { return; }
			if (file.size > 5 * 1024 * 1024) { status.text(tx("account.pictureBig", {}, "The picture is too big; 5 MB at most.")); return; }
			var body = new FormData();
			body.append("csrf", state.csrf);
			body.append("memberPicture", file);
			status.text(tx("account.uploading", {}, "Uploading..."));
			$.ajax({ type: "post", url: proxyUrl + "/Members.cfc?method=memberUploadPicture", data: body, processData: false, contentType: false, dataType: "json", cache: false })
				.done(function(response) {
					if (response && response.success) {
						state.member.picture = response.url;
						status.text("");
						showPicture();
						updateMenus();
					} else {
						status.text((response && response.errorMessage) || tx("account.pictureFailed", {}, "The picture could not be uploaded."));
					}
				})
				.fail(function() { status.text(tx("account.pictureFailedRetry", {}, "The picture could not be uploaded. Please try again.")); });
		});
		content.find(".galaxieMemberPictureRemove").on("click", function() {
			galaxieMembersAsk(tx("account.removePicture", {}, "Remove your picture?"), tx("account.initialsInstead", {}, "Your initials show instead."), function () { removePicture(); });
		});
		function removePicture() {
			post("memberRemovePicture", { csrf: state.csrf }).done(function(response) {
				if (response && response.success) {
					state.member.picture = "";
					showPicture();
					updateMenus();
				}
			});
		}
		content.find(".galaxieMemberDownload").on("click", function() { downloadData($(this)); });
		content.find(".galaxieMemberDelete").on("click", function() { openDeleteAccount(dialog); });
		content.find(".galaxieMemberSignOut, .galaxieMemberSignOutAll").on("click", function() {
			var everywhere = $(this).hasClass("galaxieMemberSignOutAll");
			post("memberSignOut", { csrf: state.csrf, everywhere: everywhere }).always(function() {
				state = { enabled: true, signedIn: false, member: {}, csrf: "", accounts: [] };
				updateMenus();
				$(document).trigger("galaxieMemberChanged", [state]);
				dialog.close();
				// The Continue with Google (etc.) buttons are only sent to someone signed out.
				post("memberStatus").done(function(response) { if (response && !response.signedIn) { state.accounts = response.accounts || []; } });
			});
		});
	}

	function loadAccount(content, dialog) {
		post("memberAccount", { csrf: state.csrf }).done(function(response) {
			if (!response || !response.success) {
				content.find(".galaxieMemberList").text(tx("signin.again", {}, "Please sign in again."));
				return;
			}
			renderBookings(content.find(".galaxieMemberBookings .galaxieMemberList"), response.bookings || [], content, dialog);
			renderOrders(content.find(".galaxieMemberOrders"), response.orders || []);
			renderSignups(content.find(".galaxieMemberSignups .galaxieMemberList"), response.signups || []);
			renderLinked(content, response.linkedAccounts || []);
			renderPasskeys(content, dialog, response.passkeys || []);
			stripeBlocks(content);
			renderEmails(content.find(".galaxieMemberEmails .galaxieMemberList"), response.subscriptions || {}, content, dialog);
			loadReactions(content);
			dialog.center();
		}).fail(function() {
			content.find(".galaxieMemberList").text(tx("account.notLoaded", {}, "Your account couldn't be loaded. Please try again."));
		});
	}

	// My reactions (2026-12-07, owner): in api/Comments.cfc with the other comment reactions.
	function reactionsPost(method, data) {
		return $.ajax({ type: "post", url: proxyUrl + "/Comments.cfc?method=" + method, data: data || {}, dataType: "json", cache: false });
	}

	function loadReactions(content) {
		var section = content.find(".galaxieMemberReactions");
		reactionsPost("memberReactions", { csrf: state.csrf }).done(function(response) {
			if (typeof response === "string") { try { response = JSON.parse(response); } catch (e) { response = null; } }
			if (!response || !response.success) { section.find(".galaxieMemberList").text(tx("account.reactionsNotLoaded", {}, "Your reactions couldn't be loaded.")); return; }
			renderReactions(section, response);
		}).fail(function() {
			section.find(".galaxieMemberList").text(tx("account.reactionsNotLoaded", {}, "Your reactions couldn't be loaded."));
		});
	}

	function renderReactions(section, data) {
		var field = section.find(".galaxieMemberLikeNameField");
		var box = section.find("#galaxieMemberLikeName");
		field.prop("hidden", !data.namesOn);
		box.prop("checked", data.showName !== false).off("change").on("change", function() {
			var saved = section.find(".galaxieMemberLikeNameSaved").text("");
			box.prop("disabled", true);
			reactionsPost("memberSetLikeName", { csrf: state.csrf, show: box.prop("checked") ? "1" : "0" }).done(function(response) {
				if (typeof response === "string") { try { response = JSON.parse(response); } catch (e) { response = null; } }
				if (response && response.success) {
					box.prop("checked", response.showName !== false);
					saved.text(response.showName !== false ? tx("account.showNameOn", {}, "Saved. Your name shows on the comments you like.") : tx("account.showNameOff", {}, "Saved. Your name no longer shows on the comments you like."));
					if (window.galaxieCommentReactions) { window.galaxieCommentReactions.load(); }
				} else {
					box.prop("checked", !box.prop("checked"));
					saved.text(tx("account.notSaved", {}, "That didn't save. Please try again."));
				}
			}).fail(function() {
				box.prop("checked", !box.prop("checked"));
				saved.text(tx("account.notSaved", {}, "That didn't save. Please try again."));
			}).always(function() { box.prop("disabled", false); });
		});
		var list = section.find(".galaxieMemberList").empty();
		var comments = data.comments || [];
		var posts = data.posts || [];
		if (!comments.length && !posts.length) {
			list.append($('<div class="k-form-hint"></div>').text(tx("account.noReactions", {}, "You haven't liked anything yet. Use the thumbs up under a comment or a post.")));
			return;
		}
		function item(kind, id, title, url, details) {
			var row = $('<div class="galaxieMemberItem"></div>');
			row.append(url ? $("<a></a>").attr("href", url).text(title) : $("<strong></strong>").text(title));
			$.each(details, function(i, text) { if (text) { row.append($('<div class="galaxieMemberFacts"></div>').text(text)); } });
			var remove = $('<button type="button" class="k-button"></button>').text(tx("account.remove", {}, "Remove"));
			row.append($('<div class="galaxieMemberButtons"></div>').append(remove));
			remove.on("click", function() {
				remove.prop("disabled", true);
				reactionsPost("memberRemoveReaction", { csrf: state.csrf, kind: kind, id: id }).done(function(response) {
					if (typeof response === "string") { try { response = JSON.parse(response); } catch (e) { response = null; } }
					if (response && response.success) {
						if (kind === "comment") { data.comments = $.grep(data.comments, function(c) { return c.commentId !== id; }); }
						else { data.posts = $.grep(data.posts, function(p) { return p.postId !== id; }); }
						renderReactions(section, data);
						if (window.galaxieCommentReactions) { window.galaxieCommentReactions.load(); }
					} else { remove.prop("disabled", false); }
				}).fail(function() { remove.prop("disabled", false); });
			});
			return row;
		}
		if (comments.length) {
			list.append($('<div class="galaxieMemberItem"></div>').append($("<strong></strong>").text(tx("account.likedComments", {}, "Comments you liked"))));
			$.each(comments, function(i, c) {
				list.append(item("comment", c.commentId, c.commenter ? tx("account.commentOn", { name: c.commenter, post: c.postTitle || tx("account.aPost", {}, "a post") }, "{name} on {post}") : (c.postTitle || tx("account.aPost", {}, "a post")), c.url,
					[c.excerpt ? "\u201c" + c.excerpt + "\u201d" : "", c.date ? tx("account.likedOn", { date: c.date }, "Liked {date}") : ""]));
			});
		}
		if (posts.length) {
			list.append($('<div class="galaxieMemberItem"></div>').append($("<strong></strong>").text(tx("account.likedPosts", {}, "Posts you liked on this device")))
				.append($('<div class="k-form-hint"></div>').text(tx("account.likedPostsHint", {}, "Likes on posts never show a name."))));
			$.each(posts, function(i, p) { list.append(item("post", p.postId, p.title || tx("account.aPostTitle", {}, "A post"), p.url, [p.date ? tx("account.likedOn", { date: p.date }, "Liked {date}") : ""])); });
		}
	}

	// From the notice by the comment buttons: My account, scrolled to My reactions.
	function openReactions() {
		if (!state.signedIn) { openSignIn(); return; }
		openAccount();
		setTimeout(function() {
			var section = $(".galaxieMemberReactions").last();
			if (section.length && section[0].scrollIntoView) { section[0].scrollIntoView({ block: "start" }); }
		}, 400);
	}

	// Passkeys (step 9): one line per passkey, with Remove (asks first), and Add a passkey.
	function renderPasskeys(content, dialog, keys) {
		var section = content.find(".galaxieMemberPasskeys");
		if (!passkeysSupported()) { section.prop("hidden", true); return; }
		section.prop("hidden", false);
		var box = section.find(".galaxieMemberList").empty();
		$.each(keys, function(i, key) {
			var row = $('<div class="galaxieMemberItem"></div>');
			row.append($("<strong></strong>").text(!key.name || key.name === "Passkey" ? tx("account.passkey", {}, "Passkey") : key.name));
			row.append($('<div class="k-form-hint"></div>').text(key.lastUsed ? tx("account.passkeyUsed", { date: dayText(key.created), used: dayText(key.lastUsed) }, "Added {date}, last used {used}") : tx("account.passkeyAdded", { date: dayText(key.created) }, "Added {date}")));
			var remove = $('<button type="button" class="k-button"></button>').text(tx("account.remove", {}, "Remove"));
			row.append($('<div class="galaxieMemberButtons"></div>').append(remove));
			remove.on("click", function() {
				galaxieMembersAsk(tx("account.removePasskey", {}, "Remove this passkey?"), tx("account.removePasskeyText", {}, "You won't be able to sign in with it any more. Remove it from the device's own passkeys too. The emailed link still works."), function() {
					remove.prop("disabled", true);
					post("memberPasskeyRemove", { csrf: state.csrf, passkeyId: key.passkeyId }).done(function(response) {
						if (response && response.success) { loadAccount(content, dialog); } else { remove.prop("disabled", false); }
					}).fail(function() { remove.prop("disabled", false); });
				});
			});
			box.append(row);
		});
		section.find(".galaxieMemberAddPasskey").off("click").on("click", function() { addPasskey(content, dialog); });
	}

	// Signed in with (2026-11-15): one line per linked account, with Unlink (asks first).
	function renderLinked(content, accounts) {
		var section = content.find(".galaxieMemberLinked");
		var box = section.find(".galaxieMemberList").empty();
		section.prop("hidden", !accounts.length);
		$.each(accounts, function(i, account) {
			var when = dayText(account.linked, true);
			var row = $('<div class="galaxieMemberItem"></div>');
			row.append($("<strong></strong>").text(account.label));
			if (account.email) { row.append(document.createTextNode(" (" + account.email + ")")); }
			if (when) { row.append($('<div class="k-form-hint"></div>').text(tx("account.linkedOn", { date: when }, "Linked {date}"))); }
			var unlink = $('<button type="button" class="k-button"></button>').text(tx("account.unlink", {}, "Unlink"));
			row.append($('<div class="galaxieMemberButtons"></div>').append(unlink));
			unlink.on("click", function() {
				galaxieMembersAsk(tx("account.unlinkSure", { provider: account.label }, "Unlink {provider}?"), tx("account.unlinkText", { provider: account.label }, "It's taken off your account. The emailed link still works, and if you use Continue with {provider} again, it's linked again."), function() {
					unlink.prop("disabled", true);
					post("memberUnlinkAccount", { csrf: state.csrf, provider: account.provider }).done(function(response) {
						if (response && response.success) {
							renderLinked(content, $.grep(accounts, function(a) { return a.provider !== account.provider; }));
							stripeBlocks(content);
						} else {
							unlink.prop("disabled", false);
						}
					}).fail(function() { unlink.prop("disabled", false); });
				});
			});
			box.append(row);
		});
	}

	function renderBookings(box, bookings, content, dialog) {
		box.empty();
		var upcoming = $.grep(bookings, function(b) { return b.upcoming && b.status !== "cancelled"; });
		var past = $.grep(bookings, function(b) { return !(b.upcoming && b.status !== "cancelled"); });
		box.closest(".galaxieMemberBookings").prop("hidden", !bookings.length);
		if (!bookings.length) { return; }
		if (!upcoming.length) { box.append($('<div class="galaxieMemberItem"></div>').text(tx("account.nothingComing", {}, "Nothing coming up."))); }
		$.each(upcoming, function(i, b) { box.append(bookingItem(b, content, dialog)); });
		if (past.length) {
			var toggle = $('<button type="button" class="galaxieMemberLink"></button>').text(tx("account.showPast", { count: past.length }, "Show past and cancelled bookings ({count})"));
			var pastBox = $('<div class="galaxieMemberPast"></div>').hide();
			$.each(past, function(i, b) { pastBox.append(bookingItem(b, content, dialog)); });
			toggle.on("click", function() { pastBox.toggle(); toggle.text(pastBox.is(":visible") ? tx("account.hidePast", { count: past.length }, "Hide past and cancelled bookings ({count})") : tx("account.showPast", { count: past.length }, "Show past and cancelled bookings ({count})")); dialog.center(); });
			box.append($('<div class="galaxieMemberItem"></div>').append(toggle)).append(pastBox);
		}
	}

	function bookingItem(b, content, dialog) {
		var item = $('<div class="galaxieMemberItem"></div>');
		item.append($("<div></div>").append($("<strong></strong>").text(b.typeName)).append(document.createTextNode(", " + b.when)));
		var facts = [];
		if (b.location) { facts.push(b.location); }
		facts.push(b.statusText);
		if (b.paid) { facts.push(tx("account.paid", { amount: b.paid }, "Paid {amount}")); }
		if (b.refunded) { facts.push(tx("account.refunded", { amount: b.refunded }, "Refunded {amount}")); }
		if (b.stillToPay) { facts.push(tx("account.stillToPay", { amount: b.stillToPay }, "Still to pay {amount}")); }
		item.append($('<div class="galaxieMemberFacts"></div>').text(facts.join(" · ")));
		var buttons = $('<div class="galaxieMemberButtons"></div>');
		if (b.manageToken) {
			$('<button type="button" class="k-button"></button>').text(tx("account.changeOrCancel", {}, "Change or cancel")).on("click", function() {
				galaxieLoader.bookings(function() {
					galaxieBookings.manage(b.manageToken, { baseUrl: baseUrl });
					refreshWhenClosed(content, dialog);
				});
			}).appendTo(buttons);
		}
		if (b.payToken) {
			$('<button type="button" class="k-button k-primary"></button>').text(tx("account.payRest", {}, "Pay the rest")).on("click", function() {
				galaxieLoader.bookings(function() {
					galaxieBookings.payBalance(b.payToken, { baseUrl: baseUrl });
				});
			}).appendTo(buttons);
		}
		if (buttons.children().length) { item.append(buttons); }
		return item;
	}

	// Download my data: the server sends a JSON file (ProxyController.cfc's memberExportData), saved under the name it gives.
	function downloadData(button) {
		button.prop("disabled", true);
		var body = new URLSearchParams();
		body.append("csrf", state.csrf);
		fetch(proxyUrl + "/Members.cfc?method=memberExportData", { method: "POST", body: body, credentials: "same-origin", cache: "no-store" })
			.then(function(response) {
				if (!response.ok) { throw new Error("status " + response.status); }
				var name = /filename="([^"]+)"/.exec(response.headers.get("Content-Disposition") || "");
				return response.blob().then(function(blob) { return { blob: blob, name: name ? name[1] : "my-data.json" }; });
			})
			.then(function(file) {
				var link = document.createElement("a");
				link.href = URL.createObjectURL(file.blob);
				link.download = file.name;
				document.body.appendChild(link);
				link.click();
				setTimeout(function() { URL.revokeObjectURL(link.href); link.remove(); }, 1000);
			})
			.catch(function() { alertMessage(tx("account.downloadFailed", {}, "Your data couldn't be downloaded. Please sign in again and try once more.")); })
			.then(function() { button.prop("disabled", false); });
	}

	function alertMessage(text) {
		openWindow(tx("js.myAccount", {}, "My account"), $("<p></p>").text(text));
	}

	// Delete my account: says what goes and what stays, and asks for the email address to confirm.
	function openDeleteAccount(accountDialog) {
		var content = $(
			'<form novalidate>' +
				'<p class="galaxieMemberMessage">' + txh("account.deleteText", {}, "Deleting your account signs you out everywhere and removes your account, your details and the devices you stay signed in on. You can make a new account later by signing in again.") + '</p>' +
				'<p class="galaxieMemberUpcoming" hidden></p>' +
				'<p>' + txh("account.deleteKept", {}, "Your bookings, payments, form sign-ups and comments stay with the site owner for their records.") + '</p>' +
				'<div class="galaxieMemberField"><label><input type="checkbox" class="k-checkbox" id="galaxieMemberStopEmails" checked> ' + txh("account.stopEmails", {}, "Also stop every email from this site (new posts and new comments)") + '</label></div>' +
				'<div class="galaxieMemberField"><label for="galaxieMemberConfirmEmail">' + txh("account.confirmEmail", {}, "To confirm, type your email address") + '</label><input type="email" id="galaxieMemberConfirmEmail" class="k-textbox" autocomplete="off"></div>' +
				'<p class="galaxieMemberDeleteError" role="alert"></p>' +
				'<div class="galaxieMemberButtons"><button type="submit" class="k-button">' + txh("account.delete", {}, "Delete my account") + '</button><button type="button" class="k-button galaxieMemberKeep">' + txh("account.keep", {}, "Keep my account") + '</button></div>' +
			'</form>'
		);
		var dialog = openWindow(tx("account.delete", {}, "Delete my account"), content);
		post("memberAccountDeleteInfo", { csrf: state.csrf }).done(function(response) {
			if (response && response.upcomingBookings > 0) {
				content.find(".galaxieMemberUpcoming").prop("hidden", false).text(tx("account.deleteUpcoming", { count: Number(response.upcomingBookings) }, { one: "You have {count} upcoming booking. Deleting your account doesn't cancel it; to cancel, use Change or cancel in My account first.", other: "You have {count} upcoming bookings. Deleting your account doesn't cancel them; to cancel, use Change or cancel in My account first." }));
			}
		});
		content.find(".galaxieMemberKeep").on("click", function() { dialog.close(); });
		content.on("submit", function(e) {
			e.preventDefault();
			var button = content.find("button[type=submit]").prop("disabled", true);
			post("memberDeleteAccount", { csrf: state.csrf, confirmEmail: $.trim(content.find("#galaxieMemberConfirmEmail").val()), stopEmails: content.find("#galaxieMemberStopEmails").is(":checked") })
				.done(function(response) {
					if (response && response.success) {
						state = { enabled: true, signedIn: false, member: {}, csrf: "" };
						updateMenus();
						$(document).trigger("galaxieMemberChanged", [state]);
						dialog.close();
						accountDialog.close();
						alertMessage(tx("account.deleted", {}, "Your account was deleted."));
					} else {
						button.prop("disabled", false);
						content.find(".galaxieMemberDeleteError").text((response && response.message) || tx("member.somethingWrong", {}, "Something went wrong. Please try again."));
					}
				})
				.fail(function() { button.prop("disabled", false); content.find(".galaxieMemberDeleteError").text(tx("member.somethingWrong", {}, "Something went wrong. Please try again.")); });
		});
	}

	// After a booking is changed or cancelled in its own window (bookings.js), list the bookings again once that window closes.
	function refreshWhenClosed(content, dialog) {
		var before = $(".k-window:visible").length;
		var opened = false;
		var timer = setInterval(function() {
			var now = $(".k-window:visible").length;
			if (now > before) { opened = true; }
			if (opened && now <= before) { clearInterval(timer); if (dialog.element.is(":visible")) { loadAccount(content, dialog); } }
			if (!dialog.element.closest(".k-window").length) { clearInterval(timer); }
		}, 500);
	}

	// Shop orders (2026-10-21): each paid order, newest first, with its download links while they still work.
	function renderOrders(section, orders) {
		if (!orders.length) { section.prop("hidden", true); return; }
		var box = section.find(".galaxieMemberList").empty();
		$.each(orders, function(i, o) {
			var item = $('<div class="galaxieMemberItem"></div>');
			item.append($("<strong></strong>").text(o.date ? tx("account.orderOn", { number: o.orderNumber, date: o.date }, "Order {number}, {date}") : tx("account.order", { number: o.orderNumber }, "Order {number}")));
			item.append($('<div class="galaxieMemberFacts"></div>').text(o.status + ". " + o.totalText));
			$.each(o.downloads || [], function(j, d) {
				var line = $('<div class="galaxieMemberFacts"></div>');
				line.append($("<a></a>").attr("href", d.url).text(tx("account.downloadItem", { name: d.name }, "Download {name}")));
				if (d.expires) { line.append(document.createTextNode(" " + tx("shop.worksUntil", { date: d.expires }, "(works until {date})"))); }
				item.append(line);
			});
			box.append(item);
		});
		section.prop("hidden", false);
	}

	function renderSignups(box, signups) {
		box.empty();
		box.closest(".galaxieMemberSignups").prop("hidden", !signups.length);
		if (!signups.length) { return; }
		$.each(signups, function(i, s) {
			var item = $('<div class="galaxieMemberItem"></div>');
			if (s.postTitle) {
				// "{form}, on {post}" in the language's own order, with the form in bold and the post as a link.
				$.each(tx("account.signupOn", {}, "{form}, on {post}").split(/(\{form\}|\{post\})/), function(j, part) {
					if (part === "{form}") { item.append($("<strong></strong>").text(s.formTitle)); }
					else if (part === "{post}") { item.append(s.postUrl ? $("<a></a>").attr("href", s.postUrl).text(s.postTitle) : $("<span></span>").text(s.postTitle)); }
					else { item.append(document.createTextNode(part)); }
				});
			} else {
				item.append($("<strong></strong>").text(s.formTitle));
			}
			item.append($('<div class="galaxieMemberFacts"></div>').text(s.date));
			// An event sign-up (2026-10-15): when, how many, and a way to cancel until the event starts.
			if (s.event && s.event.when) {
				var facts = s.event.when + ". " + tx("account.people", { count: Math.max(1, Number(s.event.people) || 1) }, { one: "{count} person", other: "{count} people" }) + (s.event.how ? ", " + s.event.how : "") + (s.event.paid ? ". " + tx("account.paid", { amount: s.event.paid }, "Paid {amount}") : "") + (s.event.status === "cancelled" ? ". " + tx("account.cancelled", {}, "Cancelled") + "." : ".");
				item.append($('<div class="galaxieMemberFacts"></div>').text(facts));
				if (s.event.canCancel && s.event.token) {
					var status = $('<div class="galaxieMemberFacts" role="status" aria-live="polite"></div>');
					$('<button type="button" class="k-button"></button>').text(tx("account.cancelPlace", {}, "Cancel my place")).appendTo(item).on("click", function() {
						var button = $(this);
						galaxieMembersAsk(tx("account.cancelPlaceSure", {}, "Cancel your place?"), tx("account.cancelPlaceText", {}, "Your place goes to someone else."), function () { cancelPlace(button, status); });
					});
					var cancelPlace = function(button, status) {
						button.prop("disabled", true);
						$.ajax({ type: "post", url: proxyUrl + "/Events.cfc?method=cancelManagedRsvp", data: { token: s.event.token }, dataType: "json", cache: false })
							.done(function(response) {
								if (response && response.success === true) { button.remove(); status.text(tx("account.placeCancelled", {}, "Your place is cancelled.")); }
								else { button.prop("disabled", false); status.text((response && response.message) || tx("account.placeNotCancelled", {}, "Your place could not be cancelled.")); }
							})
							.fail(function() { button.prop("disabled", false); status.text(tx("account.placeNotCancelledRetry", {}, "Your place could not be cancelled. Please try again.")); });
					};
					item.append(status);
				}
			}
			box.append(item);
		});
	}

	function renderEmails(box, subs, content, dialog) {
		box.empty();
		var newPosts = $('<div class="galaxieMemberItem"></div>');
		var checkbox = $('<input type="checkbox" class="k-checkbox" id="galaxieMemberNewPosts">').prop("checked", subs.newPosts === "on" || subs.newPosts === "unconfirmed");
		newPosts.append($('<label for="galaxieMemberNewPosts"></label>').append(checkbox).append(document.createTextNode(" " + tx("account.emailNewPosts", {}, "Email me new posts"))));
		var status = $('<span class="galaxieMemberSaved" role="status"></span>');
		newPosts.append(" ").append(status);
		checkbox.on("change", function() {
			var on = checkbox.is(":checked");
			status.text("");
			post("memberSetNewPostEmails", { csrf: state.csrf, on: on }).done(function(response) {
				status.text(response && response.success ? (on ? tx("account.on", {}, "On.") : tx("account.off", {}, "Off.")) : tx("account.somethingWrong", {}, "Something went wrong."));
			});
		});
		box.append(newPosts);
		var posts = subs.posts || [];
		var followed = $('<div class="galaxieMemberItem"></div>');
		if (!posts.length) {
			followed.text(tx("account.notFollowing", {}, "You aren't following any posts' comments."));
		} else {
			followed.append($("<div></div>").text(tx("account.following", {}, "New comments on these posts are emailed to you:")));
			$.each(posts, function(i, p) {
				var row = $('<div class="galaxieMemberFollowed"></div>');
				row.append($("<a></a>").attr("href", p.url).text(p.title)).append(" ");
				$('<button type="button" class="galaxieMemberLink"></button>').text(tx("account.stop", {}, "Stop")).on("click", function() {
					post("memberStopFollowingPost", { csrf: state.csrf, postId: p.postId }).done(function(response) {
						if (response && response.success) { row.remove(); if (!followed.find(".galaxieMemberFollowed").length) { followed.text(tx("account.notFollowing", {}, "You aren't following any posts' comments.")); } }
					});
				}).appendTo(row);
				followed.append(row);
			});
		}
		box.append(followed);
	}

	// -------------------------------------------------------------------------------------------------- filling in

	// A signed-in member's name, email and phone go into empty fields marked data-member-fill="name|email|phone": the booking
	// widget (bookings.js), forms placed in posts (WebForms.cfc), the comment/subscribe/contact window and the Subscribe pod.
	// Only empty fields, and each field once, so nothing the visitor typed (or cleared) is ever overwritten.
	function prefill(root) {
		if (!state.signedIn) { return; }
		var values = { name: state.member.name || "", email: state.member.email || "", phone: state.member.phone || "" };
		$(root).find("[data-member-fill]").addBack("[data-member-fill]").each(function() {
			var field = $(this);
			var value = values[field.attr("data-member-fill")];
			if (field.data("memberFilled") || !value || $.trim(field.val()).length) { return; }
			field.data("memberFilled", true).val(value).trigger("change");
		});
	}

	// Fields added later (a booking's details step, a comment window opening) are filled as they appear.
	function watchForFields() {
		if (!window.MutationObserver) { return; }
		new MutationObserver(function(mutations) {
			if (!state.signedIn) { return; }
			for (var i = 0; i < mutations.length; i++) {
				for (var j = 0; j < mutations[i].addedNodes.length; j++) {
					var node = mutations[i].addedNodes[j];
					if (node.nodeType === 1 && (node.hasAttribute("data-member-fill") || node.querySelector("[data-member-fill]"))) { prefill(node); }
				}
			}
		}).observe(document.body, { childList: true, subtree: true });
	}

	$(document).on("galaxieMemberChanged", function(e, changed) {
		if (changed && changed.signedIn) { prefill(document.body); }
	});

	// ------------------------------------------------------------------------------------------------------- welcome

	// "You're signed in as ..." (2026-11-16, owner): a notification (assets/js/galaxieNotify.js), fetched only when there's one to
	// show, so other visitors never load it. Only for a sign-in that just happened, never for a device kept signed in.
	function loadNotify() {
		if (typeof window.galaxieNotify === "function") { return $.Deferred().resolve().promise(); }
		return $.ajax({ url: baseUrl + "/assets/js/galaxieNotify.js", dataType: "script", cache: true }).then(function() {
			window.galaxieNotify.init({ baseUrl: baseUrl });
		});
	}
	function welcome() {
		if (!state.member || !state.member.name) { return; }
		loadNotify().then(function() { window.galaxieNotify(tx("signin.signedInTitle", {}, "You're signed in"), tx("signin.signedInAs", { name: state.member.name }, "Signed in as {name}."), "success"); });
	}

	// Member notifications on their own channel (member:<id>, ProxyController memberStatus; Pulse.cfc lets only them read it).
	var listening = false;
	function listen(channel) {
		if (listening) { return; }
		var start = function() {
			if (listening || !window.galaxiePulse) { return; }
			listening = true;
			window.galaxiePulse.subscribe(channel, function(events, info) {
				if (info.reset) { return; }
				events.slice(-5).forEach(function(e) {
					var said = { name: e.name || tx("account.someone", {}, "Someone"), post: e.postTitle || tx("account.aPost", {}, "a post"), what: e.what || tx("account.booking", {}, "booking"), when: e.when };
					var note = null;
					if (e.kind === "reply") { note = [tx("account.noteReplyTitle", {}, "New reply"), tx("account.noteReply", said, "{name} replied to your comment on \u201c{post}\u201d.")]; }
					else if (e.kind === "newComment") { note = [tx("account.noteCommentTitle", {}, "New comment"), tx("account.noteComment", said, "{name} commented on \u201c{post}\u201d.")]; }
					else if (e.kind === "approved") { note = [tx("account.noteApprovedTitle", {}, "Comment approved"), tx("account.noteApproved", said, "Your comment on \u201c{post}\u201d is on the page now.")]; }
					else if (e.kind === "bookingApproved") { note = [tx("account.noteBookingTitle", {}, "Booking approved"), e.when ? tx("account.noteBookingOn", said, "Your {what} on {when} was approved.") : tx("account.noteBooking", said, "Your {what} was approved.")]; }
					else if (e.kind === "orderShipped") { note = [tx("account.noteShippedTitle", {}, "Order shipped"), tx("account.noteShipped", {}, "Your order is on its way.")]; }
					if (note) { loadNotify().then(function() { window.galaxieNotify(note[0], note[1], "success"); }); }
				});
			});
		};
		start();
		// The poller loads with the page's other scripts; it may not be there yet.
		if (!listening) { window.addEventListener("load", start); }
	}

	// ------------------------------------------------------------------------------------------------------- start

	// "Insert member detail" in a post (2026-11-19, members-only step 6): <span class="galaxieMemberDetail" data-detail="firstName">friend</span>.
	// The words the writer typed are what everyone else sees (and what feeds and emails show); a signed-in member sees their own
	// detail instead, put in as text so nothing in it can run. The page stays one cached copy for everyone.
	function fillMemberDetails() {
		$(".galaxieMemberDetail[data-detail]").each(function() {
			var el = $(this);
			if (el.data("galaxieFallback") === undefined) { el.data("galaxieFallback", el.text()); }
			var value = state.signedIn && state.details ? state.details[el.attr("data-detail")] : "";
			el.text(value ? String(value) : el.data("galaxieFallback"));
		});
	}
	$(document).on("galaxieMemberChanged", function(e, changed) { if (changed && !changed.signedIn) { fillMemberDetails(); } });

	function init(options) {
		baseUrl = options.baseUrl;
		proxyUrl = options.baseUrl + "/api";
		blogTitle = options.blogTitle || tx("signin.thisSite", {}, "this site");
		addStyles();
		var token = /[?&]memberSignIn=([a-f0-9]{64})/.exec(window.location.search);
		statusRequest = post("memberStatus").done(function(response) {
			if (!response || !response.enabled) { return; }
			watchForFields();
			state = { enabled: true, signedIn: response.signedIn === true, member: response.member || {}, csrf: response.csrf || "", accounts: response.accounts || [] };
			updateMenus();
			state.details = response.details || {};
			fillMemberDetails();
			$(document).trigger("galaxieMemberChanged", [state]);
			// Just back from signing in with Google, Microsoft... (once; ProxyController.cfc memberStatus, 2026-11-16).
			if (response.welcome && state.signedIn) { welcome(); }
			// Their own notifications (2026-11-16, owner): replies, new comments on posts they follow, their comment approved, their
			// booking approved, their order shipped. Only while Live Updates is on (the page then has galaxiePulse).
			if (state.signedIn && response.channel) { listen(String(response.channel)); }
			if (token) { completeSignIn(token[1]); return; }
			// The first Microsoft sign-in: a link was emailed to prove the address (memberAccountSignIn.cfm, owner 11-15).
			var checkEmail = /^#memberCheckEmail=([a-z]+)$/.exec(window.location.hash);
			if (checkEmail) {
				if (window.history && window.history.replaceState) { window.history.replaceState(null, "", currentPage()); }
				var service = { microsoft: "Microsoft", google: "Google", github: "GitHub" }[checkEmail[1]];
				var done = $('<button type="button" class="k-button k-primary"></button>').text(tx("js.buttonOK", {}, "OK"));
				var checkWindow = openWindow(tx("signin.checkEmailTitle", {}, "Check your email"), $("<div></div>")
					.append($("<p></p>").text(service ? tx("signin.checkEmailWith", { provider: service }, "We've just emailed you a link to finish signing in with {provider}. Click it and you're in. You only need to do this once.") : tx("signin.checkEmail", {}, "We've just emailed you a link to finish signing in. Click it and you're in. You only need to do this once.")))
					.append($("<p></p>").text(tx("signin.linkSpam", {}, "The link works once, for 15 minutes. If it doesn't come, look in your spam folder.")))
					.append($('<div class="galaxieMemberButtons"></div>').append(done)), 460);
				done.on("click", function() { checkWindow.close(); });
				return;
			}
			// "Create your account" from a booking or sign-up confirmation email (Members.cfc invitationHtml, 2026-10-17): the
			// sign-in window with their address filled in. It's after the # so it never reaches the server; cleared at once.
			var join = /^#memberJoin=(.+)$/.exec(window.location.hash);
			if (join) {
				if (window.history && window.history.replaceState) { window.history.replaceState(null, "", currentPage()); }
				if (!state.signedIn) {
					var joinEmail = "";
					try { joinEmail = decodeURIComponent(join[1]); } catch (error) { joinEmail = ""; }
					openSignIn(tx("signin.createAccount", {}, "Create your account to see all your bookings and sign-ups in one place. We'll email you a link that signs you in: no password needed."), /^[^@\s]+@[^@\s]+$/.test(joinEmail) ? joinEmail : "");
				}
			}
		});
	}

	// For other scripts (bookings, forms): the signed-in member, once known. callback(state)
	function whenKnown(callback) {
		if (statusRequest) { statusRequest.always(function() { callback(state); }); } else { callback(state); }
	}

	return { init: init, openSignIn: openSignIn, openAccount: openAccount, openReactions: openReactions, whenKnown: whenKnown };

})(jQuery);
