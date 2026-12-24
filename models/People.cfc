component displayName="People" output="false" hint="People cards (2026-10-16): the author card that opens from a byline or an event's organizer - picture, name, biography, links, and a contact form that emails the person directly. Every active admin user has a card built from their own profile (Users); admins can also add cards for people who never sign in, eg. a guest presenter (the PersonCard table). A card is referred to as 'user:5' or 'guest:3'. Use getPeople() in ProxyController / Events.cfc, which creates this component on demand (it is not wired into Application.cfc)." {

/* ********************************************************************************************************************
	The PersonCard table is plain SQL (not an ORM entity), so it can be added to a running blog without an ORM reload or a
	database update: it is created the first time this component starts.

	2026-11-21: converted from tags to script (no change in what it does).
********************************************************************************************************************* */

public any function init() output="false" {
	ensureTable();
	return this;
}

private void function ensureTable() output="false" hint="Creates the PersonCard table if it isn't there yet (DatabaseUpdater.createTableIfMissing)." {
	var updaterPath = len(application.baseProxyUrl) ? application.baseComponentPath & ".models.DatabaseUpdater" : "models.DatabaseUpdater";
	var updater = createObject("component", updaterPath).init(application.rootDirectoryPath, application.blogIniPath);
	/* createTableIfMissing picks the SQL by application.databaseType, which only the updater sets; read it from the ini, as
	DatabaseUpdater.ensureOrmTables does. */
	if (not len(application.databaseType ?: "")) {
		application.databaseType = getProfileString(application.blogIniPath, "default", "databaseType");
	}
	updater.createTableIfMissing("PersonCard", {
		sqlServer: "CREATE TABLE PersonCard (PersonCardId INT IDENTITY(1,1) NOT NULL PRIMARY KEY, BlogRef INT NOT NULL, DisplayName NVARCHAR(125) NOT NULL, Email NVARCHAR(255) NOT NULL, Website NVARCHAR(500) NULL, ProfilePicture NVARCHAR(500) NULL, Biography NVARCHAR(4000) NULL, FacebookUrl NVARCHAR(500) NULL, LinkedInUrl NVARCHAR(500) NULL, InstagramUrl NVARCHAR(500) NULL, TwitterUrl NVARCHAR(500) NULL, Active BIT NOT NULL, Created DATETIME NOT NULL, Updated DATETIME NOT NULL)",
		mySql: "CREATE TABLE PersonCard (PersonCardId INT NOT NULL AUTO_INCREMENT PRIMARY KEY, BlogRef INT NOT NULL, DisplayName VARCHAR(125) NOT NULL, Email VARCHAR(255) NOT NULL, Website VARCHAR(500) NULL, ProfilePicture VARCHAR(500) NULL, Biography TEXT NULL, FacebookUrl VARCHAR(500) NULL, LinkedInUrl VARCHAR(500) NULL, InstagramUrl VARCHAR(500) NULL, TwitterUrl VARCHAR(500) NULL, Active TINYINT(1) NOT NULL, Created DATETIME NOT NULL, Updated DATETIME NOT NULL) DEFAULT CHARSET=utf8mb4",
		postgre: "CREATE TABLE PersonCard (PersonCardId SERIAL PRIMARY KEY, BlogRef INT NOT NULL, DisplayName VARCHAR(125) NOT NULL, Email VARCHAR(255) NOT NULL, Website VARCHAR(500) NULL, ProfilePicture VARCHAR(500) NULL, Biography TEXT NULL, FacebookUrl VARCHAR(500) NULL, LinkedInUrl VARCHAR(500) NULL, InstagramUrl VARCHAR(500) NULL, TwitterUrl VARCHAR(500) NULL, Active BOOLEAN NOT NULL, Created TIMESTAMP NOT NULL, Updated TIMESTAMP NOT NULL)"
	});
}

/* ********************************************************************************************************************
	Reading
********************************************************************************************************************* */

public boolean function isRef(required string ref) output="false" hint="Whether a value is a card reference, 'user:5' or 'guest:3'." {
	return reFind("^(user|guest):[0-9]+$", arguments.ref) gt 0;
}

public array function getCards(boolean includeInactiveGuests = false) output="false"
		hint="Every card for the admin's dropdowns and the People window: the active users first (alphabetical), then the guest cards. No email addresses (getCard with includeEmail for that)." {
	var cards = [];
	var rows = "";
	rows = queryExecute("
		SELECT UserId FROM Users WHERE BlogRef = :blogId AND Active = #application.sqlTrue# ORDER BY FullName",
		{ blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" } }, { datasource = application.dsn });
	cfloop(query = "rows") {
		arrayAppend(cards, getCard("user:" & rows.UserId));
	}
	rows = queryExecute("
		SELECT PersonCardId FROM PersonCard WHERE BlogRef = :blogId" & (arguments.includeInactiveGuests ? "" : " AND Active = #application.sqlTrue#") & " ORDER BY DisplayName",
		{ blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" } }, { datasource = application.dsn });
	cfloop(query = "rows") {
		arrayAppend(cards, getCard("guest:" & rows.PersonCardId));
	}
	return arrayFilter(cards, function(card) { return not structIsEmpty(card); });
}

public struct function getCard(required string ref, boolean includeEmail = false) output="false"
		hint="One card, or an empty struct: { ref, kind (user|guest), id, name, picture, biography, website, facebookUrl, linkedInUrl, instagramUrl, twitterUrl, postsUrl (users with released posts), active }, plus email when includeEmail (never shown on the site unless a user's profile chooses to show it)." {
	var card = {};
	var kind = listFirst(arguments.ref, ":");
	var id = val(listLast(arguments.ref, ":"));
	var row = "";
	var posts = "";
	if (not isRef(arguments.ref)) {
		return {};
	}
	if (kind eq "user") {
		row = queryExecute("
			SELECT UserId, FullName, DisplayName, Email, DisplayEmailOnBio, Website, ProfilePicture, Biography, FacebookUrl, LinkedInUrl, InstagramUrl, TwitterUrl, Active
			FROM Users WHERE UserId = :id AND BlogRef = :blogId",
			{ id = { value = id, cfsqltype = "cf_sql_integer" }, blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" } }, { datasource = application.dsn });
		if (not row.recordCount) {
			return {};
		}
		posts = queryExecute("
			SELECT COUNT(*) AS PostCount FROM Post WHERE UserRef = :id AND Released = #application.sqlTrue# AND Remove = #application.sqlFalse# AND IsPage = #application.sqlFalse# #application.blog.shownLanguagesHql("Post")#",
			{ id = { value = id, cfsqltype = "cf_sql_integer" } }, { datasource = application.dsn });
		card = {
			ref: arguments.ref, kind: "user", id: id,
			name: len(trim(valueOrEmpty(row.DisplayName))) ? trim(row.DisplayName) : trim(valueOrEmpty(row.FullName)),
			picture: valueOrEmpty(row.ProfilePicture), biography: valueOrEmpty(row.Biography), website: valueOrEmpty(row.Website),
			facebookUrl: valueOrEmpty(row.FacebookUrl), linkedInUrl: valueOrEmpty(row.LinkedInUrl), instagramUrl: valueOrEmpty(row.InstagramUrl), twitterUrl: valueOrEmpty(row.TwitterUrl),
			postsUrl: val(posts.PostCount) ? application.blog.makeUserLink(valueOrEmpty(row.FullName)) : "",
			showEmail: isBoolean(row.DisplayEmailOnBio) and row.DisplayEmailOnBio,
			active: isBoolean(row.Active) and row.Active
		};
		if (card.showEmail or arguments.includeEmail) { card[ "email" ] = valueOrEmpty(row.Email); }
	} else {
		row = queryExecute("
			SELECT PersonCardId, DisplayName, Email, Website, ProfilePicture, Biography, FacebookUrl, LinkedInUrl, InstagramUrl, TwitterUrl, Active
			FROM PersonCard WHERE PersonCardId = :id AND BlogRef = :blogId",
			{ id = { value = id, cfsqltype = "cf_sql_integer" }, blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" } }, { datasource = application.dsn });
		if (not row.recordCount) {
			return {};
		}
		card = {
			ref: arguments.ref, kind: "guest", id: id, name: trim(row.DisplayName),
			picture: valueOrEmpty(row.ProfilePicture), biography: valueOrEmpty(row.Biography), website: valueOrEmpty(row.Website),
			facebookUrl: valueOrEmpty(row.FacebookUrl), linkedInUrl: valueOrEmpty(row.LinkedInUrl), instagramUrl: valueOrEmpty(row.InstagramUrl), twitterUrl: valueOrEmpty(row.TwitterUrl),
			postsUrl: "", showEmail: false, active: isTrue(row.Active)
		};
		if (arguments.includeEmail) { card[ "email" ] = valueOrEmpty(row.Email); }
	}
	return card;
}

public array function getEventsUsing(required string ref) output="false" hint="The titles of the posts whose event names this card as its organizer." {
	var rows = queryExecute("
		SELECT p.Title FROM BlogEvent e INNER JOIN Post p ON p.PostId = e.PostRef
		WHERE e.BlogRef = :blogId AND e.OrganizerUrl = :url",
		{ blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" }, url = { value = "person:" & arguments.ref, cfsqltype = "cf_sql_varchar" } }, { datasource = application.dsn });
	return listToArray(valueList(rows.Title, chr(30)), chr(30));
}

/* ********************************************************************************************************************
	Guest cards (admin)
********************************************************************************************************************* */

public struct function saveGuest(required struct data hint="personCardId (0 = new), displayName, email, website, profilePicture, biography, facebookUrl, linkedInUrl, instagramUrl, twitterUrl, active.") output="false"
		hint="Adds or updates a guest card. Name and email are required (the contact form always emails the person). Returns { success, errors, ref }." {
	var result = { success: false, errors: [], ref: "" };
	var d = {};
	var field = "";
	var id = val(structKeyExists(arguments.data, "personCardId") ? arguments.data.personCardId : 0);
	var params = {};
	var inserted = "";
	for (field in listToArray("displayName,email,website,profilePicture,biography,facebookUrl,linkedInUrl,instagramUrl,twitterUrl")) {
		d[field] = structKeyExists(arguments.data, field) ? trim(toString(arguments.data[field])) : "";
	}
	d.active = structKeyExists(arguments.data, "active") and isTrue(arguments.data.active);
	if (not len(d.displayName)) { arrayAppend(result.errors, "Enter the person's name."); }
	if (len(d.displayName) gt 125) { arrayAppend(result.errors, "The name is too long."); }
	if (not len(d.email) or not isValid("email", d.email)) { arrayAppend(result.errors, "Enter a valid email address: visitors' messages are sent there."); }
	if (len(d.biography) gt 4000) { arrayAppend(result.errors, "The biography is too long (4000 characters at most)."); }
	for (field in listToArray("website,profilePicture,facebookUrl,linkedInUrl,instagramUrl,twitterUrl")) {
		if (len(d[field]) and not (reFindNoCase("^https?://", d[field]) or (field eq "profilePicture" and left(d[field], 1) eq "/"))) {
			arrayAppend(result.errors, "The " & (field eq "profilePicture" ? "picture" : (field eq "website" ? "website" : replaceNoCase(field, "Url", ""))) & " link has to start with http:// or https://" & (field eq "profilePicture" ? " (or /, for a picture on this site)" : "") & ".");
		}
		if (len(d[field]) gt 500) { arrayAppend(result.errors, "A link is too long."); }
	}
	if (arrayLen(result.errors)) {
		return result;
	}
	params = {
		blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" },
		displayName = { value = d.displayName, cfsqltype = "cf_sql_varchar" }, email = { value = d.email, cfsqltype = "cf_sql_varchar" },
		website = { value = d.website, cfsqltype = "cf_sql_varchar" }, profilePicture = { value = d.profilePicture, cfsqltype = "cf_sql_varchar" },
		biography = { value = d.biography, cfsqltype = "cf_sql_longvarchar" },
		facebookUrl = { value = d.facebookUrl, cfsqltype = "cf_sql_varchar" }, linkedInUrl = { value = d.linkedInUrl, cfsqltype = "cf_sql_varchar" },
		instagramUrl = { value = d.instagramUrl, cfsqltype = "cf_sql_varchar" }, twitterUrl = { value = d.twitterUrl, cfsqltype = "cf_sql_varchar" },
		active = { value = d.active, cfsqltype = "cf_sql_bit" }, now = { value = now(), cfsqltype = "cf_sql_timestamp" }
	};
	if (id gt 0) {
		params.id = { value = id, cfsqltype = "cf_sql_integer" };
		queryExecute("
			UPDATE PersonCard SET DisplayName = :displayName, Email = :email, Website = :website, ProfilePicture = :profilePicture, Biography = :biography,
				FacebookUrl = :facebookUrl, LinkedInUrl = :linkedInUrl, InstagramUrl = :instagramUrl, TwitterUrl = :twitterUrl, Active = :active, Updated = :now
			WHERE PersonCardId = :id AND BlogRef = :blogId", params, { datasource = application.dsn });
	} else {
		queryExecute("
			INSERT INTO PersonCard (BlogRef, DisplayName, Email, Website, ProfilePicture, Biography, FacebookUrl, LinkedInUrl, InstagramUrl, TwitterUrl, Active, Created, Updated)
			VALUES (:blogId, :displayName, :email, :website, :profilePicture, :biography, :facebookUrl, :linkedInUrl, :instagramUrl, :twitterUrl, :active, :now, :now)",
			params, { datasource = application.dsn, result = "inserted" });
		id = val(structKeyExists(inserted, "generatedKey") ? inserted.generatedKey : (structKeyExists(inserted, "IDENTITYCOL") ? inserted.IDENTITYCOL : 0));
	}
	result.success = true;
	result.ref = "guest:" & id;
	return result;
}

public struct function deleteGuest(required numeric personCardId) output="false" hint="Deletes a guest card, unless an event names it as its organizer. Returns { success, errorMessage }." {
	var usedBy = getEventsUsing("guest:" & arguments.personCardId);
	if (arrayLen(usedBy)) {
		return { success: false, errorMessage: "This person organizes " & arrayToList(usedBy, ", ") & ". Choose another organizer for " & (arrayLen(usedBy) eq 1 ? "that event" : "those events") & " first, or make the card inactive." };
	}
	queryExecute("DELETE FROM PersonCard WHERE PersonCardId = :id AND BlogRef = :blogId",
		{ id = { value = arguments.personCardId, cfsqltype = "cf_sql_integer" }, blogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" } }, { datasource = application.dsn });
	return { success: true, errorMessage: "" };
}

/* ********************************************************************************************************************
	Messages from the site
********************************************************************************************************************* */

public struct function sendMessage(required string ref, required string fromName, required string fromEmail, required string message) output="false"
		hint="Emails a visitor's message straight to the person on the card. The person's address is never shown; a reply goes to the visitor (replyTo). Returns { success, errors }." {
	var result = { success: false, errors: [] };
	var card = getCard(arguments.ref, true);
	var body = "";
	var blogTitle = application.BlogDbObj.getBlogTitle();
	if (structIsEmpty(card) or not card.active or not len(card.email)) {
		arrayAppend(result.errors, application.blog.t("person.error.cannot"));
		return result;
	}
	if (not len(trim(arguments.fromName))) { arrayAppend(result.errors, application.blog.t("form.enterName")); }
	if (not isValid("email", trim(arguments.fromEmail))) { arrayAppend(result.errors, application.blog.t("person.enterValidEmail")); }
	if (not len(trim(arguments.message))) { arrayAppend(result.errors, application.blog.t("form.enterMessage")); }
	if (len(arguments.message) gt 5000) { arrayAppend(result.errors, application.blog.t("person.error.long")); }
	if (arrayLen(result.errors)) {
		return result;
	}
	body = "<p>" & encodeForHtml(trim(arguments.fromName)) & " (" & encodeForHtml(trim(arguments.fromEmail)) & ") sent you a message through " & encodeForHtml(blogTitle) & ":</p>"
		& "<blockquote style=""border-left: 3px solid ##ccc; margin: 0; padding: 0 0 0 12px;"">" & replace(encodeForHtml(trim(arguments.message)), chr(10), "<br/>", "all") & "</blockquote>"
		& "<p>Reply to this email to answer them.</p>";
	createObject("component", application.utilsComponentPath).mail(
		to = card.email,
		subject = trim(arguments.fromName) & " sent you a message through " & blogTitle,
		body = body,
		cc = "",
		replyTo = trim(arguments.fromEmail));
	result.success = true;
	return result;
}

/* ********************************************************************************************************************
	Helpers
********************************************************************************************************************* */

private string function valueOrEmpty(value) output="false" {
	if (isNull(arguments.value)) { return ""; }
	return toString(arguments.value);
}

private boolean function isTrue(value) output="false" {
	return not isNull(arguments.value) and isBoolean(arguments.value) and arguments.value;
}

}
