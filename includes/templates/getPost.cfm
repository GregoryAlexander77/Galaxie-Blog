<!--- //**************************************************************************************************************
		Get the posts. The posts can either be one post, or multiple posts. It is designed this way to keep the output logic the same.
//****************************************************************************************************************--->
  
<!---
Get the post count (getPostCount(params,showRemovedPosts, released))
(note: this function must be placed above the getPost invocation below)
--->
<!--- The plain blog listing (no alias/category/tag/date/author/search filter) only ever shows blog posts - see the
showPages=false branch further down - but getPostCount() counts every non-removed Post row, Pages included. On a
site with many Pages that made the pager offer pages past the real end ("No Entries"), and made page 2+ of the
curated homepage disagree with page 1's own pager (which uses getBlogPostCount()). Use the same blog-post-only
count here. --->
<cfscript>
	isPlainBlogListing = true;
	cfloop(list="byAlias,byEntry,byDay,byMonth,byYear,byCat,byTag,byPosted,searchTerms", index="postCountFilterKey") {
		if (structKeyExists(params, postCountFilterKey)) {
			isPlainBlogListing = false;
		}
	}
	if (structKeyExists(params, "byPostIdList")) {
		// getPostCount() mirrors getPost()'s WHERE clause but has no postIdList argument of its own - a Page
		// Collection's member count is already known directly from the list itself, so there's no need to query for it.
		postCount = listLen(params.byPostIdList);
	} else if (isPlainBlogListing and pageTypeId neq 9) {
		postCount = application.blog.posts.getBlogPostCount();
	} else {
		postCount = application.blog.posts.getPostCount(params, false, true);
	}
	if (structKeyExists(request, "galaxieTimeIt") and request.galaxieTimeIt) {
		request.galaxieMarks &= "postCount=" & (getTickCount() - request.galaxieT0) & " ";
	}
	// Allow the admin to preview if the showPendingPosts URL var is present and if we are looking at a single entry. This is needed as we don't want to accidently cache the main blog page (with multiple posts) when previewing the page
	if (( isDefined("URL.showPendingPosts") and application.Udf.isLoggedIn() and (url.mode eq "alias" or URL.mode eq 'entry' or URL.mode eq 'page' or pageTypeId eq 9))) {
		showPendingPosts = true;
	} else {
		showPendingPosts = false;
	}
	// Notes:
	// 1) External pages will be set by either setting the postId on the index page or setting the IsPage column in the post table. All other pages will use the params structure to get the post
	// 2) a post may be removed and have a redirect to another URL. We need to allow for removed posts to get the redirect if it exists.
	// cfdump var="#URL#" label="URL"
	// Custom page with a hard coded postId
	if (pageTypeId eq 9 and isDefined("postId")) {
		// Custom pages
		// Get the individual post ( getPostByPostId(postId, showPendingPosts, showRemovedPosts) )
		getPost = application.blog.posts.getPostByPostId(postId,(showPendingPosts or application.Udf.isLoggedIn()),false);
	} else {
		// Get the posts ( getPost(params, showPendingPosts, showRemovedPosts, showJsonLd, showPromoteAtTopOfQuery) )
		// cfset getPost = application.blog.posts.getPost(params, showPendingPosts, false, true, true)
		// Get the posts
		// Original code: ( getPost(params, showPendingPosts, showRemovedPosts, showJsonLd, showPromoteAtTopOfQuery) )
		// cfset getPost = application.blog.posts.getPost(params, showPendingPosts, false, true, true)
		cfinvoke(component=application.blog.posts, method="getPost", returnvariable="getPost") {
			cfinvokeargument(name="params", value=params);
			// Show blog posts and pages
			cfinvokeargument(name="showPages", value="true");
			cfinvokeargument(name="showBlogPosts", value="true");
			cfinvokeargument(name="showPendingPosts", value=showPendingPosts);
			cfinvokeargument(name="showRemovedPosts", value="false");
			cfinvokeargument(name="showJsonLd", value="true");
			cfinvokeargument(name="showPromoteAtTopOfQuery", value="true");
			// Show pages and blog posts when looking at an page, or a Page Collection's members / an ad-hoc multi-page homepage selection (both always Pages)
			if (URL.mode eq 'page' or url.mode eq "alias" or URL.mode eq 'entry' or pageTypeId eq 20 or pageTypeId eq 21) {
				cfinvokeargument(name="showPages", value="true");
				cfinvokeargument(name="showBlogPosts", value="true");
			} else {
				// Otherwise, only show the posts
				cfinvokeargument(name="showPages", value="false");
				cfinvokeargument(name="showBlogPosts", value="true");
			}
			if (structKeyExists(params, "byPostIdList")) {
				cfinvokeargument(name="postIdList", value=params.byPostIdList);
			}
		}
		// Post.PostId IN (...) does not preserve the input list's order - reorder the returned array to match
		// the Page Collection's own stored member order (params.byPostIdList is already sorted that way).
		if (structKeyExists(params, "byPostIdList") and arrayLen(getPost)) {
			orderedGetPost = [];
			cfloop(list=params.byPostIdList, index="orderedPostId") {
				for (unorderedPost in getPost) {
					if (unorderedPost["PostId"] eq orderedPostId) {
						arrayAppend(orderedGetPost, unorderedPost);
					}
				}
			}
			getPost = orderedGetPost;
		}
	}
	// Determine if the post was found
	if (arrayLen(getPost) eq 0) {
		postFound = false;
	} else {
		postFound = true;
	}
	// Handle potential post redirects
	if ((url.mode eq "alias" or URL.mode eq 'entry')) {
		// If the post was not found (as it is set to inactive), handle potential post redirects
		if (postFound) {
			try {
				// See if there is a redirect
				redirectUrl = getPost[1]["RedirectUrl"];
				// Get the type
				redirectType = getPost[1]["RedirectType"];
				if (len(redirectUrl)) {
					// Redirect the URL with the status code
					location(url=redirectUrl, statusCode=redirectType, addToken="false");
				}
				// cfif len(redirectUrl)
			} catch (any cfcatch) {
				// Do nothing
			}
		} else {
			// cfif postFound
			try {
				// Get the potential URL redirect when the post is inactive. We are using the alias here as it is in the params struct and we don't have other identifying information.
				getPostRedirect = application.blog.posts.getPostRedirect(params.byAlias);
				if (arrayLen(getPostRedirect)) {
					// See if there is a redirect
					redirectUrl = getPostRedirect[1]["RedirectUrl"];
					// Get the type
					redirectType = getPostRedirect[1]["RedirectType"];
					if (len(redirectUrl)) {
						// Redirect the URL with the status code
						location(url=redirectUrl, statusCode=redirectType, addToken="false");
					}
					// cfif len(redirectUrl)
				}
				// cfif arrayLen(getPostRedirect)
			} catch (any cfcatch) {
				// Do nothing
			}
		}
		// cfif postFound
	}
</cfscript><!---<cfif URL.mode eq 'entry'>--->

<!--- 
Debugging: 
<cfdump var="#params#" label="params">
<cfdump var="#getPost#" label="getPost">
--->