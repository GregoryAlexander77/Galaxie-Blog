	<cfsilent>
	<!--- Forms that hold state. --->
	<!--- This is the sidebar responsive navigation panel that is triggered when the screen gets to a certain size. It is a duplicate of the sidebar div above, however, I can't properly style the sidebar the way that I want to within the blog content, so it is duplicated withoout the styles here. --->

	<!--- Instantiate the Render.cfc. This will be used to build the HTML for the image if the MediaUrl is present in the database. --->
	<cfscript>
		RendererObj = createObject("component", application.rendererComponentPath);
		// Set the default max entries.
		maxEntries = application.maxEntries;
		// Page 2+ of the curated homepage's Blog Posts section (pageTypeId 24) caps at a flat 15 per page, instead
		// of the flat application.maxEntries every other page here uses. index.cfm already over-fetched to 15 before this
		// array arrived, so this just trims down to it.
		// 2026-10-04: this used to multiply by homepageNumColumns (5 rows * 1 column on mobile = 5, vs 5 rows * 3 columns
		// = 15 on desktop) to visually match page 1's own row-capped grid - but that meant a mobile reader needed 3x as
		// many "next page" clicks as a desktop reader to get through the same content, which is worse UX on the device
		// where clicking is more friction, not less. Page 2+ has no Featured Pages/Collections competing for vertical
		// space the way page 1 does (see curatedHomepageContentHtml.cfm's 7-row budget comment), so there's no real
		// reason to cap it by row count at all here - a flat, column-independent total keeps page COUNT (not grid shape)
		// consistent between mobile and desktop: desktop still renders 5 rows of 3, mobile renders the same 15 posts
		// stacked as one column, 15 deep.
		if (pageTypeId eq 24) {
			maxEntries = 15;
			if (arrayLen(getPost) gt maxEntries) {
				getPost = arraySlice(getPost, 1, maxEntries);
			}
		}
	</cfscript>

	<!--- 
	Wide div in the center left of page.
	Note: this is the div that will be refreshed when new entries are made. All of the dynamic elements within this div 
	are refreshed when there are new posts, however, any logic *outside* of this div are not refreshed- so we need to get the query, and supply the arguments.
	--->
	</cfsilent>
	<div id="blogContent">		
		<!--- The home page's heading and introduction (Configure Homepage, Site Introduction; 2026-12-10): the plain blog listing as the home page. --->
		<cfif pageTypeId eq 1><cfinclude template="homeIntro.cfm"></cfif>
		<!--- Optional hero interface. --->
		<div id="hero">
	<cfif showPopularPosts><!--- showPopularPosts is only shown on the front blog page. This var is set in the coreLogic.cfm template --->
		<cfsilent>
		<!---Cache this for one day--->
		<cfscript>
			if (session.isMobile) {
				cacheKey = 'popularPosts#themeId#Mobile';
			} else {
				cacheKey = 'popularPosts#themeId#';
			}
		</cfscript>
		</cfsilent>
		<!--- Cache this for a day. Bug fix: this previously referenced the stale "cachename"/"cacheName" variable
		left over from whatever cache was last set earlier in the request (e.g. the header/topMenu cache), not the
		cacheKey computed just above - it still worked (each cache still wrote to its own distinct file), but it
		shared its server-scope cache-metadata bookkeeping (timeout/hit count) with that unrelated cache. Now uses
		cacheKey, like it was clearly meant to. --->
		<cfmodule template="#application.baseUrl#/includes/helpers/galaxieCache.cfm" cachename="#cacheKey#" scope="html" file="#application.baseUrl#/cache/cards/#cacheKey#.cfm" timeout="#(24*3600)#" debug="false" disabled="#application.disableCache#">
			<cfscript>
				cfinvoke(component=application.blog.posts, method="getPost", returnvariable="getPosts") {
					cfinvokeargument(name="showPopularPosts", value="true");
					cfinvokeargument(name="showPages", value="false");
					cfinvokeargument(name="showBlogPosts", value="true");
				}
			</cfscript>
		<cfif arrayLen(getPost)>
			<cfset postScrollWidgetType = "popularPosts">
			<cfinclude template="popularPosts.cfm"><!--- This template is used for popular posts and related posts --->
		</cfif><!---<cfif arrayLen(getPost)>--->
	</cfmodule>
	</cfif><!---<cfif showPopularPosts>--->
<cfscript>
	if (structKeyExists(request, "galaxieTimeIt") and request.galaxieTimeIt) {
		request.galaxieMarks &= "popularStrip=" & (getTickCount() - request.galaxieT0) & " ";
	}
</cfscript>
		</div>

		<cfsilent><!--- Default blog modes --->
		<!--- Loop thru the articles. --->
		<cfset lastDate = "">
		<!--- Note: getPost is an array and contains one or more posts. It is used when in blog mode (multiple posts), or when in post mode (one post).--->
		</cfsilent>
	<cfif arrayLen(getPost)>
		<!--- The condensedGridView is a condensed view using Kendo cards with the post description --->
		<cfif condensedGridView>
			<cfsilent>
			<!--- ********************************************************************************************
					Handle Post Cards
			**********************************************************************************************--->

			<cfscript>
				isDebug = 0;
				columnCount = 0;
				rowCount = 1;
				// When dealing with multiple posts, there is 1 card per row with mobile clients or when the sidebar is shown, otherwise, there are 3 columns shown
				if (session.isMobile or showSidebar) {
					numColumns = 1;
					loopCount = arrayLen(getPost);
					cardWidth = "100";
					mainContainerWidth = 65;
					buttonWidth = "155px";
					renderMediumCard = true;
				} else {
					numColumns = 3;
					loopCount = ceiling(arrayLen(getPost)/3);
					cardWidth = "31";
					mainContainerWidth = 65;
					buttonWidth = "175px";
					renderMediumCard = false;
				}
				// If it is not already defined, preset the URL page var
				if (not isDefined("URL.page")) {
					URL.page = 0;
				}
				// Create the label for the condensed view
				if (pageTypeId eq 21) {
					// Configure Homepage set to 2+ specific Pages (the multi-select homepage feature) - this shares
					// blogContentHtml.cfm's rendering with the real "All Blogs" main listing (pageTypeId 1), but that
					// generic label is wrong here since this is a curated, ad-hoc set of Pages, not the blog itself. Same
					// name as the sidebar pod showing this same set (includes/templates/content/pods/homepagePages.cfm).
					condensedCardViewLabel = application.blog.t("pods.featuredPages");
				} else if (pageTypeId eq 20) {
					// A Page Collection's own page (eg. /docs-writing-and-editing-posts) also renders here, and fell through to
					// getPageMode() eq 'blog' below - so its member pages were headed "All Blogs". Use the collection's own title.
					labelCollection = entityLoadByPK("PageCollection", homepageCollectionId);
					condensedCardViewLabel = isObject(labelCollection) ? labelCollection.getTitle() : application.blog.t("cards.pages");
				} else if (getPageMode() eq 'category') {
					// Get the category name and desc.
					getCategory = application.blog.categories.getCategory(categoryId=URL.categoryId);
					condensedCardViewLabel = application.blog.t("cards.categoryPosts", { category: getCategory[1]["Category"] });
				} else if (getPageMode() eq 'postedBy') {
					condensedCardViewLabel = application.blog.t("cards.postsBy", { name: replace(URL.authorName, "_", " ", "all") });
				} else if (getPageMode() eq 'day' or getPageMode() eq 'month' or getPageMode() eq 'year') {
					// The date in the page's language: a day, a month or a year, as much as the address gives.
					if (structKeyExists(URL, "year") and structKeyExists(URL, "month") and structKeyExists(URL, "day") and isValid("integer", URL.year) and isValid("integer", URL.month) and isValid("integer", URL.day) and URL.month gte 1 and URL.month lte 12 and URL.day gte 1 and URL.day lte daysInMonth(createDate(URL.year, URL.month, 1))) {
						condensedCardViewLabel = application.blog.formatPageDate(createDate(URL.year, URL.month, URL.day), "long");
					} else if (structKeyExists(URL, "year") and structKeyExists(URL, "month") and isValid("integer", URL.year) and isValid("integer", URL.month) and URL.month gte 1 and URL.month lte 12) {
						condensedCardViewLabel = application.blog.formatPageMonthYear(createDate(URL.year, URL.month, 1));
					} else {
						condensedCardViewLabel = structKeyExists(URL, "year") ? URL.year : "";
					}
					condensedCardViewLabel = application.blog.t("cards.postsOn", { date: condensedCardViewLabel });
				} else if (getPageMode() eq 'blog') {
					condensedCardViewLabel = application.blog.t("cards.allBlogs");
				} else {
					condensedCardViewLabel = "";
				}
				// Determine the k-card class- when the cards are in a row, use k-card-deck, when each card is in a single column, use k-card-list.
				if (not showSidebar) {
					kCardClass = "k-card-deck";
					// 3x3 card grid
				} else {
					kCardClass = "k-card-list";
					// one card per row
				}
			</cfscript>

			<!--- ********************************************************************************************
				Render card output
			**********************************************************************************************--->
			</cfsilent>
			<!--- Page Collection breadcrumb: a single Collection shows Home > Blog > Collection, the same way a category archive shows its category. --->
			<cfif pageTypeId eq 20 and not session.isMobile>
				<cfset breadcrumbCollection = entityLoadByPK("PageCollection", homepageCollectionId)>
				<div class="k-content" style="padding:5px; width: 100%;">
				<nav>
					<ol class="cd-breadcrumb triangle">
						<li><a href="<cfoutput>#application.parentSiteLink#</cfoutput>" aria-label="<cfoutput>#encodeForHtmlAttribute(application.blog.t("nav.home"))#</cfoutput>"><i class="fas fa-house" style="alignment-baseline:middle;"></i></a></li>
						<li><a href="<cfoutput>#application.blog.getHomeLink()#</cfoutput>" aria-label="<cfoutput>#encodeForHtmlAttribute(application.blog.t("nav.blog"))#</cfoutput>"><cfoutput>#application.blog.t("nav.blog")#</cfoutput></a></li>
						<li class="current"><a href="<cfoutput>#application.blog.makeCollectionLink(homepageCollectionId)#</cfoutput>" class="k-content"><cfoutput>#breadcrumbCollection.getTitle()#</cfoutput></a></li>
					</ol>
				</nav>
				</div>
			</cfif>
			<cfif getPageMode() eq 'category' and not session.isMobile>
				<!--- Get the all of the parent categories. Unlike the rest of the blog, this returns a regular ColdFusion query object as it was easy to create within the function to return all of the parent categories. --->
				<cfset getParentCategories = application.blog.categories.getParentCategoryQuery(URL.categoryId)>
				<!--- Category Breadcrumb Navigation --->
				<div class="k-content" style="padding:5px; width: 100%;">
				<nav>
					<ol class="cd-breadcrumb triangle">
						<li><a href="<cfoutput>#application.parentSiteLink#</cfoutput>" aria-label="<cfoutput>#encodeForHtmlAttribute(application.blog.t("nav.home"))#</cfoutput>"><i class="fas fa-house" style="alignment-baseline:middle;"></i></a></li>
						<li><a href="<cfoutput>#application.blog.getHomeLink()#</cfoutput>" aria-label="<cfoutput>#encodeForHtmlAttribute(application.blog.t("nav.blog"))#</cfoutput>"><cfoutput>#application.blog.t("nav.blog")#</cfoutput></a></li>
						<cfoutput query="getParentCategories">
						<cfif getParentCategories.recordcount>
						<li><a href="#CategoryLink#" aria-label="#CategoryLink#" class="k-content" aria-label="#encodeForHtmlAttribute(application.blog.t('nav.blogCategory'))#">#category#</a></li>
						<cfelse>
						<li class="current"><a href="#categoryLink#" aria-label="#categoryLink#" class="k-content" aria-label="#encodeForHtmlAttribute(application.blog.t('nav.blogCategory'))#">#category#</a></li>
						</cfif>	
						</cfoutput>
					</ol>
				</nav>
				</div>
			</cfif><!---<cfif getPageMode() eq 'category' and not session.isMobile>--->
			<!--- A Page Collection's own page draws its hero above its title (2026-12-09, found in the hero-editors test: the collection's
			hero only showed on its card, as nothing on this page drew it). The same hero as a post's: Renderer.renderPageCollectionHero. --->
			<cfif pageTypeId eq 20>
				<cfset pageCollectionHeroHtml = createObject("component", application.rendererComponentPath).renderPageCollectionHero(pageCollectionId=homepageCollectionId)>
				<cfif len(trim(pageCollectionHeroHtml))><div class="pageCollectionHero"><cfoutput>#pageCollectionHeroHtml#</cfoutput></div></cfif>
			</cfif>
				<h1 class="topContent" <cfif darkTheme>style="color:ivory"</cfif>><cfoutput>#condensedCardViewLabel#</cfoutput></h1>
			<cfloop from="1" to="#loopCount#" index="i">
				<div id="cardContainer" style="width: 100%">
					<div class="<cfoutput>#kCardClass#</cfoutput>" style="width:100%">
						<cfinclude template="#application.baseUrl#/includes/templates/renderKendoCardGrid.cfm">
						<cfif not showSidebar>
							<cfinclude template="#application.baseUrl#/includes/templates/renderKendoCardGrid.cfm">
							<cfinclude template="#application.baseUrl#/includes/templates/renderKendoCardGrid.cfm">
						</cfif>
					</div><!---<div class="k-card-deck" style="width:100%">--->	
				</div><!---<div id="cardContainer" style="width: 100%">--->	
			</cfloop>
			<br/><!-- Give an extra space between the cards and pagination --->
<cfscript>
	if (structKeyExists(request, "galaxieTimeIt") and request.galaxieTimeIt) {
		request.galaxieMarks &= "cards=" & (getTickCount() - request.galaxieT0) & " ";
	}
</cfscript>
			<!--- End Card Cache --->
		<cfelse><!---<cfif condensedGridView>--->	
			<cfsilent>
			<!--- ********************************************************************************************
				Handle complete posts
			**********************************************************************************************--->
			</cfsilent>	
			<!--- Loop through the array --->
			<cfloop from="1" to="#arrayLen(getPost)#" index="i">
				<cfsilent>
				<!--- Set the variable values. I want to shorten the long variable names here. --->
				<cfscript>
					postId = getPost[i]["PostId"];
					// Read here, not where it is used: the Related Posts/Tags/etc. loops further down reuse i as their own index, so getPost[i] is no longer this post by then.
					postIsPage = getPost[i]["IsPage"];
					// No author line on a page (2026-11-07, owner): pages are the site's own content (About, Docs, Privacy, a booking page),
					// not articles someone wrote on a date - only posts have a byline.
					// A booking page (2026-10-17, owner): reads like a service page - no byline, author box, reactions, comments,
					// Subscribe or "posted on" line, as a booking isn't dated or discussed (models/Bookings.cfc, Booking pages).
					postIsBookingPage = postIsPage and getPageMode() eq 'post' and structKeyExists(application, "bookings") and len(application.bookings.getPageOffer(postId)) gt 0;
					// A shop page (2026-10-21) reads the same way (models/Shop.cfc, Shop pages).
					if (not postIsBookingPage and postIsPage and getPageMode() eq 'post' and structKeyExists(application, "shop")) {
						postIsBookingPage = len(application.shop.getPageOffer(postId)) gt 0;
					}
					postAlias = getPost[i]["PostAlias"];
					postUuid = getPost[i]["PostUuid"];
					themeId = getPost[i]["ThemeRef"];
					promotedPost = getPost[i]["Promoted"];
					title = getPost[i]["Title"];
					// cfset description = getPost[i]["Description"]
					postHeader = getPost[i]["PostHeader"];
					body = getPost[i]["Body"];
					userId = getPost[i]["UserId"];
					email = getPost[i]["Email"];
					fullName = getPost[i]["FullName"];
					displayName = getPost[i]["DisplayName"];
					authorPicture = structKeyExists(getPost[i], "ProfilePicture") ? trim(getPost[i]["ProfilePicture"]) : "";
					// The picture is 32px and a link, as on the post cards (11-07, owner): the blog owner's opens the Bio window (About, Bio),
					// another author's goes to their posts.
					if (len(authorPicture)) {
						if (not structKeyExists(request, "galaxieBlogOwnerName")) {
							try {
								blogOwnerRows = application.blog.users.getBlogOwner();
								request.galaxieBlogOwnerName = arrayLen(blogOwnerRows) ? (blogOwnerRows[1]["FullName"] ?: "") : "";
							} catch (any cfcatch) {
								request.galaxieBlogOwnerName = "";
							}
						}
						authorPictureHref = len(request.galaxieBlogOwnerName) and fullName eq request.galaxieBlogOwnerName ? "javascript:createAboutWindow(2);" : application.blog.makeUserLink(fullName);
					}
					// Media (videos and images)
					mediaType = getPost[1]["MediaType"];
					// The mime type may not be available when using external sources due to forbidden errors when trying to read the file.
					mimeType = getPost[i]["MimeType"];
					mediaHeight = getPost[i]["MediaHeight"];
					mediaPath = getPost[i]["MediaPath"];
					mediaTitle = getPost[i]["MediaTitle"];
					mediaUrl = getPost[i]["MediaUrl"];
					mediaWidth = getPost[i]["MediaWidth"];
					// We need the providers video id (i.e. the YouTube or Vimeo video Id.) This is captured when creating or updating the enclosure
					providerVideoId = getPost[i]["ProviderVideoId"];
					moreBody = getPost[i]["MoreBody"];
					// Members-only posts (2026-11-19, owner, step 1): a visitor who can't read this post gets the teaser (the text before the more
					// break, or its first two paragraphs) and the members card, and never the rest: the server leaves it out of the page. A copy of
					// the row, so nothing shared is changed. Members.cfc canReadPost, Renderer.cfc getTeaserHtml and renderMembersOnlyCard.
					// "Show only to" blocks (step 6): taken out for this visitor before anything else reads the text; the cache name says which
					// blocks they see (postShowToKey).
					postShowToKey = "";
					if (RendererObj.hasShowTo(getPost[i]["Body"] & getPost[i]["MoreBody"])) {
						postShowAccess = structKeyExists(application, "members") ? application.members.searchAccess() : { all: false, members: false, groupIds: "" };
						postShowToKey = RendererObj.showToKey(getPost[i]["Body"] & getPost[i]["MoreBody"], postShowAccess);
						getPost[i] = duplicate(getPost[i]);
						getPost[i]["Body"] = RendererObj.filterShowTo(getPost[i]["Body"], postShowAccess);
						getPost[i]["MoreBody"] = RendererObj.filterShowTo(getPost[i]["MoreBody"], postShowAccess);
						body = getPost[i]["Body"];
						moreBody = getPost[i]["MoreBody"];
						cfheader(name="Cache-Control", value="private, no-store");
					}
					postReadAccess = trim(structKeyExists(getPost[i], "ReadAccess") ? getPost[i]["ReadAccess"] : "");
					postLocked = len(postReadAccess) and not (structKeyExists(application, "members") and application.members.canReadPost(postReadAccess));
					if (postLocked) {
						getPost[i] = duplicate(getPost[i]);
						getPost[i]["Body"] = RendererObj.getTeaserHtml(getPost[i]["Body"], moreBody);
						getPost[i]["MoreBody"] = "";
						body = getPost[i]["Body"];
						moreBody = "";
					}
					// Never kept by a browser or a proxy: who may see it changes when someone signs in or out.
					if (len(postReadAccess) and getPageMode() eq 'post') {
						cfheader(name="Cache-Control", value="private, no-store");
					}
					allowComment = getPost[i]["AllowComment"];
					released = getPost[i]["Released"];
					mailed = getPost[i]["Mailed"];
					numViews = getPost[i]["NumViews"];
					datePosted = getPost[i]["DatePosted"];
					// Set the enclosureMapIdList. We only need to get the value of the first item in the list as all of the values are the same
					enclosureMapIdList = getPost[1]["EnclosureMapIdList"];
					// Get the map Id of the current row in the list.
					enclosureMapId = getPost[i]["EnclosureMapId"];
					// Get the enclosure carousel
					enclosureCarouselId = getPost[i]["EnclosureCarouselId"];
					// Parent link logic- if the parent site is specified in the admin site, link it to the home button. Otherwise, link to the blog.
					if (len(application.parentSiteLink)) {
						parentSite = true;
						parentLink = application.parentSiteLink;
						parentLabel = application.parentSiteName;
						parentLoopIndex = 2;
					} else {
						parentSite = false;
						parentLink = application.blog.getHomeLink();
						parentLabel = application.BlogDbObj.getBlogTitle();
						parentLoopIndex = 1;
					}
					// Get the categories for this post.
					getCategories = application.blog.categories.getCategoriesByPostId(getPost[i]["PostId"]);
					// Parent categories first (2026-10-15), so the breadcrumb and its structured data read eg. Tech > Uppy instead of
					// Uppy > Tech, and getCategories[1] below really is the top level; categories on the same level keep their order. A
					// simple insertion sort on CategorySubLevel, which is stable (arraySort isn't guaranteed to be). Its own loop
					// variables, as i is this post loop's counter.
					cfloop(from="2", to=arrayLen(getCategories), index="categorySortIndex") {
						categorySortItem = getCategories[categorySortIndex];
						categorySortLevel = structKeyExists(categorySortItem, "CategorySubLevel") ? val(categorySortItem["CategorySubLevel"]) : 0;
						categorySortPosition = categorySortIndex - 1;
						while (categorySortPosition gte 1 and (structKeyExists(getCategories[categorySortPosition], 'CategorySubLevel') ? val(getCategories[categorySortPosition]['CategorySubLevel']) : 0) gt categorySortLevel) {
							getCategories[categorySortPosition + 1] = getCategories[categorySortPosition];
							categorySortPosition = categorySortPosition - 1;
						}
						getCategories[categorySortPosition + 1] = categorySortItem;
					}
					// Get the top level category in the hiearchy
					if (arrayLen(getCategories)) {
						parentCategory = getCategories[1]["Category"];
					} else {
						parentCategory = "";
					}
					// Get the tags for this post.
					getTags = application.blog.tags.getTagsByPostId(postId);
					// Get the comment count for this post.
					commentCount = application.blog.comments.getCommentCountByPostId(postId);
					// Get the post link. The makeLink function will be used within the makeLink function for server side rewrite rules
					// Create the link
					postLink = application.blog.makeLink(
					isPage=getPost[i]["IsPage"], 
					postAlias=getPost[i]["PostAlias"], 
					datePosted=getPost[i]["DatePosted"]);
					// We need to perform the same logic for the post author (remove the 'index.cfm' string when a rewrite rule is in place).
					userLink = application.blog.makeUserLink(getPost[i]["FullName"]);
					// Render the post. This will render cfinclude and video directives if present, the encosure and the body.
					post = RendererObj.renderPost(kendoTheme,getPost,i,(getPageMode() eq 'post'));
					// Get the post content
					postContent = RendererObj.renderBody(body, mediaPath, getPageMode());
					// Cache the post html to disk using my new GalaxieCache custom tag. The post will be cached permently unless the post has been editted.
					// Set the cache name. The +noAnimation suffix matters even for a post that doesn't use the
					// 'animation' fallback mode at all: without it, this same postId+themeId cache file would be shared
					// by every page mode that renders a full post through this loop (the post's own permalink AND the
					// blog roll/category/postedBy/month listings that also render full posts here) - whichever mode
					// rendered a given post first would "win" the cache for every other mode until the post is next
					// edited. A post viewed first via a listing would cache without its live animation and then never
					// show it on the permalink page; a post viewed first via its permalink would cache WITH a live
					// canvas that then shows up inside a multi-post listing - exactly the "more than one live animation
					// on a page" outcome the whole feature exists to prevent. Same idiom the existing +mobile suffix
					// already uses to partition this cache by device. 2026-10-03: renamed from +noVanta/vantaEligible
					// while still dev-only/unmigrated.
					animationEligible = (getPageMode() eq 'post' and not session.isMobile);
					// getPost[i] (2026-11-19): was getPost[1], which gave every post in a listing of full posts the first post's cache file.
					// A members-only post has two copies, the whole post and the teaser (+full / +teaser), so a visitor only ever gets the one they may read.
					// A signed-in member who still can't read it (a group post, step 3) gets Ask for access instead of Sign in: a third copy.
					postMemberSignedIn = postLocked and structKeyExists(application, "members") and not structIsEmpty(application.members.getCurrentMember());
					postAccessSuffix = (len(postReadAccess) ? (postLocked ? (postMemberSignedIn ? '+teaserMember' : '+teaser') : '+full') : '') & postShowToKey;
					if (session.isMobile) {
						cacheName = 'postId=' & getPost[i]["PostId"] & '+themeId=' & themeId & '+mobile' & postAccessSuffix;
					} else {
						cacheName = 'postId=' & getPost[i]["PostId"] & '+themeId=' & themeId & (animationEligible ? '' : '+noAnimation') & postAccessSuffix;
					}
				</cfscript>
				<!--- galaxieCache will read content between the cfmodule tags (or a normal tag) and save the content to the file system. This can't be in a cfsilent block --->
				</cfsilent>
				<cfmodule template="#application.baseUrl#/includes/helpers/galaxieCache.cfm" cachename="#cachename#" scope="html" file="#application.baseUrl#/cache/posts/#cacheName#.cfm" debug="false" disabled="#disableCache#">
				<cfsilent>		
				<!--- For desktop clients, handle multiple maps on a page. If there are multiple maps, we need to create a script that will load all of the maps at the top of the page. If we are using a mobile device and there are multiple maps- we will use an iframe to display the map. --->
				<cfscript>
					if (not session.isMobile and i eq 1 and listLen(enclosureMapIdList) gt 1) {
						// Invoke the renderLoadMapScript function
						cfinvoke(component=RendererObj, method="renderLoadMapScript", returnvariable="loadMapScript") {
							cfinvokeargument(name="kendoTheme", value=kendoTheme);
							cfinvokeargument(name="enclosureMapIdList", value=enclosureMapIdList);
							cfinvokeargument(name="currentRow", value=i);
						}
					} else {
						loadMapScript = '';
					}
				</cfscript>
				</cfsilent>
				<cfoutput>
			<cfif len(loadMapScript)><!-- Load the javascript to handle multiple maps on one page -->
				#loadMapScript#
			</cfif>
				<!--- Breadcrumb LD-Json. 2026-10-15: built from a list and escaped, instead of written by hand. The hand-written version
				always printed "},{" after the first item, so a post or page without categories (most pages) ended with an empty {}
				in itemListElement - Google Search Console: "Invalid object type for field itemListElement". Names weren't escaped
				either (a quote in a category name broke the JSON) and positions could skip or repeat. It now follows the visible
				breadcrumb below: home, the page's collections (a page) or Blog (a post, when there is a parent site), the
				categories, then this post or page. --->
				<cfsilent>
				<cfscript>
					crumbList = [ { name: parentLabel, url: parentLink } ];
					if (isPageMode()) {
						for (crumbCollection in application.blog.pageCollections.getPageCollectionsForPost(postId)) {
							arrayAppend(crumbList, { name: crumbCollection.title, url: application.blog.makeCollectionLink(crumbCollection.pageCollectionId) });
						}
					} else if (parentSite) {
						arrayAppend(crumbList, { name: "Blog", url: application.blogHostUrl });
					}
					cfloop(from="1", to=arrayLen(getCategories), index="crumbIndex") {
						arrayAppend(crumbList, { name: getCategories[crumbIndex]["Category"], url: application.blog.makeCategoryLink(getCategories[crumbIndex]["CategoryId"]) });
					}
					arrayAppend(crumbList, { name: title, url: postLink });
					crumbJson = "";
					cfloop(from="1", to=arrayLen(crumbList), index="crumbIndex") {
						// JSON strings by hand: serializeJSON would turn a name such as "2024" into a number on Adobe ColdFusion.
						crumbName = replace(replace(replace(reReplace(crumbList[crumbIndex].name, "[\x00-\x1F]", " ", "all"), "\", "\\", "all"), '"', '\"', "all"), "</", "<\/", "all");
						crumbUrl = replace(replace(replace(reReplace(crumbList[crumbIndex].url, "[\x00-\x1F]", "", "all"), "\", "\\", "all"), '"', '\"', "all"), "</", "<\/", "all");
						crumbJson = crumbJson & (crumbIndex gt 1 ? "," : "") & '{"@type":"ListItem","position":' & crumbIndex & ',"name":"' & crumbName & '","item":"' & crumbUrl & '"}';
					}
				</cfscript>
				</cfsilent>
				<script type="application/ld+json">{"@context":"https://schema.org","@type":"BreadcrumbList","itemListElement":[#crumbJson#]}</script>
				<!-- Render the article for postId <cfoutput>#postId#</cfoutput> -->
				<!--- data-postid: a form placed in the post sends it with each submission (assets/js/webForms.js, 2026-10-13). --->
				<article data-postid="<cfoutput>#postId#</cfoutput>">
					<div class="blogPost <cfif promotedPost>highlightedWidget<cfelse>widget</cfif> k-content"><!--- Highlight the post with the themes accent color if it is promoted. --->
						<span class="innerContentContainer">
							<h1 class="topContent">
							<!--- Don't show the link in the title when looking at an individual post. --->
							<cfif getPageMode() eq 'post'>
								#title# 
							<cfelse>
								<a href="#postLink#" aria-label="#title#" class="k-content">#title#</a> 
							</cfif>
							<cfif promotedPost>&nbsp;<i class="fa fa-bullhorn" aria-hidden="true" style="font-size: 14pt" title="<cfoutput>#encodeForHtmlAttribute(application.blog.t('cards.announcement'))#</cfoutput>"></i></cfif>
							</h1>
							<cfsilent><!--- Debugging: currentRow(i): #i# arrayLen(getPost): #arrayLen(getPost)# postId: #postId#<br/>---></cfsilent>
						<cfif session.isMobile>
							<!--- The postDate is not displayed for pages --->
							<cfif !isPageMode()>
							<p class="postDate">
								<!--- We are getting the accent color to set the color in the month class instead of using Kendo's 'k-primary' class to render the primary accent color background. This is a change that I implemented chasing a perfect Google Lighthouse Score (background and foreground contrast issue ) --->
								<span class="month">#application.blog.formatPageMonth(datePosted)#</span>
								<span class="day k-alt">#day(datePosted)#</span>
							</p>
							</cfif><!---<cfif isPageMode()>--->
							<p class="postAuthor">
								<span class="info">
									<cfif len(fullName) and not (isBoolean(postIsPage) and postIsPage)>#application.blog.t("cards.by")# <a href="#userLink#" aria-label="#userLink#" class="k-content galaxiePersonLink" data-person="user:#userId#"><cfif len(displayName)>#displayName#<cfelse>#fullName#</cfif></a></cfif>
									<!--- Loop through the categories array. --->
									<cfloop from="1" to="#arrayLen(getCategories)#" index="i">
										<cfsilent>
										<cfscript>
											category = getCategories[i]["Category"];
											categoryId = getCategories[i]["CategoryId"];
											categoryLink = application.blog.makeCategoryLink(CategoryId);
										</cfscript>
										</cfsilent>
										<a href="#categoryLink#" aria-label="#categoryLink#" class="k-content">#category#</a><cfif i lt arrayLen(getCategories)> > </cfif> 
									</cfloop>
								</span>
							</p>
						<cfelse><!---<cfif session.isMobile>--->
							<cfsilent>
							<!--- ********************************************************************************************
								Breadcrumbs 
							**********************************************************************************************--->
							</cfsilent>
							<table cellpadding="0" cellspacing="0">
								<tr>
								<!--- The postDate is not displayed for pages --->
								<cfif !isPageMode()>
									<td style="vertical-align: top">
										<p class="postDate">
											<!--- We are getting the accent color to set the color in the month class instead of using Kendo's 'k-primary' class to render the primary accent color background. This is a change that I implemented chasing a perfect Google Lighthouse Score (background and foreground contrast issue ) --->
											<span class="month">#application.blog.formatPageMonth(datePosted)#</span>
											<span class="day k-alt">#day(datePosted)#</span>
										</p>
									</td>
									<td width="20"></td>
								</cfif><!---<cfif isPageMode()>--->
									<td>
										<nav>
											<ol class="cd-breadcrumb triangle">
												<li><a href="<cfoutput>#parentLink#</cfoutput>" aria-label="<cfoutput>#encodeForHtmlAttribute(application.blog.t("nav.home"))#</cfoutput>"><i class="fas fa-house" style="alignment-baseline:middle;"></i></a></li>
											<!--- Page Collection crumbs: a page that belongs to a Collection shows it, the same way a post shows its categories. --->
<cfif isPageMode()>
	<cfset pageCollectionCrumbs = application.blog.pageCollections.getPageCollectionsForPost(postId)>
	<cfloop from="1" to="#arrayLen(pageCollectionCrumbs)#" index="pcIndex">
		<li><a href="<cfoutput>#application.blog.makeCollectionLink(pageCollectionCrumbs[pcIndex].pageCollectionId)#</cfoutput>" aria-label="<cfoutput>#pageCollectionCrumbs[pcIndex].title#</cfoutput>" class="k-content"><cfoutput>#pageCollectionCrumbs[pcIndex].title#</cfoutput></a></li>
	</cfloop>
</cfif>
											<cfif parentSite and !isPageMode()>
												<li><a href="<cfoutput>#application.blog.getHomeLink()#</cfoutput>"  aria-label="<cfoutput>#encodeForHtmlAttribute(application.blog.t("nav.blog"))#</cfoutput>"><cfoutput>#application.blog.t("nav.blog")#</cfoutput></a></li>
											</cfif>
												<cfloop from="1" to="#arrayLen(getCategories)#" index="i">
												<cfsilent>
												<cfscript>
													category = getCategories[i]["Category"];
													categoryId = getCategories[i]["CategoryId"];
													categoryLink = application.blog.makeCategoryLink(categoryId);
												</cfscript>
												</cfsilent>
												<cfif i lt arrayLen(getCategories) or isPageMode()>
												<li><a href="#categoryLink#" aria-label="#categoryLink#" class="k-content">#category#</a></li>
												<cfelse>
												<li class="current"><a href="#categoryLink#" aria-label="#categoryLink#" class="k-content">#category#</a></li>
												</cfif>
												</cfloop>
												<!--- A page ends with its own title (2026-10-22, owner: a page outside any collection showed only the home icon), as the
												breadcrumb's structured data above does; so does a post with no categories. --->
												<cfif isPageMode() or arrayLen(getCategories) eq 0>
												<li class="current"><a href="#postLink#" aria-label="#encodeForHtmlAttribute(title)#" class="k-content">#title#</a></li>
												</cfif>
											</ol>
										</nav>
									</td>
								</tr>
							</table>
							<p class="postAuthor">
								<span class="info">
									<cfif len(fullName) and not (isBoolean(postIsPage) and postIsPage)><cfif len(authorPicture)><a href="#encodeForHtmlAttribute(authorPictureHref)#" class="authorPictureLink" title="#encodeForHtmlAttribute(application.blog.t('author.about', {name: len(displayName) ? displayName : fullName}))#"><img src="#encodeForHtmlAttribute(authorPicture)#" alt="" class="authorPicture authorPictureCard" width="32" height="32" loading="lazy"></a><span class="authorBy">#application.blog.t("cards.by")# </span><cfelse>#application.blog.t("cards.by")# </cfif><a href="#userLink#" aria-label="#userLink#" class="k-content galaxiePersonLink" data-person="user:#userId#"><cfif len(displayName)>#displayName#<cfelse>#fullName#</cfif></a></cfif>
								</span>
							</p>							
						</cfif><!---<cfif session.isMobile>--->
							<!-- Post content --> 
							<span class="postContent">	
								<cfsilent>
								<!--- ********************************************************************************************
											Render the post. 
								**********************************************************************************************--->
								</cfsilent>
								<!--- The event card (2026-10-15), when the post is an event: date, where, Add to calendar (models/Events.cfc renderCard). --->
								<!--- With a hero, the card moves to just below it (2026-10-16). --->
								<cfif getPageMode() eq 'post' and structKeyExists(application, "events")>#application.events.renderCard(postId = postId, title = title, postUrl = postLink, heroKind = (request.galaxieHeroKind ?: ""))#</cfif>
								<!--- A members-only post the visitor can't read: the teaser fading out, then the members card (2026-11-19). --->
								<cfif postLocked><div class="galaxieTeaser">#post#</div>#RendererObj.renderMembersOnlyCard(isPage = postIsPage, readAccess = postReadAccess, postId = postId, signedIn = postMemberSignedIn)#<cfelse>#post#</cfif>
								<!--- A booking page (2026-10-17): the booking form under the page's text (Bookings.cfc renderPageWidgetHtml). --->
								<!--- Not when the text already has a booking placed with Insert > Booking (2026-10-17), so it's never shown twice. --->
								<cfif not postLocked and getPageMode() eq 'post' and structKeyExists(application, "bookings") and not reFindNoCase('class="galaxieBooking["[:space:]]', post)>#application.bookings.renderPageWidgetHtml(postId)#</cfif>
								<!--- A shop page (2026-10-21): the products under the page's text (Shop.cfc renderPageWidgetHtml). --->
								<cfif not postLocked and getPageMode() eq 'post' and postIsPage and structKeyExists(application, "shop") and not findNoCase('data-product="*"', post)>#application.shop.renderPageWidgetHtml(postId)#</cfif>
								<!--- If the more tag exists and we are not looking at a page, summarize the content (done when we set the postContent in logic above) and render a button to get to the full post. --->
							<cfif len(morebody)>
								<!--- Show a button in single page mode --->
								<cfif getPageMode() neq 'post'>
									<button type="button" class="k-button" style="width:225px; font-size:0.875em;" onClick="location.href='#postLink###more';">
										<!--- Use a font icon. There needs to be hard coded non breaking spaces next to the image for some odd reason. A simple space won't work.--->
										<i class="fas fa-chevron-circle-down" style="alignment-baseline:middle;"></i>&nbsp;&nbsp;<cfoutput>#application.blog.t("post.continueReading")#</cfoutput>
									</button>
								<cfelse>
									<!--- Show the more body in addition to the post --->
									#moreBody#
								</cfif>
							</cfif><!---<cfif len(morebody)>--->
							<!--- Forms assigned to this post under "Show on" in the form editor (2026-10-13): the form, its sign-up list or both,
							below the post's text. Only placeholders are written here, as the page is cached; assets/js/webForms.js fetches them. --->
							<cfif not postLocked and getPageMode() eq 'post' and structKeyExists(application, "webForms")>
								<cfloop array="#application.webForms.getPlacementsForPost(postId)#" index="webFormPlacement">
									<cfif webFormPlacement.showForm><div class="galaxieWebForm" data-webform="#encodeForHtmlAttribute(webFormPlacement.alias)#"></div></cfif>
									<cfif webFormPlacement.showList><div class="galaxieWebFormList" data-webform="#encodeForHtmlAttribute(webFormPlacement.alias)#"></div></cfif>
								</cfloop>
							</cfif>
							</span><!--<span class="postContent">-->
							<cfsilent>
							<!--- ********************************************************************************************
								Like/Dislike
							**********************************************************************************************--->
							</cfsilent>
							<cfif getPageMode() eq 'post' and application.logVisitors and not postIsBookingPage>
								<cfsilent>
								<!--- Note: this is inside of the post cache, so the html is shared by all visitors. Nothing that belongs to a visitor (their vote, the totals or their anonymous user id) can be output here, or every visitor would see and change the votes of whoever viewed the post first. The totals and the visitor's vote are requested after the page loads (see getPostReactionState in ProxyController.cfc). --->
								<!--- Set the class for the vote buttons. The Kendo primary class indicates how the visitor voted. Otherwise, use muted buttons --->
								<!--- Like classes --->
								<cfscript>
									likeButtonClassSelected = 'k-icon k-primary btn btn-default like';
									likeButtonClassUnselected = 'k-icon k-alt btn btn-default like likeOutline';
									// Dislike classes
									dislikeButtonClassSelected = 'k-icon k-primary btn btn-default dislike';
									dislikeButtonClassUnselected = 'k-icon k-alt btn btn-default dislike dislikeOutline';
								</cfscript>
								</cfsilent>

								<h2 class="topContent"><cfoutput>#application.blog.t("post.reactions")#</cfoutput></h2>
								<script>
									<!--- Reactions. The user can like or dislike a post and can change their mind, but cannot remove a vote. The post html is cached and shared by all visitors, so it can't contain the totals or the visitor's vote. They are requested after the page loads, and the server identifies the visitor with the gauid cookie. --->
									$(document).ready(function(){
										var $rating = $('#chr(35)#rating');
										var $likeButton = $('#chr(35)#likeButton');
										var $dislikeButton = $('#chr(35)#dislikeButton');
										<!--- My current vote: 'like', 'dislike' or '' if I have not voted yet, and the totals of all visitors (which include my vote). --->
										var myVote = '';
										var totalLikes = 0;
										var totalDislikes = 0;
										var busy = false;

										<!--- The Kendo primary class shows how I voted. --->
										var classes = {
											likeSelected: '<cfoutput>#likeButtonClassSelected#</cfoutput>',
											likeUnselected: '<cfoutput>#likeButtonClassUnselected#</cfoutput>',
											dislikeSelected: '<cfoutput>#dislikeButtonClassSelected#</cfoutput>',
											dislikeUnselected: '<cfoutput>#dislikeButtonClassUnselected#</cfoutput>'
										};

										function showVote() {
											$likeButton.attr('class', myVote === 'like' ? classes.likeSelected : classes.likeUnselected);
											$dislikeButton.attr('class', myVote === 'dislike' ? classes.dislikeSelected : classes.dislikeUnselected);
											$rating.find('.likes').text(totalLikes);
											$rating.find('.dislikes').text(totalDislikes);
										}

										<!--- Get the totals and how this visitor voted. This can't be cached, so it always asks the server. --->
										function loadReactions() {
											$.ajax({
												type: 'post',
												url: "<cfoutput>#application.apiUrl#</cfoutput>/Comments.cfc?method=getPostReactionState",
												data: { postId: '<cfoutput>#postId#</cfoutput>' },
												dataType: "json",
												cache: false
											}).done(function(data) {
												if (data) {
													totalLikes = parseInt(data.likes, 10) || 0;
													totalDislikes = parseInt(data.dislikes, 10) || 0;
													myVote = (data.myVote === 'like' || data.myVote === 'dislike') ? data.myVote : '';
													showVote();
												}
											});
										}

										function react(choice) {
											<!--- Ignore clicks when I have already voted this way or the last vote is still being saved. --->
											if (busy || choice === myVote) return;
											busy = true;
											$.ajax({
												type: 'post',
												<!--- This posts to the proxy controller as it needs to have session vars. The server knows who is voting from the gauid cookie. --->
												url: "<cfoutput>#application.apiUrl#</cfoutput>/Comments.cfc?method=saveReaction",
												data: {
													postId: '<cfoutput>#postId#</cfoutput>',
													selectedId: choice
												},
												dataType: "json",
												cache: false
											}).done(function(data) {
												<!--- The server returns [{like: 1, dislike: 0}] or [{like: 0, dislike: 1}], or zeros if the vote was not saved. --->
												if (data && data.length && (data[0].like == 1 || data[0].dislike == 1)) {
													<!--- Take my previous vote out of the totals and add the new one. --->
													if (myVote === 'like') totalLikes--;
													if (myVote === 'dislike') totalDislikes--;
													myVote = data[0].like == 1 ? 'like' : 'dislike';
													if (myVote === 'like') totalLikes++; else totalDislikes++;
													showVote();
												}
											}).always(function() {
												busy = false;
											});
										}

										<!--- Use the button (the circle) and not just the small icon inside of it. Both buttons are also reachable with the keyboard. --->
										$likeButton.attr({ role: 'button', tabindex: 0, 'aria-label': <cfoutput>"#encodeForJavaScript(application.blog.t('post.like'))#"</cfoutput> });
										$dislikeButton.attr({ role: 'button', tabindex: 0, 'aria-label': <cfoutput>"#encodeForJavaScript(application.blog.t('post.dislike'))#"</cfoutput> });
										$likeButton.on('click', function() { react('like'); });
										$dislikeButton.on('click', function() { react('dislike'); });
										$rating.on('keydown', '[role=button]', function(e) {
											if (e.which === 13 || e.which === 32) {
												e.preventDefault();
												$(this).trigger('click');
											}
										});

										loadReactions();
									});
								</script>

								<style>
									.dislike {
										<!--- Step 1: Make the button a perfect circle --->
										width: 40px;
										height: 40px;
										border-radius: 50%;
										display: flex;
										justify-content: center; /* Centers horizontally */
										align-items: center;     /* Centers vertically */
										font-size: 16pt;
									}

									.like {
										<!--- Step 1: Make the button a perfect circle --->
										width: 40px;
										height: 40px;
										border-radius: 50%;
										display: flex;
										justify-content: center; /* Centers horizontally */
										align-items: center;     /* Centers vertically */
										font-size: 16pt;
									}
									
									.dislikeOutline {
										outline: 1px solid orange;
									}

									.likeOutline {
										outline: 1px solid green;
									}

								</style>
								<div class="rating" id="rating">
									<!-- I need a table to align the buttons properly and remove the page break -->
									<table align="left" class="k-content" width="200px" cellpadding="5" cellspacing="0" border="0">
										<tr>
											<td width="25%">
												<span id="likeButton" class="<cfoutput>#likeButtonClassUnselected#</cfoutput>"><i id="like" class="far fa-thumbs-up"></i></span>
											</td>
											<td>
												<span class="likes">&nbsp;</span>
											</td>
											<td width="25%">
												<span id="dislikeButton" class="<cfoutput>#dislikeButtonClassUnselected#</cfoutput>"><i id="dislike" class="far fa-thumbs-down"></i></span>
											</td>
											<td>
												<span class="dislikes">&nbsp;</span>
											</td>
										</tr>
									</table>
								</div><br/><br/>
								<h3 class="topContent"></h3>
							</cfif>
							<!--- Share buttons (2026-11-23, owner): on a post, and on a page when Blog Options says so; never on a booking or
							shop page. Under the reactions (2026-12-09, owner). models/services/Sharing.cfc, includes/templates/content/shareButtons.cfm. --->
							<cfif getPageMode() eq 'post' and not postIsBookingPage and structKeyExists(application.blog, "sharing") and application.blog.sharing.showOn(isBoolean(postIsPage) and postIsPage)>
								<cfmodule template="#application.baseUrl#/includes/templates/content/shareButtons.cfm"
									postUrl="#(application.serverRewriteRuleInPlace ? replaceNoCase(postLink, '/index.cfm', '') : postLink)#"
									title="#title#"
									description="#getPost[i]['Description'] ?: ''#">
							</cfif>
							<cfsilent>
							<!--- ********************************************************************************************
								Related entries
							**********************************************************************************************--->
							</cfsilent>
							<cfset getRelatedPosts = application.blog.posts.getRelatedPosts(postId=postId) />	
							<!---<cfdump var="#getRelatedPosts#">--->
							<cfif arrayLen(getRelatedPosts)>
								<cfscript>
									postIdList = "";
									cfloop(from="1", to=arrayLen(getRelatedPosts), index="i") {
										postIdList = listAppend(postIdList, getRelatedPosts[i]["PostId"]);
									}
									cfinvoke(component=application.blog.posts, method="getPost", returnvariable="getPosts") {
										// Show both layers and pages
										cfinvokeargument(name="showPages", value="true");
										cfinvokeargument(name="showBlogPosts", value="true");
										cfinvokeargument(name="showPendingPosts", value="false");
										cfinvokeargument(name="showRemovedPosts", value="false");
										cfinvokeargument(name="showJsonLd", value="false");
										cfinvokeargument(name="showPromoteAtTopOfQuery", value="false");
										// Send the postId's to be shown
										cfinvokeargument(name="postIdList", value=postIdList);
									}
								</cfscript>
								<!--- Only when some are live (2026-10-22): related posts that are not released yet left the heading over an empty strip. --->
								<cfif arrayLen(getPosts)>
									<cfset postScrollWidgetType = "Related Blogs">
									<cfinclude template="popularPosts.cfm">
								</cfif>

							</cfif>
							<cfsilent>
							<!--- ********************************************************************************************
								Related Pages - Pages only. Unlike the manually-curated Related Posts above, this is
								sourced automatically from Page Collection membership (see getRelatedPagesByCollection()
								in blog.cfc) - a Page in no Collection simply shows nothing here, no fallback.
							**********************************************************************************************--->
							</cfsilent>
							<cfif postIsPage>
								<cfset getRelatedPages = application.blog.pageCollections.getRelatedPagesByCollection(postId=postId) />
								<cfif arrayLen(getRelatedPages)>
									<cfscript>
										postIdList = "";
										cfloop(from="1", to=arrayLen(getRelatedPages), index="i") {
											postIdList = listAppend(postIdList, getRelatedPages[i]["PostId"]);
										}
										cfinvoke(component=application.blog.posts, method="getPost", returnvariable="getPosts") {
											// Show both layers and pages
											cfinvokeargument(name="showPages", value="true");
											cfinvokeargument(name="showBlogPosts", value="true");
											cfinvokeargument(name="showPendingPosts", value="false");
											cfinvokeargument(name="showRemovedPosts", value="false");
											cfinvokeargument(name="showJsonLd", value="false");
											cfinvokeargument(name="showPromoteAtTopOfQuery", value="false");
											// Send the postId's to be shown
											cfinvokeargument(name="postIdList", value=postIdList);
										}
									</cfscript>
									<!--- Only when some are live (2026-10-22): related posts that are not released yet left the heading over an empty strip. --->
									<cfif arrayLen(getPosts)>
										<cfset postScrollWidgetType = "Related Pages">
										<cfinclude template="popularPosts.cfm">
									</cfif>

								</cfif>
							</cfif>
							<cfsilent>
							<!--- ********************************************************************************************
								Tags
							**********************************************************************************************--->
							</cfsilent>
						<cfif arrayLen(getTags)>
							<h2 class="topContent"><cfoutput>#application.blog.t("post.tags")#</cfoutput></h2>
							<span>
								<!--- Loop through the tags array. --->
								<cfloop from="1" to="#arrayLen(getTags)#" index="i">
									<cfsilent>
									<cfscript>
										tag = getTags[i]["Tag"];
										tagId = getTags[i]["TagId"];
										tagLink = application.blog.makeTagLink(tagId);
									</cfscript>
									</cfsilent>
									<a href="#tagLink#" aria-label="#tagLink#" class="k-content" rel="noindex,nofollow">#tag#</a><cfif i lt arrayLen(getTags)>, </cfif> 
								</cfloop>
							</span>	
							<h3 class="topContent"></h3>
						</cfif><!---<cfif arrayLen(getTags)>--->
						</cfoutput>
						</cfmodule><!--- End Post Cache --->
						<!--- The getting-started post (5.0, 2026-10-27): what's left to set up and the features, for the signed-in owner only,
						outside the post cache because it changes as things are set up. --->
						<cfif getPageMode() eq 'post' and application.Udf.isLoggedIn() and postId eq application.blog.getSetup().gettingStartedPostId()>
							<cfoutput>#application.blog.getSetup().renderGettingStarted()#</cfoutput>
						</cfif>
						<cfsilent>
						<cfscript>
							if (getPageMode() eq 'post' and application.logVisitors) {
								// Log that the post has been read
								try {
									if (isDefined("AnonymousUserDbObj")) {
										logPostRead = application.blog.posts.logPostRead(postId=postId,AnonymousUserDbObj=AnonymousUserDbObj);
									} else {
										logPostRead = application.blog.posts.logPostRead(postId=postId);
									}
								} catch (any cfcatch) {
									// Do nothing
								}
							}
							// ********************************************************************************************
							// 	Author Bio
							// **********************************************************************************************
							// Get the author from the user table
							authorData = application.blog.users.getUser(userId=userId, includeSecurityCredentials=false);
							// Set the cache name
							if (session.isMobile) {
								cacheName = 'bioUserId=' & userId & '+themeId=' & themeId & '+mobile';
							} else {
								cacheName = 'bioUserId=' & userId & '+themeId=' & themeId;
							}
						</cfscript> 
						<!--- galaxieCache will read content between the cfmodule tags (or a normal tag) and save the content to the file system. This can't be in a cfsilent block --->
						</cfsilent>
						<cfif not postIsBookingPage>
						<cfmodule template="#application.baseUrl#/includes/helpers/galaxieCache.cfm" cachename="#cachename#" scope="html" file="#application.baseUrl#/cache/bio/#cacheName#.cfm" debug="false" disabled="#disableCache#">
						<cfoutput>
						<!---<cfdump var="#authorData#">--->
						<!--- Guard against an empty authorData: getUser() can come back with no row (for example, a userId that does not resolve the way it usually does when a post is reached through the pageTypeId=9 custom-page path rather than its own URL), and authorData[1] would otherwise raise an error here. --->
						<cfif arrayLen(authorData) and len( authorData[1]["Biography"] ) >
							<table align="center" class="k-content" width="100%" cellpadding="0" cellspacing="0" border="0">
								<tr>
									<td width="100">
										<img src="<cfoutput>#authorData[1]['ProfilePicture']#</cfoutput>" title="<cfoutput>#encodeForHtmlAttribute(application.blog.t('author.profile', {name: authorData[1]['FullName']}))#</cfoutput>" alt="<cfoutput>#encodeForHtmlAttribute(application.blog.t('author.profile', {name: authorData[1]['FullName']}))#</cfoutput>" border="0" class="avatar avatar-64 photo" height="85" width="85" align="left">
									</td>
									<td>
										<div class="author-bio k-content flexItem">
											<h3 class="topContent"><cfoutput>#authorData[1]['FullName']#</cfoutput></h3>
										</div>
										<div class="author-bio k-content flexItem">
										<cfif structKeyExists(authorData[1], "FacebookUrl") and len(authorData[1]['FacebookUrl'])>
											<a href="<cfoutput>#authorData[1]['FacebookUrl']#</cfoutput>" aria-label="<cfoutput>#authorData[1]['FacebookUrl']#</cfoutput>" class="k-content"><button id="facebookUrl" aria-label="facebook" class="k-button" style="#kendoIconButtonStyle#">
												&nbsp;<i class="fa-brands fa-facebook"></i>&nbsp;
											</button></a>
										</cfif><cfif structKeyExists(authorData[1], "LinkedInUrl") and len(authorData[1]['LinkedInUrl'])>
											<a href="<cfoutput>#authorData[1]['LinkedInUrl']#</cfoutput>" aria-label="<cfoutput>#authorData[1]['LinkedInUrl']#</cfoutput>" class="k-content"><button id="linkedInUrl" aria-label="linkedIn" class="k-button" style="#kendoIconButtonStyle#">
												&nbsp;<i class="fa-brands fa-linkedin"></i>&nbsp;
											</button></a>
										</cfif><cfif structKeyExists(authorData[1], "InstagramUrl") and len(authorData[1]['InstagramUrl'])>
											<a href="<cfoutput>#authorData[1]['InstagramUrl']#</cfoutput>" aria-label="<cfoutput>#authorData[1]['InstagramUrl']#</cfoutput>" class="k-content"><button id="instagramUrl" aria-label="instagram" class="k-button" style="#kendoIconButtonStyle#">
												&nbsp;<i class="fa-brands fa-instagram"></i>&nbsp;
											</button></a>
										</cfif><cfif structKeyExists(authorData[1], "TwitterUrl") and len(authorData[1]['TwitterUrl'])>
											<a href="<cfoutput>#authorData[1]['TwitterUrl']#</cfoutput>" aria-label="<cfoutput>#authorData[1]['TwitterUrl']#</cfoutput>" class="k-content"><button id="twitterUrl" aria-label="twitter" class="k-button" style="#kendoIconButtonStyle#">
												&nbsp;<i class="fa-brands fa-x-twitter"></i>&nbsp;
											</button></a>
										</cfif><cfif structKeyExists(authorData[1], "DisplayEmailOnBio") and authorData[1]["DisplayEmailOnBio"]>
											<a href="mailto:<cfoutput>#authorData[1]['Email']#</cfoutput>" aria-label="mailto:<cfoutput>#authorData[1]['Email']#</cfoutput>" class="k-content"><button id="email" aria-label="<cfoutput>#encodeForHtmlAttribute(application.blog.t("person.emailButton"))#</cfoutput>" class="k-button" style="#kendoIconButtonStyle#">
												&nbsp;<i class="fa-solid fa-envelope"></i>&nbsp;
											</button></a>
										</cfif>
										</div>
									</td>
								</tr>
								<tr>
									<td colspan="2">
										<cfoutput>#authorData[1]["Biography"]#</cfoutput>
									</td>
								</tr>
							</table>
							<h3 class="topContent"></h3>
						</cfif><!---<cfif len( authorData[1]["Biography"] ) >--->
						</cfoutput>	
						</cfmodule><!--- End Bio Cache --->
						</cfif><!---<cfif not postIsBookingPage>--->
						<cfsilent>
						<!--- ********************************************************************************************
							Comment interfaces (Disqus and Galaxie Blog)
						**********************************************************************************************--->
							
						<!--- We will not show the comment interface at all if this is a page and if the user did not turn on commenting when saving the page  --->
						<cfscript>
							if (isPageMode()) {
								if (allowComment) {
									showCommentInterface = true;
								} else {
									showCommentInterface = false;
								}
							} else {
								showCommentInterface = true;
							}
							if (postIsBookingPage) {
								showCommentInterface = false;
							}
							// Comments on a members-only post are for the people who can read it (2026-11-19).
							if (postLocked) {
								showCommentInterface = false;
							}
						</cfscript>
								
						</cfsilent>
						<cfoutput>
						<cfif showCommentInterface>
						<!-- Button navigation. -->
						<!-- Set a smaller font in the kendo buttons. Note: adjusting the .k-button class alone also adjusts the k-input in the multi-select so we will set it here.-->
						<cfif allowComment>
							<cfif application.includeDisqus>
								<cfif URL.mode neq 'entry' and URL.mode neq 'alias'>
								<!-- The Disqus comment button should not be shown when in blog mode. -->
								<button id="disqusCommentButton" class="k-button" style="#kendoButtonStyle#" onClick="createDisqusWindow('#postId#', '#postAlias#', '#postLink#')">
									<i class="fas fa-comments" style="alignment-baseline:middle;"></i>&nbsp;&nbsp;#application.blog.t("post.commentButton")#
								</button>
								</cfif>
							<cfelse>
								<button id="addCommentButton" class="k-button" style="#kendoButtonStyle#" onClick="createAddCommentSubscribeWindow('#postId#', 'addComment', #session.isMobile#)">
									<i class="fas fa-comments" style="alignment-baseline:middle;"></i>&nbsp;&nbsp;#application.blog.t("post.commentButton")#
								</button>
							</cfif>
						</cfif><!---<cfif allowComment>--->
							<!--- The default comment subscribe interface won't work with Disqus --->
							<cfif not application.includeDisqus>
								<button type="button" class="k-button" style="#kendoButtonStyle#" onClick="createAddCommentSubscribeWindow('#postId#', 'subscribe', #session.isMobile#)">
									<!--- Use a font icon. There needs to be hard coded non breaking spaces next to the image for some odd reason. A simple space won't work.--->
									<i class="fas fa-envelope-open-text" style="alignment-baseline:middle;"></i>&nbsp;&nbsp;#application.blog.t("subscribe.button")#
								</button>
							</cfif>
								<p>#application.blog.t("post.postedOnViews", {date: application.blog.formatPageDate(datePosted, "long"), time: application.blog.formatPageTime(datePosted), count: val(numViews)})# </p>
						<cfif not application.includeDisqus> 
								<h3 class="topContent">#application.blog.t("comments.heading")#</h3>
								<!--- The count in words (2026-11-07, owner: "There are 1 comments" didn't make sense). Live updates rewrite the whole sentence
								(assets/js/galaxieLiveComments.js commentSentence), so keep the two wordings the same. --->
								<cfset commentCountNumber = val(commentCount)>
								<p><span class="galaxieCommentCount" data-post-id="#postId#">#application.blog.t("comments.countSentence", {count: commentCountNumber})#</span></p> 
							<cfif not allowComment>
								<p>#application.blog.t("comments.disabled")#</p>
							</cfif>
							<!--- Span to hold the little arrow. Note: the order of the spans in the code are different than the actual display. We need to reverse the order for proper display. We are not going to display this if there are no comments. --->
							<cfif commentCount gt 0>
								<span id="commentControl#postId#" class="collapse k-icon k-i-sort-desc-sm k-primary" style="width: 35px; height:35px; border-radius: 50%;" onClick="handleComments(this)"></span>&nbsp;&nbsp;<span id="commentControlLabel#postId#">#application.blog.t("comments.show")#</span><br/><br/>
							</cfif><!---<cfif len(commentCount) gt 0>--->
						</cfif><!---<cfif not application.includeDisqus>--->
							<cfsilent>
							<!--- ****************************************************************************************
								Disqus - load disqus if we are in looking at an individual entry
							******************************************************************************************--->
							</cfsilent>
							<cfif application.includeDisqus and (url.mode eq "alias" or URL.mode eq 'entry')>
								<div id="disqus_thread"></div>
								<script type="#application.blog.getScriptTypeString()#">
									<!--- RECOMMENDED CONFIGURATION VARIABLES: EDIT AND UNCOMMENT THE SECTION BELOW TO INSERT DYNAMIC VALUES FROM YOUR PLATFORM OR CMS. LEARN WHY DEFINING THESE VARIABLES IS IMPORTANT: https://disqus.com/admin/universalcode/#chr(35)#configuration-variables --->
									<!--- var disqus_config = function () { var disqus_shortname = '#postAlias#'; this.page.url = #postLink#; // Replace PAGE_URL with your page's canonical URL variable this.page.identifier = #postId#; // Replace PAGE_IDENTIFIER with your page's unique identifier variable }; --->
									(function() { // don't EDIT BELOW THIS LINE
										var d = document, s = d.createElement('script');
										s.src = 'https://gregorys-blog.disqus.com/embed.js';
										s.setAttribute('data-timestamp', +new Date());
										(d.head || d.body).appendChild(s);
									})();
								</script>
							</cfif><!---<cfif application.includeDisqus and url.mode eq "alias">--->

							<cfsilent>
							<!--- ********************************************************************************************
								Original comments interface (non Disqus).
							**********************************************************************************************--->
							<!--- We will not show the comment interface at all if this is a page and if the user did not turn on commenting when saving the page  --->
							</cfsilent>
							<!---<cfdump var="#AnonymousUserDbObj#" label="AnonymousUserDbObj">--->
							<cfif len(commentCount) gt 0 and not application.includeDisqus>
								<cfsilent>
								<!--- Set the cache name --->
								<cfscript>
									if (session.isMobile) {
										cacheName = 'commentPostId=' & postId & '+mobile';
									} else {
										cacheName = 'commentPostId=' & postId;
									}
								</cfscript> 
								<!--- galaxieCache will read content between the cfmodule tags (or a normal tag) and save the content to the file system. This can't be in a cfsilent block --->
								</cfsilent>
								<cfmodule template="#application.baseUrl#/includes/helpers/galaxieCache.cfm" cachename="#cachename#" scope="html" file="#application.baseUrl#/cache/comments/#cacheName#.cfm" debug="false" disabled="#disableCache#">
								<!-- Comments that are shown when the user clicks on the arrow button to open the container. -->
								<div id="comment#postId#" class="widget k-content" style="display:none;"> 
									<cfinclude template="content/postComments.cfm">
							</div><!---<div id="comment#CommentId#" class="widget k-content" style="display:none;">--->
							</cfmodule><!--- End Cache Comment --->
							<!--- Comment reactions (2026-11-16): the counts and the visitor's own choice, filled in after the page loads. Outside the cache. --->
							<cfscript>
								if (not structKeyExists(application, "commentReactionsJsVersion")) {
									try {
										application.commentReactionsJsVersion = dateTimeFormat(getFileInfo(expandPath(application.baseUrl & "/assets/js/galaxieCommentReactions.js")).lastModified, "yyyymmddHHnnss");
									} catch (any cfcatch) {
										application.commentReactionsJsVersion = application.blog.getVersion();
									}
								}
							</cfscript>
							<script src="#application.baseUrl#/assets/js/galaxieCommentReactions.js?v=#encodeForUrl(application.commentReactionsJsVersion)#" data-url="#encodeForHtmlAttribute(application.apiUrl & "/Comments.cfc")#" defer></script>
							<!--- Comment editing (2026-12-12): shows the Edit buttons to whoever may use them. Outside the cache. --->
							<cfscript>
								if (not structKeyExists(application, "commentEditJsVersion")) {
									try {
										application.commentEditJsVersion = dateTimeFormat(getFileInfo(expandPath(application.baseUrl & "/assets/js/galaxieCommentEdit.js")).lastModified, "yyyymmddHHnnss");
									} catch (any cfcatch) {
										application.commentEditJsVersion = application.blog.getVersion();
									}
								}
							</cfscript>
							<script src="#application.baseUrl#/assets/js/galaxieCommentEdit.js?v=#encodeForUrl(application.commentEditJsVersion)#" data-url="#encodeForHtmlAttribute(application.apiUrl & "/Comments.cfc")#" data-base="#encodeForHtmlAttribute(application.baseUrl)#" defer></script>
						</cfif><!---<cfif application.includeDisqus>--->
						</cfif><!---<cfif showCommentInterface>--->
						</span><!---<span class="innerContentContainer">--->
					</div><!---<div class="blogPost">--->
				</article>
			</cfoutput></cfloop><!---<cfloop from="1" to="#arrayLen(getPost)#" index="i">--->
		</cfif><!---<cfif condensedGridView>--->
	</cfif><!---<cfif arrayLen(getPost)>--->
	<a href="#" id="pagerAnchor" aria-label="<cfoutput>#encodeForHtmlAttribute(application.blog.t("pager.anchor"))#</cfoutput>"></a><!--- This anchor is used to quickly scroll to the bottom of the page using the menu --->	
	<cfif (URL.startRow gt 1) or (arrayLen(getPost) gte maxEntries)>	
		<cfsilent>
		<!--- *******************************************************************************************************
			Pagination 
		**********************************************************************************************************--->
		<!---  
		Debugging: <cfoutput>url.startRow: #url.startRow# maxEntries: #maxEntries# arrayLen(getPost): #arrayLen(getPost)# URL.startRow + maxEntries: #round(URL.startRow + maxEntries)# postCount:#postCount# </cfoutput>
		<cfdump var="#getPost#">--->

		<!--- Get the number of pages. If a "fps" (first page size) query param is present, page 1 was a different
		size than every page after it - see curatedHomepageContentHtml.cfm, whose page 1 shows a dynamic row count
		instead of the standard maxEntries, and passes fps forward on its own pager links so this shared pager keeps
		computing correct offsets for page 3+. When fps is absent (every pre-existing caller), effectiveFirstPageSize
		equals maxEntries and this produces the exact same totalPages/links as before - a strict generalization, not
		a behavior change for pageTypeId 1/9/20/21. --->
		<!--- fps only belongs to the plain blog listing that follows the curated homepage (2026-10-18, the "No Entries" bug): it was
		carried onto month/category/search listings too, so a month with 4 posts worked out its pages as if page 1 held 15 and
		offered pages 2-4 that came back empty (seen in galaxieBlogPagerNoEntries.log, 10/08). Every other listing ignores it and
		drops it from its links. --->
		<cfscript>
			honorFps = isDefined("isPlainBlogListing") and isPlainBlogListing;
			effectiveFirstPageSize = (honorFps and isDefined("URL.fps") and isNumeric(URL.fps) and val(URL.fps) gt 0) ? val(URL.fps) : maxEntries;
			totalPages = 1 + ceiling(max(0, postCount - effectiveFirstPageSize) / maxEntries);
			// Set links
			// Get the path if not /index.cfm
			path = rereplace(cgi.path_info, "(.*?)/index.cfm", "");
			// Clean out startrow from query string
			queryString = cgi.query_string;
			// Safety check. Handle: http://www.coldfusionjedi.com/forums/messages.cfm?threadid=4DF1ED1F-19B9-E658-9D12DBFBCA680CC6
			queryString = reReplace(queryString, "<.*?>", "", "all");
			queryString = reReplace(queryString, "[\<\>]", "", "all");
			queryString = reReplaceNoCase(queryString, "&*startrow=[\-0-9]+", "");
			// Remove the page variable. This is hard coded in the datasource below.
			queryString = reReplaceNoCase(queryString, "&*page=[\-0-9]+", "");
			// Remove any existing fps too - it gets re-added below (or dropped) as this page's own links are rebuilt.
			queryString = reReplaceNoCase(queryString, "&*fps=[\-0-9]+", "");
			// If it is not already defined, preset the URL page var
			if (not isDefined("URL.page")) {
				URL.page = 0;
			}
		</cfscript>
		<!---
		Debugging:
		url.startRow: #url.startRow# maxEntries: #maxEntries# lastPageQueryString: #lastPageQueryString# currentPage: #currentPage# totalPages: #totalPages# prevPageEnabled:#prevPageEnabled# nextPageEnabled:#nextPageEnabled#--->

		</cfsilent>
			<cfoutput>
				<div id="pager" data-role="pager" class="k-pager-wrap k-widget k-floatwrap k-pager-lg">
				<script  type="#scriptTypeString#">
					<!--- Create the datasource with the URL --->
					var pagerDataSource = new kendo.data.DataSource({
					data: [<!--- Page 1 always starts at row 0; every page after it steps by the standard maxEntries from wherever page 1 actually left off (effectiveFirstPageSize), not from a naive (page-1)*maxEntries - that's what keeps this correct when page 1 was an odd size. fps is carried on every link so the SAME effectiveFirstPageSize keeps being used if this pager is rebuilt again from page 3, 4, etc. --->
					<cfloop from="1" to="#totalPages#" index="page">
						<cfscript>
							thisStartRow = (page eq 1) ? 0 : (effectiveFirstPageSize + ((page - 2) * maxEntries));
							thisLink = queryString & "&startRow=" & thisStartRow & "&page=" & page & (honorFps ? "&fps=" & effectiveFirstPageSize : "");
						</cfscript>
						{ pagerUrl: "#thisLink#", page: "#page#" }<cfif page lt totalPages>,</cfif>
					</cfloop>
					],
						pageSize: 1,// Leave this at 1.
						page: #URL.page#
					});

					 var pager = $("#chr(35)#pager").kendoPager({
						dataSource: pagerDataSource,
						messages: {
						  display: "#encodeForJavaScript(application.blog.t('pager.pageOf', {page: '{0}', pages: '{2}'}))#"
						},
						change: function() {
							onPagerChange(this.dataSource.data());//this.datasource.productName
						}
					}).data("kendoPager");

					pagerDataSource.read();

					function onPagerChange(data){
						<!--- Get the current page of the pager. The method to extract the current page is 'page()'. --->
						var currentPage = pager.page();
						<!--- We are going to get the data item held in the datasource using its zero index array, but first we need to subtract 1 from the page value. --->
						var index = currentPage-1;
						<!--- Get the url that is stored in the datsource using our new index. --->
						var pagerUrl = "?" + data[index].pagerUrl;
						<!--- Open the page. --->
						window.location.href = pagerUrl;
					}
				</script>
				</div>
			</cfoutput>
		</cfif>
		<cfsilent>
			<!--- ****************************************************************************************
				Display current visitors for admins
			******************************************************************************************--->
		</cfsilent>
		<cfif application.logVisitors and application.Udf.isLoggedIn()>
			<cfsilent>
			<!--- Get the current visitors --->
			<!--- Determine if the visitor is on the home page --->
			<cfscript>
				if (application.siteUrl contains application.blog.currentRequestUri()) {
					isHomePage = true;
				} else {
					isHomePage = false;
				}
			</cfscript>
			</cfsilent>
			<!--- Only show visitors if the user agent is reading a post or visiting the home page (index.cfm) --->
			<cfif isHomePage or structKeyExists(URL,"postId")>
				<cfsilent>
				<cfscript>
					cfinvoke(component=application.blog.visitors, method="getVisitorLog", returnvariable="getVisitorDbObj") {
						if (structKeyExists(URL,"postId")) {
							cfinvokeargument(name="postId", value=URL.postId);
						} else {
							cfinvokeargument(name="visitingHome", value="true");
						}
						cfinvokeargument(name="onlyShowCurrentVisitors", value="true");
					}
				</cfscript>
				<!---<cfdump var="#visitor#">--->
				</cfsilent>		
				<cfif arrayLen(getVisitorDbObj)>
				<!--- The visitors' browsers are identified on the server. This used to be done in the browser with the ua-parser.js library. --->
				<p><div id="currentVisitors" name="currentVisitors" style="font-size: 12pt;">Visitors: 
				<cfloop from="1" to="#arrayLen(getVisitorDbObj)#" index="i">
					<cfset visitorBrowser = application.blog.parseBrowser(getVisitorDbObj[i]['HttpUserAgent'])>
					<cfoutput><a href="https://www.ipalyzer.com/#encodeForHTMLAttribute(getVisitorDbObj[i]['IpAddress'])#" target="_new">#encodeForHTML(trim(visitorBrowser.family & " " & visitorBrowser.major))#</a><cfif i lt arrayLen(getVisitorDbObj)>, </cfif></cfoutput>
				</cfloop>
				</div></p>
				<cfelse><!---<cfif arrayLen(getVisitorDbObj)>--->
				<!--- The anonymous visitor may not have a stored user agent yet (for example on a new local install), so only show the browser when one exists. --->
				<cfscript>
					currentVisitorUserAgent = "";
					if (isDefined("AnonymousUserDbObj") and isObject(AnonymousUserDbObj) and isObject(AnonymousUserDbObj.getHttpUserAgentRef())) {
						currentVisitorUserAgent = AnonymousUserDbObj.getHttpUserAgentRef().getHttpUserAgentString();
					}
				</cfscript>
				<cfif len(currentVisitorUserAgent)>
					<cfset currentVisitorBrowser = application.blog.parseBrowser(currentVisitorUserAgent)>
					<p><div id="currentVisitors" name="currentVisitors" style="font-size: 12pt;"> Visitors: <cfoutput><a href="https://www.ipalyzer.com/#encodeForHTMLAttribute(application.blog.getIpAddress())#" target="_new">#encodeForHTML(trim(currentVisitorBrowser.family & " " & currentVisitorBrowser.major))#</a></cfoutput></div></p>
				</cfif>
				</cfif><!---<cfif arrayLen(getVisitorDbObj)>--->
				
			</cfif><!---<cfif isHomePage or structKeyExists(URL,"postId")>--->
		</cfif><!---<cfif application.logVisitors and application.Udf.isLoggedIn()>--->
		<!--- **** Logic to display content when no data is found (ie when a user clicks on the wrong date) ****--->
		<cfif arrayLen(getPost) eq 0>
			<!--- Diagnostic-only logging for the 2026-09-30 "No Entries" pager bug (unconfirmed root cause, see
			[[pager-no-entries-bug-2026-09-30]] memory) - scoped tightly to the one suspicious shape: a page N>1
			request (has a startRow beyond the first page) that came back with zero rows, which a normal 404'd
			alias/day/empty-blog case never has. Wrapped in its own cftry so a logging problem can never break the
			page itself. Safe to remove once the real cause is confirmed and fixed - this is a trap, not a
			permanent feature. --->
			<cfscript>
				try {
					// Only an empty page 2 or later (2026-10-18): startRow is 1 on every single post, so "post not found" filled the log.
					// Only with debugLogs=yes in galaxie.ini.cfm (2026-12-22).
					if ((application.galaxieDebugLogs ?: false) and isDefined("URL.page") and val(URL.page) gt 1) {
						cflog(file="galaxieBlogPagerNoEntries", type="information", text=(request.galaxieLogSite ?: "") & "url.mode=#(isDefined('url.mode') ? url.mode : '')# startRow=#URL.startRow# page=#(isDefined('URL.page') ? URL.page : '')# fps=#(isDefined('URL.fps') ? URL.fps : '')# isMobile=#session.isMobile# postCount=#(isDefined('postCount') ? postCount : '')# maxEntries=#(isDefined('maxEntries') ? maxEntries : '')# themeId=#(isDefined('themeId') ? themeId : '')# referrer=#cgi.http_referer# queryString=#cgi.query_string# alias=#(isDefined('URL.alias') ? URL.alias : '')# categoryId=#(isDefined('URL.categoryId') ? URL.categoryId : '')# pathInfo=#cgi.path_info# userAgent=#cgi.http_user_agent#");
					}
				} catch (any cfcatch) {
				}
			</cfscript>
			<div class="blogPost widget k-content" style="font-weight: bold;">
				<span class="innerContentContainer">
					<h1 class="topContent">
						<cfoutput><cfif url.mode is "notfound">#application.blog.t("notFound.heading")#<cfelse>#application.blog.t("notFound.noEntries")#</cfif></cfoutput>
					</h1>
					<span class="postContent">
					<cfif url.mode is "notfound">
						<!--- An address that isn't a post, page, category or collection (index.cfm, 2026-12-10): sent with status 404. --->
						<cfoutput>#application.blog.t("notFound.text")#
						#replace(application.blog.t("notFound.homeOrSearch"), "{link}", '<a href="' & encodeForHtmlAttribute(len(application.baseUrl) ? application.baseUrl & '/' : '/') & '">' & application.blog.t("notFound.homeLink") & '</a>')#</cfoutput>
					<cfelseif url.mode is "day">
						<cfoutput>#application.blog.t("calendar.noEntriesForDates")#</cfoutput>
						<!--- Kind of a hack. Fill the div, otherwise the side content will push to the left (see float left comment near the top of the page.)--->
						&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;
						&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;
						&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;
					<cfelse>
						<!--- Handle errors when the post alias in the URL was not found. This could be the result of someone manually changing the URL, or if the post has not yet been released yet. --->
						<cfif not postFound>
						<cfoutput>#application.blog.t("notFound.post")#</cfoutput>&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;
						&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;
						<cfelse>
						<!--- This occurs when there is an error, or the blog is completely empty after installation. --->
						<cfoutput>#application.blog.t("home.noEntries")#</cfoutput>
						</cfif>
					</cfif>
					<br/><br/>
					</span>
				</span><!---<span class="innerContentContainer">--->
			</div><!---<div class="blogPost">--->
		</cfif><!---<cfif articles.recordcount eq 0>--->
	</div><!-- blogContent -->