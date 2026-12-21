<!--- The ORDER BY for blog.cfc getPost (2026-10-27): shared by its two queries (see getPost). Included inside a cfquery, so it runs in getPost's own scope. --->
<!--- cfoutput: an included template only evaluates #...# inside cfoutput, even within the caller's cfquery. --->
<cfoutput>
		<!--- Newest first by the date the post went live (2026-12-14): the feeds and the plugins' "recent posts" (Fediverse, Auto-post).
		Sort Date (BlogSortDate) is how the home page is ordered: a post given a later sort date stays at the top of the home page, and
		on galaxieblog.org four posts from 2019-2022 led the RSS feed and Integrations > Fediverse > Recent posts. --->
		<cfif structKeyExists(arguments.params, "newestFirst") and arguments.params.newestFirst eq true>
				ORDER BY Post.DatePosted DESC, Post.PostId DESC
		<cfelseif arguments.showPopularPosts>
				ORDER BY NumViews/(CASE WHEN (#hqlDate("month", "now")#-#hqlDate("month", "DatePosted")#+12*(#hqlDate("year", "now")#-#hqlDate("year", "DatePosted")#)+1) < 1 THEN 1 ELSE (#hqlDate("month", "now")#-#hqlDate("month", "DatePosted")#+12*(#hqlDate("year", "now")#-#hqlDate("year", "DatePosted")#)+1) END) #arguments.params.orderByDir#
		<cfelse>
			<cfif arguments.showPromoteAtTopOfQuery>
				ORDER BY Post.Promote DESC, Post.BlogSortDate DESC, Post.DatePosted #arguments.params.orderByDir#
			<cfelse>
				ORDER BY Post.BlogSortDate DESC, #arguments.params.orderBy# #arguments.params.orderByDir#
			</cfif>
		</cfif>
			<!--- ORDER BY #arguments.params.orderBy# #arguments.params.orderByDir# --->
</cfoutput>
