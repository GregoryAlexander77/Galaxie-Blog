<cfcomponent displayName="IndexNow" output="false" hint="Tells search engines that support IndexNow (Bing, Yandex, Seznam, Naver and others) when a post or page goes live, changes, or comes down, so they look again soon instead of on their next crawl (2026-11-11, owner 11-09).">

<!---
	How it works (https://www.indexnow.org):
	- The blog has a key: 32 letters and digits, made the first time it's needed and kept in the settings (BlogEventSetting, post 0).
	  The same key is written to <key>.txt in the blog's own folder, so the search engines can see that the blog really sent it.
	  A blog in a folder (www.example.com/blog/) can only send addresses inside that folder, which is where its posts are.
	- When a post or page that is live (released, not removed, its date not in the future) is saved, released, renamed, or taken
	  down, its address goes to api.indexnow.org, which passes it to every search engine that takes part. A new address and the
	  old one both go when the address changed. Google doesn't take part; its sitemap does that job.
	- It runs in the background (cfthread), so a save never waits for it and never fails because of it. Each send is one line in
	  the galaxieIndexNow log (galaxieIndexNow.log in the ColdFusion or Lucee logs folder).
	- The same address isn't sent again within 10 minutes (saving a post three times in a row sends it once).
	- Nothing is sent from a test site (localhost, a private address, a name with no dot, .local or .test).
	- On by default for a new blog (the installer saves indexNow=1); an updated blog is off until the box in Blog Options,
	  Search Engines, is checked.

	Callers take a snapshot before the change and pass it back after: snapshot(postId) then changed(postId, snapshot).
--->

<cffunction name="isOn" access="public" returntype="boolean" output="false">
	<cfreturn application.events.getSetting(0, "indexNow", "0") eq "1">
</cffunction>

<cffunction name="isProduction" access="public" returntype="boolean" output="false" hint="Blog Settings, Is Production (2026-11-18): a development site never tells the search engines anything.">
	<cfreturn application.blog.isProductionSite()>
</cffunction>

<cffunction name="setOn" access="public" returntype="void" output="false">
	<cfargument name="on" type="boolean" required="true">
	<!--- Not on a development site (Blog Settings, Is Production unchecked). --->
	<cfif arguments.on and not isProduction()><cfset arguments.on = false></cfif>
	<cfset application.events.setSetting(0, "indexNow", arguments.on ? "1" : "0")>
	<cfif arguments.on>
		<cftry>
			<cfset getKey()>
			<cfcatch type="any"><cflog file="galaxieIndexNow" type="warning" text="Turned on, but the key file could not be written: #cfcatch.message#"></cfcatch>
		</cftry>
	</cfif>
</cffunction>

<cffunction name="getKey" access="public" returntype="string" output="false" hint="The blog's key, made the first time; makes sure <key>.txt is in the blog's folder.">
	<cfset var key = application.events.getSetting(0, "indexNowKey", "")>
	<cfset var path = "">
	<cfif not reFind("^[A-Za-z0-9]{32}$", key)>
		<cflock name="galaxieIndexNowKey_#application.applicationName#" type="exclusive" timeout="10">
			<cfset key = application.events.getSetting(0, "indexNowKey", "")>
			<cfif not reFind("^[A-Za-z0-9]{32}$", key)>
				<cfset key = lCase(replace(createUUID(), "-", "", "all"))>
				<cfset application.events.setSetting(0, "indexNowKey", key)>
			</cfif>
		</cflock>
	</cfif>
	<cfset path = keyFilePath(key)>
	<!--- Readable by everyone (644): on Linux a file Lucee writes can come out 600, and then the web server answers the search engines'
	key check with 403 Forbidden and every send is refused. A key file written before this fix gets its mode set once per start. --->
	<cfif not fileExists(path)>
		<cffile action="write" file="#path#" output="#key#" charset="utf-8" addnewline="false" mode="644">
	<cfelseif not structKeyExists(variables, "keyFileModeChecked")>
		<cftry><cfset fileSetAccessMode(path, "644")><cfcatch type="any"></cfcatch></cftry>
	</cfif>
	<cfset variables.keyFileModeChecked = true>
	<cfreturn key>
</cffunction>

<cffunction name="keyFilePath" access="private" returntype="string" output="false">
	<cfargument name="key" type="string" required="true">
	<cfreturn reReplace(application.rootDirectoryPath, "[\\/]+$", "") & "/" & arguments.key & ".txt">
</cffunction>

<cffunction name="keyFileUrl" access="public" returntype="string" output="false">
	<cfreturn reReplace(application.blogHostUrl, "/+$", "") & "/" & getKey() & ".txt">
</cffunction>

<cffunction name="isTestSite" access="public" returntype="boolean" output="false" hint="True for an address the search engines can't reach: nothing is sent from it.">
	<cfset var host = lCase(reReplace(reReplace(application.blogHostUrl, "^[a-zA-Z]+://", ""), "[:/].*$", ""))>
	<cfreturn not find(".", host) or reFind("^(localhost|127\.|10\.|192\.168\.|172\.(1[6-9]|2[0-9]|3[01])\.|0\.)", host) or reFind("\.(local|test|localhost|internal)$", host)>
</cffunction>

<cffunction name="snapshot" access="public" returntype="struct" output="false" hint="Before a change: whether the post is live now, and its address.">
	<cfargument name="postId" type="numeric" required="true">
	<cfset var state = { live: false, url: "" }>
	<cftry>
		<cfset state = liveState(arguments.postId)>
		<cfcatch type="any"></cfcatch>
	</cftry>
	<cfreturn state>
</cffunction>

<cffunction name="changed" access="public" returntype="void" output="false" hint="After a change: sends the address (and the old one, if it changed) when the post is live now or was live before. Never throws.">
	<cfargument name="postId" type="numeric" required="true">
	<cfargument name="before" type="struct" required="false" default="#{ live: false, url: '' }#">
	<cfargument name="gone" type="boolean" required="false" default="false" hint="True when the post was deleted: only the old address is sent.">
	<cfset var after = { live: false, url: "" }>
	<cfset var urls = []>
	<cftry>
		<cfif not isOn()><cfreturn></cfif>
		<cfif not arguments.gone><cfset after = liveState(arguments.postId)></cfif>
		<cfif after.live and len(after.url)><cfset arrayAppend(urls, after.url)></cfif>
		<!--- The old address when it was live and isn't the same one: it now redirects, or says not found. --->
		<cfif (arguments.before.live ?: false) and len(arguments.before.url ?: "") and not arrayFind(urls, arguments.before.url)>
			<cfset arrayAppend(urls, arguments.before.url)>
		</cfif>
		<cfif arrayLen(urls)><cfset send(urls)></cfif>
		<cfcatch type="any">
			<cflog file="galaxieIndexNow" type="warning" text="Post #arguments.postId#: not sent: #cfcatch.message#">
		</cfcatch>
	</cftry>
</cffunction>

<cffunction name="liveState" access="private" returntype="struct" output="false">
	<cfargument name="postId" type="numeric" required="true">
	<cfset var q = queryExecute("
		SELECT PostId, IsPage, PostAlias, DatePosted, Released, Remove FROM Post WHERE PostId = :postId AND BlogRef = :blogId",
		{ postId = { value = arguments.postId, cfsqltype = "cf_sql_integer" }, blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" } },
		{ datasource = application.dsn })>
	<cfset var live = false>
	<cfif not q.recordCount or not len(q.PostAlias)><cfreturn { live: false, url: "" }></cfif>
	<cfset live = isBoolean(q.Released) and q.Released and not (isBoolean(q.Remove) and q.Remove)
		and (not isDate(q.DatePosted) or q.DatePosted lte application.blog.blogNow())>
	<cfreturn { live: live, url: application.blog.makeLink(isPage = q.IsPage, postAlias = q.PostAlias, datePosted = q.DatePosted) }>
</cffunction>

<cffunction name="send" access="public" returntype="void" output="false" hint="Sends addresses in the background. Skips a test site, and an address sent in the last 10 minutes.">
	<cfargument name="urls" type="array" required="true">
	<cfargument name="endpoint" type="string" required="false" default="https://api.indexnow.org/indexnow" hint="Another address only for testing.">
	<cfset var fresh = []>
	<cfset var address = "">
	<cfset var host = "">
	<cfif not isProduction() and arguments.endpoint eq "https://api.indexnow.org/indexnow">
		<cflog file="galaxieIndexNow" type="information" text="not sent (not a production site, see Blog Settings): #arrayToList(arguments.urls, ' ')#">
		<cfreturn>
	</cfif>
	<cfif isTestSite() and arguments.endpoint eq "https://api.indexnow.org/indexnow">
		<cflog file="galaxieIndexNow" type="information" text="not sent (test site, the search engines can't reach it): #arrayToList(arguments.urls, ' ')#">
		<cfreturn>
	</cfif>
	<cflock name="galaxieIndexNowRecent_#application.applicationName#" type="exclusive" timeout="5">
		<cfif not structKeyExists(application, "galaxieIndexNowRecent")><cfset application.galaxieIndexNowRecent = {}></cfif>
		<cfloop array="#arguments.urls#" index="address">
			<cfif not structKeyExists(application.galaxieIndexNowRecent, address) or dateDiff("n", application.galaxieIndexNowRecent[address], now()) gte 10>
				<cfset arrayAppend(fresh, address)>
				<cfset application.galaxieIndexNowRecent[address] = now()>
			</cfif>
		</cfloop>
		<!--- Keep the list short. --->
		<cfif structCount(application.galaxieIndexNowRecent) gt 200><cfset application.galaxieIndexNowRecent = {}></cfif>
	</cflock>
	<cfif not arrayLen(fresh)><cfreturn></cfif>
	<cfset host = lCase(reReplace(reReplace(application.blogHostUrl, "^[a-zA-Z]+://", ""), "[:/].*$", ""))>
	<cfthread action="run" name="galaxieIndexNow_#createUUID()#" urls="#fresh#" endpoint="#arguments.endpoint#" host="#host#" key="#getKey()#" keyLocation="#keyFileUrl()#">
		<cfset thread.result = {}>
		<cftry>
			<cfhttp url="#attributes.endpoint#" method="post" timeout="15" result="thread.result" charset="utf-8">
				<cfhttpparam type="header" name="Content-Type" value="application/json; charset=utf-8">
				<cfhttpparam type="body" value="#serializeJSON({ 'host': attributes.host, 'key': attributes.key, 'keyLocation': attributes.keyLocation, 'urlList': attributes.urls })#">
			</cfhttp>
			<!--- 200 sent, 202 sent (the key is still being checked), 400 bad request, 403 the key file wasn't found, 422 an address
			isn't on this site, 429 too many. --->
			<cflog file="galaxieIndexNow" type="information" text="#left(thread.result.statusCode ?: 'no answer', 3)# #arrayToList(attributes.urls, ' ')#">
			<cfcatch type="any">
				<cflog file="galaxieIndexNow" type="warning" text="failed (#cfcatch.message#): #arrayToList(attributes.urls, ' ')#">
			</cfcatch>
		</cftry>
	</cfthread>
</cffunction>

</cfcomponent>
