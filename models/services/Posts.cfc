component displayName="Posts" output="true" hint="Posts and pages: reading, saving, scheduling and deleting them, related posts, the hero settings saved on a post, popular posts and JSON-LD. Split out of Galaxie.cfc (2026-11-22); reached as application.blog.posts." {
	// What every service shares (galaxieServiceShared.cfm, 2026-12-09: included instead of extending a base component, which made
	// every call with named arguments slow on Adobe ColdFusion).
	include "galaxieServiceShared.cfm";

	public void function clearMovingHeroOnPost(required any post hint="A Post entity.") output="false" hint="Takes the post's own moving hero (its scene post-hero-{postId}) off a Post entity that is getting a picture, video, map, carousel, gradient or animation hero (last hero wins, owner 11-05) (11-05, owner: a post had both, and the moving hero hid the new picture). Changes the entity's header only, so it saves with the caller's own entitySave, inside the caller's transaction. A full-page scene is left alone." {
		var header = arguments.post.getPostHeader() ?: "";
		var movingHeroDirective = "\s*<galaxieScene>\s*post-hero-" & arguments.post.getPostId() & "\s*</galaxieScene>";
		if (reFindNoCase(movingHeroDirective, header)) {
			arguments.post.setPostHeader(trim(reReplaceNoCase(header, movingHeroDirective, "", "all")));
		}
	}

	public boolean function applyLastHeroWins(required any post hint="A Post entity.", required string newKind) output="false" hint="Last hero wins (owner, 11-05 and 11-06; the hero pipeline's write side): call on a Post entity that is getting a new hero, before the caller's own entitySave (inside its transaction). Takes every other hero off the post: the picture or video, the map, the carousel, the gradient, the animation and the post's own moving hero. Kept: the cover, the video's own cover and captions (they go with the video), a full-page scene on top, and anything else typed into the post header. The hero text (heading, second line and their look) stays when the new hero shows it (a picture, gradient or animation) and is removed when it can't (a video, map, carousel or moving hero; the Moving hero window starts from it instead). newKind: picture, video, map, carousel, gradient, animation, movingHero, or media (a picture or video: read from the post's EnclosureMedia, which the caller has set). Returns true when anything came off." {
		// One pipeline for every hero (2026-12-09): models/services/Heroes.cfc does this for posts and Page Collections alike.
		return variables.blog.heroes.applyLastHeroWins(arguments.post, arguments.newKind, "post");
	}

	// //*****************************************************************************************
	// 	Galaxie Cache functions
	// //******************************************************************************************

	public string function getRelatedPostIdList(required numeric postId) output="false" hint="Returns a list of the id's of the posts that are related to a post. Posts are related in both directions, so this returns the posts that this post points to and the posts that point to this post. Unlike getRelatedPosts this does not care whether the posts are released. This is used to find the cached pages that show this post in their list of related posts." {
		var relatedPostIdList = "";
		var getRelated = [];
		var i = 0;
		cfquery(name="getRelated", dbtype="hql") {
			writeOutput(" SELECT new Map (
				RelatedPost.PostRef as PostRef,
				RelatedPost.RelatedPostRef as RelatedPostRef
				)
				FROM RelatedPost as RelatedPost
				WHERE RelatedPost.PostRef = #arguments.postId#
				OR RelatedPost.RelatedPostRef = #arguments.postId# ");
		}
		if (application.oracleEmptyText ?: false) { getRelated = application.emptyTextObj.fix(getRelated); }
		cfloop(from="1", to=arrayLen(getRelated), index="i") {
			// Add the post on the other side of the relation
			if (getRelated[i]["PostRef"] eq arguments.postId) {
				relatedPostIdList = listAppend(relatedPostIdList, getRelated[i]["RelatedPostRef"]);
			} else {
				relatedPostIdList = listAppend(relatedPostIdList, getRelated[i]["PostRef"]);
			}
		}
		return listRemoveDuplicates(relatedPostIdList);
	}

	// //************************************************************************************************************
	// 		Calendar functions
	// //**************************************************************************************************************

	string function getActiveDays(required numeric year, required numeric month) output="false" hint="Returns a list of unique days that have at least one post." {
		var Data = "[]";
		var dtMonth = createDateTime(arguments.year,arguments.month,1,0,0,0);
		var dtEndOfMonth = createDateTime(arguments.year,arguments.month,daysInMonth(dtMonth),23,59,59);
		var days = "";
		var posted = "";
		cfquery(name="Data", dbtype="hql") {
			writeOutput(" SELECT DISTINCT
				new Map (Post.DatePosted as DatePosted)
				FROM Post as Post
				WHERE
				DatePosted >= ");
			cfqueryparam(value=dtMonth, cfsqltype="cf_sql_timestamp");
			writeOutput(" AND DatePosted <= ");
			cfqueryparam(value=dtEndOfMonth, cfsqltype="cf_sql_timestamp");
			writeOutput(" AND (IsPage = ");
			cfqueryparam(value="0", cfsqltype="cf_sql_bit");
			writeOutput(" OR IsPage IS NULL) #variables.blog.shownLanguagesHql()# ");
		}
		if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
		// Prepare the list.
		param name="local.daysThatHavePosts" default="" type="string";
		// Loop through the data
		cfloop(from="1", to=arrayLen(Data), index="i") {
			if (i lt arrayLen(Data)) {
				// Note: the query may have duplicate dates if more than one post was made during the day. Since we can't extract and group by the day in HQL (at least I don't  know how to do this), I am going to inspect the value and make sure that it is not already in the list before putting it in.
				if (not daysThatHavePosts contains day(Data[i]["DatePosted"])) {
					// Convert the date into a day and stuff it into the list and append a comma.
					daysThatHavePosts = daysThatHavePosts & day(Data[i]["DatePosted"]) & ",";
				}
			} else {
				if (not daysThatHavePosts contains day(Data[i]["DatePosted"])) {
					// This is the last element in the array. We don't  need a comma here.
					daysThatHavePosts = daysThatHavePosts & day(Data[i]["DatePosted"]);
				}
			}
		}
		return daysThatHavePosts;
	}

	private string function hqlDate(required string part hint="year, month or day", required string expression hint="An HQL date expression, or now for today's date") output="false" hint="An HQL year(), month() or day() (2026-12-21). SQLite has no such functions, and Hibernate's SQLite dialect doesn't put them into its words: there the number comes from strftime, and today's from ColdFusion (current_date isn't known to its HQL either)." {
		var formats = { "year": "%Y", "month": "%m", "day": "%d" };
		// Apache Derby has year(), month() and day(), but its HQL doesn't know current_date() either.
		if (arguments.expression eq "now" and listFindNoCase("sqlite,apacheDerby", application.databaseType ?: "")) {
			return arguments.part eq "year" ? year(now()) : (arguments.part eq "month" ? month(now()) : day(now()));
		}
		if ((application.databaseType ?: "") eq "sqlite") {
			return "cast(strftime('#formats[arguments.part]#', #arguments.expression#) as integer)";
		}
		return arguments.part & "(" & (arguments.expression eq "now" ? "current_date()" : arguments.expression) & ")";
	}

	private string function searchPostIdsSqlServer(required string searchTerms) output="false"
			hint="SQL Server (2026-12-21): the ids of the posts whose title, body or more body has the words, as a list for IN (0 when none). The text columns are Unicode (DatabaseUpdater.cfc ensureSqlServerUnicode), and SQL Server's LIKE on Unicode text with the usual collation is about five times slower than on varchar; comparing the lower-case text by its code points (BIN2) is as fast as before, and finds the same posts (case is ignored, accents count, as with the usual collation)." {
		var term = "%" & lCase(arguments.searchTerms) & "%";
		var found = queryExecute("
			SELECT PostId FROM Post
			WHERE LOWER(Title) COLLATE Latin1_General_100_BIN2 LIKE :term
				OR LOWER(Body) COLLATE Latin1_General_100_BIN2 LIKE :term
				OR LOWER(MoreBody) COLLATE Latin1_General_100_BIN2 LIKE :term",
			{ term: { value: term, cfsqltype: "cf_sql_varchar" } }, { datasource: application.dsn });
		return found.recordCount ? valueList(found.PostId) : "0";
	}

	public array function getArchives(numeric archiveYears="0" hint="Number of years back to pull archives for. This helps limit the result set that can be returned") output="false" hint="I return a query containing all of the past months/years that have entries along with the entry count" {
		var Data = "[]";
		var getMonthlyArchives = "";
		var fromYear = year(variables.blog.blogNow()) - arguments.archiveYears;
		cfquery(name="Data", dbtype="hql") {
			writeOutput(" SELECT new Map (
				#hqlDate("month", "DatePosted")# as PreviousMonths,
				#hqlDate("year", "DatePosted")# as PreviousYears,
				count(PostId) as EntryCount
				)
				FROM Post as Post
				WHERE 0=0
				AND Released = true
				AND Remove = false ");
			writeOutput(" AND (IsPage = ");
			cfqueryparam(value="0", cfsqltype="cf_sql_bit");
			writeOutput(" OR IsPage IS NULL)
				AND #hqlDate("year", "DatePosted")# >= #fromYear#
				AND Post.BlogRef.BlogId = #application.BlogDbObj.getBlogId()# #variables.blog.postLanguageHql()#
				GROUP BY
				#hqlDate("year", "DatePosted")#, #hqlDate("month", "DatePosted")#
				ORDER BY
				#hqlDate("year", "DatePosted")# desc, #hqlDate("month", "DatePosted")# desc ");
		}
		if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
		return Data;
	}

	public struct function findCheckNotes(required string text) output="false" hint="The writer's own [CHECK: ...] and [PICTURE: ...] notes left in a text (2026-12-21, owner): { count, message }. A post with one isn't published or emailed. Also finds [CHECK], [PICTURE], [CHECK BEFORE PUBLISHING] and one in a link, where the editor may have encoded the bracket. Capitals only, so code like list[check] isn't one." {
		var found = { "count": 0, "message": "" };
		var pattern = "(\[|%5B|&##0*91;|&##x0*5B;|&lbrack;|&lsqb;)(CHECK|PICTURE)(:|%3A|&##0*58;|&colon;|\]|%5D|&##0*93;|&rbrack;|&rsqb;|(\s|%20|&nbsp;)+BEFORE)";
		var notes = [];
		var match = {};
		var start = 1;
		var note = "";
		if (not find("CHECK", arguments.text) and not find("PICTURE", arguments.text)) {
			return found;
		}
		while (true) {
			match = reFind(pattern, arguments.text, start, true);
			if (not match.pos[1]) {
				break;
			}
			found.count++;
			if (arrayLen(notes) lt 3) {
				// The note itself, as plain text: up to its closing bracket, or the first 80 characters.
				note = mid(arguments.text, match.pos[1], 300);
				note = reReplace(note, "&(##0*91|##x0*5B|lbrack|lsqb);|%5B", "[", "all");
				note = reReplace(note, "&(##0*93|rbrack|rsqb);|%5D", "]", "all");
				note = reReplace(note, "%20|&nbsp;", " ", "all");
				note = trim(reReplace(reReplace(note, "<[^>]*>?", "", "all"), "\s+", " ", "all"));
				if (find("]", note)) {
					note = left(note, find("]", note));
				}
				arrayAppend(notes, len(note) gt 80 ? left(note, 77) & "..." : note);
			}
			start = match.pos[1] + match.len[1];
		}
		if (found.count) {
			found.message = (found.count eq 1 ? "There's still a note in it: " : "There are still #found.count# notes in it: ") & arrayToList(notes, ", ") & (found.count gt arrayLen(notes) ? " and #found.count - arrayLen(notes)# more." : "");
		}
		return found;
	}

	public struct function getPostCheckNotes(required numeric postId) output="false" hint="findCheckNotes for a post as it is saved: its title, description and text. { count, message, released, title }." {
		var found = { "count": 0, "message": "" };
		var row = ormExecuteQuery("SELECT new map(Title as Title, Description as Description, Body as Body, MoreBody as MoreBody, Released as Released) FROM Post WHERE PostId = :postId", { postId: javaCast("int", arguments.postId) });
		if (arrayLen(row)) {
			found = findCheckNotes((row[1]["Title"] ?: "") & chr(10) & (row[1]["Description"] ?: "") & chr(10) & (row[1]["Body"] ?: "") & chr(10) & (row[1]["MoreBody"] ?: ""));
		}
		found[ "title" ] = arrayLen(row) ? (row[1]["Title"] ?: "") : "";
		found[ "released" ] = arrayLen(row) and isBoolean(row[1]["Released"] ?: "") and row[1]["Released"];
		return found;
	}

	public string function getReleaseRefusal(required numeric postId) output="false" hint="Why the Posts and Pages grids can't release this post (2026-12-21), as HTML. Empty when they can, or when it's released already." {
		var notes = getPostCheckNotes(arguments.postId);
		if (not notes.count or notes.released) {
			return "";
		}
		return "<p><b>#encodeForHtml(notes.title)#</b> wasn't published, and nobody was emailed.</p><p>#encodeForHtml(notes.message)#</p>";
	}

	private void function emailHeldPost(required numeric postId, required string title, required string message) output="false" hint="Tells the blog's owner that a scheduled post wasn't published (2026-12-21). Never throws." {
		try {
			cflog(file="galaxieBlogErrors", type="warning", text=(request.galaxieLogSite ?: "") & "Post #arguments.postId# was due but wasn't published: #arguments.message#");
			if (isValid("email", application.BlogDbObj.getBlogEmail() ?: "")) {
				utils.mail(
					to=application.BlogDbObj.getBlogEmail(),
					subject="Not published: #arguments.title#",
					body="<p>Your scheduled post <b>#encodeForHtml(arguments.title)#</b> wasn't published, and your subscribers weren't emailed.</p><p>#encodeForHtml(arguments.message)#</p><p>It's still a draft. Take the notes out in Edit Post, then check Released or schedule it again.</p>",
					kind="Post not published");
			}
		} catch (any cfcatch) {
			cflog(file="galaxieBlogErrors", type="error", text=(request.galaxieLogSite ?: "") & "emailHeldPost: post #arguments.postId#: #cfcatch.message#");
		}
	}

	public boolean function promptToEmailToSubscribers(required string postId) output="false" hint="Determines if the client should prompt the user to see if they want to send an email out to the subscribers. This is used to check to see when we should raise the prompt." {
		// Set this to true and overwrite it if necessary
		promptToEmailToSubscribers = true;
		// Error checking
		// Get the post ( getPostByPostId(postId, showPendingPosts, showRemovedPosts) )
		local.getPost = application.blog.posts.getPostByPostId(arguments.postId,true,false);
		// A deleted post isn't there, and is never emailed (2026-12-02).
		if (not arrayLen(getPost)) {
			return false;
		}
		// A translation is never emailed (5.35) - see sendPostEmailToSubscribers.
		if (not variables.blog.getTranslations().sendsSubscriberEmail(arguments.postId)) {
			return false;
		}
		// A test site emails only the blog's own address (2026-12-23): without one there is nothing to send.
		if (not variables.blog.isProductionSite() and not isValid("email", application.BlogDbObj.getBlogEmail() ?: "")) {
			return false;
		}
		// Pages are never emailed to subscribers, only blog posts (2026-10-09) - see sendPostEmailToSubscribers.
		if (not postIsBlogPost(arguments.postId)) {
			promptToEmailToSubscribers = false;
		}
		// Is the post released?
		if (not getPost[1]["Released"]) {
			promptToEmailToSubscribers = false;
		}
		// Was this already mailed?
		if (getPost[1]["Mailed"]) {
			promptToEmailToSubscribers = false;
		}
		// Is posted less than now?
		if (dateCompare(getPost[1]["DatePosted"], application.blog.blogNow()) is 1) {
			promptToEmailToSubscribers = false;
		}
		// Notes to check are still in it: it wouldn't be sent (2026-12-21).
		if (promptToEmailToSubscribers and getPostCheckNotes(arguments.postId).count) {
			promptToEmailToSubscribers = false;
		}
		// Return it
		return promptToEmailToSubscribers;
	}

	public function sendPostEmailToSubscribers(required string postId, boolean byPassErrors="false", string individualEmailAddress="" hint="Used to send the post to an individual email address. This is optional and designed for future use", boolean markTestCopy="true" hint="False when someone asked for a test copy (2026-12-23): on a test site the post isn't marked as mailed then, so it can still be offered to the subscribers once the site is live. Automatic email needs the mark, or it would send again on every save. A production site always marks it.") returnFormat="json" output="false" hint="Sends a new post to the blog subscribers" {
		param name="local.error" default="false";
		param name="local.errorMessage" default="";
		response = {};
		// Error checking
		// Get the post ( getPostByPostId(postId, showPendingPosts, showRemovedPosts) )
		local.getPost = application.blog.posts.getPostByPostId(arguments.postId,true,false);
		// Is the post released?
		if (not getPost[1]["Released"]) {
			error = true;
			response[ "notReleased" ] = true;
		}
		// Was this already mailed?
		if (getPost[1]["Mailed"]) {
			error = true;
			response[ "aldreadyMailed" ] = true;
		}
		// Is posted less than now?
		if (dateCompare(getPost[1]["DatePosted"], application.blog.blogNow()) is 1) {
			error = true;
			response[ "futurePost" ] = true;
		}
		// Pages are never emailed, only blog posts - and unlike the checks above, byPassErrors does not skip this one
		// (2026-10-09). The scheduled-release path (releaseFuturePosts) always passes byPassErrors=true, so a page scheduled
		// for a later date was emailed to every subscriber the moment it went live.
		if (not postIsBlogPost(arguments.postId)) {
			response[ "notBlogPost" ] = true;
			return serializeJson(response);
		}
		// A translation sends no email (5.35): subscribers had one for the original, and they get a language of their own in a later
		// release. byPassErrors doesn't skip this one either.
		if (not variables.blog.getTranslations().sendsSubscriberEmail(arguments.postId)) {
			response[ "translation" ] = true;
			return serializeJson(response);
		}
		// A post with a [CHECK: ...] note still in it is never emailed, and byPassErrors doesn't skip this one either (2026-12-21, owner).
		if (getPostCheckNotes(arguments.postId).count) {
			response[ "checkNotes" ] = true;
			return serializeJson(response);
		}
		// Send the email if there are no errors. The byPassErrors can be used to send the email anyway if the post has been revised and should be sent again.
		if (arguments.byPassErrors or not error) {
			// Blog title
			blogTitle = variables.utils.htmlToPlainText(application.BlogDbObj.getBlogTitle());
			// Get our subscribers. This will return the subscriber email addresses.
			cfinvoke(component=application.blog.comments, method="getSubscriber", returnVariable="getSubscribers") {
				// Confirmed subscribers only (2026-12-02, owner): an address that never confirmed never agreed to the email, and bots never confirm.
				cfinvokeargument(name="verifiedOnly", value="true");
			}
			// A members-only post (2026-11-19, owner) goes only to subscribers who can read it: their email address belongs to an active
			// member. Everyone else gets nothing, not a teaser.
			if (len(trim(getPost[1]["ReadAccess"] ?: ""))) {
				local.postGroupIds = structKeyExists(application, "memberGroups") ? application.memberGroups.groupIdsFromAccess(getPost[1]["ReadAccess"]) : "";
				if (len(local.postGroupIds)) {
					// Members in a group (step 3): only the members in those groups now.
					local.memberEmails = application.memberGroups.getMemberEmailsInGroups(local.postGroupIds);
				} else if (trim(getPost[1]["ReadAccess"]) eq "members") {
					local.memberEmails = structKeyExists(application, "members") ? application.members.getActiveMemberEmails() : {};
				} else {
					// A value this version doesn't know (or a group that's gone): nobody, never everyone.
					local.memberEmails = {};
				}
				getSubscribers = arrayFilter(getSubscribers, function (subscriber) { return structKeyExists(memberEmails, lCase(trim(subscriber["SubscriberEmail"] ?: ""))); });
				response[ "membersOnly" ] = true;
			}
			if (len(arguments.individualEmailAddress)) {
				// That subscriber's own token, for their unsubscribe link (2026-11-19).
				local.individualToken = "";
				for (local.oneSubscriber in getSubscribers) {
					if (compareNoCase(trim(local.oneSubscriber['SubscriberEmail'] ?: ''), trim(arguments.individualEmailAddress)) eq 0) {
						local.individualToken = local.oneSubscriber['SubscriberToken'];
						break;
					}
				}
				// Get the subscriber detail
				// Render the email
				cfinvoke(component=RendererObj, method="renderPostEmailToSubscribers", returnvariable="emailBody") {
					cfinvokeargument(name="postId", value=arguments.postId);
					cfinvokeargument(name="email", value=arguments.individualEmailAddress);
					// That subscriber's own token (2026-11-19): it was the first subscriber's, so the unsubscribe link in the email was theirs.
					cfinvokeargument(name="token", value=local.individualToken);
				}
				// Email it
				utils.mail(
					to=arguments.individualEmailAddress,
					subject="#blogTitle# / #getPost[1]['Title']#",
					body=emailBody);
			} else if (not variables.blog.isProductionSite()) {
				// A development site (Is Production unchecked, 2026-11-18) may have a copy of the live blog's subscribers, so the
				// post goes only to the blog's own email address, marked as a test.
				if (isValid("email", application.BlogDbObj.getBlogEmail() ?: "")) {
					cfinvoke(component=RendererObj, method="renderPostEmailToSubscribers", returnvariable="emailBody") {
						cfinvokeargument(name="postId", value=arguments.postId);
						cfinvokeargument(name="email", value=application.BlogDbObj.getBlogEmail());
						cfinvokeargument(name="token", value="");
					}
					utils.mail(
						to=application.BlogDbObj.getBlogEmail(),
						subject="[Development site, not sent to subscribers] #blogTitle# / #getPost[1]['Title']#",
						body=emailBody);
				}
				response[ "developmentSite" ] = true;
				getSubscribers = [];
			} else {
				// cfif len(individualEmailAddress)
				// Each subscriber on their own (2026-12-02): one address cfmail couldn't take stopped the whole send, so everyone after it
				// got nothing and the post was never marked as mailed. An address that isn't one is skipped; a failure is already in the
				// Email Log (utils.mail), and the rest still get the post.
				local.sentCount = 0;
				local.failedCount = 0;
				cfloop(from="1", to=arrayLen(getSubscribers), index="i") {
					local.subscriberEmail = trim(getSubscribers[i]['SubscriberEmail'] ?: '');
					if (not isValid("email", local.subscriberEmail)) {
						local.failedCount++;
						continue;
					}
					try {
						// Render the email
						cfinvoke(component=RendererObj, method="renderPostEmailToSubscribers", returnvariable="emailBody") {
							cfinvokeargument(name="postId", value=arguments.postId);
							cfinvokeargument(name="email", value=local.subscriberEmail);
							// Each subscriber's own token (2026-11-19): it was the first subscriber's for everyone, so every unsubscribe link in the email unsubscribed that one person.
							cfinvokeargument(name="token", value=getSubscribers[i]['SubscriberToken']);
						}
						// Email it
						utils.mail(
							to=local.subscriberEmail,
							subject="#blogTitle# / #getPost[1]['Title']#",
							body=emailBody);
						local.sentCount++;
					} catch (any cfcatch) {
						local.failedCount++;
					}
				}
				// cfloop from="1" to="#arrayLen(subscribers)#" index="i"
				response[ "sentCount" ] = local.sentCount;
				response[ "failedCount" ] = local.failedCount;
			}
			// cfif len(individualEmailAddress)
			// Indicate that the post was mailed. Not for a test copy that someone asked for (see markTestCopy).
			if (arguments.markTestCopy or variables.blog.isProductionSite()) {
				cfquery(name="Data", dbtype="hql") {
					writeOutput(" UPDATE Post
						SET Mailed = ");
					cfqueryparam(value="1", cfsqltype="bit");
					writeOutput(" WHERE PostId = ");
					cfqueryparam(value=arguments.postId, cfsqltype="integer", maxlength="35");
				}
			}
			response[ "sentEmail" ] = true;
			// Admin notifications (2026-11-16, owner): the post went out to the subscribers (not a copy to one address).
			if (not len(arguments.individualEmailAddress) and variables.blog.isProductionSite()) {
				variables.blog.visitors.adminActivity({ "kind": "postEmail", "postTitle": getPost[1]["Title"], "count": structKeyExists(local, "sentCount") ? local.sentCount : arrayLen(getSubscribers) }, true);
			}
		}
		// cfif arguments.byPassErrors or not error
		// Return the response
		return serializeJson(response);
	}

	public boolean function savePostHeroGradient(required numeric postId, required string heroGradient, string heroOverlayText="", string heroOverlayTextColor="", string heroOverlayFont="", string heroOverlayFontSize="", boolean keepHeroText="false") output="false" hint="Updates the Hero Gradient (+ optional overlay text/color/font) fields on a Post - used by
			gradientEditor.cfm's TinyMCE (Post/Page enclosure editor) save path. Clears the EnclosureMedia/Map/
			Carousel relationships (same javaCast('null','') pattern as ProxyController.cfc's
			removeMediaEnclosure) so the gradient actually renders instead of getPost()/renderEnclosure()
			continuing to find the old image/video/map/carousel first - same mutual-exclusivity intent as
			savePageCollectionHeroGradient clearing HeroImageUrl, just across three relationships instead of one
			plain field. Also clears HeroAnimationEffect/HeroAnimationOptions (see savePostHeroAnimation) so the
			two hero overrides stay mutually exclusive in both directions. HeroOverlayText/HeroOverlayTextColor/
			HeroOverlayFont are shared with savePostHeroAnimation (2026-10-01) - both functions SET them from
			their own form now, whichever was saved most recently wins, same as HeroGradient vs
			HeroAnimationEffect themselves already work. No flushGalaxieCache() call - unlike PageCollection, Posts
			aren't run through that cache layer anywhere else in this file." {
		// The Hero text window owns the heading (11-03); keepHeroText false is for an older caller that still sends it.
		variables.blog.heroes.saveGradient(owner = variables.blog.heroes.getOwner("post", arguments.postId), heroGradient = arguments.heroGradient,
			keepHeroText = arguments.keepHeroText, heroText = { heading: arguments.heroOverlayText, colour: arguments.heroOverlayTextColor, font: arguments.heroOverlayFont, size: arguments.heroOverlayFontSize });
		return true;
	}

	public boolean function savePostHeroAnimation(required numeric postId, required string animationEffect, string animationOptions="", string heroOverlayText="", string heroOverlayTextColor="", string heroOverlayFont="", string heroOverlayFontSize="", boolean keepHeroText="false") output="false" hint="Updates the Hero animation effect (+ its JSON options, + optional overlay text/color/font) fields
			on a Post - used by heroAnimationEditor.cfm's per-post save path (window 79, 'post' context). Mirrors
			savePostHeroGradient closely: clears the EnclosureMedia/Map/Carousel relationships for the same reason
			(so the animation actually renders instead of renderEnclosure() continuing to find an old image/video/
			map/carousel first), and clears HeroGradient (the CSS string itself, not shared) so the two hero
			overrides stay mutually exclusive. 2026-10-01: HeroOverlayText/HeroOverlayTextColor/HeroOverlayFont are
			shared with savePostHeroGradient, not animation-exclusive - this function now SETS them from its own
			form instead of always clearing them, so the animation gets its own overlay text the same way
			Gradient already does. No flushGalaxieCache() call, same reasoning as savePostHeroGradient - this
			relies on blogContentHtml.cfm's +noAnimation cache-key component (not a cache flush) to keep the
			single-post render separate from every other page mode's cached render of the same post. 2026-10-03:
			renamed from savePostHeroVanta/vantaEffect/vantaOptions while still dev-only/unmigrated." {
		variables.blog.heroes.saveAnimation(owner = variables.blog.heroes.getOwner("post", arguments.postId), animationEffect = arguments.animationEffect,
			animationOptions = arguments.animationOptions, keepHeroText = arguments.keepHeroText,
			heroText = { heading: arguments.heroOverlayText, colour: arguments.heroOverlayTextColor, font: arguments.heroOverlayFont, size: arguments.heroOverlayFontSize });
		return true;
	}

	public void function savePostHeroStyle(required numeric postId, required string heroStyle) output="false" hint="A post's hero style (2026-10-24, owner: the style is the whole hero's, not only its text, so it is chosen in the Hero editor): classic, held, band or magazine, or empty for the blog's choice (Blog Options). Checked by the caller (ProxyController.cfc savePostHeroStyle). Updates Post.Date (dateModified) and clears the post's cached page." {
		// models/services/Heroes.cfc (2026-12-09): the same save for a post and a Page Collection.
		variables.blog.heroes.saveHeroStyle(variables.blog.heroes.getOwner("post", arguments.postId), arguments.heroStyle);
	}

	public void function savePostHeroTextMotion(required numeric postId, required string textMotion) output="false" hint="How a post's hero heading moves in a scene style (5.03, 11-06, owner), from the Hero style window: slideIn, words, letters or still, or empty to rise and fade as the page scrolls. Checked by the caller (ProxyController.cfc savePostHeroTextMotion). Updates Post.Date (dateModified) and clears the post's cached page." {
		variables.blog.heroes.saveHeroTextMotion(variables.blog.heroes.getOwner("post", arguments.postId), arguments.textMotion);
	}

	public void function savePostHeroText(required numeric postId, required struct heroText) output="false" hint="The text over a post's image, gradient or animated hero, from the Hero text window (109, 2026-10-19, Galaxie 5):
			the heading and second line, colour, font (a font NAME), heading size and phone size (px digits), and a shadow
			(none, soft, strong or glow) with its color, a glow (colour, opacity, softness), and the hero's style only when heroText has heroStyle (it is chosen in the Hero editor since 2026-10-24). Leaves the hero itself as it is. The values are checked by the caller
			(ProxyController.cfc savePostHeroText). Updates Post.Date (dateModified) and clears the post's cached page." {
		variables.blog.heroes.saveHeroText(variables.blog.heroes.getOwner("post", arguments.postId), arguments.heroText);
	}

	public boolean function savePostHeroCoverImage(required numeric postId, required string heroCoverImageUrl) output="false" hint="Updates a Post's HeroCoverImageUrl - the static uploaded photo used for cards/listings and
			social-media share images when the post has no real Image/Video/Map/Carousel enclosure (see
			Post.cfc's own comment on this column). Called from ProxyController.cfc's uploadImage() the moment
			the upload itself completes - 2026-10-01. Unlike savePostHeroGradient/savePostHeroAnimation, this never
			touches EnclosureMedia/Map/Carousel or HeroGradient/HeroAnimationEffect - the cover image is orthogonal
			to whichever hero type is active, not mutually exclusive with any of them." {
		variables.blog.heroes.saveCover(variables.blog.heroes.getOwner("post", arguments.postId), arguments.heroCoverImageUrl);
		return true;
	}

	public boolean function saveBlogOptionAnimation(required numeric blogOptionId, required string animationEffect, string animationOptions="") output="false" hint="Updates the site-wide default animation effect (+ its JSON options) on BlogOption - used by
			heroAnimationEditor.cfm's 'blogOption' context save path (window 79, opened from Blog Options'
			'Configure Animation Defaults' button). Deliberately a small, single-purpose save (same reasoning as
			savePostHeroGradient/savePostHeroAnimation) rather than routed through saveBlogOptions() - that
			function's ProxyController.cfc wrapper takes ~30 arguments, each with its own narrow default, so
			calling it from this small popup with only animationEffect/animationOptions supplied would silently
			reset every other Blog Options setting (Disqus keys, entriesPerBlogPage, etc.) back to those defaults.
			Still replicates saveBlogOptions()'s two mandatory post-save steps: re-pointing the app-scoped
			singleton cache at a fresh copy (same bug class as saveBlogSettings()/saveBlogOptions() themselves
			once had), and a broad cache/cards + cache/posts flush, since switching the site-wide fallback
			mode/effect can change what every previously-cached page should be showing, same as switching
			NoImageFallbackMode itself already requires. 2026-10-03: renamed from saveBlogOptionVanta/
			vantaEffect/vantaOptions/setVantaEffect/setVantaOptions while still dev-only/unmigrated." {
		var optionObj = entityLoadByPK("BlogOption", arguments.blogOptionId);
		transaction {
			optionObj.setAnimationEffect(arguments.animationEffect);
			optionObj.setAnimationOptions(arguments.animationOptions);
			optionObj.setDate(variables.blog.blogNow());
			EntitySave(optionObj);
		}
		application.BlogOptionDbObj = EntityLoadByPk("BlogOption", arguments.blogOptionId);
		variables.blog.flushGalaxieCacheFiles(application.baseUrl & '/cache/cards', '');
		variables.blog.flushGalaxieCacheFiles(application.baseUrl & '/cache/posts', '');
		return true;
	}

	// ********************************************************************************************************
	// 	Posts (an entry is a post)
	// *********************************************************************************************************

	public boolean function postExists(required numeric id) output="false" hint="Returns true or false if an entry exists." {
		// Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values.
		var postFound = "";
		var Data = [];
		if (not structKeyExists(variables, "existsCache")) {
			variables.existsCache = structNew();
		}
		if (structKeyExists(variables.existsCache, arguments.id)) {
			return variables.existsCache[arguments.id];
		}
		cfquery(name="Data", dbtype="hql") {
			writeOutput(" SELECT
				new Map (PostId as PostId)
				FROM Post as Post
				WHERE Post.BlogRef.BlogId = #application.BlogDbObj.getBlogId()#
				AND PostId = ");
			cfqueryparam(value=arguments.id, cfsqltype="cf_sql_varchar", maxlength="35");
		}
		if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
		if (arrayLen(Data)) {
			postFound = true;
		} else {
			postFound = false;
		}
		// I'm not sure what this really does, but I'll leave it and set it like Raymond did.
		variables.existsCache[arguments.id] = postFound;
		// Return it.
		return postFound;
	}

	public boolean function pageExists(string postId="", string postAlias="") output="false" hint="Queries the Post table using the posId or alias and returns true or false if a page exists. Used in the parses.cfm tag to distinguish between a category and a page. Both categories and pages will only have one value in the URL, the category alias, or the post alias" {
		// Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values.
		var postFound = "";
		var Data = [];
		cfquery(name="Data", dbtype="hql") {
			writeOutput(" SELECT
				new Map (PostId as PostId)
				FROM Post as Post
				WHERE Post.BlogRef.BlogId = #application.BlogDbObj.getBlogId()#
				AND IsPage = true ");
			if (len(arguments.postId)) {
				writeOutput(" AND PostId = ");
				cfqueryparam(value=arguments.postId, cfsqltype="cf_sql_integer");
			}
			if (len(arguments.postAlias)) {
				writeOutput(" AND PostAlias = ");
				cfqueryparam(value=arguments.postAlias, cfsqltype="cf_sql_varchar");
			}
		}
		if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
		if (arrayLen(Data)) {
			postFound = true;
		} else {
			postFound = false;
		}
		// Return it.
		return postFound;
	}

	// ********************************************************************************************************
	// 	Determine if post is a blog post or a page
	// *********************************************************************************************************

	public boolean function postIsPage(required numeric id) output="false" hint="Returns true or false." {
		var Data = [];
		cfquery(name="Data", dbtype="hql") {
			writeOutput(" SELECT
				new Map (IsPage as IsPage)
				FROM Post as Post
				WHERE Post.BlogRef.BlogId = #application.BlogDbObj.getBlogId()#
				AND PostId = ");
			cfqueryparam(value=arguments.id, cfsqltype="cf_sql_varchar", maxlength="35");
		}
		if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
		writeDump(var=Data);
		if (arrayLen(Data)) {
			isPage = Data[1]["IsPage"];
		} else {
			isPage = false;
		}
		// Return it.
		return isPage;
	}

	public boolean function postIsBlogPost(required numeric id) output="false" hint="Returns true or false." {
		var Data = [];
		cfquery(name="Data", dbtype="hql") {
			writeOutput(" SELECT
				new Map (IsBlogPost as IsBlogPost)
				FROM Post as Post
				WHERE Post.BlogRef.BlogId = #application.BlogDbObj.getBlogId()#
				AND PostId = ");
			cfqueryparam(value=arguments.id, cfsqltype="cf_sql_varchar", maxlength="35");
		}
		if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
		if (arrayLen(Data)) {
			isBlogPost = Data[1]["IsBlogPost"];
		} else {
			isBlogPost = false;
		}
		// Return it.
		return isBlogPost;
	}

	// **********************************************************************************************
	// 	Get the posts that match the variables that were sent in.
	// *************************************************************************************************

	public array function getPostsTitleAndId(boolean released="true" hint="If true, only displays posts that have been released.") output="false" hint="This only gets the PostId and Title and is used for the widgets that only need a tiny subset of the post data" {
		var Data = [];
		// Note: the original BlogCfc logic used date add functions on the sql column to get the proper date with the server offset values. I am performing operations on the where clause value.
		cfquery(name="Data", dbtype="hql") {
			writeOutput(" SELECT new Map (
				Post.PostId as PostId,
				Post.Title as Title)
				FROM Post as Post
				WHERE 0=0
				AND Post.Remove = ");
			cfqueryparam(value="0", cfsqltype="cf_sql_bit");
			if (arguments.released eq true) {
				writeOutput(" AND Post.Released = ");
				cfqueryparam(value="1", cfsqltype="bit");
			}
			writeOutput(" AND Post.BlogRef.BlogId = #application.BlogDbObj.getBlogId()#
				ORDER BY
				Post.DatePosted DESC,
				Post.Title ASC ");
		}
		if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
		// Return the data.
		return Data;
		// Debugging (change the return type when testing)
	}

	public string function getPostAlias(required string postAlias) output="false" hint="Gets a post alias. Used to validate that an alias is unique" {
		// Get the alias.
		cfquery(name="Data", dbtype="hql") {
			writeOutput(" SELECT new Map (
				PostAlias as PostAlias
				)
				FROM Post as Post
				WHERE
				PostAlias = ");
			cfqueryparam(value=arguments.postAlias, cfsqltype="cf_sql_varchar");
			writeOutput(" AND Remove = ");
			cfqueryparam(value="0", cfsqltype="cf_sql_bit");
			writeOutput(" AND Post.BlogRef.BlogId = #application.BlogDbObj.getBlogId()# ");
		}
		if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
		if (arrayLen(Data)) {
			return Data[1]["PostAlias"];
		} else {
			return '';
		}
	}

	public string function getPostTitle(required string postTitle) output="false" hint="Gets a post title. Used to validate that a title is unique" {
		// Get the alias.
		cfquery(name="Data", dbtype="hql") {
			writeOutput(" SELECT new Map (
				Title as Title
				)
				FROM Post as Post
				WHERE
				Title = ");
			cfqueryparam(value=arguments.postTitle, cfsqltype="cf_sql_varchar");
			writeOutput(" AND Remove = ");
			cfqueryparam(value="0", cfsqltype="cf_sql_bit");
			writeOutput(" AND Post.BlogRef.BlogId = #application.BlogDbObj.getBlogId()# ");
		}
		if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
		if (arrayLen(Data)) {
			return Data[1]["Title"];
		} else {
			return '';
		}
	}

	public array function getPostByTitle(required string postTitle) output="false" hint="Gets the post details by the title. Determines whether the post is unique" {
		// Get the alias.
		cfquery(name="Data", dbtype="hql") {
			writeOutput(" SELECT new Map (
				PostId as PostId,
				Title as Title,
				PostAlias as PostAlias
				)
				FROM Post as Post
				WHERE
				Title = ");
			cfqueryparam(value=arguments.postTitle, cfsqltype="cf_sql_varchar");
			writeOutput(" AND Remove = ");
			cfqueryparam(value="0", cfsqltype="cf_sql_bit");
			writeOutput(" AND Post.BlogRef.BlogId = #application.BlogDbObj.getBlogId()# ");
		}
		if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
		return Data;
	}

	public array function getPostRedirect(required string postAlias) output="false" hint="Gets a post redirect, if it exists" {
		// Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values.
		var Data = "";
		// Get the alias.
		cfquery(name="Data", dbtype="hql") {
			writeOutput(" SELECT new Map (
				Post.RedirectUrl as RedirectUrl,
				Post.RedirectType as RedirectType
				)
				FROM Post as Post
				WHERE
				PostAlias = ");
			cfqueryparam(value=arguments.postAlias, cfsqltype="cf_sql_varchar");
		}
		if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
		// Return it
		return Data;
	}

	public string function getPostList(required string listType hint="Either postIdList, postTitleList, or postAliasList") output="false" hint="Returns a list of post id's or names depending upon the listType argument. This list is unfiltered other than the filtering out posts that were deleted or removed." {
		cfquery(name="Data", dbtype="hql") {
			writeOutput(" SELECT new Map (
				PostId as PostId,
				Title as Title,
				PostAlias as PostAlias
				)
				FROM Post as Post
				WHERE
				Remove = ");
			cfqueryparam(value="0", cfsqltype="cf_sql_bit");
			writeOutput(" AND Post.BlogRef.BlogId = #application.BlogDbObj.getBlogId()# ");
		}
		if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
		if (arguments.listType eq 'postIdList') {
			param name="local.postIdList" default="";
			if (arrayLen(Data)) {
				// Loop through the array
				cfloop(from="1", to=arrayLen(Data), index="i") {
					if (i lt arrayLen(Data)) {
						postIdList = postIdList & Data[i]["PostId"] & ",";
					} else {
						postIdList = postIdList & Data[i]["PostId"];
					}
				}
			}
			// Return the list of id's
			return postIdList;
		} else if (listType eq 'postTitleList') {
			param name="local.postTitleList" default="";
			if (arrayLen(Data)) {
				// Loop through the array
				cfloop(from="1", to=arrayLen(Data), index="i") {
					if (i lt arrayLen(Data)) {
						postTitleList = postTitleList & Data[i]["Title"] & ",";
					} else {
						postTitleList = postTitleList & Data[i]["Title"];
					}
				}
			}
			// Return the list of titles
			return postTitleList;
		} else if (arguments.listType eq 'postAliasList') {
			param name="local.postAliasList" default="";
			if (arrayLen(Data)) {
				// Loop through the array
				cfloop(from="1", to=arrayLen(Data), index="i") {
					if (i lt arrayLen(Data)) {
						postAliasList = postAliasList & Data[i]["PostAlias"] & ",";
					} else {
						postAliasList = postAliasList & Data[i]["PostAlias"];
					}
				}
			}
			// Return the list of aliases
			return postAliasList;
		}
	}

	public array function getPostByPostUuid(required string postUuid) output="false" hint="Gets the post details by the post UUID. Used to get the postId when importing data from previous versions of BlogCfc" {
		// Get the alias.
		cfquery(name="Data", dbtype="hql") {
			writeOutput(" SELECT new Map (
				PostId as PostId,
				Title as Title,
				PostAlias as PostAlias
				)
				FROM Post as Post
				WHERE
				PostUuid = ");
			cfqueryparam(value=arguments.postUuid, cfsqltype="cf_sql_varchar");
			writeOutput(" AND Remove = ");
			cfqueryparam(value="0", cfsqltype="cf_sql_bit");
			writeOutput(" AND Post.BlogRef.BlogId = #application.BlogDbObj.getBlogId()# ");
		}
		if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
		return Data;
	}

	public string function getPostUrlByPostId(required any postId) output="false" hint="The post URL is created dynamically. Use this function to get the postUrl by a given Post.PostId" {
		// Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values.
		var postUrl = "";
		// If the application.serverRewriteRuleInPlace variable has been set to true, we need to eliminate 'index.cfm' from the blog post link.
		if (application.serverRewriteRuleInPlace) {
			postUrl = replaceNoCase(application.blog.makeLink(arguments.postId), '/index.cfm', '');
		} else {
			postUrl = application.blog.makeLink(arguments.postId);
		}
		return postUrl;
	}

	public any function getPostByPostId(required numeric postId, boolean showPendingPosts="false", boolean showRemovedPosts="false") output="false" hint="Helper function for the getPost method. The getPost method expects a structure, so here we will take a postId and turn it into a structure that will be passed to the get post method that will allow us to use a single postId. Typically invoked with ( getPostByPostId(postId, showPendingPosts, showRemovedPosts) )" {
		// Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values.
		var getPost = "";
		var params = "";
		// Create our parameters struct
		params = structNew();
		// Stuff the postId into the new struct.
		params.byEntry = val(arguments.postId);
		// Original code:
		// Invoke the getPost method sending in the new struct ((getPost(params, showPendingPosts, showRemovedPosts, showJsonLd, showPromoteAtTopOfQuery))).
		// cfset getPost = application.blog.posts.getPost(params,showPendingPosts,showRemovedPosts,true,false)
		cfinvoke(component=application.blog.posts, method="getPost", returnvariable="getPost") {
			cfinvokeargument(name="params", value=params);
			// Only show blog posts
			cfinvokeargument(name="showPages", value="true");
			cfinvokeargument(name="showBlogPosts", value="true");
			cfinvokeargument(name="showPendingPosts", value=arguments.showPendingPosts);
			cfinvokeargument(name="showRemovedPosts", value=arguments.showRemovedPosts);
			cfinvokeargument(name="showJsonLd", value="true");
			cfinvokeargument(name="showPromoteAtTopOfQuery", value="false");
		}
		// Return it.
		return getPost;
	}

	public date function getDatePosted(required numeric postId hint="Supply the postId.") output="false" hint="Returns the date/time the post was posted" {
		var Data = "[]";
		cfquery(name="Data", dbtype="hql") {
			writeOutput(" SELECT new Map (
				Post.DatePosted as DatePosted
				)
				FROM Post as Post
				WHERE 0=0
				AND Post.Remove = ");
			cfqueryparam(value="0", cfsqltype="cf_sql_bit");
			writeOutput(" AND Post.PostId = ");
			cfqueryparam(cfsqltype="cf_sql_integer", value=arguments.postId);
		}
		if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
		return Data[1]["DatePosted"];
	}

	public numeric function getTotalPostCount() output="false" hint="Returns the total number of posts in the blog minus any posts that have been removed." {
		cfquery(name="Data", dbtype="hql") {
			writeOutput(" SELECT new Map (
				count(Post.PostId) as PostCount
				)
				FROM Post as Post
				WHERE Post.Released = ");
			cfqueryparam(cfsqltype="cf_sql_bit", value="1");
			writeOutput(" AND Post.Remove = ");
			cfqueryparam(value="0", cfsqltype="cf_sql_bit");
		}
		if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
		return Data[1]["PostCount"];
	}

	// Used with the recent posts pod
	public array function getRecentPosts() output="false" hint="Returns the last 5 posts." {
		// Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values.
		var Data = "";
		// The author too (2026-11-07, owner: the Recent Posts pod shows who wrote each post and when). coalesce: a column that is
		// NULL on every row is left out of the map on one engine and not the other (DisplayName is often never set).
		cfquery(name="Data", dbtype="hql", ormoptions={maxresults=5}) {
			writeOutput(" SELECT new Map (
				Post.PostId as PostId,
				Post.IsPage as IsPage,
				Post.PostUuid as PostUuid,
				Post.PostAlias as PostAlias,
				Post.Title as Title,
				Post.DatePosted as DatePosted,
				coalesce(User.FullName, '') as FullName,
				coalesce(User.DisplayName, '') as DisplayName)
				FROM Post as Post
				LEFT JOIN Post.UserRef as User
				WHERE Post.Released = ");
			cfqueryparam(value="1", cfsqltype="cf_sql_bit");
			writeOutput(" AND Post.Remove = ");
			cfqueryparam(value="0", cfsqltype="cf_sql_bit");
			writeOutput(" AND (Post.IsPage = ");
			cfqueryparam(value="0", cfsqltype="cf_sql_bit");
			writeOutput(" OR Post.IsPage IS NULL) #variables.blog.postLanguageHql()#
				ORDER BY Post.DatePosted DESC ");
		}
		if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
		return Data;
	}

	// Used with the pages pod
	public array function getPages(string type="active" hint="Get 'active' pages, or 'all'") output="false" hint="Returns the pages from the post table" {
		// Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values.
		var Data = "";
		cfquery(name="Data", dbtype="hql") {
			writeOutput(" SELECT DISTINCT new Map (
				Post.PostId as PostId,
				Post.PostUuid as PostUuid,
				Post.PostAlias as PostAlias,
				Post.Title as Title,
				Post.DatePosted as DatePosted)
				FROM Post as Post
				WHERE Post.IsPage = ");
			cfqueryparam(value="1", cfsqltype="cf_sql_bit");
			if (arguments.type eq 'active') {
				writeOutput(" AND Post.Released = ");
				cfqueryparam(value="1", cfsqltype="cf_sql_bit");
			}
			writeOutput(" AND Post.Remove = ");
			cfqueryparam(value="0", cfsqltype="cf_sql_bit");
			writeOutput(" ORDER BY Post.Title ASC ");
		}
		if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
		return Data;
	}

	public array function getRelatedPosts(required numeric postId) output="false" hint="returns related posts for a specific blog post." {
		// Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values.
		var Data = "";
		var getBackwardRelatedPost = "";
		var getRelatedPost = "";
		var i = "";
		var relatedPosts = "";
		// Initialize our data object.
		Data = [];
		// Note: ColdFusion ORM (Hibernate) does not support unions at this time so we will have to break out this query into individual parts. BlogThis under UNION
		// Create an empty list to store the postId
		relatedPosts="";
		// Get the related post. This will get the RelatedPostRef by the PostRef
		cfquery(name="getRelatedPost", dbtype="hql") {
			writeOutput(" SELECT DISTINCT new Map (
				RelatedPost.PostId as PostId
				)
				FROM Post as Post
				JOIN Post.RelatedPosts as RelatedPost
				WHERE Post.PostId = ");
			cfqueryparam(value=postId, cfsqltype="cf_sql_integer", maxlength="35");
			if (not application.Udf.isLoggedIn()) {
				writeOutput(" AND Post.Released = ");
				cfqueryparam(value="1", cfsqltype="cf_sql_bit");
			}
			writeOutput(" AND Post.Remove = ");
			cfqueryparam(value="0", cfsqltype="cf_sql_bit");
			writeOutput(" AND Post.BlogRef.BlogId = #application.BlogDbObj.getBlogId()# ");
		}
		if (application.oracleEmptyText ?: false) { getRelatedPost = application.emptyTextObj.fix(getRelatedPost); }
		// cfdump var="#getRelatedPost#"
		// Collect the related post ID's
		cfloop(from="1", to=arrayLen(getRelatedPost), index="i") {
			relatedPosts = listAppend(relatedPosts, getRelatedPost[i]["PostId"]);
		}
		// Get the backwards related post. This will get the PostRef by the RelatedPostRef
		cfquery(name="getBackwardRelatedPost", dbtype="hql") {
			writeOutput(" SELECT DISTINCT new Map (
				Post.PostId as PostId
				)
				FROM Post as Post
				JOIN Post.RelatedPosts as RelatedPost
				WHERE RelatedPost.PostId = ");
			cfqueryparam(value=postId, cfsqltype="cf_sql_integer", maxlength="35");
			if (not application.Udf.isLoggedIn()) {
				writeOutput(" AND Post.Released = ");
				cfqueryparam(value="1", cfsqltype="cf_sql_bit");
			}
			writeOutput(" AND Post.Remove = ");
			cfqueryparam(value="0", cfsqltype="cf_sql_bit");
			writeOutput(" AND Post.BlogRef.BlogId = #application.BlogDbObj.getBlogId()# ");
		}
		if (application.oracleEmptyText ?: false) { getBackwardRelatedPost = application.emptyTextObj.fix(getBackwardRelatedPost); }
		// cfdump var="#getBackwardRelatedPost#"
		// Collect the backward post ID's
		cfloop(from="1", to=arrayLen(getBackwardRelatedPost), index="i") {
			relatedPosts = listAppend(relatedPosts, getBackwardRelatedPost[i]["PostId"]);
		}
		// cfdump var="#relatedPosts#"
		// Now that we have collected our Id's, make the query that will be returned to the client.
		if (len(relatedPosts)) {
			cfquery(name="Data", dbtype="hql") {
				writeOutput(" SELECT DISTINCT new Map (
					Post.PostId as PostId,
					Post.PostUuid as PostUuid,
					Post.PostAlias as PostAlias,
					Post.Title as Title,
					Post.DatePosted as DatePosted)
					FROM Post as Post
					WHERE Post.PostId IN ( ");
				writeOutput(" #relatedPosts# ");
				writeOutput(" ) ");
				writeOutput(" AND Post.PostId <> ");
				cfqueryparam(value=postId, cfsqltype="cf_sql_integer", maxlength="35");
				writeOutput(" AND Post.Remove = ");
				cfqueryparam(value="0", cfsqltype="cf_sql_bit");
				writeOutput(" ORDER BY Post.DatePosted ASC ");
			}
			if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
			// cfdump var="#Data#"
		}
		// Return the array
		return Data;
	}

	public struct function getRecentPostReads(numeric days="30") output="false" hint="Reads of each post by people (not bots) in the last few days, from the visitor log: { postId: reads }. Every page load counts, as on the admin home's Most read card (AdminHome.cfc getTraffic). Kept for five minutes." {
		var cacheKey = "galaxieRecentReads" & application.BlogDbObj.getBlogId() & "_" & int(arguments.days);
		var result = {};
		var q = "";
		if (structKeyExists(application, cacheKey) and dateDiff("n", application[cacheKey].made, now()) lt 5) {
			return application[cacheKey].data;
		}
		// Off switch (2026-10-27): no reads; Popular posts falls back to the old ranking.
		if (variables.blog.isOff("recentReads")) {
			return {};
		}
		// ReadCount, not Reads: READS is a reserved word in MySQL and MariaDB (2026-10-29).
		try {
			q = queryExecute("
				SELECT v.PostRef AS PostId, COUNT(*) AS ReadCount
				FROM VisitorLog v JOIN Post p ON p.PostId = v.PostRef LEFT JOIN AnonymousUser a ON a.AnonymousUserId = v.AnonymousUserRef
				WHERE v.#application.sqlDate# >= :since AND p.BlogRef = :blogId AND (a.IsBot = #application.sqlFalse# OR a.IsBot IS NULL)
				GROUP BY v.PostRef",
				{ since = { value = dateAdd("d", -int(arguments.days), variables.blog.blogNow()), cfsqltype = "cf_sql_timestamp" }, blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" } },
				{ datasource = application.dsn });
			cfloop(query="q") {
				result[q.PostId] = val(q.ReadCount);
			}
		} catch (any cfcatch) {
			cflog(file="galaxieBlogErrors", type="warning", text=(request.galaxieLogSite ?: "") & "getRecentPostReads: #cfcatch.message#");
		}
		application[cacheKey] = { made: now(), data: result };
		return result;
	}

	public string function getPopularPostIdList(numeric count="12") output="false" hint="The popular posts strip (2026-10-24, owner): released blog posts most read by people in the last 30 days, then, to fill it on a quiet blog, the rest by the old ranking (lifetime views a month). A comma list of up to count PostIds, most popular first." {
		var reads = getRecentPostReads(30);
		var ranked = [];
		var postId = "";
		var item = {};
		var ids = [];
		var live = [];
		var older = [];
		var readIds = [];
		// Only released, not removed blog posts (not pages) of this blog.
		if (not structIsEmpty(reads)) {
			cfloop(list=structKeyList(reads), index="postId") {
				arrayAppend(readIds, javacast("int", postId));
			}
			live = ormExecuteQuery("SELECT Post.PostId FROM Post as Post WHERE Post.PostId IN (:ids) AND Post.Released = :yes AND Post.Remove = :no AND (Post.IsPage = :no OR Post.IsPage IS NULL) AND Post.BlogRef.BlogId = :blogId #variables.blog.postLanguageHql()#",
				{ ids = readIds, yes = true, no = false, blogId = application.BlogDbObj.getBlogId() });
			for (postId in live) {
				arrayAppend(ranked, { id: postId, reads: reads[postId] });
			}
			arraySort(ranked, function (a, b) { return b.reads - a.reads; });
			for (item in ranked) {
				if (arrayLen(ids) lt arguments.count) {
					arrayAppend(ids, item.id);
				}
			}
		}
		if (arrayLen(ids) lt arguments.count) {
			older = ormExecuteQuery("SELECT Post.PostId FROM Post as Post WHERE Post.Released = :yes AND Post.Remove = :no AND (Post.IsPage = :no OR Post.IsPage IS NULL) AND Post.BlogRef.BlogId = :blogId #variables.blog.postLanguageHql()# AND Post.DatePosted IS NOT NULL
				ORDER BY Post.NumViews/(#hqlDate("month", "now")#-#hqlDate("month", "Post.DatePosted")#+12*(#hqlDate("year", "now")#-#hqlDate("year", "Post.DatePosted")#)+1) DESC",
				{ yes = true, no = false, blogId = application.BlogDbObj.getBlogId() }, false, { maxresults = arguments.count * 2 });
			for (postId in older) {
				if (arrayLen(ids) lt arguments.count and not arrayFind(ids, postId)) {
					arrayAppend(ids, postId);
				}
			}
		}
		return arrayToList(ids);
	}

	public array function getPosts(any user="", any alias="", any title="", any description="", any body="", any moreBody="", any numViews="", any posted="", boolean showBlogPosts="true", boolean showPages="false", boolean showRemovedPosts="false", string released="") output="false" hint="Gets data from the post table in the database. Used as the base query for various grid widgets. Note: to prevent a wierd Hibernate AST error, we need to limit the query to one query clause." {
		var Data = [];
		// **********************************************************************************************
		// 	Get the posts that match the variables that were sent in.
		// *************************************************************************************************
		// Note: the original BlogCfc logic used date add functions on the sql column to get the proper date with the server offset values. I am performing operations on the where clause value.
		// Note: I needed to remove some of the clauses prevent the following error: QuerySyntaxException: unexpected AST node:
		cfquery(name="Data", dbtype="hql") {
			writeOutput(" SELECT new Map (
				User.UserId as UserId,
				User.FullName as FullName,
				User.Email as Email,
				Post.PostId as PostId,
				Post.ThemeRef as ThemeRef,
				Post.PostUuid as PostUuid,
				Post.PostAlias as PostAlias,
				Post.Title as Title,
				Post.Description as Description,
				Post.Body as Body,
				Post.MoreBody as MoreBody,
				Post.AllowComment as AllowComment,
				Post.NumViews as NumViews,
				Post.NumViews/(CASE WHEN (#hqlDate("month", "now")#-#hqlDate("month", "DatePosted")#+12*(#hqlDate("year", "now")#-#hqlDate("year", "DatePosted")#)+1) < 1 THEN 1 ELSE (#hqlDate("month", "now")#-#hqlDate("month", "DatePosted")#+12*(#hqlDate("year", "now")#-#hqlDate("year", "DatePosted")#)+1) END) as ViewsPerDay,
				Post.Mailed as Mailed,
				Post.Released as Released, ");
			writeOutput(" COALESCE(Post.ReadAccess, '') as ReadAccess,
				Post.BlogSortDate as BlogSortDate,
				Post.DatePosted as DatePosted,
				Post.Date as Date)
				FROM Post as Post ");
			writeOutput(" JOIN Post.UserRef as User ");
			// TEMPORARY (2026-12-27): until bx-orm lifts its 33-name limit: the enclosure is read below, in a query of its own.
			writeOutput(" WHERE 0=0 ");
			if (arguments.alias neq "") {
				writeOutput(" AND Post.PostAlias = ");
				cfqueryparam(value=left(arguments.alias,100), cfsqltype="cf_sql_varchar", maxlength="100");
			}
			if (arguments.title neq "") {
				writeOutput(" AND Post.Title LIKE ");
				cfqueryparam(value="%#arguments.title#%", cfsqltype="cf_sql_varchar", maxlength="100");
			}
			if (arguments.description neq "") {
				writeOutput(" AND Post.Description = ");
				cfqueryparam(value=left(arguments.description,160), cfsqltype="cf_sql_varchar", maxlength="160");
			}
			if (arguments.body neq "") {
				writeOutput(" AND Post.Body LIKE ");
				cfqueryparam(value="%#arguments.body#%", cfsqltype="cf_sql_varchar");
			}
			if (arguments.posted neq "") {
				writeOutput(" AND date(Post.DatePosted) = ");
				cfqueryparam(value=arguments.datePosted, cfsqltype="cf_sql_date");
			}
			if (!arguments.showRemovedPosts) {
				writeOutput(" AND Post.Remove = ");
				cfqueryparam(value="0", cfsqltype="cf_sql_bit");
			}
			if (len(arguments.released)) {
				writeOutput(" AND Post.Released = ");
				cfqueryparam(value=arguments.released, cfsqltype="cf_sql_bit");
			}
			writeOutput(" AND Post.IsBlogPost = ");
			cfqueryparam(value=arguments.showBlogPosts, cfsqltype="cf_sql_bit");
			writeOutput(" AND Post.IsPage = ");
			cfqueryparam(value=arguments.showPages, cfsqltype="cf_sql_bit");
			writeOutput(" ORDER BY
				Post.BlogSortDate DESC,
				Post.DatePosted DESC,
				Post.Title ASC ");
		}
		if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
		// TEMPORARY (2026-12-27): until bx-orm lifts its 33-name limit. The enclosures, in a query of their own, put into the same rows (addToRows).
		// Undo: git revert of this commit puts the joins back in the query above.
		if (arrayLen(Data)) {
			var enclosureRows = [];
			var extraIds = idsOfRows(Data, "PostId");
			cfquery(name="enclosureRows", dbtype="hql") {
				writeOutput(" SELECT new Map (
				Post.PostId as PostId,
				Enclosure.MediaId as MediaId,
				Enclosure.MediaTitle as MediaTitle,
				Enclosure.MediaPath as MediaPath,
				Enclosure.MediaUrl as MediaUrl,
				Enclosure.MediaHeight as MediaHeight,
				Enclosure.MediaSize as MediaSize,
				MediaType.MediaTypeName as MediaType,
				MimeType.MimeTypeId as MimeTypeId,
				MimeType.MimeTypeName as MimeType
				)
				FROM Post as Post
				LEFT JOIN Post.EnclosureMedia as Enclosure
				LEFT JOIN Enclosure.MediaTypeRef as MediaType
				LEFT JOIN Enclosure.MimeTypeRef as MimeType ");
				if (len(extraIds)) {
					writeOutput(" WHERE Post.PostId IN ( ");
					cfqueryparam(value=extraIds, cfsqltype="cf_sql_integer", list="yes");
					writeOutput(" ) ");
				}
			}
			if (application.oracleEmptyText ?: false) { enclosureRows = application.emptyTextObj.fix(enclosureRows); }
			addToRows(Data, enclosureRows, "PostId");
		}
		// Reads in the last 30 days by people (not bots), from the visitor log (2026-10-24, owner): the posts grids' "Reads (30 days)"
		// column, the same count as the admin home's Most read card over a longer window. One query for all the posts.
		var recentReads = getRecentPostReads(30);
		var readRow = "";
		for (readRow in Data) {
			readRow["Reads30"] = structKeyExists(recentReads, readRow["PostId"] ?: "") ? recentReads[readRow["PostId"]] : 0;
		}
		// Return the data.
		return Data;
		// Debugging (change the return type when testing)
	}

	// Inspect a post for any more blocks
	any function getMoreBlocksFromPost(required string postContent) output="false" hint="Creates a structure of any more blocks found in the post content" {
		param name="local.error" default="";
		param name="local.moreBody" default="";
		moreStr = "<more/>";
		moreStart = findNoCase(moreStr,arguments.postContent);
		if (moreStart gt 1) {
			moreBody = trim(mid(arguments.postContent,(moreStart+len(moreStr)),len(postContent)));
			body = trim(left(arguments.postContent,moreStart-1));
		} else if (moreStart is 1) {
			error = "Post content not found";
		} else {
			body = arguments.postContent;
			moreBody = "";
		}
		if (error neq '') {
			return error;
		} else {
			// Return ani implicit structure of the moreBody and newBody
			moreBody = {
				"body" = body,
				"moreBody" = moreBody
			};
			// Return it
			return moreBody;
		}
	}

	public any function getPost(struct params=structNew(), boolean showPages="false", boolean showBlogPosts="true", boolean showPendingPosts="false", boolean showRemovedPosts="false", boolean showJsonLd="false" hint="The Json Ld sting can be quite large and it should not be included unless it is needed.", boolean showPromoteAtTopOfQuery="true" hint="The RSS template needs to order the query by the date and can't have the promoted posts at the top of the query", boolean showPopularPosts="false" hint="Orders the posts by the average number of monthly views.", string postIdList="" hint="Allows sending in a comma separated list of postId's. This is used in the related posts widget at the bottom of a post.") output="false" hint="This is Raymonds original function with major changes. Returns one more more posts. Allows for a params structure to configure what entries are returned. The params are generally set in the getMode.cfm template. I plan on revising this in a future version as the params are hard to identify and want to pass in the arguments in the params struct instead. Note: this used to be invoked using getPost(params,showPendingPosts,showRemovedPosts,showJsonLd,showPromoteAtTopOfQuery), however, I added two new args and now invoke it using tags" {
		// Important note: the URL and param variables that are used in this function are set in three places, parseses.cfm, getMode.cfm, and in the getPost method in blog.cfc. I need to consolidate this logic in the future.
		debug = false;
		// The showPages variable is either read in from the URL, or if the URL variable is not available, it can be sent in. If the URL.mode is 'page', the showPages argument will be reset
		if (structKeyExists(URL, "mode") and URL.mode eq 'page') {
			arguments.showPages = true;
		}
		// Get 12 posts for the popular posts query
		if (arguments.showPopularPosts) {
			arguments.params.maxEntries = 12;
			// The most read by people in the last 30 days (2026-10-24, owner), topped up from the old lifetime ranking on a quiet blog.
			// Put back into that order after the query (popularOrder below).
			if (not len(arguments.postIdList)) {
				arguments.postIdList = getPopularPostIdList(12);
			}
		}
		// Preset vars.
		var getComments = "";
		var getCategories = "";
		var validOrderBy = "Post.DatePosted, Post.Title, Post.NumViews";
		var validOrderByDir = "ASC, DESC";
		var loadScrollMagic = false;
		var Data = [];
		// These variables were not local to the function, so they lived in the component's variables scope, which is shared by every request. Two visitors at the same time overwrote each other's loop counter and post array (for example the error 'The element at position 7 of the array cannot be found').
		var i = 0;
		var PostStruct = "";
		var postRow = "";
		var PostArray = "";
		var mapIds = "";
		var mapCount = 0;
		var offset = 0;
		var numRows = 0;
		var enclosureMapCount = 0;
		var categoryIdFromAlias = "";
		var lastXDaysDate = "";
		var title = "";
		var debug = false;
		// And set the initial EnclosureMapCount
		enclosureMapCount = 0;
		// **********************************************************************************************
		// 	Set vars
		// *************************************************************************************************
		// By default, order the results by the date posted
		if (not structKeyExists(arguments.params,"orderBy") or not listFindNoCase(validOrderBy,arguments.params.orderBy)) {
			arguments.params.orderBy = "Post.DatePosted";
		}
		// By default, order the results direction desc
		if (not structKeyExists(arguments.params,"orderByDir") or not listFindNoCase(validOrderByDir,arguments.params.orderByDir)) {
			arguments.params.orderByDir = "DESC";
		}
		// If lastXDays is passed, verify X is int between 1 and 365
		if (structKeyExists(arguments.params,"lastXDays")) {
			if (not val(arguments.params.lastXDays) or val(arguments.params.lastXDays) lt 1 or val(arguments.params.lastXDays) gt 365) {
				structDelete(arguments.params,"lastXDays");
			} else {
				arguments.params.lastXDays = val(arguments.params.lastXDays);
			}
			lastXDaysDate = dateAdd("d", -1 * arguments.params.lastXDays, variables.blog.blogNow());
		}
		// If byDay is passed, verify X is int between 1 and 31
		if (structKeyExists(arguments.params,"byDay")) {
			if (not val(arguments.params.byDay) or val(arguments.params.byDay) lt 1 or val(arguments.params.byDay) gt 31) {
				structDelete(arguments.params,"byDay");
			} else {
				arguments.params.byDay = val(arguments.params.byDay);
			}
		}
		// If byMonth is passed, verify X is int between 1 and 12
		if (structKeyExists(arguments.params,"byMonth")) {
			if (not val(arguments.params.byMonth) or val(arguments.params.byMonth) lt 1 or val(arguments.params.byMonth) gt 12) {
				structDelete(arguments.params,"byMonth");
			} else {
				arguments.params.byMonth = val(arguments.params.byMonth);
			}
		}
		// If byYear is passed, verify X is int
		if (structKeyExists(arguments.params,"byYear")) {
			if (not val(arguments.params.byYear)) {
				structDelete(arguments.params,"byYear");
			} else {
				arguments.params.byYear = val(arguments.params.byYear);
			}
		}
		// If byTitle is passed, verify we have a length
		if (structKeyExists(arguments.params,"byTitle")) {
			if (not len(trim(arguments.params.byTitle))) {
				structDelete(arguments.params,"byTitle");
			} else {
				arguments.params.byTitle = trim(arguments.params.byTitle);
			}
		}
		// The catId URL might be a category alias. When this is the case, convert it to the actual categoryId
		if (structKeyExists(arguments.params,"byCat") and not isNumeric(arguments.params.byCat) and arguments.params.byCat neq 'all') {
			// Convert the category alias into an actual ID.
			categoryIdFromAlias = variables.blog.categories.getCategoryIdByCategoryAlias(arguments.params.byCat);
			if (len(categoryIdFromAlias)) {
				arguments.params.byCat = categoryIdFromAlias;
			} else {
				arguments.params.byCat = 0;
			}
		}
		// handle searching
		if (structKeyExists(arguments.params,"searchTerms") and not len(trim(arguments.params.searchTerms))) {
			structDelete(arguments.params,"searchTerms");
		}
		// Limit number returned. Thanks to Rob Brooks-Bilson
		if (not structKeyExists(arguments.params,"maxEntries") or (structKeyExists(arguments.params,"maxEntries") and not val(arguments.params.maxEntries))) {
			arguments.params.maxEntries = 12;
		}
		if (not structKeyExists(arguments.params,"startRow") or (structKeyExists(arguments.params,"startRow") and not val(arguments.params.startRow))) {
			arguments.params.startRow = 1;
		}
		// byAlias retrieves on record. Set the number of records to return. This is required for pagination.
		if (structKeyExists(arguments.params,"byAlias")) {
			// When looking at an individual post, there is one row.
			numRows = 1;
			// There is no offset when looking at an individual post.
			offset = 0;
		} else {
			numRows = arguments.params.maxEntries;
			// The offset only occurs when the start row is greater than 1 when the user has already paginated to the 2nd or greater page.
			if (arguments.params.startRow gt 1) {
				offset = arguments.params.startRow;
			} else {
				// Set the offset to zero or you'll miss the first record in the dataset.
				offset = 0;
			}
		}
		// Debugging:
		if (debug) {
			writeDump(var=arguments.params);
			writeOutput("
			numRows: ##numRows## offset: ##offset##
		");
		}
		// **********************************************************************************************
		// 	Get the posts that match the variables that were sent in.
		// *************************************************************************************************
		// Note: the original BlogCfc logic used date add functions on the sql column to get the proper date with the server offset values. I am performing operations on the where clause value.
		// Two steps for a page of a listing (2026-10-27): gregoryalexander.com's home page waited ~25 seconds in this query on most loads.
		// It sorted every post WITH its full text and JSON-LD before taking the first page, and a sort of rows that wide needs a large
		// memory grant from SQL Server - which, on a busy server, waits for memory (RESOURCE_SEMAPHORE) and gives up after about 25
		// seconds. Now the sort only reads the ids (step 1, paged), and the full rows are read for those few posts only (step 2). A single
		// post, a list of ids, and a search keep the one query.
		var twoStep = not len(arguments.postIdList) and not structKeyExists(arguments.params, "searchTerms") and not structKeyExists(arguments.params, "byAlias") and not structKeyExists(arguments.params, "byEntry") and not arguments.showPopularPosts;
		var pageIds = [];
		var listOptions = { maxresults = numRows, offset = offset };
		if (twoStep) {
			cfquery(name="pageIds", dbtype="hql", ormoptions=listOptions) {
				writeOutput(" SELECT Post.PostId ");
				cfinclude(template="getPostFromWhere.cfm");
				cfinclude(template="getPostOrderBy.cfm");
			}
			if (application.oracleEmptyText ?: false) { pageIds = application.emptyTextObj.fix(pageIds); }
			listOptions = {};
		}
		if (twoStep and not arrayLen(pageIds)) {
			Data = [];
		} else {
			cfquery(name="Data", dbtype="hql", ormoptions=listOptions) {
				writeOutput(" SELECT new Map (
					Post.PostId as PostId,
					Post.IsPage as IsPage,
					Post.IsBlogPost as IsBlogPost,
					Post.Promote as Promoted,
					Post.DisplayOnRss as DisplayOnRss,
					User.UserId as UserId,
					User.FullName as FullName,
					User.DisplayName as DisplayName,
					User.ProfilePicture as ProfilePicture,
					User.Email as Email,
					Post.ThemeRef as ThemeRef,
					Post.PostUuid as PostUuid,
					Post.PostAlias as PostAlias,
					Post.Title as Title,
					Post.Description as Description,
					Post.Body as Body,
					Post.MoreBody as MoreBody,
					Post.Remove as Remove,
					Post.Promote as Promote,
					Post.NumViews as NumViews,
					Post.NumViews/(CASE WHEN (#hqlDate("month", "now")#-#hqlDate("month", "DatePosted")#+12*(#hqlDate("year", "now")#-#hqlDate("year", "DatePosted")#)+1) < 1 THEN 1 ELSE (#hqlDate("month", "now")#-#hqlDate("month", "DatePosted")#+12*(#hqlDate("year", "now")#-#hqlDate("year", "DatePosted")#)+1) END) as ViewsPerDay,
					Post.Released as Released,
					COALESCE(Post.ReadAccess, '') as ReadAccess,
					Post.BlogSortDate as BlogSortDate,
					Post.DatePosted as DatePosted,
					Post.Date as Date
					) ");
				cfinclude(template="getPostFromWhere.cfm");
				if (twoStep) {
					writeOutput(" AND Post.PostId IN ( ");
					cfqueryparam(value=arrayToList(pageIds), cfsqltype="cf_sql_integer", list="yes");
					writeOutput(" ) ");
				}
				cfinclude(template="getPostOrderBy.cfm");
			}
			if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
		}
		// TEMPORARY (2026-12-27): until bx-orm lifts its 33-name limit. The query above used 61 property names; BoxLang's ORM
		// (bx-orm 2.1) reads only the first 33 in one query. So the rest of each post comes from two short queries for the posts just
		// found: the code of the page with the hero's values, and the enclosure. They go into the same rows (addToRows), so the rest of
		// this function doesn't know the difference. Two queries per call, not per post. No table or saved data changes.
		// Undo: git revert of this commit puts the columns and joins back in the query above.
		if (arrayLen(Data)) {
			var heroRows = [];
			var enclosureRows = [];
			var extraIds = idsOfRows(Data, "PostId");
			cfquery(name="heroRows", dbtype="hql") {
				writeOutput(" SELECT new Map (
					Post.PostId as PostId,
					Post.PostHeader as PostHeader,
					Post.CSS as CSS,
					Post.JavaScript as JavaScript, ");
				if (showJsonLd) {
					writeOutput(" Post.JsonLd as JsonLd, ");
				}
				writeOutput(" Post.RedirectUrl as RedirectUrl,
					Post.RedirectType as RedirectType,
					Post.AllowComment as AllowComment,
					Post.Mailed as Mailed,
					COALESCE(Post.HeroGradient, '') as HeroGradient,
					COALESCE(Post.HeroOverlayText, '') as HeroOverlayText,
					COALESCE(Post.HeroOverlayTextColor, '') as HeroOverlayTextColor,
					COALESCE(Post.HeroOverlayFont, '') as HeroOverlayFont,
					COALESCE(Post.HeroOverlayFontSize, '') as HeroOverlayFontSize,
					COALESCE(Post.HeroOverlaySubText, '') as HeroOverlaySubText,
					COALESCE(Post.HeroOverlayFontSizePhone, '') as HeroOverlayFontSizePhone,
					COALESCE(Post.HeroOverlayShadow, '') as HeroOverlayShadow,
					COALESCE(Post.HeroOverlayShadowColor, '') as HeroOverlayShadowColor,
					COALESCE(Post.HeroOverlayGlowColor, '') as HeroOverlayGlowColor,
					COALESCE(Post.HeroOverlayGlowOpacity, '') as HeroOverlayGlowOpacity,
					COALESCE(Post.HeroOverlayGlowSoftness, '') as HeroOverlayGlowSoftness,
					COALESCE(Post.HeroStyle, '') as HeroStyle,
					COALESCE(Post.HeroTextMotion, '') as HeroTextMotion,
					COALESCE(Post.HeroAnimationEffect, '') as HeroAnimationEffect,
					COALESCE(Post.HeroAnimationOptions, '') as HeroAnimationOptions,
					COALESCE(Post.HeroCoverImageUrl, '') as HeroCoverImageUrl
					)
					FROM Post as Post ");
				if (len(extraIds)) {
					writeOutput(" WHERE Post.PostId IN ( ");
					cfqueryparam(value=extraIds, cfsqltype="cf_sql_integer", list="yes");
					writeOutput(" ) ");
				}
			}
			if (application.oracleEmptyText ?: false) { heroRows = application.emptyTextObj.fix(heroRows); }
			addToRows(Data, heroRows, "PostId");
			cfquery(name="enclosureRows", dbtype="hql") {
				writeOutput(" SELECT new Map (
					Post.PostId as PostId,
					Enclosure.MediaId as MediaId,
					Enclosure.MediaTitle as MediaTitle,
					Enclosure.MediaPath as MediaPath,
					Enclosure.MediaUrl as MediaUrl,
					Enclosure.MediaThumbnailUrl as MediaThumbnailUrl,
					Enclosure.MediaHeight as MediaHeight,
					Enclosure.MediaSize as MediaSize,
					Enclosure.MediaVideoCoverUrl as MediaVideoCoverUrl,
					Enclosure.MediaVideoVttFileUrl as MediaVideoVttFileUrl,
					Enclosure.ProviderVideoId as ProviderVideoId,
					EnclosureMap.MapId as EnclosureMapId,
					EnclosureCarousel.CarouselId as EnclosureCarouselId,
					MediaType.MediaTypeName as MediaType,
					MimeType.MimeTypeId as MimeTypeId,
					MimeType.MimeTypeName as MimeType
					)
					FROM Post as Post
					LEFT JOIN Post.EnclosureMedia as Enclosure
					LEFT JOIN Enclosure.MediaTypeRef as MediaType
					LEFT JOIN Enclosure.MimeTypeRef as MimeType
					LEFT JOIN Post.EnclosureMap as EnclosureMap
					LEFT JOIN Post.EnclosureCarousel as EnclosureCarousel ");
				if (len(extraIds)) {
					writeOutput(" WHERE Post.PostId IN ( ");
					cfqueryparam(value=extraIds, cfsqltype="cf_sql_integer", list="yes");
					writeOutput(" ) ");
				}
			}
			if (application.oracleEmptyText ?: false) { enclosureRows = application.emptyTextObj.fix(enclosureRows); }
			addToRows(Data, enclosureRows, "PostId");
		}
		// cfdump var="#Data#"
		// **********************************************************************************************
		// 	Create the PostStruct structure
		// *************************************************************************************************
		// The popular posts in the order getPopularPostIdList gave (2026-10-24).
		if (arguments.showPopularPosts and len(arguments.postIdList) and arrayLen(Data) gt 1) {
			// A plain loop rather than a sort closure that reads popularOrder (closures over local variables have differed between engines).
			var popularOrder = listToArray(arguments.postIdList);
			var popularSorted = [];
			var popularId = "";
			var popularRow = "";
			for (popularId in popularOrder) {
				for (popularRow in Data) {
					if (popularRow["PostId"] eq popularId) {
						arrayAppend(popularSorted, popularRow);
					}
				}
			}
			if (arrayLen(popularSorted) eq arrayLen(Data)) {
				Data = popularSorted;
			}
		}
		// Create the array that we will place the structure into.
		PostArray = arrayNew(1);
		// Create our final structure
		if (arrayLen(Data)) {
			// Preset the map count. We will increment this every time a map is found and store it in the final structure.
			mapCount="0";
			mapIds="";
			// Loop through the data to get the proper map count
			cfloop(from="1", to=arrayLen(Data), index="i") {
				// Create a new struct
				PostStruct = structNew();
				// Set the values in the structure.
				postRow = Data[i];
				// Does the map exist?
				if (structKeyExists(postRow, "EnclosureMapId")) {
					// Store the enclosure mapId's
					if (mapIds eq '') {
						mapIds = Data[i]["EnclosureMapId"];
					} else {
						mapIds = mapIds & ',' & Data[i]["EnclosureMapId"];
					}
					// Increment the map count property
					mapCount = mapCount + 1;
				}
				// Determine if there is a scroll magic scene. We are doing this in order to load scroll magic only when it is needed. We only know if there may be a scene if the post header contains a cfinclude, or when there is a script with the string 'new ScrollMagic'.
				if (structKeyExists(postRow, "PostHeader") and (Data[i]["PostHeader"] contains '<' & 'cfincludeTemplate>' or Data[i]["PostHeader"] contains 'new ScrollMagic')) {
					loadScrollMagic = true;
				}
			}
			// And loop through the data again to set the vars.
			cfloop(from="1", to=arrayLen(Data), index="i") {
				// Create a new struct
				PostStruct = structNew();
				try {
					// Set the values in the structure.
					postRow = Data[i];
					PostStruct["IsPage"] = Data[i]["IsPage"];
					PostStruct["UserId"] = Data[i]["UserId"];
					PostStruct["FullName"] = Data[i]["FullName"];
					// Display name may not be present. its optional.
					if (structKeyExists(postRow, "ThemeRef")) {
						PostStruct["DisplayName"] = Data[i]["DisplayName"];
					} else {
						PostStruct["DisplayName"] = "";
					}
					// The author's picture, for the small circle by the byline (2026-11-04). Not every author has one, and a null leaves the key out.
					PostStruct["ProfilePicture"] = structKeyExists(postRow, "ProfilePicture") ? postRow["ProfilePicture"] : "";
					PostStruct["Email"] = Data[i]["Email"];
					PostStruct["PostId"] = Data[i]["PostId"];
					// The theme id may not be present. its optional.
					if (structKeyExists(postRow, "ThemeRef")) {
						PostStruct["ThemeRef"] = Data[i]["ThemeRef"];
					} else {
						PostStruct["ThemeRef"] = "";
					}
					PostStruct["Promoted"] = Data[i]["Promoted"];
					PostStruct["DisplayOnRss"] = Data[i]["DisplayOnRss"];
					PostStruct["PostUuid"] = Data[i]["PostUuid"];
					PostStruct["PostAlias"] = Data[i]["PostAlias"];
					// The title can't have an apostrophe
					title = replace(Data[i]["Title"], "'", "", "all");
					PostStruct["Title"] = title;
					PostStruct["Description"] = Data[i]["Description"];
					if (showJsonLd) {
						// Json Ld may not exist
						if (structKeyExists(postRow, "JsonLd")) {
							PostStruct["JsonLd"] = Data[i]["JsonLd"];
						} else {
							PostStruct["JsonLd"] = "";
						}
					}
					PostStruct["Remove"] = Data[i]["Remove"];
					// The PostRedirect and redirectType may be null
					if (structKeyExists(postRow, "RedirectUrl")) {
						PostStruct["RedirectUrl"] = Data[i]["RedirectUrl"];
					} else {
						PostStruct["RedirectUrl"] = "";
					}
					if (structKeyExists(postRow, "RedirectType")) {
						PostStruct["RedirectType"] = Data[i]["RedirectType"];
					} else {
						PostStruct["RedirectType"] = "";
					}
					// HeroGradient/HeroOverlayText/HeroOverlayTextColor - newly added Post columns, so any
					// pre-existing row still has a true SQL NULL until saved once. Same structKeyExists() guard as
					// every other nullable field in this loop - Lucee's own HQL "SELECT new Map(...)" omits the key
					// entirely for a null scalar (see the PageCollection.HeroGradient precedent from earlier today).
					if (structKeyExists(postRow, "HeroGradient")) {
						PostStruct["HeroGradient"] = Data[i]["HeroGradient"];
					} else {
						PostStruct["HeroGradient"] = "";
					}
					if (structKeyExists(postRow, "HeroOverlayText")) {
						PostStruct["HeroOverlayText"] = Data[i]["HeroOverlayText"];
					} else {
						PostStruct["HeroOverlayText"] = "";
					}
					if (structKeyExists(postRow, "HeroOverlayTextColor")) {
						PostStruct["HeroOverlayTextColor"] = Data[i]["HeroOverlayTextColor"];
					} else {
						PostStruct["HeroOverlayTextColor"] = "";
					}
					if (structKeyExists(postRow, "HeroOverlayFont")) {
						PostStruct["HeroOverlayFont"] = Data[i]["HeroOverlayFont"];
					} else {
						PostStruct["HeroOverlayFont"] = "";
					}
					if (structKeyExists(postRow, "HeroOverlayFontSize")) {
						PostStruct["HeroOverlayFontSize"] = Data[i]["HeroOverlayFontSize"];
					} else {
						PostStruct["HeroOverlayFontSize"] = "";
					}
					// 5.0: the hero text's second line, phone size and shadow (same guard as above).
					cfloop(list="HeroOverlaySubText,HeroOverlayFontSizePhone,HeroOverlayShadow,HeroOverlayShadowColor,HeroOverlayGlowColor,HeroOverlayGlowOpacity,HeroOverlayGlowSoftness,HeroStyle,HeroTextMotion", index="heroField") {
						PostStruct[heroField] = structKeyExists(postRow, heroField) ? Data[i][heroField] : "";
					}
					// HeroAnimationEffect/HeroAnimationOptions - same newly-added-column guard as HeroGradient
					// above, same reasoning. 2026-10-03: renamed from HeroVantaEffect/HeroVantaOptions while still
					// dev-only/unmigrated.
					if (structKeyExists(postRow, "HeroAnimationEffect")) {
						PostStruct["HeroAnimationEffect"] = Data[i]["HeroAnimationEffect"];
					} else {
						PostStruct["HeroAnimationEffect"] = "";
					}
					if (structKeyExists(postRow, "HeroAnimationOptions")) {
						PostStruct["HeroAnimationOptions"] = Data[i]["HeroAnimationOptions"];
					} else {
						PostStruct["HeroAnimationOptions"] = "";
					}
					// HeroCoverImageUrl - same newly-added-column guard as HeroGradient/HeroAnimationEffect above.
					if (structKeyExists(postRow, "HeroCoverImageUrl")) {
						PostStruct["HeroCoverImageUrl"] = Data[i]["HeroCoverImageUrl"];
					} else {
						PostStruct["HeroCoverImageUrl"] = "";
					}
					// The post header may be null as well
					if (structKeyExists(postRow, "PostHeader")) {
						PostStruct["PostHeader"] = Data[i]["PostHeader"];
					} else {
						PostStruct["PostHeader"] = "";
					}
					// Perform the same steps for CSS and Javascript
					if (structKeyExists(postRow, "CSS")) {
						PostStruct["CSS"] = Data[i]["CSS"];
					} else {
						PostStruct["CSS"] = "";
					}
					if (structKeyExists(postRow, "JavaScript")) {
						PostStruct["JavaScript"] = Data[i]["JavaScript"];
					} else {
						PostStruct["JavaScript"] = "";
					}
					PostStruct["Body"] = Data[i]["Body"];
					if (structKeyExists(postRow, "MoreBody")) {
						PostStruct["MoreBody"] = Data[i]["MoreBody"];
					} else {
						PostStruct["MoreBody"] = "";
					}
					// There may not be any media. We need to see if the values are defined before setting them.
					if (structKeyExists(postRow, "MediaId")) {
						PostStruct["MediaId"] = Data[i]["MediaId"];
					} else {
						PostStruct["MediaId"] = "";
					}
					// Get the media type. The mime type may not always be available when there are external links.
					if (structKeyExists(postRow, "MediaType")) {
						PostStruct["MediaType"] = Data[i]["MediaType"];
					} else {
						PostStruct["MediaType"] = "";
					}
					if (structKeyExists(postRow, "MimeType")) {
						PostStruct["MimeType"] = Data[i]["MimeType"];
					} else {
						PostStruct["MimeType"] = "";
					}
					if (structKeyExists(postRow, "MediaTitle")) {
						PostStruct["MediaTitle"] = Data[i]["MediaTitle"];
					} else {
						PostStruct["MediaTitle"] = "";
					}
					if (structKeyExists(postRow, "MediaWidth")) {
						PostStruct["MediaWidth"] = Data[i]["MediaWidth"];
					} else {
						PostStruct["MediaWidth"] = "";
					}
					if (structKeyExists(postRow, "MediaHeight")) {
						PostStruct["MediaHeight"] = Data[i]["MediaHeight"];
					} else {
						PostStruct["MediaHeight"] = "";
					}
					if (structKeyExists(postRow, "MediaSize")) {
						PostStruct["MediaSize"] = Data[i]["MediaSize"];
					} else {
						PostStruct["MediaSize"] = "";
					}
					if (structKeyExists(postRow, "MediaPath")) {
						PostStruct["MediaPath"] = Data[i]["MediaPath"];
					} else {
						PostStruct["MediaPath"] = "";
					}
					if (structKeyExists(postRow, "MediaUrl")) {
						PostStruct["MediaUrl"] = Data[i]["MediaUrl"];
					} else {
						PostStruct["MediaUrl"] = "";
					}
					if (structKeyExists(postRow, "MediaThumbnailUrl")) {
						PostStruct["MediaThumbnailUrl"] = Data[i]["MediaThumbnailUrl"];
					} else {
						PostStruct["MediaThumbnailUrl"] = "";
					}
					if (structKeyExists(postRow, "MediaVideoCoverUrl")) {
						PostStruct["MediaVideoCoverUrl"] = Data[i]["MediaVideoCoverUrl"];
					} else {
						PostStruct["MediaVideoCoverUrl"] = "";
					}
					if (structKeyExists(postRow, "MediaVideoVttFileUrl")) {
						PostStruct["MediaVideoVttFileUrl"] = Data[i]["MediaVideoVttFileUrl"];
					} else {
						PostStruct["MediaVideoVttFileUrl"] = "";
					}
					if (structKeyExists(postRow, "ProviderVideoId")) {
						PostStruct["ProviderVideoId"] = Data[i]["ProviderVideoId"];
					} else {
						PostStruct["ProviderVideoId"] = "";
					}
					if (structKeyExists(postRow, "EnclosureMapId")) {
						PostStruct["EnclosureMapId"] = Data[i]["EnclosureMapId"];
					} else {
						PostStruct["EnclosureMapId"] = "";
					}
					if (structKeyExists(postRow, "EnclosureCarouselId")) {
						PostStruct["EnclosureCarouselId"] = Data[i]["EnclosureCarouselId"];
					} else {
						PostStruct["EnclosureCarouselId"] = "";
					}
					// These values should always be present.
					PostStruct["AllowComment"] = Data[i]["AllowComment"];
					PostStruct["NumViews"] = Data[i]["NumViews"];
					PostStruct["ViewsPerDay"] = Data[i]["ViewsPerDay"];
					PostStruct["Mailed"] = Data[i]["Mailed"];
					PostStruct["Released"] = Data[i]["Released"];
					// Who can read it (2026-11-19, members-only step 1): empty = everyone.
					PostStruct["ReadAccess"] = Data[i]["ReadAccess"];
					// Note: we are now getting the proper time when we are inserting the records instead of manipulating the data after it is in the database.
					PostStruct["BlogSortDate"] = Data[i]["BlogSortDate"];
					PostStruct["DatePosted"] = Data[i]["DatePosted"];
					PostStruct["Date"] = Data[i]["Date"];
					// Reset these values at the very end.
					PostStruct["LoadScrollMagic"] = loadScrollMagic;
					PostStruct["EnclosureMapCount"] = mapCount;
					PostStruct["EnclosureMapIdList"] = mapIds;
					// Append the final structure inside of an array.
					arrayAppend(PostArray, PostStruct);
				} catch (any cfcatch) {
					// Do nothing
				}
			}
		}
		// Return the structure.
		return PostArray;
		// Debugging (change the return type when testing)
	}

	public numeric function getPostCount(struct params=structNew(), boolean showRemovedPosts="false", boolean released="true") output="false" hint="Gets the post count or the mapCount of the getPost function wich is used all over this blog to determine pagination and how to render the maps. Other than the ORDER BY statement, this must be identical to the top portion of the getPost function." {
		// Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values.
		var lastXDaysDate = "";
		var numRows = "";
		var offset = "";
		var Data = [];
		// **********************************************************************************************
		// 	Set vars
		// *************************************************************************************************
		// By default, order the results by posted col
		if (not structKeyExists(arguments.params,"orderBy")) {
			arguments.params.orderBy = "Post.DatePosted";
		}
		// By default, order the results direction desc
		if (not structKeyExists(arguments.params,"orderByDir")) {
			arguments.params.orderByDir = "DESC";
		}
		// If lastXDays is passed, verify X is int between 1 and 365
		if (structKeyExists(arguments.params,"lastXDays")) {
			if (not val(arguments.params.lastXDays) or val(arguments.params.lastXDays) lt 1 or val(arguments.params.lastXDays) gt 365) {
				structDelete(arguments.params,"lastXDays");
			} else {
				arguments.params.lastXDays = val(arguments.params.lastXDays);
			}
			lastXDaysDate = dateAdd("d", -1 * arguments.params.lastXDays, variables.blog.blogNow());
		}
		// If byDay is passed, verify X is int between 1 and 31
		if (structKeyExists(arguments.params,"byDay")) {
			if (not val(arguments.params.byDay) or val(arguments.params.byDay) lt 1 or val(arguments.params.byDay) gt 31) {
				structDelete(arguments.params,"byDay");
			} else {
				arguments.params.byDay = val(arguments.params.byDay);
			}
		}
		// If byMonth is passed, verify X is int between 1 and 12
		if (structKeyExists(arguments.params,"byMonth")) {
			if (not val(arguments.params.byMonth) or val(arguments.params.byMonth) lt 1 or val(arguments.params.byMonth) gt 12) {
				structDelete(arguments.params,"byMonth");
			} else {
				arguments.params.byMonth = val(arguments.params.byMonth);
			}
		}
		// If byYear is passed, verify X is int
		if (structKeyExists(arguments.params,"byYear")) {
			if (not val(arguments.params.byYear)) {
				structDelete(arguments.params,"byYear");
			} else {
				arguments.params.byYear = val(arguments.params.byYear);
			}
		}
		// If byTitle is passed, verify we have a length
		if (structKeyExists(arguments.params,"byTitle")) {
			if (not len(trim(arguments.params.byTitle))) {
				structDelete(arguments.params,"byTitle");
			} else {
				arguments.params.byTitle = trim(arguments.params.byTitle);
			}
		}
		// handle searching
		if (structKeyExists(arguments.params,"searchTerms") and not len(trim(arguments.params.searchTerms))) {
			structDelete(arguments.params,"searchTerms");
		}
		// Limit number returned. Thanks to Rob Brooks-Bilson
		if (not structKeyExists(arguments.params,"maxEntries") or (structKeyExists(arguments.params,"maxEntries") and not val(arguments.params.maxEntries))) {
			arguments.params.maxEntries = 9;
		}
		if (not structKeyExists(arguments.params,"startRow") or (structKeyExists(arguments.params,"startRow") and not val(arguments.params.startRow))) {
			arguments.params.startRow = 1;
		}
		// Set the number of records to return. This is required for pagination.
		if (structKeyExists(arguments.params,"byAlias")) {
			// When looking at an individual post, there is one row.
			numRows = 1;
			// There is no offset when looking at an individual post.
			offset = 0;
		} else {
			numRows = arguments.params.maxEntries + arguments.params.startRow-1;
			// The offset only occurs when the start row is greater than 1 when the user has already paginated to the 2nd or greater page.
			if (arguments.params.startRow gt 1) {
				offset = arguments.params.startRow;
			} else {
				// Set the offset to zero or you'll miss the first record in the dataset.
				offset = 0;
			}
		}
		// Debugging: cfdump var="#arguments.params#"
		// **********************************************************************************************
		// 	Get the posts that match the variables that were sent in.
		// *************************************************************************************************
		// Note: the original BlogCfc logic used date add functions on the sql column to get the proper date with the server offset values. I am performing operations on the where clause value.
		cfquery(name="Data", dbtype="hql") {
			writeOutput(" SELECT new Map (
				count(PostId) as PostCount
				)
				FROM Post as Post ");
			writeOutput(" LEFT JOIN Post.UserRef as User
				WHERE 0=0 ");
			if (not arguments.showRemovedPosts) {
				writeOutput(" AND Post.Remove = ");
				cfqueryparam(value="0", cfsqltype="cf_sql_bit");
			}
			if (structKeyExists(arguments.params,"lastXDays")) {
				writeOutput(" AND date(Post.DatePosted) > ");
				cfqueryparam(value=createDate(params.byYear, params.byMonth, params.byDay), cfsqltype="cf_sql_date");
			}
			if (structKeyExists(arguments.params,"byDay") and not structKeyExists(arguments.params,"byAlias")) {
				writeOutput(" AND Post.DatePosted > ");
				cfqueryparam(value=CreateDateTime(params.byYear, params.byMonth, params.byDay, '00', '00'), cfsqltype="timestamp");
				writeOutput(" AND Post.DatePosted < ");
				cfqueryparam(value=CreateDateTime(params.byYear, params.byMonth, params.byDay, '23', '59'), cfsqltype="timestamp");
			}
			if (structKeyExists(arguments.params,"byTitle")) {
				writeOutput(" AND Post.Title = ");
				cfqueryparam(value=arguments.params.byTitle, cfsqltype="cf_sql_varchar", maxlength="100");
			}
			if (structKeyExists(arguments.params,"byCat")) {
				writeOutput(" AND Post.PostId IN (
					SELECT PostCategoryLookup.PostRef.PostId
					FROM PostCategoryLookup as PostCategoryLookup
					WHERE PostCategoryLookup.CategoryRef.CategoryId IN (#arguments.params.byCat#)
					) ");
			}
			if (structKeyExists(arguments.params,"byTag")) {
				writeOutput(" AND Post.PostId IN (
					SELECT PostTagLookup.PostRef.PostId
					FROM PostTagLookup as PostTagLookup
					WHERE PostTagLookup.TagRef.TagId IN (#arguments.params.byTag#)
					) ");
			}
			// A custom feed (2026-12-14): any of these categories or tags and in the main feed, or picked into it in Edit Post, never one
			// picked out of it: as in getPostFromWhere.cfm.
			if (structKeyExists(arguments.params,"customFeed") or structKeyExists(arguments.params,"anyCat") or structKeyExists(arguments.params,"anyTag")) {
				local.anyCatList = reReplace(reReplace(arguments.params.anyCat ?: "", "[^0-9,]", "", "all"), ",{2,}|^,|,$", "", "all");
				local.anyTagList = reReplace(reReplace(arguments.params.anyTag ?: "", "[^0-9,]", "", "all"), ",{2,}|^,|,$", "", "all");
				local.feedAddList = reReplace(reReplace(arguments.params.feedAdd ?: "", "[^0-9,]", "", "all"), ",{2,}|^,|,$", "", "all");
				local.feedDropList = reReplace(reReplace(arguments.params.feedDrop ?: "", "[^0-9,]", "", "all"), ",{2,}|^,|,$", "", "all");
				writeOutput(" AND (( ");
				if (structKeyExists(arguments.params,"customFeed")) {
					writeOutput(" (Post.DisplayOnRss IS NULL OR Post.DisplayOnRss = ");
					cfqueryparam(value="1", cfsqltype="cf_sql_bit");
					writeOutput(") ");
				} else {
					writeOutput(" 1 = 1 ");
				}
				if (len(local.anyCatList) or len(local.anyTagList)) {
					writeOutput(" AND (1 = 0 ");
					if (len(local.anyCatList)) {
						writeOutput(" OR Post.PostId IN (SELECT PostCategoryLookup.PostRef.PostId FROM PostCategoryLookup as PostCategoryLookup WHERE PostCategoryLookup.CategoryRef.CategoryId IN (#local.anyCatList#)) ");
					}
					if (len(local.anyTagList)) {
						writeOutput(" OR Post.PostId IN (SELECT PostTagLookup.PostRef.PostId FROM PostTagLookup as PostTagLookup WHERE PostTagLookup.TagRef.TagId IN (#local.anyTagList#)) ");
					}
					writeOutput(" ) ");
				}
				writeOutput(" ) ");
				if (len(local.feedAddList)) {
					writeOutput(" OR Post.PostId IN (#local.feedAddList#) ");
				}
				writeOutput(" ) ");
				if (len(local.feedDropList)) {
					writeOutput(" AND Post.PostId NOT IN (#local.feedDropList#) ");
				}
			}
			if (structKeyExists(arguments.params,"byPosted")) {
				writeOutput(" AND User.UserName = ");
				cfqueryparam(value=arguments.params.byPosted, cfsqltype="cf_sql_varchar", maxlength="50", list="true");
			}
			if (structKeyExists(arguments.params,"searchTerms")) {
				if (not structKeyExists(arguments.params, "don'tlogsearch")) {
					variables.blog.visitors.logSearch(arguments.params.searchTerms);
				}
				local.searchAccess = structKeyExists(application, "members") ? application.members.searchAccess() : { all: false, members: false, groupIds: "" };
				// A members-only post is found only by someone who can read it, by its title too (2026-12-17): the results name it.
				if (not local.searchAccess.all) {
					writeOutput(" AND (Post.ReadAccess IS NULL OR Post.ReadAccess = '' ");
					if (local.searchAccess.members) {
						writeOutput(" OR Post.ReadAccess = 'members' ");
						cfloop(list=local.searchAccess.groupIds, index="local.searchGroupId") {
							writeOutput(" OR Post.ReadAccess LIKE '%,#replace(int(local.searchGroupId), "'", "''", "all")#,%' ");
						}
					}
					writeOutput(" ) ");
				}
				if ((application.databaseType ?: "") eq "sqlServer") {
					// SQL Server (2026-12-21): see searchPostIdsSqlServer.
					writeOutput(" AND Post.PostId IN (#searchPostIdsSqlServer(arguments.params.searchTerms)#) ");
				} else {
					writeOutput(" AND ( Post.Title LIKE ");
					cfqueryparam(value="%#arguments.params.searchTerms#%", cfsqltype="cf_sql_varchar");
					writeOutput(" OR Post.Body LIKE ");
					cfqueryparam(value="%#arguments.params.searchTerms#%", cfsqltype="cf_sql_varchar");
					writeOutput(" OR Post.MoreBody LIKE ");
					cfqueryparam(value="%#arguments.params.searchTerms#%", cfsqltype="cf_sql_varchar");
					writeOutput(" ) ");
				}
			}
			if (structKeyExists(arguments.params,"byEntry")) {
				writeOutput(" AND Post.PostId = ");
				cfqueryparam(value=arguments.params.byEntry, cfsqltype="cf_sql_varchar", maxlength="35");
			}
			if (structKeyExists(arguments.params,"byAlias")) {
				writeOutput(" AND Post.PostAlias = ");
				cfqueryparam(value=left(arguments.params.byAlias,100), cfsqltype="cf_sql_varchar", maxlength="100");
			}
			// Languages (5.35): as in getPostFromWhere.cfm, so the pages of a list count the same posts.
			if (variables.blog.hasExtraLanguages() and not structKeyExists(arguments.params,"byEntry") and not structKeyExists(arguments.params,"anyLanguage")) {
				if (len(variables.blog.getPageLanguageCode())) {
					writeOutput(" AND Post.Language = ");
					cfqueryparam(value=variables.blog.getPageLanguageCode(), cfsqltype="cf_sql_varchar", maxlength="20");
				} else {
					writeOutput(" AND (Post.Language IS NULL OR Post.Language = '' OR Post.Language = ");
					cfqueryparam(value=variables.blog.getTranslations().getMain().code, cfsqltype="cf_sql_varchar", maxlength="20");
					writeOutput(") ");
				}
			}
			if (structKeyExists(arguments.params,"byDay")) {
				writeOutput(" AND #hqlDate("day", "Post.DatePosted")# = ");
				cfqueryparam(value=arguments.params.byDay, cfsqltype="integer");
			}
			if (structKeyExists(arguments.params,"byMonth")) {
				writeOutput(" AND #hqlDate("month", "Post.DatePosted")# = ");
				cfqueryparam(value=arguments.params.byMonth, cfsqltype="integer");
			}
			if (structKeyExists(arguments.params,"byYear")) {
				writeOutput(" AND #hqlDate("year", "Post.DatePosted")# = ");
				cfqueryparam(value=arguments.params.byYear, cfsqltype="integer");
			}
			if (not application.Udf.isLoggedIn() or (structKeyExists(arguments.params, "releasedOnly") and arguments.params.releasedonly)) {
				if (not application.Udf.isLoggedIn()) {
					writeOutput(" AND Post.Released = ");
					cfqueryparam(cfsqltype="cf_sql_bit", value="1");
				}
			}
			if (structKeyExists(arguments.params, "released")) {
				writeOutput(" AND	Post.Released = ");
				cfqueryparam(cfsqltype="cf_sql_bit", value=arguments.params.released);
			}
			if (arguments.released) {
				writeOutput(" AND	Post.Released = ");
				cfqueryparam(cfsqltype="cf_sql_bit", value="1");
			}
			writeOutput(" AND Post.Remove = ");
			cfqueryparam(value="0", cfsqltype="cf_sql_bit");
			writeOutput(" AND Post.BlogRef.BlogId = #application.BlogDbObj.getBlogId()# ");
		}
		if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
		return Data[1]["PostCount"];
	}

	public numeric function getBlogPostCount() output="false" hint="Count of real (non-Page) released blog posts. getPostCount() above has no IsPage-aware filter - it counts every non-removed Post row, Pages included - so it can't be reused here. Used for the curated homepage's Blog Posts section pagination (curatedHomepageContentHtml.cfm), which needs a total that matches what its own getPost(showPages=false, showBlogPosts=true) call actually returns." {
		var Data = [];
		cfquery(name="Data", dbtype="hql") {
			writeOutput(" SELECT new Map (count(PostId) as PostCount)
				FROM Post as Post
				WHERE Post.Remove = ");
			cfqueryparam(value="0", cfsqltype="cf_sql_bit");
			writeOutput(" AND Post.Released = ");
			cfqueryparam(value="1", cfsqltype="cf_sql_bit");
			writeOutput(" AND (Post.IsPage = ");
			cfqueryparam(value="0", cfsqltype="cf_sql_bit");
			writeOutput(" OR Post.IsPage IS NULL) ");
			writeOutput(" AND Post.IsBlogPost = ");
			cfqueryparam(value="1", cfsqltype="cf_sql_bit");
			writeOutput(" AND Post.Title IS NOT NULL
				AND Post.DatePosted IS NOT NULL
				AND Post.BlogRef.BlogId = #application.BlogDbObj.getBlogId()# ");
		}
		if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
		return Data[1]["PostCount"];
	}

	public numeric function getPopularPostsMinPosts() output="false" hint="The number of blog posts a blog needs before the home page shows its Popular Blogs strip (2026-10-31, owner: a new blog showed the same few posts twice on its home page). Blog Options; 20 until set; 0 shows it always. Kept as a setting (Events.cfc getSetting, post 0), not a BlogOption column, so no database change." {
		var value = application.events.getSetting(0, "popularPostsMinPosts", "20");
		return isNumeric(value) ? max(0, int(value)) : 20;
	}

	public boolean function showPopularPostsStrip() output="false" hint="Whether the home page shows the Popular Blogs strip: not switched off (isOff), and the blog has at least getPopularPostsMinPosts() blog posts. The count is kept for ten minutes, since it is asked on every home page view." {
		var minPosts = 0;
		var kept = "";
		if (variables.blog.isOff("popularPosts")) {
			return false;
		}
		minPosts = getPopularPostsMinPosts();
		if (minPosts eq 0) {
			return true;
		}
		kept = application.galaxieBlogPostCount ?: "";
		if (not isStruct(kept) or dateDiff("n", kept.made, now()) gte 10) {
			kept = { made = now(), count = getBlogPostCount() };
			application.galaxieBlogPostCount = kept;
		}
		return kept.count gte minPosts;
	}

	public void function clearMemoryCaches() output="false" hint="Forgets which posts exist (postExists), kept in memory between requests (2026-11-23)." {
		structDelete(variables, "existsCache");
	}

	private struct function postLiveState(required any postId) output="false" hint="Whether a post is live now (released, not removed, its date has come), for the events (2026-11-22)." {
		var state = { live: false, isPage: false };
		var row = "";
		try {
			if (isNumeric(arguments.postId) and arguments.postId gt 0) {
				row = ormExecuteQuery("SELECT new map(Released as Released, Remove as Remove, DatePosted as DatePosted, IsPage as IsPage) FROM Post WHERE PostId = :postId", { postId: javaCast("int", arguments.postId) });
				if (arrayLen(row)) {
					state.isPage = isBoolean(row[1]["IsPage"] ?: false) and row[1]["IsPage"];
					state.live = (isBoolean(row[1]["Released"] ?: false) and row[1]["Released"]) and not (isBoolean(row[1]["Remove"] ?: false) and row[1]["Remove"]) and isDate(row[1]["DatePosted"] ?: "") and dateCompare(row[1]["DatePosted"], variables.blog.blogNow()) lte 0
						// In a language readers don't see yet, it isn't live: nothing is announced, shared or sent.
						and not variables.blog.postIsHidden(arguments.postId);
				}
			}
		} catch (any cfcatch) {
		}
		return state;
	}

	public numeric function insertNewPost(required string postType hint="Pass in the post type- either blogPost or page", required string author hint="Pass in the userId of the post author", required string title, required string description, any datePosted="", any timePosted="", string postUuid="" hint="Used when importing data from previous versions of BlogCfc") output="false" hint="Saves an entry." {
		// See if the post exists by the title
		local.getPost = getPostByTitle(title);
		if (arrayLen(getPost)) {
			// If the title exists, return the current postId and don't  insert. The postId is required for the import tasks
			return getPost[1]["PostId"];
		} else {
			// Load the blog table and get the first record (there only should be one record at this time). This will pass back an object with the value of the blogId. This is needed as the setBlogRef is a foreign key and for some odd reason ColdFusion or Hybernate must have an object passed as a reference instead of a hardcoded value.
			BlogDbObj = entityLoadByPK("Blog", application.BlogDbObj.getBlogId());
			// Determine post type. This will be either blogPost or page
			if (arguments.postType eq 'blogPost' or arguments.postType eq 'event') {
				// An event is a blog post with event details (2026-10-16).
				isBlogPost = true;
				isPage = false;
			} else {
				isBlogPost = false;
				isPage = true;
			}
			// Create a new alias since the title may change. This won't change unless the title was changed.
			// Empty for a title without letters or digits of ours (Chinese, Russian): it gets post-<id> once it has an id, below.
			postAlias = variables.blog.makePostAddress(arguments.title, isPage);
			// Set the UUID
			if (len(arguments.postUuid)) {
				uuid = arguments.postUuid;
			} else {
				uuid = createUUID();
			}
			// Set the date time. Note: the default date time on the dropdown is the current users time so no extra time zone calculations need to be done here.
			if (len(arguments.datePosted) and len(arguments.timePosted)) {
				// Extract the date.
				dateTimePosted = lsParseDateTime(arguments.datePosted & ' ' & arguments.timePosted);
			} else {
				dateTimePosted = variables.blog.blogNow();
			}
			// cfoutputdateTimePosted #dateTimePosted#cfoutput
			// **********************************************************************************************
			// Populate the Post table.
			// *************************************************************************************************
			transaction {
				// Get the user by the username in the Users Obj.
				UserDbObj = entityLoad("Users", { UserId = arguments.author }, "true" );
				// Create a new Post entity
				PostDbObj = entityNew("Post");
				// Use the entity objects to set the data.
				PostDbObj.setBlogRef(BlogDbObj);
				PostDbObj.setUserRef(UserDbObj);
				PostDbObj.setIsBlogPost(isBlogPost);
				PostDbObj.setIsPage(isPage);
				PostDbObj.setPostAlias(variables.blog.fitAlias(postAlias));
				PostDbObj.setTitle(arguments.title);
				PostDbObj.setDescription(arguments.description);
				// The blog sort date here is the same as the date posted
				PostDbObj.setBlogSortDate(dateTimePosted);
				PostDbObj.setDatePosted(dateTimePosted);
				PostDbObj.setPostUuid(uuid);
				PostDbObj.setDate(variables.blog.blogNow());
				// Save the Post.
				EntitySave(PostDbObj);
			}
			if (not len(postAlias)) {
				transaction {
					PostDbObj.setPostAlias(variables.blog.makePostAddress(arguments.title, isPage, PostDbObj.getPostId()));
					EntitySave(PostDbObj);
				}
			}
			announce("post.created", { "postId": val(PostDbObj.getPostId())});
			return PostDbObj.getPostId();
		}
		// cfif arrayLen(getPostByTitle)
	}

	public numeric function savePost(numeric postId, string postType="blogPost", string postUuid="", string alias="", required string title, boolean changeTitleAndLink="false", required string description, string themeId="0", string jsonLd="", any postHeader="", any post="", any datePosted="", any timePosted="", any blogSortDate="", boolean blogSortDateChanged="false", boolean allowComment="true", string mediaId="", boolean released="true", boolean promote="false", boolean displayOnRss="true", string readAccess="(unchanged)" hint="Who can read it (2026-11-19): empty = everyone, members = signed-in members. Left out, the post keeps what it has, so other callers never open or close a post by accident.", boolean remove="false", string redirectUrl="", string redirectType="", string postCategories="", string postTags="", string pageCollectionIdList="" hint="Which Page Collection(s) this Page belongs to - only meaningful when the post is a Page.", string relatedPosts="", string numViews="", boolean emailSubscriber="false", string releaseCapabilities="(session)" hint="The capabilities of whoever saves (2026-12-09): only someone with ReleasePost releases a post that isn't released yet. Left out, the session's.") output="false" hint="Saves a post." {
		if (not postExists(arguments.postId)) {
			variables.utils.throw("The post, '#arguments.postid#', does not exist.");
		}
		// We need to inspect this post to determine if it had been released ( getPostByPostId(postId, showPendingPosts, showRemovedPosts) ).
		local.getPost = application.blog.posts.getPostByPostId(arguments.postId,true,true);
		// IndexNow (2026-11-11): whether it was live, and where, before this save.
		var indexNowState = variables.blog.indexNowBefore(arguments.postId);
		// For the events (2026-11-22): was it live before this save?
		var liveBefore = postLiveState(arguments.postId);
		var liveAfter = "";
		// cfdump var="#getPost#" label="getPost"<br/>
		// Determine post type. This will be either blogPost or page
		if (arguments.postType eq 'blogPost' or arguments.postType eq 'event') {
			// An event is a blog post with event details (2026-10-16).
			isBlogPost = true;
			isPage = false;
		} else {
			isBlogPost = false;
			isPage = true;
		}
		// Only certain authorized users may release a post. However, we don't  want to change a currently released post if the editor changed some of the text. Note: the session.capabilityList will not be present when importing data from a previous blog version.
		try {
			if (arguments.postId and not application.blog.users.isCapabilityAuthorized(arguments.releaseCapabilities eq "(session)" ? session.capabilityList : arguments.releaseCapabilities,'ReleasePost')) {
				// Is the post in non released status?
				if (getPost[1]["Released"] neq 1) {
					// Keep it non released
					released = 0;
				}
			} else {
				released = arguments.released;
			}
		} catch (any cfcatch) {
			released = 0;
		}
		// If the post has not yet been released, create a new alias since the title may change. Creating a new post link after the post has been released can impact SEO, especially if the post has already been indexed by Google.
		if (arguments.changeTitleAndLink) {
			// Sync the alias and title
			postAlias = variables.blog.makePostAddress(arguments.title, isPage, val(arguments.postId), getPost[1]["PostAlias"] ?: "");
		} else {
			// Use the previous post alias for the link. If there is an error here it generally means that the getPost method did not return a post. Check the arguments for the getPost function above.
			postAlias = getPost[1]["PostAlias"] ?: "";
			// Saved before titles in Chinese, Russian and the like had an address: it gets one, as it can't be opened without.
			if (not len(postAlias)) {
				postAlias = variables.blog.makePostAddress(arguments.title, isPage, val(arguments.postId));
			}
		}
		// Handle the post
		// Fix the tags that may come in with a &lt; and &gt; characters that tinyMce puts in. Most of the directives will be used using the postHeader interface which uses a textaread instead of tiny mce.
		arguments.post = RendererObj.renderMoreTagFromTinyMce(arguments.post);
		// Determine if there are any more blocks
		moreStruct = getMoreBlocksFromPost(arguments.post);
		// Get the body and more body from the struct. The body is everything before the more tag, more body is everything after.
		body = moreStruct.body;
		moreBody = moreStruct.moreBody;
		// Set the date time.
		if (len(arguments.datePosted) and len(arguments.timePosted)) {
			// don't modify the date that the user sent in
			dateTimePosted = arguments.datePosted & ' ' & arguments.timePosted;
		} else if (len(arguments.datePosted)) {
			// We can also just send in a properly formatted datePosted with the time and omit the time arg
			dateTimePosted = arguments.datePosted;
		} else {
			// Blog now already has the time zone info
			dateTimePosted = variables.blog.blogNow();
		}
		// Handle the sort date. This is only different than the date posted when the user wants to sort a blog post in a different order than the sort date.
		if (len(arguments.blogSortDate) and arguments.blogSortDateChanged) {
			blogSortDate = arguments.blogSortDate;
		} else {
			blogSortDate = dateTimePosted;
		}
		// **********************************************************************************************
		// Populate the Post table.
		// *************************************************************************************************
		transaction {
			// Get the user by the username in the Users Obj.
			UserDbObj = entityLoad("Users", { UserId = arguments.author }, "true" );
			if (arguments.postId) {
				// Load the entity.
				PostDbObj = entityLoad("Post", { postId = arguments.postId }, "true" );
			} else {
				// Create a new Post entity
				PostDbObj = entityNew("Post");
			}
			PostDbObj.setIsBlogPost(isBlogPost);
			PostDbObj.setIsPage(isPage);
			// Use the entity objects to set the data.
			if (len(arguments.postUuid)) {
				PostDbObj.setPostUuid(arguments.postUuid);
			}
			PostDbObj.setUserRef(UserDbObj);
			PostDbObj.setThemeRef(arguments.themeId);
			PostDbObj.setPostAlias(variables.blog.fitAlias(postAlias));
			// Apostrophe's can't be in the title. A translation keeps them as the typographic one (5.35): French and Italian titles
			// need theirs (L'hiver became Lhiver).
			PostDbObj.setTitle(replace(arguments.title, "'", len(PostDbObj.getLanguage() ?: "") ? chr(8217) : "", "all"));
			PostDbObj.setDescription(arguments.description);
			if (len(arguments.postHeader)) {
				PostDbObj.setPostHeader(arguments.postHeader);
			}
			PostDbObj.setBody(body);
			PostDbObj.setMoreBody(moreBody);
			PostDbObj.setReleased(released);
			PostDbObj.setAllowComment(arguments.allowcomment);
			PostDbObj.setPromote(arguments.promote);
			PostDbObj.setDisplayOnRss(arguments.displayOnRss);
			if (arguments.readAccess neq "(unchanged)") {
				PostDbObj.setReadAccess(arguments.readAccess);
			}
			PostDbObj.setRemove(arguments.remove);
			PostDbObj.setRedirectUrl(arguments.redirectUrl);
			if (len(arguments.redirectUrl) and len(arguments.redirectType)) {
				PostDbObj.setRedirectType(arguments.redirectType);
			} else {
				// If the user eliminates the redirection string once it is set, also eliminate the redirect type.
				PostDbObj.setRedirectType('');
			}
			if (isNumeric(arguments.numViews)) {
				PostDbObj.setNumViews(arguments.numViews);
			}
			PostDbObj.setBlogSortDate(blogSortDate);
			PostDbObj.setDatePosted(dateTimePosted);
			PostDbObj.setDate(variables.blog.blogNow());
			// **********************************************************************************************
			// When inserting new records, if the mediaId was sent, insert a post reference into the Media table.
			// Note: when updating records, the save media function handles this for us.
			// *************************************************************************************************
			if (not arguments.postId and arguments.mediaId) {
				// Instantiate the media obj
				MediaDbObj = entityLoadByPK("Media", arguments.mediaId);
				// Insert the PostRef into the media table
				MediaDbObj.setPostRef(PostDbObj);
				// Save Media.
				EntitySave(MediaDbObj);
				// Also, insert the EnclosureMediaRef into the Post table.
				PostDbObj.setEnclosureMediaRef = MediaDbObj;
			}
			// cfif arguments.mediaId
			// **********************************************************************************************
			// When inserting new records, if the mapId was sent, insert the post reference into the Map table.
			// Note: when updating records, the save map function does this for us.
			// *************************************************************************************************
			if (not arguments.postId and arguments.mapId) {
				// Instantiate the media obj
				MapDbObj = entityLoadByPK("Map", arguments.mediaId);
				// Insert the PostRef into the media table
				MapDbObj.setPostRef(PostDbObj);
				// Save Media.
				EntitySave(MapDbObj);
				// Also, insert the EnclosureMediaRef into the Post table.
				PostDbObj.setEnclosureMapRef = MapDbObj;
			}
			// cfif arguments.mediaId
			// Finally, save the Post.
			EntitySave(PostDbObj);
		}
		// **********************************************************************************************
		// Save post categories
		// *************************************************************************************************
		if (len(arguments.postCategories)) {
			variables.blog.categories.savePostCategories(arguments.postId, arguments.postCategories);
		}
		// **********************************************************************************************
		// Save post tags
		// *************************************************************************************************
		if (len(arguments.postTags)) {
			variables.blog.tags.savePostTags(arguments.postId, arguments.postTags);
		}
		// **********************************************************************************************
		// Save Page Collections membership - only meaningful for a Page, but always safe to call (an empty
		// list on a Post is just a no-op replace-all).
		// *************************************************************************************************
		if (isPage) {
			variables.blog.pageCollections.setPageCollectionsForPost(arguments.postId, arguments.pageCollectionIdList);
		}
		// **********************************************************************************************
		// Save the related posts
		// *************************************************************************************************
		// Get the posts that are related to this post before the related posts are changed. The cached pages of these posts have to be cleared too (see the flush at the end of this function), and the posts that are no longer related to this post would be lost after saving.
		previousRelatedPostIdList = getRelatedPostIdList(arguments.postId);
		saveRelatedPosts(arguments.postId, arguments.relatedPosts);
		// **********************************************************************************************
		// Clear html cache, and schedule potential future posts.
		// *************************************************************************************************
		// Email to the subscribers if this is a blog post
		if (arguments.emailSubscriber and postIsBlogPost(arguments.postId)) {
			// Email the post
			cfinvoke(component=application.blog.posts, method="sendPostEmailToSubscribers", returnvariable="emailSent") {
				cfinvokeargument(name="postId", value=arguments.postId);
				cfinvokeargument(name="markTestCopy", value=variables.blog.getReleasedPostEmailMode() eq "auto");
				// Bypass any errors since the admin already confirmed that they want to send the email.
				cfinvokeargument(name="byPassErrors", value="true");
			}
		}
		// cfif arguments.emailSubscriber
		// Handle future posts.
		// Not for someone who can't release posts: the task would publish it for them (2026-12-16).
		if (dateCompare(dateTimePosted, variables.blog.blogNow()) is 1 and (released or application.blog.users.isCapabilityAuthorized(arguments.releaseCapabilities eq "(session)" ? (session.capabilityList ?: "ReleasePost") : arguments.releaseCapabilities, "ReleasePost"))) {
			// Delete any previous tasks.
			try {
				cfschedule(action="delete", task="schedulePost#URL.postId#");
			} catch (any cfcatch) {
				error="Task can't be found";
			}
			// To shedule the task to run at the correct date, translate the client date to the date on the server. The server may reside in a different time zone than the blog owner
			serverDateTime = application.blog.getServerDateTime(dateTimePosted);
			// Create a task to email and release the post in the future.
			cfschedule(action="update", task="schedulePost#postId#", operation="HTTPRequest", startDate=dateFormat(serverDateTime), startTime=timeFormat(serverDateTime), url="#application.blogHostUrl#/api/handleFuturePost.cfm?postId=#arguments.postId#", interval="once");
		}
		// cfif dateCompare(getPost[1]["DatePosted"], variables.blog.blogNow()) is 1
		// Clear the cached html of this post (and the pods, cards and feeds that list it) whenever the post is saved. This must also be done when the post is not released: if the post was unreleased or edited, the html that was cached earlier would otherwise keep being shown.
		variables.blog.flushGalaxieCache(type='post', postId="#arguments.postId#", relatedPostIdList="#previousRelatedPostIdList#");
		// Tell the search engines when it's live now, or was live before (2026-11-11).
		variables.blog.indexNowAfter(arguments.postId, indexNowState);
		// The events (2026-11-22): published when it just went live, unpublished when it stopped being live, otherwise updated.
		liveAfter = postLiveState(arguments.postId);
		if (liveAfter.live and not liveBefore.live) {
			announce("post.published", { "postId": val(arguments.postId), "isPage": liveAfter.isPage });
		} else if (liveBefore.live and not liveAfter.live) {
			announce("post.unpublished", { "postId": val(arguments.postId), "isPage": liveAfter.isPage });
		} else {
			announce("post.updated", { "postId": val(arguments.postId), "isPage": liveAfter.isPage, "live": liveAfter.live });
		}
		return PostDbObj.getPostId();
	}

	public numeric function releaseFuturePosts(required numeric postId) output="false" hint="Handles future posts" {
		if (not postExists(arguments.postId)) {
			variables.utils.throw("The post, '#arguments.postId#', does not exist.");
		}
		// Notes to check are still in it: it stays a draft, and the owner is told (2026-12-21).
		local.checkNotes = getPostCheckNotes(arguments.postId);
		if (local.checkNotes.count) {
			emailHeldPost(arguments.postId, local.checkNotes.title, local.checkNotes.message);
			return 0;
		}
		// **********************************************************************************************
		// Release the post.
		// *************************************************************************************************
		transaction {
			// Load the entity.
			PostDbObj = entityLoad("Post", { postId = arguments.postId }, "true" );
			PostDbObj.setReleased(true);
			PostDbObj.setDate(variables.blog.blogNow());
			// Save the Post.
			EntitySave(PostDbObj);
		}
		// **********************************************************************************************
		// Send email
		// *************************************************************************************************
		cfinvoke(component=application.blog.posts, method="sendPostEmailToSubscribers", returnvariable="emailSent") {
			cfinvokeargument(name="postId", value=arguments.postId);
			// Bypass any errors since the admin already confirmed that they want to send the email.
			cfinvokeargument(name="byPassErrors", value="true");
		}
		// Refresh the Galaxie Cache objects
		variables.blog.flushGalaxieCache(type='post', postId='#arguments.postId#');
		// It's live now: tell the search engines (2026-11-11).
		variables.blog.indexNowAfter(arguments.postId);
		announce(variables.blog.postIsHidden(arguments.postId) ? "post.updated" : "post.published", { "postId": val(arguments.postId), "isPage": postLiveState(arguments.postId).isPage });
		return PostDbObj.getPostId();
	}

	public struct function scheduleRelease(required numeric postId, required date releaseDateTime) output="false" hint="Schedules a post to release itself automatically at a future date/time, from the dedicated Schedule Release admin window (scheduleRelease.cfm) rather than only as a side effect of changing Date Posted on the main post form. Deliberately leaves Released false the whole time it's pending - releaseFuturePosts() (run by the cfschedule task this creates, same as the 'Handle future posts' block above) is what actually flips Released to true at the real release moment. Keeping Released false in the meantime means this window's own reschedule/cancel UI stays usable (it treats a Released post as already live and hides the scheduling form), and the post stays reliably hidden from the public site while pending regardless of how any given front-end query happens to treat a future DatePosted." {
		var response = { success = false, errorMessage = "" };
		var PostDbObj = "";
		var serverDateTime = "";
		var checkNotes = {};
		if (not postExists(arguments.postId)) {
			response.errorMessage = "The post, '#arguments.postId#', does not exist.";
			return response;
		}
		if (dateCompare(arguments.releaseDateTime, variables.blog.blogNow()) is not 1) {
			response.errorMessage = "Pick a date and time in the future.";
			return response;
		}
		// Notes to check are still in the saved post (2026-12-21). The window shows this as HTML.
		checkNotes = getPostCheckNotes(arguments.postId);
		if (checkNotes.count) {
			response.errorMessage = "The post wasn't scheduled. #encodeForHtml(checkNotes.message)# Take them out and save the post, then schedule it.";
			return response;
		}
		// A live post that's scheduled again comes down until then (IndexNow, 2026-11-11).
		var indexNowState = variables.blog.indexNowBefore(arguments.postId);
		transaction {
			PostDbObj = entityLoad("Post", { postId = arguments.postId }, "true" );
			PostDbObj.setReleased(false);
			PostDbObj.setDatePosted(arguments.releaseDateTime);
			// The sort date follows (2026-11-20, owner): scheduled posts line up in the order they go out.
			PostDbObj.setBlogSortDate(arguments.releaseDateTime);
			EntitySave(PostDbObj);
		}
		// Delete any previous task for this post before scheduling the new one, same as the savePost() "Handle future posts" block does.
		try {
			cfschedule(action="delete", task="schedulePost#arguments.postId#");
		} catch (any cfcatch) {
			error="Task can't be found";
		}
		// Translate the client date to the date on the server, same as the savePost() block - the server may reside in a different time zone than the blog owner.
		serverDateTime = variables.blog.getServerDateTime(arguments.releaseDateTime);
		cfschedule(action="update", task="schedulePost#arguments.postId#", operation="HTTPRequest", startDate=dateFormat(serverDateTime), startTime=timeFormat(serverDateTime), url="#application.blogHostUrl#/api/handleFuturePost.cfm?postId=#arguments.postId#", interval="once");
		variables.blog.flushGalaxieCache(type='post', postId="#arguments.postId#");
		variables.blog.indexNowAfter(arguments.postId, indexNowState);
		response.success = true;
		return response;
	}

	public boolean function cancelScheduledRelease(required numeric postId) output="false" hint="Deletes a post's pending cfschedule release task, from the Schedule Release admin window. Deliberately leaves the Post row itself untouched (Released stays false, DatePosted stays whatever it was set to) - only the pending task goes away, matching the window's own 'The post itself was not changed' message." {
		var cancelled = false;
		try {
			cfschedule(action="delete", task="schedulePost#arguments.postId#");
			cancelled = true;
		} catch (any cfcatch) {
			cancelled = false;
		}
		return cancelled;
	}

	public struct function getScheduledReleaseInfo(required numeric postId) output="false" hint="Reads whether a post currently has a pending cfschedule release task (created by scheduleRelease() above, or by the savePost() 'Handle future posts' block), for the Schedule Release admin window to show current status instead of only working blind." {
		var info = { scheduled = false, startDate = "", startTime = "" };
		var tasks = "";
		var getTask = "";
		// A scheduler that can't be read (2026-12-10: one on a test server answered every list with an error) means no task is
		// known: the post isn't treated as scheduled, so drafts can still be saved.
		try {
			cfschedule(action="list", result="tasks");
		} catch (any cfcatch) {
			return info;
		}
		getTask = queryExecute("SELECT StartDate, StartTime FROM tasks
			WHERE Task = :postId", { postId = { value = "schedulePost#arguments.postId#" } }, { dbtype = "query" });
		if (getTask.recordCount) {
			info.scheduled = true;
			info.startDate = dateFormat(getTask.startDate[1], "mmmm d, yyyy");
			info.startTime = timeFormat(getTask.startTime[1], "h:mm tt");
		}
		return info;
	}

	public numeric function savePostHeader(numeric postId, string postHeader="") output="false" hint="Saves the post header." {
		if (not postExists(arguments.postId)) {
			variables.utils.throw("The post, '#arguments.postId#', does not exist.");
		}
		// **********************************************************************************************
		// Populate the Post Header.
		// *************************************************************************************************
		transaction {
			// Load the entity.
			PostDbObj = entityLoad("Post", { postId = arguments.postId }, "true" );
			PostDbObj.setPostHeader(arguments.postHeader);
			PostDbObj.setDate(variables.blog.blogNow());
			// Save the Post.
			EntitySave(PostDbObj);
		}
		return PostDbObj.getPostId();
	}

	// **********************************************************************************************
	// 	Populate the Post CSS.
	// *************************************************************************************************

	public numeric function savePostCss(numeric postId, string postCss="") output="false" hint="Saves the post CSS." {
		if (not postExists(arguments.postId)) {
			variables.utils.throw("The post, '#arguments.postId#', does not exist.");
		}
		transaction {
			// Load the entity.
			PostDbObj = entityLoad("Post", { postId = arguments.postId }, "true" );
			PostDbObj.setCSS(arguments.postCss);
			PostDbObj.setDate(variables.blog.blogNow());
			// Save the Post.
			EntitySave(PostDbObj);
		}
		return PostDbObj.getPostId();
	}

	public numeric function savePostReadAccess(required numeric postId, string readAccess="") output="false" hint="Saves who can read a post (2026-11-20; used for a new post): empty = everyone, members, or groups:,1,4,. The caller normalizes the value. Clears the post's cached html, since a cached page could otherwise keep showing the whole post to everyone." {
		if (not postExists(arguments.postId)) {
			variables.utils.throw("The post, '#arguments.postId#', does not exist.");
		}
		transaction {
			local.PostDbObj = entityLoad("Post", { postId = arguments.postId }, "true" );
			local.PostDbObj.setReadAccess(arguments.readAccess);
			local.PostDbObj.setDate(variables.blog.blogNow());
			EntitySave(local.PostDbObj);
		}
		variables.blog.flushGalaxieCache(type='post', postId='#arguments.postId#');
		return local.PostDbObj.getPostId();
	}

	// **********************************************************************************************
	// 	Populate the Post Javascript.
	// *************************************************************************************************

	public numeric function savePostJavaScript(numeric postId, string postJavaScript="") output="false" hint="Saves the post JavaScript." {
		if (not postExists(arguments.postId)) {
			variables.utils.throw("The post, '#arguments.postId#', does not exist.");
		}
		transaction {
			// Load the entity.
			PostDbObj = entityLoad("Post", { postId = arguments.postId }, "true" );
			PostDbObj.setJavaScript(arguments.postJavaScript);
			PostDbObj.setDate(variables.blog.blogNow());
			// Save the Post.
			EntitySave(PostDbObj);
		}
		return PostDbObj.getPostId();
	}

	// **********************************************************************************************
	// 	Populate the Post Alias.
	// *************************************************************************************************

	public numeric function savePostAlias(numeric postId, string postAlias="") output="false" hint="Saves the post alias." {
		if (not postExists(arguments.postId)) {
			variables.utils.throw("The post, '#arguments.postId#', does not exist.");
		}
		// The old address, for IndexNow (2026-11-11).
		var indexNowState = variables.blog.indexNowBefore(arguments.postId);
		transaction {
			// Load the entity.
			PostDbObj = entityLoad("Post", { PostId = arguments.postId }, "true" );
			arguments.postAlias = variables.blog.fitAlias(arguments.postAlias);
			// A page can't be called after one of the blog's languages (fr, de): /fr/ is the French side of the blog (5.35).
			if (isBoolean(PostDbObj.getIsPage() ?: false) and PostDbObj.getIsPage() and variables.blog.getTranslations().isReservedAlias(arguments.postAlias)) {
				arguments.postAlias = arguments.postAlias & "-page";
			}
			PostDbObj.setPostAlias(arguments.postAlias);
			PostDbObj.setDate(variables.blog.blogNow());
			// Save the Post.
			EntitySave(PostDbObj);
		}
		// Refresh the Galaxie Cache post objects. This clears the cached page of this post and the related posts that link to it, the comments, the pods, cards and feeds that list the post. Note: this used to use the 'theme' type, which cleared the posts, bio, fonts, footers and menus of every theme.
		variables.blog.flushGalaxieCache(type='post', postId='#arguments.postId#');
		// The post may be a page, and the navigation menu (the header) and the footer may link to it using the alias.
		variables.blog.flushGalaxieCacheFiles(application.baseUrl & '/cache/header', 'topMenu');
		variables.blog.flushGalaxieCacheFiles(application.baseUrl & '/cache/footer', 'footer');
		// A live post's new address, and its old one (2026-11-11).
		variables.blog.indexNowAfter(arguments.postId, indexNowState);
		return PostDbObj.getPostId();
	}

	public void function deletePost(required numeric postId, numeric deletedBy=-1 hint="The userId of whoever deletes it (2026-12-09); left out, the session's user.") output="false" hint="Replaces the deleteEntry function" {
		// A last copy, so it can be brought back for 30 days (Deleted posts and pages, 2026-11-18, PostRevisions.cfc).
		variables.blog.getPostRevisions().keepDeleted(arguments.postId, arguments.deletedBy gte 0 ? arguments.deletedBy : (isDefined("session.userName") ? val(variables.blog.users.getUserIdByUserName(session.userName)) : 0));
		// Everyone's autosave of it goes too (2026-11-18).
		try {
			variables.blog.getPostAutosave().discardPost(arguments.postId);
		} catch (any cfcatch) {
			cflog(file="galaxieBlogErrors", type="warning", text=(request.galaxieLogSite ?: "") & "Post #arguments.postId# deleted, but its autosaves were not: #cfcatch.message#");
		}
		// Get the posts that are related to this post before the relations are deleted. The cached pages of these posts list this post, so they have to be cleared after the post is deleted.
		relatedPostIdList = getRelatedPostIdList(arguments.postId);
		// Where it was, if it was live, so the search engines can drop it (IndexNow, 2026-11-11).
		var indexNowState = variables.blog.indexNowBefore(arguments.postId);
		transaction {
			// Load the post object
			PostDbObj = entityLoadByPK("Post", arguments.postId);
			// Remove the enclosures so that we don't get a constraint errors
			PostDbObj.setEnclosureMedia(javaCast("null",""));
			// And set the enclosureCarousel to null
			PostDbObj.setEnclosureCarousel(javaCast("null",""));
			// Write those null enclosure references now, while the row still exists. Otherwise the change is only flushed after the HQL delete below, and Hibernate tries to update a row that is already gone (OptimisticLockException).
			ormFlush();
			// Load and delete any associated maps. We must do this from the child map object and can't perform this on the parent post object without causing constraint related errors
			MapDbObj = entityLoad("Map", { PostRef = PostDbObj } );
			// Do one or more maps exist?
			if (!isNull(MapDbObj) and isObject(MapDbObj)) {
				// Loop over the map array. There may be multiple map objects
				cfloop(index="i", item="Map", array=MapDbObj) {
					// Remove the postRef in the parent post table to bypass constraint errors
					Map.setPostRef(javaCast("null",""));
				}
			}
			// Delete the post media
			cfquery(name="Data", dbtype="hql") {
				writeOutput(" DELETE FROM PostMedia as PostMedia
					WHERE
					PostMedia.PostRef.PostId = #PostDbObj.getPostId()# ");
			}
			// Delete the associated post categories
			cfquery(name="Data", dbtype="hql") {
				writeOutput(" DELETE FROM PostCategoryLookup as PostCategoryLookup
					WHERE
					PostCategoryLookup.PostRef.PostId = #PostDbObj.getPostId()# ");
			}
			// Delete the associated post categories
			cfquery(name="Data", dbtype="hql") {
				writeOutput(" DELETE FROM PostCategoryLookup as PostCategoryLookup
					WHERE
					PostCategoryLookup.PostRef.PostId = #PostDbObj.getPostId()# ");
			}
			// Delete the rows that reference this post and were not handled above. Each one is a foreign key to Post, so the Post delete below fails with a constraint error while any of them still exist (this is what blocked the delete on a live post with reads). The read rows of this post's comments must go before the comments do.
			cfquery(name="Data", dbtype="hql") {
				writeOutput(" DELETE FROM CommentRead as CommentRead
					WHERE CommentRead.CommentRef.CommentId IN (SELECT Comment.CommentId FROM Comment as Comment WHERE Comment.PostRef.PostId = #PostDbObj.getPostId()#) ");
			}
			cfquery(name="Data", dbtype="hql") {
				writeOutput(" DELETE FROM PostRead as PostRead
					WHERE PostRead.PostRef.PostId = #PostDbObj.getPostId()# ");
			}
			cfquery(name="Data", dbtype="hql") {
				writeOutput(" DELETE FROM PostRating as PostRating
					WHERE PostRating.PostRef.PostId = #PostDbObj.getPostId()# ");
			}
			cfquery(name="Data", dbtype="hql") {
				writeOutput(" DELETE FROM PostRssFeed as PostRssFeed
					WHERE PostRssFeed.PostRef.PostId = #PostDbObj.getPostId()# ");
			}
			cfquery(name="Data", dbtype="hql") {
				writeOutput(" DELETE FROM PostSubscriber as PostSubscriber
					WHERE PostSubscriber.PostRef.PostId = #PostDbObj.getPostId()# ");
			}
			cfquery(name="Data", dbtype="hql") {
				writeOutput(" DELETE FROM PostTagLookup as PostTagLookup
					WHERE PostTagLookup.PostRef.PostId = #PostDbObj.getPostId()# ");
			}
			// Delete related posts.
			cfquery(name="Data", dbtype="hql") {
				writeOutput(" DELETE FROM RelatedPost
					WHERE
					PostRef = #PostDbObj.getPostId()#
					OR RelatedPostRef = #PostDbObj.getPostId()# ");
			}
			// Delete the comments.
			cfquery(name="Data", dbtype="hql") {
				writeOutput(" DELETE FROM Comment as Comment
					WHERE
					Comment.PostRef.PostId = #PostDbObj.getPostId()# ");
			}
			// Delete the visitor logs.
			// The object itself, not its id (2026-12-20): PostRef is mapped missingRowIgnored, so Hibernate 5 adds a join for its id, which a DELETE can't have.
			ormExecuteQuery("DELETE FROM VisitorLog as VisitorLog WHERE VisitorLog.PostRef = :post", { post = PostDbObj });
			// Remove the post's docs/page collection memberships. PageCollectionMemberLookup is managed with raw SQL (not an ORM entity), so the HQL deletes above don't reach it. Without this, deleted pages leave orphan rows that still count toward a collection. The table may be missing on a database that has never had page collections, so a failure here is ignored.
			try {
				Data = queryExecute("DELETE FROM PageCollectionMemberLookup
					WHERE PostRef = :postId", { postId = { value = arguments.postId, cfsqltype = "cf_sql_integer" } }, { datasource = application.dsn });
			} catch (any cfcatch) {
			}
			// Finally, delete the post record
			cfquery(name="Data", dbtype="hql") {
				writeOutput(" DELETE FROM Post
					WHERE
					PostId = #PostDbObj.getPostId()# ");
			}
			// cfset EntityDelete(PostDbObj)
			// Delete the PostDbObj variable to ensure that the record doesn't stick around and is deleted from ORM memory.
			try {
				void = structDelete( variables, "PostDbObj" );
			} catch (Any cfcatch) {
			}
		}
		// Refresh the Galaxie Cache post objects, including the pages of the posts that were related to this post
		variables.blog.flushGalaxieCache(type='post', postId='#arguments.postId#', relatedPostIdList='#relatedPostIdList#');
		variables.blog.indexNowAfter(arguments.postId, indexNowState, true);
		announce("post.deleted", { "postId": val(arguments.postId)});
	}

	// **********************************************************************************************
	// 	Log that a post is read
	// *************************************************************************************************

	public numeric function logPostRead(required numeric postId, any AnonymousUserDbObj hint="Pass in the anonymous user db object. It may already be available as it is loaded using the core logic template") output="false" hint="Logs the user that read the post." {
		// Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values.
		var PostDbObj = "";
		var PostReadDbObj = "";
		var getAnonymousUser = "";
		// Visitor Logging off (Blog Options): reads aren't saved (2026-10-28).
		if (not application.logVisitors) {
			return 0;
		}
		// Load the post entity.
		PostDbObj = entityLoad("Post", { PostId = arguments.postId }, "true" );
		// Load the AnonymousUserDbObj object using the ip and user agent string
		if (!isDefined("arguments.AnonymousUserDbObj")) {
			// Get the primary key of the AnonymousUser user
			getAnonymousUser = application.blog.visitors.getAnonymousUser(ipAddress=application.blog.getIpAddress(),httpUserAgent=CGI.Http_User_Agent);
			// Load the db object
			AnonymousUserDbObj = entityLoadByPK("AnonymousUser", getAnonymousUser[1]["AnonymousUserId"]);
		}
		// Create a new PostRead object
		PostReadDbObj = entityNew("PostRead");
		// Insert the data
		PostReadDbObj.setPostRef(PostDbObj);
		PostReadDbObj.setAnonymousUserRef(AnonymousUserDbObj);
		PostReadDbObj.setUserRef(AnonymousUserDbObj.getUserRef());
		PostReadDbObj.setDate(now());
		entitySave(PostReadDbObj);
		return 1;
	}

	public boolean function postNeedsKendoCommercial(string body="" hint="The post's Body", string moreBody="" hint="The post's MoreBody (content after a Read More break)", string javaScript="" hint="The post's JavaScript (the scripts above the post). A Kendo demo usually puts its grid there.") output="false" hint="Scans a post's content for anything that requires the Kendo UI Professional library rather than the much smaller Kendo Core. Used on the public-facing site when the DeferKendoCommercialOnPublicSite blog option is enabled, so a post only pulls in the larger Professional download when it actually needs it - see includes/templates/core/seoMetaTags.cfm. Keep this list of signatures up to date as more Professional-only widgets (Scheduler, Gantt, Spreadsheet, PivotGrid, TreeList, etc.) get used in posts - this is the one place that needs to change, rather than every call site." {
		// Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values.
		var i = "";
		var kendoProfessionalSignatures = "";
		var postContent = "";
		// Add a signature here for every Kendo Professional-only widget that might be embedded in a post. A post embeds these by hand-writing the widget's init script directly (eg. $("#id").kendoGrid({...})), rather than through any structured wrapper element, so a plain substring check against the raw content is the only reliable signal.
		kendoProfessionalSignatures = [
			".kendoGrid("
		];
		// The post's JavaScript too (2026-12-06): posts that keep their grid script there loaded Kendo Core and the grid did not show.
		postContent = arguments.body & " " & arguments.moreBody & " " & arguments.javaScript;
		cfloop(from="1", to=arrayLen(kendoProfessionalSignatures), index="i") {
			if (findNoCase(kendoProfessionalSignatures[i], postContent)) {
				return true;
			}
		}
		return false;
	}

	public boolean function postNeedsFullKendoCore(string postContent="" hint="The text of the post to scan: the Body, MoreBody, JavaScript and PostHeader") output="false" hint="Scans a post's content for a Kendo Core widget that is not in the small bundle that the public site loads (kendo.galaxie.public.min.js, see /assets/libs/kendoCore/build-galaxie-bundle.sh). Returns true if the post needs the full Kendo Core bundle (kendo.ui.core.min.js). Keep the list of widgets in the bundle up to date: it is the PUBLIC list in build-galaxie-bundle.sh. Note: this is only used with Kendo Core, a post that needs Kendo Professional is handled by postNeedsKendoCommercial()." {
		// The widgets in the public bundle. The plugin names that are only used by Galaxie Blog directives and the extended dialogs (ExtAlertDialog, etc) are also fine.
		var bundledWidgets = "Window,Validator,PanelBar,ResponsivePanel,Pager,Calendar,Menu,MultiSelect,Splitter,Animate,Stop,Destroy,Widget,Commercial,SourceLocation,Source";
		var bundledDataRoles = "window,validator,panelbar,responsivepanel,pager,calendar,menu,multiselect,splitter";
		var match = "";
		var widgetName = "";
		var dataRolePrefix = 'data-role\s*=\s*["'']?';
		// Widgets that are called with jQuery ($("#id").kendoTabStrip()) or read by name (.data("kendoTabStrip")), and the widget classes that are used directly (kendo.ui.TabStrip)
		for (match in reMatch('kendo[A-Z][A-Za-z]*', arguments.postContent)) {
			widgetName = right(match, len(match) - 5);
			if (not listFind(bundledWidgets, widgetName) and left(widgetName, 3) neq "Ext") {
				return true;
			}
		}
		for (match in reMatch('kendo\.ui\.[A-Z][A-Za-z]*', arguments.postContent)) {
			widgetName = listLast(match, ".");
			if (not listFind(bundledWidgets, widgetName) and left(widgetName, 3) neq "Ext" and widgetName neq "progress") {
				return true;
			}
		}
		// The widgets that are created with the data-role attribute
		for (match in reMatchNoCase(dataRolePrefix & '[a-z]+', arguments.postContent)) {
			widgetName = lCase(reReplaceNoCase(match, dataRolePrefix, ''));
			if (not listFind(bundledDataRoles, widgetName)) {
				return true;
			}
		}
		return false;
	}

	// //***********************************************************************************************
	// 		Post Content Inspection Functions
	// //*************************************************************************************************

	// We can now use cfincludes and other stuff in the post. I put this into a function as I anticipate that this methodology will be used for other purposes other than a cfinclude.
	public string function inspectPostContentForXmlKeywords(required any postContent hint="Pass in the post body") hint="Determines if there is any action needed if the post content contains certain keywords. Returns a list of keywords if the xml keyword has been found." {
		// Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values.
		var xmlKeyWords = "";
		// Preset the var as an empty string.
		xmlKeyWords="";
		// Notes: as of version 3, all of these are placed in the PostHeader column.
		// Some may wonder why I chose this weird format for the directives. Prior to version 3 I needed to include these tags in the actual post, and the original method allowed me to hide the tags and code from being displayed. Using cfincludeTemplatepathcfincludeTemplate would show the content between the tags (ie path) and it was quick to deploy. However, in version 3 I don't need to display these tags in the actual post and am instead putting them in a different column in the database.
		// Use a cfinclude.
		if (arguments.postContent contains "<" & "cfincludeTemplate:" or arguments.postContent contains "<" & "cfincludeTemplate>") {
			if (xmlKeyWords eq "") {
				xmlKeyWords = "cfincludeTemplate";
			} else {
				xmlKeyWords = xmlKeyWords & "," & "cfincludeTemplate";
			}
		}
		// Kendo Commercial. Note: the next two keyword items are new and does not need support using the original directive format with the colon
		// A Galaxie 5 scene as the post's hero (2026-10-19, assets/js/galaxieScene.js): <galaxieScene>name</galaxieScene>.
		if (arguments.postContent contains "<galaxieScene>") {
			xmlKeyWords = listAppend(xmlKeyWords, "galaxieScene");
		}
		if (arguments.postContent contains "<kendoCommercial>") {
			// Get the social media image description if available.
			if (xmlKeyWords eq "") {
				xmlKeyWords = "kendoCommercial";
			} else {
				xmlKeyWords = xmlKeyWords & "," & "kendoCommercial";
			}
		}
		if (arguments.postContent contains "<kendoSourceLocation>") {
			// Get the social media image description if available.
			if (xmlKeyWords eq "") {
				xmlKeyWords = "kendoSourceLocation";
			} else {
				xmlKeyWords = xmlKeyWords & "," & "kendoSourceLocation";
			}
		}
		// Meta tags.
		if (arguments.postContent contains "<titleMetaTag:" or arguments.postContent contains "<titleMetaTag>") {
			// Get the social media image description if available.
			if (xmlKeyWords eq "") {
				xmlKeyWords = "titleMetaTag";
			} else {
				xmlKeyWords = xmlKeyWords & "," & "titleMetaTag";
			}
		}
		if (arguments.postContent contains "<descMetaTag:" or arguments.postContent contains "<descMetaTag>") {
			// Get the social media image description if available.
			if (xmlKeyWords eq "") {
				xmlKeyWords = "descMetaTag";
			} else {
				xmlKeyWords = xmlKeyWords & "," & "descMetaTag";
			}
		}
		// Social media sharing.
		// Images
		if (arguments.postContent contains "<facebookImageUrlMetaData:" or arguments.postContent contains "<facebookImageUrlMetaData>") {
			// Get the social media image description if available.
			if (xmlKeyWords eq "") {
				xmlKeyWords = "facebookImageUrlMetaData";
			} else {
				xmlKeyWords = xmlKeyWords & "," & "facebookImageUrlMetaData";
			}
		}
		if (arguments.postContent contains "<twitterImageUrlMetaData:" or arguments.postContent contains "<twitterImageUrlMetaData>") {
			// Get the social media image description if available.
			if (xmlKeyWords eq "") {
				xmlKeyWords = "twitterImageUrlMetaData";
			} else {
				xmlKeyWords = xmlKeyWords & "," & "twitterImageUrlMetaData";
			}
		}
		// Media
		if (arguments.postContent contains "<facebookVideoUrlMetaData:" or arguments.postContent contains "<facebookVideoUrlMetaData>") {
			// Get the facebook video url if available.
			if (xmlKeyWords eq "") {
				xmlKeyWords = "facebookVideoUrlMetaData";
			} else {
				xmlKeyWords = xmlKeyWords & "," & "facebookVideoUrlMetaData";
			}
		}
		if (arguments.postContent contains "<twitterVideoUrlMetaData:" or arguments.postContent contains "<twitterVideoUrlMetaData>") {
			// Get the twitter video url if available. If this argument is set, the twitter card will change from 'summary_large_image' to 'player'.
			if (xmlKeyWords eq "") {
				xmlKeyWords = "twitterVideoUrlMetaData";
			} else {
				xmlKeyWords = xmlKeyWords & "," & "twitterVideoUrlMetaData";
			}
		}
		// Custom social media description (I am not using this in Gregory's Blog yet)
		if (arguments.postContent contains "<socialMediaDescMetaData:" or arguments.postContent contains "<socialMediaDescMetaData>") {
			// Get the social media image description if available.
			if (xmlKeyWords eq "") {
				xmlKeyWords = "socialMediaDescMetaData";
			} else {
				xmlKeyWords = xmlKeyWords & "," & "socialMediaDescMetaData";
			}
		}
		// Media player arguments
		if (arguments.postContent contains "<videoType:" or arguments.postContent contains "<videoType>") {
			// The video type will be either video/mp4, video/webm, audio/mp3, audio/ogg, YouTube, or Vimeo
			if (xmlKeyWords eq "") {
				xmlKeyWords = "videoType";
			} else {
				xmlKeyWords = xmlKeyWords & "," & "videoType";
			}
		}
		// The image on top of the video when it does not play.
		if (arguments.postContent contains "<videoPosterImageUrl:" or arguments.postContent contains "<videoPosterImageUrl>") {
			// Get the social media image description if available.
			if (xmlKeyWords eq "") {
				xmlKeyWords = "videoPosterImageUrl";
			} else {
				xmlKeyWords = xmlKeyWords & "," & "videoPosterImageUrl";
			}
		}
		if (arguments.postContent contains "<smallVideoSourceUrl:" or arguments.postContent contains "<smallVideoSourceUrl>") {
			// We are supplying different sizes to fit the device.
			if (xmlKeyWords eq "") {
				xmlKeyWords = "smallVideoSourceUrl";
			} else {
				xmlKeyWords = xmlKeyWords & "," & "smallVideoSourceUrl";
			}
		}
		if (arguments.postContent contains "<mediumVideoSourceUrl:" or arguments.postContent contains "<mediumVideoSourceUrl>") {
			// We are supplying different sizes to fit the device.
			if (xmlKeyWords eq "") {
				xmlKeyWords = "mediumVideoSourceUrl";
			} else {
				xmlKeyWords = xmlKeyWords & "," & "mediumVideoSourceUrl";
			}
		}
		if (arguments.postContent contains "<largeVideoSourceUrl:" or arguments.postContent contains "<largeVideoSourceUrl>") {
			// We are supplying different sizes to fit the device.
			if (xmlKeyWords eq "") {
				xmlKeyWords = "largeVideoSourceUrl";
			} else {
				xmlKeyWords = xmlKeyWords & "," & "largeVideoSourceUrl";
			}
		}
		// Video captions
		if (arguments.postContent contains "<videoCaptionsUrl:" or arguments.postContent contains "<videoCaptionsUrl>") {
			// Supply the link to the WebVTT file
			if (xmlKeyWords eq "") {
				xmlKeyWords = "videoCaptionsUrl";
			} else {
				xmlKeyWords = xmlKeyWords & "," & "videoCaptionsUrl";
			}
		}
		// Set videoCrossOrigin to true when using media outside of your own site.
		if (arguments.postContent contains "<videoCrossOrigin:" or arguments.postContent contains "<videoCrossOrigin>") {
			// Get the cross origin property
			if (xmlKeyWords eq "") {
				xmlKeyWords = "videoCrossOrigin";
			} else {
				xmlKeyWords = xmlKeyWords & "," & "videoCrossOrigin";
			}
		}
		// The next two blocks, videoWidthMetaData and videoHeightMetaData, apply to both facebook and twitter.
		if (arguments.postContent contains "<videoWidthMetaData:" or arguments.postContent contains "<videoWidthMetaData>") {
			// Get the width.
			if (xmlKeyWords eq "") {
				xmlKeyWords = "videoWidthMetaData";
			} else {
				xmlKeyWords = xmlKeyWords & "," & "videoWidthMetaData";
			}
		}
		if (arguments.postContent contains "<videoHeightMetaData:" or arguments.postContent contains "<videoHeightMetaData>") {
			// meta data.
			if (xmlKeyWords eq "") {
				xmlKeyWords = "videoHeightMetaData";
			} else {
				xmlKeyWords = xmlKeyWords & "," & "videoHeightMetaData";
			}
		}
		// YouTube
		if (arguments.postContent contains "<youTubeUrl:" or arguments.postContent contains "<youTubeUrl>") {
			// Get the url.
			if (xmlKeyWords eq "") {
				xmlKeyWords = "youTubeUrl";
			} else {
				xmlKeyWords = xmlKeyWords & "," & "youTubeUrl";
			}
		}
		// Vimeo
		if (arguments.postContent contains "<vimeoVideoId:" or arguments.postContent contains "<vimeoVideoId>") {
			// Get the url.
			if (xmlKeyWords eq "") {
				xmlKeyWords = "vimeoVideoId";
			} else {
				xmlKeyWords = xmlKeyWords & "," & "vimeoVideoId";
			}
		}
		// Structured data (Not used yet)
		if (arguments.postContent contains "<articleStructuredOrgLogoUrl:" or arguments.postContent contains "<articleStructuredOrgLogoUrl>") {
			// Include the full path to the org logo. The org logo should be 112x112px at a minimum.
			if (xmlKeyWords eq "") {
				xmlKeyWords = "articleStructuredOrgLogoUrl";
			} else {
				xmlKeyWords = xmlKeyWords & "," & "articleStructuredOrgLogoUrl";
			}
		}
		// Google prefers to have 3 images: a 16/9 image, 4/3 and a 1/1.
		if (arguments.postContent contains "<includeGoogleStructuredImage16_9:" or arguments.postContent contains "<includeGoogleStructuredImage16_9>") {
			// The 16x9 image is 1200 pixels wide and 675 wide. The Image.cfc will autormatically create this image when making a post and save it to the /enclosures/google/16_9 directory if it can.
			if (xmlKeyWords eq "") {
				xmlKeyWords = "includeGoogleStructuredImage16_9";
			} else {
				xmlKeyWords = xmlKeyWords & "," & "includeGoogleStructuredImage16_9";
			}
		}
		if (arguments.postContent contains "<includeGoogleStructuredImage4_3:" or arguments.postContent contains "<includeGoogleStructuredImage4_3>") {
			// The 16x9 image is 1100 pixels wide and 825 wide. The Image.cfc will autormatically create this image when making a post and save it to the /enclosures/google/4_3 directory if it can.
			if (xmlKeyWords eq "") {
				xmlKeyWords = "includeGoogleStructuredImage4_3";
			} else {
				xmlKeyWords = xmlKeyWords & "," & "includeGoogleStructuredImage4_3";
			}
		}
		if (arguments.postContent contains "<includeGoogleStructuredImage1_1:" or arguments.postContent contains "<includeGoogleStructuredImage1_1>") {
			// The 16x9 image is 630 pixels wide and 630 wide. The Image.cfc will autormatically create this image when making a post and save it to the /enclosures/google/1_1 directory if it can.
			if (xmlKeyWords eq "") {
				xmlKeyWords = "includeGoogleStructuredImage1_1";
			} else {
				xmlKeyWords = xmlKeyWords & "," & "includeGoogleStructuredImage1_1";
			}
		}
		// Return it.
		return xmlKeyWords;
	}

	public any function getXmlKeywordStruct(string postHeader="") output="false" hint="Gets the XML keywords from the post header" {
		// Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values.
		var cfincludePath = "";
		var largeVideoSourceUrl = "";
		var mediumVideoSourceUrl = "";
		var smallVideoSourceUrl = "";
		var videoCaptionsUrl = "";
		var videoCrossOrigin = "";
		var videoDirective = "";
		var videoPosterImageUrl = "";
		var videoType = "";
		var vimeoVideoId = "";
		var xmlKeywords = "";
		var youTubeUrl = "";
		// Inspect they xml keywords for directives.
		xmlKeywords = application.blog.posts.inspectPostContentForXmlKeywords(postHeader);
		// cfoutputxmlKeywords: #xmlKeywords#cfoutput
		// Preset vars
		cfincludePath = "";
		videoDirective = "";
		videoType = "";
		youTubeUrl = "";
		vimeoVideoId = "";
		videoPosterImageUrl = "";
		smallVideoSourceUrl = "";
		mediumVideoSourceUrl = "";
		largeVideoSourceUrl = "";
		videoCaptionsUrl = "";
		videoCrossOrigin = "";			
		// Get all of the xml keywords
		// Cfinclude. This takes precedent above the enclosure and post. If an include was made, no other post content will be displayed
		if (findNoCase("cfincludeTemplate", xmlKeywords) gt 0) {
			// Inject the include. Note: there is no enclosure or body here.
			cfincludePath = application.blog.posts.getXmlKeywordValue(postHeader, 'cfincludeTemplate');
		} else {
			// cfif findNoCase("cfincludeTemplate", xmlKeywords) gt 0
			// Handle video directives.
			// Determine if there are video related directives
			if (findNoCase("videoType", xmlKeywords) gt 0) {
				videoType = application.blog.posts.getXmlKeywordValue(postHeader, 'videoType');
				videoDirective = true;
			}
			if (findNoCase("youTubeUrl", xmlKeywords) gt 0) {
				youTubeUrl = application.blog.posts.getXmlKeywordValue(postHeader, 'youTubeUrl');
				videoDirective = true;
			}
			if (findNoCase("vimeoVideoId", xmlKeywords) gt 0) {
				vimeoVideoId = application.blog.posts.getXmlKeywordValue(postHeader, 'vimeoVideoId');
				videoDirective = true;
			}
			if (findNoCase("videoPosterImageUrl", xmlKeywords) gt 0) {
				videoPosterImageUrl = application.blog.posts.getXmlKeywordValue(postHeader, 'videoPosterImageUrl');
				videoDirective = true;
			}
			if (findNoCase("smallVideoSourceUrl", xmlKeywords) gt 0) {
				smallVideoSourceUrl = application.blog.posts.getXmlKeywordValue(postHeader, 'smallVideoSourceUrl');
				videoDirective = true;
			}
			if (findNoCase("mediumVideoSourceUrl", xmlKeywords) gt 0) {
				mediumVideoSourceUrl = application.blog.posts.getXmlKeywordValue(postHeader, 'mediumVideoSourceUrl');
				videoDirective = true;
			}
			if (findNoCase("largeVideoSourceUrl", xmlKeywords) gt 0) {
				largeVideoSourceUrl = application.blog.posts.getXmlKeywordValue(postHeader, 'largeVideoSourceUrl');
				videoDirective = true;
			}
			if (findNoCase("videoCaptionsUrl", xmlKeywords) gt 0) {
				videoCaptionsUrl = application.blog.posts.getXmlKeywordValue(postHeader, 'videoCaptionsUrl');
				videoDirective = true;
			}
			if (findNoCase("videoCrossOrigin", xmlKeywords) gt 0) {
				videoCrossOrigin = application.blog.posts.getXmlKeywordValue(postHeader, 'videoCrossOrigin');
				videoDirective = true;
			}
		}
		// Preset vars and create a structure
		xmlKeywordsStruct=StructNew();

		xmlKeywordsStruct.cfincludePath = cfincludePath;
		xmlKeywordsStruct.videoDirective = videoDirective;
		xmlKeywordsStruct.youTubeUrl = youTubeUrl;
		xmlKeywordsStruct.vimeoVideoId = vimeoVideoId;
		xmlKeywordsStruct.videoType = videoType;
		xmlKeywordsStruct.videoPosterImageUrl = videoPosterImageUrl;
		xmlKeywordsStruct.smallVideoSourceUrl = smallVideoSourceUrl;
		xmlKeywordsStruct.mediumVideoSourceUrl = mediumVideoSourceUrl;
		xmlKeywordsStruct.largeVideoSourceUrl = largeVideoSourceUrl;
		xmlKeywordsStruct.videoCaptionsUrl = videoCaptionsUrl;
		xmlKeywordsStruct.videoCrossOrigin = videoCrossOrigin;
		return xmlKeywordsStruct;
	}

	public string function getXmlKeywordValue(required any postContent hint="The post content is typically 'RendererObj.renderBody(body,mediaPath)'.", required any xmlKeyword hint="Grab the keyword from the inspectPostContent function.", any xmlVersion="2" hint="I changed the structure to a more standard format on version 2.") output="false" hint="Gets the variable in one of our xml strings." {
		// Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values.
		var error = "";
		var keyWordEndPos = "";
		var keyWordEndString = "";
		var keyWordStartPos = "";
		var keyWordStartString = "";
		var keyWordValue = "";
		var keyWordValueStartPos = "";
		var valueCount = "";
		param name="keyWordValue" default="";
		if (xmlVersion eq 2) {
			// Get the keyword using jSoup
			JSoupObj = createObject("component", application.jsoupComponentPath);
			keyWordValue = JSoupObj.getTagFromPost(postContent,xmlKeyword);
		} else {
			// Get the keyword by the string position
			try {
				// Set the strings that we're searching for.
				keyWordStartString = "<" & arguments.xmlKeyword & ">";
				keyWordEndString = "</" & arguments.xmlKeyword & ">";
				// Find the start and end position of the keywords.
				keyWordStartPos = findNoCase(keyWordStartString, arguments.postContent);
				keyWordEndPos = findNoCase(keyWordEndString, arguments.postContent);
				// Add the lengh of the keyword to get the proper start position.
				keyWordValueStartPos = keyWordStartPos + len(keyWordStartString);
				// And determine the count
				valueCount = keyWordEndPos - keyWordValueStartPos;
				// cfoutput#keyWordStartString# #keyWordEndString# StartPos:#keyWordValueStartPos# EndPos:#keyWordEndPos# count:#valueCount#cfoutput
				// Get the value in the xml string.
				keyWordValue = mid(arguments.postContent, keyWordValueStartPos, valueCount);
				// cfoutputkeyWordValue:#keyWordValue#cfoutput
			} catch (any cfcatch) {
				error = cfcatch.detail;
			}
		}
		// Return the value
		return keyWordValue;
	}

	// ********************************************************************************************************
	// 	Related posts
	// *********************************************************************************************************

	public string function saveRelatedPost(required numeric postId, required string relatedPostId hint="This can be either one or more related post id's") output="false" hint="Checks to see if both the post and related post exists, and if they don't , inserts a new relatedPost record. Use this if you have a one to one relationship between a post and a related post." {
		// I put in a debugging carriage as the logic was getting obnoxious. Set output to true when debugging.
		debug = 0;
		// Determine if the record exists
		cfquery(name="getRelatedPost", dbtype="hql") {
			writeOutput(" SELECT new Map (
				Post.PostId as PostId,
				RelatedPost.PostId as RelatedPostId
				)
				FROM Post as Post
				JOIN Post.RelatedPosts as RelatedPost
				WHERE Post.PostId = ");
			cfqueryparam(value=arguments.postId, cfsqltype="cf_sql_integer", maxlength="35");
			writeOutput(" AND RelatedPost.PostId = ");
			cfqueryparam(value=arguments.relatedPostId, cfsqltype="cf_sql_integer", maxlength="35");
		}
		if (application.oracleEmptyText ?: false) { getRelatedPost = application.emptyTextObj.fix(getRelatedPost); }
		if (debug) {
			writeOutput("
			getRelatedPost: ");
			writeDump(var=getRelatedPost);
			writeOutput("<br/>
		");
		}
		if (arrayLen(getRelatedPost)) {
			// Return the relatedPostId
			relatedPostId = getRelatedPost[1]["RelatedPostId"];
		} else {
			transaction {
				// Create a new related post entity.
				RelatedPostObj = entityNew("RelatedPost");
				// We need to use primitive datatypes to set the arguments since this is a link table with no relationships
				RelatedPostObj.setPostRef(arguments.postId);
				RelatedPostObj.setRelatedPostRef(arguments.relatedPostId);
				RelatedPostObj.setDate(variables.blog.blogNow());
				// Save it.
				entitySave(RelatedPostObj);
				relatedPostId = RelatedPostObj.getRelatedPostId();
			}
		}
		return relatedPostId;
	}

	public string function saveRelatedPosts(required numeric postId, required string relatedPosts hint="Zero or more post id's, comma separated.") output="false" hint="Saves the related posts of a post from the list the editor sent (Edit Post's Related Posts box). A relation works in both directions: the box shows the posts this post points to and the posts that point to it (getRelatedPosts), so a post taken out of the box is unlinked in whichever direction it was saved, and a post added to it is saved from this post. Returns the related post id's as saved." {
		// 2026-12-08: the old version deleted with WHERE PostRef IN (the posts taken out of the box), the wrong column: it
		// wiped the related posts *of those posts* and left the link from this post in place, and a link saved from the other
		// post could never be taken out. Everything here is local now (it was in the shared variables scope).
		var postIdValue = int(val(arguments.postId));
		var wanted = "";
		var shown = "";
		var existing = "";
		var toDelete = "";
		var shownPosts = [];
		var deleteRelated = "";
		var RelatedPostObj = "";
		var thisId = "";
		var i = 0;
		if (postIdValue lte 0) {
			return "";
		}
		// What the editor wants: whole numbers only, no duplicates, never the post itself.
		cfloop(list=arguments.relatedPosts, index="thisId") {
			thisId = trim(thisId);
			if (reFind("^[0-9]+$", thisId) and val(thisId) gt 0 and val(thisId) neq postIdValue and not listFind(wanted, int(val(thisId)))) {
				wanted = listAppend(wanted, int(val(thisId)));
			}
		}
		// What the box showed when it opened (both directions, removed posts left out), and every saved link (both directions).
		shownPosts = getRelatedPosts(postId=postIdValue);
		cfloop(from="1", to=arrayLen(shownPosts), index="i") {
			shown = listAppend(shown, int(val(shownPosts[i]["PostId"])));
		}
		existing = getRelatedPostIdList(postIdValue);
		// Taken out of the box: delete the link, whichever way it was saved. A link to a removed post isn't shown, so it's kept.
		cfloop(list=shown, index="thisId") {
			if (not listFind(wanted, thisId)) {
				toDelete = listAppend(toDelete, thisId);
			}
		}
		if (len(toDelete)) {
			cfquery(name="deleteRelated", dbtype="hql") {
				writeOutput(" DELETE FROM RelatedPost
					WHERE (PostRef = #postIdValue# AND RelatedPostRef IN (#toDelete#))
					OR (RelatedPostRef = #postIdValue# AND PostRef IN (#toDelete#)) ");
			}
		}
		// Added to the box: save it from this post, unless a link already exists either way.
		cfloop(list=wanted, index="thisId") {
			if (not listFind(existing, thisId)) {
				transaction {
					// A link table with no ORM relationships, so the columns take plain integers.
					RelatedPostObj = entityNew("RelatedPost");
					RelatedPostObj.setPostRef(postIdValue);
					RelatedPostObj.setRelatedPostRef(int(thisId));
					RelatedPostObj.setDate(variables.blog.blogNow());
					entitySave(RelatedPostObj);
				}
			}
		}
		return wanted;
	}

	// ********************************************************************************************************
	// 	JSON LD
	// *********************************************************************************************************

	public string function cleanJsonLd(required string jsonLd="") output="false" hint="Cleans a JSON LD string by removing the HTML that we use to prettify the string." {
		// We need to clean up the html and other special characters from the json
		// Remove non breaking spaces
		jsonLd = replaceNoCase(jsonLd, '&nbsp;', '', "all");
		// Remove page breaks
		jsonLd = replaceNoCase(jsonLd, '<br/>', '', "all");
		jsonLd = replaceNoCase(jsonLd, '<br>', '', "all");
		// And replace the HTML colons that we use when prettifying the string.
		jsonLd = replaceNoCase(arguments.jsonLd, '&##58;', ':', 'all');
		return jsonLd;
	}

	public boolean function saveJsonLd(required string postId="", required string jsonLd="") output="false" hint="Saves a JSON LD in the Post.JsonLd column." {
		transaction {
			// Load the post entity
			PostDbObj = entityLoadByPk("Post", arguments.postId);
			// Create a new related post entity.
			PostDbObj.setJsonLd(jsonLd);
			PostDbObj.setDate(variables.blog.blogNow());
			// Save it.
			entitySave(PostDbObj);
		}
		return true;
	}

	// ********************************************************************************************
	//	The admin's post actions, for any caller (2026-12-09): each takes the acting user (an actor, see galaxieServiceShared.cfm) instead of
	//	the session, checks it, and answers the same struct the browser got. api/Posts.cfc calls these with the signed-in user; the
	//	API will call them with a token's user. Nothing is serialized here.
	// ********************************************************************************************

	private void function requirePost(required struct actor, required any postId) output="false" hint="Stops with a Galaxie.NotAllowed error unless the actor may work on this post (Users.cfc mayEditPost, 2026-12-16)." {
		if (not variables.blog.users.mayEditPost(arguments.actor, arguments.postId)) {
			requireCapability(arguments.actor, "EditPost,ReleasePost");
		}
	}

	public struct function insertNewPostAs(
		required struct actor,
		string postType="blogPost",
		string datePosted="",
		string timePosted="",
		string author="" hint="The userId of the author.",
		string title="",
		string description="",
		string readAccess="" hint="Who can read it: empty = everyone, members, or groups:,1,4,."
	) output="false" hint="Starts a new post or page (the New Post window). Needs Create Post (2026-12-22, owner: Editors edit and release the posts that are there; a translation of one is Translations.cfc's, not this). { success, errorMessage, postId }." {
		var response = { "success": false, "errorMessage": "" };
		var errorMessage = "";
		var postId = 0;
		var scriptRefusal = "";
		requireCapability(arguments.actor, "AddPost");
		// An Author's post is their own (2026-12-16).
		if (variables.blog.users.onlyOwnPosts(arguments.actor)) {
			arguments.author = arguments.actor.userId;
			if (arguments.postType neq "blogPost") { errorMessage &= "<li>Your role can write articles. A page or an event needs Edit Posts</li>"; }
		}
		scriptRefusal = variables.blog.users.postScriptRefusal(arguments.actor, "", arguments.title & chr(10) & arguments.description, "title");
		if (len(scriptRefusal)) { errorMessage &= "<li>" & encodeForHtml(scriptRefusal) & "</li>"; }
		if (not len(arguments.postType)) { errorMessage &= "<li>Post type is required</li>"; }
		if (not len(arguments.datePosted)) { errorMessage &= "<li>Date posted is required</li>"; }
		if (not len(arguments.timePosted)) { errorMessage &= "<li>Time posted is required</li>"; }
		if (not len(arguments.author)) { errorMessage &= "<li>Author is required</li>"; }
		if (not len(arguments.title)) { errorMessage &= "<li>Title is required</li>"; }
		if (not len(arguments.description)) { errorMessage &= "<li>Description is required</li>"; }
		if (len(getPostTitle(arguments.title))) { errorMessage &= "<li>Title already exists</li>"; }
		if (len(errorMessage)) {
			response[ "errorMessage" ] = "<ul>" & errorMessage & "</ul>";
			return response;
		}
		postId = insertNewPost(
			postType = arguments.postType,
			datePosted = arguments.datePosted,
			timePosted = arguments.timePosted,
			author = arguments.author,
			title = arguments.title,
			description = arguments.description
		);
		// Not for everyone: kept with the new post.
		if (len(trim(arguments.readAccess))) {
			savePostReadAccess(val(postId), structKeyExists(application, 'members') ? application.members.normalizeReadAccess(arguments.readAccess) : 'members');
		}
		response[ "success" ] = true;
		response[ "postId" ] = postId;
		return response;
	}

	public struct function savePostAs(
		required struct actor,
		string postId="",
		string postType="blogPost",
		string postAlias="",
		string datePosted="",
		string timePosted="",
		string blogSortDate="",
		string blogSortDateChanged="",
		string author="",
		string title="",
		string changeTitleAndLink="false",
		string description="",
		string themeId="0",
		string jsonLd="",
		string post="" hint="The post's HTML, as the editor sends it.",
		string imageMediaId="",
		string videoMediaId="",
		string mapId="",
		string postCategories="",
		string postTags="",
		string pageCollectionIdList="",
		string relatedPosts="",
		boolean released="true",
		boolean allowComment="true",
		boolean promote="false",
		boolean displayOnRss="true",
		string readAccess="(unchanged)",
		boolean remove="false",
		string redirectUrl="",
		string redirectType="",
		any emailSubscriber="true",
		string restoredFrom=""
	) output="false" hint="Saves a post or page (the post editor): checks it, cleans the HTML, keeps the revisions, drops the actor's autosave and says whether it's on the front page. { success, errorMessage, postId, frontPage }." {
		var response = { "success": false, "errorMessage": "" };
		var errorMessage = "";
		var getPost = "";
		var postHeader = "";
		var postText = arguments.post;
		var postContent = "";
		var invokeArgs = {};
		var savedPostId = 0;
		var onlyOwn = variables.blog.users.onlyOwnPosts(arguments.actor);
		var scriptRefusal = "";
		var checkNotes = {};
		requirePost(arguments.actor, arguments.postId);
		// An Author's post stays their own (2026-12-16).
		if (onlyOwn) { arguments.author = arguments.actor.userId; }
		if (not len(arguments.datePosted)) { errorMessage &= "<li>Date posted is required</li>"; }
		if (not len(arguments.timePosted)) { errorMessage &= "<li>Time posted is required</li>"; }
		if (not len(arguments.author)) { errorMessage &= "<li>Author is required</li>"; }
		if (not len(arguments.title)) { errorMessage &= "<li>Title is required</li>"; }
		if (not len(arguments.description)) { errorMessage &= "<li>Description is required</li>"; }
		// A post may have no text when its header has a cfinclude or shows a scene.
		getPost = getPostByPostId(arguments.postId, true, true);
		postHeader = getPost[1]["PostHeader"];
		if (onlyOwn and not listFind("blogPost,event", arguments.postType) and not getPost[1]["IsPage"]) {
			errorMessage &= "<li>Your role can write articles. A page needs Edit Posts</li>";
		}
		if (not len(postText) and not len(postHeader)) {
			errorMessage &= "<li>Post is required</li>";
		}
		// The tags changed to get past Global Script Protection go back, the more tag is made plain, and the editor's gallery iframes
		// are replaced by the gallery's own code.
		postText = createObject("component", application.stringUtilsComponentPath).sanitizeStrForDb(postText);
		postText = createObject("component", application.rendererComponentPath).renderMoreTagFromTinyMce(postText);
		if (len(postText)) {
			postContent = createObject("component", application.jsoupComponentPath).removeGalleryIframes(post = postText);
		}
		// Scripts need Manage Settings (2026-12-16). Compared with what is stored, and nothing is taken out.
		scriptRefusal = variables.blog.users.postScriptRefusal(arguments.actor, (getPost[1]["Body"] ?: "") & (len(getPost[1]["MoreBody"] ?: "") ? "<more/>" & getPost[1]["MoreBody"] : ""), postText);
		if (not len(scriptRefusal)) {
			scriptRefusal = variables.blog.users.postScriptRefusal(arguments.actor, (getPost[1]["Title"] ?: "") & chr(10) & (getPost[1]["Description"] ?: ""), arguments.title & chr(10) & arguments.description, "title");
		}
		if (not len(scriptRefusal) and len(arguments.jsonLd)) {
			scriptRefusal = variables.blog.users.postScriptRefusal(arguments.actor, getPost[1]["JsonLd"] ?: "", arguments.jsonLd, "json");
		}
		if (len(scriptRefusal)) {
			errorMessage &= "<li>" & encodeForHtml(scriptRefusal) & "</li>";
		}
		// The writer's own [CHECK: ...] notes (2026-12-21, owner): a post with one isn't released, and a live one isn't saved with one.
		// A draft is saved as always, and so is a post being removed or one this person can't release (it stays a draft).
		if (arguments.released and not arguments.remove and (getPost[1]["Released"] or onlyOwn or variables.blog.users.isCapabilityAuthorized(arguments.actor.capabilities, "ReleasePost"))) {
			checkNotes = findCheckNotes(arguments.title & chr(10) & arguments.description & chr(10) & postContent);
			if (checkNotes.count) {
				errorMessage &= "<li>" & encodeForHtml(checkNotes.message) & "</li><li>Nothing was saved, published or emailed. Take the notes out, or uncheck Released to save it as a draft</li>";
				response[ "checkNotes" ] = true;
			}
		}
		if (len(errorMessage)) {
			response[ "errorMessage" ] = "<ul>" & errorMessage & "</ul>";
			return response;
		}
		// Revision history (2026-11-18): a post with no revisions yet is kept as it was before this save, as Original.
		variables.blog.getPostRevisions().keepOriginal(val(arguments.postId));
		if (len(arguments.postId)) {
			invokeArgs["postId"] = arguments.postId;
		}
		invokeArgs["postType"] = arguments.postType;
		invokeArgs["datePosted"] = arguments.datePosted;
		invokeArgs["timePosted"] = arguments.timePosted;
		invokeArgs["blogSortDate"] = arguments.blogSortDate;
		invokeArgs["blogSortDateChanged"] = arguments.blogSortDateChanged;
		invokeArgs["author"] = arguments.author;
		invokeArgs["title"] = arguments.title;
		invokeArgs["changeTitleAndLink"] = arguments.changeTitleAndLink;
		invokeArgs["postAlias"] = arguments.postAlias;
		invokeArgs["description"] = arguments.description;
		invokeArgs["themeId"] = arguments.themeId;
		invokeArgs["jsonLd"] = arguments.jsonLd;
		invokeArgs["post"] = postContent;
		invokeArgs["imageMediaId"] = arguments.imageMediaId;
		invokeArgs["videoMediaId"] = arguments.videoMediaId;
		invokeArgs["mapId"] = arguments.mapId;
		invokeArgs["postCategories"] = arguments.postCategories;
		invokeArgs["postTags"] = arguments.postTags;
		invokeArgs["pageCollectionIdList"] = arguments.pageCollectionIdList;
		invokeArgs["relatedPosts"] = arguments.relatedPosts;
		invokeArgs["released"] = arguments.released;
		invokeArgs["allowComment"] = arguments.allowComment;
		invokeArgs["promote"] = arguments.promote;
		invokeArgs["displayOnRss"] = arguments.displayOnRss;
		invokeArgs["readAccess"] = arguments.readAccess eq '(unchanged)' ? '(unchanged)' : (structKeyExists(application, 'members') ? application.members.normalizeReadAccess(arguments.readAccess) : (len(trim(arguments.readAccess)) ? 'members' : ''));
		invokeArgs["remove"] = arguments.remove;
		invokeArgs["redirectUrl"] = arguments.redirectUrl;
		invokeArgs["redirectType"] = arguments.redirectType;
		invokeArgs["emailSubscriber"] = arguments.emailSubscriber;
		// Only someone who may release posts can release one that isn't released yet, and an Author their own (2026-12-16).
		invokeArgs["releaseCapabilities"] = onlyOwn ? listAppend(arguments.actor.capabilities, "ReleasePost") : arguments.actor.capabilities;
		savedPostId = savePost(argumentCollection = invokeArgs);
		response[ "success" ] = true;
		response[ "postId" ] = savedPostId;
		// Saved, so the actor's autosave of it is no longer needed (2026-11-18, PostAutosave.cfc).
		try {
			variables.blog.getPostAutosave().discard(val(savedPostId), val(arguments.actor.userId));
		} catch (any cfcatch) {}
		// Revision history (2026-11-18, PostRevisions.cfc): the post as it is after this save.
		variables.blog.getPostRevisions().record(val(savedPostId), val(arguments.actor.userId), len(arguments.restoredFrom) ? "Restored" : "");
		// Whether it's on the homepage now (2026-10-21): the editor says so when a post or page is first released.
		try {
			response[ "frontPage" ] = variables.blog.pageCollections.getFrontPageStatus(val(savedPostId));
		} catch (any cfcatch) { response[ "frontPage" ] = {}; }
		return response;
	}

	public struct function savePostAliasAs(required struct actor, required string postId, required string postAlias) output="false" hint="Changes a post's address (alias). { success, errorMessage, postAlias, postId }." {
		var response = { "success": false, "errorMessage": "" };
		var errorMessage = "";
		var aliasPost = "";
		var scriptRefusal = "";
		requirePost(arguments.actor, arguments.postId);
		scriptRefusal = variables.blog.users.postScriptRefusal(arguments.actor, "", arguments.postAlias, "title");
		if (len(scriptRefusal)) { errorMessage &= "<li>" & encodeForHtml(scriptRefusal) & "</li>"; }
		if (not len(arguments.postAlias)) { errorMessage &= "<li>Alias is required</li>"; }
		if (len(getPostAlias(arguments.postAlias))) { errorMessage &= "<li>Alias already exists</li>"; }
		// A page at a page collection's address would hide the collection (2026-12-08). Blog posts have their own dated addresses.
		aliasPost = entityLoadByPK("Post", val(arguments.postId));
		if (not isNull(aliasPost) and isBoolean(aliasPost.getIsPage() ?: "") and aliasPost.getIsPage() and variables.blog.isAliasUsedByPageCollection(arguments.postAlias)) {
			errorMessage &= "<li>A page collection already uses this address</li>";
		}
		if (len(errorMessage)) {
			response[ "errorMessage" ] = "<ul>" & errorMessage & "</ul>";
			return response;
		}
		savePostAlias(postId = arguments.postId, postAlias = arguments.postAlias);
		response[ "success" ] = true;
		response[ "postAlias" ] = arguments.postAlias;
		response[ "postId" ] = isNumeric(arguments.postId) ? val(arguments.postId) : arguments.postId;
		return response;
	}

	public struct function deletePostAs(required struct actor, required string postId) output="false" hint="Deletes a post (a copy is kept 30 days in Deleted posts and pages). { success, errorMessage, sucess }." {
		var response = { "success": false, "errorMessage": "" };
		requireCapability(arguments.actor, "EditPost,ReleasePost");
		deletePost(postId = arguments.postId, deletedBy = val(arguments.actor.userId));
		response[ "success" ] = true;
		// The browser's own (misspelled) flag, kept as it was.
		response[ "sucess" ] = 1;
		return response;
	}

	public struct function scheduleReleaseAs(required struct actor, required string postId, required string releaseDate, required string releaseTime) output="false" hint="Sets a post to release itself at a date and time (hh:mm). { success, errorMessage }." {
		var response = { "success": false, "errorMessage": "" };
		var releaseDateTime = "";
		var scheduleResult = {};
		// Scheduling a post publishes it later, so it needs what publishing needs (2026-12-16).
		if (not variables.blog.users.mayEditPost(arguments.actor, arguments.postId, "ReleasePost")) {
			requireCapability(arguments.actor, "ReleasePost");
		}
		try {
			releaseDateTime = createDateTime(
				year(arguments.releaseDate), month(arguments.releaseDate), day(arguments.releaseDate),
				listFirst(arguments.releaseTime, ":"), listGetAt(arguments.releaseTime, 2, ":"), 0);
			scheduleResult = scheduleRelease(postId = arguments.postId, releaseDateTime = releaseDateTime);
			response[ "success" ] = scheduleResult.success;
			response[ "errorMessage" ] = scheduleResult.errorMessage;
		} catch (any cfcatch) {
			// The message is encoded (&, < and >) as the admin shows errorMessage as HTML (2026-12-19).
			response[ "errorMessage" ] = "<ul><li>" & replace(replace(replace(cfcatch.message, "&", "&amp;", "all"), "<", "&lt;", "all"), ">", "&gt;", "all") & "</li></ul>";
		}
		return response;
	}

	public struct function cancelScheduledReleaseAs(required struct actor, required string postId) output="false" hint="Cancels a post's scheduled release. { success, errorMessage }." {
		var response = { "success": false, "errorMessage": "" };
		requirePost(arguments.actor, arguments.postId);
		response[ "success" ] = cancelScheduledRelease(arguments.postId);
		return response;
	}

	public struct function setReleasedAs(required struct actor, required numeric postId, required boolean released) output="false" hint="Publishes a draft now, or takes a live post down (2026-12-10, approval requests). Publishing sets the post's date and sort date to now, so it goes to the top as a new post. Nobody is emailed. Keeps a revision, clears the cached pages, tells IndexNow and the hooks. { success, code, errorMessage }." {
		var response = { "success": false, "code": "", "errorMessage": "" };
		var post = "";
		var before = {};
		var state = {};
		var checkNotes = {};
		requireCapability(arguments.actor, "ReleasePost");
		post = entityLoadByPK("Post", javaCast("int", val(arguments.postId)));
		if (isNull(post) or post.getBlogRef().getBlogId() neq application.BlogDbObj.getBlogId() or (isBoolean(post.getRemove() ?: "") and post.getRemove())) {
			response.code = "not_found";
			response.errorMessage = "The post doesn't exist any more.";
			return response;
		}
		if ((isBoolean(post.getReleased() ?: "") and post.getReleased()) eq arguments.released) {
			response.code = arguments.released ? "live" : "not_live";
			response.errorMessage = arguments.released ? "It's already published." : "It isn't published.";
			return response;
		}
		if (arguments.released) {
			// Notes to check are still in it (2026-12-21).
			checkNotes = getPostCheckNotes(val(arguments.postId));
			if (checkNotes.count) {
				response.code = "check_notes";
				response.errorMessage = "It wasn't published. " & checkNotes.message;
				return response;
			}
		}
		before = variables.blog.indexNowBefore(val(arguments.postId));
		variables.blog.getPostRevisions().keepOriginal(val(arguments.postId));
		if (arguments.released) {
			// A pending release time is replaced by now.
			try {
				cfschedule(action="delete", task="schedulePost#val(arguments.postId)#");
			} catch (any cfcatch) {
			}
		}
		transaction {
			post.setReleased(arguments.released);
			if (arguments.released) {
				post.setDatePosted(variables.blog.blogNow());
				post.setBlogSortDate(variables.blog.blogNow());
			}
			post.setDate(variables.blog.blogNow());
			entitySave(post);
		}
		variables.blog.getPostRevisions().record(val(arguments.postId), val(arguments.actor.userId), "");
		variables.blog.flushGalaxieCache(type = "post", postId = val(arguments.postId));
		variables.blog.indexNowAfter(val(arguments.postId), before, not arguments.released);
		state = postLiveState(val(arguments.postId));
		// A language readers don't see yet: nothing went live.
		announce(arguments.released ? (variables.blog.postIsHidden(arguments.postId) ? "post.updated" : "post.published") : "post.unpublished", { "postId": val(arguments.postId), "isPage": state.isPage });
		response.success = true;
		return response;
	}

	public struct function saveDraftAs(
		required struct actor,
		required numeric postId,
		struct changes="#structNew()#" hint="Only what changes: title, description, html, authorId, categoryIds, tagIds (comma lists of ids), coverMediaId (a library picture for the top of the post, 0 for none). html is cleaned here (JSoup.cfc cleanUntrustedHtml)."
	) output="false" hint="Changes a draft for a caller that isn't the editor (2026-12-09, the API): everything not in changes stays as it is, it stays unreleased, and no email goes to subscribers. A released or scheduled post isn't changed (code live or scheduled). { success, code, errorMessage, postId, beforeRevisionId, afterRevisionId }." {
		var response = { "success": false, "code": "", "errorMessage": "", "postId": int(val(arguments.postId)), "beforeRevisionId": 0, "afterRevisionId": 0 };
		var post = "";
		var html = "";
		var saved = {};
		var collectionIds = "";
		var relatedIds = "";
		var item = "";
		var revisions = variables.blog.getPostRevisions();
		requirePost(arguments.actor, arguments.postId);
		post = entityLoadByPK("Post", javaCast("int", val(arguments.postId)));
		if (isNull(post) or post.getBlogRef().getBlogId() neq application.BlogDbObj.getBlogId()) {
			response.code = "not_found";
			response.errorMessage = "There's no such draft.";
			return response;
		}
		if (isBoolean(post.getReleased() ?: "") and post.getReleased()) {
			response.code = "live";
			response.errorMessage = "This post is released, so it isn't a draft. Changing a live post will become a request for the owner's approval in a later version.";
			return response;
		}
		// A post that is set to release itself is the owner's to change: saving it would set its release again.
		if ((not isNull(post.getDatePosted()) and dateCompare(post.getDatePosted(), variables.blog.blogNow()) eq 1) or getScheduledReleaseInfo(val(arguments.postId)).scheduled) {
			response.code = "scheduled";
			response.errorMessage = "This draft is set to be released at a set time, so only the blog's owner can change it now.";
			return response;
		}
		if (structKeyExists(arguments.changes, "html")) {
			html = createObject("component", application.jsoupComponentPath).cleanUntrustedHtml(arguments.changes.html);
		} else {
			html = (post.getBody() ?: "") & (len(post.getMoreBody() ?: "") ? "<more/>" & post.getMoreBody() : "");
		}
		for (item in variables.blog.pageCollections.getPageCollectionsForPost(val(arguments.postId))) {
			collectionIds = listAppend(collectionIds, item.pageCollectionId);
		}
		for (item in getRelatedPosts(postId = val(arguments.postId))) {
			relatedIds = listAppend(relatedIds, int(val(item["PostId"])));
		}
		revisions.keepOriginal(val(arguments.postId));
		response.beforeRevisionId = revisions.newestId(val(arguments.postId));
		saved = savePostAs(
			actor = arguments.actor,
			postId = val(arguments.postId),
			postType = post.getIsPage() ? "page" : "blogPost",
			datePosted = dateTimeFormat(post.getDatePosted(), "yyyy-mm-dd"),
			timePosted = dateTimeFormat(post.getDatePosted(), "HH:nn:ss"),
			blogSortDate = isNull(post.getBlogSortDate()) ? "" : dateTimeFormat(post.getBlogSortDate(), "yyyy-mm-dd HH:nn:ss"),
			blogSortDateChanged = isNull(post.getBlogSortDate()) ? "false" : "true",
			author = structKeyExists(arguments.changes, "authorId") ? arguments.changes.authorId : post.getUserRef().getUserId(),
			title = arguments.changes.title ?: post.getTitle(),
			// A draft's address follows its title, as in the editor before a post is released.
			changeTitleAndLink = structKeyExists(arguments.changes, "title") and compare(arguments.changes.title, post.getTitle()) neq 0 ? "true" : "false",
			description = arguments.changes.description ?: post.getDescription(),
			themeId = val(post.getThemeRef() ?: 0),
			post = html,
			postCategories = arguments.changes.categoryIds ?: "",
			postTags = arguments.changes.tagIds ?: "",
			pageCollectionIdList = collectionIds,
			relatedPosts = relatedIds,
			released = false,
			allowComment = isBoolean(post.getAllowComment() ?: "") ? post.getAllowComment() : true,
			promote = isBoolean(post.getPromote() ?: "") ? post.getPromote() : false,
			displayOnRss = isBoolean(post.getDisplayOnRss() ?: "") ? post.getDisplayOnRss() : true,
			readAccess = "(unchanged)",
			remove = isBoolean(post.getRemove() ?: "") ? post.getRemove() : false,
			redirectUrl = post.getRedirectUrl() ?: "",
			redirectType = post.getRedirectType() ?: "",
			emailSubscriber = false
		);
		if (not saved.success) {
			response.code = "bad_request";
			response.errorMessage = trim(reReplace(reReplace(saved.errorMessage, "</li>", ". ", "all"), "<[^>]*>", "", "all"));
			return response;
		}
		// The picture at the top (2026-12-10): a library picture, as the editor's enclosure; the last hero wins.
		if (structKeyExists(arguments.changes, "coverMediaId")) {
			setDraftCover(val(arguments.postId), val(arguments.changes.coverMediaId));
		}
		response.success = true;
		response.afterRevisionId = revisions.newestId(val(arguments.postId));
		return response;
	}

	private void function setDraftCover(required numeric postId, required numeric mediaId) output="false" hint="Puts a library picture at the top of a draft (its EnclosureMedia, linked in PostMedia), or takes it off (mediaId 0). The caller checked the picture." {
		var post = entityLoadByPK("Post", javaCast("int", arguments.postId));
		var media = "";
		var link = "";
		transaction {
			if (arguments.mediaId) {
				media = entityLoadByPK("Media", javaCast("int", arguments.mediaId));
				post.setEnclosureMedia(media);
				applyLastHeroWins(post, "media");
				if (not arrayLen(ormExecuteQuery("SELECT pm.PostMediaId FROM PostMedia pm WHERE pm.PostRef.PostId = :postId AND pm.MediaRef.MediaId = :mediaId", { postId: javaCast("int", arguments.postId), mediaId: javaCast("int", arguments.mediaId) }))) {
					link = entityNew("PostMedia");
					link.setPostRef(post);
					link.setMediaRef(media);
					link.setDate(variables.blog.blogNow());
					entitySave(link);
				}
			} else {
				post.setEnclosureMedia(javaCast("null", ""));
			}
			entitySave(post);
		}
		variables.blog.flushGalaxieCache(type = "post", postId = arguments.postId);
	}

}
