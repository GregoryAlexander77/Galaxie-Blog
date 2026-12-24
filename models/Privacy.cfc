/*
	Privacy: the blog's privacy page and the Google Analytics consent banner.
	2026-11-21: converted from tags to script (no change in what it does).
*/
component displayName="Privacy" output="false" hint="Privacy (5.0.x, 2026-10-31, owner): the blog's privacy page and the Google Analytics consent banner. The page is an ordinary page titled Privacy, made once - the first time the admin home is opened after this update - from what this blog actually collects and uses at that moment; the owner changes it like any page. Every blog's footer links to it. The banner shows only when Google Analytics is set up (Blog Options) and the owner hasn't switched it off; Google Analytics then loads only after a visitor agrees. Used through blog.cfc getPrivacy()." {

	public numeric function getPageId() output="false" hint="The privacy page's PostId, or 0 when there is none (never made, or removed)." {
		var id = val(application.events.getSetting(0, "privacyPostId", "0"));
		var found = [];
		if (id gt 0) {
			found = ormExecuteQuery("SELECT PostId FROM Post WHERE PostId = :id AND (Remove = :removed OR Remove IS NULL)", { id = id, removed = false });
		}
		return arrayLen(found) ? id : 0;
	}

	public string function getPageUrl() output="false" hint="The privacy page's address, or an empty string." {
		var id = getPageId();
		return id gt 0 ? application.blog.makeLink(id) : "";
	}

	public numeric function ensurePage(required numeric authorId) output="false" hint="Makes the privacy page once, for an owner signed in to the admin. A page already titled Privacy is used as it is. Never makes a second one, and never changes the page after it is made." {
		var id = getPageId();
		var existing = [];
		if (id gt 0 or arguments.authorId lte 0) { return id; }
		lock name="galaxiePrivacyPage_#application.applicationName#" type="exclusive" timeout="30" {
			id = getPageId();
			if (id eq 0) {
				// A page the owner already wrote, titled Privacy (or Privacy Policy), is the one used.
				existing = ormExecuteQuery("SELECT PostId FROM Post WHERE Title IN ('Privacy', 'Privacy Policy', 'Privacy policy') AND (Remove = :removed OR Remove IS NULL) ORDER BY PostId", { removed = false });
				if (arrayLen(existing)) {
					id = existing[1];
				} else {
					id = application.blog.posts.insertNewPost(postType = "page", author = arguments.authorId, title = "Privacy",
						description = "How " & application.BlogDbObj.getBlogTitle() & " handles your information.");
					application.blog.posts.savePost(postId = id, postType = "page", author = arguments.authorId, title = "Privacy",
						description = "How " & application.BlogDbObj.getBlogTitle() & " handles your information.", post = templateHtml(), released = true, emailSubscriber = false);
					// savePost releases only for someone allowed to release posts; the privacy page is always out.
					local.privacyPost = entityLoadByPK("Post", id);
					if (not isNull(local.privacyPost) and local.privacyPost.getReleased() neq 1) {
						local.privacyPost.setReleased(true);
						entitySave(local.privacyPost);
						ormFlush();
					}
				}
				application.events.setSetting(0, "privacyPostId", id);
				// The footer, which links to it, is a saved page part.
				application.blog.flushGalaxieCache(type = "all");
			}
		}
		return id;
	}

	public boolean function consentNeeded() output="false" hint="True when the consent banner shows: Google Analytics is set up and the owner hasn't switched the banner off (Blog Options)." {
		return len(trim(application.googleAnalyticsString ?: "")) gt 0 and application.events.getSetting(0, "analyticsConsentBanner", "1") neq "0";
	}

	//*****************************************************************************************************
	//	The starting text: what this blog collects, worded plainly. The owner changes it like any page.
	//******************************************************************************************************

	private string function templateHtml() output="false" {
		var title = encodeForHtml(application.BlogDbObj.getBlogTitle());
		var visitorMonths = val(application.monthsToRetainVisitorLog ?: 0);
		var logMonths = val(application.monthsToRetainAdminLog ?: 0);
		var uses = { forms: hasRows("WebForm"), bookings: hasRows("BookingType"), shop: hasRows("Product"), members: hasRows("BlogMember"), events: hasRows("BlogEvent") };
		var analytics = len(trim(application.googleAnalyticsString ?: "")) gt 0;
		// What visitors can do here, for the "Forms, bookings..." part: what they do, and its heading.
		var doing = [];
		var headings = [];
		var html = "";
		if (uses.forms) { arrayAppend(doing, "send a form"); arrayAppend(headings, "Forms"); }
		if (uses.bookings) { arrayAppend(doing, "book a time"); arrayAppend(headings, "bookings"); }
		if (uses.events) { arrayAppend(doing, "sign up for an event"); arrayAppend(headings, "events"); }
		if (uses.shop) { arrayAppend(doing, "place an order"); arrayAppend(headings, "orders"); }
		if (uses.members) { arrayAppend(headings, "accounts"); }
		if (arrayLen(headings)) { headings[1] = uCase(left(headings[1], 1)) & mid(headings[1], 2, 100); }
		// The text below keeps the line breaks the tag version wrote, so the page comes out the same.
		savecontent variable="html" {
			writeOutput("
<blockquote class=""k-notification-info""><p><b>This page was written for you by Galaxie Blog</b> from what your blog collects today. Please read it and change anything that doesn't fit your site. Then delete this note.</p></blockquote>
<p>This page explains what #title# collects when you visit, why, how long it's kept, and who else sees it. In short: we keep what we need to run the site, we don't sell it, and we delete it on a schedule.</p>
<h2>When you visit</h2>
<p>Like most websites, this one keeps a log of visits: your IP address, your browser (its ""user agent""), the page you opened, the site you came from, and the time. We use it to count visits, to see which pages are read, and to spot and block bots and abuse. ");
			if (visitorMonths gt 0) {
				writeOutput("Visits are deleted automatically after #visitorMonths# month");
				if (visitorMonths neq 1) { writeOutput("s"); }
				writeOutput(".");
			}
			writeOutput(" When something goes wrong on a page, the error is logged with the same details so it can be fixed");
			if (logMonths gt 0) {
				writeOutput("; error records are deleted after #logMonths# month");
				if (logMonths neq 1) { writeOutput("s"); }
			}
			writeOutput(".</p>
<h2>Cookies</h2>
<ul>
	<li><b>A session cookie</b> keeps your visit together from page to page. It doesn't follow you to other sites.</li>
	<li><b>Comment details:</b> if you check ""Remember me"" when you comment, your name, email address and website are kept in your browser for a year so you don't have to type them again. Uncheck it to forget them.</li>
	<li><b>Your theme</b>, if you pick one, is remembered in your browser.</li>
	");
			// The gauid cookie (2026-12-23, owner): set on a first visit while visitor logging is on (api/Visitors.cfc recordFirstVisit). Browsers show
			// its name in capitals. expires="NEVER" is 30 years on ColdFusion and Lucee.
			if (application.logVisitors and not application.blog.isOff("visitorTracking")) {
				writeOutput("<li><b>A visitor number</b> (a cookie named GAUID) recognizes your browser when you come back, so we can count visitors as well as visits, and so a like or dislike you give stays yours. The cookie holds only the number, and the visits in our log are kept under it.");
				if (uses.members and not application.blog.isOff("memberLink")) { writeOutput(" If you sign in to an account here, the number is linked to your account."); }
				writeOutput(" It's set to last 30 years, though many browsers delete it sooner, and you can delete it yourself at any time.</li>
	");
			}
			if (analytics) { writeOutput("<li><b>Google Analytics</b> cookies, only if you agree (see below).</li>"); }
			writeOutput("
</ul>
<h2>Comments</h2>
<p>When you leave a comment we keep your name, email address, website (if you give one) and the comment. Your name, website and comment are shown on the site; your email address is never shown. It's used to tell you about replies if you ask, and to show your picture: a coded version of your email address (not the address itself) is sent to <a href=""https://gravatar.com"" rel=""noopener"">Gravatar</a>, which returns the picture you set up there, if any.</p>
<h2>Email subscriptions</h2>
<p>If you subscribe, we keep your email address and use it only to send you new posts (and, if you ask, replies to a post you follow). Every email has a link to unsubscribe.</p>
");
			if (arrayLen(doing) or uses.members) {
				writeOutput("
<h2>#joinWords(headings, 'and')#</h2>
<p>");
				if (arrayLen(doing)) {
					writeOutput("When you #joinWords(doing, 'or')#, we keep what you enter so we can answer you and do what you asked");
					if (uses.shop) { writeOutput(", and for our records"); }
					writeOutput(".");
				}
				if (uses.members) { writeOutput(" If you create an account, we keep your name, email address and what you add to your profile; you sign in with a link we email you, so there's no password to store."); }
				writeOutput("</p>
");
				if (uses.bookings or uses.events or uses.shop) { writeOutput("<p>Payments are handled by <a href=""https://stripe.com/privacy"" rel=""noopener"">Stripe</a>. Your card details go straight to Stripe; we never see or store them.</p>"); }
				writeOutput("
");
			}
			writeOutput("
");
			if (analytics) {
				writeOutput("
<h2>Google Analytics</h2>
<p>With your permission, we use Google Analytics to understand how the site is used. It doesn't run until you agree, and you can change your mind at any time with the <b>Privacy choices</b> link at the bottom of every page. Google's own <a href=""https://policies.google.com/privacy"" rel=""noopener"">privacy policy</a> explains what it does with the data.</p>
");
			}
			writeOutput("
<h2>Content from other sites</h2>
<p>Some pages show things that load from other services, such as videos (YouTube, Vimeo), maps (Microsoft Azure Maps), fonts and code libraries from public content networks. When they load, your browser contacts those services directly, as with any website, and they see your IP address.</p>
<h2>What we don't do</h2>
<p>We don't sell or rent your information, and we don't share it except as described here or when the law requires it.</p>
<h2>Your choices</h2>
<p>You can ask to see the information we hold about you, have it corrected, or have it deleted. To ask, <a href=""#application.blogHostUrl#/?contact"">contact us</a>.</p>
<p><i>Last updated #application.blog.formatPageDate(application.blog.blogNow(), 'long')#.</i></p>
	");
		}
		return trim(html);
	}

	// "a", "a and b", "a, b and c"
	private string function joinWords(required array words, required string lastJoin) output="false" {
		var count = arrayLen(arguments.words);
		if (count eq 0) { return ""; }
		if (count eq 1) { return arguments.words[1]; }
		return arrayToList(arraySlice(arguments.words, 1, count - 1), ", ") & " " & arguments.lastJoin & " " & arguments.words[count];
	}

	private boolean function hasRows(required string tableName) output="false" hint="True when this blog has anything in a table (a feature it uses). False when the table is missing." {
		try {
			return queryExecute("SELECT COUNT(*) AS N FROM #arguments.tableName#", {}, { datasource: application.dsn }).N gt 0;
		} catch (any cfcatch) {
			return false;
		}
	}

}
