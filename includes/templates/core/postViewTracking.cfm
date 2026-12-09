<!--- //**************************************************************************************************************
		Per-post view-count tracking and grid/list display flags. Assumes postFound is true and getPost/getPageMode() are available (guaranteed by the caller's <cfif postFound> wrapper).
//****************************************************************************************************************--->
<!--- Split out of coreLogic.cfm (item 7 of the index.cfm/coreLogic.cfm rewrite proposal) so each concern is easier to find. Assumes it is included from coreLogic.cfm, which is itself included from within a <cfsilent> block on index.cfm. --->

		<cfscript>
			switch (getPageMode()) {
				// //**********************************************************************************************************
				// 	Get the post
				// //************************************************************************************************************
				case "post":
					if (arrayLen(getPost)) {
						// When in post mode, there will only be one element in the getPost array.
						// If the blog is in entry or alias mode, set the URL mode to entry
						url.mode = "entry";
						url.postId = getPost[1]["PostId"];
						if (structKeyExists(getPost[1], "IsPage")) {
							url.isPage = getPost[1]["IsPage"];
						} else {
							url.isPage = false;
						}
						// Set the postId. I don't want to use the array syntax every time I use this variable in the code.
						postId = getPost[1]["PostId"];
						title = getPost[1]["Title"];
						// ********************************************************************************************************
						// Obtain user information and increment the view count if the user has not seen this post.
						// ********************************************************************************************************
						// The session.viewedpages struct may not exist yet the first time a session hits a post. Initializing it here (instead of relying on a try/catch to paper over the resulting undefined-variable error) also protects the dontLog check just below, which read session.viewedpages before the try/catch ever ran.
						param name="session.viewedpages" default=structNew();
						// Preset the dontLog
						dontLog = false;
						if (getPageMode() neq "alias" or structKeyExists(session.viewedpages, postId)) {
							dontLog = true;
						} else {
							// Mark the post that this user viewed
							session.viewedpages[postId] = 1;
						}
						// Increment the view count.
						if (not structKeyExists(session.viewedpages, postId)) {
							session.viewedpages[postId] = 1;
							// Not for bots (2026-10-24, owner): most keep no session, so every crawl counted as a view.
							if (not application.blog.isBot()) {
								application.blog.visitors.logView(postId);
							}
						}
					}
					// cfif arrayLen(getPost)
					break;
			}
			// Determine if we should display popular posts
			// Not on a Page Collection's own page (pageTypeId 20) or a curated set of homepage Pages (21) - those list
			// Pages, not blog posts, so a "Popular Blogs" strip above them was out of place.
			if (getPageMode() eq 'blog' and URL.startRow lte 1 and arrayLen(getPost) gte 9
				and not (isDefined("pageTypeId") and (pageTypeId eq 20 or pageTypeId eq 21))) {
				// Off switch (2026-10-27, blog.cfc isOff), and only once the blog has enough posts (2026-10-31, Blog Options).
				showPopularPosts = application.blog.posts.showPopularPostsStrip();
			}
			// cfoutputgetPageMode(): #getPageMode()#cfoutput
			// Determine if we should show the condensedGridView view. This is done for all modes other than when looking at an individual post
			if (getPageMode() eq 'category' or getPageMode() eq 'postedBy' or getPageMode() eq 'month' or getPageMode() eq 'day' or getPageMode() eq 'blog') {
				condensedGridView = true;
			}
		</cfscript>