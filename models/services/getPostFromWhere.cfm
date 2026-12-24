<!--- The FROM and WHERE for blog.cfc getPost (2026-10-27): shared by its two queries (see getPost). Included inside a cfquery, so it runs in getPost's own scope. --->
<!--- cfoutput: an included template only evaluates #...# inside cfoutput, even within the caller's cfquery. --->
<cfoutput>
			FROM Post as Post 
			<!--- UserRef is the actual database foreign key pointing to the Users table. --->
			LEFT JOIN Post.UserRef as User
			<!--- EnclosureMedia is the psuedo object based key in Post.cfc that points to the Media table. --->
			LEFT JOIN Post.EnclosureMedia as Enclosure
			<!--- We need to traverse the Post.EnclosureMedia object to get to the MimeTypeRef and MediaType objects --->
			LEFT JOIN Enclosure.MediaTypeRef as MediaType  
			LEFT JOIN Enclosure.MimeTypeRef as MimeType
			<!--- Get the Enclosure Map (there can only be one) --->
			LEFT JOIN Post.EnclosureMap as EnclosureMap
			<!--- Get the carousel, there is only one --->
			LEFT JOIN Post.EnclosureCarousel as EnclosureCarousel
			WHERE 0=0
			<cfif !arguments.showPages or !arguments.showBlogPosts>
				<!--- Determine if blog posts or layers should be shown. I will only filter if one of the arguments is false --->
				<cfif arguments.showPages>
					AND Post.IsPage = <cfqueryparam value="1" cfsqltype="cf_sql_bit">
				<cfelse>
					AND (Post.IsPage = <cfqueryparam value="0" cfsqltype="cf_sql_bit"> OR IsPage IS NULL)
				</cfif>
				<cfif arguments.showBlogPosts>
					AND Post.IsBlogPost = <cfqueryparam value="1" cfsqltype="cf_sql_bit">
				<cfelse>
					AND (Post.IsBlogPost = <cfqueryparam value="0" cfsqltype="cf_sql_bit"> OR IsBlogPost IS NULL)
				</cfif>
			</cfif><!---<cfif arguments.showPages and arguments.showBlogPosts>--->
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
			<cfif structKeyExists(arguments.params,"byCat") and arguments.params.byCat neq 'all'>
				AND Post.PostId IN (
					SELECT PostCategoryLookup.PostRef.PostId
					FROM PostCategoryLookup as PostCategoryLookup
					WHERE PostCategoryLookup.CategoryRef.CategoryId IN (#replaceNoCase(arguments.params.byCat,'all,','')#)
				)
			</cfif>
			<cfif structKeyExists(arguments.params,"byTag") and arguments.params.byTag neq 'all'>
				AND Post.PostId IN (
					SELECT PostTagLookup.PostRef.PostId
					FROM PostTagLookup as PostTagLookup
					WHERE PostTagLookup.TagRef.TagId IN (#replaceNoCase(arguments.params.byTag,'all,','')#)
				)
			</cfif>
			<!--- A custom feed (2026-12-14, CustomFeeds.cfc): a post with ANY of these categories OR ANY of these tags (byCat and byTag
			above need both), and in the main feed (Include in feed); or a post picked into this feed in Edit Post (feedAdd), but never one
			picked out of it (feedDrop). Only whole numbers get into the query. --->
			<cfif structKeyExists(arguments.params,"customFeed") or structKeyExists(arguments.params,"anyCat") or structKeyExists(arguments.params,"anyTag")>
				<cfset anyCatList = reReplace(reReplace(arguments.params.anyCat ?: "", "[^0-9,]", "", "all"), ",{2,}|^,|,$", "", "all")>
				<cfset anyTagList = reReplace(reReplace(arguments.params.anyTag ?: "", "[^0-9,]", "", "all"), ",{2,}|^,|,$", "", "all")>
				<cfset feedAddList = reReplace(reReplace(arguments.params.feedAdd ?: "", "[^0-9,]", "", "all"), ",{2,}|^,|,$", "", "all")>
				<cfset feedDropList = reReplace(reReplace(arguments.params.feedDrop ?: "", "[^0-9,]", "", "all"), ",{2,}|^,|,$", "", "all")>
				AND ((
					<cfif structKeyExists(arguments.params,"customFeed")>(Post.DisplayOnRss IS NULL OR Post.DisplayOnRss = <cfqueryparam value="1" cfsqltype="cf_sql_bit">)<cfelse>1 = 1</cfif>
					<cfif len(anyCatList) or len(anyTagList)>
					AND (1 = 0
						<cfif len(anyCatList)>OR Post.PostId IN (SELECT PostCategoryLookup.PostRef.PostId FROM PostCategoryLookup as PostCategoryLookup WHERE PostCategoryLookup.CategoryRef.CategoryId IN (#anyCatList#))</cfif>
						<cfif len(anyTagList)>OR Post.PostId IN (SELECT PostTagLookup.PostRef.PostId FROM PostTagLookup as PostTagLookup WHERE PostTagLookup.TagRef.TagId IN (#anyTagList#))</cfif>
					)
					</cfif>
				)<cfif len(feedAddList)> OR Post.PostId IN (#feedAddList#)</cfif>)
				<cfif len(feedDropList)>AND Post.PostId NOT IN (#feedDropList#)</cfif>
			</cfif>
			<cfif structKeyExists(arguments.params,"byPosted")>
				AND User.UserName =  <cfqueryparam value="#arguments.params.byPosted#" cfsqltype="cf_sql_varchar" maxlength="50" list=true>
			</cfif>
			<cfif structKeyExists(arguments.params,"searchTerms")>
				<cfscript>
					if (not structKeyExists(arguments.params, "don'tlogsearch")) {
						variables.blog.visitors.logSearch(arguments.params.searchTerms);
					}
					// A members-only post (2026-11-19) is found only by someone who can read it, by its title too (2026-12-17): the results name it.
					local.searchAccess = structKeyExists(application, "members") ? application.members.searchAccess() : { all: false, members: false, groupIds: "" };
				</cfscript>
				<cfif not local.searchAccess.all>AND (Post.ReadAccess IS NULL OR Post.ReadAccess = ''<cfif local.searchAccess.members> OR Post.ReadAccess = 'members'<cfloop list="#local.searchAccess.groupIds#" index="local.searchGroupId"> OR Post.ReadAccess LIKE '%,#int(local.searchGroupId)#,%'</cfloop></cfif>)</cfif>
				AND (
					<!--- SQL Server (2026-12-21): the text columns are Unicode, and LIKE on Unicode text is slow there, so the posts that
					match are found first (Posts.cfc searchPostIdsSqlServer) and the query keeps those. --->
					<cfif (application.databaseType ?: "") eq "sqlServer">
						Post.PostId IN (#searchPostIdsSqlServer(arguments.params.searchTerms)#)
					<cfelse>
						Post.Title LIKE <cfqueryparam value="%#arguments.params.searchTerms#%" cfsqltype="cf_sql_varchar">
						OR Post.Body LIKE <cfqueryparam value="%#arguments.params.searchTerms#%" cfsqltype="cf_sql_varchar">
						OR Post.MoreBody LIKE <cfqueryparam value="%#arguments.params.searchTerms#%" cfsqltype="cf_sql_varchar">
					</cfif>
				)
			</cfif>
			<!--- By entry passes a single postId in the URL --->
			<cfif structKeyExists(arguments.params,"byEntry")>
				AND Post.PostId = <cfqueryparam value="#arguments.params.byEntry#" cfsqltype="cf_sql_varchar" maxlength="35">
			</cfif>
			<!--- The postIdList is sent in manually and is used to get the related posts at the bottom of a post --->
			<cfif len(arguments.postIdList)>
				AND Post.PostId IN (<cfqueryparam value="#arguments.postIdList#" cfsqltype="cf_sql_varchar" list="Yes">)
			</cfif>
			<!--- Languages (5.35): on a blog with more than one, lists show the page's language only, and an address finds the post in its
			own language. Not for a post asked for by its id (byEntry, postIdList), nor with params.anyLanguage. A language that isn't
			shown yet counts too: its posts stay out of the main language's lists. The last case: a post by its id for a visitor
			(params.shownLanguagesOnly), related posts and the sitemap leave out the posts of a hidden language. --->
			<cfif application.blog.hasExtraLanguages() and not structKeyExists(arguments.params,"byEntry") and not len(arguments.postIdList) and not structKeyExists(arguments.params,"anyLanguage")>
				<cfif len(application.blog.getPageLanguageCode())>
					AND Post.Language = <cfqueryparam value="#application.blog.getPageLanguageCode()#" cfsqltype="cf_sql_varchar" maxlength="20">
				<cfelse>
					AND (Post.Language IS NULL OR Post.Language = '' OR Post.Language = <cfqueryparam value="#application.blog.getTranslations().getMain().code#" cfsqltype="cf_sql_varchar" maxlength="20">)
				</cfif>
			<cfelseif len(arguments.postIdList) or structKeyExists(arguments.params,"anyLanguage") or structKeyExists(arguments.params,"shownLanguagesOnly")>
				#application.blog.shownLanguagesHql()#
			</cfif>
			<cfif structKeyExists(arguments.params,"byAlias")>
				AND Post.PostAlias = <cfqueryparam value="#left(arguments.params.byAlias,100)#" cfsqltype="cf_sql_varchar" maxlength="100">
			</cfif>
			<!--- Date operations --->
			<cfif structKeyExists(arguments.params,"byDay")>
				AND #hqlDate("day", "Post.DatePosted")# = <cfqueryparam value="#arguments.params.byDay#" cfsqltype="integer">
			</cfif>
			<cfif structKeyExists(arguments.params,"byMonth")>
				AND #hqlDate("month", "Post.DatePosted")# = <cfqueryparam value="#arguments.params.byMonth#" cfsqltype="integer">
			</cfif>
			<cfif structKeyExists(arguments.params,"byYear")>
				AND #hqlDate("year", "Post.DatePosted")# = <cfqueryparam value="#arguments.params.byYear#" cfsqltype="integer">
			</cfif>
			<cfif not arguments.showPendingPosts>
				AND Post.Released = <cfqueryparam cfsqltype="cf_sql_bit" value="1">
			</cfif>
				<!--- Make sure we get posts with complete data --->
				AND Post.Title IS NOT NULL
				AND Post.DatePosted IS NOT NULL
				AND Post.BlogRef.BlogId = #application.BlogDbObj.getBlogId()#
</cfoutput>
