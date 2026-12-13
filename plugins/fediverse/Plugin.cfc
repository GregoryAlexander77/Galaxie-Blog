/*
	Fediverse (2026-12-13, owner: "It's essentially another integration"). Lets people on Mastodon and the rest of the fediverse follow
	the blog as an account, eg. @gregory@gregoryalexander.com: new posts reach their feed, and their replies come back as comments.
	It speaks ActivityPub. The plan: https://claude.ai (Galaxie Blog on the fediverse: ActivityPub plan, 2026-12-13).

	What it answers (plugin.json "routes", through route.cfm and the web server's rewrite rules; server-rules.txt has them):
		/.well-known/webfinger     the handle -> the actor's address (and host-meta and nodeinfo, for servers that ask)
		/fediverse/actor           the blog as a Person, with its public key
		/fediverse/inbox           everything sent to the blog (also its shared inbox); every POST must carry a valid signature
		/fediverse/outbox          the last 20 public posts
		/fediverse/followers       how many follow it (not who)
		/fediverse/posts/<id>      a post as an Article (410 Gone, as a Tombstone, once it was sent and is no longer public)
		/fediverse/comments/<id>   a reply the blog's admin wrote to a fediverse comment, as a Note
		/fediverse/nodeinfo        what software this is

	What it does:
		Follow / Undo        keeps the follower (PluginRecord "follower") and sends an Accept
		post.published       after a short delay (setting delayMinutes, 2), a Create(Article) to every follower's server, once per
		                     shared inbox; post.updated sends an Update, post.deleted / post.unpublished a Delete
		Create(Note)         a reply to one of its posts (or to a reply) becomes a comment: in moderation, unless the account is on
		                     Trusted fediverse accounts; Update edits it, Delete removes it
		Like / Announce      counted per post (PluginRecord "reaction")
		an admin's reply     to a fediverse comment goes back to that person as a Note
	Sending goes through a queue (PluginRecord "delivery"): tried at once in the background, then after 1, 5, 30 minutes, 2 hours,
	12 hours and 1 day. A server that answers 410 Gone loses its followers here.

	Keys: an RSA 2048 pair made when the plugin is turned on; the private key is a secret (setSecret, encrypted with the blog's key),
	the public key a setting. Turning the plugin off keeps both, so turning it on again keeps the followers.

	Records it keeps (kind: key, ref1, ref2):
		follower: actor id, delivery inbox, host        actor: actor id                 key: keyId (a remote public key)
		delivery: activity id + inbox, status            activity: incoming activity id, status
		post: post id, status (pending/sent/deleted)     postupdate: post id (an Update waiting for its delay)
		comment: note id, comment id, post id            mynote: comment id (an admin reply we sent)
		reaction: activity id, post id, like/boost
*/
component output="false" {

	variables.retryMinutes = [1, 5, 30, 120, 720, 1440];
	variables.asPublic = "https://www.w3.org/ns/activitystreams##Public";
	variables.jsonType = "application/activity+json; charset=utf-8";
	variables.helpUrl = "https://galaxieblog.org/fediverse";

	// ********************************************************************************************
	//	What Galaxie calls
	// ********************************************************************************************

	public void function onEnable(required any plugin) {
		var keys = {};
		var profile = arguments.plugin.getProfile();
		if (not len(arguments.plugin.getSecret("privateKey")) or not len(arguments.plugin.getSetting("publicKey"))) {
			keys = signatures().newKeyPair();
			arguments.plugin.setSecret("privateKey", keys.privateKeyPem);
			arguments.plugin.setSetting("publicKey", keys.publicKeyPem);
			arguments.plugin.setSetting("keyCreated", isoNow());
			if (arguments.plugin.getSecret("privateKey") neq keys.privateKeyPem) {
				throw(message="The blog's key couldn't be kept (the private key didn't read back). Check that the blog's encryption key is set.");
			}
		}
		if (not len(arguments.plugin.getSetting("username"))) {
			arguments.plugin.setSetting("username", defaultUsername(profile));
		}
		if (not len(arguments.plugin.getSetting("domain"))) {
			arguments.plugin.setSetting("domain", reReplaceNoCase(hostOf(profile.url), "^www\.", ""));
		}
		if (not len(arguments.plugin.getSetting("delayMinutes"))) {
			arguments.plugin.setSetting("delayMinutes", "2");
			arguments.plugin.setSetting("replies", "1");
			arguments.plugin.setSetting("pages", "0");
		}
	}

	public void function onLoad(required any plugin) {
		variables.plugin = arguments.plugin;
		arguments.plugin.listen("post.published", "onPublished");
		arguments.plugin.listen("post.updated", "onUpdated");
		arguments.plugin.listen("post.unpublished", "onGone");
		arguments.plugin.listen("post.deleted", "onGone");
		arguments.plugin.listen("comment.added", "onComment");
		arguments.plugin.listen("comment.approved", "onComment");
		arguments.plugin.every(1, "onTick");
	}

	public void function setPlugin(required any plugin) {
		variables.plugin = arguments.plugin;
	}

	/**
	 * @hint The page head: a post's page links to its ActivityPub version, so pasting the post's address into a fediverse search
	 * finds it; the home page links to the blog's actor.
	 */
	public string function headTags(required struct page, any plugin) {
		if (not isNull(arguments.plugin)) {
			variables.plugin = arguments.plugin;
		}
		if (arguments.page.mode eq "post" and val(arguments.page.postId)) {
			return '<link rel="alternate" type="application/activity+json" href="' & escapeHtml(objectUrl(arguments.page.postId)) & '" />';
		}
		if (arguments.page.mode eq "blog") {
			return '<link rel="alternate" type="application/activity+json" href="' & escapeHtml(actorUrl()) & '" />';
		}
		return "";
	}

	// ********************************************************************************************
	//	Addresses
	// ********************************************************************************************

	public string function actorUrl() {
		return variables.plugin.routeUrl("/fediverse/actor");
	}

	public string function objectUrl(required numeric postId) {
		return variables.plugin.routeUrl("/fediverse/posts/" & int(arguments.postId));
	}

	public string function noteUrl(required numeric commentId) {
		return variables.plugin.routeUrl("/fediverse/comments/" & int(arguments.commentId));
	}

	private string function followersUrl() {
		return variables.plugin.routeUrl("/fediverse/followers");
	}

	public string function getHandle() {
		return "@" & username() & "@" & domain();
	}

	private string function username() {
		var name = trim(variables.plugin.getSetting("username"));
		return len(name) ? name : "blog";
	}

	private string function domain() {
		var name = lCase(trim(variables.plugin.getSetting("domain")));
		return len(name) ? name : hostOf(variables.plugin.getBlog().url);
	}

	private string function defaultUsername(required struct profile) {
		var name = lCase(reReplace(arguments.profile.ownerUserName ?: "", "[^A-Za-z0-9_]", "", "all"));
		return len(name) ? left(name, 30) : "blog";
	}

	// ********************************************************************************************
	//	Answering requests (route.cfm calls this)
	// ********************************************************************************************

	public struct function onRequest(required struct req) {
		var path = arguments.req.path;
		var match = {};
		variables.plugin = arguments.req.plugin;
		try {
			if (path eq "/.well-known/webfinger") {
				return webfinger(arguments.req);
			}
			if (path eq "/.well-known/host-meta") {
				return hostMeta();
			}
			if (path eq "/.well-known/nodeinfo") {
				return jsonAnswer(200, [:], "application/json; charset=utf-8", { "links": [{ "rel": "http://nodeinfo.diaspora.software/ns/schema/2.1", "href": variables.plugin.routeUrl("/fediverse/nodeinfo") }] });
			}
			if (path eq "/fediverse/nodeinfo") {
				return nodeInfo();
			}
			if (path eq "/fediverse/inbox") {
				if (arguments.req.method eq "POST") {
					return inbox(arguments.req);
				}
				return jsonAnswer(200, { "@context": "https://www.w3.org/ns/activitystreams", "id": variables.plugin.routeUrl("/fediverse/inbox"), "type": "OrderedCollection", "totalItems": javaCast("int", 0) });
			}
			if (arguments.req.method neq "GET" and arguments.req.method neq "HEAD") {
				return textAnswer(405, "Only GET here.");
			}
			if (path eq "/fediverse/actor" or path eq "/fediverse") {
				if (wantsHtml(arguments.req)) {
					return redirectTo(variables.plugin.getBlog().url & "/");
				}
				return jsonAnswer(200, actorDocument());
			}
			if (path eq "/fediverse/outbox") {
				return jsonAnswer(200, outboxDocument());
			}
			if (path eq "/fediverse/followers") {
				return jsonAnswer(200, [ "@context": "https://www.w3.org/ns/activitystreams", "id": followersUrl(), "type": "OrderedCollection",
					"totalItems": javaCast("int", variables.plugin.countRecords("follower")) ]);
			}
			if (path eq "/fediverse/following") {
				return jsonAnswer(200, [ "@context": "https://www.w3.org/ns/activitystreams", "id": variables.plugin.routeUrl("/fediverse/following"), "type": "OrderedCollection", "totalItems": javaCast("int", 0) ]);
			}
			match = reFind("^/fediverse/posts/([0-9]{1,10})(/replies)?$", path, 1, true);
			if (match.pos[1]) {
				return postAnswer(val(mid(path, match.pos[2], match.len[2])), arguments.req, match.len[3] gt 0);
			}
			match = reFind("^/fediverse/comments/([0-9]{1,10})$", path, 1, true);
			if (match.pos[1]) {
				return noteAnswer(val(mid(path, match.pos[2], match.len[2])), arguments.req);
			}
		} catch (any answerError) {
			variables.plugin.log("Answering " & path & " failed: " & answerError.message & " " & (answerError.detail ?: ""), "error");
			return textAnswer(500, "Something went wrong.");
		}
		return textAnswer(404, "Not found.");
	}

	private struct function webfinger(required struct req) {
		var resource = trim(toString(arguments.req.query.resource ?: ""));
		var user = "";
		var host = "";
		var blogUrl = variables.plugin.getBlog().url;
		var ours = false;
		if (not len(resource)) {
			return textAnswer(400, "Ask with ?resource=acct:name@" & domain());
		}
		if (reFindNoCase("^(acct:)?@?[^@/ ]+@[^@/ ]+$", resource)) {
			resource = reReplaceNoCase(resource, "^acct:", "");
			resource = reReplace(resource, "^@", "");
			user = listFirst(resource, "@");
			host = lCase(listLast(resource, "@"));
			ours = compareNoCase(user, username()) eq 0 and (host eq domain() or host eq hostOf(blogUrl) or host eq "www." & domain());
		} else if (compare(resource, actorUrl()) eq 0 or compareNoCase(reReplace(resource, "/$", ""), reReplace(blogUrl, "/$", "")) eq 0) {
			ours = true;
		}
		if (not ours) {
			return textAnswer(404, "No one by that name here.");
		}
		return jsonAnswer(200, [
			"subject": "acct:" & username() & "@" & domain(),
			"aliases": [ actorUrl(), blogUrl & "/" ],
			"links": [
				[ "rel": "self", "type": "application/activity+json", "href": actorUrl() ],
				[ "rel": "http://webfinger.net/rel/profile-page", "type": "text/html", "href": blogUrl & "/" ]
			]
		], "application/jrd+json; charset=utf-8");
	}

	private struct function hostMeta() {
		// WebFinger lives at the root of the handle's domain, even when the blog is in a folder (where routeUrl would point).
		var webfingerAddress = variables.plugin.routeUrl("/.well-known/webfinger");
		if (not find("?", webfingerAddress)) {
			webfingerAddress = reReplace(variables.plugin.getBlog().url, "^(https?)://.*$", "\1") & "://" & domain() & "/.well-known/webfinger";
		}
		var xml = '<?xml version="1.0" encoding="UTF-8"?>' & chr(10)
			& '<XRD xmlns="http://docs.oasis-open.org/ns/xri/xrd-1.0">' & chr(10)
			& '<Link rel="lrdd" template="' & escapeHtml(webfingerAddress & (find("?", webfingerAddress) ? "&" : "?")) & 'resource={uri}"/>' & chr(10)
			& '</XRD>';
		return { "status": 200, "contentType": "application/xrd+xml; charset=utf-8", "headers": { "Access-Control-Allow-Origin": "*" }, "body": xml };
	}

	private struct function nodeInfo() {
		return jsonAnswer(200, [
			"version": "2.1",
			"software": [ "name": "galaxie-blog", "version": variables.plugin.getBlog().version, "homepage": "https://galaxieblog.org" ],
			"protocols": [ "activitypub" ],
			"services": [ "inbound": [], "outbound": [ "atom1.0", "rss2.0" ] ],
			"openRegistrations": javaCast("boolean", false),
			"usage": [ "users": [ "total": javaCast("int", 1), "activeMonth": javaCast("int", 1), "activeHalfyear": javaCast("int", 1) ],
				"localPosts": javaCast("int", arrayLen(variables.plugin.getRecentPosts(50))) ],
			"metadata": [ "nodeName": variables.plugin.getBlog().name ]
		], "application/json; profile=""http://nodeinfo.diaspora.software/ns/schema/2.1##""; charset=utf-8");
	}

	private struct function postAnswer(required numeric postId, required struct req, required boolean replies) {
		var post = variables.plugin.getPost(arguments.postId, true);
		var record = variables.plugin.getRecord("post", arguments.postId);
		if (not federates(post)) {
			if (not structIsEmpty(record) and record._ref1 eq "deleted") {
				return jsonAnswer(410, [ "@context": "https://www.w3.org/ns/activitystreams", "id": objectUrl(arguments.postId), "type": "Tombstone" ]);
			}
			return textAnswer(404, "Not found.");
		}
		if (wantsHtml(arguments.req)) {
			return redirectTo(post.url);
		}
		if (arguments.replies) {
			return jsonAnswer(200, repliesDocument(arguments.postId));
		}
		return jsonAnswer(200, articleDocument(post, true));
	}

	private struct function noteAnswer(required numeric commentId, required struct req) {
		var record = variables.plugin.getRecord("mynote", arguments.commentId);
		var comment = {};
		if (structIsEmpty(record)) {
			return textAnswer(404, "Not found.");
		}
		comment = variables.plugin.getComment(arguments.commentId);
		if (structIsEmpty(comment) or comment.removed or not comment.approved) {
			return jsonAnswer(410, [ "@context": "https://www.w3.org/ns/activitystreams", "id": noteUrl(arguments.commentId), "type": "Tombstone" ]);
		}
		if (wantsHtml(arguments.req)) {
			return redirectTo(variables.plugin.getPost(comment.postId).url ?: variables.plugin.getBlog().url);
		}
		return jsonAnswer(200, noteDocument(comment, record, true));
	}

	// ********************************************************************************************
	//	Documents
	// ********************************************************************************************

	private array function context() {
		return [ "https://www.w3.org/ns/activitystreams", "https://w3id.org/security/v1", [
			"manuallyApprovesFollowers": "as:manuallyApprovesFollowers",
			"toot": "http://joinmastodon.org/ns##",
			"discoverable": "toot:discoverable",
			"indexable": "toot:indexable",
			"Hashtag": "as:Hashtag",
			"sensitive": "as:sensitive",
			"schema": "http://schema.org##",
			"PropertyValue": "schema:PropertyValue",
			"value": "schema:value"
		] ];
	}

	public struct function actorDocument() {
		var blog = variables.plugin.getBlog();
		var profile = variables.plugin.getProfile();
		var name = trim(variables.plugin.getSetting("displayName"));
		var summary = trim(variables.plugin.getSetting("summary"));
		var avatar = trim(variables.plugin.getSetting("avatarUrl"));
		var header = trim(variables.plugin.getSetting("headerUrl"));
		var actor = [:];
		actor["@context"] = context();
		actor["id"] = actorUrl();
		actor["type"] = "Person";
		actor["preferredUsername"] = username();
		actor["name"] = len(name) ? name : profile.name;
		if (len(summary) or len(trim(profile.description))) {
			actor["summary"] = "<p>" & escapeHtml(len(summary) ? summary : trim(profile.description)) & "</p>";
		}
		actor["url"] = blog.url & "/";
		actor["inbox"] = variables.plugin.routeUrl("/fediverse/inbox");
		actor["outbox"] = variables.plugin.routeUrl("/fediverse/outbox");
		actor["followers"] = followersUrl();
		actor["following"] = variables.plugin.routeUrl("/fediverse/following");
		actor["manuallyApprovesFollowers"] = javaCast("boolean", false);
		actor["discoverable"] = javaCast("boolean", true);
		actor["indexable"] = javaCast("boolean", true);
		actor["published"] = len(variables.plugin.getSetting("keyCreated")) ? variables.plugin.getSetting("keyCreated") : isoNow();
		actor["endpoints"] = [ "sharedInbox": variables.plugin.routeUrl("/fediverse/inbox") ];
		actor["publicKey"] = [ "id": actorUrl() & "##main-key", "owner": actorUrl(), "publicKeyPem": variables.plugin.getSetting("publicKey") ];
		if (len(avatar)) {
			actor["icon"] = [ "type": "Image", "mediaType": mediaTypeOf(avatar), "url": avatar ];
		}
		if (len(header)) {
			actor["image"] = [ "type": "Image", "mediaType": mediaTypeOf(header), "url": header ];
		}
		actor["attachment"] = [[ "type": "PropertyValue", "name": "Blog", "value": '<a href="' & escapeHtml(blog.url & "/") & '" rel="me nofollow noopener" target="_blank">' & escapeHtml(reReplaceNoCase(blog.url, "^https?://", "")) & '</a>' ]];
		return actor;
	}

	private struct function outboxDocument() {
		var items = [];
		var post = {};
		for (post in variables.plugin.getRecentPosts(20)) {
			post = variables.plugin.getPost(post.id, true);
			if (federates(post)) {
				arrayAppend(items, createActivity(post, false));
			}
		}
		return [ "@context": context(), "id": variables.plugin.routeUrl("/fediverse/outbox"), "type": "OrderedCollection",
			"totalItems": javaCast("int", arrayLen(items)), "orderedItems": items ];
	}

	private struct function repliesDocument(required numeric postId) {
		var items = [];
		var record = {};
		for (record in variables.plugin.findRecords("comment", { ref2: arguments.postId, max: 200, order: "oldest" })) {
			arrayAppend(items, record._key);
		}
		for (record in variables.plugin.findRecords("mynote", { ref2: arguments.postId, max: 200, order: "oldest" })) {
			arrayAppend(items, noteUrl(val(record._key)));
		}
		return [ "@context": "https://www.w3.org/ns/activitystreams", "id": objectUrl(arguments.postId) & "/replies", "type": "Collection",
			"totalItems": javaCast("int", arrayLen(items)), "items": items ];
	}

	/**
	 * @hint A post as an Article. Its HTML is the whole post (members-only posts never get here); Mastodon shows the title and a
	 * link, servers that show articles in full show it all.
	 */
	public struct function articleDocument(required struct post, boolean withContext = true) {
		var article = [:];
		var tags = [];
		var term = "";
		var name = "";
		var seen = {};
		if (arguments.withContext) {
			article["@context"] = context();
		}
		article["id"] = objectUrl(arguments.post.id);
		article["type"] = "Article";
		article["attributedTo"] = actorUrl();
		article["name"] = arguments.post.title;
		if (len(trim(stripTags(arguments.post.description ?: "")))) {
			// The preview. Mastodon shows an article as its title and link and doesn't use this as a content warning.
			article["summary"] = escapeHtml(trim(decodeEntities(stripTags(arguments.post.description))));
		}
		article["content"] = arguments.post.html ?: "";
		article["url"] = arguments.post.url;
		article["published"] = len(arguments.post.published ?: "") ? arguments.post.published : isoNow();
		article["to"] = [ variables.asPublic ];
		article["cc"] = [ followersUrl() ];
		article["replies"] = objectUrl(arguments.post.id) & "/replies";
		if (len(arguments.post.image ?: "")) {
			article["image"] = [ "type": "Image", "mediaType": mediaTypeOf(arguments.post.image), "url": arguments.post.image ];
		}
		local.terms = duplicate(arguments.post.tags ?: []);
		arrayAppend(local.terms, arguments.post.categories ?: [], true);
		for (term in local.terms) {
			name = reReplace(isStruct(term) ? (term.name ?: "") : toString(term), "[^A-Za-z0-9_]", "", "all");
			if (len(name) and not structKeyExists(seen, lCase(name)) and arrayLen(tags) lt 20) {
				seen[lCase(name)] = true;
				arrayAppend(tags, [ "type": "Hashtag", "name": "##" & name, "href": variables.plugin.getBlog().url & "/index.cfm?mode=tag&tag=" & urlEncodedFormat(isStruct(term) ? (term.alias ?: name) : name) ]);
			}
		}
		if (arrayLen(tags)) {
			article["tag"] = tags;
		}
		return article;
	}

	private struct function createActivity(required struct post, boolean withContext = true) {
		var activity = [:];
		if (arguments.withContext) {
			activity["@context"] = context();
		}
		activity["id"] = objectUrl(arguments.post.id) & "##create";
		activity["type"] = "Create";
		activity["actor"] = actorUrl();
		activity["published"] = len(arguments.post.published ?: "") ? arguments.post.published : isoNow();
		activity["to"] = [ variables.asPublic ];
		activity["cc"] = [ followersUrl() ];
		activity["object"] = articleDocument(arguments.post, false);
		return activity;
	}

	private struct function noteDocument(required struct comment, required struct record, boolean withContext = true) {
		var note = [:];
		var mention = arguments.record.handle ?: "";
		var shortMention = "@" & listFirst(reReplace(mention, "^@", ""), "@");
		var post = variables.plugin.getPost(arguments.comment.postId);
		if (arguments.withContext) {
			note["@context"] = context();
		}
		note["id"] = noteUrl(arguments.comment.id);
		note["type"] = "Note";
		note["attributedTo"] = actorUrl();
		note["inReplyTo"] = arguments.record.inReplyTo ?: "";
		local.mentionHtml = '<span class="h-card"><a href="' & escapeHtml(arguments.record.actorUrl ?: arguments.record.actor ?: "") & '" class="u-url mention">' & escapeHtml(shortMention) & '</a></span> ';
		// The mention starts the reply's first paragraph, as Mastodon writes it.
		if (reFindNoCase("^\s*<p>", arguments.comment.html)) {
			note["content"] = reReplaceNoCase(arguments.comment.html, "^\s*<p>", "<p>" & replace(local.mentionHtml, "", "\", "all"));
		} else {
			note["content"] = "<p>" & local.mentionHtml & "</p>" & arguments.comment.html;
		}
		note["url"] = (post.url ?: variables.plugin.getBlog().url) & "##c" & arguments.comment.id;
		note["published"] = arguments.record.published ?: isoNow();
		note["to"] = [ arguments.record.actor ?: "" ];
		note["cc"] = [ variables.asPublic, followersUrl() ];
		note["tag"] = [[ "type": "Mention", "href": arguments.record.actor ?: "", "name": mention ]];
		return note;
	}

	// ********************************************************************************************
	//	The inbox
	// ********************************************************************************************

	private struct function inbox(required struct req) {
		var activity = {};
		var actorId = "";
		var sig = {};
		var key = {};
		var check = {};
		var activityId = "";
		try {
			activity = deserializeJSON(arguments.req.body);
		} catch (any parseError) {
			return textAnswer(400, "That isn't JSON.");
		}
		if (not isStruct(activity) or not len(activity.type ?: "")) {
			return textAnswer(400, "That isn't an activity.");
		}
		actorId = idOf(activity.actor ?: "");
		if (not len(actorId)) {
			return textAnswer(400, "The activity has no actor.");
		}
		if (isBlocked(actorId)) {
			return textAnswer(202, "");
		}
		// An account that was deleted: its key can't be fetched any more, so it isn't checked. All it can do is leave.
		if (activity.type eq "Delete" and idOf(activity.object ?: "") eq actorId) {
			forgetActor(actorId);
			return textAnswer(202, "");
		}
		sig = signatures().parseSignatureHeader(arguments.req.headers.signature ?: "");
		if (structIsEmpty(sig)) {
			return textAnswer(401, "A signature is needed.");
		}
		key = fetchKey(sig.keyId, false);
		if (structIsEmpty(key)) {
			return textAnswer(401, "The signature's key couldn't be fetched.");
		}
		check = checkSignature(arguments.req, sig, key.pem);
		if (not check.ok and not key.fresh) {
			key = fetchKey(sig.keyId, true);
			if (not structIsEmpty(key)) {
				check = checkSignature(arguments.req, sig, key.pem);
			}
		}
		if (not check.ok) {
			variables.plugin.log("Refused an activity from " & actorId & ": " & check.message);
			return textAnswer(401, check.message);
		}
		if (compare(key.owner, actorId) neq 0) {
			return textAnswer(401, "The key doesn't belong to the activity's actor.");
		}
		activityId = len(idOf(activity.id ?: "")) ? idOf(activity.id) : actorId & "##" & hash(arguments.req.body, "SHA-256");
		if (not structIsEmpty(variables.plugin.getRecord("activity", activityId))) {
			return textAnswer(202, "");
		}
		variables.plugin.saveRecord("activity", activityId, { "json": arguments.req.body, "actor": actorId, "type": activity.type }, { ref1: "queued", ref2: left(activity.type, 50) });
		processInBackground(activityId);
		return textAnswer(202, "");
	}

	private struct function checkSignature(required struct req, required struct sig, required string pem) {
		var check = signatures().verify(arguments.req, arguments.sig, arguments.pem);
		var forwarded = "";
		var copy = {};
		if (not check.ok and compare(arguments.req.rawTarget, arguments.req.target) neq 0) {
			check = signatures().verify(arguments.req, arguments.sig, arguments.pem, arguments.req.rawTarget);
		}
		// Behind a proxy that doesn't keep the Host header (Apache without ProxyPreserveHost), the sender signed the host it
		// asked for, which the proxy passes on as X-Forwarded-Host. Only the blog's own host names are taken from it.
		forwarded = lCase(trim(listFirst(arguments.req.headers["x-forwarded-host"] ?: "", ",")));
		if (not check.ok and len(forwarded) and forwarded neq lCase(arguments.req.headers.host ?: "") and arrayFind(ownHosts(), reReplace(forwarded, ":[0-9]+$", ""))) {
			copy = duplicate(arguments.req);
			copy.headers["host"] = forwarded;
			check = signatures().verify(copy, arguments.sig, arguments.pem);
		}
		return check;
	}

	private array function ownHosts() {
		var hosts = [ lCase(hostOf(variables.plugin.getBlog().url)), lCase(domain()) ];
		arrayAppend(hosts, "www." & lCase(domain()));
		return hosts;
	}

	private void function processInBackground(required string activityId) {
		var threadName = "galaxieFediverse_" & replace(createUUID(), "-", "", "all");
		try {
			thread name=threadName action="run" activityId=arguments.activityId {
				try {
					processActivity(attributes.activityId);
				} catch (any threadError) {
					variables.plugin.log("Handling " & attributes.activityId & " failed: " & threadError.message, "error");
				}
			}
		} catch (any threadStartError) {
			// No threads (some hosts): the next tick handles it.
		}
	}

	/**
	 * @hint Handles one saved incoming activity. Marks it done (or error) so it is handled once.
	 */
	public void function processActivity(required string activityId) {
		var record = variables.plugin.getRecord("activity", arguments.activityId);
		var activity = {};
		var result = "done";
		if (structIsEmpty(record) or record._ref1 neq "queued") {
			return;
		}
		variables.plugin.saveRecord("activity", arguments.activityId, cleanRecord(record), { ref1: "working", ref2: record._ref2 });
		try {
			activity = deserializeJSON(record.json);
			result = handle(activity);
		} catch (any handleError) {
			result = "error: " & handleError.message;
			variables.plugin.log("Handling a " & (activity.type ?: "?") & " from " & (record.actor ?: "?") & " failed: " & handleError.message & " " & (handleError.detail ?: ""), "error");
		}
		record["result"] = left(result, 500);
		structDelete(record, "json");
		variables.plugin.saveRecord("activity", arguments.activityId, cleanRecord(record), { ref1: left(result, 4) eq "done" ? "done" : (left(result, 7) eq "ignored" ? "ignored" : "error"), ref2: record._ref2 });
	}

	private string function handle(required struct activity) {
		var actorId = idOf(arguments.activity.actor ?: "");
		var object = arguments.activity.object ?: "";
		var objectId = idOf(object);
		switch (arguments.activity.type) {
			case "Follow":
				return onFollow(arguments.activity, actorId, objectId);
			case "Undo":
				return onUndo(arguments.activity, actorId, object);
			case "Create":
				return isStruct(object) ? onReply(object, actorId, false) : "ignored: a Create without its object";
			case "Update":
				if (isStruct(object) and listFindNoCase("Person,Service,Application,Group,Organization", object.type ?: "")) {
					fetchActor(actorId, true);
					return "done: profile refreshed";
				}
				return isStruct(object) ? onReply(object, actorId, true) : "ignored: an Update without its object";
			case "Delete":
				return onDelete(actorId, objectId);
			case "Like":
			case "Announce":
				return onReaction(arguments.activity, actorId, objectId);
			case "Accept":
			case "Reject":
				return "ignored: " & arguments.activity.type;
		}
		return "ignored: " & arguments.activity.type;
	}

	private string function onFollow(required struct activity, required string actorId, required string objectId) {
		var actor = {};
		var accept = [:];
		var target = "";
		if (compare(arguments.objectId, actorUrl()) neq 0) {
			return "ignored: a Follow of someone else";
		}
		actor = fetchActor(arguments.actorId, false);
		if (structIsEmpty(actor) or not len(actor.inbox)) {
			return "error: their profile couldn't be fetched";
		}
		target = len(actor.sharedInbox) ? actor.sharedInbox : actor.inbox;
		local.isNew = structIsEmpty(variables.plugin.getRecord("follower", arguments.actorId));
		variables.plugin.saveRecord("follower", arguments.actorId, { "inbox": actor.inbox, "sharedInbox": actor.sharedInbox, "handle": actor.handle, "name": actor.name, "url": actor.url, "followed": isoNow() },
			{ ref1: left(target, 255), ref2: hostOf(arguments.actorId) });
		accept["@context"] = "https://www.w3.org/ns/activitystreams";
		accept["id"] = actorUrl() & "##accepts/" & lCase(replace(createUUID(), "-", "", "all"));
		accept["type"] = "Accept";
		accept["actor"] = actorUrl();
		accept["object"] = arguments.activity;
		queueDelivery(accept, actor.inbox, { "kind": "Accept" });
		if (local.isNew) {
			variables.plugin.notify("New follower on the fediverse", actor.handle & (len(actor.name) ? " (" & actor.name & ")" : "") & " follows the blog.");
		}
		return "done: " & actor.handle & " follows";
	}

	private string function onUndo(required struct activity, required string actorId, required any object) {
		var inner = isStruct(arguments.object) ? arguments.object : {};
		var innerId = idOf(arguments.object);
		var reaction = {};
		if ((inner.type ?: "") eq "Follow") {
			variables.plugin.deleteRecord("follower", arguments.actorId);
			return "done: unfollowed";
		}
		if (len(innerId)) {
			reaction = variables.plugin.getRecord("reaction", innerId);
			if (not structIsEmpty(reaction) and (reaction.actor ?: "") eq arguments.actorId) {
				variables.plugin.deleteRecord("reaction", innerId);
				return "done: reaction undone";
			}
		}
		return "ignored: Undo " & (inner.type ?: innerId);
	}

	private string function onDelete(required string actorId, required string objectId) {
		var record = {};
		if (not len(arguments.objectId)) {
			return "ignored: a Delete of nothing";
		}
		record = variables.plugin.getRecord("comment", arguments.objectId);
		if (not structIsEmpty(record) and (record.actor ?: "") eq arguments.actorId) {
			variables.plugin.removeComment(val(record._ref1));
			variables.plugin.deleteRecord("comment", arguments.objectId);
			return "done: comment " & record._ref1 & " removed";
		}
		return "ignored: not one of ours";
	}

	private string function onReaction(required struct activity, required string actorId, required string objectId) {
		var postId = postIdOf(arguments.objectId);
		var kind = arguments.activity.type eq "Like" ? "like" : "boost";
		if (not postId) {
			return "ignored: a " & arguments.activity.type & " of something else";
		}
		local.reactionId = idOf(arguments.activity.id ?: "");
		if (not len(local.reactionId)) {
			local.reactionId = arguments.actorId & "##" & kind & postId;
		}
		variables.plugin.saveRecord("reaction", local.reactionId,
			{ "actor": arguments.actorId, "postId": postId, "kind": kind }, { ref1: postId, ref2: kind });
		return "done: " & kind & " on post " & postId;
	}

	/**
	 * @hint A Note (or Article) that answers one of the blog's posts, a fediverse reply on it, or one of the admin's replies:
	 * becomes a comment (Create), or changes the one it became (Update).
	 */
	private string function onReply(required struct note, required string actorId, required boolean isUpdate) {
		var noteId = idOf(arguments.note.id ?: "");
		var target = {};
		var record = {};
		var actor = {};
		var text = "";
		var commentId = 0;
		var trusted = false;
		if (not listFindNoCase("Note,Article,Page,Question", arguments.note.type ?: "") or not len(noteId)) {
			return "ignored: not a note";
		}
		if (compare(idOf(arguments.note.attributedTo ?: arguments.actorId), arguments.actorId) neq 0) {
			return "ignored: written by someone else";
		}
		record = variables.plugin.getRecord("comment", noteId);
		if (arguments.isUpdate) {
			if (structIsEmpty(record)) {
				return "ignored: an update to a note that isn't a comment here";
			}
			text = htmlToText(arguments.note.content ?: "");
			if (not len(text)) {
				return "ignored: empty";
			}
			trusted = isTrusted(arguments.actorId, record.handle ?: "");
			variables.plugin.changeComment(val(record._ref1), text, not trusted);
			return "done: comment " & record._ref1 & " changed";
		}
		if (not structIsEmpty(record)) {
			return "ignored: already a comment";
		}
		if (variables.plugin.getSetting("replies", "1") neq "1") {
			return "ignored: replies as comments are off";
		}
		target = replyTarget(idOf(arguments.note.inReplyTo ?: ""));
		if (structIsEmpty(target)) {
			return "ignored: not a reply to the blog";
		}
		text = htmlToText(arguments.note.content ?: "");
		if (not len(text)) {
			return "ignored: empty";
		}
		actor = fetchActor(arguments.actorId, false);
		if (structIsEmpty(actor)) {
			return "error: their profile couldn't be fetched";
		}
		trusted = isTrusted(arguments.actorId, actor.handle);
		commentId = variables.plugin.addComment({
			"postId": target.postId,
			"parentCommentId": target.commentId,
			"name": left((len(actor.name) ? actor.name & " " : "") & "(" & actor.handle & ")", 125),
			"website": len(actor.url) ? actor.url : arguments.actorId,
			"text": text,
			"sourceKey": reReplace(actor.handle, "^@", ""),
			"approved": trusted
		});
		variables.plugin.saveRecord("comment", noteId, { "actor": arguments.actorId, "handle": actor.handle, "url": idOf(arguments.note.url ?: noteId), "published": arguments.note.published ?: isoNow() },
			{ ref1: commentId, ref2: target.postId });
		return "done: comment " & commentId & (trusted ? " (trusted)" : " (waiting)");
	}

	/**
	 * @hint What a reply answers: { postId, commentId (the comment it replies to, or 0) }, or {} when it isn't the blog's.
	 */
	private struct function replyTarget(required string inReplyTo) {
		var postId = postIdOf(arguments.inReplyTo);
		var match = {};
		var record = {};
		var comment = {};
		if (postId) {
			return federates(variables.plugin.getPost(postId)) ? { "postId": postId, "commentId": 0 } : {};
		}
		match = reFind("/fediverse/comments/([0-9]{1,10})$", arguments.inReplyTo, 1, true);
		if (match.pos[1] and compare(arguments.inReplyTo, noteUrl(val(mid(arguments.inReplyTo, match.pos[2], match.len[2])))) eq 0) {
			comment = variables.plugin.getComment(val(mid(arguments.inReplyTo, match.pos[2], match.len[2])));
			return structIsEmpty(comment) ? {} : { "postId": comment.postId, "commentId": comment.id };
		}
		record = variables.plugin.getRecord("comment", arguments.inReplyTo);
		if (not structIsEmpty(record)) {
			return { "postId": val(record._ref2), "commentId": val(record._ref1) };
		}
		return {};
	}

	private numeric function postIdOf(required string objectId) {
		var match = reFind("/fediverse/posts/([0-9]{1,10})$", arguments.objectId, 1, true);
		var postId = 0;
		if (match.pos[1]) {
			postId = val(mid(arguments.objectId, match.pos[2], match.len[2]));
			if (compare(arguments.objectId, objectUrl(postId)) eq 0) {
				return postId;
			}
		}
		return 0;
	}

	// ********************************************************************************************
	//	Other servers' accounts and keys
	// ********************************************************************************************

	/**
	 * @hint { pem, owner, fresh } for a key id, from the cache (a day) or fetched (a signed GET). {} when it can't be had.
	 */
	private struct function fetchKey(required string keyId, required boolean refresh) {
		var cached = variables.plugin.getRecord("key", arguments.keyId);
		var doc = {};
		var owner = "";
		var pem = "";
		if (not arguments.refresh and not structIsEmpty(cached) and dateDiff("h", cached._updated, now()) lt 24) {
			return { "pem": cached.pem, "owner": cached.owner, "fresh": false };
		}
		doc = fetchJson(listFirst(arguments.keyId, "##"));
		if (structIsEmpty(doc)) {
			return {};
		}
		if (isStruct(doc.publicKey ?: "")) {
			pem = doc.publicKey.publicKeyPem ?: "";
			owner = idOf(doc.publicKey.owner ?: doc.id ?: "");
		} else if (isArray(doc.publicKey ?: "") and arrayLen(doc.publicKey)) {
			for (local.k in doc.publicKey) {
				if (isStruct(local.k) and (local.k.id ?: "") eq arguments.keyId) {
					pem = local.k.publicKeyPem ?: "";
					owner = idOf(local.k.owner ?: doc.id ?: "");
				}
			}
		} else if (len(doc.publicKeyPem ?: "")) {
			pem = doc.publicKeyPem;
			owner = idOf(doc.owner ?: "");
		}
		if (not len(pem) or not len(owner)) {
			return {};
		}
		variables.plugin.saveRecord("key", arguments.keyId, { "pem": pem, "owner": owner }, { ref1: left(owner, 255) });
		return { "pem": pem, "owner": owner, "fresh": true };
	}

	/**
	 * @hint Someone's account: { id, inbox, sharedInbox, handle (@name@host), name, url, icon }, from the cache (a day) or fetched.
	 */
	public struct function fetchActor(required string actorId, boolean refresh = false) {
		var cached = variables.plugin.getRecord("actor", arguments.actorId);
		var doc = {};
		var actor = {};
		if (not arguments.refresh and not structIsEmpty(cached) and dateDiff("h", cached._updated, now()) lt 24) {
			return cached;
		}
		doc = fetchJson(arguments.actorId);
		if (structIsEmpty(doc) or not len(doc.inbox ?: "")) {
			return cached;
		}
		actor = {
			"id": arguments.actorId,
			"inbox": idOf(doc.inbox),
			"sharedInbox": isStruct(doc.endpoints ?: "") ? idOf(doc.endpoints.sharedInbox ?: "") : "",
			"handle": "@" & (doc.preferredUsername ?: listLast(arguments.actorId, "/")) & "@" & hostOf(arguments.actorId),
			"name": left(stripTags(toString(doc.name ?: "")), 100),
			"url": idOf(isArray(doc.url ?: "") and arrayLen(doc.url) ? doc.url[1] : (doc.url ?: arguments.actorId)),
			"icon": isStruct(doc.icon ?: "") ? idOf(doc.icon.url ?: "") : ""
		};
		variables.plugin.saveRecord("actor", arguments.actorId, actor, { ref1: hostOf(arguments.actorId) });
		if (isStruct(doc.publicKey ?: "") and len(doc.publicKey.id ?: "") and len(doc.publicKey.publicKeyPem ?: "")) {
			variables.plugin.saveRecord("key", doc.publicKey.id, { "pem": doc.publicKey.publicKeyPem, "owner": arguments.actorId }, { ref1: left(arguments.actorId, 255) });
		}
		return actor;
	}

	private void function forgetActor(required string actorId) {
		variables.plugin.deleteRecord("follower", arguments.actorId);
		variables.plugin.deleteRecord("actor", arguments.actorId);
		variables.plugin.deleteRecords("key", { ref1: left(arguments.actorId, 255) });
	}

	/**
	 * @hint GETs an ActivityPub document, signed (servers in secure mode refuse unsigned fetches). {} when it can't be had.
	 */
	public struct function fetchJson(required string address) {
		var headers = {};
		var answer = {};
		if (not reFindNoCase("^https?://", arguments.address)) {
			return {};
		}
		headers = signatures().signRequest("GET", arguments.address, "", actorUrl() & "##main-key", privateKey());
		headers["Accept"] = 'application/activity+json, application/ld+json; profile="https://www.w3.org/ns/activitystreams"';
		answer = variables.plugin.http({ url: arguments.address, method: "GET", headers: headers, timeout: 10, maxBytes: 1000000 });
		if (answer.status lt 200 or answer.status ge 300) {
			return {};
		}
		try {
			local.doc = deserializeJSON(answer.body);
			return isStruct(local.doc) ? local.doc : {};
		} catch (any parseError) {
			return {};
		}
	}

	// ********************************************************************************************
	//	Posts going out
	// ********************************************************************************************

	public void function onPublished(required struct event) {
		var postId = val(arguments.event.data.postId ?: 0);
		var record = {};
		if (paused() or not postId) {
			return;
		}
		record = variables.plugin.getRecord("post", postId);
		if (not structIsEmpty(record) and record._ref1 eq "sent") {
			return;
		}
		if (not federates(variables.plugin.getPost(postId))) {
			return;
		}
		variables.plugin.saveRecord("post", postId, { "queued": isoNow() }, { ref1: "pending", dueAt: dateAdd("n", delayMinutes(), now()) });
	}

	public void function onUpdated(required struct event) {
		var postId = val(arguments.event.data.postId ?: 0);
		var record = {};
		if (paused() or not postId) {
			return;
		}
		record = variables.plugin.getRecord("post", postId);
		if (structIsEmpty(record) or record._ref1 neq "sent") {
			return;
		}
		// After the same delay, so several saves in a row send one Update.
		variables.plugin.saveRecord("postupdate", postId, { "queued": isoNow() }, { ref1: "pending", dueAt: dateAdd("n", delayMinutes(), now()) });
	}

	public void function onGone(required struct event) {
		var postId = val(arguments.event.data.postId ?: 0);
		var record = variables.plugin.getRecord("post", postId);
		if (structIsEmpty(record)) {
			return;
		}
		if (record._ref1 eq "pending") {
			variables.plugin.deleteRecord("post", postId);
			return;
		}
		if (record._ref1 eq "sent") {
			sendDelete(postId);
		}
	}

	/**
	 * @hint Sends a post to the followers now (the card's Send again, and the queue). again: even if it was sent before.
	 */
	public struct function sendPost(required numeric postId, boolean again = false) {
		var post = variables.plugin.getPost(arguments.postId, true);
		var record = variables.plugin.getRecord("post", arguments.postId);
		var activity = {};
		var queued = 0;
		if (not federates(post)) {
			variables.plugin.deleteRecord("post", arguments.postId);
			return { "success": false, "message": "That post isn't public (or is a page, or members-only), so it isn't sent." };
		}
		if (not arguments.again and not structIsEmpty(record) and record._ref1 eq "sent") {
			return { "success": false, "message": "That post was already sent." };
		}
		activity = createActivity(post, true);
		if (arguments.again) {
			// A Create again would be ignored by servers that have it: an Update reaches them, and new servers take it as new.
			activity["id"] = objectUrl(post.id) & "##update-" & epochSeconds();
			activity["type"] = "Update";
			activity["object"]["updated"] = isoNow();
		}
		queued = queueToFollowers(activity, { "kind": activity.type, "postId": post.id });
		variables.plugin.saveRecord("post", arguments.postId, { "sent": isoNow(), "title": post.title, "url": post.url }, { ref1: "sent" });
		return { "success": true, "message": queued ? "Sent to " & queued & " server" & (queued eq 1 ? "" : "s") & "." : "No one follows the blog yet, so it went nowhere; new followers see it on the blog's profile." };
	}

	private void function sendUpdate(required numeric postId) {
		var post = variables.plugin.getPost(arguments.postId, true);
		var activity = [:];
		if (not federates(post)) {
			sendDelete(arguments.postId);
			return;
		}
		activity["@context"] = context();
		activity["id"] = objectUrl(post.id) & "##update-" & epochSeconds();
		activity["type"] = "Update";
		activity["actor"] = actorUrl();
		activity["to"] = [ variables.asPublic ];
		activity["cc"] = [ followersUrl() ];
		activity["object"] = articleDocument(post, false);
		activity["object"]["updated"] = isoNow();
		queueToFollowers(activity, { "kind": "Update", "postId": post.id });
	}

	private void function sendDelete(required numeric postId) {
		var activity = [:];
		activity["@context"] = "https://www.w3.org/ns/activitystreams";
		activity["id"] = objectUrl(arguments.postId) & "##delete-" & epochSeconds();
		activity["type"] = "Delete";
		activity["actor"] = actorUrl();
		activity["to"] = [ variables.asPublic ];
		activity["cc"] = [ followersUrl() ];
		activity["object"] = [ "id": objectUrl(arguments.postId), "type": "Tombstone" ];
		queueToFollowers(activity, { "kind": "Delete", "postId": arguments.postId });
		variables.plugin.saveRecord("post", arguments.postId, { "deleted": isoNow() }, { ref1: "deleted" });
	}

	// ********************************************************************************************
	//	An admin's reply to a fediverse comment goes back to its writer
	// ********************************************************************************************

	public void function onComment(required struct event) {
		var commentId = val(arguments.event.data.commentId ?: 0);
		var comment = {};
		var roots = [];
		var root = {};
		var record = [:];
		var activity = [:];
		var actor = {};
		if (paused() or not commentId or not structIsEmpty(variables.plugin.getRecord("mynote", commentId))) {
			return;
		}
		comment = variables.plugin.getComment(commentId);
		if (structIsEmpty(comment) or not comment.byAdmin or not comment.approved or comment.removed or not comment.parentCommentId) {
			return;
		}
		// Threads are one level deep here, so the comment answered may be a reply inside the thread: answer its author
		// (comment.added gives repliedTo). A reply to someone who isn't on the fediverse isn't sent.
		local.answered = val(arguments.event.data.repliedTo ?: 0) ? val(arguments.event.data.repliedTo) : comment.parentCommentId;
		roots = variables.plugin.findRecords("comment", { ref1: local.answered, max: 1 });
		if (not arrayLen(roots)) {
			return;
		}
		root = roots[1];
		actor = fetchActor(root.actor, false);
		if (structIsEmpty(actor)) {
			return;
		}
		record["actor"] = root.actor;
		record["actorUrl"] = len(actor.url) ? actor.url : root.actor;
		record["handle"] = actor.handle;
		record["inReplyTo"] = root._key;
		record["published"] = isoNow();
		variables.plugin.saveRecord("mynote", commentId, record, { ref1: local.answered, ref2: comment.postId });
		activity["@context"] = context();
		activity["id"] = noteUrl(commentId) & "##create";
		activity["type"] = "Create";
		activity["actor"] = actorUrl();
		activity["published"] = record.published;
		activity["to"] = [ root.actor ];
		activity["cc"] = [ variables.asPublic, followersUrl() ];
		activity["object"] = noteDocument(comment, record, false);
		queueDelivery(activity, len(actor.sharedInbox) ? actor.sharedInbox : actor.inbox, { "kind": "Reply", "postId": comment.postId });
	}

	// ********************************************************************************************
	//	The delivery queue
	// ********************************************************************************************

	/**
	 * @hint Queues an activity for every follower's server (one delivery per shared inbox). Returns how many servers.
	 */
	private numeric function queueToFollowers(required struct activity, struct info = {}) {
		var targets = {};
		var follower = {};
		var target = "";
		var page = [];
		var count = 0;
		page = variables.plugin.findRecords("follower", { max: 1000, order: "oldest" });
		for (follower in page) {
			target = len(follower._ref1) ? follower._ref1 : follower.inbox;
			if (len(target)) {
				targets[target] = true;
			}
		}
		for (target in targets) {
			queueDelivery(arguments.activity, target, arguments.info, false);
			count++;
		}
		if (count) {
			deliverInBackground();
		}
		return count;
	}

	private void function queueDelivery(required struct activity, required string inbox, struct info = {}, boolean start = true) {
		var json = signatures().toJson(arguments.activity);
		var activityId = idOf(arguments.activity.id ?: createUUID());
		variables.plugin.saveRecord("delivery", activityId & " " & arguments.inbox, {
			"inbox": arguments.inbox, "activityId": activityId, "kind": arguments.info.kind ?: (arguments.activity.type ?: ""), "postId": arguments.info.postId ?: "",
			"json": json, "status": "queued", "code": "", "answer": "", "queued": isoNow()
		}, { ref1: "queued", ref2: hostOf(arguments.inbox), dueAt: now(), attempts: 0 });
		if (arguments.start) {
			deliverInBackground();
		}
	}

	private void function deliverInBackground() {
		var threadName = "galaxieFediverseSend_" & replace(createUUID(), "-", "", "all");
		try {
			thread name=threadName action="run" {
				try {
					runDeliveries(25);
				} catch (any threadError) {
					variables.plugin.log("Sending failed: " & threadError.message, "error");
				}
			}
		} catch (any threadStartError) {
			// No threads: the next tick sends them.
		}
	}

	/**
	 * @hint Sends the deliveries that are due, at most max of them and for at most 40 seconds. Returns how many were tried.
	 */
	public numeric function runDeliveries(numeric max = 50) {
		var started = getTickCount();
		var due = [];
		var item = {};
		var tried = 0;
		lock name="galaxieFediverseDeliver_#hash(actorUrl())#" type="exclusive" timeout="1" throwOnTimeout="false" {
			due = variables.plugin.findRecords("delivery", { ref1: "queued", dueBefore: now(), max: arguments.max, order: "due" });
			for (item in due) {
				if (getTickCount() - started gt 40000) {
					break;
				}
				deliverOne(item);
				tried++;
			}
		}
		return tried;
	}

	private void function deliverOne(required struct item) {
		var headers = {};
		var answer = {};
		var attempts = arguments.item._attempts + 1;
		var status = "queued";
		var dueAt = "";
		var key = arguments.item._key;
		structDelete(arguments.item, "_key");
		headers = signatures().signRequest("POST", arguments.item.inbox, arguments.item.json, actorUrl() & "##main-key", privateKey());
		headers["Content-Type"] = "application/activity+json";
		headers["Accept"] = "application/activity+json";
		answer = variables.plugin.http({ url: arguments.item.inbox, method: "POST", headers: headers, body: arguments.item.json, timeout: 15, maxBytes: 2000 });
		arguments.item["code"] = answer.status;
		arguments.item["answer"] = left(len(answer.error) ? answer.error : trim(stripTags(answer.body)), 300);
		arguments.item["tried"] = isoNow();
		if (answer.status ge 200 and answer.status lt 300) {
			status = "sent";
		} else if (answer.status eq 410 or (answer.status ge 400 and answer.status lt 500 and answer.status neq 408 and answer.status neq 429 and attempts ge 3)) {
			status = "gaveUp";
			if (answer.status eq 410) {
				// The inbox is gone: so are the followers whose deliveries went there.
				variables.plugin.deleteRecords("follower", { ref1: left(arguments.item.inbox, 255) });
			}
		} else if (attempts gt arrayLen(variables.retryMinutes)) {
			status = "gaveUp";
		} else {
			dueAt = dateAdd("n", variables.retryMinutes[attempts], now());
		}
		arguments.item["status"] = status;
		if (status neq "queued") {
			structDelete(arguments.item, "json");
		}
		variables.plugin.saveRecord("delivery", key, cleanRecord(arguments.item), { ref1: status, ref2: hostOf(arguments.item.inbox), dueAt: dueAt, attempts: attempts });
	}

	// ********************************************************************************************
	//	Every minute (the blog's recurring task)
	// ********************************************************************************************

	public void function onTick(required any plugin) {
		var item = {};
		variables.plugin = arguments.plugin;
		// Posts whose delay is over.
		if (not paused()) {
			for (item in variables.plugin.findRecords("post", { ref1: "pending", dueBefore: now(), max: 10, order: "due" })) {
				try {
					sendPost(val(item._key));
				} catch (any sendError) {
					variables.plugin.log("Sending post " & item._key & " failed: " & sendError.message, "error");
				}
			}
			for (item in variables.plugin.findRecords("postupdate", { ref1: "pending", dueBefore: now(), max: 10, order: "due" })) {
				variables.plugin.deleteRecord("postupdate", item._key);
				try {
					sendUpdate(val(item._key));
				} catch (any sendError) {
					variables.plugin.log("Updating post " & item._key & " failed: " & sendError.message, "error");
				}
			}
		}
		// Incoming activities a thread didn't get to (or that were left working by a restart).
		for (item in variables.plugin.findRecords("activity", { ref1: "queued", max: 20, order: "oldest" })) {
			processActivity(item._key);
		}
		for (item in variables.plugin.findRecords("activity", { ref1: "working", olderThanDays: 0, max: 20, order: "oldest" })) {
			if (dateDiff("n", item._updated, now()) gt 10) {
				variables.plugin.saveRecord("activity", item._key, cleanRecord(item), { ref1: "queued", ref2: item._ref2 });
			}
		}
		runDeliveries(50);
		// Once an hour or so: what is kept is trimmed.
		if (minute(now()) eq 7) {
			variables.plugin.deleteRecords("activity", { olderThanDays: 30 });
			variables.plugin.deleteRecords("delivery", { ref1: "sent", olderThanDays: 14 });
			variables.plugin.deleteRecords("delivery", { ref1: "gaveUp", olderThanDays: 30 });
			variables.plugin.deleteRecords("actor", { olderThanDays: 60 });
			variables.plugin.deleteRecords("key", { olderThanDays: 60 });
		}
	}

	// ********************************************************************************************
	//	The Integrations card (settings.cfm) and its actions
	// ********************************************************************************************

	public struct function adminAction(required string action, required struct data, required any plugin) {
		variables.plugin = arguments.plugin;
		switch (arguments.action) {
			case "save":
				return saveSettings(arguments.data);
			case "check":
				return checkSetup();
			case "send":
				return sendPost(val(arguments.data.postId ?: 0), isBoolean(arguments.data.again ?: "") and arguments.data.again);
			case "run":
				onTick(arguments.plugin);
				return { "success": true, "message": "Done: anything that was due has been sent." };
			case "removeFollower":
				variables.plugin.deleteRecord("follower", toString(arguments.data.actor ?: ""));
				return { "success": true, "message": "Removed. They can follow again." };
			case "trust":
				return addToList("trusted", toString(arguments.data.who ?: ""));
			case "upload":
				return savePicture(toString(arguments.data.which ?: ""), toString(arguments.data.image ?: ""));
		}
		return { "success": false, "message": "The Fediverse plugin doesn't know " & arguments.action & "." };
	}

	/**
	 * @hint The profile or header picture from the card's Upload button (2026-12-13, owner). The browser has already cut it to size
	 * (400 by 400, or 1500 by 500) and made it a JPEG; it comes as a data: address. It is saved under enclosures/fediverse with a new
	 * name each time, so followers' servers fetch the new one, and its address is returned for the card's field.
	 */
	private struct function savePicture(required string which, required string image) {
		var prefix = "data:image/jpeg;base64,";
		var bytes = "";
		var folder = "";
		var fileName = "";
		if (not listFind("avatar,header", arguments.which)) {
			return { "success": false, "message": "Unknown picture." };
		}
		if (left(arguments.image, len(prefix)) neq prefix or len(arguments.image) gt 4000000) {
			return { "success": false, "message": "That picture couldn't be read. Try a JPEG or PNG under 10 MB." };
		}
		try {
			bytes = binaryDecode(mid(arguments.image, len(prefix) + 1, len(arguments.image)), "base64");
		} catch (any decodeError) {
			return { "success": false, "message": "That picture couldn't be read." };
		}
		// A JPEG starts with FF D8 FF, which is "/9j/" in base64.
		if (left(mid(arguments.image, len(prefix) + 1, 4), 4) neq "/9j/" or len(bytes) lt 100) {
			return { "success": false, "message": "That isn't a picture the blog can use." };
		}
		folder = expandPath((application.baseUrl ?: "") & "/enclosures/fediverse/");
		if (not directoryExists(folder)) {
			directoryCreate(folder);
		}
		fileName = arguments.which & "-" & dateTimeFormat(now(), "yyyymmddHHnnss") & "-" & lCase(left(replace(createUUID(), "-", "", "all"), 6)) & ".jpg";
		fileWrite(folder & fileName, bytes);
		return { "success": true, "url": variables.plugin.getBlog().url & "/enclosures/fediverse/" & fileName, "message": "Uploaded. Click Save to send it to your followers' servers." };
	}

	private struct function saveSettings(required struct data) {
		var name = "";
		var value = "";
		var oldProfile = variables.plugin.getSetting("displayName") & "|" & variables.plugin.getSetting("summary") & "|" & variables.plugin.getSetting("avatarUrl") & "|" & variables.plugin.getSetting("headerUrl");
		if (structKeyExists(arguments.data, "username")) {
			value = trim(toString(arguments.data.username));
			if (not reFind("^[A-Za-z0-9_]{1,30}$", value)) {
				return { "success": false, "message": "The name in the handle can have letters, digits and underscores (up to 30)." };
			}
			if (compare(value, username()) neq 0 and variables.plugin.countRecords("follower")) {
				return { "success": false, "message": "The blog has followers: changing its handle would lose them. Keep " & getHandle() & "." };
			}
			variables.plugin.setSetting("username", value);
		}
		if (structKeyExists(arguments.data, "domain")) {
			value = lCase(trim(toString(arguments.data.domain)));
			if (not reFind("^[a-z0-9.-]{3,100}$", value) or not find(".", value) and value neq "localhost") {
				return { "success": false, "message": "The domain is a site's name, like example.com." };
			}
			if (compare(value, domain()) neq 0 and variables.plugin.countRecords("follower")) {
				return { "success": false, "message": "The blog has followers: changing its handle would lose them. Keep " & getHandle() & "." };
			}
			variables.plugin.setSetting("domain", value);
		}
		for (name in ["displayName", "summary", "avatarUrl", "headerUrl", "trusted", "blocked"]) {
			if (structKeyExists(arguments.data, name)) {
				value = trim(toString(arguments.data[name]));
				if (listFindNoCase("avatarUrl,headerUrl", name) and len(value) and not reFindNoCase("^https://[^ ]+$", value)) {
					return { "success": false, "message": "A picture's address starts with https://." };
				}
				variables.plugin.setSetting(name, left(value, name eq "summary" ? 500 : 3000));
			}
		}
		for (name in ["paused", "pages", "replies"]) {
			if (structKeyExists(arguments.data, name)) {
				variables.plugin.setSetting(name, isBoolean(arguments.data[name]) and arguments.data[name] ? "1" : "0");
			}
		}
		if (structKeyExists(arguments.data, "delayMinutes")) {
			variables.plugin.setSetting("delayMinutes", toString(min(60, max(0, int(val(arguments.data.delayMinutes))))));
		}
		// A new name, bio or picture: the followers' servers are told.
		if (oldProfile neq variables.plugin.getSetting("displayName") & "|" & variables.plugin.getSetting("summary") & "|" & variables.plugin.getSetting("avatarUrl") & "|" & variables.plugin.getSetting("headerUrl")) {
			local.update = [:];
			local.update["@context"] = context();
			local.update["id"] = actorUrl() & "##update-" & epochSeconds();
			local.update["type"] = "Update";
			local.update["actor"] = actorUrl();
			local.update["to"] = [ variables.asPublic ];
			local.update["object"] = actorDocument();
			structDelete(local.update.object, "@context");
			queueToFollowers(local.update, { "kind": "Profile" });
		}
		return { "success": true, "message": "Saved." };
	}

	private struct function addToList(required string listName, required string who) {
		var list = variables.plugin.getSetting(arguments.listName);
		if (not len(trim(arguments.who))) {
			return { "success": false, "message": "Who?" };
		}
		if (not listFindNoCase(list, trim(arguments.who), chr(10))) {
			variables.plugin.setSetting(arguments.listName, left(listAppend(list, trim(arguments.who), chr(10)), 3000));
		}
		return { "success": true, "message": "Added." };
	}

	/**
	 * @hint Check my setup: what another server sees. Fetches the handle's WebFinger and the actor from outside, and posts an unsigned
	 * activity to the inbox (which must refuse it). Returns { success, checks: [{ ok, label, detail }] }.
	 */
	public struct function checkSetup() {
		var checks = [];
		var finger = {};
		var self = "";
		var answer = {};
		var doc = {};
		var link = {};
		var fingerUrl = "https://" & domain() & "/.well-known/webfinger?resource=" & urlEncodedFormat("acct:" & username() & "@" & domain());
		if (left(variables.plugin.getBlog().url, 7) eq "http://") {
			fingerUrl = "http://" & listFirst(listRest(variables.plugin.getBlog().url, "/"), "/") & "/.well-known/webfinger?resource=" & urlEncodedFormat("acct:" & username() & "@" & domain());
			if (find("route.cfm", actorUrl())) {
				fingerUrl = variables.plugin.routeUrl("/.well-known/webfinger") & "&resource=" & urlEncodedFormat("acct:" & username() & "@" & domain());
			}
		}
		answer = variables.plugin.http({ url: fingerUrl, headers: { "Accept": "application/jrd+json" } });
		// Other servers follow a redirect (eg. example.com to www.example.com), so this does too, up to 3.
		for (local.hop = 1; local.hop lte 3 and listFind("301,302,303,307,308", answer.status) and reFindNoCase("^https?://", answer.headers.location ?: ""); local.hop++) {
			answer = variables.plugin.http({ url: answer.headers.location, headers: { "Accept": "application/jrd+json" } });
		}
		try {
			finger = answer.status eq 200 ? deserializeJSON(answer.body) : {};
		} catch (any parseError) {
			finger = {};
		}
		for (link in (isStruct(finger) ? (finger.links ?: []) : [])) {
			if ((link.rel ?: "") eq "self") {
				self = link.href ?: "";
			}
		}
		arrayAppend(checks, { "ok": len(self) and self eq actorUrl(), "label": "The handle " & getHandle() & " is found",
			"detail": len(self) and self eq actorUrl() ? fingerUrl : "Asked " & fingerUrl & " and got " & (answer.status ? answer.status : answer.error) & ". The rewrite rule for /.well-known/webfinger is missing at the root of " & domain() & " (see the plugin's server-rules.txt)." });
		answer = variables.plugin.http({ url: actorUrl(), headers: { "Accept": "application/activity+json" } });
		try {
			doc = answer.status eq 200 ? deserializeJSON(answer.body) : {};
		} catch (any parseError) {
			doc = {};
		}
		arrayAppend(checks, { "ok": isStruct(doc) and isStruct(doc.publicKey ?: "") and trim(doc.publicKey.publicKeyPem ?: "") eq trim(variables.plugin.getSetting("publicKey")), "label": "The blog's profile answers, with its key",
			"detail": answer.status eq 200 ? actorUrl() : "Asked " & actorUrl() & " and got " & (answer.status ? answer.status : answer.error) & ". The rewrite rule for /fediverse/ is missing." });
		answer = variables.plugin.http({ url: variables.plugin.routeUrl("/fediverse/inbox"), method: "POST", headers: { "Content-Type": "application/activity+json" }, body: '{"type":"Follow","actor":"https://example.invalid/users/check","object":"' & actorUrl() & '"}' });
		arrayAppend(checks, { "ok": answer.status eq 401, "label": "The inbox refuses an unsigned message",
			"detail": answer.status eq 401 ? "As it should." : "Got " & (answer.status ? answer.status : answer.error) & " instead of 401." });
		arrayAppend(checks, { "ok": variables.plugin.timersRunning(), "label": "Sending runs every minute",
			"detail": variables.plugin.timersRunning() ? "" : "The blog's once-a-minute task (galaxiePlugins) hasn't run in the last 3 minutes. Until it does, sending waits for someone to open a page. Check Scheduled Tasks in the ColdFusion or Lucee administrator, and that the server can open " & variables.plugin.getBlog().url & "/api/pluginsRun.cfm. Just turned on? Wait a minute and check again." });
		arrayAppend(checks, { "ok": len(privateKey()) gt 0, "label": "The blog's private key can be read", "detail": len(privateKey()) ? "" : "Turn the plugin off and on again to make a new key (followers would have to follow again)." });
		return { "success": true, "checks": checks, "message": "" };
	}

	public struct function getStatus() {
		return {
			"handle": getHandle(),
			"actorUrl": actorUrl(),
			"username": username(),
			"domain": domain(),
			"followers": variables.plugin.countRecords("follower"),
			"queued": variables.plugin.countRecords("delivery", { ref1: "queued" }),
			"helpUrl": variables.helpUrl
		};
	}

	public array function getFollowers(numeric max = 50) {
		return variables.plugin.findRecords("follower", { max: arguments.max, order: "created" });
	}

	public array function getDeliveries(numeric max = 15) {
		var out = [];
		var item = {};
		for (item in variables.plugin.findRecords("delivery", { max: arguments.max, order: "newest" })) {
			structDelete(item, "json");
			arrayAppend(out, item);
		}
		return out;
	}

	public array function getRecentPostsWithCounts(numeric max = 10) {
		var out = [];
		var post = {};
		var record = {};
		for (post in variables.plugin.getRecentPosts(arguments.max)) {
			record = variables.plugin.getRecord("post", post.id);
			arrayAppend(out, {
				"id": post.id, "title": post.title, "url": post.url, "membersOnly": post.membersOnly,
				"status": structIsEmpty(record) ? "" : record._ref1,
				"likes": variables.plugin.countRecords("reaction", { ref1: post.id, ref2: "like" }),
				"boosts": variables.plugin.countRecords("reaction", { ref1: post.id, ref2: "boost" }),
				"replies": variables.plugin.countRecords("comment", { ref2: post.id })
			});
		}
		return out;
	}

	// ********************************************************************************************
	//	Helpers
	// ********************************************************************************************

	private boolean function federates(required struct post) {
		if (structIsEmpty(arguments.post) or (arguments.post.membersOnly ?: false)) {
			return false;
		}
		if ((arguments.post.isPage ?: false) and variables.plugin.getSetting("pages", "0") neq "1") {
			return false;
		}
		return true;
	}

	private boolean function paused() {
		return variables.plugin.getSetting("paused", "0") eq "1";
	}

	private numeric function delayMinutes() {
		var minutes = variables.plugin.getSetting("delayMinutes", "2");
		return isNumeric(minutes) ? min(60, max(0, int(minutes))) : 2;
	}

	private boolean function isTrusted(required string actorId, required string handle) {
		return inList(variables.plugin.getSetting("trusted"), arguments.actorId, arguments.handle, false);
	}

	private boolean function isBlocked(required string actorId) {
		var actor = variables.plugin.getRecord("actor", arguments.actorId);
		return inList(variables.plugin.getSetting("blocked"), arguments.actorId, actor.handle ?: "", true);
	}

	/**
	 * @hint Whether an account is on a list (one per line): its address, its handle (@name@host or name@host), or with servers
	 * allowed, its server (example.social, which also covers its subdomains).
	 */
	private boolean function inList(required string list, required string actorId, required string handle, required boolean servers) {
		var line = "";
		var host = hostOf(arguments.actorId);
		local.handle = reReplace(lCase(arguments.handle), "^@", "");
		for (line in listToArray(arguments.list, chr(10) & chr(13) & ",")) {
			line = lCase(reReplace(trim(line), "^@", ""));
			if (not len(line)) {
				continue;
			}
			if (line eq lCase(arguments.actorId) or (len(handle) and line eq handle)) {
				return true;
			}
			if (arguments.servers and not find("@", line) and not find("/", line) and (host eq line or right(host, len(line) + 1) eq "." & line)) {
				return true;
			}
		}
		return false;
	}

	private string function privateKey() {
		if (not structKeyExists(variables, "privateKeyCache") or not len(variables.privateKeyCache)) {
			variables.privateKeyCache = variables.plugin.getSecret("privateKey");
		}
		return variables.privateKeyCache;
	}

	private any function signatures() {
		if (not structKeyExists(variables, "signer")) {
			variables.signer = new Signatures();
		}
		return variables.signer;
	}

	private string function idOf(required any value) {
		if (isStruct(arguments.value)) {
			return toString(arguments.value.id ?: arguments.value.href ?: "");
		}
		return isSimpleValue(arguments.value) ? trim(toString(arguments.value)) : "";
	}

	private string function hostOf(required string address) {
		var match = reFindNoCase("^https?://([^/:?##]+)", trim(arguments.address), 1, true);
		return match.pos[1] and arrayLen(match.pos) gt 1 ? lCase(mid(trim(arguments.address), match.pos[2], match.len[2])) : "";
	}

	private boolean function wantsHtml(required struct req) {
		var accept = lCase(arguments.req.headers.accept ?: "");
		return find("text/html", accept) and not find("activity+json", accept) and not find("ld+json", accept);
	}

	/**
	 * @hint A reply's HTML as plain text for a comment: paragraphs and line breaks kept, a mention or hashtag as its text, any other
	 * link as its address, and the mention of the blog itself left out at the start.
	 */
	public string function htmlToText(required string html) {
		var s = arguments.html;
		var match = {};
		var linkHtml = "";
		var href = "";
		var label = "";
		s = reReplaceNoCase(s, "<(script|style)[^>]*>.*?</\1\s*>", "", "all");
		// Links: a mention or hashtag keeps its text (@name, #tag); any other link becomes its address.
		match = reFindNoCase("<a\s[^>]*>.*?</a>", s, 1, true);
		while (match.pos[1]) {
			linkHtml = mid(s, match.pos[1], match.len[1]);
			href = reReplaceNoCase(linkHtml, '^.*?href\s*=\s*["'']([^"'']*)["''].*$', "\1");
			label = trim(stripTags(linkHtml));
			if (reFindNoCase('class\s*=\s*["''][^"'']*(mention|hashtag)', linkHtml) or left(label, 1) eq "@" or left(label, 1) eq "##") {
				linkHtml = label;
			} else {
				linkHtml = reFindNoCase("^https?://", href) ? href : label;
			}
			s = left(s, match.pos[1] - 1) & linkHtml & mid(s, match.pos[1] + match.len[1], len(s));
			match = reFindNoCase("<a\s[^>]*>.*?</a>", s, match.pos[1] + len(linkHtml), true);
		}
		s = reReplaceNoCase(s, "<br\s*/?>", chr(10), "all");
		s = reReplaceNoCase(s, "</p>\s*", chr(10) & chr(10), "all");
		s = stripTags(s);
		s = decodeEntities(s);
		s = reReplace(s, "[ \t]+\n", chr(10), "all");
		s = reReplace(s, "\n{3,}", chr(10) & chr(10), "all");
		s = trim(s);
		// "@gregory hello" -> "hello" (the blog's own name first; the reply is under its post anyway).
		s = trim(reReplaceNoCase(s, "^@" & username() & "(@" & replace(domain(), ".", "\.", "all") & ")?\b[ ,:]*", ""));
		return left(s, 10000);
	}

	private string function escapeHtml(required string text) {
		return replace(replace(replace(replace(arguments.text, "&", "&amp;", "all"), "<", "&lt;", "all"), ">", "&gt;", "all"), '"', "&quot;", "all");
	}

	private string function stripTags(required string html) {
		return reReplace(arguments.html, "<[^>]*>", "", "all");
	}

	private string function decodeEntities(required string text) {
		var s = arguments.text;
		var match = {};
		var code = 0;
		s = replaceNoCase(s, "&nbsp;", " ", "all");
		s = replaceNoCase(s, "&lt;", "<", "all");
		s = replaceNoCase(s, "&gt;", ">", "all");
		s = replaceNoCase(s, "&quot;", '"', "all");
		s = replaceNoCase(s, "&apos;", "'", "all");
		s = replaceNoCase(s, "&##39;", "'", "all");
		match = reFind("&##(x?)([0-9a-fA-F]{1,6});", s, 1, true);
		while (match.pos[1]) {
			code = match.len[2] ? inputBaseN(mid(s, match.pos[3], match.len[3]), 16) : val(mid(s, match.pos[3], match.len[3]));
			local.ch = code gt 0 and code lt 1114112 and code neq 0 ? (code lt 65536 ? chr(code) : createObject("java", "java.lang.String").init(createObject("java", "java.lang.Character").toChars(javaCast("int", code)))) : "";
			s = left(s, match.pos[1] - 1) & local.ch & mid(s, match.pos[1] + match.len[1], len(s));
			match = reFind("&##(x?)([0-9a-fA-F]{1,6});", s, match.pos[1] + len(local.ch), true);
		}
		return replaceNoCase(s, "&amp;", "&", "all");
	}

	private string function mediaTypeOf(required string address) {
		switch (lCase(listLast(listFirst(arguments.address, "?"), "."))) {
			case "png":
				return "image/png";
			case "gif":
				return "image/gif";
			case "webp":
				return "image/webp";
			case "svg":
				return "image/svg+xml";
		}
		return "image/jpeg";
	}

	private string function isoNow() {
		return dateTimeFormat(dateConvert("local2utc", now()), "yyyy-mm-dd'T'HH:nn:ss'Z'");
	}

	private string function epochSeconds() {
		return toString(int(dateDiff("s", createDateTime(1970, 1, 1, 0, 0, 0), dateConvert("local2utc", now()))));
	}

	private struct function cleanRecord(required struct record) {
		var out = {};
		var key = "";
		for (key in arguments.record) {
			if (left(key, 1) neq "_") {
				out[key] = arguments.record[key];
			}
		}
		return out;
	}

	private struct function jsonAnswer(required numeric status, required any doc, string contentType = "", any body) {
		// jsonAnswer(status, doc) or jsonAnswer(status, headers, contentType, doc) (nodeinfo's links).
		if (not isNull(arguments.body)) {
			return { "status": arguments.status, "contentType": arguments.contentType, "headers": { "Access-Control-Allow-Origin": "*" }, "body": signatures().toJson(arguments.body) };
		}
		return { "status": arguments.status, "contentType": len(arguments.contentType) ? arguments.contentType : variables.jsonType,
			"headers": { "Access-Control-Allow-Origin": "*", "Vary": "Accept", "Cache-Control": "max-age=60" }, "body": signatures().toJson(arguments.doc) };
	}

	private struct function textAnswer(required numeric status, required string text) {
		return { "status": arguments.status, "contentType": "text/plain; charset=utf-8", "headers": {}, "body": arguments.text };
	}

	private struct function redirectTo(required string address) {
		return { "status": 302, "contentType": "text/plain; charset=utf-8", "headers": { "Location": arguments.address }, "body": "" };
	}

}
