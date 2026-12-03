<!--- description: Galaxie 5.2: adds the columns for who can read a post, who can send a form, and the member groups that bookings and products give, and fills in the home page settings on blogs from before 4.8. --->
<!--- DatabaseUpdater.cfc's ensureColumns() adds only what is missing; ORM may already have added it when the blog restarted. The
tables for member groups, passkeys, autosaves, revisions and notifications are made the first time they are used. --->
<cfset ensureColumns("Post", [ { name: "ReadAccess", length: 255 } ])>
<cfset ensureColumns("BookingType", [ { name: "MemberGroupAccess", length: 50 } ])>
<cfset ensureColumns("Product", [ { name: "MemberGroupAccess", length: 50 } ])>
<cfset ensureColumns("WebForm", [ { name: "SendAccess", length: 20 } ])>

<!--- The home page settings 4.8 added, empty on a blog from before 4.8 until Configure Homepage is used: the latest posts, as on a new blog. --->
<cfloop list="HomepageShowPages,HomepageShowCollections,HomepageShowBlogPosts" item="homepageColumn">
	<cfset ormExecuteQuery("UPDATE BlogOption SET #homepageColumn# = :homepageDefault WHERE #homepageColumn# IS NULL", { homepageDefault: javacast("boolean", homepageColumn eq "HomepageShowBlogPosts") })>
</cfloop>
<cfloop list="HomepagePageIdList,HomepageCollectionIdList" item="homepageColumn">
	<cfset ormExecuteQuery("UPDATE BlogOption SET #homepageColumn# = :blank WHERE #homepageColumn# IS NULL", { blank: "" })>
</cfloop>

<!--- New posts are emailed only to subscribers who confirmed their address. The link in the confirm email didn't work in older versions,
so real readers may not be confirmed: say so once, here. Nobody is confirmed for them (bots subscribe too). --->
<cfset unconfirmedSubscribers = ormExecuteQuery("SELECT count(*) FROM Subscriber WHERE SubscriberVerified = :off OR SubscriberVerified IS NULL", { off: javacast("boolean", false) }, true)>
<cfif unconfirmedSubscribers gt 0>
	<cfset addToLog("#unconfirmedSubscribers# of your subscribers haven't confirmed their email address, and new posts are now emailed only to the ones who have. The link in the confirm email didn't work in some older versions, so open People, Subscribers and check Verified for the readers you know are real.")>
</cfif>
