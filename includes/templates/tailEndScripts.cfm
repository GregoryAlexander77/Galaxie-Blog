<!--- Let the users scroll down to see the whole image. --->
<br/><br/><br/><br/><br/><br/><br/><br/><br/><br/><br/><br/><br/><br/><br/>
<br/><br/><br/><br/><br/><br/><br/><br/><br/><br/><br/><br/><br/><br/><br/>
<br/><br/><br/><br/><br/><br/><br/><br/><br/><br/><br/><br/><br/><br/><br/>
			
<!--- Include tail end scripts. --->
<script>
	<!--- Lazy load the images. --->
	deferimg('img.fade', 100, 'lazied', function(img) {
		img.onload = function() {
			img.className+=' shown';
		}
	});
</script>

<!-- PrismJs (our code hightlighter) is only downloaded when the page has code to highlight. See galaxieLoader in head.cfm. -->
<script type="<cfoutput>#scriptTypeString#</cfoutput>">
	// These are the same elements that Prism highlights by default
	if ($('code[class*="language-"], [class*="language-"] code, code[class*="lang-"], [class*="lang-"] code').length) {
		galaxieLoader.prism();
	}
</script>

<!-- Tabs in a post or page (2026-11-19) are only downloaded when the page has some. See assets/js/galaxieTabs.js. -->
<script type="<cfoutput>#scriptTypeString#</cfoutput>">
	if ($('.galaxieTabs').length) {
		galaxieLoader.tabs(function() { galaxieTabs.init(); });
	}
</script>

<!-- Forms placed in a post or page (2026-10-13) are only downloaded when the page has one. See assets/js/webForms.js. -->
<script type="<cfoutput>#scriptTypeString#</cfoutput>">
	if ($('.galaxieWebForm[data-webform], .galaxieWebFormList[data-webform]').length) {
		galaxieLoader.webForms(function() {
			galaxieWebForms.init({ baseUrl: '<cfoutput>#application.baseUrl#</cfoutput>' });
		});
	}
	// The cancel link in an event RSVP confirmation (?manageRsvp=<token>, 2026-10-15) opens the sign-up on whatever page it lands.
	// Back from Stripe for a paid event: ?rsvpCheckout=<session> after paying, ?rsvpCancelled=<token> after going back.
	(function() {
		var paid = /[?&]rsvpCheckout=(cs_[A-Za-z0-9_]+)/.exec(window.location.search);
		var cancelled = /[?&]rsvpCancelled=([a-f0-9]{64})/.exec(window.location.search);
		if (paid || cancelled) {
			galaxieLoader.webForms(function() {
				galaxieWebForms.rsvpCheckoutReturn({ session: paid ? paid[1] : "", cancelled: cancelled ? cancelled[1] : "" }, { baseUrl: '<cfoutput>#application.baseUrl#</cfoutput>' });
			});
		}
	})();
	(function() {
		var match = /[?&]manageRsvp=([a-f0-9]{64})/.exec(window.location.search);
		if (match) {
			galaxieLoader.webForms(function() {
				galaxieWebForms.manageRsvp(match[1], { baseUrl: '<cfoutput>#application.baseUrl#</cfoutput>' });
			});
		}
	})();
</script>

<!--- A signed-in administrator (2026-10-28): the person icon in the top menu opens a small menu - Administration and Log out -
instead of going straight to the administrative site. Added here, outside the cached menu (navigationMenu.cfm). --->
<cfif application.Udf.isLoggedIn()>
<!--- Notifications (2026-11-16, owner): galaxieNotify(title, message, type), for signed-in administrators only for now. See assets/js/galaxieNotify.js. --->
<!--- The same type as the scripts around it, so it waits for jQuery and Kendo like they do. --->
<cfscript>
	try {
		galaxieNotifyJsVersion = dateTimeFormat(getFileInfo(expandPath(application.baseUrl & "/assets/js/galaxieNotify.js")).lastModified, "yyyymmddHHnnss");
	} catch (any cfcatch) {
		galaxieNotifyJsVersion = application.blog.getVersion();
	}
</cfscript>
<script type="<cfoutput>#scriptTypeString#</cfoutput>" src="<cfoutput>#application.baseUrl#/assets/js/galaxieNotify.js?v=#encodeForUrl(galaxieNotifyJsVersion)#</cfoutput>"></script>
<script type="<cfoutput>#scriptTypeString#</cfoutput>">galaxieNotify.init({ baseUrl: "<cfoutput>#jsStringFormat(application.baseUrl)#</cfoutput>" });</script>
<script type="<cfoutput>#scriptTypeString#</cfoutput>">
	$(function () {
		$("li.galaxieAdminMenuItem").each(function () {
			var li = $(this), menu = li.closest("ul.k-menu").data("kendoMenu");
			if (!menu || li.data("galaxieAdminItems")) { return; }
			li.data("galaxieAdminItems", true);
			menu.append([
				{ text: "Administration", url: "<cfoutput>#application.baseUrl#/admin/</cfoutput>" },
				{ text: "Log out", url: "<cfoutput>#application.baseUrl#/admin/?logout=1</cfoutput>" }
			], li);
			// A click on the icon opens the menu (a phone or tablet has no hover); the items themselves still go where they say.
			li.children(".k-link, a").first().on("click", function (e) {
				e.preventDefault();
				menu.open(li);
			});
		});
	});
</script>
</cfif>

<!--- Live updates (2026-11-07, Blog Options > Live Updates): new comments appear on the page as they come in. The poller only
starts when something on the page shows comments (assets/js/galaxieLiveComments.js). --->
<cfset liveUpdateSettings = application.blog.visitors.getLiveUpdates()>
<cfif liveUpdateSettings.on and not application.includeDisqus>
<!--- With the files' dates (2026-11-16), so a browser picks up a changed copy instead of the one it kept. --->
<cfscript>
	try {
		liveJsVersion = dateTimeFormat(getFileInfo(expandPath(application.baseUrl & "/assets/js/galaxieLiveComments.js")).lastModified, "yyyymmddHHnnss")
		& dateTimeFormat(getFileInfo(expandPath(application.baseUrl & "/assets/js/galaxiePulse.js")).lastModified, "HHnnss");
	} catch (any cfcatch) {
		liveJsVersion = application.blog.getVersion();
	}
</cfscript>
<script src="<cfoutput>#application.baseUrl#/assets/js/galaxiePulse.js?v=#encodeForUrl(liveJsVersion)#</cfoutput>" defer></script>
<script src="<cfoutput>#application.baseUrl#/assets/js/galaxieLiveComments.js?v=#encodeForUrl(liveJsVersion)#</cfoutput>" defer></script>
<script>
	document.addEventListener("DOMContentLoaded", function () {
		if (!window.galaxiePulse || !window.galaxieLiveComments) { return; }
		galaxiePulse.init({ url: "<cfoutput>#application.baseUrl#</cfoutput>/api/pulse.cfm", seconds: <cfoutput>#liveUpdateSettings.seconds#</cfoutput> });
		galaxieLiveComments.start("<cfoutput>#application.baseUrl#</cfoutput>");
	});
</script>
<cfif application.Udf.isLoggedIn()>
<!--- Admin notifications (2026-11-16, owner): a new comment, someone following a post's comments, a new subscriber, a post emailed to
the subscribers, or one of the blog's posts new on cfblogs.org, on every
page a signed-in admin has open. They come on the admin:activity channel (blog.cfc adminActivity), which only admins can read. --->
<!--- The kinds this admin turned off in their User Profile (Notifications panel), and the ones their role doesn't open, are skipped (models/NotificationSettings.cfc). --->
<cfscript>
	notifyOff = [];
	try {
		notifyOff = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".models.NotificationSettings" : "models.NotificationSettings").init().getSkipped(val(application.blog.users.getUserIdByUserName(session.userName ?: "")), session.capabilityList ?: "", session.roles ?: "");
	} catch (any cfcatch) {
	}
</cfscript>
<script>
	document.addEventListener("DOMContentLoaded", function () {
		if (!window.galaxiePulse) { return; }
		var off = <cfoutput>#serializeJSON(notifyOff)#</cfoutput>;
		galaxiePulse.subscribe("admin:activity", function (events, info) {
			if (info.reset || typeof window.galaxieNotify !== "function") { return; }
			events.filter(function (e) { return off.indexOf(e.kind) < 0; }).slice(-5).forEach(function (e) {
				var on = e.postTitle ? " " + String.fromCharCode(8220) + e.postTitle + String.fromCharCode(8221) : ""; // Curly quotes by number: the server may not read this file as UTF-8.
				if (e.kind === "comment") {
					galaxieNotify(e.approved ? "New comment" : "New comment to approve",
						(e.name || "Someone") + " commented on" + on + "." + (e.approved ? "" : " It's waiting for your approval."), "info");
				} else if (e.kind === "follow") {
					galaxieNotify("New follower", (e.name || e.email || "Someone") + " will get the new comments on" + on + ".", "info");
				} else if (e.kind === "subscriber") {
					galaxieNotify("New subscriber", (e.email || "Someone") + " subscribed to " + (on ? on.substring(1) : "the blog") + ".", "info");
				} else if (e.kind === "postEmail") {
					galaxieNotify("Post emailed", on.substring(1) + " was emailed to " + e.count + (e.count == 1 ? " subscriber." : " subscribers."), "info");
				} else if (e.kind === "accessRequest") {
					galaxieNotify("Access requested", (e.name || e.email || "A member") + " asked to read" + on + ". Add them in Member Groups.", "info");
				} else if (e.kind === "webhookFailing") {
					galaxieNotify("A webhook isn't getting through", "The webhook \u201c" + (e.name || "") + "\u201d to " + (e.host || "another service") + " has failed for a day. See Integrations.", "info");
				} else if (e.kind === "pluginOff") {
					galaxieNotify("A plugin was turned off", "The plugin \u201c" + (e.name || "") + "\u201d failed when the blog started, so it was turned off. See Plugins.", "info");
				} else if (e.kind === "pluginNotice") {
					galaxieNotify(e.title || "A notice from a plugin", e.message || "", "info");
				} else if (e.kind === "release") {
					// Release approval and quick mode (2026-12-19h, models/services/ReleaseApproval.cfc): the words come with the event.
					galaxieNotify(e.title || "Release approval", e.message || "", e.what === "quickOn" ? "warning" : "info");
				} else if (e.kind === "cfblogs") {
					galaxieNotify("On cfblogs", "Your post" + on + " is on cfblogs.org.", "info");
				} else if (e.kind === "booking") {
					galaxieNotify(e.pending ? "New booking to approve" : "New booking",
						(e.name || "Someone") + " booked " + (e.what || "a time") + (e.when ? " for " + e.when : "") + "." + (e.pending ? " It's waiting for your approval." : ""), "info");
				} else if (e.kind === "signup") {
					galaxieNotify("Event sign-up", (e.name || "Someone") + " signed up for" + on + (Number(e.count) > 1 ? ", for " + e.count + " people." : "."), "info");
				} else if (e.kind === "order") {
					galaxieNotify("New order", (e.name || "Someone") + " ordered " + e.count + (Number(e.count) === 1 ? " item" : " items") + (e.total ? ", " + e.total : "") + ".", "info");
				} else if (e.kind === "form") {
					galaxieNotify("Form message", "A new message" + (e.what ? " from the " + e.what + " form" : "") + (e.name ? " from " + e.name : "") + ".", "info");
				} else if (e.kind === "errors") {
					// Errors fade too (owner): 15 seconds, a little longer than the rest.
					var n = Number(e.count) || 1, kinds = Number(e.kinds) || 1;
					galaxieNotify(n === 1 ? "An error" : n + " errors",
						(n > 1 && kinds === 1 ? "The same error " + n + " times: " : (n > 1 ? kinds + " different errors. The newest: " : "")) + (e.latest || "") + " See the Error Log.",
						"error", { seconds: 15 });
				}
			});
		});
	});
</script>
</cfif>
</cfif>

<!--- Member accounts (2026-10-15): "Sign in" in the menu, and the page an emailed sign-in link opens. Only when the owner has turned them on in Blog Options. See assets/js/members.js. --->
<!--- Not on the admin pages (owner 11-16): members can't use the admin site, and a member signing in from its sign-in page came
back to that page, signed in as a member with their picture in the menu. --->
<cfif structKeyExists(application, "members") and application.members.isEnabled() and left(cgi.script_name, len(application.baseUrl & "/admin/")) neq application.baseUrl & "/admin/">
<script type="<cfoutput>#scriptTypeString#</cfoutput>">
	galaxieLoader.members(function() {
		galaxieMembers.init({ baseUrl: '<cfoutput>#application.baseUrl#</cfoutput>', blogTitle: <cfoutput>#serializeJson(application.BlogDbObj.getBlogTitle())#</cfoutput> });
	});
</script>
</cfif>

<!--- Author cards (2026-10-16): a byline or an event organizer marked class="galaxiePersonLink" data-person="user:5" opens the
person's card - picture, biography, links and a contact form that emails them (includes/windows/personCard.cfm). Without
JavaScript the link still goes to their posts or website. --->
<script type="<cfoutput>#scriptTypeString#</cfoutput>">
	function galaxieOpenPersonCard(person, name) {
		if (!$.fn.kendoWindow || !/^(user|guest):[0-9]+$/.test(person || "")) { return false; }
		try { $("#personCardWindow").data("kendoWindow").destroy(); } catch (error) {}
		$("#personCardWindow").remove();
		$(document.body).append('<div id="personCardWindow"></div>');
		$("#personCardWindow").kendoWindow({
			title: name || <cfoutput>"#encodeForJavaScript(application.blog.t('menu.about'))#"</cfoutput>,
			actions: ["Close"],
			modal: false,
			resizable: <cfif session.isMobile>false<cfelse>true</cfif>,
			draggable: <cfif session.isMobile>false<cfelse>true</cfif>,
			width: <cfif session.isMobile>"95%"<cfelse>"640px"</cfif>,
			height: <cfif session.isMobile>"90%"<cfelse>"85%"</cfif>,
			iframe: false,
			content: "<cfoutput>#application.baseUrl#</cfoutput>/includes/windows/personCard.cfm?person=" + encodeURIComponent(person),
			close: function() { $("#personCardWindow").data("kendoWindow").destroy(); }
		}).data("kendoWindow").center().open();
		return true;
	}
	$(document).on("click", "a.galaxiePersonLink[data-person]", function(e) {
		if (galaxieOpenPersonCard($(this).attr("data-person"), $.trim($(this).text()))) { e.preventDefault(); }
	});
</script>

<!-- Bookings placed in a post or page (2026-10-14) are only downloaded when the page has one. See assets/js/bookings.js. -->
<script type="<cfoutput>#scriptTypeString#</cfoutput>">
	if ($('.galaxieBooking[data-booking]').length) {
		galaxieLoader.bookings(function() {
			galaxieBookings.init({ baseUrl: '<cfoutput>#application.baseUrl#</cfoutput>' });
		});
	}
	// Back from Stripe's payment page (2026-10-15): ?bookingCheckout=<session> after paying, ?bookingCancelled=<token> after going back.
	(function() {
		var paid = /[?&]bookingCheckout=(cs_[A-Za-z0-9_]+)/.exec(window.location.search);
		var cancelled = /[?&]bookingCancelled=([a-f0-9]{64})/.exec(window.location.search);
		var balance = /[?&]payBalance=([a-f0-9]{64})/.exec(window.location.search);
		if (balance) {
			galaxieLoader.bookings(function() {
				galaxieBookings.payBalance(balance[1], { baseUrl: '<cfoutput>#application.baseUrl#</cfoutput>' });
			});
			return;
		}
		if (paid || cancelled) {
			galaxieLoader.bookings(function() {
				galaxieBookings.checkoutReturn({ session: paid ? paid[1] : "", cancelled: cancelled ? cancelled[1] : "" }, { baseUrl: '<cfoutput>#application.baseUrl#</cfoutput>' });
			});
		}
	})();
	// The shop (2026-10-21): only downloaded when the page has a product, the visitor's cart has something in it (its button then
	// shows on every page), or they come back from Stripe (?shopCheckout=<session> after paying, ?shopCancelled=<token> after
	// going back). See assets/js/shop.js.
	(function() {
		var paid = /[?&]shopCheckout=(cs_[A-Za-z0-9_]+)/.exec(window.location.search);
		var cancelled = /[?&]shopCancelled=([a-f0-9]{64})/.exec(window.location.search);
		var hasCart = false;
		try { hasCart = (window.localStorage.getItem("galaxieShopCart") || "[]").length > 2; } catch (e) {}
		if (!paid && !cancelled && !hasCart && !$('.galaxieProduct[data-product]').length) { return; }
		galaxieLoader.shop(function() {
			galaxieShop.init({ baseUrl: '<cfoutput>#application.baseUrl#</cfoutput>' });
			if (paid || cancelled) {
				galaxieShop.checkoutReturn({ session: paid ? paid[1] : "", cancelled: cancelled ? cancelled[1] : "" }, { baseUrl: '<cfoutput>#application.baseUrl#</cfoutput>' });
			}
		});
	})();
	// The Documents block (2026-12-17): only downloaded when the page has one. It lists what this visitor may open. See assets/js/documents.js.
	if ($('.galaxieDocuments[data-documents]').length) {
		galaxieLoader.documents(function() {
			galaxieDocuments.init({ baseUrl: '<cfoutput>#application.baseUrl#</cfoutput>' });
		});
	}
	// A visitor's "Cancel or change this booking" link (?manageBooking=<token>) opens their booking on whatever page it lands.
	(function() {
		var match = /[?&]manageBooking=([a-f0-9]{64})/.exec(window.location.search);
		if (match) {
			galaxieLoader.bookings(function() {
				galaxieBookings.manage(match[1], { baseUrl: '<cfoutput>#application.baseUrl#</cfoutput>' });
			});
		}
	})();
</script>

<!--- When the page has been loaded, fade in the menu's. --->
<script type="<cfoutput>#scriptTypeString#</cfoutput>">
	// Show the topMenu
	$('#topMenu').css('visibility', 'visible');	
	// The follow icons in the header only show beside a menu that shows (placeFollow in topMenu.cfm), so they're placed again now: on a
	// page with slow scripts (the admin pages) the menu shows after the last time they were placed, and they stayed hidden (owner, 2026-12-17).
	if (window.galaxieCompactMenus) { galaxieCompactMenus(); }
	
	// Keep the footer as wide as the main flex container ('mainBlog'). This used to be set once, when the page loaded: when the
	// window was resized or the main container changed width afterwards (for example around a sign-in window), the footer kept
	// its old width and sat out of line with the page (2026-11-04). Now it follows the main container whenever it changes size.
	function galaxieSyncFooterWidth() {
		var parentContainerWidth = $("#mainBlog").width();
		if (parentContainerWidth) {
			$("#footerDiv").width(parentContainerWidth);
		}
	}
	galaxieSyncFooterWidth();
	if (window.ResizeObserver && document.getElementById("mainBlog")) {
		new ResizeObserver(galaxieSyncFooterWidth).observe(document.getElementById("mainBlog"));
	} else {
		$(window).on("resize", galaxieSyncFooterWidth);
	}
	
	// Listeners 
	// Script to show the sticky header when a certain scroll position has been reached (i.e. the navigation menu that is shown at the top of the page when you scroll down a little bit).
	$(document).scroll(function() {
		var y = $(this).scrollTop();
		// If the user has scrolled down 40 pixels...
		if (y > 40) {
			// Display the fixed nav menu
			$('#fixedNavMenu').css('visibility', 'visible');
			// And fade it in 
			$('#fixedNavHeader').fadeIn();
		} else { // or if the user had scrolled up, or is at the top of the page...
			$('#fixedNavHeader').fadeOut();
		}
	});	
	
</script>

<script type="<cfoutput>#scriptTypeString#</cfoutput>">
	// Initialize plyr on the videos. Plyr is only downloaded when the page has a video. See galaxieLoader in head.cfm.
	if ($('video').length) {
		galaxieLoader.plyr(function() {
			const players = Plyr.setup('video', { captions: { active: true } });
			// Expose player so it can be used from the console
			window.players = players;
		});
	}
</script>

<!--- Vanta.js (vantajs.com) is only downloaded when the page actually has a live-animation placeholder to fill -
same "don't pay for what you don't use" pattern as Prism/Plyr just above. Renderer.cfc's isSinglePostPage gating
(see getHeroFallbackHtml()/renderEnclosure()) already guarantees at most one [data-animation-effect] element can
ever exist on any page - this never runs on a card/grid page or on mobile, since those contexts always resolve to
the generated gradient fallback instead. 2026-10-03: renamed from [data-vanta-effect]/[data-vanta-options]/
galaxieLoader.vantaEngine() while still dev-only/unmigrated. --->
<script type="<cfoutput>#scriptTypeString#</cfoutput>">
	(function() {
		var animationEl = document.querySelector('[data-animation-effect]');
		if (!animationEl) { return; }
		<!--- Respect the visitor's own OS/browser-level motion preference - a continuous WebGL/canvas render loop
		is exactly the kind of thing prefers-reduced-motion exists to let people opt out of, and it costs nothing
		to check before ever loading Three.js/p5.js for a visitor who's asked not to see it. --->
		if (window.matchMedia && window.matchMedia('(prefers-reduced-motion: reduce)').matches) { return; }
		var effect = animationEl.getAttribute('data-animation-effect');
		var options = {};
		try { options = JSON.parse(animationEl.getAttribute('data-animation-options') || '{}'); } catch(e) {}
		<!--- The animation draws a new picture about 60 times a second for as long as the page is open (2026-12-07, Lighthouse).
		On a computer without a graphics card (Lighthouse and PageSpeed Insights use one, and so do some office computers and
		virtual desktops) the processor draws every picture itself, the page never rests, and PageSpeed Insights measured 4 to 21
		seconds of Total Blocking Time on a post with an animation. So: it stops on the third picture when the browser draws
		without a graphics card, when three of the first 120 pictures each take more than 40 ms, and when the first 60 take more
		than 12 ms each on average (a computer with a graphics card takes 1 or 2); the last picture stays. It
		pauses while it is scrolled out of sight. And it starts when the browser has nothing else to do, after the page has loaded. --->
		function keepItLight(anim) {
			if (!anim || typeof anim.animationLoop !== 'function') { return; }
			var draw = anim.animationLoop, frames = 0, slowFrames = 0, drawTime = 0, stopped = false, hidden = false, running = true, software = false;
			try {
				var gl = anim.renderer && anim.renderer.getContext && anim.renderer.getContext();
				var info = gl && gl.getExtension('WEBGL_debug_renderer_info');
				software = /swiftshader|llvmpipe|softpipe|software|basic render/i.test(info ? String(gl.getParameter(info.UNMASKED_RENDERER_WEBGL)) : '');
			} catch (e) {}
			<!--- Vanta asks for the next picture with requestAnimationFrame(this.animationLoop), so this takes its place. --->
			anim.animationLoop = function() {
				if (stopped || hidden) { running = false; return; }
				var start = performance.now();
				draw.apply(anim, arguments);
				frames++;
				var took = performance.now() - start;
				if (frames <= 120 && took > 40) { slowFrames++; }
				if (frames <= 60) { drawTime += took; }
				if ((software && frames >= 3) || slowFrames >= 3 || (frames === 60 && drawTime / 60 > 12)) {
					stopped = true;
					if (anim.req) { window.cancelAnimationFrame(anim.req); anim.req = null; }
					running = false;
				}
			};
			<!--- A new window size empties the canvas: draw the last picture again (Vanta's own resize runs first). --->
			window.addEventListener('resize', function() {
				if (stopped) { window.requestAnimationFrame(function() { draw.call(anim); }); }
			});
			if ('IntersectionObserver' in window) {
				new IntersectionObserver(function(entries) {
					hidden = !entries[entries.length - 1].isIntersecting;
					if (!hidden && !stopped && !running) { running = true; anim.prevNow = performance.now(); anim.animationLoop(); }
				}).observe(animationEl);
			}
		}
		function startAnimation() {
		galaxieLoader.heroAnimationEngine(effect, function() {
			var vantaOptions = {el: animationEl, mouseControls: false, touchControls: false, gyroControls: false};
			<!--- 2026-10-03: only color values (saved as "#hex" strings) need the hex-to-number conversion -
			speed, and the newer per-effect numeric/boolean options (shininess, waveHeight, waveSpeed, zoom,
			points, maxDistance, spacing, showDots), are already genuine numbers/booleans straight out of
			JSON.parse() above, so a typeof check tells them apart with no hardcoded key list to keep in sync
			with heroAnimationEditor.cfm's own options. --->
			Object.keys(options).forEach(function(key) {
				vantaOptions[key] = (typeof options[key] === 'string') ? parseInt(options[key].replace('#', ''), 16) : options[key];
			});
			<!--- 2026-10-03: BIRDS' colorMode and CLOUDS2's texturePath never go through the saved-options
			pipeline above - see heroAnimationEditor.cfm's applyEffectSpecificVantaOptions() for why. Keep this
			block in sync with that function and preview/heroAnimation.cfm's own copy if either effect's
			handling ever changes. --->
			if (effect === 'BIRDS') {
				vantaOptions.colorMode = 'varianceGradient';
			} else if (effect === 'CLOUDS2') {
				vantaOptions.texturePath = '<cfoutput>#application.baseUrl#</cfoutput>/assets/libs/vanta/noise.png';
			}
			if (window.VANTA && window.VANTA[effect]) {
				keepItLight(window.VANTA[effect](vantaOptions));
			}
		});
		}
		if (window.requestIdleCallback) { window.requestIdleCallback(startAnimation, { timeout: 2000 }); } else { setTimeout(startAnimation, 200); }
	})();
</script>
<!--- Disqus tail end script to enable the number of page views and the comment count. Only include this when we are looking at the blog. Disqus comments are obviously not going to be available in the admin page! --->
<cfif application.includeDisqus and pageTypeId eq 1>
<script id="dsq-count-scr" type="<cfoutput>#scriptTypeString#</cfoutput>" src="//<cfoutput>#application.disqusBlogIdentifier#</cfoutput>.disqus.com/count.js" async></script>
</cfif>
<!--- The site's custom code for the end of the page (Themes window, Custom code), set in pageSettings.cfm. --->
<cfif includeCustomCode and len(trim(tailEndScripts))><cfoutput>#tailEndScripts#</cfoutput></cfif>
<!--- A first visit (2026-11-19, visitorTracking.cfm): the server saved nothing for a visitor without the gauid cookie. The browser
records the visit now that the page has loaded (ProxyController.cfc recordFirstVisit), which also sets the cookie. Bots that don't
run JavaScript never send it, so they leave no visitor rows. Written per request, outside the page cache. --->
<cfif structKeyExists(request, "galaxieFirstVisit")>
<script>
	(function () {
		try {
			var data = new URLSearchParams();
			data.append("postId", "<cfoutput>#val(request.galaxieFirstVisit.postId)#</cfoutput>");
			data.append("home", "<cfoutput>#request.galaxieFirstVisit.home ? 'true' : 'false'#</cfoutput>");
			data.append("referrer", document.referrer || "");
			data.append("screenWidth", String(window.screen ? screen.width : ""));
			data.append("screenHeight", String(window.screen ? screen.height : ""));
			data.append("page", location.pathname + location.search);
			fetch("<cfoutput>#application.baseUrl#</cfoutput>/api/Visitors.cfc?method=recordFirstVisit", { method: "POST", body: data, credentials: "same-origin", keepalive: true });
		} catch (e) {}
	})();
</script>
</cfif>
