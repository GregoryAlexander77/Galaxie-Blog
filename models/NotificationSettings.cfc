/*
	NotificationSettings: which notifications each admin user wants.
	2026-11-21: converted from tags to script (no change in what it does).
*/
component displayName="NotificationSettings" output="false" hint="Which notifications each admin user wants (2026-11-16, owner): one row per kind turned OFF in UserNotificationSetting, so everything is on until someone turns it off. Set in the user's own User Profile (Notifications panel); read when their pages load (includes/templates/tailEndScripts.cfm), where the browser skips the kinds they turned off. The notifications themselves come from blog.cfc adminActivity on the admin:activity live-update channel." {

	/* The kinds, in the order the User Profile lists them. The key is the event's kind (blog.cfc adminActivity). Who may get one
	(owner, 11-16): an admin user who can open the window it's about, by the same capabilities that show that window's icon on the
	admin home page (includes/templates/admin/index.cfm) - any one of `needs`; errors only for Administrators. */
	variables.kinds = [
		{ key: "comment", label: "New comments", needs: "EditComment,EditPost" },
		{ key: "follow", label: "Someone follows a post's comments", needs: "EditComment,EditPost" },
		{ key: "subscriber", label: "New subscribers", needs: "EditSubscriber" },
		{ key: "postEmail", label: "A post was emailed to the subscribers", needs: "AddPost,EditPost,ReleasePost" },
		{ key: "cfblogs", label: "A post of yours is on cfblogs.org", needs: "AddPost,EditPost,ReleasePost" },
		{ key: "accessRequest", label: "A member asks to read a group's post", needs: "EditUser" },
		{ key: "booking", label: "New bookings", needs: "EditServerSetting" },
		{ key: "signup", label: "Event sign-ups", needs: "EditPost" },
		{ key: "order", label: "Shop orders", needs: "EditServerSetting" },
		{ key: "form", label: "Form messages", needs: "EditServerSetting" },
		{ key: "webhookFailing", label: "A webhook has failed for a day (Integrations)", needs: "EditServerSetting" },
		{ key: "pluginOff", label: "A plugin was turned off because it failed (Plugins)", needs: "EditServerSetting,ManagePlugins" },
		{ key: "pluginNotice", label: "Notices from plugins, such as a post that couldn't be sent (Plugins)", needs: "EditServerSetting,ManagePlugins" },
		{ key: "release", label: "Release approvals and quick mode (Blog Updates)", needs: "ApproveReleases" },
		{ key: "errors", label: "Errors on the site", needs: "", administratorOnly: true }
	];

	public any function init() output="false" {
		return this;
	}

	public array function getKinds() output="false" hint="[{ key, label }], in the order they're listed." {
		return duplicate(variables.kinds);
	}

	public array function getOff(required numeric userId) output="false" hint="The kinds this user turned off. Empty (everything on) when none, or when anything goes wrong." {
		var rows = "";
		var off = [];
		if (arguments.userId lte 0) { return off; }
		try {
			ensureTable();
			rows = queryExecute("SELECT Kind FROM UserNotificationSetting WHERE BlogRef = :blogId AND UserRef = :userId AND IsOn = :off",
				{ blogId = { value = blogId(), cfsqltype = "cf_sql_integer" }, userId = { value = arguments.userId, cfsqltype = "cf_sql_integer" }, off = { value = 0, cfsqltype = "cf_sql_bit" } });
			cfloop(query = "rows") { arrayAppend(off, rows.Kind); }
		} catch (any cfcatch) {
		}
		return off;
	}

	public boolean function mayGet(required struct kind, required string capabilities hint="session.capabilityList", required string roles hint="session.roles") output="false" hint="Whether someone with these capabilities and roles may get this kind at all." {
		var needed = "";
		if (arguments.kind.administratorOnly ?: false) {
			return listFindNoCase(arguments.roles, "Administrator") gt 0;
		}
		for (needed in listToArray(arguments.kind.needs)) {
			if (listFindNoCase(arguments.capabilities, needed)) { return true; }
		}
		return false;
	}

	public array function getForUser(required numeric userId, required string capabilities, required string roles) output="false" hint="The kinds this person may get, with whether each is on: [{ key, label, on }]. For the Notifications panel." {
		var off = getOff(arguments.userId);
		var list = [];
		var kind = "";
		for (kind in variables.kinds) {
			if (mayGet(kind, arguments.capabilities, arguments.roles)) {
				arrayAppend(list, { "key": kind.key, "label": kind.label, "on": not arrayFindNoCase(off, kind.key) });
			}
		}
		return list;
	}

	public array function getSkipped(required numeric userId, required string capabilities, required string roles) output="false" hint="Every kind this person's pages skip: the ones they turned off, and the ones they may not get. For tailEndScripts.cfm." {
		var skipped = getOff(arguments.userId);
		var kind = "";
		for (kind in variables.kinds) {
			if (not mayGet(kind, arguments.capabilities, arguments.roles) and not arrayFindNoCase(skipped, kind.key)) {
				arrayAppend(skipped, kind.key);
			}
		}
		return skipped;
	}

	public void function save(required numeric userId, required string onKeys hint="A comma list of the kinds that are on. Unknown keys are ignored.", required string capabilities, required string roles) output="false" hint="Saves which kinds are on for this user: a row for each one turned off; the others have none." {
		var kind = "";
		ensureTable();
		transaction {
			queryExecute("DELETE FROM UserNotificationSetting WHERE BlogRef = :blogId AND UserRef = :userId",
				{ blogId = { value = blogId(), cfsqltype = "cf_sql_integer" }, userId = { value = arguments.userId, cfsqltype = "cf_sql_integer" } });
			for (kind in variables.kinds) {
				/* Only the kinds this person can get (the ones the panel shows): one they can't get isn't stored as off, so it
				starts on if their role later opens that window. */
				if (mayGet(kind, arguments.capabilities, arguments.roles) and not listFindNoCase(arguments.onKeys, kind.key)) {
					queryExecute("INSERT INTO UserNotificationSetting (BlogRef, UserRef, Kind, IsOn, #application.sqlDate#) VALUES (:blogId, :userId, :kind, :off, :now)",
						{ blogId = { value = blogId(), cfsqltype = "cf_sql_integer" }, userId = { value = arguments.userId, cfsqltype = "cf_sql_integer" },
						  kind = { value = kind.key, cfsqltype = "cf_sql_varchar" }, off = { value = 0, cfsqltype = "cf_sql_bit" }, now = { value = now(), cfsqltype = "cf_sql_timestamp" } });
				}
			}
		}
	}

	private numeric function blogId() output="false" {
		return application.BlogDbObj.getBlogId();
	}

	private void function ensureTable() output="false" hint="Creates UserNotificationSetting the first time it's needed, once per application start." {
		var updater = "";
		if (structKeyExists(application, "notificationSettingsTableReady")) {
			return;
		}
		lock name="galaxieNotificationSettingsTable_#application.applicationName#" type="exclusive" timeout="30" {
			if (not structKeyExists(application, "notificationSettingsTableReady")) {
				updater = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".models.DatabaseUpdater" : "models.DatabaseUpdater").init(application.rootDirectoryPath, application.blogIniPath);
				if (not len(application.databaseType ?: "")) {
					application.databaseType = getProfileString(application.blogIniPath, "default", "databaseType");
				}
				updater.createTableIfMissing("UserNotificationSetting", {
					sqlServer: "CREATE TABLE UserNotificationSetting (UserNotificationSettingId INT IDENTITY(1,1) NOT NULL PRIMARY KEY, BlogRef INT NOT NULL, UserRef INT NOT NULL, Kind NVARCHAR(30) NOT NULL, IsOn BIT NOT NULL, Date DATETIME NOT NULL)",
					mySql: "CREATE TABLE UserNotificationSetting (UserNotificationSettingId INT NOT NULL AUTO_INCREMENT PRIMARY KEY, BlogRef INT NOT NULL, UserRef INT NOT NULL, Kind VARCHAR(30) NOT NULL, IsOn BIT NOT NULL, Date DATETIME NOT NULL) DEFAULT CHARSET=utf8mb4",
					postgre: "CREATE TABLE UserNotificationSetting (UserNotificationSettingId SERIAL PRIMARY KEY, BlogRef INT NOT NULL, UserRef INT NOT NULL, Kind VARCHAR(30) NOT NULL, IsOn BOOLEAN NOT NULL, Date TIMESTAMP NOT NULL)"
				});
				application.notificationSettingsTableReady = true;
			}
		}
	}

}
