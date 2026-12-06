<cfcomponent displayName="Posts" extends="GalaxieService" output="true" hint="Posts and pages: reading, saving, scheduling and deleting them, related posts, the hero settings saved on a post, popular posts and JSON-LD. Split out of Galaxie.cfc (2026-11-22); reached as application.blog.posts.">


	<cffunction name="clearMovingHeroOnPost" access="public" returnType="void" output="false"
			hint="Takes the post's own moving hero (its scene post-hero-{postId}) off a Post entity that is getting a picture, video, map, carousel, gradient or animation hero (last hero wins, owner 11-05) (11-05, owner: a post had both, and the moving hero hid the new picture). Changes the entity's header only, so it saves with the caller's own entitySave, inside the caller's transaction. A full-page scene is left alone.">
		<cfargument name="post" type="any" required="true" hint="A Post entity.">
		<cfset var header = arguments.post.getPostHeader() ?: "">
		<cfset var movingHeroDirective = "\s*<galaxieScene>\s*post-hero-" & arguments.post.getPostId() & "\s*</galaxieScene>">
		<cfif reFindNoCase(movingHeroDirective, header)>
			<cfset arguments.post.setPostHeader(trim(reReplaceNoCase(header, movingHeroDirective, "", "all")))>
		</cfif>
	</cffunction>

	<cffunction name="applyLastHeroWins" access="public" returnType="boolean" output="false"
			hint="Last hero wins (owner, 11-05 and 11-06; the hero pipeline's write side): call on a Post entity that is getting a new hero, before the caller's own entitySave (inside its transaction). Takes every other hero off the post: the picture or video, the map, the carousel, the gradient, the animation and the post's own moving hero. Kept: the cover, the video's own cover and captions (they go with the video), a full-page scene on top, and anything else typed into the post header. The hero text (heading, second line and their look) stays when the new hero shows it (a picture, gradient or animation) and is removed when it can't (a video, map, carousel or moving hero; the Moving hero window starts from it instead). newKind: picture, video, map, carousel, gradient, animation, movingHero, or media (a picture or video: read from the post's EnclosureMedia, which the caller has set). Returns true when anything came off.">
		<cfargument name="post" type="any" required="true" hint="A Post entity.">
		<cfargument name="newKind" type="string" required="true">
		<cfset var p = arguments.post>
		<cfset var kind = arguments.newKind>
		<cfset var media = "">
		<cfset var mediaTypeName = "">
		<cfset var changed = false>
		<cfset var header = "">
		<cfif kind eq "media">
			<cfset kind = "picture">
			<cfset media = p.getEnclosureMedia()>
			<cfif not isNull(media) and not isNull(media.getMediaTypeRef())>
				<cfset mediaTypeName = media.getMediaTypeRef().getMediaType() ?: "">
				<cfif left(mediaTypeName, 5) eq "Video"><cfset kind = "video"></cfif>
			</cfif>
		</cfif>
		<cfif not listFind("picture,video,map,carousel,gradient,animation,movingHero", kind)>
			<cfthrow type="GalaxieBlog.Hero" message="Unknown hero kind: #kind#">
		</cfif>
		<cfif not listFind("picture,video", kind) and not isNull(p.getEnclosureMedia())>
			<cfset p.setEnclosureMedia(javaCast("null",""))><cfset changed = true>
		</cfif>
		<cfif kind neq "map" and not isNull(p.getEnclosureMap())>
			<cfset p.setEnclosureMap(javaCast("null",""))><cfset changed = true>
		</cfif>
		<cfif kind neq "carousel" and not isNull(p.getEnclosureCarousel())>
			<cfset p.setEnclosureCarousel(javaCast("null",""))><cfset changed = true>
		</cfif>
		<cfif kind neq "gradient" and len(p.getHeroGradient() ?: "")>
			<cfset p.setHeroGradient("")><cfset changed = true>
		</cfif>
		<cfif kind neq "animation" and (len(p.getHeroAnimationEffect() ?: "") or len(p.getHeroAnimationOptions() ?: ""))>
			<cfset p.setHeroAnimationEffect("")><cfset p.setHeroAnimationOptions("")><cfset changed = true>
		</cfif>
		<cfif kind neq "movingHero">
			<cfset header = p.getPostHeader() ?: "">
			<cfset clearMovingHeroOnPost(p)>
			<cfif (p.getPostHeader() ?: "") neq header><cfset changed = true></cfif>
		</cfif>
		<cfif listFind("video,map,carousel,movingHero", kind)>
			<!--- Called one by one (not through invoke): ColdFusion and Lucee both make these ORM accessors, but invoke() on them isn't the same on both. --->
			<cfif len(p.getHeroOverlayText() ?: "") or len(p.getHeroOverlaySubText() ?: "") or len(p.getHeroOverlayTextColor() ?: "") or len(p.getHeroOverlayFont() ?: "")
				or len(p.getHeroOverlayFontSize() ?: "") or len(p.getHeroOverlayFontSizePhone() ?: "") or len(p.getHeroOverlayShadow() ?: "") or len(p.getHeroOverlayShadowColor() ?: "")
				or len(p.getHeroOverlayGlowColor() ?: "") or len(p.getHeroOverlayGlowOpacity() ?: "") or len(p.getHeroOverlayGlowSoftness() ?: "")>
				<cfset p.setHeroOverlayText("")><cfset p.setHeroOverlaySubText("")><cfset p.setHeroOverlayTextColor("")><cfset p.setHeroOverlayFont("")>
				<cfset p.setHeroOverlayFontSize("")><cfset p.setHeroOverlayFontSizePhone("")><cfset p.setHeroOverlayShadow("")><cfset p.setHeroOverlayShadowColor("")>
				<cfset p.setHeroOverlayGlowColor("")><cfset p.setHeroOverlayGlowOpacity("")><cfset p.setHeroOverlayGlowSoftness("")>
				<cfset changed = true>
			</cfif>
		</cfif>
		<cfreturn changed>
	</cffunction>
							
	<!---//*****************************************************************************************
		Galaxie Cache functions
	//******************************************************************************************--->
					
	<cffunction name="getRelatedPostIdList" access="public" returntype="string" output="false"
			hint="Returns a list of the id's of the posts that are related to a post. Posts are related in both directions, so this returns the posts that this post points to and the posts that point to this post. Unlike getRelatedPosts this does not care whether the posts are released. This is used to find the cached pages that show this post in their list of related posts.">
		<cfargument name="postId" type="numeric" required="true" />

		<cfset var relatedPostIdList = "">
		<cfset var getRelated = []>
		<cfset var i = 0>

		<cfquery name="getRelated" dbtype="hql">
			SELECT new Map (
				RelatedPost.PostRef as PostRef,
				RelatedPost.RelatedPostRef as RelatedPostRef
			)
			FROM RelatedPost as RelatedPost
			WHERE RelatedPost.PostRef = #arguments.postId#
				OR RelatedPost.RelatedPostRef = #arguments.postId#
		</cfquery>

		<cfloop from="1" to="#arrayLen(getRelated)#" index="i">
			<!--- Add the post on the other side of the relation --->
			<cfif getRelated[i]["PostRef"] eq arguments.postId>
				<cfset relatedPostIdList = listAppend(relatedPostIdList, getRelated[i]["RelatedPostRef"])>
			<cfelse>
				<cfset relatedPostIdList = listAppend(relatedPostIdList, getRelated[i]["PostRef"])>
			</cfif>
		</cfloop>

		<cfreturn listRemoveDuplicates(relatedPostIdList)>

	</cffunction>
				
	<!--- //************************************************************************************************************
			Calendar functions
	//**************************************************************************************************************--->

	<cffunction name="getActiveDays" returnType="string" output="false" 
			hint="Returns a list of unique days that have at least one post.">
		<cfargument name="year" type="numeric" required="true">
		<cfargument name="month" type="numeric" required="true">

		<cfset var Data = "[]">
		<cfset var dtMonth = createDateTime(arguments.year,arguments.month,1,0,0,0)>

		<cfset var dtEndOfMonth = createDateTime(arguments.year,arguments.month,daysInMonth(dtMonth),23,59,59)>
		<cfset var days = "">
		<cfset var posted = "">
			
		<cfquery name="Data" dbtype="hql">
			SELECT DISTINCT
				new Map (DatePosted as DatePosted)
			FROM Post
			WHERE
				DatePosted >= <cfqueryparam value="#dtMonth#" cfsqltype="cf_sql_timestamp">
				AND DatePosted <= <cfqueryparam value="#dtEndOfMonth#" cfsqltype="cf_sql_timestamp">
				<!--- Posts only, not pages (2026-11-17): see getArchives. --->
				AND (IsPage = <cfqueryparam value="0" cfsqltype="cf_sql_bit"> OR IsPage IS NULL)
		</cfquery>

		<!--- Prepare the list. --->
		<cfparam name="local.daysThatHavePosts" default="" type="string">
		<!--- Loop through the data --->
		<cfloop from="1" to="#arrayLen(Data)#" index="i">
			<cfif i lt arrayLen(Data)>
				<!--- Note: the query may have duplicate dates if more than one post was made during the day. Since we can't extract and group by the day in HQL (at least I don't  know how to do this), I am going to inspect the value and make sure that it is not already in the list before putting it in. --->
				<cfif not daysThatHavePosts contains day(Data[i]["DatePosted"])>
					<!--- Convert the date into a day and stuff it into the list and append a comma.--->
					<cfset daysThatHavePosts = daysThatHavePosts & day(Data[i]["DatePosted"]) & ",">
				</cfif>
			<cfelse>
				<cfif not daysThatHavePosts contains day(Data[i]["DatePosted"])>
					<!--- This is the last element in the array. We don't  need a comma here. --->
					<cfset daysThatHavePosts = daysThatHavePosts & day(Data[i]["DatePosted"])>
				</cfif>
			</cfif>
		</cfloop>

		<cfreturn daysThatHavePosts>

	</cffunction>
	
	<cffunction name="getArchives" access="public" returnType="array" output="false" 
			hint="I return a query containing all of the past months/years that have entries along with the entry count">
		<cfargument name="archiveYears" type="numeric" required="false" hint="Number of years back to pull archives for. This helps limit the result set that can be returned" default="0">
		
		<cfset var Data = "[]">	
		<cfset var getMonthlyArchives = "" />
		<cfset var fromYear = year(variables.blog.blogNow()) - arguments.archiveYears />
			
		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				month(DatePosted) as PreviousMonths, 
				year(DatePosted) as PreviousYears, 
				count(PostId) as EntryCount
			)
			FROM Post
			WHERE 0=0
				AND Released = 1
				AND Remove = 0
				<!--- Posts only (2026-11-17, owner): pages are Post rows too, and counting them made Monthly Archives say 70 posts in a
				month that was mostly new docs pages. The month's list (getPost) already leaves pages out, so now the counts match it. --->
				AND (IsPage = <cfqueryparam value="0" cfsqltype="cf_sql_bit"> OR IsPage IS NULL)
				AND YEAR(DatePosted) >= #fromYear#
				AND BlogRef = #application.BlogDbObj.getBlogId()#
			GROUP BY 
				YEAR(DatePosted), MONTH(DatePosted) 
			ORDER BY 
				year(DatePosted) desc, month(DatePosted) desc				
		</cfquery>
		
		<cfreturn Data>
	</cffunction>

	<cffunction name="promptToEmailToSubscribers" access="public" returnType="boolean" output="false"
			hint="Determines if the client should prompt the user to see if they want to send an email out to the subscribers. This is used to check to see when we should raise the prompt.">
		<cfargument name="postId" type="string" required="true">
			
		<!--- Set this to true and overwrite it if necessary --->
		<cfset promptToEmailToSubscribers = true>
			
		<!--- Error checking --->
		<!--- Get the post ( getPostByPostId(postId, showPendingPosts, showRemovedPosts) ) --->
		<cfset getPost = application.blog.posts.getPostByPostId(arguments.postId,true,false)>
		<!--- A deleted post isn't there, and is never emailed (2026-12-02). --->
		<cfif not arrayLen(getPost)>
			<cfreturn false>
		</cfif>

		<!--- Pages are never emailed to subscribers, only blog posts (2026-10-09) - see sendPostEmailToSubscribers. --->
		<cfif not postIsBlogPost(arguments.postId)>
			<cfset promptToEmailToSubscribers = false>
		</cfif>

		<!--- Is the post released? --->
		<cfif not getPost[1]["Released"]>
			<cfset promptToEmailToSubscribers = false>
		</cfif>

		<!--- Was this already mailed? --->
		<cfif getPost[1]["Mailed"]>
			<cfset promptToEmailToSubscribers = false>
		</cfif>

		<!--- Is posted less than now? --->
		<cfif dateCompare(getPost[1]["DatePosted"], application.blog.blogNow()) is 1>
			<cfset promptToEmailToSubscribers = false>
		</cfif>
			
		<!--- Return it --->
		<cfreturn promptToEmailToSubscribers>
			
	</cffunction>
			
	<cffunction name="sendPostEmailToSubscribers" access="public" returnFormat="json" output="false"
			hint="Sends a new post to the blog subscribers">
		<cfargument name="postId" type="string" required="true">
		<cfargument name="byPassErrors" type="boolean" required="false" default="false">
		<cfargument name="individualEmailAddress" type="string" required="false" default="" hint="Used to send the post to an individual email address. This is optional and designed for future use">
			
		<cfparam name="local.error" default="false">
		<cfparam name="local.errorMessage" default="">
			
		<cfset response = {} />
			
		<!--- Error checking --->
		<!--- Get the post ( getPostByPostId(postId, showPendingPosts, showRemovedPosts) )--->
		<cfset getPost = application.blog.posts.getPostByPostId(arguments.postId,true,false)>

		<!--- Is the post released? --->
		<cfif not getPost[1]["Released"]>
			<cfset error = true>
			<cfset response[ "notReleased" ] = true />
		</cfif>

		<!--- Was this already mailed? --->
		<cfif getPost[1]["Mailed"]>
			<cfset error = true>
			<cfset response[ "aldreadyMailed" ] = true />
		</cfif>

		<!--- Is posted less than now? --->
		<cfif dateCompare(getPost[1]["DatePosted"], application.blog.blogNow()) is 1>
			<cfset error = true>
			<cfset response[ "futurePost" ] = true />
		</cfif>
			
		<!--- Pages are never emailed, only blog posts - and unlike the checks above, byPassErrors does not skip this one
		(2026-10-09). The scheduled-release path (releaseFuturePosts) always passes byPassErrors=true, so a page scheduled
		for a later date was emailed to every subscriber the moment it went live. --->
		<cfif not postIsBlogPost(arguments.postId)>
			<cfset response[ "notBlogPost" ] = true />
			<cfreturn serializeJson(response)>
		</cfif>

		<!--- Send the email if there are no errors. The byPassErrors can be used to send the email anyway if the post has been revised and should be sent again. --->

		<cfif arguments.byPassErrors or not error>

			<!--- Blog title --->
			<cfset blogTitle = variables.utils.htmlToPlainText(application.BlogDbObj.getBlogTitle())>

			<!--- Get our subscribers. This will return the subscriber email addresses. --->
			<cfinvoke component="#application.blog.comments#" method="getSubscriber" returnVariable="getSubscribers">
				<!--- Confirmed subscribers only (2026-12-02, owner): an address that never confirmed never agreed to the email, and bots never confirm. --->
				<cfinvokeargument name="verifiedOnly" value="true">
			</cfinvoke>
			<!--- A members-only post (2026-11-19, owner) goes only to subscribers who can read it: their email address belongs to an active
			member. Everyone else gets nothing, not a teaser. --->
			<cfif len(trim(getPost[1]["ReadAccess"] ?: ""))>
				<cfset local.postGroupIds = structKeyExists(application, "memberGroups") ? application.memberGroups.groupIdsFromAccess(getPost[1]["ReadAccess"]) : "">
				<cfif len(local.postGroupIds)>
					<!--- Members in a group (step 3): only the members in those groups now. --->
					<cfset local.memberEmails = application.memberGroups.getMemberEmailsInGroups(local.postGroupIds)>
				<cfelseif trim(getPost[1]["ReadAccess"]) eq "members">
					<cfset local.memberEmails = structKeyExists(application, "members") ? application.members.getActiveMemberEmails() : {}>
				<cfelse>
					<!--- A value this version doesn't know (or a group that's gone): nobody, never everyone. --->
					<cfset local.memberEmails = {}>
				</cfif>
				<cfset getSubscribers = arrayFilter(getSubscribers, function (subscriber) { return structKeyExists(memberEmails, lCase(trim(subscriber["SubscriberEmail"] ?: ""))); })>
				<cfset response[ "membersOnly" ] = true />
			</cfif>

			<cfif len(arguments.individualEmailAddress)>
				<!--- That subscriber's own token, for their unsubscribe link (2026-11-19). --->
				<cfset local.individualToken = "">
				<cfloop array="#getSubscribers#" index="local.oneSubscriber">
					<cfif compareNoCase(trim(local.oneSubscriber['SubscriberEmail'] ?: ''), trim(arguments.individualEmailAddress)) eq 0>
						<cfset local.individualToken = local.oneSubscriber['SubscriberToken']>
						<cfbreak>
					</cfif>
				</cfloop>
				<!--- Get the subscriber detail  --->
				<!--- Render the email --->
				<cfinvoke component="#RendererObj#" method="renderPostEmailToSubscribers" returnvariable="emailBody">
					<cfinvokeargument name="postId" value="#arguments.postId#">
					<cfinvokeargument name="email" value="#arguments.individualEmailAddress#">
					<!--- That subscriber's own token (2026-11-19): it was the first subscriber's, so the unsubscribe link in the email was theirs. --->
					<cfinvokeargument name="token" value="#local.individualToken#">
				</cfinvoke>

				<!--- Email it --->
				<cfset utils.mail(
					to=arguments.individualEmailAddress,
					subject="#blogTitle# / #getPost[1]['Title']#",
					body=emailBody)>
					
			<cfelseif not variables.blog.isProductionSite()>
				<!--- A development site (Is Production unchecked, 2026-11-18) may have a copy of the live blog's subscribers, so the
				post goes only to the blog's own email address, marked as a test. --->
				<cfif isValid("email", application.BlogDbObj.getBlogEmail() ?: "")>
					<cfinvoke component="#RendererObj#" method="renderPostEmailToSubscribers" returnvariable="emailBody">
						<cfinvokeargument name="postId" value="#arguments.postId#">
						<cfinvokeargument name="email" value="#application.BlogDbObj.getBlogEmail()#">
						<cfinvokeargument name="token" value="">
					</cfinvoke>
					<cfset utils.mail(
						to=application.BlogDbObj.getBlogEmail(),
						subject="[Development site, not sent to subscribers] #blogTitle# / #getPost[1]['Title']#",
						body=emailBody)>
				</cfif>
				<cfset response[ "developmentSite" ] = true />
				<cfset getSubscribers = []>
			<cfelse><!---<cfif len(individualEmailAddress)>--->
				<!--- Each subscriber on their own (2026-12-02): one address cfmail couldn't take stopped the whole send, so everyone after it
				got nothing and the post was never marked as mailed. An address that isn't one is skipped; a failure is already in the
				Email Log (utils.mail), and the rest still get the post. --->
				<cfset local.sentCount = 0>
				<cfset local.failedCount = 0>
				<cfloop from="1" to="#arrayLen(getSubscribers)#" index="i">
					<cfset local.subscriberEmail = trim(getSubscribers[i]['SubscriberEmail'] ?: '')>
					<cfif not isValid("email", local.subscriberEmail)>
						<cfset local.failedCount++>
						<cfcontinue>
					</cfif>
					<cftry>
						<!--- Render the email --->
						<cfinvoke component="#RendererObj#" method="renderPostEmailToSubscribers" returnvariable="emailBody">
							<cfinvokeargument name="postId" value="#arguments.postId#">
							<cfinvokeargument name="email" value="#local.subscriberEmail#">
							<!--- Each subscriber's own token (2026-11-19): it was the first subscriber's for everyone, so every unsubscribe link in the email unsubscribed that one person. --->
							<cfinvokeargument name="token" value="#getSubscribers[i]['SubscriberToken']#">
						</cfinvoke>

						<!--- Email it --->
						<cfset utils.mail(
							to=local.subscriberEmail,
							subject="#blogTitle# / #getPost[1]['Title']#",
							body=emailBody)>
						<cfset local.sentCount++>
						<cfcatch type="any">
							<cfset local.failedCount++>
						</cfcatch>
					</cftry>
				</cfloop><!---<cfloop from="1" to="#arrayLen(subscribers)#" index="i">--->
				<cfset response[ "sentCount" ] = local.sentCount />
				<cfset response[ "failedCount" ] = local.failedCount />
			</cfif><!---<cfif len(individualEmailAddress)>--->

			<!--- Indicate that the post was mailed. --->
			<cfquery name="Data" dbtype="hql">
				UPDATE Post
				SET Mailed = <cfqueryparam value="1" cfsqltype="bit">
				WHERE PostId = <cfqueryparam value="#arguments.postId#" cfsqltype="integer" maxlength="35">
			</cfquery>
				
			<cfset response[ "sentEmail" ] = true />
			<!--- Admin notifications (2026-11-16, owner): the post went out to the subscribers (not a copy to one address). --->
			<cfif not len(arguments.individualEmailAddress) and variables.blog.isProductionSite()>
				<cfset variables.blog.visitors.adminActivity({ "kind": "postEmail", "postTitle": getPost[1]["Title"], "count": structKeyExists(local, "sentCount") ? local.sentCount : arrayLen(getSubscribers) }, true)>
			</cfif>
				
		</cfif><!---<cfif arguments.byPassErrors or not error>--->
				
		<!--- Return the response --->
		<cfreturn serializeJson(response)>
			
	</cffunction>

	<cffunction name="savePostHeroGradient" access="public" returnType="boolean" output="false"
			hint="Updates the Hero Gradient (+ optional overlay text/color/font) fields on a Post - used by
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
			aren't run through that cache layer anywhere else in this file.">
		<cfargument name="postId" type="numeric" required="true">
		<cfargument name="heroGradient" type="string" required="true">
		<cfargument name="heroOverlayText" type="string" required="false" default="">
		<cfargument name="heroOverlayTextColor" type="string" required="false" default="">
		<cfargument name="heroOverlayFont" type="string" required="false" default="">
		<cfargument name="heroOverlayFontSize" type="string" required="false" default="">
		<!--- 11-03: the Hero text window owns the heading now; the gradient and animation editors no longer send it, so keep it. --->
		<cfargument name="keepHeroText" type="boolean" required="false" default="false">
		<cfset var post = entityLoadByPK("Post", arguments.postId)>
		<cftransaction>
			<!--- Last hero wins (applyLastHeroWins): a gradient takes the place of every other hero. An empty gradient only takes the
			gradient off. --->
			<cfif len(trim(arguments.heroGradient))><cfset applyLastHeroWins(post, "gradient")></cfif>
			<cfset post.setHeroGradient(arguments.heroGradient)>
			<cfif not arguments.keepHeroText>
				<cfset post.setHeroOverlayText(arguments.heroOverlayText)>
				<cfset post.setHeroOverlayTextColor(arguments.heroOverlayTextColor)>
				<cfset post.setHeroOverlayFont(arguments.heroOverlayFont)>
				<cfset post.setHeroOverlayFontSize(arguments.heroOverlayFontSize)>
			</cfif>
			<cfset EntitySave(post)>
		</cftransaction>
		<cfreturn true>
	</cffunction>

	<cffunction name="savePostHeroAnimation" access="public" returnType="boolean" output="false"
			hint="Updates the Hero animation effect (+ its JSON options, + optional overlay text/color/font) fields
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
			renamed from savePostHeroVanta/vantaEffect/vantaOptions while still dev-only/unmigrated.">
		<cfargument name="postId" type="numeric" required="true">
		<cfargument name="animationEffect" type="string" required="true">
		<cfargument name="animationOptions" type="string" required="false" default="">
		<cfargument name="heroOverlayText" type="string" required="false" default="">
		<cfargument name="heroOverlayTextColor" type="string" required="false" default="">
		<cfargument name="heroOverlayFont" type="string" required="false" default="">
		<cfargument name="heroOverlayFontSize" type="string" required="false" default="">
		<!--- 11-03: the Hero text window owns the heading now; the gradient and animation editors no longer send it, so keep it. --->
		<cfargument name="keepHeroText" type="boolean" required="false" default="false">
		<cfset var post = entityLoadByPK("Post", arguments.postId)>
		<cftransaction>
			<!--- Last hero wins (applyLastHeroWins): an animation takes the place of every other hero. An empty one only takes the
			animation off. --->
			<cfif len(trim(arguments.animationEffect))><cfset applyLastHeroWins(post, "animation")></cfif>
			<cfif not arguments.keepHeroText>
				<cfset post.setHeroOverlayText(arguments.heroOverlayText)>
				<cfset post.setHeroOverlayTextColor(arguments.heroOverlayTextColor)>
				<cfset post.setHeroOverlayFont(arguments.heroOverlayFont)>
				<cfset post.setHeroOverlayFontSize(arguments.heroOverlayFontSize)>
			</cfif>
			<cfset post.setHeroAnimationEffect(arguments.animationEffect)>
			<cfset post.setHeroAnimationOptions(arguments.animationOptions)>
			<cfset EntitySave(post)>
		</cftransaction>
		<cfreturn true>
	</cffunction>

	<cffunction name="savePostHeroStyle" access="public" returnType="void" output="false"
			hint="A post's hero style (2026-10-24, owner: the style is the whole hero's, not only its text, so it is chosen in the Hero editor): classic, held, band or magazine, or empty for the blog's choice (Blog Options). Checked by the caller (ProxyController.cfc savePostHeroStyle). Updates Post.Date (dateModified) and clears the post's cached page.">
		<cfargument name="postId" type="numeric" required="true">
		<cfargument name="heroStyle" type="string" required="true">
		<cfset var post = entityLoadByPK("Post", arguments.postId)>
		<cfif isNull(post)>
			<cfthrow type="GalaxieBlog.HeroText" message="This post no longer exists.">
		</cfif>
		<cftransaction>
			<cfset post.setHeroStyle(arguments.heroStyle)>
			<cfset post.setDate(variables.blog.blogNow())>
			<cfset entitySave(post)>
		</cftransaction>
		<cftry>
			<cfset variables.blog.flushGalaxieCache(type = "post", postId = arguments.postId)>
			<cfcatch type="any"><!--- A cache that can't be cleared now is rebuilt when it expires; it mustn't fail the save. ---></cfcatch>
		</cftry>
	</cffunction>

	<cffunction name="savePostHeroTextMotion" access="public" returnType="void" output="false"
			hint="How a post's hero heading moves in a scene style (5.03, 11-06, owner), from the Hero style window: slideIn, words, letters or still, or empty to rise and fade as the page scrolls. Checked by the caller (ProxyController.cfc savePostHeroTextMotion). Updates Post.Date (dateModified) and clears the post's cached page.">
		<cfargument name="postId" type="numeric" required="true">
		<cfargument name="textMotion" type="string" required="true">
		<cfset var post = entityLoadByPK("Post", arguments.postId)>
		<cfif isNull(post)>
			<cfthrow type="GalaxieBlog.HeroText" message="This post no longer exists.">
		</cfif>
		<cftransaction>
			<cfset post.setHeroTextMotion(arguments.textMotion)>
			<cfset post.setDate(variables.blog.blogNow())>
			<cfset entitySave(post)>
		</cftransaction>
		<cftry>
			<cfset variables.blog.flushGalaxieCache(type = "post", postId = arguments.postId)>
			<cfcatch type="any"><!--- A cache that can't be cleared now is rebuilt when it expires; it mustn't fail the save. ---></cfcatch>
		</cftry>
	</cffunction>

	<cffunction name="savePostHeroText" access="public" returnType="void" output="false"
			hint="The text over a post's image, gradient or animated hero, from the Hero text window (109, 2026-10-19, Galaxie 5):
			the heading and second line, colour, font (a font NAME), heading size and phone size (px digits), and a shadow
			(none, soft, strong or glow) with its color, a glow (colour, opacity, softness), and the hero's style only when heroText has heroStyle (it is chosen in the Hero editor since 2026-10-24). Leaves the hero itself as it is. The values are checked by the caller
			(ProxyController.cfc savePostHeroText). Updates Post.Date (dateModified) and clears the post's cached page.">
		<cfargument name="postId" type="numeric" required="true">
		<cfargument name="heroText" type="struct" required="true">
		<cfset var post = entityLoadByPK("Post", arguments.postId)>
		<cfif isNull(post)>
			<cfthrow type="GalaxieBlog.HeroText" message="This post no longer exists.">
		</cfif>
		<cftransaction>
			<cfset post.setHeroOverlayText(arguments.heroText.heading)>
			<cfset post.setHeroOverlaySubText(arguments.heroText.subText)>
			<cfset post.setHeroOverlayTextColor(arguments.heroText.colour)>
			<cfset post.setHeroOverlayFont(arguments.heroText.font)>
			<cfset post.setHeroOverlayFontSize(arguments.heroText.size)>
			<cfset post.setHeroOverlayFontSizePhone(arguments.heroText.sizePhone)>
			<cfset post.setHeroOverlayShadow(arguments.heroText.shadow)>
			<cfset post.setHeroOverlayShadowColor(arguments.heroText.shadowColour)>
			<cfset post.setHeroOverlayGlowColor(arguments.heroText.glowColour)>
			<cfset post.setHeroOverlayGlowOpacity(arguments.heroText.glowOpacity)>
			<cfset post.setHeroOverlayGlowSoftness(arguments.heroText.glowSoftness)>
			<!--- The style is chosen in the Hero editor now (2026-10-24, savePostHeroStyle); only set here when given. --->
			<cfif structKeyExists(arguments.heroText, "heroStyle")><cfset post.setHeroStyle(arguments.heroText.heroStyle)></cfif>
			<cfset post.setDate(variables.blog.blogNow())>
			<cfset entitySave(post)>
		</cftransaction>
		<cftry>
			<cfset variables.blog.flushGalaxieCache(type = "post", postId = arguments.postId)>
			<cfcatch type="any"><!--- A cache that can't be cleared now is rebuilt when it expires; it mustn't fail the save. ---></cfcatch>
		</cftry>
	</cffunction>

	<cffunction name="savePostHeroCoverImage" access="public" returnType="boolean" output="false"
			hint="Updates a Post's HeroCoverImageUrl - the static uploaded photo used for cards/listings and
			social-media share images when the post has no real Image/Video/Map/Carousel enclosure (see
			Post.cfc's own comment on this column). Called from ProxyController.cfc's uploadImage() the moment
			the upload itself completes - 2026-10-01. Unlike savePostHeroGradient/savePostHeroAnimation, this never
			touches EnclosureMedia/Map/Carousel or HeroGradient/HeroAnimationEffect - the cover image is orthogonal
			to whichever hero type is active, not mutually exclusive with any of them.">
		<cfargument name="postId" type="numeric" required="true">
		<cfargument name="heroCoverImageUrl" type="string" required="true">
		<cfset var post = entityLoadByPK("Post", arguments.postId)>
		<cftransaction>
			<cfset post.setHeroCoverImageUrl(arguments.heroCoverImageUrl)>
			<cfset EntitySave(post)>
		</cftransaction>
		<cfreturn true>
	</cffunction>

	<cffunction name="saveBlogOptionAnimation" access="public" returnType="boolean" output="false"
			hint="Updates the site-wide default animation effect (+ its JSON options) on BlogOption - used by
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
			vantaEffect/vantaOptions/setVantaEffect/setVantaOptions while still dev-only/unmigrated.">
		<cfargument name="blogOptionId" type="numeric" required="true">
		<cfargument name="animationEffect" type="string" required="true">
		<cfargument name="animationOptions" type="string" required="false" default="">
		<cfset var optionObj = entityLoadByPK("BlogOption", arguments.blogOptionId)>
		<cftransaction>
			<cfset optionObj.setAnimationEffect(arguments.animationEffect)>
			<cfset optionObj.setAnimationOptions(arguments.animationOptions)>
			<cfset optionObj.setDate(variables.blog.blogNow())>
			<cfset EntitySave(optionObj)>
		</cftransaction>
		<cfset application.BlogOptionDbObj = EntityLoadByPk("BlogOption", arguments.blogOptionId)>
		<cfset variables.blog.flushGalaxieCacheFiles(application.baseUrl & '/cache/cards', '')>
		<cfset variables.blog.flushGalaxieCacheFiles(application.baseUrl & '/cache/posts', '')>
		<cfreturn true>
	</cffunction>
			
	<!---******************************************************************************************************** 
		Posts (an entry is a post)
	*********************************************************************************************************--->
			
	<cffunction name="postExists" access="public" returnType="boolean" output="false"
			hint="Returns true or false if an entry exists.">
		<cfargument name="id" type="numeric" required="true">
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var postFound = "">
			
		<cfset var Data = []>

		<cfif not structKeyExists(variables, "existsCache")>
			<cfset variables.existsCache = structNew() />
		</cfif>

		<cfif structKeyExists(variables.existsCache, arguments.id)>
			<cfreturn variables.existsCache[arguments.id]>
		</cfif>
			
		<cfquery name="Data" dbtype="hql">
			SELECT 
				new Map (PostId as PostId)
			FROM Post
			WHERE BlogRef = #application.BlogDbObj.getBlogId()#
				AND PostId = <cfqueryparam value="#arguments.id#" cfsqltype="cf_sql_varchar" maxlength="35">
		</cfquery>
			
		<cfif arrayLen(Data)>
			<cfset postFound = true>
		<cfelse>
			<cfset postFound = false>
		</cfif>

		<!--- I'm not sure what this really does, but I'll leave it and set it like Raymond did. --->
		<cfset variables.existsCache[arguments.id] = postFound>
			
		<!--- Return it. --->
		<cfreturn postFound>

	</cffunction>
			
	<cffunction name="pageExists" access="public" returnType="boolean" output="false"
			hint="Queries the Post table using the posId or alias and returns true or false if a page exists. Used in the parses.cfm tag to distinguish between a category and a page. Both categories and pages will only have one value in the URL, the category alias, or the post alias">
		<cfargument name="postId" type="string" required="false" default="">
		<cfargument name="postAlias" type="string" required="false" default="">
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var postFound = "">
			
		<cfset var Data = []>
			
		<cfquery name="Data" dbtype="hql">
			SELECT 
				new Map (PostId as PostId)
			FROM Post
			WHERE BlogRef = #application.BlogDbObj.getBlogId()#
			AND IsPage = 1
			<cfif len(arguments.postId)>
				AND PostId = <cfqueryparam value="#arguments.postId#" cfsqltype="cf_sql_integer">
			</cfif>
			<cfif len(arguments.postAlias)>
				AND PostAlias = <cfqueryparam value="#arguments.postAlias#" cfsqltype="cf_sql_varchar">
			</cfif>
		</cfquery>
			
		<cfif arrayLen(Data)>
			<cfset postFound = true>
		<cfelse>
			<cfset postFound = false>
		</cfif>
			
		<!--- Return it. --->
		<cfreturn postFound>

	</cffunction>
			
	<!---******************************************************************************************************** 
		Determine if post is a blog post or a page
	*********************************************************************************************************--->
			
	<cffunction name="postIsPage" access="public" returnType="boolean" output="false"
			hint="Returns true or false.">
		<cfargument name="id" type="numeric" required="true">
			
		<cfset var Data = []>
			
		<cfquery name="Data" dbtype="hql">
			SELECT 
				new Map (IsPage as IsPage)
			FROM Post
			WHERE BlogRef = #application.BlogDbObj.getBlogId()#
				AND PostId = <cfqueryparam value="#arguments.id#" cfsqltype="cf_sql_varchar" maxlength="35">
		</cfquery>
			
		<cfdump var="#Data#">
			
		<cfif arrayLen(Data)>
			<cfset isPage = Data[1]["IsPage"]>
		<cfelse>
			<cfset isPage = false>
		</cfif>
			
		<!--- Return it. --->
		<cfreturn isPage>

	</cffunction>
			
	<cffunction name="postIsBlogPost" access="public" returnType="boolean" output="false"
			hint="Returns true or false.">
		<cfargument name="id" type="numeric" required="true">
			
		<cfset var Data = []>
			
		<cfquery name="Data" dbtype="hql">
			SELECT 
				new Map (IsBlogPost as IsBlogPost)
			FROM Post
			WHERE BlogRef = #application.BlogDbObj.getBlogId()#
				AND PostId = <cfqueryparam value="#arguments.id#" cfsqltype="cf_sql_varchar" maxlength="35">
		</cfquery>
			
		<cfif arrayLen(Data)>
			<cfset isBlogPost = Data[1]["IsBlogPost"]>
		<cfelse>
			<cfset isBlogPost = false>
		</cfif>
			
		<!--- Return it. --->
		<cfreturn isBlogPost>

	</cffunction>
			
	<!--- **********************************************************************************************
		Get the posts that match the variables that were sent in.
	*************************************************************************************************--->
			
	<cffunction name="getPostsTitleAndId" access="public" returnType="array" output="false"
			hint="This only gets the PostId and Title and is used for the widgets that only need a tiny subset of the post data">
		<cfargument name="released" type="boolean" required="false" default="true" hint="If true, only displays posts that have been released.">
			
		<cfset var Data = []>

		<!--- Note: the original BlogCfc logic used date add functions on the sql column to get the proper date with the server offset values. I am performing operations on the where clause value. --->
		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				Post.PostId as PostId,
				Post.Title as Title)
			FROM Post as Post 
			WHERE 0=0
			AND Post.Remove = <cfqueryparam value="0" cfsqltype="cf_sql_bit">
		<cfif arguments.released eq true>
			AND Post.Released = <cfqueryparam value="1" cfsqltype="bit">
		</cfif>
			AND Post.BlogRef = #application.BlogDbObj.getBlogId()#
			ORDER BY 
				Post.DatePosted DESC, 
				Post.Title ASC
		</cfquery>	
						
		<!--- Return the data. --->
		<cfreturn Data><!---Debugging (change the return type when testing) --->

	</cffunction>
			
	<cffunction name="getPostAlias" access="public" returnType="string" output="false"
			hint="Gets a post alias. Used to validate that an alias is unique">
		<cfargument name="postAlias" type="string" required="true">
		
		<!--- Get the alias. --->
		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				PostAlias as PostAlias
			)
			FROM Post
			WHERE 
				PostAlias = <cfqueryparam value="#arguments.postAlias#" cfsqltype="cf_sql_varchar">
				AND Remove = <cfqueryparam value="0" cfsqltype="cf_sql_bit">
				AND BlogRef = #application.BlogDbObj.getBlogId()#
		</cfquery>
			
		<cfif arrayLen(Data)>
			<cfreturn Data[1]["PostAlias"]>
		<cfelse>
			<cfreturn ''>
		</cfif>
		
	</cffunction>
				
	<cffunction name="getPostTitle" access="public" returnType="string" output="false"
			hint="Gets a post title. Used to validate that a title is unique">
		<cfargument name="postTitle" type="string" required="true">
		
		<!--- Get the alias. --->
		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				Title as Title
			)
			FROM Post
			WHERE 
				Title = <cfqueryparam value="#arguments.postTitle#" cfsqltype="cf_sql_varchar">
				AND Remove = <cfqueryparam value="0" cfsqltype="cf_sql_bit">
				AND BlogRef = #application.BlogDbObj.getBlogId()#
		</cfquery>
		
		<cfif arrayLen(Data)>
			<cfreturn Data[1]["Title"]>
		<cfelse>
			<cfreturn ''>
		</cfif>
			
	</cffunction>
				
	<cffunction name="getPostByTitle" access="public" returnType="array" output="false"
			hint="Gets the post details by the title. Determines whether the post is unique">
		<cfargument name="postTitle" type="string" required="true">
		
		<!--- Get the alias. --->
		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				PostId as PostId,
				Title as Title,
				PostAlias as PostAlias
			)
			FROM Post
			WHERE 
				Title = <cfqueryparam value="#arguments.postTitle#" cfsqltype="cf_sql_varchar">
				AND Remove = <cfqueryparam value="0" cfsqltype="cf_sql_bit">
				AND BlogRef = #application.BlogDbObj.getBlogId()#
		</cfquery>
			
		<cfreturn Data>
			
	</cffunction>
			
	<cffunction name="getPostRedirect" access="public" returnType="array" output="false"
			hint="Gets a post redirect, if it exists">
		<cfargument name="postAlias" type="string" required="true">
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var Data = "">
		
		<!--- Get the alias. --->
		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				Post.RedirectUrl as RedirectUrl,
				Post.RedirectType as RedirectType
			)
			FROM Post as Post
			WHERE 
				PostAlias = <cfqueryparam value="#arguments.postAlias#" cfsqltype="cf_sql_varchar">
		</cfquery>
		
		<!--- Return it --->
		<cfreturn Data>
			
	</cffunction>
			
	<cffunction name="getPostList" access="public" returnType="string" output="false" 
			hint="Returns a list of post id's or names depending upon the listType argument. This list is unfiltered other than the filtering out posts that were deleted or removed.">
		<cfargument name="listType" type="string" required="true" hint="Either postIdList, postTitleList, or postAliasList">
			
		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				PostId as PostId,
				Title as Title, 
				PostAlias as PostAlias
			)
			FROM Post
			WHERE 
				Remove = <cfqueryparam value="0" cfsqltype="cf_sql_bit">
				AND BlogRef = #application.BlogDbObj.getBlogId()#
		</cfquery>
		
		<cfif arguments.listType eq 'postIdList'>
			<cfparam name="local.postIdList" default="">
			<cfif arrayLen(Data)>
				<!--- Loop through the array --->
				<cfloop from="1" to="#arrayLen(Data)#" index="i">
					<cfif i lt arrayLen(Data)>
						<cfset postIdList = postIdList & Data[i]["PostId"] & ",">
					<cfelse>
						<cfset postIdList = postIdList & Data[i]["PostId"]>
					</cfif>
				</cfloop>
			</cfif> 
			<!--- Return the list of id's --->
			<cfreturn postIdList>
				
		<cfelseif listType eq 'postTitleList'>
			<cfparam name="local.postTitleList" default="">
			<cfif arrayLen(Data)>
				<!--- Loop through the array --->
				<cfloop from="1" to="#arrayLen(Data)#" index="i">
					<cfif i lt arrayLen(Data)>
						<cfset postTitleList = postTitleList & Data[i]["Title"] & ",">
					<cfelse>
						<cfset postTitleList = postTitleList & Data[i]["Title"]>
					</cfif>
				</cfloop>
			</cfif> 
			<!--- Return the list of titles --->
			<cfreturn postTitleList>
				
		<cfelseif arguments.listType eq 'postAliasList'>
			<cfparam name="local.postAliasList" default="">
			<cfif arrayLen(Data)>
				<!--- Loop through the array --->
				<cfloop from="1" to="#arrayLen(Data)#" index="i">
					<cfif i lt arrayLen(Data)>
						<cfset postAliasList = postAliasList & Data[i]["PostAlias"] & ",">
					<cfelse>
						<cfset postAliasList = postAliasList & Data[i]["PostAlias"]>
					</cfif>
				</cfloop>
			</cfif> 
			<!--- Return the list of aliases --->
			<cfreturn postAliasList>
		</cfif>
						
	</cffunction>
					
	<cffunction name="getPostByPostUuid" access="public" returnType="array" output="false"
			hint="Gets the post details by the post UUID. Used to get the postId when importing data from previous versions of BlogCfc">
		<cfargument name="postUuid" type="string" required="true">
		
		<!--- Get the alias. --->
		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				PostId as PostId,
				Title as Title,
				PostAlias as PostAlias
			)
			FROM Post
			WHERE 
				PostUuid = <cfqueryparam value="#arguments.postUuid#" cfsqltype="cf_sql_varchar">
				AND Remove = <cfqueryparam value="0" cfsqltype="cf_sql_bit">
				AND BlogRef = #application.BlogDbObj.getBlogId()#
		</cfquery>
			
		<cfreturn Data>
			
	</cffunction>
			
	<cffunction name="getPostUrlByPostId" access="public" returnType="string" output="false"
			hint="The post URL is created dynamically. Use this function to get the postUrl by a given Post.PostId">
		<cfargument name="postId" required="yes">
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var postUrl = "">
		
		<!--- If the application.serverRewriteRuleInPlace variable has been set to true, we need to eliminate 'index.cfm' from the blog post link. --->
		<cfif application.serverRewriteRuleInPlace>
			<cfset postUrl = replaceNoCase(application.blog.makeLink(arguments.postId), '/index.cfm', '')>
		<cfelse>
			<cfset postUrl = application.blog.makeLink(arguments.postId)>
		</cfif>
		
		<cfreturn postUrl>
			
	</cffunction>
			
	<cffunction name="getPostByPostId" access="public" returntype="any" output="false"
			hint="Helper function for the getPost method. The getPost method expects a structure, so here we will take a postId and turn it into a structure that will be passed to the get post method that will allow us to use a single postId. Typically invoked with ( getPostByPostId(postId, showPendingPosts, showRemovedPosts) )">	
		<cfargument name="postId" type="numeric" required="true">
		<cfargument name="showPendingPosts" type="boolean" required="false" default="false">
		<cfargument name="showRemovedPosts" type="boolean" required="false" default="false">
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var getPost = "">
		<cfset var params = "">
		
		<!--- Create our parameters struct --->
		<cfset params = structNew()>
		<!--- Stuff the postId into the new struct. --->
		<cfset params.byEntry = val(arguments.postId)>
		<!--- Original code:
		Invoke the getPost method sending in the new struct ((getPost(params, showPendingPosts, showRemovedPosts, showJsonLd, showPromoteAtTopOfQuery))). 
		<cfset getPost = application.blog.posts.getPost(params,showPendingPosts,showRemovedPosts,true,false)>
		--->
		<cfinvoke component="#application.blog.posts#" method="getPost" returnvariable="getPost">
			<cfinvokeargument name="params" value="#params#">
			<!--- Only show blog posts --->
			<cfinvokeargument name="showPages" value="true">
			<cfinvokeargument name="showBlogPosts" value="true">
			<cfinvokeargument name="showPendingPosts" value="#arguments.showPendingPosts#">
			<cfinvokeargument name="showRemovedPosts" value="#arguments.showRemovedPosts#">
			<cfinvokeargument name="showJsonLd" value="true">
			<cfinvokeargument name="showPromoteAtTopOfQuery" value="false">
		</cfinvoke>
			
		<!--- Return it. --->
		<cfreturn getPost>

	</cffunction>

	<cffunction name="getDatePosted" access="public" returnType="date" output="false"
		hint="Returns the date/time the post was posted">
		<cfargument name="postId" type="numeric" required="true" hint="Supply the postId.">
		
		<cfset var Data = "[]" />
			
		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				Post.DatePosted as DatePosted
			)
			FROM Post as Post 
			WHERE 0=0
				AND Post.Remove = <cfqueryparam value="0" cfsqltype="cf_sql_bit">
				AND Post.PostId = <cfqueryparam cfsqltype="cf_sql_integer" value="#arguments.postId#">
		</cfquery>
    	
		<cfreturn Data[1]["DatePosted"]>
	</cffunction>
			
	<cffunction name="getTotalPostCount" access="public" returntype="numeric" output="false"
		hint="Returns the total number of posts in the blog minus any posts that have been removed.">

		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				count(Post.PostId) as PostCount
			)
			FROM Post as Post 
			WHERE Post.Released = <cfqueryparam cfsqltype="cf_sql_bit" value="1">
			AND Post.Remove = <cfqueryparam value="0" cfsqltype="cf_sql_bit">
			</cfquery>
		<cfreturn Data[1]["PostCount"]>

	</cffunction>
	
	<!--- Used with the recent posts pod --->
	<cffunction name="getRecentPosts" access="public" returntype="array" output="false"
		hint="Returns the last 5 posts.">
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var Data = "">
		
		<!--- The author too (2026-11-07, owner: the Recent Posts pod shows who wrote each post and when). coalesce: a column that is
		NULL on every row is left out of the map on one engine and not the other (DisplayName is often never set). --->
		<cfquery name="Data" dbtype="hql" ormoptions="#{maxresults=5}#">		
			SELECT new Map (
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
			WHERE Post.Released = <cfqueryparam value="1" cfsqltype="cf_sql_bit">
			AND Post.Remove = <cfqueryparam value="0" cfsqltype="cf_sql_bit">
			AND (Post.IsPage = <cfqueryparam value="0" cfsqltype="cf_sql_bit"> OR Post.IsPage IS NULL)
			ORDER BY Post.DatePosted DESC
		</cfquery>

		<cfreturn Data>

	</cffunction>

	<!--- Used with the pages pod --->
	<cffunction name="getPages" access="public" returntype="array" output="false"
		hint="Returns the pages from the post table">
		<cfargument name="type" type="string" required="false" default="active" hint="Get 'active' pages, or 'all'">
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var Data = "">
		
		<cfquery name="Data" dbtype="hql">		
			SELECT DISTINCT new Map (
				Post.PostId as PostId,
				Post.PostUuid as PostUuid,
				Post.PostAlias as PostAlias,
				Post.Title as Title,
				Post.DatePosted as DatePosted)
			FROM Post as Post 
			WHERE Post.IsPage = <cfqueryparam value="1" cfsqltype="cf_sql_bit">
			<cfif arguments.type eq 'active'>
			AND Post.Released = <cfqueryparam value="1" cfsqltype="cf_sql_bit">
			</cfif>
			AND Post.Remove = <cfqueryparam value="0" cfsqltype="cf_sql_bit">
			ORDER BY Post.Title ASC
		</cfquery>
		
		<cfreturn Data>
			
	</cffunction>
			
	<cffunction name="getRelatedPosts" access="public" returntype="array" output="false" 
			hint="returns related posts for a specific blog post.">
	    <cfargument name="postId" type="numeric" required="true" />
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var Data = "">
		<cfset var getBackwardRelatedPost = "">
		<cfset var getRelatedPost = "">
		<cfset var i = "">
		<cfset var relatedPosts = "">
	
		<!--- Initialize our data object.--->
		<cfset Data = [] />
		
		<!--- Note: ColdFusion ORM (Hibernate) does not support unions at this time so we will have to break out this query into individual parts. BlogThis under UNION --->
		<!--- Create an empty list to store the postId --->
		<cfset relatedPosts="">

		<!--- Get the related post. This will get the RelatedPostRef by the PostRef --->
		<cfquery name="getRelatedPost" dbtype="hql">
			SELECT DISTINCT new Map (
				RelatedPost.PostId as PostId
			)
			FROM Post as Post 
			JOIN Post.RelatedPosts as RelatedPost	
			WHERE Post.PostId = <cfqueryparam value="#postId#" cfsqltype="cf_sql_integer" maxlength="35" />
			<cfif not application.Udf.isLoggedIn()>
				AND Post.Released = <cfqueryparam value="1" cfsqltype="cf_sql_bit">
			</cfif>
			<!--- Do not include removed posts --->
			AND Post.Remove = <cfqueryparam value="0" cfsqltype="cf_sql_bit">
			AND Post.BlogRef = #application.BlogDbObj.getBlogId()#
		</cfquery>
		<!---<cfdump var="#getRelatedPost#">--->

		<!--- Collect the related post ID's --->
		<cfloop from="1" to="#arrayLen(getRelatedPost)#" index="i">
			  <cfset relatedPosts = listAppend(relatedPosts, getRelatedPost[i]["PostId"])>
		</cfloop>

		<!--- Get the backwards related post. This will get the PostRef by the RelatedPostRef --->
		<cfquery name="getBackwardRelatedPost" dbtype="hql">
			SELECT DISTINCT new Map (
				Post.PostId as PostId
			)
			FROM Post as Post 
			JOIN Post.RelatedPosts as RelatedPost	
			WHERE RelatedPost.PostId = <cfqueryparam value="#postId#" cfsqltype="cf_sql_integer" maxlength="35" />
			<cfif not application.Udf.isLoggedIn()>
				AND Post.Released = <cfqueryparam value="1" cfsqltype="cf_sql_bit">
			</cfif>
			<!--- Do not include removed posts --->
			AND Post.Remove = <cfqueryparam value="0" cfsqltype="cf_sql_bit">
			AND Post.BlogRef = #application.BlogDbObj.getBlogId()#
		</cfquery>
		<!---<cfdump var="#getBackwardRelatedPost#">--->

		<!--- Collect the backward post ID's --->
		<cfloop from="1" to="#arrayLen(getBackwardRelatedPost)#" index="i">
			  <cfset relatedPosts = listAppend(relatedPosts, getBackwardRelatedPost[i]["PostId"])>
		</cfloop>	
		<!---<cfdump var="#relatedPosts#">--->

		<!--- Now that we have collected our Id's, make the query that will be returned to the client. --->
		<cfif len(relatedPosts)>
			<cfquery name="Data" dbtype="hql">
				SELECT DISTINCT new Map (
					Post.PostId as PostId,
					Post.PostUuid as PostUuid,
					Post.PostAlias as PostAlias,
					Post.Title as Title,
					Post.DatePosted as DatePosted)
				FROM Post as Post 
				WHERE Post.PostId IN (<cfoutput>#relatedPosts#</cfoutput>)
				<!--- don't  include the current post --->
				AND Post.PostId <> <cfqueryparam value="#postId#" cfsqltype="cf_sql_integer" maxlength="35" />
				<!--- Do not include removed posts --->
				AND Post.Remove = <cfqueryparam value="0" cfsqltype="cf_sql_bit">
				ORDER BY Post.DatePosted ASC
			</cfquery>
			<!---<cfdump var="#Data#">--->
		</cfif>
					
		<!--- Return the array ---> 
		<cfreturn Data>

	</cffunction>
			
	<cffunction name="getRecentPostReads" access="public" returnType="struct" output="false"
			hint="Reads of each post by people (not bots) in the last few days, from the visitor log: { postId: reads }. Every page load counts, as on the admin home's Most read card (AdminHome.cfc getTraffic). Kept for five minutes.">
		<cfargument name="days" type="numeric" required="false" default="30">
		<cfset var cacheKey = "galaxieRecentReads" & application.BlogDbObj.getBlogId() & "_" & int(arguments.days)>
		<cfset var result = {}>
		<cfset var q = "">
		<cfif structKeyExists(application, cacheKey) and dateDiff("n", application[cacheKey].made, now()) lt 5>
			<cfreturn application[cacheKey].data>
		</cfif>
		<!--- Off switch (2026-10-27): no reads; Popular posts falls back to the old ranking. --->
		<cfif variables.blog.isOff("recentReads")>
			<cfreturn {}>
		</cfif>
		<!--- ReadCount, not Reads: READS is a reserved word in MySQL and MariaDB (2026-10-29). --->
		<cftry>
			<cfset q = queryExecute("
				SELECT v.PostRef AS PostId, COUNT(*) AS ReadCount
				FROM VisitorLog v JOIN Post p ON p.PostId = v.PostRef LEFT JOIN AnonymousUser a ON a.AnonymousUserId = v.AnonymousUserRef
				WHERE v.Date >= :since AND p.BlogRef = :blogId AND (a.IsBot = 0 OR a.IsBot IS NULL)
				GROUP BY v.PostRef",
				{ since = { value = dateAdd("d", -int(arguments.days), variables.blog.blogNow()), cfsqltype = "cf_sql_timestamp" }, blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" } },
				{ datasource = application.dsn })>
			<cfloop query="q"><cfset result[q.PostId] = val(q.ReadCount)></cfloop>
			<cfcatch type="any">
				<cflog file="galaxieBlogErrors" type="warning" text="getRecentPostReads: #cfcatch.message#">
			</cfcatch>
		</cftry>
		<cfset application[cacheKey] = { made: now(), data: result }>
		<cfreturn result>
	</cffunction>

	<cffunction name="getPopularPostIdList" access="public" returnType="string" output="false"
			hint="The popular posts strip (2026-10-24, owner): released blog posts most read by people in the last 30 days, then, to fill it on a quiet blog, the rest by the old ranking (lifetime views a month). A comma list of up to count PostIds, most popular first.">
		<cfargument name="count" type="numeric" required="false" default="12">
		<cfset var reads = getRecentPostReads(30)>
		<cfset var ranked = []>
		<cfset var postId = "">
		<cfset var item = {}>
		<cfset var ids = []>
		<cfset var live = []>
		<cfset var older = []>
		<cfset var readIds = []>
		<!--- Only released, not removed blog posts (not pages) of this blog. --->
		<cfif not structIsEmpty(reads)>
			<cfloop list="#structKeyList(reads)#" index="postId"><cfset arrayAppend(readIds, javacast("int", postId))></cfloop>
			<cfset live = ormExecuteQuery("SELECT Post.PostId FROM Post as Post WHERE Post.PostId IN (:ids) AND Post.Released = :yes AND Post.Remove = :no AND (Post.IsPage = :no OR Post.IsPage IS NULL) AND Post.BlogRef.BlogId = :blogId",
				{ ids = readIds, yes = true, no = false, blogId = application.BlogDbObj.getBlogId() })>
			<cfloop array="#live#" index="postId"><cfset arrayAppend(ranked, { id: postId, reads: reads[postId] })></cfloop>
			<cfset arraySort(ranked, function (a, b) { return b.reads - a.reads; })>
			<cfloop array="#ranked#" index="item"><cfif arrayLen(ids) lt arguments.count><cfset arrayAppend(ids, item.id)></cfif></cfloop>
		</cfif>
		<cfif arrayLen(ids) lt arguments.count>
			<cfset older = ormExecuteQuery("SELECT Post.PostId FROM Post as Post WHERE Post.Released = :yes AND Post.Remove = :no AND (Post.IsPage = :no OR Post.IsPage IS NULL) AND Post.BlogRef.BlogId = :blogId AND Post.DatePosted IS NOT NULL
				ORDER BY Post.NumViews/(month(current_date())-month(Post.DatePosted)+12*(year(current_date())-year(Post.DatePosted))+1) DESC",
				{ yes = true, no = false, blogId = application.BlogDbObj.getBlogId() }, false, { maxresults = arguments.count * 2 })>
			<cfloop array="#older#" index="postId">
				<cfif arrayLen(ids) lt arguments.count and not arrayFind(ids, postId)><cfset arrayAppend(ids, postId)></cfif>
			</cfloop>
		</cfif>
		<cfreturn arrayToList(ids)>
	</cffunction>

	<cffunction name="getPosts" access="public" returnType="array" output="false"
			hint="Gets data from the post table in the database. Used as the base query for various grid widgets. Note: to prevent a wierd Hibernate AST error, we need to limit the query to one query clause.">
		
		<cfargument name="user" required="no" default="">
		<cfargument name="alias" required="no" default="">
		<cfargument name="title" required="no" default="">
		<cfargument name="description" required="no" default="">
		<cfargument name="body" required="no" default="">
		<cfargument name="moreBody" required="no" default="">
		<cfargument name="numViews" required="no" default="">
		<cfargument name="posted" required="no" default="">
		<cfargument name="showBlogPosts" type="boolean" required="false" default="true">
		<cfargument name="showPages" type="boolean" required="false" default="false">
		<cfargument name="showRemovedPosts" type="boolean" required="false" default="false">
		<cfargument name="released" type="string" required="false" default="">
		
		<cfset var Data = []>
			
		<!--- **********************************************************************************************
			Get the posts that match the variables that were sent in.
		*************************************************************************************************--->

		<!--- Note: the original BlogCfc logic used date add functions on the sql column to get the proper date with the server offset values. I am performing operations on the where clause value. --->
		<!--- Note: I needed to remove some of the clauses prevent the following error: QuerySyntaxException: unexpected AST node: --->
		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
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
				Enclosure.MediaId as MediaId,
				Enclosure.MediaTitle as MediaTitle,
				Enclosure.MediaPath as MediaPath,
				Enclosure.MediaUrl as MediaUrl,
				Enclosure.MediaHeight as MediaHeight,
				Enclosure.MediaSize as MediaSize,
				MediaType.MediaType as MediaType,
				MimeType.MimeTypeId as MimeTypeId,
				MimeType.MimeType as MimeType,
				Post.AllowComment as AllowComment,
				Post.NumViews as NumViews,
				Post.NumViews/(CASE WHEN (month(current_date())-month(DatePosted)+12*(year(current_date())-year(DatePosted))+1) < 1 THEN 1 ELSE (month(current_date())-month(DatePosted)+12*(year(current_date())-year(DatePosted))+1) END) as ViewsPerDay, 
				Post.Mailed as Mailed,
				Post.Released as Released,
				<!--- Who can read it (2026-11-20): the lock in the Blog Posts and Pages grids. --->
				COALESCE(Post.ReadAccess, '') as ReadAccess,
				Post.BlogSortDate as BlogSortDate,
				Post.DatePosted as DatePosted, 
				Post.Date as Date)
			FROM Post as Post 
			<!--- UserRef is the actual database foreign key pointing to the Users table. --->
			JOIN Post.UserRef as User
			<!--- EnclosureMedia is the psuedo object based key in Post.cfc that points to the Media table. --->
			LEFT JOIN Post.EnclosureMedia as Enclosure
			<!--- We need to traverse the Post.EnclosureMedia object to get to the MimeTypeRef and MediaType objects --->
			LEFT JOIN Enclosure.MediaTypeRef as MediaType 
			LEFT JOIN Enclosure.MimeTypeRef as MimeType
			WHERE 0=0
			<cfif arguments.alias neq "">
				AND Post.PostAlias = <cfqueryparam value="#left(arguments.alias,100)#" cfsqltype="cf_sql_varchar" maxlength="100">
			</cfif>
			<cfif arguments.title neq "">
				AND Post.Title LIKE <cfqueryparam value="%#arguments.title#%" cfsqltype="cf_sql_varchar" maxlength="100">
			</cfif>
			<cfif arguments.description neq "">
				AND Post.Description = <cfqueryparam value="#left(arguments.description,160)#" cfsqltype="cf_sql_varchar" maxlength="160">
			</cfif>
			<cfif arguments.body neq "">
				AND Post.Body LIKE <cfqueryparam value="%#arguments.body#%" cfsqltype="cf_sql_varchar">
			</cfif>
			<cfif arguments.posted neq "">
				AND date(Post.DatePosted) = <cfqueryparam value="#arguments.datePosted#" cfsqltype="cf_sql_date">
			</cfif>
			<cfif !arguments.showRemovedPosts>
				AND Post.Remove = <cfqueryparam value="0" cfsqltype="cf_sql_bit">
			</cfif>
			<cfif len(arguments.released)>
				AND Post.Released = <cfqueryparam value="#arguments.released#" cfsqltype="cf_sql_bit">
			</cfif>
			AND Post.IsBlogPost = <cfqueryparam value="#arguments.showBlogPosts#" cfsqltype="cf_sql_bit">
			AND Post.IsPage = <cfqueryparam value="#arguments.showPages#" cfsqltype="cf_sql_bit">
			ORDER BY 
				Post.BlogSortDate DESC,
				Post.DatePosted DESC,
				Post.Title ASC
		</cfquery>	

		<!--- Reads in the last 30 days by people (not bots), from the visitor log (2026-10-24, owner): the posts grids' "Reads (30 days)"
		column, the same count as the admin home's Most read card over a longer window. One query for all the posts. --->
		<cfset var recentReads = getRecentPostReads(30)>
		<cfset var readRow = "">
		<cfloop array="#Data#" index="readRow">
			<cfset readRow["Reads30"] = structKeyExists(recentReads, readRow["PostId"] ?: "") ? recentReads[readRow["PostId"]] : 0>
		</cfloop>
						
		<!--- Return the data. --->
		<cfreturn Data><!---Debugging (change the return type when testing) --->

	</cffunction>
				
	<!--- Inspect a post for any more blocks --->
	<cffunction name="getMoreBlocksFromPost" returntype="any" output="false"
			hint="Creates a structure of any more blocks found in the post content">
		<cfargument name="postContent" type="string" required="yes">
			
		<cfparam name="local.error" default="">
		<cfparam name="local.moreBody" default="">
			
		<cfset moreStr = "<more/>">
		<cfset moreStart = findNoCase(moreStr,arguments.postContent)>
		<cfif moreStart gt 1>
			<cfset moreBody = trim(mid(arguments.postContent,(moreStart+len(moreStr)),len(postContent)))>
			<cfset body = trim(left(arguments.postContent,moreStart-1))>
		<cfelseif moreStart is 1>
			<cfset error = "Post content not found">
		<cfelse>
			<cfset body = arguments.postContent>
			<cfset moreBody = "">
		</cfif>
			
		<cfif error neq ''>
			<cfreturn error>
		<cfelse>
			<!--- Return ani implicit structure of the moreBody and newBody --->
			<cfset moreBody = {
				"body" = body,
				"moreBody" = moreBody
			}>
			<!--- Return it --->
			<cfreturn moreBody>
		</cfif>
			
	</cffunction>
	
	<cffunction name="getPost" access="public" returnType="any" output="false"
			hint="This is Raymonds original function with major changes. Returns one more more posts. Allows for a params structure to configure what entries are returned. The params are generally set in the getMode.cfm template. I plan on revising this in a future version as the params are hard to identify and want to pass in the arguments in the params struct instead. Note: this used to be invoked using getPost(params,showPendingPosts,showRemovedPosts,showJsonLd,showPromoteAtTopOfQuery), however, I added two new args and now invoke it using tags">
			<!--- Important note: the URL and param variables that are used in this function are set in three places, parseses.cfm, getMode.cfm, and in the getPost method in blog.cfc. I need to consolidate this logic in the future. --->
		
		<cfargument name="params" type="struct" required="false" default="#structNew()#">
		<cfargument name="showPages" type="boolean" required="false" default="false">
		<cfargument name="showBlogPosts" type="boolean" required="false" default="true">
		<cfargument name="showPendingPosts" type="boolean" required="false" default="false">
		<cfargument name="showRemovedPosts" type="boolean" required="false" default="false">
		<cfargument name="showJsonLd" type="boolean" required="false" default="false" hint="The Json Ld sting can be quite large and it should not be included unless it is needed.">
		<cfargument name="showPromoteAtTopOfQuery" type="boolean" required="false" default="true" hint="The RSS template needs to order the query by the date and can't have the promoted posts at the top of the query">
		<cfargument name="showPopularPosts" type="boolean" required="false" default="false" hint="Orders the posts by the average number of monthly views.">	
		<cfargument name="postIdList" type="string" required="false" default="" hint="Allows sending in a comma separated list of postId's. This is used in the related posts widget at the bottom of a post.">
			
		<cfset debug = false>
			
		<!--- The showPages variable is either read in from the URL, or if the URL variable is not available, it can be sent in. If the URL.mode is 'page', the showPages argument will be reset --->
		<cfif structKeyExists(URL, "mode") and URL.mode eq 'page'>
			<cfset arguments.showPages = true>
		</cfif>
			
		<!--- Get 12 posts for the popular posts query --->
		<cfif arguments.showPopularPosts>
			<cfset arguments.params.maxEntries = 12>
			<!--- The most read by people in the last 30 days (2026-10-24, owner), topped up from the old lifetime ranking on a quiet blog.
			Put back into that order after the query (popularOrder below). --->
			<cfif not len(arguments.postIdList)>
				<cfset arguments.postIdList = getPopularPostIdList(12)>
			</cfif>
		</cfif>
		
		<!--- Preset vars. --->
		<cfset var getComments = "">
		<cfset var getCategories = "">
		<cfset var validOrderBy = "Post.DatePosted, Post.Title, Post.NumViews">
		<cfset var validOrderByDir = "ASC, DESC">
		<cfset var loadScrollMagic = false>
		<cfset var Data = []>
		<!--- These variables were not local to the function, so they lived in the component's variables scope, which is shared by every request. Two visitors at the same time overwrote each other's loop counter and post array (for example the error 'The element at position 7 of the array cannot be found'). --->
		<cfset var i = 0>
		<cfset var PostStruct = "">
		<cfset var postRow = "">
		<cfset var PostArray = "">
		<cfset var mapIds = "">
		<cfset var mapCount = 0>
		<cfset var offset = 0>
		<cfset var numRows = 0>
		<cfset var enclosureMapCount = 0>
		<cfset var categoryIdFromAlias = "">
		<cfset var lastXDaysDate = "">
		<cfset var title = "">
		<cfset var debug = false>
		<!--- And set the initial EnclosureMapCount --->
		<cfset enclosureMapCount = 0>

		<!--- **********************************************************************************************
			Set vars
		*************************************************************************************************--->	

		<!--- By default, order the results by the date posted --->
		<cfif not structKeyExists(arguments.params,"orderBy") or not listFindNoCase(validOrderBy,arguments.params.orderBy)>
			<cfset arguments.params.orderBy = "Post.DatePosted">
		</cfif>
		<!--- By default, order the results direction desc --->
		<cfif not structKeyExists(arguments.params,"orderByDir") or not listFindNoCase(validOrderByDir,arguments.params.orderByDir)>
			<cfset arguments.params.orderByDir = "DESC">

		</cfif>
		<!--- If lastXDays is passed, verify X is int between 1 and 365 --->
		<cfif structKeyExists(arguments.params,"lastXDays")>
			<cfif not val(arguments.params.lastXDays) or val(arguments.params.lastXDays) lt 1 or val(arguments.params.lastXDays) gt 365>
				<cfset structDelete(arguments.params,"lastXDays")>
			<cfelse>
				<cfset arguments.params.lastXDays = val(arguments.params.lastXDays)>
			</cfif>
			<cfset lastXDaysDate = dateAdd("d", -1 * arguments.params.lastXDays, variables.blog.blogNow())>
		</cfif>
		<!--- If byDay is passed, verify X is int between 1 and 31 --->
		<cfif structKeyExists(arguments.params,"byDay")>
			<cfif not val(arguments.params.byDay) or val(arguments.params.byDay) lt 1 or val(arguments.params.byDay) gt 31>
				<cfset structDelete(arguments.params,"byDay")>
			<cfelse>
				<cfset arguments.params.byDay = val(arguments.params.byDay)>
			</cfif>
		</cfif>
		<!--- If byMonth is passed, verify X is int between 1 and 12 --->
		<cfif structKeyExists(arguments.params,"byMonth")>
			<cfif not val(arguments.params.byMonth) or val(arguments.params.byMonth) lt 1 or val(arguments.params.byMonth) gt 12>
				<cfset structDelete(arguments.params,"byMonth")>
			<cfelse>
				<cfset arguments.params.byMonth = val(arguments.params.byMonth)>
			</cfif>
		</cfif>
		<!--- If byYear is passed, verify X is int  --->
		<cfif structKeyExists(arguments.params,"byYear")>
			<cfif not val(arguments.params.byYear)>
				<cfset structDelete(arguments.params,"byYear")>
			<cfelse>
				<cfset arguments.params.byYear = val(arguments.params.byYear)>
			</cfif>
		</cfif>
		<!--- If byTitle is passed, verify we have a length  --->
		<cfif structKeyExists(arguments.params,"byTitle")>
			<cfif not len(trim(arguments.params.byTitle))>
				<cfset structDelete(arguments.params,"byTitle")>
			<cfelse>
				<cfset arguments.params.byTitle = trim(arguments.params.byTitle)>
			</cfif>
		</cfif>
					
		<!--- The catId URL might be a category alias. When this is the case, convert it to the actual categoryId --->
		<cfif structKeyExists(arguments.params,"byCat") and not isNumeric(arguments.params.byCat) and arguments.params.byCat neq 'all'>
			<!--- Convert the category alias into an actual ID. --->
			<cfset categoryIdFromAlias = variables.blog.categories.getCategoryIdByCategoryAlias(arguments.params.byCat)>
			<cfif len(categoryIdFromAlias)>
				<cfset arguments.params.byCat = categoryIdFromAlias>
			<cfelse>
				<cfset arguments.params.byCat = 0>
			</cfif>
		</cfif>

		<!--- handle searching --->
		<cfif structKeyExists(arguments.params,"searchTerms") and not len(trim(arguments.params.searchTerms))>
			<cfset structDelete(arguments.params,"searchTerms")>
		</cfif>
			
		<!--- Limit number returned. Thanks to Rob Brooks-Bilson --->
		<cfif not structKeyExists(arguments.params,"maxEntries") or (structKeyExists(arguments.params,"maxEntries") and not val(arguments.params.maxEntries))>
			<cfset arguments.params.maxEntries = 12>
		</cfif>

		<cfif not structKeyExists(arguments.params,"startRow") or (structKeyExists(arguments.params,"startRow") and not val(arguments.params.startRow))>
			<cfset arguments.params.startRow = 1>
		</cfif>
			
		<!--- byAlias retrieves on record. Set the number of records to return. This is required for pagination. --->
		<cfif structKeyExists(arguments.params,"byAlias")>
			<!--- When looking at an individual post, there is one row. --->
			<cfset numRows = 1>
			<!--- There is no offset when looking at an individual post. --->
			<cfset offset = 0>
		<cfelse>
			<cfset numRows = arguments.params.maxEntries>
			<!--- The offset only occurs when the start row is greater than 1 when the user has already paginated to the 2nd or greater page. --->
			<cfif arguments.params.startRow gt 1>
				<cfset offset = arguments.params.startRow>
			<cfelse>
				<!--- Set the offset to zero or you'll miss the first record in the dataset. --->
				<cfset offset = 0>
			</cfif>
		</cfif>
		<!--- Debugging: --->
		<cfif debug>
			<cfdump var="#arguments.params#">
			numRows: #numRows# offset: #offset#
		</cfif>
			
		<!--- **********************************************************************************************
			Get the posts that match the variables that were sent in.
		*************************************************************************************************--->

		<!--- Note: the original BlogCfc logic used date add functions on the sql column to get the proper date with the server offset values. I am performing operations on the where clause value. --->
		<!--- Two steps for a page of a listing (2026-10-27): gregoryalexander.com's home page waited ~25 seconds in this query on most loads.
		It sorted every post WITH its full text and JSON-LD before taking the first page, and a sort of rows that wide needs a large
		memory grant from SQL Server - which, on a busy server, waits for memory (RESOURCE_SEMAPHORE) and gives up after about 25
		seconds. Now the sort only reads the ids (step 1, paged), and the full rows are read for those few posts only (step 2). A single
		post, a list of ids, and a search keep the one query. --->
		<cfset var twoStep = not len(arguments.postIdList) and not structKeyExists(arguments.params, "searchTerms") and not structKeyExists(arguments.params, "byAlias") and not structKeyExists(arguments.params, "byEntry") and not arguments.showPopularPosts>
		<cfset var pageIds = []>
		<cfset var listOptions = { maxresults = numRows, offset = offset }>
		<cfif twoStep>
			<cfquery name="pageIds" dbtype="hql" ormoptions="#listOptions#">
				SELECT Post.PostId
				<cfinclude template="getPostFromWhere.cfm">
				<cfinclude template="getPostOrderBy.cfm">
			</cfquery>
			<cfset listOptions = {}>
		</cfif>
		<cfif twoStep and not arrayLen(pageIds)>
			<cfset Data = []>
		<cfelse>
		<cfquery name="Data" dbtype="hql" ormoptions="#listOptions#">
			SELECT new Map (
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
				Post.PostHeader as PostHeader,
				Post.CSS as CSS,
				Post.JavaScript as JavaScript,
				Post.Body as Body,
				Post.MoreBody as MoreBody,
			<cfif showJsonLd>
				Post.JsonLd as JsonLd,
			</cfif>
				Post.Remove as Remove,
				Post.RedirectUrl as RedirectUrl,
				Post.RedirectType as RedirectType,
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
				COALESCE(Post.HeroCoverImageUrl, '') as HeroCoverImageUrl,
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
				MediaType.MediaType as MediaType,
				MimeType.MimeTypeId as MimeTypeId,
				MimeType.MimeType as MimeType,
				Post.AllowComment as AllowComment,
				Post.Promote as Promote,
				Post.NumViews as NumViews,
				Post.NumViews/(CASE WHEN (month(current_date())-month(DatePosted)+12*(year(current_date())-year(DatePosted))+1) < 1 THEN 1 ELSE (month(current_date())-month(DatePosted)+12*(year(current_date())-year(DatePosted))+1) END) as ViewsPerDay, 
				Post.Mailed as Mailed,
				Post.Released as Released,
				COALESCE(Post.ReadAccess, '') as ReadAccess,
				Post.BlogSortDate as BlogSortDate,
				Post.DatePosted as DatePosted, 
				Post.Date as Date
			)
			<cfinclude template="getPostFromWhere.cfm">
			<cfif twoStep>
				AND Post.PostId IN (<cfqueryparam value="#arrayToList(pageIds)#" cfsqltype="cf_sql_integer" list="yes">)
			</cfif>
			<cfinclude template="getPostOrderBy.cfm">
		</cfquery>
		</cfif>	
		<!---<cfdump var="#Data#">--->
				
		<!--- **********************************************************************************************
			Create the PostStruct structure
		*************************************************************************************************--->
		
		<!--- The popular posts in the order getPopularPostIdList gave (2026-10-24). --->
		<cfif arguments.showPopularPosts and len(arguments.postIdList) and arrayLen(Data) gt 1>
			<!--- A plain loop rather than a sort closure that reads popularOrder (closures over local variables have differed between engines). --->
			<cfset var popularOrder = listToArray(arguments.postIdList)>
			<cfset var popularSorted = []>
			<cfset var popularId = "">
			<cfset var popularRow = "">
			<cfloop array="#popularOrder#" index="popularId">
				<cfloop array="#Data#" index="popularRow"><cfif popularRow["PostId"] eq popularId><cfset arrayAppend(popularSorted, popularRow)></cfif></cfloop>
			</cfloop>
			<cfif arrayLen(popularSorted) eq arrayLen(Data)><cfset Data = popularSorted></cfif>
		</cfif>

		<!--- Create the array that we will place the structure into. --->
		<cfset PostArray = arrayNew(1)>
		
		<!--- Create our final structure --->
		<cfif arrayLen(Data)>
			
			<!--- Preset the map count. We will increment this every time a map is found and store it in the final structure. --->
			<cfset mapCount="0">
			<cfset mapIds="">
			
			<!--- Loop through the data to get the proper map count --->
			<cfloop from="1" to="#arrayLen(Data)#" index="i">
				<!--- Create a new struct --->
				<cfset PostStruct = structNew()>
				
				<!--- Set the values in the structure. --->
				<cfset postRow = Data[i]>
					
				<!--- Does the map exist? --->
				<cfif structKeyExists(postRow, "EnclosureMapId")>
					<!--- Store the enclosure mapId's --->
					<cfif mapIds eq ''>
						<cfset mapIds = Data[i]["EnclosureMapId"]>
					<cfelse>
						<cfset mapIds = mapIds & ',' & Data[i]["EnclosureMapId"]>
					</cfif>
					<!--- Increment the map count property --->
					<cfset mapCount = mapCount + 1> 
				</cfif>
						
				<!--- Determine if there is a scroll magic scene. We are doing this in order to load scroll magic only when it is needed. We only know if there may be a scene if the post header contains a cfinclude, or when there is a script with the string 'new ScrollMagic'. --->
				<cfif Data[i]["PostHeader"] contains '<cfincludeTemplate>' or Data[i]["PostHeader"] contains 'new ScrollMagic'>
					<cfset loadScrollMagic = true>
				</cfif>
			</cfloop>
			
			<!--- And loop through the data again to set the vars. --->
			<cfloop from="1" to="#arrayLen(Data)#" index="i">
				
				<!--- Create a new struct --->
				<cfset PostStruct = structNew()>
				
				<cftry>
					<!--- Set the values in the structure. --->
					<cfset postRow = Data[i]>
					<cfset PostStruct["IsPage"] = Data[i]["IsPage"]>
					<cfset PostStruct["UserId"] = Data[i]["UserId"]>
					<cfset PostStruct["FullName"] = Data[i]["FullName"]>
					<!--- Display name may not be present. its optional. --->
					<cfif structKeyExists(postRow, "ThemeRef")>
						<cfset PostStruct["DisplayName"] = Data[i]["DisplayName"]>
					<cfelse>
						<cfset PostStruct["DisplayName"] = "">
					</cfif>
					<!--- The author's picture, for the small circle by the byline (2026-11-04). Not every author has one, and a null leaves the key out. --->
					<cfset PostStruct["ProfilePicture"] = structKeyExists(postRow, "ProfilePicture") ? postRow["ProfilePicture"] : "">
					<cfset PostStruct["Email"] = Data[i]["Email"]>
					<cfset PostStruct["PostId"] = Data[i]["PostId"]>
					<!--- The theme id may not be present. its optional. --->
					<cfif structKeyExists(postRow, "ThemeRef")>
						<cfset PostStruct["ThemeRef"] = Data[i]["ThemeRef"]>
					<cfelse>
						<cfset PostStruct["ThemeRef"] = "">
					</cfif>
					<cfset PostStruct["Promoted"] = Data[i]["Promoted"]>
					<cfset PostStruct["DisplayOnRss"] = Data[i]["DisplayOnRss"]>
					<cfset PostStruct["PostUuid"] = Data[i]["PostUuid"]>
					<cfset PostStruct["PostAlias"] = Data[i]["PostAlias"]>
					<!--- The title can't have an apostrophe --->
					<cfset title = replace(Data[i]["Title"], "'", "", "all")>
					<cfset PostStruct["Title"] = title>
					<cfset PostStruct["Description"] = Data[i]["Description"]>
					<cfif showJsonLd>
						<!--- Json Ld may not exist --->
						<cfif structKeyExists(postRow, "JsonLd")>
							<cfset PostStruct["JsonLd"] = Data[i]["JsonLd"]>
						<cfelse>
							<cfset PostStruct["JsonLd"] = "">
						</cfif>
					</cfif>
					<cfset PostStruct["Remove"] = Data[i]["Remove"]>
					<!--- The PostRedirect and redirectType may be null --->
					<cfif structKeyExists(postRow, "RedirectUrl")>
						<cfset PostStruct["RedirectUrl"] = Data[i]["RedirectUrl"]>
					<cfelse>
						<cfset PostStruct["RedirectUrl"] = "">
					</cfif>
					<cfif structKeyExists(postRow, "RedirectType")>
						<cfset PostStruct["RedirectType"] = Data[i]["RedirectType"]>
					<cfelse>
						<cfset PostStruct["RedirectType"] = "">
					</cfif>
					<!--- HeroGradient/HeroOverlayText/HeroOverlayTextColor - newly added Post columns, so any
					pre-existing row still has a true SQL NULL until saved once. Same structKeyExists() guard as
					every other nullable field in this loop - Lucee's own HQL "SELECT new Map(...)" omits the key
					entirely for a null scalar (see the PageCollection.HeroGradient precedent from earlier today). --->
					<cfif structKeyExists(postRow, "HeroGradient")>
						<cfset PostStruct["HeroGradient"] = Data[i]["HeroGradient"]>
					<cfelse>
						<cfset PostStruct["HeroGradient"] = "">
					</cfif>
					<cfif structKeyExists(postRow, "HeroOverlayText")>
						<cfset PostStruct["HeroOverlayText"] = Data[i]["HeroOverlayText"]>
					<cfelse>
						<cfset PostStruct["HeroOverlayText"] = "">
					</cfif>
					<cfif structKeyExists(postRow, "HeroOverlayTextColor")>
						<cfset PostStruct["HeroOverlayTextColor"] = Data[i]["HeroOverlayTextColor"]>
					<cfelse>
						<cfset PostStruct["HeroOverlayTextColor"] = "">
					</cfif>
					<cfif structKeyExists(postRow, "HeroOverlayFont")>
						<cfset PostStruct["HeroOverlayFont"] = Data[i]["HeroOverlayFont"]>
					<cfelse>
						<cfset PostStruct["HeroOverlayFont"] = "">
					</cfif>
					<cfif structKeyExists(postRow, "HeroOverlayFontSize")>
						<cfset PostStruct["HeroOverlayFontSize"] = Data[i]["HeroOverlayFontSize"]>
					<cfelse>
						<cfset PostStruct["HeroOverlayFontSize"] = "">
					</cfif>
					<!--- 5.0: the hero text's second line, phone size and shadow (same guard as above). --->
					<cfloop list="HeroOverlaySubText,HeroOverlayFontSizePhone,HeroOverlayShadow,HeroOverlayShadowColor,HeroOverlayGlowColor,HeroOverlayGlowOpacity,HeroOverlayGlowSoftness,HeroStyle,HeroTextMotion" index="heroField">
						<cfset PostStruct[heroField] = structKeyExists(postRow, heroField) ? Data[i][heroField] : "">
					</cfloop>
					<!--- HeroAnimationEffect/HeroAnimationOptions - same newly-added-column guard as HeroGradient
					above, same reasoning. 2026-10-03: renamed from HeroVantaEffect/HeroVantaOptions while still
					dev-only/unmigrated. --->
					<cfif structKeyExists(postRow, "HeroAnimationEffect")>
						<cfset PostStruct["HeroAnimationEffect"] = Data[i]["HeroAnimationEffect"]>
					<cfelse>
						<cfset PostStruct["HeroAnimationEffect"] = "">
					</cfif>
					<cfif structKeyExists(postRow, "HeroAnimationOptions")>
						<cfset PostStruct["HeroAnimationOptions"] = Data[i]["HeroAnimationOptions"]>
					<cfelse>
						<cfset PostStruct["HeroAnimationOptions"] = "">
					</cfif>
					<!--- HeroCoverImageUrl - same newly-added-column guard as HeroGradient/HeroAnimationEffect above. --->
					<cfif structKeyExists(postRow, "HeroCoverImageUrl")>
						<cfset PostStruct["HeroCoverImageUrl"] = Data[i]["HeroCoverImageUrl"]>
					<cfelse>
						<cfset PostStruct["HeroCoverImageUrl"] = "">
					</cfif>
					<!--- The post header may be null as well --->
					<cfif structKeyExists(postRow, "PostHeader")>
						<cfset PostStruct["PostHeader"] = Data[i]["PostHeader"]>
					<cfelse>
						<cfset PostStruct["PostHeader"] = "">
					</cfif>
					<!--- Perform the same steps for CSS and Javascript --->
					<cfif structKeyExists(postRow, "CSS")>
						<cfset PostStruct["CSS"] = Data[i]["CSS"]>
					<cfelse>
						<cfset PostStruct["CSS"] = "">
					</cfif>
					<cfif structKeyExists(postRow, "JavaScript")>
						<cfset PostStruct["JavaScript"] = Data[i]["JavaScript"]>
					<cfelse>
						<cfset PostStruct["JavaScript"] = "">
					</cfif>
					<cfset PostStruct["Body"] = Data[i]["Body"]>
					<cfif structKeyExists(postRow, "MoreBody")>
						<cfset PostStruct["MoreBody"] = Data[i]["MoreBody"]>
					<cfelse>
						<cfset PostStruct["MoreBody"] = "">
					</cfif>
					<!--- There may not be any media. We need to see if the values are defined before setting them. --->
					<cfif structKeyExists(postRow, "MediaId")>
						<cfset PostStruct["MediaId"] = Data[i]["MediaId"]>
					<cfelse>
						<cfset PostStruct["MediaId"] = "">
					</cfif>
					<!--- Get the media type. The mime type may not always be available when there are external links. --->
					<cfif structKeyExists(postRow, "MediaType")>
						<cfset PostStruct["MediaType"] = Data[i]["MediaType"]>
					<cfelse>
						<cfset PostStruct["MediaType"] = "">
					</cfif>
					<cfif structKeyExists(postRow, "MimeType")>
						<cfset PostStruct["MimeType"] = Data[i]["MimeType"]>
					<cfelse>
						<cfset PostStruct["MimeType"] = "">
					</cfif>
					<cfif structKeyExists(postRow, "MediaTitle")>
						<cfset PostStruct["MediaTitle"] = Data[i]["MediaTitle"]>
					<cfelse>
						<cfset PostStruct["MediaTitle"] = "">
					</cfif>
					<cfif structKeyExists(postRow, "MediaWidth")>
						<cfset PostStruct["MediaWidth"] = Data[i]["MediaWidth"]>
					<cfelse>
						<cfset PostStruct["MediaWidth"] = "">
					</cfif>
					<cfif structKeyExists(postRow, "MediaHeight")>
						<cfset PostStruct["MediaHeight"] = Data[i]["MediaHeight"]>
					<cfelse>
						<cfset PostStruct["MediaHeight"] = "">
					</cfif>
					<cfif structKeyExists(postRow, "MediaSize")>
						<cfset PostStruct["MediaSize"] = Data[i]["MediaSize"]>
					<cfelse>
						<cfset PostStruct["MediaSize"] = "">
					</cfif>
					<cfif structKeyExists(postRow, "MediaPath")>
						<cfset PostStruct["MediaPath"] = Data[i]["MediaPath"]>
					<cfelse>
						<cfset PostStruct["MediaPath"] = "">
					</cfif>
					<cfif structKeyExists(postRow, "MediaUrl")>
						<cfset PostStruct["MediaUrl"] = Data[i]["MediaUrl"]>
					<cfelse>
						<cfset PostStruct["MediaUrl"] = "">
					</cfif>
					<cfif structKeyExists(postRow, "MediaThumbnailUrl")>
						<cfset PostStruct["MediaThumbnailUrl"] = Data[i]["MediaThumbnailUrl"]>
					<cfelse>
						<cfset PostStruct["MediaThumbnailUrl"] = "">
					</cfif>	
					<cfif structKeyExists(postRow, "MediaVideoCoverUrl")>
						<cfset PostStruct["MediaVideoCoverUrl"] = Data[i]["MediaVideoCoverUrl"]>
					<cfelse>
						<cfset PostStruct["MediaVideoCoverUrl"] = "">
					</cfif>
					<cfif structKeyExists(postRow, "MediaVideoVttFileUrl")>
						<cfset PostStruct["MediaVideoVttFileUrl"] = Data[i]["MediaVideoVttFileUrl"]>
					<cfelse>
						<cfset PostStruct["MediaVideoVttFileUrl"] = "">
					</cfif>
					<cfif structKeyExists(postRow, "ProviderVideoId")>
						<cfset PostStruct["ProviderVideoId"] = Data[i]["ProviderVideoId"]>
					<cfelse>
						<cfset PostStruct["ProviderVideoId"] = "">
					</cfif>
					<cfif structKeyExists(postRow, "EnclosureMapId")>
						<cfset PostStruct["EnclosureMapId"] = Data[i]["EnclosureMapId"]>
					<cfelse>
						<cfset PostStruct["EnclosureMapId"] = "">
					</cfif>
					<cfif structKeyExists(postRow, "EnclosureCarouselId")>
						<cfset PostStruct["EnclosureCarouselId"] = Data[i]["EnclosureCarouselId"]>
					<cfelse>
						<cfset PostStruct["EnclosureCarouselId"] = "">
					</cfif>
					<!--- These values should always be present. --->
					<cfset PostStruct["AllowComment"] = Data[i]["AllowComment"]>
					<cfset PostStruct["NumViews"] = Data[i]["NumViews"]>
					<cfset PostStruct["ViewsPerDay"] = Data[i]["ViewsPerDay"]>
					<cfset PostStruct["Mailed"] = Data[i]["Mailed"]>
					<cfset PostStruct["Released"] = Data[i]["Released"]>
					<!--- Who can read it (2026-11-19, members-only step 1): empty = everyone. --->
					<cfset PostStruct["ReadAccess"] = Data[i]["ReadAccess"]>
					<!--- Note: we are now getting the proper time when we are inserting the records instead of manipulating the data after it is in the database. --->
					<cfset PostStruct["BlogSortDate"] = Data[i]["BlogSortDate"]>
					<cfset PostStruct["DatePosted"] = Data[i]["DatePosted"]>
					<cfset PostStruct["Date"] = Data[i]["Date"]>

					<!--- Reset these values at the very end. --->
					<cfset PostStruct["LoadScrollMagic"] = loadScrollMagic>
					<cfset PostStruct["EnclosureMapCount"] = mapCount>
					<cfset PostStruct["EnclosureMapIdList"] = mapIds>

					<!--- Append the final structure inside of an array. --->
					<cfset arrayAppend(PostArray, PostStruct)>
				<cfcatch type="any">
					<!--- Do nothing --->
				</cfcatch>
				</cftry>
			</cfloop>
			
		</cfif>
					
		<!--- Return the structure. --->
		<cfreturn PostArray><!---Debugging (change the return type when testing) --->
		
	</cffunction>
					
	<cffunction name="getPostCount" access="public" returnType="numeric" output="false"
			hint="Gets the post count or the mapCount of the getPost function wich is used all over this blog to determine pagination and how to render the maps. Other than the ORDER BY statement, this must be identical to the top portion of the getPost function.">
		
		<cfargument name="params" type="struct" required="false" default="#structNew()#">
		<cfargument name="showRemovedPosts" type="boolean" required="false" default="false">
		<cfargument name="released" type="boolean" required="false" default="true">
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var lastXDaysDate = "">
		<cfset var numRows = "">
		<cfset var offset = "">
			
		<cfset var Data = []>

		<!--- **********************************************************************************************
			Set vars
		*************************************************************************************************--->	

		<!--- By default, order the results by posted col --->
		<cfif not structKeyExists(arguments.params,"orderBy")>
			<cfset arguments.params.orderBy = "Post.DatePosted">
		</cfif>
		<!--- By default, order the results direction desc --->
		<cfif not structKeyExists(arguments.params,"orderByDir")>
			<cfset arguments.params.orderByDir = "DESC">
		</cfif>
		<!--- If lastXDays is passed, verify X is int between 1 and 365 --->
		<cfif structKeyExists(arguments.params,"lastXDays")>
			<cfif not val(arguments.params.lastXDays) or val(arguments.params.lastXDays) lt 1 or val(arguments.params.lastXDays) gt 365>
				<cfset structDelete(arguments.params,"lastXDays")>
			<cfelse>
				<cfset arguments.params.lastXDays = val(arguments.params.lastXDays)>
			</cfif>
			<cfset lastXDaysDate = dateAdd("d", -1 * arguments.params.lastXDays, variables.blog.blogNow())>
		</cfif>
		<!--- If byDay is passed, verify X is int between 1 and 31 --->
		<cfif structKeyExists(arguments.params,"byDay")>
			<cfif not val(arguments.params.byDay) or val(arguments.params.byDay) lt 1 or val(arguments.params.byDay) gt 31>
				<cfset structDelete(arguments.params,"byDay")>
			<cfelse>
				<cfset arguments.params.byDay = val(arguments.params.byDay)>
			</cfif>
		</cfif>
		<!--- If byMonth is passed, verify X is int between 1 and 12 --->
		<cfif structKeyExists(arguments.params,"byMonth")>
			<cfif not val(arguments.params.byMonth) or val(arguments.params.byMonth) lt 1 or val(arguments.params.byMonth) gt 12>
				<cfset structDelete(arguments.params,"byMonth")>
			<cfelse>
				<cfset arguments.params.byMonth = val(arguments.params.byMonth)>
			</cfif>
		</cfif>
		<!--- If byYear is passed, verify X is int  --->
		<cfif structKeyExists(arguments.params,"byYear")>
			<cfif not val(arguments.params.byYear)>
				<cfset structDelete(arguments.params,"byYear")>
			<cfelse>
				<cfset arguments.params.byYear = val(arguments.params.byYear)>
			</cfif>
		</cfif>
		<!--- If byTitle is passed, verify we have a length  --->
		<cfif structKeyExists(arguments.params,"byTitle")>
			<cfif not len(trim(arguments.params.byTitle))>
				<cfset structDelete(arguments.params,"byTitle")>
			<cfelse>
				<cfset arguments.params.byTitle = trim(arguments.params.byTitle)>
			</cfif>
		</cfif>

		<!--- handle searching --->
		<cfif structKeyExists(arguments.params,"searchTerms") and not len(trim(arguments.params.searchTerms))>
			<cfset structDelete(arguments.params,"searchTerms")>
		</cfif>
			
		<!--- Limit number returned. Thanks to Rob Brooks-Bilson --->
		<cfif not structKeyExists(arguments.params,"maxEntries") or (structKeyExists(arguments.params,"maxEntries") and not val(arguments.params.maxEntries))>
			<cfset arguments.params.maxEntries = 9>
		</cfif>

		<cfif not structKeyExists(arguments.params,"startRow") or (structKeyExists(arguments.params,"startRow") and not val(arguments.params.startRow))>
			<cfset arguments.params.startRow = 1>
		</cfif>
			
		<!--- Set the number of records to return. This is required for pagination. --->
		<cfif structKeyExists(arguments.params,"byAlias")>
			<!--- When looking at an individual post, there is one row. --->
			<cfset numRows = 1>
			<!--- There is no offset when looking at an individual post. --->
			<cfset offset = 0>
		<cfelse>
			<cfset numRows = arguments.params.maxEntries + arguments.params.startRow-1>
			<!--- The offset only occurs when the start row is greater than 1 when the user has already paginated to the 2nd or greater page. --->
			<cfif arguments.params.startRow gt 1>
				<cfset offset = arguments.params.startRow>
			<cfelse>
				<!--- Set the offset to zero or you'll miss the first record in the dataset. --->
				<cfset offset = 0>
			</cfif>
		</cfif>
		<!--- Debugging: <cfdump var="#arguments.params#">--->
			
		<!--- **********************************************************************************************
			Get the posts that match the variables that were sent in.
		*************************************************************************************************--->

		<!--- Note: the original BlogCfc logic used date add functions on the sql column to get the proper date with the server offset values. I am performing operations on the where clause value. --->
		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				count(PostId) as PostCount
			)
			FROM Post as Post 
			<!--- UserRef is the actual database foreign key pointing to the Users table. --->
			LEFT JOIN Post.UserRef as User
			WHERE 0=0
			<cfif not arguments.showRemovedPosts>
				AND Post.Remove = <cfqueryparam value="0" cfsqltype="cf_sql_bit">
			</cfif>
			<cfif structKeyExists(arguments.params,"lastXDays")>
				AND date(Post.DatePosted) > <cfqueryparam value="#createDate(params.byYear, params.byMonth, params.byDay)#" cfsqltype="cf_sql_date">
			</cfif>
			<!--- Todo: serverOffset --->
			<cfif structKeyExists(arguments.params,"byDay") and not structKeyExists(arguments.params,"byAlias")>
			 	<!--- I am going to search between 24 hours on the given date. --->
				AND Post.DatePosted > <cfqueryparam value="#CreateDateTime(params.byYear, params.byMonth, params.byDay, '00', '00')#" cfsqltype="timestamp">
				AND Post.DatePosted < <cfqueryparam value="#CreateDateTime(params.byYear, params.byMonth, params.byDay, '23', '59')#" cfsqltype="timestamp">
			</cfif>
			<cfif structKeyExists(arguments.params,"byTitle")>
				AND Post.Title = <cfqueryparam value="#arguments.params.byTitle#" cfsqltype="cf_sql_varchar" maxlength="100">
			</cfif>
			<cfif structKeyExists(arguments.params,"byCat")>
				AND Post.PostId IN (
					SELECT PostRef
					FROM PostCategoryLookup
					WHERE CategoryRef IN (#arguments.params.byCat#)
				)
			</cfif>
			<cfif structKeyExists(arguments.params,"byTag")>
				AND Post.PostId IN (
					SELECT PostRef
					FROM PostTagLookup
					WHERE TagRef IN (#arguments.params.byTag#)
				)
			</cfif>
			<cfif structKeyExists(arguments.params,"byPosted")>
				AND User.UserName =  <cfqueryparam value="#arguments.params.byPosted#" cfsqltype="cf_sql_varchar" maxlength="50" list=true>
			</cfif>
			<cfif structKeyExists(arguments.params,"searchTerms")>
				<cfif not structKeyExists(arguments.params, "don'tlogsearch")>
					<cfset variables.blog.visitors.logSearch(arguments.params.searchTerms)>
				</cfif>
				<!--- A members-only post (2026-11-19) is found by the words of its text only by someone who can read it; anyone else finds it by its title. --->
				<cfset local.searchAccess = structKeyExists(application, "members") ? application.members.searchAccess() : { all: false, members: false, groupIds: "" }>
				AND (
						Post.Title LIKE <cfqueryparam value="%#arguments.params.searchTerms#%" cfsqltype="cf_sql_varchar">
						OR (
							<cfif not local.searchAccess.all>(Post.ReadAccess IS NULL OR Post.ReadAccess = ''<cfif local.searchAccess.members> OR Post.ReadAccess = 'members'<cfloop list="#local.searchAccess.groupIds#" index="local.searchGroupId"> OR Post.ReadAccess LIKE '%,#int(local.searchGroupId)#,%'</cfloop></cfif>) AND </cfif>
							(Post.Body LIKE <cfqueryparam value="%#arguments.params.searchTerms#%" cfsqltype="cf_sql_varchar">
							OR Post.MoreBody LIKE <cfqueryparam value="%#arguments.params.searchTerms#%" cfsqltype="cf_sql_varchar">)
						)
					)
			</cfif>
			<cfif structKeyExists(arguments.params,"byEntry")>
				AND Post.PostId = <cfqueryparam value="#arguments.params.byEntry#" cfsqltype="cf_sql_varchar" maxlength="35">
			</cfif>
			<cfif structKeyExists(arguments.params,"byAlias")>
				AND Post.PostAlias = <cfqueryparam value="#left(arguments.params.byAlias,100)#" cfsqltype="cf_sql_varchar" maxlength="100">
			</cfif>
			<!--- Date operations --->
			<cfif structKeyExists(arguments.params,"byDay")>
				AND day(Post.DatePosted) = <cfqueryparam value="#arguments.params.byDay#" cfsqltype="integer">
			</cfif>
			<cfif structKeyExists(arguments.params,"byMonth")>
				AND month(Post.DatePosted) = <cfqueryparam value="#arguments.params.byMonth#" cfsqltype="integer">
			</cfif>
			<cfif structKeyExists(arguments.params,"byYear")>
				AND year(Post.DatePosted) = <cfqueryparam value="#arguments.params.byYear#" cfsqltype="integer">
			</cfif>
			<!--- Allow admin's to see non-released posts and future posts. --->
			<cfif not application.Udf.isLoggedIn() or (structKeyExists(arguments.params, "releasedOnly") and arguments.params.releasedonly)>
				<cfif not application.Udf.isLoggedIn()>
					AND Post.Released = <cfqueryparam cfsqltype="cf_sql_bit" value="1">
				</cfif>
			</cfif>
			<cfif structKeyExists(arguments.params, "released")>
				AND	Post.Released = <cfqueryparam cfsqltype="cf_sql_bit" value="#arguments.params.released#">
			</cfif>
			<!--- When the admin is logged in, the params released will be set to false so the admin can see unreleased posts. However, this will screw up the pagination a bit as there are more posts. --->
			<cfif arguments.released>
				AND	Post.Released = <cfqueryparam cfsqltype="cf_sql_bit" value="1">
			</cfif>
				AND Post.Remove = <cfqueryparam value="0" cfsqltype="cf_sql_bit">
				AND Post.BlogRef = #application.BlogDbObj.getBlogId()#
		</cfquery>

		<cfreturn Data[1]["PostCount"]>

	</cffunction>

	<cffunction name="getBlogPostCount" access="public" returnType="numeric" output="false"
			hint="Count of real (non-Page) released blog posts. getPostCount() above has no IsPage-aware filter - it counts every non-removed Post row, Pages included - so it can't be reused here. Used for the curated homepage's Blog Posts section pagination (curatedHomepageContentHtml.cfm), which needs a total that matches what its own getPost(showPages=false, showBlogPosts=true) call actually returns.">
		<cfset var Data = []>
		<cfquery name="Data" dbtype="hql">
			SELECT new Map (count(PostId) as PostCount)
			FROM Post as Post
			WHERE Post.Remove = <cfqueryparam value="0" cfsqltype="cf_sql_bit">
			AND Post.Released = <cfqueryparam value="1" cfsqltype="cf_sql_bit">
			AND (Post.IsPage = <cfqueryparam value="0" cfsqltype="cf_sql_bit"> OR Post.IsPage IS NULL)
			<!--- The same rules as the listing's getPost(showBlogPosts=true) (2026-10-18): a post without IsBlogPost, a title or a date
			was counted but never shown, so the pager offered a last page that came back empty (page 17 of 145, 10/08). --->
			AND Post.IsBlogPost = <cfqueryparam value="1" cfsqltype="cf_sql_bit">
			AND Post.Title IS NOT NULL
			AND Post.DatePosted IS NOT NULL
			AND Post.BlogRef = #application.BlogDbObj.getBlogId()#
		</cfquery>
		<cfreturn Data[1]["PostCount"]>
	</cffunction>
						
	<cffunction name="getPopularPostsMinPosts" access="public" returnType="numeric" output="false"
			hint="The number of blog posts a blog needs before the home page shows its Popular Blogs strip (2026-10-31, owner: a new blog showed the same few posts twice on its home page). Blog Options; 20 until set; 0 shows it always. Kept as a setting (Events.cfc getSetting, post 0), not a BlogOption column, so no database change.">
		<cfset var value = application.events.getSetting(0, "popularPostsMinPosts", "20")>
		<cfreturn isNumeric(value) ? max(0, int(value)) : 20>
	</cffunction>

	<cffunction name="showPopularPostsStrip" access="public" returnType="boolean" output="false"
			hint="Whether the home page shows the Popular Blogs strip: not switched off (isOff), and the blog has at least getPopularPostsMinPosts() blog posts. The count is kept for ten minutes, since it is asked on every home page view.">
		<cfset var minPosts = 0>
		<cfset var kept = "">
		<cfif variables.blog.isOff("popularPosts")><cfreturn false></cfif>
		<cfset minPosts = getPopularPostsMinPosts()>
		<cfif minPosts eq 0><cfreturn true></cfif>
		<cfset kept = application.galaxieBlogPostCount ?: "">
		<cfif not isStruct(kept) or dateDiff("n", kept.made, now()) gte 10>
			<cfset kept = { made = now(), count = getBlogPostCount() }>
			<cfset application.galaxieBlogPostCount = kept>
		</cfif>
		<cfreturn kept.count gte minPosts>
	</cffunction>

	<cffunction name="clearMemoryCaches" access="public" returntype="void" output="false" hint="Forgets which posts exist (postExists), kept in memory between requests (2026-11-23).">
		<cfset structDelete(variables, "existsCache")>
	</cffunction>

	<cffunction name="postLiveState" access="private" returntype="struct" output="false" hint="Whether a post is live now (released, not removed, its date has come), for the events (2026-11-22).">
		<cfargument name="postId" type="any" required="true">
		<cfset var state = { live: false, isPage: false }>
		<cfset var row = "">
		<cftry>
			<cfif isNumeric(arguments.postId) and arguments.postId gt 0>
				<cfset row = ormExecuteQuery("SELECT new map(Released as Released, Remove as Remove, DatePosted as DatePosted, IsPage as IsPage) FROM Post WHERE PostId = :postId", { postId: javaCast("int", arguments.postId) })>
				<cfif arrayLen(row)>
					<cfset state.isPage = isBoolean(row[1]["IsPage"] ?: false) and row[1]["IsPage"]>
					<cfset state.live = (isBoolean(row[1]["Released"] ?: false) and row[1]["Released"]) and not (isBoolean(row[1]["Remove"] ?: false) and row[1]["Remove"]) and isDate(row[1]["DatePosted"] ?: "") and dateCompare(row[1]["DatePosted"], variables.blog.blogNow()) lte 0>
				</cfif>
			</cfif>
			<cfcatch type="any"></cfcatch>
		</cftry>
		<cfreturn state>
	</cffunction>

	<cffunction name="insertNewPost" access="public" returnType="numeric" output="false"
			hint="Saves an entry.">
		<cfargument name="postType" type="string" required="true" hint="Pass in the post type- either blogPost or page">
		<cfargument name="author" type="string" required="true" hint="Pass in the userId of the post author">
		<cfargument name="title" type="string" required="true">
		<cfargument name="description" type="string" required="true">
		<cfargument name="datePosted" type="any" required="false" default="">
		<cfargument name="timePosted" type="any" required="false" default="">
		<cfargument name="postUuid" type="string" required="false" default="" hint="Used when importing data from previous versions of BlogCfc">
			
		<!--- See if the post exists by the title --->
		<cfset getPost = getPostByTitle(title)>
			
		<cfif arrayLen(getPost)>
			<!--- If the title exists, return the current postId and don't  insert. The postId is required for the import tasks --->
			<cfreturn getPost[1]["PostId"]>
		<cfelse>
			
			<!--- Load the blog table and get the first record (there only should be one record at this time). This will pass back an object with the value of the blogId. This is needed as the setBlogRef is a foreign key and for some odd reason ColdFusion or Hybernate must have an object passed as a reference instead of a hardcoded value. --->
			<cfset BlogDbObj = entityLoadByPK("Blog", application.BlogDbObj.getBlogId())>
				
			<!--- Determine post type. This will be either blogPost or page --->
			<cfif arguments.postType eq 'blogPost' or arguments.postType eq 'event'><!--- An event is a blog post with event details (2026-10-16). --->
				<cfset isBlogPost = true>
				<cfset isPage = false>
			<cfelse>
				<cfset isBlogPost = false>
				<cfset isPage = true>
			</cfif>

			<!--- Create a new alias since the title may change. This won't change unless the title was changed. --->
			<cfset postAlias = application.blog.makeAlias(arguments.title)>
			<!--- Set the UUID --->
			<cfif len(arguments.postUuid)>
				<cfset uuid = arguments.postUuid>
			<cfelse>
				<cfset uuid = createUUID()>
			</cfif>

			<!--- Set the date time. Note: the default date time on the dropdown is the current users time so no extra time zone calculations need to be done here. --->
			<cfif len(arguments.datePosted) and len(arguments.timePosted)>
				<!--- Extract the date.--->
				<cfset dateTimePosted = lsParseDateTime(arguments.datePosted & ' ' & arguments.timePosted)>
			<cfelse>
				<cfset dateTimePosted = variables.blog.blogNow()>	
			</cfif>
			<!---<cfoutput>dateTimePosted #dateTimePosted#</cfoutput>--->

			<!--- **********************************************************************************************
			Populate the Post table. 
			*************************************************************************************************--->

			<cftransaction>
				<!--- Get the user by the username in the Users Obj. --->
				<cfset UserDbObj = entityLoad("Users", { UserId = arguments.author }, "true" )>

				<!--- Create a new Post entity --->
				<cfset PostDbObj = entityNew("Post")>
				<!--- Use the entity objects to set the data. --->
				<cfset PostDbObj.setBlogRef(BlogDbObj)>
				<cfset PostDbObj.setUserRef(UserDbObj)>
				<cfset PostDbObj.setIsBlogPost(isBlogPost)>
				<cfset PostDbObj.setIsPage(isPage)>
				<cfset PostDbObj.setPostAlias(variables.blog.fitAlias(postAlias))>
				<cfset PostDbObj.setTitle(arguments.title)>
				<cfset PostDbObj.setDescription(arguments.description)>
				<!--- The blog sort date here is the same as the date posted --->
				<cfset PostDbObj.setBlogSortDate(dateTimePosted)>
				<cfset PostDbObj.setDatePosted(dateTimePosted)>
				<cfset PostDbObj.setPostUuid(uuid)>
				<cfset PostDbObj.setDate(variables.blog.blogNow())>
				<!--- Save the Post. --->
				<cfset EntitySave(PostDbObj)>
			</cftransaction>

			<cfset announce("post.created", { "postId": val(PostDbObj.getPostId())})>
			<cfreturn PostDbObj.getPostId()>
				
		</cfif><!---<cfif arrayLen(getPostByTitle)>--->

	</cffunction>

	<cffunction name="savePost" access="public" returnType="numeric" output="false"
			hint="Saves a post.">
		<cfargument name="postId" type="numeric" required="false">
		<cfargument name="postType" type="string" required="false" default="blogPost">
		<cfargument name="postUuid" type="string" required="false" default="">
		<cfargument name="alias" type="string" required="false" default="">
		<cfargument name="title" type="string" required="true">
		<cfargument name="changeTitleAndLink" type="boolean" required="false" default="false">	
		<cfargument name="description" type="string" required="true">
		<cfargument name="themeId" type="string" required="false" default="0">
		<cfargument name="jsonLd" type="string" required="false" default="">
		<cfargument name="postHeader" type="any" required="false" default="">
		<cfargument name="post" type="any" required="false" default="">
		<cfargument name="datePosted" type="any" required="false" default="">
		<cfargument name="timePosted" type="any" required="false" default="">
		<cfargument name="blogSortDate" type="any" required="false" default="">
		<cfargument name="blogSortDateChanged" type="boolean" required="false" default="false">
		<cfargument name="allowComment" type="boolean" required="false" default="true">
		<cfargument name="mediaId" type="string" required="false" default="">
		<cfargument name="released" type="boolean" required="false" default="true">
		<cfargument name="promote" type="boolean" required="false" default="false">
		<cfargument name="displayOnRss" type="boolean" required="false" default="true">
		<cfargument name="readAccess" type="string" required="false" default="(unchanged)" hint="Who can read it (2026-11-19): empty = everyone, members = signed-in members. Left out, the post keeps what it has, so other callers never open or close a post by accident.">
		<cfargument name="remove" type="boolean" required="false" default="false">
		<cfargument name="redirectUrl" type="string" required="false" default="">
		<cfargument name="redirectType" type="string" required="false" default="">
		<cfargument name="postCategories" type="string" required="false" default="">
		<cfargument name="postTags" type="string" required="false" default="">
		<cfargument name="pageCollectionIdList" type="string" required="false" default="" hint="Which Page Collection(s) this Page belongs to - only meaningful when the post is a Page.">
		<cfargument name="relatedPosts" type="string" required="false" default="">
		<cfargument name="numViews" type="string" required="false" default="">
		<cfargument name="emailSubscriber" type="boolean" required="false" default="false">

		<cfif not postExists(arguments.postId)>
			<cfset variables.utils.throw("The post, '#arguments.postid#', does not exist.")>
		</cfif>
			
		<!--- We need to inspect this post to determine if it had been released ( getPostByPostId(postId, showPendingPosts, showRemovedPosts) ). --->
		<cfset getPost = application.blog.posts.getPostByPostId(arguments.postId,true,true)>
		<!--- IndexNow (2026-11-11): whether it was live, and where, before this save. --->
		<cfset var indexNowState = variables.blog.indexNowBefore(arguments.postId)>
		<!--- For the events (2026-11-22): was it live before this save? --->
		<cfset var liveBefore = postLiveState(arguments.postId)>
		<cfset var liveAfter = "">
		<!---<cfdump var="#getPost#" label="getPost"><br/>--->
			
		<!--- Determine post type. This will be either blogPost or page --->
		<cfif arguments.postType eq 'blogPost' or arguments.postType eq 'event'><!--- An event is a blog post with event details (2026-10-16). --->
			<cfset isBlogPost = true>
			<cfset isPage = false>
		<cfelse>
			<cfset isBlogPost = false>
			<cfset isPage = true>
		</cfif>

		<!--- Only certain authorized users may release a post. However, we don't  want to change a currently released post if the editor changed some of the text. Note: the session.capabilityList will not be present when importing data from a previous blog version. --->
		<cftry>
			<cfif arguments.postId and not application.blog.users.isCapabilityAuthorized(session.capabilityList,'ReleasePost')>
				<!--- Is the post in non released status? --->
				<cfif getPost[1]["Released"] neq 1>
					<!--- Keep it non released --->
					<cfset released = 0>
				</cfif>
			<cfelse>
				<cfset released = arguments.released>
			</cfif>
			<cfcatch type="any">
				<cfset released = 0>
			</cfcatch>
		</cftry>

		<!--- If the post has not yet been released, create a new alias since the title may change. Creating a new post link after the post has been released can impact SEO, especially if the post has already been indexed by Google. --->
		<cfif arguments.changeTitleAndLink>
			<!--- Sync the alias and title --->
			<cfset postAlias = application.blog.makeAlias(arguments.title)>
		<cfelse>
			<!--- Use the previous post alias for the link. If there is an error here it generally means that the getPost method did not return a post. Check the arguments for the getPost function above. --->
			<cfset postAlias = getPost[1]["PostAlias"]>
		</cfif>
			
		<!--- Handle the post --->
		<!--- Fix the tags that may come in with a &lt; and &gt; characters that tinyMce puts in. Most of the directives will be used using the postHeader interface which uses a textaread instead of tiny mce. --->
		<cfset arguments.post = RendererObj.renderMoreTagFromTinyMce(arguments.post)>

		<!--- Determine if there are any more blocks --->
		<cfset moreStruct = getMoreBlocksFromPost(arguments.post)>
		<!--- Get the body and more body from the struct. The body is everything before the more tag, more body is everything after. --->
		<cfset body = moreStruct.body>
		<cfset moreBody = moreStruct.moreBody>

		<!--- Set the date time. --->
		<cfif len(arguments.datePosted) and len(arguments.timePosted)>
			<!--- don't modify the date that the user sent in --->
			<cfset dateTimePosted = arguments.datePosted & ' ' & arguments.timePosted>
		<cfelseif len(arguments.datePosted)>
			<!--- We can also just send in a properly formatted datePosted with the time and omit the time arg --->
			<cfset dateTimePosted = arguments.datePosted>
		<cfelse>
			<!--- Blog now already has the time zone info --->
			<cfset dateTimePosted = variables.blog.blogNow()>	
		</cfif>
			
		<!--- Handle the sort date. This is only different than the date posted when the user wants to sort a blog post in a different order than the sort date. --->
		<cfif len(arguments.blogSortDate) and arguments.blogSortDateChanged>
			<cfset blogSortDate = arguments.blogSortDate>
		<cfelse>
			<cfset blogSortDate = dateTimePosted>
		</cfif>
			
		<!--- **********************************************************************************************
		Populate the Post table. 
		*************************************************************************************************--->
			
		<cftransaction>
			<!--- Get the user by the username in the Users Obj. --->
			<cfset UserDbObj = entityLoad("Users", { UserId = arguments.author }, "true" )>

			<cfif arguments.postId>
				<!--- Load the entity. --->
				<cfset PostDbObj = entityLoad("Post", { postId = arguments.postId }, "true" )>
			<cfelse>
				<!--- Create a new Post entity --->
				<cfset PostDbObj = entityNew("Post")>
			</cfif>
			<cfset PostDbObj.setIsBlogPost(isBlogPost)>
			<cfset PostDbObj.setIsPage(isPage)>
			<!--- Use the entity objects to set the data. --->
			<cfif len(arguments.postUuid)>
				<cfset PostDbObj.setPostUuid(arguments.postUuid)>
			</cfif>
			<cfset PostDbObj.setUserRef(UserDbObj)>
			<cfset PostDbObj.setThemeRef(arguments.themeId)>
			<cfset PostDbObj.setPostAlias(variables.blog.fitAlias(postAlias))>
			<!--- Apostrophe's can't be in the title --->
			<cfset PostDbObj.setTitle(replaceNoCase(arguments.title,"'","","all"))>
			<cfset PostDbObj.setDescription(arguments.description)>
			<cfif len(arguments.postHeader)>
				<cfset PostDbObj.setPostHeader(arguments.postHeader)>
			</cfif>
			<cfset PostDbObj.setBody(body)>
			<cfset PostDbObj.setMoreBody(moreBody)>
			<cfset PostDbObj.setReleased(released)>	
			<cfset PostDbObj.setAllowComment(arguments.allowcomment)>
			<cfset PostDbObj.setPromote(arguments.promote)>
			<cfset PostDbObj.setDisplayOnRss(arguments.displayOnRss)>
			<cfif arguments.readAccess neq "(unchanged)">
				<cfset PostDbObj.setReadAccess(arguments.readAccess)>
			</cfif>
			<cfset PostDbObj.setRemove(arguments.remove)>
			<cfset PostDbObj.setRedirectUrl(arguments.redirectUrl)>
			<cfif len(arguments.redirectUrl) and len(arguments.redirectType)>
				<cfset PostDbObj.setRedirectType(arguments.redirectType)>
			<cfelse>
				<!--- If the user eliminates the redirection string once it is set, also eliminate the redirect type. --->
				<cfset PostDbObj.setRedirectType('')>
			</cfif>
			<cfif isNumeric(arguments.numViews)>
				<cfset PostDbObj.setNumViews(arguments.numViews)>
			</cfif>
			<cfset PostDbObj.setBlogSortDate(blogSortDate)>
			<cfset PostDbObj.setDatePosted(dateTimePosted)>
			<cfset PostDbObj.setDate(variables.blog.blogNow())>
				
			<!--- **********************************************************************************************
			When inserting new records, if the mediaId was sent, insert a post reference into the Media table. 
			Note: when updating records, the save media function handles this for us.
			*************************************************************************************************--->

			<cfif not arguments.postId and arguments.mediaId>
				<!--- Instantiate the media obj--->
				<cfset MediaDbObj = entityLoadByPK("Media", arguments.mediaId)>
				<!--- Insert the PostRef into the media table --->
				<cfset MediaDbObj.setPostRef(PostDbObj)>
				<!--- Save Media. --->
				<cfset EntitySave(MediaDbObj)>
					
				<!--- Also, insert the EnclosureMediaRef into the Post table. --->
				<cfset PostDbObj.setEnclosureMediaRef = MediaDbObj>
			</cfif><!---<cfif arguments.mediaId>--->
					
			<!--- **********************************************************************************************
			When inserting new records, if the mapId was sent, insert the post reference into the Map table. 
			Note: when updating records, the save map function does this for us.
			*************************************************************************************************--->
					
			<cfif not arguments.postId and arguments.mapId>
				<!--- Instantiate the media obj--->
				<cfset MapDbObj = entityLoadByPK("Map", arguments.mediaId)>
				<!--- Insert the PostRef into the media table --->
				<cfset MapDbObj.setPostRef(PostDbObj)>
				<!--- Save Media. --->
				<cfset EntitySave(MapDbObj)>
					
				<!--- Also, insert the EnclosureMediaRef into the Post table. --->
				<cfset PostDbObj.setEnclosureMapRef = MapDbObj>
			</cfif><!---<cfif arguments.mediaId>--->
					
			<!--- Finally, save the Post. --->
			<cfset EntitySave(PostDbObj)>
		</cftransaction>
					
		<!--- **********************************************************************************************
		Save post categories 
		*************************************************************************************************--->
		<cfif len(arguments.postCategories)>
			<cfset variables.blog.categories.savePostCategories(arguments.postId, arguments.postCategories) />
		</cfif>
					
		<!--- **********************************************************************************************
		Save post tags 
		*************************************************************************************************--->
		<cfif len(arguments.postTags)>
			<cfset variables.blog.tags.savePostTags(arguments.postId, arguments.postTags) />
		</cfif>

		<!--- **********************************************************************************************
		Save Page Collections membership - only meaningful for a Page, but always safe to call (an empty
		list on a Post is just a no-op replace-all).
		*************************************************************************************************--->
		<cfif isPage>
			<cfset variables.blog.pageCollections.setPageCollectionsForPost(arguments.postId, arguments.pageCollectionIdList) />
		</cfif>

		<!--- **********************************************************************************************
		Save the related posts
		*************************************************************************************************--->
		<!--- Get the posts that are related to this post before the related posts are changed. The cached pages of these posts have to be cleared too (see the flush at the end of this function), and the posts that are no longer related to this post would be lost after saving. --->
		<cfset previousRelatedPostIdList = getRelatedPostIdList(arguments.postId)>
		<cfset saveRelatedPosts(arguments.postId, arguments.relatedPosts) />

		<!--- **********************************************************************************************
		Clear html cache, and schedule potential future posts.
		*************************************************************************************************--->
					
		<!--- Email to the subscribers if this is a blog post--->
		<cfif arguments.emailSubscriber and postIsBlogPost(arguments.postId)>
			
			<!--- Email the post --->
			<cfinvoke component="#application.blog.posts#" method="sendPostEmailToSubscribers" returnvariable="emailSent">
				<cfinvokeargument name="postId" value="#arguments.postId#">
				<!--- Bypass any errors since the admin already confirmed that they want to send the email. --->
				<cfinvokeargument name="byPassErrors" value="true">
			</cfinvoke>

		</cfif><!---<cfif arguments.emailSubscriber>--->
			
		<!--- Handle future posts. --->
		<cfif dateCompare(dateTimePosted, variables.blog.blogNow()) is 1>
			
			<!--- Delete any previous tasks. --->
			<cftry>
				<cfschedule action="delete" task="schedulePost#URL.postId#">
				<cfcatch type="any"><cfset error="Task can't be found"></cfcatch>
			</cftry>
				
			<!--- To shedule the task to run at the correct date, translate the client date to the date on the server. The server may reside in a different time zone than the blog owner --->
			<cfset serverDateTime = application.blog.getServerDateTime(dateTimePosted)>
				
			<!--- Create a task to email and release the post in the future. --->
			<cfschedule action="update" 
				task="schedulePost#postId#" 
				operation="HTTPRequest"
				startDate="#dateFormat(serverDateTime)#" 
				startTime="#timeFormat(serverDateTime)#" 
				url="#application.blogHostUrl#/api/handleFuturePost.cfm?postId=#arguments.postId#" 
				interval="once">
		
		</cfif><!---<cfif dateCompare(getPost[1]["DatePosted"], variables.blog.blogNow()) is 1>--->
		
		<!--- Clear the cached html of this post (and the pods, cards and feeds that list it) whenever the post is saved. This must also be done when the post is not released: if the post was unreleased or edited, the html that was cached earlier would otherwise keep being shown. --->
		<cfset variables.blog.flushGalaxieCache(type='post', postId="#arguments.postId#", relatedPostIdList="#previousRelatedPostIdList#")>
		<!--- Tell the search engines when it's live now, or was live before (2026-11-11). --->
		<cfset variables.blog.indexNowAfter(arguments.postId, indexNowState)>
		<!--- The events (2026-11-22): published when it just went live, unpublished when it stopped being live, otherwise updated. --->
		<cfset liveAfter = postLiveState(arguments.postId)>
		<cfif liveAfter.live and not liveBefore.live>
			<cfset announce("post.published", { "postId": val(arguments.postId), "isPage": liveAfter.isPage })>
		<cfelseif liveBefore.live and not liveAfter.live>
			<cfset announce("post.unpublished", { "postId": val(arguments.postId), "isPage": liveAfter.isPage })>
		<cfelse>
			<cfset announce("post.updated", { "postId": val(arguments.postId), "isPage": liveAfter.isPage, "live": liveAfter.live })>
		</cfif>
						
		<cfreturn PostDbObj.getPostId()>

	</cffunction>
			
	<cffunction name="releaseFuturePosts" access="public" returnType="numeric" output="false"
			hint="Handles future posts">
		<cfargument name="postId" type="numeric" required="true">

		<cfif not postExists(arguments.postId)>
			<cfset variables.utils.throw("The post, '#arguments.postId#', does not exist.")>
		</cfif>

		<!--- **********************************************************************************************
		Release the post. 
		*************************************************************************************************--->
			
		<cftransaction>
			<!--- Load the entity. --->
			<cfset PostDbObj = entityLoad("Post", { postId = arguments.postId }, "true" )>
			<cfset PostDbObj.setReleased(true)>
			<cfset PostDbObj.setDate(variables.blog.blogNow())>		
			<!--- Save the Post. --->
			<cfset EntitySave(PostDbObj)>
		</cftransaction>
				
		<!--- **********************************************************************************************
		Send email
		*************************************************************************************************--->
				
		<cfinvoke component="#application.blog.posts#" method="sendPostEmailToSubscribers" returnvariable="emailSent">
			<cfinvokeargument name="postId" value="#arguments.postId#">
			<!--- Bypass any errors since the admin already confirmed that they want to send the email. --->
			<cfinvokeargument name="byPassErrors" value="true">
		</cfinvoke>
				
		<!--- Refresh the Galaxie Cache objects --->
		<cfset variables.blog.flushGalaxieCache(type='post', postId='#arguments.postId#')>
		<!--- It's live now: tell the search engines (2026-11-11). --->
		<cfset variables.blog.indexNowAfter(arguments.postId)>
		<cfset announce("post.published", { "postId": val(arguments.postId), "isPage": postLiveState(arguments.postId).isPage })>
						
		<cfreturn PostDbObj.getPostId()>

	</cffunction>

	<cffunction name="scheduleRelease" access="public" returnType="struct" output="false"
			hint="Schedules a post to release itself automatically at a future date/time, from the dedicated Schedule Release admin window (scheduleRelease.cfm) rather than only as a side effect of changing Date Posted on the main post form. Deliberately leaves Released false the whole time it's pending - releaseFuturePosts() (run by the cfschedule task this creates, same as the 'Handle future posts' block above) is what actually flips Released to true at the real release moment. Keeping Released false in the meantime means this window's own reschedule/cancel UI stays usable (it treats a Released post as already live and hides the scheduling form), and the post stays reliably hidden from the public site while pending regardless of how any given front-end query happens to treat a future DatePosted.">
		<cfargument name="postId" type="numeric" required="true">
		<cfargument name="releaseDateTime" type="date" required="true">

		<cfset var response = { success = false, errorMessage = "" }>
		<cfset var PostDbObj = "">
		<cfset var serverDateTime = "">

		<cfif not postExists(arguments.postId)>
			<cfset response.errorMessage = "The post, '#arguments.postId#', does not exist.">
			<cfreturn response>
		</cfif>

		<cfif dateCompare(arguments.releaseDateTime, variables.blog.blogNow()) is not 1>
			<cfset response.errorMessage = "Pick a date and time in the future.">
			<cfreturn response>
		</cfif>

		<!--- A live post that's scheduled again comes down until then (IndexNow, 2026-11-11). --->
		<cfset var indexNowState = variables.blog.indexNowBefore(arguments.postId)>
		<cftransaction>
			<cfset PostDbObj = entityLoad("Post", { postId = arguments.postId }, "true" )>
			<cfset PostDbObj.setReleased(false)>
			<cfset PostDbObj.setDatePosted(arguments.releaseDateTime)>
			<!--- The sort date follows (2026-11-20, owner): scheduled posts line up in the order they go out. --->
			<cfset PostDbObj.setBlogSortDate(arguments.releaseDateTime)>
			<cfset EntitySave(PostDbObj)>
		</cftransaction>

		<!--- Delete any previous task for this post before scheduling the new one, same as the savePost() "Handle future posts" block does. --->
		<cftry>
			<cfschedule action="delete" task="schedulePost#arguments.postId#">
			<cfcatch type="any"><cfset error="Task can't be found"></cfcatch>
		</cftry>

		<!--- Translate the client date to the date on the server, same as the savePost() block - the server may reside in a different time zone than the blog owner. --->
		<cfset serverDateTime = variables.blog.getServerDateTime(arguments.releaseDateTime)>

		<cfschedule action="update"
			task="schedulePost#arguments.postId#"
			operation="HTTPRequest"
			startDate="#dateFormat(serverDateTime)#"
			startTime="#timeFormat(serverDateTime)#"
			url="#application.blogHostUrl#/api/handleFuturePost.cfm?postId=#arguments.postId#"
			interval="once">

		<cfset variables.blog.flushGalaxieCache(type='post', postId="#arguments.postId#")>
		<cfset variables.blog.indexNowAfter(arguments.postId, indexNowState)>

		<cfset response.success = true>
		<cfreturn response>

	</cffunction>

	<cffunction name="cancelScheduledRelease" access="public" returnType="boolean" output="false"
			hint="Deletes a post's pending cfschedule release task, from the Schedule Release admin window. Deliberately leaves the Post row itself untouched (Released stays false, DatePosted stays whatever it was set to) - only the pending task goes away, matching the window's own 'The post itself was not changed' message.">
		<cfargument name="postId" type="numeric" required="true">

		<cfset var cancelled = false>

		<cftry>
			<cfschedule action="delete" task="schedulePost#arguments.postId#">
			<cfset cancelled = true>
			<cfcatch type="any"><cfset cancelled = false></cfcatch>
		</cftry>

		<cfreturn cancelled>

	</cffunction>

	<cffunction name="getScheduledReleaseInfo" access="public" returnType="struct" output="false"
			hint="Reads whether a post currently has a pending cfschedule release task (created by scheduleRelease() above, or by the savePost() 'Handle future posts' block), for the Schedule Release admin window to show current status instead of only working blind.">
		<cfargument name="postId" type="numeric" required="true">

		<cfset var info = { scheduled = false, startDate = "", startTime = "" }>
		<cfset var tasks = "">
		<cfset var getTask = "">

		<cfschedule action="list" result="tasks">

		<cfquery name="getTask" dbtype="query">
			SELECT StartDate, StartTime FROM tasks
			WHERE Task = <cfqueryparam value="schedulePost#arguments.postId#">
		</cfquery>

		<cfif getTask.recordCount>
			<cfset info.scheduled = true>
			<cfset info.startDate = dateFormat(getTask.startDate[1], "mmmm d, yyyy")>
			<cfset info.startTime = timeFormat(getTask.startTime[1], "h:mm tt")>
		</cfif>

		<cfreturn info>

	</cffunction>

	<cffunction name="savePostHeader" access="public" returnType="numeric" output="false"
			hint="Saves the post header.">
		<cfargument name="postId" type="numeric" required="false">
		<cfargument name="postHeader" type="string" required="false" default="">

		<cfif not postExists(arguments.postId)>
			<cfset variables.utils.throw("The post, '#arguments.postId#', does not exist.")>
		</cfif>

		<!--- **********************************************************************************************
		Populate the Post Header. 
		*************************************************************************************************--->
			
		<cftransaction>
			<!--- Load the entity. --->
			<cfset PostDbObj = entityLoad("Post", { postId = arguments.postId }, "true" )>
			<cfset PostDbObj.setPostHeader(arguments.postHeader)>
			<cfset PostDbObj.setDate(variables.blog.blogNow())>		
			<!--- Save the Post. --->
			<cfset EntitySave(PostDbObj)>
		</cftransaction>
						
		<cfreturn PostDbObj.getPostId()>

	</cffunction>
				
	<!--- **********************************************************************************************
		Populate the Post CSS. 
	*************************************************************************************************--->
				
	<cffunction name="savePostCss" access="public" returnType="numeric" output="false"
			hint="Saves the post CSS.">
		<cfargument name="postId" type="numeric" required="false">
		<cfargument name="postCss" type="string" required="false" default="">

		<cfif not postExists(arguments.postId)>
			<cfset variables.utils.throw("The post, '#arguments.postId#', does not exist.")>
		</cfif>
			
		<cftransaction>
			<!--- Load the entity. --->
			<cfset PostDbObj = entityLoad("Post", { postId = arguments.postId }, "true" )>
			<cfset PostDbObj.setCSS(arguments.postCss)>
			<cfset PostDbObj.setDate(variables.blog.blogNow())>		
			<!--- Save the Post. --->
			<cfset EntitySave(PostDbObj)>
		</cftransaction>
						
		<cfreturn PostDbObj.getPostId()>

	</cffunction>
			
	<cffunction name="savePostReadAccess" access="public" returnType="numeric" output="false"
			hint="Saves who can read a post (2026-11-20, the Visibility window in Edit Post): empty = everyone, members, or groups:,1,4,. The caller normalizes the value. Clears the post's cached html, since a cached page could otherwise keep showing the whole post to everyone.">
		<cfargument name="postId" type="numeric" required="true">
		<cfargument name="readAccess" type="string" required="false" default="">

		<cfif not postExists(arguments.postId)>
			<cfset variables.utils.throw("The post, '#arguments.postId#', does not exist.")>
		</cfif>

		<cftransaction>
			<cfset local.PostDbObj = entityLoad("Post", { postId = arguments.postId }, "true" )>
			<cfset local.PostDbObj.setReadAccess(arguments.readAccess)>
			<cfset local.PostDbObj.setDate(variables.blog.blogNow())>
			<cfset EntitySave(local.PostDbObj)>
		</cftransaction>

		<cfset variables.blog.flushGalaxieCache(type='post', postId='#arguments.postId#')>

		<cfreturn local.PostDbObj.getPostId()>
	</cffunction>

	<!--- **********************************************************************************************
		Populate the Post Javascript. 
	*************************************************************************************************--->
				
	<cffunction name="savePostJavaScript" access="public" returnType="numeric" output="false"
			hint="Saves the post JavaScript.">
		<cfargument name="postId" type="numeric" required="false">
		<cfargument name="postJavaScript" type="string" required="false" default="">

		<cfif not postExists(arguments.postId)>
			<cfset variables.utils.throw("The post, '#arguments.postId#', does not exist.")>
		</cfif>

		<cftransaction>
			<!--- Load the entity. --->
			<cfset PostDbObj = entityLoad("Post", { postId = arguments.postId }, "true" )>
			<cfset PostDbObj.setJavaScript(arguments.postJavaScript)>
			<cfset PostDbObj.setDate(variables.blog.blogNow())>		
			<!--- Save the Post. --->
			<cfset EntitySave(PostDbObj)>
		</cftransaction>
						
		<cfreturn PostDbObj.getPostId()>

	</cffunction>
				
	<!--- **********************************************************************************************
		Populate the Post Alias. 
	*************************************************************************************************--->
						
	<cffunction name="savePostAlias" access="public" returnType="numeric" output="false"
			hint="Saves the post alias.">
		<cfargument name="postId" type="numeric" required="false">
		<cfargument name="postAlias" type="string" required="false" default="">

		<cfif not postExists(arguments.postId)>
			<cfset variables.utils.throw("The post, '#arguments.postId#', does not exist.")>
		</cfif>
			
		<!--- The old address, for IndexNow (2026-11-11). --->
		<cfset var indexNowState = variables.blog.indexNowBefore(arguments.postId)>
		<cftransaction>
			<!--- Load the entity. --->
			<cfset PostDbObj = entityLoad("Post", { PostId = arguments.postId }, "true" )>
			<cfset PostDbObj.setPostAlias(variables.blog.fitAlias(arguments.postAlias))>
			<cfset PostDbObj.setDate(variables.blog.blogNow())>		
			<!--- Save the Post. --->
			<cfset EntitySave(PostDbObj)>
		</cftransaction>
				
		<!--- Refresh the Galaxie Cache post objects. This clears the cached page of this post and the related posts that link to it, the comments, the pods, cards and feeds that list the post. Note: this used to use the 'theme' type, which cleared the posts, bio, fonts, footers and menus of every theme. --->
		<cfset variables.blog.flushGalaxieCache(type='post', postId='#arguments.postId#')>
		<!--- The post may be a page, and the navigation menu (the header) and the footer may link to it using the alias. --->
		<cfset variables.blog.flushGalaxieCacheFiles(application.baseUrl & '/cache/header', 'topMenu')>
		<cfset variables.blog.flushGalaxieCacheFiles(application.baseUrl & '/cache/footer', 'footer')>
		<!--- A live post's new address, and its old one (2026-11-11). --->
		<cfset variables.blog.indexNowAfter(arguments.postId, indexNowState)>
						
		<cfreturn PostDbObj.getPostId()>

	</cffunction>
		
	<cffunction name="deletePost" access="public" returnType="void" output="false"
			hint="Replaces the deleteEntry function">
		<cfargument name="postId" type="numeric" required="true">

		<!--- A last copy, so it can be brought back for 30 days (Deleted posts and pages, 2026-11-18, PostRevisions.cfc). --->
		<cfset variables.blog.getPostRevisions().keepDeleted(arguments.postId, isDefined("session.userName") ? val(variables.blog.users.getUserIdByUserName(session.userName)) : 0)>

		<!--- Everyone's autosave of it goes too (2026-11-18). --->
		<cftry>
			<cfset variables.blog.getPostAutosave().discardPost(arguments.postId)>
			<cfcatch type="any"><cflog file="galaxieBlogErrors" type="warning" text="Post #arguments.postId# deleted, but its autosaves were not: #cfcatch.message#"></cfcatch>
		</cftry>

		<!--- Get the posts that are related to this post before the relations are deleted. The cached pages of these posts list this post, so they have to be cleared after the post is deleted. --->
		<cfset relatedPostIdList = getRelatedPostIdList(arguments.postId)>
		<!--- Where it was, if it was live, so the search engines can drop it (IndexNow, 2026-11-11). --->
		<cfset var indexNowState = variables.blog.indexNowBefore(arguments.postId)>

		<cftransaction>
			
			<!--- Load the post object --->
			<cfset PostDbObj = entityLoadByPK("Post", arguments.postId)>
			<!--- Remove the enclosures so that we don't get a constraint errors --->
			<cfset PostDbObj.setEnclosureMedia(javaCast("null",""))>
			<!---And set the enclosureCarousel to null--->
			<cfset PostDbObj.setEnclosureCarousel(javaCast("null",""))>
			<!--- Write those null enclosure references now, while the row still exists. Otherwise the change is only flushed after the HQL delete below, and Hibernate tries to update a row that is already gone (OptimisticLockException). --->
			<cfset ormFlush()>
				
			<!--- Load and delete any associated maps. We must do this from the child map object and can't perform this on the parent post object without causing constraint related errors --->
			<cfset MapDbObj = entityLoad("Map", { PostRef = PostDbObj } )>
			<!--- Do one or more maps exist? --->
			<cfif !isNull(MapDbObj) and isObject(MapDbObj)>
				<!--- Loop over the map array. There may be multiple map objects --->
				<cfloop index="i" item="Map" array="#MapDbObj#">
					<!--- Remove the postRef in the parent post table to bypass constraint errors --->
					<cfset Map.setPostRef(javaCast("null",""))>
				</cfloop>
			</cfif>
				
			<!--- Delete the post media --->
			<cfquery name="Data" dbtype="hql">
				DELETE FROM PostMedia
				WHERE 
					PostRef = #PostDbObj.getPostId()#
			</cfquery>
				
			<!--- Delete the associated post categories --->
			<cfquery name="Data" dbtype="hql">
				DELETE FROM PostCategoryLookup
				WHERE 
					PostRef = #PostDbObj.getPostId()#
			</cfquery>
					
			<!--- Delete the associated post categories --->
			<cfquery name="Data" dbtype="hql">
				DELETE FROM PostCategoryLookup
				WHERE 
					PostRef = #PostDbObj.getPostId()#
			</cfquery>
				
			<!--- Delete the rows that reference this post and were not handled above. Each one is a foreign key to Post, so the Post delete below fails with a constraint error while any of them still exist (this is what blocked the delete on a live post with reads). The read rows of this post's comments must go before the comments do. --->
			<cfquery name="Data" dbtype="hql">
				DELETE FROM CommentRead
				WHERE CommentRef IN (SELECT CommentId FROM Comment WHERE PostRef = #PostDbObj.getPostId()#)
			</cfquery>
			<cfquery name="Data" dbtype="hql">
				DELETE FROM PostRead
				WHERE PostRef = #PostDbObj.getPostId()#
			</cfquery>
			<cfquery name="Data" dbtype="hql">
				DELETE FROM PostRating
				WHERE PostRef = #PostDbObj.getPostId()#
			</cfquery>
			<cfquery name="Data" dbtype="hql">
				DELETE FROM PostRssFeed
				WHERE PostRef = #PostDbObj.getPostId()#
			</cfquery>
			<cfquery name="Data" dbtype="hql">
				DELETE FROM PostSubscriber
				WHERE PostRef = #PostDbObj.getPostId()#
			</cfquery>
			<cfquery name="Data" dbtype="hql">
				DELETE FROM PostTagLookup
				WHERE PostRef = #PostDbObj.getPostId()#
			</cfquery>

			<!--- Delete related posts. --->
			<cfquery name="Data" dbtype="hql">
				DELETE FROM RelatedPost
				WHERE 
					PostRef = #PostDbObj.getPostId()#
					OR RelatedPostRef = #PostDbObj.getPostId()#
			</cfquery>

			<!--- Delete the comments. --->
			<cfquery name="Data" dbtype="hql">
				DELETE FROM Comment
				WHERE 
					PostRef = #PostDbObj.getPostId()#
			</cfquery>
				
			<!--- Delete the visitor logs. --->
			<cfquery name="Data" dbtype="hql">
				DELETE FROM VisitorLog
				WHERE 
					PostRef = #PostDbObj.getPostId()#
			</cfquery>
					
			<!--- Remove the post's docs/page collection memberships. PageCollectionMemberLookup is managed with raw SQL (not an ORM entity), so the HQL deletes above don't reach it. Without this, deleted pages leave orphan rows that still count toward a collection. The table may be missing on a database that has never had page collections, so a failure here is ignored. --->
			<cftry>
				<cfquery name="Data" datasource="#application.dsn#">
					DELETE FROM PageCollectionMemberLookup
					WHERE PostRef = <cfqueryparam value="#arguments.postId#" cfsqltype="cf_sql_integer">
				</cfquery>
				<cfcatch type="any"></cfcatch>
			</cftry>

			<!--- Finally, delete the post record --->
			<cfquery name="Data" dbtype="hql">
				DELETE FROM Post
				WHERE 
					PostId = #PostDbObj.getPostId()#
			</cfquery>
			<!---<cfset EntityDelete(PostDbObj)>--->
				
			<!--- Delete the PostDbObj variable to ensure that the record doesn't stick around and is deleted from ORM memory. --->
			<cftry>
				<cfset void = structDelete( variables, "PostDbObj" )>
				<cfcatch type="Any"></cfcatch>
			</cftry>
			
		</cftransaction>
				
		<!--- Refresh the Galaxie Cache post objects, including the pages of the posts that were related to this post --->
		<cfset variables.blog.flushGalaxieCache(type='post', postId='#arguments.postId#', relatedPostIdList='#relatedPostIdList#')>
		<cfset variables.blog.indexNowAfter(arguments.postId, indexNowState, true)>
		<cfset announce("post.deleted", { "postId": val(arguments.postId)})>

	</cffunction>
				
	<!--- **********************************************************************************************
		Log that a post is read
	*************************************************************************************************--->
						
	<cffunction name="logPostRead" access="public" returnType="numeric" output="false"
			hint="Logs the user that read the post.">
		<cfargument name="postId" type="numeric" required="true">
		<cfargument name="AnonymousUserDbObj" type="any" required="false" hint="Pass in the anonymous user db object. It may already be available as it is loaded using the core logic template">
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var PostDbObj = "">
		<cfset var PostReadDbObj = "">
		<cfset var getAnonymousUser = "">
			
		<!--- Visitor Logging off (Blog Options): reads aren't saved (2026-10-28). --->
		<cfif not application.logVisitors>
			<cfreturn 0>
		</cfif>

		<!--- Load the post entity. --->
		<cfset PostDbObj = entityLoad("Post", { PostId = arguments.postId }, "true" )>

		<!--- Load the AnonymousUserDbObj object using the ip and user agent string --->
		<cfif !isDefined("arguments.AnonymousUserDbObj")>
			<!--- Get the primary key of the AnonymousUser user --->
			<cfset getAnonymousUser = application.blog.visitors.getAnonymousUser(ipAddress=application.blog.getIpAddress(),httpUserAgent=CGI.Http_User_Agent)>
			<!--- Load the db object --->
			<cfset AnonymousUserDbObj = entityLoadByPK("AnonymousUser", getAnonymousUser[1]["AnonymousUserId"])>
		</cfif>

		<!--- Create a new PostRead object --->
		<cfset PostReadDbObj = entityNew("PostRead")>
		<!--- Insert the data --->
		<cfset PostReadDbObj.setPostRef(PostDbObj)>
		<cfset PostReadDbObj.setAnonymousUserRef(AnonymousUserDbObj)>
		<cfset PostReadDbObj.setUserRef(AnonymousUserDbObj.getUserRef())>
		<cfset PostReadDbObj.setDate(now())>
		<cfset entitySave(PostReadDbObj)>
			
		<cfreturn 1>

	</cffunction>
				
	<cffunction name="postNeedsKendoCommercial" access="public" returntype="boolean" output="false"
			hint="Scans a post's content for anything that requires the Kendo UI Professional library rather than the much smaller Kendo Core. Used on the public-facing site when the DeferKendoCommercialOnPublicSite blog option is enabled, so a post only pulls in the larger Professional download when it actually needs it - see includes/templates/core/seoMetaTags.cfm. Keep this list of signatures up to date as more Professional-only widgets (Scheduler, Gantt, Spreadsheet, PivotGrid, TreeList, etc.) get used in posts - this is the one place that needs to change, rather than every call site.">
		<cfargument name="body" type="string" required="false" default="" hint="The post's Body">
		<cfargument name="moreBody" type="string" required="false" default="" hint="The post's MoreBody (content after a Read More break)">
		<cfargument name="javaScript" type="string" required="false" default="" hint="The post's JavaScript (the scripts above the post). A Kendo demo usually puts its grid there.">
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var i = "">
		<cfset var kendoProfessionalSignatures = "">
		<cfset var postContent = "">

		<!--- Add a signature here for every Kendo Professional-only widget that might be embedded in a post. A post embeds these by hand-writing the widget's init script directly (eg. $("#id").kendoGrid({...})), rather than through any structured wrapper element, so a plain substring check against the raw content is the only reliable signal. --->
		<cfset kendoProfessionalSignatures = [
			".kendoGrid("
		]>

		<!--- The post's JavaScript too (2026-12-06): posts that keep their grid script there loaded Kendo Core and the grid did not show. --->
		<cfset postContent = arguments.body & " " & arguments.moreBody & " " & arguments.javaScript>

		<cfloop from="1" to="#arrayLen(kendoProfessionalSignatures)#" index="i">
			<cfif findNoCase(kendoProfessionalSignatures[i], postContent)>
				<cfreturn true>
			</cfif>
		</cfloop>

		<cfreturn false>

	</cffunction>

	<cffunction name="postNeedsFullKendoCore" access="public" returntype="boolean" output="false"
			hint="Scans a post's content for a Kendo Core widget that is not in the small bundle that the public site loads (kendo.galaxie.public.min.js, see /assets/libs/kendoCore/build-galaxie-bundle.sh). Returns true if the post needs the full Kendo Core bundle (kendo.ui.core.min.js). Keep the list of widgets in the bundle up to date: it is the PUBLIC list in build-galaxie-bundle.sh. Note: this is only used with Kendo Core, a post that needs Kendo Professional is handled by postNeedsKendoCommercial().">
		<cfargument name="postContent" type="string" required="false" default="" hint="The text of the post to scan: the Body, MoreBody, JavaScript and PostHeader">

		<!--- The widgets in the public bundle. The plugin names that are only used by Galaxie Blog directives and the extended dialogs (ExtAlertDialog, etc) are also fine. --->
		<cfset var bundledWidgets = "Window,Validator,PanelBar,ResponsivePanel,Pager,Calendar,Menu,MultiSelect,Splitter,Animate,Stop,Destroy,Widget,Commercial,SourceLocation,Source">
		<cfset var bundledDataRoles = "window,validator,panelbar,responsivepanel,pager,calendar,menu,multiselect,splitter">
		<cfset var match = "">
		<cfset var widgetName = "">
		<cfset var dataRolePrefix = 'data-role\s*=\s*["'']?'>

		<!--- Widgets that are called with jQuery ($("#id").kendoTabStrip()) or read by name (.data("kendoTabStrip")), and the widget classes that are used directly (kendo.ui.TabStrip) --->
		<cfloop array="#reMatch('kendo[A-Z][A-Za-z]*', arguments.postContent)#" index="match">
			<cfset widgetName = right(match, len(match) - 5)>
			<cfif not listFind(bundledWidgets, widgetName) and left(widgetName, 3) neq "Ext">
				<cfreturn true>
			</cfif>
		</cfloop>
		<cfloop array="#reMatch('kendo\.ui\.[A-Z][A-Za-z]*', arguments.postContent)#" index="match">
			<cfset widgetName = listLast(match, ".")>
			<cfif not listFind(bundledWidgets, widgetName) and left(widgetName, 3) neq "Ext" and widgetName neq "progress">
				<cfreturn true>
			</cfif>
		</cfloop>
		<!--- The widgets that are created with the data-role attribute --->
		<cfloop array="#reMatchNoCase(dataRolePrefix & '[a-z]+', arguments.postContent)#" index="match">
			<cfset widgetName = lCase(reReplaceNoCase(match, dataRolePrefix, ''))>
			<cfif not listFind(bundledDataRoles, widgetName)>
				<cfreturn true>
			</cfif>
		</cfloop>

		<cfreturn false>

	</cffunction>

	<!--- //***********************************************************************************************
			Post Content Inspection Functions
	//*************************************************************************************************--->

	<!--- We can now use cfincludes and other stuff in the post. I put this into a function as I anticipate that this methodology will be used for other purposes other than a cfinclude.  --->
	<cffunction name="inspectPostContentForXmlKeywords" access="public" returntype="string"
			hint="Determines if there is any action needed if the post content contains certain keywords. Returns a list of keywords if the xml keyword has been found.">
		<cfargument name="postContent" required="yes" hint="Pass in the post body">
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var xmlKeyWords = "">

		<!--- Preset the var as an empty string. --->
		<cfset xmlKeyWords="">
				
		<!--- 
		Notes: as of version 3, all of these are placed in the PostHeader column.
		Some may wonder why I chose this weird format for the directives. Prior to version 3 I needed to include these tags in the actual post, and the original method allowed me to hide the tags and code from being displayed. Using <cfincludeTemplate>path</cfincludeTemplate> would show the content between the tags (ie path) and it was quick to deploy. However, in version 3 I don't need to display these tags in the actual post and am instead putting them in a different column in the database. 
		--->
		<!--- Use a cfinclude. --->
		<cfif arguments.postContent contains "<cfincludeTemplate:" or arguments.postContent contains "<cfincludeTemplate>">
			<cfif xmlKeyWords eq "">
				<cfset xmlKeyWords = "cfincludeTemplate">
			<cfelse>
				<cfset xmlKeyWords = xmlKeyWords & "," & "cfincludeTemplate">
			</cfif>
		</cfif>
					
		<!--- Kendo Commercial. Note: the next two keyword items are new and does not need support using the original directive format with the colon --->
		<!--- A Galaxie 5 scene as the post's hero (2026-10-19, assets/js/galaxieScene.js): <galaxieScene>name</galaxieScene>. --->
		<cfif arguments.postContent contains "<galaxieScene>">
			<cfset xmlKeyWords = listAppend(xmlKeyWords, "galaxieScene")>
		</cfif>
		<cfif arguments.postContent contains "<kendoCommercial>">
			<!--- Get the social media image description if available. --->
			<cfif xmlKeyWords eq "">
				<cfset xmlKeyWords = "kendoCommercial">
			<cfelse>
				<cfset xmlKeyWords = xmlKeyWords & "," & "kendoCommercial">
			</cfif>
		</cfif>
		<cfif arguments.postContent contains "<kendoSourceLocation>">
			<!--- Get the social media image description if available. --->
			<cfif xmlKeyWords eq "">
				<cfset xmlKeyWords = "kendoSourceLocation">
			<cfelse>
				<cfset xmlKeyWords = xmlKeyWords & "," & "kendoSourceLocation">
			</cfif>
		</cfif>

		<!--- Meta tags. --->
		<cfif arguments.postContent contains "<titleMetaTag:" or arguments.postContent contains "<titleMetaTag>">
			<!--- Get the social media image description if available. --->
			<cfif xmlKeyWords eq "">
				<cfset xmlKeyWords = "titleMetaTag">
			<cfelse>
				<cfset xmlKeyWords = xmlKeyWords & "," & "titleMetaTag">
			</cfif>
		</cfif>
		<cfif arguments.postContent contains "<descMetaTag:" or arguments.postContent contains "<descMetaTag>">
			<!--- Get the social media image description if available. --->
			<cfif xmlKeyWords eq "">
				<cfset xmlKeyWords = "descMetaTag">
			<cfelse>
				<cfset xmlKeyWords = xmlKeyWords & "," & "descMetaTag">
			</cfif>
		</cfif>

		<!--- Social media sharing. --->
		<!--- Images --->
		<cfif arguments.postContent contains "<facebookImageUrlMetaData:" or arguments.postContent contains "<facebookImageUrlMetaData>">
			<!--- Get the social media image description if available. --->
			<cfif xmlKeyWords eq "">
				<cfset xmlKeyWords = "facebookImageUrlMetaData">
			<cfelse>
				<cfset xmlKeyWords = xmlKeyWords & "," & "facebookImageUrlMetaData">
			</cfif>
		</cfif>
		<cfif arguments.postContent contains "<twitterImageUrlMetaData:" or arguments.postContent contains "<twitterImageUrlMetaData>">
			<!--- Get the social media image description if available. --->
			<cfif xmlKeyWords eq "">
				<cfset xmlKeyWords = "twitterImageUrlMetaData">
			<cfelse>
				<cfset xmlKeyWords = xmlKeyWords & "," & "twitterImageUrlMetaData">
			</cfif>
		</cfif>	

		<!--- Media --->
		<cfif arguments.postContent contains "<facebookVideoUrlMetaData:" or arguments.postContent contains "<facebookVideoUrlMetaData>">
			<!--- Get the facebook video url if available. --->
			<cfif xmlKeyWords eq "">
				<cfset xmlKeyWords = "facebookVideoUrlMetaData">
			<cfelse>
				<cfset xmlKeyWords = xmlKeyWords & "," & "facebookVideoUrlMetaData">
			</cfif>
		</cfif>
		<cfif arguments.postContent contains "<twitterVideoUrlMetaData:" or arguments.postContent contains "<twitterVideoUrlMetaData>">
			<!--- Get the twitter video url if available. If this argument is set, the twitter card will change from 'summary_large_image' to 'player'. --->
			<cfif xmlKeyWords eq "">
				<cfset xmlKeyWords = "twitterVideoUrlMetaData">
			<cfelse>
				<cfset xmlKeyWords = xmlKeyWords & "," & "twitterVideoUrlMetaData">
			</cfif>
		</cfif>	

		<!--- Custom social media description (I am not using this in Gregory's Blog yet) --->
		<cfif arguments.postContent contains "<socialMediaDescMetaData:" or arguments.postContent contains "<socialMediaDescMetaData>">
			<!--- Get the social media image description if available. --->
			<cfif xmlKeyWords eq "">
				<cfset xmlKeyWords = "socialMediaDescMetaData">
			<cfelse>
				<cfset xmlKeyWords = xmlKeyWords & "," & "socialMediaDescMetaData">
			</cfif>
		</cfif>

		<!--- Media player arguments --->
		<cfif arguments.postContent contains "<videoType:" or arguments.postContent contains "<videoType>">
			<!--- The video type will be either video/mp4, video/webm, audio/mp3, audio/ogg, YouTube, or Vimeo --->
			<cfif xmlKeyWords eq "">
				<cfset xmlKeyWords = "videoType">
			<cfelse>
				<cfset xmlKeyWords = xmlKeyWords & "," & "videoType">
			</cfif>
		</cfif>
		<!--- The image on top of the video when it does not play. --->
		<cfif arguments.postContent contains "<videoPosterImageUrl:" or arguments.postContent contains "<videoPosterImageUrl>">
			<!--- Get the social media image description if available. --->
			<cfif xmlKeyWords eq "">
				<cfset xmlKeyWords = "videoPosterImageUrl">
			<cfelse>
				<cfset xmlKeyWords = xmlKeyWords & "," & "videoPosterImageUrl">
			</cfif>
		</cfif>
		<cfif arguments.postContent contains "<smallVideoSourceUrl:" or arguments.postContent contains "<smallVideoSourceUrl>">
			<!--- We are supplying different sizes to fit the device. --->
			<cfif xmlKeyWords eq "">
				<cfset xmlKeyWords = "smallVideoSourceUrl">
			<cfelse>
				<cfset xmlKeyWords = xmlKeyWords & "," & "smallVideoSourceUrl">
			</cfif>
		</cfif>
		<cfif arguments.postContent contains "<mediumVideoSourceUrl:" or arguments.postContent contains "<mediumVideoSourceUrl>">
			<!--- We are supplying different sizes to fit the device. --->
			<cfif xmlKeyWords eq "">
				<cfset xmlKeyWords = "mediumVideoSourceUrl">
			<cfelse>
				<cfset xmlKeyWords = xmlKeyWords & "," & "mediumVideoSourceUrl">
			</cfif>
		</cfif>
		<cfif arguments.postContent contains "<largeVideoSourceUrl:" or arguments.postContent contains "<largeVideoSourceUrl>">
			<!--- We are supplying different sizes to fit the device. --->
			<cfif xmlKeyWords eq "">
				<cfset xmlKeyWords = "largeVideoSourceUrl">
			<cfelse>
				<cfset xmlKeyWords = xmlKeyWords & "," & "largeVideoSourceUrl">
			</cfif>
		</cfif>
		<!--- Video captions --->
		<cfif arguments.postContent contains "<videoCaptionsUrl:" or arguments.postContent contains "<videoCaptionsUrl>">
			<!--- Supply the link to the WebVTT file --->
			<cfif xmlKeyWords eq "">
				<cfset xmlKeyWords = "videoCaptionsUrl">
			<cfelse>
				<cfset xmlKeyWords = xmlKeyWords & "," & "videoCaptionsUrl">
			</cfif>
		</cfif>
		<!--- Set videoCrossOrigin to true when using media outside of your own site. --->
		<cfif arguments.postContent contains "<videoCrossOrigin:" or arguments.postContent contains "<videoCrossOrigin>">
			<!--- Get the cross origin property --->
			<cfif xmlKeyWords eq "">
				<cfset xmlKeyWords = "videoCrossOrigin">
			<cfelse>
				<cfset xmlKeyWords = xmlKeyWords & "," & "videoCrossOrigin">
			</cfif>
		</cfif>

		<!--- The next two blocks, videoWidthMetaData and videoHeightMetaData, apply to both facebook and twitter. --->
		<cfif arguments.postContent contains "<videoWidthMetaData:" or arguments.postContent contains "<videoWidthMetaData>">
			<!--- Get the width. --->
			<cfif xmlKeyWords eq "">
				<cfset xmlKeyWords = "videoWidthMetaData">
			<cfelse>
				<cfset xmlKeyWords = xmlKeyWords & "," & "videoWidthMetaData">
			</cfif>
		</cfif>
		<cfif arguments.postContent contains "<videoHeightMetaData:" or arguments.postContent contains "<videoHeightMetaData>">
			<!--- meta data. --->
			<cfif xmlKeyWords eq "">
				<cfset xmlKeyWords = "videoHeightMetaData">
			<cfelse>
				<cfset xmlKeyWords = xmlKeyWords & "," & "videoHeightMetaData">
			</cfif>
		</cfif>	

		<!--- YouTube  --->
		<cfif arguments.postContent contains "<youTubeUrl:" or arguments.postContent contains "<youTubeUrl>">
			<!--- Get the url. --->
			<cfif xmlKeyWords eq "">
				<cfset xmlKeyWords = "youTubeUrl">
			<cfelse>
				<cfset xmlKeyWords = xmlKeyWords & "," & "youTubeUrl">
			</cfif>
		</cfif>	

		<!--- Vimeo  --->
		<cfif arguments.postContent contains "<vimeoVideoId:" or arguments.postContent contains "<vimeoVideoId>">
			<!--- Get the url. --->
			<cfif xmlKeyWords eq "">
				<cfset xmlKeyWords = "vimeoVideoId">
			<cfelse>
				<cfset xmlKeyWords = xmlKeyWords & "," & "vimeoVideoId">
			</cfif>
		</cfif>	

		<!--- Structured data (Not used yet) --->
		<cfif arguments.postContent contains "<articleStructuredOrgLogoUrl:" or arguments.postContent contains "<articleStructuredOrgLogoUrl>">
			<!--- Include the full path to the org logo. The org logo should be 112x112px at a minimum. --->
			<cfif xmlKeyWords eq "">
				<cfset xmlKeyWords = "articleStructuredOrgLogoUrl">
			<cfelse>
				<cfset xmlKeyWords = xmlKeyWords & "," & "articleStructuredOrgLogoUrl">
			</cfif>
		</cfif>
		<!--- Google prefers to have 3 images: a 16/9 image, 4/3 and a 1/1.  --->
		<cfif arguments.postContent contains "<includeGoogleStructuredImage16_9:" or arguments.postContent contains "<includeGoogleStructuredImage16_9>">
			<!--- The 16x9 image is 1200 pixels wide and 675 wide. The Image.cfc will autormatically create this image when making a post and save it to the /enclosures/google/16_9 directory if it can.  --->
			<cfif xmlKeyWords eq "">
				<cfset xmlKeyWords = "includeGoogleStructuredImage16_9">
			<cfelse>
				<cfset xmlKeyWords = xmlKeyWords & "," & "includeGoogleStructuredImage16_9">
			</cfif>
		</cfif>
		<cfif arguments.postContent contains "<includeGoogleStructuredImage4_3:" or arguments.postContent contains "<includeGoogleStructuredImage4_3>">
			<!--- The 16x9 image is 1100 pixels wide and 825 wide. The Image.cfc will autormatically create this image when making a post and save it to the /enclosures/google/4_3 directory if it can.  --->
			<cfif xmlKeyWords eq "">
				<cfset xmlKeyWords = "includeGoogleStructuredImage4_3">
			<cfelse>
				<cfset xmlKeyWords = xmlKeyWords & "," & "includeGoogleStructuredImage4_3">
			</cfif>
		</cfif>
		<cfif arguments.postContent contains "<includeGoogleStructuredImage1_1:" or arguments.postContent contains "<includeGoogleStructuredImage1_1>">
			<!--- The 16x9 image is 630 pixels wide and 630 wide. The Image.cfc will autormatically create this image when making a post and save it to the /enclosures/google/1_1 directory if it can.  --->
			<cfif xmlKeyWords eq "">
				<cfset xmlKeyWords = "includeGoogleStructuredImage1_1">
			<cfelse>
				<cfset xmlKeyWords = xmlKeyWords & "," & "includeGoogleStructuredImage1_1">
			</cfif>
		</cfif>

		<!--- Return it. --->
		<cfreturn xmlKeyWords>

	</cffunction>
					
	<cffunction name="getXmlKeywordStruct" access="public" returnType="any" output="false"
			hint="Gets the XML keywords from the post header">
		<cfargument name="postHeader" type="string" required="false" default="">
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var cfincludePath = "">
		<cfset var largeVideoSourceUrl = "">
		<cfset var mediumVideoSourceUrl = "">
		<cfset var smallVideoSourceUrl = "">
		<cfset var videoCaptionsUrl = "">
		<cfset var videoCrossOrigin = "">
		<cfset var videoDirective = "">
		<cfset var videoPosterImageUrl = "">
		<cfset var videoType = "">
		<cfset var vimeoVideoId = "">
		<cfset var xmlKeywords = "">
		<cfset var youTubeUrl = "">

		<!--- Inspect they xml keywords for directives. --->
		<cfset xmlKeywords = application.blog.posts.inspectPostContentForXmlKeywords(postHeader)>
		<!---<cfoutput>xmlKeywords: #xmlKeywords#</cfoutput>--->
			
		<!--- Preset vars --->
		<cfscript>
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
		</cfscript>

		<!--- Get all of the xml keywords --->
		<!--- Cfinclude. This takes precedent above the enclosure and post. If an include was made, no other post content will be displayed --->
		<cfif findNoCase("cfincludeTemplate", xmlKeywords) gt 0>
			<!--- Inject the include. Note: there is no enclosure or body here. --->
			<cfset cfincludePath = application.blog.posts.getXmlKeywordValue(postHeader, 'cfincludeTemplate')>
		<cfelse><!---<cfif findNoCase("cfincludeTemplate", xmlKeywords) gt 0>--->

			<!--- Handle video directives. --->				
			<!--- Determine if there are video related directives --->
			<cfif findNoCase("videoType", xmlKeywords) gt 0> 
				<cfset videoType = application.blog.posts.getXmlKeywordValue(postHeader, 'videoType')>
				<cfset videoDirective = true>
			</cfif>
			<cfif findNoCase("youTubeUrl", xmlKeywords) gt 0> 
				<cfset youTubeUrl = application.blog.posts.getXmlKeywordValue(postHeader, 'youTubeUrl')>
				<cfset videoDirective = true>
			</cfif>
			<cfif findNoCase("vimeoVideoId", xmlKeywords) gt 0> 
				<cfset vimeoVideoId = application.blog.posts.getXmlKeywordValue(postHeader, 'vimeoVideoId')>
				<cfset videoDirective = true>
			</cfif>
			<cfif findNoCase("videoPosterImageUrl", xmlKeywords) gt 0> 
				<cfset videoPosterImageUrl = application.blog.posts.getXmlKeywordValue(postHeader, 'videoPosterImageUrl')>
				<cfset videoDirective = true>
			</cfif>	
			<cfif findNoCase("smallVideoSourceUrl", xmlKeywords) gt 0> 
				<cfset smallVideoSourceUrl = application.blog.posts.getXmlKeywordValue(postHeader, 'smallVideoSourceUrl')>
				<cfset videoDirective = true>
			</cfif>
			<cfif findNoCase("mediumVideoSourceUrl", xmlKeywords) gt 0> 
				<cfset mediumVideoSourceUrl = application.blog.posts.getXmlKeywordValue(postHeader, 'mediumVideoSourceUrl')>
				<cfset videoDirective = true>
			</cfif>
			<cfif findNoCase("largeVideoSourceUrl", xmlKeywords) gt 0> 
				<cfset largeVideoSourceUrl = application.blog.posts.getXmlKeywordValue(postHeader, 'largeVideoSourceUrl')>
				<cfset videoDirective = true>
			</cfif>
			<cfif findNoCase("videoCaptionsUrl", xmlKeywords) gt 0> 
				<cfset videoCaptionsUrl = application.blog.posts.getXmlKeywordValue(postHeader, 'videoCaptionsUrl')>
				<cfset videoDirective = true>
			</cfif>
			<cfif findNoCase("videoCrossOrigin", xmlKeywords) gt 0> 
				<cfset videoCrossOrigin = application.blog.posts.getXmlKeywordValue(postHeader, 'videoCrossOrigin')>
				<cfset videoDirective = true>
			</cfif>
		</cfif>

		<!--- Preset vars and create a structure --->

		<cfscript>			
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
		</cfscript>

		<cfreturn xmlKeywordsStruct>

	</cffunction>

	<cffunction name="getXmlKeywordValue" access="public" output="false" returntype="string" 
			hint="Gets the variable in one of our xml strings.">
		<cfargument name="postContent" required="yes" hint="The post content is typically 'RendererObj.renderBody(body,mediaPath)'.">
		<cfargument name="xmlKeyword" required="yes" hint="Grab the keyword from the inspectPostContent function.">
		<cfargument name="xmlVersion" required="no" default="2" hint="I changed the structure to a more standard format on version 2.">
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var error = "">
		<cfset var keyWordEndPos = "">
		<cfset var keyWordEndString = "">
		<cfset var keyWordStartPos = "">
		<cfset var keyWordStartString = "">
		<cfset var keyWordValue = "">
		<cfset var keyWordValueStartPos = "">
		<cfset var valueCount = "">
		
		<cfparam name="keyWordValue" default="">
			
		<cfif xmlVersion eq 2>
			<!--- Get the keyword using jSoup --->
			<cfobject component="#application.jsoupComponentPath#" name="JSoupObj">
			<cfset keyWordValue = JSoupObj.getTagFromPost(postContent,xmlKeyword)>
		
		<cfelse>
			<!---Get the keyword by the string position--->
			<cftry>

				<!--- Set the strings that we're searching for. --->
				<cfset keyWordStartString = "<" & arguments.xmlKeyword & ">">
				<cfset keyWordEndString = "</" & arguments.xmlKeyword & ">">

				<!--- Find the start and end position of the keywords. --->
				<cfset keyWordStartPos = findNoCase(keyWordStartString, arguments.postContent)>
				<cfset keyWordEndPos = findNoCase(keyWordEndString, arguments.postContent)>
				<!--- Add the lengh of the keyword to get the proper start position. --->
				<cfset keyWordValueStartPos = keyWordStartPos + len(keyWordStartString)>
				<!--- And determine the count --->
				<cfset valueCount = keyWordEndPos - keyWordValueStartPos>
				<!---<cfoutput>#keyWordStartString# #keyWordEndString# StartPos:#keyWordValueStartPos# EndPos:#keyWordEndPos# count:#valueCount#</cfoutput>--->
				<!--- Get the value in the xml string. --->
				<cfset keyWordValue = mid(arguments.postContent, keyWordValueStartPos, valueCount)>
				<!---<cfoutput>keyWordValue:#keyWordValue#</cfoutput>--->

				<cfcatch type="any">
					<cfset error = cfcatch.detail>
				</cfcatch>

			</cftry>
					
		</cfif>

		<!--- Return the value --->
		<cfreturn keyWordValue>

	</cffunction>

								
	<!---******************************************************************************************************** 
		Related posts
	*********************************************************************************************************--->
						
	<cffunction name="saveRelatedPost" access="public" returnType="string" output="false"
			hint="Checks to see if both the post and related post exists, and if they don't , inserts a new relatedPost record. Use this if you have a one to one relationship between a post and a related post.">
		<cfargument name="postId" type="numeric" required="true" />
		<cfargument name="relatedPostId" type="string" required="true" hint="This can be either one or more related post id's"/>
		
		<!--- I put in a debugging carriage as the logic was getting obnoxious. Set output to true when debugging. --->
		<cfset debug = 0>
		
		<!--- Determine if the record exists --->
		<cfquery name="getRelatedPost" dbtype="hql">
			SELECT new Map (
				Post.PostId as PostId,
				RelatedPost.PostId as RelatedPostId
			)
			FROM Post as Post
			JOIN Post.RelatedPosts as RelatedPost
			WHERE Post.PostId = <cfqueryparam value="#arguments.postId#" cfsqltype="cf_sql_integer" maxlength="35" />
			AND RelatedPost.PostId = <cfqueryparam value="#arguments.relatedPostId#" cfsqltype="cf_sql_integer" maxlength="35" />
		</cfquery>
		<cfif debug>
			getRelatedPost: <cfdump var="#getRelatedPost#"><br/>
		</cfif>
		
		<cfif arrayLen(getRelatedPost)>
			<!--- Return the relatedPostId --->
			<cfset relatedPostId = getRelatedPost[1]["RelatedPostId"]>
		<cfelse>
			<cftransaction>
				<!--- Create a new related post entity. --->
				<cfset RelatedPostObj = entityNew("RelatedPost")>
				<!--- We need to use primitive datatypes to set the arguments since this is a link table with no relationships --->
				<cfset RelatedPostObj.setPostRef(arguments.postId)>
				<cfset RelatedPostObj.setRelatedPostRef(arguments.relatedPostId)>
				<cfset RelatedPostObj.setDate(variables.blog.blogNow())>
				<!--- Save it. --->
				<cfset entitySave(RelatedPostObj)>
				<cfset relatedPostId = RelatedPostObj.getRelatedPostId()>
			</cftransaction>
		</cfif>
		
		<cfreturn relatedPostId>
	
	</cffunction>

	<cffunction name="saveRelatedPosts" access="public" returnType="string" output="false"
			hint="Checks to see if there are any related posts to delete from the database, and then inserts new related posts if necessary. Send in the postId and one or more related post Id's. Note: this was designed to keep the current relatedPostId and to have one post and one or more relalated posts. It does not work if you have multiple posts sent in that are the same.">
		<cfargument name="postId" type="numeric" required="true" />
		<cfargument name="relatedPosts" type="string" required="true" hint="This can be either one or more related post id's"/>
		
		<!--- I put in a debugging carriage as the logic was getting obnoxious. Set output to true when debugging. --->
		<cfset debug = 0>
		<!--- Create a list of current posts found in the database. --->
		<cfparam name="local.currentRelatedPosts" type="string" default="">
		<!--- Create a var to hold the records that need to be deleted. --->
		<cfparam name="local.deleteRelatedPostList" type="string" default=""> 
		
		<!--- Load the Post entity for the given postId. We will need this later to perform inserts --->
		<cfset PostDbObj = entityLoadByPk("Post", arguments.postId)>
		<cfif debug>
			PostId: #arguments.postId# title: #PostDbObj.getTitle()#<br/>
		</cfif>
		
		<!--- **********************************************************************************************
		Are there related posts to delete?
		*************************************************************************************************--->
		
		<!--- Loop through the related posts and see if the current data matches what is in the list before we delete anything. The original logic deleted everything and reinserted what was in the arguments. I don't  want to do this as I would like to keep the key sequence somewhat relevant. --->
		
		<!--- Determine if this post Id exists in the related posts. This query will not return the postId if there is *not* a related post. --->
		<cfquery name="getRelatedPostId" dbtype="hql">
			SELECT new Map (
				RelatedPost.PostId as RelatedPostId
			)
			FROM Post as Post
			JOIN Post.RelatedPosts as RelatedPost
			WHERE Post.PostId = <cfqueryparam value="#arguments.postId#" cfsqltype="cf_sql_integer" maxlength="35" />
		</cfquery>
		<cfif debug>
			Current Related Posts Obj: <cfdump var="#getRelatedPostId#"><br/>
		</cfif>
		
		<!--- Create some lists to determine if we need to delete records from the db. --->
		<cfif arrayLen(getRelatedPostId)>
			
			<!--- Loop through the database records --->
			<cfloop from="1" to="#arrayLen(getRelatedPostId)#" index="i">
				<!--- Create a list of the current posts. --->
				<cfset currentRelatedPosts = listAppend(currentRelatedPosts, getRelatedPostId[i]["RelatedPostId"])>
			</cfloop>
			<cfif debug>
				Current Related Posts List: #currentRelatedPosts#<br/>
			</cfif>
				
			<!--- **********************************************************************************************
			Should we delete some of the current related posts?
			*************************************************************************************************--->
			<cfloop list="#currentRelatedPosts#" item="currentRelatedPost"> 
				<cfif debug>
					<cfoutput>
						currentRelatedPost: #currentRelatedPost#<br/>
						listFind(arguments.relatedPosts,currentRelatedPost): #listFind(arguments.relatedPosts,currentRelatedPost)#<br/>
					</cfoutput>
				</cfif>
				<!--- See if the related post is in the supplied arguments. If it was not found, delete it. --->
				<cfif listFind(arguments.relatedPosts,currentRelatedPost) eq 0>
					<!--- Create a list of related posts to delete. --->
					<cfset deleteRelatedPostList = listAppend(deleteRelatedPostList, currentRelatedPost)>
				</cfif>
			</cfloop>
			<cfif debug>
				Delete Related Post List: <cfdump var="#deleteRelatedPostList#"><br/>
			</cfif>
		</cfif><!---<cfif arrayLen(getRelatedPostId)>--->
			
		<cfif len(deleteRelatedPostList)>
			<!--- Delete any records that are not in the supplied related post list if they were found. --->
			<cfquery name="deleteRelatedPosts" dbtype="hql">
				DELETE FROM RelatedPost
				WHERE PostRef IN (#deleteRelatedPostList#)
			</cfquery>
		</cfif>
			
		<!--- **********************************************************************************************
		Are there new related posts to insert?
		*************************************************************************************************--->
		<cfif debug>	
			<cfoutput>relatedPosts: #arguments.relatedPosts# currentRelatedPosts: #currentRelatedPosts#</cfoutput><br/>
		</cfif>
		
		<!--- Now, we need to go the other way and see if new related posts should be inserted into the db. --->
		<cfloop list="#arguments.relatedPosts#" index="relatedPost">
			
			<!--- Note: the relatedPost can't be paramaritized using a cfqueryparam here so I am setting a cfparam instead. --->
			<cfparam name="local.relatedPost" type="integer" default="#relatedPost#">
				
			<cfif debug>
				listFind(currentRelatedPosts, relatedPost): <cfoutput>#listFind(currentRelatedPosts, relatedPost)#</cfoutput><br/>
			</cfif>
				
			<!--- If it does not exist, insert the new related post. --->
			<cfif listFind(currentRelatedPosts, relatedPost) eq 0>
				<cfif debug>
					relatedPostNotFound for <cfoutput>#relatedPost#</cfoutput><br/>
				</cfif>
				<cftransaction>
					<!--- Get the Post object for the *related post*. Note: this is a manually built link table with no defined relationships (ie. one-to-one, many-to-many etc) as it is assumed that the relationship will automatically be a many-to-many. Since there is no defined relationships, we can't use objects here to populate the columns. Instead, we need to use primitive datatypes, in this case, and integer. --->

					<!--- Create a new related post entity. --->
					<cfset RelatedPostObj = entityNew("RelatedPost")>
					<!--- We need to use primitive datatypes to set the arguments since this is a link table with no relationships --->
					<cfset RelatedPostObj.setPostRef(arguments.postId)>
					<cfset RelatedPostObj.setRelatedPostRef(relatedPost)>
					<cfset RelatedPostObj.setDate(variables.blog.blogNow())>
					<!--- Save it. --->
					<cfset entitySave(RelatedPostObj)>
				</cftransaction>
			</cfif><!---<cfif listFind(currentRelatedPosts, relatedPost) eq 0>--->
					
		</cfloop><!---<cfloop list="#arguments.relatedPosts#" index="relatedPost">--->

	</cffunction>
						
	<!---******************************************************************************************************** 
		JSON LD
	*********************************************************************************************************--->
	
	<cffunction name="cleanJsonLd" access="public" returnType="string" output="false" 
			hint="Cleans a JSON LD string by removing the HTML that we use to prettify the string.">
		<cfargument name="jsonLd" type="string" required="true" default="">
			
		<!--- We need to clean up the html and other special characters from the json ---> 
		<!--- Remove non breaking spaces --->
		<cfset jsonLd = replaceNoCase(jsonLd, '&nbsp;', '', "all")>
		<!--- Remove page breaks --->
		<cfset jsonLd = replaceNoCase(jsonLd, '<br/>', '', "all")>
		<cfset jsonLd = replaceNoCase(jsonLd, '<br>', '', "all")>
		<!--- And replace the HTML colons that we use when prettifying the string. --->
		<cfset jsonLd = replaceNoCase(arguments.jsonLd, '&##58;', ':', 'all')>
			
		<cfreturn jsonLd>
			
	</cffunction>
						
	<cffunction name="saveJsonLd" access="public" returnType="boolean" output="false" hint="Saves a JSON LD in the Post.JsonLd column.">
		<cfargument name="postId" type="string" required="true" default="">
		<cfargument name="jsonLd" type="string" required="true" default="">
			
		<cftransaction>
			<!--- Load the post entity --->
			<cfset PostDbObj = entityLoadByPk("Post", arguments.postId)>

			<!--- Create a new related post entity. --->
			<cfset PostDbObj.setJsonLd(jsonLd)>
			<cfset PostDbObj.setDate(variables.blog.blogNow())>
			<!--- Save it. --->
			<cfset entitySave(PostDbObj)>
		</cftransaction>
				
		<cfreturn true>
			

	</cffunction>
</cfcomponent>
