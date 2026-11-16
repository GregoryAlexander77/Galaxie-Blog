<cfcomponent displayName="NotificationSettings" output="false" hint="Which notifications each admin user wants (2026-11-16, owner): one row per kind turned OFF in UserNotificationSetting, so everything is on until someone turns it off. Set in the user's own User Profile (Notifications panel); read when their pages load (includes/templates/tailEndScripts.cfm), where the browser skips the kinds they turned off. The notifications themselves come from blog.cfc adminActivity on the admin:activity live-update channel.">

	<!--- The kinds, in the order the User Profile lists them. The key is the event's kind (blog.cfc adminActivity). --->
	<cfset variables.kinds = [
		{ key: "comment", label: "New comments" },
		{ key: "follow", label: "Someone follows a post's comments" },
		{ key: "subscriber", label: "New subscribers" },
		{ key: "postEmail", label: "A post was emailed to the subscribers" },
		{ key: "cfblogs", label: "A post of yours is on cfblogs.org" },
		{ key: "booking", label: "New bookings" },
		{ key: "signup", label: "Event sign-ups" },
		{ key: "order", label: "Shop orders" },
		{ key: "form", label: "Form messages" },
		{ key: "errors", label: "Errors on the site" }
	]>

	<cffunction name="init" access="public" returntype="any" output="false">
		<cfreturn this>
	</cffunction>

	<cffunction name="getKinds" access="public" returntype="array" output="false" hint="[{ key, label }], in the order they're listed.">
		<cfreturn duplicate(variables.kinds)>
	</cffunction>

	<cffunction name="getOff" access="public" returntype="array" output="false" hint="The kinds this user turned off. Empty (everything on) when none, or when anything goes wrong.">
		<cfargument name="userId" type="numeric" required="true">
		<cfset var rows = "">
		<cfset var off = []>
		<cfif arguments.userId lte 0><cfreturn off></cfif>
		<cftry>
			<cfset ensureTable()>
			<cfset rows = queryExecute("SELECT Kind FROM UserNotificationSetting WHERE BlogRef = :blogId AND UserRef = :userId AND IsOn = :off",
				{ blogId = { value = blogId(), cfsqltype = "cf_sql_integer" }, userId = { value = arguments.userId, cfsqltype = "cf_sql_integer" }, off = { value = 0, cfsqltype = "cf_sql_bit" } })>
			<cfloop query="rows"><cfset arrayAppend(off, rows.Kind)></cfloop>
			<cfcatch type="any"></cfcatch>
		</cftry>
		<cfreturn off>
	</cffunction>

	<cffunction name="getForUser" access="public" returntype="array" output="false" hint="Every kind with whether it's on for this user: [{ key, label, on }].">
		<cfargument name="userId" type="numeric" required="true">
		<cfset var off = getOff(arguments.userId)>
		<cfset var list = []>
		<cfset var kind = "">
		<cfloop array="#variables.kinds#" index="kind">
			<cfset arrayAppend(list, { "key": kind.key, "label": kind.label, "on": not arrayFindNoCase(off, kind.key) })>
		</cfloop>
		<cfreturn list>
	</cffunction>

	<cffunction name="save" access="public" returntype="void" output="false" hint="Saves which kinds are on for this user: a row for each one turned off; the others have none.">
		<cfargument name="userId" type="numeric" required="true">
		<cfargument name="onKeys" type="string" required="true" hint="A comma list of the kinds that are on. Unknown keys are ignored.">
		<cfset var kind = "">
		<cfset ensureTable()>
		<cftransaction>
			<cfset queryExecute("DELETE FROM UserNotificationSetting WHERE BlogRef = :blogId AND UserRef = :userId",
				{ blogId = { value = blogId(), cfsqltype = "cf_sql_integer" }, userId = { value = arguments.userId, cfsqltype = "cf_sql_integer" } })>
			<cfloop array="#variables.kinds#" index="kind">
				<cfif not listFindNoCase(arguments.onKeys, kind.key)>
					<cfset queryExecute("INSERT INTO UserNotificationSetting (BlogRef, UserRef, Kind, IsOn, Date) VALUES (:blogId, :userId, :kind, :off, :now)",
						{ blogId = { value = blogId(), cfsqltype = "cf_sql_integer" }, userId = { value = arguments.userId, cfsqltype = "cf_sql_integer" },
						  kind = { value = kind.key, cfsqltype = "cf_sql_varchar" }, off = { value = 0, cfsqltype = "cf_sql_bit" }, now = { value = now(), cfsqltype = "cf_sql_timestamp" } })>
				</cfif>
			</cfloop>
		</cftransaction>
	</cffunction>

	<cffunction name="blogId" access="private" returntype="numeric" output="false">
		<cfreturn application.BlogDbObj.getBlogId()>
	</cffunction>

	<cffunction name="ensureTable" access="private" returntype="void" output="false" hint="Creates UserNotificationSetting the first time it's needed, once per application start.">
		<cfset var updater = "">
		<cfif structKeyExists(application, "notificationSettingsTableReady")>
			<cfreturn>
		</cfif>
		<cflock name="galaxieNotificationSettingsTable_#application.applicationName#" type="exclusive" timeout="30">
			<cfif not structKeyExists(application, "notificationSettingsTableReady")>
				<cfset updater = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".common.cfc.DatabaseUpdater" : "common.cfc.DatabaseUpdater").init(application.rootDirectoryPath, application.blogIniPath)>
				<cfif not len(application.databaseType ?: "")>
					<cfset application.databaseType = getProfileString(application.blogIniPath, "default", "databaseType")>
				</cfif>
				<cfset updater.createTableIfMissing("UserNotificationSetting", {
					sqlServer: "CREATE TABLE UserNotificationSetting (UserNotificationSettingId INT IDENTITY(1,1) NOT NULL PRIMARY KEY, BlogRef INT NOT NULL, UserRef INT NOT NULL, Kind NVARCHAR(30) NOT NULL, IsOn BIT NOT NULL, Date DATETIME NOT NULL)",
					mySql: "CREATE TABLE UserNotificationSetting (UserNotificationSettingId INT NOT NULL AUTO_INCREMENT PRIMARY KEY, BlogRef INT NOT NULL, UserRef INT NOT NULL, Kind VARCHAR(30) NOT NULL, IsOn BIT NOT NULL, Date DATETIME NOT NULL) DEFAULT CHARSET=utf8mb4",
					postgre: "CREATE TABLE UserNotificationSetting (UserNotificationSettingId SERIAL PRIMARY KEY, BlogRef INT NOT NULL, UserRef INT NOT NULL, Kind VARCHAR(30) NOT NULL, IsOn BOOLEAN NOT NULL, Date TIMESTAMP NOT NULL)"
				})>
				<cfset application.notificationSettingsTableReady = true>
			</cfif>
		</cflock>
	</cffunction>

</cfcomponent>
